--[[
	Island
	Build     : the building catalog (production, homes, decor, showcase) with
	            costs, limits and requirements; "Build" enters placement mode.
	Island    : expand your island level by level into a Floating Kingdom and
	            pick a terrain theme.
	Production: every generator with what it has stored; collect them all.
]]

local Workspace = game:GetService("Workspace")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Content = require(Shared:WaitForChild("Content"))
local Format = require(Shared:WaitForChild("Util"):WaitForChild("Format"))
local Formulas = require(Shared:WaitForChild("Logic"):WaitForChild("Formulas"))
local IslandGrid = require(Shared:WaitForChild("Logic"):WaitForChild("IslandGrid"))
local Requirements = require(Shared:WaitForChild("Logic"):WaitForChild("Requirements"))
local Bonuses = require(Shared:WaitForChild("Logic"):WaitForChild("Bonuses"))

local UI = script.Parent.Parent
local Client = UI.Parent
local State = require(Client:WaitForChild("State"))
local Kit = require(UI:WaitForChild("Kit"))
local Actions = require(UI:WaitForChild("Actions"))
local Text = require(UI:WaitForChild("Text"))
local Theme = Kit.Theme
local C = Theme.Colors

local Panel = { Id = "Island", Title = "My Island", Icon = "🏝️", Size = Vector2.new(900, 570) }
Panel.BuildController = nil :: any -- set by the client bootstrap

local list: ScrollingFrame
local header: Frame
local tabs
local tab = "Build"
local category = "Production"

local function controller()
	return Panel.BuildController
end

local function buildingCard(parent: Instance, building, data, order: number)
	local count = IslandGrid.CountOf(data.Island.Buildings, building.Id)
	local reqOk, reqWhy = Requirements.Met(data, building.Requires)
	local card = Kit.card(parent, { LayoutOrder = order })
	if not reqOk then
		card.BackgroundTransparency = 0.35
	end
	Kit.label(card, building.Icon, { Size = UDim2.fromOffset(48, 48), Position = UDim2.fromOffset(8, 8), TextSize = 34, XAlign = Enum.TextXAlignment.Center })
	Kit.label(card, building.Name, { Size = UDim2.new(1, -64, 0, 22), Position = UDim2.fromOffset(60, 8), TextSize = 16 })
	local info = string.format("%dx%d", building.Size, building.Size)
	if building.Limit then
		info ..= string.format(" · %d/%d placed", count, building.Limit)
	end
	if building.Charm then
		info ..= " · +" .. building.Charm .. " charm"
	end
	Kit.label(card, info, { Size = UDim2.new(1, -64, 0, 18), Position = UDim2.fromOffset(60, 30), TextSize = 12, Font = Theme.BodyFont, Color = C.SubText })
	local description = building.Description or ""
	if building.Produces then
		local rate = Formulas.ProductionPerMinute(building, 1, data)
		local what = if building.Produces.Coins then "💰 coins" else Text.ResourceIcon(building.Produces.Resource) .. " " .. Text.ResourceName(building.Produces.Resource)
		description = string.format("Makes %s %s / min (stores %s). %s", Format.Abbreviate(rate), what, Format.Duration((building.CapMinutes or 120) * 60), description)
	end
	Kit.label(card, description, {
		Size = UDim2.new(1, -16, 0, 44),
		Position = UDim2.fromOffset(8, 58),
		TextSize = 12,
		Font = Theme.BodyFont,
		Color = C.SubText,
		Wrap = true,
		YAlign = Enum.TextYAlignment.Top,
	})
	Kit.label(card, Text.Cost(building.Cost, data), { Size = UDim2.new(1, -16, 0, 20), Position = UDim2.new(0, 8, 1, -66), TextSize = 14, Rich = true })
	local limitReached = building.Limit ~= nil and count >= building.Limit
	local afford, why = Requirements.CanAfford(data, building.Cost)
	local text = if not reqOk then "🔒 " .. (reqWhy or "Locked") elseif limitReached then "Limit reached" elseif not afford then (why or "Not enough") else "🔨 Build"
	local button = Kit.button(card, text, {
		Style = "Success",
		Size = UDim2.new(1, -16, 0, 36),
		Position = UDim2.new(0, 8, 1, -42),
		TextSize = 14,
		OnClick = function()
			local build = controller()
			if build then
				build.StartPlacing(building.Id)
			end
		end,
	})
	Kit.setEnabled(button, reqOk and not limitReached and afford)
end

