--[[
	Upgrades
	Gatherer : forge the next gatherer tool to harvest higher-tier resources.
	Upgrades : leveled bonuses with their exact effect now -> after the next level.
	Abilities: movement abilities (most are story rewards; a few can be learned).
]]

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Content = require(Shared:WaitForChild("Content"))
local Format = require(Shared:WaitForChild("Util"):WaitForChild("Format"))
local Formulas = require(Shared:WaitForChild("Logic"):WaitForChild("Formulas"))
local Requirements = require(Shared:WaitForChild("Logic"):WaitForChild("Requirements"))

local UI = script.Parent.Parent
local Client = UI.Parent
local State = require(Client:WaitForChild("State"))
local Kit = require(UI:WaitForChild("Kit"))
local Actions = require(UI:WaitForChild("Actions"))
local Text = require(UI:WaitForChild("Text"))
local Theme = Kit.Theme
local C = Theme.Colors

local Panel = { Id = "Upgrades", Title = "Upgrades", Icon = "⚒️", Size = Vector2.new(820, 540) }

local list: ScrollingFrame
local tabs
local tab = "Gatherer"

local function effectText(effect: string, value: number): string
	if effect == "Cooldown" then
		return "-" .. Format.Percent(value) .. " node regrow time"
	elseif effect == "Luck" then
		return Format.Bonus(value) .. " lucky double chance"
	elseif effect == "Coins" then
		return Format.Bonus(value) .. " coins"
	elseif effect == "Production" then
		return Format.Bonus(value) .. " island production"
	elseif effect == "Speed" then
		return "+" .. value .. " walk speed"
	elseif effect == "Slots" then
		return "+" .. value .. " creature slot" .. (if value == 1 then "" else "s")
	elseif effect == "XP" then
		return Format.Bonus(value) .. " experience"
	elseif effect == "Yield" then
		return Format.Bonus(value) .. " harvest yield"
	end
	return Format.Bonus(value) .. " " .. effect
end
Panel.EffectText = effectText

local function renderGatherer()
	local data = State.Data
	local current = Content.Tool[data.ToolTier]
	local nextTool = Content.Tool[data.ToolTier + 1]
	local card = Kit.card(list, { Size = UDim2.new(1, -6, 0, 120), LayoutOrder = 1 })
	Kit.label(card, "⛏️", { Size = UDim2.fromOffset(80, 80), Position = UDim2.fromOffset(12, 20), TextSize = 56, XAlign = Enum.TextXAlignment.Center })
	Kit.label(card, "Your gatherer: " .. current.Name, { Size = UDim2.new(1, -120, 0, 28), Position = UDim2.fromOffset(104, 16), TextSize = 22, Color = current.Color })
	Kit.label(card, string.format("Tier %d · harvest power x%s · harvests every resource of tier %d or lower", current.Tier, tostring(current.Power), current.Tier), {
		Size = UDim2.new(1, -120, 0, 40),
		Position = UDim2.fromOffset(104, 48),
		TextSize = 14,
		Font = Theme.BodyFont,
		Color = C.SubText,
		Wrap = true,
	})
	if not nextTool then
		Kit.label(list, "🏆 You own the best gatherer in the sky!", { Size = UDim2.new(1, -6, 0, 40), TextSize = 20, Color = C.Gold, LayoutOrder = 2 })
		return
	end
	local unlocks = {}
	for _, resource in Content.Resources do
		if resource.Tier == nextTool.Tier then
			table.insert(unlocks, resource.Icon .. " " .. resource.Name)
		end
	end
	local nextCard = Kit.card(list, { Size = UDim2.new(1, -6, 0, 170), LayoutOrder = 2, Stroke = nextTool.Color })
	Kit.label(nextCard, "Next: " .. nextTool.Name, { Size = UDim2.new(1, -24, 0, 28), Position = UDim2.fromOffset(12, 10), TextSize = 22, Color = nextTool.Color })
	Kit.label(nextCard, string.format("Harvest power x%s and unlocks: %s", tostring(nextTool.Power), if #unlocks > 0 then table.concat(unlocks, ", ") else "-"), {
		Size = UDim2.new(1, -24, 0, 40),
		Position = UDim2.fromOffset(12, 42),
		TextSize = 14,
		Font = Theme.BodyFont,
		Color = C.SubText,
		Wrap = true,
	})
	Kit.label(nextCard, "Cost: " .. Text.Cost(nextTool.Cost, data), { Size = UDim2.new(1, -24, 0, 26), Position = UDim2.fromOffset(12, 86), TextSize = 17, Rich = true })
	local ok, why = Requirements.CanAfford(data, nextTool.Cost)
	local button = Kit.button(nextCard, if ok then "⚒️ Forge " .. nextTool.Name else (why or "Not enough"), {
		Style = "Gold",
		Size = UDim2.new(0, 360, 0, 40),
		Position = UDim2.new(0, 12, 1, -50),
		TextSize = 16,
		OnClick = function()
			Actions.CallWith({ Key = "tool" }, "BuyTool")
		end,
	})
	Kit.setEnabled(button, ok)
