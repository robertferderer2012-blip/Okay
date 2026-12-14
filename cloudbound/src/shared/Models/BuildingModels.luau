--[[
	BuildingModels
	Procedural models for every island building. Shared so the client can
	render an exact placement preview ("ghost") with the same builder.

	Each builder receives (model, footprint studs, c1, c2) and builds around the
	origin with the ground at Y = 0, facing -Z. Unknown model ids fall back to a
	generic crate so new content always renders.
]]

local Shared = script.Parent.Parent
local Content = require(Shared:WaitForChild("Content"))
local Build = require(script.Parent:WaitForChild("Build"))

local BuildingModels = {}

local WOOD = Enum.Material.Wood
local PLANKS = Enum.Material.WoodPlanks
local BRICK = Enum.Material.Brick
local STONE = Enum.Material.Slate
local SMOOTH = Enum.Material.SmoothPlastic
local NEON = Enum.Material.Neon
local GLASS = Enum.Material.Glass
local GRASS = Enum.Material.Grass
local MARBLE = Enum.Material.Marble
local METAL = Enum.Material.Metal

local function rgb(r, g, b)
	return Color3.fromRGB(r, g, b)
end

local function roof(m, width, depth, y, height, color, material)
	-- two wedges forming a pitched roof
	Build.Wedge(m, "Roof", Vector3.new(width, height, depth / 2), CFrame.new(0, y + height / 2, -depth / 4) * CFrame.Angles(0, math.pi, 0), color, material, true)
	Build.Wedge(m, "Roof", Vector3.new(width, height, depth / 2), CFrame.new(0, y + height / 2, depth / 4), color, material, true)
end

local function door(m, y, z, color)
	Build.Block(m, "Door", Vector3.new(2.2, 3.4, 0.3), CFrame.new(0, y + 1.7, z), color or rgb(110, 75, 45), WOOD)
end

local function window(m, cf, glow)
	local w = Build.Block(m, "Window", Vector3.new(1.6, 1.6, 0.2), cf, if glow then rgb(255, 230, 160) else rgb(170, 220, 255), if glow then NEON else GLASS)
	w.Transparency = if glow then 0.1 else 0.3
end

local function crate(m, cf, color)
	Build.Block(m, "Crate", Vector3.new(1.6, 1.6, 1.6), cf, color or rgb(170, 125, 80), PLANKS, true)
end

local Builders = {}

function Builders.Farm(m, fp, c1, c2)
	Build.Block(m, "Soil", Vector3.new(fp - 1, 0.6, fp - 1), CFrame.new(0, 0.3, 0), rgb(110, 80, 55), Enum.Material.Ground, true)
	for x = -1, 1 do
		for z = -1, 1 do
			local cf = CFrame.new(x * (fp / 3.6), 1.2, z * (fp / 3.6))
			Build.Block(m, "Stem", Vector3.new(0.2, 1.2, 0.2), cf * CFrame.new(0, -0.3, 0), rgb(110, 170, 80), GRASS)
			Build.Ball(m, "Cotton", 1.3, cf * CFrame.new(0, 0.6, 0), c1, SMOOTH)
		end
	end
	for side = -1, 1, 2 do
		Build.Block(m, "Fence", Vector3.new(fp - 0.5, 1, 0.3), CFrame.new(0, 0.9, side * (fp / 2 - 0.4)), c2, WOOD, true)
	end
end

function Builders.Garden(m, fp, c1, c2)
	Build.Block(m, "Bed", Vector3.new(fp - 1, 0.8, fp - 1), CFrame.new(0, 0.4, 0), rgb(140, 100, 70), PLANKS, true)
	Build.Block(m, "Soil", Vector3.new(fp - 2, 0.3, fp - 2), CFrame.new(0, 0.85, 0), rgb(90, 65, 45), Enum.Material.Ground)
	for i = 1, 5 do
		local angle = i * 1.3
		local cf = CFrame.new(math.cos(angle) * fp * 0.22, 1.9, math.sin(angle) * fp * 0.22)
		Build.Ball(m, "Bush", 2.2, cf, c2, GRASS)
		for j = 1, 3 do
			Build.Ball(m, "Berry", 0.45, cf * CFrame.new(math.cos(j * 2) * 0.9, 0.4 + j * 0.15, math.sin(j * 2) * 0.9), c1, SMOOTH)
		end
	end
