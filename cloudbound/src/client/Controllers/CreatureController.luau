--[[
	CreatureController
	All creature visuals are built and animated on the client, so the server
	only replicates one invisible anchor part per wild creature and a short
	attribute string per player / habitat.

	* Wild creatures follow their server anchor, hide when inactive (day/night,
	  timed appearances) and appear ghostly on hidden paths without Shadow Sight.
	* Companions: every player's equipped creatures follow them (other players'
	  companions can be hidden in Settings for performance).
	* Habitat displays on islands show the creatures their owner arranged.
	* Explorer trait: nearby unopened chests / undiscovered artifacts get a
	  marker while an Explorer creature is equipped.

	Every model's parts are moved with one BulkMoveTo per frame and only
	creatures near the camera are animated.
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Content = require(Shared:WaitForChild("Content"))
local CreatureModels = require(Shared:WaitForChild("Models"):WaitForChild("CreatureModels"))

local Client = script.Parent.Parent
local State = require(Client:WaitForChild("State"))

local CreatureController = {}
local WorldController -- set in Init (for Shadow Sight state)

local player = Players.LocalPlayer
local RANGE = 230
local container: Folder

local FLYERS = { Bird = 2.5, Moth = 2.5, Dragon = 3, Whale = 4.5, Wisp = 2, Jelly = 2.5, Owl = 2.2 }

type Pet = {
	Key: string,
	CreatureId: string,
	Starlit: boolean,
	Model: Model,
	Parts: { BasePart },
	Offsets: { CFrame },
	Kinds: { string },
	Sides: { number },
	BaseTransparency: { number },
	Hover: number,
	Anim: string,
	Position: Vector3,
	Yaw: number,
	Moving: number,
	Phase: number,
	Ghost: number,
	Visible: boolean,
	Speed: number,
	Target: (pet: Pet) -> (Vector3?, Vector3?), -- ground position, look-at point
}

local pets: { [string]: Pet } = {}
local instanceKeys: { [Instance]: string } = setmetatable({}, { __mode = "k" }) :: any
local nextKey = 0

-- A stable key per server instance (names and paths can change when it is removed)
local function keyFor(instance: Instance, prefix: string): string
	local key = instanceKeys[instance]
	if not key then
		nextKey += 1
		key = prefix .. nextKey
		instanceKeys[instance] = key
	end
	return key
end
local partsBuffer: { BasePart } = {}
local cframeBuffer: { CFrame } = {}

local function reducedEffects(): boolean
	return State.Data ~= nil and State.Data.Settings.ReducedEffects == true
end

----------------------------------------------------------------------------------------------------
-- Pet records
----------------------------------------------------------------------------------------------------

local function destroyPet(key: string)
	local pet = pets[key]
	if pet then
		pet.Model:Destroy()
		pets[key] = nil
	end
end

local function createPet(key: string, creatureId: string, starlit: boolean, start: Vector3, target: (Pet) -> (Vector3?, Vector3?)): Pet?
	local creature = Content.Creature[creatureId]
	if not creature then
		return nil
	end
	local model = CreatureModels.Build(creatureId, { Starlit = starlit, ReducedEffects = reducedEffects() })
	if not model then
		return nil
	end
	local root = model.PrimaryPart
	local rootCf = if root then root.CFrame else CFrame.new()
	local parts, offsets, kinds, sides, transparency = {}, {}, {}, {}, {}
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			table.insert(parts, d)
			table.insert(offsets, rootCf:ToObjectSpace(d.CFrame))
			local kind = d:GetAttribute("AnimPart")
			table.insert(kinds, if type(kind) == "string" then kind else "")
			local side = d:GetAttribute("Side")
			table.insert(sides, if type(side) == "number" then side else 0)
			table.insert(transparency, d.Transparency)
		end
	end
	local anim = creature.Anim or "Bob"
	local hover = FLYERS[creature.Archetype] or (if anim == "Flap" then 2.5 else 0)
	hover *= creature.Size or 1
	model.Name = key
	model.Parent = container
	local pet: Pet = {
		Key = key,
		CreatureId = creatureId,
		Starlit = starlit,
		Model = model,
		Parts = parts,
		Offsets = offsets,
		Kinds = kinds,
		Sides = sides,
		BaseTransparency = transparency,
		Hover = hover,
		Anim = anim,
		Position = start,
		Yaw = math.random() * math.pi * 2,
		Moving = 0,
		Phase = math.random() * 10,
		Ghost = 0,
		Visible = true,
		Speed = 9,
		Target = target,
	}
	pets[key] = pet
	return pet
end

local function setGhost(pet: Pet, ghost: number)
	if math.abs(pet.Ghost - ghost) < 0.01 then
		return
	end
	pet.Ghost = ghost
	for i, part in pet.Parts do
		local base = pet.BaseTransparency[i]
		if base < 1 then
			part.Transparency = base + (1 - base) * ghost
		end
	end
	for _, d in pet.Model:GetDescendants() do
		if d:IsA("ParticleEmitter") or d:IsA("PointLight") then
			d.Enabled = ghost < 0.5
		end
	end
end

local function setVisible(pet: Pet, visible: boolean)
	if pet.Visible == visible then
		return
	end
	pet.Visible = visible
	pet.Model.Parent = if visible then container else nil
end

----------------------------------------------------------------------------------------------------
-- Animation
----------------------------------------------------------------------------------------------------

local function hinged(offset: CFrame, hinge: Vector3, rotation: CFrame): CFrame
	return CFrame.new(hinge) * rotation * CFrame.new(-hinge) * offset
end

local function animatePart(kind: string, offset: CFrame, side: number, t: number, moving: number, flap: boolean): CFrame
	if kind == "Wing" or kind == "SideWing" then
		local amp = (if flap then 0.6 else 0.2) * (if kind == "SideWing" then 0.5 else 1)
		local speed = if flap then 13 else 4
		local s = if side == 0 then 1 else side
		local angle = math.sin(t * speed) * amp * s
		return hinged(offset, Vector3.new(offset.X * 0.25, offset.Y, offset.Z), CFrame.Angles(0, 0, angle))
	elseif kind == "Tail" then
		local angle = math.sin(t * (5 + moving * 5) - side * 0.7) * (0.25 + moving * 0.15)
		return hinged(offset, Vector3.new(0, offset.Y, offset.Z * 0.6), CFrame.Angles(0, angle, 0))
	elseif kind == "Ear" then
		local twitch = math.sin(t * 2.3 + side) * 0.08 + (if math.sin(t * 0.7 + side) > 0.97 then 0.25 else 0)
		return hinged(offset, Vector3.new(offset.X, offset.Y - 0.6, offset.Z), CFrame.Angles(0, 0, twitch * side))
	elseif kind == "Arm" then
		local angle = math.sin(t * 7) * side * 0.6 * moving + math.sin(t * 1.5) * 0.05
		return hinged(offset, Vector3.new(offset.X, offset.Y + 0.6, offset.Z), CFrame.Angles(angle, 0, 0))
	elseif kind == "Orbit" then
		return CFrame.Angles(0, t * 1.4 + side, 0) * offset
	elseif kind == "Tentacle" then
		local angle = math.sin(t * 3 + side) * 0.25
		return hinged(offset, Vector3.new(offset.X, offset.Y + 0.5, offset.Z), CFrame.Angles(angle, 0, angle * 0.5))
	elseif kind == "Segment" then
		local weight = if side == 0 then 0.4 else 1
		return CFrame.new(math.sin(t * 3 - side * 0.7) * 0.35 * weight, 0, 0) * offset
	elseif kind == "Fluke" then
		return hinged(offset, Vector3.new(0, offset.Y, offset.Z - 0.8), CFrame.Angles(math.sin(t * 2) * 0.25, 0, 0))
	end
	return offset
end

local function stepPet(pet: Pet, dt: number, t: number)
	local ground, lookAt = pet.Target(pet)
	if ground then
		local delta = ground - pet.Position
		local distance = delta.Magnitude
		if distance > 120 then
			pet.Position = ground -- teleported owner / streamed in
			distance = 0
		elseif distance > 0.05 then
			local alpha = 1 - math.exp(-dt * (if distance > 12 then 4 else 2.4))
			pet.Position += delta * alpha
		end
		local flat = Vector3.new(delta.X, 0, delta.Z)
		local moving = math.clamp(flat.Magnitude / 3, 0, 1)
		pet.Moving += (moving - pet.Moving) * math.min(dt * 6, 1)
		local face = if flat.Magnitude > 0.6 then flat elseif lookAt then (lookAt - pet.Position) * Vector3.new(1, 0, 1) else nil
		if face and face.Magnitude > 0.1 then
			local desired = math.atan2(-face.X, -face.Z)
			local diff = (desired - pet.Yaw + math.pi) % (math.pi * 2) - math.pi
			pet.Yaw += diff * math.min(dt * 6, 1)
		end
	end

	local tt = t + pet.Phase
	local lift, roll, pitch, spin = 0, 0, 0, 0
	local anim = pet.Anim
	if anim == "Hop" then
		lift = math.abs(math.sin(tt * 7)) * 0.7 * pet.Moving + math.abs(math.sin(tt * 2.2)) * 0.1
	elseif anim == "Bob" then
		lift = math.sin(tt * 2) * 0.3
	elseif anim == "Flap" then
		lift = math.sin(tt * 3) * 0.4
		pitch = -0.15 * pet.Moving
	elseif anim == "Wiggle" then
		roll = math.sin(tt * 6) * 0.12
		lift = math.abs(math.sin(tt * 6)) * 0.12
	elseif anim == "Swim" then
		pitch = math.sin(tt * 1.5) * 0.08
		lift = math.sin(tt * 1.2) * 0.4
	elseif anim == "Spin" then
		spin = tt * 1.2
		lift = math.sin(tt * 2) * 0.25
	end
	local rootCf = CFrame.new(pet.Position + Vector3.new(0, pet.Hover + lift, 0))
		* CFrame.Angles(0, pet.Yaw + spin, 0)
		* CFrame.Angles(pitch, 0, roll)
	local flap = anim == "Flap" or pet.Hover > 0
	for i, part in pet.Parts do
		local kind = pet.Kinds[i]
		local offset = pet.Offsets[i]
		if kind ~= "" then
			offset = animatePart(kind, offset, pet.Sides[i], tt, pet.Moving, flap)
		end
		table.insert(partsBuffer, part)
		table.insert(cframeBuffer, rootCf * offset)
	end
end

----------------------------------------------------------------------------------------------------
-- Wild creatures
----------------------------------------------------------------------------------------------------

local function wildTarget(anchor: BasePart)
	return function(_pet: Pet): (Vector3?, Vector3?)
		if not anchor.Parent then
			return nil, nil
		end
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		local look = nil
		if root and (root.Position - anchor.Position).Magnitude < 22 then
			look = root.Position
		end
		return anchor.Position - Vector3.new(0, 1.5, 0), look
	end
end

local function refreshWild(anchor: BasePart)
	local key = keyFor(anchor, "wild_")
	local pet = pets[key]
	local active = anchor:GetAttribute("Active") ~= false
	if not pet then
		local creatureId = anchor:GetAttribute("CreatureId")
		if type(creatureId) ~= "string" then
			return
		end
		pet = createPet(key, creatureId, false, anchor.Position - Vector3.new(0, 1.5, 0), wildTarget(anchor))
		if not pet then
			return
		end
		pet.Model:SetAttribute("Wild", true)
	end
	setVisible(pet, active)
	local hidden = anchor:GetAttribute("SpawnType") == "Hidden"
	local sight = WorldController.SightEnabled() and State.Data ~= nil and State.Data.Abilities.shadow_sight == true
	setGhost(pet, if hidden and not sight then 0.8 else 0)
end

local function hookWild(anchor: Instance)
	if not anchor:IsA("BasePart") then
		return
	end
	refreshWild(anchor)
	anchor:GetAttributeChangedSignal("Active"):Connect(function()
		refreshWild(anchor)
	end)
	anchor.AncestryChanged:Connect(function()
		if not anchor:IsDescendantOf(Workspace) then
			destroyPet(keyFor(anchor, "wild_"))
		end
	end)
end

----------------------------------------------------------------------------------------------------
-- Companions & habitat displays
----------------------------------------------------------------------------------------------------

local function parseList(text: any): { { Id: string, Starlit: boolean } }
	local list = {}
	if type(text) ~= "string" then
		return list
	end
	for entry in string.gmatch(text, "[^,]+") do
		local starlit = entry:sub(-1) == "*"
		local id = if starlit then entry:sub(1, -2) else entry
		if Content.Creature[id] then
			table.insert(list, { Id = id, Starlit = starlit })
		end
	end
	return list
end

local function companionTarget(owner: Player, index: number, count: number)
	return function(pet: Pet): (Vector3?, Vector3?)
		local character = owner.Character
		local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if not root or not humanoid then
			return nil, nil
		end
		local cf = root.CFrame
		local spread = (index - (count + 1) / 2) * 3.6
		local back = 4.5 + math.abs(spread) * 0.25
		local groundY = root.Position.Y - humanoid.HipHeight - root.Size.Y / 2
		local goal = cf.Position - cf.LookVector * back + cf.RightVector * spread
		-- idle wander so companions feel alive while you stand still
		if humanoid.MoveDirection.Magnitude < 0.1 then
			local t = os.clock() * 0.35 + pet.Phase
			goal += Vector3.new(math.sin(t) * 1.2, 0, math.cos(t * 1.3) * 1.2)
		end
		return Vector3.new(goal.X, groundY, goal.Z), cf.Position + cf.LookVector * 6
	end
end

local function refreshCompanions(owner: Player)
	local prefix = "pet_" .. owner.UserId .. "_"
	local show = owner == player or State.Data == nil or State.Data.Settings.ShowCreatures ~= false
	local list = if show then parseList(owner:GetAttribute("Creatures")) else {}
	local wanted = {}
	for index, entry in list do
		local key = prefix .. index .. "_" .. entry.Id .. (if entry.Starlit then "*" else "")
		wanted[key] = true
		if not pets[key] then
			local character = owner.Character
			local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
			local start = if root then root.Position - Vector3.new(0, 3, 0) else Vector3.zero
			createPet(key, entry.Id, entry.Starlit, start, companionTarget(owner, index, #list))
		end
	end
	for key in pets do
		if key:sub(1, #prefix) == prefix and not wanted[key] then
			destroyPet(key)
		end
	end
	-- the spread depends on the count: rebuild targets
	for index, entry in list do
		local key = prefix .. index .. "_" .. entry.Id .. (if entry.Starlit then "*" else "")
		local pet = pets[key]
		if pet then
			pet.Target = companionTarget(owner, index, #list)
		end
	end
end

local function hookPlayer(owner: Player)
	refreshCompanions(owner)
	owner:GetAttributeChangedSignal("Creatures"):Connect(function()
		refreshCompanions(owner)
	end)
end

local function displayTarget(model: Model, slot: number, slots: number)
	return function(pet: Pet): (Vector3?, Vector3?)
		local base = model.PrimaryPart
		if not base or not model.Parent then
			return nil, nil
		end
		local center = base.Position + Vector3.new(0, 0.6, 0)
		local angle = (slot - 1) / slots * math.pi * 2
		local t = os.clock() * 0.25 + pet.Phase
		local radius = 3.2 + math.sin(t) * 0.8
		local spot = center + Vector3.new(math.cos(angle + math.sin(t * 0.7) * 0.4) * radius, 0, math.sin(angle + math.sin(t * 0.7) * 0.4) * radius)
		return spot, center
	end
end

local function refreshDisplay(model: Model)
	local prefix = keyFor(model, "disp_") .. "_"
	local list = parseList(model:GetAttribute("Display"))
	local slots = model:GetAttribute("DisplaySlots")
	local count = math.max(if type(slots) == "number" then slots else 3, #list)
	local wanted = {}
	local base = model.PrimaryPart
	for index, entry in list do
		local key = prefix .. index .. "_" .. entry.Id .. (if entry.Starlit then "*" else "")
		wanted[key] = true
		if not pets[key] and base then
			local pet = createPet(key, entry.Id, entry.Starlit, base.Position, displayTarget(model, index, count))
			if pet then
				pet.Hover = math.min(pet.Hover, 2)
			end
		end
	end
	for key in pets do
		if key:sub(1, #prefix) == prefix and not wanted[key] then
			destroyPet(key)
		end
	end
end

local function hookDisplay(model: Instance)
	if not model:IsA("Model") or model:GetAttribute("Display") == nil then
		return
	end
	task.defer(refreshDisplay, model)
	model:GetAttributeChangedSignal("Display"):Connect(function()
		refreshDisplay(model)
	end)
	model.AncestryChanged:Connect(function()
		if not model:IsDescendantOf(Workspace) then
			local prefix = keyFor(model, "disp_") .. "_"
			for key in pets do
				if key:sub(1, #prefix) == prefix then
					destroyPet(key)
				end
			end
		end
	end)
end

----------------------------------------------------------------------------------------------------
-- Explorer sense
----------------------------------------------------------------------------------------------------

local markers: { [Instance]: BillboardGui } = {}

local function explorerScan()
	local data = State.Data
	local radius = if data then State.Bonus().ExplorerRadius else 0
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local seen = {}
	if radius > 0 and root and data then
		local function consider(part: Instance, done: boolean, icon: string)
			if not part:IsA("BasePart") or done then
				return
			end
			if (part.Position - root.Position).Magnitude <= radius then
				seen[part] = true
				if not markers[part] then
					local gui = Instance.new("BillboardGui")
					gui.Name = "ExplorerSense"
					gui.Size = UDim2.fromOffset(46, 46)
					gui.StudsOffset = Vector3.new(0, 4, 0)
					gui.AlwaysOnTop = true
					gui.MaxDistance = radius + 10
					local label = Instance.new("TextLabel")
					label.BackgroundTransparency = 1
					label.Size = UDim2.fromScale(1, 1)
					label.Text = icon
					label.TextScaled = true
					label.Parent = gui
					gui.Adornee = part
					gui.Parent = part
					markers[part] = gui
				end
			end
		end
		for _, base in CollectionService:GetTagged("Chest") do
			local chestId = base:GetAttribute("ChestId")
			consider(base, type(chestId) ~= "string" or data.Exploration.Chests[chestId] == true, "🧭")
		end
		for _, orb in CollectionService:GetTagged("Artifact") do
			local artifactId = orb:GetAttribute("ArtifactId")
			consider(orb, type(artifactId) ~= "string" or data.Exploration.Artifacts[artifactId] == true, "✨")
		end
	end
	for part, gui in markers do
		if not seen[part] then
			gui:Destroy()
			markers[part] = nil
		end
	end
end

----------------------------------------------------------------------------------------------------

local function step(dt: number)
	local camera = Workspace.CurrentCamera
	if not camera then
		return
	end
	local origin = camera.CFrame.Position
	local t = os.clock()
	table.clear(partsBuffer)
	table.clear(cframeBuffer)
	for _, pet in pets do
		if pet.Visible and (pet.Position - origin).Magnitude < RANGE then
			stepPet(pet, math.min(dt, 0.1), t)
		end
	end
	if #partsBuffer > 0 then
		Workspace:BulkMoveTo(partsBuffer, cframeBuffer, Enum.BulkMoveMode.FireCFrameChanged)
	end
end

function CreatureController.Init(worldController)
	WorldController = worldController
	container = Instance.new("Folder")
	container.Name = "ClientCreatures"
	container.Parent = Workspace
end

function CreatureController.Start()
	for _, anchor in CollectionService:GetTagged("WildCreature") do
		hookWild(anchor)
	end
	CollectionService:GetInstanceAddedSignal("WildCreature"):Connect(hookWild)

	for _, other in Players:GetPlayers() do
		hookPlayer(other)
	end
	Players.PlayerAdded:Connect(hookPlayer)
	Players.PlayerRemoving:Connect(function(other)
		local prefix = "pet_" .. other.UserId .. "_"
		for key in pets do
			if key:sub(1, #prefix) == prefix then
				destroyPet(key)
			end
		end
	end)

	local islands = Workspace:WaitForChild("Islands", 30)
	if islands then
		islands.DescendantAdded:Connect(hookDisplay)
		for _, d in islands:GetDescendants() do
			hookDisplay(d)
		end
	end

	State.Watch({ "Settings", "Abilities" }, function()
		for _, other in Players:GetPlayers() do
			refreshCompanions(other)
		end
		for _, anchor in CollectionService:GetTagged("WildCreature") do
			if anchor:IsA("BasePart") then
				refreshWild(anchor)
			end
		end
	end)

	RunService.RenderStepped:Connect(step)
	task.spawn(function()
		while true do
			task.wait(1)
			explorerScan()
		end
	end)
end

-- Re-applies Shadow Sight to hidden-path creatures (called when the ability is toggled)
function CreatureController.RefreshWild()
	for _, anchor in CollectionService:GetTagged("WildCreature") do
		if anchor:IsA("BasePart") then
			refreshWild(anchor)
		end
	end
end

return CreatureController
