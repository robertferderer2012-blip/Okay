--[[
	IslandService
	Every player owns a personal floating island that is rebuilt from their
	save whenever they join. Islands live on plots arranged in a ring around
	Green Cloud Island.

	* building placement / moving / rotating / removing (75% refund) on a grid
	* generators produce while you are away (capped, honest timers, no paywalls)
	* expansion levels grow the island and add visible landmarks
	  (waterfalls, floating islets, spires, a crown halo) - tiny islet -> floating kingdom
	* cosmetic themes, creature habitats and artifact pedestals
	* visiting other islands

	Everything is validated on the server; the client only sends intents.
]]

local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Content = require(Shared:WaitForChild("Content"))
local Net = require(Shared:WaitForChild("Net"))
local Format = require(Shared:WaitForChild("Util"):WaitForChild("Format"))
local Formulas = require(Shared:WaitForChild("Logic"):WaitForChild("Formulas"))
local IslandGrid = require(Shared:WaitForChild("Logic"):WaitForChild("IslandGrid"))
local Bonuses = require(Shared:WaitForChild("Logic"):WaitForChild("Bonuses"))
local Models = Shared:WaitForChild("Models")
local BuildingModels = require(Models:WaitForChild("BuildingModels"))
local Build = require(Models:WaitForChild("Build"))

local Server = script.Parent.Parent
local GameEvents = require(Server:WaitForChild("GameEvents"))
local Notify = require(Server:WaitForChild("Notify"))
local WorldFolder = Server:WaitForChild("World")
local IslandTerrain = require(WorldFolder:WaitForChild("IslandTerrain"))
local Structures = require(WorldFolder:WaitForChild("Structures"))

local IslandService = {}
local Services

local Island = Content.IslandConfig
local BuildingConfig = Content.BuildingConfig
local CELL = Island.CellSize

type Plot = {
	Index: number,
	Center: Vector3,
	Owner: Player?,
	Folder: Folder?,
	Models: { [number]: Model },
	Labels: { [number]: TextLabel },
	ClearRadius: number,
}

local plots: { Plot } = {}
local playerPlot: { [Player]: Plot } = {}
local islandsFolder: Folder

function IslandService:Init(services)
	Services = services
end

----------------------------------------------------------------------------------------------------
-- Helpers
----------------------------------------------------------------------------------------------------

local function getData(player: Player)
	return Services.DataService:Get(player)
end

local function changed(player: Player)
	Services.DataService:Changed(player, "Island")
end

local function findPlaced(data, uid: number)
	for index, placed in data.Island.Buildings do
		if placed.Uid == uid then
			return placed, index
		end
	end
	return nil, nil
end

local function requirementsMet(data, requires): (boolean, string?)
	if not requires then
		return true
	end
	if requires.World and not data.Worlds[requires.World] then
		local world = Content.World[requires.World]
		return false, "Unlock " .. (world and world.Name or requires.World) .. " first"
	end
	if requires.IslandLevel and data.Island.Level < requires.IslandLevel then
		return false, "Requires island level " .. requires.IslandLevel
	end
	if requires.Ascension and data.Ascension.Rank < requires.Ascension then
		return false, "Requires Sky Ascension " .. requires.Ascension
	end
	if requires.Level and data.Level < requires.Level then
		return false, "Requires level " .. requires.Level
	end
	if requires.Event and not Content.IsEventActive(requires.Event) then
		return false, "Only available during its seasonal event"
	end
	return true
end
IslandService.RequirementsMet = requirementsMet

local function themeAvailable(data, theme): boolean
	if data.Cosmetics.Themes[theme.Id] then
		return true
	end
	return (requirementsMet(data, theme.Requires))
end

local function terrainRadius(level: number): number
	return (IslandGrid.Radius(level) + 1.5) * CELL
end

local function rotationCFrame(r: number): CFrame
	return CFrame.Angles(0, (r % 4) * math.pi / 2, 0)
end

-- Production currently stored in a generator: amount, ratePerMinute, cap
function IslandService:Stored(player: Player, placed, data): (number, number, number)
	local building = Content.Building[placed.Id]
	if not building or not building.Produces then
		return 0, 0, 0
	end
	local bonus = Services.BonusService:Get(player)
	local rate = Formulas.ProductionPerMinute(building, placed.Lv or 1, data) * (1 + (bonus and bonus.Production or 0))
	local cap = rate * (building.CapMinutes or 120)
	local elapsed = math.max(0, os.time() - (placed.T or os.time()))
	return math.min(cap, elapsed / 60 * rate), rate, cap
end

----------------------------------------------------------------------------------------------------
-- Building models
----------------------------------------------------------------------------------------------------

local function creatureDisplayString(data, list): string
	local parts = {}
	for _, creatureId in list do
		if creatureId ~= "" and data.Creatures[creatureId] then
			table.insert(parts, creatureId .. (if data.Creatures[creatureId].Starlit then "*" else ""))
		end
	end
	return table.concat(parts, ",")
