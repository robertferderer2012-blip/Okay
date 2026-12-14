--[[
	Players (social)
	Islands      : everyone in the server - visit their island, give a daily
	               like, or ask to trade. Friends in the server give everyone
	               involved a small, capped coin/XP bonus.
	Trade history: your last trades, so you can always see what happened.
]]

local Players = game:GetService("Players")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Formulas = require(Shared:WaitForChild("Logic"):WaitForChild("Formulas"))
local Format = require(Shared:WaitForChild("Util"):WaitForChild("Format"))
local TradeLogic = require(Shared:WaitForChild("Logic"):WaitForChild("TradeLogic"))

local UI = script.Parent.Parent
local Client = UI.Parent
local State = require(Client:WaitForChild("State"))
local Kit = require(UI:WaitForChild("Kit"))
local Actions = require(UI:WaitForChild("Actions"))
local Theme = Kit.Theme
local C = Theme.Colors

local Panel = { Id = "Social", Title = "Players", Icon = "👥", Size = Vector2.new(860, 560) }

local player = Players.LocalPlayer
local router
local list: ScrollingFrame
local header: TextLabel
local tabs
local tab = "Islands"
local islands = {}
local loading = false

local refresh -- forward

local function fetch()
	if loading then
		return
	end
	loading = true
	local ok, result = Actions.CallWith({ Quiet = true }, "GetIslands")
	loading = false
	if ok and type(result) == "table" then
		islands = result
	end
	if router.IsOpen(Panel.Id) and tab == "Islands" then
		refresh()
	end
end

local function renderIslands()
	local data = State.Data
	local friendBonus = math.min((player:GetAttribute("FriendsOnline") or 0) * Formulas.FriendBonus, Formulas.FriendBonusMax)
	header.Text = string.format("%d players in this server  ·  friends bonus %s coins & XP", #islands, Format.Bonus(friendBonus))
	if #islands == 0 then
		Kit.label(list, if loading then "Loading islands..." else "No islands found.", { Size = UDim2.new(1, -10, 0, 40), TextSize = 17, Color = C.SubText })
		return
	end
	for index, summary in islands do
		local title = summary.Name .. (if summary.Title ~= "" then "  ·  " .. summary.Title else "")
		local subtitle = string.format("Lv %d  ·  🏝️ %s (Lv %d)  ·  🏗️ %d  ·  ❤️ %d  ·  🐾 %d%s",
			summary.Level, summary.IslandTitle, summary.IslandLevel, summary.Buildings, summary.Likes, summary.Creatures,
			if summary.Ascension > 0 then "  ·  🌟 " .. summary.Ascension else "")
		local row = Kit.row(list, if summary.IsMe then "🏠" elseif summary.Friend then "💛" else "🏝️", title, subtitle, { LayoutOrder = index, Height = 74, Color = if summary.IsMe then Color3.fromRGB(44, 70, 96) else nil })
		local buttons = Kit.make("Frame", { BackgroundTransparency = 1, Size = UDim2.fromOffset(330, 40), Position = UDim2.new(1, -338, 0.5, -20), Parent = row })
		Kit.list(buttons, 6, true, Enum.HorizontalAlignment.Right)
		local userId = summary.UserId
		if summary.IsMe then
			Kit.button(buttons, "🏠 Go home", { Style = "Primary", Size = UDim2.fromOffset(130, 38), TextSize = 15, OnClick = function()
				if Actions.CallWith({ Quiet = true, Key = "travel" }, "Travel", "home") then
					router.Close()
				end
			end })
		else
			Kit.button(buttons, "✈️ Visit", { Style = "Primary", Size = UDim2.fromOffset(96, 38), TextSize = 15, OnClick = function()
				if Actions.CallWith({ Quiet = true, Key = "travel" }, "Travel", "visit:" .. userId) then
					router.Close()
				end
			end })
			local like = Kit.button(buttons, if summary.LikedToday then "❤️ Liked" else "🤍 Like", { Style = "Danger", Size = UDim2.fromOffset(96, 38), TextSize = 15, OnClick = function()
				if Actions.CallWith({ Key = "like" }, "LikeIsland", userId) then
					summary.LikedToday = true
					summary.Likes += 1
					refresh()
				end
			end })
			Kit.setEnabled(like, not summary.LikedToday)
			local canTrade = data.Level >= TradeLogic.MinLevel and summary.Level >= TradeLogic.MinLevel
			local trade = Kit.button(buttons, if canTrade then "🤝 Trade" else "🤝 Lv " .. TradeLogic.MinLevel, { Style = "Gold", Size = UDim2.fromOffset(110, 38), TextSize = 15, OnClick = function()
				Actions.CallWith({ Key = "traderequest" }, "TradeRequest", userId)
			end })
			Kit.setEnabled(trade, canTrade)
		end
	end
end

local function renderHistory()
	local data = State.Data
	local log = data.Social.TradeLog
	header.Text = string.format("Your last %d trades (newest first). Trades are final - both players confirm after a review.", #log)
	if #log == 0 then
		Kit.label(list, "No trades yet. Trading unlocks at level " .. TradeLogic.MinLevel .. ".", { Size = UDim2.new(1, -10, 0, 40), TextSize = 17, Color = C.SubText })
		return
	end
	for index, entry in log do
		local when = DateTime.fromUnixTimestamp(entry.T or 0):FormatLocalTime("lll", "en-us")
		local row = Kit.card(list, { Size = UDim2.new(1, -6, 0, 0), AutoY = true, LayoutOrder = index })
		Kit.padding(row, 8, 12)
		Kit.list(row, 2)
		Kit.label(row, "🤝 " .. tostring(entry.With) .. "  ·  " .. when, { Size = UDim2.new(1, 0, 0, 22), TextSize = 16, LayoutOrder = 1 })
		Kit.label(row, "You gave: " .. tostring(entry.Gave), { Size = UDim2.new(1, 0, 0, 0), AutoY = true, TextSize = 14, Font = Theme.BodyFont, Color = C.Danger, LayoutOrder = 2 })
		Kit.label(row, "You got: " .. tostring(entry.Got), { Size = UDim2.new(1, 0, 0, 0), AutoY = true, TextSize = 14, Font = Theme.BodyFont, Color = C.Success, LayoutOrder = 3 })
	end
end

function refresh()
	if not State.Data or not list then
		return
	end
	Kit.clear(list)
	if tab == "Islands" then
		renderIslands()
	else
		renderHistory()
	end
end

function Panel:Build(content: Frame, r)
	router = r
	tabs = Kit.tabs(content, {
		{ Id = "Islands", Text = "🏝️ Islands" },
		{ Id = "History", Text = "📒 Trade history" },
	}, function(id)
		tab = id
		refresh()
		if id == "Islands" then
			task.spawn(fetch)
		end
	end, { TabWidth = 170, Size = UDim2.new(1, -140, 0, 38) })
	Kit.button(content, "🔄 Refresh", { Style = "Secondary", Size = UDim2.fromOffset(130, 36), Position = UDim2.new(1, -130, 0, 0), TextSize = 15, OnClick = function()
		task.spawn(fetch)
	end })
	header = Kit.label(content, "", { Size = UDim2.new(1, 0, 0, 24), Position = UDim2.fromOffset(0, 44), TextSize = 14, Color = C.SubText })
	list = Kit.scroll(content, { Size = UDim2.new(1, 0, 1, -74), Position = UDim2.fromOffset(0, 74), Padding = 8 })
	State.Watch({ "Social", "Level" }, function()
		if r.IsOpen(Panel.Id) then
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
