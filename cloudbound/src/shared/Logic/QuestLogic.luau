--[[
	QuestLogic
	Pure objective matching shared by quests, dailies, weeklies and the UI.

	Events are fired on the server as (eventType, payload) where payload can
	contain Target, World, Rarity, Amount, New. Objectives declare Type plus
	optional Target / World / Rarity filters.
]]

local Content = require(script.Parent.Parent:WaitForChild("Content"))
local Format = require(script.Parent.Parent:WaitForChild("Util"):WaitForChild("Format"))
local Formulas = require(script.Parent:WaitForChild("Formulas"))

local QuestLogic = {}

-- Objectives whose progress is read from the save instead of counted from events
QuestLogic.StateTypes = {
	ReachLevel = true,
	IslandLevel = true,
	ToolTier = true,
	UnlockWorld = true,
	OwnCreatures = true,
}

-- Event types that also count for a differently named objective
local ALIASES = {
	Befriend = { "Offer" }, -- befriending a new creature is also an offering
}

-- How much an event advances an objective (0 if it does not match)
function QuestLogic.Advance(objective, eventType: string, payload): number
	local matches = objective.Type == eventType
	if not matches then
		local aliases = ALIASES[eventType]
		if aliases and table.find(aliases, objective.Type) then
			matches = true
		end
	end
	if not matches then
		return 0
	end
	payload = payload or {}
	if objective.Type == "Befriend" and payload.New == false then
		return 0 -- only brand-new friends count for Befriend
	end
	if objective.Target and objective.Target ~= payload.Target then
		return 0
	end
	if objective.World and objective.World ~= payload.World then
		return 0
	end
	if objective.Rarity and objective.Rarity ~= payload.Rarity then
		return 0
	end
	return payload.Amount or 1
end

-- Current value of a state objective
function QuestLogic.StateValue(objective, data): number
	local t = objective.Type
	if t == "ReachLevel" then
		return data.Level
	elseif t == "IslandLevel" then
		return data.Island.Level
	elseif t == "ToolTier" then
		return data.ToolTier
	elseif t == "UnlockWorld" then
		return if data.Worlds[objective.Target] then 1 else 0
	elseif t == "OwnCreatures" then
		local count = 0
		for creatureId in data.Discovered do
			local creature = Content.Creature[creatureId]
			if creature and (not objective.World or creature.World == objective.World) then
				count += 1
			end
		end
		return count
	end
	return 0
end

function QuestLogic.IsStateType(objective): boolean
	return QuestLogic.StateTypes[objective.Type] == true
end

function QuestLogic.ObjectiveProgress(objective, stored: number?, data): number
	if QuestLogic.IsStateType(objective) then
		return math.min(QuestLogic.StateValue(objective, data), objective.Amount)
	end
	return math.min(stored or 0, objective.Amount)
end

function QuestLogic.IsComplete(objectives, progress, data): boolean
	for i, objective in objectives do
		if QuestLogic.ObjectiveProgress(objective, progress and progress[i], data) < objective.Amount then
			return false
		end
	end
	return true
end

local function nameOf(map, id, fallback)
	local entry = map[id]
	return entry and entry.Name or fallback or tostring(id)
end

