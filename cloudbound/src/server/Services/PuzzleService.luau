--[[
	PuzzleService
	Every story world has an environmental puzzle in front of its vault. The
	solution is always shown on the hint tablet next to it - puzzles reward
	observation, not luck.

	Sequence : touch the rune stones in the order shown on the tablet (per player)
	Plates   : hold every pressure plate down at the same time. Plates stay
	           pressed for a few seconds, so it works solo - and faster with friends
	Colors   : turn each gem until the colors match the tablet (per player)

	Solving it opens the vault for you: its treasure and the world's Mythic
	creature live inside.
]]

local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Net = require(Shared:WaitForChild("Net"))

local Server = script.Parent.Parent
local GameEvents = require(Server:WaitForChild("GameEvents"))
local Notify = require(Server:WaitForChild("Notify"))
local Structures = require(Server:WaitForChild("World"):WaitForChild("Structures"))

local PuzzleService = {}
local Services

local PALETTE = {
	Color3.fromRGB(255, 90, 90),
	Color3.fromRGB(90, 160, 255),
	Color3.fromRGB(110, 220, 110),
	Color3.fromRGB(255, 210, 70),
	Color3.fromRGB(190, 110, 255),
	Color3.fromRGB(255, 150, 60),
}
local COLOR_CYCLE = 4 -- Colors puzzles cycle through the first 4 palette colors
local PLATE_LINGER = 6

type Puzzle = {
	World: any,
	Kind: string,
	Pieces: { BasePart },
	Order: { number }?, -- Sequence: piece indices in the right order
	Target: { number }?, -- Colors: palette index per piece
	PlateUntil: { number }?, -- Plates: os.clock() until each plate counts as pressed
	Center: Vector3,
}

local puzzles: { [string]: Puzzle } = {}
local states: { [Player]: { [string]: any } } = {}

function PuzzleService:Init(services)
	Services = services
end

local function getData(player: Player)
	return Services.DataService:Get(player)
end

local function near(player: Player, position: Vector3, distance: number): boolean
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	return root ~= nil and (root.Position - position).Magnitude <= distance
end

local function stateFor(player: Player, worldId: string)
	local map = states[player] or {}
	states[player] = map
	map[worldId] = map[worldId] or {}
	return map[worldId]
end

local function sendState(player: Player, puzzle: Puzzle)
	local state = stateFor(player, puzzle.World.Id)
	Net.Fire(player, "PuzzleState", puzzle.World.Id, {
		Kind = puzzle.Kind,
		Pressed = state.Pressed or {},
		Colors = state.Colors,
	})
end

function PuzzleService:Solve(player: Player, puzzle: Puzzle)
	local data = getData(player)
	local world = puzzle.World
	if not data or data.Exploration.Puzzles[world.Id] then
		return
	end
	data.Exploration.Puzzles[world.Id] = true
	data.Stats.PuzzlesSolved += 1
	Services.DataService:Changed(player, "Exploration")
	Services.DataService:Changed(player, "Stats")
	local lines = Services.EconomyService:Grant(player, {
		Crystals = 15 + world.Order * 5,
		XP = math.floor(150 * world.Order ^ 1.6),
	}, true)
	Notify.Effect(player, "PuzzleSolved", { World = world.Id, Lines = lines })
	Notify.Send(player, string.format("🔓 %s solved! The vault is open.", world.Puzzle.Name), "Discovery", { Lines = lines })
	GameEvents.Fire(player, "SolvePuzzle", { Target = world.Id, World = world.Id })
end

local function canUse(player: Player, puzzle: Puzzle): boolean
	local data = getData(player)
	return data ~= nil and data.Worlds[puzzle.World.Id] == true and near(player, puzzle.Center, 60)
end

----------------------------------------------------------------------------------------------------
-- Interactions
----------------------------------------------------------------------------------------------------

