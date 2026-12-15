--[[
	Structures
	Builders for the interactive landmarks of a world: spawn plazas, gates,
	chests, the puzzle vault, puzzle pieces, bridges, jump pads, the hidden cave
	cover, the cloud sea... Pure geometry: services attach prompts and logic.
]]

local CollectionService = game:GetService("CollectionService")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Build = require(Shared:WaitForChild("Models"):WaitForChild("Build"))

local Structures = {}

local function rgb(r, g, b)
	return Color3.fromRGB(r, g, b)
end

local SMOOTH = Enum.Material.SmoothPlastic
local NEON = Enum.Material.Neon
local GLASS = Enum.Material.Glass

function Structures.SpawnPad(parent: Instance, cf: CFrame, accent: Color3)
	local m = Build.Model("SpawnPlaza", parent)
	Build.Cylinder(m, "Plaza", 1, 26, cf * CFrame.new(0, 0.3, 0), rgb(235, 235, 240), Enum.Material.Marble, true)
	Build.Cylinder(m, "Inlay", 1.02, 16, cf * CFrame.new(0, 0.32, 0), accent, NEON)
	Build.Cylinder(m, "Center", 1.04, 12, cf * CFrame.new(0, 0.34, 0), rgb(245, 245, 250), Enum.Material.Marble)
	return m
end

function Structures.Gate(parent: Instance, cf: CFrame, color: Color3, title: string, subtitle: string?)
	local m = Build.Model("Gate", parent)
	local stone = rgb(240, 238, 245)
	Build.Block(m, "Step", Vector3.new(14, 1, 6), cf * CFrame.new(0, 0.5, 0), stone, Enum.Material.Marble, true)
	for side = -1, 1, 2 do
		Build.Block(m, "Pillar", Vector3.new(2, 12, 2), cf * CFrame.new(side * 5.5, 7, 0), stone, Enum.Material.Marble, true)
		Build.Ball(m, "Orb", 1.6, cf * CFrame.new(side * 5.5, 13.8, 0), color, NEON)
	end
	Build.Block(m, "Top", Vector3.new(13, 1.6, 2.4), cf * CFrame.new(0, 13.4, 0), stone, Enum.Material.Marble, true)
	local portal = Build.Block(m, "Portal", Vector3.new(9, 11, 0.4), cf * CFrame.new(0, 6.6, 0), color, NEON)
	portal.Transparency = 0.35
	portal.CanQuery = true
	Build.Particles(portal, "Sparkle", color, 1.6).Rate = 14
	Build.Light(portal, color, 18, 1.5)
	-- walking into the portal travels: an invisible, thicker trigger so that
	-- fast movement (Wind Dash) cannot skip through the thin portal surface
	local trigger = Build.Block(m, "PortalTrigger", Vector3.new(8.6, 10.6, 3), cf * CFrame.new(0, 6.6, 0), color)
	trigger.Transparency = 1
	trigger.CastShadow = false
	trigger.CanTouch = true
	local label = Build.Billboard(portal, title, Vector3.new(0, 8.5, 0), { Size = UDim2.fromOffset(260, 44), MaxDistance = 160 })
	-- the client rewrites this line per player ("Walk in to travel" / what is missing)
	local sub = Instance.new("TextLabel")
	sub.Name = "Sub"
	sub.BackgroundTransparency = 1
	sub.Position = UDim2.fromScale(0, 1)
	sub.Size = UDim2.fromScale(1, 0.6)
	sub.Font = Enum.Font.GothamBold
	sub.TextScaled = true
	sub.Text = subtitle or "Walk in to travel"
	sub.TextColor3 = rgb(255, 240, 200)
	sub.TextStrokeTransparency = 0.4
	sub.Parent = label
	return m, portal, trigger
end

