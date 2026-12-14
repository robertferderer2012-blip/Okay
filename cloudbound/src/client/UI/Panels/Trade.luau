--[[
	Trade window
	Both offers side by side. Protections (all enforced by the server too):
	  * any change to either offer clears both "Ready" flags
	  * once both are ready, the trade is locked for review and Confirm only
	    unlocks after a short countdown
	  * Confirm is tied to the exact version you reviewed
	  * a clear warning when the estimated values are very unbalanced
	  * favorite creatures can never be offered
	Closing this window (✕ / Esc) cancels the trade.
]]

local Workspace = game:GetService("Workspace")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Content = require(Shared:WaitForChild("Content"))
local Net = require(Shared:WaitForChild("Net"))
local Format = require(Shared:WaitForChild("Util"):WaitForChild("Format"))
local TradeLogic = require(Shared:WaitForChild("Logic"):WaitForChild("TradeLogic"))
local CreatureModels = require(Shared:WaitForChild("Models"):WaitForChild("CreatureModels"))

local UI = script.Parent.Parent
local Client = UI.Parent
local State = require(Client:WaitForChild("State"))
local Kit = require(UI:WaitForChild("Kit"))
local Actions = require(UI:WaitForChild("Actions"))
local Text = require(UI:WaitForChild("Text"))
local Theme = Kit.Theme
local C = Theme.Colors

local Panel = { Id = "Trade", Title = "Trade", Icon = "🤝", Size = Vector2.new(940, 570) }
Panel.Toast = nil :: ((string, string?) -> ())?

local router
local state: any = { Active = false }
local mineFrame: ScrollingFrame
local theirsFrame: ScrollingFrame
local mineTitle: TextLabel
local theirsTitle: TextLabel
local status: TextLabel
local warning: TextLabel
local buttons: Frame
local closingByServer = false

local function myOffer()
	local mine = state.Mine or {}
	local offer = TradeLogic.EmptyOffer()
	for _, creature in mine.Creatures or {} do
		table.insert(offer.Creatures, creature.Id)
	end
	for id, amount in mine.Resources or {} do
		offer.Resources[id] = amount
	end
	offer.Coins = mine.Coins or 0
	return offer
end

local function sendOffer(offer)
	Actions.CallWith({ Quiet = true, Key = "tradeoffer" }, "TradeSetOffer", offer)
end

----------------------------------------------------------------------------------------------------
-- Pickers
----------------------------------------------------------------------------------------------------

local function pickCreature()
	local data = State.Data
	local offer = myOffer()
	if #offer.Creatures >= TradeLogic.MaxCreatures then
		if Panel.Toast then
			Panel.Toast("You can offer up to " .. TradeLogic.MaxCreatures .. " creatures", "Error")
		end
		return
	end
	local box, close = router.Modal(640, 460)
	Kit.label(box, "Offer a creature", { Size = UDim2.new(1, -40, 0, 34), Position = UDim2.fromOffset(20, 12), TextSize = 24 })
	Kit.label(box, "Favorites (★) are locked. The creature leaves your team and its bond resets for the new owner.", { Size = UDim2.new(1, -40, 0, 20), Position = UDim2.fromOffset(20, 46), TextSize = 13, Font = Theme.BodyFont, Color = C.SubText })
	local grid = Kit.scroll(box, { Size = UDim2.new(1, -40, 1, -140), Position = UDim2.fromOffset(20, 74), Grid = Vector2.new(112, 140), Padding = 8 })
	local ids = {}
	for id in data.Creatures do
		if Content.Creature[id] and not table.find(offer.Creatures, id) then
			table.insert(ids, id)
		end
	end
	table.sort(ids, function(a, b)
		return Content.Creature[a].Name < Content.Creature[b].Name
	end)
	for index, id in ids do
		local creature = Content.Creature[id]
		local favorite = data.Favorites[id] == true
		local card = Kit.button(grid, "", { Style = "Card", LayoutOrder = index, OnClick = function()
			if favorite then
				return
			end
			close()
			table.insert(offer.Creatures, id)
			sendOffer(offer)
		end })
		Kit.stroke(card, Content.Rarity.Get(creature.Rarity).Color, 2, 0.3)
		local view = Kit.viewport(card, CreatureModels.Build(id, { Starlit = data.Creatures[id].Starlit, ReducedEffects = true }), { Size = UDim2.new(1, -10, 0, 90) })
		view.Position = UDim2.fromOffset(5, 5)
		view.Active = false
		Kit.label(card, (if favorite then "★ " else "") .. creature.Name, { Size = UDim2.new(1, -8, 0, 36), Position = UDim2.fromOffset(4, 98), TextSize = 13, Wrap = true, XAlign = Enum.TextXAlignment.Center })
		if favorite then
			Kit.setEnabled(card, false)
		end
	end
	if #ids == 0 then
		Kit.label(grid, "You have no creatures to offer.", { Size = UDim2.fromOffset(300, 30), TextSize = 16, Color = C.SubText })
	end
	Kit.button(box, "Close", { Style = "Secondary", Size = UDim2.fromOffset(160, 42), Position = UDim2.new(0.5, -80, 1, -56), OnClick = close })
