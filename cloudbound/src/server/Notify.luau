--[[
	Notify
	Server -> client notifications and effects in one place, so messaging stays
	consistent (and honest: only real events produce notifications).
]]

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Net = require(Shared:WaitForChild("Net"))

local Notify = {}

export type Kind = "Info" | "Success" | "Error" | "Reward" | "Discovery" | "Rare" | "Social" | "Quest"

local throttles: { [Player]: { [string]: number } } = {}
game:GetService("Players").PlayerRemoving:Connect(function(player)
	throttles[player] = nil
end)

-- extra.Throttle = "<key>" suppresses repeats of the same message kind for a few seconds
function Notify.Send(player: Player, text: string, kind: Kind?, extra: { [string]: any }?)
	local payload = { Text = text, Kind = kind or "Info" }
	if extra then
		local key = extra.Throttle
		if key then
			local now = os.clock()
			local map = throttles[player] or {}
			throttles[player] = map
			if (map[key] or 0) > now then
				return
			end
			map[key] = now + (extra.ThrottleTime or 6)
		end
		for k, v in extra do
			if k ~= "Throttle" and k ~= "ThrottleTime" then
				payload[k] = v
			end
		end
	end
	Net.Fire(player, "Notify", payload)
end

function Notify.Error(player: Player, text: string)
	Notify.Send(player, text, "Error")
end

function Notify.Effect(player: Player, kind: string, payload: { [string]: any }?)
	Net.Fire(player, "Effect", kind, payload or {})
end

function Notify.EffectAll(kind: string, payload: { [string]: any }?)
	Net.FireAll("Effect", kind, payload or {})
end

-- Chat-style system message to everyone (rare discoveries, community goals)
function Notify.Announce(text: string, color: Color3?)
	Net.FireAll("Announce", text, color or Color3.fromRGB(255, 220, 120))
end

return Notify
