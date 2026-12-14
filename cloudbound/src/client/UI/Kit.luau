--[[
	Kit
	Small UI component library used by every screen: labels, buttons with
	hover/press feedback, cards, scrolling lists, progress bars, tabs, sliders,
	toggles, text boxes and 3D model previews. Everything is sized in offset
	pixels and scaled by one UIScale (see Router) so it fits phones and PCs.
]]

local TweenService = game:GetService("TweenService")

local Theme = require(script.Parent:WaitForChild("Theme"))

local Kit = {}
Kit.Theme = Theme
Kit.ClickHook = nil :: (() -> ())?

local C = Theme.Colors

function Kit.make(class: string, props: { [string]: any }?, children: { Instance }?): any
	local inst = Instance.new(class)
	local parent = nil
	for key, value in props or {} do
		if key == "Parent" then
			parent = value
		else
			(inst :: any)[key] = value
		end
	end
	for _, child in children or {} do
		child.Parent = inst
	end
	if parent then
		inst.Parent = parent
	end
	return inst
end

function Kit.tween(inst: Instance, time: number, props: { [string]: any }, style: Enum.EasingStyle?, direction: Enum.EasingDirection?)
	local tween = TweenService:Create(inst, TweenInfo.new(time, style or Enum.EasingStyle.Quad, direction or Enum.EasingDirection.Out), props)
	tween:Play()
	return tween
end

function Kit.corner(inst: Instance, radius: number?)
	return Kit.make("UICorner", { CornerRadius = UDim.new(0, radius or Theme.Corner), Parent = inst })
end

function Kit.stroke(inst: Instance, color: Color3?, thickness: number?, transparency: number?)
	return Kit.make("UIStroke", {
		Color = color or C.Stroke,
		Thickness = thickness or 1.5,
		Transparency = transparency or 0.6,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		Parent = inst,
	})
end

function Kit.padding(inst: Instance, all: number, horizontal: number?)
	local h = horizontal or all
	return Kit.make("UIPadding", {
		PaddingTop = UDim.new(0, all),
		PaddingBottom = UDim.new(0, all),
		PaddingLeft = UDim.new(0, h),
		PaddingRight = UDim.new(0, h),
		Parent = inst,
	})
end

function Kit.list(inst: Instance, padding: number?, horizontal: boolean?, align: Enum.HorizontalAlignment?, valign: Enum.VerticalAlignment?)
	return Kit.make("UIListLayout", {
		Padding = UDim.new(0, padding or 8),
		FillDirection = if horizontal then Enum.FillDirection.Horizontal else Enum.FillDirection.Vertical,
		HorizontalAlignment = align or Enum.HorizontalAlignment.Left,
		VerticalAlignment = valign or Enum.VerticalAlignment.Top,
		SortOrder = Enum.SortOrder.LayoutOrder,
		Parent = inst,
	})
end

function Kit.grid(inst: Instance, cell: Vector2, padding: number?)
	return Kit.make("UIGridLayout", {
		CellSize = UDim2.fromOffset(cell.X, cell.Y),
		CellPadding = UDim2.fromOffset(padding or 8, padding or 8),
		SortOrder = Enum.SortOrder.LayoutOrder,
		Parent = inst,
	})
end

export type LabelOptions = {
	Size: UDim2?,
	Position: UDim2?,
	AnchorPoint: Vector2?,
	TextSize: number?,
	Color: Color3?,
	Font: Enum.Font?,
	XAlign: Enum.TextXAlignment?,
	YAlign: Enum.TextYAlignment?,
	Wrap: boolean?,
	AutoY: boolean?,
	AutoX: boolean?,
	Name: string?,
	LayoutOrder: number?,
	Rich: boolean?,
	Stroke: boolean?,
	ZIndex: number?,
}

