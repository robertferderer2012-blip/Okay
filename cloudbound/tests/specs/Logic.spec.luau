-- Pure game rules shared by server and client.
return function(t)
	local describe, it, expect = t.describe, t.it, t.expect
	local Content = t.Load("Content")
	local Formulas = t.Load("Logic.Formulas")
	local IslandGrid = t.Load("Logic.IslandGrid")
	local Requirements = t.Load("Logic.Requirements")
	local TradeLogic = t.Load("Logic.TradeLogic")
	local QuestLogic = t.Load("Logic.QuestLogic")
	local Migrations = t.Load("Logic.Migrations")
	local Bonuses = t.Load("Logic.Bonuses")
	local DataTemplate = t.Load("Logic.DataTemplate")
	local TableUtil = t.Load("Util.TableUtil")
	local Format = t.Load("Util.Format")
	local Vector3 = t.Loader.Globals.Vector3

	local function newSave()
		return TableUtil.DeepCopy(DataTemplate.Template)
	end

	local function firstCreature(rarity: string?)
		for _, creature in Content.Creatures do
			if not rarity or creature.Rarity == rarity then
				return creature
			end
		end
		error("no creature")
	end

	describe("Formulas", function()
		it("levels up and carries leftover XP", function()
			local need = Formulas.XPToNext(1)
			local level, xp, gained = Formulas.ApplyXP(1, 0, need + 7)
			expect(level).toBe(2)
			expect(xp).toBe(7)
			expect(gained).toBe(1)
		end)

		it("can gain several levels at once and stops at the cap", function()
			local level, xp = Formulas.ApplyXP(1, 0, 1e12)
			expect(level).toBe(Formulas.MaxLevel)
			expect(xp).toBe(0)
		end)

		it("ignores negative XP", function()
			local level, xp = Formulas.ApplyXP(3, 10, -500)
			expect(level).toBe(3)
			expect(xp).toBe(10)
		end)

		it("fills production up to its cap and no further", function()
			local building
			for _, b in Content.Buildings do
				if b.Produces and b.Produces.Resource then
					building = b
					break
				end
			end
			expect(building ~= nil).toBeTruthy()
			local data = newSave()
			local placed = { Id = building.Id, Lv = 1, T = 1000 }
			local stored, rate, cap = Formulas.StoredProduction(building, placed, data, 0, 1000 + 60)
			expect(stored).toBeNear(rate)
			local full = Formulas.StoredProduction(building, placed, data, 0, 1000 + 60 * 60 * 24 * 30)
			expect(full).toBeNear(cap)
			local boosted = select(2, Formulas.StoredProduction(building, placed, data, 0.5, 1060))
			expect(boosted).toBeNear(rate * 1.5)
			-- a clock that goes backwards never produces negative amounts
			expect(Formulas.StoredProduction(building, placed, data, 0, 10)).toBe(0)
		end)

		it("opens timed windows for exactly their duration", function()
			local spawn = { Every = 600, Duration = 120 }
			local open, left = Formulas.TimedWindow(spawn, 6000)
			expect(open).toBeTruthy()
			expect(left).toBe(120)
			local closed, untilOpen = Formulas.TimedWindow(spawn, 6000 + 130)
			expect(closed).toBeFalsy()
			expect(untilOpen).toBe(470)
		end)

		it("starts days and weeks at the right time", function()
			-- 2024-01-01 00:00 UTC was a Monday
			local monday = 1704067200
			expect(Formulas.SecondsUntilNextWeek(monday)).toBe(7 * 86400)
			expect(Formulas.WeekNumber(monday - 1) + 1).toBe(Formulas.WeekNumber(monday))
			expect(Formulas.SecondsUntilNextDay(monday + 3600)).toBe(86400 - 3600)
		end)

		it("needs more bond XP for each bond level", function()
			for bond = 1, Formulas.MaxBond do
				expect(Formulas.BondToNext(bond) > Formulas.BondToNext(bond - 1)).toBeTruthy()
			end
		end)

		it("gives more Aether Stars for more progress", function()
			local data = newSave()
			local req = Formulas.AscensionRequirement(0)
			data.Level = req.Level
			local base = Formulas.AscensionStars(data)
			data.Level += 5
			data.Worlds.crystal = true
			expect(Formulas.AscensionStars(data) > base).toBeTruthy()
		end)
	end)

	describe("IslandGrid", function()
		local smallBuilding, bigBuilding
		for _, building in Content.Buildings do
			if building.Size == 1 and not smallBuilding then
				smallBuilding = building
			elseif building.Size >= 2 and not bigBuilding then
				bigBuilding = building
			end
		end

		it("keeps the spawn plaza clear", function()
			local ok, reason = IslandGrid.CanPlace(1, {}, smallBuilding.Id, 0, 0)
			expect(ok).toBeFalsy()
			expect(reason).toContain("spawn")
		end)

		it("rejects cells outside the island and fractional cells", function()
			local r = IslandGrid.Radius(1)
			expect((IslandGrid.CanPlace(1, {}, smallBuilding.Id, r + 1, 0))).toBeFalsy()
			expect((IslandGrid.CanPlace(1, {}, smallBuilding.Id, 2.5, 0))).toBeFalsy()
			expect((IslandGrid.CanPlace(1, {}, "no_such_building", 2, 0))).toBeFalsy()
		end)

		it("finds a free cell on a fresh island and blocks overlaps", function()
			local level = Content.MaxIslandLevel
			local spot
			for x = -6, 6 do
				for z = -6, 6 do
					if not spot and IslandGrid.CanPlace(level, {}, bigBuilding.Id, x, z) then
						spot = { x, z }
					end
				end
			end
			expect(spot ~= nil).toBeTruthy()
			local placed = { { Uid = 1, Id = bigBuilding.Id, X = spot[1], Z = spot[2] } }
			expect((IslandGrid.CanPlace(level, placed, smallBuilding.Id, spot[1] + 1, spot[2] + 1))).toBeFalsy()
			-- moving a building may overlap its own old cells
			expect((IslandGrid.CanPlace(level, placed, bigBuilding.Id, spot[1], spot[2], 1))).toBeTruthy()
		end)

		it("converts between cells and world offsets both ways", function()
			for size = 1, 3 do
				for x = -4, 4 do
					for z = -4, 4 do
						local offset = IslandGrid.CellOffset(x, z, size)
						local jitter = Vector3.new(1.3, 0, -1.7)
						local cx, cz = IslandGrid.CellFromOffset(offset + jitter, size)
						expect(cx).toBe(x)
						expect(cz).toBe(z)
					end
				end
			end
		end)

		it("gives every island level room for its building limit", function()
			for _, level in Content.IslandLevels do
				local cells = 0
				local r = level.Radius
				for x = -r, r do
					for z = -r, r do
						if IslandGrid.IsCellInside(level.Level, x, z) and not IslandGrid.IsReserved(x, z) then
							cells += 1
						end
					end
				end
				expect(cells).toBeAtLeast(level.MaxBuildings)
			end
		end)
	end)

	describe("Requirements", function()
		it("explains exactly what is missing", function()
			local data = newSave()
			local ok, reason = Requirements.Met(data, { World = "lava" })
			expect(ok).toBeFalsy()
			expect(reason).toContain(Content.World.lava.Name)
			ok, reason = Requirements.Met(data, { Level = 30 })
			expect(ok).toBeFalsy()
			expect(reason).toContain("30")
			expect((Requirements.Met(data, nil))).toBeTruthy()
		end)

		it("checks coins, crystals and resources", function()
			local data = newSave()
			local resource = Content.Resources[1]
			data.Coins = 100
			expect((Requirements.CanAfford(data, { Coins = 100 }))).toBeTruthy()
			local ok, reason = Requirements.CanAfford(data, { Coins = 150 })
			expect(ok).toBeFalsy()
			expect(reason).toContain("50")
			ok, reason = Requirements.CanAfford(data, { Resources = { [resource.Id] = 3 } })
			expect(ok).toBeFalsy()
			expect(reason).toContain(resource.Name)
			data.Resources[resource.Id] = 3
			expect((Requirements.CanAfford(data, { Resources = { [resource.Id] = 3 } }))).toBeTruthy()
		end)

		it("refunds a fraction of the price plus upgrades, never more than was paid", function()
			local fraction = Content.BuildingConfig.RefundFraction
			expect(fraction > 0 and fraction < 1).toBeTruthy()
			for _, building in Content.Buildings do
				local refund = Requirements.Refund({ Id = building.Id, Lv = 1 }, Formulas.BuildingUpgradeCost)
				expect(refund.Coins).toBeAtMost(building.Cost.Coins or 0)
				if building.Produces then
					local upgraded = Requirements.Refund({ Id = building.Id, Lv = 3 }, Formulas.BuildingUpgradeCost)
					expect(upgraded.Coins).toBeAtLeast(refund.Coins)
				end
			end
		end)
	end)

	describe("TradeLogic", function()
		local creature = firstCreature()
		local resource = Content.Resources[1]

		it("sanitizes a valid offer", function()
			local offer = TradeLogic.Sanitize({ Creatures = { creature.Id }, Resources = { [resource.Id] = 5 }, Coins = 10 })
			expect(offer ~= nil).toBeTruthy()
			expect(offer.Coins).toBe(10)
			expect(offer.Resources[resource.Id]).toBe(5)
		end)

		it("rejects malformed or hostile offers", function()
			local nan = 0 / 0
			local bad = {
				"not a table",
				{ Coins = -1 },
				{ Coins = 1.5 },
				{ Coins = nan },
				{ Coins = math.huge },
				{ Resources = { [resource.Id] = -3 } },
				{ Resources = { [resource.Id] = nan } },
				{ Resources = { ["fake_resource"] = 1 } },
				{ Resources = { 5 } },
				{ Creatures = { "fake_creature" } },
				{ Creatures = { creature.Id, creature.Id } },
				{ Creatures = "abc" },
			}
			for i, raw in bad do
				if TradeLogic.Sanitize(raw) ~= nil then
					error("accepted bad offer #" .. i)
				end
			end
		end)

		it("limits the number of creatures per trade", function()
			local ids = {}
			for i = 1, TradeLogic.MaxCreatures + 1 do
				table.insert(ids, Content.Creatures[i].Id)
			end
			expect(TradeLogic.Sanitize({ Creatures = ids })).toBe(nil)
		end)

		it("validates against the live inventory", function()
			local data = newSave()
			local other = newSave()
			local offer = TradeLogic.Sanitize({ Creatures = { creature.Id }, Coins = 50 })
			expect((TradeLogic.Validate(offer, data, other))).toBeFalsy() -- does not own it
			data.Creatures[creature.Id] = { Bond = 0 }
			expect((TradeLogic.Validate(offer, data, other))).toBeFalsy() -- no coins
			data.Coins = 50
			expect((TradeLogic.Validate(offer, data, other))).toBeTruthy()
			data.Favorites[creature.Id] = true
			local ok, reason = TradeLogic.Validate(offer, data, other)
			expect(ok).toBeFalsy()
			expect(reason).toContain("Favorite")
			data.Favorites[creature.Id] = nil
			other.Creatures[creature.Id] = { Bond = 0 }
			expect((TradeLogic.Validate(offer, data, other))).toBeFalsy() -- they already have it
		end)

		it("knows an empty offer", function()
			expect(TradeLogic.IsEmpty(TradeLogic.EmptyOffer())).toBeTruthy()
		end)
	end)

	describe("QuestLogic", function()
		it("matches objectives by type and filters", function()
			local objective = { Type = "Harvest", Amount = 10, World = "green" }
			expect(QuestLogic.Advance(objective, "Harvest", { World = "green", Amount = 3 })).toBe(3)
			expect(QuestLogic.Advance(objective, "Harvest", { World = "lava", Amount = 3 })).toBe(0)
			expect(QuestLogic.Advance(objective, "Sell", { Amount = 3 })).toBe(0)
		end)

		it("counts befriending as an offering, but repeat friends do not count as new", function()
			expect(QuestLogic.Advance({ Type = "Offer", Amount = 2 }, "Befriend", { New = true })).toBe(1)
			expect(QuestLogic.Advance({ Type = "Befriend", Amount = 2 }, "Befriend", { New = false })).toBe(0)
		end)

		it("reads state objectives from the save", function()
			local data = newSave()
			data.Level = 7
			local objective = { Type = "ReachLevel", Amount = 5 }
			expect(QuestLogic.ObjectiveProgress(objective, 0, data)).toBe(5)
			expect(QuestLogic.IsComplete({ objective }, {}, data)).toBeTruthy()
		end)

		it("picks the same distinct missions for the same day", function()
			local a = QuestLogic.PickTemplates(Content.DailyTemplates, 3, 12345)
			local b = QuestLogic.PickTemplates(Content.DailyTemplates, 3, 12345)
			expect(#a).toBe(3)
			local seen = {}
			for i = 1, 3 do
				expect(a[i].Id).toBe(b[i].Id)
				expect(seen[a[i].Id]).toBe(nil)
				seen[a[i].Id] = true
			end
		end)

		it("scales mission targets and rewards with progress", function()
			local early, late = newSave(), newSave()
			late.Level = 30
			for _, world in Content.StoryWorlds do
				late.Worlds[world.Id] = true
			end
			for _, template in Content.WeeklyTemplates do
				local a = QuestLogic.MakeMission(template, early)
				local b = QuestLogic.MakeMission(template, late)
				expect(b.Objective.Amount).toBeAtLeast(a.Objective.Amount)
				expect(b.Rewards.Coins).toBeAtLeast(a.Rewards.Coins)
			end
		end)
	end)

	describe("saves", function()
		it("has a template that can be saved to a DataStore", function()
			local ok, reason = TableUtil.IsSerializable(DataTemplate.Template)
			if not ok then
				error(reason)
			end
		end)

		it("reconciles old saves without overwriting progress", function()
			local old = { Coins = 999, Island = { Level = 4 } }
			TableUtil.Reconcile(old, DataTemplate.Template)
			expect(old.Coins).toBe(999)
			expect(old.Island.Level).toBe(4)
			expect(type(old.Island.Buildings)).toBe("table")
			expect(type(old.Stats.Harvests)).toBe("number")
			expect(old.Worlds.green).toBe(true)
		end)

		it("deep copies so saves never share tables", function()
			local a = TableUtil.DeepCopy(DataTemplate.Template)
			local b = TableUtil.DeepCopy(DataTemplate.Template)
			a.Island.Buildings[1] = { Id = "x" }
			expect(#b.Island.Buildings).toBe(0)
			expect(#DataTemplate.Template.Island.Buildings).toBe(0)
		end)

		it("migrates v1 equipped dictionaries to v2 arrays", function()
			local v1 = { Version = 1, Equipped = { puffcloud = true, other = false } }
			Migrations.Run(v1, DataTemplate.Version)
			expect(v1.Version).toBe(DataTemplate.Version)
			expect(#v1.Equipped).toBe(1)
			expect(v1.Equipped[1]).toBe("puffcloud")
			-- running again is harmless
			Migrations.Run(v1, DataTemplate.Version)
			expect(#v1.Equipped).toBe(1)
		end)

		it("rejects values a DataStore cannot hold", function()
			expect((TableUtil.IsSerializable({ f = function() end }))).toBeFalsy()
			expect((TableUtil.IsSerializable({ v = Vector3.new() }))).toBeFalsy()
			expect((TableUtil.IsSerializable({ [1] = 1, x = 2 }))).toBeFalsy()
		end)
	end)

	describe("Bonuses", function()
		it("computes a neutral bonus for a new save", function()
			local bonus = Bonuses.Compute(newSave(), { Now = 0 })
			expect(bonus.Yield).toBe(0)
			expect(bonus.Slots).toBe(Content.Progression.BaseCreatureSlots)
			expect(Bonuses.YieldMultiplier(bonus, newSave(), Content.Resources[1])).toBe(Content.Tool[1].Power)
		end)

		it("caps friend bonuses so friends help but never dominate", function()
			local many = Bonuses.Compute(newSave(), { Now = 0, Friends = 50 })
			expect(many.Coins).toBeAtMost(Formulas.FriendBonusMax + 1e-9)
		end)

		it("counts only boosts that have not expired", function()
			local data = newSave()
			data.Boosts = { { Stat = "Yield", Value = 0.5, Expires = 100 } }
			expect(Bonuses.Compute(data, { Now = 50 }).Yield).toBeNear(0.5)
			expect(Bonuses.Compute(data, { Now = 150 }).Yield).toBe(0)
		end)

		it("grows equipped creature traits with bond", function()
			local creature
			for _, c in Content.Creatures do
				if c.Trait.Type == "Yield" and c.Trait.Target == "all" then
					creature = c
					break
				end
			end
			if creature then
				local data = newSave()
				data.Creatures[creature.Id] = { Bond = 0 }
				data.Equipped = { creature.Id }
				local low = Bonuses.Compute(data, { Now = 0 }).Yield
				data.Creatures[creature.Id].Bond = 5
				expect(Bonuses.Compute(data, { Now = 0 }).Yield > low).toBeTruthy()
			end
		end)

		it("knows every trait, upgrade and talent effect", function()
			local known = { Yield = true, Gather = true, Explorer = true, Coins = true, XP = true, Luck = true, Production = true, Speed = true, Cooldown = true, Slots = true }
			local problems = {}
			for _, creature in Content.Creatures do
				if not known[creature.Trait.Type] then
					table.insert(problems, creature.Id .. " trait " .. tostring(creature.Trait.Type))
				end
			end
			for _, upgrade in Content.Upgrades do
				if not known[upgrade.Effect] then
					table.insert(problems, upgrade.Id .. " effect " .. tostring(upgrade.Effect))
				end
			end
			-- applied by the ascension reset itself rather than as a running bonus
			local ascensionEffects = { StartTool = true, KeepWorlds = true }
			for _, talent in Content.Talents do
				if not known[talent.Effect] and not ascensionEffects[talent.Effect] then
					table.insert(problems, talent.Id .. " effect " .. tostring(talent.Effect))
				end
			end
			expect(problems).toBeEmpty()
		end)
	end)

	describe("Format", function()
		it("abbreviates large numbers", function()
			expect(Format.Abbreviate(999)).toBe("999")
			expect(Format.Abbreviate(1500)).toContain("K")
			expect(Format.Abbreviate(2500000)).toContain("M")
		end)

		it("formats durations", function()
			expect(Format.Duration(59)).toContain("59")
			expect(#Format.Duration(3700) > 0).toBeTruthy()
		end)
	end)
end
