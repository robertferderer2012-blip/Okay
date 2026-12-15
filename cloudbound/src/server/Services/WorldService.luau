--[[
	WorldService
	Builds every world at server start (plus active event regions), owns the
	world gates, world unlocking, travel/teleports, the player's current
	location, the "cloud catch" safety net and world mechanics that run on the
	server (lava, geysers, gusts) plus the shared day/night cycle.

	Other services populate worlds through WorldService:ForEachWorld(callback),
	which also fires for event regions built later.
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Content = require(Shared:WaitForChild("Content"))
local Net = require(Shared:WaitForChild("Net"))
local Format = require(Shared:WaitForChild("Util"):WaitForChild("Format"))
local Signal = require(Shared:WaitForChild("Util"):WaitForChild("Signal"))

local Server = script.Parent.Parent
local GameEvents = require(Server:WaitForChild("GameEvents"))
local Notify = require(Server:WaitForChild("Notify"))
local WorldBuilder = require(Server:WaitForChild("World"):WaitForChild("WorldBuilder"))
local Structures = require(Server:WaitForChild("World"):WaitForChild("Structures"))

local WorldService = {}
local Services

WorldService.Infos = {} -- [worldId] = WorldInfo
WorldService.WorldBuilt = Signal.new()

local worldsFolder: Folder
local travelCooldown: { [Player]: number } = {}
local lastSafe: { [Player]: CFrame } = {}
local portalGrace: { [Player]: number } = {} -- no portal right after arriving somewhere
local portalNotice: { [Player]: { [string]: number } } = {} -- throttles "locked" messages per portal

function WorldService:Init(services)
	Services = services
end

function WorldService:ForEachWorld(callback)
	for _, info in WorldService.Infos do
		task.spawn(callback, info)
	end
	return WorldService.WorldBuilt:Connect(callback)
end

function WorldService:GetInfo(worldId: string)
	return WorldService.Infos[worldId]
end

function WorldService:IsAvailable(world): boolean
	if world.Event then
		return Content.IsEventActive(world.Event) and WorldService.Infos[world.Id] ~= nil
	end
	return true
end

----------------------------------------------------------------------------------------------------
-- Unlocking
----------------------------------------------------------------------------------------------------

function WorldService:CanUnlock(data, world): (boolean, string?)
	if data.Worlds[world.Id] then
		return false, "Already unlocked"
	end
	if world.Event then
		return false, "Event regions are open to everyone"
	end
	local unlock = world.Unlock or {}
	if unlock.Level and data.Level < unlock.Level then
		return false, "Requires level " .. unlock.Level
	end
	if unlock.Quest and not data.Quests.Done[unlock.Quest] then
		local quest = Content.Quest[unlock.Quest]
		return false, "Complete the story quest \"" .. (quest and quest.Title or unlock.Quest) .. "\" first"
	end
	if (unlock.Coins or 0) > data.Coins then
		return false, "Requires " .. Format.Abbreviate(unlock.Coins) .. " coins"
	end
	return true
end

function WorldService:HasAccess(data, world): boolean
	if world.Event then
		return self:IsAvailable(world)
	end
	return data.Worlds[world.Id] == true
end

----------------------------------------------------------------------------------------------------
-- Travel
----------------------------------------------------------------------------------------------------

function WorldService:Teleport(player: Player, cf: CFrame, locationName: string?)
	local character = player.Character
	if not character or not character.PrimaryPart then
		return false
	end
	pcall(function()
		player:RequestStreamAroundAsync(cf.Position, 5)
	end)
	character:PivotTo(cf)
	portalGrace[player] = os.clock() + 1.5
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if root then
		root.AssemblyLinearVelocity = Vector3.zero
	end
	lastSafe[player] = cf
	if locationName then
		Notify.Effect(player, "Travel", { Name = locationName })
	end
	return true
end

function WorldService:TravelToWorld(player: Player, worldId: string): (boolean, string?)
	local data = Services.DataService:Get(player)
	local world = Content.World[worldId]
	local info = WorldService.Infos[worldId]
	if not world or not info then
		return false, "That world is not available right now"
	end
	if not self:HasAccess(data, world) then
		return false, world.Name .. " is locked"
	end
	self:Teleport(player, info.Spawn, world.Name)
	GameEvents.Fire(player, "VisitWorld", { Target = worldId, World = worldId })
	return true
end

----------------------------------------------------------------------------------------------------
-- Gates
----------------------------------------------------------------------------------------------------

local function addPrompt(part: BasePart, action: string, object: string, hold: number?): ProximityPrompt
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = action
	prompt.ObjectText = object
	prompt.HoldDuration = hold or 0
	prompt.MaxActivationDistance = 14
	prompt.RequiresLineOfSight = false
	prompt.Parent = part
	return prompt
end
WorldService.AddPrompt = addPrompt

-- Says something at most once every few seconds per portal (players may stand in one)
local function portalSay(player: Player, destination: string, text: string, kind: string)
	local now = os.clock()
	local map = portalNotice[player] or {}
	portalNotice[player] = map
	if (map[destination] or 0) > now then
		return false
	end
	map[destination] = now + 6
	Notify.Send(player, text, kind :: any)
	return true
end

-- A player walked into a portal. Every rule of the Travel remote applies here too.
function WorldService:EnterPortal(player: Player, destination: string)
	local now = os.clock()
	if (portalGrace[player] or 0) > now or (travelCooldown[player] or 0) > now then
		return
	end
	local data = Services.DataService:Get(player)
	if not data then
		return
	end
	local world = Content.World[destination]
	if world and world.Event and not self:IsAvailable(world) then
		return -- hidden event gate
	end
	if Services.TradeService:IsTrading(player) then
		portalSay(player, destination, "Finish your trade first", "Error")
		return
	end
	if Services.AscensionService:IsInTrial(player) then
		portalSay(player, destination, "You are in a Sky Trial!", "Error")
		return
	end
	if destination == "home" then
		travelCooldown[player] = now + 2
		Services.IslandService:SendHome(player)
		return
	end
	if not world then
		return
	end
	if self:HasAccess(data, world) then
		travelCooldown[player] = now + 2
		local ok, reason = self:TravelToWorld(player, destination)
		if not ok and reason then
			portalSay(player, destination, reason, "Error")
		end
		return
	end
	-- locked: say exactly what is missing (the client bounces the player back)
	local ok, reason = self:CanUnlock(data, world)
	if ok then
		if portalSay(player, destination, world.Name .. " is ready to unlock!", "Info") then
			Notify.Effect(player, "OpenPanel", { Panel = "Worlds", Focus = destination })
		end
	else
		portalSay(player, destination, "🔒 " .. world.Name .. ": " .. tostring(reason), "Error")
	end
end

local function playerFromHit(hit: BasePart): Player?
	local character = hit:FindFirstAncestorOfClass("Model")
	local player = character and Players:GetPlayerFromCharacter(character)
	if not player then
		return nil
	end
	local humanoid = (character :: Model):FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.Health <= 0 then
		return nil
	end
	return player
end

-- Makes a portal trigger travel to `destination` when a player walks into it
function WorldService.ConnectPortal(trigger: BasePart, destination: string)
	trigger.CanTouch = true
	trigger:SetAttribute("Destination", destination)
	CollectionService:AddTag(trigger, "PortalTrigger")
	trigger.Touched:Connect(function(hit)
		local player = playerFromHit(hit)
		if player then
			WorldService:EnterPortal(player, destination)
		end
	end)
end

-- Shows or hides a whole gate (event gates exist only while their event runs)
local function setGateShown(gate: Instance, shown: boolean)
	for _, part in gate:GetDescendants() do
		if part:IsA("BasePart") then
			if part:GetAttribute("ShownTransparency") == nil then
				part:SetAttribute("ShownTransparency", part.Transparency)
				part:SetAttribute("ShownCollide", part.CanCollide)
			end
			part.Transparency = if shown then part:GetAttribute("ShownTransparency") else 1
			part.CanCollide = shown and part:GetAttribute("ShownCollide") == true
			if part.Name == "PortalTrigger" then
				part.CanTouch = shown
			end
		elseif part:IsA("ParticleEmitter") or part:IsA("Light") or part:IsA("BillboardGui") then
			(part :: any).Enabled = shown
		end
	end
end

local function buildGates(info)
	local world = info.World
	local folder = Instance.new("Folder")
	folder.Name = "Gates"
	folder.Parent = info.Folder
	local destinations = {}
	if world.Id == "green" then
		for _, other in Content.Worlds do
			if other.Id ~= "green" then
				table.insert(destinations, other.Id)
			end
		end
		table.insert(destinations, "home")
	else
		destinations = { "home", "green" }
	end
	for i, destination in destinations do
		local cf = info.Gates[i]
		if cf then
			local target = Content.World[destination]
			local color = if target then target.Theme.AtmosphereColor else Color3.fromRGB(140, 220, 140)
			local title = if target then (target.Icon .. " " .. target.Name) else "🏠 My Island"
			local subtitle = nil
			if target and target.Unlock and target.Unlock.Level and target.Unlock.Level > 1 then
				subtitle = "Level " .. target.Unlock.Level .. " · " .. Format.Abbreviate(target.Unlock.Coins or 0) .. " coins"
			elseif target and target.Event then
				subtitle = "Seasonal event"
			end
			local gate, portal, trigger = Structures.Gate(folder, cf, color, title, subtitle)
			gate.Name = "Gate_" .. destination
			portal:SetAttribute("Destination", destination)
			CollectionService:AddTag(portal, "WorldGate")
			WorldService.ConnectPortal(trigger, destination)
			if target and target.Event then
				gate:SetAttribute("Event", target.Event)
				-- hide the event gate when its event is not running
				setGateShown(gate, WorldService:IsAvailable(target))
			end
		end
	end
end

----------------------------------------------------------------------------------------------------
-- Building worlds
----------------------------------------------------------------------------------------------------

function WorldService:BuildWorld(world)
	if WorldService.Infos[world.Id] then
		return WorldService.Infos[world.Id]
	end
	local started = os.clock()
	local ok, result = pcall(WorldBuilder.Build, world, worldsFolder)
	if not ok then
		warn("[WorldService] failed to build " .. world.Id .. ": " .. tostring(result))
		return nil
	end
	local info = result
	WorldService.Infos[world.Id] = info
	info.Folder:SetAttribute("Radius", info.Radius)
	info.Folder:SetAttribute("Origin", info.Origin)
	buildGates(info)
	WorldService.WorldBuilt:Fire(info)
	print(string.format("[WorldService] built %s in %.2fs", world.Name, os.clock() - started))
	return info
end

function WorldService:LocateWorld(position: Vector3): string?
	local best, bestDist = nil, math.huge
	for worldId, info in WorldService.Infos do
		local delta = Vector3.new(position.X - info.Origin.X, 0, position.Z - info.Origin.Z)
		local dist = delta.Magnitude
		if dist < info.Radius and dist < bestDist then
			best, bestDist = worldId, dist
		end
	end
	return best
end

----------------------------------------------------------------------------------------------------
-- Mechanics
----------------------------------------------------------------------------------------------------

local lavaDebounce: { [Player]: number } = {}

local function hookLava(part: BasePart)
	part.Touched:Connect(function(hit)
		local character = hit.Parent
		local player = character and Players:GetPlayerFromCharacter(character)
		if not player then
			return
		end
		local now = os.clock()
		if (lavaDebounce[player] or 0) > now then
			return
		end
		lavaDebounce[player] = now + 0.6
		local data = Services.DataService:Get(player)
		if data and data.Abilities.ember_ward then
			return
		end
		local humanoid = character:FindFirstChildOfClass("Humanoid")
		if humanoid and humanoid.Health > 0 then
			humanoid:TakeDamage(18)
			Notify.Effect(player, "Burn", {})
			if not data or not data.Abilities.ember_ward then
				Notify.Send(player, "Ouch! Lava burns. Cinder can forge you an Ember Ward.", "Error", { Throttle = "lava" })
			end
		end
	end)
end

local function runGeysers()
	while true do
		task.wait(6)
		for _, vent in CollectionService:GetTagged("Geyser") do
			vent:SetAttribute("Active", true)
			local fx = vent:FindFirstChildWhichIsA("ParticleEmitter")
			if fx then
				fx.Enabled = true
			end
		end
		task.wait(2.5)
		for _, vent in CollectionService:GetTagged("Geyser") do
			vent:SetAttribute("Active", false)
			local fx = vent:FindFirstChildWhichIsA("ParticleEmitter")
			if fx then
				fx.Enabled = false
			end
		end
	end
end

local function runGusts()
	while true do
		task.wait(18)
		for worldId, info in WorldService.Infos do
			local world = Content.World[worldId]
			if table.find(world.Mechanics, "Gusts") then
				local angle = math.random() * math.pi * 2
				info.Folder:SetAttribute("GustDirection", Vector3.new(math.cos(angle), 0, math.sin(angle)))
				info.Folder:SetAttribute("GustUntil", Workspace:GetServerTimeNow() + 4)
			end
		end
	end
end

----------------------------------------------------------------------------------------------------
-- Location tracking + cloud catch
----------------------------------------------------------------------------------------------------

local function trackPlayers()
	while true do
		task.wait(0.5)
		for _, player in Players:GetPlayers() do
			local character = player.Character
			local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
			local humanoid = character and character:FindFirstChildOfClass("Humanoid")
			if root and humanoid and humanoid.Health > 0 then
				local position = root.Position
				local location = Services.IslandService:LocatePlot(position)
				local worldId = nil
				if location then
					player:SetAttribute("World", "island")
					player:SetAttribute("IslandOwner", location)
				else
					worldId = WorldService:LocateWorld(position)
					player:SetAttribute("World", worldId or "sky")
					player:SetAttribute("IslandOwner", nil)
				end
				-- safety net: fell into the clouds
				local floorY = if worldId then WorldService.Infos[worldId].Origin.Y - 130 else Content.IslandConfig.PlotHeight - 130
				if position.Y < floorY then
					local target = if worldId then WorldService.Infos[worldId].Spawn else Services.IslandService:GetSpawn(player)
					if target then
						WorldService:Teleport(player, target)
						Notify.Send(player, "The clouds caught you! ☁️", "Info", { Throttle = "clouds" })
					end
				end
			end
		end
	end
end

----------------------------------------------------------------------------------------------------

function WorldService:Start()
	worldsFolder = Instance.new("Folder")
	worldsFolder.Name = "Worlds"
	worldsFolder.Parent = Workspace

	-- terrain clouds above for atmosphere
	local terrain = Workspace.Terrain
	local clouds = terrain:FindFirstChildOfClass("Clouds") or Instance.new("Clouds")
	clouds.Cover = 0.55
	clouds.Density = 0.45
	clouds.Parent = terrain
	terrain.Decoration = true

	for _, world in Content.Worlds do
		if not world.Event or Content.IsEventActive(world.Event) then
			self:BuildWorld(world)
		end
	end

	-- event regions that start while this server is running
	task.spawn(function()
		while true do
			task.wait(300)
			for _, world in Content.Worlds do
				if world.Event and Content.IsEventActive(world.Event) and not WorldService.Infos[world.Id] then
					self:BuildWorld(world)
					-- reveal its gate in the hub that was hidden at server start
					local hub = WorldService.Infos.green
					local gate = hub and hub.Folder:FindFirstChild("Gate_" .. world.Id, true)
					if gate then
						setGateShown(gate, true)
					end
					Notify.Announce("🎉 " .. world.Name .. " has opened! Walk through its gate on Green Cloud Island.")
				elseif world.Event and not Content.IsEventActive(world.Event) then
					-- the event ended: hide its hub gate so no gate leads nowhere
					local hub = WorldService.Infos.green
					local gate = hub and hub.Folder:FindFirstChild("Gate_" .. world.Id, true)
					if gate then
						setGateShown(gate, false)
					end
				end
			end
		end
	end)

	for _, part in CollectionService:GetTagged("Lava") do
		hookLava(part)
	end
	CollectionService:GetInstanceAddedSignal("Lava"):Connect(hookLava)
	task.spawn(runGeysers)
	task.spawn(runGusts)
	task.spawn(trackPlayers)

	-- The day / night cycle is computed from server time on each client
	-- (Formulas.ClockTime), so per-world lighting overrides stay client-side
	-- and spawn rules on the server use the same clock.

	Players.PlayerRemoving:Connect(function(player)
		travelCooldown[player] = nil
		lastSafe[player] = nil
		lavaDebounce[player] = nil
		portalGrace[player] = nil
		portalNotice[player] = nil
	end)

	Net.Handle("UnlockWorld", function(player, worldId: string)
		local data = Services.DataService:Get(player)
		local world = Content.World[worldId]
		if not world then
			return false, "Unknown world"
		end
		local ok, reason = self:CanUnlock(data, world)
		if not ok then
			return false, reason
		end
		local paid, payReason = Services.EconomyService:Pay(player, { Coins = world.Unlock.Coins or 0 })
		if not paid then
			return false, payReason
		end
		data.Worlds[worldId] = true
		Services.DataService:Changed(player, "Worlds")
		GameEvents.Fire(player, "UnlockWorld", { Target = worldId, World = worldId })
		Notify.Effect(player, "WorldUnlocked", { World = worldId })
		Notify.Announce(string.format("%s unlocked %s %s!", player.DisplayName, world.Icon, world.Name), world.Theme.AtmosphereColor)
		return true, world.Name .. " unlocked! Travel there from the Worlds menu."
	end, { Args = { "string" }, Rate = 1, Burst = 3 })

	Net.Handle("Travel", function(player, destination: string)
		local now = os.clock()
		if (travelCooldown[player] or 0) > now then
			return false, "Please wait a moment"
		end
		travelCooldown[player] = now + 2
		if Services.TradeService:IsTrading(player) then
			return false, "Finish your trade first"
		end
		if Services.AscensionService:IsInTrial(player) then
			return false, "You are in a Sky Trial!"
		end
		if destination == "home" then
			return Services.IslandService:SendHome(player)
		end
		local visitId = destination:match("^visit:(%d+)$")
		if visitId then
			return Services.IslandService:Visit(player, tonumber(visitId) :: number)
		end
		return self:TravelToWorld(player, destination)
	end, { Args = { "string" }, Rate = 1, Burst = 3 })
end

return WorldService
