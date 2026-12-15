--[[
	WorldController
	Everything the world does on your screen:

	* lighting, atmosphere and the shared day/night cycle per world
	* movement mechanics: bounce / jump pads, geysers, gusts, slippery ice,
	  low gravity, crumbling platforms, hidden paths (Shadow Sight reveals them)
	* your personal view of shared objects: opened chests, found artifacts,
	  open vaults, node regrow timers, prompts that only the owner can use
	* puzzle piece feedback and the Sky Trial timer
]]

local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Content = require(Shared:WaitForChild("Content"))
local Net = require(Shared:WaitForChild("Net"))
local Format = require(Shared:WaitForChild("Util"):WaitForChild("Format"))
local Formulas = require(Shared:WaitForChild("Logic"):WaitForChild("Formulas"))
local PuzzleLogic = require(Shared:WaitForChild("Logic"):WaitForChild("PuzzleLogic"))

local Client = script.Parent.Parent
local State = require(Client:WaitForChild("State"))
local UI = Client:WaitForChild("UI")
local Kit = require(UI:WaitForChild("Kit"))
local Router = require(UI:WaitForChild("Router"))
local Theme = Kit.Theme
local C = Theme.Colors

local WorldController = {}
local Feedback -- set in Init

local player = Players.LocalPlayer
local BASE_GRAVITY = 196.2
local LOW_GRAVITY = 0.55

local currentWorld: string? = nil
local atmosphere: Atmosphere
local flight: { Horizontal: Vector3, Until: number }? = nil
local bounceDebounce = 0
local darknessLight: PointLight? = nil
local sightEnabled = true -- Shadow Sight can be toggled off (F) once unlocked

local nodes: { [string]: BasePart } = {}
local cooling: { [string]: boolean } = {}
local prompts: { [ProximityPrompt]: boolean } = {}
local puzzlePieces: { [string]: { [number]: BasePart } } = {}
local lidOrigins: { [BasePart]: CFrame } = {}

local function root(): BasePart?
	local character = player.Character
	return character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
end

local function humanoid(): Humanoid?
	local character = player.Character
	return character and character:FindFirstChildOfClass("Humanoid")
end

local function worldMechanics(): { string }
	local world = currentWorld and Content.World[currentWorld]
	return if world then world.Mechanics else {}
end

local function hasMechanic(name: string): boolean
	return table.find(worldMechanics(), name) ~= nil
end

----------------------------------------------------------------------------------------------------
-- Lighting
----------------------------------------------------------------------------------------------------

local function applyLighting(instant: boolean?)
	local world = currentWorld and Content.World[currentWorld] or Content.World.green
	local theme = world.Theme
	local info = TweenInfo.new(if instant then 0 else 1.5)
	TweenService:Create(Lighting, info, {
		Ambient = theme.Ambient,
		OutdoorAmbient = theme.OutdoorAmbient,
		Brightness = theme.Brightness or 2,
	}):Play()
	TweenService:Create(atmosphere, info, {
		Color = theme.AtmosphereColor,
		Decay = theme.AtmosphereDecay or theme.AtmosphereColor,
		Density = theme.Density or 0.3,
		Haze = theme.Haze or 0.5,
	}):Play()
	local clouds = Workspace.Terrain:FindFirstChildOfClass("Clouds")
	if clouds then
		clouds.Color = theme.CloudColor or Color3.new(1, 1, 1)
	end
	Workspace.Gravity = if hasMechanic("LowGravity") then BASE_GRAVITY * LOW_GRAVITY else BASE_GRAVITY
	-- a soft personal light in dark worlds so exploring never feels unfair
	if darknessLight then
		darknessLight:Destroy()
		darknessLight = nil
	end
	local r = root()
	if hasMechanic("Darkness") and r then
		local light = Instance.new("PointLight")
		light.Name = "ExplorerLight"
		light.Range = 26
		light.Brightness = 1.4
		light.Color = Color3.fromRGB(200, 190, 255)
		light.Shadows = false
		light.Parent = r
		darknessLight = light
	end
end

local function updateClock()
	local world = currentWorld and Content.World[currentWorld]
	local fixed = world and world.Theme.ClockTime
	Lighting.ClockTime = fixed or Formulas.ClockTime(Workspace:GetServerTimeNow())
