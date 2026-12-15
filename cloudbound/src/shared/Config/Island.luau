--[[
	Island
	Personal island expansion levels and cosmetic island themes.

	Radius is measured in grid cells (CellSize studs each). Buildings snap to the
	grid; the cells around the island center are reserved for the spawn plaza
	and the Sky Gate.
]]

local Island = {}

Island.CellSize = 8
Island.ReservedRadius = 1 -- cells within this radius of the center are the spawn plaza

Island.Levels = {
	{ Level = 1, Radius = 3, MaxBuildings = 5, Title = "Tiny Islet" },
	{ Level = 2, Radius = 4, MaxBuildings = 9, Title = "Cozy Isle", Cost = { Coins = 300, Resources = { cloud_cotton = 25 } } },
	{ Level = 3, Radius = 5, MaxBuildings = 14, Title = "Sky Garden", Cost = { Coins = 1800, Resources = { skywood = 50 } } },
	{ Level = 4, Radius = 6, MaxBuildings = 19, Title = "Crystal Haven", Cost = { Coins = 7000, Resources = { crystal_shard = 60 } }, Requires = { World = "crystal" } },
	{ Level = 5, Radius = 7, MaxBuildings = 24, Title = "Frosted Retreat", Cost = { Coins = 30000, Resources = { frost_ice = 70 } }, Requires = { World = "frozen" } },
	{ Level = 6, Radius = 8, MaxBuildings = 30, Title = "Ember Estate", Cost = { Coins = 140000, Resources = { magma_ore = 90 } }, Requires = { World = "lava" } },
	{ Level = 7, Radius = 9, MaxBuildings = 36, Title = "Prism Manor", Cost = { Coins = 550000, Resources = { rainbow_petal = 110 } }, Requires = { World = "rainbow" } },
	{ Level = 8, Radius = 10, MaxBuildings = 42, Title = "Sky Citadel", Cost = { Coins = 2200000, Resources = { ancient_stone = 130 } }, Requires = { World = "ruins" } },
	{ Level = 9, Radius = 11, MaxBuildings = 48, Title = "Twilight Domain", Cost = { Coins = 8500000, Resources = { shadow_essence = 150 } }, Requires = { World = "shadow" } },
	{ Level = 10, Radius = 12, MaxBuildings = 56, Title = "Floating Kingdom", Cost = { Coins = 32000000, Resources = { star_fragment = 180 } }, Requires = { World = "celestial" } },
}

-- Cosmetic themes swap the island's terrain materials (they reuse the world
-- palettes, so every world you unlock lets you bring a piece of it home).
Island.Themes = {
	{ Id = "meadow", Name = "Meadow", Icon = "🌿", Top = Enum.Material.Grass, Under = Enum.Material.Rock },
	{ Id = "crystal", Name = "Crystal", Icon = "💎", Top = Enum.Material.Salt, Under = Enum.Material.Pavement, Requires = { World = "crystal" } },
	{ Id = "frost", Name = "Frost", Icon = "❄️", Top = Enum.Material.Snow, Under = Enum.Material.Glacier, Requires = { World = "frozen" } },
	{ Id = "ember", Name = "Ember", Icon = "🌋", Top = Enum.Material.Basalt, Under = Enum.Material.CrackedLava, Requires = { World = "lava" } },
	{ Id = "candy", Name = "Candy", Icon = "🍬", Top = Enum.Material.LeafyGrass, Under = Enum.Material.Sandstone, Requires = { World = "rainbow" } },
	{ Id = "ancient", Name = "Ancient", Icon = "🏛️", Top = Enum.Material.Limestone, Under = Enum.Material.Cobblestone, Requires = { World = "ruins" } },
	{ Id = "night", Name = "Night", Icon = "🌑", Top = Enum.Material.Slate, Under = Enum.Material.Asphalt, Requires = { World = "shadow" } },
	{ Id = "celestial", Name = "Celestial", Icon = "👑", Top = Enum.Material.Concrete, Under = Enum.Material.Sand, Requires = { World = "celestial" } },
	{ Id = "ascendant", Name = "Ascendant", Icon = "✨", Top = Enum.Material.Grass, Under = Enum.Material.Glacier, Requires = { Ascension = 2 }, Aura = Color3.fromRGB(140, 200, 255) },
	{ Id = "starborn", Name = "Starborn", Icon = "🌠", Top = Enum.Material.Concrete, Under = Enum.Material.Glacier, Requires = { Ascension = 4 }, Aura = Color3.fromRGB(255, 220, 120) },
}

-- Plot layout around Green Cloud Island (plots are assigned on join).
Island.PlotCount = 12
Island.PlotRingRadius = 720
Island.PlotRingSpacing = 300 -- extra rings (only if a server has more players than PlotCount)
Island.PlotHeight = 60

return Island