end

function Builders.Mill(m, fp, c1, c2)
	Build.Block(m, "Platform", Vector3.new(fp - 1, 0.6, fp - 1), CFrame.new(0, 0.3, 0), rgb(150, 115, 80), PLANKS, true)
	Build.Block(m, "Shed", Vector3.new(fp * 0.5, 4, fp * 0.45), CFrame.new(-fp * 0.15, 2.6, 0), c1, PLANKS, true)
	roof(m, fp * 0.5 + 1, fp * 0.45 + 1, 4.6, 2, c2, SMOOTH)
	for i = 0, 3 do
		Build.Cylinder(m, "Log", fp * 0.3, 1, CFrame.new(fp * 0.25, 1.1 + (i % 2) * 0.9, -2 + i * 1.2) * CFrame.Angles(0, 0, math.pi / 2), rgb(130, 90, 55), WOOD)
	end
	local saw = Build.Cylinder(m, "Saw", 0.2, 2.6, CFrame.new(fp * 0.25, 2.6, 3) * CFrame.Angles(math.pi / 2, 0, 0), rgb(190, 190, 200), METAL)
	saw:SetAttribute("Spin", 2)
end

function Builders.CoinFountain(m, fp, c1, c2)
	Build.Cylinder(m, "Basin", 1.2, fp - 2, CFrame.new(0, 0.6, 0), c2, MARBLE, true)
	local water = Build.Cylinder(m, "Water", 0.2, fp - 3, CFrame.new(0, 1.15, 0), rgb(120, 200, 255), GLASS)
	water.Transparency = 0.3
	Build.Cylinder(m, "Pillar", 3.5, 1.2, CFrame.new(0, 2.8, 0), c2, MARBLE, true)
	local coin = Build.Cylinder(m, "BigCoin", 0.5, 3, CFrame.new(0, 6, 0) * CFrame.Angles(math.pi / 2, 0, 0), c1, NEON)
	coin:SetAttribute("Spin", 1.5)
	coin:SetAttribute("Bob", 0.4)
	Build.Light(coin, c1, 14, 1.4)
	Build.Particles(coin, "Stars", c1, 1)
end

function Builders.Drill(m, fp, c1, c2)
	Build.Block(m, "Base", Vector3.new(fp - 2, 1.2, fp - 2), CFrame.new(0, 0.6, 0), c2, METAL, true)
	for side = -1, 1, 2 do
		Build.Block(m, "Strut", Vector3.new(0.6, 7, 0.6), CFrame.new(side * (fp / 2 - 2), 4.6, 0), c2, METAL, true)
	end
	Build.Block(m, "Beam", Vector3.new(fp - 3, 0.8, 0.8), CFrame.new(0, 8, 0), c2, METAL, true)
	local bit = Build.Spike(m, "Bit", 5, 2, CFrame.new(0, 2.2, 0), c1, NEON)
	bit:SetAttribute("Spin", 3)
	for i = 1, 3 do
		Build.Spike(m, "Gem", 1.6, 0.8, CFrame.new(-fp * 0.3 + i, 1.2, fp * 0.3), c1, GLASS)
	end
end

function Builders.Forge(m, fp, c1, c2)
	Build.Cylinder(m, "Base", 1.5, fp - 2, CFrame.new(0, 0.75, 0), c2, STONE, true)
	for i = 1, 4 do
		local s = fp - 2 - i * 2.2
		Build.Cylinder(m, "Cone", 1.4, math.max(s, 2), CFrame.new(0, 1.5 + i * 1.3, 0), c2, STONE, true)
	end
	local lava = Build.Ball(m, "Glow", 2.4, CFrame.new(0, 7.3, 0), c1, NEON)
	Build.Light(lava, c1, 16, 2)
	Build.Particles(lava, if c1.R > c1.B then "Fire" else "Shadow", c1, 1.4)
