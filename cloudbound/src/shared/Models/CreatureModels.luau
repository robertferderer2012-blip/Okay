--[[
	CreatureModels
	Builds every creature procedurally from its config (Archetype + Colors +
	Effect + Rarity). No uploaded meshes required, so new creatures are pure data.

	The returned model is centered on an invisible "Root" part at the origin,
	facing -Z. Parts with an "AnimPart" attribute are moved by the client
	CreatureAnimator (wings flap, tails wag, serpent segments swim...).
]]

local Shared = script.Parent.Parent
local Content = require(Shared:WaitForChild("Content"))
local Build = require(script.Parent:WaitForChild("Build"))

local CreatureModels = {}

local NEON = Enum.Material.Neon
local GLASS = Enum.Material.Glass
local SMOOTH = Enum.Material.SmoothPlastic
local WHITE = Color3.new(1, 1, 1)
local BLACK = Color3.fromRGB(25, 25, 35)

local function eyes(model: Model, y: number, z: number, spacing: number, size: number, color: Color3?)
	for side = -1, 1, 2 do
		local eye = Build.Ball(model, "Eye", size, CFrame.new(side * spacing, y, z), color or BLACK, SMOOTH)
		eye.CastShadow = false
		Build.Ball(model, "Shine", size * 0.35, CFrame.new(side * spacing + size * 0.15, y + size * 0.18, z - size * 0.35), WHITE, NEON).CastShadow = false
	end
end

local function anim(part: Instance, kind: string, side: number?)
	part:SetAttribute("AnimPart", kind)
	if side then
		part:SetAttribute("Side", side)
	end
end

local Archetypes = {}

function Archetypes.Puff(m, c1, c2, c3)
	Build.Ball(m, "Body", 2.4, CFrame.new(0, 1.3, 0), c1, SMOOTH)
	Build.Ball(m, "Tuft", 0.9, CFrame.new(0.2, 2.55, 0.1), c1, SMOOTH)
	Build.Ball(m, "Tuft", 0.7, CFrame.new(-0.35, 2.45, 0.2), c1, SMOOTH)
	for side = -1, 1, 2 do
		Build.Ball(m, "Cheek", Vector3.new(0.5, 0.3, 0.2), CFrame.new(side * 0.75, 1.05, -1.02), c2, SMOOTH)
		Build.Ball(m, "Foot", Vector3.new(0.7, 0.4, 0.8), CFrame.new(side * 0.55, 0.2, -0.2), c2, SMOOTH)
	end
	eyes(m, 1.45, -1.05, 0.42, 0.38, c3)
end

function Archetypes.Bunny(m, c1, c2, c3)
	Build.Ball(m, "Body", Vector3.new(1.8, 1.7, 2), CFrame.new(0, 0.95, 0.2), c1, SMOOTH)
	Build.Ball(m, "Head", 1.5, CFrame.new(0, 2, -0.45), c1, SMOOTH)
	Build.Ball(m, "Belly", Vector3.new(1.2, 1.2, 0.6), CFrame.new(0, 0.9, -0.65), c2, SMOOTH)
	for side = -1, 1, 2 do
		local ear = Build.Ball(m, "Ear", Vector3.new(0.4, 1.5, 0.25), CFrame.new(side * 0.35, 3.1, -0.35) * CFrame.Angles(0, 0, -side * 0.18), c1, SMOOTH)
		anim(ear, "Ear", side)
		Build.Ball(m, "EarInner", Vector3.new(0.22, 1.1, 0.1), CFrame.new(side * 0.35, 3.1, -0.48) * CFrame.Angles(0, 0, -side * 0.18), c3, SMOOTH)
		Build.Ball(m, "Foot", Vector3.new(0.6, 0.35, 0.9), CFrame.new(side * 0.5, 0.18, -0.3), c1, SMOOTH)
	end
	Build.Ball(m, "Tail", 0.6, CFrame.new(0, 0.9, 1.25), c2, SMOOTH)
	Build.Ball(m, "Nose", 0.22, CFrame.new(0, 1.85, -1.2), c3, SMOOTH)
	eyes(m, 2.15, -1.12, 0.33, 0.3)
end

