--[[
	DataService
	Reliable, session-locked player persistence.

	* Session locking: a save stores { Data, Lock = {JobId, Session, Time} }.
	  A server only loads a profile whose lock is free, its own, or stale
	  (not refreshed for LOCK_STALE seconds), preventing duplication across
	  servers. Every write verifies the lock is still ours.
	* Retries with exponential backoff for every DataStore call, respecting the
	  request budget.
	* Autosave every AUTOSAVE_INTERVAL seconds (also refreshes the lock).
	* Final save + lock release on leave and in BindToClose.
	* Saves are validated (serializable, no NaN) before writing; a bad save is
	  never written over good data.
	* Old saves are upgraded with Migrations and Reconcile (new fields).
	* Falls back to an in-memory store in Studio when API access is disabled,
	  so the game is always testable.
]]

local DataStoreService = game:GetService("DataStoreService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Net = require(Shared:WaitForChild("Net"))
local Signal = require(Shared:WaitForChild("Util"):WaitForChild("Signal"))
local TableUtil = require(Shared:WaitForChild("Util"):WaitForChild("TableUtil"))
local DataTemplate = require(Shared:WaitForChild("Logic"):WaitForChild("DataTemplate"))
local Migrations = require(Shared:WaitForChild("Logic"):WaitForChild("Migrations"))

local DataService = {}

local STORE_NAME = "CloudboundPlayerData_v1"
local AUTOSAVE_INTERVAL = 60
local LOCK_STALE = 200 -- a lock not refreshed for this long belongs to a dead server
local LOAD_ATTEMPTS = 7
local MAX_RETRIES = 5

DataService.Loaded = Signal.new() -- (player, data)
DataService.Releasing = Signal.new() -- (player, data) fired right before the final save

local profiles: { [Player]: { Data: any, Session: string, Key: string, Saving: boolean, LastSave: number } } = {}
local releasing: { [number]: boolean } = {}
local dirty: { [Player]: { [string]: boolean } } = {}
local store
local usingMock = false

----------------------------------------------------------------------------------------------------
-- Mock store (Studio without API access / offline testing)
----------------------------------------------------------------------------------------------------
local MockStore = {}
MockStore.__index = MockStore
function MockStore.new()
	return setmetatable({ data = {} }, MockStore)
end
function MockStore:UpdateAsync(key, transform)
	local current = self.data[key]
	local copy = if current then HttpService:JSONDecode(current) else nil
	local result = transform(copy)
	if result ~= nil then
		self.data[key] = HttpService:JSONEncode(result)
	end
	return result
end
function MockStore:GetAsync(key)
	local current = self.data[key]
	return if current then HttpService:JSONDecode(current) else nil
end

local function resolveStore()
	local ok, result = pcall(function()
		return DataStoreService:GetDataStore(STORE_NAME)
	end)
	if ok and result then
		if RunService:IsStudio() then
			-- probe once: Studio without "Enable Studio Access to API Services" errors here
			local probeOk, err = pcall(function()
				return result:GetAsync("__probe")
			end)
			if not probeOk then
				warn("[DataService] DataStores unavailable in Studio (" .. tostring(err) .. "). Using an in-memory store - progress will NOT persist.")
				usingMock = true
				return MockStore.new()
			end
		end
		return result
	end
	warn("[DataService] Could not open DataStore: " .. tostring(result) .. ". Using an in-memory store.")
	usingMock = true
	return MockStore.new()
end

local function waitForBudget(requestType: Enum.DataStoreRequestType)
	if usingMock then
		return
	end
	local start = os.clock()
	while DataStoreService:GetRequestBudgetForRequestType(requestType) < 1 and os.clock() - start < 10 do
		task.wait(0.5)
	end
end

local function updateWithRetry(key: string, transform): (boolean, any)
	local lastError
	for attempt = 1, MAX_RETRIES do
		waitForBudget(Enum.DataStoreRequestType.UpdateAsync)
		local ok, result = pcall(function()
			return store:UpdateAsync(key, transform)
		end)
		if ok then
			return true, result
		end
		lastError = result
		warn(string.format("[DataService] UpdateAsync %s failed (attempt %d): %s", key, attempt, tostring(result)))
		task.wait(math.min(2 ^ attempt, 16))
	end
	return false, lastError
end

----------------------------------------------------------------------------------------------------
-- Profile lifecycle
----------------------------------------------------------------------------------------------------

local function prepare(raw)
	local data = if type(raw) == "table" then raw else TableUtil.DeepCopy(DataTemplate.Template)
	Migrations.Run(data, DataTemplate.Version)
	TableUtil.Reconcile(data, DataTemplate.Template)
	data.Version = DataTemplate.Version
	return data
end

local function loadProfile(player: Player)
	local key = "player_" .. player.UserId
	local session = HttpService:GenerateGUID(false)

	-- wait for a previous session of this player in THIS server to finish saving
	local waited = 0
	while releasing[player.UserId] and waited < 20 do
		task.wait(0.25)
		waited += 0.25
	end

	for _ = 1, LOAD_ATTEMPTS do
		local status = "error"
		local loaded = nil
		local ok, err = updateWithRetry(key, function(stored)
			if stored ~= nil and type(stored) ~= "table" then
				status = "corrupt"
				return nil
			end
			stored = stored or {}
			local lock = stored.Lock
			if lock and lock.Session ~= session and os.time() - (tonumber(lock.Time) or 0) < LOCK_STALE then
				status = "locked"
				return nil
			end
			stored.Lock = { JobId = game.JobId, Session = session, Time = os.time() }
			loaded = stored.Data
			status = "ok"
			return stored
		end)
		if ok and status == "ok" then
			return prepare(loaded), session, key
		end
		if status == "corrupt" then
			return nil, "Your save could not be read. It has NOT been changed - please contact the developers."
		end
		if not ok then
			warn("[DataService] load error for " .. player.Name .. ": " .. tostring(err))
		end
		if player.Parent ~= Players then
			return nil, nil
		end
		task.wait(if status == "locked" then 6 else 2)
	end
	return nil, "Your data is still being saved by another server. Please rejoin in a minute."
end

local function saveProfile(player: Player, release: boolean): boolean
	local profile = profiles[player]
	if not profile then
		return false
	end
	local okToSave, reason = TableUtil.IsSerializable(profile.Data)
	if not okToSave then
		warn("[DataService] refusing to save invalid data for " .. player.Name .. ": " .. tostring(reason))
		return false
	end
	profile.Saving = true
	local lostLock = false
	local data = profile.Data
	local ok = updateWithRetry(profile.Key, function(stored)
		stored = if type(stored) == "table" then stored else {}
		local lock = stored.Lock
		if lock and lock.Session ~= profile.Session then
			lostLock = true
			return nil
		end
		stored.Data = data
		stored.SavedAt = os.time()
		stored.Lock = if release then nil else { JobId = game.JobId, Session = profile.Session, Time = os.time() }
		return stored
	end)
	profile.Saving = false
	profile.LastSave = os.clock()
	if lostLock then
		warn("[DataService] session lock lost for " .. player.Name .. "; another server owns this save.")
		if not release and player.Parent == Players then
			player:Kick("Your game was opened in another server. Please rejoin.")
		end
		return false
	end
	return ok
end

----------------------------------------------------------------------------------------------------
-- Public API
----------------------------------------------------------------------------------------------------

function DataService:Get(player: Player)
	local profile = profiles[player]
	return profile and profile.Data
end

function DataService:IsLoaded(player: Player): boolean
	return profiles[player] ~= nil
end

function DataService:IsMock(): boolean
	return usingMock
end

-- Marks a top-level key as changed so it is replicated to the client.
function DataService:Changed(player: Player, key: string)
	if not profiles[player] then
		return
	end
	local set = dirty[player]
	if not set then
		set = {}
		dirty[player] = set
	end
	set[key] = true
end

function DataService:Players(): { Player }
	local list = {}
	for player in profiles do
		table.insert(list, player)
	end
	return list
end

function DataService:SaveNow(player: Player)
	return saveProfile(player, false)
end

local function onPlayerAdded(player: Player)
	local data, sessionOrError, key = loadProfile(player)
	if not data then
		if sessionOrError and player.Parent == Players then
			player:Kick(sessionOrError)
		end
		return
	end
	profiles[player] = { Data = data, Session = sessionOrError, Key = key, Saving = false, LastSave = os.clock() }
	if player.Parent ~= Players then
		-- left while loading: release immediately
		saveProfile(player, true)
		profiles[player] = nil
		return
	end
	data.Stats.Joins += 1
	if data.FirstJoin == 0 then
		data.FirstJoin = os.time()
	end
	DataService.Loaded:Fire(player, data)
	Net.Fire(player, "DataInit", data)
end

local function onPlayerRemoving(player: Player)
	local profile = profiles[player]
	if not profile then
		return
	end
	releasing[player.UserId] = true
	profile.Data.LastSeen = os.time()
	DataService.Releasing:Fire(player, profile.Data)
	saveProfile(player, true)
	profiles[player] = nil
	dirty[player] = nil
	releasing[player.UserId] = nil
end

function DataService:Init()
	store = resolveStore()
	Net.SetReadyCheck(function(player)
		return profiles[player] ~= nil
	end)
end

function DataService:Start()
	Net.Handle("RequestData", function(player)
		local data = DataService:Get(player)
		if not data then
			return false, "loading"
		end
		return true, nil, data
	end, { Rate = 1, Burst = 5, AllowNotReady = true })

	Players.PlayerRemoving:Connect(function(player)
		task.spawn(onPlayerRemoving, player)
	end)

	-- Replicate dirty keys (batched, ~10x per second)
	local accumulator = 0
	RunService.Heartbeat:Connect(function(dt)
		accumulator += dt
		if accumulator < 0.1 then
			return
		end
		accumulator = 0
		for player, keys in dirty do
			local profile = profiles[player]
			if profile then
				for key in keys do
					Net.Fire(player, "DataChanged", key, profile.Data[key])
				end
			end
			dirty[player] = nil
		end
	end)

	-- Autosave (staggered)
	task.spawn(function()
		while true do
			task.wait(AUTOSAVE_INTERVAL)
			for player, profile in profiles do
				if not profile.Saving and player.Parent == Players then
					task.spawn(saveProfile, player, false)
					task.wait(0.5)
				end
			end
		end
	end)

	game:BindToClose(function()
		local pending = 0
		for player in profiles do
			pending += 1
			task.spawn(function()
				local data = DataService:Get(player)
				if data then
					data.LastSeen = os.time()
					DataService.Releasing:Fire(player, data)
				end
				saveProfile(player, true)
				pending -= 1
			end)
		end
		local start = os.clock()
		while pending > 0 and os.clock() - start < 25 do
			task.wait(0.1)
		end
	end)
end

-- Called by the bootstrap after every service has started, so that all
-- Loaded listeners (islands, quests, avatars...) are connected first.
function DataService:BeginLoading()
	Players.PlayerAdded:Connect(function(player)
		task.spawn(onPlayerAdded, player)
	end)
	for _, player in Players:GetPlayers() do
		task.spawn(onPlayerAdded, player)
	end
end

return DataService