end

function Builders.Hut(m, fp, c1, c2)
	Build.Block(m, "Floor", Vector3.new(fp - 2, 0.6, fp - 2), CFrame.new(0, 0.3, 0), rgb(150, 110, 75), PLANKS, true)
	Build.Block(m, "Walls", Vector3.new(fp - 4, 5, fp - 4), CFrame.new(0, 3.1, 0), c1, PLANKS, true)
	roof(m, fp - 2.5, fp - 2.5, 5.6, 3, c2, SMOOTH)
	door(m, 0.6, -(fp - 4) / 2 - 0.1)
	window(m, CFrame.new((fp - 4) / 2 + 0.1, 3.5, 0) * CFrame.Angles(0, math.pi / 2, 0), true)
	Build.Block(m, "Chimney", Vector3.new(1, 3, 1), CFrame.new(fp * 0.2, 8, fp * 0.15), rgb(140, 120, 110), BRICK, true)
end

function Builders.Cottage(m, fp, c1, c2)
	Build.Block(m, "Floor", Vector3.new(fp - 1.5, 0.6, fp - 1.5), CFrame.new(0, 0.3, 0), rgb(200, 200, 210), Enum.Material.Cobblestone, true)
	Build.Block(m, "Walls", Vector3.new(fp - 3, 6, fp - 4), CFrame.new(0, 3.6, 0.5), c1, Enum.Material.Plaster, true)
	roof(m, fp - 1.5, fp - 2.5, 6.6, 3.5, c2, SMOOTH)
	door(m, 0.6, -(fp - 4) / 2 + 0.4, c2)
	for side = -1, 1, 2 do
		window(m, CFrame.new(side * 3.5, 3.8, -(fp - 4) / 2 + 0.4), true)
	end
	for i = 1, 4 do
		Build.Ball(m, "Cloud", 1.6 + i * 0.2, CFrame.new(-fp / 2 + 1 + i * 0.9, 9.6 + (i % 2) * 0.4, 1), rgb(250, 250, 255), SMOOTH)
	end
end

function Builders.Lodge(m, fp, c1, c2)
	Build.Block(m, "Floor", Vector3.new(fp - 2, 1, fp - 2), CFrame.new(0, 0.5, 0), rgb(120, 110, 105), STONE, true)
	for i = 0, 5 do
		Build.Cylinder(m, "Log", fp - 4, 1.2, CFrame.new(0, 1.6 + i * 1.1, 0) * CFrame.Angles(0, 0, math.pi / 2) * CFrame.Angles(0, 0, 0), c1, WOOD, true)
	end
	Build.Block(m, "Walls", Vector3.new(fp - 5, 6.6, fp - 5), CFrame.new(0, 4.3, 0), c1, WOOD, true)
	roof(m, fp - 1, fp - 1, 7.6, 5, c2, Enum.Material.Snow)
	door(m, 1, -(fp - 5) / 2 - 0.1)
	window(m, CFrame.new(-4, 4.5, -(fp - 5) / 2 - 0.1), true)
	window(m, CFrame.new(4, 4.5, -(fp - 5) / 2 - 0.1), true)
	Build.Block(m, "Chimney", Vector3.new(1.6, 5, 1.6), CFrame.new(fp * 0.25, 11, 0), rgb(130, 120, 115), STONE, true)
	Build.Particles(Build.Block(m, "Smoke", Vector3.new(1, 0.2, 1), CFrame.new(fp * 0.25, 13.6, 0), rgb(130, 120, 115), STONE), "Smoke", nil, 1.2)
end

