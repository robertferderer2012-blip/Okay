--[[
	Nodes
	Visuals for harvestable resource nodes, one builder per Node archetype in
	Config/Resources. Every node gets an invisible "Hitbox" primary part that
	carries the ProximityPrompt and the node attributes.
]]

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Build = require(Shared:WaitForChild("Models"):WaitForChild("Build"))

local Nodes = {}

local SMOOTH = Enum.Material.SmoothPlastic
local NEON = Enum.Material.Neon
local GLASS = Enum.Material.Glass

local function rgb(r, g, b)
	return Color3.fromRGB(r, g, b)
end

local function darker(color: Color3, f: number): Color3
	return Color3.new(color.R * f, color.G * f, color.B * f)
end

local Builders = {}

function Builders.Puff(m, cf, color)
	for i = 1, 4 do
		local a = i * 1.7
		Build.Ball(m, "Puff", 2 + (i % 2) * 0.8, cf * CFrame.new(math.cos(a) * 1, 1.2 + (i % 3) * 0.5, math.sin(a) * 1), color, SMOOTH)
	end
	Build.Block(m, "Stem", Vector3.new(0.3, 1.2, 0.3), cf * CFrame.new(0, 0.6, 0), rgb(110, 170, 80), Enum.Material.Grass)
end

function Builders.Bush(m, cf, color)
	Build.Ball(m, "Bush", Vector3.new(4, 3, 4), cf * CFrame.new(0, 1.4, 0), rgb(80, 160, 70), Enum.Material.Grass)
	for i = 1, 7 do
		local a = i * 0.9
		Build.Ball(m, "Berry", 0.6, cf * CFrame.new(math.cos(a) * 1.7, 1.2 + (i % 3) * 0.6, math.sin(a) * 1.7), color, SMOOTH)
	end
end

function Builders.Log(m, cf, color)
	Build.Cylinder(m, "Stump", 2, 2.6, cf * CFrame.new(0, 1, 0), color, Enum.Material.Wood)
	Build.Cylinder(m, "Rings", 0.1, 2.2, cf * CFrame.new(0, 2.02, 0), rgb(220, 180, 130), Enum.Material.Wood)
	Build.Cylinder(m, "Log", 4, 1.4, cf * CFrame.new(1.8, 0.7, 0) * CFrame.Angles(0, 0.5, math.pi / 2), color, Enum.Material.Wood)
	Build.Ball(m, "Leaf", Vector3.new(1, 0.3, 0.6), cf * CFrame.new(-0.5, 2.15, 0.3), rgb(110, 190, 80), Enum.Material.Grass)
end

function Builders.Flower(m, cf, color)
	Build.Block(m, "Stem", Vector3.new(0.25, 2.4, 0.25), cf * CFrame.new(0, 1.2, 0), rgb(90, 160, 70), Enum.Material.Grass)
	for i = 1, 6 do
		local a = i / 6 * math.pi * 2
		Build.Ball(m, "Petal", Vector3.new(0.9, 0.25, 0.6), cf * CFrame.new(math.cos(a) * 0.7, 2.5, math.sin(a) * 0.7) * CFrame.Angles(0, -a, 0), color, SMOOTH)
	end
	Build.Ball(m, "Center", 0.6, cf * CFrame.new(0, 2.55, 0), rgb(255, 200, 60), NEON)
	Build.Ball(m, "Leaf", Vector3.new(1.2, 0.2, 0.6), cf * CFrame.new(0.5, 0.8, 0), rgb(100, 180, 80), Enum.Material.Grass)
end

function Builders.Cluster(m, cf, color)
	for i = 1, 4 do
		local h = 2.5 + (i % 3)
		local spike = Build.Spike(m, "Shard", h, 1.1, cf * CFrame.new((i - 2.5) * 0.9, 0, (i % 2) * 0.8 - 0.4) * CFrame.Angles((i % 2 - 0.5) * 0.5, 0, (i - 2.5) * 0.25), color, GLASS)
		for _, child in spike:GetChildren() do
			(child :: BasePart).Transparency = 0.1
		end
	end
	Build.Block(m, "Rock", Vector3.new(3, 0.8, 2.4), cf * CFrame.new(0, 0.3, 0), rgb(110, 100, 110), Enum.Material.Rock)
end

function Builders.Mound(m, cf, color)
	Build.Ball(m, "Mound", Vector3.new(4, 2, 4), cf * CFrame.new(0, 0.5, 0), darker(color, 0.75), Enum.Material.Sand)
	for i = 1, 5 do
		local a = i * 1.25
		Build.Ball(m, "Grain", 0.5, cf * CFrame.new(math.cos(a) * 1.2, 1.3, math.sin(a) * 1.2), color, NEON)
	end
