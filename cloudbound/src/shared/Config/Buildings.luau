--[[
	Buildings
	Everything that can be placed on a personal island.

	Size      : footprint in grid cells (Size x Size)
	Model     : procedural model id (Shared/Models/BuildingModels)
	Charm     : island charm; total charm gives a coin bonus (see Bonuses)
	Produces  : generators - { Resource = id, PerMinute = n } or { Coins = true, PerMinute = n }
	CapMinutes: storage capacity in minutes of production (offline production included)
	Display   : "Creatures" (shows up to N creatures) or "Artifact"
	Requires  : { World = id } | { IslandLevel = n } | { Ascension = n } | { Event = id }
	Limit     : how many of this building one island may hold
]]

local function c(r, g, b)
	return Color3.fromRGB(r, g, b)
end

local Buildings = {}

Buildings.Categories = {
	{ Id = "Production", Name = "Production", Icon = "⚙️" },
	{ Id = "Homes", Name = "Homes", Icon = "🏠" },
	{ Id = "Decor", Name = "Decor", Icon = "🌸" },
	{ Id = "Showcase", Name = "Showcase", Icon = "🏆" },
}

Buildings.List = {
	-- PRODUCTION --------------------------------------------------------------------------------
	{ Id = "cotton_farm", Name = "Cotton Farm", Category = "Production", Icon = "☁️", Size = 2, Model = "Farm", Colors = { c(245, 248, 255), c(150, 110, 70) },
		Cost = { Coins = 120, Resources = { cloud_cotton = 10 } }, Produces = { Resource = "cloud_cotton", PerMinute = 6 }, CapMinutes = 120, Limit = 3, Charm = 1,
		Description = "Grows fluffy Cloud Cotton while you explore." },
	{ Id = "berry_garden", Name = "Berry Garden", Category = "Production", Icon = "🍇", Size = 2, Model = "Garden", Colors = { c(104, 120, 255), c(90, 170, 70) },
		Cost = { Coins = 250, Resources = { sky_berry = 15 } }, Produces = { Resource = "sky_berry", PerMinute = 5 }, CapMinutes = 120, Limit = 3, Charm = 2,
		Description = "A little garden full of Sky Berry bushes." },
	{ Id = "lumber_mill", Name = "Lumber Mill", Category = "Production", Icon = "⛏️", Size = 2, Model = "Mill", Colors = { c(150, 104, 66), c(200, 80, 60) },
		Cost = { Coins = 600, Resources = { skywood = 30 } }, Produces = { Resource = "skywood", PerMinute = 4 }, CapMinutes = 120, Limit = 3, Charm = 1,
		Requires = { IslandLevel = 2 }, Description = "Turns fallen branches into Skywood." },
	{ Id = "coin_fountain", Name = "Coin Fountain", Category = "Production", Icon = "💰", Size = 2, Model = "CoinFountain", Colors = { c(255, 210, 70), c(200, 220, 255) },
		Cost = { Coins = 5000, Resources = { crystal_shard = 25 } }, Produces = { Coins = true, PerMinute = 30 }, CapMinutes = 180, Limit = 2, Charm = 5,
		Requires = { World = "crystal" }, Description = "Produces coins - more as you unlock more worlds." },
	{ Id = "crystal_drill", Name = "Crystal Drill", Category = "Production", Icon = "🔷", Size = 2, Model = "Drill", Colors = { c(120, 200, 255), c(110, 110, 130) },
		Cost = { Coins = 5000, Resources = { crystal_shard = 40 } }, Produces = { Resource = "crystal_shard", PerMinute = 4 }, CapMinutes = 120, Limit = 3, Charm = 1,
		Requires = { World = "crystal" }, Description = "Drills Crystal Shards out of the island core." },
	{ Id = "frost_condenser", Name = "Frost Condenser", Category = "Production", Icon = "🧊", Size = 2, Model = "Drill", Colors = { c(170, 225, 255), c(220, 240, 255) },
		Cost = { Coins = 40000, Resources = { frost_ice = 50 } }, Produces = { Resource = "frost_ice", PerMinute = 3 }, CapMinutes = 120, Limit = 3, Charm = 2,
		Requires = { World = "frozen" }, Description = "Freezes moisture from the clouds into Frost Ice." },
	{ Id = "magma_forge", Name = "Magma Forge", Category = "Production", Icon = "🌋", Size = 2, Model = "Forge", Colors = { c(255, 96, 40), c(60, 50, 55) },
		Cost = { Coins = 250000, Resources = { magma_ore = 60 } }, Produces = { Resource = "magma_ore", PerMinute = 3 }, CapMinutes = 120, Limit = 3, Charm = 2,
		Requires = { World = "lava" }, Description = "A tiny volcano that smelts Magma Ore." },
	{ Id = "rainbow_loom", Name = "Rainbow Loom", Category = "Production", Icon = "🌸", Size = 2, Model = "Garden", Colors = { c(255, 150, 200), c(150, 240, 200) },
		Cost = { Coins = 1000000, Resources = { rainbow_petal = 80 } }, Produces = { Resource = "rainbow_petal", PerMinute = 3 }, CapMinutes = 120, Limit = 3, Charm = 4,
		Requires = { World = "rainbow" }, Description = "Weaves sunlight into Rainbow Petals." },
	{ Id = "relic_excavator", Name = "Relic Excavator", Category = "Production", Icon = "🏺", Size = 2, Model = "Drill", Colors = { c(205, 186, 150), c(120, 100, 80) },
		Cost = { Coins = 4000000, Resources = { ancient_stone = 90 } }, Produces = { Resource = "ancient_stone", PerMinute = 2.5 }, CapMinutes = 120, Limit = 3, Charm = 2,
		Requires = { World = "ruins" }, Description = "Digs up Ancient Stone from forgotten foundations." },
	{ Id = "void_siphon", Name = "Void Siphon", Category = "Production", Icon = "🌑", Size = 2, Model = "Forge", Colors = { c(90, 60, 150), c(30, 24, 44) },
		Cost = { Coins = 15000000, Resources = { shadow_essence = 100 } }, Produces = { Resource = "shadow_essence", PerMinute = 2.5 }, CapMinutes = 120, Limit = 3, Charm = 3,
		Requires = { World = "shadow" }, Description = "Pulls Shadow Essence out of thin air." },
	{ Id = "star_collector", Name = "Star Collector", Category = "Production", Icon = "⭐", Size = 2, Model = "CoinFountain", Colors = { c(255, 240, 150), c(250, 246, 235) },
		Cost = { Coins = 60000000, Resources = { star_fragment = 110 } }, Produces = { Resource = "star_fragment", PerMinute = 2 }, CapMinutes = 120, Limit = 3, Charm = 5,
		Requires = { World = "celestial" }, Description = "Catches falling stars every night." },

	-- HOMES ---------------------------------------------------------------------------------------
	{ Id = "cozy_hut", Name = "Cozy Hut", Category = "Homes", Icon = "🏠", Size = 2, Model = "Hut", Colors = { c(190, 140, 90), c(200, 80, 60) },
		Cost = { Coins = 150, Resources = { skywood = 15 } }, Charm = 5, Limit = 4, Description = "A snug first home on your island." },
	{ Id = "cloud_cottage", Name = "Cloud Cottage", Category = "Homes", Icon = "🏡", Size = 2, Model = "Cottage", Colors = { c(250, 250, 255), c(90, 140, 230) },
		Cost = { Coins = 2500, Resources = { skywood = 60, crystal_shard = 20 } }, Charm = 10, Limit = 4, Requires = { World = "crystal" },
		Description = "A white cottage with a sky-blue roof." },
	{ Id = "frost_lodge", Name = "Frost Lodge", Category = "Homes", Icon = "🏔️", Size = 3, Model = "Lodge", Colors = { c(130, 90, 60), c(240, 248, 255) },
		Cost = { Coins = 30000, Resources = { frost_ice = 60, skywood = 80 } }, Charm = 16, Limit = 3, Requires = { World = "frozen" },
		Description = "A warm lodge with a snowy roof." },
	{ Id = "sky_manor", Name = "Sky Manor", Category = "Homes", Icon = "🏰", Size = 3, Model = "Manor", Colors = { c(255, 230, 240), c(255, 140, 190) },
		Cost = { Coins = 400000, Resources = { rainbow_petal = 80, obsidian = 40 } }, Charm = 25, Limit = 2, Requires = { World = "rainbow" },
		Description = "A grand manor with pastel towers." },
	{ Id = "floating_castle", Name = "Floating Castle", Category = "Homes", Icon = "🏯", Size = 3, Model = "Castle", Colors = { c(214, 200, 160), c(80, 110, 200) },
		Cost = { Coins = 8000000, Resources = { ancient_stone = 150, sky_gold = 60 } }, Charm = 40, Limit = 1, Requires = { World = "ruins" },
		Description = "The pride of any floating kingdom." },
	{ Id = "celestial_palace", Name = "Celestial Palace", Category = "Homes", Icon = "👑", Size = 3, Model = "Palace", Colors = { c(250, 246, 235), c(255, 210, 90) },
		Cost = { Coins = 60000000, Resources = { star_fragment = 150, aether_core = 40 } }, Charm = 60, Limit = 1, Requires = { World = "celestial" },
		Description = "A palace of gold and starlight." },

	-- DECOR ---------------------------------------------------------------------------------------
	{ Id = "flower_bed", Name = "Flower Bed", Category = "Decor", Icon = "🌷", Size = 1, Model = "FlowerBed", Colors = { c(255, 120, 160), c(110, 190, 80) },
		Cost = { Coins = 60, Resources = { sky_berry = 5 } }, Charm = 1, Limit = 20, Description = "Colorful flowers." },
	{ Id = "sky_lamp", Name = "Sky Lamp", Category = "Decor", Icon = "💡", Size = 1, Model = "Lamp", Colors = { c(60, 60, 70), c(255, 230, 150) },
		Cost = { Coins = 100, Resources = { skywood = 5 } }, Charm = 1, Limit = 20, Description = "Lights up your island at night." },
	{ Id = "oak_tree", Name = "Sky Oak", Category = "Decor", Icon = "🌳", Size = 1, Model = "Tree", Colors = { c(110, 190, 80), c(120, 85, 55) },
		Cost = { Coins = 150, Resources = { skywood = 10 } }, Charm = 2, Limit = 20, Description = "A sturdy little tree." },
	{ Id = "wooden_fence", Name = "Fence", Category = "Decor", Icon = "🚧", Size = 1, Model = "Fence", Colors = { c(170, 125, 80), c(150, 105, 65) },
		Cost = { Coins = 40, Resources = { skywood = 4 } }, Charm = 1, Limit = 40, Description = "Keep the creatures in. Or out." },
	{ Id = "bench", Name = "Bench", Category = "Decor", Icon = "🛋️", Size = 1, Model = "Bench", Colors = { c(170, 125, 80), c(60, 60, 70) },
		Cost = { Coins = 120, Resources = { skywood = 8 } }, Charm = 1, Limit = 20, Description = "Sit down and watch the clouds." },
	{ Id = "fountain", Name = "Cloud Fountain", Category = "Decor", Icon = "⛲", Size = 2, Model = "Fountain", Colors = { c(220, 225, 235), c(120, 200, 255) },
		Cost = { Coins = 1500, Resources = { cloud_cotton = 50 } }, Charm = 6, Limit = 4, Description = "A fountain that sprays tiny clouds." },
	{ Id = "crystal_lamp", Name = "Crystal Lamp", Category = "Decor", Icon = "🔮", Size = 1, Model = "CrystalLamp", Colors = { c(150, 210, 255), c(200, 170, 255) },
		Cost = { Coins = 1200, Resources = { crystal_shard = 10 } }, Charm = 3, Limit = 20, Requires = { World = "crystal" }, Description = "A glowing crystal on a pedestal." },
	{ Id = "ice_sculpture", Name = "Ice Sculpture", Category = "Decor", Icon = "🧊", Size = 1, Model = "IceSculpture", Colors = { c(180, 230, 255), c(240, 250, 255) },
		Cost = { Coins = 12000, Resources = { frost_ice = 20 } }, Charm = 5, Limit = 12, Requires = { World = "frozen" }, Description = "A creature carved from glacier ice." },
	{ Id = "lava_lamp", Name = "Lava Lamp", Category = "Decor", Icon = "🕯️", Size = 1, Model = "LavaLamp", Colors = { c(255, 100, 40), c(60, 50, 55) },
		Cost = { Coins = 60000, Resources = { magma_ore = 20 } }, Charm = 7, Limit = 12, Requires = { World = "lava" }, Description = "Warm, bubbling and mesmerizing." },
	{ Id = "rainbow_arch", Name = "Rainbow Arch", Category = "Decor", Icon = "🌈", Size = 2, Model = "RainbowArch", Colors = { c(255, 120, 160), c(120, 200, 255) },
		Cost = { Coins = 300000, Resources = { rainbow_petal = 30 } }, Charm = 12, Limit = 6, Requires = { World = "rainbow" }, Description = "Your own personal rainbow." },
	{ Id = "ancient_pillar", Name = "Ancient Pillar", Category = "Decor", Icon = "🏛️", Size = 1, Model = "Pillar", Colors = { c(214, 200, 160), c(255, 200, 60) },
		Cost = { Coins = 900000, Resources = { ancient_stone = 30 } }, Charm = 10, Limit = 12, Requires = { World = "ruins" }, Description = "A restored pillar from the ruins." },
	{ Id = "shadow_lantern", Name = "Shadow Lantern", Category = "Decor", Icon = "🏮", Size = 1, Model = "ShadowLantern", Colors = { c(40, 30, 60), c(190, 140, 255) },
		Cost = { Coins = 3000000, Resources = { shadow_essence = 25 } }, Charm = 14, Limit = 12, Requires = { World = "shadow" }, Description = "It glows with violet moonlight." },
	{ Id = "star_beacon", Name = "Star Beacon", Category = "Decor", Icon = "🌟", Size = 1, Model = "StarBeacon", Colors = { c(250, 246, 235), c(255, 230, 130) },
		Cost = { Coins = 12000000, Resources = { star_fragment = 25 } }, Charm = 18, Limit = 12, Requires = { World = "celestial" }, Description = "A beam of starlight reaching the sky." },
	{ Id = "frostlight_tree", Name = "Frostlight Tree", Category = "Decor", Icon = "🎄", Size = 2, Model = "FestiveTree", Colors = { c(40, 130, 70), c(255, 90, 110) },
		Cost = { Resources = { frostlight_ornament = 150 } }, Charm = 15, Limit = 2, Requires = { Event = "frostlight" },
		Description = "Festival exclusive - stays on your island forever." },
	{ Id = "ascendant_statue", Name = "Ascendant Statue", Category = "Decor", Icon = "🗽", Size = 2, Model = "Statue", Colors = { c(240, 240, 255), c(140, 200, 255) },
		Cost = { Coins = 25000 }, Charm = 20, Limit = 2, Requires = { Ascension = 1 }, Description = "Celebrates your first Sky Ascension." },
	{ Id = "starlit_obelisk", Name = "Starlit Obelisk", Category = "Decor", Icon = "🗼", Size = 1, Model = "Obelisk", Colors = { c(40, 50, 120), c(255, 230, 130) },
		Cost = { Coins = 250000 }, Charm = 30, Limit = 4, Requires = { Ascension = 3 }, Description = "Only the thrice-ascended may build these." },

	-- SHOWCASE ------------------------------------------------------------------------------------
	{ Id = "creature_habitat", Name = "Creature Habitat", Category = "Showcase", Icon = "🐾", Size = 2, Model = "Habitat", Colors = { c(120, 200, 110), c(255, 230, 150) },
		Cost = { Coins = 800, Resources = { skywood = 20 } }, Charm = 4, Limit = 6, Display = "Creatures", DisplaySlots = 3,
		Description = "Show off up to 3 of your creatures to visitors." },
	{ Id = "artifact_pedestal", Name = "Artifact Pedestal", Category = "Showcase", Icon = "🏺", Size = 1, Model = "Pedestal", Colors = { c(230, 225, 215), c(255, 210, 90) },
		Cost = { Coins = 1500, Resources = { cloud_cotton = 30 } }, Charm = 3, Limit = 16, Display = "Artifact",
		Description = "Display one of the artifacts you discovered." },
}

-- Generator upgrade levels: output multiplier and cost multiplier per level.
Buildings.MaxGeneratorLevel = 5
Buildings.LevelOutput = { 1, 1.6, 2.4, 3.4, 4.8 }
Buildings.LevelCost = { 0, 2.5, 6, 14, 32 } -- x base cost to reach that level

-- Charm -> coin bonus
Buildings.CharmBonusPerPoint = 0.004
Buildings.CharmBonusMax = 0.30

-- Refund when removing a building
Buildings.RefundFraction = 0.75

return Buildings
