--[[
	Quests
	Main storyline (Kind = "Main"), world side missions (Kind = "Side"),
	daily/weekly mission templates and event quests.

	Objective types (see Shared/Logic/QuestLogic for matching rules):
		Harvest   {Target?, World?}   Collect {Target?}   Sell (coins from selling)
		EarnCoins                       Befriend {Target?, World?, Rarity?}
		Offer {World?} (any gift to a creature, new or known)
		OpenChest {World?}  FindArtifact {World?}  Discover {Target? (zone id), World?}
		SolvePuzzle {World?}  Build {Target?}  UpgradeBuilding  CollectProduction
		TalkTo {Target = npc id}  Anomaly  Wish  VisitIsland  LikeIsland  Trade
		EarnXP  DailyComplete  Trial
		-- state objectives (checked against the save, not events):
		ReachLevel  IslandLevel  ToolTier  UnlockWorld {Target}  OwnCreatures {World?}

	Rewards: { Coins, Crystals, XP, Resources = {id = n}, Ability = id, Title = text }
	Requires: { Quest = id, World = id } - quests start automatically once met.
	Never rename an Id that has shipped - progress is saved by Id.
]]

local function o(type: string, amount: number, extra: { [string]: any }?)
	local objective = extra or {}
	objective.Type = type
	objective.Amount = amount
	return objective
end

local Quests = {}

