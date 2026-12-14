--[[
	Quests journal
	Story (main quests), Side (world and event side quests), Daily and Weekly
	missions. Every objective shows its live progress; finished quests can be
	claimed here (or from the HUD tracker). Missions reset at fixed UTC times
	shown on screen - missing a day costs nothing (no streaks).
]]

local Workspace = game:GetService("Workspace")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Content = require(Shared:WaitForChild("Content"))
local Format = require(Shared:WaitForChild("Util"):WaitForChild("Format"))
local Formulas = require(Shared:WaitForChild("Logic"):WaitForChild("Formulas"))
local QuestLogic = require(Shared:WaitForChild("Logic"):WaitForChild("QuestLogic"))

local UI = script.Parent.Parent
local Client = UI.Parent
local State = require(Client:WaitForChild("State"))
local Kit = require(UI:WaitForChild("Kit"))
local Actions = require(UI:WaitForChild("Actions"))
local Text = require(UI:WaitForChild("Text"))
local Theme = Kit.Theme
local C = Theme.Colors

local Panel = { Id = "Quests", Title = "Quests", Icon = "📜", Size = Vector2.new(820, 560) }

local list: ScrollingFrame
local header: TextLabel
local tabs
local tab = "Story"

local function objectiveRow(parent: Instance, text: string, progress: number, amount: number, order: number)
	local row = Kit.make("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 24), LayoutOrder = order, Parent = parent })
	local done = progress >= amount
	Kit.label(row, (if done then "✅ " else "▫️ ") .. text, { Size = UDim2.new(0.62, 0, 1, 0), TextSize = 14, Font = Theme.BodyFont, Color = if done then C.Success else C.Text })
	local bar = Kit.progress(row, { Size = UDim2.new(0.36, 0, 0, 16), Position = UDim2.new(0.64, 0, 0, 4), Color = if done then C.Success else C.Primary, TextSize = 12 })
	bar:Set(progress / math.max(amount, 1), Format.Abbreviate(progress) .. " / " .. Format.Abbreviate(amount))
end

local function questCard(parent: Instance, opts: {
	Title: string,
	Subtitle: string?,
	Description: string?,
	Objectives: { { Text: string, Progress: number, Amount: number } },
	Rewards: string,
	Complete: boolean,
	Claimed: boolean?,
	Tracked: boolean?,
	OnClaim: (() -> ())?,
	OnTrack: (() -> ())?,
	Order: number,
})
	local card = Kit.card(parent, { Size = UDim2.new(1, -6, 0, 0), AutoY = true, LayoutOrder = opts.Order, Color = if opts.Complete and not opts.Claimed then Color3.fromRGB(46, 84, 70) else C.Card })
	Kit.padding(card, 10, 12)
	Kit.list(card, 4)
	local top = Kit.make("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 26), LayoutOrder = 1, Parent = card })
	Kit.label(top, opts.Title, { Size = UDim2.new(1, -260, 1, 0), TextSize = 19 })
	local buttons = Kit.make("Frame", { BackgroundTransparency = 1, Size = UDim2.new(0, 250, 1, 4), Position = UDim2.new(1, -250, 0, -2), Parent = top })
	Kit.list(buttons, 6, true, Enum.HorizontalAlignment.Right)
	if opts.OnTrack and not opts.Claimed then
		Kit.button(buttons, if opts.Tracked then "📌 Tracked" else "Track", {
			Style = if opts.Tracked then "Primary" else "Secondary",
			Size = UDim2.fromOffset(104, 30),
			TextSize = 14,
			OnClick = opts.OnTrack,
		})
	end
	if opts.Claimed then
		Kit.label(buttons, "✔ Claimed", { Size = UDim2.fromOffset(100, 30), TextSize = 15, Color = C.Muted, XAlign = Enum.TextXAlignment.Right })
	elseif opts.OnClaim then
		local claim = Kit.button(buttons, "Claim", { Style = "Success", Size = UDim2.fromOffset(100, 30), TextSize = 15, OnClick = opts.OnClaim })
		Kit.setEnabled(claim, opts.Complete)
	end
	if opts.Subtitle then
		Kit.label(card, opts.Subtitle, { Size = UDim2.new(1, 0, 0, 18), TextSize = 13, Color = C.Gold, LayoutOrder = 2 })
	end
	if opts.Description and opts.Description ~= "" then
		Kit.label(card, opts.Description, { Size = UDim2.new(1, 0, 0, 0), AutoY = true, TextSize = 14, Font = Theme.BodyFont, Color = C.SubText, LayoutOrder = 3 })
	end
	for index, objective in opts.Objectives do
		objectiveRow(card, objective.Text, objective.Progress, objective.Amount, 10 + index)
	end
	Kit.label(card, "Rewards: " .. opts.Rewards, { Size = UDim2.new(1, 0, 0, 20), TextSize = 14, Color = C.Gold, LayoutOrder = 50 })
end

local function questObjectives(quest, entry, data)
	local objectives = {}
	for i, objective in quest.Objectives do
		table.insert(objectives, {
			Text = QuestLogic.Describe(objective),
			Progress = QuestLogic.ObjectiveProgress(objective, entry and entry.P[i], data),
			Amount = objective.Amount,
		})
	end
	return objectives
end

local function rewardsFor(quest, data)
	local rewards = quest.Rewards
	local rank = data.Ascension.Rank
	if rank > 0 and quest.Kind == "Main" then
		rewards = table.clone(quest.Rewards)
		local boost = 1 + rank * Content.AscensionConfig.RewardBoostPerRank
		rewards.Coins = rewards.Coins and math.floor(rewards.Coins * boost)
		rewards.XP = rewards.XP and math.floor(rewards.XP * boost)
	end
	return Text.Rewards(rewards)
end

local function renderQuests(kind: string)
	local data = State.Data
	local active = {}
	local done, total = 0, 0
	for _, quest in Content.Quests do
		if (kind == "Main" and quest.Kind == "Main") or (kind ~= "Main" and quest.Kind ~= "Main") then
			total += 1
			if data.Quests.Done[quest.Id] then
				done += 1
			elseif data.Quests.Active[quest.Id] then
				table.insert(active, quest)
			end
		end
	end
	local function worldOrder(quest): number
		local world = Content.World[quest.World]
		return world and world.Order or 99
	end
	table.sort(active, function(a, b)
		local ca = QuestLogic.IsComplete(a.Objectives, data.Quests.Active[a.Id].P, data)
		local cb = QuestLogic.IsComplete(b.Objectives, data.Quests.Active[b.Id].P, data)
		if ca ~= cb then
			return ca
		end
		if worldOrder(a) ~= worldOrder(b) then
			return worldOrder(a) < worldOrder(b)
		end
		return a.Id < b.Id
	end)
	header.Text = string.format("%s completed: %d / %d", if kind == "Main" then "Story quests" else "Side quests", done, total)
	for index, quest in active do
		local entry = data.Quests.Active[quest.Id]
		local complete = QuestLogic.IsComplete(quest.Objectives, entry.P, data)
		local world = Content.World[quest.World]
		local npc = quest.Npc and Content.Npcs[quest.Npc]
		questCard(list, {
			Title = quest.Title,
			Subtitle = (world and (world.Icon .. " " .. world.Name) or "") .. (if npc then "  ·  " .. npc.Name else ""),
			Description = quest.Description,
			Objectives = questObjectives(quest, entry, data),
			Rewards = rewardsFor(quest, data),
			Complete = complete,
			Tracked = data.Quests.Tracked == quest.Id,
			Order = index,
			OnClaim = function()
				Actions.CallWith({ Quiet = true, Key = "claim" }, "ClaimQuest", quest.Id)
			end,
			OnTrack = function()
				Actions.CallWith({ Quiet = true, Key = "track" }, "TrackQuest", if data.Quests.Tracked == quest.Id then "" else quest.Id)
			end,
		})
	end
	if #active == 0 then
		local hint = "No active quests right now."
		if kind == "Main" then
			hint = if done >= total then "You finished the whole story - for now! Sky Ascension lets you replay it for bigger rewards." else "Unlock the next world (🌍 Worlds) to continue the story."
		else
			hint = "Side quests appear for every world you unlock: open all its chests, find its artifacts and discover its landmarks."
		end
		Kit.label(list, hint, { Size = UDim2.new(1, -20, 0, 60), TextSize = 17, Wrap = true, Color = C.SubText })
	end
end

local function renderMissions(kind: string)
	local data = State.Data
	local container = if kind == "Daily" then data.Quests.Daily else data.Quests.Weekly
	local now = Workspace:GetServerTimeNow()
	local resetIn = if kind == "Daily" then Formulas.SecondsUntilNextDay(now) else Formulas.SecondsUntilNextWeek(now)
	local claimed = 0
	for _, mission in container.List do
		if mission.Claimed then
			claimed += 1
		end
	end
	header.Text = string.format("%s missions %d / %d claimed  ·  new missions in %s", kind, claimed, #container.List, Format.Duration(resetIn))
	for index, mission in container.List do
		local objective = mission.Objective
		questCard(list, {
			Title = mission.Title,
			Objectives = { { Text = QuestLogic.Describe(objective), Progress = math.min(mission.P, objective.Amount), Amount = objective.Amount } },
			Rewards = Text.Rewards(mission.Rewards),
			Complete = mission.P >= objective.Amount,
			Claimed = mission.Claimed,
			Order = index,
			OnClaim = function()
				Actions.CallWith({ Quiet = true, Key = "claim" }, "ClaimMission", kind, index)
			end,
		})
	end
	if #container.List == 0 then
		Kit.label(list, "New missions are on their way...", { Size = UDim2.new(1, -20, 0, 40), TextSize = 17, Color = C.SubText })
	end
end

local function refresh()
	if not State.Data or not list then
		return
	end
	Kit.clear(list)
	if tab == "Story" then
		renderQuests("Main")
	elseif tab == "Side" then
		renderQuests("Side")
	else
		renderMissions(tab)
	end
end

function Panel:Build(content: Frame, router)
	tabs = Kit.tabs(content, {
		{ Id = "Story", Text = "📖 Story" },
		{ Id = "Side", Text = "🧭 Side" },
		{ Id = "Daily", Text = "☀️ Daily" },
		{ Id = "Weekly", Text = "📅 Weekly" },
	}, function(id)
		tab = id
		refresh()
	end, { TabWidth = 130 })
	header = Kit.label(content, "", { Size = UDim2.new(1, 0, 0, 24), Position = UDim2.fromOffset(0, 44), TextSize = 15, Color = C.SubText })
	list = Kit.scroll(content, { Size = UDim2.new(1, 0, 1, -74), Position = UDim2.fromOffset(0, 74), Padding = 8 })
	State.Watch({ "Quests", "Level", "Island", "ToolTier", "Worlds", "Creatures" }, function()
		if router.IsOpen(Panel.Id) then
			refresh()
		end
	end)
	-- keep the reset timer honest while open
	task.spawn(function()
		while true do
			task.wait(30)
			if router.IsOpen(Panel.Id) and (tab == "Daily" or tab == "Weekly") then
				refresh()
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
