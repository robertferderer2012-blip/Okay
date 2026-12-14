--[[
	Requirements
	Shared checks for content "Requires" tables (buildings, island levels,
	themes, event items). The server uses them to validate, the client to show
	exactly why something is locked - both always agree.

	Requires = { World = id, IslandLevel = n, Ascension = n, Level = n, Event = id }
]]

local Content = require(script.Parent.Parent:WaitForChild("Content"))
local Format = require(script.Parent.Parent:WaitForChild("Util"):WaitForChild("Format"))

local Requirements = {}

function Requirements.Met(data, requires, now: number?): (boolean, string?)
	if not requires then
		return true
	end
	if requires.World and not data.Worlds[requires.World] then
		local world = Content.World[requires.World]
		return false, "Unlock " .. (world and world.Name or requires.World) .. " first"
	end
	if requires.IslandLevel and data.Island.Level < requires.IslandLevel then
		return false, "Requires island level " .. requires.IslandLevel
	end
	if requires.Ascension and data.Ascension.Rank < requires.Ascension then
		return false, "Requires Sky Ascension " .. requires.Ascension
	end
	if requires.Level and data.Level < requires.Level then
		return false, "Requires level " .. requires.Level
	end
	if requires.Event and not Content.IsEventActive(requires.Event, now) then
		return false, "Only available during its seasonal event"
	end
	return true
end

-- What removing a placed building gives back (a fraction of everything spent on it)
function Requirements.Refund(placed, upgradeCost: (any, number) -> any)
	local building = Content.Building[placed.Id]
	local refund = { Coins = 0, Resources = {} }
	if not building then
		return refund
	end
	local function add(cost)
		refund.Coins += (cost.Coins or 0)
		for id, amount in (cost.Resources or {}) do
			refund.Resources[id] = (refund.Resources[id] or 0) + amount
		end
	end
	add(building.Cost or {})
	for level = 2, placed.Lv or 1 do
		add(upgradeCost(building, level))
	end
	local fraction = Content.BuildingConfig.RefundFraction
	refund.Coins = math.floor(refund.Coins * fraction)
	for id, amount in refund.Resources do
		refund.Resources[id] = math.floor(amount * fraction)
	end
	return refund
end

-- Can the player pay this cost right now? Returns ok, what-is-missing
function Requirements.CanAfford(data, cost): (boolean, string?)
	if not cost then
		return true
	end
	if (cost.Coins or 0) > data.Coins then
		return false, string.format("You need %s more coins", Format.Abbreviate((cost.Coins or 0) - data.Coins))
	end
	if (cost.Crystals or 0) > data.Crystals then
		return false, string.format("You need %s more crystals", Format.Abbreviate((cost.Crystals or 0) - data.Crystals))
	end
	for resourceId, amount in (cost.Resources or {}) do
		local have = data.Resources[resourceId] or 0
		if have < amount then
			local resource = Content.Resource[resourceId]
			return false, string.format("You need %d more %s", amount - have, resource and resource.Name or resourceId)
		end
	end
	return true
end

return Requirements
