--[[
	Display
	Arrange a Creature Habitat (choose which of your creatures live in each
	slot - a creature lives in one habitat at a time) or choose the artifact an
	Artifact Pedestal shows.
]]

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Content = require(Shared:WaitForChild("Content"))
local CreatureModels = require(Shared:WaitForChild("Models"):WaitForChild("CreatureModels"))

local UI = script.Parent.Parent
local Client = UI.Parent
local State = require(Client:WaitForChild("State"))
local Kit = require(UI:WaitForChild("Kit"))
local Actions = require(UI:WaitForChild("Actions"))
local Theme = Kit.Theme
local C = Theme.Colors

local Panel = { Id = "Display", Title = "Showcase", Icon = "🏆", Size = Vector2.new(820, 540) }

local router
local slotsFrame: Frame
local picker: ScrollingFrame
local hint: TextLabel
local uid: number? = nil
local activeSlot = 1

local function findPlaced()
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

local refresh -- forward

local function setValue(value: string)
	if uid then
		Actions.CallWith({ Quiet = true, Key = "display" }, "SetDisplay", uid, activeSlot, value)
	end
end

local function renderCreatures(placed, building)
	local data = State.Data
	local slots = building.DisplaySlots or 3
	local current = if type(placed.Disp) == "table" then placed.Disp else {}
	hint.Text = "Pick a slot, then a creature. Habitat creatures are just for show - equip creatures in the Atlas to use their traits."
	for slot = 1, slots do
		local id = current[slot] or ""
		local creature = Content.Creature[id]
		local card = Kit.button(slotsFrame, "", { Style = if slot == activeSlot then "Primary" else "Card", Size = UDim2.fromOffset(150, 150), LayoutOrder = slot, OnClick = function()
			activeSlot = slot
			refresh()
		end })
		if creature then
			local view = Kit.viewport(card, CreatureModels.Build(id, { ReducedEffects = true, Starlit = data.Creatures[id] and data.Creatures[id].Starlit }), { Size = UDim2.new(1, -10, 0, 108) })
			view.Position = UDim2.fromOffset(5, 5)
			view.Active = false
			Kit.label(card, creature.Name, { Size = UDim2.new(1, -8, 0, 30), Position = UDim2.fromOffset(4, 116), TextSize = 14, Wrap = true, XAlign = Enum.TextXAlignment.Center })
		else
			Kit.label(card, "Slot " .. slot .. "\n(empty)", { Size = UDim2.fromScale(1, 1), TextSize = 16, Color = C.SubText, XAlign = Enum.TextXAlignment.Center })
		end
	end
	Kit.button(picker, "Empty slot", { Style = "Danger", LayoutOrder = 0, TextSize = 15, OnClick = function()
		setValue("")
	end })
	local ids = {}
	for id in data.Creatures do
		if Content.Creature[id] then
			table.insert(ids, id)
		end
	end
	table.sort(ids, function(a, b)
		return Content.Creature[a].Name < Content.Creature[b].Name
	end)
	for index, id in ids do
		local creature = Content.Creature[id]
		local shown = table.find(current, id) ~= nil
		local button = Kit.button(picker, (if shown then "✔ " else "") .. creature.Name, { Style = "Card", LayoutOrder = index, TextSize = 14, OnClick = function()
			setValue(id)
		end })
		Kit.stroke(button, Content.Rarity.Get(creature.Rarity).Color, 2, 0.3)
	end
	if #ids == 0 then
		Kit.label(picker, "Befriend creatures in the worlds to show them here.", { Size = UDim2.fromOffset(300, 40), TextSize = 15, Color = C.SubText })
	end
end

local function renderArtifact(placed)
	local data = State.Data
	activeSlot = 1
	local current = if type(placed.Disp) == "string" then placed.Disp else ""
	local artifact = Content.Artifact[current]
	hint.Text = "Choose one of the artifacts you discovered to display on this pedestal."
	local card = Kit.card(slotsFrame, { Size = UDim2.fromOffset(320, 150), LayoutOrder = 1 })
	Kit.label(card, if artifact then artifact.Icon else "🏺", { Size = UDim2.new(1, 0, 0, 70), Position = UDim2.fromOffset(0, 8), TextSize = 52, XAlign = Enum.TextXAlignment.Center })
	Kit.label(card, if artifact then artifact.Name else "Nothing displayed", { Size = UDim2.new(1, -16, 0, 26), Position = UDim2.fromOffset(8, 84), TextSize = 17, XAlign = Enum.TextXAlignment.Center })
	if artifact then
		Kit.label(card, artifact.Lore, { Size = UDim2.new(1, -16, 0, 36), Position = UDim2.fromOffset(8, 110), TextSize = 12, Font = Theme.BodyFont, Color = C.SubText, Wrap = true, XAlign = Enum.TextXAlignment.Center })
	end
	Kit.button(picker, "Empty", { Style = "Danger", LayoutOrder = 0, TextSize = 15, OnClick = function()
		setValue("")
	end })
	local index = 0
	for _, world in Content.Worlds do
		for _, entry in world.Artifacts do
			if data.Exploration.Artifacts[entry.Id] then
				index += 1
				Kit.button(picker, (if entry.Id == current then "✔ " else "") .. entry.Icon .. " " .. entry.Name, { Style = "Card", LayoutOrder = index, TextSize = 13, OnClick = function()
					setValue(entry.Id)
				end })
			end
		end
	end
	if index == 0 then
		Kit.label(picker, "Find artifacts hidden in the worlds first.", { Size = UDim2.fromOffset(300, 40), TextSize = 15, Color = C.SubText })
	end
end

function refresh()
	if not slotsFrame then
		return
	end
	Kit.clear(slotsFrame)
	Kit.clear(picker)
	local placed = findPlaced()
	local building = placed and Content.Building[placed.Id]
	if not placed or not building or not building.Display then
		hint.Text = "This building is gone."
		task.defer(function()
			if router and router.IsOpen(Panel.Id) and not findPlaced() then
				router.Close()
			end
		end)
		return
	end
	if building.Display == "Creatures" then
		renderCreatures(placed, building)
	else
		renderArtifact(placed)
	end
end

function Panel:Build(content: Frame, r)
	router = r
	hint = Kit.label(content, "", { Size = UDim2.new(1, 0, 0, 36), TextSize = 14, Color = C.SubText, Wrap = true })
	slotsFrame = Kit.make("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 156), Position = UDim2.fromOffset(0, 40), Parent = content })
	Kit.list(slotsFrame, 10, true, Enum.HorizontalAlignment.Center)
	picker = Kit.scroll(content, { Size = UDim2.new(1, 0, 1, -206), Position = UDim2.fromOffset(0, 206), Grid = Vector2.new(190, 44), Padding = 8 })
	State.Watch({ "Island", "Creatures", "Exploration" }, function()
		if r.IsOpen(Panel.Id) then
			refresh()
		end
	end)
end

function Panel:Open(args)
	if args and type(args.Uid) == "number" then
		if uid ~= args.Uid then
			activeSlot = 1
		end
		uid = args.Uid
	end
	refresh()
end

return Panel
