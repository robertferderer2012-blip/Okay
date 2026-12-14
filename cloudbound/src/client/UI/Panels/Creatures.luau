--[[
	Creatures (Sky Atlas + team)
	Every creature of every world, with exactly how to find it (no hidden
	odds - creatures are found by exploring, never bought). Undiscovered ones
	show as silhouettes with their hint. Select one to see its offering, trait,
	bond and to equip / favorite it (favorites are locked from trading).
]]

local Workspace = game:GetService("Workspace")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Content = require(Shared:WaitForChild("Content"))
local Format = require(Shared:WaitForChild("Util"):WaitForChild("Format"))
local Formulas = require(Shared:WaitForChild("Logic"):WaitForChild("Formulas"))
local Bonuses = require(Shared:WaitForChild("Logic"):WaitForChild("Bonuses"))
local CreatureModels = require(Shared:WaitForChild("Models"):WaitForChild("CreatureModels"))

local UI = script.Parent.Parent
local Client = UI.Parent
local State = require(Client:WaitForChild("State"))
local Kit = require(UI:WaitForChild("Kit"))
local Actions = require(UI:WaitForChild("Actions"))
local Text = require(UI:WaitForChild("Text"))
local Theme = Kit.Theme
local C = Theme.Colors

local Panel = { Id = "Creatures", Title = "Sky Atlas", Icon = "🐾", Size = Vector2.new(950, 570) }

local router
local team: Frame
local teamTitle: TextLabel
local grid: ScrollingFrame
local details: Frame
local tabs
local worldTab = "green"
local selected: string? = nil

local SPAWN_TEXT = {
	Always = "Roams the main islands",
	Day = "Only appears during the day ☀️",
	Night = "Only appears at night 🌙",
	Cave = "Lives in the hidden cave",
	Secret = "Lives on the secret island",
	Vault = "Waits inside the puzzle vault",
	Hidden = "Waits on the hidden paths",
}

local function spawnText(creature): string
	local spawn = creature.Spawn
	if spawn.Type == "Timed" then
		local active, change = Formulas.TimedWindow(spawn, Workspace:GetServerTimeNow())
		if active then
			return string.format("Appearing now! Leaves in %s", Format.Duration(change))
		end
		return string.format("Appears every %s for %s · next in %s", Format.Duration(spawn.Every), Format.Duration(spawn.Duration), Format.Duration(change))
	end
	local text = SPAWN_TEXT[spawn.Type] or spawn.Type
	if spawn.Type == "Secret" and spawn.Condition then
		text ..= if spawn.Condition == "Night" then " (at night)" else " (by day)"
	end
	return text
end

local function preview(parent: Instance, creatureId: string, size: UDim2, silhouette: boolean, starlit: boolean?, order: number?): ViewportFrame
	local model = CreatureModels.Build(creatureId, { Silhouette = silhouette, Starlit = starlit, ReducedEffects = true })
	return Kit.viewport(parent, model, { Size = size, LayoutOrder = order })
end

local refresh -- forward

local function selectCreature(creatureId: string)
	selected = creatureId
	refresh()
end

