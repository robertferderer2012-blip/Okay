--[[
	TableUtil
	Deep copy / reconcile helpers. Reconcile is what keeps old player saves
	compatible with new content: any key present in the template but missing
	in the save is filled in, nothing existing is ever removed.
]]

local TableUtil = {}

function TableUtil.DeepCopy<T>(value: T): T
	if type(value) ~= "table" then
		return value
	end
	local copy = {}
	for k, v in value :: any do
		copy[TableUtil.DeepCopy(k)] = TableUtil.DeepCopy(v)
	end
	return copy :: any
end

-- Fills missing keys of `target` from `template` (recursively for dictionaries).
-- Arrays in the template are only copied when the target has no value at all.
function TableUtil.Reconcile(target: { [any]: any }, template: { [any]: any })
	for key, templateValue in template do
		local current = target[key]
		if current == nil then
			target[key] = TableUtil.DeepCopy(templateValue)
		elseif type(templateValue) == "table" and type(current) == "table" then
			if next(templateValue) ~= nil and #templateValue == 0 then
				TableUtil.Reconcile(current, templateValue)
			end
		end
	end
	return target
end

function TableUtil.Count(t: { [any]: any }): number
	local n = 0
	for _ in t do
		n += 1
	end
	return n
end

function TableUtil.Keys(t: { [any]: any }): { any }
	local keys = {}
	for k in t do
		table.insert(keys, k)
	end
	return keys
end

function TableUtil.Shuffle(list: { any }, rng: Random)
	for i = #list, 2, -1 do
		local j = rng:NextInteger(1, i)
		list[i], list[j] = list[j], list[i]
	end
	return list
end

-- Returns true when a value is safe to store in a DataStore (no NaN/inf,
-- no functions/userdata, no mixed key types).
function TableUtil.IsSerializable(value: any, depth: number?): (boolean, string?)
	depth = depth or 0
	if (depth :: number) > 32 then
		return false, "too deep"
	end
	local t = type(value)
	if t == "number" then
		if value ~= value or value == math.huge or value == -math.huge then
			return false, "invalid number"
		end
		return true
	elseif t == "string" or t == "boolean" or t == "nil" then
		return true
	elseif t == "table" then
		local hasString, hasNumber = false, false
		for k, v in value do
			if type(k) == "string" then
				hasString = true
			elseif type(k) == "number" then
				hasNumber = true
			else
				return false, "invalid key type"
			end
			local ok, reason = TableUtil.IsSerializable(v, (depth :: number) + 1)
			if not ok then
				return false, tostring(k) .. "." .. tostring(reason)
			end
		end
		if hasString and hasNumber then
			return false, "mixed table"
		end
		return true
	end
	return false, "unsupported type " .. t
end

return TableUtil
