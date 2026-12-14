--[[
	HudController
	The always-visible HUD: level & XP, coins / crystals / Aether Stars,
	current location with a Home button, active boosts, the server goal,
	the tracked quest and the menu buttons (with shortcut keys on PC).
	Red dots on menu buttons only appear when something is really claimable.
]]

local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Content = require(Shared:WaitForChild("Content"))
local Format = require(Shared:WaitForChild("Util"):WaitForChild("Format"))
local Formulas = require(Shared:WaitForChild("Logic"):WaitForChild("Formulas"))
local QuestLogic = require(Shared:WaitForChild("Logic"):WaitForChild("QuestLogic"))

local Client = script.Parent.Parent
local State = require(Client:WaitForChild("State"))
local UI = Client:WaitForChild("UI")
local Kit = require(UI:WaitForChild("Kit"))
local Router = require(UI:WaitForChild("Router"))
local Actions = require(UI:WaitForChild("Actions"))
local Theme = Kit.Theme
local C = Theme.Colors

local HudController = {}
local player = Players.LocalPlayer

local MENU = {
	{ Id = "Inventory", Icon = "🎒", Text = "Bag", Key = Enum.KeyCode.B },
	{ Id = "Creatures", Icon = "🐾", Text = "Creatures", Key = Enum.KeyCode.C },
	{ Id = "Quests", Icon = "📜", Text = "Quests", Key = Enum.KeyCode.J },
	{ Id = "Worlds", Icon = "🌍", Text = "Worlds", Key = Enum.KeyCode.M },
	{ Id = "Upgrades", Icon = "⚒️", Text = "Upgrades", Key = Enum.KeyCode.U },
	{ Id = "Island", Icon = "🏝️", Text = "Island", Key = Enum.KeyCode.N },
	{ Id = "Social", Icon = "👥", Text = "Players", Key = Enum.KeyCode.P },
	{ Id = "Community", Icon = "🤝", Text = "Community" },
	{ Id = "Achievements", Icon = "🏆", Text = "Goals" },
	{ Id = "Ascension", Icon = "🌟", Text = "Ascend" },
	{ Id = "Settings", Icon = "⚙️", Text = "Settings" },
}

local ui = {} :: any
local displayedCoins = 0
local menuButtons: { [string]: TextButton } = {}

----------------------------------------------------------------------------------------------------
-- Builders
----------------------------------------------------------------------------------------------------

local function pill(parent: Instance, icon: string, color: Color3, order: number): TextLabel
	local frame = Kit.card(parent, { Size = UDim2.fromOffset(150, 40), Color = C.PanelDark, Transparency = 0.15, LayoutOrder = order })
	Kit.stroke(frame, color, 2, 0.3)
	Kit.label(frame, icon, { Size = UDim2.fromOffset(34, 40), Position = UDim2.fromOffset(6, 0), TextSize = 24, XAlign = Enum.TextXAlignment.Center })
	return Kit.label(frame, "0", { Size = UDim2.new(1, -48, 1, 0), Position = UDim2.fromOffset(42, 0), TextSize = 22, Color = color, Stroke = true })
end

local function buildTopLeft(hud: Frame)
	local card = Kit.card(hud, { Size = UDim2.fromOffset(300, 66), Position = UDim2.fromOffset(12, 10), Color = C.PanelDark, Transparency = 0.15 })
	Kit.stroke(card, C.XP, 2, 0.4)
	local badge = Kit.make("Frame", { BackgroundColor3 = C.Primary, Size = UDim2.fromOffset(52, 52), Position = UDim2.fromOffset(7, 7), Parent = card })
	Kit.corner(badge, 26)
	Kit.stroke(badge, Color3.new(1, 1, 1), 2, 0.3)
	ui.Level = Kit.label(badge, "1", { Size = UDim2.fromScale(1, 1), TextSize = 26, XAlign = Enum.TextXAlignment.Center, Stroke = true })
	ui.Name = Kit.label(card, player.DisplayName, { Size = UDim2.new(1, -78, 0, 22), Position = UDim2.fromOffset(68, 6), TextSize = 18 })
	ui.XP = Kit.progress(card, { Size = UDim2.new(1, -80, 0, 20), Position = UDim2.fromOffset(68, 34), Color = C.XP })
end