end

local function pickResource()
	local data = State.Data
	local offer = myOffer()
	local box, close = router.Modal(600, 460)
	Kit.label(box, "Offer resources", { Size = UDim2.new(1, -40, 0, 34), Position = UDim2.fromOffset(20, 12), TextSize = 24 })
	local grid = Kit.scroll(box, { Size = UDim2.new(1, -40, 1, -130), Position = UDim2.fromOffset(20, 56), Grid = Vector2.new(170, 54), Padding = 6 })
	local ids = {}
	for id, amount in data.Resources do
		if Content.Resource[id] and amount > 0 then
			table.insert(ids, id)
		end
	end
	table.sort(ids)
	for index, id in ids do
		local have = data.Resources[id]
		Kit.button(grid, string.format("%s %s\nx%s", Text.ResourceIcon(id), Text.ResourceName(id), Format.Abbreviate(have)), {
			Style = "Card",
			LayoutOrder = index,
			TextSize = 13,
			OnClick = function()
				close()
				router.PromptNumber("Offer " .. Text.ResourceName(id), "You have " .. Format.Commas(have), offer.Resources[id] or 1, have, function(value)
					offer.Resources[id] = value
					sendOffer(offer)
				end)
			end,
		})
	end
	if #ids == 0 then
		Kit.label(grid, "Your bag is empty.", { Size = UDim2.fromOffset(300, 30), TextSize = 16, Color = C.SubText })
	end
	Kit.button(box, "Close", { Style = "Secondary", Size = UDim2.fromOffset(160, 42), Position = UDim2.new(0.5, -80, 1, -56), OnClick = close })
end

local function pickCoins()
	local data = State.Data
	local offer = myOffer()
	router.PromptNumber("Offer coins", "You have " .. Format.Commas(data.Coins) .. " coins", offer.Coins, data.Coins, function(value)
		offer.Coins = value
		sendOffer(offer)
	end)
end

----------------------------------------------------------------------------------------------------
-- Rendering
----------------------------------------------------------------------------------------------------

local function offerItems(frame: ScrollingFrame, offer, editable: boolean)
	Kit.clear(frame)
	local order = 0
	local function remove(apply: (any) -> ())
		if not editable then
			return nil
		end
		return function()
			local current = myOffer()
			apply(current)
			sendOffer(current)
		end
	end
	local function item(text: string, onRemove: (() -> ())?, color: Color3?)
		order += 1
		local row = Kit.card(frame, { Size = UDim2.new(1, -6, 0, 40), LayoutOrder = order, Color = C.Inset })
		Kit.label(row, text, { Size = UDim2.new(1, -60, 1, 0), Position = UDim2.fromOffset(10, 0), TextSize = 15, Color = color, Rich = true })
		if onRemove then
			Kit.button(row, "✕", { Style = "Danger", Size = UDim2.fromOffset(32, 30), Position = UDim2.new(1, -38, 0.5, -15), TextSize = 14, OnClick = onRemove })
		end
	end
	for _, creature in offer.Creatures or {} do
		local info = Content.Creature[creature.Id]
		if info then
			local rarity = Content.Rarity.Get(info.Rarity)
			item(string.format("🐾 %s%s  <font size=\"12\">(%s)</font>", info.Name, if creature.Starlit then " 🌟" else "", info.Rarity), remove(function(current)
				local index = table.find(current.Creatures, creature.Id)
				if index then
					table.remove(current.Creatures, index)
				end
			end), rarity.Color)
		end
	end
	for id, amount in offer.Resources or {} do
		item(string.format("%s %s x%s", Text.ResourceIcon(id), Text.ResourceName(id), Format.Commas(amount)), remove(function(current)
			current.Resources[id] = nil
		end))
	end
	if (offer.Coins or 0) > 0 then
		item("💰 " .. Format.Commas(offer.Coins) .. " coins", remove(function(current)
			current.Coins = 0
		end), C.Gold)
	end
	if order == 0 then
		Kit.label(frame, if editable then "Nothing yet - add something below." else "Nothing yet.", { Size = UDim2.new(1, -6, 0, 30), TextSize = 15, Color = C.Muted })
	end
