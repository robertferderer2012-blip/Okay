--[[
	WorldBuilder
	Turns a world config into a playable region and returns a WorldInfo table of
	"spots" that the gameplay services populate (resource nodes, chests,
	artifacts, creatures, NPC, gates, puzzle, trial obelisk...).

	Layout (deterministic from Layout.Seed, so ids/positions are stable):
		* main island at Origin with the spawn plaza in the middle
		* satellites in a ring, connected by bridges or jump pads (with return pads)
		* a hidden cave inside a rocky hill on one satellite (entrance behind a curtain)
		* a secret island far out, reachable by a faint trail of floating platforms
		  (invisible ones in worlds with the HiddenPlatforms mechanic)
		* a puzzle vault on the main island, an artifact spire with a bounce pad,
		  and a floating rock ledge hiding one artifact
		* a sea of clouds below everything
]]

local Workspace = game:GetService("Workspace")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Content = require(Shared:WaitForChild("Content"))

local World = script.Parent
local IslandTerrain = require(World:WaitForChild("IslandTerrain"))
local Props = require(World:WaitForChild("Props"))
local Structures = require(World:WaitForChild("Structures"))

local WorldBuilder = {}

local TAU = math.pi * 2
local GRAVITY = 196.2

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

local function rngRange(rng: Random, range: { number }): number
	return range[1] + rng:NextNumber() * (range[2] - range[1])
end

-- Velocity that carries a body from `from` to `to` in `time` seconds
function WorldBuilder.LaunchVelocity(from: Vector3, to: Vector3, time: number): Vector3
	local delta = to - from
	return Vector3.new(delta.X / time, delta.Y / time + 0.5 * GRAVITY * time, delta.Z / time)
end

local Reserve = {}
Reserve.__index = Reserve

local function newReserve()
	return setmetatable({ circles = {} }, Reserve)
end

function Reserve:Add(position: Vector3, radius: number)
	table.insert(self.circles, { P = flat(position), R = radius, Y = position.Y })
end

function Reserve:Free(position: Vector3, radius: number): boolean
	local p = flat(position)
	for _, circle in self.circles do
		if math.abs(circle.Y - position.Y) < 40 and (circle.P - p).Magnitude < circle.R + radius then
			return false
		end
	end
	return true
end

function WorldBuilder.ApplyTerrainColors(world)
	local terrain = Workspace.Terrain
	local theme = world.Theme
	terrain:SetMaterialColor(theme.Top, theme.TopColor)
	terrain:SetMaterialColor(theme.Under, theme.UnderColor)
	if theme.Accent and theme.AccentColor then
		terrain:SetMaterialColor(theme.Accent, theme.AccentColor)
	end
end