end

local function addBillboard(model: Model, text: string, offsetY: number, color: Color3?): TextLabel
	local gui = Instance.new("BillboardGui")
	gui.Name = "Info"
	gui.Size = UDim2.fromOffset(150, 34)
	gui.StudsOffsetWorldSpace = Vector3.new(0, offsetY, 0)
	gui.MaxDistance = 70
	gui.AlwaysOnTop = false
	gui.LightInfluence = 0
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundColor3 = Color3.fromRGB(30, 40, 70)
	label.BackgroundTransparency = 0.25
	label.TextColor3 = color or Color3.new(1, 1, 1)
	label.Font = Enum.Font.FredokaOne
	label.TextScaled = true
	label.Text = text
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.4, 0)
	corner.Parent = label
	local padding = Instance.new("UIPadding")
	padding.PaddingLeft = UDim.new(0, 8)
	padding.PaddingRight = UDim.new(0, 8)
	padding.PaddingTop = UDim.new(0, 3)
	padding.PaddingBottom = UDim.new(0, 3)
	padding.Parent = label
	label.Parent = gui
	gui.Adornee = model.PrimaryPart
	gui.Parent = model
	return label
end

local function productionText(player: Player, placed, data): string
	local building = Content.Building[placed.Id]
	local stored, _, cap = IslandService:Stored(player, placed, data)
	local icon = "💰"
	if building.Produces.Resource then
		local resource = Content.Resource[building.Produces.Resource]
		icon = resource and resource.Icon or "📦"
	end
	local full = stored >= cap - 0.001
	return string.format("%s %s / %s%s", icon, Format.Abbreviate(math.floor(stored)), Format.Abbreviate(math.floor(cap)), if full then " FULL" else "")
end

function IslandService:BuildModel(player: Player, plot: Plot, placed)
	local old = plot.Models[placed.Uid]
	if old then
		old:Destroy()
	end
	plot.Labels[placed.Uid] = nil
	local building = Content.Building[placed.Id]
	if not building or not plot.Folder then
		return
	end
	local model = BuildingModels.Build(placed.Id, placed.Lv)
	if not model then
		return
	end
	local data = getData(player)
	local offset = IslandGrid.CellOffset(placed.X, placed.Z, building.Size)
	local position = plot.Center + offset + Vector3.new(0, 0.2, 0)
	model:PivotTo(CFrame.new(position) * rotationCFrame(placed.R or 0))
	model.Name = building.Id .. "_" .. placed.Uid
	model:SetAttribute("Uid", placed.Uid)
	model:SetAttribute("OwnerId", player.UserId)
	model:SetAttribute("Level", placed.Lv or 1)
	model:SetAttribute("Size", building.Size)
	local base = model.PrimaryPart :: BasePart

	if building.Produces then
		local prompt = Services.WorldService.AddPrompt(base, "Collect", building.Name, 0)
		prompt:SetAttribute("OwnerOnly", player.UserId)
		prompt.Triggered:Connect(function(who)
			if who ~= player then
				Notify.Send(who, "This generator belongs to " .. player.DisplayName, "Info", { Throttle = "notyours" })
				return
			end
			local ok, message = IslandService:Collect(player, placed.Uid, true)
			if not ok and message then
				Notify.Send(player, message, "Info", { Throttle = "collect" })
			end
		end)
		plot.Labels[placed.Uid] = addBillboard(model, productionText(player, placed, data), building.Size * CELL * 0.75 + 3)
	elseif building.Display == "Creatures" then
		model:SetAttribute("Display", creatureDisplayString(data, placed.Disp or {}))
		model:SetAttribute("DisplaySlots", building.DisplaySlots or 3)
		local prompt = Services.WorldService.AddPrompt(base, "Arrange", building.Name, 0)
		prompt:SetAttribute("OwnerOnly", player.UserId)
		prompt.Triggered:Connect(function(who)
			if who == player then
				Notify.Effect(player, "OpenPanel", { Panel = "Display", Uid = placed.Uid })
			end
		end)
	elseif building.Display == "Artifact" then
		local artifactId = if type(placed.Disp) == "string" then placed.Disp else ""
		local artifact = Content.Artifact[artifactId]
		model:SetAttribute("Artifact", artifactId)
		if artifact and data.Exploration.Artifacts[artifactId] then
			addBillboard(model, artifact.Icon .. " " .. artifact.Name, 8, Color3.fromRGB(255, 230, 160))
			local case = model:FindFirstChild("Case")
			if case then
				Build.Light(case, Color3.fromRGB(255, 230, 160), 8, 1.2)
			end
		end
		local prompt = Services.WorldService.AddPrompt(base, "Display", building.Name, 0)
		prompt:SetAttribute("OwnerOnly", player.UserId)
		prompt.Triggered:Connect(function(who)
			if who == player then
				Notify.Effect(player, "OpenPanel", { Panel = "Display", Uid = placed.Uid })
			end
		end)
	end
	model.Parent = plot.Folder:FindFirstChild("Buildings")
	plot.Models[placed.Uid] = model
