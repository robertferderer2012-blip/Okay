--[[
	Community
	Challenges : weekly (and event) goals shared by every server. Everyone who
	             helped at least a little can claim each reached milestone.
	Server goal: this server's shared harvest goal - reaching it blesses
	             everyone present with a temporary yield boost.
	Events     : the running seasonal event, its currency and its shop
	             (fixed prices, no random rewards).
]]

local Workspace = game:GetService("Workspace")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Content = require(Shared:WaitForChild("Content"))
local Format = require(Shared:WaitForChild("Util"):WaitForChild("Format"))

local UI = script.Parent.Parent
local Client = UI.Parent
local State = require(Client:WaitForChild("State"))
local Kit = require(UI:WaitForChild("Kit"))
local Actions = require(UI:WaitForChild("Actions"))
local Text = require(UI:WaitForChild("Text"))
local Theme = Kit.Theme
local C = Theme.Colors

local Panel = { Id = "Community", Title = "Community", Icon = "🤝", Size = Vector2.new(860, 560) }

local router
local list: ScrollingFrame
local header: TextLabel
local tabs
local tab = "Challenges"
local challenges = {}
local loading = false

local refresh -- forward

local function fetch()
	if loading then
		return
	end
	loading = true
	local ok, result = Actions.CallWith({ Quiet = true }, "GetCommunity")
	loading = false
	if ok and type(result) == "table" then
		challenges = result
	end
	if router.IsOpen(Panel.Id) and tab == "Challenges" then
		refresh()
	end
end