end

local function onLocationChanged()
	local attribute = player:GetAttribute("World")
	local worldId = if type(attribute) == "string" and Content.World[attribute] then attribute else nil
	if worldId == currentWorld then
		return
	end
	currentWorld = worldId
	applyLighting()
	WorldController.RefreshHidden()
end

----------------------------------------------------------------------------------------------------
-- Movement mechanics
----------------------------------------------------------------------------------------------------

function WorldController.Launch(velocity: Vector3)
	local r = root()
	local h = humanoid()
	if not r or not h then
		return
	end
	local v = velocity
	if Workspace.Gravity < BASE_GRAVITY - 1 then
		v *= math.sqrt(Workspace.Gravity / BASE_GRAVITY)
	end
	h:ChangeState(Enum.HumanoidStateType.Freefall)
	r.AssemblyLinearVelocity = v
	local horizontal = Vector3.new(v.X, 0, v.Z)
	if horizontal.Magnitude > 4 then
		local airtime = 2 * math.max(v.Y, 0) / Workspace.Gravity
		flight = { Horizontal = horizontal, Until = os.clock() + airtime + 0.6 }
	else
		flight = nil
	end
	Feedback.Play("Bounce")
end

local function hookBouncePad(part: BasePart)
	part.Touched:Connect(function(hit)
		local character = player.Character
		if not character or not hit:IsDescendantOf(character) then
			return
		end
		local now = os.clock()
		if now < bounceDebounce then
			return
		end
		bounceDebounce = now + 0.7
		local launch = part:GetAttribute("Launch")
		if typeof(launch) == "Vector3" then
			WorldController.Launch(launch)
		end
	end)
end

local function hookCrumble(part: BasePart)
	local busy = false
	part.Touched:Connect(function(hit)
		local character = player.Character
		if busy or not character or not hit:IsDescendantOf(character) then
			return
		end
		busy = true
		local original = part.Transparency
		local origin = part.CFrame
		for _ = 1, 6 do
			part.CFrame = origin * CFrame.new(math.random() * 0.3 - 0.15, 0, math.random() * 0.3 - 0.15)
			task.wait(0.1)
		end
		part.CFrame = origin
		part.Transparency = 0.85
		part.CanCollide = false
		task.wait(4)
		part.Transparency = original
		part.CanCollide = true
		busy = false
	end)
end

function WorldController.SetSight(enabled: boolean)
	sightEnabled = enabled
	WorldController.RefreshHidden()
end

function WorldController.SightEnabled(): boolean
	return sightEnabled
end

function WorldController.RefreshHidden()
	local data = State.Data
	local sight = sightEnabled and data ~= nil and data.Abilities.shadow_sight == true
	local r = root()
	for _, part in CollectionService:GetTagged("HiddenPlatform") do
		if part:IsA("BasePart") then
			local near = r ~= nil and (r.Position - part.Position).Magnitude < 16
			local reveal = part:GetAttribute("RevealTransparency") or 0.35
			part.Transparency = if sight then reveal elseif near then 0.8 else 1
		end
	end
end

local function physicsStep(dt: number)
	local r = root()
	local h = humanoid()
	if not r or not h then
		return
	end
	-- keep jump-pad trajectories on target while airborne
	if flight then
		local state = h:GetState()
		if os.clock() > flight.Until or state == Enum.HumanoidStateType.Landed or state == Enum.HumanoidStateType.Running then
			flight = nil
		else
			local v = r.AssemblyLinearVelocity
			r.AssemblyLinearVelocity = Vector3.new(flight.Horizontal.X, v.Y, flight.Horizontal.Z)
		end
	end
	-- slippery ice
	if h.FloorMaterial == Enum.Material.Ice or h.FloorMaterial == Enum.Material.Glacier then
		local v = r.AssemblyLinearVelocity
		local desired = h.MoveDirection * h.WalkSpeed
		local previous = r:GetAttribute("IceVelocity")
		local carried = if typeof(previous) == "Vector3" then previous else Vector3.new(v.X, 0, v.Z)
		local blended = carried:Lerp(desired, math.clamp(dt * 1.6, 0, 1))
		r.AssemblyLinearVelocity = Vector3.new(blended.X, v.Y, blended.Z)
		r:SetAttribute("IceVelocity", blended)
	elseif r:GetAttribute("IceVelocity") then
		r:SetAttribute("IceVelocity", nil)
	end
	-- gusts
	if currentWorld then
		local folder = Workspace:FindFirstChild("Worlds") and (Workspace :: any).Worlds:FindFirstChild("World_" .. currentWorld)
		local gustUntil = folder and folder:GetAttribute("GustUntil")
		local direction = folder and folder:GetAttribute("GustDirection")
		if type(gustUntil) == "number" and typeof(direction) == "Vector3" and Workspace:GetServerTimeNow() < gustUntil then
			local strength = if State.Data and State.Data.Abilities.wind_dash then 12 else 26
			r.AssemblyLinearVelocity += direction * strength * dt * 4
		end
	end
