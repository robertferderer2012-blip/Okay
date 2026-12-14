--[[
	SKY ASCENSION
	Prestige system. Ascending resets short-term progress in exchange for
	permanent power, cosmetics, new challenges and new long-term goals.

	KEPT forever: creatures (+ bond), Atlas discoveries, artifacts, achievements,
	titles/cosmetics, crystals, island layout, island level and buildings,
	landmark discoveries, puzzle solutions, ascension talents.
	RESET: level & XP, coins, resources, gatherer tier, coin upgrades, world
	unlocks (unless World Memory), treasure chests (they refill with bigger rewards),
	story quests (replayable with bigger rewards).
]]

local Ascension = {}

-- Requirements for rank N+1 (index = rank you are about to reach).
-- Ranks past the end of this table reuse the last entry.
Ascension.Requirements = {
	{ Level = 30, World = "rainbow" },
	{ Level = 34, World = "ruins" },
	{ Level = 38, World = "shadow" },
	{ Level = 42, World = "celestial" },
	{ Level = 46, World = "celestial" },
	{ Level = 50, World = "celestial" },
}

-- Aether Stars granted = Base + per level above requirement + per unlocked world
Ascension.StarsBase = 3
Ascension.StarsPerLevel = 0.25
Ascension.StarsPerWorld = 1

-- Each rank multiplies rewards from chests/quests on the next run
Ascension.RewardBoostPerRank = 0.5

-- Permanent talents bought with Aether Stars
Ascension.Talents = {
	{ Id = "harvest_mastery", Name = "Harvest Mastery", Icon = "🧺", Max = 10, Cost = { 1, 1, 2, 2, 3, 3, 4, 4, 5, 6 },
		Effect = "Yield", PerLevel = 0.15, Description = "+15% harvest yield per level." },
	{ Id = "coin_mastery", Name = "Golden Touch", Icon = "💰", Max = 10, Cost = { 1, 1, 2, 2, 3, 3, 4, 4, 5, 6 },
		Effect = "Coins", PerLevel = 0.15, Description = "+15% coins per level." },
	{ Id = "wisdom", Name = "Ancient Wisdom", Icon = "📘", Max = 5, Cost = { 1, 2, 3, 4, 5 },
		Effect = "XP", PerLevel = 0.15, Description = "+15% experience per level." },
	{ Id = "island_bloom", Name = "Island Bloom", Icon = "🌸", Max = 5, Cost = { 1, 2, 3, 4, 5 },
		Effect = "Production", PerLevel = 0.20, Description = "+20% island production per level." },
	{ Id = "head_start", Name = "Head Start", Icon = "🚀", Max = 3, Cost = { 2, 4, 6 },
		Effect = "StartTool", PerLevel = 1, Description = "Start each ascension with a better gatherer (+1 tier per level)." },
	{ Id = "world_memory", Name = "World Memory", Icon = "🧠", Max = 4, Cost = { 2, 3, 5, 8 },
		Effect = "KeepWorlds", PerLevel = 1, Description = "Keep your first N+1 worlds unlocked when ascending." },
	{ Id = "kindred_spirits", Name = "Kindred Spirits", Icon = "💞", Max = 2, Cost = { 4, 8 },
		Effect = "Slots", PerLevel = 1, Description = "+1 creature slot per level." },
	{ Id = "fortune", Name = "Sky Fortune", Icon = "🍀", Max = 5, Cost = { 1, 2, 3, 4, 5 },
		Effect = "Luck", PerLevel = 0.03, Description = "+3% lucky double harvest chance per level." },
}

-- Permanent cosmetic rewards per rank
Ascension.RankRewards = {
	[1] = { Title = "Ascended", Aura = "sky", Text = "Sky aura, 'Ascended' title, Ascendant Statue, Sky Trials and Starlit creatures unlocked" },
	[2] = { Aura = "dawn", IslandTheme = "ascendant", Text = "Dawn aura and the Ascendant island theme" },
	[3] = { Title = "Starborn", Aura = "starlight", Text = "Starlight aura, 'Starborn' title and Starlit Obelisks" },
	[4] = { Aura = "aurora", IslandTheme = "starborn", Text = "Aurora aura and the Starborn island theme" },
	[5] = { Title = "Sky Sovereign", Aura = "sovereign", Text = "Sovereign aura and the 'Sky Sovereign' title" },
}

Ascension.Auras = {
	sky = { Name = "Sky Aura", Color = Color3.fromRGB(140, 200, 255) },
	dawn = { Name = "Dawn Aura", Color = Color3.fromRGB(255, 190, 120) },
	starlight = { Name = "Starlight Aura", Color = Color3.fromRGB(255, 240, 160) },
	aurora = { Name = "Aurora Aura", Color = Color3.fromRGB(120, 255, 200) },
	sovereign = { Name = "Sovereign Aura", Color = Color3.fromRGB(200, 120, 255) },
	frostlight = { Name = "Frostlight Aura", Color = Color3.fromRGB(255, 110, 120) },
}

-- Sky Trials: timed harvesting challenges (unlocked at rank 1).
Ascension.Trial = {
	Duration = 90,
	Targets = { Bronze = 60, Silver = 100, Gold = 150 }, -- harvests within the duration
	RankScaling = 0.05, -- targets +5% per ascension rank above 1
	Rewards = {
		Bronze = { Crystals = 10, Stars = 0 },
		Silver = { Crystals = 25, Stars = 1 },
		Gold = { Crystals = 50, Stars = 2 },
	},
	Cooldown = 600,
}

-- Starlit variants (rank 1+): offer a known creature 3x its offering to awaken it.
Ascension.StarlitOfferingMultiplier = 3
Ascension.StarlitTraitBonus = 0.25

return Ascension
