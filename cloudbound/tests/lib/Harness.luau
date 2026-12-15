--[[
	Harness
	A tiny test runner: describe / it / expect. Failures are collected and
	printed at the end; the process exits non-zero if anything failed.
]]

local Harness = {}

local results = { Passed = 0, Failed = 0, Failures = {} }
local prefix: { string } = {}

local function fullName(name: string): string
	local parts = table.clone(prefix)
	table.insert(parts, name)
	return table.concat(parts, " > ")
end

function Harness.describe(name: string, body: () -> ())
	table.insert(prefix, name)
	local ok, err = pcall(body)
	if not ok then
		results.Failed += 1
		table.insert(results.Failures, { Name = fullName("(describe body)"), Error = tostring(err) })
	end
	table.remove(prefix)
end

function Harness.it(name: string, body: () -> ())
	local ok, err = xpcall(body, function(e)
		return tostring(e) .. "\n" .. debug.traceback("", 2)
	end)
	if ok then
		results.Passed += 1
	else
		results.Failed += 1
		table.insert(results.Failures, { Name = fullName(name), Error = tostring(err) })
	end
end

local function show(value): string
	if type(value) == "string" then
		return string.format("%q", value)
	end
	return tostring(value)
end

local function deepEqual(a, b): boolean
	if a == b then
		return true
	end
	if type(a) ~= "table" or type(b) ~= "table" then
		return false
	end
	for k, v in a do
		if not deepEqual(v, b[k]) then
			return false
		end
	end
	for k in b do
		if a[k] == nil then
			return false
		end
	end
	return true
end
Harness.deepEqual = deepEqual

function Harness.expect(actual)
	local e = {}
	function e.toBe(expected)
		if actual ~= expected then
			error(string.format("expected %s to be %s", show(actual), show(expected)), 2)
		end
	end
	function e.toEqual(expected)
		if not deepEqual(actual, expected) then
			error(string.format("expected tables to be deeply equal (got %s)", show(actual)), 2)
		end
	end
	function e.toBeTruthy()
		if not actual then
			error(string.format("expected %s to be truthy", show(actual)), 2)
		end
	end
	function e.toBeFalsy()
		if actual then
			error(string.format("expected %s to be falsy", show(actual)), 2)
		end
	end
	function e.toBeNear(expected: number, epsilon: number?)
		if type(actual) ~= "number" or math.abs(actual - expected) > (epsilon or 1e-6) then
			error(string.format("expected %s to be near %s", show(actual), show(expected)), 2)
		end
	end
	function e.toBeAtLeast(expected: number)
		if type(actual) ~= "number" or actual < expected then
			error(string.format("expected %s >= %s", show(actual), show(expected)), 2)
		end
	end
	function e.toBeAtMost(expected: number)
		if type(actual) ~= "number" or actual > expected then
			error(string.format("expected %s <= %s", show(actual), show(expected)), 2)
		end
	end
	function e.toContain(fragment: string)
		if type(actual) ~= "string" or not actual:find(fragment, 1, true) then
			error(string.format("expected %s to contain %q", show(actual), fragment), 2)
		end
	end
	-- For list-of-problems style checks: prints every problem, not just the first
	function e.toBeEmpty()
		if type(actual) ~= "table" or next(actual) ~= nil then
			local lines = {}
			for _, v in actual do
				table.insert(lines, "    - " .. tostring(v))
			end
			error("expected no problems, found " .. #lines .. ":\n" .. table.concat(lines, "\n"), 2)
		end
	end
	return e
end

function Harness.Results()
	return results
end

return Harness
