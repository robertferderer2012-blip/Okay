--[[
	CommunityService
	Shared goals that make other players allies:

	* Weekly community challenge (all servers): contributions are batched and
	  added to one DataStore counter. Everyone who helped (MinContribution)
	  can claim each milestone reward once it is reached.
	* Seasonal event challenge (e.g. light the Great Tree) works the same way.
	* Server goal: everyone in this server harvests together; reaching the goal
	  gives the whole server a short "Sky Blessing" boost. No one is ever
	  punished for not taking part.
]]

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Content = require(Shared:WaitForChild("Content"))
local Net = require(Shared:WaitForChild("Net"))
local Formulas = require(Shared:WaitForChild("Logic"):WaitForChild("Formulas"))

local Server = script.Parent.Parent
local GameEvents = require(Server:WaitForChild("GameEvents"))
local Notify = require(Server:WaitForChild("Notify"))

local CommunityService = {}
local Services
local Config = Content.CommunityConfig

type Challenge = {
	Key: string,
	Name: string,
	Description: string,
	Stat: string,
	Goal: number,
	Milestones: { number },
	Rewards: { any },
	MinContribution: number,
	EndsAt: number,
	Event: string?,
}

local store: DataStore? = nil
local totals: { [string]: number } = {} -- last known global totals
local pendingAdd: { [string]: number } = {} -- not yet flushed
local serverProgress = 0
local blessingUntil = 0

function CommunityService:Init(services)
	Services = services
end

----------------------------------------------------------------------------------------------------
-- Active challenges
----------------------------------------------------------------------------------------------------

local function eventYear(event, now: number): number
	local date = os.date("!*t", now)
	if event.Start.Month > event.End.Month and date.month <= event.End.Month then
		return date.year - 1
	end
	return date.year
end