Quests.List = {
	-- GREEN CLOUD ISLAND · Captain Nimbus -------------------------------------------------------
	{ Id = "green_1", Kind = "Main", World = "green", Npc = "captain_nimbus", Title = "Welcome to the Sky",
		Description = "Every sky adventurer starts by gathering Cloud Cotton. Hold E (or tap) on the fluffy puffs!",
		Objectives = { o("Harvest", 10, { Target = "cloud_cotton" }) }, Rewards = { Coins = 60, XP = 60 } },
	{ Id = "green_2", Kind = "Main", World = "green", Npc = "captain_nimbus", Title = "Berries & Branches",
		Description = "A good explorer packs snacks and supplies.",
		Objectives = { o("Harvest", 8, { Target = "sky_berry" }), o("Harvest", 8, { Target = "skywood" }) },
		Rewards = { Coins = 120, XP = 90 }, Requires = { Quest = "green_1" } },
	{ Id = "green_3", Kind = "Main", World = "green", Npc = "captain_nimbus", Title = "A Place to Call Home",
		Description = "Return to your island and build a Cotton Farm from the Build menu.",
		Objectives = { o("Build", 1, { Target = "cotton_farm" }) },
		Rewards = { Coins = 150, XP = 130, Ability = "cloud_hop" }, Requires = { Quest = "green_2" } },
	{ Id = "green_4", Kind = "Main", World = "green", Npc = "captain_nimbus", Title = "First Friend",
		Description = "Creatures love gifts. Offer one what it likes and it will follow you anywhere.",
		Objectives = { o("Befriend", 1, { World = "green" }), o("Discover", 3, { World = "green" }) },
		Rewards = { Coins = 250, Crystals = 10, XP = 180 }, Requires = { Quest = "green_3" } },
	{ Id = "green_5", Kind = "Main", World = "green", Npc = "captain_nimbus", Title = "Beyond the Horizon",
		Description = "Prove you are ready for the Crystal Kingdom!",
		Objectives = { o("ReachLevel", 5), o("Sell", 400), o("OpenChest", 1, { World = "green" }) },
		Rewards = { Coins = 400, Crystals = 15, XP = 260 }, Requires = { Quest = "green_4" } },

	-- CRYSTAL KINGDOM · Queen Lumina ----------------------------------------------------------
	{ Id = "crystal_1", Kind = "Main", World = "crystal", Npc = "queen_lumina", Title = "The Crystal Queen",
		Description = "Pay your respects to Queen Lumina, then gather Crystal Shards.",
		Objectives = { o("TalkTo", 1, { Target = "queen_lumina" }), o("Harvest", 20, { Target = "crystal_shard" }) },
		Rewards = { Coins = 1200, XP = 400 }, Requires = { World = "crystal" } },
	{ Id = "crystal_2", Kind = "Main", World = "crystal", Npc = "queen_lumina", Title = "Resonance",
		Description = "The crystals sing when they are harvested with care.",
		Objectives = { o("Harvest", 15, { Target = "prism_dust" }), o("Harvest", 10, { Target = "amethyst" }) },
		Rewards = { Coins = 2000, XP = 500 }, Requires = { Quest = "crystal_1" } },
	{ Id = "crystal_3", Kind = "Main", World = "crystal", Npc = "queen_lumina", Title = "Shiny Friends",
		Description = "Befriend two creatures of the Crystal Kingdom.",
		Objectives = { o("Befriend", 2, { World = "crystal" }) },
		Rewards = { Coins = 2500, Crystals = 15, XP = 600 }, Requires = { Quest = "crystal_2" } },
	{ Id = "crystal_4", Kind = "Main", World = "crystal", Npc = "queen_lumina", Title = "Echoes Below",
		Description = "Lumina hears echoes from a hidden geode. Find it, and anything left inside.",
		Objectives = { o("Discover", 1, { Target = "crystal_cave" }), o("FindArtifact", 1, { World = "crystal" }) },
		Rewards = { Coins = 3500, Crystals = 20, XP = 750 }, Requires = { Quest = "crystal_3" } },
	{ Id = "crystal_5", Kind = "Main", World = "crystal", Npc = "queen_lumina", Title = "A Colder Sky",
		Description = "Forge a Frostbite Gatherer and expand your island. Winter is waiting.",
		Objectives = { o("ToolTier", 3), o("IslandLevel", 4) },
		Rewards = { Coins = 5000, Crystals = 25, XP = 900 }, Requires = { Quest = "crystal_4" } },

	-- FROZEN SKY · Old Frostbeard -------------------------------------------------------------
	{ Id = "frozen_1", Kind = "Main", World = "frozen", Npc = "frostbeard", Title = "Old Frostbeard",
		Description = "Find Old Frostbeard and help him stock up on Frost Ice.",
		Objectives = { o("TalkTo", 1, { Target = "frostbeard" }), o("Harvest", 25, { Target = "frost_ice" }) },
		Rewards = { Coins = 12000, XP = 1200 }, Requires = { World = "frozen" } },
	{ Id = "frozen_2", Kind = "Main", World = "frozen", Npc = "frostbeard", Title = "Slippery Situation",
		Description = "Careful on the ice lakes! Snowflowers and pearls hide near the water.",
		Objectives = { o("Harvest", 15, { Target = "snowflower" }), o("Harvest", 10, { Target = "glacier_pearl" }) },
		Rewards = { Coins = 16000, XP = 1400 }, Requires = { Quest = "frozen_1" } },
	{ Id = "frozen_3", Kind = "Main", World = "frozen", Npc = "frostbeard", Title = "Winds of the North",
		Description = "Explore the frozen islands. Frostbeard will teach you to ride the wind.",
		Objectives = { o("OpenChest", 2, { World = "frozen" }), o("Discover", 3, { World = "frozen" }) },
		Rewards = { Coins = 20000, Crystals = 25, XP = 1700, Ability = "wind_dash" }, Requires = { Quest = "frozen_2" } },
	{ Id = "frozen_4", Kind = "Main", World = "frozen", Npc = "frostbeard", Title = "The Glacier Seals",
		Description = "Three seals must be pressed at once. A friend helps - but quick feet work too.",
		Objectives = { o("SolvePuzzle", 1, { World = "frozen" }) },
		Rewards = { Coins = 26000, Crystals = 30, XP = 2000 }, Requires = { Quest = "frozen_3" } },
	{ Id = "frozen_5", Kind = "Main", World = "frozen", Npc = "frostbeard", Title = "Into the Fire",
		Description = "Forge a Magma Gatherer and befriend three frozen creatures.",
		Objectives = { o("ToolTier", 4), o("OwnCreatures", 3, { World = "frozen" }) },
		Rewards = { Coins = 35000, Crystals = 35, XP = 2400 }, Requires = { Quest = "frozen_4" } },

	-- LAVA DIMENSION · Cinder ---------------------------------------------------------------
	{ Id = "lava_1", Kind = "Main", World = "lava", Npc = "cinder", Title = "The Forge Keeper",
		Description = "Cinder needs Magma Ore to keep the old forge burning.",
		Objectives = { o("TalkTo", 1, { Target = "cinder" }), o("Harvest", 25, { Target = "magma_ore" }) },
		Rewards = { Coins = 70000, XP = 3000 }, Requires = { World = "lava" } },
	{ Id = "lava_2", Kind = "Main", World = "lava", Npc = "cinder", Title = "Fireproof",
		Description = "Bring Ember Coal and Cinder will forge you an Ember Ward.",
		Objectives = { o("Harvest", 20, { Target = "ember_coal" }) },
		Rewards = { Coins = 90000, Crystals = 30, XP = 3400, Ability = "ember_ward" }, Requires = { Quest = "lava_1" } },
	{ Id = "lava_3", Kind = "Main", World = "lava", Npc = "cinder", Title = "Heart of the Volcano",
		Description = "Somewhere behind the lavafall lies the ancient Forge Hollow.",
		Objectives = { o("Discover", 1, { Target = "lava_cave" }), o("Harvest", 10, { Target = "obsidian" }) },
		Rewards = { Coins = 120000, Crystals = 30, XP = 3900 }, Requires = { Quest = "lava_2" } },
	{ Id = "lava_4", Kind = "Main", World = "lava", Npc = "cinder", Title = "Phoenix Rising",
		Description = "Recover lost forge relics and make some fiery friends.",
		Objectives = { o("FindArtifact", 2, { World = "lava" }), o("Befriend", 2, { World = "lava" }) },
		Rewards = { Coins = 160000, Crystals = 35, XP = 4400 }, Requires = { Quest = "lava_3" } },
	{ Id = "lava_5", Kind = "Main", World = "lava", Npc = "cinder", Title = "Colors Beyond",
		Description = "Forge a Prism Gatherer and grow your island into an Ember Estate.",
		Objectives = { o("ToolTier", 5), o("IslandLevel", 6) },
		Rewards = { Coins = 220000, Crystals = 40, XP = 5000 }, Requires = { Quest = "lava_4" } },

	-- RAINBOW PARADISE · Prism the Jester -----------------------------------------------------
	{ Id = "rainbow_1", Kind = "Main", World = "rainbow", Npc = "jester_prism", Title = "The Jester's Welcome",
		Description = "Prism has a very important job for you: picking petals!",
		Objectives = { o("TalkTo", 1, { Target = "jester_prism" }), o("Harvest", 25, { Target = "rainbow_petal" }) },
		Rewards = { Coins = 300000, XP = 6000 }, Requires = { World = "rainbow" } },
	{ Id = "rainbow_2", Kind = "Main", World = "rainbow", Npc = "jester_prism", Title = "Sweet Tooth",
		Description = "Sugar Clouds and Prism Fruit for the festival feast.",
		Objectives = { o("Harvest", 20, { Target = "sugar_cloud" }), o("Harvest", 10, { Target = "prism_fruit" }) },
		Rewards = { Coins = 380000, XP = 6800 }, Requires = { Quest = "rainbow_1" } },
	{ Id = "rainbow_3", Kind = "Main", World = "rainbow", Npc = "jester_prism", Title = "Make a Wish",
		Description = "Toss a wish into the Wish Fountain and make two colorful friends.",
		Objectives = { o("Wish", 1), o("Befriend", 2, { World = "rainbow" }) },
		Rewards = { Coins = 460000, Crystals = 40, XP = 7600 }, Requires = { Quest = "rainbow_2" } },
	{ Id = "rainbow_4", Kind = "Main", World = "rainbow", Npc = "jester_prism", Title = "Chromatic Mystery",
		Description = "Match the pillars to the colors on the tablet to open the vault.",
		Objectives = { o("SolvePuzzle", 1, { World = "rainbow" }) },
		Rewards = { Coins = 560000, Crystals = 45, XP = 8500 }, Requires = { Quest = "rainbow_3" } },
	{ Id = "rainbow_5", Kind = "Main", World = "rainbow", Npc = "jester_prism", Title = "Echoes of the Past",
		Description = "Forge a Relic Gatherer. The ancient ruins are calling.",
		Objectives = { o("ToolTier", 6), o("EarnCoins", 1000000) },
		Rewards = { Coins = 700000, Crystals = 50, XP = 9500 }, Requires = { Quest = "rainbow_4" } },

	-- ANCIENT SKY RUINS · The Archivist -------------------------------------------------------
	{ Id = "ruins_1", Kind = "Main", World = "ruins", Npc = "archivist", Title = "The Archivist",
		Description = "The Archivist is rebuilding the ruins - one stone at a time.",
		Objectives = { o("TalkTo", 1, { Target = "archivist" }), o("Harvest", 25, { Target = "ancient_stone" }) },
		Rewards = { Coins = 1200000, XP = 11000 }, Requires = { World = "ruins" } },
	{ Id = "ruins_2", Kind = "Main", World = "ruins", Npc = "archivist", Title = "Lost Knowledge",
		Description = "Recover artifacts and relic fragments for the archive.",
		Objectives = { o("FindArtifact", 2, { World = "ruins" }), o("Harvest", 15, { Target = "relic_fragment" }) },
		Rewards = { Coins = 1500000, XP = 12500 }, Requires = { Quest = "ruins_1" } },
	{ Id = "ruins_3", Kind = "Main", World = "ruins", Npc = "archivist", Title = "Treasure Hunter",
		Description = "The sky people hid their riches well. Find them.",
		Objectives = { o("OpenChest", 3, { World = "ruins" }), o("Discover", 4, { World = "ruins" }) },
		Rewards = { Coins = 1800000, Crystals = 50, XP = 14000 }, Requires = { Quest = "ruins_2" } },
	{ Id = "ruins_4", Kind = "Main", World = "ruins", Npc = "archivist", Title = "Seal of the Four Winds",
		Description = "Four plates, four winds. Bring a friend - or be very fast.",
		Objectives = { o("SolvePuzzle", 1, { World = "ruins" }) },
		Rewards = { Coins = 2200000, Crystals = 55, XP = 15500 }, Requires = { Quest = "ruins_3" } },
	{ Id = "ruins_5", Kind = "Main", World = "ruins", Npc = "archivist", Title = "Into the Dark",
		Description = "Forge an Umbral Gatherer and turn your island into a Sky Citadel.",
		Objectives = { o("ToolTier", 7), o("IslandLevel", 8) },
		Rewards = { Coins = 2800000, Crystals = 60, XP = 17000 }, Requires = { Quest = "ruins_4" } },

	-- SHADOW DIMENSION · Umbra ----------------------------------------------------------------
	{ Id = "shadow_1", Kind = "Main", World = "shadow", Npc = "umbra", Title = "Umbra's Riddle",
		Description = "Umbra speaks only to those who bring Shadow Essence.",
		Objectives = { o("TalkTo", 1, { Target = "umbra" }), o("Harvest", 25, { Target = "shadow_essence" }) },
		Rewards = { Coins = 4500000, XP = 20000 }, Requires = { World = "shadow" } },
	{ Id = "shadow_2", Kind = "Main", World = "shadow", Npc = "umbra", Title = "Eyes in the Dark",
		Description = "Bring Void Crystals and Umbra will open your eyes to the hidden paths.",
		Objectives = { o("Harvest", 15, { Target = "void_crystal" }) },
		Rewards = { Coins = 5500000, Crystals = 50, XP = 22000, Ability = "shadow_sight" }, Requires = { Quest = "shadow_1" } },
	{ Id = "shadow_3", Kind = "Main", World = "shadow", Npc = "umbra", Title = "Invisible Roads",
		Description = "Use Shadow Sight to walk the hidden road to the Eclipse Sanctum.",
		Objectives = { o("Discover", 1, { Target = "shadow_secret" }), o("Befriend", 2, { World = "shadow" }) },
		Rewards = { Coins = 6500000, Crystals = 55, XP = 24000 }, Requires = { Quest = "shadow_2" } },
	{ Id = "shadow_4", Kind = "Main", World = "shadow", Npc = "umbra", Title = "Lantern Vigil",
		Description = "Light the six lanterns in the right order.",
		Objectives = { o("SolvePuzzle", 1, { World = "shadow" }) },
		Rewards = { Coins = 8000000, Crystals = 60, XP = 26000 }, Requires = { Quest = "shadow_3" } },
	{ Id = "shadow_5", Kind = "Main", World = "shadow", Npc = "umbra", Title = "To the Stars",
		Description = "Forge the Astral Gatherer. Only the stars remain.",
		Objectives = { o("ToolTier", 8), o("ReachLevel", 38) },
		Rewards = { Coins = 10000000, Crystals = 70, XP = 28000 }, Requires = { Quest = "shadow_4" } },

	-- CELESTIAL KINGDOM · Seraph Astra --------------------------------------------------------
	{ Id = "celestial_1", Kind = "Main", World = "celestial", Npc = "seraph_astra", Title = "The Seraph",
		Description = "Seraph Astra has waited a long time for someone to reach the top of the sky.",
		Objectives = { o("TalkTo", 1, { Target = "seraph_astra" }), o("Harvest", 25, { Target = "star_fragment" }) },
		Rewards = { Coins = 18000000, XP = 32000 }, Requires = { World = "celestial" } },
	{ Id = "celestial_2", Kind = "Main", World = "celestial", Npc = "seraph_astra", Title = "Silken Threads",
		Description = "Weave Celestial Silk and gather Aether Cores for the palace.",
		Objectives = { o("Harvest", 20, { Target = "celestial_silk" }), o("Harvest", 10, { Target = "aether_core" }) },
		Rewards = { Coins = 22000000, XP = 35000 }, Requires = { Quest = "celestial_1" } },
	{ Id = "celestial_3", Kind = "Main", World = "celestial", Npc = "seraph_astra", Title = "Reach for the Stars",
		Description = "Explore every corner of the kingdom. Astra will teach you to leap among the stars.",
		Objectives = { o("Discover", 4, { World = "celestial" }) },
		Rewards = { Coins = 26000000, Crystals = 60, XP = 38000, Ability = "star_leap" }, Requires = { Quest = "celestial_2" } },
	{ Id = "celestial_4", Kind = "Main", World = "celestial", Npc = "seraph_astra", Title = "Constellation",
		Description = "Set the stars to the right colors to open the Constellation Lock.",
		Objectives = { o("SolvePuzzle", 1, { World = "celestial" }) },
		Rewards = { Coins = 32000000, Crystals = 70, XP = 42000 }, Requires = { Quest = "celestial_3" } },
	{ Id = "celestial_5", Kind = "Main", World = "celestial", Npc = "seraph_astra", Title = "Beyond the Sky",
		Description = "Become a true Sky Legend: befriend five celestial creatures and build a Floating Kingdom.",
		Objectives = { o("OwnCreatures", 5, { World = "celestial" }), o("IslandLevel", 10) },
		Rewards = { Coins = 45000000, Crystals = 150, XP = 50000, Title = "Sky Legend" }, Requires = { Quest = "celestial_4" } },

	-- ISLAND & SOCIAL SIDE MISSIONS -------------------------------------------------------------
	{ Id = "island_habitat", Kind = "Side", World = "island", Title = "Show Them Off",
		Description = "Build a Creature Habitat so visitors can meet your creatures.",
		Objectives = { o("Build", 1, { Target = "creature_habitat" }) }, Rewards = { Coins = 500, Crystals = 10, XP = 150 }, Requires = { Quest = "green_4" } },
	{ Id = "island_grow", Kind = "Side", World = "island", Title = "Room to Grow",
		Description = "Expand your island to level 3.",
		Objectives = { o("IslandLevel", 3) }, Rewards = { Coins = 800, Crystals = 10, XP = 200 }, Requires = { Quest = "green_3" } },
	{ Id = "island_architect", Kind = "Side", World = "island", Title = "Island Architect",
		Description = "Place 12 buildings on your island.",
		Objectives = { o("Build", 12) }, Rewards = { Coins = 3000, Crystals = 25, XP = 600 }, Requires = { Quest = "island_grow" } },
	{ Id = "island_industry", Kind = "Side", World = "island", Title = "Sky Industry",
		Description = "Upgrade generators 5 times and collect their production 10 times.",
		Objectives = { o("UpgradeBuilding", 5), o("CollectProduction", 10) }, Rewards = { Coins = 15000, Crystals = 30, XP = 1500 }, Requires = { Quest = "island_architect" } },
	{ Id = "social_neighbor", Kind = "Side", World = "social", Title = "Good Neighbor",
		Description = "Visit another player's island and leave a like.",
		Objectives = { o("VisitIsland", 1), o("LikeIsland", 1) }, Rewards = { Coins = 300, Crystals = 15, XP = 200 }, Requires = { Quest = "green_2" } },
	{ Id = "social_trader", Kind = "Side", World = "social", Title = "Fair Trade",
		Description = "Complete a trade with another player.",
		Objectives = { o("Trade", 1) }, Rewards = { Crystals = 20, XP = 400 }, Requires = { Quest = "green_5" } },
}

