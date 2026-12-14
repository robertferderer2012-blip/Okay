--[[
	Props
	Decorative and environmental props, one builder per Kind used in
	Config/Worlds Props lists. Each builder places itself at a ground CFrame.
	Interactive props are tagged for the systems that drive them:
		BouncePad (client launches the player), Lava (server hazard), Geyser.
]]

local CollectionService = game:GetService("CollectionService")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Build = require(Shared:WaitForChild("Models"):WaitForChild("Build"))

local Props = {}

local function rgb(r, g, b)
	return Color3.fromRGB(r, g, b)
end

local SMOOTH = Enum.Material.SmoothPlastic
local NEON = Enum.Material.Neon
local GLASS = Enum.Material.Glass
local WOOD = Enum.Material.Wood
local GRASS = Enum.Material.Grass
local ROCK = Enum.Material.Rock

local function vary(rng: Random, color: Color3, amount: number): Color3
	local h, s, v = color:ToHSV()
	return Color3.fromHSV((h + (rng:NextNumber() - 0.5) * amount) % 1, s, math.clamp(v + (rng:NextNumber() - 0.5) * amount, 0, 1))
end

local Builders = {}

function Builders.Tree(parent, cf, rng)
	local m = Build.Model("Tree", parent)
	local h = 7 + rng:NextNumber() * 6
	Build.Cylinder(m, "Trunk", h, 1.6, cf * CFrame.new(0, h / 2, 0), rgb(120, 85, 55), WOOD, true)
	local leaf = vary(rng, rgb(100, 190, 80), 0.08)
	Build.Ball(m, "Leaves", 7 + rng:NextNumber() * 3, cf * CFrame.new(0, h + 1.5, 0), leaf, GRASS)
	Build.Ball(m, "Leaves", 5, cf * CFrame.new(2, h + 0.5, 1), leaf, GRASS)
	Build.Ball(m, "Leaves", 4.5, cf * CFrame.new(-2, h + 2.5, -1), leaf, GRASS)
	return m
end

function Builders.Bush(parent, cf, rng)
	local m = Build.Model("Bush", parent)
	local c = vary(rng, rgb(90, 170, 75), 0.06)
	Build.Ball(m, "Bush", 3 + rng:NextNumber() * 2, cf * CFrame.new(0, 1.2, 0), c, GRASS)
	Build.Ball(m, "Bush", 2.4, cf * CFrame.new(1.4, 0.9, 0.5), c, GRASS)
	return m
end

