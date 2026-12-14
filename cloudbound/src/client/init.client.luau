--[[
	Cloudbound client bootstrap
	Creates the UI root, registers every panel, then initializes and starts
	each controller. Every step is isolated: one failing module is reported
	in the output but never stops the rest of the game from working.
]]

local Client = script
local UI = Client:WaitForChild("UI")
local Controllers = Client:WaitForChild("Controllers")

local function safeRequire(module: Instance): any
	local ok, result = pcall(require, module)
	if not ok then
		warn("[Cloudbound] failed to load " .. module:GetFullName() .. ": " .. tostring(result))
		return nil
	end
	return result
end

local function step(name: string, fn: () -> ())
	local ok, err = pcall(fn)
	if not ok then
		warn("[Cloudbound] " .. name .. " failed: " .. tostring(err))
	end
end

local State = safeRequire(Client:WaitForChild("State"))
local Router = safeRequire(UI:WaitForChild("Router"))

local Feedback = safeRequire(Controllers:WaitForChild("FeedbackController"))
local Hud = safeRequire(Controllers:WaitForChild("HudController"))
local World = safeRequire(Controllers:WaitForChild("WorldController"))
local Ambient = safeRequire(Controllers:WaitForChild("AmbientAnimator"))
local Creatures = safeRequire(Controllers:WaitForChild("CreatureController"))
local Abilities = safeRequire(Controllers:WaitForChild("AbilityController"))
local Building = safeRequire(Controllers:WaitForChild("BuildController"))
local Tutorial = safeRequire(Controllers:WaitForChild("TutorialController"))

step("Router", Router.Init)
step("State", State.Start)

-- Panels ------------------------------------------------------------------------------------------
local panels = {}
for _, module in UI:WaitForChild("Panels"):GetChildren() do
	if module:IsA("ModuleScript") then
		local panel = safeRequire(module)
		if panel and panel.Id then
			panels[panel.Id] = panel
			Router.Register(panel)
		end
	end
end

-- Controllers: Init (create UI, no server traffic) -------------------------------------------------
step("Feedback.Init", Feedback.Init)
step("Hud.Init", Hud.Init)
step("World.Init", function()
	World.Init(Feedback)
end)
step("Creatures.Init", function()
	Creatures.Init(World)
end)
step("Abilities.Init", function()
	Abilities.Init(Feedback, World, Creatures)
	Abilities.SetBlocker(Building.IsActive)
end)
step("Building.Init", function()
	Building.Init(Feedback)
end)
step("Tutorial.Init", function()
	Tutorial.Init(Feedback)
end)

-- Cross-module wiring ------------------------------------------------------------------------------
if panels.Island then
	panels.Island.BuildController = Building
end
if panels.Trade then
	panels.Trade.Toast = Feedback.Toast
	step("Trade.Start", function()
		panels.Trade.Start(Router)
	end)
end
if panels.Dialog then
	step("Dialog.Start", function()
		panels.Dialog.Start(Router)
	end)
end
if panels.Settings then
	panels.Settings.HasMusic = Feedback.HasMusic
	panels.Settings.ReplayTutorial = Tutorial.Replay
end

-- Controllers: Start --------------------------------------------------------------------------------
step("Feedback.Start", Feedback.Start)
step("Hud.Start", Hud.Start)
step("World.Start", World.Start)
step("Ambient.Start", Ambient.Start)
step("Creatures.Start", function()
	task.spawn(Creatures.Start) -- waits for the islands folder
end)
step("Abilities.Start", Abilities.Start)
step("Building.Start", Building.Start)
step("Tutorial.Start", Tutorial.Start)
