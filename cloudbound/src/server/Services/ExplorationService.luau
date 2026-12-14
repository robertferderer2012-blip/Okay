--[[
	ExplorationService
	Rewards for curiosity - all fixed, visible and fair (no loot boxes):

	* Treasure chests (6 per world): fixed rewards scaled to your progress.
	  Opened once per player; they refill after Sky Ascension.
	* Artifacts (4 per world): permanent collection pieces hidden in caves,
	  on the secret island, on spires and on floating ledges.
	* Landmarks: discovering every zone (main island, satellites, hidden cave,
	  secret island) counts toward exploration progress.
	* Sky Anomalies: shimmering rifts that appear around the worlds for a minute;
	  anyone who reaches one gets a small reward.
	* Wish Fountain (Rainbow Paradise): one free gift per day.
]]

local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local CollectionService = game:GetService("CollectionService")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Content = require(Shared:WaitForChild("Content"))
local Formulas = require(Shared:WaitForChild("Logic"):WaitForChild("Formulas"))
local Format = require(Shared:WaitForChild("Util"):WaitForChild("Format"))
local Build = require(Shared:WaitForChild("Models"):WaitForChild("Build"))

local Server = script.Parent.Parent
local GameEvents = require(Server:WaitForChild("GameEvents"))
local Notify = require(Server:WaitForChild("Notify"))
local Structures = require(Server:WaitForChild("World"):WaitForChild("Structures"))

local ExplorationService = {}
local Services

local MAX_DISTANCE = 18
local ANOMALY_LIFETIME = 60
local ANOMALY_INTERVAL = 75

type Anomaly = { Part: BasePart, World: string, Caught: { [Player]: boolean }, Expires: number }
local anomalies: { Anomaly } = {}
local debounce: { [Player]: number } = {}

function ExplorationService:Init(services)
	Services = services
end

local function getData(player: Player)
	return Services.DataService:Get(player)
end

local function near(player: Player, position: Vector3, distance: number?): boolean
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	return root ~= nil and (root.Position - position).Magnitude <= (distance or MAX_DISTANCE)
end

local function hasAccess(data, worldId: string): boolean
	local world = Content.World[worldId]
	if not world then
		return false
	end
	if world.Event then
		return Content.IsEventActive(world.Event)
	end
	return data.Worlds[worldId] == true
end

local function throttled(player: Player): boolean
	local now = os.clock()
	if (debounce[player] or 0) > now then
		return true
	end
	debounce[player] = now + 0.4
	return false
end

----------------------------------------------------------------------------------------------------
-- Chests
----------------------------------------------------------------------------------------------------

function ExplorationService:OpenChest(player: Player, chestId: string, world, position: Vector3, vault: boolean?): (boolean, string?)
	local data = getData(player)
	if not data or throttled(player) then
		return false
	end
	if not near(player, position) then
		return false, "Move closer"
	end
	if not hasAccess(data, world.Id) then
		return false, "This world is locked"
	end
	if data.Exploration.Chests[chestId] then
		return false, "You already opened this chest"
	end
	if vault and not data.Exploration.Puzzles[world.Id] then
		return false, "The vault is sealed - solve the " .. world.Puzzle.Name
	end
	data.Exploration.Chests[chestId] = true
	data.Stats.ChestsOpened += 1
	Services.DataService:Changed(player, "Exploration")
	Services.DataService:Changed(player, "Stats")
	local reward = Formulas.ChestReward(world, data)
	if vault then
		reward.Coins *= 4
		reward.Crystals *= 3
		reward.XP *= 3
	end
	local lines = Services.EconomyService:Grant(player, reward, true)
	Notify.Effect(player, "Chest", { ChestId = chestId, Position = position, Lines = lines })
	Notify.Send(player, (if vault then "Vault treasure! " else "Treasure! ") .. table.concat(lines, "  "), "Reward", { Icon = "🎁" })
	if not vault then
		GameEvents.Fire(player, "OpenChest", { Target = chestId, World = world.Id })
	end
	return true
end