local function renderBuild()
	local data = State.Data
	local info = Content.IslandLevel[data.Island.Level]
	Kit.clear(header)
	Kit.label(header, string.format("🏗️ %d / %d buildings", #data.Island.Buildings, info.MaxBuildings), { Size = UDim2.fromOffset(200, 36), TextSize = 16 })
	local row = Kit.make("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, -360, 0, 36), Position = UDim2.fromOffset(200, 0), Parent = header })
	Kit.list(row, 6, true)
	for index, cat in Content.BuildingConfig.Categories do
		Kit.button(row, cat.Icon .. " " .. cat.Name, {
			Style = if category == cat.Id then "Primary" else "Card",
			Size = UDim2.fromOffset(118, 34),
			TextSize = 14,
			LayoutOrder = index,
			OnClick = function()
				category = cat.Id
				Panel.Refresh()
			end,
		})
	end
	Kit.button(header, "✏️ Edit island", {
		Style = "Secondary",
		Size = UDim2.fromOffset(150, 34),
		Position = UDim2.new(1, -150, 0, 0),
		TextSize = 15,
		OnClick = function()
			local build = controller()
			if build then
				build.StartEditing()
			end
		end,
	})
	local index = 0
	for _, building in Content.Buildings do
		if building.Category == category and (not building.Requires or not building.Requires.Event or Content.IsEventActive(building.Requires.Event) or IslandGrid.CountOf(data.Island.Buildings, building.Id) > 0) then
			index += 1
			buildingCard(list, building, data, index)
		end
	end
end

local function renderIsland()
	local data = State.Data
	Kit.clear(header)
	local level = data.Island.Level
	local info = Content.IslandLevel[level]
	local charm = Bonuses.IslandCharm(data)
	local cfg = Content.BuildingConfig
	Kit.label(header, string.format("🏝️ Level %d · %s  ·  ✨ Charm %d (%s coins)", level, info.Title, charm, Format.Bonus(math.min(charm * cfg.CharmBonusPerPoint, cfg.CharmBonusMax))), { Size = UDim2.new(1, 0, 0, 36), TextSize = 17 })

	local nextInfo = Content.IslandLevel[level + 1]
	local card = Kit.card(list, { Size = UDim2.new(1, -6, 0, 150), LayoutOrder = 1, Stroke = C.Success })
	if nextInfo then
		Kit.label(card, string.format("Expand to level %d: %s", level + 1, nextInfo.Title), { Size = UDim2.new(1, -24, 0, 28), Position = UDim2.fromOffset(12, 10), TextSize = 21 })
		Kit.label(card, string.format("Island radius %d → %d cells  ·  room for %d → %d buildings", info.Radius, nextInfo.Radius, info.MaxBuildings, nextInfo.MaxBuildings), {
			Size = UDim2.new(1, -24, 0, 20), Position = UDim2.fromOffset(12, 42), TextSize = 14, Font = Theme.BodyFont, Color = C.SubText,
		})
		Kit.label(card, "Cost: " .. Text.Cost(nextInfo.Cost, data), { Size = UDim2.new(1, -24, 0, 24), Position = UDim2.fromOffset(12, 66), TextSize = 16, Rich = true })
		local reqOk, reqWhy = Requirements.Met(data, nextInfo.Requires)
		local afford, why = Requirements.CanAfford(data, nextInfo.Cost)
		local button = Kit.button(card, if not reqOk then "🔒 " .. (reqWhy or "") elseif not afford then (why or "") else "🌱 Expand island", {
			Style = "Success",
			Size = UDim2.fromOffset(340, 40),
			Position = UDim2.new(0, 12, 1, -50),
			TextSize = 16,
			OnClick = function()
				Actions.CallWith({ Key = "expand" }, "ExpandIsland")
			end,
		})
		Kit.setEnabled(button, reqOk and afford)
	else
		Kit.label(card, "👑 Your island is a Floating Kingdom - the largest island in the sky!", { Size = UDim2.new(1, -24, 1, -20), Position = UDim2.fromOffset(12, 10), TextSize = 20, Wrap = true, Color = C.Gold })
	end

	Kit.label(list, "Terrain themes", { Size = UDim2.new(1, -6, 0, 28), TextSize = 19, LayoutOrder = 2 })
	local themes = Kit.make("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, -6, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = 3, Parent = list })
	Kit.grid(themes, Vector2.new(200, 92), 8)
	for index, theme in Content.IslandThemes do
		local owned = data.Cosmetics.Themes[theme.Id] == true
		local reqOk, reqWhy = Requirements.Met(data, theme.Requires)
		local available = owned or reqOk
		local active = data.Island.Theme == theme.Id
		local themeCard = Kit.card(themes, { LayoutOrder = index, Stroke = if active then C.Gold else nil })
		Kit.label(themeCard, theme.Icon .. " " .. theme.Name, { Size = UDim2.new(1, -16, 0, 26), Position = UDim2.fromOffset(8, 6), TextSize = 17 })
		if active then
			Kit.label(themeCard, "✔ In use", { Size = UDim2.new(1, -16, 0, 36), Position = UDim2.new(0, 8, 1, -44), TextSize = 16, Color = C.Gold })
		else
			local button = Kit.button(themeCard, if available then "Use" else "🔒 " .. (reqWhy or ""), {
				Style = "Primary",
				Size = UDim2.new(1, -16, 0, 34),
				Position = UDim2.new(0, 8, 1, -42),
				TextSize = 13,
				OnClick = function()
					Actions.CallWith({ Key = "theme" }, "SetIslandTheme", theme.Id)
				end,
			})
			Kit.setEnabled(button, available)
		end
	end
end

local function renderProduction()
	local data = State.Data
	Kit.clear(header)
	local bonus = State.Bonus()
	local productionBonus = if bonus then bonus.Production else 0
	local now = Workspace:GetServerTimeNow()
	local generators = {}
	for _, placed in data.Island.Buildings do
		local building = Content.Building[placed.Id]
		if building and building.Produces then
			table.insert(generators, { Placed = placed, Building = building })
		end
	end
	Kit.label(header, string.format("⚙️ %d generators  ·  production bonus %s", #generators, Format.Bonus(productionBonus)), { Size = UDim2.new(1, -200, 0, 36), TextSize = 16 })
	local collect = Kit.button(header, "📦 Collect all", {
		Style = "Gold",
		Size = UDim2.fromOffset(180, 34),
		Position = UDim2.new(1, -180, 0, 0),
		OnClick = function()
			Actions.CallWith({ Key = "collect" }, "CollectAll")
		end,
	})
	Kit.setEnabled(collect, #generators > 0)
	if #generators == 0 then
		Kit.label(list, "No generators yet. Build a Cotton Farm or Berry Garden (Build → Production) - they keep producing even while you are offline, up to their storage limit.", {
			Size = UDim2.new(1, -20, 0, 70), TextSize = 16, Wrap = true, Color = C.SubText,
		})
		return
	end
	for index, entry in generators do
		local placed, building = entry.Placed, entry.Building
		local stored, rate, cap = Formulas.StoredProduction(building, placed, data, productionBonus, now)
		local what = if building.Produces.Coins then "💰" else Text.ResourceIcon(building.Produces.Resource)
		local row = Kit.row(list, building.Icon, string.format("%s  ·  Lv %d", building.Name, placed.Lv or 1), string.format("%s %s / min", what, Format.Abbreviate(rate)), { LayoutOrder = index, Height = 70 })
		local bar = Kit.progress(row, { Size = UDim2.fromOffset(200, 18), Position = UDim2.new(1, -340, 0.5, -9), Color = if stored >= cap - 0.001 then C.Warning else C.Success })
		bar:Set(stored / math.max(cap, 1), string.format("%s %s / %s", what, Format.Abbreviate(math.floor(stored)), Format.Abbreviate(math.floor(cap))))
		Kit.button(row, "Manage", {
			Style = "Secondary",
			Size = UDim2.fromOffset(110, 36),
			Position = UDim2.new(1, -124, 0.5, -18),
			TextSize = 15,
			OnClick = function()
				local build = controller()
				if build then
					build.StartEditing(placed.Uid)
				end
			end,
		})
	end
end

-- the build catalog is a grid, the other tabs are lists: both layouts exist and are swapped
local gridLayout: UIGridLayout
local listLayout: UIListLayout

function Panel.Refresh()
	if not State.Data or not list then
		return
	end
	Kit.clear(list)
	gridLayout.Parent = if tab == "Build" then list else nil
	listLayout.Parent = if tab == "Build" then nil else list
	if tab == "Build" then
		renderBuild()
	elseif tab == "Island" then
		renderIsland()
	else
		renderProduction()
	end
end

function Panel:Build(content: Frame, router)
	tabs = Kit.tabs(content, {
		{ Id = "Build", Text = "🔨 Build" },
		{ Id = "Island", Text = "🏝️ Island" },
		{ Id = "Production", Text = "⚙️ Production" },
	}, function(id)
		tab = id
		Panel.Refresh()
	end, { TabWidth = 150 })
	header = Kit.make("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 36), Position = UDim2.fromOffset(0, 46), Parent = content })
	list = Kit.scroll(content, { Size = UDim2.new(1, 0, 1, -90), Position = UDim2.fromOffset(0, 90), Padding = 8 })
	listLayout = list:FindFirstChildOfClass("UIListLayout") :: UIListLayout
	gridLayout = Kit.grid(list, Vector2.new(276, 176), 8)
	gridLayout.Parent = nil
	State.Watch({ "Island", "Coins", "Crystals", "Resources", "Worlds", "Cosmetics", "Ascension", "Upgrades" }, function()
		if router.IsOpen(Panel.Id) then
			Panel.Refresh()
		end
	end)
	task.spawn(function()
		while true do
			task.wait(5)
			if router.IsOpen(Panel.Id) and tab == "Production" then
				Panel.Refresh()
			end
		end
	end)
end

function Panel:Open(args)
	if args and args.Tab then
		tab = args.Tab
	end
	tabs:Select(tab)
end

return Panel