end

local function render()
	if not mineFrame or not state.Active then
		return
	end
	local editing = state.State == "Editing"
	local partner = state.Partner and state.Partner.Name or "?"
	mineTitle.Text = string.format("You offer  ·  ≈ %s value%s", Format.Abbreviate(state.Mine.Value or 0), if state.MyReady then "  ✅ Ready" else "")
	theirsTitle.Text = string.format("%s offers  ·  ≈ %s value%s", partner, Format.Abbreviate(state.Theirs.Value or 0), if state.TheirReady then "  ✅ Ready" else "")
	offerItems(mineFrame, state.Mine, editing and not state.MyReady)
	offerItems(theirsFrame, state.Theirs, false)

	local mineValue, theirValue = state.Mine.Value or 0, state.Theirs.Value or 0
	if mineValue > 0 and theirValue < mineValue * 0.5 then
		warning.Text = "⚠️ You are giving much more than you get (values are estimates from rarity and sell prices). Make sure this is what you want."
		warning.Visible = true
	else
		warning.Visible = false
	end

	Kit.clear(buttons)
	if editing then
		if not state.MyReady then
			Kit.button(buttons, "+ 🐾 Creature", { Style = "Secondary", Size = UDim2.fromOffset(140, 42), TextSize = 15, OnClick = pickCreature })
			Kit.button(buttons, "+ 📦 Resources", { Style = "Secondary", Size = UDim2.fromOffset(150, 42), TextSize = 15, OnClick = pickResource })
			Kit.button(buttons, "+ 💰 Coins", { Style = "Secondary", Size = UDim2.fromOffset(120, 42), TextSize = 15, OnClick = pickCoins })
		end
		Kit.button(buttons, if state.MyReady then "↩ Not ready" else "✅ Ready", {
			Style = if state.MyReady then "Secondary" else "Success",
			Size = UDim2.fromOffset(150, 42),
			OnClick = function()
				Actions.CallWith({ Quiet = true, Key = "tradeready" }, "TradeReady", not state.MyReady)
			end,
		})
		status.Text = if state.MyReady then "Waiting for " .. partner .. " to get ready..." else "Add items, then press Ready. Any change un-readies both of you."
	else
		local version = state.Version
		local confirm = Kit.button(buttons, if state.MyConfirmed then "Waiting for " .. partner .. "..." else "🤝 Confirm trade", {
			Style = "Gold",
			Size = UDim2.fromOffset(240, 42),
			OnClick = function()
				Actions.CallWith({ Quiet = true, Key = "tradeconfirm" }, "TradeConfirm", version)
			end,
		})
		Kit.setEnabled(confirm, false)
		confirm:SetAttribute("ConfirmButton", true)
		status.Text = "🔍 Review both offers carefully. This trade is final once both confirm."
	end
	Kit.button(buttons, "✕ Cancel trade", { Style = "Danger", Size = UDim2.fromOffset(150, 42), OnClick = function()
		Actions.CallWith({ Quiet = true, Key = "tradecancel" }, "TradeCancel")
	end })
end

local function onState(newState)
	state = newState or { Active = false }
	if state.Active then
		if not router.IsOpen(Panel.Id) then
			router.Open(Panel.Id)
		else
			render()
		end
	else
		if router.IsOpen(Panel.Id) then
			closingByServer = true
			router.Close()
			closingByServer = false
		end
		if newState and newState.Reason and Panel.Toast then
			Panel.Toast(newState.Reason, if newState.Reason == "Trade complete" then "Success" else "Info")
		end
	end
end

