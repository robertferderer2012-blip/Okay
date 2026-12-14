--[[
	Worlds
	Every region with its requirements (shown as a checklist, so it is always
	clear what to do next), its mechanics, resources, creatures and how much
	of it you have explored. Unlock and travel from here or through the gates.
]]

local Players = game:GetService("Players")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Content = require(Shared:WaitForChild("Content"))
local Format = require(Shared:WaitForChild("Util"):WaitForChild("Format"))

local UI = script.Parent.Parent
local Client = UI.Parent
local State = require(Client:WaitForChild("State"))
local Kit = require(UI:WaitForChild("Kit"))
local Actions = require(UI:WaitForChild("Actions"))
local Theme = Kit.Theme
local C = Theme.Colors

local Panel = { Id = "Worlds", Title = "Worlds", Icon = "🌍", Size = Vector2.new(920, 560) }

local MECHANICS = {
	BouncePads = "🍄 Bounce pads launch you across the sky",
	IceLakes = "🧊 Slippery ice lakes",
	Gusts = "🌬️ Wind gusts push you around (Wind Dash helps)",
	LavaPools = "🔥 Lava pools hurt - Ember Ward protects you",
	Geysers = "♨️ Geysers blast you upward",
	Crumbling = "🪨 Old platforms crumble under your feet",
	HiddenPlatforms = "👁️ Hidden paths - Shadow Sight reveals them",
	LowGravity = "🌙 Low gravity - jump higher, fall slower",
	WishFountain = "⛲ A wish fountain grants one gift per day",
	Darkness = "🌑 Deep darkness - your lantern lights the way",
}

local player = Players.LocalPlayer
local router
local listFrame: ScrollingFrame
local details: Frame
local selected = "green"

local function visibleWorlds()
	local worlds = {}
	for _, world in Content.Worlds do
		if not world.Event or Content.IsEventActive(world.Event) then
			table.insert(worlds, world)
		end
	end
	table.sort(worlds, function(a, b)
		if (a.Event ~= nil) ~= (b.Event ~= nil) then
			return a.Event ~= nil -- events first while running
		end
		return a.Order < b.Order
	end)
	return worlds
end

local function requirementChecks(world, data)
	local checks = {}
	local unlock = world.Unlock or {}
	if unlock.Level and unlock.Level > 1 then
		table.insert(checks, { Text = "Reach level " .. unlock.Level, Ok = data.Level >= unlock.Level })
	end
	if unlock.Quest then
		local quest = Content.Quest[unlock.Quest]
		table.insert(checks, { Text = "Story: " .. (quest and quest.Title or unlock.Quest), Ok = data.Quests.Done[unlock.Quest] == true })
	end
	if (unlock.Coins or 0) > 0 then
		table.insert(checks, { Text = "💰 " .. Format.Abbreviate(unlock.Coins) .. " coins (paid on unlock)", Ok = data.Coins >= unlock.Coins })
	end
	return checks
end

local function canUnlock(world, data): boolean
	if data.Worlds[world.Id] or world.Event then
		return false
	end
	for _, check in requirementChecks(world, data) do
		if not check.Ok then
			return false
		end
	end
	return true
end

-- Used by the HUD red dot
function Panel.AnyUnlockable(data): boolean
	for _, world in Content.StoryWorlds do
		if canUnlock(world, data) then
			return true
		end
	end
	return false
end

local refresh -- forward

local function renderList()
	Kit.clear(listFrame)
	local data = State.Data
	for index, world in visibleWorlds() do
		local unlocked = world.Event ~= nil or data.Worlds[world.Id] == true
		local here = player:GetAttribute("World") == world.Id
		local button = Kit.button(listFrame, "", {
			Style = if selected == world.Id then "Primary" else "Card",
			Size = UDim2.new(1, -6, 0, 62),
			LayoutOrder = index,
			OnClick = function()
				selected = world.Id
				refresh()
			end,
		})
		Kit.label(button, world.Icon, { Size = UDim2.fromOffset(46, 62), Position = UDim2.fromOffset(6, 0), TextSize = 30, XAlign = Enum.TextXAlignment.Center })
		Kit.label(button, world.Name, { Size = UDim2.new(1, -64, 0, 24), Position = UDim2.fromOffset(56, 8), TextSize = 17 })
		local status
		if world.Event then
			status = "🎉 Seasonal event - open to all"
		elseif here then
			status = "📍 You are here"
		elseif unlocked then
			local total = Content.ExplorationTotal(world.Id)
			status = string.format("Explored %d / %d", Content.ExplorationFound(world.Id, data), total)
		elseif canUnlock(world, data) then
			status = "✨ Ready to unlock!"
		else
			status = "🔒 Locked"
		end
		Kit.label(button, status, { Size = UDim2.new(1, -64, 0, 20), Position = UDim2.fromOffset(56, 34), TextSize = 13, Font = Theme.BodyFont, Color = C.SubText })
		if not unlocked and not canUnlock(world, data) then
			button.BackgroundTransparency = 0.35
		end
	end
end