function Builders.Manor(m, fp, c1, c2)
	Build.Block(m, "Floor", Vector3.new(fp - 1, 0.8, fp - 1), CFrame.new(0, 0.4, 0), rgb(240, 230, 240), MARBLE, true)
	Build.Block(m, "Hall", Vector3.new(fp - 8, 9, fp - 6), CFrame.new(0, 5.3, 1), c1, Enum.Material.Plaster, true)
	roof(m, fp - 7, fp - 5, 9.8, 4, c2, SMOOTH)
	for side = -1, 1, 2 do
		local x = side * (fp / 2 - 3)
		Build.Cylinder(m, "Tower", 12, 5, CFrame.new(x, 6.4, -2), c1, Enum.Material.Plaster, true)
		Build.Spike(m, "Spire", 5, 5.6, CFrame.new(x, 12.4, -2), c2, SMOOTH)
		window(m, CFrame.new(x, 8, -4.6), true)
	end
	door(m, 0.8, -(fp - 6) / 2 + 0.9, c2)
	window(m, CFrame.new(0, 7.5, -(fp - 6) / 2 + 0.9), true)
end

function Builders.Castle(m, fp, c1, c2)
	Build.Block(m, "Floor", Vector3.new(fp, 1, fp), CFrame.new(0, 0.5, 0), rgb(150, 140, 125), STONE, true)
	Build.Block(m, "Keep", Vector3.new(fp - 10, 13, fp - 10), CFrame.new(0, 7.5, 0), c1, BRICK, true)
	for x = -1, 1, 2 do
		for z = -1, 1, 2 do
			local cf = CFrame.new(x * (fp / 2 - 2.5), 0, z * (fp / 2 - 2.5))
			Build.Cylinder(m, "Tower", 16, 5, cf * CFrame.new(0, 8.5, 0), c1, BRICK, true)
			Build.Spike(m, "Roof", 6, 6, cf * CFrame.new(0, 16.5, 0), c2, SMOOTH)
		end
		Build.Block(m, "Wall", Vector3.new(fp - 5, 6, 1.2), CFrame.new(0, 4, x * (fp / 2 - 2.5)), c1, BRICK, true)
		Build.Block(m, "Wall", Vector3.new(1.2, 6, fp - 5), CFrame.new(x * (fp / 2 - 2.5), 4, 0), c1, BRICK, true)
	end
	local flag = Build.Block(m, "Flag", Vector3.new(0.2, 2, 3), CFrame.new(0, 16.5, 1.5), c2, SMOOTH)
	flag:SetAttribute("Sway", 0.2)
	Build.Block(m, "Pole", Vector3.new(0.3, 4, 0.3), CFrame.new(0, 16, 0), rgb(80, 80, 90), METAL)
	door(m, 1, -(fp - 10) / 2 - 0.1)
end

function Builders.Palace(m, fp, c1, c2)
	Build.Block(m, "Floor", Vector3.new(fp, 1, fp), CFrame.new(0, 0.5, 0), c1, MARBLE, true)
	Build.Block(m, "Steps", Vector3.new(fp - 4, 1, fp - 4), CFrame.new(0, 1.5, 0), c1, MARBLE, true)
	Build.Cylinder(m, "Dome Base", 8, fp - 10, CFrame.new(0, 6, 0), c1, MARBLE, true)
	Build.Ball(m, "Dome", fp - 10, CFrame.new(0, 10, 0), c2, Enum.Material.Foil)
	local orb = Build.Ball(m, "Orb", 2.5, CFrame.new(0, 10 + (fp - 10) / 2 + 1.5, 0), rgb(255, 250, 220), NEON)
	Build.Light(orb, c2, 24, 2)
	Build.Particles(orb, "Stars", c2, 1.5)
	for i = 0, 7 do
		local a = i / 8 * math.pi * 2
		Build.Cylinder(m, "Column", 9, 1.2, CFrame.new(math.cos(a) * (fp / 2 - 2), 6.5, math.sin(a) * (fp / 2 - 2)), c1, MARBLE, true)
	end
