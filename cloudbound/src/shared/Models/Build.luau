--[[
	Build
	Small helpers for constructing procedural models out of parts. Used by the
	creature, building, NPC and world builders on both server and client.
	All parts are anchored; collision is opt-in.
]]

local Build = {}

local DEFAULT_MATERIAL = Enum.Material.SmoothPlastic

export type PartProps = {
	Name: string?,
	Size: Vector3,
	CFrame: CFrame,
	Color: Color3?,
	Material: Enum.Material?,
	Shape: Enum.PartType?,
	Transparency: number?,
	Reflectance: number?,
	CanCollide: boolean?,
	CastShadow: boolean?,
	Parent: Instance?,
	Class: string?,
}

function Build.Part(props: PartProps): BasePart
	local part = Instance.new(props.Class or "Part") :: BasePart
	part.Name = props.Name or "Part"
	if props.Shape and part:IsA("Part") then
		(part :: Part).Shape = props.Shape
	end
	part.Size = props.Size
	part.CFrame = props.CFrame
	part.Color = props.Color or Color3.new(1, 1, 1)
	part.Material = props.Material or DEFAULT_MATERIAL
	part.Transparency = props.Transparency or 0
	part.Reflectance = props.Reflectance or 0
	part.Anchored = true
	part.CanCollide = props.CanCollide == true
	part.CanTouch = props.CanCollide == true
	part.CanQuery = props.CanCollide == true
	part.CastShadow = props.CastShadow ~= false
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	if props.Parent then
		part.Parent = props.Parent
	end
	return part
end

function Build.Block(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material?, collide: boolean?)
	return Build.Part({ Parent = parent, Name = name, Size = size, CFrame = cf, Color = color, Material = material, CanCollide = collide })
end

-- Ellipsoid (true ball when uniform)
function Build.Ball(parent: Instance, name: string, size: Vector3 | number, cf: CFrame, color: Color3, material: Enum.Material?, collide: boolean?)
	local vec = if typeof(size) == "number" then Vector3.new(size, size, size) else size :: Vector3
	if vec.X == vec.Y and vec.Y == vec.Z then
		return Build.Part({ Parent = parent, Name = name, Size = vec, CFrame = cf, Color = color, Material = material, Shape = Enum.PartType.Ball, CanCollide = collide })
	end
	local part = Build.Part({ Parent = parent, Name = name, Size = vec, CFrame = cf, Color = color, Material = material, CanCollide = collide })
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Parent = part
	return part
end

-- Vertical cylinder centered at cf
function Build.Cylinder(parent: Instance, name: string, height: number, diameter: number, cf: CFrame, color: Color3, material: Enum.Material?, collide: boolean?)
	return Build.Part({
		Parent = parent,
		Name = name,
		Size = Vector3.new(height, diameter, diameter),
		CFrame = cf * CFrame.Angles(0, 0, math.pi / 2),
		Color = color,
		Material = material,
		Shape = Enum.PartType.Cylinder,
		CanCollide = collide,
	})
end

function Build.Wedge(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material?, collide: boolean?)
	return Build.Part({ Parent = parent, Name = name, Size = size, CFrame = cf, Color = color, Material = material, Class = "WedgePart", CanCollide = collide })
end

-- Cone-ish spike made of a tapered stack (cheap, reads well at distance)
function Build.Spike(parent: Instance, name: string, height: number, width: number, cf: CFrame, color: Color3, material: Enum.Material?)
	local model = Instance.new("Model")
	model.Name = name
	local steps = 3
	for i = 1, steps do
		local t = (i - 1) / steps
		local w = width * (1 - t * 0.75)
		local h = height / steps
		Build.Block(model, "Spike" .. i, Vector3.new(w, h, w), cf * CFrame.new(0, h * (i - 0.5), 0) * CFrame.Angles(0, math.rad(45 * i), 0), color, material)
	end
	model.Parent = parent
	return model
end

function Build.Model(name: string, parent: Instance?): Model
	local model = Instance.new("Model")
	model.Name = name
	-- stream every procedural model in one piece (no half-loaded buildings)
	model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	if parent then
		model.Parent = parent
	end
	return model
end

function Build.Light(parent: Instance, color: Color3, range: number?, brightness: number?): PointLight
	local light = Instance.new("PointLight")
	light.Color = color
	light.Range = range or 10
	light.Brightness = brightness or 1.5
	light.Shadows = false
	light.Parent = parent
	return light
end

local TEXTURES = {
	Sparkle = "rbxasset://textures/particles/sparkles_main.dds",
	Fire = "rbxasset://textures/particles/fire_main.dds",
	Smoke = "rbxasset://textures/particles/smoke_main.dds",
}
Build.Textures = TEXTURES

local RAINBOW = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 90, 90)),
	ColorSequenceKeypoint.new(0.2, Color3.fromRGB(255, 200, 80)),
	ColorSequenceKeypoint.new(0.4, Color3.fromRGB(120, 255, 120)),
	ColorSequenceKeypoint.new(0.6, Color3.fromRGB(90, 200, 255)),
	ColorSequenceKeypoint.new(0.8, Color3.fromRGB(170, 110, 255)),
	ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 110, 220)),
})
Build.Rainbow = RAINBOW