local function renderDetails()
	Kit.clear(details)
	local data = State.Data
	local world = Content.World[selected]
	if not world then
		return
	end
	local unlocked = world.Event ~= nil or data.Worlds[world.Id] == true
	local scroll = Kit.scroll(details, { Size = UDim2.new(1, -16, 1, -72), Position = UDim2.fromOffset(8, 8), Padding = 6 })
	local order = 0
	local function line(text: string, size: number?, color: Color3?, font: Enum.Font?)
		order += 1
		return Kit.label(scroll, text, { Size = UDim2.new(1, -8, 0, 0), AutoY = true, TextSize = size or 15, Color = color, Font = font, LayoutOrder = order, Rich = true })
	end
	line(world.Icon .. " " .. world.Name, 26)
	line(world.Subtitle or "", 15, C.Gold)
	line(world.Description or "", 14, C.SubText, Theme.BodyFont)

	if not unlocked then
		line("Requirements", 17)
		for _, check in requirementChecks(world, data) do
			line((if check.Ok then "✅ " else "❌ ") .. check.Text, 14, if check.Ok then C.Success else C.Text, Theme.BodyFont)
		end
	else
		local total = Content.ExplorationTotal(world.Id)
		local found = Content.ExplorationFound(world.Id, data)
		order += 1
		local holder = Kit.make("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, -8, 0, 22), LayoutOrder = order, Parent = scroll })
		local bar = Kit.progress(holder, { Size = UDim2.fromScale(1, 1), Color = C.Success })
		bar:Set(found / math.max(total, 1), string.format("🧭 Explored %d / %d (landmarks, chests, artifacts, puzzle)", found, total))
	end

	if #world.Mechanics > 0 then
		line("What to expect", 17)
		for _, mechanic in world.Mechanics do
			line(MECHANICS[mechanic] or mechanic, 14, C.SubText, Theme.BodyFont)
		end
	end

	local resources = {}
	for _, resource in Content.ResourcesByWorld[world.Id] or {} do
		local tool = Content.Tool[resource.Tier]
		local locked = data.ToolTier < resource.Tier
		table.insert(resources, resource.Icon .. " " .. resource.Name .. (if locked and tool then " (" .. tool.Name .. ")" else ""))
	end
	if #resources > 0 then
		line("Resources", 17)
		line(table.concat(resources, "   "), 14, C.SubText, Theme.BodyFont)
	end

	local creatures = Content.CreaturesByWorld[world.Id] or {}
	if #creatures > 0 then
		local met = 0
		for _, creature in creatures do
			if data.Discovered[creature.Id] then
				met += 1
			end
		end
		line(string.format("Creatures: %d / %d discovered", met, #creatures), 17)
	end
	if data.Ascension.Rank > 0 and data.Ascension.Trials[world.Id] then
		line("🏅 Sky Trial best: " .. data.Ascension.Trials[world.Id], 15, C.Gold)
	end

	local buttons = Kit.make("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, -16, 0, 46), Position = UDim2.new(0, 8, 1, -56), Parent = details })
	Kit.list(buttons, 8, true, Enum.HorizontalAlignment.Right)
	if unlocked then
		if Content.CreaturesByWorld[world.Id] then
			Kit.button(buttons, "🐾 Creatures", { Style = "Secondary", Size = UDim2.fromOffset(150, 44), OnClick = function()
				router.Open("Creatures", { World = world.Id })
			end })
		end
		local here = player:GetAttribute("World") == world.Id
		local travel = Kit.button(buttons, if here then "📍 You are here" else "✈️ Travel", { Style = "Success", Size = UDim2.fromOffset(170, 44), OnClick = function()
			local ok = Actions.CallWith({ Quiet = true, Key = "travel" }, "Travel", world.Id)
			if ok then
				router.Close()
			end
		end })
		Kit.setEnabled(travel, not here)
	else
		local ready = canUnlock(world, data)
		local unlock = Kit.button(buttons, if ready then "🔓 Unlock for 💰 " .. Format.Abbreviate((world.Unlock and world.Unlock.Coins) or 0) else "🔒 Not yet", {
			Style = "Gold",
			Size = UDim2.fromOffset(240, 44),
			OnClick = function()
				Actions.CallWith({ Key = "unlock" }, "UnlockWorld", world.Id)
			end,
		})
		Kit.setEnabled(unlock, ready)
	end
end

function refresh()
	if not State.Data or not listFrame then
		return
	end
	renderList()
	renderDetails()
end

function Panel:Build(content: Frame, r)
	router = r
	listFrame = Kit.scroll(content, { Size = UDim2.new(0, 300, 1, 0), Padding = 6 })
	details = Kit.card(content, { Size = UDim2.new(1, -312, 1, 0), Position = UDim2.fromOffset(312, 0), Color = C.PanelDark })
	State.Watch({ "Worlds", "Level", "Coins", "Quests", "Exploration", "ToolTier", "Discovered" }, function()
		if router.IsOpen(Panel.Id) then
			refresh()
		end
	end)
	player:GetAttributeChangedSignal("World"):Connect(function()
		if router.IsOpen(Panel.Id) then
			refresh()
		end
	end)
end

function Panel:Open(args)
	if args and args.Focus and Content.World[args.Focus] then
		selected = args.Focus
	else
		local here = player:GetAttribute("World")
		if type(here) == "string" and Content.World[here] then
			selected = here
		end
	end
	refresh()
end

return Panel