end

function Builders.FlowerBed(m, fp, c1, c2)
	Build.Block(m, "Bed", Vector3.new(fp - 1, 0.6, fp - 1), CFrame.new(0, 0.3, 0), rgb(120, 85, 60), PLANKS, true)
	for i = 1, 6 do
		local a = i * 1.1
		local cf = CFrame.new(math.cos(a) * 2, 1, math.sin(a) * 2)
		Build.Block(m, "Stem", Vector3.new(0.15, 1, 0.15), cf, c2, GRASS)
		Build.Ball(m, "Bloom", 0.8, cf * CFrame.new(0, 0.6, 0), if i % 2 == 0 then c1 else rgb(255, 230, 100), SMOOTH)
	end
end

function Builders.Lamp(m, _fp, c1, c2)
	Build.Cylinder(m, "Post", 6, 0.5, CFrame.new(0, 3, 0), c1, METAL, true)
	Build.Block(m, "Arm", Vector3.new(0.3, 0.3, 1.5), CFrame.new(0, 6, -0.6), c1, METAL)
	local bulb = Build.Ball(m, "Bulb", 1.2, CFrame.new(0, 5.5, -1.2), c2, NEON)
	Build.Light(bulb, c2, 18, 1.6)
end

function Builders.Tree(m, _fp, c1, c2)
	Build.Cylinder(m, "Trunk", 5, 1.2, CFrame.new(0, 2.5, 0), c2, WOOD, true)
	Build.Ball(m, "Leaves", 4.5, CFrame.new(0, 6, 0), c1, GRASS)
	Build.Ball(m, "Leaves", 3, CFrame.new(1.2, 7.4, 0.5), c1, GRASS)
	Build.Ball(m, "Leaves", 2.8, CFrame.new(-1, 7, -0.8), c1, GRASS)
end

function Builders.Fence(m, fp, c1, c2)
	for x = -1, 1, 2 do
		Build.Block(m, "Post", Vector3.new(0.6, 3, 0.6), CFrame.new(x * (fp / 2 - 0.4), 1.5, 0), c2, WOOD, true)
	end
	Build.Block(m, "Rail", Vector3.new(fp, 0.4, 0.3), CFrame.new(0, 2.2, 0), c1, PLANKS, true)
	Build.Block(m, "Rail", Vector3.new(fp, 0.4, 0.3), CFrame.new(0, 1.2, 0), c1, PLANKS, true)
end

function Builders.Bench(m, _fp, c1, c2)
	Build.Block(m, "Seat", Vector3.new(5, 0.4, 1.6), CFrame.new(0, 1.4, 0), c1, PLANKS, true)
	Build.Block(m, "Back", Vector3.new(5, 1.6, 0.3), CFrame.new(0, 2.3, 0.7), c1, PLANKS, true)
	for x = -1, 1, 2 do
		Build.Block(m, "Leg", Vector3.new(0.3, 1.4, 1.4), CFrame.new(x * 2.1, 0.7, 0), c2, METAL, true)
	end
end

function Builders.Fountain(m, fp, c1, c2)
	Build.Cylinder(m, "Basin", 1.4, fp - 2, CFrame.new(0, 0.7, 0), c1, MARBLE, true)
	local water = Build.Cylinder(m, "Water", 0.2, fp - 3, CFrame.new(0, 1.3, 0), c2, GLASS)
	water.Transparency = 0.25
	Build.Cylinder(m, "Pillar", 3, 1.4, CFrame.new(0, 2.6, 0), c1, MARBLE, true)
	Build.Cylinder(m, "Bowl", 0.8, 4, CFrame.new(0, 4.2, 0), c1, MARBLE, true)
	local spray = Build.Ball(m, "Spray", 1, CFrame.new(0, 5, 0), c2, GLASS)
	spray.Transparency = 0.4
	Build.Particles(spray, "Clouds", Color3.new(1, 1, 1), 1)
