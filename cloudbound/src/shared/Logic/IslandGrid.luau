--[[
	IslandGrid
	Pure placement rules for the personal island grid. Used by the server to
	validate placements and by the client to color the placement preview.

	Cells are integer (x, z) around the island center. A building of Size s
	anchored at (x, z) occupies x..x+s-1, z..z+s-1.
]]

local Content = require(script.Parent.Parent:WaitForChild("Content"))

local IslandGrid = {}

function IslandGrid.Radius(level: number): number
	local info = Content.IslandLevel[level] or Content.IslandLevel[1]
	return info.Radius
end

function IslandGrid.IsCellInside(level: number, x: number, z: number): boolean
	local r = IslandGrid.Radius(level)
	return x * x + z * z <= r * r
end

function IslandGrid.IsReserved(x: number, z: number): boolean
	local r = Content.IslandConfig.ReservedRadius
	return x * x + z * z <= r * r
end

function IslandGrid.Cells(x: number, z: number, size: number)
	local cells = {}
	for dx = 0, size - 1 do
		for dz = 0, size - 1 do
			table.insert(cells, { x + dx, z + dz })
		end
	end
	return cells
end

local function key(x: number, z: number): string
	return x .. "," .. z
end

function IslandGrid.OccupiedMap(buildings, ignoreUid: number?)
	local occupied = {}
	for _, placed in buildings do
		if placed.Uid ~= ignoreUid then
			local building = Content.Building[placed.Id]
			local size = building and building.Size or 1
			for _, cell in IslandGrid.Cells(placed.X, placed.Z, size) do
				occupied[key(cell[1], cell[2])] = placed.Uid
			end
		end
	end
	return occupied
end

-- Returns ok, reason
function IslandGrid.CanPlace(level: number, buildings, buildingId: string, x: number, z: number, ignoreUid: number?): (boolean, string?)
	local building = Content.Building[buildingId]
	if not building then
		return false, "Unknown building"
	end
	if x % 1 ~= 0 or z % 1 ~= 0 then
		return false, "Invalid position"
	end
	local occupied = IslandGrid.OccupiedMap(buildings, ignoreUid)
	for _, cell in IslandGrid.Cells(x, z, building.Size) do
		local cx, cz = cell[1], cell[2]
		if not IslandGrid.IsCellInside(level, cx, cz) then
			return false, "Outside your island - expand it for more room!"
		end
		if IslandGrid.IsReserved(cx, cz) then
			return false, "Keep the spawn plaza clear"
		end
		if occupied[key(cx, cz)] then
			return false, "Something is already there"
		end
	end
	return true
end

function IslandGrid.CountOf(buildings, buildingId: string): number
	local n = 0
	for _, placed in buildings do
		if placed.Id == buildingId then
			n += 1
		end
	end
	return n
end

-- World-space offset (studs, relative to island center) of a building's center
function IslandGrid.CellOffset(x: number, z: number, size: number): Vector3
	local cell = Content.IslandConfig.CellSize
	local half = (size - 1) / 2
	return Vector3.new((x + half) * cell, 0, (z + half) * cell)
end

-- Grid cell under a world-space offset (inverse of CellOffset for a size)
function IslandGrid.CellFromOffset(offset: Vector3, size: number): (number, number)
	local cell = Content.IslandConfig.CellSize
	local half = (size - 1) / 2
	return math.floor(offset.X / cell - half + 0.5), math.floor(offset.Z / cell - half + 0.5)
end

return IslandGrid