end

local function removeModel(plot: Plot, uid: number)
	local model = plot.Models[uid]
	if model then
		model:Destroy()
	end
	plot.Models[uid] = nil
	plot.Labels[uid] = nil
end

----------------------------------------------------------------------------------------------------
-- Island terrain + landmarks
----------------------------------------------------------------------------------------------------

local function clearTerrain(plot: Plot)
	IslandTerrain.ClearCylinder(plot.Center - Vector3.new(0, 60, 0), plot.ClearRadius, 150)
end

local function buildTerrain(player: Player, plot: Plot)
	local data = getData(player)
	local theme = Content.IslandTheme[data.Island.Theme] or Content.IslandTheme.meadow
	local level = data.Island.Level
	local radius = terrainRadius(level)
	clearTerrain(plot)
	IslandTerrain.Fill(plot.Center, radius, {
		Top = theme.Top,
		Under = theme.Under,
		Accent = theme.Under,
		Depth = 0.9,
		Hills = 0,
		Rng = Random.new(plot.Index * 7919),
	})
	-- floating islets from level 6
	if level >= 6 then
		local rng = Random.new(plot.Index)
		for i = 1, 3 + (level - 6) do
			local angle = (i / (3 + (level - 6))) * math.pi * 2 + rng:NextNumber()
			local dist = radius + 22 + rng:NextNumber() * 14
			local pos = plot.Center + Vector3.new(math.cos(angle) * dist, -6 + rng:NextNumber() * 14, math.sin(angle) * dist)
			IslandTerrain.Ball(pos, 5 + rng:NextNumber() * 3, theme.Under)
			IslandTerrain.Ball(pos + Vector3.new(0, 3, 0), 4, theme.Top)
		end
	end
	plot.ClearRadius = math.max(plot.ClearRadius, radius + 60)
end