end

function Builders.CrystalLamp(m, _fp, c1, c2)
	Build.Cylinder(m, "Pedestal", 2, 2, CFrame.new(0, 1, 0), rgb(120, 100, 160), STONE, true)
	local crystal = Build.Spike(m, "Crystal", 4, 1.6, CFrame.new(0, 2, 0), c1, NEON)
	Build.Light(crystal:FindFirstChildWhichIsA("BasePart") :: BasePart, c2, 16, 1.5)
	crystal:SetAttribute("Spin", 0.5)
end

function Builders.IceSculpture(m, _fp, c1, c2)
	Build.Block(m, "Plinth", Vector3.new(4, 1, 4), CFrame.new(0, 0.5, 0), c2, Enum.Material.Ice, true)
	local body = Build.Ball(m, "Body", 2.6, CFrame.new(0, 2.6, 0), c1, Enum.Material.Ice)
	body.Transparency = 0.25
	Build.Ball(m, "Head", 1.6, CFrame.new(0, 4.4, -0.3), c1, Enum.Material.Ice).Transparency = 0.25
	for side = -1, 1, 2 do
		Build.Wedge(m, "Ear", Vector3.new(0.2, 0.8, 0.6), CFrame.new(side * 0.5, 5.3, -0.3), c1, Enum.Material.Ice).Transparency = 0.25
	end
end

function Builders.LavaLamp(m, _fp, c1, c2)
	Build.Cylinder(m, "Base", 1, 2.4, CFrame.new(0, 0.5, 0), c2, METAL, true)
	local glass = Build.Ball(m, "Glass", Vector3.new(1.8, 4, 1.8), CFrame.new(0, 3, 0), rgb(255, 200, 150), GLASS)
	glass.Transparency = 0.5
	for i = 1, 3 do
		local blob = Build.Ball(m, "Blob", 0.7, CFrame.new(0, 1.8 + i * 0.8, 0), c1, NEON)
		blob:SetAttribute("Bob", 0.6 + i * 0.2)
	end
	Build.Cylinder(m, "Cap", 0.6, 1.4, CFrame.new(0, 5.2, 0), c2, METAL)
	Build.Light(glass, c1, 14, 1.3)
end

function Builders.RainbowArch(m, fp, _c1, _c2)
	local colors = { rgb(255, 90, 90), rgb(255, 180, 70), rgb(255, 240, 100), rgb(110, 230, 120), rgb(90, 180, 255), rgb(170, 110, 255) }
	for band, color in colors do
		local radius = fp / 2 - 0.5 - (band - 1) * 0.6
		for i = 0, 10 do
			local a = i / 10 * math.pi
			Build.Block(m, "Band", Vector3.new(0.6, 1.4, 1.2), CFrame.new(math.cos(a) * radius, math.sin(a) * radius + 0.3, 0) * CFrame.Angles(0, 0, a), color, NEON)
		end
	end
	for side = -1, 1, 2 do
		Build.Ball(m, "Cloud", 2.6, CFrame.new(side * (fp / 2 - 1.8), 0.9, 0), rgb(255, 255, 255), SMOOTH)
	end
end

function Builders.Pillar(m, _fp, c1, c2)
	Build.Block(m, "Plinth", Vector3.new(4, 1, 4), CFrame.new(0, 0.5, 0), c1, Enum.Material.Limestone, true)
	Build.Cylinder(m, "Column", 8, 2.4, CFrame.new(0, 5, 0), c1, Enum.Material.Limestone, true)
	Build.Block(m, "Capital", Vector3.new(3.6, 1, 3.6), CFrame.new(0, 9.5, 0), c1, Enum.Material.Limestone, true)
	Build.Block(m, "Ring", Vector3.new(2.7, 0.4, 2.7), CFrame.new(0, 7.5, 0), c2, Enum.Material.Foil)
end