local function buildTopCenter(hud: Frame)
	local bar = Kit.make("Frame", {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 10),
		Size = UDim2.fromOffset(500, 40),
		BackgroundTransparency = 1,
		Parent = hud,
	})
	Kit.list(bar, 8, true, Enum.HorizontalAlignment.Center)
	ui.Coins = pill(bar, "💰", C.Gold, 1)
	ui.Crystals = pill(bar, "💎", C.Crystal, 2)
	ui.Stars = pill(bar, "🌟", C.Star, 3)
	ui.StarsFrame = ui.Stars.Parent

	local location = Kit.make("Frame", {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 56),
		Size = UDim2.fromOffset(460, 34),
		BackgroundTransparency = 1,
		Parent = hud,
	})
	Kit.list(location, 8, true, Enum.HorizontalAlignment.Center, Enum.VerticalAlignment.Center)
	ui.Location = Kit.label(location, "", { AutoX = true, Size = UDim2.fromOffset(0, 30), TextSize = 20, Stroke = true, LayoutOrder = 1 })
	ui.Home = Kit.button(location, "🏠 Home", {
		Style = "Success",
		Size = UDim2.fromOffset(96, 30),
		TextSize = 16,
		LayoutOrder = 2,
		OnClick = function()
			Actions.CallWith({ Quiet = true }, "Travel", "home")
		end,
	})
end

local function buildTopRight(hud: Frame)
	local frame = Kit.make("Frame", {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -12, 0, 10),
		Size = UDim2.fromOffset(300, 80),
		BackgroundTransparency = 1,
		Parent = hud,
	})
	Kit.list(frame, 6, false, Enum.HorizontalAlignment.Right)
	local goal = Kit.card(frame, { Size = UDim2.fromOffset(300, 46), Color = C.PanelDark, Transparency = 0.15, LayoutOrder = 1 })
	Kit.label(goal, "✨ Server goal: harvest together", { Size = UDim2.new(1, -16, 0, 18), Position = UDim2.fromOffset(8, 3), TextSize = 14, Color = C.SubText })
	ui.Goal = Kit.progress(goal, { Size = UDim2.new(1, -16, 0, 16), Position = UDim2.fromOffset(8, 24), Color = Color3.fromRGB(150, 220, 255), TextSize = 12 })
	ui.Boosts = Kit.make("Frame", { BackgroundTransparency = 1, Size = UDim2.fromOffset(300, 26), LayoutOrder = 2, Parent = frame })
	Kit.list(ui.Boosts, 4, true, Enum.HorizontalAlignment.Right)
end

local function buildTracker(hud: Frame)
	local card = Kit.card(hud, {
		Size = UDim2.fromOffset(300, 0),
		AutoY = true,
		Position = UDim2.new(0, 12, 0, 150),
		Color = C.PanelDark,
		Transparency = 0.2,
	})
	Kit.padding(card, 10)
	Kit.list(card, 4)
	ui.Tracker = card
	ui.TrackerTitle = Kit.label(card, "", { AutoY = true, TextSize = 18, Color = C.Gold, LayoutOrder = 1 })
	ui.TrackerBody = Kit.make("Frame", { BackgroundTransparency = 1, AutomaticSize = Enum.AutomaticSize.Y, Size = UDim2.new(1, 0, 0, 0), LayoutOrder = 2, Parent = card })
	Kit.list(ui.TrackerBody, 2)
	ui.TrackerClaim = Kit.button(card, "🎁 Claim reward", {
		Style = "Gold",
		Size = UDim2.new(1, 0, 0, 34),
		LayoutOrder = 3,
		OnClick = function()
			local questId = ui.TrackerQuest
			if questId then
				Actions.Call("ClaimQuest", questId)
			end
		end,
	})
	ui.TrackerMissions = Kit.button(card, "", {
		Style = "Card",
		Size = UDim2.new(1, 0, 0, 30),
		TextSize = 15,
		LayoutOrder = 4,
		OnClick = function()
			Router.Open("Quests", { Tab = "Daily" })
		end,
	})
end

local function buildMenu(hud: Frame)
	local touch = Router.IsTouch()
	local frame = Kit.make("Frame", {
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -12, 0.5, 10),
		Size = UDim2.fromOffset(2 * 68 + 6, 6 * 68),
		BackgroundTransparency = 1,
		Parent = hud,
	})
	Kit.grid(frame, Vector2.new(68, 62), 6)
	for index, item in MENU do
		local button = Kit.button(frame, "", { Style = "Card", Size = UDim2.fromOffset(68, 62), LayoutOrder = index, OnClick = function()
			Router.Toggle(item.Id)
		end })
		button.BackgroundTransparency = 0.1
		Kit.label(button, item.Icon, { Size = UDim2.new(1, 0, 0, 34), Position = UDim2.fromOffset(0, 4), TextSize = 26, XAlign = Enum.TextXAlignment.Center })
		local keyText = if item.Key and not touch then " [" .. item.Key.Name .. "]" else ""
		Kit.label(button, item.Text .. keyText, { Size = UDim2.new(1, -4, 0, 18), Position = UDim2.fromOffset(2, 40), TextSize = 12, XAlign = Enum.TextXAlignment.Center, Color = C.SubText })
		local dot = Kit.make("Frame", { Name = "Dot", BackgroundColor3 = C.Danger, Size = UDim2.fromOffset(14, 14), Position = UDim2.new(1, -16, 0, 2), Visible = false, Parent = button })
		Kit.corner(dot, 7)
		menuButtons[item.Id] = button
	end
	UserInputService.InputBegan:Connect(function(input, processed)
		if processed or UserInputService:GetFocusedTextBox() then
			return
		end
		for _, item in MENU do
			if item.Key and input.KeyCode == item.Key then
				Router.Toggle(item.Id)
			end
		end
	end)