function WorldBuilder.Build(world, parent: Instance)
	local layout = world.Layout
	local theme = world.Theme
	local rng = Random.new(layout.Seed)
	local origin: Vector3 = world.Origin
	local hidden = table.find(world.Mechanics, "HiddenPlatforms") ~= nil

	local folder = Instance.new("Folder")
	folder.Name = "World_" .. world.Id
	folder:SetAttribute("WorldId", world.Id)
	folder.Parent = parent
	local propsFolder = Instance.new("Folder")
	propsFolder.Name = "Props"
	propsFolder.Parent = folder
	local structFolder = Instance.new("Folder")
	structFolder.Name = "Structures"
	structFolder.Parent = folder

	WorldBuilder.ApplyTerrainColors(world)

	local reserve = newReserve()
	local info = {
		World = world,
		Folder = folder,
		Origin = origin,
		Islands = {},
		Zones = {},
		NodeSpots = {},
		ChestSpots = {},
		ArtifactSpots = {},
		CreatureSpots = { Roam = {} },
		Gates = {},
		Radius = 0,
	}

	local function ground(position: Vector3): Vector3
		return IslandTerrain.GroundAt(position) or position
	end

	-- MAIN ISLAND -----------------------------------------------------------------------------
	local mainRadius = layout.MainRadius
	IslandTerrain.Fill(origin, mainRadius, {
		Top = theme.Top, Under = theme.Under, Accent = theme.Accent, Rng = rng, Hills = 3, Depth = 0.9,
	})
	local main = { Center = origin, Radius = mainRadius, Kind = "Main", ZoneId = world.Id .. "_main", Name = world.Name }
	table.insert(info.Islands, main)
	table.insert(info.Zones, { Id = main.ZoneId, Name = world.Name, Position = origin, Radius = mainRadius })

	-- SATELLITES --------------------------------------------------------------------------------
	local count = #layout.Satellites
	local baseAngle = rng:NextNumber() * TAU
	for i, name in layout.Satellites do
		local angle = baseAngle + (i - 1) / count * TAU + (rng:NextNumber() - 0.5) * 0.4
		local dist = rngRange(rng, layout.SatelliteDistance)
		local radius = rngRange(rng, layout.SatelliteRadius)
		local center = origin + Vector3.new(math.cos(angle) * dist, -10 + rng:NextNumber() * 28, math.sin(angle) * dist)
		IslandTerrain.Fill(center, radius, {
			Top = theme.Top, Under = theme.Under, Accent = theme.Accent, Rng = rng, Hills = 1, Depth = 0.8,
		})
		local island = { Center = center, Radius = radius, Kind = "Satellite", Index = i, Angle = angle, ZoneId = world.Id .. "_sat" .. i, Name = name }
		table.insert(info.Islands, island)
		table.insert(info.Zones, { Id = island.ZoneId, Name = name, Position = center, Radius = radius + 6 })
	end

	-- SECRET ISLAND -----------------------------------------------------------------------------
	local secretAngle = baseAngle + (0.5 / count) * TAU
	local secretCenter = origin + Vector3.new(math.cos(secretAngle) * 440, 36, math.sin(secretAngle) * 440)
	local secretRadius = 30
	IslandTerrain.Fill(secretCenter, secretRadius, { Top = theme.Top, Under = theme.Under, Accent = theme.Accent, Rng = rng, Depth = 1 })
	local secret = { Center = secretCenter, Radius = secretRadius, Kind = "Secret", ZoneId = world.Id .. "_secret", Name = layout.SecretIsland }
	table.insert(info.Islands, secret)
	table.insert(info.Zones, { Id = secret.ZoneId, Name = layout.SecretIsland, Position = secretCenter, Radius = secretRadius + 4, Secret = true })
	info.Radius = 440 + secretRadius + 60

	-- Satellite helpers
	local satellites = {}
	for _, island in info.Islands do
		if island.Kind == "Satellite" then
			table.insert(satellites, island)
		end
	end
	local caveIsland = satellites[math.min(2, #satellites)]
	local pathIsland = satellites[1]

	-- HIDDEN CAVE -------------------------------------------------------------------------------
	do
		local outward = flat(caveIsland.Center - origin).Unit
		local cave = IslandTerrain.CaveHill(caveIsland.Center, outward, theme.Under, theme.Top)
		caveIsland.HasCave = true
		reserve:Add(caveIsland.Center, 27)
		Structures.CaveCover(structFolder, cave.Entrance - outward * 0.5, outward, layout.CaveCover or "Waterfall")
		local chamber: Vector3 = cave.Chamber
		local inward = -outward
		local side = inward:Cross(Vector3.new(0, 1, 0))
		info.CaveChamber = chamber
		table.insert(info.Zones, { Id = world.Id .. "_cave", Name = layout.Cave, Position = chamber, Radius = 11, Secret = true, MaxHeight = 14 })
		info.CaveChest = CFrame.lookAt(chamber + side * 5 + Vector3.new(0, 0.4, 0), chamber + Vector3.new(0, 0.4, 0) - outward)
		info.CaveArtifact = CFrame.new(chamber - side * 5 + Vector3.new(0, 2.5, 0))
		info.CreatureSpots.Cave = CFrame.new(chamber + inward * 3 + Vector3.new(0, 0.5, 0))
		-- glow so the cave feels magical once found
		local glow = Instance.new("Part")
		glow.Name = "CaveGlow"
		glow.Anchored = true
		glow.CanCollide = false
		glow.CanQuery = false
		glow.CanTouch = false
		glow.Transparency = 1
		glow.Size = Vector3.new(1, 1, 1)
		glow.Position = chamber + Vector3.new(0, 8, 0)
		local light = Instance.new("PointLight")
		light.Color = theme.AtmosphereColor
		light.Range = 22
		light.Brightness = 1.4
		light.Parent = glow
		glow.Parent = structFolder
	end

	-- SECRET PATH -------------------------------------------------------------------------------
	do
		local dir = flat(secretCenter - pathIsland.Center).Unit
		local startPos = ground(pathIsland.Center + dir * (pathIsland.Radius - 4))
		local endPos = ground(secretCenter - dir * (secretRadius - 4))
		local distance = (flat(endPos) - flat(startPos)).Magnitude
		local steps = math.max(3, math.floor(distance / 15))
		local style = if hidden then "Shadow" elseif table.find(world.Mechanics, "Crumbling") then "Stone" else "Cloud"
		local midIndex = math.floor(steps / 2)
		for i = 1, steps - 1 do
			local t = i / steps
			local pos = startPos:Lerp(endPos, t) + Vector3.new(0, math.sin(t * math.pi) * 6, 0)
			local size = if i == midIndex then Vector3.new(14, 2, 14) else Vector3.new(8, 2, 8)
			local platform = Structures.Platform(structFolder, CFrame.new(pos - Vector3.new(0, 1, 0)), size, style, hidden)
			platform.Name = "SecretPath"
			if style == "Stone" and i ~= midIndex then
				platform:SetAttribute("Crumble", true)
				game:GetService("CollectionService"):AddTag(platform, "Crumble")
			end
			if i == midIndex then
				info.CreatureSpots.Hidden = CFrame.new(pos + Vector3.new(0, 0.5, 0))
			end
		end
		reserve:Add(startPos, 8)
		-- a small hint marker at the start of the trail
		local marker = Instance.new("Part")
		marker.Name = "TrailMarker"
		marker.Anchored = true
		marker.CanCollide = false
		marker.CanQuery = false
		marker.Shape = Enum.PartType.Ball
		marker.Material = Enum.Material.Neon
		marker.Color = theme.AtmosphereColor
		marker.Size = Vector3.new(1.2, 1.2, 1.2)
		marker.Position = startPos + Vector3.new(0, 3, 0)
		marker:SetAttribute("Bob", 0.5)
		marker.Parent = structFolder
		local sparkles = Instance.new("ParticleEmitter")
		sparkles.Texture = "rbxasset://textures/particles/sparkles_main.dds"
		sparkles.Rate = 4
		sparkles.Lifetime = NumberRange.new(1, 2)
		sparkles.Speed = NumberRange.new(1, 2)
		sparkles.Size = NumberSequence.new(0.4, 0)
		sparkles.Parent = marker
	end

	-- SPAWN PLAZA -------------------------------------------------------------------------------
	local spawnGround = ground(origin)
	local isHub = world.Id == "green"
	Structures.SpawnPad(structFolder, CFrame.new(spawnGround), theme.AtmosphereColor)
	reserve:Add(spawnGround, if isHub then 46 else 30)
	info.Spawn = CFrame.new(spawnGround + Vector3.new(0, 4, 0))
	info.NpcCFrame = CFrame.lookAt(spawnGround + Vector3.new(9, 0, -9), spawnGround + Vector3.new(0, 0, -2))

	if isHub then
		-- ring of gates for every other world + home (WorldService fills them in)
		local gateCount = 0
		for _, other in Content.Worlds do
			if other.Id ~= world.Id then
				gateCount += 1
			end
		end
		gateCount += 1 -- home gate
		local ring = 32
		for i = 1, gateCount do
			local angle = math.pi / 2 + (i - 1) / gateCount * TAU
			local pos = ground(origin + Vector3.new(math.cos(angle) * ring, 0, math.sin(angle) * ring))
			table.insert(info.Gates, CFrame.lookAt(pos, Vector3.new(origin.X, pos.Y, origin.Z)))
		end
		info.HelperNpcs = {
			CFrame.lookAt(spawnGround + Vector3.new(-9, 0, -9), spawnGround),
			CFrame.lookAt(spawnGround + Vector3.new(0, 0, 13), spawnGround),
		}
	else
		for i = 1, 2 do
			local pos = ground(origin + Vector3.new((i - 1.5) * 18, 0, 22))
			table.insert(info.Gates, CFrame.lookAt(pos, Vector3.new(origin.X, pos.Y, origin.Z)))
		end
	end
	info.TrialCFrame = CFrame.new(ground(origin + Vector3.new(-20, 0, 6)))
	if table.find(world.Mechanics, "WishFountain") then
		local fountainPos = ground(origin + Vector3.new(24, 0, 4))
		info.WishCFrame = CFrame.new(fountainPos)
		reserve:Add(fountainPos, 14)
	end

	-- PUZZLE VAULT ------------------------------------------------------------------------------
	local vaultAngle = baseAngle + math.pi + (0.5 / count) * TAU
	if world.Puzzle then
		local vaultPos = ground(origin + Vector3.new(math.cos(vaultAngle), 0, math.sin(vaultAngle)) * (mainRadius * 0.58))
		local facing = flat(origin - vaultPos).Unit
		-- the vault door sits on local -Z, so look toward the island center
		local vaultCf = CFrame.lookAt(vaultPos, vaultPos + facing)
		local _, door, interior = Structures.Vault(structFolder, vaultCf, theme.AtmosphereColor)
		local doorFront = door.Position + facing * 2
		local plazaCenter = ground(vaultPos + facing * 26)
		reserve:Add(vaultPos, 18)
		reserve:Add(plazaCenter, 18)
		local pieces = {}
		local n = world.Puzzle.Count
		local side = facing:Cross(Vector3.new(0, 1, 0))
		for i = 1, n do
			local t = if n == 1 then 0.5 else (i - 1) / (n - 1)
			local arc = (t - 0.5) * math.pi * 0.9
			local pos = ground(plazaCenter + side * math.sin(arc) * 14 + facing * (math.cos(arc) * 8 - 4))
			table.insert(pieces, CFrame.lookAt(pos, Vector3.new(plazaCenter.X, pos.Y, plazaCenter.Z)))
		end
		local tabletPos = ground(plazaCenter + facing * 10)
		info.Puzzle = {
			Kind = world.Puzzle.Type,
			Pieces = pieces,
			Tablet = CFrame.lookAt(tabletPos, tabletPos + facing),
			Door = door,
			DoorFront = doorFront,
			Chest = interior.Chest,
			Creature = interior.Creature,
			Center = plazaCenter,
			Vault = vaultCf,
		}
		info.CreatureSpots.Vault = interior.Creature
	end

	-- ARTIFACT SPIRE ------------------------------------------------------------------------------
	local spireAngle = vaultAngle + math.pi * 0.7
	local spirePos = ground(origin + Vector3.new(math.cos(spireAngle), 0, math.sin(spireAngle)) * (mainRadius * 0.62))
	local _, spireTop = Structures.Spire(structFolder, CFrame.new(spirePos), 30, theme.UnderColor)
	reserve:Add(spirePos, 12)
	local padPos = spirePos + flat(origin - spirePos).Unit * 7
	padPos = ground(padPos)
	Structures.JumpPad(structFolder, CFrame.new(padPos), WorldBuilder.LaunchVelocity(padPos + Vector3.new(0, 3, 0), spireTop.Position + Vector3.new(0, 3, 0), 1.1), theme.AtmosphereColor)

	-- FLOATING LEDGE --------------------------------------------------------------------------------
	local ledgeIsland = satellites[math.min(3, #satellites)]
	local ledgeDir = flat(ledgeIsland.Center - origin).Unit
	local ledgeEdge = ground(ledgeIsland.Center + ledgeDir * (ledgeIsland.Radius - 3))
	local ledgePos = ledgeEdge + ledgeDir * 13 + Vector3.new(0, -5, 0)
	local ledge = Structures.Platform(structFolder, CFrame.new(ledgePos), Vector3.new(9, 3, 9), "Stone", false)
	ledge.Name = "FloatingLedge"
	ledge.Color = theme.UnderColor
	ledge.Material = Enum.Material.Rock

	-- ARTIFACT SPOTS ----------------------------------------------------------------------------
	local artifactSpots = {
		info.CaveArtifact,
		CFrame.new(ground(secretCenter + Vector3.new(6, 0, 6)) + Vector3.new(0, 2.5, 0)),
		spireTop + Vector3.new(0, 2, 0),
		CFrame.new(ledgePos + Vector3.new(0, 3.5, 0)),
	}
	for i = 1, #world.Artifacts do
		local spot = artifactSpots[i]
		if not spot then
			local island = satellites[((i - 1) % #satellites) + 1]
			spot = CFrame.new(ground(island.Center + Vector3.new(island.Radius * 0.5, 0, 0)) + Vector3.new(0, 2.5, 0))
		end
		info.ArtifactSpots[i] = spot
	end

	-- CONNECTORS ------------------------------------------------------------------------------
	for index, island in satellites do
		local dir = flat(island.Center - origin).Unit
		local mainEdge = ground(origin + dir * (mainRadius - 4))
		local satEdge = ground(island.Center - dir * (island.Radius - 4))
		local style = layout.Connector
		local useBridge = style == "Bridge" or (style == "Mixed" and index % 2 == 1)
		if useBridge then
			local bridgeStyle = if world.Id == "crystal" or world.Id == "celestial" then "Crystal" elseif world.Id == "ruins" then "Stone" else "Bridge"
			Structures.Bridge(structFolder, mainEdge + Vector3.new(0, 0.3, 0), satEdge + Vector3.new(0, 0.3, 0), bridgeStyle)
		else
			local outPad = mainEdge - dir * 2
			local landing = ground(island.Center - dir * (island.Radius * 0.45))
			Structures.JumpPad(structFolder, CFrame.new(outPad), WorldBuilder.LaunchVelocity(outPad + Vector3.new(0, 3, 0), landing + Vector3.new(0, 4, 0), 2), theme.AtmosphereColor)
			local backPad = satEdge + dir * 2
			local backLanding = ground(origin + dir * (mainRadius * 0.7))
			Structures.JumpPad(structFolder, CFrame.new(backPad), WorldBuilder.LaunchVelocity(backPad + Vector3.new(0, 3, 0), backLanding + Vector3.new(0, 4, 0), 2), theme.AtmosphereColor)
			reserve:Add(outPad, 6)
			reserve:Add(backPad, 6)
		end
		reserve:Add(mainEdge, 6)
		reserve:Add(satEdge, 6)
	end

	-- Secret island needs a way back: a pad toward the main island
	do
		local dir = flat(origin - secretCenter).Unit
		local padSpot = ground(secretCenter + dir * (secretRadius - 6))
		local landing = ground(origin + flat(secretCenter - origin).Unit * (mainRadius * 0.6))
		Structures.JumpPad(structFolder, CFrame.new(padSpot), WorldBuilder.LaunchVelocity(padSpot + Vector3.new(0, 3, 0), landing + Vector3.new(0, 4, 0), 2.6), theme.AtmosphereColor)
	end

	-- MECHANIC FEATURES ---------------------------------------------------------------------------
	if table.find(world.Mechanics, "IceLakes") then
		for i = 1, 4 do
			local island = info.Islands[((i - 1) % 3) + 1]
			if island.Kind ~= "Secret" then
				for _ = 1, 10 do
					local a = rng:NextNumber() * TAU
					local d = rng:NextNumber() * island.Radius * 0.5
					local p = ground(island.Center + Vector3.new(math.cos(a) * d, 0, math.sin(a) * d))
					local r = math.min(island.Radius * 0.35, 12 + rng:NextNumber() * 8)
					if reserve:Free(p, r) then
						IslandTerrain.Patch(p, r, Enum.Material.Ice)
						reserve:Add(p, r * 0.6)
						break
					end
				end
			end
		end
	end

	local padColor = theme.AtmosphereColor
	if table.find(world.Mechanics, "BouncePads") and world.Id ~= "green" and world.Id ~= "rainbow" then
		for _ = 1, 6 do
			local island = info.Islands[rng:NextInteger(1, #info.Islands - 1)]
			local a = rng:NextNumber() * TAU
			local d = rng:NextNumber() * island.Radius * 0.7
			local p = ground(island.Center + Vector3.new(math.cos(a) * d, 0, math.sin(a) * d))
			if reserve:Free(p, 6) then
				Structures.JumpPad(structFolder, CFrame.new(p), Vector3.new(0, 120, 0), padColor)
				reserve:Add(p, 6)
			end
		end
	end

	-- PROPS -------------------------------------------------------------------------------------
	local function scatter(radiusNeeded: number, attempts: number, islandFilter): Vector3?
		for _ = 1, attempts do
			local island
			local roll = rng:NextNumber()
			if roll < 0.5 or #satellites == 0 then
				island = main
			else
				island = satellites[rng:NextInteger(1, #satellites)]
			end
			if islandFilter and not islandFilter(island) then
				island = main
			end
			local a = rng:NextNumber() * TAU
			local d = math.sqrt(rng:NextNumber()) * (island.Radius - 6 - radiusNeeded)
			local candidate = island.Center + Vector3.new(math.cos(a) * d, 0, math.sin(a) * d)
			if reserve:Free(candidate, radiusNeeded) then
				local hit = ground(candidate)
				if math.abs(hit.Y - island.Center.Y) < 14 then
					return hit
				end
			end
		end
		return nil
	end

	for _, entry in world.Props do
		local footprint = Props.Footprint[entry.Kind] or 2.5
		for _ = 1, entry.Count do
			local position = scatter(footprint, 14)
			if position then
				local cf = CFrame.new(position) * CFrame.Angles(0, rng:NextNumber() * TAU, 0)
				Props.Place(entry.Kind, propsFolder, cf, rng, theme)
				if entry.Kind ~= "Flower" and entry.Kind ~= "Cloudlet" then
					reserve:Add(position, footprint)
				end
			end
		end
	end
	-- a few props on the secret island make it feel special
	for i = 1, 6 do
		local a = i / 6 * TAU
		local p = ground(secretCenter + Vector3.new(math.cos(a) * 16, 0, math.sin(a) * 16))
		Props.Place("Flower", propsFolder, CFrame.new(p), rng, theme)
	end

	-- CHEST SPOTS ------------------------------------------------------------------------------
	local chests = {}
	table.insert(chests, info.CaveChest)
	table.insert(chests, CFrame.lookAt(ground(secretCenter - Vector3.new(6, 0, 6)), secretCenter))
	local satIndex = 1
	while #chests < world.Chests do
		local island
		if satIndex <= #satellites then
			island = satellites[satIndex]
			satIndex += 1
			if island.HasCave then
				continue
			end
		else
			island = main
		end
		local dir = flat(island.Center - origin)
		dir = if dir.Magnitude > 1 then dir.Unit else Vector3.new(rng:NextNumber() - 0.5, 0, rng:NextNumber() - 0.5).Unit
		local found
		for _ = 1, 20 do
			local a = math.atan2(dir.Z, dir.X) + (rng:NextNumber() - 0.5) * 1.6
			local p = island.Center + Vector3.new(math.cos(a), 0, math.sin(a)) * (island.Radius * 0.75)
			if reserve:Free(p, 3) then
				found = ground(p)
				break
			end
		end
		found = found or ground(island.Center + dir * island.Radius * 0.5)
		reserve:Add(found, 4)
		table.insert(chests, CFrame.lookAt(found, Vector3.new(island.Center.X, found.Y, island.Center.Z)))
	end
	for i = 1, world.Chests do
		info.ChestSpots[i] = chests[i]
	end

	-- RESOURCE NODE SPOTS ------------------------------------------------------------------------
	local resources = Content.ResourcesByWorld[world.Id] or {}
	for _, resource in resources do
		local spots = {}
		local amount = if resource.Rare then math.max(3, math.floor(world.NodesPerResource / 4)) else world.NodesPerResource
		for _ = 1, amount do
			local position = scatter(3, 20)
			if position then
				reserve:Add(position, 3.5)
				table.insert(spots, CFrame.new(position) * CFrame.Angles(0, rng:NextNumber() * TAU, 0))
			end
		end
		info.NodeSpots[resource.Id] = spots
	end
	-- rare nodes also hide on the secret island
	for _, resource in resources do
		if resource.Rare then
			local p = ground(secretCenter + Vector3.new(-8, 0, 10))
			table.insert(info.NodeSpots[resource.Id], CFrame.new(p))
		end
	end

	-- CREATURE ROAM SPOTS ---------------------------------------------------------------------------
	for _ = 1, 24 do
		local position = scatter(2, 10)
		if position then
			table.insert(info.CreatureSpots.Roam, CFrame.new(position + Vector3.new(0, 0.2, 0)))
		end
	end
	info.CreatureSpots.Secret = CFrame.new(ground(secretCenter + Vector3.new(4, 0, -8)) + Vector3.new(0, 0.2, 0))

	-- CLOUD SEA ---------------------------------------------------------------------------------
	Structures.CloudSea(structFolder, origin, theme.CloudColor, rng)

	return info
end

return WorldBuilder