end

local function geyserCheck()
	local r = root()
	if not r then
		return
	end
	for _, vent in CollectionService:GetTagged("Geyser") do
		if vent:IsA("BasePart") and vent:GetAttribute("Active") then
			local delta = r.Position - vent.Position
			if Vector3.new(delta.X, 0, delta.Z).Magnitude < 5 and delta.Y > -2 and delta.Y < 10 and os.clock() > bounceDebounce then
				bounceDebounce = os.clock() + 1
				local launch = vent:GetAttribute("Launch")
				WorldController.Launch(if typeof(launch) == "Vector3" then launch else Vector3.new(0, 160, 0))
			end
		end
	end
end

----------------------------------------------------------------------------------------------------
-- Personal state of shared objects
----------------------------------------------------------------------------------------------------

local function refreshChest(base: BasePart)
	local data = State.Data
	local chestId = base:GetAttribute("ChestId")
	if not data or type(chestId) ~= "string" then
		return
	end
	local opened = data.Exploration.Chests[chestId] == true
	local model = base.Parent
	local lid = nil
	for _, child in (model and model:GetChildren() or {}) do
		if child:IsA("BasePart") and child:GetAttribute("ChestLid") then
			lid = child
		end
	end
	local prompt = base:FindFirstChild("ChestPrompt") :: ProximityPrompt?
	if prompt then
		prompt.Enabled = not opened
	end
	if lid then
		lidOrigins[lid] = lidOrigins[lid] or lid.CFrame
		local origin = lidOrigins[lid]
		lid.CFrame = if opened then origin * CFrame.new(0, -0.4, 1.15) * CFrame.Angles(math.rad(70), 0, 0) * CFrame.new(0, 0.4, -1.15) else origin
		for _, d in lid:GetDescendants() do
			if d:IsA("ParticleEmitter") then
				d.Enabled = not opened
			end
		end
	end
end

local function refreshArtifact(orb: BasePart)
	local data = State.Data
	local artifactId = orb:GetAttribute("ArtifactId")
	if not data or type(artifactId) ~= "string" then
		return
	end
	local found = data.Exploration.Artifacts[artifactId] == true
	orb.Transparency = if found then 0.9 else 0.25
	for _, d in orb:GetDescendants() do
		if d:IsA("ProximityPrompt") or d:IsA("ParticleEmitter") or d:IsA("PointLight") then
			d.Enabled = not found
		elseif d:IsA("TextLabel") then
			local artifact = Content.Artifact[artifactId]
			d.Text = if found then "✅" else (artifact and artifact.Icon or "?")
		end
	end
end

local function refreshDoor(door: BasePart)
	local data = State.Data
	local worldId = door:GetAttribute("PuzzleWorld")
	if not data or type(worldId) ~= "string" then
		return
	end
	local open = data.Exploration.Puzzles[worldId] == true
	door.Transparency = if open then 0.85 else 0
	door.CanCollide = not open
end