function Structures.Chest(parent: Instance, cf: CFrame, trim: Color3)
	local m = Build.Model("Chest", parent)
	local wood = rgb(150, 100, 60)
	local base = Build.Block(m, "Base", Vector3.new(3.2, 2, 2.2), cf * CFrame.new(0, 1, 0), wood, Enum.Material.WoodPlanks, true)
	base.CanQuery = true
	local lid = Build.Block(m, "Lid", Vector3.new(3.3, 0.9, 2.3), cf * CFrame.new(0, 2.45, 0), wood, Enum.Material.WoodPlanks, true)
	for side = -1, 1, 2 do
		Build.Block(m, "Band", Vector3.new(0.3, 2.95, 2.35), cf * CFrame.new(side * 1.2, 1.5, 0), trim, Enum.Material.Foil)
	end
	Build.Block(m, "Lock", Vector3.new(0.6, 0.7, 0.2), cf * CFrame.new(0, 1.9, -1.2), trim, NEON)
	local glow = Instance.new("Attachment")
	glow.Name = "Glow"
	glow.Position = Vector3.new(0, 0.6, 0)
	glow.Parent = lid
	Build.Particles(glow, "Sparkle", rgb(255, 230, 120), 1).Rate = 4
	m.PrimaryPart = base
	return m, base, lid
end

function Structures.Vault(parent: Instance, cf: CFrame, color: Color3)
	local m = Build.Model("Vault", parent)
	local stone = rgb(200, 195, 190)
	Build.Block(m, "Floor", Vector3.new(22, 1, 22), cf * CFrame.new(0, 0.5, 0), stone, Enum.Material.Cobblestone, true)
	Build.Block(m, "BackWall", Vector3.new(22, 12, 2), cf * CFrame.new(0, 7, 10), stone, Enum.Material.Cobblestone, true)
	for side = -1, 1, 2 do
		Build.Block(m, "SideWall", Vector3.new(2, 12, 22), cf * CFrame.new(side * 10, 7, 0), stone, Enum.Material.Cobblestone, true)
		Build.Block(m, "FrontWall", Vector3.new(6, 12, 2), cf * CFrame.new(side * 7, 7, -10), stone, Enum.Material.Cobblestone, true)
	end
	Build.Block(m, "Lintel", Vector3.new(8, 3, 2), cf * CFrame.new(0, 11.5, -10), stone, Enum.Material.Cobblestone, true)
	Build.Block(m, "Roof", Vector3.new(24, 1.5, 24), cf * CFrame.new(0, 13.75, 0), color, SMOOTH, true)
	local door = Build.Block(m, "Door", Vector3.new(8, 10, 1), cf * CFrame.new(0, 6, -10), color, Enum.Material.Foil, true)
	door.CanQuery = true
	CollectionService:AddTag(door, "VaultDoor")
	Build.Block(m, "Seal", Vector3.new(3, 3, 0.3), cf * CFrame.new(0, 7, -10.6), rgb(255, 240, 180), NEON)
	local lightPart = Build.Ball(m, "Lamp", 1.4, cf * CFrame.new(0, 11, 0), color, NEON)
	Build.Light(lightPart, color, 24, 1.6)
	return m, door, {
		Chest = cf * CFrame.new(-5, 1, 5),
		Creature = cf * CFrame.new(4, 1, 3),
	}
end

-- Puzzle piece: runestone (Sequence), pressure plate (Plates), pillar (Colors)
function Structures.PuzzlePiece(parent: Instance, cf: CFrame, kind: string, color: Color3, index: number)
	local m = Build.Model("Piece" .. index, parent)
	local stone = rgb(170, 165, 160)
	local active
	if kind == "Plates" then
		Build.Cylinder(m, "Rim", 0.6, 9, cf * CFrame.new(0, 0.3, 0), stone, Enum.Material.Cobblestone, true)
		active = Build.Cylinder(m, "Plate", 0.4, 7, cf * CFrame.new(0, 0.65, 0), color, NEON, true)
		active.CanTouch = true
	elseif kind == "Colors" then
		Build.Block(m, "Base", Vector3.new(3.4, 1, 3.4), cf * CFrame.new(0, 0.5, 0), stone, Enum.Material.Marble, true)
		Build.Block(m, "Column", Vector3.new(2, 5, 2), cf * CFrame.new(0, 3.5, 0), stone, Enum.Material.Marble, true)
		active = Build.Ball(m, "Gem", 2.4, cf * CFrame.new(0, 7.2, 0), color, NEON)
		active.CanQuery = true
	else
		active = Build.Block(m, "Stone", Vector3.new(3, 6, 1.6), cf * CFrame.new(0, 3, 0), stone, Enum.Material.Slate, true)
		active.CanQuery = true
		Build.Block(m, "Glyph", Vector3.new(1.6, 1.6, 0.1), cf * CFrame.new(0, 3.6, -0.82), color, NEON)
		Build.Block(m, "GlyphBack", Vector3.new(1.6, 1.6, 0.1), cf * CFrame.new(0, 3.6, 0.82), color, NEON)
	end
	return m, active
