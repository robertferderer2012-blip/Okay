--[[
	BuildController
	Island building on PC, touch and gamepad.

	Place mode : a see-through preview follows the mouse / your tap on the
	             island grid, green when the spot is valid and red (with the
	             reason) when not - using the same IslandGrid rules the server
	             enforces. Click / "Place" builds, R / "Rotate" turns it.
	Edit mode  : tap or click one of your buildings to move, rotate, upgrade,
	             collect, arrange or remove it (removal shows the exact refund
	             and asks for confirmation).

	The server re-validates every action; the preview only helps.
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Content = require(Shared:WaitForChild("Content"))
local Format = require(Shared:WaitForChild("Util"):WaitForChild("Format"))
local Formulas = require(Shared:WaitForChild("Logic"):WaitForChild("Formulas"))
local IslandGrid = require(Shared:WaitForChild("Logic"):WaitForChild("IslandGrid"))
local Requirements = require(Shared:WaitForChild("Logic"):WaitForChild("Requirements"))
local BuildingModels = require(Shared:WaitForChild("Models"):WaitForChild("BuildingModels"))

local Client = script.Parent.Parent
local State = require(Client:WaitForChild("State"))
local UI = Client:WaitForChild("UI")
local Kit = require(UI:WaitForChild("Kit"))
local Router = require(UI:WaitForChild("Router"))
local Actions = require(UI:WaitForChild("Actions"))
local Text = require(UI:WaitForChild("Text"))
local Theme = Kit.Theme
local C = Theme.Colors

local BuildController = {}
local Feedback -- set in Init

local player = Players.LocalPlayer
local CELL = Content.IslandConfig.CellSize

type Mode = "None" | "Place" | "Edit"
local mode: Mode = "None"
local placingId: string? = nil
local movingUid: number? = nil
local rotation = 0
local ghost: Model? = nil
local plate: BasePart? = nil
local cell: { X: number, Z: number }? = nil
local valid = false
local reason: string? = nil
local pointer: Vector2? = nil -- last touch position (touch devices)
local selectedUid: number? = nil
local hiddenOriginal: { [BasePart]: number } = {}
local highlight: Highlight
local hoverHighlight: Highlight
local bar: Frame
local barTitle: TextLabel
local barInfo: TextLabel
local barButtons: Frame

----------------------------------------------------------------------------------------------------
-- Helpers
----------------------------------------------------------------------------------------------------

local function islandFolder(): Instance?
	local islands = Workspace:FindFirstChild("Islands")
	return islands and islands:FindFirstChild("Island_" .. player.UserId)
end

local function islandCenter(): Vector3?
	local folder = islandFolder()
	local center = folder and folder:GetAttribute("Center")
	return if typeof(center) == "Vector3" then center else nil
end

local function onOwnIsland(): boolean
	return player:GetAttribute("World") == "island" and player:GetAttribute("IslandOwner") == player.UserId
end

local function findPlaced(uid: number?)
	local data = State.Data
	if not data or not uid then
		return nil
	end
	for _, placed in data.Island.Buildings do
		if placed.Uid == uid then
			return placed
		end
	end
	return nil
end

local function modelFor(uid: number): Model?
	local folder = islandFolder()
	local buildings = folder and folder:FindFirstChild("Buildings")
	if not buildings then
		return nil
	end
	for _, model in buildings:GetChildren() do
		if model:GetAttribute("Uid") == uid then
			return model :: Model
		end
	end
	return nil
end

local function screenPoint(): Vector2
	if pointer then
		return pointer
	end
	if UserInputService.MouseEnabled then
		return UserInputService:GetMouseLocation()
	end
	local camera = Workspace.CurrentCamera
	return if camera then camera.ViewportSize / 2 else Vector2.zero
end

-- Where the pointer hits the island's building plane
local function pointerOnIsland(center: Vector3): Vector3?
	local camera = Workspace.CurrentCamera
	if not camera then
		return nil
	end
	local p = screenPoint()
	local ray = camera:ViewportPointToRay(p.X, p.Y)
	if ray.Direction.Y >= -0.01 then
		return nil
	end
	local t = (center.Y - ray.Origin.Y) / ray.Direction.Y
	if t < 0 or t > 2000 then
		return nil
	end
	return ray.Origin + ray.Direction * t
end

local function setBarInfo(text: string, color: Color3?)
	barInfo.Text = text
	barInfo.TextColor3 = color or C.SubText
end

----------------------------------------------------------------------------------------------------
-- Ghost preview
----------------------------------------------------------------------------------------------------

local function clearGhost()
	if ghost then
		ghost:Destroy()
		ghost = nil
	end
	if plate then
		plate:Destroy()
		plate = nil
	end
	for part, transparency in hiddenOriginal do
		if part.Parent then
			part.Transparency = transparency
		end
	end
	table.clear(hiddenOriginal)
	cell = nil
end

local function makeGhost(buildingId: string, level: number)
	clearGhost()
	local building = Content.Building[buildingId]
	local model = BuildingModels.Build(buildingId, level)
	if not model or not building then
		return
	end
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			d.Transparency = math.max(d.Transparency, 0.45)
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
			d.CastShadow = false
		elseif d:IsA("ParticleEmitter") or d:IsA("Light") then
			d.Enabled = false
		end
	end
	model.Name = "BuildPreview"
	model.Parent = Workspace
	ghost = model
	local p = Instance.new("Part")
	p.Name = "BuildFootprint"
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Material = Enum.Material.Neon
	p.Transparency = 0.55
	p.Size = Vector3.new(building.Size * CELL - 0.4, 0.15, building.Size * CELL - 0.4)
	p.Parent = Workspace
	plate = p
end

local function currentBuildingId(): string?
	if placingId then
		return placingId
	end
	local placed = findPlaced(movingUid)
	return placed and placed.Id
end

local function validate(buildingId: string, x: number, z: number): (boolean, string?)
	local data = State.Data
	if not data then
		return false, "Loading..."
	end
	local building = Content.Building[buildingId]
	if not building then
		return false, "Unknown building"
	end
	if not movingUid then
		local ok, why = Requirements.Met(data, building.Requires)
		if not ok then
			return false, why
		end
		local info = Content.IslandLevel[data.Island.Level]
		if info and #data.Island.Buildings >= info.MaxBuildings then
			return false, "Your island is full - expand it for more space!"
		end
		if building.Limit and IslandGrid.CountOf(data.Island.Buildings, buildingId) >= building.Limit then
			return false, string.format("You can only have %d %s", building.Limit, building.Name)
		end
		ok, why = Requirements.CanAfford(data, building.Cost)
		if not ok then
			return false, why
		end
	end
	return IslandGrid.CanPlace(data.Island.Level, data.Island.Buildings, buildingId, x, z, movingUid)
end

local function updateGhost()
	local buildingId = currentBuildingId()
	local center = islandCenter()
	if mode ~= "Place" or not buildingId or not ghost or not plate or not center then
		return
	end
	local building = Content.Building[buildingId]
	local hit = pointerOnIsland(center)
	if not hit then
		return
	end
	local x, z = IslandGrid.CellFromOffset(hit - center, building.Size)
	local radius = IslandGrid.Radius(State.Data and State.Data.Island.Level or 1) + 2
	x = math.clamp(x, -radius, radius)
	z = math.clamp(z, -radius, radius)
	if not cell or cell.X ~= x or cell.Z ~= z then
		cell = { X = x, Z = z }
	end
	valid, reason = validate(buildingId, x, z)
	local position = center + IslandGrid.CellOffset(x, z, building.Size) + Vector3.new(0, 0.2, 0)
	local cf = CFrame.new(position) * CFrame.Angles(0, rotation * math.pi / 2, 0)
	ghost:PivotTo(cf)
	plate.CFrame = CFrame.new(position + Vector3.new(0, 0.1, 0))
	plate.Color = if valid then C.Success else C.Danger
	if valid then
		local hint = if UserInputService.TouchEnabled and not UserInputService.MouseEnabled then "Tap the island to move it, then press Place" else "Click to place · R to rotate · Esc to stop"
		setBarInfo(if movingUid then "Click / Place to move it here" else hint)
	else
		setBarInfo("⚠️ " .. (reason or "Can't build here"), C.Danger)
	end
end

----------------------------------------------------------------------------------------------------
-- Action bar
----------------------------------------------------------------------------------------------------

local function addButton(text: string, style: string, onClick: () -> (), width: number?): TextButton
	return Kit.button(barButtons, text, { Style = style, Size = UDim2.fromOffset(width or 112, 42), TextSize = 16, OnClick = onClick })
end

local refreshBar -- forward declaration

local function exitMode()
	mode = "None"
	placingId = nil
	movingUid = nil
	selectedUid = nil
	pointer = nil
	clearGhost()
	highlight.Adornee = nil
	hoverHighlight.Adornee = nil
	bar.Visible = false
end

local function confirmPlacement()
	if mode ~= "Place" or not cell then
		return
	end
	if not valid then
		Feedback.Toast(reason or "Can't build here", "Error")
		Feedback.Play("Error")
		return
	end
	local x, z, r = cell.X, cell.Z, rotation
	if movingUid then
		local uid = movingUid
		local ok = Actions.CallWith({ Quiet = true, Key = "build" }, "MoveBuilding", uid, x, z, r)
		if ok then
			Feedback.Play("Build")
			table.clear(hiddenOriginal) -- the server rebuilt the model
			movingUid = nil
			clearGhost()
			mode = "Edit"
			selectedUid = uid
			refreshBar()
		end
		return
	end
	local buildingId = placingId :: string
	local ok = Actions.CallWith({ Key = "build" }, "PlaceBuilding", buildingId, x, z, r)
	if ok then
		local building = Content.Building[buildingId]
		-- decorations are often placed in rows: stay in place mode while possible
		task.wait(0.15)
		local data = State.Data
		local stay = false
		if data and building.Category == "Decor" then
			local info = Content.IslandLevel[data.Island.Level]
			stay = (Requirements.CanAfford(data, building.Cost))
				and (not building.Limit or IslandGrid.CountOf(data.Island.Buildings, buildingId) < building.Limit)
				and (info == nil or #data.Island.Buildings < info.MaxBuildings)
		end
		if not stay then
			exitMode()
		end
	end
end

local function startMove(uid: number)
	local placed = findPlaced(uid)
	if not placed then
		return
	end
	mode = "Place"
	movingUid = uid
	placingId = nil
	rotation = placed.R or 0
	makeGhost(placed.Id, placed.Lv or 1)
	local model = modelFor(uid)
	if model then
		for _, d in model:GetDescendants() do
			if d:IsA("BasePart") then
				hiddenOriginal[d] = d.Transparency
				d.Transparency = math.max(d.Transparency, 0.85)
			end
		end
	end
	highlight.Adornee = nil
	refreshBar()
end

local function removeBuilding(uid: number)
	local placed = findPlaced(uid)
	local building = placed and Content.Building[placed.Id]
	if not placed or not building then
		return
	end
	local refund = Requirements.Refund(placed, Formulas.BuildingUpgradeCost)
	local extra = if building.Produces then "\nStored production is collected first." else ""
	Router.Confirm({
		Title = "Remove " .. building.Name .. "?",
		Body = "You get back " .. Text.Cost(refund) .. " (" .. Format.Percent(Content.BuildingConfig.RefundFraction) .. " of everything you spent on it)." .. extra,
		ConfirmText = "Remove",
		Style = "Danger",
	}, function()
		local ok = Actions.CallWith({ Key = "build" }, "RemoveBuilding", uid)
		if ok then
			selectedUid = nil
			highlight.Adornee = nil
			refreshBar()
		end
	end)
end

local function upgradeBuilding(uid: number)
	local placed = findPlaced(uid)
	local building = placed and Content.Building[placed.Id]
	local data = State.Data
	if not placed or not building or not data then
		return
	end
	local nextLevel = (placed.Lv or 1) + 1
	local cost = Formulas.BuildingUpgradeCost(building, nextLevel)
	local now = Formulas.ProductionPerMinute(building, placed.Lv or 1, data)
	local after = Formulas.ProductionPerMinute(building, nextLevel, data)
	Router.Confirm({
		Title = string.format("Upgrade %s to level %d?", building.Name, nextLevel),
		Body = string.format("Production: %s → <b>%s</b> per minute\nCost: %s", Format.Abbreviate(now), Format.Abbreviate(after), Text.Cost(cost, data)),
		ConfirmText = "Upgrade",
	}, function()
		Actions.CallWith({ Key = "build" }, "UpgradeBuilding", uid)
		task.wait(0.2)
		refreshBar()
	end)
end

function refreshBar()
	Kit.clear(barButtons)
	local data = State.Data
	if mode == "None" or not data then
		bar.Visible = false
		return
	end
	bar.Visible = true
	if mode == "Place" then
		local buildingId = currentBuildingId()
		local building = buildingId and Content.Building[buildingId]
		if movingUid then
			barTitle.Text = "Moving " .. (building and building.Name or "building")
		else
			barTitle.Text = string.format("%s %s   %s", building and building.Icon or "", building and building.Name or "", if building then Text.Cost(building.Cost, data) else "")
		end
		addButton("⟳ Rotate", "Secondary", function()
			rotation = (rotation + 1) % 4
		end)
		addButton(if movingUid then "✓ Move here" else "✓ Place", "Success", confirmPlacement, 130)
		addButton("✕ Cancel", "Danger", function()
			if movingUid then
				local uid = movingUid
				clearGhost()
				movingUid = nil
				mode = "Edit"
				selectedUid = uid
				refreshBar()
			else
				exitMode()
			end
		end)
		return
	end
	-- Edit mode
	local placed = findPlaced(selectedUid)
	local building = placed and Content.Building[placed.Id]
	if not placed or not building then
		barTitle.Text = "✏️ Edit island"
		setBarInfo(if UserInputService.TouchEnabled and not UserInputService.MouseEnabled then "Tap one of your buildings to select it" else "Click one of your buildings to select it")
		addButton("✓ Done", "Success", exitMode)
		return
	end
	local level = placed.Lv or 1
	barTitle.Text = string.format("%s %s%s", building.Icon, building.Name, if building.Produces then "  · Lv " .. level else "")
	if building.Produces then
		setBarInfo(string.format("Produces %s per minute", Format.Abbreviate(Formulas.ProductionPerMinute(building, level, data))))
	elseif building.Charm then
		setBarInfo(string.format("+%d island charm", building.Charm))
	else
		setBarInfo("")
	end
	local uid = placed.Uid
	addButton("✥ Move", "Primary", function()
		startMove(uid)
	end, 96)
	addButton("⟳ Rotate", "Secondary", function()
		Actions.CallWith({ Quiet = true, Key = "build" }, "RotateBuilding", uid)
	end, 96)
	if building.Produces then
		addButton("📦 Collect", "Gold", function()
			Actions.CallWith({ Key = "build" }, "CollectBuilding", uid)
		end, 104)
		if level < Content.BuildingConfig.MaxGeneratorLevel then
			addButton("⬆ Upgrade", "Success", function()
				upgradeBuilding(uid)
			end, 104)
		end
	end
	if building.Display then
		addButton("🐾 Arrange", "Primary", function()
			Router.Open("Display", { Uid = uid })
		end, 104)
	end
	addButton("🗑 Remove", "Danger", function()
		removeBuilding(uid)
	end, 104)
	addButton("✓ Done", "Secondary", exitMode, 90)
end

----------------------------------------------------------------------------------------------------
-- Selection (edit mode)
----------------------------------------------------------------------------------------------------

local function buildingUnderPointer(at: Vector2?): Model?
	local camera = Workspace.CurrentCamera
	local folder = islandFolder()
	local buildings = folder and folder:FindFirstChild("Buildings")
	if not camera or not buildings then
		return nil
	end
	local p = at or screenPoint()
	local ray = camera:ViewportPointToRay(p.X, p.Y)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { buildings }
	local result = Workspace:Raycast(ray.Origin, ray.Direction * 500, params)
	if not result then
		return nil
	end
	local instance: Instance? = result.Instance
	while instance and instance.Parent ~= buildings do
		instance = instance.Parent
	end
	return if instance and instance:IsA("Model") then instance else nil
end

local function selectBuilding(model: Model?)
	if not model then
		return
	end
	local uid = model:GetAttribute("Uid")
	if type(uid) ~= "number" then
		return
	end
	selectedUid = uid
	highlight.Adornee = model
	Feedback.Play("Click")
	refreshBar()
end

----------------------------------------------------------------------------------------------------
-- Public API
----------------------------------------------------------------------------------------------------

local function ensureHome(callback: () -> ())
	if onOwnIsland() then
		callback()
		return
	end
	Feedback.Toast("Flying home to build...", "Info")
	local ok = Actions.CallWith({ Quiet = true }, "Travel", "home")
	if not ok then
		return
	end
	local started = os.clock()
	while os.clock() - started < 6 do
		task.wait(0.25)
		if onOwnIsland() and islandCenter() then
			callback()
			return
		end
	end
end

function BuildController.StartPlacing(buildingId: string)
	local building = Content.Building[buildingId]
	if not building then
		return
	end
	Router.Close()
	ensureHome(function()
		mode = "Place"
		placingId = buildingId
		movingUid = nil
		selectedUid = nil
		highlight.Adornee = nil
		makeGhost(buildingId, 1)
		refreshBar()
	end)
end

function BuildController.StartEditing(uid: number?)
	Router.Close()
	ensureHome(function()
		clearGhost()
		mode = "Edit"
		placingId = nil
		movingUid = nil
		selectedUid = uid
		local model = uid and modelFor(uid)
		highlight.Adornee = model
		refreshBar()
	end)
end

function BuildController.IsActive(): boolean
	return mode ~= "None"
end

function BuildController.Stop()
	exitMode()
end

----------------------------------------------------------------------------------------------------

function BuildController.Init(feedback)
	Feedback = feedback
	highlight = Instance.new("Highlight")
	highlight.Name = "BuildSelection"
	highlight.FillColor = C.Primary
	highlight.FillTransparency = 0.7
	highlight.OutlineColor = Color3.new(1, 1, 1)
	highlight.DepthMode = Enum.HighlightDepthMode.Occluded
	highlight.Parent = Workspace
	hoverHighlight = Instance.new("Highlight")
	hoverHighlight.Name = "BuildHover"
	hoverHighlight.FillTransparency = 1
	hoverHighlight.OutlineColor = C.Gold
	hoverHighlight.DepthMode = Enum.HighlightDepthMode.Occluded
	hoverHighlight.Parent = Workspace

	bar = Kit.card(Router.Layers.Hud, { Size = UDim2.fromOffset(760, 116), Color = C.PanelDark, Transparency = 0.08, Name = "BuildBar" })
	bar.AnchorPoint = Vector2.new(0.5, 1)
	bar.Position = UDim2.new(0.5, 0, 1, -16)
	bar.Visible = false
	Kit.stroke(bar, C.Primary, 2, 0.3)
	barTitle = Kit.label(bar, "", { Size = UDim2.new(1, -24, 0, 26), Position = UDim2.fromOffset(12, 6), TextSize = 20, Rich = true })
	barInfo = Kit.label(bar, "", { Size = UDim2.new(1, -24, 0, 20), Position = UDim2.fromOffset(12, 32), TextSize = 14, Font = Theme.BodyFont, Color = C.SubText })
	barButtons = Kit.make("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, -24, 0, 46), Position = UDim2.fromOffset(12, 60), Parent = bar })
	Kit.list(barButtons, 8, true, Enum.HorizontalAlignment.Center)
end

function BuildController.Start()
	RunService.RenderStepped:Connect(function()
		if mode == "None" then
			return
		end
		if not onOwnIsland() then
			exitMode()
			return
		end
		if mode == "Place" then
			updateGhost()
			hoverHighlight.Adornee = nil
		elseif mode == "Edit" and UserInputService.MouseEnabled then
			hoverHighlight.Adornee = buildingUnderPointer(nil)
		end
	end)

	UserInputService.InputBegan:Connect(function(input, processed)
		if mode == "None" then
			return
		end
		if input.KeyCode == Enum.KeyCode.R or input.KeyCode == Enum.KeyCode.ButtonL1 then
			if UserInputService:GetFocusedTextBox() == nil and mode == "Place" then
				rotation = (rotation + 1) % 4
			end
		elseif input.KeyCode == Enum.KeyCode.Escape or input.KeyCode == Enum.KeyCode.ButtonB then
			if not Router.Current() then
				exitMode()
			end
		elseif input.KeyCode == Enum.KeyCode.ButtonR2 then
			if mode == "Place" then
				task.spawn(confirmPlacement)
			end
		elseif input.UserInputType == Enum.UserInputType.MouseButton1 and not processed then
			if mode == "Place" then
				task.spawn(confirmPlacement)
			elseif mode == "Edit" then
				selectBuilding(buildingUnderPointer(nil))
			end
		end
	end)

	-- touch: a short tap moves the preview / selects a building
	local touchStart: Vector2? = nil
	UserInputService.TouchStarted:Connect(function(touch, processed)
		if not processed then
			touchStart = Vector2.new(touch.Position.X, touch.Position.Y)
		end
	end)
	UserInputService.TouchEnded:Connect(function(touch, processed)
		if processed or not touchStart or mode == "None" then
			touchStart = nil
			return
		end
		local position = Vector2.new(touch.Position.X, touch.Position.Y)
		if (position - touchStart).Magnitude < 14 then
			-- touch positions exclude the top bar inset; viewport rays expect it included
			local inset = game:GetService("GuiService"):GetGuiInset()
			local viewportPoint = position + inset
			if mode == "Place" then
				pointer = viewportPoint
			elseif mode == "Edit" then
				selectBuilding(buildingUnderPointer(viewportPoint))
			end
		end
		touchStart = nil
	end)

	State.Watch({ "Island", "Coins", "Resources" }, function()
		if mode == "Edit" then
			if selectedUid and not findPlaced(selectedUid) then
				selectedUid = nil
				highlight.Adornee = nil
			end
			if selectedUid then
				highlight.Adornee = modelFor(selectedUid)
			end
			refreshBar()
		elseif mode == "Place" then
			refreshBar()
		end
	end)
	Router.OpenChanged:Connect(function(id)
		bar.Visible = mode ~= "None" and id == nil
	end)
end

return BuildController