local function touchStone(player: Player, puzzle: Puzzle, index: number)
	if not canUse(player, puzzle) then
		return
	end
	local data = getData(player)
	if data.Exploration.Puzzles[puzzle.World.Id] then
		Notify.Send(player, "You already solved this puzzle - the vault is open!", "Info", { Throttle = "solved" })
		return
	end
	local state = stateFor(player, puzzle.World.Id)
	state.Pressed = state.Pressed or {}
	local order = puzzle.Order :: { number }
	local expected = order[#state.Pressed + 1]
	if index == expected then
		table.insert(state.Pressed, index)
		Notify.Effect(player, "PuzzleStep", { World = puzzle.World.Id, Index = index, Correct = true })
		if #state.Pressed >= #order then
			state.Pressed = {}
			PuzzleService:Solve(player, puzzle)
		end
	else
		state.Pressed = {}
		Notify.Effect(player, "PuzzleStep", { World = puzzle.World.Id, Index = index, Correct = false })
		Notify.Send(player, "The stones go quiet... check the tablet and start again.", "Info", { Throttle = "puzzlewrong", ThrottleTime = 3 })
	end
	sendState(player, puzzle)
end

local function turnGem(player: Player, puzzle: Puzzle, index: number)
	if not canUse(player, puzzle) then
		return
	end
	local data = getData(player)
	if data.Exploration.Puzzles[puzzle.World.Id] then
		Notify.Send(player, "You already solved this puzzle - the vault is open!", "Info", { Throttle = "solved" })
		return
	end
	local state = stateFor(player, puzzle.World.Id)
	state.Colors = state.Colors or table.create(#puzzle.Pieces, 1)
	state.Colors[index] = (state.Colors[index] % COLOR_CYCLE) + 1
	Notify.Effect(player, "PuzzleStep", { World = puzzle.World.Id, Index = index, Correct = true })
	sendState(player, puzzle)
	local target = puzzle.Target :: { number }
	for i, colorIndex in target do
		if state.Colors[i] ~= colorIndex then
			return
		end
	end
	PuzzleService:Solve(player, puzzle)
end

local function updatePlates(puzzle: Puzzle)
	local now = os.clock()
	local untilTimes = puzzle.PlateUntil :: { number }
	local characters = {}
	for _, player in Players:GetPlayers() do
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
		if root and humanoid and humanoid.Health > 0 then
			table.insert(characters, root.Position)
		end
	end
	local all = true
	for index, plate in puzzle.Pieces do
		for _, position in characters do
			local delta = position - plate.Position
			if Vector3.new(delta.X, 0, delta.Z).Magnitude < 4.2 and delta.Y > -1 and delta.Y < 6 then
				untilTimes[index] = now + PLATE_LINGER
			end
		end
		local active = untilTimes[index] > now
		if plate:GetAttribute("Active") ~= active then
			plate:SetAttribute("Active", active)
			plate.Material = if active then Enum.Material.Neon else Enum.Material.SmoothPlastic
		end
		plate:SetAttribute("ActiveUntil", if active then Workspace:GetServerTimeNow() + (untilTimes[index] - now) else 0)
		if not active then
			all = false
		end
	end
	if all then
		for _, player in Players:GetPlayers() do
			local data = getData(player)
			if data and not data.Exploration.Puzzles[puzzle.World.Id] and canUse(player, puzzle) then
				PuzzleService:Solve(player, puzzle)
			end
		end
	end
end

----------------------------------------------------------------------------------------------------
-- Building
----------------------------------------------------------------------------------------------------

local function addSymbol(row: Frame, color: Color3, text: string, order: number)
	local cell = Instance.new("Frame")
	cell.LayoutOrder = order
	cell.Size = UDim2.fromScale(0.14, 0.8)
	cell.BackgroundColor3 = color
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.25, 0)
	corner.Parent = cell
	local aspect = Instance.new("UIAspectRatioConstraint")
	aspect.Parent = cell
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.Font = Enum.Font.FredokaOne
	label.TextScaled = true
	label.TextColor3 = Color3.new(1, 1, 1)
	label.TextStrokeTransparency = 0.3
	label.Text = text
	label.Parent = cell
	cell.Parent = row
end

local function numberTag(part: BasePart, index: number)
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromOffset(34, 34)
	gui.StudsOffset = Vector3.new(0, 3, 0)
	gui.MaxDistance = 60
	gui.LightInfluence = 0
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundColor3 = Color3.fromRGB(40, 40, 60)
	label.BackgroundTransparency = 0.3
	label.TextColor3 = Color3.new(1, 1, 1)
	label.Font = Enum.Font.FredokaOne
	label.TextScaled = true
	label.Text = tostring(index)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(1, 0)
	corner.Parent = label
	label.Parent = gui
	gui.Parent = part
end

local function buildPuzzle(info)
	local world = info.World
	local spec = info.Puzzle
	if not spec or not world.Puzzle then
		return
	end
	local folder = Instance.new("Folder")
	folder.Name = "Puzzle"
	folder.Parent = info.Folder
	local rng = Random.new(world.Layout.Seed * 3 + 11)
	local kind = spec.Kind
	local n = #spec.Pieces

	local puzzle: Puzzle = {
		World = world,
		Kind = kind,
		Pieces = {},
		Center = spec.Center,
	}

	if kind == "Sequence" then
		local order = {}
		for i = 1, n do
			order[i] = i
		end
		for i = n, 2, -1 do
			local j = rng:NextInteger(1, i)
			order[i], order[j] = order[j], order[i]
		end
		puzzle.Order = order
	elseif kind == "Colors" then
		local target = {}
		local anyDifferent = false
		for i = 1, n do
			target[i] = rng:NextInteger(1, COLOR_CYCLE)
			if target[i] ~= 1 then
				anyDifferent = true
			end
		end
		if not anyDifferent then
			target[1] = 2
		end
		puzzle.Target = target
	else
		puzzle.PlateUntil = table.create(n, 0)
	end

	for index, cf in spec.Pieces do
		local color = if kind == "Sequence" then PALETTE[index] else (if kind == "Colors" then PALETTE[1] else world.Theme.AtmosphereColor)
		local _, active = Structures.PuzzlePiece(folder, cf, kind, color, index)
		active:SetAttribute("PuzzleWorld", world.Id)
		active:SetAttribute("PieceIndex", index)
		active:SetAttribute("PuzzleKind", kind)
		puzzle.Pieces[index] = active
		if kind == "Sequence" then
			local prompt = Services.WorldService.AddPrompt(active, "Touch", "Rune Stone", 0)
			prompt.MaxActivationDistance = 10
			prompt.Triggered:Connect(function(player)
				touchStone(player, puzzle, index)
			end)
		elseif kind == "Colors" then
			numberTag(active, index)
			local prompt = Services.WorldService.AddPrompt(active, "Turn", "Gem " .. index, 0)
			prompt.MaxActivationDistance = 12
			prompt.Triggered:Connect(function(player)
				turnGem(player, puzzle, index)
			end)
		else
			active:SetAttribute("Active", false)
		end
	end

	-- the hint tablet always shows the solution
	local _, row = Structures.Tablet(folder, spec.Tablet, world.Puzzle.Name)
	if kind == "Sequence" then
		for step, pieceIndex in puzzle.Order :: { number } do
			addSymbol(row, PALETTE[pieceIndex], tostring(step), step)
		end
	elseif kind == "Colors" then
		for i, colorIndex in puzzle.Target :: { number } do
			addSymbol(row, PALETTE[colorIndex], tostring(i), i)
		end
	else
		for i = 1, n do
			addSymbol(row, world.Theme.AtmosphereColor, "⬇", i)
		end
		local hint = Instance.new("TextLabel")
		hint.LayoutOrder = n + 1
		hint.BackgroundTransparency = 1
		hint.Size = UDim2.fromScale(0.3, 0.8)
		hint.Font = Enum.Font.FredokaOne
		hint.TextScaled = true
		hint.TextColor3 = Color3.fromRGB(60, 50, 40)
		hint.Text = "all at once!"
		hint.Parent = row
	end

	-- vault door state is applied on each client from the player's own save
	spec.Door:SetAttribute("PuzzleWorld", world.Id)
	puzzles[world.Id] = puzzle
end

----------------------------------------------------------------------------------------------------

function PuzzleService:Start()
	Services.WorldService:ForEachWorld(buildPuzzle)
	task.spawn(function()
		while true do
			task.wait(0.25)
			for _, puzzle in puzzles do
				if puzzle.Kind == "Plates" then
					local ok, err = pcall(updatePlates, puzzle)
					if not ok then
						warn("[PuzzleService] " .. tostring(err))
					end
				end
			end
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		states[player] = nil
	end)
	-- re-send per-player puzzle state when a player arrives (e.g. after travel)
	Services.DataService.Loaded:Connect(function(player)
		for _, puzzle in puzzles do
			if puzzle.Kind ~= "Plates" then
				sendState(player, puzzle)
			end
		end
	end)
end

return PuzzleService