-- Incoming request: a small modal with Accept / Decline and the time left
local function onInvite(invite)
	local box, close = router.Modal(460, 220)
	Kit.label(box, "🤝 Trade request", { Size = UDim2.new(1, -40, 0, 34), Position = UDim2.fromOffset(20, 14), TextSize = 24 })
	local body = Kit.label(box, "", { Size = UDim2.new(1, -40, 0, 50), Position = UDim2.fromOffset(20, 54), TextSize = 16, Font = Theme.BodyFont, Wrap = true, Color = C.SubText })
	local answered = false
	local function respond(accept: boolean)
		if answered then
			return
		end
		answered = true
		close()
		Actions.CallWith({ Quiet = not accept, Key = "traderespond" }, "TradeRespond", invite.FromUserId, accept)
	end
	Kit.button(box, "Decline", { Style = "Secondary", Size = UDim2.fromOffset(190, 44), Position = UDim2.new(0.5, -200, 1, -60), OnClick = function()
		respond(false)
	end })
	Kit.button(box, "Accept", { Style = "Success", Size = UDim2.fromOffset(190, 44), Position = UDim2.new(0.5, 10, 1, -60), OnClick = function()
		respond(true)
	end })
	task.spawn(function()
		while not answered and box.Parent do
			local left = (invite.Expires or 0) - Workspace:GetServerTimeNow()
			if left <= 0 then
				answered = true
				close()
				return
			end
			body.Text = string.format("%s wants to trade with you. (%ds)", tostring(invite.FromName), math.ceil(left))
			task.wait(0.5)
		end
	end)
end

function Panel:Build(content: Frame, r)
	router = r
	local function column(xScale: number, xOffset: number, title: string): (TextLabel, ScrollingFrame)
		local card = Kit.card(content, { Size = UDim2.new(0.5, -6, 1, -120), Position = UDim2.new(xScale, xOffset, 0, 0), Color = C.PanelDark })
		local label = Kit.label(card, title, { Size = UDim2.new(1, -20, 0, 30), Position = UDim2.fromOffset(10, 6), TextSize = 17 })
		local frame = Kit.scroll(card, { Size = UDim2.new(1, -16, 1, -46), Position = UDim2.fromOffset(8, 40), Padding = 6 })
		return label, frame
	end
	mineTitle, mineFrame = column(0, 0, "You offer")
	theirsTitle, theirsFrame = column(0.5, 6, "They offer")
	warning = Kit.label(content, "", { Size = UDim2.new(1, 0, 0, 34), Position = UDim2.new(0, 0, 1, -114), TextSize = 14, Color = C.Warning, Wrap = true })
	warning.Visible = false
	status = Kit.label(content, "", { Size = UDim2.new(1, 0, 0, 22), Position = UDim2.new(0, 0, 1, -80), TextSize = 14, Font = Theme.BodyFont, Color = C.SubText })
	buttons = Kit.make("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 46), Position = UDim2.new(0, 0, 1, -50), Parent = content })
	Kit.list(buttons, 8, true, Enum.HorizontalAlignment.Center)

	-- Confirm countdown
	task.spawn(function()
		while true do
			task.wait(0.25)
			if state.Active and state.State == "Review" and buttons then
				for _, child in buttons:GetChildren() do
					if child:IsA("TextButton") and child:GetAttribute("ConfirmButton") and not state.MyConfirmed then
						local left = (state.ConfirmAt or 0) - Workspace:GetServerTimeNow()
						if left > 0 then
							child.Text = string.format("🤝 Confirm trade (%d)", math.ceil(left))
							Kit.setEnabled(child, false)
						else
							child.Text = "🤝 Confirm trade"
							Kit.setEnabled(child, true)
						end
					end
				end
			end
		end
	end)
end

function Panel:Open()
	if not state.Active then
		router.Close()
		return
	end
	render()
end

function Panel:Close(silent: boolean?)
	-- closing the window yourself (✕ / Esc) cancels the trade; switching to
	-- another menu keeps it open in the background (any update reopens it)
	if state.Active and not closingByServer and not silent then
		task.spawn(Actions.CallWith, { Quiet = true, Key = "tradecancel" }, "TradeCancel")
	end
end

function Panel.Start(r)
	router = router or r
	Net.On("TradeState", onState)
	Net.On("TradeInvite", onInvite)
end

return Panel
