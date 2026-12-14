--[[
	QuestService
	Story quests, world side missions, daily and weekly missions.

	* quests start automatically when their requirements are met
	* progress comes from GameEvents (harvest, befriend, build...) or is read
	  straight from the save for "state" objectives (level, island level...)
	* rewards are claimed explicitly (Quests panel or the quest giver's dialog)
	* daily / weekly missions are the same for everyone on a given day/week,
	  so friends can work on them together; rewards scale with your progress.
	  Missing a day costs nothing - there are no streaks to lose.
]]

local Players = game:GetService("Players")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Content = require(Shared:WaitForChild("Content"))
local Net = require(Shared:WaitForChild("Net"))
local Formulas = require(Shared:WaitForChild("Logic"):WaitForChild("Formulas"))
local QuestLogic = require(Shared:WaitForChild("Logic"):WaitForChild("QuestLogic"))

local Server = script.Parent.Parent
local GameEvents = require(Server:WaitForChild("GameEvents"))
local Notify = require(Server:WaitForChild("Notify"))

local QuestService = {}
local Services
local QuestConfig = Content.QuestConfig

function QuestService:Init(services)
	Services = services
end

local function getData(player: Player)
	return Services.DataService:Get(player)
end

local function changed(player: Player)
	Services.DataService:Changed(player, "Quests")
end

----------------------------------------------------------------------------------------------------
-- Story & side quests
----------------------------------------------------------------------------------------------------

-- Starts every quest whose requirements are now met
function QuestService:Refresh(player: Player)
	local data = getData(player)
	if not data then
		return
	end
	local started = {}
	for _, quest in Content.Quests do
		if not data.Quests.Done[quest.Id] and not data.Quests.Active[quest.Id] and QuestLogic.RequirementsMet(quest, data) then
			data.Quests.Active[quest.Id] = { P = table.create(#quest.Objectives, 0) }
			table.insert(started, quest)
		end
	end
	-- drop active entries for quests that were removed from the game
	for questId in data.Quests.Active do
		if not Content.Quest[questId] then
			data.Quests.Active[questId] = nil
		end
	end
	if #started > 0 then
		changed(player)
		for _, quest in started do
			if quest.Kind == "Main" then
				Notify.Send(player, "📜 New story quest: " .. quest.Title, "Quest", { QuestId = quest.Id })
				if data.Quests.Tracked == "" or not data.Quests.Active[data.Quests.Tracked] then
					data.Quests.Tracked = quest.Id
				end
			end
		end
	end
	if data.Quests.Tracked ~= "" and not data.Quests.Active[data.Quests.Tracked] then
		data.Quests.Tracked = ""
		for _, quest in Content.Quests do
			if quest.Kind == "Main" and data.Quests.Active[quest.Id] then
				data.Quests.Tracked = quest.Id
				break
			end
		end
		changed(player)
	end
end

function QuestService:IsComplete(data, questId: string): boolean
	local quest = Content.Quest[questId]
	local entry = data.Quests.Active[questId]
	return quest ~= nil and entry ~= nil and QuestLogic.IsComplete(quest.Objectives, entry.P, data)
end

function QuestService:Claim(player: Player, questId: string): (boolean, string?, any)
	local data = getData(player)
	local quest = Content.Quest[questId]
	if not quest or not data.Quests.Active[questId] then
		return false, "That quest is not active"
	end
	if not self:IsComplete(data, questId) then
		return false, "Finish all objectives first"
	end
	data.Quests.Active[questId] = nil
	data.Quests.Done[questId] = true
	data.Stats.QuestsCompleted += 1
	changed(player)
	Services.DataService:Changed(player, "Stats")
	-- replayed story quests (after Sky Ascension) pay more coins and XP
	local rewards = quest.Rewards
	local rank = data.Ascension.Rank
	if rank > 0 and quest.Kind == "Main" then
		rewards = table.clone(quest.Rewards)
		local boost = 1 + rank * Content.AscensionConfig.RewardBoostPerRank
		rewards.Coins = rewards.Coins and math.floor(rewards.Coins * boost)
		rewards.XP = rewards.XP and math.floor(rewards.XP * boost)
	end
	local lines = Services.EconomyService:Grant(player, rewards, true)
	Notify.Effect(player, "QuestComplete", { QuestId = questId, Lines = lines })
	GameEvents.Fire(player, "QuestComplete", { Target = questId, Kind = quest.Kind })
	self:Refresh(player)
	return true, "Quest complete: " .. quest.Title, lines
end

-- The quest an NPC currently has for this player (active first, then the next one)
function QuestService:NpcQuest(player: Player, npcId: string)
	local data = getData(player)
	if not data then
		return nil
	end
	for _, quest in Content.Quests do
		if quest.Npc == npcId and data.Quests.Active[quest.Id] then
			local entry = data.Quests.Active[quest.Id]
			local objectives = {}
			for i, objective in quest.Objectives do
				table.insert(objectives, {
					Text = QuestLogic.Describe(objective),
					Progress = QuestLogic.ObjectiveProgress(objective, entry.P[i], data),
					Amount = objective.Amount,
				})
			end
			return {
				Id = quest.Id,
				Title = quest.Title,
				Description = quest.Description,
				Objectives = objectives,
				Complete = self:IsComplete(data, quest.Id),
			}
		end
	end
	return nil
end

----------------------------------------------------------------------------------------------------
-- Daily & weekly missions
----------------------------------------------------------------------------------------------------

local function resolveAmount(value, data): number
	if type(value) == "number" then
		return value
	end
	local scale = Formulas.RewardScale(data)
	if value == "$sell" then
		return math.max(100, math.floor(300 * scale / 50 + 0.5) * 50)
	elseif value == "$xp" then
		return math.max(100, math.floor(Formulas.XPToNext(data.Level) * 0.6 / 10 + 0.5) * 10)
	elseif value == "$weeklycoins" then
		return math.max(1000, math.floor(5000 * scale / 100 + 0.5) * 100)
	end
	return 1
end

local function makeMission(template, data)
	local objective = table.clone(template.Objective)
	objective.Amount = resolveAmount(objective.Amount, data)
	if objective.World == "$highest" then
		objective.World = Formulas.HighestWorld(data).Id
	end
	local scale = Formulas.RewardScale(data)
	local xpScale = 1 + data.Level / 5
	return {
		Id = template.Id,
		Title = template.Title,
		Objective = objective,
		P = 0,
		Claimed = false,
		Rewards = {
			Coins = math.floor((template.Coins or 0) * scale),
			Crystals = template.Crystals or 0,
			XP = math.floor((template.XP or 0) * xpScale),
		},
	}
end

function QuestService:RefreshMissions(player: Player)
	local data = getData(player)
	if not data then
		return
	end
	local now = os.time()
	local day = Formulas.DayNumber(now)
	local week = Formulas.WeekNumber(now)
	local dirty = false
	if data.Quests.Daily.Day ~= day then
		local list = {}
		for _, template in QuestLogic.PickTemplates(Content.DailyTemplates, QuestConfig.DailyCount, day * 31 + 7) do
			table.insert(list, makeMission(template, data))
		end
		data.Quests.Daily = { Day = day, List = list }
		dirty = true
	end
	if data.Quests.Weekly.Week ~= week then
		local list = {}
		for _, template in QuestLogic.PickTemplates(Content.WeeklyTemplates, QuestConfig.WeeklyCount, week * 53 + 3) do
			table.insert(list, makeMission(template, data))
		end
		data.Quests.Weekly = { Week = week, List = list }
		dirty = true
	end
	if dirty then
		changed(player)
	end
end

function QuestService:ClaimMission(player: Player, kind: string, index: number): (boolean, string?, any)
	local data = getData(player)
	self:RefreshMissions(player)
	local container = if kind == "Daily" then data.Quests.Daily elseif kind == "Weekly" then data.Quests.Weekly else nil
	local mission = container and container.List[index]
	if not mission then
		return false, "Mission not found"
	end
	if mission.Claimed then
		return false, "Already claimed"
	end
	if mission.P < mission.Objective.Amount then
		return false, "Not finished yet"
	end
	mission.Claimed = true
	data.Stats.QuestsCompleted += 1
	changed(player)
	Services.DataService:Changed(player, "Stats")
	local lines = Services.EconomyService:Grant(player, mission.Rewards, true)
	Notify.Effect(player, "QuestComplete", { Mission = mission.Id, Lines = lines })
	if kind == "Daily" then
		GameEvents.Fire(player, "DailyComplete", { Target = mission.Id })
	end
	return true, mission.Title .. " complete!", lines
end

----------------------------------------------------------------------------------------------------
-- Progress
----------------------------------------------------------------------------------------------------

local function onEvent(player: Player, eventType: string, payload)
	local data = getData(player)
	if not data then
		return
	end
	local dirty = false
	for questId, entry in data.Quests.Active do
		local quest = Content.Quest[questId]
		if quest then
			local wasComplete = QuestLogic.IsComplete(quest.Objectives, entry.P, data)
			for i, objective in quest.Objectives do
				if not QuestLogic.IsStateType(objective) then
					local add = QuestLogic.Advance(objective, eventType, payload)
					if add > 0 and (entry.P[i] or 0) < objective.Amount then
						entry.P[i] = math.min(objective.Amount, (entry.P[i] or 0) + add)
						dirty = true
					end
				end
			end
			if not wasComplete and QuestLogic.IsComplete(quest.Objectives, entry.P, data) then
				dirty = true
				Notify.Send(player, "✅ Quest ready to claim: " .. quest.Title, "Quest", { QuestId = questId, Sound = "Discover" })
			end
		end
	end
	for _, container in { data.Quests.Daily, data.Quests.Weekly } do
		for _, mission in container.List do
			if not mission.Claimed and mission.P < mission.Objective.Amount then
				local add = QuestLogic.Advance(mission.Objective, eventType, payload)
				if add > 0 then
					mission.P = math.min(mission.Objective.Amount, mission.P + add)
					dirty = true
					if mission.P >= mission.Objective.Amount then
						Notify.Send(player, "✅ Mission ready to claim: " .. mission.Title, "Quest", { Sound = "Discover" })
					end
				end
			end
		end
	end
	if dirty then
		changed(player)
	end
	-- events that can unlock new quests
	if eventType == "UnlockWorld" or eventType == "QuestComplete" or eventType == "LevelUp" then
		QuestService:Refresh(player)
	end
	-- state objectives (level, island level...) may have just been completed
	if eventType == "LevelUp" or eventType == "IslandLevel" or eventType == "ToolTier" or eventType == "Befriend" or eventType == "UnlockWorld" then
		for questId, entry in data.Quests.Active do
			local quest = Content.Quest[questId]
			if quest and entry.Notified ~= true and QuestLogic.IsComplete(quest.Objectives, entry.P, data) then
				entry.Notified = true
				Notify.Send(player, "✅ Quest ready to claim: " .. quest.Title, "Quest", { QuestId = questId, Throttle = "ready" .. questId, ThrottleTime = 60 })
				changed(player)
			end
		end
	end
end

----------------------------------------------------------------------------------------------------

function QuestService:Start()
	GameEvents.Connect(onEvent)

	Services.DataService.Loaded:Connect(function(player)
		self:Refresh(player)
		self:RefreshMissions(player)
	end)

	-- roll over daily / weekly missions for players who stay online past midnight (UTC)
	task.spawn(function()
		while true do
			task.wait(30)
			for _, player in Players:GetPlayers() do
				if Services.DataService:IsLoaded(player) then
					self:RefreshMissions(player)
				end
			end
		end
	end)

	Net.Handle("ClaimQuest", function(player, questId: string)
		return self:Claim(player, questId)
	end, { Args = { "string" }, Rate = 2, Burst = 4 })

	Net.Handle("ClaimMission", function(player, kind: string, index: number)
		return self:ClaimMission(player, kind, index)
	end, { Args = { "string", "integer" }, Rate = 2, Burst = 4 })

	Net.Handle("TrackQuest", function(player, questId: string)
		local data = getData(player)
		if questId ~= "" and not data.Quests.Active[questId] then
			return false, "That quest is not active"
		end
		data.Quests.Tracked = questId
		changed(player)
		return true
	end, { Args = { "string" }, Rate = 3, Burst = 6 })
end

return QuestService
