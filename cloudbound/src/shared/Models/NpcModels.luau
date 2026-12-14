--[[
	NpcModels
	Blocky, friendly procedural characters for the world guides.
]]

local Build = require(script.Parent:WaitForChild("Build"))

local NpcModels = {}

local SMOOTH = Enum.Material.SmoothPlastic
local NEON = Enum.Material.Neon

local Hats = {}

function Hats.Captain(m, head, color)
	Build.Cylinder(m, "HatBrim", 0.2, 2.4, head * CFrame.new(0, 0.6, 0), color, SMOOTH)
	Build.Block(m, "HatTop", Vector3.new(1.8, 0.7, 1.4), head * CFrame.new(0, 1, 0), color, SMOOTH)
	Build.Block(m, "Badge", Vector3.new(0.4, 0.3, 0.1), head * CFrame.new(0, 1, -0.72), Color3.fromRGB(255, 210, 80), NEON)
end

function Hats.HardHat(m, head, color)
	Build.Ball(m, "Hat", Vector3.new(1.7, 0.9, 1.7), head * CFrame.new(0, 0.6, 0), color, SMOOTH)
	Build.Block(m, "Visor", Vector3.new(1.4, 0.15, 0.6), head * CFrame.new(0, 0.45, -0.8), color, SMOOTH)
end

function Hats.Leaf(m, head, color)
	Build.Ball(m, "Leaf", Vector3.new(1.6, 0.3, 0.9), head * CFrame.new(0.2, 0.75, 0) * CFrame.Angles(0, 0, 0.3), color, SMOOTH)
end

function Hats.Crown(m, head, color)
	Build.Cylinder(m, "Crown", 0.5, 1.5, head * CFrame.new(0, 0.8, 0), color, NEON)
	for i = 0, 4 do
		local a = i / 5 * math.pi * 2
		Build.Wedge(m, "Point", Vector3.new(0.25, 0.6, 0.25), head * CFrame.new(math.cos(a) * 0.65, 1.3, math.sin(a) * 0.65), color, NEON)
	end
end

function Hats.Beanie(m, head, color)
	Build.Ball(m, "Beanie", Vector3.new(1.6, 1, 1.6), head * CFrame.new(0, 0.55, 0), color, Enum.Material.Fabric)
	Build.Ball(m, "Pom", 0.5, head * CFrame.new(0, 1.15, 0), Color3.new(1, 1, 1), Enum.Material.Fabric)
end

function Hats.Goggles(m, head, color)
	for side = -1, 1, 2 do
		Build.Cylinder(m, "Goggle", 0.3, 0.5, head * CFrame.new(side * 0.3, 0.55, -0.6) * CFrame.Angles(math.pi / 2, 0, 0), color, NEON)
	end
	Build.Block(m, "Strap", Vector3.new(1.65, 0.2, 1.3), head * CFrame.new(0, 0.55, 0), Color3.fromRGB(60, 50, 50), SMOOTH)
end

function Hats.Jester(m, head, color)
	for side = -1, 1, 2 do
		Build.Wedge(m, "Point", Vector3.new(0.4, 1.2, 0.6), head * CFrame.new(side * 0.6, 1.1, 0) * CFrame.Angles(0, 0, -side * 0.6), color, SMOOTH)
		Build.Ball(m, "Bell", 0.35, head * CFrame.new(side * 1.05, 1.55, 0), Color3.fromRGB(255, 230, 120), NEON)
	end
end

function Hats.Hood(m, head, color)
	Build.Ball(m, "Hood", Vector3.new(1.8, 1.8, 1.8), head * CFrame.new(0, 0.2, 0.15), color, Enum.Material.Fabric).Transparency = 0
end

function Hats.Halo(m, head, color)
	local halo = Build.Cylinder(m, "Halo", 0.15, 1.8, head * CFrame.new(0, 1.2, 0), color, NEON)
	Build.Light(halo, color, 10, 1)
end

function NpcModels.Build(npcId: string, npc): Model
	local a = npc.Appearance
	local model = Build.Model(npcId)
	local root = Build.Root(model, CFrame.new(0, 3, 0), Vector3.new(2, 2, 1))
	root.CanQuery = true

	local legs = CFrame.new(0, 1, 0)
	for side = -1, 1, 2 do
		Build.Block(model, "Leg", Vector3.new(0.95, 2, 1), legs * CFrame.new(side * 0.5, 0, 0), a.Pants, SMOOTH)
		Build.Block(model, "Arm", Vector3.new(0.9, 2, 1), CFrame.new(side * 1.45, 3, 0), a.Shirt, SMOOTH)
		Build.Block(model, "Hand", Vector3.new(0.9, 0.5, 1), CFrame.new(side * 1.45, 1.8, 0), a.Skin, SMOOTH)
	end
	Build.Block(model, "Torso", Vector3.new(2, 2, 1), CFrame.new(0, 3, 0), a.Shirt, SMOOTH)
	local headCf = CFrame.new(0, 4.75, 0)
	Build.Block(model, "Head", Vector3.new(1.5, 1.5, 1.4), headCf, a.Skin, SMOOTH)
	for side = -1, 1, 2 do
		Build.Ball(model, "Eye", 0.25, headCf * CFrame.new(side * 0.3, 0.1, -0.72), Color3.fromRGB(30, 30, 40), SMOOTH)
	end
	Build.Block(model, "Smile", Vector3.new(0.5, 0.1, 0.05), headCf * CFrame.new(0, -0.3, -0.71), Color3.fromRGB(120, 60, 60), SMOOTH)
	if a.Beard then
		Build.Ball(model, "Beard", Vector3.new(1.4, 1.2, 0.6), headCf * CFrame.new(0, -0.65, -0.55), a.Beard, Enum.Material.Fabric)
	end
	local hat = Hats[a.Hat or ""]
	if hat then
		hat(model, headCf, a.HatColor or Color3.new(1, 1, 1))
	end
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			part.Anchored = true
			part.CanCollide = part.Name == "Root"
		end
	end
	root.Transparency = 1
	return model
end

return NpcModels
