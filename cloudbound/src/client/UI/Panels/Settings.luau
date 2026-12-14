--[[
	Settings
	Sound volumes, performance options, tutorial replay and the controls.
	Changes are saved to your profile (sent after you stop dragging).
]]

local UI = script.Parent.Parent
local Client = UI.Parent
local State = require(Client:WaitForChild("State"))
local Kit = require(UI:WaitForChild("Kit"))
local Actions = require(UI:WaitForChild("Actions"))
local Theme = Kit.Theme
local C = Theme.Colors

local Panel = { Id = "Settings", Title = "Settings", Icon = "⚙️", Size = Vector2.new(720, 540) }
Panel.HasMusic = nil :: (() -> boolean)?
Panel.ReplayTutorial = nil :: (() -> ())?

local list: ScrollingFrame
local pending: { [string]: any } = {}
local saveToken = 0

local function queueSave(key: string, value: any)
	pending[key] = value
	saveToken += 1
	local token = saveToken
	task.delay(0.6, function()
		if token ~= saveToken then
			return
		end
		local payload = pending
		pending = {}
		Actions.CallWith({ Quiet = true, Key = "settings" }, "SaveSettings", payload)
	end)
end

local function settingRow(title: string, description: string, order: number): Frame
	local row = Kit.card(list, { Size = UDim2.new(1, -6, 0, 62), LayoutOrder = order })
	Kit.label(row, title, { Size = UDim2.new(1, -280, 0, 24), Position = UDim2.fromOffset(14, 8), TextSize = 17 })
	Kit.label(row, description, { Size = UDim2.new(1, -280, 0, 20), Position = UDim2.fromOffset(14, 34), TextSize = 13, Font = Theme.BodyFont, Color = C.SubText })
	return row
end

local CONTROLS = {
	{ "Move", "WASD / left stick / thumbstick" },
	{ "Jump · double jump · glide", "Space / A / jump button (hold while falling to glide)" },
	{ "Harvest, befriend, open", "Hold E / X / tap the prompt" },
	{ "Wind Dash · Star Leap · Shadow Sight", "Q · R · F (gamepad X · Y · D-pad up, or the on-screen buttons)" },
	{ "Menus", "B bag · C creatures · J quests · M worlds · U upgrades · N island · P players" },
	{ "Build mode", "Click / R2 place · R / L1 rotate · Esc / B stop" },
}

local function refresh()
	local data = State.Data
	if not data or not list then
		return
	end
	Kit.clear(list)
	local settings = data.Settings
	local sfx = settingRow("🔊 Sound effects", "Clicks, harvesting and rewards", 1)
	Kit.slider(sfx, settings.Sfx, function(value)
		queueSave("Sfx", value)
	end, { Size = UDim2.fromOffset(220, 14), Position = UDim2.new(1, -240, 0.5, -7) })
	if Panel.HasMusic and Panel.HasMusic() then
		local music = settingRow("🎵 Music", "Background music for each world", 2)
		Kit.slider(music, settings.Music, function(value)
			queueSave("Music", value)
		end, { Size = UDim2.fromOffset(220, 14), Position = UDim2.new(1, -240, 0.5, -7) })
	end
	local creatures = settingRow("🐾 Show other players' creatures", "Turn off on slower devices (your own always show)", 3)
	Kit.toggle(creatures, settings.ShowCreatures ~= false, function(value)
		queueSave("ShowCreatures", value)
	end, { Position = UDim2.new(1, -84, 0.5, -16) })
	local effects = settingRow("✨ Reduced effects", "Fewer particles - smoother on phones and older PCs", 4)
	Kit.toggle(effects, settings.ReducedEffects == true, function(value)
		queueSave("ReducedEffects", value)
	end, { Position = UDim2.new(1, -84, 0.5, -16) })
	local tutorial = settingRow("📘 Tutorial", "Show the first-time guide again", 5)
	Kit.button(tutorial, "Replay", { Style = "Primary", Size = UDim2.fromOffset(120, 38), Position = UDim2.new(1, -134, 0.5, -19), OnClick = function()
		if Panel.ReplayTutorial then
			Panel.ReplayTutorial()
		end
	end })

	Kit.label(list, "🎮 Controls", { Size = UDim2.new(1, -6, 0, 30), TextSize = 20, LayoutOrder = 10 })
	for index, control in CONTROLS do
		local row = Kit.card(list, { Size = UDim2.new(1, -6, 0, 0), AutoY = true, LayoutOrder = 10 + index, Color = C.Inset })
		Kit.padding(row, 6, 12)
		Kit.list(row, 2)
		Kit.label(row, control[1], { Size = UDim2.new(1, 0, 0, 20), TextSize = 15, LayoutOrder = 1 })
		Kit.label(row, control[2], { Size = UDim2.new(1, 0, 0, 0), AutoY = true, TextSize = 13, Font = Theme.BodyFont, Color = C.SubText, LayoutOrder = 2 })
	end
	Kit.label(list, "💾 Your progress is saved automatically while you play and when you leave.", { Size = UDim2.new(1, -6, 0, 0), AutoY = true, TextSize = 13, Color = C.Muted, LayoutOrder = 50 })
end

function Panel:Build(content: Frame)
	list = Kit.scroll(content, { Padding = 8 })
end

function Panel:Open()
	refresh()
end

return Panel
