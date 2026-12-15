--[[
	Test entry point (run from the cloudbound folder):
		lune run tests/run.luau            -- every spec
		lune run tests/run.luau Logic      -- only specs whose name contains "Logic"

	Specs live in tests/specs/*.spec.luau and return function(context).
]]

local fs = require("@lune/fs")
local process = require("@lune/process")

local Harness = require("./lib/Harness")
local Loader = require("./lib/Loader")
local Source = require("./lib/Source")

local root = process.cwd
if not fs.isDir(root .. "/src/shared") then
	root = root .. "/cloudbound"
end
assert(fs.isDir(root .. "/src/shared"), "run this from the cloudbound folder")

Loader.Mount(root .. "/src")

local filter = process.args[1]
local context = {
	Root = root,
	Harness = Harness,
	describe = Harness.describe,
	it = Harness.it,
	expect = Harness.expect,
	Loader = Loader,
	Source = Source,
	Load = Loader.Load,
}

local specs = {}
for _, entry in fs.readDir(root .. "/tests/specs") do
	if entry:match("%.spec%.luau$") and (not filter or entry:find(filter, 1, true)) then
		table.insert(specs, entry)
	end
end
table.sort(specs)

for _, entry in specs do
	local name = entry:gsub("%.spec%.luau$", "")
	local ok, spec = pcall(require, "./specs/" .. entry:gsub("%.luau$", ""))
	if not ok then
		Harness.describe(name, function()
			error("could not load spec: " .. tostring(spec))
		end)
	else
		Harness.describe(name, function()
			spec(context)
		end)
	end
end

local results = Harness.Results()
for _, failure in results.Failures do
	print("\n✗ " .. failure.Name .. "\n  " .. failure.Error:gsub("\n", "\n  "))
end
print(string.format("\n%d passed, %d failed (%d spec files)", results.Passed, results.Failed, #specs))
process.exit(if results.Failed == 0 then 0 else 1)