function Archetypes.Golem(m, c1, c2, c3)
	Build.Block(m, "Body", Vector3.new(2, 1.8, 1.4), CFrame.new(0, 1.5, 0), c1, SMOOTH)
	Build.Block(m, "Head", Vector3.new(1.4, 1.1, 1.2), CFrame.new(0, 2.95, -0.05), c1, SMOOTH)
	for side = -1, 1, 2 do
		local arm = Build.Block(m, "Arm", Vector3.new(0.55, 1.5, 0.6), CFrame.new(side * 1.35, 1.4, 0), c1, SMOOTH)
		anim(arm, "Arm", side)
		Build.Block(m, "Leg", Vector3.new(0.6, 0.6, 0.7), CFrame.new(side * 0.5, 0.3, 0), c1, SMOOTH)
		Build.Spike(m, "Crystal", 1.2, 0.45, CFrame.new(side * 0.7, 2.35, 0.25) * CFrame.Angles(0, 0, -side * 0.5), c2, GLASS)
		local eye = Build.Block(m, "Eye", Vector3.new(0.28, 0.2, 0.1), CFrame.new(side * 0.32, 3.05, -0.66), c3, NEON)
		eye.CastShadow = false
	end
	Build.Block(m, "Rune", Vector3.new(0.6, 0.6, 0.1), CFrame.new(0, 1.6, -0.72), c3, NEON)
end

function Archetypes.Bird(m, c1, c2, c3)
	Build.Ball(m, "Body", Vector3.new(1.5, 1.4, 2), CFrame.new(0, 1.4, 0), c1, SMOOTH)
	Build.Ball(m, "Head", 1.1, CFrame.new(0, 2.15, -0.75), c1, SMOOTH)
	Build.Ball(m, "Belly", Vector3.new(1.1, 1, 1.2), CFrame.new(0, 1.2, -0.45), c2, SMOOTH)
	Build.Wedge(m, "Beak", Vector3.new(0.3, 0.25, 0.55), CFrame.new(0, 2.05, -1.45) * CFrame.Angles(0, math.pi, 0), c3, SMOOTH)
	for side = -1, 1, 2 do
		local wing = Build.Ball(m, "Wing", Vector3.new(1.7, 0.18, 1.1), CFrame.new(side * 1.45, 1.6, 0.1), c2, SMOOTH)
		anim(wing, "Wing", side)
		Build.Block(m, "Leg", Vector3.new(0.12, 0.6, 0.12), CFrame.new(side * 0.3, 0.45, 0), c3, SMOOTH)
	end
	Build.Wedge(m, "TailFeather", Vector3.new(0.9, 0.18, 0.9), CFrame.new(0, 1.5, 1.25), c2, SMOOTH)
	eyes(m, 2.3, -1.2, 0.28, 0.22)
end

function Archetypes.Moth(m, c1, c2, c3)
	Build.Ball(m, "Body", Vector3.new(0.8, 0.8, 1.8), CFrame.new(0, 1.6, 0), c3, SMOOTH)
	Build.Ball(m, "Head", 0.8, CFrame.new(0, 1.8, -1), c3, SMOOTH)
	for side = -1, 1, 2 do
		local wing = Build.Ball(m, "Wing", Vector3.new(2.2, 0.1, 1.6), CFrame.new(side * 1.4, 1.75, -0.35), c1, NEON)
		wing.Transparency = 0.15
		anim(wing, "Wing", side)
		local wing2 = Build.Ball(m, "Wing", Vector3.new(1.6, 0.1, 1.2), CFrame.new(side * 1.1, 1.6, 0.7), c2, NEON)
		wing2.Transparency = 0.2
		anim(wing2, "Wing", side)
		Build.Block(m, "Antenna", Vector3.new(0.08, 0.08, 0.9), CFrame.new(side * 0.2, 2.2, -1.5) * CFrame.Angles(0.6, side * 0.3, 0), c3, SMOOTH)
	end
	eyes(m, 1.9, -1.35, 0.22, 0.2, Color3.fromRGB(255, 255, 255))
end