local function refreshPrompt(prompt: ProximityPrompt)
	local data = State.Data
	local owner = prompt:GetAttribute("OwnerOnly")
	if owner ~= nil then
		prompt.Enabled = owner == player.UserId
	end
	if not data then
		return
	end
	local tier = prompt:GetAttribute("Tier")
	if type(tier) == "number" then
		if data.ToolTier < tier then
			local tool = Content.Tool[tier]
			prompt.ActionText = "🔒 Needs " .. (tool and tool.Name or "a better gatherer")
		else
			prompt.ActionText = "Harvest"
		end
	end
	local creatureId = prompt:GetAttribute("CreatureId")
	if type(creatureId) == "string" and prompt.Name == "BefriendPrompt" then
		local creature = Content.Creature[creatureId]
		if creature then
			local resource = Content.Resource[creature.Offering.Resource]
			local icon = resource and resource.Icon or ""
			local entry = data.Creatures[creatureId]
			if not entry then
				prompt.ActionText = string.format("Befriend (%d %s)", creature.Offering.Amount, icon)
			elseif not entry.Starlit and data.Ascension.Rank >= 1 then
				prompt.ActionText = string.format("Awaken Starlit (%d %s)", creature.Offering.Amount * Content.AscensionConfig.StarlitOfferingMultiplier, icon)
			else
				prompt.ActionText = string.format("Offer gift (%d %s)", creature.Offering.Amount, icon)
			end
		end
	end
end

----------------------------------------------------------------------------------------------------
-- Portals: walk in to travel. The server decides; the client explains and bounces off locked ones.
----------------------------------------------------------------------------------------------------

local portalDebounce = 0

local function isLocked(destination: string, data): boolean
	local world = Content.World[destination]
	return world ~= nil and not world.Event and not data.Worlds[destination]
end

-- Same order of checks as WorldService:CanUnlock, so the sign never disagrees with the server
local function gateText(destination: string, data): string
	if destination == "home" then
		return "Walk in to fly home"
	end
	local world = Content.World[destination]
	if not world then
		return ""
	end
	if world.Event then
		return "🎉 Seasonal event · walk in"
	end
	if data.Worlds[destination] then
		return "Walk in to travel"
	end
	local unlock = world.Unlock or {}
	if unlock.Level and data.Level < unlock.Level then
		return "🔒 Requires level " .. unlock.Level
	end
	if unlock.Quest and not data.Quests.Done[unlock.Quest] then
		local quest = Content.Quest[unlock.Quest]
		return "🔒 Finish \"" .. (quest and quest.Title or unlock.Quest) .. "\""
	end
	if (unlock.Coins or 0) > data.Coins then
		return "🔒 Requires " .. Format.Abbreviate(unlock.Coins) .. " coins"
	end
	return "✨ Ready to unlock · Worlds menu (M)"
end

local function refreshGate(portal: Instance)
	local data = State.Data
	local destination = portal:GetAttribute("Destination")
	if not data or type(destination) ~= "string" then
		return
	end
	local label = portal:FindFirstChild("Label")
	local sub = label and label:FindFirstChild("Sub")
	if sub and sub:IsA("TextLabel") then
		sub.Text = gateText(destination, data)
		sub.TextColor3 = if isLocked(destination, data) then Color3.fromRGB(255, 190, 170) else Color3.fromRGB(255, 240, 200)
	end
end

local function refreshGates()
	for _, portal in CollectionService:GetTagged("WorldGate") do
		refreshGate(portal)
	end
end

-- Locked portals push you gently back out the way you came (the server says why)
local function hookPortal(trigger: BasePart)
	trigger.Touched:Connect(function(hit)
		local character = player.Character
		local data = State.Data
		local destination = trigger:GetAttribute("Destination")
		if not character or not data or not hit:IsDescendantOf(character) or type(destination) ~= "string" then
			return
		end
		if not isLocked(destination, data) then
			return
		end
		local now = os.clock()
		if now < portalDebounce then
			return
		end
		portalDebounce = now + 1
		local r = root()
		if not r then
			return
		end
		local look = trigger.CFrame.LookVector
		local side = if (r.Position - trigger.Position):Dot(look) >= 0 then 1 else -1
		WorldController.Launch(look * side * 34 + Vector3.new(0, 22, 0))
	end)
end

local function refreshAll()
	for _, base in CollectionService:GetTagged("Chest") do
		refreshChest(base)
	end
	for _, orb in CollectionService:GetTagged("Artifact") do
		refreshArtifact(orb)
	end
	for _, door in CollectionService:GetTagged("VaultDoor") do
		refreshDoor(door)
	end
	for prompt in prompts do
		if prompt.Parent then
			refreshPrompt(prompt)
		else
			prompts[prompt] = nil
		end
	end