local function buildLandmarks(player: Player, plot: Plot)
	local data = getData(player)
	local folder = plot.Folder :: Folder
	local old = folder:FindFirstChild("Landmarks")
	if old then
		old:Destroy()
	end
	local landmarks = Instance.new("Folder")
	landmarks.Name = "Landmarks"
	landmarks.Parent = folder

	local level = data.Island.Level
	local levelInfo = Content.IslandLevel[level]
	local radius = terrainRadius(level)
	local center = plot.Center
	local theme = Content.IslandTheme[data.Island.Theme] or Content.IslandTheme.meadow
	local accent = theme.Aura or Color3.fromRGB(140, 220, 255)

	-- spawn plaza + nameplate
	-- (sized to the reserved plaza cells so it never overlaps buildings)
	local pad = Build.Model("SpawnPlaza", landmarks)
	local plaza = Build.Cylinder(pad, "Plaza", 0.6, 15, CFrame.new(center + Vector3.new(0, 0.3, 0)), Color3.fromRGB(235, 235, 240), Enum.Material.Marble, true)
	Build.Cylinder(pad, "Inlay", 0.62, 9, CFrame.new(center + Vector3.new(0, 0.32, 0)), accent, Enum.Material.Neon)
	pad.PrimaryPart = plaza
	local sign = Instance.new("BillboardGui")
	sign.Name = "IslandName"
	sign.Size = UDim2.fromOffset(260, 60)
	sign.StudsOffsetWorldSpace = Vector3.new(0, 14, 0)
	sign.MaxDistance = 260
	sign.LightInfluence = 0
	local title = Instance.new("TextLabel")
	title.Size = UDim2.fromScale(1, 0.6)
	title.BackgroundTransparency = 1
	title.Font = Enum.Font.FredokaOne
	title.TextScaled = true
	title.TextColor3 = Color3.new(1, 1, 1)
	title.TextStrokeTransparency = 0.4
	title.Text = player.DisplayName .. "'s Island"
	title.Parent = sign
	local subtitle = title:Clone()
	subtitle.Position = UDim2.fromScale(0, 0.6)
	subtitle.Size = UDim2.fromScale(1, 0.4)
	subtitle.TextColor3 = Color3.fromRGB(255, 230, 150)
	subtitle.Text = string.format("%s · ❤️ %d", levelInfo.Title, data.Island.Likes)
	subtitle.Parent = sign
	sign.Adornee = pad.PrimaryPart
	sign.Parent = pad

	-- Sky Gate back to Green Cloud Island, on a ledge just outside the build area
	local ledgeCenter = center + Vector3.new(0, -0.5, -(radius + 9))
	local ledge = Build.Part({
		Parent = landmarks,
		Name = "GateLedge",
		Size = Vector3.new(18, 3, 14),
		CFrame = CFrame.new(ledgeCenter - Vector3.new(0, 1, 0)),
		Color = Color3.fromRGB(150, 140, 130),
		Material = Enum.Material.Cobblestone,
		CanCollide = true,
	})
	ledge.Anchored = true
	local green = Content.World.green
	local gate, portal = Structures.Gate(landmarks, CFrame.lookAt(ledgeCenter + Vector3.new(0, 0.5, -3), center), green.Theme.AtmosphereColor, green.Icon .. " " .. green.Name, "Explore the skies")
	gate.Name = "HubGate"
	portal:SetAttribute("Destination", "green")
	local prompt = Services.WorldService.AddPrompt(portal, "Travel", green.Name, 0)
	prompt.Triggered:Connect(function(who)
		Services.WorldService:TravelToWorld(who, "green")
	end)

	-- waterfalls from level 4
	if level >= 4 then
		for i = 1, 3 do
			local angle = (i / 3) * math.pi * 2 + 0.6
			local edge = center + Vector3.new(math.cos(angle) * (radius - 2), -2, math.sin(angle) * (radius - 2))
			local fall = Build.Part({
				Parent = landmarks,
				Name = "Waterfall",
				Size = Vector3.new(6, 46, 1),
				CFrame = CFrame.lookAt(edge - Vector3.new(0, 23, 0), edge - Vector3.new(0, 23, 0) + Vector3.new(math.cos(angle), 0, math.sin(angle))) * CFrame.new(0, 0, -2),
				Color = Color3.fromRGB(150, 210, 255),
				Material = Enum.Material.Glass,
				Transparency = 0.35,
				CanCollide = false,
			})
			fall.CanQuery = false
			Build.Particles(fall, "Clouds", Color3.fromRGB(220, 240, 255), 0.6)
		end
	end
	-- spires from level 8
	if level >= 8 then
		for i = 1, 2 do
			local angle = i * math.pi + math.pi / 2
			local base = center + Vector3.new(math.cos(angle) * (radius + 6), -4, math.sin(angle) * (radius + 6))
			Structures.Spire(landmarks, CFrame.new(base), 28, accent)
		end
	end
	-- crown halo at level 10: the island has become a floating kingdom
	if level >= 10 then
		local halo = Instance.new("Model")
		halo.Name = "KingdomHalo"
		for i = 0, 23 do
			local a = i / 24 * math.pi * 2
			local seg = Build.Block(halo, "Halo", Vector3.new(6, 1, 1.4), CFrame.new(center + Vector3.new(math.cos(a) * (radius + 2), 46, math.sin(a) * (radius + 2))) * CFrame.Angles(0, -a, 0), Color3.fromRGB(255, 220, 120), Enum.Material.Neon)
			seg.CanCollide = false
			seg.CanQuery = false
			seg.CastShadow = false
		end
		halo:SetAttribute("Spin", 6)
		halo.Parent = landmarks
	end
	-- ascension theme aura
	if theme.Aura then
		local glow = Build.Part({
			Parent = landmarks,
			Name = "ThemeAura",
			Size = Vector3.new(1, 1, 1),
			CFrame = CFrame.new(center + Vector3.new(0, 10, 0)),
			Transparency = 1,
			CanCollide = false,
		})
		glow.CanQuery = false
		Build.Light(glow, theme.Aura, radius, 1.5)
		Build.Particles(glow, "Sparkle", theme.Aura, 1)
	end

	folder:SetAttribute("Level", level)
	folder:SetAttribute("Radius", radius)
	folder:SetAttribute("GridRadius", IslandGrid.Radius(level))
end

function IslandService:Rebuild(player: Player, terrainToo: boolean?)
	local plot = playerPlot[player]
	if not plot or not plot.Folder then
		return
	end
	if terrainToo then
		buildTerrain(player, plot)
	end
	buildLandmarks(player, plot)
end

----------------------------------------------------------------------------------------------------
-- Plots
----------------------------------------------------------------------------------------------------

local function claimPlot(player: Player): Plot?
	for _, plot in plots do
		if not plot.Owner then
			plot.Owner = player
			return plot
		end
	end
	return nil
end