-- Human readable objective text
function QuestLogic.Describe(objective): string
	local t = objective.Type
	local amount = objective.Amount
	local amountText = Format.Abbreviate(amount)
	local worldName = objective.World and nameOf(Content.World, objective.World) or nil
	local inWorld = if worldName then " in " .. worldName else ""

	if t == "Harvest" then
		if objective.Target then
			return string.format("Harvest %s %s", amountText, nameOf(Content.Resource, objective.Target))
		end
		return string.format("Harvest %s resources%s", amountText, inWorld)
	elseif t == "Collect" then
		return string.format("Collect %s %s", amountText, objective.Target and nameOf(Content.Resource, objective.Target) or "resources")
	elseif t == "Sell" then
		return string.format("Earn %s coins by selling", amountText)
	elseif t == "EarnCoins" then
		return string.format("Earn %s coins", amountText)
	elseif t == "Befriend" then
		if objective.Target then
			return string.format("Befriend %s", nameOf(Content.Creature, objective.Target))
		end
		return string.format("Befriend %s new creature%s%s", amountText, amount == 1 and "" or "s", inWorld)
	elseif t == "Offer" then
		return string.format("Offer gifts to %s creatures%s", amountText, inWorld)
	elseif t == "OpenChest" then
		return string.format("Open %s treasure chest%s%s", amountText, amount == 1 and "" or "s", inWorld)
	elseif t == "FindArtifact" then
		return string.format("Find %s artifact%s%s", amountText, amount == 1 and "" or "s", inWorld)
	elseif t == "Discover" then
		if objective.Target then
			return string.format("Discover %s", nameOf(Content.Zone, objective.Target))
		end
		return string.format("Discover %s landmark%s%s", amountText, amount == 1 and "" or "s", inWorld)
	elseif t == "SolvePuzzle" then
		local world = objective.World and Content.World[objective.World]
		if world and world.Puzzle then
			return "Solve the " .. world.Puzzle.Name
		end
		return "Solve a world puzzle"
	elseif t == "Build" then
		if objective.Target then
			return string.format("Build a %s", nameOf(Content.Building, objective.Target))
		end
		return string.format("Place %s buildings", amountText)
	elseif t == "UpgradeBuilding" then
		return string.format("Upgrade generators %s times", amountText)
	elseif t == "CollectProduction" then
		return string.format("Collect island production %s times", amountText)
	elseif t == "TalkTo" then
		local npc = Content.Npcs[objective.Target]
		return "Talk to " .. (npc and npc.Name or "someone")
	elseif t == "Anomaly" then
		return string.format("Catch %s Sky Anomal%s", amountText, amount == 1 and "y" or "ies")
	elseif t == "Wish" then
		return "Make a wish at the Wish Fountain"
	elseif t == "VisitIsland" then
		return string.format("Visit %s player island%s", amountText, amount == 1 and "" or "s")
	elseif t == "LikeIsland" then
		return string.format("Like %s island%s", amountText, amount == 1 and "" or "s")
	elseif t == "Trade" then
		return string.format("Complete %s trade%s", amountText, amount == 1 and "" or "s")
	elseif t == "EarnXP" then
		return string.format("Earn %s XP", amountText)
	elseif t == "DailyComplete" then
		return string.format("Complete %s daily missions", amountText)
	elseif t == "Trial" then
		return "Finish a Sky Trial"
	elseif t == "ReachLevel" then
		return string.format("Reach level %d", amount)
	elseif t == "IslandLevel" then
		return string.format("Expand your island to level %d", amount)
	elseif t == "ToolTier" then
		local tool = Content.Tool[amount]
		return "Forge the " .. (tool and tool.Name or ("tier " .. amount .. " gatherer"))
	elseif t == "UnlockWorld" then
		return "Unlock " .. nameOf(Content.World, objective.Target)
	elseif t == "OwnCreatures" then
		return string.format("Befriend %s creatures%s", amountText, inWorld)
	end
	return t
end

-- Is a main/side quest available for this save?
function QuestLogic.RequirementsMet(quest, data): boolean
	local req = quest.Requires
	if not req then
		return true
	end
	if req.Quest and not data.Quests.Done[req.Quest] then
		return false
	end
	if req.World and not data.Worlds[req.World] then
		return false
	end
	return true
end

-- Deterministic pick of `count` templates for a seed (no randomness the player can pay to reroll)
function QuestLogic.PickTemplates(templates, count: number, seed: number)
	local rng = Random.new(seed)
	local indices = {}
	for i = 1, #templates do
		indices[i] = i
	end
	for i = #indices, 2, -1 do
		local j = rng:NextInteger(1, i)
		indices[i], indices[j] = indices[j], indices[i]
	end
	local picked = {}
	for i = 1, math.min(count, #indices) do
		table.insert(picked, templates[indices[i]])
	end
	return picked
end

-- Mission templates may use placeholders that scale with the player:
--   Amount "$sell" / "$xp" / "$weeklycoins", World "$highest"
function QuestLogic.ResolveAmount(value, data): number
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

-- A concrete daily/weekly mission for this save, built from a template
function QuestLogic.MakeMission(template, data)
	local objective = table.clone(template.Objective)
	objective.Amount = QuestLogic.ResolveAmount(objective.Amount, data)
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

return QuestLogic