end

function Structures.Tablet(parent: Instance, cf: CFrame, title: string)
	local m = Build.Model("HintTablet", parent)
	local slab = Build.Block(m, "Slab", Vector3.new(7, 5, 0.8), cf * CFrame.new(0, 3.6, 0) * CFrame.Angles(-0.25, 0, 0), rgb(200, 195, 185), Enum.Material.Slate, true)
	Build.Block(m, "Stand", Vector3.new(2, 2, 1), cf * CFrame.new(0, 1, 0.3), rgb(170, 165, 160), Enum.Material.Slate, true)
	local gui = Instance.new("SurfaceGui")
	gui.Name = "Hint"
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 40
	gui.LightInfluence = 0
	local titleLabel = Instance.new("TextLabel")
	titleLabel.Name = "Title"
	titleLabel.BackgroundTransparency = 1
	titleLabel.Size = UDim2.fromScale(1, 0.3)
	titleLabel.Font = Enum.Font.FredokaOne
	titleLabel.TextScaled = true
	titleLabel.Text = title
	titleLabel.TextColor3 = rgb(60, 50, 40)
	titleLabel.Parent = gui
	local row = Instance.new("Frame")
	row.Name = "Symbols"
	row.BackgroundTransparency = 1
	row.Position = UDim2.fromScale(0.05, 0.38)
	row.Size = UDim2.fromScale(0.9, 0.5)
	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.VerticalAlignment = Enum.VerticalAlignment.Center
	layout.Padding = UDim.new(0.02, 0)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = row
	row.Parent = gui
	gui.Parent = slab
	return m, row
end

function Structures.Obelisk(parent: Instance, cf: CFrame, color: Color3)
	local m = Build.Model("TrialObelisk", parent)
	Build.Block(m, "Base", Vector3.new(6, 1, 6), cf * CFrame.new(0, 0.5, 0), rgb(60, 60, 80), Enum.Material.Granite, true)
	local shaft = Build.Block(m, "Shaft", Vector3.new(2.6, 12, 2.6), cf * CFrame.new(0, 7, 0), rgb(40, 40, 60), Enum.Material.Granite, true)
	shaft.CanQuery = true
	Build.Spike(m, "Tip", 2.5, 2.6, cf * CFrame.new(0, 13, 0), color, NEON)
	Build.Block(m, "Rune", Vector3.new(1.2, 6, 0.2), cf * CFrame.new(0, 7, -1.35), color, NEON)
	Build.Particles(shaft, "Stars", color, 1)
	return m, shaft
end

function Structures.WishFountain(parent: Instance, cf: CFrame)
	local m = Build.Model("WishFountain", parent)
	Build.Cylinder(m, "Basin", 2, 20, cf * CFrame.new(0, 1, 0), rgb(255, 240, 250), Enum.Material.Marble, true)
	local water = Build.Cylinder(m, "Water", 0.3, 18, cf * CFrame.new(0, 1.9, 0), rgb(170, 220, 255), GLASS)
	water.Transparency = 0.3
	Build.Cylinder(m, "Pillar", 6, 2, cf * CFrame.new(0, 4, 0), rgb(255, 240, 250), Enum.Material.Marble, true)
	local star = Build.Ball(m, "WishStar", 2.6, cf * CFrame.new(0, 8.5, 0), rgb(255, 250, 220), NEON)
	star.CanQuery = true
	star:SetAttribute("Spin", 1)
	Build.Particles(star, "Rainbow", nil, 1.5)
	Build.Light(star, rgb(255, 220, 255), 22, 1.6)
	return m, star
end