end

----------------------------------------------------------------------------------------------------
-- Updates
----------------------------------------------------------------------------------------------------

local function setDot(id: string, visible: boolean)
	local button = menuButtons[id]
	local dot = button and button:FindFirstChild("Dot")
	if dot then
		(dot :: Frame).Visible = visible
	end
end

local function updateStats()
	local data = State.Data
	ui.Level.Text = tostring(data.Level)
	if data.Level >= Formulas.MaxLevel then
		ui.XP:Set(1, "Max level")
	else
		local need = Formulas.XPToNext(data.Level)
		ui.XP:Set(data.XP / need, string.format("%s / %s XP", Format.Abbreviate(data.XP), Format.Abbreviate(need)))
	end
	ui.Crystals.Text = Format.Abbreviate(data.Crystals)
	ui.Stars.Text = Format.Abbreviate(data.Ascension.Stars)
	ui.StarsFrame.Visible = data.Ascension.Rank > 0 or data.Ascension.Stars > 0
end

local function updateLocation()
	local world = player:GetAttribute("World")
	local text
	local atHome = false
	if world == "island" then
		local owner = player:GetAttribute("IslandOwner")
		if owner == player.UserId then
			text = "🏠 My Island"
			atHome = true
		else
			local other = owner and Players:GetPlayerByUserId(owner)
			text = "🏝️ " .. (if other then other.DisplayName .. "'s Island" else "A player island")
		end
	elseif type(world) == "string" and Content.World[world] then
		local info = Content.World[world]
		text = info.Icon .. " " .. info.Name
	else
		text = "☁️ Open sky"
	end
	ui.Location.Text = text
	ui.Home.Visible = not atHome
end

local function questReady(data): (boolean, boolean)
	local questsReady = false
	for questId, entry in data.Quests.Active do
		local quest = Content.Quest[questId]
		if quest and QuestLogic.IsComplete(quest.Objectives, entry.P, data) then
			questsReady = true
		end
	end
	local missionsReady = false
	for _, container in { data.Quests.Daily, data.Quests.Weekly } do
		for _, mission in container.List do
			if not mission.Claimed and mission.P >= mission.Objective.Amount then
				missionsReady = true
			end
		end
	end
	return questsReady, missionsReady
end

local function updateTracker()
	local data = State.Data
	local questId = data.Quests.Tracked
	if questId == "" or not data.Quests.Active[questId] then
		questId = nil
		for _, quest in Content.Quests do
			if quest.Kind == "Main" and data.Quests.Active[quest.Id] then
				questId = quest.Id
				break
			end
		end
	end
	ui.TrackerQuest = questId
	Kit.clear(ui.TrackerBody)
	if questId then
		local quest = Content.Quest[questId]
		local entry = data.Quests.Active[questId]
		ui.TrackerTitle.Text = "📜 " .. quest.Title
		for i, objective in quest.Objectives do
			local progress = QuestLogic.ObjectiveProgress(objective, entry.P[i], data)
			local done = progress >= objective.Amount
			Kit.label(ui.TrackerBody, string.format("%s %s  %s/%s", if done then "✅" else "•", QuestLogic.Describe(objective), Format.Abbreviate(progress), Format.Abbreviate(objective.Amount)), {
				AutoY = true,
				TextSize = 15,
				Font = Theme.BoldFont,
				Color = if done then C.Success else C.Text,
				LayoutOrder = i,
			})
		end
		ui.TrackerClaim.Visible = QuestLogic.IsComplete(quest.Objectives, entry.P, data)
	else
		ui.TrackerTitle.Text = "📜 No story quest right now"
		ui.TrackerClaim.Visible = false
	end
	local done, total = 0, #data.Quests.Daily.List
	for _, mission in data.Quests.Daily.List do
		if mission.P >= mission.Objective.Amount then
			done += 1
		end
	end
	ui.TrackerMissions.Text = string.format("📅 Daily missions %d/%d", done, total)
	local questsReady, missionsReady = questReady(data)
	setDot("Quests", questsReady or missionsReady)
