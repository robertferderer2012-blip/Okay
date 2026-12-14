--[[
	IslandTerrain
	Sculpts smooth floating islands with Roblox terrain: a flat top layer on an
	inverted, lumpy rock cone. Used for every world island and every player plot.
]]

local Workspace = game:GetService("Workspace")

local IslandTerrain = {}

local function terrain(): Terrain
	return Workspace.Terrain
end

export type IslandOptions = {
	Top: Enum.Material,
	Under: Enum.Material,
	Accent: Enum.Material?,
	Depth: number?, -- multiplier of radius
	Lumps: number?,
	Hills: number?,
	Rng: Random?,
}

-- Top surface of the island ends up at center.Y (within one voxel)
function IslandTerrain.Fill(center: Vector3, radius: number, options: IslandOptions)
	local t = terrain()
	local rng = options.Rng or Random.new(math.floor(center.X + center.Z))
	local depth = radius * (options.Depth or 0.85)

	-- top slab
	t:FillCylinder(CFrame.new(center - Vector3.new(0, 3, 0)), 6, radius, options.Top)
	-- soil rim just below the top so the edge reads as a thick layer
	t:FillCylinder(CFrame.new(center - Vector3.new(0, 8, 0)), 6, radius * 0.97, options.Accent or options.Under)

	-- tapered underside
	local steps = math.max(3, math.ceil(depth / 6))
	for i = 1, steps do
		local f = i / steps
		local r = math.max(3, radius * (1 - f ^ 1.15) * 0.95)
		t:FillCylinder(CFrame.new(center - Vector3.new(0, 10 + (i - 0.5) * 6, 0)), 7, r, options.Under)
	end

	-- lumpy rocks on the underside
	for _ = 1, options.Lumps or math.floor(radius / 8) do
		local angle = rng:NextNumber() * math.pi * 2
		local dist = rng:NextNumber() * radius * 0.6
		local y = -12 - rng:NextNumber() * depth * 0.6
		local size = radius * (0.12 + rng:NextNumber() * 0.18)
		t:FillBall(center + Vector3.new(math.cos(angle) * dist, y, math.sin(angle) * dist), size, options.Under)
	end

	-- gentle hills on top (kept low so the island stays walkable)
	for _ = 1, options.Hills or 0 do
		local angle = rng:NextNumber() * math.pi * 2
		local dist = rng:NextNumber() * radius * 0.65
		local size = 8 + rng:NextNumber() * radius * 0.12
		t:FillBall(center + Vector3.new(math.cos(angle) * dist, -size * 0.75, math.sin(angle) * dist), size, options.Top)
	end
end

-- Thin patch of another material on the surface (ice lakes, paths, sand)
function IslandTerrain.Patch(center: Vector3, radius: number, material: Enum.Material)
	terrain():FillCylinder(CFrame.new(center - Vector3.new(0, 2, 0)), 4.2, radius, material)
end

-- Rocky hill with a hollow chamber and a tunnel opening toward `direction`
function IslandTerrain.CaveHill(ground: Vector3, direction: Vector3, hillMaterial: Enum.Material, floorMaterial: Enum.Material)
	local t = terrain()
	local dir = Vector3.new(direction.X, 0, direction.Z).Unit
	local hillCenter = ground + Vector3.new(0, 8, 0)
	t:FillBall(hillCenter, 24, hillMaterial)
	local chamber = ground + Vector3.new(0, 11, 0)
	t:FillBall(chamber, 13.5, Enum.Material.Air)
	-- flat floor
	t:FillBlock(CFrame.new(ground + Vector3.new(0, -1.5, 0)), Vector3.new(30, 4, 30), floorMaterial)
	-- tunnel
	local tunnelCenter = ground + dir * 18 + Vector3.new(0, 5, 0)
	t:FillBlock(CFrame.lookAt(tunnelCenter, tunnelCenter + dir), Vector3.new(9, 10, 16), Enum.Material.Air)
	t:FillBlock(CFrame.lookAt(tunnelCenter - Vector3.new(0, 5.5, 0), tunnelCenter - Vector3.new(0, 5.5, 0) + dir), Vector3.new(10, 3, 17), floorMaterial)
	return {
		Chamber = ground + Vector3.new(0, 0.5, 0),
		Entrance = ground + dir * 24 + Vector3.new(0, 5, 0),
		Direction = dir,
	}
end

function IslandTerrain.ClearCylinder(center: Vector3, radius: number, height: number)
	terrain():FillCylinder(CFrame.new(center), height, radius, Enum.Material.Air)
end

function IslandTerrain.Ball(center: Vector3, radius: number, material: Enum.Material)
	terrain():FillBall(center, radius, material)
end

-- Finds the ground height below a point (terrain + any collidable part in `include`)
function IslandTerrain.GroundAt(position: Vector3, include: { Instance }?): Vector3?
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	local list = { terrain() }
	if include then
		for _, item in include do
			table.insert(list, item)
		end
	end
	params.FilterDescendantsInstances = list
	local result = Workspace:Raycast(position + Vector3.new(0, 80, 0), Vector3.new(0, -220, 0), params)
	if result then
		return result.Position
	end
	return nil
end

return IslandTerrain