local function setupIsland(player: Player)
	local plot = claimPlot(player)
	if not plot then
		warn("[IslandService] no free plot for " .. player.Name)
		return
	end
	playerPlot[player] = plot
	local data = getData(player)
	local folder = Instance.new("Folder")
	folder.Name = "Island_" .. player.UserId
	folder:SetAttribute("OwnerId", player.UserId)
	folder:SetAttribute("OwnerName", player.DisplayName)
	folder:SetAttribute("Center", plot.Center)
	folder:SetAttribute("Plot", plot.Index)
	local buildings = Instance.new("Folder")
	buildings.Name = "Buildings"
	buildings.Parent = folder
	folder.Parent = islandsFolder
	plot.Folder = folder
	player:SetAttribute("Plot", plot.Index)

	-- default theme fallback (e.g. a removed theme id)
	if not Content.IslandTheme[data.Island.Theme] then
		data.Island.Theme = "meadow"
	end

	buildTerrain(player, plot)
	buildLandmarks(player, plot)
	for _, placed in data.Island.Buildings do
		if Content.Building[placed.Id] then
			local ok, err = pcall(IslandService.BuildModel, IslandService, player, plot, placed)
			if not ok then
				warn("[IslandService] failed to build " .. tostring(placed.Id) .. ": " .. tostring(err))
			end
		end
	end
end

local function releaseIsland(player: Player)
	local plot = playerPlot[player]
	playerPlot[player] = nil
	if not plot then
		return
	end
	-- anyone standing on the island is moved back to their own home
	for _, other in Players:GetPlayers() do
		if other ~= player and other:GetAttribute("IslandOwner") == player.UserId then
			task.spawn(IslandService.SendHome, IslandService, other)
		end
	end
	if plot.Folder then
		plot.Folder:Destroy()
	end
	plot.Folder = nil
	plot.Models = {}
	plot.Labels = {}
	clearTerrain(plot)
	plot.Owner = nil
end

function IslandService:GetPlot(player: Player): Plot?
	return playerPlot[player]
end

function IslandService:GetSpawn(player: Player): CFrame?
	local plot = playerPlot[player]
	if not plot then
		local green = Services.WorldService:GetInfo("green")
		return green and green.Spawn or nil
	end
	return CFrame.lookAt(plot.Center + Vector3.new(0, 4, 4), plot.Center + Vector3.new(0, 4, 20))
end

-- Returns the UserId of the island owner at a position, or nil
function IslandService:LocatePlot(position: Vector3): number?
	for _, plot in plots do
		if plot.Owner and plot.Folder then
			local delta = Vector3.new(position.X - plot.Center.X, 0, position.Z - plot.Center.Z)
			if delta.Magnitude < terrainRadius(Content.MaxIslandLevel) + 40 and math.abs(position.Y - plot.Center.Y) < 150 then
				return plot.Owner.UserId
			end
		end
	end
	return nil
end

function IslandService:SendHome(player: Player): (boolean, string?)
	local spawnCf = self:GetSpawn(player)
	if not spawnCf then
		return false, "Your island is still being built"
	end
	Services.WorldService:Teleport(player, spawnCf, "My Island")
	return true
end

function IslandService:Visit(player: Player, userId: number): (boolean, string?)
	local owner = Players:GetPlayerByUserId(userId)
	local plot = owner and playerPlot[owner]
	if not owner or not plot then
		return false, "That island is not in this server"
	end
	if owner == player then
		return self:SendHome(player)
	end
	local cf = CFrame.lookAt(plot.Center + Vector3.new(0, 4, 4), plot.Center + Vector3.new(0, 4, 20))
	Services.WorldService:Teleport(player, cf, owner.DisplayName .. "'s Island")
	local data = getData(player)
	data.Stats.IslandsVisited += 1
	Services.DataService:Changed(player, "Stats")
	GameEvents.Fire(player, "VisitIsland", { Target = tostring(userId) })
	Notify.Send(owner, "👋 " .. player.DisplayName .. " is visiting your island!", "Social", { Throttle = "visit" .. player.UserId, ThrottleTime = 60 })
	return true
end

function IslandService:Summary(player: Player)
	local data = getData(player)
	if not data then
		return nil
	end
	local creatures = 0
	for _ in data.Discovered do
		creatures += 1
	end
	return {
		UserId = player.UserId,
		Name = player.DisplayName,
		Level = data.Level,
		IslandLevel = data.Island.Level,
		IslandTitle = Content.IslandLevel[data.Island.Level].Title,
		Buildings = #data.Island.Buildings,
		Charm = Bonuses.IslandCharm(data),
		Likes = data.Island.Likes,
		Creatures = creatures,
		Ascension = data.Ascension.Rank,
		Title = data.Cosmetics.Title,
	}
end

-- Called when likes change so the nameplate shows the new count
function IslandService:RefreshNameplate(player: Player)
	local plot = playerPlot[player]
	if plot then
		buildLandmarks(player, plot)
	end
end

-- Called when a creature leaves the player (trade) so habitats stay valid
function IslandService:RefreshDisplays(player: Player)
	local plot = playerPlot[player]
	local data = getData(player)
	if not plot or not data then
		return
	end
	for _, placed in data.Island.Buildings do
		local building = Content.Building[placed.Id]
		if building and building.Display == "Creatures" and type(placed.Disp) == "table" then
			local dirty = false
			for i, creatureId in placed.Disp do
				if creatureId ~= "" and not data.Creatures[creatureId] then
					placed.Disp[i] = ""
					dirty = true
				end
			end
			local model = plot.Models[placed.Uid]
			if model then
				model:SetAttribute("Display", creatureDisplayString(data, placed.Disp))
			end
			if dirty then
				changed(player)
			end
		end
	end
