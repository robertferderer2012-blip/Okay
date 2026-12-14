--[[
	ResourceService
	Harvestable resource nodes in every world.

	* nodes are shared scenery, but cooldowns are per player (no node stealing)
	* the server validates distance, gatherer tier, world access and cooldown
	* yield = tool power x bonuses; fractional yield is carried over (no RNG),
	  only the Lucky Find stat adds a clearly labelled chance for double
	* harvesting grants XP, world mastery, creature bond XP and feeds quests
	* creatures with the Gather trait bring resources every 30 seconds
]]

local Players = game:GetService("Players")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Content = require(Shared:WaitForChild("Content"))
local Net = require(Shared:WaitForChild("Net"))
local Format = require(Shared:WaitForChild("Util"):WaitForChild("Format"))
local Formulas = require(Shared:WaitForChild("Logic"):WaitForChild("Formulas"))
local Bonuses = require(Shared:WaitForChild("Logic"):WaitForChild("Bonuses"))

local Server = script.Parent.Parent
local GameEvents = require(Server:WaitForChild("GameEvents"))
local Notify = require(Server:WaitForChild("Notify"))
local Nodes = require(Server:WaitForChild("World"):WaitForChild("Nodes"))

local ResourceService = {}
local Services

type Node = { Id: string, Resource: any, World: string, Hitbox: BasePart }

local nodes: { [string]: Node } = {}
local cooldowns: { [Player]: { [string]: number } } = {}
local carry: { [Player]: { [string]: number } } = {}
local lastHarvest: { [Player]: number } = {}
local random = Random.new()

local MAX_DISTANCE = 18
local MIN_INTERVAL = 0.18 -- seconds between any two harvests (anti auto-clicker)

function ResourceService:Init(services)
	Services = services
end

local function hasWorldAccess(data, worldId: string): boolean
	local world = Content.World[worldId]
	if not world then
		return false
	end
	if world.Event then
		return Content.IsEventActive(world.Event)
	end
	return data.Worlds[worldId] == true
end

-- Adds `amount` (may be fractional) and returns the whole units granted
local function addWithCarry(player: Player, resourceId: string, amount: number): number
	local map = carry[player] or {}
	carry[player] = map
	local total = (map[resourceId] or 0) + amount
	local whole = math.floor(total)
	map[resourceId] = total - whole
	return whole
end

function ResourceService:Harvest(player: Player, nodeId: string): (boolean, string?)
	local node = nodes[nodeId]
	local data = Services.DataService:Get(player)
	if not node or not data then
		return false
	end
	local now = os.clock()
	if (lastHarvest[player] or 0) + MIN_INTERVAL > now then
		return false
	end
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root or (root.Position - node.Hitbox.Position).Magnitude > MAX_DISTANCE then
		return false, "Move closer to harvest"
	end
	local resource = node.Resource
	if not hasWorldAccess(data, node.World) then
		return false, "This world is locked"
	end
	if data.ToolTier < resource.Tier then
		local tool = Content.Tool[resource.Tier]
		return false, string.format("%s needs the %s (Upgrades menu)", resource.Name, tool and tool.Name or ("tier " .. resource.Tier .. " gatherer"))
	end
	local playerCooldowns = cooldowns[player] or {}
	cooldowns[player] = playerCooldowns
	if (playerCooldowns[nodeId] or 0) > now then
		return false
	end
	lastHarvest[player] = now

	local teamwork = Services.BonusService:IsTeamwork(player)
	local bonus = Services.BonusService:Get(player, teamwork)
	local yield = Bonuses.YieldMultiplier(bonus, data, resource)
	local lucky = random:NextNumber() < bonus.Luck
	if lucky then
		yield *= 2
	end
	local amount = addWithCarry(player, resource.Id, yield)
	if amount > 0 then
		Services.EconomyService:AddResource(player, resource.Id, amount, "Harvest")
	end

	local cooldown = Bonuses.NodeCooldown(bonus, resource)
	playerCooldowns[nodeId] = now + cooldown
	Net.Fire(player, "NodeCooldown", nodeId, cooldown)

	-- progression side effects
	Services.EconomyService:AddXP(player, resource.Xp, true)
	data.Stats.Harvests += 1
	Services.DataService:Changed(player, "Stats")
	local oldMastery = Formulas.MasteryLevel(data.Mastery[node.World] or 0)
	data.Mastery[node.World] = (data.Mastery[node.World] or 0) + 1
	Services.DataService:Changed(player, "Mastery")
	local newMastery = Formulas.MasteryLevel(data.Mastery[node.World])
	if newMastery > oldMastery then
		Services.BonusService:Invalidate(player)
		local world = Content.World[node.World]
		Notify.Send(player, string.format("%s Mastery %d! +%d%% yield there", world.Name, newMastery, math.floor(newMastery * Formulas.MasteryYieldPerLevel * 100 + 0.5)), "Reward", { Icon = world.Icon })
	end
	Services.CreatureService:AddBondXP(player, 1)

	Notify.Effect(player, "Harvest", {
		Position = node.Hitbox.Position,
		Text = string.format("+%s %s", Format.Abbreviate(math.max(amount, 0)), resource.Icon),
		Color = resource.Color,
		Rare = resource.Rare == true,
		Lucky = lucky,
		Teamwork = teamwork,
	})
	if resource.Rare then
		Notify.Send(player, string.format("Rare find! %s %s", resource.Icon, resource.Name), "Rare", { Throttle = "rare" .. resource.Id, ThrottleTime = 3 })
	end
	GameEvents.Fire(player, "Harvest", { Target = resource.Id, World = node.World, Amount = math.max(amount, 1) })
	return true
