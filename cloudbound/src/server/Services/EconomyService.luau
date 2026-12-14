--[[
	EconomyService
	The only place currencies, resources and XP change. Every change is
	validated server-side, replicated, and reported to GameEvents.

	Also owns: selling, coin/crystal upgrades, gatherer tools, abilities and
	generic reward granting (quests, chests, achievements, events).
]]

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Content = require(Shared:WaitForChild("Content"))
local Net = require(Shared:WaitForChild("Net"))
local Format = require(Shared:WaitForChild("Util"):WaitForChild("Format"))
local Formulas = require(Shared:WaitForChild("Logic"):WaitForChild("Formulas"))

local Server = script.Parent.Parent
local GameEvents = require(Server:WaitForChild("GameEvents"))
local Notify = require(Server:WaitForChild("Notify"))

local EconomyService = {}
local Services

function EconomyService:Init(services)
	Services = services
end

local function getData(player: Player)
	return Services.DataService:Get(player)
end

local function changed(player: Player, ...)
	for _, key in { ... } do
		Services.DataService:Changed(player, key)
	end
end

----------------------------------------------------------------------------------------------------
-- Primitives
----------------------------------------------------------------------------------------------------

function EconomyService:AddCoins(player: Player, amount: number, source: string?): number
	local data = getData(player)
	if not data or amount <= 0 then
		return 0
	end
	amount = math.floor(amount)
	data.Coins += amount
	data.Stats.CoinsEarned += amount
	changed(player, "Coins", "Stats")
	GameEvents.Fire(player, "EarnCoins", { Amount = amount, Source = source })
	return amount
end

function EconomyService:AddCrystals(player: Player, amount: number): number
	local data = getData(player)
	if not data or amount <= 0 then
		return 0
	end
	amount = math.floor(amount)
	data.Crystals += amount
	changed(player, "Crystals")
	return amount
end

function EconomyService:AddResource(player: Player, resourceId: string, amount: number, source: string?): number
	local data = getData(player)
	local resource = Content.Resource[resourceId]
	if not data or not resource or amount <= 0 then
		return 0
	end
	amount = math.floor(amount)
	data.Resources[resourceId] = (data.Resources[resourceId] or 0) + amount
	data.Stats.ResourcesCollected += amount
	changed(player, "Resources", "Stats")
	GameEvents.Fire(player, "Collect", { Target = resourceId, World = resource.World, Amount = amount, Source = source })
	if resource.Event then
		local eventData = data.Events[resource.Event] or { Bought = {}, Collected = 0 }
		data.Events[resource.Event] = eventData
		eventData.Collected += amount
		changed(player, "Events")
		GameEvents.Fire(player, "EventCollect", { Target = resource.Event, Amount = amount })
	end
	return amount
end

function EconomyService:CanAfford(data, cost): (boolean, string?)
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

-- Atomically checks and deducts a cost. Returns ok, reason.
function EconomyService:Pay(player: Player, cost): (boolean, string?)
	local data = getData(player)
	if not data then
		return false, "Data not loaded"
	end
	local ok, reason = self:CanAfford(data, cost)
	if not ok then
		return false, reason
	end
	if cost then
		data.Coins -= cost.Coins or 0
		data.Crystals -= cost.Crystals or 0
		for resourceId, amount in (cost.Resources or {}) do
			data.Resources[resourceId] = (data.Resources[resourceId] or 0) - amount
			if data.Resources[resourceId] <= 0 then
				data.Resources[resourceId] = nil
			end
		end
		changed(player, "Coins", "Crystals", "Resources")
	end
	return true
end

function EconomyService:AddXP(player: Player, amount: number, applyBonus: boolean?): number
	local data = getData(player)
	if not data or amount <= 0 then
		return 0
	end
	if applyBonus then
		local bonus = Services.BonusService:Get(player)
		amount *= 1 + (bonus and bonus.XP or 0)
	end
	amount = math.floor(amount + 0.5)
	if amount <= 0 then
		return 0
	end
	local oldLevel = data.Level
	local level, xp, gained = Formulas.ApplyXP(data.Level, data.XP, amount)
	data.Level = level
	data.XP = xp
	changed(player, "Level", "XP")
	GameEvents.Fire(player, "EarnXP", { Amount = amount })
	if gained > 0 then
		local leaderstats = player:FindFirstChild("leaderstats")
		local levelValue = leaderstats and leaderstats:FindFirstChild("Level")
		if levelValue then
			(levelValue :: IntValue).Value = level
		end
		Notify.Effect(player, "LevelUp", { Level = level, From = oldLevel })
		Notify.Send(player, "Level up! You are now level " .. level, "Reward", { Icon = "⭐", Sound = "LevelUp" })
		GameEvents.Fire(player, "LevelUp", { Amount = level })
	end
	return amount