-- Per-world side missions are generated so every new world gets them for free.
local WORLD_SIDE = {
	{ Suffix = "chests", Title = "Treasure Map: %s", Description = "Open every treasure chest in %s.", Objective = "OpenChest", Amount = "Chests", Crystals = 20 },
	{ Suffix = "artifacts", Title = "Archaeologist: %s", Description = "Find every artifact hidden in %s.", Objective = "FindArtifact", Amount = "Artifacts", Crystals = 30 },
	{ Suffix = "atlas", Title = "Atlas Page: %s", Description = "Befriend 6 creatures from %s.", Objective = "OwnCreatures", Amount = 6, Crystals = 40 },
	{ Suffix = "cartographer", Title = "Cartographer: %s", Description = "Discover every landmark in %s.", Objective = "Discover", Amount = "Zones", Crystals = 25 },
}
Quests.WorldSideTemplates = WORLD_SIDE

-- Daily / weekly mission templates. Amounts are fixed; rewards scale with how
-- far you have progressed (Formulas.RewardScale) so they stay meaningful.
Quests.Daily = {
	{ Id = "d_harvest", Title = "Busy Hands", Objective = { Type = "Harvest", Amount = 80 }, Coins = 150, Crystals = 3, XP = 120 },
	{ Id = "d_harvest_world", Title = "Local Specialist", Objective = { Type = "Harvest", Amount = 50, World = "$highest" }, Coins = 180, Crystals = 3, XP = 140 },
	{ Id = "d_sell", Title = "Market Day", Objective = { Type = "Sell", Amount = "$sell" }, Coins = 120, Crystals = 3, XP = 100 },
	{ Id = "d_offer", Title = "Creature Caretaker", Objective = { Type = "Offer", Amount = 2 }, Coins = 160, Crystals = 4, XP = 120 },
	{ Id = "d_collect", Title = "Island Keeper", Objective = { Type = "CollectProduction", Amount = 3 }, Coins = 140, Crystals = 3, XP = 100 },
	{ Id = "d_anomaly", Title = "Anomaly Hunter", Objective = { Type = "Anomaly", Amount = 2 }, Coins = 200, Crystals = 5, XP = 150 },
	{ Id = "d_xp", Title = "Always Learning", Objective = { Type = "EarnXP", Amount = "$xp" }, Coins = 150, Crystals = 3, XP = 0 },
	{ Id = "d_build", Title = "Weekend Builder", Objective = { Type = "Build", Amount = 2 }, Coins = 150, Crystals = 3, XP = 120 },
}

Quests.Weekly = {
	{ Id = "w_harvest", Title = "Master Gatherer", Objective = { Type = "Harvest", Amount = 1200 }, Coins = 2500, Crystals = 25, XP = 1500 },
	{ Id = "w_coins", Title = "Sky Tycoon", Objective = { Type = "EarnCoins", Amount = "$weeklycoins" }, Coins = 2000, Crystals = 25, XP = 1200 },
	{ Id = "w_offer", Title = "Friend of All Creatures", Objective = { Type = "Offer", Amount = 12 }, Coins = 2500, Crystals = 30, XP = 1400 },
	{ Id = "w_anomaly", Title = "Anomaly Expert", Objective = { Type = "Anomaly", Amount = 10 }, Coins = 3000, Crystals = 30, XP = 1600 },
	{ Id = "w_daily", Title = "Dedicated Explorer", Objective = { Type = "DailyComplete", Amount = 10 }, Coins = 4000, Crystals = 40, XP = 2000 },
	{ Id = "w_collect", Title = "Island Tycoon", Objective = { Type = "CollectProduction", Amount = 20 }, Coins = 2500, Crystals = 25, XP = 1200 },
}

Quests.DailyCount = 3
Quests.WeeklyCount = 3

return Quests
