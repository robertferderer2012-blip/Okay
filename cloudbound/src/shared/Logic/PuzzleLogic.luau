--[[
	PuzzleLogic
	Shared puzzle constants so the server (rules) and client (visuals) agree.
]]

local PuzzleLogic = {}

PuzzleLogic.Palette = {
	Color3.fromRGB(255, 90, 90),
	Color3.fromRGB(90, 160, 255),
	Color3.fromRGB(110, 220, 110),
	Color3.fromRGB(255, 210, 70),
	Color3.fromRGB(190, 110, 255),
	Color3.fromRGB(255, 150, 60),
}

-- Colors puzzles cycle every gem through the first COLOR_CYCLE palette colors
PuzzleLogic.ColorCycle = 4

-- Plates stay pressed this long after you step off (so plate puzzles work solo)
PuzzleLogic.PlateLinger = 6

return PuzzleLogic