end

local function renderUpgrades()
	local data = State.Data
	for index, upgrade in Content.Upgrades do
		local level = data.Upgrades[upgrade.Id] or 0
		local maxed = level >= upgrade.Max
		local card = Kit.row(list, upgrade.Icon, string.format("%s  ·  Lv %d/%d", upgrade.Name, level, upgrade.Max), upgrade.Description, { LayoutOrder = index, Height = 92 })
		local nowText = if level > 0 then effectText(upgrade.Effect, upgrade.PerLevel * level) else "none yet"
		local nextText = if maxed then "MAX" else effectText(upgrade.Effect, upgrade.PerLevel * (level + 1))
		Kit.label(card, string.format("Now: %s  →  Next: %s", nowText, nextText), {
			Size = UDim2.new(0.62, -60, 0, 20),
			Position = UDim2.new(0, 62, 1, -26),
			TextSize = 13,
			Color = C.Success,
		})
		if maxed then
			Kit.label(card, "✨ Maxed", { Size = UDim2.fromOffset(180, 40), Position = UDim2.new(1, -194, 0.5, -20), TextSize = 18, Color = C.Gold, XAlign = Enum.TextXAlignment.Center })
		else
			local price = Formulas.UpgradeCost(upgrade, level + 1)
			local cost = if upgrade.Currency == "Crystals" then { Crystals = price } else { Coins = price }
			local affordable = Requirements.CanAfford(data, cost)
			local button = Kit.button(card, (if upgrade.Currency == "Crystals" then "💎 " else "💰 ") .. Format.Abbreviate(price), {
				Style = if upgrade.Currency == "Crystals" then "Primary" else "Gold",
				Size = UDim2.fromOffset(180, 44),
				Position = UDim2.new(1, -194, 0.5, -22),
				OnClick = function()
					Actions.CallWith({ Quiet = true, Key = "upgrade" }, "BuyUpgrade", upgrade.Id)
				end,
			})
			Kit.setEnabled(button, affordable)
		end
	end
end

local function renderAbilities()
	local data = State.Data
	for index, ability in Content.Abilities do
		local owned = data.Abilities[ability.Id] == true
		local card = Kit.row(list, ability.Icon, ability.Name .. "  ·  " .. ability.Key, ability.Description, { LayoutOrder = index, Height = 80 })
		local unlock = ability.Unlock
		if owned then
			Kit.label(card, "✅ Unlocked", { Size = UDim2.fromOffset(200, 40), Position = UDim2.new(1, -214, 0.5, -20), TextSize = 18, Color = C.Success, XAlign = Enum.TextXAlignment.Center })
		elseif unlock.Quest and not unlock.Crystals then
			local quest = Content.Quest[unlock.Quest]
			Kit.label(card, "📜 Reward of the story quest\n\"" .. (quest and quest.Title or unlock.Quest) .. "\"", {
				Size = UDim2.fromOffset(220, 44),
				Position = UDim2.new(1, -230, 0.5, -22),
				TextSize = 13,
				Wrap = true,
				Color = C.SubText,
				XAlign = Enum.TextXAlignment.Center,
			})
		else
			local levelOk = not unlock.Level or data.Level >= unlock.Level
			local cost = { Crystals = unlock.Crystals or 0, Coins = unlock.Coins or 0 }
			local affordable = Requirements.CanAfford(data, cost)
			local text = if levelOk then "Learn  " .. Text.Cost(cost) else "Requires level " .. unlock.Level
			local button = Kit.button(card, text, {
				Style = "Primary",
				Size = UDim2.fromOffset(200, 44),
				Position = UDim2.new(1, -214, 0.5, -22),
				TextSize = 15,
				OnClick = function()
					Actions.CallWith({ Key = "ability" }, "BuyAbility", ability.Id)
				end,
			})
			Kit.setEnabled(button, levelOk and affordable)
		end
	end
end

local function refresh()
	if not State.Data or not list then
		return
	end
	Kit.clear(list)
	if tab == "Gatherer" then
		renderGatherer()
	elseif tab == "Upgrades" then
		renderUpgrades()
	else
		renderAbilities()
	end
end

function Panel:Build(content: Frame, router)
	tabs = Kit.tabs(content, {
		{ Id = "Gatherer", Text = "⛏️ Gatherer" },
		{ Id = "Upgrades", Text = "⬆️ Upgrades" },
		{ Id = "Abilities", Text = "🦘 Abilities" },
	}, function(id)
		tab = id
		refresh()
	end, { TabWidth = 150 })
	list = Kit.scroll(content, { Size = UDim2.new(1, 0, 1, -48), Position = UDim2.fromOffset(0, 48), Padding = 8 })
	State.Watch({ "Coins", "Crystals", "Resources", "Upgrades", "ToolTier", "Abilities", "Level" }, function()
		if router.IsOpen(Panel.Id) then
			refresh()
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
