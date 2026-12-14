--[[
	State (client)
	A read-only mirror of the player's save, kept in sync by the server
	(DataInit + DataChanged per top-level key). The client never changes it;
	every change is a request to the server.
]]

local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Net = require(Shared:WaitForChild("Net"))
local Signal = require(Shared:WaitForChild("Util"):WaitForChild("Signal"))
local Bonuses = require(Shared:WaitForChild("Logic"):WaitForChild("Bonuses"))

local State = {}

State.Data = nil :: any
State.Loaded = Signal.new() -- (data)
State.Changed = Signal.new() -- (key, value)
State.ServerState = {} :: any
State.ServerStateChanged = Signal.new()

local player = Players.LocalPlayer
local bonusCache, bonusTime = nil, 0

function State.IsLoaded(): boolean
	return State.Data ~= nil
end

-- Runs `callback(data)` now if loaded, otherwise once loaded
function State.OnLoaded(callback: (any) -> ())
	if State.Data then
		task.spawn(callback, State.Data)
	else
		State.Loaded:Once(callback)
	end
end

-- Calls `callback()` whenever one of `keys` changes (and once when loaded).
-- Several changes in the same frame result in one call, made in its own thread
-- (so callbacks may yield, e.g. to call the server).
function State.Watch(keys: { string }, callback: () -> ())
	local set = {}
	for _, key in keys do
		set[key] = true
	end
	local pending = false
	local function schedule()
		if pending then
			return
		end
		pending = true
		task.defer(function()
			pending = false
			callback()
		end)
	end
	State.OnLoaded(schedule)
	return State.Changed:Connect(function(key)
		if set[key] then
			schedule()
		end
	end)
end

-- Same bonus math the server uses (friends count comes from a server attribute)
function State.Bonus()
	if not State.Data then
		return nil
	end
	local now = os.clock()
	if bonusCache and now - bonusTime < 0.5 then
		return bonusCache
	end
	bonusCache = Bonuses.Compute(State.Data, {
		Friends = player:GetAttribute("FriendsOnline") or 0,
		Now = Workspace:GetServerTimeNow(),
		ServerBoosts = State.ServerBoosts(),
	})
	bonusTime = now
	return bonusCache
end

function State.ServerBoosts()
	local goal = State.ServerState.ServerGoal
	if goal and goal.BlessingUntil and goal.BlessingUntil > os.time() then
		return { { Stat = "Yield", Value = 0.25, Expires = goal.BlessingUntil, Name = goal.Name } }
	end
	return {}
end

function State.Start()
	Net.On("DataInit", function(data)
		local first = State.Data == nil
		State.Data = data
		bonusCache = nil
		if first then
			State.Loaded:Fire(data)
		end
		for key, value in data do
			State.Changed:Fire(key, value)
		end
	end)
	Net.On("DataChanged", function(key, value)
		if not State.Data then
			return
		end
		State.Data[key] = value
		bonusCache = nil
		State.Changed:Fire(key, value)
	end)
	Net.On("ServerState", function(serverState)
		State.ServerState = serverState
		bonusCache = nil
		State.ServerStateChanged:Fire(serverState)
	end)
	-- in case DataInit fired before this script was listening
	task.spawn(function()
		while not State.Data do
			local ok, _, data = Net.Invoke("RequestData")
			if ok and data and not State.Data then
				State.Data = data
				State.Loaded:Fire(data)
				break
			end
			task.wait(1)
		end
	end)
end

return State