local function renderDetails()
	Kit.clear(details)
	local data = State.Data
	local creature = selected and Content.Creature[selected]
	if not data or not creature then
		Kit.label(details, "Select a creature to see how to find it and what it does.", {
			Size = UDim2.new(1, -20, 0, 80),
			Position = UDim2.fromOffset(10, 10),
			TextSize = 16,
			Wrap = true,
			Color = C.SubText,
		})
		return
	end
	local discovered = data.Discovered[creature.Id] == true
	local owned = data.Creatures[creature.Id]
	local rarity = Content.Rarity.Get(creature.Rarity)
	local world = Content.World[creature.World]

	preview(details, creature.Id, UDim2.new(1, -20, 0, 150), not discovered, owned and owned.Starlit).Position = UDim2.fromOffset(10, 10)
	local y = 166
	local function line(text: string, size: number?, color: Color3?, height: number?, font: Enum.Font?)
		local label = Kit.label(details, text, {
			Size = UDim2.new(1, -20, 0, height or ((size or 15) + 6)),
			Position = UDim2.fromOffset(10, y),
			TextSize = size or 15,
			Color = color,
			Wrap = true,
			Rich = true,
			Font = font,
			YAlign = Enum.TextYAlignment.Top,
		})
		y += height or ((size or 15) + 8)
		return label
	end
	line((if discovered then creature.Name else "???") .. (if owned and owned.Starlit then " 🌟" else ""), 22)
	line(creature.Rarity .. "  ·  " .. (world and (world.Icon .. " " .. world.Name) or ""), 14, rarity.Color)
	line("📍 " .. creature.Hint, 13, C.SubText, 36, Theme.BodyFont)
	line("🕒 " .. spawnText(creature), 13, C.SubText, 20, Theme.BodyFont)
	local offering = creature.Offering
	local have = data.Resources[offering.Resource] or 0
	line(string.format("🎁 Offering: %s %d %s (you have %s)", Text.ResourceIcon(offering.Resource), offering.Amount, Text.ResourceName(offering.Resource), Format.Abbreviate(have)), 13, if have >= offering.Amount then C.Success else C.Warning, 36, Theme.BodyFont)
	local scale = if owned then Bonuses.CreatureTraitScale(owned) else 1
	local trait = table.clone(creature.Trait)
	trait.Value *= scale
	line("✨ " .. Text.Trait(trait), 14, C.Gold, 36)
	if owned then
		local bond = owned.Bond or 0
		if bond < Formulas.MaxBond then
			local need = Formulas.BondToNext(bond)
			local bar = Kit.progress(details, { Size = UDim2.new(1, -20, 0, 18), Position = UDim2.fromOffset(10, y), Color = Color3.fromRGB(255, 140, 200) })
			bar:Set((owned.BondXP or 0) / need, string.format("💞 Bond %d  ·  %d / %d", bond, owned.BondXP or 0, need))
		else
			line("💞 Max bond!", 14, Color3.fromRGB(255, 150, 200))
		end
		y += 26
		line("Bond grows while it is equipped and when you give it gifts. Each bond level makes its trait 8% stronger.", 12, C.Muted, 30, Theme.BodyFont)
	elseif discovered then
		line("You met it before but it is no longer with you. Offer a gift to befriend it again.", 12, C.Muted, 30, Theme.BodyFont)
	end

	local buttons = Kit.make("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, -20, 0, 40), Position = UDim2.new(0, 10, 1, -48), Parent = details })
	Kit.list(buttons, 8, true)
	if owned then
		local equipped = table.find(data.Equipped, creature.Id) ~= nil
		Kit.button(buttons, if equipped then "Unequip" else "Equip", {
			Style = if equipped then "Secondary" else "Success",
			Size = UDim2.fromOffset(130, 40),
			OnClick = function()
				Actions.CallWith({ Quiet = true, Key = "equip" }, if equipped then "UnequipCreature" else "EquipCreature", creature.Id)
			end,
		})
		local favorite = data.Favorites[creature.Id] == true
		Kit.button(buttons, if favorite then "★ Favorite" else "☆ Favorite", {
			Style = if favorite then "Gold" else "Card",
			Size = UDim2.fromOffset(130, 40),
			TextSize = 16,
			OnClick = function()
				Actions.CallWith({ Quiet = true, Key = "fav" }, "FavoriteCreature", creature.Id, not favorite)
			end,
		})
	end
end

local function renderTeam()
	Kit.clear(team)
	local data = State.Data
	local bonus = State.Bonus()
	local slots = if bonus then bonus.Slots else Content.Progression.BaseCreatureSlots
	teamTitle.Text = string.format("Team %d/%d", #data.Equipped, slots)
	for index, creatureId in data.Equipped do
		local owned = data.Creatures[creatureId]
		local chip = Kit.button(team, "", { Style = "Card", Size = UDim2.fromOffset(70, 70), LayoutOrder = index, OnClick = function()
			selectCreature(creatureId)
		end })
		local view = preview(chip, creatureId, UDim2.fromOffset(62, 62), false, owned and owned.Starlit)
		view.Position = UDim2.fromOffset(4, 4)
		view.Active = false
	end
	for index = #data.Equipped + 1, slots do
		local empty = Kit.card(team, { Size = UDim2.fromOffset(70, 70), LayoutOrder = index, Color = C.Inset })
		Kit.label(empty, "+", { Size = UDim2.fromScale(1, 1), TextSize = 28, Color = C.Muted, XAlign = Enum.TextXAlignment.Center })
	end
end

local function renderGrid()
	Kit.clear(grid)
	local data = State.Data
	local list = table.clone(Content.CreaturesByWorld[worldTab] or {})
	table.sort(list, function(a, b)
		local ra, rb = Content.Rarity.Get(a.Rarity).Order, Content.Rarity.Get(b.Rarity).Order
		if ra == rb then
			return a.Name < b.Name
		end
		return ra < rb
	end)
	for index, creature in list do
		local discovered = data.Discovered[creature.Id] == true
		local owned = data.Creatures[creature.Id]
		local rarity = Content.Rarity.Get(creature.Rarity)
		local card = Kit.button(grid, "", {
			Style = "Card",
			LayoutOrder = index,
			OnClick = function()
				selectCreature(creature.Id)
			end,
		})
		if selected == creature.Id then
			Kit.stroke(card, C.Primary, 3, 0)
		else
			Kit.stroke(card, rarity.Color, 2, 0.35)
		end
		local view = preview(card, creature.Id, UDim2.new(1, -10, 0, 92), not discovered, owned and owned.Starlit)
		view.Position = UDim2.fromOffset(5, 5)
		view.Active = false
		Kit.label(card, if discovered then creature.Name else "???", { Size = UDim2.new(1, -8, 0, 20), Position = UDim2.fromOffset(4, 100), TextSize = 14, XAlign = Enum.TextXAlignment.Center })
		local status = if owned then (if table.find(data.Equipped, creature.Id) then "✅ On team" else "Owned") elseif discovered then "Met" else creature.Rarity
		Kit.label(card, status, { Size = UDim2.new(1, -8, 0, 18), Position = UDim2.fromOffset(4, 120), TextSize = 12, Color = rarity.Color, XAlign = Enum.TextXAlignment.Center })
	end
end

function refresh()
	if not State.Data or not grid then
		return
	end
	renderTeam()
	renderGrid()
	renderDetails()
end

local function worldTabs()
	local items = {}
	for _, world in Content.Worlds do
		if Content.CreaturesByWorld[world.Id] and #Content.CreaturesByWorld[world.Id] > 0 and (not world.Event or Content.IsEventActive(world.Event)) then
			table.insert(items, { Id = world.Id, Text = world.Icon .. " " .. (world.ShortName or world.Name:match("^(%S+)") or world.Name) })
		end
	end
	return items
end

function Panel:Build(content: Frame, r)
	router = r
	local left = Kit.make("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, -318, 1, 0), Parent = content })
	teamTitle = Kit.label(left, "Team", { Size = UDim2.fromOffset(120, 24), TextSize = 18 })
	Kit.label(left, "Equipped creatures follow you and their traits help you.", { Size = UDim2.new(1, -130, 0, 24), Position = UDim2.fromOffset(110, 0), TextSize = 13, Font = Theme.BodyFont, Color = C.SubText })
	team = Kit.make("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 72), Position = UDim2.fromOffset(0, 26), Parent = left })
	Kit.list(team, 8, true)
	tabs = Kit.tabs(left, worldTabs(), function(id)
		worldTab = id
		if router.IsOpen(Panel.Id) then
			refresh()
		end
	end, { Position = UDim2.fromOffset(0, 104), TabWidth = 112 })
	grid = Kit.scroll(left, { Size = UDim2.new(1, 0, 1, -150), Position = UDim2.fromOffset(0, 150), Grid = Vector2.new(118, 142), Padding = 8 })
	details = Kit.card(content, { Size = UDim2.new(0, 306, 1, 0), Position = UDim2.new(1, -306, 0, 0), Color = C.PanelDark })
	State.Watch({ "Creatures", "Discovered", "Equipped", "Favorites", "Resources", "Upgrades", "Ascension" }, function()
		if r.IsOpen(Panel.Id) then
			refresh()
		end
	end)
end

function Panel:Open(args)
	local location = game:GetService("Players").LocalPlayer:GetAttribute("World")
	if args and args.World and Content.CreaturesByWorld[args.World] then
		worldTab = args.World
	elseif type(location) == "string" and Content.CreaturesByWorld[location] then
		worldTab = location
	end
	if args and args.Creature then
		selected = args.Creature
	end
	tabs:Select(worldTab)
end

return Panel