function Builders.ShadowLantern(m, _fp, c1, c2)
	Build.Block(m, "Post", Vector3.new(0.6, 5, 0.6), CFrame.new(0, 2.5, 0), c1, METAL, true)
	Build.Block(m, "Frame", Vector3.new(1.8, 2.2, 1.8), CFrame.new(0, 6, 0), c1, METAL).Transparency = 0.6
	local flame = Build.Ball(m, "Flame", 1.1, CFrame.new(0, 6, 0), c2, NEON)
	Build.Light(flame, c2, 16, 1.6)
	Build.Particles(flame, "Shadow", c2, 0.7)
end

function Builders.StarBeacon(m, _fp, c1, c2)
	Build.Cylinder(m, "Base", 1.2, 3.4, CFrame.new(0, 0.6, 0), c1, MARBLE, true)
	Build.Cylinder(m, "Shaft", 6, 1, CFrame.new(0, 4.2, 0), c1, MARBLE, true)
	local star = Build.Ball(m, "Star", 1.6, CFrame.new(0, 8, 0), c2, NEON)
	star:SetAttribute("Bob", 0.5)
	local beam = Build.Cylinder(m, "Beam", 30, 0.6, CFrame.new(0, 23, 0), c2, NEON)
	beam.Transparency = 0.6
	beam.CastShadow = false
	Build.Light(star, c2, 20, 2)
end

function Builders.FestiveTree(m, fp, c1, c2)
	Build.Cylinder(m, "Trunk", 2, 1.4, CFrame.new(0, 1, 0), rgb(110, 75, 45), WOOD, true)
	for i = 1, 4 do
		local s = fp - 2 - i * 2.6
		Build.Cylinder(m, "Layer", 2.6, math.max(s, 2), CFrame.new(0, 1.6 + i * 2.2, 0), c1, GRASS, true)
		for j = 1, 5 do
			local a = j / 5 * math.pi * 2 + i
			Build.Ball(m, "Ornament", 0.6, CFrame.new(math.cos(a) * s / 2, 1.2 + i * 2.2, math.sin(a) * s / 2), if j % 2 == 0 then c2 else rgb(255, 220, 90), NEON)
		end
	end
	local star = Build.Ball(m, "Star", 1.4, CFrame.new(0, 12.6, 0), rgb(255, 230, 120), NEON)
	Build.Light(star, rgb(255, 220, 150), 18, 1.6)
	star:SetAttribute("Spin", 1)
end

function Builders.Statue(m, fp, c1, c2)
	Build.Block(m, "Plinth", Vector3.new(fp - 4, 2, fp - 4), CFrame.new(0, 1, 0), c1, MARBLE, true)
	Build.Block(m, "Legs", Vector3.new(2, 3, 1), CFrame.new(0, 3.5, 0), c1, MARBLE, true)
	Build.Block(m, "Torso", Vector3.new(2.4, 2.6, 1.2), CFrame.new(0, 6.3, 0), c1, MARBLE, true)
	Build.Ball(m, "Head", 1.6, CFrame.new(0, 8.4, 0), c1, MARBLE)
	Build.Block(m, "Arm", Vector3.new(0.7, 3, 0.7), CFrame.new(1.6, 8.2, 0) * CFrame.Angles(0, 0, -0.5), c1, MARBLE)
	local orb = Build.Ball(m, "Orb", 1.2, CFrame.new(2.6, 9.8, 0), c2, NEON)
	Build.Light(orb, c2, 16, 1.5)
	Build.Particles(orb, "Stars", c2, 0.8)
end

function Builders.Obelisk(m, _fp, c1, c2)
	Build.Block(m, "Base", Vector3.new(4, 1, 4), CFrame.new(0, 0.5, 0), c1, Enum.Material.Granite, true)
	Build.Block(m, "Shaft", Vector3.new(2, 9, 2), CFrame.new(0, 5.5, 0), c1, Enum.Material.Granite, true)
	Build.Spike(m, "Tip", 2, 2, CFrame.new(0, 10, 0), c2, NEON)
	for i = 1, 3 do
		Build.Block(m, "Rune", Vector3.new(0.8, 0.8, 0.1), CFrame.new(0, 2 + i * 2.2, -1.06), c2, NEON)
	end
	Build.Particles(m:FindFirstChild("Shaft") :: Instance, "Stars", c2, 0.8)