local function buildChests(info)
	local world = info.World
	local folder = Instance.new("Folder")
	folder.Name = "Chests"
	folder.Parent = info.Folder
	local trim = world.Theme.AtmosphereColor
	local function make(chestId: string, cf: CFrame, vault: boolean?)
		local model, base, lid = Structures.Chest(folder, cf, if vault then Color3.fromRGB(255, 215, 90) else trim)
		model.Name = chestId
		base:SetAttribute("ChestId", chestId)
		lid:SetAttribute("ChestLid", true)
		CollectionService:AddTag(base, "Chest")
		local prompt = Services.WorldService.AddPrompt(base, "Open", if vault then "Vault Treasure" else "Treasure Chest", 0.6)
		prompt.Name = "ChestPrompt"
		prompt:SetAttribute("ChestId", chestId)
		prompt.Triggered:Connect(function(player)
			local ok, message = ExplorationService:OpenChest(player, chestId, world, base.Position, vault)
			if not ok and message then
				Notify.Send(player, message, "Info", { Throttle = "chest", ThrottleTime = 2 })
			end
		end)
	end
	for index, cf in info.ChestSpots do
		make(world.Id .. "_chest_" .. index, cf)
	end
	if info.Puzzle and info.Puzzle.Chest then
		make(world.Id .. "_vault", info.Puzzle.Chest, true)
	end
end

----------------------------------------------------------------------------------------------------
-- Artifacts
----------------------------------------------------------------------------------------------------

function ExplorationService:FindArtifact(player: Player, artifact, position: Vector3): (boolean, string?)
	local data = getData(player)
	if not data or throttled(player) then
		return false
	end
	if not near(player, position) then
		return false, "Move closer"
	end
	if not hasAccess(data, artifact.World) then
		return false, "This world is locked"
	end
	if data.Exploration.Artifacts[artifact.Id] then
		return false, "Already in your collection"
	end
	local world = Content.World[artifact.World]
	data.Exploration.Artifacts[artifact.Id] = true
	data.Stats.ArtifactsFound += 1
	Services.DataService:Changed(player, "Exploration")
	Services.DataService:Changed(player, "Stats")
	local lines = Services.EconomyService:Grant(player, {
		Crystals = 10 + world.Order * 5,
		XP = math.floor(80 * world.Order ^ 1.6),
	}, true)
	Notify.Effect(player, "Artifact", { ArtifactId = artifact.Id, Position = position })
	Notify.Send(player, string.format("Artifact found: %s %s - \"%s\"", artifact.Icon, artifact.Name, artifact.Lore), "Discovery", { Icon = artifact.Icon, Lines = lines })
	GameEvents.Fire(player, "FindArtifact", { Target = artifact.Id, World = artifact.World })
	return true
end

local function buildArtifacts(info)
	local world = info.World
	local folder = Instance.new("Folder")
	folder.Name = "Artifacts"
	folder.Parent = info.Folder
	for index, artifact in world.Artifacts do
		local cf = info.ArtifactSpots[index]
		if cf then
			local orb = Build.Ball(folder, artifact.Id, 2.2, cf, Color3.fromRGB(255, 240, 200), Enum.Material.Neon)
			orb.Transparency = 0.25
			orb.CanQuery = true
			orb:SetAttribute("ArtifactId", artifact.Id)
			orb:SetAttribute("Bob", 0.6)
			orb:SetAttribute("Spin", 1)
			CollectionService:AddTag(orb, "Artifact")
			Build.Light(orb, Color3.fromRGB(255, 230, 170), 14, 1.6)
			Build.Particles(orb, "Sparkle", Color3.fromRGB(255, 230, 150), 1.2)
			local gui = Instance.new("BillboardGui")
			gui.Size = UDim2.fromOffset(48, 48)
			gui.StudsOffset = Vector3.new(0, 2.6, 0)
			gui.MaxDistance = 90
			gui.LightInfluence = 0
			local icon = Instance.new("TextLabel")
			icon.Size = UDim2.fromScale(1, 1)
			icon.BackgroundTransparency = 1
			icon.TextScaled = true
			icon.Text = artifact.Icon
			icon.Parent = gui
			gui.Parent = orb
			local prompt = Services.WorldService.AddPrompt(orb, "Take", artifact.Name, 0.5)
			prompt.Name = "ArtifactPrompt"
			prompt:SetAttribute("ArtifactId", artifact.Id)
			prompt.Triggered:Connect(function(player)
				local ok, message = ExplorationService:FindArtifact(player, artifact, orb.Position)
				if not ok and message then
					Notify.Send(player, message, "Info", { Throttle = "artifact", ThrottleTime = 2 })
				end
			end)
		end
	end