local BRIDGE_STYLES = {
	Bridge = { Plank = rgb(170, 125, 80), Rope = rgb(220, 200, 160), Material = Enum.Material.WoodPlanks },
	Crystal = { Plank = rgb(180, 200, 255), Rope = rgb(220, 200, 255), Material = GLASS },
	Stone = { Plank = rgb(210, 200, 180), Rope = rgb(180, 170, 150), Material = Enum.Material.Limestone },
}

function Structures.Bridge(parent: Instance, from: Vector3, to: Vector3, style: string?)
	local s = BRIDGE_STYLES[style or "Bridge"] or BRIDGE_STYLES.Bridge
	local m = Build.Model("Bridge", parent)
	local flatFrom = Vector3.new(from.X, from.Y, from.Z)
	local delta = to - flatFrom
	local length = delta.Magnitude
	local count = math.max(2, math.floor(length / 3))
	for i = 0, count do
		local t = i / count
		local sag = math.sin(t * math.pi) * math.min(4, length / 40)
		local pos = flatFrom:Lerp(to, t) - Vector3.new(0, sag, 0)
		local plank = Build.Block(m, "Plank", Vector3.new(8, 0.6, 2.6), CFrame.lookAt(pos, pos + Vector3.new(delta.X, 0, delta.Z)), s.Plank, s.Material, true)
		plank.CanQuery = true
		if s.Material == GLASS then
			plank.Transparency = 0.25
		end
		if i % 3 == 0 then
			for side = -1, 1, 2 do
				Build.Block(m, "Post", Vector3.new(0.4, 3, 0.4), plank.CFrame * CFrame.new(side * 4, 1.5, 0), s.Rope, Enum.Material.Wood)
			end
		end
	end
	return m
end

function Structures.JumpPad(parent: Instance, cf: CFrame, launch: Vector3, color: Color3)
	local m = Build.Model("JumpPad", parent)
	Build.Cylinder(m, "Ring", 0.8, 8, cf * CFrame.new(0, 0.4, 0), rgb(240, 240, 245), Enum.Material.Marble, true)
	local pad = Build.Cylinder(m, "Pad", 0.4, 6, cf * CFrame.new(0, 0.9, 0), color, NEON, true)
	pad.CanTouch = true
	pad:SetAttribute("Launch", launch)
	CollectionService:AddTag(pad, "BouncePad")
	Build.Particles(pad, "Sparkle", color, 1).Rate = 8
	return m, pad
end

local COVERS = {
	Waterfall = { Color = rgb(140, 200, 255), Material = GLASS, Transparency = 0.3, FX = "Clouds" },
	CrystalCurtain = { Color = rgb(200, 160, 255), Material = GLASS, Transparency = 0.35, FX = "Sparkle" },
	IceCurtain = { Color = rgb(200, 240, 255), Material = Enum.Material.Ice, Transparency = 0.35, FX = "Snow" },
	Lavafall = { Color = rgb(255, 120, 40), Material = NEON, Transparency = 0.25, FX = "Fire" },
	Vines = { Color = rgb(70, 140, 60), Material = Enum.Material.Grass, Transparency = 0.15, FX = "Leaves" },
	ShadowVeil = { Color = rgb(20, 10, 30), Material = SMOOTH, Transparency = 0.15, FX = "Shadow" },
	Starlight = { Color = rgb(255, 230, 150), Material = GLASS, Transparency = 0.35, FX = "Stars" },
}

-- A see-through, walk-through curtain hiding a cave entrance
function Structures.CaveCover(parent: Instance, position: Vector3, direction: Vector3, style: string)
	local s = COVERS[style] or COVERS.Waterfall
	local m = Build.Model("CaveCover", parent)
	local cf = CFrame.lookAt(position, position + direction)
	local curtain = Build.Block(m, "Curtain", Vector3.new(11, 13, 0.6), cf * CFrame.new(0, 1.5, 0), s.Color, s.Material, false)
	curtain.Transparency = s.Transparency
	curtain.CastShadow = false
	if style == "Vines" then
		for i = -4, 4 do
			Build.Block(m, "Vine", Vector3.new(0.4, 12, 0.4), cf * CFrame.new(i * 1.2, 1.5, -0.5), s.Color, Enum.Material.Grass, false)
		end
	end
	local emitter = Build.Particles(curtain, s.FX, s.Color, 1.4)
	emitter.Rate = 16
	if style == "Waterfall" or style == "Lavafall" then
		emitter.Acceleration = Vector3.new(0, -20, 0)
	end
	return m