end

----------------------------------------------------------------------------------------------------
-- Actions
----------------------------------------------------------------------------------------------------

function IslandService:Collect(player: Player, uid: number, single: boolean?): (boolean, string?, number?)
	local data = getData(player)
	local placed = findPlaced(data, uid)
	if not placed then
		return false, "Building not found"
	end
	local building = Content.Building[placed.Id]
	if not building or not building.Produces then
		return false, "That building does not produce anything"
	end
	local stored, rate, cap = self:Stored(player, placed, data)
	local amount = math.floor(stored)
	if amount < 1 then
		return false, "Nothing to collect yet"
	end
	local now = os.time()
	if stored >= cap - 0.001 or rate <= 0 then
		placed.T = now
	else
		placed.T = math.min(now, (placed.T or now) + math.ceil(amount / rate * 60))
	end
	changed(player)
	if building.Produces.Resource then
		Services.EconomyService:AddResource(player, building.Produces.Resource, amount, "Production")
	else
		Services.EconomyService:AddCoins(player, amount, "Production")
	end
	GameEvents.Fire(player, "CollectProduction", { Target = building.Id, Amount = 1 })
	if single then
		local icon = "💰"
		if building.Produces.Resource then
			local resource = Content.Resource[building.Produces.Resource]
			icon = resource and resource.Icon or icon
		end
		Notify.Effect(player, "Collect", { Text = "+" .. Format.Abbreviate(amount) .. " " .. icon, Uid = uid })
	end
	local plot = playerPlot[player]
	local label = plot and plot.Labels[uid]
	if label then
		label.Text = productionText(player, placed, data)
	end
	return true, nil, amount
end

local function placementCheck(data, buildingId: string, x: number, z: number, r: number, ignoreUid: number?): (boolean, string?)
	local building = Content.Building[buildingId]
	if not building then
		return false, "Unknown building"
	end
	if r < 0 or r > 3 or r % 1 ~= 0 then
		return false, "Invalid rotation"
	end
	if math.abs(x) > 40 or math.abs(z) > 40 then
		return false, "Invalid position"
	end
	return IslandGrid.CanPlace(data.Island.Level, data.Island.Buildings, buildingId, x, z, ignoreUid)
end

local function refundFor(placed)
	local building = Content.Building[placed.Id]
	local refund = { Coins = 0, Resources = {} }
	local function add(cost)
		refund.Coins += (cost.Coins or 0)
		for id, amount in (cost.Resources or {}) do
			refund.Resources[id] = (refund.Resources[id] or 0) + amount
		end
	end
	add(building.Cost or {})
	for level = 2, placed.Lv or 1 do
		add(Formulas.BuildingUpgradeCost(building, level))
	end
	local fraction = BuildingConfig.RefundFraction
	refund.Coins = math.floor(refund.Coins * fraction)
	for id, amount in refund.Resources do
		refund.Resources[id] = math.floor(amount * fraction)
	end
	return refund
end