function Kit.label(parent: Instance?, text: string, opts: LabelOptions?): TextLabel
	local o = opts or {}
	local label = Kit.make("TextLabel", {
		Name = o.Name or "Label",
		BackgroundTransparency = 1,
		Size = o.Size or UDim2.new(1, 0, 0, (o.TextSize or 18) + 6),
		Position = o.Position or UDim2.new(),
		AnchorPoint = o.AnchorPoint or Vector2.zero,
		Text = text,
		TextSize = o.TextSize or 18,
		TextColor3 = o.Color or C.Text,
		Font = o.Font or Theme.Font,
		TextXAlignment = o.XAlign or Enum.TextXAlignment.Left,
		TextYAlignment = o.YAlign or Enum.TextYAlignment.Center,
		TextWrapped = o.Wrap == true,
		RichText = o.Rich == true,
		LayoutOrder = o.LayoutOrder or 0,
		ZIndex = o.ZIndex or 1,
	})
	if o.AutoY then
		label.AutomaticSize = Enum.AutomaticSize.Y
		label.Size = UDim2.new(label.Size.X.Scale, label.Size.X.Offset, 0, 0)
		label.TextWrapped = true
	elseif o.AutoX then
		label.AutomaticSize = Enum.AutomaticSize.X
		label.Size = UDim2.new(0, 0, label.Size.Y.Scale, label.Size.Y.Offset)
	end
	if o.Stroke then
		Kit.make("UIStroke", { Thickness = 1.5, Transparency = 0.45, Color = Color3.new(0, 0, 0), Parent = label })
	end
	label.Parent = parent
	return label
end

local STYLE_COLORS = {
	Primary = C.Primary,
	Secondary = C.Secondary,
	Success = C.Success,
	Danger = C.Danger,
	Gold = C.Gold,
	Ghost = C.Ghost,
	Card = C.Card,
}

local function lighten(color: Color3, amount: number): Color3
	return color:Lerp(Color3.new(1, 1, 1), amount)
end

export type ButtonOptions = {
	Style: string?,
	Size: UDim2?,
	Position: UDim2?,
	AnchorPoint: Vector2?,
	TextSize: number?,
	OnClick: (() -> ())?,
	LayoutOrder: number?,
	Name: string?,
	TextColor: Color3?,
	ZIndex: number?,
	Font: Enum.Font?,
}

function Kit.button(parent: Instance?, text: string, opts: ButtonOptions?): TextButton
	local o = opts or {}
	local base = STYLE_COLORS[o.Style or "Primary"] or C.Primary
	local button = Kit.make("TextButton", {
		Name = o.Name or "Button",
		AutoButtonColor = false,
		BackgroundColor3 = base,
		Size = o.Size or UDim2.fromOffset(140, 40),
		Position = o.Position or UDim2.new(),
		AnchorPoint = o.AnchorPoint or Vector2.zero,
		Text = text,
		TextSize = o.TextSize or 18,
		TextColor3 = o.TextColor or (if o.Style == "Gold" then Color3.fromRGB(70, 50, 10) else C.Text),
		Font = o.Font or Theme.Font,
		TextWrapped = true,
		LayoutOrder = o.LayoutOrder or 0,
		ZIndex = o.ZIndex or 1,
	})
	button:SetAttribute("BaseColor", base)
	Kit.corner(button, Theme.SmallCorner)
	local scale = Kit.make("UIScale", { Parent = button })
	Kit.make("UIStroke", {
		Color = Color3.new(0, 0, 0),
		Transparency = 0.75,
		Thickness = 1.5,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		Parent = button,
	})
	button.MouseEnter:Connect(function()
		if button:GetAttribute("Disabled") then
			return
		end
		Kit.tween(button, 0.12, { BackgroundColor3 = lighten(button:GetAttribute("BaseColor") :: Color3, 0.15) })
	end)
	button.MouseLeave:Connect(function()
		if button:GetAttribute("Disabled") then
			return
		end
		Kit.tween(button, 0.12, { BackgroundColor3 = button:GetAttribute("BaseColor") :: Color3 })
		Kit.tween(scale, 0.1, { Scale = 1 })
	end)
	button.MouseButton1Down:Connect(function()
		if not button:GetAttribute("Disabled") then
			Kit.tween(scale, 0.06, { Scale = 0.94 })
		end
	end)
	button.MouseButton1Up:Connect(function()
		Kit.tween(scale, 0.1, { Scale = 1 })
	end)
	button.Activated:Connect(function()
		if button:GetAttribute("Disabled") then
			return
		end
		if Kit.ClickHook then
			Kit.ClickHook()
		end
		if o.OnClick then
			task.spawn(o.OnClick)
		end
	end)
	button.Parent = parent
	return button
end

-- Greys a button out (it stays readable and explains why through its text)
function Kit.setEnabled(button: TextButton, enabled: boolean)
	button:SetAttribute("Disabled", not enabled)
	local base = button:GetAttribute("BaseColor") :: Color3
	button.BackgroundColor3 = if enabled then base else C.Ghost
	button.TextTransparency = if enabled then 0 else 0.35
	button.AutoButtonColor = false
end