end

local function updateBoosts()
	local data = State.Data
	Kit.clear(ui.Boosts)
	local now = Workspace:GetServerTimeNow()
	local function chip(text: string, color: Color3)
		local frame = Kit.card(ui.Boosts, { Size = UDim2.fromOffset(0, 24), Color = C.PanelDark, Transparency = 0.15 })
		frame.AutomaticSize = Enum.AutomaticSize.X
		Kit.stroke(frame, color, 1.5, 0.3)
		Kit.padding(frame, 0, 8)
		Kit.label(frame, text, { AutoX = true, Size = UDim2.fromOffset(0, 24), TextSize = 13, Color = color })
	end
	for _, boost in data.Boosts do
		if boost.Expires > now then
			chip(string.format("⚡ +%d%% %s %s", math.floor(boost.Value * 100 + 0.5), boost.Stat, Format.Duration(boost.Expires - now)), C.Warning)
		end
	end
	for _, boost in State.ServerBoosts() do
		chip(string.format("✨ +%d%% %s %s", math.floor(boost.Value * 100 + 0.5), boost.Stat, Format.Duration(boost.Expires - now)), Color3.fromRGB(160, 230, 255))
	end
end

local function updateGoal()
	local goal = State.ServerState.ServerGoal
	if goal then
		if goal.BlessingUntil and goal.BlessingUntil > os.time() then
			ui.Goal:Set(1, "Sky Blessing active!")
		else
			ui.Goal:Set(goal.Progress / math.max(goal.Goal, 1), string.format("%s / %s harvests → %s", Format.Abbreviate(goal.Progress), Format.Abbreviate(goal.Goal), goal.Name))
		end
	end
end

local function updateDots()
	local data = State.Data
	-- achievements and the event shop are automatic / optional, so only real claims light up
	local canAscend = false
	local req = Formulas.AscensionRequirement(data.Ascension.Rank)
	if data.Level >= req.Level and (not req.World or data.Worlds[req.World]) then
		canAscend = true
	end
	setDot("Ascension", canAscend)
	local readyWorld = false
	for _, world in Content.StoryWorlds do
		local unlock = world.Unlock or {}
		if not data.Worlds[world.Id] and data.Level >= (unlock.Level or 1) and (not unlock.Quest or data.Quests.Done[unlock.Quest]) and data.Coins >= (unlock.Coins or 0) then
			readyWorld = true
		end
	end
	setDot("Worlds", readyWorld)
end

function HudController.SetDot(id: string, visible: boolean)
	setDot(id, visible)
end

function HudController.Init()
	local hud = Router.Layers.Hud
	buildTopLeft(hud)
	buildTopCenter(hud)
	buildTopRight(hud)
	buildTracker(hud)
	buildMenu(hud)
	-- hide the HUD clutter while a big panel is open on small screens
	Router.OpenChanged:Connect(function(id)
		local small = Router.Scale and Router.Scale.Scale < 0.75
		ui.Tracker.Visible = not (small and id ~= nil)
	end)
end

function HudController.Start()
	State.Watch({ "Level", "XP", "Crystals", "Ascension" }, updateStats)
	State.Watch({ "Quests", "Level", "Island", "ToolTier", "Discovered", "Worlds" }, updateTracker)
	State.Watch({ "Boosts" }, updateBoosts)
	State.Watch({ "Level", "Worlds", "Coins", "Quests", "Ascension" }, updateDots)
	State.ServerStateChanged:Connect(function()
		updateGoal()
		updateBoosts()
	end)
	player:GetAttributeChangedSignal("World"):Connect(updateLocation)
	player:GetAttributeChangedSignal("IslandOwner"):Connect(updateLocation)
	updateLocation()

	-- animated coin counter
	task.spawn(function()
		while true do
			local data = State.Data
			if data then
				local target = data.Coins
				if displayedCoins ~= target then
					local diff = target - displayedCoins
					if math.abs(diff) < 1 then
						displayedCoins = target
					else
						displayedCoins += diff * 0.25
					end
					ui.Coins.Text = Format.Abbreviate(math.floor(displayedCoins + 0.5))
				end
			end
			task.wait(0.05)
		end
	end)
	-- boost timers
	task.spawn(function()
		while true do
			task.wait(1)
			if State.Data then
				updateBoosts()
			end
		end
	end)
end

return HudController
