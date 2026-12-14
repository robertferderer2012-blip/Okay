--[[
	Migrations
	Ordered, idempotent upgrade steps for old saves. Each step upgrades a save
	from Version N-1 to Version N. Reconcile (missing fields) runs after.
]]

local Migrations = {}

Migrations.Steps = {
	-- [2]: v1 stored equipped creatures as a dictionary; v2 uses an array.
	[2] = function(data)
		if type(data.Equipped) == "table" and #data.Equipped == 0 and next(data.Equipped) ~= nil then
			local list = {}
			for creatureId, equipped in data.Equipped do
				if equipped == true and type(creatureId) == "string" then
					table.insert(list, creatureId)
				end
			end
			data.Equipped = list
		end
	end,
}

function Migrations.Run(data, targetVersion: number)
	local version = tonumber(data.Version) or 1
	while version < targetVersion do
		version += 1
		local step = Migrations.Steps[version]
		if step then
			step(data)
		end
		data.Version = version
	end
	return data
end

return Migrations
