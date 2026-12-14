--[[
	EventService
	Seasonal events: the event region itself is built by WorldService, event
	resources / creatures live there. This service runs the event shop, where
	the event currency (earned only by playing) buys cosmetics and helpers.
	Everything bought is permanent.
]]

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Content = require(Shared:WaitForChild("Content"))
local Net = require(Shared:WaitForChild("Net"))

local Server = script.Parent.Parent
local GameEvents = require(Server:WaitForChild("GameEvents"))

local EventService = {}
local Services

function EventService:Init(services)
	Services = services
end

function EventService:Start()
	Net.Handle("BuyEventItem", function(player, eventId: string, itemId: string)
		local data = Services.DataService:Get(player)
		local event = Content.Event[eventId]
		if not event then
			return false, "Unknown event"
		end
		if not Content.IsEventActive(eventId) then
			return false, event.Name .. " is not running right now"
		end
		local item = nil
		for _, entry in event.Shop do
			if entry.Id == itemId then
				item = entry
			end
		end
		if not item then
			return false, "Unknown item"
		end
		local eventData = data.Events[eventId] or { Bought = {}, Collected = 0 }
		data.Events[eventId] = eventData
		if eventData.Bought[itemId] and not item.Repeatable then
			return false, "You already own this"
		end
		local reward = item.Reward
		if reward.Title and data.Cosmetics.Titles[reward.Title] then
			return false, "You already own this title"
		end
		if reward.Aura and data.Cosmetics.Auras[reward.Aura] then
			return false, "You already own this aura"
		end
		local ok, reason = Services.EconomyService:Pay(player, { Resources = { [event.Currency] = item.Cost } })
		if not ok then
			return false, reason
		end
		eventData.Bought[itemId] = true
		Services.DataService:Changed(player, "Events")
		local grant = table.clone(reward)
		if grant.Boost then
			grant.Boost = table.clone(grant.Boost)
			grant.Boost.Name = grant.Boost.Name or item.Name
		end
		local lines = Services.EconomyService:Grant(player, grant)
		GameEvents.Fire(player, "EventPurchase", { Target = itemId, Event = eventId })
		return true, "Bought " .. item.Name .. "! " .. table.concat(lines, "  "), lines
	end, { Args = { "string", "string" }, Rate = 2, Burst = 4 })
end

return EventService
