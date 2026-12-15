--[[
	Content
	The single registry of all game content. Every system reads content through
	this module, which builds fast lookup maps from the plain config tables,
	generates per-world side missions and validates cross references.

	Because everything is keyed by string ids and looked up here, adding a new
	world / creature / building / quest is a pure data change.
]]

local Config = script.Parent:WaitForChild("Config")

local Worlds = require(Config:WaitForChild("Worlds"))
local Resources = require(Config:WaitForChild("Resources"))
local Creatures = require(Config:WaitForChild("Creatures"))
local Rarity = require(Config:WaitForChild("Rarity"))
local Progression = require(Config:WaitForChild("Progression"))
local Island = require(Config:WaitForChild("Island"))
local Buildings = require(Config:WaitForChild("Buildings"))
local Quests = require(Config:WaitForChild("Quests"))
local Achievements = require(Config:WaitForChild("Achievements"))
local Ascension = require(Config:WaitForChild("Ascension"))
local Events = require(Config:WaitForChild("Events"))
local Npcs = require(Config:WaitForChild("Npcs"))
local Community = require(Config:WaitForChild("Community"))
local Sounds = require(Config:WaitForChild("Sounds"))

local Content = {}

Content.Rarity = Rarity
Content.Progression = Progression
Content.IslandConfig = Island
Content.BuildingConfig = Buildings
Content.QuestConfig = Quests
Content.AscensionConfig = Ascension
Content.EventConfig = Events
Content.CommunityConfig = Community
Content.Sounds = Sounds
Content.Npcs = Npcs

