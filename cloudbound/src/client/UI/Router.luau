--[[
	Router
	Owns the root ScreenGui, the responsive UIScale, the panel windows (one
	main panel open at a time) and modal dialogs (confirmations, prompts).

	A panel module looks like:
		{ Id, Title, Icon, Size = Vector2, Build(self, content, router), Open(self, args)?, Close(self)? }
]]

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Kit = require(script.Parent:WaitForChild("Kit"))
local Theme = Kit.Theme
local C = Theme.Colors

local Router = {}

local player = Players.LocalPlayer
local panels: { [string]: any } = {}
local windows: { [string]: Frame } = {}
local built: { [string]: boolean } = {}
local current: string? = nil
local modalCount = 0

Router.Gui = nil :: ScreenGui?
Router.Scale = nil :: UIScale?
Router.Layers = {} :: { [string]: Frame }
Router.OpenChanged = nil :: any

local Signal = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Util"):WaitForChild("Signal"))
Router.OpenChanged = Signal.new() -- (panelId or nil)

function Router.IsTouch(): boolean
	return UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
end

local function updateScale()
	local camera = Workspace.CurrentCamera
	if not camera or not Router.Scale then
		return
	end
	local viewport = camera.ViewportSize
	local scale = math.min(viewport.X / 1180, viewport.Y / 660)
	Router.Scale.Scale = math.clamp(scale, 0.5, 1.35)
end

function Router.Init()
	local gui = Instance.new("ScreenGui")
	gui.Name = "CloudboundUI"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	Router.Gui = gui

	-- The scaled canvas: everything is laid out for ~1180x660 and scaled to the device
	local canvas = Instance.new("Frame")
	canvas.Name = "Canvas"
	canvas.BackgroundTransparency = 1
	canvas.AnchorPoint = Vector2.new(0.5, 0.5)
	canvas.Position = UDim2.fromScale(0.5, 0.5)
	canvas.Size = UDim2.fromScale(1, 1)
	canvas.Parent = gui
	local scale = Instance.new("UIScale")
	scale.Parent = canvas
	Router.Scale = scale

	-- The canvas is sized in "design pixels": screen size / scale
	local function resize()
		updateScale()
		local s = scale.Scale
		canvas.Size = UDim2.new(1 / s, 0, 1 / s, 0)
	end
	resize()
	if Workspace.CurrentCamera then
		Workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(resize)
	end
	Workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(function()
		if Workspace.CurrentCamera then
			Workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(resize)
			resize()
		end
	end)

	for index, name in { "World", "Hud", "Panels", "Modals", "Toasts" } do
		local layer = Instance.new("Frame")
		layer.Name = name
		layer.BackgroundTransparency = 1
		layer.Size = UDim2.fromScale(1, 1)
		layer.ZIndex = index
		layer.Parent = canvas
		Router.Layers[name] = layer
	end
	gui.Parent = player:WaitForChild("PlayerGui")

	UserInputService.InputBegan:Connect(function(input, processed)
		if input.KeyCode == Enum.KeyCode.Escape or input.KeyCode == Enum.KeyCode.ButtonB then
			if current and modalCount == 0 then
				Router.Close()
			end
		end
		if processed then
			return
		end
	end)
end

function Router.Register(panel)
	panels[panel.Id] = panel
end

function Router.Get(id: string)
	return panels[id]
end

function Router.Current(): string?
	return current
end