-- Particle presets used by creatures, nodes, chests and props.
function Build.Particles(parent: Instance, preset: string, color: Color3?, scale: number?): ParticleEmitter
	local s = scale or 1
	local emitter = Instance.new("ParticleEmitter")
	emitter.Name = "FX_" .. preset
	emitter.LightEmission = 0.6
	emitter.Texture = TEXTURES.Sparkle
	emitter.Color = ColorSequence.new(color or Color3.new(1, 1, 1))
	emitter.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35 * s), NumberSequenceKeypoint.new(1, 0) })
	emitter.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.1), NumberSequenceKeypoint.new(1, 1) })
	emitter.Lifetime = NumberRange.new(0.8, 1.4)
	emitter.Rate = 6
	emitter.Speed = NumberRange.new(0.5, 1.5)
	emitter.SpreadAngle = Vector2.new(180, 180)
	emitter.Rotation = NumberRange.new(0, 360)
	emitter.RotSpeed = NumberRange.new(-60, 60)

	if preset == "Fire" then
		emitter.Texture = TEXTURES.Fire
		emitter.Color = ColorSequence.new(color or Color3.fromRGB(255, 160, 60), Color3.fromRGB(255, 60, 20))
		emitter.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.8 * s), NumberSequenceKeypoint.new(1, 0.1) })
		emitter.Acceleration = Vector3.new(0, 4, 0)
		emitter.Rate = 10
		emitter.LightEmission = 0.9
	elseif preset == "Smoke" or preset == "Shadow" or preset == "Clouds" then
		emitter.Texture = TEXTURES.Smoke
		local base = color or (if preset == "Shadow" then Color3.fromRGB(80, 40, 140) else Color3.fromRGB(240, 240, 250))
		emitter.Color = ColorSequence.new(base)
		emitter.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.6 * s), NumberSequenceKeypoint.new(1, 1.6 * s) })
		emitter.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.5), NumberSequenceKeypoint.new(1, 1) })
		emitter.LightEmission = if preset == "Shadow" then 0.2 else 0.1
		emitter.Rate = 5
		emitter.Speed = NumberRange.new(0.3, 0.8)
	elseif preset == "Snow" then
		emitter.Color = ColorSequence.new(color or Color3.fromRGB(240, 248, 255))
		emitter.Acceleration = Vector3.new(0, -2, 0)
		emitter.Rate = 8
	elseif preset == "Stars" then
		emitter.Color = ColorSequence.new(color or Color3.fromRGB(255, 240, 150))
		emitter.Rate = 8
		emitter.LightEmission = 1
	elseif preset == "Rainbow" then
		emitter.Color = RAINBOW
		emitter.Rate = 10
		emitter.LightEmission = 1
	elseif preset == "Aurora" then
		emitter.Color = ColorSequence.new(Color3.fromRGB(110, 255, 190), Color3.fromRGB(170, 110, 255))
		emitter.Rate = 9
		emitter.LightEmission = 1
	elseif preset == "Leaves" then
		emitter.Color = ColorSequence.new(color or Color3.fromRGB(120, 220, 110))
		emitter.Acceleration = Vector3.new(0, -1, 0)
		emitter.Rate = 5
	elseif preset == "Glow" then
		emitter.Rate = 3
		emitter.LightEmission = 1
	end
	emitter.Parent = parent
	return emitter
end

function Build.Billboard(parent: Instance, text: string, offset: Vector3, options: { Color: Color3?, Size: UDim2?, MaxDistance: number?, Font: Enum.Font?, Stroke: boolean? }?)
	local opts = options or {}
	local gui = Instance.new("BillboardGui")
	gui.Name = "Label"
	gui.Size = opts.Size or UDim2.fromOffset(220, 46)
	gui.StudsOffset = offset
	gui.AlwaysOnTop = false
	gui.LightInfluence = 0
	gui.MaxDistance = opts.MaxDistance or 120
	local label = Instance.new("TextLabel")
	label.Name = "Text"
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.Font = opts.Font or Enum.Font.FredokaOne
	label.Text = text
	label.TextScaled = true
	label.TextColor3 = opts.Color or Color3.new(1, 1, 1)
	label.TextStrokeTransparency = if opts.Stroke == false then 1 else 0.4
	label.TextStrokeColor3 = Color3.fromRGB(20, 30, 60)
	label.Parent = gui
	gui.Parent = parent
	return gui
end

-- Ensures a model has an invisible root part and returns it
function Build.Root(model: Model, cf: CFrame, size: Vector3?): BasePart
	local root = Build.Part({
		Parent = model,
		Name = "Root",
		Size = size or Vector3.new(1, 1, 1),
		CFrame = cf,
		Transparency = 1,
		CastShadow = false,
	})
	model.PrimaryPart = root
	return root
end

return Build
