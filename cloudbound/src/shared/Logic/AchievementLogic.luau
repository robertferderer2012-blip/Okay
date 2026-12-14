--[[
	AchievementLogic
	Resolves achievement stat names to numbers from a save. Shared so the
	client can show exactly the same progress the server rewards.
]]

local Content = require(script.Parent.Parent:WaitForChild("Content"))

local AchievementLogic = {}

local function count(map): number
	local n = 0
	for _ in map do
		n += 1
	end
	return n
end

local Derived = {
	CreaturesDiscovered = function(data)
		return count(data.Discovered)
	end,
	ZonesDiscovered = function(data)
		return count(data.Exploration.Zones)
	end,
	IslandLevel = function(data)
		return data.Island.Level
	end,
	WorldsUnlocked = function(data)
		local n = 0
		for worldId, unlocked in data.Worlds do
			if unlocked and Content.World[worldId] and not Content.World[worldId].Event then
				n += 1
			end
		end
		return n
	end,
	MaxBond = function(data)
		local best = 0
		for _, entry in data.Creatures do
			best = math.max(best, entry.Bond or 0)
		end
		return best
	end,
	AscensionRank = function(data)
		return data.Ascension.Rank
	end,
	StarlitCreatures = function(data)
		local n = 0
		for _, entry in data.Creatures do
			if entry.Starlit then
				n += 1
			end
		end
		return n
	end,
}

function AchievementLogic.GetStat(data, stat: string): number
	local derived = Derived[stat]
	if derived then
		return derived(data)
	end
	return data.Stats[stat] or 0
end

-- Highest tier reached for an achievement given the current stats
function AchievementLogic.TierReached(achievement, data): number
	local value = AchievementLogic.GetStat(data, achievement.Stat)
	local tier = 0
	for i, threshold in achievement.Tiers do
		if value >= threshold then
			tier = i
		end
	end
	return tier
end

return AchievementLogic