function Archetypes.Dragon(m, c1, c2, c3)
	Build.Ball(m, "Body", Vector3.new(1.9, 1.7, 2.8), CFrame.new(0, 1.6, 0.1), c1, SMOOTH)
	Build.Ball(m, "Belly", Vector3.new(1.3, 1.2, 1.8), CFrame.new(0, 1.4, -0.4), c2, SMOOTH)
	Build.Ball(m, "Head", Vector3.new(1.3, 1.2, 1.4), CFrame.new(0, 2.8, -1.3), c1, SMOOTH)
	Build.Ball(m, "Snout", Vector3.new(0.9, 0.7, 0.9), CFrame.new(0, 2.6, -2), c1, SMOOTH)
	for side = -1, 1, 2 do
		Build.Wedge(m, "Horn", Vector3.new(0.2, 0.7, 0.5), CFrame.new(side * 0.4, 3.55, -1.1) * CFrame.Angles(-0.4, 0, 0), c3, SMOOTH)
		local wing = Build.Ball(m, "Wing", Vector3.new(2.6, 0.15, 1.8), CFrame.new(side * 1.9, 2.3, 0.2), c2, SMOOTH)
		wing.Transparency = 0.1
		anim(wing, "Wing", side)
		Build.Ball(m, "Leg", Vector3.new(0.5, 0.8, 0.6), CFrame.new(side * 0.6, 0.45, -0.4), c1, SMOOTH)
		Build.Ball(m, "Leg", Vector3.new(0.5, 0.8, 0.6), CFrame.new(side * 0.6, 0.45, 0.7), c1, SMOOTH)
	end
	for i = 1, 3 do
		local seg = Build.Ball(m, "Tail", 0.9 - i * 0.2, CFrame.new(0, 1.5 - i * 0.15, 1.3 + i * 0.6), c1, SMOOTH)
		anim(seg, "Tail", i)
	end
	eyes(m, 3, -1.95, 0.35, 0.25, c3)
end

function Archetypes.Whale(m, c1, c2, c3)
	Build.Ball(m, "Body", Vector3.new(2.6, 2.2, 4.4), CFrame.new(0, 2, 0), c1, SMOOTH)
	Build.Ball(m, "Belly", Vector3.new(2.1, 1.2, 3.6), CFrame.new(0, 1.45, -0.2), c2, SMOOTH)
	for side = -1, 1, 2 do
		local fin = Build.Ball(m, "Fin", Vector3.new(1.6, 0.2, 0.9), CFrame.new(side * 1.5, 1.5, -0.5) * CFrame.Angles(0, 0, side * 0.4), c1, SMOOTH)
		anim(fin, "Wing", side)
		Build.Ball(m, "Spot", 0.35, CFrame.new(side * 0.9, 2.7, 0.8), c3, NEON)
	end
	local tail = Build.Ball(m, "Fluke", Vector3.new(2.2, 0.2, 0.9), CFrame.new(0, 2.2, 2.55), c1, SMOOTH)
	anim(tail, "Fluke")
	eyes(m, 2.15, -1.85, 0.85, 0.3)
end

function Archetypes.Wisp(m, c1, c2, c3)
	local core = Build.Ball(m, "Core", 1.4, CFrame.new(0, 2, 0), c1, NEON)
	core.CastShadow = false
	local shell = Build.Ball(m, "Shell", 2.3, CFrame.new(0, 2, 0), c2, GLASS)
	shell.Transparency = 0.55
	shell.CastShadow = false
	for i = 1, 3 do
		local orb = Build.Ball(m, "Orbit", 0.35, CFrame.new(math.cos(i * 2.1) * 1.7, 2 + (i - 2) * 0.3, math.sin(i * 2.1) * 1.7), c3, NEON)
		orb.CastShadow = false
		anim(orb, "Orbit", i)
	end
	eyes(m, 2.15, -1.12, 0.32, 0.26)
end

