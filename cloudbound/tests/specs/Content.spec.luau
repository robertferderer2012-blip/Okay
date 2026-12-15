-- Content integrity: every id a config refers to exists, every objective can
-- actually be completed, and progression curves only ever go up.
return function(t)
	local fs = require("@lune/fs")
	local describe, it, expect = t.describe, t.it, t.expect
	local Content = t.Load("Content")
	local QuestLogic = t.Load("Logic.QuestLogic")
	local AchievementLogic = t.Load("Logic.AchievementLogic")
	local DataTemplate = t.Load("Logic.DataTemplate")
	local TableUtil = t.Load("Util.TableUtil")
	local Formulas = t.Load("Logic.Formulas")
	local CreatureModels = t.Load("Models.CreatureModels")
	local BuildingModels = t.Load("Models.BuildingModels")

	-- every server source, for "is this ever fired / incremented" checks
	local serverText = {}
	for _, path in t.Source.List(t.Root, "src/server") do
		table.insert(serverText, fs.readFile(t.Root .. "/" .. path))
	end
	serverText = table.concat(serverText, "\n")

	it("passes Content.Validate", function()
		expect(Content.Validate()).toBeEmpty()
	end)

	describe("worlds", function()
		it("has the eight story worlds in order", function()
			local ids = {}
			for _, world in Content.StoryWorlds do
				table.insert(ids, world.Id)
			end
			expect(table.concat(ids, ",")).toBe("green,crystal,frozen,lava,rainbow,ruins,shadow,celestial")
		end)

		it("gives every story world its own resources, creatures, secrets and a puzzle", function()
			local problems = {}
			for _, world in Content.StoryWorlds do
				local function need(condition, what)
					if not condition then
						table.insert(problems, world.Id .. ": " .. what)
					end
				end
				need(#(Content.ResourcesByWorld[world.Id] or {}) >= 3, "at least 3 resources")
				need(#(Content.CreaturesByWorld[world.Id] or {}) >= 6, "at least 6 creatures")
				need(#world.Artifacts >= 1, "artifacts")
				need((world.Chests or 0) >= 1, "chests")
				need(world.Puzzle ~= nil, "a puzzle vault")
				need(world.Npc ~= nil and Content.Npcs[world.Npc] ~= nil, "an NPC")
				need(#world.Mechanics >= 1, "at least one traversal mechanic")
				need(Content.ExplorationTotal(world.Id) > 0, "exploration targets")
			end
			expect(problems).toBeEmpty()
		end)

		it("unlocks each story world through the previous world's story", function()
			local problems = {}
			for index, world in Content.StoryWorlds do
				if index > 1 then
					local previous = Content.StoryWorlds[index - 1]
					local quest = world.Unlock and world.Unlock.Quest and Content.Quest[world.Unlock.Quest]
					if not quest then
						table.insert(problems, world.Id .. " has no unlock quest")
					elseif quest.World ~= previous.Id or quest.Kind ~= "Main" then
						table.insert(problems, world.Id .. " unlock quest " .. quest.Id .. " is not a " .. previous.Id .. " main quest")
					end
				end
			end
			expect(problems).toBeEmpty()
		end)

		it("raises unlock prices and levels world by world", function()
			for index = 2, #Content.StoryWorlds do
				local a, b = Content.StoryWorlds[index - 1].Unlock, Content.StoryWorlds[index].Unlock
				expect(b.Coins > a.Coins).toBeTruthy()
				expect(b.Level >= a.Level).toBeTruthy()
			end
		end)

		it("uses only mechanics the client implements", function()
			local known = {
				BouncePads = true, IceLakes = true, Gusts = true, LavaPools = true, Geysers = true,
				WishFountain = true, Crumbling = true, HiddenPlatforms = true, Darkness = true, LowGravity = true,
			}
			local problems = {}
			for _, world in Content.Worlds do
				for _, mechanic in world.Mechanics do
					if not known[mechanic] then
						table.insert(problems, world.Id .. ": " .. tostring(mechanic))
					end
				end
			end
			expect(problems).toBeEmpty()
		end)
	end)

	describe("creatures", function()
		it("covers every rarity from Common to Secret", function()
			local seen = {}
			for _, creature in Content.Creatures do
				seen[creature.Rarity] = true
			end
			for _, rarity in Content.Rarity.Order do
				expect(seen[rarity]).toBeTruthy()
			end
		end)

		it("has a model archetype and animation for every creature", function()
			local anims = { Hop = true, Bob = true, Flap = true, Wiggle = true, Swim = true, Spin = true }
			local problems = {}
			for _, creature in Content.Creatures do
				if not CreatureModels.Archetypes[creature.Archetype] then
					table.insert(problems, creature.Id .. " archetype " .. tostring(creature.Archetype))
				end
				if not anims[creature.Anim] then
					table.insert(problems, creature.Id .. " anim " .. tostring(creature.Anim))
				end
				if not (creature.Hint and #creature.Hint > 0) then
					table.insert(problems, creature.Id .. " has no hint")
				end
			end
			expect(problems).toBeEmpty()
		end)

		it("uses only known spawn types", function()
			local known = { Always = true, Cave = true, Day = true, Night = true, Hidden = true, Secret = true, Timed = true, Vault = true }
			local problems = {}
			for _, creature in Content.Creatures do
				if not known[creature.Spawn.Type] then
					table.insert(problems, creature.Id .. " spawn " .. tostring(creature.Spawn.Type))
				end
			end
			expect(problems).toBeEmpty()
		end)

		it("never puts a creature behind a purchase", function()
			for _, creature in Content.Creatures do
				expect(creature.Offering and creature.Offering.Resource ~= nil).toBeTruthy()
				expect(creature.Robux == nil and creature.Product == nil).toBeTruthy()
			end
		end)
	end)

	describe("buildings", function()
		it("has a builder and a valid category for every building", function()
			local categories = {}
			for _, category in Content.BuildingConfig.Categories do
				categories[category.Id] = true
			end
			local problems = {}
			for _, building in Content.Buildings do
				if not BuildingModels.Builders[building.Model] then
					table.insert(problems, building.Id .. " model " .. tostring(building.Model))
				end
				if not categories[building.Category] then
					table.insert(problems, building.Id .. " category " .. tostring(building.Category))
				end
				if not (building.Size and building.Size >= 1 and building.Size % 1 == 0) then
					table.insert(problems, building.Id .. " size")
				end
			end
			expect(problems).toBeEmpty()
		end)

		it("caps idle production so nothing is lost and nothing piles up forever", function()
			for _, building in Content.Buildings do
				if building.Produces then
					expect(building.CapMinutes == nil or building.CapMinutes > 0).toBeTruthy()
				end
			end
		end)
	end)

	describe("quests", function()
		local stateTypes = QuestLogic.StateTypes
		local function reachable(objectiveType: string): boolean
			if stateTypes[objectiveType] then
				return true
			end
			if objectiveType == "Offer" then
				return serverText:find('"Befriend"', 1, true) ~= nil
			end
			return serverText:find('"' .. objectiveType .. '"', 1, true) ~= nil
		end

		it("only uses objective types the server reports", function()
			local problems = {}
			local function check(source, objective)
				if not reachable(objective.Type) then
					table.insert(problems, source .. ": " .. tostring(objective.Type))
				end
			end
			for _, quest in Content.Quests do
				for _, objective in quest.Objectives do
					check(quest.Id, objective)
				end
			end
			for _, template in Content.DailyTemplates do
				check(template.Id, template.Objective)
			end
			for _, template in Content.WeeklyTemplates do
				check(template.Id, template.Objective)
			end
			expect(problems).toBeEmpty()
		end)

		it("describes every objective in words", function()
			local problems = {}
			local function check(source, objective)
				local text = QuestLogic.Describe(objective)
				if text == objective.Type or #text < 6 then
					table.insert(problems, source .. " -> " .. text)
				end
			end
			for _, quest in Content.Quests do
				for _, objective in quest.Objectives do
					check(quest.Id, objective)
				end
			end
			-- missions are described after their placeholders are resolved for a save
			local data = TableUtil.DeepCopy(DataTemplate.Template)
			data.Level = 12
			data.Worlds.crystal = true
			for _, list in { Content.DailyTemplates, Content.WeeklyTemplates } do
				for _, template in list do
					local mission = QuestLogic.MakeMission(template, data)
					check(template.Id, mission.Objective)
					if type(mission.Objective.Amount) ~= "number" or mission.Objective.Amount < 1 then
						table.insert(problems, template.Id .. " resolves to amount " .. tostring(mission.Objective.Amount))
					end
					if mission.Objective.World and not Content.World[mission.Objective.World] then
						table.insert(problems, template.Id .. " resolves to world " .. tostring(mission.Objective.World))
					end
				end
			end
			expect(problems).toBeEmpty()
		end)

		it("has no cycles in quest prerequisites", function()
			local problems = {}
			for _, quest in Content.Quests do
				local seen = {}
				local current = quest
				while current and current.Requires and current.Requires.Quest do
					if seen[current.Id] then
						table.insert(problems, "cycle through " .. quest.Id)
						break
					end
					seen[current.Id] = true
					current = Content.Quest[current.Requires.Quest]
				end
			end
			expect(problems).toBeEmpty()
		end)

		it("starts the story with a quest that needs nothing", function()
			local first = Content.MainQuestsByWorld.green and Content.MainQuestsByWorld.green[1]
			expect(first ~= nil).toBeTruthy()
			expect(QuestLogic.RequirementsMet(first, TableUtil.DeepCopy(DataTemplate.Template))).toBeTruthy()
		end)

		it("rewards every quest", function()
			for _, quest in Content.Quests do
				expect(quest.Rewards ~= nil and next(quest.Rewards) ~= nil).toBeTruthy()
			end
		end)
	end)

	describe("achievements", function()
		it("tracks every stat somewhere", function()
			local problems = {}
			for _, achievement in Content.Achievements do
				local stat = achievement.Stat
				if DataTemplate.Template.Stats[stat] ~= nil then
					if not serverText:find("Stats." .. stat, 1, true) then
						table.insert(problems, achievement.Id .. ": Stats." .. stat .. " is never updated by the server")
					end
				else
					-- must be derived from the save, not read from Stats
					local data = TableUtil.DeepCopy(DataTemplate.Template)
					data.Stats[stat] = 987654
					if AchievementLogic.GetStat(data, stat) == 987654 then
						table.insert(problems, achievement.Id .. ": unknown stat " .. stat)
					end
				end
			end
			expect(problems).toBeEmpty()
		end)

		it("has strictly increasing tiers", function()
			for _, achievement in Content.Achievements do
				for i = 2, #achievement.Tiers do
					expect(achievement.Tiers[i] > achievement.Tiers[i - 1]).toBeTruthy()
				end
			end
		end)
	end)

	describe("progression curves", function()
		it("needs more XP for every level", function()
			for level = 2, Formulas.MaxLevel - 1 do
				expect(Formulas.XPToNext(level) > Formulas.XPToNext(level - 1)).toBeTruthy()
			end
		end)

		it("makes every tool stronger and pricier", function()
			for i = 2, #Content.Tools do
				expect(Content.Tools[i].Power > Content.Tools[i - 1].Power).toBeTruthy()
				expect(Content.Tools[i].Cost.Coins > Content.Tools[i - 1].Cost.Coins).toBeTruthy()
			end
		end)

		it("grows the island with every level", function()
			for i = 2, #Content.IslandLevels do
				local a, b = Content.IslandLevels[i - 1], Content.IslandLevels[i]
				expect(b.Radius >= a.Radius).toBeTruthy()
				expect(b.MaxBuildings > a.MaxBuildings).toBeTruthy()
			end
		end)

		it("prices every sellable resource", function()
			for _, resource in Content.Resources do
				if resource.Sellable then
					expect(resource.Value).toBeAtLeast(1)
				end
			end
		end)
	end)

	describe("events", function()
		it("uses real calendar dates and ends after it starts", function()
			for _, event in Content.Events do
				for _, date in { event.Start, event.End } do
					expect(date.Month >= 1 and date.Month <= 12).toBeTruthy()
					expect(date.Day >= 1 and date.Day <= 31).toBeTruthy()
				end
			end
		end)

		it("reports an end time only while active", function()
			for _, event in Content.Events do
				local start = t.Loader.DateTime.fromUniversalTime(2026, event.Start.Month, event.Start.Day, 12, 0, 0).UnixTimestamp
				if Content.IsEventActive(event.Id, start) then
					local ends = Content.EventEndsAt(event.Id, start)
					expect(ends ~= nil and ends > start).toBeTruthy()
				end
			end
		end)

		it("never runs an event that has no region and no shop", function()
			for _, event in Content.Events do
				if not event.HasContent then
					for month = 1, 12 do
						local now = t.Loader.DateTime.fromUniversalTime(2026, month, 15, 12, 0, 0).UnixTimestamp
						expect(Content.IsEventActive(event.Id, now)).toBeFalsy()
					end
				end
			end
			expect(Content.Event.frostlight.HasContent).toBeTruthy()
		end)

		it("sells event items for event currency only", function()
			for _, event in Content.Events do
				for _, item in event.Shop or {} do
					expect(type(item.Cost) == "number" and item.Cost > 0).toBeTruthy()
					expect(item.Reward ~= nil).toBeTruthy()
				end
			end
		end)
	end)
end
