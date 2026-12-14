--[[
	Theme
	One place for the UI look: colors, fonts and sizes.
]]

local function c(r, g, b)
	return Color3.fromRGB(r, g, b)
end

local Theme = {}

Theme.Font = Enum.Font.FredokaOne
Theme.BodyFont = Enum.Font.GothamMedium
Theme.BoldFont = Enum.Font.GothamBold

Theme.Colors = {
	Panel = c(30, 40, 72),
	PanelDark = c(22, 29, 54),
	Card = c(44, 56, 96),
	CardHover = c(54, 68, 114),
	Inset = c(25, 33, 60),
	Stroke = c(120, 150, 230),
	Text = c(255, 255, 255),
	SubText = c(190, 203, 235),
	Muted = c(130, 142, 180),
	Primary = c(84, 170, 255),
	Secondary = c(98, 110, 160),
	Success = c(88, 205, 120),
	Danger = c(240, 94, 108),
	Warning = c(255, 190, 80),
	Gold = c(255, 205, 70),
	Crystal = c(140, 215, 255),
	Star = c(255, 230, 140),
	XP = c(140, 230, 120),
	Ghost = c(60, 74, 120),
}

Theme.KindColors = {
	Info = c(84, 170, 255),
	Success = c(88, 205, 120),
	Error = c(240, 94, 108),
	Reward = c(255, 205, 70),
	Discovery = c(170, 130, 255),
	Rare = c(255, 140, 220),
	Social = c(110, 220, 210),
	Quest = c(255, 170, 90),
}

Theme.KindIcons = {
	Info = "💬",
	Success = "✅",
	Error = "⚠️",
	Reward = "🎁",
	Discovery = "🧭",
	Rare = "✨",
	Social = "👋",
	Quest = "📜",
}

Theme.Corner = 14
Theme.SmallCorner = 10

return Theme