end

local function onDescendant(instance: Instance)
	if instance:IsA("ProximityPrompt") then
		prompts[instance] = true
		task.defer(refreshPrompt, instance)
		instance.AncestryChanged:Connect(function()
			if not instance.Parent then
				prompts[instance] = nil
			end
		end)
	elseif instance:IsA("BasePart") then
		local nodeId = instance:GetAttribute("NodeId")
		if type(nodeId) == "string" then
			nodes[nodeId] = instance
		end
		local puzzleWorld = instance:GetAttribute("PuzzleWorld")
		local index = instance:GetAttribute("PieceIndex")
		if type(puzzleWorld) == "string" and type(index) == "number" then
			puzzlePieces[puzzleWorld] = puzzlePieces[puzzleWorld] or {}
			puzzlePieces[puzzleWorld][index] = instance
		end
	end
end

local function onNodeCooldown(nodeId: string, duration: number)
	local hitbox = nodes[nodeId]
	if not hitbox or not hitbox.Parent or cooling[nodeId] then
		return
	end
	cooling[nodeId] = true
	local model = hitbox.Parent
	local saved = {}
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") and d ~= hitbox then
			saved[d] = d.Transparency
			d.Transparency = 0.55 + d.Transparency * 0.45
		end
	end
	local prompt = hitbox:FindFirstChildOfClass("ProximityPrompt")
	if prompt then
		prompt.Enabled = false
	end
	task.delay(duration, function()
		cooling[nodeId] = nil
		for part, transparency in saved do
			if part.Parent then
				part.Transparency = transparency
			end
		end
		if prompt and prompt.Parent then
			prompt.Enabled = true
		end
	end)
end

local highlights: { Instance } = {}
local function onPuzzleState(worldId: string, state)
	for _, h in highlights do
		h:Destroy()
	end
	table.clear(highlights)
	local pieces = puzzlePieces[worldId]
	if not pieces then
		return
	end
	if state.Kind == "Sequence" then
		for _, index in state.Pressed or {} do
			local piece = pieces[index]
			if piece and piece.Parent then
				local highlight = Instance.new("Highlight")
				highlight.FillColor = PuzzleLogic.Palette[index] or Color3.new(1, 1, 1)
				highlight.FillTransparency = 0.4
				highlight.OutlineColor = Color3.new(1, 1, 1)
				highlight.Adornee = piece
				highlight.Parent = piece
				table.insert(highlights, highlight)
			end
		end
	elseif state.Kind == "Colors" and state.Colors then
		for index, colorIndex in state.Colors do
			local piece = pieces[index]
			if piece then
				piece.Color = PuzzleLogic.Palette[colorIndex] or piece.Color
			end
		end
	end
end

----------------------------------------------------------------------------------------------------
-- Sky Trial HUD
----------------------------------------------------------------------------------------------------

local trialFrame: Frame? = nil
local trialEnds = 0

local function onTrialState(state)
	if not state.Active then
		if trialFrame then
			trialFrame:Destroy()
			trialFrame = nil
		end
		if state.Medal then
			Feedback.Banner("🏅 " .. state.Medal .. " medal!", tostring(state.Count) .. " harvests", C.Gold, "LevelUp")
		end
		return
	end
	trialEnds = state.Ends or trialEnds
	if not trialFrame then
		local frame = Kit.card(Router.Layers.Hud, { Size = UDim2.fromOffset(340, 74), Color = C.PanelDark, Transparency = 0.1 })
		frame.AnchorPoint = Vector2.new(0.5, 1)
		frame.Position = UDim2.new(0.5, 0, 1, -110)
		Kit.stroke(frame, C.Gold, 2, 0.2)
		Kit.label(frame, "", { Name = "Count", Size = UDim2.new(1, -20, 0, 30), Position = UDim2.fromOffset(10, 6), TextSize = 24, XAlign = Enum.TextXAlignment.Center })
		Kit.label(frame, "", { Name = "Targets", Size = UDim2.new(1, -20, 0, 26), Position = UDim2.fromOffset(10, 40), TextSize = 15, XAlign = Enum.TextXAlignment.Center, Color = C.SubText })
		trialFrame = frame
	end
	local frame = trialFrame :: Frame
	local targets = state.Targets or {}
	(frame:FindFirstChild("Targets") :: TextLabel).Text = string.format("🥉 %d   🥈 %d   🥇 %d", targets.Bronze or 0, targets.Silver or 0, targets.Gold or 0)
	frame:SetAttribute("Count", state.Count)