local function buildWindow(panel): Frame
	local size = panel.Size or Vector2.new(760, 480)
	local window = Kit.make("Frame", {
		Name = panel.Id,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(size.X, size.Y),
		BackgroundColor3 = C.Panel,
		Visible = false,
		Parent = Router.Layers.Panels,
	})
	Kit.corner(window, Theme.Corner)
	Kit.stroke(window, C.Stroke, 2, 0.5)
	Kit.make("UIGradient", {
		Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(200, 210, 235)),
		Rotation = 90,
		Parent = window,
	})
	local scale = Kit.make("UIScale", { Name = "PopScale", Parent = window })
	scale.Scale = 1

	local header = Kit.make("Frame", {
		Name = "Header",
		BackgroundColor3 = C.PanelDark,
		Size = UDim2.new(1, 0, 0, 52),
		Parent = window,
	})
	Kit.corner(header, Theme.Corner)
	Kit.make("Frame", { -- squares off the header's bottom corners
		BackgroundColor3 = C.PanelDark,
		BorderSizePixel = 0,
		Size = UDim2.new(1, 0, 0, 14),
		Position = UDim2.new(0, 0, 1, -14),
		Parent = header,
	})
	Kit.label(header, (panel.Icon or "") .. "  " .. panel.Title, {
		Size = UDim2.new(1, -80, 1, 0),
		Position = UDim2.fromOffset(18, 0),
		TextSize = 26,
		Name = "Title",
	})
	Kit.button(header, "✕", {
		Style = "Danger",
		Size = UDim2.fromOffset(40, 40),
		Position = UDim2.new(1, -46, 0, 6),
		TextSize = 20,
		OnClick = function()
			Router.Close()
		end,
	})
	Kit.make("Frame", {
		Name = "Content",
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(14, 62),
		Size = UDim2.new(1, -28, 1, -74),
		Parent = window,
	})
	return window
end

function Router.Open(id: string, args: any?)
	local panel = panels[id]
	if not panel then
		warn("[Router] unknown panel " .. id)
		return
	end
	if current and current ~= id then
		Router.Close(true)
	end
	local window = windows[id]
	if not window then
		window = buildWindow(panel)
		windows[id] = window
	end
	local content = window:FindFirstChild("Content") :: Frame
	if not built[id] then
		built[id] = true
		local ok, err = pcall(panel.Build, panel, content, Router)
		if not ok then
			warn("[Router] building " .. id .. " failed: " .. tostring(err))
		end
	end
	current = id
	window.Visible = true
	local popScale = window:FindFirstChild("PopScale") :: UIScale
	popScale.Scale = 0.9
	Kit.tween(popScale, 0.18, { Scale = 1 }, Enum.EasingStyle.Back)
	if panel.Open then
		local ok, err = pcall(panel.Open, panel, args)
		if not ok then
			warn("[Router] opening " .. id .. " failed: " .. tostring(err))
		end
	end
	Router.OpenChanged:Fire(id)
end

function Router.Close(silent: boolean?)
	if not current then
		return
	end
	local id = current
	local panel = panels[id]
	local window = windows[id]
	current = nil
	if window then
		window.Visible = false
	end
	if panel and panel.Close then
		pcall(panel.Close, panel, silent)
	end
	if not silent then
		Router.OpenChanged:Fire(nil)
	end
	GuiService.SelectedObject = nil
end

function Router.Toggle(id: string, args: any?)
	if current == id then
		Router.Close()
	else
		Router.Open(id, args)
	end
end

function Router.IsOpen(id: string): boolean
	return current == id
end

----------------------------------------------------------------------------------------------------
-- Modals
----------------------------------------------------------------------------------------------------

export type ConfirmOptions = {
	Title: string,
	Body: string,
	ConfirmText: string?,
	CancelText: string?,
	Style: string?,
	Delay: number?, -- seconds before Confirm can be pressed (important decisions)
	Height: number?,
}

