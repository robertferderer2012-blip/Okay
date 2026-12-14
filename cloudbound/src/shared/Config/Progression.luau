--[[
	Progression
	Gatherer tools, coin/crystal upgrades and movement abilities.

	Tools   : Tier N harvests nodes of Tier <= N. Recipes use the previous world's
	          resources, so unlocking a world -> buying its gatherer is the natural
	          next step.
	Upgrades: leveled, each level has a clear numeric effect shown in the UI.
	Abilities: one-time unlocks (some from quests, some purchasable).
]]

local Progression = {}

Progression.MaxLevel = 100

Progression.Tools = {
	{ Tier = 1, Name = "Twig Gatherer", Power = 1, Color = Color3.fromRGB(170, 120, 70), Cost = { Coins = 0 } },
	{ Tier = 2, Name = "Crystal Gatherer", Power = 2.2, Color = Color3.fromRGB(130, 200, 255),
		Cost = { Coins = 900, Resources = { skywood = 40, sky_berry = 30 } } },
	{ Tier = 3, Name = "Frostbite Gatherer", Power = 4, Color = Color3.fromRGB(200, 240, 255),
		Cost = { Coins = 9000, Resources = { crystal_shard = 60, amethyst = 25 } } },
	{ Tier = 4, Name = "Magma Gatherer", Power = 7, Color = Color3.fromRGB(255, 110, 40),
		Cost = { Coins = 60000, Resources = { frost_ice = 80, glacier_pearl = 30 } } },
	{ Tier = 5, Name = "Prism Gatherer", Power = 12, Color = Color3.fromRGB(255, 150, 220),
		Cost = { Coins = 260000, Resources = { magma_ore = 100, obsidian = 40 } } },
	{ Tier = 6, Name = "Relic Gatherer", Power = 20, Color = Color3.fromRGB(230, 200, 120),
		Cost = { Coins = 1100000, Resources = { rainbow_petal = 120, prism_fruit = 50 } } },
	{ Tier = 7, Name = "Umbral Gatherer", Power = 34, Color = Color3.fromRGB(130, 70, 220),
		Cost = { Coins = 4200000, Resources = { ancient_stone = 140, sky_gold = 60 } } },
	{ Tier = 8, Name = "Astral Gatherer", Power = 56, Color = Color3.fromRGB(255, 235, 150),
		Cost = { Coins = 17000000, Resources = { shadow_essence = 160, moonstone = 70 } } },
}

-- Cost(level) = Base * Growth ^ (level - 1) where level is the level being bought.
Progression.Upgrades = {
	{ Id = "swift_hands", Name = "Swift Hands", Icon = "⚡", Currency = "Coins", Base = 150, Growth = 2.6, Max = 10,
		Effect = "Cooldown", PerLevel = 0.06, Description = "Resource nodes regrow faster for you." },
	{ Id = "lucky_find", Name = "Lucky Find", Icon = "🍀", Currency = "Coins", Base = 400, Growth = 2.8, Max = 10,
		Effect = "Luck", PerLevel = 0.03, Description = "Chance to harvest double." },
	{ Id = "market_savvy", Name = "Market Savvy", Icon = "💰", Currency = "Coins", Base = 600, Growth = 2.9, Max = 10,
		Effect = "Coins", PerLevel = 0.05, Description = "Sell resources for more coins." },
	{ Id = "green_thumb", Name = "Green Thumb", Icon = "🌱", Currency = "Coins", Base = 1000, Growth = 2.9, Max = 10,
		Effect = "Production", PerLevel = 0.10, Description = "Island generators produce more." },
	{ Id = "sky_boots", Name = "Sky Boots", Icon = "👟", Currency = "Coins", Base = 300, Growth = 3.2, Max = 6,
		Effect = "Speed", PerLevel = 1.5, Description = "Run faster across the islands." },
	{ Id = "creature_bond", Name = "Creature Bond", Icon = "💞", Currency = "Crystals", Base = 40, Growth = 2.2, Max = 4,
		Effect = "Slots", PerLevel = 1, Description = "Equip one more creature at the same time." },
	{ Id = "scholar", Name = "Sky Scholar", Icon = "📘", Currency = "Crystals", Base = 30, Growth = 2, Max = 5,
		Effect = "XP", PerLevel = 0.06, Description = "Earn more experience from everything." },
}

Progression.BaseCreatureSlots = 2

Progression.Abilities = {
	{ Id = "cloud_hop", Name = "Cloud Hop", Icon = "🦘", Key = "Space (in air)", Description = "Jump again in mid-air.",
		Unlock = { Quest = "green_3" } },
	{ Id = "sky_glide", Name = "Sky Glide", Icon = "🍃", Key = "Hold Space while falling", Description = "Glide gently through the air.",
		Unlock = { Level = 8, Crystals = 40 } },
	{ Id = "wind_dash", Name = "Wind Dash", Icon = "💨", Key = "Q / Dash button", Description = "Dash forward in a burst of wind.",
		Unlock = { Quest = "frozen_3" } },
	{ Id = "ember_ward", Name = "Ember Ward", Icon = "🛡️", Key = "Passive", Description = "Walk through lava pools unharmed.",
		Unlock = { Quest = "lava_2" } },
	{ Id = "shadow_sight", Name = "Shadow Sight", Icon = "👁️", Key = "F / Sight button", Description = "Reveal hidden paths and secrets.",
		Unlock = { Quest = "shadow_2" } },
	{ Id = "star_leap", Name = "Star Leap", Icon = "🌠", Key = "R / Leap button", Description = "Launch yourself high into the sky.",
		Unlock = { Quest = "celestial_3" } },
}

return Progression
