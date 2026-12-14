--[[
	Resources
	Every harvestable / ownable material. To add a resource: add an entry here,
	reference its Id from a world's Resources list, and (optionally) use it in
	recipes. Ids are saved in player data, so never rename an existing Id.

	Fields
		Tier   : gatherer tier required to harvest the node
		Value  : base sell price in coins
		Xp     : experience per harvest
		Node   : visual node archetype (see server/World/Nodes)
		Rare   : rare nodes spawn less often, yield less but are worth much more
		Sellable (default true)
]]

local function c(r, g, b)
	return Color3.fromRGB(r, g, b)
end

local Resources = {
	-- GREEN CLOUD ISLAND ---------------------------------------------------
	{ Id = "cloud_cotton", Name = "Cloud Cotton", World = "green", Tier = 1, Value = 2, Xp = 2, Icon = "☁️", Color = c(245, 248, 255), Node = "Puff" },
	{ Id = "sky_berry", Name = "Sky Berry", World = "green", Tier = 1, Value = 3, Xp = 2, Icon = "🍇", Color = c(104, 120, 255), Node = "Bush" },
	{ Id = "skywood", Name = "Skywood", World = "green", Tier = 1, Value = 5, Xp = 3, Icon = "🌲", Color = c(150, 104, 66), Node = "Log" },
	{ Id = "sunpetal", Name = "Sunpetal", World = "green", Tier = 1, Value = 30, Xp = 12, Icon = "🌼", Color = c(255, 214, 64), Node = "Flower", Rare = true },

	-- CRYSTAL KINGDOM ------------------------------------------------------
	{ Id = "crystal_shard", Name = "Crystal Shard", World = "crystal", Tier = 2, Value = 12, Xp = 5, Icon = "🔷", Color = c(120, 200, 255), Node = "Cluster" },
	{ Id = "prism_dust", Name = "Prism Dust", World = "crystal", Tier = 2, Value = 18, Xp = 6, Icon = "✨", Color = c(255, 170, 240), Node = "Mound" },
	{ Id = "amethyst", Name = "Amethyst", World = "crystal", Tier = 2, Value = 30, Xp = 8, Icon = "🟣", Color = c(160, 90, 230), Node = "Cluster" },
	{ Id = "starlight_gem", Name = "Starlight Gem", World = "crystal", Tier = 2, Value = 160, Xp = 35, Icon = "🌟", Color = c(255, 250, 200), Node = "Orb", Rare = true },

	-- FROZEN SKY -----------------------------------------------------------
	{ Id = "frost_ice", Name = "Frost Ice", World = "frozen", Tier = 3, Value = 38, Xp = 10, Icon = "🧊", Color = c(170, 225, 255), Node = "Block" },
	{ Id = "snowflower", Name = "Snowflower", World = "frozen", Tier = 3, Value = 50, Xp = 12, Icon = "❄️", Color = c(235, 245, 255), Node = "Flower" },
	{ Id = "glacier_pearl", Name = "Glacier Pearl", World = "frozen", Tier = 3, Value = 75, Xp = 15, Icon = "🐚", Color = c(200, 240, 255), Node = "Shell" },
	{ Id = "aurora_shard", Name = "Aurora Shard", World = "frozen", Tier = 3, Value = 420, Xp = 70, Icon = "🌌", Color = c(110, 255, 190), Node = "Orb", Rare = true },

	-- LAVA DIMENSION -------------------------------------------------------
	{ Id = "magma_ore", Name = "Magma Ore", World = "lava", Tier = 4, Value = 95, Xp = 18, Icon = "🌋", Color = c(255, 96, 40), Node = "Rock" },
	{ Id = "ember_coal", Name = "Ember Coal", World = "lava", Tier = 4, Value = 120, Xp = 20, Icon = "🔥", Color = c(255, 150, 60), Node = "Mound" },
	{ Id = "obsidian", Name = "Obsidian", World = "lava", Tier = 4, Value = 170, Xp = 24, Icon = "⬛", Color = c(40, 30, 50), Node = "Cluster" },
	{ Id = "phoenix_ember", Name = "Phoenix Ember", World = "lava", Tier = 4, Value = 950, Xp = 110, Icon = "☄️", Color = c(255, 200, 80), Node = "Orb", Rare = true },

	-- RAINBOW PARADISE -----------------------------------------------------
	{ Id = "rainbow_petal", Name = "Rainbow Petal", World = "rainbow", Tier = 5, Value = 230, Xp = 30, Icon = "🌸", Color = c(255, 150, 200), Node = "Flower" },
	{ Id = "sugar_cloud", Name = "Sugar Cloud", World = "rainbow", Tier = 5, Value = 280, Xp = 33, Icon = "🍬", Color = c(255, 210, 240), Node = "Puff" },
	{ Id = "prism_fruit", Name = "Prism Fruit", World = "rainbow", Tier = 5, Value = 380, Xp = 38, Icon = "🍑", Color = c(255, 170, 90), Node = "Tree" },
	{ Id = "wishstone", Name = "Wishstone", World = "rainbow", Tier = 5, Value = 2100, Xp = 160, Icon = "🌈", Color = c(255, 255, 255), Node = "Orb", Rare = true },

	-- ANCIENT SKY RUINS ----------------------------------------------------
	{ Id = "ancient_stone", Name = "Ancient Stone", World = "ruins", Tier = 6, Value = 520, Xp = 45, Icon = "🗿", Color = c(196, 186, 160), Node = "Block" },
	{ Id = "relic_fragment", Name = "Relic Fragment", World = "ruins", Tier = 6, Value = 680, Xp = 50, Icon = "🏺", Color = c(205, 130, 80), Node = "Mound" },
	{ Id = "sky_gold", Name = "Sky Gold", World = "ruins", Tier = 6, Value = 940, Xp = 56, Icon = "🔶", Color = c(255, 200, 60), Node = "Rock" },
	{ Id = "sun_tablet", Name = "Sun Tablet", World = "ruins", Tier = 6, Value = 4600, Xp = 230, Icon = "📜", Color = c(255, 230, 150), Node = "Orb", Rare = true },

	-- SHADOW DIMENSION -----------------------------------------------------
	{ Id = "shadow_essence", Name = "Shadow Essence", World = "shadow", Tier = 7, Value = 1250, Xp = 65, Icon = "🌑", Color = c(90, 60, 150), Node = "Orb" },
	{ Id = "void_crystal", Name = "Void Crystal", World = "shadow", Tier = 7, Value = 1650, Xp = 72, Icon = "🔮", Color = c(130, 40, 200), Node = "Cluster" },
	{ Id = "moonstone", Name = "Moonstone", World = "shadow", Tier = 7, Value = 2300, Xp = 80, Icon = "🌙", Color = c(200, 210, 255), Node = "Rock" },
	{ Id = "eclipse_pearl", Name = "Eclipse Pearl", World = "shadow", Tier = 7, Value = 10500, Xp = 320, Icon = "⚫", Color = c(20, 10, 30), Node = "Shell", Rare = true },

	-- CELESTIAL KINGDOM ----------------------------------------------------
	{ Id = "star_fragment", Name = "Star Fragment", World = "celestial", Tier = 8, Value = 3100, Xp = 90, Icon = "⭐", Color = c(255, 240, 150), Node = "Cluster" },
	{ Id = "celestial_silk", Name = "Celestial Silk", World = "celestial", Tier = 8, Value = 4200, Xp = 100, Icon = "🧵", Color = c(220, 230, 255), Node = "Cocoon" },
	{ Id = "aether_core", Name = "Aether Core", World = "celestial", Tier = 8, Value = 5700, Xp = 112, Icon = "💫", Color = c(170, 220, 255), Node = "Orb" },
	{ Id = "nova_heart", Name = "Nova Heart", World = "celestial", Tier = 8, Value = 26000, Xp = 450, Icon = "☀️", Color = c(255, 180, 90), Node = "Orb", Rare = true },

	-- SEASONAL EVENT: FROSTLIGHT FESTIVAL ----------------------------------
	{ Id = "frostlight_ornament", Name = "Frostlight Ornament", World = "frostlight", Tier = 1, Value = 0, Xp = 6, Icon = "🔔", Color = c(255, 90, 110), Node = "Orb", Sellable = false, Event = "frostlight" },
}

return Resources
