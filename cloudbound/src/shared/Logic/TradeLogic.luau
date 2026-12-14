--[[
	TradeLogic
	Pure validation for trade offers. The server re-validates both offers at
	the moment of the swap, so a changed inventory can never be exploited.

	Offer = { Creatures = { creatureId }, Resources = { [resourceId] = amount }, Coins = number }
]]

local Content = require(script.Parent.Parent:WaitForChild("Content"))

local TradeLogic = {}

TradeLogic.MaxCreatures = 4
TradeLogic.MaxResourceTypes = 6
TradeLogic.MinLevel = 5

function TradeLogic.EmptyOffer()
	return { Creatures = {}, Resources = {}, Coins = 0 }
end

-- Sanitizes an untrusted offer table from the client. Returns nil if malformed.
function TradeLogic.Sanitize(raw)
	if type(raw) ~= "table" then
		return nil
	end
	local offer = TradeLogic.EmptyOffer()
	if raw.Creatures ~= nil then
		if type(raw.Creatures) ~= "table" then
			return nil
		end
		local seen = {}
		for _, id in raw.Creatures do
			if type(id) ~= "string" or not Content.Creature[id] or seen[id] then
				return nil
			end
			seen[id] = true
			table.insert(offer.Creatures, id)
			if #offer.Creatures > TradeLogic.MaxCreatures then
				return nil
			end
		end
	end
	if raw.Resources ~= nil then
		if type(raw.Resources) ~= "table" then
			return nil
		end
		local types = 0
		for id, amount in raw.Resources do
			if type(id) ~= "string" or not Content.Resource[id] then
				return nil
			end
			if type(amount) ~= "number" or amount ~= amount or amount % 1 ~= 0 or amount < 0 or amount > 1e12 then
				return nil
			end
			if amount > 0 then
				offer.Resources[id] = amount
				types += 1
				if types > TradeLogic.MaxResourceTypes then
					return nil
				end
			end
		end
	end
	if raw.Coins ~= nil then
		local coins = raw.Coins
		if type(coins) ~= "number" or coins ~= coins or coins % 1 ~= 0 or coins < 0 or coins > 1e15 then
			return nil
		end
		offer.Coins = coins
	end
	return offer
end

-- Can `data` afford to give `offer` to a player whose save is `otherData`?
function TradeLogic.Validate(offer, data, otherData): (boolean, string?)
	if #offer.Creatures > TradeLogic.MaxCreatures then
		return false, "Too many creatures in one trade"
	end
	local types = 0
	for _ in offer.Resources do
		types += 1
	end
	if types > TradeLogic.MaxResourceTypes then
		return false, "Too many resource types in one trade"
	end
	for _, creatureId in offer.Creatures do
		if not data.Creatures[creatureId] then
			return false, "You no longer own that creature"
		end
		if data.Favorites[creatureId] then
			return false, "Favorite creatures are locked from trading"
		end
		if otherData and otherData.Creatures[creatureId] then
			return false, "They already have " .. Content.Creature[creatureId].Name
		end
	end
	for resourceId, amount in offer.Resources do
		if (data.Resources[resourceId] or 0) < amount then
			return false, "Not enough " .. Content.Resource[resourceId].Name
		end
	end
	if data.Coins < offer.Coins then
		return false, "Not enough coins"
	end
	return true
end

function TradeLogic.IsEmpty(offer): boolean
	return #offer.Creatures == 0 and next(offer.Resources) == nil and offer.Coins == 0
end

-- Rough value estimate used only for the "unbalanced trade" warning
function TradeLogic.EstimateValue(offer): number
	local value = offer.Coins
	for resourceId, amount in offer.Resources do
		local resource = Content.Resource[resourceId]
		value += (resource and math.max(resource.Value, 5) or 0) * amount
	end
	for _, creatureId in offer.Creatures do
		local creature = Content.Creature[creatureId]
		if creature then
			local world = Content.World[creature.World]
			local order = world and world.Order or 1
			value += Content.Rarity.Get(creature.Rarity).TradeValue * (4 ^ math.min(order - 1, 8))
		end
	end
	return value
end

return TradeLogic