function CommunityService:ActiveChallenges(): { Challenge }
	local now = os.time()
	local list = {}
	local week = Formulas.WeekNumber(now)
	local weekly = Config.Weekly[(week % #Config.Weekly) + 1]
	table.insert(list, {
		Key = "week" .. week .. "_" .. weekly.Id,
		Name = weekly.Name,
		Description = weekly.Description,
		Stat = weekly.Stat,
		Goal = weekly.Goal,
		Milestones = Config.Milestones,
		Rewards = Config.MilestoneRewards,
		MinContribution = weekly.MinContribution,
		EndsAt = now + Formulas.SecondsUntilNextWeek(now),
	})
	for _, event in Content.ActiveEvents(now) do
		local community = event.Community
		if community then
			table.insert(list, {
				Key = "event_" .. event.Id .. "_" .. eventYear(event, now),
				Name = community.Name,
				Description = event.Description,
				Stat = community.Stat,
				Goal = community.Goal,
				Milestones = community.Milestones,
				Rewards = community.Rewards,
				MinContribution = community.MinContribution,
				EndsAt = 0,
				Event = event.Id,
			})
		end
	end
	return list
end

local function statMatches(stat: string, eventType: string, _payload): boolean
	if stat == eventType then
		return true
	end
	if stat == "Offer" and eventType == "Befriend" then
		return true
	end
	if stat == "Build" and eventType == "UpgradeBuilding" then
		return true
	end
	return false
end

----------------------------------------------------------------------------------------------------
-- Persistence
----------------------------------------------------------------------------------------------------

local function flush()
	for key, amount in table.clone(pendingAdd) do
		pendingAdd[key] = nil
		if store then
			local ok, result = pcall(function()
				return (store :: DataStore):UpdateAsync(key, function(old)
					return (tonumber(old) or 0) + amount
				end)
			end)
			if ok then
				totals[key] = tonumber(result) or totals[key]
			else
				-- try again next flush
				pendingAdd[key] = (pendingAdd[key] or 0) + amount
				warn("[CommunityService] flush failed: " .. tostring(result))
			end
		else
			totals[key] = (totals[key] or 0) + amount
		end
	end
	-- refresh totals for challenges nobody here contributed to recently
	if store then
		for _, challenge in CommunityService:ActiveChallenges() do
			if totals[challenge.Key] == nil then
				local ok, value = pcall(function()
					return (store :: DataStore):GetAsync(challenge.Key)
				end)
				if ok then
					totals[challenge.Key] = tonumber(value) or 0
				end
			end
		end
	end
end

function CommunityService:Total(key: string): number
	return (totals[key] or 0) + (pendingAdd[key] or 0)
end

----------------------------------------------------------------------------------------------------
-- Contributions
----------------------------------------------------------------------------------------------------

local function broadcastServerState()
	local goal = Config.ServerGoal.Base + Config.ServerGoal.PerPlayer * #Players:GetPlayers()
	local events = {}
	for _, event in Content.ActiveEvents() do
		table.insert(events, { Id = event.Id, Name = event.Name, Icon = event.Icon, World = event.World })
	end
	Net.FireAll("ServerState", {
		ServerGoal = { Progress = serverProgress, Goal = goal, Name = Config.ServerGoal.Name, BlessingUntil = blessingUntil },
		Events = events,
	})
end

local function onEvent(player: Player, eventType: string, payload)
	local data = Services.DataService:Get(player)
	if not data then
		return
	end
	local amount = payload.Amount or 1
	if eventType == "Befriend" or eventType == "UpgradeBuilding" or eventType == "Build" or eventType == "Anomaly" then
		amount = 1
	end
	local active = CommunityService:ActiveChallenges()
	for _, challenge in active do
		if statMatches(challenge.Stat, eventType, payload) then
			local entry = data.Community[challenge.Key]
			if not entry then
				entry = { Contributed = 0, Claimed = {} }
				data.Community[challenge.Key] = entry
				-- ended challenges can no longer be claimed: drop them to keep saves small
				for key in table.clone(data.Community) do
					local isActive = false
					for _, c in active do
						if c.Key == key then
							isActive = true
						end
					end
					if not isActive then
						data.Community[key] = nil
					end
				end
			end
			entry.Contributed += amount
			pendingAdd[challenge.Key] = (pendingAdd[challenge.Key] or 0) + amount
			Services.DataService:Changed(player, "Community")
		end
	end
	if eventType == Config.ServerGoal.Stat then
		serverProgress += amount
		local goal = Config.ServerGoal.Base + Config.ServerGoal.PerPlayer * #Players:GetPlayers()
		if serverProgress >= goal then
			serverProgress = 0
			local boost = Config.ServerGoal.Boost
			blessingUntil = os.time() + boost.Duration
			Services.BonusService:AddServerBoost({ Stat = boost.Stat, Value = boost.Value, Expires = blessingUntil, Name = Config.ServerGoal.Name })
			Notify.Announce(string.format("✨ The server reached its goal! %s: +%d%% %s for everyone for %d minutes!", Config.ServerGoal.Name, math.floor(boost.Value * 100), boost.Stat, boost.Duration // 60), Color3.fromRGB(160, 230, 255))
			Notify.EffectAll("Blessing", { Until = Workspace:GetServerTimeNow() + boost.Duration })
			broadcastServerState()
		end
	end
end

----------------------------------------------------------------------------------------------------

function CommunityService:Start()
	if not Services.DataService:IsMock() then
		local ok, result = pcall(function()
			return DataStoreService:GetDataStore("CloudboundCommunity_v1")
		end)
		if ok then
			store = result
		end
	end

	GameEvents.Connect(onEvent)

	task.spawn(function()
		while true do
			task.wait(Config.FlushInterval)
			flush()
		end
	end)
	task.spawn(function()
		flush()
		while true do
			broadcastServerState()
			task.wait(5)
		end
	end)
	game:BindToClose(function()
		pcall(flush)
	end)
	Players.PlayerAdded:Connect(function()
		task.defer(broadcastServerState)
	end)

	Net.Handle("GetCommunity", function(player)
		local data = Services.DataService:Get(player)
		local list = {}
		for _, challenge in self:ActiveChallenges() do
			local entry = data.Community[challenge.Key]
			table.insert(list, {
				Key = challenge.Key,
				Name = challenge.Name,
				Description = challenge.Description,
				Goal = challenge.Goal,
				Total = self:Total(challenge.Key),
				Milestones = challenge.Milestones,
				Rewards = challenge.Rewards,
				MinContribution = challenge.MinContribution,
				Contributed = entry and entry.Contributed or 0,
				Claimed = entry and entry.Claimed or {},
				EndsAt = challenge.EndsAt,
				Event = challenge.Event,
			})
		end
		return true, nil, list
	end, { Rate = 1, Burst = 3 })

	Net.Handle("ClaimCommunity", function(player, key: string, index: number)
		local data = Services.DataService:Get(player)
		local challenge = nil
		for _, c in self:ActiveChallenges() do
			if c.Key == key then
				challenge = c
			end
		end
		if not challenge then
			return false, "That challenge has ended"
		end
		local milestone = challenge.Milestones[index]
		if not milestone then
			return false, "Unknown milestone"
		end
		local entry = data.Community[key]
		if not entry or entry.Contributed < challenge.MinContribution then
			return false, string.format("Contribute at least %d to claim rewards", challenge.MinContribution)
		end
		if entry.Claimed[tostring(index)] then
			return false, "Already claimed"
		end
		if self:Total(key) < challenge.Goal * milestone then
			return false, "The community hasn't reached this milestone yet"
		end
		entry.Claimed[tostring(index)] = true
		Services.DataService:Changed(player, "Community")
		local lines = Services.EconomyService:Grant(player, challenge.Rewards[index])
		return true, "Community reward: " .. table.concat(lines, "  "), lines
	end, { Args = { "string", "integer" }, Rate = 2, Burst = 4 })
end

return CommunityService