end

local function buildNodes(info)
	local folder = Instance.new("Folder")
	folder.Name = "Nodes"
	folder.Parent = info.Folder
	for resourceId, spots in info.NodeSpots do
		local resource = Content.Resource[resourceId]
		if resource then
			for index, cf in spots do
				local nodeId = info.World.Id .. ":" .. resourceId .. ":" .. index
				local model, hitbox = Nodes.Build(resource, cf, folder)
				model.Name = nodeId
				hitbox:SetAttribute("NodeId", nodeId)
				hitbox:SetAttribute("Resource", resourceId)
				hitbox:SetAttribute("Tier", resource.Tier)
				local prompt = Services.WorldService.AddPrompt(hitbox, "Harvest", resource.Icon .. " " .. resource.Name, 0)
				prompt.MaxActivationDistance = 12
				prompt.Name = "HarvestPrompt"
				prompt:SetAttribute("Tier", resource.Tier)
				prompt.Triggered:Connect(function(player)
					local ok, message = ResourceService:Harvest(player, nodeId)
					if not ok and message then
						Notify.Send(player, message, "Error", { Throttle = "harvest", ThrottleTime = 2 })
					end
				end)
				nodes[nodeId] = { Id = nodeId, Resource = resource, World = info.World.Id, Hitbox = hitbox }
			end
		end
	end
end

local function runGatherers()
	while true do
		task.wait(Formulas.GatherInterval)
		for _, player in Players:GetPlayers() do
			local data = Services.DataService:Get(player)
			local bonus = data and Services.BonusService:Get(player)
			if data and bonus and #bonus.Gathers > 0 then
				local lines = {}
				for _, gather in bonus.Gathers do
					local resource = Content.Resource[gather.Resource]
					if resource then
						local amount = addWithCarry(player, resource.Id, gather.Amount)
						if amount > 0 then
							Services.EconomyService:AddResource(player, resource.Id, amount, "Gather")
							table.insert(lines, "+" .. amount .. " " .. resource.Icon)
						end
					end
				end
				if #lines > 0 then
					Notify.Effect(player, "Gather", { Text = table.concat(lines, "  ") })
				end
			end
		end
	end
end

function ResourceService:Start()
	Services.WorldService:ForEachWorld(buildNodes)
	task.spawn(runGatherers)
	Players.PlayerRemoving:Connect(function(player)
		cooldowns[player] = nil
		carry[player] = nil
		lastHarvest[player] = nil
	end)
end

return ResourceService
