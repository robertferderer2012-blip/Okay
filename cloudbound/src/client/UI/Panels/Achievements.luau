--[[
	Achievements (Goals) + cosmetics
	Long-term goals with every tier, its reward and your exact progress, plus
	the titles and auras you earned (equip them here - they are cosmetic only).
]]

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Content = require(Shared:WaitForChild("Content"))
local Format = require(Shared:WaitForChild("Util"):WaitForChild("Format"))
local AchievementLogic = require(Shared:WaitForChild("Logic"):WaitForChild("AchievementLogic"))

local UI = script.Parent.Parent
local Client = UI.Parent
local State = require(Client:WaitForChild("State"))
local Kit = require(UI:WaitForChild("Kit"))
local Actions = require(UI:WaitForChild("Actions"))
local Theme = Kit.Theme
local C = Theme.Colors

local Panel = { Id = "Achievements", Title = "Goals & Titles", Icon = "🏆", Size = Vector2.new(860, 560) }

local list: ScrollingFrame
local header: TextLabel
local tabs
local tab = "Goals"

local function renderGoals()
	local data = State.Data
	local done, total = 0, 0
	for index, achievement in Content.Achievements do
		local value = AchievementLogic.GetStat(data, achievement.Stat)
		local tier = math.max(data.Achievements[achievement.Id] or 0, AchievementLogic.TierReached(achievement, data))
		local maxTier = #achievement.Tiers
		done += tier
		total += maxTier
		local nextThreshold = achievement.Tiers[tier + 1]
		local stars = string.rep("★", tier) .. string.rep("☆", maxTier - tier)
		local card = Kit.row(list, achievement.Icon, achievement.Name .. "  " .. stars, achievement.Description, { LayoutOrder = index, Height = 84, Color = if tier >= maxTier then Color3.fromRGB(70, 62, 40) else nil })
		local bar = Kit.progress(card, { Size = UDim2.fromOffset(280, 20), Position = UDim2.new(1, -294, 0, 14), Color = if nextThreshold then C.Primary else C.Gold, TextSize = 12 })
		if nextThreshold then
			local previous = achievement.Tiers[tier] or 0
			bar:Set((value - previous) / math.max(nextThreshold - previous, 1), Format.Abbreviate(value) .. " / " .. Format.Abbreviate(nextThreshold))
			local reward = "💎 " .. tostring(achievement.Crystals[tier + 1] or 0)
			local title = achievement.Titles and achievement.Titles[tier + 1]
			if title then
				reward ..= "  ·  🏷️ " .. title
			end
			Kit.label(card, "Next tier: " .. reward, { Size = UDim2.fromOffset(280, 20), Position = UDim2.new(1, -294, 0, 42), TextSize = 13, Color = C.Gold })
		else
			bar:Set(1, "Completed! " .. Format.Abbreviate(value))
		end
	end
	header.Text = string.format("⭐ %d / %d achievement tiers. Rewards are given automatically.", done, total)
end

local function renderCosmetics()
	local data = State.Data
	header.Text = "Titles show above your name; auras glow around you. Earned through play - never bought."
	Kit.label(list, "🏷️ Titles", { Size = UDim2.new(1, -6, 0, 28), TextSize = 20, LayoutOrder = 1 })
	local titles = {}
	for title in data.Cosmetics.Titles do
		table.insert(titles, title)
	end
	table.sort(titles)
	local titleGrid = Kit.make("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, -6, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = 2, Parent = list })
	Kit.grid(titleGrid, Vector2.new(200, 44), 8)
	local none = Kit.button(titleGrid, "No title", { Style = if data.Cosmetics.Title == "" then "Primary" else "Card", TextSize = 15, LayoutOrder = 0, OnClick = function()
		Actions.CallWith({ Quiet = true, Key = "title" }, "EquipTitle", "")
	end })
	none.Name = "NoTitle"
	for index, title in titles do
		Kit.button(titleGrid, title, { Style = if data.Cosmetics.Title == title then "Primary" else "Card", TextSize = 15, LayoutOrder = index, OnClick = function()
			Actions.CallWith({ Quiet = true, Key = "title" }, "EquipTitle", title)
		end })
	end
	if #titles == 0 then
		Kit.label(list, "Earn titles from achievements, story milestones, Sky Ascension and events.", { Size = UDim2.new(1, -6, 0, 24), TextSize = 14, Color = C.SubText, LayoutOrder = 3 })
	end

	Kit.label(list, "🌈 Auras", { Size = UDim2.new(1, -6, 0, 28), TextSize = 20, LayoutOrder = 4 })
	local auraGrid = Kit.make("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, -6, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = 5, Parent = list })
	Kit.grid(auraGrid, Vector2.new(200, 44), 8)
	Kit.button(auraGrid, "No aura", { Style = if data.Cosmetics.Aura == "" then "Primary" else "Card", TextSize = 15, LayoutOrder = 0, OnClick = function()
		Actions.CallWith({ Quiet = true, Key = "aura" }, "EquipAura", "")
	end })
	local index = 0
	for auraId, aura in Content.AscensionConfig.Auras do
		index += 1
		local owned = data.Cosmetics.Auras[auraId] == true
		local button = Kit.button(auraGrid, (if owned then "" else "🔒 ") .. aura.Name, {
			Style = if data.Cosmetics.Aura == auraId then "Primary" else "Card",
			TextSize = 15,
			LayoutOrder = index,
			TextColor = aura.Color,
			OnClick = function()
				Actions.CallWith({ Quiet = true, Key = "aura" }, "EquipAura", auraId)
			end,
		})
		Kit.setEnabled(button, owned)
	end
end

local function refresh()
	if not State.Data or not list then
		return
	end
	Kit.clear(list)
	if tab == "Goals" then
		renderGoals()
	else
		renderCosmetics()
	end
end

function Panel:Build(content: Frame, router)
	tabs = Kit.tabs(content, {
		{ Id = "Goals", Text = "🏆 Goals" },
		{ Id = "Cosmetics", Text = "🏷️ Titles & Auras" },
	}, function(id)
		tab = id
		refresh()
	end, { TabWidth = 190 })
	header = Kit.label(content, "", { Size = UDim2.new(1, 0, 0, 24), Position = UDim2.fromOffset(0, 44), TextSize = 14, Color = C.SubText })
	list = Kit.scroll(content, { Size = UDim2.new(1, 0, 1, -74), Position = UDim2.fromOffset(0, 74), Padding = 8 })
	State.Watch({ "Stats", "Achievements", "Cosmetics", "Discovered", "Exploration", "Island", "Worlds", "Creatures", "Ascension" }, function()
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