function Archetypes.Fox(m, c1, c2, c3)
	Build.Ball(m, "Body", Vector3.new(1.4, 1.2, 2.2), CFrame.new(0, 1.15, 0.1), c1, SMOOTH)
	Build.Ball(m, "Head", 1.25, CFrame.new(0, 1.95, -0.95), c1, SMOOTH)
	Build.Ball(m, "Snout", Vector3.new(0.6, 0.5, 0.7), CFrame.new(0, 1.75, -1.55), c2, SMOOTH)
	Build.Ball(m, "Nose", 0.2, CFrame.new(0, 1.85, -1.9), BLACK, SMOOTH)
	for side = -1, 1, 2 do
		Build.Wedge(m, "Ear", Vector3.new(0.15, 0.65, 0.45), CFrame.new(side * 0.38, 2.65, -0.9) * CFrame.Angles(0, math.pi / 2 * side, 0), c1, SMOOTH)
		Build.Block(m, "Leg", Vector3.new(0.28, 0.7, 0.28), CFrame.new(side * 0.4, 0.35, -0.55), c3, SMOOTH)
		Build.Block(m, "Leg", Vector3.new(0.28, 0.7, 0.28), CFrame.new(side * 0.4, 0.35, 0.65), c3, SMOOTH)
	end
	local tail = Build.Ball(m, "Tail", Vector3.new(0.8, 0.8, 1.8), CFrame.new(0, 1.55, 1.6) * CFrame.Angles(0.6, 0, 0), c2, SMOOTH)
	anim(tail, "Tail", 1)
	eyes(m, 2.1, -1.47, 0.3, 0.22)
end

function Archetypes.Turtle(m, c1, c2, c3)
	Build.Ball(m, "Shell", Vector3.new(2.5, 1.6, 2.7), CFrame.new(0, 1.3, 0), c1, SMOOTH)
	Build.Cylinder(m, "Under", 0.4, 2.4, CFrame.new(0, 0.6, 0), c2, SMOOTH)
	Build.Ball(m, "Head", 0.95, CFrame.new(0, 1.1, -1.55), c2, SMOOTH)
	for side = -1, 1, 2 do
		Build.Ball(m, "Leg", Vector3.new(0.6, 0.45, 0.6), CFrame.new(side * 1, 0.3, -0.8), c2, SMOOTH)
		Build.Ball(m, "Leg", Vector3.new(0.6, 0.45, 0.6), CFrame.new(side * 1, 0.3, 0.8), c2, SMOOTH)
	end
	for i = 1, 3 do
		Build.Spike(m, "Gem", 0.8, 0.45, CFrame.new((i - 2) * 0.6, 1.9, (i % 2) * 0.4 - 0.2), c3, GLASS)
	end
	eyes(m, 1.25, -1.98, 0.25, 0.2)
end

function Archetypes.Jelly(m, c1, c2, c3)
	local bell = Build.Ball(m, "Bell", Vector3.new(2.3, 1.7, 2.3), CFrame.new(0, 2.4, 0), c1, GLASS)
	bell.Transparency = 0.3
	bell.CastShadow = false
	Build.Ball(m, "Core", 0.9, CFrame.new(0, 2.4, 0), c3, NEON).CastShadow = false
	for i = 1, 5 do
		local angle = i / 5 * math.pi * 2
		local tentacle = Build.Block(m, "Tentacle", Vector3.new(0.15, 1.6, 0.15), CFrame.new(math.cos(angle) * 0.7, 1.2, math.sin(angle) * 0.7), c2, NEON)
		tentacle.Transparency = 0.2
		anim(tentacle, "Tentacle", i)
	end
	eyes(m, 2.5, -1.12, 0.35, 0.25)
end

function Archetypes.Deer(m, c1, c2, c3)
	Build.Ball(m, "Body", Vector3.new(1.4, 1.3, 2.5), CFrame.new(0, 1.75, 0.1), c1, SMOOTH)
	Build.Block(m, "Neck", Vector3.new(0.5, 1, 0.5), CFrame.new(0, 2.5, -0.95) * CFrame.Angles(0.4, 0, 0), c1, SMOOTH)
	Build.Ball(m, "Head", Vector3.new(0.85, 0.85, 1.1), CFrame.new(0, 3.05, -1.3), c1, SMOOTH)
	Build.Ball(m, "Nose", 0.2, CFrame.new(0, 2.95, -1.85), c3, NEON)
	for side = -1, 1, 2 do
		for _, z in { -0.7, 0.85 } do
			Build.Block(m, "Leg", Vector3.new(0.22, 1.3, 0.22), CFrame.new(side * 0.45, 0.65, z), c1, SMOOTH)
		end
		-- antlers
		local base = CFrame.new(side * 0.3, 3.5, -1.2)
		Build.Block(m, "Antler", Vector3.new(0.12, 0.9, 0.12), base * CFrame.Angles(0, 0, -side * 0.35), c2, GLASS)
		Build.Block(m, "Antler", Vector3.new(0.1, 0.55, 0.1), base * CFrame.new(side * 0.25, 0.4, 0) * CFrame.Angles(0, 0, -side * 0.9), c2, GLASS)
		Build.Block(m, "Antler", Vector3.new(0.1, 0.5, 0.1), base * CFrame.new(-side * 0.05, 0.55, 0.05) * CFrame.Angles(0.5, 0, 0), c2, GLASS)
		Build.Wedge(m, "Ear", Vector3.new(0.1, 0.35, 0.3), CFrame.new(side * 0.42, 3.3, -1.1), c1, SMOOTH)
	end
	Build.Ball(m, "Tail", 0.4, CFrame.new(0, 2, 1.35), c2, SMOOTH)
	eyes(m, 3.15, -1.75, 0.25, 0.18)