end

function Structures.Platform(parent: Instance, cf: CFrame, size: Vector3, style: string, hidden: boolean?)
	local color = if style == "Shadow" then rgb(120, 80, 200) elseif style == "Stone" then rgb(200, 190, 170) else rgb(250, 250, 255)
	local material = if style == "Shadow" then NEON elseif style == "Stone" then Enum.Material.Limestone else SMOOTH
	local part
	if style == "Cloud" then
		part = Build.Ball(parent, "Platform", size, cf, color, material, true)
	else
		part = Build.Block(parent, "Platform", size, cf, color, material, true)
	end
	part.CanQuery = true
	if hidden then
		part.Transparency = 1
		part:SetAttribute("RevealTransparency", 0.35)
		CollectionService:AddTag(part, "HiddenPlatform")
	elseif style == "Cloud" then
		part.Transparency = 0.25
	end
	return part
end

function Structures.Spire(parent: Instance, cf: CFrame, height: number, color: Color3)
	local m = Build.Model("Spire", parent)
	local steps = 4
	for i = 1, steps do
		local w = 9 - i
		Build.Block(m, "Rock", Vector3.new(w, height / steps, w), cf * CFrame.new(0, (i - 0.5) * height / steps, 0) * CFrame.Angles(0, i * 0.4, 0), color, Enum.Material.Rock, true)
	end
	Build.Cylinder(m, "Top", 1, 8, cf * CFrame.new(0, height + 0.5, 0), color, Enum.Material.Rock, true)
	return m, cf * CFrame.new(0, height + 1, 0)
end

function Structures.CloudSea(parent: Instance, center: Vector3, color: Color3, rng: Random)
	local m = Build.Model("CloudSea", parent)
	for _ = 1, 26 do
		local angle = rng:NextNumber() * math.pi * 2
		local dist = rng:NextNumber() * 650
		local w = 120 + rng:NextNumber() * 140
		local cloud = Build.Ball(m, "Cloud", Vector3.new(w, 24 + rng:NextNumber() * 20, w * (0.6 + rng:NextNumber() * 0.4)), CFrame.new(center + Vector3.new(math.cos(angle) * dist, -95 - rng:NextNumber() * 20, math.sin(angle) * dist)), color, SMOOTH)
		cloud.Transparency = 0.08
		cloud.CastShadow = false
	end
	-- a few higher drifting clouds for depth
	for _ = 1, 10 do
		local angle = rng:NextNumber() * math.pi * 2
		local dist = 320 + rng:NextNumber() * 380
		local w = 30 + rng:NextNumber() * 40
		local cloud = Build.Ball(m, "Drift", Vector3.new(w, 10, w * 0.6), CFrame.new(center + Vector3.new(math.cos(angle) * dist, -30 + rng:NextNumber() * 80, math.sin(angle) * dist)), color, SMOOTH)
		cloud.Transparency = 0.15
		cloud.CastShadow = false
	end
	return m
end

function Structures.Sign(parent: Instance, cf: CFrame, text: string, color: Color3?)
	local m = Build.Model("Sign", parent)
	Build.Block(m, "Post", Vector3.new(0.5, 5, 0.5), cf * CFrame.new(0, 2.5, 0), rgb(120, 85, 55), Enum.Material.Wood, true)
	local board = Build.Block(m, "Board", Vector3.new(6, 2.4, 0.4), cf * CFrame.new(0, 4.6, 0), color or rgb(170, 125, 80), Enum.Material.WoodPlanks, true)
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 40
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.Font = Enum.Font.FredokaOne
	label.TextScaled = true
	label.Text = text
	label.TextColor3 = rgb(255, 250, 235)
	label.TextStrokeTransparency = 0.5
	label.Parent = gui
	gui.Parent = board
	local back = gui:Clone()
	back.Face = Enum.NormalId.Back
	back.Parent = board
	return m
end

return Structures