function Kit.setStyle(button: TextButton, style: string)
	local base = STYLE_COLORS[style] or C.Primary
	button:SetAttribute("BaseColor", base)
	if not button:GetAttribute("Disabled") then
		button.BackgroundColor3 = base
	end
	button.TextColor3 = if style == "Gold" then Color3.fromRGB(70, 50, 10) else C.Text
end

export type CardOptions = {
	Size: UDim2?,
	Position: UDim2?,
	Color: Color3?,
	LayoutOrder: number?,
	AutoY: boolean?,
	Name: string?,
	Transparency: number?,
	Stroke: Color3?,
	Padding: number?,
}

function Kit.card(parent: Instance?, opts: CardOptions?): Frame
	local o = opts or {}
	local card = Kit.make("Frame", {
		Name = o.Name or "Card",
		BackgroundColor3 = o.Color or C.Card,
		BackgroundTransparency = o.Transparency or 0,
		Size = o.Size or UDim2.new(1, 0, 0, 80),
		Position = o.Position or UDim2.new(),
		LayoutOrder = o.LayoutOrder or 0,
		BorderSizePixel = 0,
	})
	if o.AutoY then
		card.AutomaticSize = Enum.AutomaticSize.Y
		card.Size = UDim2.new(card.Size.X.Scale, card.Size.X.Offset, 0, card.Size.Y.Offset)
	end
	Kit.corner(card, Theme.SmallCorner)
	if o.Stroke then
		Kit.stroke(card, o.Stroke, 2, 0.2)
	end
	if o.Padding then
		Kit.padding(card, o.Padding)
	end
	card.Parent = parent
	return card
end

function Kit.scroll(parent: Instance?, opts: { Size: UDim2?, Position: UDim2?, Padding: number?, Horizontal: boolean?, Grid: Vector2?, Name: string? }?): ScrollingFrame
	local o = opts or {}
	local frame = Kit.make("ScrollingFrame", {
		Name = o.Name or "Scroll",
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Size = o.Size or UDim2.fromScale(1, 1),
		Position = o.Position or UDim2.new(),
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = if o.Horizontal then Enum.AutomaticSize.X else Enum.AutomaticSize.Y,
		ScrollingDirection = if o.Horizontal then Enum.ScrollingDirection.X else Enum.ScrollingDirection.Y,
		ScrollBarThickness = 6,
		ScrollBarImageColor3 = C.Stroke,
		ScrollBarImageTransparency = 0.3,
		VerticalScrollBarInset = Enum.ScrollBarInset.ScrollBar,
	})
	if o.Grid then
		Kit.grid(frame, o.Grid, o.Padding)
	else
		Kit.list(frame, o.Padding or 8, o.Horizontal)
	end
	Kit.make("UIPadding", {
		PaddingTop = UDim.new(0, 2),
		PaddingBottom = UDim.new(0, 6),
		PaddingLeft = UDim.new(0, 2),
		PaddingRight = UDim.new(0, 4),
		Parent = frame,
	})
	frame.Parent = parent
	return frame
end

-- Removes every GuiObject child (layouts and paddings stay)
function Kit.clear(container: Instance)
	for _, child in container:GetChildren() do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end
end

export type Progress = { Frame: Frame, Fill: Frame, Label: TextLabel, Set: (self: Progress, fraction: number, text: string?) -> () }

function Kit.progress(parent: Instance?, opts: { Size: UDim2?, Color: Color3?, Position: UDim2?, LayoutOrder: number?, TextSize: number? }?): Progress
	local o = opts or {}
	local frame = Kit.make("Frame", {
		Name = "Progress",
		BackgroundColor3 = C.Inset,
		Size = o.Size or UDim2.new(1, 0, 0, 18),
		Position = o.Position or UDim2.new(),
		LayoutOrder = o.LayoutOrder or 0,
		BorderSizePixel = 0,
		ClipsDescendants = true,
	})
	Kit.corner(frame, 8)
	local fill = Kit.make("Frame", {
		Name = "Fill",
		BackgroundColor3 = o.Color or C.Primary,
		Size = UDim2.fromScale(0, 1),
		BorderSizePixel = 0,
		Parent = frame,
	})
	Kit.corner(fill, 8)
	local label = Kit.label(frame, "", {
		Size = UDim2.fromScale(1, 1),
		TextSize = o.TextSize or 13,
		XAlign = Enum.TextXAlignment.Center,
		Stroke = true,
		ZIndex = 2,
	})
	local progress = { Frame = frame, Fill = fill, Label = label } :: any
	function progress:Set(fraction: number, text: string?)
		local f = math.clamp(fraction, 0, 1)
		Kit.tween(fill, 0.25, { Size = UDim2.fromScale(f, 1) })
		label.Text = text or ""
	end
	frame.Parent = parent
	return progress