end

----------------------------------------------------------------------------------------------------

function WorldController.Init(feedback)
	Feedback = feedback
	atmosphere = Lighting:FindFirstChildOfClass("Atmosphere") or Instance.new("Atmosphere")
	atmosphere.Parent = Lighting
	if not Lighting:FindFirstChildOfClass("BloomEffect") then
		local bloom = Instance.new("BloomEffect")
		bloom.Intensity = 0.4
		bloom.Size = 24
		bloom.Threshold = 1.6
		bloom.Parent = Lighting
	end
	if not Lighting:FindFirstChildOfClass("ColorCorrectionEffect") then
		local cc = Instance.new("ColorCorrectionEffect")
		cc.Saturation = 0.12
		cc.Contrast = 0.04
		cc.Parent = Lighting
	end
end

function WorldController.Start()
	applyLighting(true)
	player:GetAttributeChangedSignal("World"):Connect(onLocationChanged)
	onLocationChanged()
	player.CharacterAdded:Connect(function()
		task.wait(0.5)
		applyLighting(true)
	end)

	for _, part in CollectionService:GetTagged("BouncePad") do
		hookBouncePad(part)
	end
	CollectionService:GetInstanceAddedSignal("BouncePad"):Connect(hookBouncePad)
	for _, part in CollectionService:GetTagged("Crumble") do
		hookCrumble(part)
	end
	CollectionService:GetInstanceAddedSignal("Crumble"):Connect(hookCrumble)
	for _, part in CollectionService:GetTagged("PortalTrigger") do
		hookPortal(part)
	end
	CollectionService:GetInstanceAddedSignal("PortalTrigger"):Connect(hookPortal)
	CollectionService:GetInstanceAddedSignal("WorldGate"):Connect(function(portal)
		task.defer(refreshGate, portal)
	end)
	CollectionService:GetInstanceAddedSignal("Chest"):Connect(function(base)
		task.defer(refreshChest, base)
	end)
	CollectionService:GetInstanceAddedSignal("Artifact"):Connect(function(orb)
		task.defer(refreshArtifact, orb)
	end)
	CollectionService:GetInstanceAddedSignal("VaultDoor"):Connect(function(door)
		task.defer(refreshDoor, door)
		door:GetAttributeChangedSignal("PuzzleWorld"):Connect(function()
			refreshDoor(door)
		end)
	end)
	for _, door in CollectionService:GetTagged("VaultDoor") do
		door:GetAttributeChangedSignal("PuzzleWorld"):Connect(function()
			refreshDoor(door)
		end)
	end

	Workspace.DescendantAdded:Connect(onDescendant)
	for _, d in Workspace:GetDescendants() do
		onDescendant(d)
	end

	State.Watch({ "Worlds", "Level", "Coins", "Quests" }, refreshGates)
	State.Watch({ "Exploration", "ToolTier", "Creatures", "Worlds", "Ascension", "Abilities" }, function()
		refreshAll()
		WorldController.RefreshHidden()
	end)

	Net.On("NodeCooldown", onNodeCooldown)
	Net.On("PuzzleState", onPuzzleState)
	Net.On("TrialState", onTrialState)

	RunService.Heartbeat:Connect(physicsStep)
	task.spawn(function()
		while true do
			task.wait(0.1)
			geyserCheck()
		end
	end)
	task.spawn(function()
		while true do
			task.wait(0.5)
			updateClock()
			if hasMechanic("HiddenPlatforms") then
				WorldController.RefreshHidden()
			end
			if trialFrame then
				local left = math.max(0, trialEnds - Workspace:GetServerTimeNow())
				local countLabel = trialFrame:FindFirstChild("Count") :: TextLabel
				countLabel.Text = string.format("⏱️ %s   •   %d harvests", Format.Duration(left), trialFrame:GetAttribute("Count") or 0)
			end
		end
	end)
end

return WorldController