function Builders.Flower(parent, cf, rng, _theme)
	local m = Build.Model("Flower", parent)
	local palette = { rgb(255, 120, 160), rgb(255, 230, 90), rgb(180, 130, 255), rgb(255, 255, 255), rgb(120, 200, 255) }
	local color = palette[rng:NextInteger(1, #palette)]
	Build.Block(m, "Stem", Vector3.new(0.15, 1.2, 0.15), cf * CFrame.new(0, 0.6, 0), rgb(90, 160, 70), GRASS)
	Build.Ball(m, "Bloom", 0.7, cf * CFrame.new(0, 1.3, 0), color, SMOOTH)
	return m
end

function Builders.Rock(parent, cf, rng, theme)
	local m = Build.Model("Rock", parent)
	local color = vary(rng, theme and theme.UnderColor or rgb(130, 120, 110), 0.05)
	local s = 3 + rng:NextNumber() * 5
	Build.Block(m, "Rock", Vector3.new(s, s * 0.7, s * 0.9), cf * CFrame.new(0, s * 0.25, 0) * CFrame.Angles(rng:NextNumber() * 0.4, rng:NextNumber() * 3, rng:NextNumber() * 0.4), color, ROCK, true)
	Build.Block(m, "Rock", Vector3.new(s * 0.6, s * 0.5, s * 0.5), cf * CFrame.new(s * 0.5, s * 0.15, 0) * CFrame.Angles(0.3, rng:NextNumber() * 3, 0.2), color, ROCK, true)
	return m
end

local function bouncePad(part: BasePart, power: number)
	part:SetAttribute("Launch", Vector3.new(0, power, 0))
	CollectionService:AddTag(part, "BouncePad")
end

function Builders.Mushroom(parent, cf, rng)
	local m = Build.Model("Mushroom", parent)
	local cap = vary(rng, rgb(255, 90, 110), 0.1)
	Build.Cylinder(m, "Stalk", 3, 1.6, cf * CFrame.new(0, 1.5, 0), rgb(250, 240, 220), SMOOTH, true)
	local top = Build.Ball(m, "Cap", Vector3.new(6, 2.4, 6), cf * CFrame.new(0, 3.4, 0), cap, SMOOTH, true)
	for i = 1, 4 do
		Build.Ball(m, "Spot", 0.8, cf * CFrame.new(math.cos(i * 1.6) * 1.8, 4.3, math.sin(i * 1.6) * 1.8), rgb(255, 255, 255), SMOOTH)
	end
	bouncePad(top, 115)
	return m
end

function Builders.Windmill(parent, cf, _rng)
	local m = Build.Model("Windmill", parent)
	Build.Cylinder(m, "Tower", 16, 7, cf * CFrame.new(0, 8, 0), rgb(240, 235, 225), Enum.Material.Plaster, true)
	Build.Spike(m, "Roof", 5, 8, cf * CFrame.new(0, 16, 0), rgb(200, 80, 60), SMOOTH)
	local hub = Build.Cylinder(m, "Hub", 1, 1.4, cf * CFrame.new(0, 13, -4) * CFrame.Angles(math.pi / 2, 0, 0), rgb(120, 85, 55), WOOD)
	local blades = Build.Model("Blades", m)
	for i = 0, 3 do
		Build.Block(blades, "Blade", Vector3.new(1.4, 9, 0.2), cf * CFrame.new(0, 13, -4.6) * CFrame.Angles(0, 0, i * math.pi / 2) * CFrame.new(0, 4.5, 0), rgb(250, 250, 250), SMOOTH)
	end
	blades:SetAttribute("SpinAxis", "Z")
	blades:SetAttribute("Spin", 0.6)
	hub.Name = "Hub"
	return m
end

function Builders.Crystal(parent, cf, rng, _theme)
	local m = Build.Model("Crystal", parent)
	local palette = { rgb(150, 210, 255), rgb(200, 150, 255), rgb(255, 170, 230) }
	local color = palette[rng:NextInteger(1, #palette)]
	local n = rng:NextInteger(2, 4)
	for i = 1, n do
		local h = 3 + rng:NextNumber() * 7
		local spike = Build.Spike(m, "Spike", h, 1.2 + rng:NextNumber(), cf * CFrame.new((i - n / 2) * 1.2, 0, rng:NextNumber() * 2 - 1) * CFrame.Angles(rng:NextNumber() * 0.5 - 0.25, 0, rng:NextNumber() * 0.5 - 0.25), color, GLASS)
		for _, part in spike:GetChildren() do
			(part :: BasePart).Transparency = 0.15
		end
	end
	if rng:NextNumber() < 0.3 then
		Build.Light(m:FindFirstChildWhichIsA("Model"):FindFirstChildWhichIsA("BasePart") :: BasePart, color, 12, 1)
	end
	return m
end

function Builders.CrystalTree(parent, cf, rng)
	local m = Build.Model("CrystalTree", parent)
	local h = 8 + rng:NextNumber() * 5
	Build.Cylinder(m, "Trunk", h, 1.3, cf * CFrame.new(0, h / 2, 0), rgb(235, 230, 255), Enum.Material.Marble, true)
	local color = vary(rng, rgb(170, 140, 255), 0.12)
	for i = 1, 5 do
		local a = i / 5 * math.pi * 2
		local leaf = Build.Ball(m, "Gem", 2.6, cf * CFrame.new(math.cos(a) * 2.2, h + 0.5 + (i % 2), math.sin(a) * 2.2), color, GLASS)
		leaf.Transparency = 0.2
	end
	local core = Build.Ball(m, "Core", 2.4, cf * CFrame.new(0, h + 1.5, 0), color, NEON)
	Build.Light(core, color, 14, 1)
	return m
end

function Builders.SnowPine(parent, cf, rng)
	local m = Build.Model("SnowPine", parent)
	local h = 2.5
	Build.Cylinder(m, "Trunk", h, 1.2, cf * CFrame.new(0, h / 2, 0), rgb(110, 80, 55), WOOD, true)
	local green = vary(rng, rgb(60, 120, 80), 0.05)
	local layers = rng:NextInteger(3, 5)
	for i = 1, layers do
		local w = 8 - i * 1.4
		Build.Cylinder(m, "Layer", 2.2, w, cf * CFrame.new(0, h + i * 2, 0), green, GRASS, i == 1)
		Build.Cylinder(m, "Snow", 0.5, w * 0.85, cf * CFrame.new(0, h + i * 2 + 1.2, 0), rgb(245, 250, 255), Enum.Material.Snow)
	end
	return m
end

function Builders.IceSpike(parent, cf, rng)
	local m = Build.Model("IceSpike", parent)
	local spike = Build.Spike(m, "Ice", 4 + rng:NextNumber() * 8, 2 + rng:NextNumber() * 1.5, cf * CFrame.Angles(rng:NextNumber() * 0.4 - 0.2, 0, rng:NextNumber() * 0.4 - 0.2), rgb(190, 235, 255), Enum.Material.Ice)
	for _, child in spike:GetChildren() do
		local part = child :: BasePart
		part.Transparency = 0.2
		part.CanCollide = true
	end
	return m
end

function Builders.Snowman(parent, cf, _rng)
	local m = Build.Model("Snowman", parent)
	Build.Ball(m, "Base", 4, cf * CFrame.new(0, 2, 0), rgb(250, 252, 255), Enum.Material.Snow, true)
	Build.Ball(m, "Middle", 3, cf * CFrame.new(0, 4.8, 0), rgb(250, 252, 255), Enum.Material.Snow, true)
	Build.Ball(m, "Head", 2.2, cf * CFrame.new(0, 6.9, 0), rgb(250, 252, 255), Enum.Material.Snow, true)
	Build.Wedge(m, "Nose", Vector3.new(0.3, 0.3, 1), cf * CFrame.new(0, 6.9, -1.4) * CFrame.Angles(0, math.pi, 0), rgb(255, 140, 40), SMOOTH)
	Build.Cylinder(m, "Hat", 1.2, 1.6, cf * CFrame.new(0, 8.4, 0), rgb(40, 40, 50), SMOOTH)
	Build.Block(m, "Scarf", Vector3.new(2.6, 0.4, 2.6), cf * CFrame.new(0, 6, 0), rgb(220, 60, 60), Enum.Material.Fabric)
	return m
end

function Builders.LavaRock(parent, cf, rng)
	local m = Build.Model("LavaRock", parent)
	local s = 4 + rng:NextNumber() * 6
	Build.Block(m, "Rock", Vector3.new(s, s * 0.8, s), cf * CFrame.new(0, s * 0.3, 0) * CFrame.Angles(rng:NextNumber() * 0.5, rng:NextNumber() * 3, rng:NextNumber() * 0.5), rgb(55, 45, 45), Enum.Material.Basalt, true)
	local vein = Build.Block(m, "Vein", Vector3.new(s * 0.2, s * 0.9, s * 1.02), cf * CFrame.new(0, s * 0.3, 0) * CFrame.Angles(0, rng:NextNumber() * 3, 0.3), rgb(255, 110, 40), NEON)
	vein.CastShadow = false
	return m
end

function Builders.DeadTree(parent, cf, rng)
	local m = Build.Model("DeadTree", parent)
	local h = 6 + rng:NextNumber() * 5
	local color = rgb(70, 60, 60)
	Build.Cylinder(m, "Trunk", h, 1.2, cf * CFrame.new(0, h / 2, 0), color, WOOD, true)
	for i = 1, 3 do
		local a = i * 2.1
		Build.Block(m, "Branch", Vector3.new(0.5, 3.5, 0.5), cf * CFrame.new(math.cos(a) * 1.2, h - i * 1.2, math.sin(a) * 1.2) * CFrame.Angles(math.sin(a) * 0.8, 0, math.cos(a) * 0.8), color, WOOD)
	end
	return m
end

function Builders.LavaPool(parent, cf, rng)
	local m = Build.Model("LavaPool", parent)
	local r = 10 + rng:NextNumber() * 8
	Build.Cylinder(m, "Rim", 1, r * 2 + 3, cf * CFrame.new(0, 0.3, 0), rgb(50, 40, 40), Enum.Material.Basalt, true)
	local lava = Build.Cylinder(m, "Lava", 1, r * 2, cf * CFrame.new(0, 0.55, 0), rgb(255, 100, 30), NEON, true)
	lava.CanTouch = true
	Build.Light(lava, rgb(255, 120, 40), 24, 2)
	Build.Particles(lava, "Fire", nil, 2)
	CollectionService:AddTag(lava, "Lava")
	return m
end

function Builders.Geyser(parent, cf, _rng)
	local m = Build.Model("Geyser", parent)
	Build.Cylinder(m, "Cone", 2, 6, cf * CFrame.new(0, 1, 0), rgb(60, 50, 50), Enum.Material.Basalt, true)
	local vent = Build.Cylinder(m, "Vent", 0.5, 4, cf * CFrame.new(0, 2.2, 0), rgb(255, 140, 40), NEON, true)
	vent.CanTouch = true
	local fx = Build.Particles(vent, "Fire", nil, 2.5)
	fx.Speed = NumberRange.new(20, 30)
	fx.Rate = 40
	fx.Enabled = false
	vent:SetAttribute("Launch", Vector3.new(0, 160, 0))
	CollectionService:AddTag(vent, "Geyser")
	return m
end

function Builders.CandyTree(parent, cf, rng)
	local m = Build.Model("CandyTree", parent)
	local h = 6 + rng:NextNumber() * 4
	Build.Cylinder(m, "Trunk", h, 1.2, cf * CFrame.new(0, h / 2, 0), rgb(255, 240, 240), SMOOTH, true)
	for i = 1, 3 do
		Build.Cylinder(m, "Stripe", 0.5, 1.3, cf * CFrame.new(0, i * h / 4, 0), rgb(255, 90, 120), SMOOTH)
	end
	local palette = { rgb(255, 170, 220), rgb(170, 230, 255), rgb(200, 255, 200), rgb(255, 230, 150) }
	Build.Ball(m, "Cotton", 7, cf * CFrame.new(0, h + 2, 0), palette[rng:NextInteger(1, #palette)], SMOOTH)
	return m
end

function Builders.Lollipop(parent, cf, rng)
	local m = Build.Model("Lollipop", parent)
	Build.Cylinder(m, "Stick", 6, 0.4, cf * CFrame.new(0, 3, 0), rgb(255, 255, 255), SMOOTH, true)
	local palette = { rgb(255, 100, 150), rgb(120, 200, 255), rgb(255, 210, 80), rgb(160, 255, 160) }
	local candy = Build.Cylinder(m, "Candy", 0.8, 4, cf * CFrame.new(0, 7.4, 0) * CFrame.Angles(math.pi / 2, 0, 0), palette[rng:NextInteger(1, #palette)], SMOOTH)
	candy:SetAttribute("Spin", 0.3)
	return m
end

function Builders.RainbowArch(parent, cf, _rng)
	local m = Build.Model("RainbowArch", parent)
	local colors = { rgb(255, 90, 90), rgb(255, 180, 70), rgb(255, 240, 100), rgb(110, 230, 120), rgb(90, 180, 255), rgb(170, 110, 255) }
	for band, color in colors do
		local radius = 16 - band * 1.2
		for i = 0, 14 do
			local a = i / 14 * math.pi
			Build.Block(m, "Band", Vector3.new(1.2, 2.8, 2), cf * CFrame.new(math.cos(a) * radius, math.sin(a) * radius, 0) * CFrame.Angles(0, 0, a), color, NEON, band == 1)
		end
	end
	return m
end

function Builders.Column(parent, cf, rng, _theme)
	local m = Build.Model("Column", parent)
	local h = 6 + rng:NextNumber() * 10
	local color = rgb(225, 215, 190)
	local broken = rng:NextNumber() < 0.4
	Build.Block(m, "Plinth", Vector3.new(4, 1, 4), cf * CFrame.new(0, 0.5, 0), color, Enum.Material.Limestone, true)
	Build.Cylinder(m, "Shaft", h, 2.6, cf * CFrame.new(0, h / 2 + 1, 0) * CFrame.Angles(0, 0, if broken then 0.08 else 0), color, Enum.Material.Limestone, true)
	if not broken then
		Build.Block(m, "Capital", Vector3.new(3.6, 1, 3.6), cf * CFrame.new(0, h + 1.5, 0), color, Enum.Material.Limestone, true)
	else
		Build.Cylinder(m, "Fallen", 5, 2.6, cf * CFrame.new(3, 1.3, 1) * CFrame.Angles(0, rng:NextNumber() * 3, math.pi / 2), color, Enum.Material.Limestone, true)
	end
	return m
end

function Builders.Arch(parent, cf, _rng)
	local m = Build.Model("Arch", parent)
	local color = rgb(215, 200, 170)
	for side = -1, 1, 2 do
		Build.Block(m, "Pillar", Vector3.new(3, 14, 3), cf * CFrame.new(side * 7, 7, 0), color, Enum.Material.Limestone, true)
	end
	Build.Block(m, "Lintel", Vector3.new(18, 3, 3.6), cf * CFrame.new(0, 15.5, 0), color, Enum.Material.Limestone, true)
	Build.Block(m, "Glyph", Vector3.new(3, 1.4, 0.2), cf * CFrame.new(0, 15.5, -1.85), rgb(90, 220, 255), NEON)
	return m
end

function Builders.Statue(parent, cf, _rng)
	local m = Build.Model("Statue", parent)
	local color = rgb(200, 190, 170)
	Build.Block(m, "Plinth", Vector3.new(5, 2, 5), cf * CFrame.new(0, 1, 0), color, Enum.Material.Limestone, true)
	Build.Block(m, "Body", Vector3.new(3, 6, 2), cf * CFrame.new(0, 5, 0), color, Enum.Material.Limestone, true)
	Build.Block(m, "Head", Vector3.new(2, 2, 2), cf * CFrame.new(0, 9, 0), color, Enum.Material.Limestone, true)
	for side = -1, 1, 2 do
		Build.Wedge(m, "Wing", Vector3.new(0.6, 5, 3), cf * CFrame.new(side * 2.2, 6, 1) * CFrame.Angles(0, side * 0.4, side * 0.3), color, Enum.Material.Limestone)
	end
	return m
end

function Builders.ShadowSpire(parent, cf, rng)
	local m = Build.Model("ShadowSpire", parent)
	local spike = Build.Spike(m, "Spire", 8 + rng:NextNumber() * 12, 2.5 + rng:NextNumber() * 2, cf * CFrame.Angles(rng:NextNumber() * 0.3 - 0.15, 0, rng:NextNumber() * 0.3 - 0.15), rgb(40, 30, 60), Enum.Material.Slate)
	for _, part in spike:GetChildren() do
		(part :: BasePart).CanCollide = true
	end
	if rng:NextNumber() < 0.4 then
		local glow = Build.Ball(m, "Glow", 0.8, cf * CFrame.new(0, 3, 0), rgb(170, 90, 255), NEON)
		Build.Light(glow, rgb(170, 90, 255), 10, 1)
	end
	return m
end

function Builders.Lantern(parent, cf, rng)
	local m = Build.Model("Lantern", parent)
	Build.Block(m, "Post", Vector3.new(0.5, 7, 0.5), cf * CFrame.new(0, 3.5, 0), rgb(40, 35, 45), Enum.Material.Metal, true)
	Build.Block(m, "Arm", Vector3.new(0.3, 0.3, 1.8), cf * CFrame.new(0, 7, -0.8), rgb(40, 35, 45), Enum.Material.Metal)
	local palette = { rgb(255, 210, 140), rgb(190, 140, 255), rgb(140, 220, 255) }
	local color = palette[rng:NextInteger(1, #palette)]
	local glow = Build.Ball(m, "Light", 1.2, cf * CFrame.new(0, 6.2, -1.6), color, NEON)
	Build.Light(glow, color, 20, 1.6)
	return m
end

function Builders.StarPillar(parent, cf, rng)
	local m = Build.Model("StarPillar", parent)
	local h = 8 + rng:NextNumber() * 8
	Build.Cylinder(m, "Shaft", h, 2.2, cf * CFrame.new(0, h / 2, 0), rgb(250, 246, 235), Enum.Material.Marble, true)
	Build.Cylinder(m, "Ring", 0.6, 2.8, cf * CFrame.new(0, h * 0.7, 0), rgb(255, 215, 100), Enum.Material.Foil)
	local star = Build.Ball(m, "Star", 1.6, cf * CFrame.new(0, h + 1.8, 0), rgb(255, 245, 190), NEON)
	star:SetAttribute("Bob", 0.6)
	Build.Light(star, rgb(255, 235, 160), 16, 1.2)
	return m
end

function Builders.Cloudlet(parent, cf, rng)
	local m = Build.Model("Cloudlet", parent)
	local lift = 6 + rng:NextNumber() * 10
	for i = 1, 3 do
		Build.Ball(m, "Puff", 3 + rng:NextNumber() * 2, cf * CFrame.new((i - 2) * 2.2, lift + rng:NextNumber(), 0), rgb(255, 252, 245), SMOOTH)
	end
	m:SetAttribute("Bob", 0.8)
	return m
end

function Builders.GiftPile(parent, cf, rng)
	local m = Build.Model("GiftPile", parent)
	local palette = { rgb(220, 50, 60), rgb(60, 160, 90), rgb(255, 210, 80), rgb(90, 140, 255) }
	for i = 1, 3 do
		local s = 1.6 + rng:NextNumber() * 1.4
		local color = palette[rng:NextInteger(1, #palette)]
		local box = Build.Block(m, "Gift", Vector3.new(s, s, s), cf * CFrame.new((i - 2) * 1.8, s / 2, rng:NextNumber()) * CFrame.Angles(0, rng:NextNumber(), 0), color, SMOOTH, true)
		Build.Block(m, "Ribbon", Vector3.new(s + 0.05, s + 0.05, 0.3), box.CFrame, rgb(255, 255, 255), SMOOTH)
	end
	return m
end

Props.Builders = Builders

function Props.Place(kind: string, parent: Instance, cf: CFrame, rng: Random, theme)
	local builder = Builders[kind]
	if not builder then
		warn("[Props] unknown prop kind " .. tostring(kind))
		return nil
	end
	return builder(parent, cf, rng, theme)
end

-- Kinds that need extra clearance around them
Props.Footprint = {
	Windmill = 14, LavaPool = 20, RainbowArch = 18, Arch = 12, Geyser = 6, Tree = 6, CrystalTree = 6,
	SnowPine = 6, Mushroom = 6, Statue = 5, Column = 4,
}

return Props