end

export type Tabs = { Frame: Frame, Select: (self: Tabs, id: string) -> (), Selected: string? }

function Kit.tabs(parent: Instance?, items: { { Id: string, Text: string } }, onSelect: (string) -> (), opts: { Size: UDim2?, Position: UDim2?, TabWidth: number? }?): Tabs
	local o = opts or {}
	local frame = Kit.make("ScrollingFrame", {
		Name = "Tabs",
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Size = o.Size or UDim2.new(1, 0, 0, 38),
		Position = o.Position or UDim2.new(),
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.X,
		ScrollingDirection = Enum.ScrollingDirection.X,
		ScrollBarThickness = 0,
	})
	Kit.list(frame, 6, true)
	local tabs = { Frame = frame, Selected = nil } :: any
	local buttons = {}
	function tabs:Select(id: string)
		tabs.Selected = id
		for tabId, button in buttons do
			Kit.setStyle(button, if tabId == id then "Primary" else "Card")
		end
		onSelect(id)
	end
	for index, item in items do
		local button = Kit.button(frame, item.Text, {
			Style = "Card",
			Size = UDim2.new(0, o.TabWidth or 120, 1, -4),
			TextSize = 16,
			LayoutOrder = index,
			OnClick = function()
				tabs:Select(item.Id)
			end,
		})
		buttons[item.Id] = button
	end
	frame.Parent = parent
	return tabs
end

function Kit.textbox(parent: Instance?, opts: { Size: UDim2?, Placeholder: string?, Text: string?, Numeric: boolean?, LayoutOrder: number?, Position: UDim2? }?): TextBox
	local o = opts or {}
	local box = Kit.make("TextBox", {
		BackgroundColor3 = C.Inset,
		Size = o.Size or UDim2.fromOffset(120, 36),
		Position = o.Position or UDim2.new(),
		PlaceholderText = o.Placeholder or "",
		PlaceholderColor3 = C.Muted,
		Text = o.Text or "",
		TextColor3 = C.Text,
		TextSize = 18,
		Font = Theme.Font,
		ClearTextOnFocus = false,
		LayoutOrder = o.LayoutOrder or 0,
	})
	Kit.corner(box, 8)
	Kit.stroke(box)
	if o.Numeric then
		box:GetPropertyChangedSignal("Text"):Connect(function()
			local cleaned = box.Text:gsub("[^%d]", "")
			if #cleaned > 15 then
				cleaned = cleaned:sub(1, 15)
			end
			if cleaned ~= box.Text then
				box.Text = cleaned
			end
		end)
	end
	box.Parent = parent
	return box
end

function Kit.toggle(parent: Instance?, value: boolean, onChanged: (boolean) -> (), opts: { LayoutOrder: number?, Position: UDim2?, AnchorPoint: Vector2? }?): TextButton
	local o = opts or {}
	local state = value
	local button = Kit.button(parent, "", {
		Style = if state then "Success" else "Ghost",
		Size = UDim2.fromOffset(64, 32),
		LayoutOrder = o.LayoutOrder,
		Position = o.Position,
		AnchorPoint = o.AnchorPoint,
	})
	local knob = Kit.make("Frame", {
		BackgroundColor3 = Color3.new(1, 1, 1),
		Size = UDim2.fromOffset(24, 24),
		AnchorPoint = Vector2.new(0, 0.5),
		Position = if state then UDim2.new(1, -28, 0.5, 0) else UDim2.new(0, 4, 0.5, 0),
		Parent = button,
	})
	Kit.corner(knob, 12)
	button.Activated:Connect(function()
		state = not state
		Kit.setStyle(button, if state then "Success" else "Ghost")
		Kit.tween(knob, 0.15, { Position = if state then UDim2.new(1, -28, 0.5, 0) else UDim2.new(0, 4, 0.5, 0) })
		onChanged(state)
	end)
	return button
end

