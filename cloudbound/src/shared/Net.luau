--[[
	Net
	Central remote registry + secure server handler wrapper.

	Server:
		Net.SetupServer()
		Net.Handle("SellResource", handler, { Args = {"string", "number"}, Rate = 6, Burst = 12 })
		Net.Fire(player, "Notify", payload) / Net.FireAll(...)
	Client:
		local ok, message, result = Net.Invoke("SellResource", "cloud_cotton", 10)
		Net.On("Notify", function(payload) ... end)

	Every handler is wrapped with:
		* argument count/type validation (NaN/inf rejected)
		* a per-player token-bucket rate limit
		* a "player data loaded" check
		* pcall error isolation (clients only ever see a friendly message)
	Handlers return (ok: boolean, message: string?, result: any?).
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Net = {}

local FOLDER_NAME = "CloudboundRemotes"

Net.Functions = {
	-- economy
	"SellResource", "SellAll", "BuyUpgrade", "BuyTool", "BuyAbility",
	-- worlds
	"UnlockWorld", "Travel",
	-- island
	"PlaceBuilding", "RemoveBuilding", "RotateBuilding", "MoveBuilding", "UpgradeBuilding", "CollectBuilding", "CollectAll",
	"ExpandIsland", "SetIslandTheme", "SetDisplay",
	-- creatures
	"EquipCreature", "UnequipCreature", "FavoriteCreature",
	-- quests
	"ClaimQuest", "ClaimMission", "TrackQuest", "NpcTalk",
	-- ascension
	"Ascend", "BuyTalent",
	-- social
	"LikeIsland", "GetIslands",
	"TradeRequest", "TradeRespond", "TradeSetOffer", "TradeReady", "TradeConfirm", "TradeCancel",
	-- misc
	"RequestData", "SaveSettings", "EquipTitle", "EquipAura", "BuyEventItem", "ClaimCommunity", "GetCommunity", "TutorialStep",
}

Net.Events = {
	"DataInit", "DataChanged", "Notify", "Effect", "NodeCooldown", "Dialog",
	"TradeState", "TradeInvite", "PuzzleState", "TrialState", "ServerState", "Announce",
}

local folder: Folder? = nil
local remotes: { [string]: Instance } = {}

local function isFiniteNumber(value): boolean
	return type(value) == "number" and value == value and value ~= math.huge and value ~= -math.huge
end

local function checkArgs(spec: { string }?, args: { any }, count: number): boolean
	if not spec then
		return count == 0
	end
	if count > #spec then
		return false
	end
	for i, expected in spec do
		local optional = expected:sub(-1) == "?"
		local typeName = if optional then expected:sub(1, -2) else expected
		local value = args[i]
		if value == nil then
			if not optional then
				return false
			end
		elseif typeName == "any" then
			-- accepted, handler validates
		elseif typeName == "number" then
			if not isFiniteNumber(value) then
				return false
			end
		elseif typeName == "integer" then
			if not isFiniteNumber(value) or value % 1 ~= 0 then
				return false
			end
		elseif typeName == "string" then
			if type(value) ~= "string" or #value > 200 then
				return false
			end
		elseif type(value) ~= typeName then
			return false
		end
	end
	return true
end

----------------------------------------------------------------------------------------------------
-- SERVER
----------------------------------------------------------------------------------------------------

local readyCheck: ((Player) -> boolean)? = nil
local buckets: { [Player]: { [string]: { tokens: number, last: number } } } = {}

function Net.SetupServer()
	assert(RunService:IsServer(), "Net.SetupServer is server only")
	if folder then
		return
	end
	local f = Instance.new("Folder")
	f.Name = FOLDER_NAME
	for _, name in Net.Functions do
		local remote = Instance.new("RemoteFunction")
		remote.Name = name
		remote.Parent = f
		remotes[name] = remote
	end
	for _, name in Net.Events do
		local remote = Instance.new("RemoteEvent")
		remote.Name = name
		remote.Parent = f
		remotes[name] = remote
	end
	f.Parent = ReplicatedStorage
	folder = f

	Players.PlayerRemoving:Connect(function(player)
		buckets[player] = nil
	end)
end

function Net.SetReadyCheck(fn: (Player) -> boolean)
	readyCheck = fn
end

local function allow(player: Player, name: string, rate: number, burst: number): boolean
	local perPlayer = buckets[player]
	if not perPlayer then
		perPlayer = {}
		buckets[player] = perPlayer
	end
	local now = os.clock()
	local bucket = perPlayer[name]
	if not bucket then
		bucket = { tokens = burst, last = now }
		perPlayer[name] = bucket
	end
	bucket.tokens = math.min(burst, bucket.tokens + (now - bucket.last) * rate)
	bucket.last = now
	if bucket.tokens < 1 then
		return false
	end
	bucket.tokens -= 1
	return true
end

export type HandleOptions = { Args: { string }?, Rate: number?, Burst: number?, AllowNotReady: boolean? }

function Net.Handle(name: string, handler: (Player, ...any) -> (boolean, string?, any?), options: HandleOptions?)
	local remote = remotes[name]
	assert(remote and remote:IsA("RemoteFunction"), "Unknown remote function " .. name)
	local opts = options or {}
	local rate = opts.Rate or 4
	local burst = opts.Burst or 8;

	(remote :: RemoteFunction).OnServerInvoke = function(player: Player, ...)
		local count = select("#", ...)
		local args = { ... }
		if not checkArgs(opts.Args, args, count) then
			return false, "Invalid request"
		end
		if not allow(player, name, rate, burst) then
			return false, "Slow down a little!"
		end
		if not opts.AllowNotReady and readyCheck and not readyCheck(player) then
			return false, "Your data is still loading..."
		end
		local results = table.pack(pcall(handler, player, table.unpack(args, 1, count)))
		if not results[1] then
			warn(string.format("[Net] %s failed for %s: %s", name, player.Name, tostring(results[2])))
			return false, "Something went wrong. Please try again."
		end
		return table.unpack(results, 2, results.n)
	end
end

function Net.Fire(player: Player, name: string, ...)
	local remote = remotes[name]
	assert(remote and remote:IsA("RemoteEvent"), "Unknown remote event " .. name);
	(remote :: RemoteEvent):FireClient(player, ...)
end

function Net.FireAll(name: string, ...)
	local remote = remotes[name]
	assert(remote and remote:IsA("RemoteEvent"), "Unknown remote event " .. name);
	(remote :: RemoteEvent):FireAllClients(...)
end

----------------------------------------------------------------------------------------------------
-- CLIENT
----------------------------------------------------------------------------------------------------

local function getRemote(name: string): Instance
	local cached = remotes[name]
	if cached then
		return cached
	end
	local f = folder or ReplicatedStorage:WaitForChild(FOLDER_NAME)
	folder = f :: Folder
	local remote = (f :: Folder):WaitForChild(name)
	remotes[name] = remote
	return remote
end

function Net.Invoke(name: string, ...): (boolean, string?, any?)
	local remote = getRemote(name) :: RemoteFunction
	local results = table.pack(pcall(remote.InvokeServer, remote, ...))
	if not results[1] then
		return false, "Connection problem - please try again."
	end
	return table.unpack(results, 2, results.n)
end

function Net.On(name: string, callback: (...any) -> ())
	local remote = getRemote(name) :: RemoteEvent
	return remote.OnClientEvent:Connect(callback)
end

return Net
