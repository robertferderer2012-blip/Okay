--[[
	Dialog
	Talking to an NPC: its lines one by one, then the quest it currently has
	for you (with live progress, Claim and Track). NPCs introduce each world.
]]

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Content = require(Shared:WaitForChild("Content"))
local Net = require(Shared:WaitForChild("Net"))
local Format = require(Shared:WaitForChild("Util"):WaitForChild("Format"))
local NpcModels = require(Shared:WaitForChild("Models"):WaitForChild("NpcModels"))

local UI = script.Parent.Parent
local Client = UI.Parent
local State = require(Client:WaitForChild("State"))
local Kit = require(UI:WaitForChild("Kit"))
local Actions = require(UI:WaitForChild("Actions"))
local Text = require(UI:WaitForChild("Text"))
local Theme = Kit.Theme
local C = Theme.Colors

local Panel = { Id = "Dialog", Title = "Conversation", Icon = "💬", Size = Vector2.new(780, 470) }

local router
local portrait: Frame
local nameLabel: TextLabel
local roleLabel: TextLabel
local lineLabel: TextLabel
local questBox: Frame
local nextButton: TextButton
local payload: any = nil
local lineIndex = 1
local typing = 0

local function typeLine(text: string)
	typing += 1
	local token = typing
	lineLabel.Text = text
	lineLabel.MaxVisibleGraphemes = 0
	task.spawn(function()
		local length = utf8.len(text) or #text
		for i = 1, length do
			if token ~= typing then
				return
			end
			lineLabel.MaxVisibleGraphemes = i
			task.wait(0.018)
		end
		lineLabel.MaxVisibleGraphemes = -1
	end)
end

local function renderQuest()
	Kit.clear(questBox)
	local quest = payload and payload.Quest
	if not quest then
		Kit.label(questBox, "No task for you right now - come back later!", { Size = UDim2.new(1, -20, 0, 30), Position = UDim2.fromOffset(10, 10), TextSize = 15, Color = C.SubText })
		return
	end
	local info = Content.Quest[quest.Id]
	Kit.label(questBox, "📜 " .. quest.Title, { Size = UDim2.new(1, -20, 0, 24), Position = UDim2.fromOffset(10, 8), TextSize = 18, Color = C.Gold })
	local y = 34
	for _, objective in quest.Objectives do
		local done = objective.Progress >= objective.Amount
		Kit.label(questBox, string.format("%s %s  (%s/%s)", if done then "✅" else "▫️", objective.Text, Format.Abbreviate(objective.Progress), Format.Abbreviate(objective.Amount)), {
			Size = UDim2.new(1, -20, 0, 20), Position = UDim2.fromOffset(10, y), TextSize = 14, Font = Theme.BodyFont, Color = if done then C.Success else C.Text,
		})
		y += 22
	end
	if info then
		Kit.label(questBox, "Rewards: " .. Text.Rewards(info.Rewards), { Size = UDim2.new(1, -20, 0, 20), Position = UDim2.fromOffset(10, y), TextSize = 13, Color = C.Gold })
	end
	local buttons = Kit.make("Frame", { BackgroundTransparency = 1, Size = UDim2.new(0, 260, 0, 36), Position = UDim2.new(1, -270, 0, 6), Parent = questBox })
	Kit.list(buttons, 6, true, Enum.HorizontalAlignment.Right)
	local data = State.Data
	local tracked = data and data.Quests.Tracked == quest.Id
	Kit.button(buttons, if tracked then "📌 Tracked" else "Track", { Style = if tracked then "Primary" else "Secondary", Size = UDim2.fromOffset(110, 34), TextSize = 14, OnClick = function()
		if Actions.CallWith({ Quiet = true, Key = "track" }, "TrackQuest", if tracked then "" else quest.Id) then
			renderQuest()
		end
	end })
	local claim = Kit.button(buttons, "Claim", { Style = "Success", Size = UDim2.fromOffset(110, 34), TextSize = 15, OnClick = function()
		if Actions.CallWith({ Quiet = true, Key = "claim" }, "ClaimQuest", quest.Id) then
			-- ask again: the NPC may already have the next quest
			Actions.CallWith({ Quiet = true, Key = "npc" }, "NpcTalk", payload.NpcId)
		end
	end })
	Kit.setEnabled(claim, quest.Complete == true)
end

local function showLine()
	local lines = payload and payload.Lines or {}
	local line = lines[lineIndex]
	if line then
		typeLine(line)
	end
	nextButton.Text = if lineIndex < #lines then "Next ▶" else "Goodbye"
end

function Panel:Build(content: Frame, r)
	router = r
	portrait = Kit.make("Frame", { BackgroundTransparency = 1, Size = UDim2.fromOffset(180, 230), Parent = content })
	nameLabel = Kit.label(content, "", { Size = UDim2.new(1, -200, 0, 30), Position = UDim2.fromOffset(196, 0), TextSize = 24 })
	roleLabel = Kit.label(content, "", { Size = UDim2.new(1, -200, 0, 20), Position = UDim2.fromOffset(196, 30), TextSize = 14, Color = C.Gold })
	local bubble = Kit.card(content, { Size = UDim2.new(1, -196, 0, 120), Position = UDim2.fromOffset(196, 58), Color = C.Inset })
	lineLabel = Kit.label(bubble, "", { Size = UDim2.new(1, -24, 1, -16), Position = UDim2.fromOffset(12, 8), TextSize = 18, Font = Theme.BodyFont, Wrap = true, YAlign = Enum.TextYAlignment.Top })
	nextButton = Kit.button(content, "Next ▶", { Style = "Primary", Size = UDim2.fromOffset(150, 38), Position = UDim2.new(1, -150, 0, 186), OnClick = function()
		local lines = payload and payload.Lines or {}
		if lineIndex < #lines then
			lineIndex += 1
			showLine()
		else
			router.Close()
		end
	end })
	questBox = Kit.card(content, { Size = UDim2.new(1, 0, 1, -240), Position = UDim2.fromOffset(0, 240), Color = C.PanelDark })
	State.Watch({ "Quests" }, function()
		if router.IsOpen(Panel.Id) then
			renderQuest()
		end
	end)
end

function Panel:Open(args)
	if not args or not args.NpcId then
		return
	end
	local samePerson = payload ~= nil and payload.NpcId == args.NpcId
	payload = args
	nameLabel.Text = args.Name or ""
	roleLabel.Text = args.Role or ""
	Kit.clear(portrait)
	local npc = Content.Npcs[args.NpcId]
	if npc then
		local view = Kit.viewport(portrait, NpcModels.Build(args.NpcId, npc), { Size = UDim2.fromOffset(180, 230), Angle = math.rad(180) })
		view.Position = UDim2.new()
	end
	if not samePerson then
		lineIndex = 1
	end
	showLine()
	renderQuest()
end

function Panel.Start(r)
	router = router or r
	Net.On("Dialog", function(dialog)
		r.Open(Panel.Id, dialog)
	end)
end

return Panel