end

-- Grants a reward table: { Coins, Crystals, XP, Resources, Ability, Title, Aura, Boost }
-- Returns a list of human readable lines for UI summaries.
function EconomyService:Grant(player: Player, rewards, xpBonus: boolean?): { string }
	local lines = {}
	if not rewards then
		return lines
	end
	local data = getData(player)
	if not data then
		return lines
	end
	if rewards.Coins and rewards.Coins > 0 then
		local n = self:AddCoins(player, rewards.Coins, "Reward")
		table.insert(lines, "💰 " .. Format.Abbreviate(n))
	end
	if rewards.Crystals and rewards.Crystals > 0 then
		local n = self:AddCrystals(player, rewards.Crystals)
		table.insert(lines, "💎 " .. Format.Abbreviate(n))
	end
	if rewards.XP and rewards.XP > 0 then
		local n = self:AddXP(player, rewards.XP, xpBonus)
		table.insert(lines, "⭐ " .. Format.Abbreviate(n) .. " XP")
	end
	for resourceId, amount in (rewards.Resources or {}) do
		local n = self:AddResource(player, resourceId, amount, "Reward")
		local resource = Content.Resource[resourceId]
		if resource then
			table.insert(lines, resource.Icon .. " " .. Format.Abbreviate(n) .. " " .. resource.Name)
		end
	end
	if rewards.Ability and Content.Ability[rewards.Ability] and not data.Abilities[rewards.Ability] then
		data.Abilities[rewards.Ability] = true
		changed(player, "Abilities")
		local ability = Content.Ability[rewards.Ability]
		table.insert(lines, ability.Icon .. " New ability: " .. ability.Name)
		Notify.Effect(player, "Ability", { Id = ability.Id })
	end
	if rewards.Title and not data.Cosmetics.Titles[rewards.Title] then
		data.Cosmetics.Titles[rewards.Title] = true
		changed(player, "Cosmetics")
		table.insert(lines, "🏅 Title: " .. rewards.Title)
	end
	if rewards.Aura and not data.Cosmetics.Auras[rewards.Aura] then
		data.Cosmetics.Auras[rewards.Aura] = true
		changed(player, "Cosmetics")
		local aura = Content.AscensionConfig.Auras[rewards.Aura]
		table.insert(lines, "✨ " .. (aura and aura.Name or "New aura"))
	end
	if rewards.Boost then
		local boost = rewards.Boost
		table.insert(data.Boosts, {
			Stat = boost.Stat,
			Value = boost.Value,
			Expires = os.time() + boost.Duration,
			Name = boost.Name or "Boost",
		})
		changed(player, "Boosts")
		Services.BonusService:Invalidate(player)
		table.insert(lines, string.format("⚡ +%d%% %s for %s", math.floor(boost.Value * 100), boost.Stat, Format.Duration(boost.Duration)))
	end
	return lines
end

----------------------------------------------------------------------------------------------------
-- Selling
----------------------------------------------------------------------------------------------------

function EconomyService:SellValue(player: Player, resourceId: string, amount: number): number
	local resource = Content.Resource[resourceId]
	local bonus = Services.BonusService:Get(player)
	if not resource or not bonus then
		return 0
	end
	return math.floor(resource.Value * amount * (1 + bonus.Coins))
end

local function sell(player: Player, resourceId: string, amount: number): (boolean, string?, number?)
	local data = getData(player)
	local resource = Content.Resource[resourceId]
	if not resource then
		return false, "Unknown resource"
	end
	if not resource.Sellable then
		return false, resource.Name .. " cannot be sold"
	end
	if amount % 1 ~= 0 or amount <= 0 then
		return false, "Invalid amount"
	end
	local have = data.Resources[resourceId] or 0
	if have < amount then
		return false, "You don't have that many"
	end
	local coins = EconomyService:SellValue(player, resourceId, amount)
	data.Resources[resourceId] = have - amount
	if data.Resources[resourceId] <= 0 then
		data.Resources[resourceId] = nil
	end
	changed(player, "Resources")
	EconomyService:AddCoins(player, coins, "Sell")
	GameEvents.Fire(player, "Sell", { Amount = coins, Target = resourceId })
	return true, nil, coins
end

----------------------------------------------------------------------------------------------------
-- Remotes
----------------------------------------------------------------------------------------------------