end

function Archetypes.Serpent(m, c1, c2, c3)
	local count = 7
	for i = 1, count do
		local size = 1.2 - (i - 1) * 0.12
		local color = if i % 2 == 0 then c2 else c1
		local seg = Build.Ball(m, "Segment", size, CFrame.new(0, 1.5, (i - 1) * 0.75), color, SMOOTH)
		anim(seg, "Segment", i)
	end
	local head = Build.Ball(m, "Head", Vector3.new(1.2, 1, 1.4), CFrame.new(0, 1.65, -0.85), c1, SMOOTH)
	anim(head, "Segment", 0)
	for side = -1, 1, 2 do
		local fin = Build.Wedge(m, "Fin", Vector3.new(0.1, 0.6, 0.7), CFrame.new(side * 0.55, 2.2, -0.6), c3, NEON)
		anim(fin, "Segment", 0)
		local eye = Build.Ball(m, "Eye", 0.25, CFrame.new(side * 0.35, 1.85, -1.45), BLACK, SMOOTH)
		anim(eye, "Segment", 0)
	end
end

function Archetypes.Owl(m, c1, c2, c3)
	Build.Ball(m, "Body", Vector3.new(2, 2.3, 1.9), CFrame.new(0, 1.4, 0), c1, SMOOTH)
	Build.Ball(m, "Face", Vector3.new(1.5, 1.1, 0.4), CFrame.new(0, 1.85, -0.8), c2, SMOOTH)
	for side = -1, 1, 2 do
		Build.Ball(m, "EyeWhite", 0.6, CFrame.new(side * 0.35, 1.95, -0.98), WHITE, SMOOTH)
		Build.Ball(m, "Pupil", 0.32, CFrame.new(side * 0.35, 1.95, -1.22), BLACK, SMOOTH)
		Build.Wedge(m, "Tuft", Vector3.new(0.15, 0.5, 0.4), CFrame.new(side * 0.6, 2.75, -0.3), c1, SMOOTH)
		local wing = Build.Ball(m, "Wing", Vector3.new(0.4, 1.5, 1.2), CFrame.new(side * 1.05, 1.35, 0.1), c3, SMOOTH)
		anim(wing, "SideWing", side)
		Build.Ball(m, "Foot", Vector3.new(0.4, 0.2, 0.5), CFrame.new(side * 0.4, 0.15, -0.3), Color3.fromRGB(255, 180, 60), SMOOTH)
	end
	Build.Wedge(m, "Beak", Vector3.new(0.2, 0.3, 0.25), CFrame.new(0, 1.6, -1.05) * CFrame.Angles(math.pi, 0, 0), Color3.fromRGB(255, 180, 60), SMOOTH)
end

function Archetypes.Slime(m, c1, c2, c3)
	local body = Build.Ball(m, "Body", Vector3.new(2.4, 1.8, 2.4), CFrame.new(0, 0.95, 0), c1, GLASS)
	body.Transparency = 0.25
	Build.Ball(m, "Core", 0.9, CFrame.new(0.2, 1, 0.3), c2, NEON).CastShadow = false
	Build.Ball(m, "Drop", 0.5, CFrame.new(-0.4, 1.95, 0.3), c1, GLASS).Transparency = 0.25
	eyes(m, 1.2, -1.12, 0.42, 0.32, c3)
end

