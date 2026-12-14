--[[
	GameEvents
	Server-side gameplay event bus. Systems report what a player did; quests,
	achievements, community challenges and events listen. This keeps every
	system decoupled: adding a new listener never touches the sender.

	GameEvents.Fire(player, "Harvest", { Target = "cloud_cotton", World = "green", Amount = 3 })
]]

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Signal = require(Shared:WaitForChild("Util"):WaitForChild("Signal"))

local GameEvents = {}

GameEvents.Signal = Signal.new()

function GameEvents.Fire(player: Player, eventType: string, payload: { [string]: any }?)
	GameEvents.Signal:Fire(player, eventType, payload or {})
end

function GameEvents.Connect(callback: (Player, string, { [string]: any }) -> ())
	return GameEvents.Signal:Connect(callback)
end

return GameEvents