-- WORLDS ----------------------------------------------------------------------------------------
Content.Worlds = table.clone(Worlds)
table.sort(Content.Worlds, function(a, b)
	return a.Order < b.Order
end)
Content.World = {}
Content.StoryWorlds = {} -- non-event worlds in order
for _, world in Content.Worlds do
	if not world.Origin then
		-- Far-away grid for future worlds without an explicit position
		local index = world.Order
		world.Origin = Vector3.new(((index % 3) - 1) * 3200 + 6400, 120, (index // 3) * 3200 - 6400)
	end
	world.Artifacts = world.Artifacts or {}
	world.Mechanics = world.Mechanics or {}
	Content.World[world.Id] = world
	if not world.Event then
		table.insert(Content.StoryWorlds, world)
	end
end

-- Landmark zones every world gets (positions are chosen by the WorldBuilder)
Content.Zones = {}
Content.Zone = {}
for _, world in Content.Worlds do
	local zones = {}
	table.insert(zones, { Id = world.Id .. "_main", Name = world.Name, World = world.Id, Kind = "Main" })
	for i, name in world.Layout.Satellites do
		table.insert(zones, { Id = world.Id .. "_sat" .. i, Name = name, World = world.Id, Kind = "Satellite", Index = i })
	end
	table.insert(zones, { Id = world.Id .. "_cave", Name = world.Layout.Cave, World = world.Id, Kind = "Cave", Secret = true })
	table.insert(zones, { Id = world.Id .. "_secret", Name = world.Layout.SecretIsland, World = world.Id, Kind = "Secret", Secret = true })
	Content.Zones[world.Id] = zones
	for _, zone in zones do
		Content.Zone[zone.Id] = zone
	end
end

-- Artifacts
Content.Artifact = {}
for _, world in Content.Worlds do
	for index, artifact in world.Artifacts do
		artifact.World = world.Id
		artifact.Index = index
		Content.Artifact[artifact.Id] = artifact
	end
end

-- RESOURCES -------------------------------------------------------------------------------------
Content.Resources = Resources
Content.Resource = {}
Content.ResourcesByWorld = {}
for _, resource in Resources do
	if resource.Sellable == nil then
		resource.Sellable = true
	end
	Content.Resource[resource.Id] = resource
	Content.ResourcesByWorld[resource.World] = Content.ResourcesByWorld[resource.World] or {}
	table.insert(Content.ResourcesByWorld[resource.World], resource)
end

-- CREATURES -------------------------------------------------------------------------------------
Content.Creatures = Creatures
Content.Creature = {}
Content.CreaturesByWorld = {}
for _, creature in Creatures do
	creature.Size = creature.Size or 1
	Content.Creature[creature.Id] = creature
	Content.CreaturesByWorld[creature.World] = Content.CreaturesByWorld[creature.World] or {}
	table.insert(Content.CreaturesByWorld[creature.World], creature)
end
for _, list in Content.CreaturesByWorld do
	table.sort(list, function(a, b)
		return Rarity.Get(a.Rarity).Order < Rarity.Get(b.Rarity).Order
	end)
end
Content.TotalStoryCreatures = 0
for _, creature in Creatures do
	if not creature.Event then
		Content.TotalStoryCreatures += 1
	end
end

-- PROGRESSION -----------------------------------------------------------------------------------
Content.Tools = Progression.Tools
Content.Tool = {}
for _, tool in Progression.Tools do
	Content.Tool[tool.Tier] = tool
end
Content.MaxToolTier = #Progression.Tools

Content.Upgrades = Progression.Upgrades
Content.Upgrade = {}
for _, upgrade in Progression.Upgrades do
	Content.Upgrade[upgrade.Id] = upgrade
end

Content.Abilities = Progression.Abilities
Content.Ability = {}
for _, ability in Progression.Abilities do
	Content.Ability[ability.Id] = ability
end

Content.Talents = Ascension.Talents
Content.Talent = {}
for _, talent in Ascension.Talents do
	Content.Talent[talent.Id] = talent
end

-- ISLAND & BUILDINGS ----------------------------------------------------------------------------
Content.IslandLevels = Island.Levels
Content.IslandLevel = {}
for _, level in Island.Levels do
	Content.IslandLevel[level.Level] = level
end
Content.MaxIslandLevel = #Island.Levels
Content.IslandThemes = Island.Themes
Content.IslandTheme = {}
for _, theme in Island.Themes do
	Content.IslandTheme[theme.Id] = theme
end

Content.Buildings = Buildings.List
Content.Building = {}
for _, building in Buildings.List do
	Content.Building[building.Id] = building
end

-- QUESTS ----------------------------------------------------------------------------------------
Content.Quests = table.clone(Quests.List)
for _, world in Content.StoryWorlds do
	for _, template in Quests.WorldSideTemplates do
		local amount = template.Amount
		if amount == "Chests" then
			amount = world.Chests
		elseif amount == "Artifacts" then
			amount = #world.Artifacts
		elseif amount == "Zones" then
			amount = #Content.Zones[world.Id]
		end
		if type(amount) == "number" and amount > 0 then
			table.insert(Content.Quests, {
				Id = world.Id .. "_side_" .. template.Suffix,
				Kind = "Side",
				World = world.Id,
				Title = string.format(template.Title, world.Name),
				Description = string.format(template.Description, world.Name),
				Objectives = { { Type = template.Objective, Amount = amount, World = world.Id } },
				Rewards = { Crystals = template.Crystals, XP = 150 * world.Order * world.Order },
				Requires = { World = world.Id },
			})
		end
	end
end
Content.Quest = {}
Content.MainQuestsByWorld = {}
for _, quest in Content.Quests do
	Content.Quest[quest.Id] = quest
	if quest.Kind == "Main" then
		Content.MainQuestsByWorld[quest.World] = Content.MainQuestsByWorld[quest.World] or {}
		table.insert(Content.MainQuestsByWorld[quest.World], quest)
	end
end
Content.DailyTemplates = Quests.Daily
Content.WeeklyTemplates = Quests.Weekly
Content.DailyTemplate = {}
for _, t in Quests.Daily do
	Content.DailyTemplate[t.Id] = t
end
for _, t in Quests.Weekly do
	Content.DailyTemplate[t.Id] = t
end

-- ACHIEVEMENTS ----------------------------------------------------------------------------------
Content.Achievements = Achievements
Content.Achievement = {}
for _, achievement in Achievements do
	Content.Achievement[achievement.Id] = achievement
end

-- EVENTS ----------------------------------------------------------------------------------------
Content.Events = Events.List
Content.Event = {}
for _, event in Events.List do
	Content.Event[event.Id] = event
	for _, item in event.Shop do
		item.Event = event.Id
	end
	-- an event without a region or shop is only a placeholder: it is never
	-- announced or shown as running, so players never see an empty event
	local hasWorld = false
	for _, world in Content.Worlds do
		if world.Event == event.Id then
			hasWorld = true
		end
	end
	event.HasContent = hasWorld or #event.Shop > 0
end

-- Helpers ---------------------------------------------------------------------------------------
function Content.ExplorationTotal(worldId: string): number
	local world = Content.World[worldId]
	if not world then
		return 0
	end
	local total = #Content.Zones[worldId] + world.Chests + #world.Artifacts
	if world.Puzzle then
		total += 1
	end
	return total
end

-- How many of a world's exploration goals (landmarks, chests, artifacts, puzzle) a save has found
function Content.ExplorationFound(worldId: string, data): number
	local world = Content.World[worldId]
	if not world or not data then
		return 0
	end
	local exploration = data.Exploration
	local found = 0
	for _, zone in Content.Zones[worldId] do
		if exploration.Zones[zone.Id] then
			found += 1
		end
	end
	for i = 1, world.Chests do
		if exploration.Chests[worldId .. "_chest_" .. i] then
			found += 1
		end
	end
	for _, artifact in world.Artifacts do
		if exploration.Artifacts[artifact.Id] then
			found += 1
		end
	end
	if world.Puzzle and exploration.Puzzles[worldId] then
		found += 1
	end
	return found
end

function Content.IsEventActive(eventId: string, now: number?): boolean
	if Events.ForceActive[eventId] then
		return true
	end
	local event = Content.Event[eventId]
	if not event or not event.Start or not event.End or not event.HasContent then
		return false
	end
	local date = os.date("!*t", now or os.time())
	local today = date.month * 100 + date.day
	local startKey = event.Start.Month * 100 + event.Start.Day
	local endKey = event.End.Month * 100 + event.End.Day
	if startKey <= endKey then
		return today >= startKey and today <= endKey
	end
	-- wraps over new year
	return today >= startKey or today <= endKey
end

-- Unix time when a running event ends (end of its last day, UTC); nil if not running
function Content.EventEndsAt(eventId: string, now: number?): number?
	local event = Content.Event[eventId]
	local t = now or os.time()
	if not event or not event.End or Events.ForceActive[eventId] or not Content.IsEventActive(eventId, t) then
		return nil
	end
	local date = os.date("!*t", t)
	local year = date.year
	if date.month * 100 + date.day > event.End.Month * 100 + event.End.Day then
		year += 1 -- the event wraps over new year
	end
	return DateTime.fromUniversalTime(year, event.End.Month, event.End.Day, 23, 59, 59).UnixTimestamp
end

function Content.ActiveEvents(now: number?): { any }
	local active = {}
	for _, event in Content.Events do
		if Content.IsEventActive(event.Id, now) then
			table.insert(active, event)
		end
	end
	return active
end

-- Validates cross references. Returns a list of problems (empty = valid).
function Content.Validate(): { string }
	local problems = {}
	local function check(condition, message)
		if not condition then
			table.insert(problems, message)
		end
	end

	local seen = {}
	local function unique(kind, id)
		local key = kind .. ":" .. tostring(id)
		check(not seen[key], "duplicate " .. kind .. " id " .. tostring(id))
		seen[key] = true
	end

	for _, world in Content.Worlds do
		unique("world", world.Id)
		check(world.Layout and world.Layout.Satellites and #world.Layout.Satellites > 0, "world " .. world.Id .. " needs satellites")
		check(world.Theme ~= nil, "world " .. world.Id .. " needs a theme")
		if world.Npc then
			check(Npcs[world.Npc] ~= nil, "world " .. world.Id .. " npc missing: " .. world.Npc)
		end
		if world.Unlock and world.Unlock.Quest then
			check(Content.Quest[world.Unlock.Quest] ~= nil, "world " .. world.Id .. " unlock quest missing")
		end
		if world.Event then
			check(Content.Event[world.Event] ~= nil, "world " .. world.Id .. " event missing")
		end
		check((Content.ResourcesByWorld[world.Id] or {})[1] ~= nil, "world " .. world.Id .. " has no resources")
		for _, artifact in world.Artifacts do
			unique("artifact", artifact.Id)
		end
	end

	for _, resource in Content.Resources do
		unique("resource", resource.Id)
		check(Content.World[resource.World] ~= nil, "resource " .. resource.Id .. " has unknown world")
		check(type(resource.Value) == "number" and resource.Value >= 0, "resource " .. resource.Id .. " bad value")
	end

	for _, creature in Content.Creatures do
		unique("creature", creature.Id)
		check(Content.World[creature.World] ~= nil, "creature " .. creature.Id .. " unknown world")
		check(Rarity.Info[creature.Rarity] ~= nil, "creature " .. creature.Id .. " unknown rarity")
		check(creature.Offering and Content.Resource[creature.Offering.Resource] ~= nil, "creature " .. creature.Id .. " offering resource missing")
		local trait = creature.Trait
		check(trait ~= nil and type(trait.Value) == "number", "creature " .. creature.Id .. " trait invalid")
		if trait and (trait.Type == "Gather" or (trait.Type == "Yield" and trait.Target and not trait.Target:find(":") and trait.Target ~= "all")) then
			check(Content.Resource[trait.Target] ~= nil, "creature " .. creature.Id .. " trait target missing: " .. tostring(trait.Target))
		end
		if trait and trait.Type == "Yield" and trait.Target and trait.Target:sub(1, 6) == "world:" then
			check(Content.World[trait.Target:sub(7)] ~= nil, "creature " .. creature.Id .. " trait world missing")
		end
		check(creature.Spawn and creature.Spawn.Type ~= nil, "creature " .. creature.Id .. " spawn missing")
	end

	for _, tool in Content.Tools do
		for resourceId in (tool.Cost.Resources or {}) do
			check(Content.Resource[resourceId] ~= nil, "tool " .. tool.Name .. " recipe resource missing " .. resourceId)
		end
	end

	for _, level in Content.IslandLevels do
		for resourceId in (level.Cost and level.Cost.Resources or {}) do
			check(Content.Resource[resourceId] ~= nil, "island level " .. level.Level .. " resource missing " .. resourceId)
		end
		if level.Requires and level.Requires.World then
			check(Content.World[level.Requires.World] ~= nil, "island level world missing")
		end
	end

	for _, building in Content.Buildings do
		unique("building", building.Id)
		for resourceId in (building.Cost.Resources or {}) do
			check(Content.Resource[resourceId] ~= nil, "building " .. building.Id .. " cost resource missing " .. resourceId)
		end
		if building.Produces and building.Produces.Resource then
			check(Content.Resource[building.Produces.Resource] ~= nil, "building " .. building.Id .. " produces unknown resource")
		end
		if building.Requires and building.Requires.World then
			check(Content.World[building.Requires.World] ~= nil, "building " .. building.Id .. " requires unknown world")
		end
	end

	for _, quest in Content.Quests do
		unique("quest", quest.Id)
		if quest.Requires and quest.Requires.Quest then
			check(Content.Quest[quest.Requires.Quest] ~= nil, "quest " .. quest.Id .. " requires missing quest " .. quest.Requires.Quest)
		end
		if quest.Rewards and quest.Rewards.Ability then
			check(Content.Ability[quest.Rewards.Ability] ~= nil, "quest " .. quest.Id .. " ability missing")
		end
		if quest.Npc then
			check(Npcs[quest.Npc] ~= nil, "quest " .. quest.Id .. " npc missing")
		end
		for _, objective in quest.Objectives do
			check(type(objective.Amount) == "number" and objective.Amount > 0, "quest " .. quest.Id .. " objective amount invalid")
			if objective.Type == "Harvest" and objective.Target then
				check(Content.Resource[objective.Target] ~= nil, "quest " .. quest.Id .. " harvest target missing")
			elseif objective.Type == "Build" and objective.Target then
				check(Content.Building[objective.Target] ~= nil, "quest " .. quest.Id .. " build target missing")
			elseif objective.Type == "Discover" and objective.Target then
				check(Content.Zone[objective.Target] ~= nil, "quest " .. quest.Id .. " zone missing " .. objective.Target)
			elseif objective.Type == "TalkTo" then
				check(Npcs[objective.Target] ~= nil, "quest " .. quest.Id .. " talk target missing")
			end
		end
	end

	for _, ability in Content.Abilities do
		if ability.Unlock.Quest then
			check(Content.Quest[ability.Unlock.Quest] ~= nil, "ability " .. ability.Id .. " quest missing")
		end
	end

	for _, event in Content.Events do
		unique("event", event.Id)
		if event.Currency then
			check(Content.Resource[event.Currency] ~= nil, "event " .. event.Id .. " currency missing")
		end
	end

	for npcId, npc in Npcs do
		check(npc.Lines and #npc.Lines > 0, "npc " .. npcId .. " has no lines")
	end

	return problems
end

return Content