function Router.Modal(width: number, height: number): (Frame, () -> ())
	modalCount += 1
	local shade = Kit.make("TextButton", {
		Name = "Shade",
		Text = "",
		AutoButtonColor = false,
		BackgroundColor3 = Color3.new(0, 0, 0),
		BackgroundTransparency = 0.45,
		Size = UDim2.fromScale(1, 1),
		Parent = Router.Layers.Modals,
	})
	local box = Kit.make("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(width, height),
		BackgroundColor3 = C.Panel,
		Parent = shade,
	})
	Kit.corner(box, Theme.Corner)
	Kit.stroke(box, C.Stroke, 2, 0.4)
	local scale = Kit.make("UIScale", { Scale = 0.85, Parent = box })
	Kit.tween(scale, 0.18, { Scale = 1 }, Enum.EasingStyle.Back)
	local closed = false
	local function close()
		if closed then
			return
		end
		closed = true
		modalCount -= 1
		shade:Destroy()
	end
	return box, close
end

function Router.Confirm(opts: ConfirmOptions, onConfirm: () -> (), onCancel: (() -> ())?)
	local height = opts.Height or 250
	local box, close = Router.Modal(520, height)
	Kit.label(box, opts.Title, { Size = UDim2.new(1, -40, 0, 36), Position = UDim2.fromOffset(20, 16), TextSize = 26 })
	Kit.label(box, opts.Body, {
		Size = UDim2.new(1, -40, 1, -130),
		Position = UDim2.fromOffset(20, 58),
		TextSize = 17,
		Font = Theme.BodyFont,
		Color = C.SubText,
		Wrap = true,
		Rich = true,
		YAlign = Enum.TextYAlignment.Top,
	})
	Kit.button(box, opts.CancelText or "Cancel", {
		Style = "Secondary",
		Size = UDim2.fromOffset(200, 46),
		Position = UDim2.new(0.5, -210, 1, -62),
		OnClick = function()
			close()
			if onCancel then
				onCancel()
			end
		end,
	})
	local confirmText = opts.ConfirmText or "Confirm"
	local confirm = Kit.button(box, confirmText, {
		Style = opts.Style or "Success",
		Size = UDim2.fromOffset(200, 46),
		Position = UDim2.new(0.5, 10, 1, -62),
		OnClick = function()
			close()
			onConfirm()
		end,
	})
	local delay = opts.Delay or 0
	if delay > 0 then
		Kit.setEnabled(confirm, false)
		task.spawn(function()
			for remaining = math.ceil(delay), 1, -1 do
				if not confirm.Parent then
					return
				end
				confirm.Text = string.format("%s (%d)", confirmText, remaining)
				task.wait(1)
			end
			if confirm.Parent then
				confirm.Text = confirmText
				Kit.setEnabled(confirm, true)
			end
		end)
	end
	return close
end

-- Simple number prompt (used for selling / trade amounts)
function Router.PromptNumber(title: string, body: string, default: number, max: number, onDone: (number) -> ())
	local box, close = Router.Modal(460, 240)
	Kit.label(box, title, { Size = UDim2.new(1, -40, 0, 34), Position = UDim2.fromOffset(20, 14), TextSize = 24 })
	Kit.label(box, body, { Size = UDim2.new(1, -40, 0, 22), Position = UDim2.fromOffset(20, 50), TextSize = 15, Font = Theme.BodyFont, Color = C.SubText })
	local input = Kit.textbox(box, { Size = UDim2.new(1, -150, 0, 42), Position = UDim2.fromOffset(20, 88), Text = tostring(default), Numeric = true })
	Kit.button(box, "Max", { Style = "Secondary", Size = UDim2.fromOffset(100, 42), Position = UDim2.new(1, -120, 0, 88), OnClick = function()
		input.Text = tostring(max)
	end })
	Kit.button(box, "Cancel", { Style = "Secondary", Size = UDim2.fromOffset(190, 44), Position = UDim2.new(0.5, -200, 1, -58), OnClick = close })
	Kit.button(box, "OK", { Style = "Success", Size = UDim2.fromOffset(190, 44), Position = UDim2.new(0.5, 10, 1, -58), OnClick = function()
		local value = math.clamp(math.floor(tonumber(input.Text) or 0), 0, max)
		close()
		if value > 0 then
			onDone(value)
		end
	end })
end

return Router