end

function Builders.Orb(m, cf, color)
	Build.Cylinder(m, "Pedestal", 1, 2.4, cf * CFrame.new(0, 0.5, 0), rgb(200, 200, 210), Enum.Material.Marble)
	local orb = Build.Ball(m, "Orb", 1.8, cf * CFrame.new(0, 2.4, 0), color, NEON)
	orb:SetAttribute("Bob", 0.4)
	Build.Light(orb, color, 10, 1)
end

function Builders.Block(m, cf, color)
	for i = 1, 3 do
		local s = 1.6 + (i % 2) * 0.8
		local block = Build.Block(m, "Block", Vector3.new(s, s, s), cf * CFrame.new((i - 2) * 1.3, s / 2, (i % 2) * 0.8) * CFrame.Angles(0, i, 0), color, if color.B > color.R then Enum.Material.Ice else Enum.Material.Limestone)
		block.Transparency = if color.B > color.R then 0.15 else 0
	end
end

function Builders.Shell(m, cf, color)
	Build.Ball(m, "Bottom", Vector3.new(3, 1, 2.6), cf * CFrame.new(0, 0.5, 0), darker(color, 0.8), SMOOTH)
	Build.Ball(m, "Top", Vector3.new(3, 1, 2.6), cf * CFrame.new(0, 1.3, 0.4) * CFrame.Angles(-0.5, 0, 0), darker(color, 0.9), SMOOTH)
	Build.Ball(m, "Pearl", 1, cf * CFrame.new(0, 1.1, -0.1), color, Enum.Material.Glass)
end

function Builders.Rock(m, cf, color)
	Build.Block(m, "Rock", Vector3.new(3.6, 2.6, 3), cf * CFrame.new(0, 1.2, 0) * CFrame.Angles(0.2, 0.4, 0.1), rgb(90, 85, 90), Enum.Material.Rock)
	for i = 1, 4 do
		Build.Block(m, "Ore", Vector3.new(0.8, 0.8, 0.8), cf * CFrame.new(math.cos(i * 1.6) * 1.5, 1.2 + (i % 2) * 0.8, math.sin(i * 1.6) * 1.3) * CFrame.Angles(i, i, 0), color, NEON)
	end
end

function Builders.Tree(m, cf, color)
	Build.Cylinder(m, "Trunk", 3.4, 0.8, cf * CFrame.new(0, 1.7, 0), rgb(130, 90, 60), Enum.Material.Wood)
	Build.Ball(m, "Leaves", 3.6, cf * CFrame.new(0, 4, 0), rgb(120, 210, 150), Enum.Material.Grass)
	for i = 1, 5 do
		local a = i * 1.25
		Build.Ball(m, "Fruit", 0.7, cf * CFrame.new(math.cos(a) * 1.6, 3.6 + (i % 2) * 0.6, math.sin(a) * 1.6), color, SMOOTH)
	end
end

function Builders.Cocoon(m, cf, color)
	Build.Block(m, "Branch", Vector3.new(0.4, 5, 0.4), cf * CFrame.new(-1.2, 2.5, 0), rgb(240, 230, 210), Enum.Material.Marble)
	Build.Block(m, "Arm", Vector3.new(2.4, 0.3, 0.3), cf * CFrame.new(0, 4.8, 0), rgb(240, 230, 210), Enum.Material.Marble)
	local cocoon = Build.Ball(m, "Cocoon", Vector3.new(1.4, 2.6, 1.4), cf * CFrame.new(0.4, 3.2, 0), color, Enum.Material.Fabric)
	cocoon:SetAttribute("Sway", 0.15)
	Build.Light(cocoon, color, 8, 0.8)
end

Nodes.Builders = Builders

function Nodes.Build(resource, cf: CFrame, parent: Instance): (Model, BasePart)
	local model = Build.Model("Node_" .. resource.Id)
	local hitbox = Build.Part({
		Parent = model,
		Name = "Hitbox",
		Size = Vector3.new(5, 5, 5),
		CFrame = cf * CFrame.new(0, 2.5, 0),
		Transparency = 1,
		CastShadow = false,
	})
	hitbox.CanQuery = true
	model.PrimaryPart = hitbox
	local builder = Builders[resource.Node] or Builders.Mound
	builder(model, cf, resource.Color)
	if resource.Rare then
		Build.Particles(hitbox, "Sparkle", resource.Color, 1.2).Rate = 10
		Build.Light(hitbox, resource.Color, 12, 1.4)
	end
	model.Parent = parent
	return model, hitbox
end

return Nodes