function Kit.slider(parent: Instance?, value: number, onChanged: (number) -> (), opts: { Size: UDim2?, LayoutOrder: number?, Position: UDim2?, AnchorPoint: Vector2? }?): Frame
	local o = opts or {}
	local UserInputService = game:GetService("UserInputService")
	local bar = Kit.make("TextButton", {
		Text = "",
		AutoButtonColor = false,
		BackgroundColor3 = C.Inset,
		Size = o.Size or UDim2.fromOffset(220, 14),
		Position = o.Position or UDim2.new(),
		AnchorPoint = o.AnchorPoint or Vector2.zero,
		LayoutOrder = o.LayoutOrder or 0,
	})
	Kit.corner(bar, 7)
	local fill = Kit.make("Frame", { BackgroundColor3 = C.Primary, Size = UDim2.fromScale(value, 1), Parent = bar })
	Kit.corner(fill, 7)
	local knob = Kit.make("Frame", {
		BackgroundColor3 = Color3.new(1, 1, 1),
		Size = UDim2.fromOffset(22, 22),
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(value, 0, 0.5, 0),
		Parent = bar,
	})
	Kit.corner(knob, 11)
	local dragging = false
	local function setFromX(x: number)
		local fraction = math.clamp((x - bar.AbsolutePosition.X) / math.max(bar.AbsoluteSize.X, 1), 0, 1)
		fraction = math.floor(fraction * 20 + 0.5) / 20
		fill.Size = UDim2.fromScale(fraction, 1)
		knob.Position = UDim2.new(fraction, 0, 0.5, 0)
		onChanged(fraction)
	end
	bar.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = true
			setFromX(input.Position.X)
		end
	end)
	UserInputService.InputChanged:Connect(function(input)
		if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
			setFromX(input.Position.X)
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = false
		end
	end)
	bar.Parent = parent
	return bar
end

-- 3D preview of a model inside the UI
function Kit.viewport(parent: Instance?, model: Model?, opts: { Size: UDim2?, Position: UDim2?, LayoutOrder: number?, Angle: number?, Background: Color3? }?): ViewportFrame
	local o = opts or {}
	local viewport = Kit.make("ViewportFrame", {
		BackgroundColor3 = o.Background or C.Inset,
		BackgroundTransparency = if o.Background then 0 else 0.2,
		Size = o.Size or UDim2.fromOffset(90, 90),
		Position = o.Position or UDim2.new(),
		LayoutOrder = o.LayoutOrder or 0,
		Ambient = Color3.fromRGB(170, 170, 190),
		LightColor = Color3.fromRGB(255, 250, 240),
		LightDirection = Vector3.new(-1, -2, -1.5),
	})
	Kit.corner(viewport, Theme.SmallCorner)
	if model then
		local camera = Instance.new("Camera")
		camera.FieldOfView = 40
		camera.Parent = viewport
		viewport.CurrentCamera = camera
		model.Parent = viewport
		local cf, size = model:GetBoundingBox()
		local radius = size.Magnitude / 2
		local distance = radius / math.tan(math.rad(camera.FieldOfView / 2)) * 1.05
		local angle = o.Angle or math.rad(205)
		local offset = Vector3.new(math.sin(angle), 0.35, math.cos(angle)).Unit * distance
		camera.CFrame = CFrame.lookAt(cf.Position + offset, cf.Position)
	end
	viewport.Parent = parent
	return viewport
end

-- A two-line row: icon + title/subtitle on the left, free space on the right
function Kit.row(parent: Instance?, icon: string, title: string, subtitle: string?, opts: { LayoutOrder: number?, Height: number?, Color: Color3? }?): Frame
	local o = opts or {}
	local card = Kit.card(parent, { Size = UDim2.new(1, -4, 0, o.Height or 64), LayoutOrder = o.LayoutOrder, Color = o.Color })
	Kit.label(card, icon, { Size = UDim2.fromOffset(48, 48), Position = UDim2.fromOffset(8, (o.Height or 64) / 2 - 24), TextSize = 30, XAlign = Enum.TextXAlignment.Center, Name = "Icon" })
	Kit.label(card, title, { Size = UDim2.new(0.6, -60, 0, 24), Position = UDim2.fromOffset(62, if subtitle then 8 else (o.Height or 64) / 2 - 12), TextSize = 18, Name = "Title" })
	if subtitle then
		Kit.label(card, subtitle, { Size = UDim2.new(0.62, -60, 0, (o.Height or 64) - 36), Position = UDim2.fromOffset(62, 32), TextSize = 14, Color = C.SubText, Font = Theme.BodyFont, Wrap = true, YAlign = Enum.TextYAlignment.Top, Name = "Subtitle" })
	end
	return card
end

return Kit
