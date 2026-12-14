--[[
	Formulas
	Pure math for the progression curve. Shared so the client can show exactly
	the numbers the server will use.
]]

local Content = require(script.Parent.Parent:WaitForChild("Content"))

local Formulas = {}

Formulas.MaxLevel = Content.Progression.MaxLevel
Formulas.MaxBond = 10
Formulas.NodeCooldown = 6 -- seconds a node needs to regrow for one player
Formulas.RareNodeCooldown = 40
Formulas.GatherInterval = 30
Formulas.FriendBonus = 0.05
Formulas.FriendBonusMax = 0.20
Formulas.TeamworkBonus = 0.10
Formulas.BaseWalkSpeed = 18
Formulas.MaxSpeedBonus = 14

-- XP needed to go from `level` to `level + 1`
function Formulas.XPToNext(level: number): number
	return math.floor(50 + 25 * level ^ 1.5)
end

-- Applies gained XP; returns newLevel, newXP, levelsGained
function Formulas.ApplyXP(level: number, xp: number, gained: number): (number, number, number)
	xp += math.max(0, gained)
	local gainedLevels = 0
	while level < Formulas.MaxLevel do
		local need = Formulas.XPToNext(level)
		if xp < need then
			break
		end
		xp -= need
		level += 1
		gainedLevels += 1
	end
	if level >= Formulas.MaxLevel then
		xp = 0
	end
	return level, xp, gainedLevels
end

function Formulas.UpgradeCost(upgrade, nextLevel: number): number
	return math.floor(upgrade.Base * upgrade.Growth ^ (nextLevel - 1))
end

function Formulas.BondToNext(bond: number): number
	return 20 * (bond + 1) ^ 2
end

function Formulas.MasteryLevel(harvests: number): number
	-- 100, 300, 700, 1500, 3100 ... harvests in that world
	if harvests < 100 then
		return 0
	end
	return math.min(10, math.floor(math.log(harvests / 100 + 1, 2)))
end

function Formulas.MasteryNext(level: number): number
	return 100 * (2 ^ (level + 1) - 1)
end

Formulas.MasteryYieldPerLevel = 0.03

-- Highest unlocked story world order (1..8)
function Formulas.HighestWorldOrder(data): number
	local highest = 1
	for worldId in data.Worlds do
		local world = Content.World[worldId]
		if world and not world.Event and world.Order > highest then
			highest = world.Order
		end
	end
	return highest
end

function Formulas.HighestWorld(data)
	local order = Formulas.HighestWorldOrder(data)
	for _, world in Content.StoryWorlds do
		if world.Order == order then
			return world
		end
	end
	return Content.StoryWorlds[1]
end

-- Reward scale for repeatable rewards (dailies, chests, coin fountains):
-- grows with world progress so late-game rewards still matter.
function Formulas.RewardScale(data): number
	local order = Formulas.HighestWorldOrder(data)
	local rank = data.Ascension and data.Ascension.Rank or 0
	return 4.5 ^ (order - 1) * (1 + rank * Content.AscensionConfig.RewardBoostPerRank)
end

function Formulas.ChestReward(world, data)
	local base = 60 * 5 ^ (world.Order - 1)
	local rank = data.Ascension and data.Ascension.Rank or 0
	local boost = 1 + rank * Content.AscensionConfig.RewardBoostPerRank
	return {
		Coins = math.floor(base * boost),
		Crystals = 4 + world.Order * 2,
		XP = math.floor(40 * world.Order ^ 1.6),
	}
end

function Formulas.BuildingUpgradeCost(building, nextLevel: number)
	local mult = Content.BuildingConfig.LevelCost[nextLevel] or 0
	local cost = { Coins = math.floor((building.Cost.Coins or 0) * mult), Resources = {} }
	for id, amount in (building.Cost.Resources or {}) do
		cost.Resources[id] = math.floor(amount * mult)
	end
	return cost
end

function Formulas.ProductionPerMinute(building, level: number, data): number
	local produces = building.Produces
	if not produces then
		return 0
	end
	local mult = Content.BuildingConfig.LevelOutput[level] or 1
	local rate = produces.PerMinute * mult
	if produces.Coins then
		rate *= 4 ^ (Formulas.HighestWorldOrder(data) - 1)
	end
	return rate
end

-- Production waiting in a generator: stored, ratePerMinute, cap
function Formulas.StoredProduction(building, placed, data, productionBonus: number, now: number): (number, number, number)
	if not building or not building.Produces then
		return 0, 0, 0
	end
	local rate = Formulas.ProductionPerMinute(building, placed.Lv or 1, data) * (1 + productionBonus)
	local cap = rate * (building.CapMinutes or 120)
	local elapsed = math.max(0, now - (placed.T or now))
	return math.min(cap, elapsed / 60 * rate), rate, cap
end

function Formulas.AscensionRequirement(rank: number)
	local reqs = Content.AscensionConfig.Requirements
	return reqs[math.clamp(rank + 1, 1, #reqs)]
end

function Formulas.AscensionStars(data): number
	local cfg = Content.AscensionConfig
	local req = Formulas.AscensionRequirement(data.Ascension.Rank)
	local worlds = 0
	for worldId in data.Worlds do
		local world = Content.World[worldId]
		if world and not world.Event then
			worlds += 1
		end
	end
	local extraLevels = math.max(0, data.Level - req.Level)
	return math.floor(cfg.StarsBase + extraLevels * cfg.StarsPerLevel + worlds * cfg.StarsPerWorld)
end

function Formulas.DayNumber(now: number): number
	return now // 86400
end

-- Weeks start on Monday (1970-01-01 was a Thursday)
function Formulas.WeekNumber(now: number): number
	return (now // 86400 + 3) // 7
end

function Formulas.SecondsUntilNextDay(now: number): number
	return 86400 - (now % 86400)
end

function Formulas.SecondsUntilNextWeek(now: number): number
	local dayIndex = (now // 86400 + 3) % 7
	return (7 - dayIndex) * 86400 - (now % 86400)
end

-- Day cycle: 12 real minutes per day. Night is 18:30 - 6:00.
Formulas.DayLength = 720
function Formulas.ClockTime(now: number): number
	return ((now % Formulas.DayLength) / Formulas.DayLength) * 24
end

function Formulas.IsNight(clockTime: number): boolean
	return clockTime >= 18.5 or clockTime < 6
end

-- Timed creature window: active for Duration seconds every Every seconds
function Formulas.TimedWindow(spawn, now: number): (boolean, number)
	local every = spawn.Every or 600
	local duration = spawn.Duration or 180
	local phase = now % every
	if phase < duration then
		return true, duration - phase
	end
	return false, every - phase
end

return Formulas