local function renderChallenges()
	local now = Workspace:GetServerTimeNow()
	header.Text = "Goals shared by every player in every server. Help a little, then claim each milestone the community reaches."
	if #challenges == 0 then
		Kit.label(list, if loading then "Loading challenges..." else "No community challenges right now.", { Size = UDim2.new(1, -10, 0, 40), TextSize = 17, Color = C.SubText })
		return
	end
	for index, challenge in challenges do
		local card = Kit.card(list, { Size = UDim2.new(1, -6, 0, 0), AutoY = true, LayoutOrder = index, Stroke = if challenge.Event then C.Gold else nil })
		Kit.padding(card, 10, 12)
		Kit.list(card, 6)
		local ends = if challenge.EndsAt then "  ·  ends in " .. Format.Duration(challenge.EndsAt - now) else ""
		Kit.label(card, (if challenge.Event then "🎉 " else "🌍 ") .. challenge.Name .. ends, { Size = UDim2.new(1, 0, 0, 24), TextSize = 19, LayoutOrder = 1 })
		Kit.label(card, challenge.Description or "", { Size = UDim2.new(1, 0, 0, 0), AutoY = true, TextSize = 14, Font = Theme.BodyFont, Color = C.SubText, LayoutOrder = 2 })
		local bar = Kit.progress(card, { Size = UDim2.new(1, 0, 0, 22), LayoutOrder = 3, Color = C.Success, TextSize = 13 })
		bar:Set(challenge.Total / math.max(challenge.Goal, 1), string.format("%s / %s", Format.Abbreviate(challenge.Total), Format.Abbreviate(challenge.Goal)))
		local helped = challenge.Contributed >= challenge.MinContribution
		Kit.label(card, string.format("Your contribution: %s %s", Format.Abbreviate(challenge.Contributed), if helped then "✅" else string.format("(help with %d to be able to claim)", challenge.MinContribution)), {
			Size = UDim2.new(1, 0, 0, 20), TextSize = 14, Color = if helped then C.Success else C.Warning, LayoutOrder = 4,
		})
		local row = Kit.make("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 74), LayoutOrder = 5, Parent = card })
		Kit.list(row, 8, true)
		for m, fraction in challenge.Milestones do
			local reached = challenge.Total >= challenge.Goal * fraction
			local claimed = challenge.Claimed[tostring(m)] == true
			local cell = Kit.card(row, { Size = UDim2.new(1 / #challenge.Milestones, -8, 1, 0), LayoutOrder = m, Color = if reached then Color3.fromRGB(46, 84, 70) else C.Inset })
			Kit.label(cell, string.format("%d%%  %s", math.floor(fraction * 100), Text.Rewards(challenge.Rewards[m])), { Size = UDim2.new(1, -12, 0, 30), Position = UDim2.fromOffset(6, 2), TextSize = 12, Wrap = true })
			if claimed then
				Kit.label(cell, "✔ Claimed", { Size = UDim2.new(1, -12, 0, 30), Position = UDim2.new(0, 6, 1, -34), TextSize = 14, Color = C.Muted })
			else
				local key = challenge.Key
				local button = Kit.button(cell, if reached then "Claim" else "Not reached", { Style = "Success", Size = UDim2.new(1, -12, 0, 30), Position = UDim2.new(0, 6, 1, -34), TextSize = 13, OnClick = function()
					if Actions.CallWith({ Key = "community" }, "ClaimCommunity", key, m) then
						task.spawn(fetch)
					end
				end })
				Kit.setEnabled(button, reached and helped)
			end
		end
	end
end

local function renderServer()
	local goal = State.ServerState.ServerGoal
	local config = Content.CommunityConfig.ServerGoal
	header.Text = "Everyone in this server works toward one goal together."
	local card = Kit.card(list, { Size = UDim2.new(1, -6, 0, 190), LayoutOrder = 1, Stroke = C.Crystal })
	Kit.label(card, "✨ " .. config.Name, { Size = UDim2.new(1, -24, 0, 30), Position = UDim2.fromOffset(12, 10), TextSize = 22 })
	Kit.label(card, string.format("Harvest resources together. When this server reaches the goal, everyone here gets %s harvest yield for %s. The goal grows with the number of players.",
		Format.Bonus(config.Boost.Value), Format.Duration(config.Boost.Duration)), {
		Size = UDim2.new(1, -24, 0, 44), Position = UDim2.fromOffset(12, 44), TextSize = 14, Font = Theme.BodyFont, Color = C.SubText, Wrap = true,
	})
	local bar = Kit.progress(card, { Size = UDim2.new(1, -24, 0, 26), Position = UDim2.fromOffset(12, 100), Color = C.Crystal, TextSize = 14 })
	if goal then
		bar:Set(goal.Progress / math.max(goal.Goal, 1), string.format("%s / %s harvested", Format.Abbreviate(goal.Progress), Format.Abbreviate(goal.Goal)))
		local left = (goal.BlessingUntil or 0) - os.time()
		if left > 0 then
			Kit.label(card, "🌟 Blessing active for " .. Format.Duration(left) .. "!", { Size = UDim2.new(1, -24, 0, 26), Position = UDim2.fromOffset(12, 140), TextSize = 17, Color = C.Gold })
		end
	else
		bar:Set(0, "Waiting for the server...")
	end
end

local function renderEvents()
	local data = State.Data
	local now = Workspace:GetServerTimeNow()
	local events = Content.ActiveEvents(now)
	header.Text = "Seasonal events: everything you earn stays yours forever. Shop prices are fixed."
	if #events == 0 then
		local upcoming = {}
		for _, event in Content.Events do
			if event.Start and event.HasContent then
				table.insert(upcoming, string.format("%s %s (from %d/%d)", event.Icon, event.Name, event.Start.Month, event.Start.Day))
			end
		end
		local text = "No event is running right now."
		if #upcoming > 0 then
			text ..= "\nComing up: " .. table.concat(upcoming, ",  ")
		end
		Kit.label(list, text, { Size = UDim2.new(1, -10, 0, 70), TextSize = 16, Wrap = true, Color = C.SubText })
		return
	end
	local order = 0
	for _, event in events do
		order += 1
		local currency = event.Currency and Content.Resource[event.Currency]
		local have = if currency then data.Resources[currency.Id] or 0 else 0
		local endsAt = Content.EventEndsAt(event.Id, now)
		local card = Kit.card(list, { Size = UDim2.new(1, -6, 0, 0), AutoY = true, LayoutOrder = order, Stroke = C.Gold })
		Kit.padding(card, 10, 12)
		Kit.list(card, 6)
		Kit.label(card, event.Icon .. " " .. event.Name .. (if endsAt then "  ·  ends in " .. Format.Duration(endsAt - now) else ""), { Size = UDim2.new(1, 0, 0, 26), TextSize = 21, LayoutOrder = 1 })
		Kit.label(card, event.Description or "", { Size = UDim2.new(1, 0, 0, 0), AutoY = true, TextSize = 14, Font = Theme.BodyFont, Color = C.SubText, LayoutOrder = 2 })
		if currency then
			Kit.label(card, string.format("You have %s %s %s", currency.Icon, Format.Commas(have), currency.Name), { Size = UDim2.new(1, 0, 0, 22), TextSize = 16, Color = C.Gold, LayoutOrder = 3 })
		end
		if event.World and Content.World[event.World] then
			local world = Content.World[event.World]
			Kit.button(card, "✈️ Travel to " .. world.Name, { Style = "Primary", Size = UDim2.fromOffset(280, 38), TextSize = 15, LayoutOrder = 4, OnClick = function()
				if Actions.CallWith({ Quiet = true, Key = "travel" }, "Travel", world.Id) then
					router.Close()
				end
			end })
		end
		local eventData = data.Events[event.Id]
		for index, item in event.Shop or {} do
			order += 1
			local owned = eventData and eventData.Bought[item.Id] and not item.Repeatable
			local reward = item.Reward
			if (reward.Title and data.Cosmetics.Titles[reward.Title]) or (reward.Aura and data.Cosmetics.Auras[reward.Aura]) then
				owned = true
			end
			local row = Kit.row(card, item.Icon, item.Name, Text.Rewards(reward) .. (if item.Repeatable then "  ·  can be bought again" else ""), { LayoutOrder = 10 + index, Height = 64 })
			row.Size = UDim2.new(1, 0, 0, 64)
			if owned then
				Kit.label(row, "✔ Owned", { Size = UDim2.fromOffset(160, 40), Position = UDim2.new(1, -170, 0.5, -20), TextSize = 17, Color = C.Success, XAlign = Enum.TextXAlignment.Center })
			else
				local button = Kit.button(row, (currency and currency.Icon or "") .. " " .. item.Cost, { Style = "Gold", Size = UDim2.fromOffset(160, 40), Position = UDim2.new(1, -170, 0.5, -20), OnClick = function()
					Actions.CallWith({ Key = "eventshop" }, "BuyEventItem", event.Id, item.Id)
				end })
				Kit.setEnabled(button, have >= item.Cost)
			end
		end
	end
end

function refresh()
	if not State.Data or not list then
		return
	end
	Kit.clear(list)
	if tab == "Challenges" then
		renderChallenges()
	elseif tab == "Server" then
		renderServer()
	else
		renderEvents()
	end
end

function Panel:Build(content: Frame, r)
	router = r
	tabs = Kit.tabs(content, {
		{ Id = "Challenges", Text = "🌍 Challenges" },
		{ Id = "Server", Text = "✨ Server goal" },
		{ Id = "Events", Text = "🎉 Events" },
	}, function(id)
		tab = id
		refresh()
		if id == "Challenges" then
			task.spawn(fetch)
		end
	end, { TabWidth = 160 })
	header = Kit.label(content, "", { Size = UDim2.new(1, 0, 0, 24), Position = UDim2.fromOffset(0, 44), TextSize = 14, Color = C.SubText, Wrap = true })
	list = Kit.scroll(content, { Size = UDim2.new(1, 0, 1, -76), Position = UDim2.fromOffset(0, 76), Padding = 8 })
	State.Watch({ "Resources", "Events", "Cosmetics", "Community" }, function()
		if r.IsOpen(Panel.Id) and tab ~= "Challenges" then
			refresh()
		end
	end)
	State.ServerStateChanged:Connect(function()
		if r.IsOpen(Panel.Id) and tab == "Server" then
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