function IslandService:Start()
	islandsFolder = Instance.new("Folder")
	islandsFolder.Name = "Islands"
	islandsFolder.Parent = Workspace

	local hub = Content.World.green.Origin
	for i = 1, Island.PlotCount do
		local angle = (i - 1) / Island.PlotCount * math.pi * 2
		local center = Vector3.new(hub.X + math.cos(angle) * Island.PlotRingRadius, Island.PlotHeight, hub.Z + math.sin(angle) * Island.PlotRingRadius)
		table.insert(plots, {
			Index = i,
			Center = center,
			Owner = nil,
			Folder = nil,
			Models = {},
			Labels = {},
			ClearRadius = terrainRadius(1) + 60,
		})
	end

	Services.DataService.Loaded:Connect(function(player)
		local ok, err = pcall(setupIsland, player)
		if not ok then
			warn("[IslandService] island setup failed for " .. player.Name .. ": " .. tostring(err))
		end
	end)
	Services.DataService.Releasing:Connect(releaseIsland)
	Players.PlayerRemoving:Connect(releaseIsland)

	-- refresh generator labels
	task.spawn(function()
		while true do
			task.wait(3)
			for player, plot in playerPlot do
				local data = getData(player)
				if data then
					for _, placed in data.Island.Buildings do
						local label = plot.Labels[placed.Uid]
						if label then
							label.Text = productionText(player, placed, data)
						end
					end
				end
			end
		end
	end)

	Net.Handle("PlaceBuilding", function(player, buildingId: string, x: number, z: number, r: number)
		local data = getData(player)
		local building = Content.Building[buildingId]
		if not building then
			return false, "Unknown building"
		end
		local plot = playerPlot[player]
		if not plot then
			return false, "Your island is not ready"
		end
		local ok, reason = requirementsMet(data, building.Requires)
		if not ok then
			return false, reason
		end
		local levelInfo = Content.IslandLevel[data.Island.Level]
		if #data.Island.Buildings >= levelInfo.MaxBuildings then
			return false, "Your island is full - expand it for more space!"
		end
		if building.Limit and IslandGrid.CountOf(data.Island.Buildings, buildingId) >= building.Limit then
			return false, string.format("You can only have %d %s", building.Limit, building.Name)
		end
		ok, reason = placementCheck(data, buildingId, x, z, r)
		if not ok then
			return false, reason
		end
		ok, reason = Services.EconomyService:Pay(player, building.Cost)
		if not ok then
			return false, reason
		end
		local uid = data.Island.NextUid
		data.Island.NextUid += 1
		local placed = { Uid = uid, Id = buildingId, X = x, Z = z, R = r, Lv = 1, T = os.time() }
		if building.Display == "Creatures" then
			placed.Disp = table.create(building.DisplaySlots or 3, "")
		elseif building.Display == "Artifact" then
			placed.Disp = ""
		end
		table.insert(data.Island.Buildings, placed)
		data.Stats.BuildingsPlaced += 1
		changed(player)
		Services.DataService:Changed(player, "Stats")
		Services.BonusService:Invalidate(player)
		self:BuildModel(player, plot, placed)
		Notify.Effect(player, "Build", { Uid = uid })
		GameEvents.Fire(player, "Build", { Target = buildingId, Category = building.Category })
		return true, building.Name .. " built!", uid
	end, { Args = { "string", "integer", "integer", "integer" }, Rate = 3, Burst = 6 })

	Net.Handle("MoveBuilding", function(player, uid: number, x: number, z: number, r: number)
		local data = getData(player)
		local placed = findPlaced(data, uid)
		local plot = playerPlot[player]
		if not placed or not plot then
			return false, "Building not found"
		end
		local ok, reason = placementCheck(data, placed.Id, x, z, r, uid)
		if not ok then
			return false, reason
		end
		placed.X, placed.Z, placed.R = x, z, r
		changed(player)
		self:BuildModel(player, plot, placed)
		return true
	end, { Args = { "integer", "integer", "integer", "integer" }, Rate = 3, Burst = 6 })

	Net.Handle("RotateBuilding", function(player, uid: number)
		local data = getData(player)
		local placed = findPlaced(data, uid)
		local plot = playerPlot[player]
		if not placed or not plot then
			return false, "Building not found"
		end
		placed.R = ((placed.R or 0) + 1) % 4
		changed(player)
		self:BuildModel(player, plot, placed)
		return true
	end, { Args = { "integer" }, Rate = 4, Burst = 8 })

	Net.Handle("RemoveBuilding", function(player, uid: number)
		local data = getData(player)
		local placed, index = findPlaced(data, uid)
		local plot = playerPlot[player]
		if not placed or not plot or not index then
			return false, "Building not found"
		end
		local building = Content.Building[placed.Id]
		if building and building.Produces then
			self:Collect(player, uid)
		end
		local refund = if building then refundFor(placed) else { Coins = 0, Resources = {} }
		table.remove(data.Island.Buildings, index)
		changed(player)
		removeModel(plot, uid)
		Services.BonusService:Invalidate(player)
		local lines = Services.EconomyService:Grant(player, refund)
		return true, "Removed. Refunded " .. (if #lines > 0 then table.concat(lines, ", ") else "nothing")
	end, { Args = { "integer" }, Rate = 3, Burst = 6 })

	Net.Handle("UpgradeBuilding", function(player, uid: number)
		local data = getData(player)
		local placed = findPlaced(data, uid)
		local plot = playerPlot[player]
		if not placed or not plot then
			return false, "Building not found"
		end
		local building = Content.Building[placed.Id]
		if not building or not building.Produces then
			return false, "Only generators can be upgraded"
		end
		local nextLevel = (placed.Lv or 1) + 1
		if nextLevel > BuildingConfig.MaxGeneratorLevel then
			return false, "Already at max level"
		end
		local cost = Formulas.BuildingUpgradeCost(building, nextLevel)
		local ok, reason = Services.EconomyService:CanAfford(data, cost)
		if not ok then
			return false, reason
		end
		-- collect first so the higher rate is never applied to past production
		self:Collect(player, uid)
		ok, reason = Services.EconomyService:Pay(player, cost)
		if not ok then
			return false, reason
		end
		placed.Lv = nextLevel
		changed(player)
		self:BuildModel(player, plot, placed)
		Notify.Effect(player, "Build", { Uid = uid })
		GameEvents.Fire(player, "UpgradeBuilding", { Target = building.Id })
		return true, string.format("%s upgraded to level %d!", building.Name, nextLevel)
	end, { Args = { "integer" }, Rate = 3, Burst = 6 })

	Net.Handle("CollectBuilding", function(player, uid: number)
		return self:Collect(player, uid, true)
	end, { Args = { "integer" }, Rate = 6, Burst = 12 })

	Net.Handle("CollectAll", function(player)
		local data = getData(player)
		local count, totals = 0, {}
		for _, placed in table.clone(data.Island.Buildings) do
			local building = Content.Building[placed.Id]
			if building and building.Produces then
				local ok, _, amount = self:Collect(player, placed.Uid)
				if ok and amount then
					count += 1
					local key = building.Produces.Resource or "Coins"
					totals[key] = (totals[key] or 0) + amount
				end
			end
		end
		if count == 0 then
			return false, "Nothing to collect yet"
		end
		local lines = {}
		for key, amount in totals do
			local resource = Content.Resource[key]
			table.insert(lines, (if resource then resource.Icon else "💰") .. " " .. Format.Abbreviate(amount))
		end
		Notify.Effect(player, "Collect", { Text = table.concat(lines, "  ") })
		return true, "Collected " .. table.concat(lines, ", ")
	end, { Rate = 1, Burst = 3 })

	Net.Handle("ExpandIsland", function(player)
		local data = getData(player)
		local nextLevel = data.Island.Level + 1
		local info = Content.IslandLevel[nextLevel]
		if not info then
			return false, "Your island is already a Floating Kingdom!"
		end
		local ok, reason = requirementsMet(data, info.Requires)
		if not ok then
			return false, reason
		end
		ok, reason = Services.EconomyService:Pay(player, info.Cost)
		if not ok then
			return false, reason
		end
		data.Island.Level = nextLevel
		changed(player)
		self:Rebuild(player, true)
		Notify.Effect(player, "IslandExpanded", { Level = nextLevel })
		GameEvents.Fire(player, "IslandLevel", { Amount = nextLevel })
		if nextLevel == Content.MaxIslandLevel then
			Notify.Announce(player.DisplayName .. "'s island became a Floating Kingdom! 👑")
		end
		return true, string.format("Your island grew into a %s!", info.Title)
	end, { Rate = 1, Burst = 2 })

	Net.Handle("SetIslandTheme", function(player, themeId: string)
		local data = getData(player)
		local theme = Content.IslandTheme[themeId]
		if not theme then
			return false, "Unknown theme"
		end
		if not themeAvailable(data, theme) then
			local _, reason = requirementsMet(data, theme.Requires)
			return false, reason or "Theme locked"
		end
		if data.Island.Theme == themeId then
			return true
		end
		data.Island.Theme = themeId
		data.Cosmetics.Themes[themeId] = true
		changed(player)
		Services.DataService:Changed(player, "Cosmetics")
		self:Rebuild(player, true)
		return true, theme.Name .. " theme applied!"
	end, { Args = { "string" }, Rate = 0.5, Burst = 2 })

	Net.Handle("SetDisplay", function(player, uid: number, slot: number, value: string)
		local data = getData(player)
		local placed = findPlaced(data, uid)
		local plot = playerPlot[player]
		if not placed or not plot then
			return false, "Building not found"
		end
		local building = Content.Building[placed.Id]
		if not building or not building.Display then
			return false, "Nothing can be displayed there"
		end
		if building.Display == "Creatures" then
			local slots = building.DisplaySlots or 3
			if slot < 1 or slot > slots then
				return false, "Invalid slot"
			end
			if value ~= "" and not data.Creatures[value] then
				return false, "You haven't befriended that creature"
			end
			if type(placed.Disp) ~= "table" then
				placed.Disp = table.create(slots, "")
			end
			-- a creature lives in one habitat at a time
			if value ~= "" then
				for _, other in data.Island.Buildings do
					if type(other.Disp) == "table" then
						for i, id in other.Disp do
							if id == value then
								other.Disp[i] = ""
								local model = plot.Models[other.Uid]
								if model then
									model:SetAttribute("Display", creatureDisplayString(data, other.Disp))
								end
							end
						end
					end
				end
			end
			placed.Disp[slot] = value
			local model = plot.Models[uid]
			if model then
				model:SetAttribute("Display", creatureDisplayString(data, placed.Disp))
			end
		else
			if value ~= "" and not (Content.Artifact[value] and data.Exploration.Artifacts[value]) then
				return false, "You haven't found that artifact"
			end
			placed.Disp = value
			self:BuildModel(player, plot, placed)
		end
		changed(player)
		GameEvents.Fire(player, "SetDisplay", { Target = value })
		return true
	end, { Args = { "integer", "integer", "string" }, Rate = 4, Burst = 8 })
end

return IslandService