function EconomyService:Start()
	Net.Handle("SellResource", function(player, resourceId: string, amount: number)
		local ok, message, coins = sell(player, resourceId, amount)
		if ok then
			Notify.Effect(player, "Coins", { Amount = coins })
			return true, string.format("Sold for %s coins", Format.Abbreviate(coins :: number))
		end
		return false, message
	end, { Args = { "string", "integer" }, Rate = 6, Burst = 12 })

	Net.Handle("SellAll", function(player)
		local data = getData(player)
		local total = 0
		local ids = {}
		for resourceId, amount in data.Resources do
			local resource = Content.Resource[resourceId]
			if resource and resource.Sellable and not resource.Rare and amount > 0 then
				table.insert(ids, { resourceId, amount })
			end
		end
		for _, pair in ids do
			local ok, _, coins = sell(player, pair[1], pair[2])
			if ok then
				total += coins :: number
			end
		end
		if total <= 0 then
			return false, "Nothing to sell (rare items are kept safe)"
		end
		Notify.Effect(player, "Coins", { Amount = total })
		return true, string.format("Sold everything for %s coins", Format.Abbreviate(total))
	end, { Rate = 1, Burst = 3 })

	Net.Handle("BuyUpgrade", function(player, upgradeId: string)
		local data = getData(player)
		local upgrade = Content.Upgrade[upgradeId]
		if not upgrade then
			return false, "Unknown upgrade"
		end
		local level = data.Upgrades[upgradeId] or 0
		if level >= upgrade.Max then
			return false, upgrade.Name .. " is already maxed"
		end
		local price = Formulas.UpgradeCost(upgrade, level + 1)
		local cost = if upgrade.Currency == "Crystals" then { Crystals = price } else { Coins = price }
		local ok, reason = self:Pay(player, cost)
		if not ok then
			return false, reason
		end
		data.Upgrades[upgradeId] = level + 1
		changed(player, "Upgrades")
		Services.BonusService:Invalidate(player)
		GameEvents.Fire(player, "BuyUpgrade", { Target = upgradeId })
		Notify.Effect(player, "Upgrade", { Id = upgradeId })
		return true, string.format("%s upgraded to level %d!", upgrade.Name, level + 1)
	end, { Args = { "string" }, Rate = 4, Burst = 8 })

	Net.Handle("BuyTool", function(player)
		local data = getData(player)
		local nextTier = data.ToolTier + 1
		local tool = Content.Tool[nextTier]
		if not tool then
			return false, "You already own the best gatherer"
		end
		local ok, reason = self:Pay(player, tool.Cost)
		if not ok then
			return false, reason
		end
		data.ToolTier = nextTier
		changed(player, "ToolTier")
		GameEvents.Fire(player, "ToolTier", { Amount = nextTier })
		Services.AvatarService:Refresh(player)
		Notify.Effect(player, "Upgrade", { Id = "tool" })
		return true, "You forged the " .. tool.Name .. "!"
	end, { Rate = 2, Burst = 4 })

	Net.Handle("BuyAbility", function(player, abilityId: string)
		local data = getData(player)
		local ability = Content.Ability[abilityId]
		if not ability then
			return false, "Unknown ability"
		end
		if data.Abilities[abilityId] then
			return false, "You already have " .. ability.Name
		end
		local unlock = ability.Unlock
		if unlock.Quest and not unlock.Crystals then
			return false, "Unlocked by a story quest"
		end
		if unlock.Level and data.Level < unlock.Level then
			return false, "Requires level " .. unlock.Level
		end
		local ok, reason = self:Pay(player, { Crystals = unlock.Crystals or 0, Coins = unlock.Coins or 0 })
		if not ok then
			return false, reason
		end
		data.Abilities[abilityId] = true
		changed(player, "Abilities")
		Notify.Effect(player, "Ability", { Id = abilityId })
		return true, "Unlocked " .. ability.Name .. "!"
	end, { Args = { "string" }, Rate = 2, Burst = 4 })

	-- prune expired personal boosts
	task.spawn(function()
		while true do
			task.wait(30)
			local now = os.time()
			for _, player in Services.DataService:Players() do
				local data = getData(player)
				if data and #data.Boosts > 0 then
					local kept = {}
					for _, boost in data.Boosts do
						if boost.Expires > now then
							table.insert(kept, boost)
						end
					end
					if #kept ~= #data.Boosts then
						data.Boosts = kept
						changed(player, "Boosts")
						Services.BonusService:Invalidate(player)
					end
				end
			end
		end
	end)
end

return EconomyService
