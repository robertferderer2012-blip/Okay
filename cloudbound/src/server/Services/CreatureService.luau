--[[
	CreatureService
	Wild creatures and the player's collection.

	How creatures are found (no paid or random rolls - ever):
	  * each creature lives somewhere specific (roaming, day / night, a timed
	    visit, the hidden cave, the secret island, the puzzle vault, a hidden path)
	  * walk up to it and offer the resource it likes (its Offering) to befriend it
	  * offering again strengthens your bond (stronger trait)
	  * after Sky Ascension, a 3x offering awakens its Starlit form

	Wild creatures are invisible server anchors (tag "WildCreature") that wander
	near their home; every client renders the actual animated model.
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Content = require(Shared:WaitForChild("Content"))
local Net = require(Shared:WaitForChild("Net"))
local Formulas = require(Shared:WaitForChild("Logic"):WaitForChild("Formulas"))
local Build = require(Shared:WaitForChild("Models"):WaitForChild("Build"))

local Server = script.Parent.Parent
local GameEvents = require(Server:WaitForChild("GameEvents"))
local Notify = require(Server:WaitForChild("Notify"))
local IslandTerrain = require(Server:WaitForChild("World"):WaitForChild("IslandTerrain"))

local CreatureService = {}
local Services

type Anchor = {
	Id: string,
	Creature: any,
	World: string,
	Part: BasePart,
	Prompt: ProximityPrompt,
	Home: Vector3,
	Roam: number,
	Active: boolean,
}

local anchors: { Anchor } = {}
local bondDirty: { [Player]: boolean } = {}
local befriendDebounce: { [Player]: number } = {}

local ROAMING = { Always = true, Day = true, Night = true, Timed = true }
local MAX_DISTANCE = 18

function CreatureService:Init(services)
	Services = services
end

----------------------------------------------------------------------------------------------------
-- Spawn conditions
----------------------------------------------------------------------------------------------------

function CreatureService.IsActive(creature, now: number?): (boolean, number?)
	local spawn = creature.Spawn or {}
	local t = now or os.time()
	local condition = spawn.Type
	if condition == "Secret" then
		condition = spawn.Condition
	end
	if condition == "Day" then
		return not Formulas.IsNight(Formulas.ClockTime(t))
	elseif condition == "Night" then
		return Formulas.IsNight(Formulas.ClockTime(t))
	elseif condition == "Timed" then
		return Formulas.TimedWindow(spawn, t)
	end
	return true
end

----------------------------------------------------------------------------------------------------
-- Collection helpers
----------------------------------------------------------------------------------------------------

local function getData(player: Player)
	return Services.DataService:Get(player)
end

function CreatureService:Slots(player: Player): number
	local bonus = Services.BonusService:Get(player)
	return bonus and bonus.Slots or Content.Progression.BaseCreatureSlots
end

local function refreshEquipped(player: Player)
	Services.DataService:Changed(player, "Equipped")
	Services.BonusService:Invalidate(player)
	Services.AvatarService:Refresh(player)
end

-- Removes equipped creatures beyond the current slot count (after ascension)
function CreatureService:TrimEquipped(player: Player)
	local data = getData(player)
	local slots = self:Slots(player)
	local trimmed = false
	while #data.Equipped > slots do
		table.remove(data.Equipped)
		trimmed = true
	end
	for i = #data.Equipped, 1, -1 do
		if not data.Creatures[data.Equipped[i]] then
			table.remove(data.Equipped, i)
			trimmed = true
		end
	end
	if trimmed then
		refreshEquipped(player)
	end
end

function CreatureService:AddBondXP(player: Player, amount: number, onlyId: string?)
	local data = getData(player)
	if not data then
		return
	end
	local list = if onlyId then { onlyId } else data.Equipped
	for _, creatureId in list do
		local entry = data.Creatures[creatureId]
		local creature = Content.Creature[creatureId]
		if entry and creature and entry.Bond < Formulas.MaxBond then
			entry.BondXP += amount
			local leveled = false
			while entry.Bond < Formulas.MaxBond and entry.BondXP >= Formulas.BondToNext(entry.Bond) do
				entry.BondXP -= Formulas.BondToNext(entry.Bond)
				entry.Bond += 1
				leveled = true
			end
			if entry.Bond >= Formulas.MaxBond then
				entry.BondXP = 0
			end
			if leveled then
				Services.DataService:Changed(player, "Creatures")
				Services.BonusService:Invalidate(player)
				Notify.Send(player, string.format("💞 %s reached bond %d! Its trait is now %d%% stronger.", creature.Name, entry.Bond, entry.Bond * 8), "Reward")
				Notify.Effect(player, "Bond", { CreatureId = creatureId, Bond = entry.Bond })
				GameEvents.Fire(player, "Bond", { Target = creatureId, Amount = entry.Bond })
			else
				bondDirty[player] = true
			end
		end
	end
end

-- Grants a creature directly (trades, event shop). Returns true if it was new.
function CreatureService:Give(player: Player, creatureId: string, starlit: boolean?): boolean
	local data = getData(player)
	local creature = Content.Creature[creatureId]
	if not data or not creature then
		return false
	end
	local isNew = data.Creatures[creatureId] == nil
	if isNew then
		data.Creatures[creatureId] = { Bond = 0, BondXP = 0, Starlit = starlit == true, Time = os.time() }
	elseif starlit then
		data.Creatures[creatureId].Starlit = true
	end
	data.Discovered[creatureId] = true
	Services.DataService:Changed(player, "Creatures")
	Services.DataService:Changed(player, "Discovered")
	if isNew and #data.Equipped < self:Slots(player) then
		table.insert(data.Equipped, creatureId)
		refreshEquipped(player)
	end
	return isNew
end

-- Removes a creature (trades). Keeps the Atlas entry.
function CreatureService:Take(player: Player, creatureId: string)
	local data = getData(player)
	if not data or not data.Creatures[creatureId] then
		return nil
	end
	local entry = data.Creatures[creatureId]
	data.Creatures[creatureId] = nil
	data.Favorites[creatureId] = nil
	local index = table.find(data.Equipped, creatureId)
	if index then
		table.remove(data.Equipped, index)
		refreshEquipped(player)
	end
	Services.DataService:Changed(player, "Creatures")
	Services.DataService:Changed(player, "Favorites")
	Services.IslandService:RefreshDisplays(player)
	return entry
end

----------------------------------------------------------------------------------------------------
-- Befriending
----------------------------------------------------------------------------------------------------

local function offeringCost(creature, multiplier: number)
	local offering = creature.Offering
	return { Resources = { [offering.Resource] = offering.Amount * multiplier } }
end

function CreatureService:Befriend(player: Player, anchor: Anchor): (boolean, string?)
	local data = getData(player)
	if not data then
		return false
	end
	local now = os.clock()
	if (befriendDebounce[player] or 0) > now then
		return false
	end
	befriendDebounce[player] = now + 0.5

	local creature = anchor.Creature
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root or (root.Position - anchor.Part.Position).Magnitude > MAX_DISTANCE then
		return false, "Move closer"
	end
	if not anchor.Active then
		return false, creature.Name .. " is resting right now"
	end
	local world = Content.World[anchor.World]
	if world.Event then
		if not Content.IsEventActive(world.Event) then
			return false, "This event has ended"
		end
	elseif not data.Worlds[anchor.World] then
		return false, "This world is locked"
	end
	if creature.Spawn.Type == "Vault" and not data.Exploration.Puzzles[anchor.World] then
		return false, "Solve the " .. (world.Puzzle and world.Puzzle.Name or "puzzle") .. " to open the vault"
	end

	local rarity = Content.Rarity.Get(creature.Rarity)
	local offering = creature.Offering
	local resource = Content.Resource[offering.Resource]
	local entry = data.Creatures[creature.Id]

	if not entry then
		local ok, reason = Services.EconomyService:Pay(player, offeringCost(creature, 1))
		if not ok then
			return false, string.format("%s would love %d %s %s (%s)", creature.Name, offering.Amount, resource.Icon, resource.Name, reason or "")
		end
		self:Give(player, creature.Id)
		Services.EconomyService:AddXP(player, rarity.Xp, true)
		Notify.Effect(player, "Befriend", { CreatureId = creature.Id, New = true, Position = anchor.Part.Position })
		Notify.Send(player, string.format("New friend! %s (%s) joined you", creature.Name, creature.Rarity), "Discovery", { CreatureId = creature.Id })
		if rarity.Order >= Content.Rarity.Info.Legendary.Order then
			Notify.Announce(string.format("✨ %s befriended the %s %s!", player.DisplayName, creature.Rarity, creature.Name), rarity.Color)
		end
		GameEvents.Fire(player, "Befriend", { Target = creature.Id, World = anchor.World, Rarity = creature.Rarity, New = true })
		return true
	end

	-- Starlit awakening (Sky Ascension 1+)
	if not entry.Starlit and data.Ascension.Rank >= 1 then
		local cost = offeringCost(creature, Content.AscensionConfig.StarlitOfferingMultiplier)
		if Services.EconomyService:CanAfford(data, cost) then
			Services.EconomyService:Pay(player, cost)
			entry.Starlit = true
			Services.DataService:Changed(player, "Creatures")
			Services.BonusService:Invalidate(player)
			Services.AvatarService:Refresh(player)
			Services.IslandService:RefreshDisplays(player)
			Services.EconomyService:AddXP(player, rarity.Xp * 2, true)
			Notify.Effect(player, "Befriend", { CreatureId = creature.Id, Starlit = true, Position = anchor.Part.Position })
			Notify.Send(player, string.format("🌟 %s awakened its Starlit form! (+25%% trait)", creature.Name), "Rare")
			Notify.Announce(string.format("🌟 %s awakened a Starlit %s!", player.DisplayName, creature.Name), Color3.fromRGB(255, 230, 140))
			GameEvents.Fire(player, "Starlit", { Target = creature.Id, World = anchor.World, Rarity = creature.Rarity })
			GameEvents.Fire(player, "Befriend", { Target = creature.Id, World = anchor.World, Rarity = creature.Rarity, New = false })
			return true
		end
	end

	-- Bond offering
	if entry.Bond >= Formulas.MaxBond then
		return false, creature.Name .. " already has the maximum bond!"
	end
	local ok, reason = Services.EconomyService:Pay(player, offeringCost(creature, 1))
	if not ok then
		return false, string.format("Offer %d %s %s to strengthen your bond (%s)", offering.Amount, resource.Icon, resource.Name, reason or "")
	end
	local bondXp = 10 * rarity.Order
	self:AddBondXP(player, bondXp, creature.Id)
	Services.DataService:Changed(player, "Creatures")
	Notify.Effect(player, "Befriend", { CreatureId = creature.Id, New = false, Position = anchor.Part.Position })
	Notify.Send(player, string.format("%s loved the gift! +%d bond", creature.Name, bondXp), "Success", { Throttle = "bond", ThrottleTime = 1 })
	GameEvents.Fire(player, "Befriend", { Target = creature.Id, World = anchor.World, Rarity = creature.Rarity, New = false })
	return true
end

----------------------------------------------------------------------------------------------------
-- Wild anchors
----------------------------------------------------------------------------------------------------

local function createAnchor(info, creature, cf: CFrame, index: number, folder: Folder)
	local part = Build.Part({
		Parent = folder,
		Name = creature.Id .. "_" .. index,
		Size = Vector3.new(3, 3, 3),
		CFrame = cf * CFrame.new(0, 1.5, 0),
		Transparency = 1,
		CastShadow = false,
	})
	part.CanQuery = false
	part:SetAttribute("CreatureId", creature.Id)
	part:SetAttribute("World", info.World.Id)
	part:SetAttribute("Active", true)
	part:SetAttribute("SpawnType", creature.Spawn.Type)
	local rarity = Content.Rarity.Get(creature.Rarity)
	local prompt = Services.WorldService.AddPrompt(part, "Befriend", creature.Name .. " · " .. creature.Rarity, 0.4)
	prompt.Name = "BefriendPrompt"
	prompt.MaxActivationDistance = 13
	prompt:SetAttribute("CreatureId", creature.Id)
	CollectionService:AddTag(part, "WildCreature")

	local anchor: Anchor = {
		Id = creature.Id .. ":" .. info.World.Id .. ":" .. index,
		Creature = creature,
		World = info.World.Id,
		Part = part,
		Prompt = prompt,
		Home = part.Position,
		Roam = if ROAMING[creature.Spawn.Type] then 14 else 3,
		Active = true,
	}
	prompt.Triggered:Connect(function(player)
		local ok, message = CreatureService:Befriend(player, anchor)
		if not ok and message then
			Notify.Send(player, message, "Error", { Throttle = "befriend", ThrottleTime = 2 })
		end
	end)
	if rarity.Order >= Content.Rarity.Info.Epic.Order then
		part:SetAttribute("Glow", true)
	end
	table.insert(anchors, anchor)
end

local function spawnWild(info)
	local folder = Instance.new("Folder")
	folder.Name = "Creatures"
	folder.Parent = info.Folder
	local spots = info.CreatureSpots
	local rng = Random.new(info.World.Layout.Seed + 77)
	local roam = table.clone(spots.Roam or {})
	local roamIndex = 0
	local function nextRoam(): CFrame?
		if #roam == 0 then
			return nil
		end
		roamIndex += 1
		if roamIndex > #roam then
			roamIndex = 1
		end
		return roam[roamIndex]
	end
	-- shuffle roam spots deterministically so creatures mix
	for i = #roam, 2, -1 do
		local j = rng:NextInteger(1, i)
		roam[i], roam[j] = roam[j], roam[i]
	end

	for _, creature in Content.CreaturesByWorld[info.World.Id] or {} do
		local spawnType = creature.Spawn and creature.Spawn.Type or "Always"
		if ROAMING[spawnType] then
			for i = 1, creature.Spawn.Count or 1 do
				local cf = nextRoam()
				if cf then
					createAnchor(info, creature, cf, i, folder)
				end
			end
		else
			local cf = spots[spawnType] or spots.Secret or nextRoam()
			if cf then
				createAnchor(info, creature, cf, 1, folder)
			else
				warn("[CreatureService] no spot for " .. creature.Id)
			end
		end
	end
end

local function updateAnchors()
	local now = os.time()
	for _, anchor in anchors do
		local active, nextChange = CreatureService.IsActive(anchor.Creature, now)
		if active ~= anchor.Active then
			anchor.Active = active
			anchor.Part:SetAttribute("Active", active)
			anchor.Prompt.Enabled = active
		end
		if nextChange and anchor.Creature.Spawn.Type == "Timed" then
			anchor.Part:SetAttribute("NextChange", now + nextChange)
		end
	end
end

local function wander()
	local rng = Random.new()
	while true do
		task.wait(1)
		for _, anchor in anchors do
			if anchor.Active and anchor.Roam > 0 and rng:NextNumber() < 0.18 then
				local angle = rng:NextNumber() * math.pi * 2
				local dist = rng:NextNumber() * anchor.Roam
				local target = anchor.Home + Vector3.new(math.cos(angle) * dist, 0, math.sin(angle) * dist)
				local ground = IslandTerrain.GroundAt(target)
				if ground and math.abs(ground.Y - (anchor.Home.Y - 1.5)) < 6 then
					local position = ground + Vector3.new(0, 1.5, 0)
					local from = anchor.Part.Position
					local flatDir = Vector3.new(position.X - from.X, 0, position.Z - from.Z)
					if flatDir.Magnitude > 0.5 then
						anchor.Part.CFrame = CFrame.lookAt(position, position + flatDir.Unit)
					end
				end
			end
		end
	end
end

----------------------------------------------------------------------------------------------------

function CreatureService:Start()
	Services.WorldService:ForEachWorld(spawnWild)
	task.spawn(function()
		while true do
			updateAnchors()
			task.wait(2)
		end
	end)
	task.spawn(wander)

	-- bond XP is replicated in batches (it changes on every harvest)
	task.spawn(function()
		while true do
			task.wait(4)
			for player in bondDirty do
				if player.Parent == Players then
					Services.DataService:Changed(player, "Creatures")
				end
			end
			table.clear(bondDirty)
		end
	end)

	Players.PlayerRemoving:Connect(function(player)
		bondDirty[player] = nil
		befriendDebounce[player] = nil
	end)

	Services.DataService.Loaded:Connect(function(player)
		-- remove ids of creatures that no longer exist from the equipped list
		task.defer(function()
			if Services.DataService:IsLoaded(player) then
				self:TrimEquipped(player)
			end
		end)
	end)

	Net.Handle("EquipCreature", function(player, creatureId: string)
		local data = getData(player)
		if not data.Creatures[creatureId] or not Content.Creature[creatureId] then
			return false, "You haven't befriended that creature"
		end
		if table.find(data.Equipped, creatureId) then
			return true
		end
		local slots = self:Slots(player)
		if #data.Equipped >= slots then
			return false, string.format("All %d companion slots are full - unequip one first", slots)
		end
		table.insert(data.Equipped, creatureId)
		refreshEquipped(player)
		return true
	end, { Args = { "string" }, Rate = 4, Burst = 8 })

	Net.Handle("UnequipCreature", function(player, creatureId: string)
		local data = getData(player)
		local index = table.find(data.Equipped, creatureId)
		if not index then
			return true
		end
		table.remove(data.Equipped, index)
		refreshEquipped(player)
		return true
	end, { Args = { "string" }, Rate = 4, Burst = 8 })

	Net.Handle("FavoriteCreature", function(player, creatureId: string, favorite: boolean)
		local data = getData(player)
		if not data.Creatures[creatureId] then
			return false, "You haven't befriended that creature"
		end
		data.Favorites[creatureId] = if favorite then true else nil
		Services.DataService:Changed(player, "Favorites")
		return true
	end, { Args = { "string", "boolean" }, Rate = 4, Burst = 8 })
end

return CreatureService