end

----------------------------------------------------------------------------------------------------
-- Landmarks
----------------------------------------------------------------------------------------------------

local function checkZones(player: Player, data)
	local worldId = player:GetAttribute("World")
	local info = worldId and Services.WorldService:GetInfo(worldId)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not info or not root or not hasAccess(data, worldId) then
		return
	end
	local position = root.Position
	for _, zone in info.Zones do
		if not data.Exploration.Zones[zone.Id] then
			local flatDist = Vector3.new(position.X - zone.Position.X, 0, position.Z - zone.Position.Z).Magnitude
			local heightOk = math.abs(position.Y - zone.Position.Y) < (zone.MaxHeight or 60)
			if flatDist <= zone.Radius and heightOk then
				data.Exploration.Zones[zone.Id] = true
				Services.DataService:Changed(player, "Exploration")
				local world = info.World
				local reward = { XP = math.floor((if zone.Secret then 120 else 40) * world.Order ^ 1.5) }
				if zone.Secret then
					reward.Crystals = 5 + world.Order * 3
				end
				local lines = Services.EconomyService:Grant(player, reward, true)
				Notify.Effect(player, "Discover", { Name = zone.Name, Secret = zone.Secret == true, Lines = lines })
				Notify.Send(player, string.format("%s Discovered: %s", if zone.Secret then "🗝️" else "🧭", zone.Name), "Discovery")
				GameEvents.Fire(player, "Discover", { Target = zone.Id, World = world.Id })
			end
		end
	end
end

----------------------------------------------------------------------------------------------------
-- Sky Anomalies
----------------------------------------------------------------------------------------------------

local function catchAnomaly(player: Player, anomaly: Anomaly)
	local data = getData(player)
	if not data or anomaly.Caught[player] or anomaly.Expires < os.time() then
		return
	end
	if not hasAccess(data, anomaly.World) or not near(player, anomaly.Part.Position, 16) then
		return
	end
	anomaly.Caught[player] = true
	data.Exploration.Anomalies += 1
	data.Stats.Anomalies += 1
	Services.DataService:Changed(player, "Exploration")
	Services.DataService:Changed(player, "Stats")
	local world = Content.World[anomaly.World]
	local scale = 4.5 ^ (world.Order - 1)
	local lines = Services.EconomyService:Grant(player, {
		Coins = math.floor(40 * scale),
		Crystals = 2 + world.Order,
		XP = math.floor(30 * world.Order ^ 1.5),
	}, true)
	Notify.Effect(player, "Anomaly", { Position = anomaly.Part.Position, Lines = lines })
	Notify.Send(player, "🌀 Sky Anomaly caught! " .. table.concat(lines, "  "), "Reward")
	GameEvents.Fire(player, "Anomaly", { World = anomaly.World })
end