function Archetypes.Cat(m, c1, c2, c3)
	Build.Ball(m, "Body", Vector3.new(1.3, 1.15, 2.1), CFrame.new(0, 1, 0.1), c1, SMOOTH)
	Build.Ball(m, "Head", 1.3, CFrame.new(0, 1.9, -0.85), c1, SMOOTH)
	Build.Ball(m, "Muzzle", Vector3.new(0.6, 0.4, 0.3), CFrame.new(0, 1.7, -1.45), c2, SMOOTH)
	for side = -1, 1, 2 do
		Build.Wedge(m, "Ear", Vector3.new(0.15, 0.55, 0.5), CFrame.new(side * 0.42, 2.65, -0.8) * CFrame.Angles(0, math.pi / 2 * side, 0), c1, SMOOTH)
		Build.Block(m, "Leg", Vector3.new(0.25, 0.6, 0.25), CFrame.new(side * 0.38, 0.3, -0.5), c2, SMOOTH)
		Build.Block(m, "Leg", Vector3.new(0.25, 0.6, 0.25), CFrame.new(side * 0.38, 0.3, 0.6), c2, SMOOTH)
	end
	for i = 1, 3 do
		local seg = Build.Ball(m, "Tail", 0.32, CFrame.new(0, 1.2 + i * 0.35, 1.15 + i * 0.12), if i == 3 then c3 else c1, SMOOTH)
		anim(seg, "Tail", i)
	end
	eyes(m, 2.0, -1.45, 0.3, 0.26, c3)
end

CreatureModels.Archetypes = Archetypes

local EFFECT_DEFAULT_COLOR = {
	Leaves = Color3.fromRGB(130, 220, 110),
}

export type BuildOptions = { Starlit: boolean?, ReducedEffects: boolean?, Silhouette: boolean? }

function CreatureModels.Build(creatureId: string, options: BuildOptions?): Model?
	local creature = Content.Creature[creatureId]
	if not creature then
		return nil
	end
	local opts = options or {}
	local model = Build.Model(creature.Id)
	local root = Build.Root(model, CFrame.new())
	local colors = creature.Colors
	local c1, c2, c3 = colors[1], colors[2] or colors[1], colors[3] or colors[1]
	if opts.Silhouette then
		c1, c2, c3 = Color3.fromRGB(40, 45, 70), Color3.fromRGB(40, 45, 70), Color3.fromRGB(40, 45, 70)
	end

	local builder = Archetypes[creature.Archetype] or Archetypes.Puff
	builder(model, c1, c2, c3)

	if not opts.Silhouette then
		-- Effects
		local rarity = Content.Rarity.Get(creature.Rarity)
		local fxAnchor = Instance.new("Attachment")
		fxAnchor.Name = "FX"
		fxAnchor.Position = Vector3.new(0, 1.6, 0)
		fxAnchor.Parent = root
		if creature.Effect and not opts.ReducedEffects then
			Build.Particles(fxAnchor, creature.Effect, EFFECT_DEFAULT_COLOR[creature.Effect] or c1, 0.8)
		end
		if creature.Effect == "Glow" or rarity.Order >= 5 then
			Build.Light(root, if creature.Effect == "Glow" then c1 else rarity.Color, 12, 1.2)
		end
		if rarity.Order >= 6 and not opts.ReducedEffects then
			local aura = Build.Particles(fxAnchor, if creature.Rarity == "Secret" then "Shadow" else "Rainbow", rarity.Color, 0.7)
			aura.Rate = 4
		end
		if opts.Starlit then
			local stars = Build.Particles(fxAnchor, "Stars", Color3.fromRGB(255, 235, 140), 1)
			stars.Rate = if opts.ReducedEffects then 3 else 10
			Build.Light(root, Color3.fromRGB(255, 225, 130), 14, 1.6)
			model:SetAttribute("Starlit", true)
		end
	end

	-- Scale to configured size
	local size = creature.Size or 1
	if size ~= 1 then
		model:ScaleTo(size)
	end
	for _, descendant in model:GetDescendants() do
		if descendant:IsA("BasePart") then
			descendant.Anchored = true
			descendant.CanCollide = false
			descendant.CanTouch = false
			descendant.CanQuery = false
			descendant.Massless = true
		end
	end
	model:SetAttribute("CreatureId", creature.Id)
	model:SetAttribute("Anim", creature.Anim or "Bob")
	return model
end

return CreatureModels