end

function Builders.Habitat(m, fp, c1, c2)
	Build.Cylinder(m, "Grass", 0.8, fp - 1, CFrame.new(0, 0.4, 0), c1, GRASS, true)
	for i = 0, 11 do
		local a = i / 12 * math.pi * 2
		Build.Block(m, "Picket", Vector3.new(0.4, 1.6, 0.4), CFrame.new(math.cos(a) * (fp / 2 - 1), 1.4, math.sin(a) * (fp / 2 - 1)), c2, WOOD, true)
	end
	Build.Ball(m, "Bush", 2, CFrame.new(fp / 4, 1.4, fp / 4), rgb(90, 170, 80), GRASS)
	local sign = Build.Block(m, "Sign", Vector3.new(3.4, 1.4, 0.3), CFrame.new(0, 2.6, -(fp / 2 - 0.6)), c2, PLANKS)
	sign.CanQuery = false
end

function Builders.Pedestal(m, _fp, c1, c2)
	Build.Cylinder(m, "Base", 1, 4, CFrame.new(0, 0.5, 0), c1, MARBLE, true)
	Build.Cylinder(m, "Column", 2.6, 2.2, CFrame.new(0, 2.3, 0), c1, MARBLE, true)
	Build.Cylinder(m, "Top", 0.6, 3, CFrame.new(0, 3.9, 0), c2, Enum.Material.Foil, true)
	local glass = Build.Ball(m, "Case", 3, CFrame.new(0, 5.6, 0), rgb(220, 240, 255), GLASS)
	glass.Transparency = 0.7
	glass.CastShadow = false
end

function Builders.Fallback(m, fp, c1, c2)
	crate(m, CFrame.new(0, 0.8, 0), c1)
	Build.Block(m, "Box", Vector3.new(fp - 2, fp - 2, fp - 2), CFrame.new(0, (fp - 2) / 2, 0), c1, SMOOTH, true)
	Build.Block(m, "Band", Vector3.new(fp - 1.8, 0.6, fp - 1.8), CFrame.new(0, (fp - 2) / 2, 0), c2, SMOOTH)
end

BuildingModels.Builders = Builders

-- Builds the model for a placed building. `level` adds a small visual flourish
-- for upgraded generators.
function BuildingModels.Build(buildingId: string, level: number?): Model?
	local building = Content.Building[buildingId]
	if not building then
		return nil
	end
	local cell = Content.IslandConfig.CellSize
	local footprint = building.Size * cell
	local model = Build.Model(building.Id)
	local base = Build.Part({
		Parent = model,
		Name = "Base",
		Size = Vector3.new(footprint - 0.2, 0.4, footprint - 0.2),
		CFrame = CFrame.new(0, 0.2, 0),
		Transparency = 1,
		CastShadow = false,
	})
	base.CanQuery = true
	model.PrimaryPart = base

	local colors = building.Colors or { Color3.fromRGB(200, 200, 200), Color3.fromRGB(150, 150, 150) }
	local builder = Builders[building.Model] or Builders.Fallback
	builder(model, footprint, colors[1], colors[2] or colors[1])

	local lv = level or 1
	if building.Produces and lv > 1 then
		for i = 1, lv - 1 do
			local star = Build.Ball(model, "LevelStar", 0.6, CFrame.new(-footprint / 2 + 0.8 + (i - 1) * 0.9, 0.6, -footprint / 2 + 0.6), Color3.fromRGB(255, 220, 90), NEON)
			star.CastShadow = false
		end
	end

	model:SetAttribute("BuildingId", building.Id)
	return model
end

return BuildingModels
