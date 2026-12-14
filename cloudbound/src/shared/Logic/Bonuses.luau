--[[
	Bonuses
	Combines every source of player power into one table:
	upgrades, equipped creatures (scaled by bond + Starlit), ascension talents,
	island charm, world mastery, friend & teamwork bonuses and temporary boosts.

	Pure function of (data, context) so the client can display the exact same
	multipliers the server applies.
]]

local Content = require(script.Parent.Parent:WaitForChild("Content"))
local Formulas = require(script.Parent:WaitForChild("Formulas"))

local Bonuses = {}

export type Context = {
	Friends: number?, -- friends in the same server
	Teamwork: boolean?, -- another player nearby
	Now: number?,
	ServerBoosts: { any }?, -- server-wide boosts (community Sky Blessing)
}

local function newResult()
	return {
		Yield = 0, -- all resources
		ResourceYield = {}, -- [resourceId] = bonus
		WorldYield = {}, -- [worldId] = bonus
		Coins = 0,
		XP = 0,
		Luck = 0,
		Production = 0,
		Speed = 0,
		Cooldown = 0,
		Slots = Content.Progression.BaseCreatureSlots,
		ExplorerRadius = 0,
		Gathers = {}, -- { {Resource, Amount} }
		Charm = 0,
		Sources = {}, -- human readable breakdown for the UI
	}
end

local function addSource(result, label, stat, value)
	if value ~= 0 then
		table.insert(result.Sources, { Label = label, Stat = stat, Value = value })
	end
end

local function applyStat(result, stat, value, label)
	if stat == "Yield" then
		result.Yield += value
	elseif stat == "Coins" then
		result.Coins += value
	elseif stat == "XP" then
		result.XP += value
	elseif stat == "Luck" then
		result.Luck += value
	elseif stat == "Production" then
		result.Production += value
	elseif stat == "Speed" then
		result.Speed += value
	elseif stat == "Cooldown" then
		result.Cooldown += value
	elseif stat == "Slots" then
		result.Slots += value
	else
		return
	end
	addSource(result, label, stat, value)
end

-- Multiplier applied to a creature trait from its bond level and Starlit status
function Bonuses.CreatureTraitScale(entry): number
	local bond = entry and entry.Bond or 0
	local scale = 1 + 0.08 * bond
	if entry and entry.Starlit then
		scale *= 1 + Content.AscensionConfig.StarlitTraitBonus
	end
	return scale
end

function Bonuses.IslandCharm(data): number
	local charm = 0
	for _, placed in data.Island.Buildings do
		local building = Content.Building[placed.Id]
		if building then
			charm += building.Charm or 0
		end
	end
	return charm
end

function Bonuses.Compute(data, context: Context?)
	local ctx = context or {}
	local now = ctx.Now or os.time()
	local result = newResult()

	-- Upgrades
	for id, level in data.Upgrades do
		local upgrade = Content.Upgrade[id]
		if upgrade and level > 0 then
			applyStat(result, upgrade.Effect, upgrade.PerLevel * level, upgrade.Name)
		end
	end

	-- Ascension talents
	for id, level in data.Ascension.Talents do
		local talent = Content.Talent[id]
		if talent and level > 0 then
			applyStat(result, talent.Effect, talent.PerLevel * level, talent.Name)
		end
	end

	-- Equipped creatures
	for _, creatureId in data.Equipped do
		local creature = Content.Creature[creatureId]
		local owned = data.Creatures[creatureId]
		if creature and owned then
			local trait = creature.Trait
			local value = trait.Value * Bonuses.CreatureTraitScale(owned)
			if trait.Type == "Yield" then
				local target = trait.Target or "all"
				if target == "all" then
					result.Yield += value
				elseif target:sub(1, 6) == "world:" then
					local worldId = target:sub(7)
					result.WorldYield[worldId] = (result.WorldYield[worldId] or 0) + value
				else
					result.ResourceYield[target] = (result.ResourceYield[target] or 0) + value
				end
				addSource(result, creature.Name, "Yield", value)
			elseif trait.Type == "Gather" then
				table.insert(result.Gathers, { Resource = trait.Target, Amount = value, Creature = creature.Id })
			elseif trait.Type == "Explorer" then
				result.ExplorerRadius = math.max(result.ExplorerRadius, value)
			else
				applyStat(result, trait.Type, value, creature.Name)
			end
		end
	end

	-- Island charm -> coins
	local charm = Bonuses.IslandCharm(data)
	result.Charm = charm
	local cfg = Content.BuildingConfig
	applyStat(result, "Coins", math.min(charm * cfg.CharmBonusPerPoint, cfg.CharmBonusMax), "Island Charm")

	-- World mastery
	for worldId, harvests in data.Mastery do
		local level = Formulas.MasteryLevel(harvests)
		if level > 0 then
			result.WorldYield[worldId] = (result.WorldYield[worldId] or 0) + level * Formulas.MasteryYieldPerLevel
		end
	end

	-- Friends in server (fair: small, capped, both players benefit equally)
	local friends = ctx.Friends or 0
	if friends > 0 then
		local bonus = math.min(friends * Formulas.FriendBonus, Formulas.FriendBonusMax)
		applyStat(result, "Coins", bonus, "Friends Online")
		applyStat(result, "XP", bonus, "Friends Online")
	end

	if ctx.Teamwork then
		applyStat(result, "Yield", Formulas.TeamworkBonus, "Teamwork")
	end

	-- Personal temporary boosts (event shop, wish fountain)
	for _, boost in data.Boosts do
		if boost.Expires > now then
			applyStat(result, boost.Stat, boost.Value, boost.Name or "Boost")
		end
	end
	for _, boost in (ctx.ServerBoosts or {}) do
		if boost.Expires > now then
			applyStat(result, boost.Stat, boost.Value, boost.Name or "Server Boost")
		end
	end

	result.Speed = math.min(result.Speed, Formulas.MaxSpeedBonus)
	result.Cooldown = math.min(result.Cooldown, 0.65)
	result.Luck = math.min(result.Luck, 0.75)
	return result
end

function Bonuses.ToolPower(data): number
	local tool = Content.Tool[data.ToolTier] or Content.Tool[1]
	return tool.Power
end

-- Final yield multiplier for one harvest of `resource`
function Bonuses.YieldMultiplier(bonus, data, resource): number
	local additive = 1 + bonus.Yield + (bonus.ResourceYield[resource.Id] or 0) + (bonus.WorldYield[resource.World] or 0)
	return additive * Bonuses.ToolPower(data)
end

function Bonuses.NodeCooldown(bonus, resource): number
	local base = if resource.Rare then Formulas.RareNodeCooldown else Formulas.NodeCooldown
	return base * (1 - bonus.Cooldown)
end

function Bonuses.WalkSpeed(bonus): number
	return Formulas.BaseWalkSpeed + bonus.Speed
end

return Bonuses