local function spawnAnomaly(info)
	local spots = info.CreatureSpots.Roam
	if not spots or #spots == 0 then
		return
	end
	local cf = spots[math.random(1, #spots)]
	local position = cf.Position + Vector3.new(math.random(-6, 6), 6, math.random(-6, 6))
	local part = Build.Ball(info.Folder, "SkyAnomaly", 4, CFrame.new(position), Color3.fromRGB(190, 140, 255), Enum.Material.Neon)
	part.Transparency = 0.35
	part.CanTouch = true
	part.CanQuery = true
	part:SetAttribute("Spin", 3)
	part:SetAttribute("Bob", 1)
	part:SetAttribute("Expires", Workspace:GetServerTimeNow() + ANOMALY_LIFETIME)
	CollectionService:AddTag(part, "Anomaly")
	Build.Particles(part, "Aurora", Color3.fromRGB(200, 160, 255), 2)
	Build.Light(part, Color3.fromRGB(190, 140, 255), 24, 2)
	local anomaly: Anomaly = { Part = part, World = info.World.Id, Caught = {}, Expires = os.time() + ANOMALY_LIFETIME }
	local prompt = Services.WorldService.AddPrompt(part, "Catch", "Sky Anomaly", 0)
	prompt.Triggered:Connect(function(player)
		catchAnomaly(player, anomaly)
	end)
	part.Touched:Connect(function(hit)
		local player = Players:GetPlayerFromCharacter(hit.Parent)
		if player then
			catchAnomaly(player, anomaly)
		end
	end)
	table.insert(anomalies, anomaly)
	-- tell players who are in that world
	for _, player in Players:GetPlayers() do
		if player:GetAttribute("World") == info.World.Id then
			Notify.Send(player, "🌀 A Sky Anomaly appeared nearby! It fades in a minute.", "Info", { Throttle = "anomaly", ThrottleTime = 30 })
		end
	end
end

local function runAnomalies()
	while true do
		task.wait(ANOMALY_INTERVAL)
		local now = os.time()
		for i = #anomalies, 1, -1 do
			if anomalies[i].Expires <= now then
				anomalies[i].Part:Destroy()
				table.remove(anomalies, i)
			end
		end
		-- only spawn in worlds where someone is exploring
		local occupied = {}
		for _, player in Players:GetPlayers() do
			local worldId = player:GetAttribute("World")
			if type(worldId) == "string" then
				occupied[worldId] = true
			end
		end
		for worldId in occupied do
			local info = Services.WorldService:GetInfo(worldId)
			if info then
				spawnAnomaly(info)
			end
		end
	end
end

----------------------------------------------------------------------------------------------------
-- Wish Fountain
----------------------------------------------------------------------------------------------------

local function buildFountain(info)
	if not info.WishCFrame then
		return
	end
	local _, star = Structures.WishFountain(info.Folder, info.WishCFrame)
	local prompt = Services.WorldService.AddPrompt(star, "Make a Wish", "Wish Fountain", 1)
	prompt.MaxActivationDistance = 20
	prompt.Triggered:Connect(function(player)
		local data = getData(player)
		if not data or not hasAccess(data, info.World.Id) or not near(player, star.Position, 24) then
			return
		end
		local today = Formulas.DayNumber(os.time())
		if data.Quests.Wish == today then
			local wait = Formulas.SecondsUntilNextDay(os.time())
			Notify.Send(player, "The fountain is resting. Your next wish is ready in " .. Format.Duration(wait) .. ".", "Info", { Throttle = "wish" })
			return
		end
		data.Quests.Wish = today
		Services.DataService:Changed(player, "Quests")
		local world = info.World
		local lines = Services.EconomyService:Grant(player, {
			Crystals = 25,
			Coins = math.floor(200 * Formulas.RewardScale(data)),
			Boost = { Stat = "Yield", Value = 0.2, Duration = 900, Name = "Wish Blessing" },
		})
		Notify.Effect(player, "Wish", { Position = star.Position, Lines = lines })
		Notify.Send(player, "🌈 Your wish came true! " .. table.concat(lines, "  "), "Reward")
		GameEvents.Fire(player, "Wish", { World = world.Id })
	end)
end

----------------------------------------------------------------------------------------------------

function ExplorationService:Start()
	Services.WorldService:ForEachWorld(function(info)
		buildChests(info)
		buildArtifacts(info)
		buildFountain(info)
	end)
	task.spawn(runAnomalies)
	task.spawn(function()
		while true do
			task.wait(1)
			for _, player in Players:GetPlayers() do
				local data = getData(player)
				if data then
					local ok, err = pcall(checkZones, player, data)
					if not ok then
						warn("[ExplorationService] zone check failed: " .. tostring(err))
					end
				end
			end
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		debounce[player] = nil
		for _, anomaly in anomalies do
			anomaly.Caught[player] = nil
		end
	end)
end

return ExplorationService
