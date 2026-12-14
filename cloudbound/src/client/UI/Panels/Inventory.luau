--[[
	Inventory (Bag)
	Every resource you own, grouped by world, with its sell price (including
	your coin bonuses). Sell 1 / 10 / a chosen amount, or "Sell all" which
	always keeps rare resources safe.
]]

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

local Panel = { Id = "Inventory", Title = "Bag", Icon = "🎒", Size = Vector2.new(840, 540) }

local list: ScrollingFrame
local summary: TextLabel
local router

local function sellValue(resource): number
	local bonus = State.Bonus()
	return math.floor(resource.Value * (1 + (if bonus then bonus.Coins else 0)) * 100) / 100
end

local function sell(resourceId: string, amount: number)
	if amount > 0 then
		Actions.CallWith({ Key = "sell" }, "SellResource", resourceId, amount)
	end
end

local function resourceCard(parent: Instance, resource, amount: number, order: number)
	local card = Kit.card(parent, { LayoutOrder = order, Color = if resource.Rare then Color3.fromRGB(70, 56, 104) else C.Card })
	if resource.Rare then
		Kit.stroke(card, C.Gold, 1.5, 0.4)
	end
	Kit.label(card, resource.Icon, { Size = UDim2.fromOffset(44, 44), Position = UDim2.fromOffset(8, 8), TextSize = 32, XAlign = Enum.TextXAlignment.Center })
	Kit.label(card, resource.Name .. (if resource.Rare then " ✨" else ""), { Size = UDim2.new(1, -64, 0, 22), Position = UDim2.fromOffset(58, 6), TextSize = 16 })
	Kit.label(card, "x" .. Format.Commas(amount), { Size = UDim2.new(1, -64, 0, 22), Position = UDim2.fromOffset(58, 28), TextSize = 18, Color = C.Gold })
	local each = sellValue(resource)
	Kit.label(card, if resource.Sellable then "💰 " .. Format.Abbreviate(each) .. " each" else "Cannot be sold", {
		Size = UDim2.new(1, -16, 0, 18),
		Position = UDim2.fromOffset(8, 56),
		TextSize = 13,
		Font = Theme.BodyFont,
		Color = C.SubText,
	})
	if resource.Sellable then
		local row = Kit.make("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, -16, 0, 30), Position = UDim2.new(0, 8, 1, -36), Parent = card })
		Kit.list(row, 6, true)
		local function smallButton(text: string, onClick: () -> ())
			return Kit.button(row, text, { Style = "Secondary", Size = UDim2.fromOffset(66, 30), TextSize = 14, OnClick = onClick })
		end
		smallButton("Sell 1", function()
			sell(resource.Id, 1)
		end)
		if amount >= 10 then
			smallButton("Sell 10", function()
				sell(resource.Id, 10)
			end)
		end
		local custom = smallButton("Sell…", function()
			router.PromptNumber("Sell " .. resource.Name, string.format("You have %s. Each sells for %s coins.", Format.Commas(amount), Format.Abbreviate(each)), amount, amount, function(value)
				sell(resource.Id, value)
			end)
		end)
		Kit.setStyle(custom, "Gold")
	end
end

local function refresh()
	local data = State.Data
	if not data or not list then
		return
	end
	Kit.clear(list)
	local ids = {}
	local total, sellable = 0, 0
	for id, amount in data.Resources do
		local resource = Content.Resource[id]
		if resource and amount > 0 then
			table.insert(ids, id)
			total += amount
			if resource.Sellable and not resource.Rare then
				sellable += math.floor(sellValue(resource) * amount)
			end
		end
	end
	local function order(id: string): number
		local resource = Content.Resource[id]
		local world = Content.World[resource.World]
		return (world and world.Order or 99) * 1000 + resource.Tier * 10 + (if resource.Rare then 5 else 0)
	end
	table.sort(ids, function(a, b)
		local oa, ob = order(a), order(b)
		if oa == ob then
			return a < b
		end
		return oa < ob
	end)
	summary.Text = string.format("%s items  ·  Sell all (non-rare) ≈ 💰 %s", Format.Commas(total), Format.Abbreviate(sellable))
	if #ids == 0 then
		Kit.label(list, "Your bag is empty. Harvest plants, crystals and more in the worlds - then sell them here for coins!", {
			Size = UDim2.new(1, -20, 0, 60),
			TextSize = 18,
			Wrap = true,
			Color = C.SubText,
			XAlign = Enum.TextXAlignment.Center,
		})
		return
	end
	for index, id in ids do
		resourceCard(list, Content.Resource[id], data.Resources[id], index)
	end
end

function Panel:Build(content: Frame, r)
	router = r
	summary = Kit.label(content, "", { Size = UDim2.new(1, -200, 0, 36), TextSize = 17, Color = C.SubText })
	Kit.button(content, "💰 Sell all (keeps rare)", {
		Style = "Gold",
		Size = UDim2.fromOffset(190, 36),
		Position = UDim2.new(1, -190, 0, 0),
		TextSize = 15,
		OnClick = function()
			r.Confirm({
				Title = "Sell everything?",
				Body = "Sells every resource except rare ones (✨). Resources you need for upgrades are sold too - check the Upgrades menu first if you are saving up.",
				ConfirmText = "Sell all",
				Style = "Gold",
			}, function()
				Actions.CallWith({ Key = "sell" }, "SellAll")
			end)
		end,
	})
	list = Kit.scroll(content, { Size = UDim2.new(1, 0, 1, -46), Position = UDim2.fromOffset(0, 46), Grid = Vector2.new(258, 128), Padding = 8 })
	State.Watch({ "Resources", "Upgrades", "Equipped", "Boosts" }, function()
		if r.IsOpen(Panel.Id) then
			refresh()
		end
	end)
end

function Panel:Open()
	refresh()
end

return Panel
