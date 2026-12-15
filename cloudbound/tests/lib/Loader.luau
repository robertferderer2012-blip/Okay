--[[
	Loader
	Runs the game's ModuleScripts under Lune. It mirrors the Rojo layout as a
	tree of fake instances so `script.Parent:WaitForChild("X")` resolves to the
	same file it would in Studio, and loads each module with the Roblox data
	types Lune provides plus small shims (Random, DateTime) for the rest.

	Only modules that do not touch engine services at load time can run here
	(everything under src/shared except Net). Services and UI are covered by
	the static checks in References.spec instead.
]]

local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")
local task = require("@lune/task")

local Loader = {}

---------------------------------------------------------------- shims

-- Deterministic stand-in for Roblox's Random (tests must not depend on exact values)
local RandomShim = {}
RandomShim.__index = RandomShim

local function nextState(self)
	-- 32-bit xorshift, kept as a non-zero unsigned integer
	local x = self._state
	x = bit32.bxor(x, bit32.lshift(x, 13))
	x = bit32.bxor(x, bit32.rshift(x, 17))
	x = bit32.bxor(x, bit32.lshift(x, 5))
	if x == 0 then
		x = 0x9E3779B9
	end
	self._state = x
	return x
end

function RandomShim.new(seed: number?)
	local s = math.floor(math.abs(seed or os.clock() * 1e6)) % 0xFFFFFFFF
	local self = setmetatable({ _state = (s == 0) and 0x2545F491 or s }, RandomShim)
	for _ = 1, 8 do
		nextState(self)
	end
	return self
end

function RandomShim:NextNumber(min: number?, max: number?): number
	local u = nextState(self) / 0xFFFFFFFF
	if min == nil then
		return u
	end
	return min + (max - min) * u
end

function RandomShim:NextInteger(min: number, max: number): number
	assert(min <= max, "NextInteger: min > max")
	return min + nextState(self) % (max - min + 1)
end

function RandomShim:Clone()
	local copy = setmetatable({ _state = self._state }, RandomShim)
	return copy
end

function RandomShim:Shuffle(list)
	for i = #list, 2, -1 do
		local j = self:NextInteger(1, i)
		list[i], list[j] = list[j], list[i]
	end
end

-- Proleptic Gregorian days since 1970-01-01 (UTC)
local function daysFromCivil(y: number, m: number, d: number): number
	y = if m <= 2 then y - 1 else y
	local era = (if y >= 0 then y else y - 399) // 400
	local yoe = y - era * 400
	local mp = (m + 9) % 12
	local doy = (153 * mp + 2) // 5 + d - 1
	local doe = yoe * 365 + yoe // 4 - yoe // 100 + doy
	return era * 146097 + doe - 719468
end

local DateTimeShim = {}
local function makeDateTime(timestamp: number)
	return {
		UnixTimestamp = timestamp,
		UnixTimestampMillis = timestamp * 1000,
		ToUniversalTime = function(_self)
			local t = os.date("!*t", timestamp) :: any
			return { Year = t.year, Month = t.month, Day = t.day, Hour = t.hour, Minute = t.min, Second = t.sec, Millisecond = 0 }
		end,
	}
end
function DateTimeShim.now()
	return makeDateTime(os.time())
end
function DateTimeShim.fromUnixTimestamp(timestamp: number)
	return makeDateTime(math.floor(timestamp))
end
function DateTimeShim.fromUniversalTime(year, month, day, hour, minute, second)
	local days = daysFromCivil(year or 1970, month or 1, day or 1)
	return makeDateTime(days * 86400 + (hour or 0) * 3600 + (minute or 0) * 60 + (second or 0))
end
Loader.DateTime = DateTimeShim
Loader.Random = RandomShim

-- Model methods the builders use that Lune does not implement
local function partsOf(model)
	local parts = {}
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			table.insert(parts, d)
		end
	end
	return parts
end

local function pivotOf(model)
	if model.PrimaryPart then
		return model.PrimaryPart.CFrame
	end
	local parts = partsOf(model)
	if #parts == 0 then
		return roblox.CFrame.new()
	end
	local sum = roblox.Vector3.new()
	for _, p in parts do
		sum += p.CFrame.Position
	end
	return roblox.CFrame.new(sum / #parts)
end

roblox.implementMethod("Model", "GetPivot", function(model)
	return pivotOf(model)
end)
roblox.implementMethod("Model", "PivotTo", function(model, target)
	local delta = target * pivotOf(model):Inverse()
	for _, p in partsOf(model) do
		p.CFrame = delta * p.CFrame
	end
end)
roblox.implementMethod("Model", "GetScale", function(model)
	return model:GetAttribute("__TestScale") or 1
end)
roblox.implementMethod("Model", "ScaleTo", function(model, scale: number)
	assert(type(scale) == "number" and scale > 0 and scale == scale, "ScaleTo needs a positive number")
	local current = model:GetAttribute("__TestScale") or 1
	local factor = scale / current
	local origin = pivotOf(model)
	for _, p in partsOf(model) do
		local relative = origin:ToObjectSpace(p.CFrame)
		p.Size *= factor
		p.CFrame = origin * (relative - relative.Position + relative.Position * factor)
	end
	model:SetAttribute("__TestScale", scale)
end)

-- Note: Lune stores only CFrame on parts (reading .Position errors), so the
-- helpers above and the specs read CFrame.Position instead.

---------------------------------------------------------------- fake tree

type Node = {
	Name: string,
	ClassName: string,
	File: string?,
	Parent: Node?,
	Children: { [string]: Node },
	Order: { Node },
}

local nodeProxies: { [Node]: any } = {}
local proxyNodes: { [any]: Node } = {}

local function proxyOf(node: Node?)
	if not node then
		return nil
	end
	local existing = nodeProxies[node]
	if existing then
		return existing
	end
	local proxy = newproxy(true)
	local meta = getmetatable(proxy)
	local methods = {
		WaitForChild = function(_, name: string)
			local child = node.Children[name]
			if not child then
				error(string.format("WaitForChild would hang forever: %s has no child %q", node.Name, name), 2)
			end
			return proxyOf(child)
		end,
		FindFirstChild = function(_, name: string)
			return proxyOf(node.Children[name])
		end,
		GetChildren = function(_)
			local list = {}
			for _, child in node.Order do
				table.insert(list, proxyOf(child))
			end
			return list
		end,
		IsA = function(_, className: string)
			return node.ClassName == className or (className == "LuaSourceContainer")
		end,
		GetFullName = function(_)
			local parts = {}
			local current: Node? = node
			while current do
				table.insert(parts, 1, current.Name)
				current = current.Parent
			end
			return table.concat(parts, ".")
		end,
	}
	meta.__index = function(_, key)
		if key == "Name" then
			return node.Name
		elseif key == "ClassName" then
			return node.ClassName
		elseif key == "Parent" then
			return proxyOf(node.Parent)
		elseif methods[key] then
			return methods[key]
		end
		local child = node.Children[key]
		if child then
			return proxyOf(child)
		end
		error(string.format("%s is not a valid member of %s", tostring(key), node.Name), 2)
	end
	meta.__tostring = function()
		return node.Name
	end
	nodeProxies[node] = proxy
	proxyNodes[proxy] = node
	return proxy
end

local function newNode(name: string, className: string, parent: Node?, file: string?): Node
	local node: Node = { Name = name, ClassName = className, File = file, Parent = parent, Children = {}, Order = {} }
	if parent then
		parent.Children[name] = node
		table.insert(parent.Order, node)
	end
	return node
end

local function scriptInfo(fileName: string): (string?, string?)
	local base, kind = fileName:match("^(.-)%.(%a+)%.luau$")
	if base and kind == "server" then
		return base, "Script"
	elseif base and kind == "client" then
		return base, "LocalScript"
	end
	base = fileName:match("^(.-)%.luau$")
	if base then
		return base, "ModuleScript"
	end
	return nil, nil
end

-- Mirrors Rojo: a folder with init*.luau becomes that script, other folders are Folders
local function mount(path: string, name: string, parent: Node?): Node
	local entries = fs.readDir(path)
	table.sort(entries)
	local initFile, initClass = nil, nil
	for _, entry in entries do
		local base, className = scriptInfo(entry)
		if base == "init" then
			initFile, initClass = path .. "/" .. entry, className
		end
	end
	local node = newNode(name, initClass or "Folder", parent, initFile)
	for _, entry in entries do
		local full = path .. "/" .. entry
		if fs.isDir(full) then
			mount(full, entry, node)
		else
			local base, className = scriptInfo(entry)
			if base and base ~= "init" then
				newNode(base, className :: string, node, full)
			end
		end
	end
	return node
end

---------------------------------------------------------------- loading

local baseGlobals: { [string]: any } = {
	Random = RandomShim,
	DateTime = DateTimeShim,
	task = task,
	typeof = typeof,
	tick = os.clock,
	time = os.clock,
	warn = function(...)
		print("[warn]", ...)
	end,
}
for name, value in roblox do
	if type(name) == "string" and name:match("^%u") and name ~= "Content" then
		baseGlobals[name] = value
	end
end
baseGlobals.Instance = roblox.Instance
baseGlobals.Enum = roblox.Enum
Loader.Globals = baseGlobals

local cache: { [Node]: any } = {}
local loading: { [Node]: boolean } = {}

local function requireNode(node: Node)
	if cache[node] ~= nil then
		return cache[node]
	end
	assert(node.ClassName == "ModuleScript", "require() of a non-module: " .. node.Name)
	assert(not loading[node], "cyclic require of " .. node.Name)
	loading[node] = true
	local source = fs.readFile(node.File :: string)
	-- Lune copies the environment's own keys, so globals are copied in (no __index)
	local env = table.clone(baseGlobals)
	env.script = proxyOf(node)
	env.require = function(target)
		local targetNode = proxyNodes[target]
		if not targetNode then
			error("require() expects a ModuleScript from the virtual tree, got " .. tostring(target), 2)
		end
		return requireNode(targetNode)
	end
	env.game = Loader.Game
	local ok, result = pcall(function()
		local chunk = luau.load(source, { debugName = node.File, environment = env })
		return chunk()
	end)
	loading[node] = nil
	if not ok then
		error(result, 0)
	end
	cache[node] = result
	return result
end

-- Mounts the project's src folder. Returns the Shared node proxy.
-- The few engine services pure builder modules touch at load time
local CollectionServiceShim = {
	AddTag = function(_, instance, tag: string)
		instance:AddTag(tag)
	end,
	HasTag = function(_, instance, tag: string)
		return instance:HasTag(tag)
	end,
}

function Loader.Mount(srcPath: string)
	local root = newNode("game", "DataModel", nil, nil)
	local replicated = newNode("ReplicatedStorage", "Folder", root, nil)
	local serverScripts = newNode("ServerScriptService", "Folder", root, nil)
	mount(srcPath .. "/shared", "Shared", replicated)
	mount(srcPath .. "/server", "Server", serverScripts)
	Loader.Root = root
	Loader.SharedNode = replicated.Children.Shared
	Loader.ServerNode = serverScripts.Children.Server
	local services = {
		ReplicatedStorage = proxyOf(replicated),
		CollectionService = CollectionServiceShim,
	}
	Loader.Game = setmetatable({
		GetService = function(_, name: string)
			local service = services[name]
			if not service then
				error("game:GetService(\"" .. name .. "\") is not available under Lune", 2)
			end
			return service
		end,
	}, {
		__index = function(_, key)
			error("game." .. tostring(key) .. " is not available to modules loaded under Lune", 2)
		end,
	})
	return proxyOf(Loader.SharedNode)
end

-- Loads a server module that only builds instances, e.g. "World.Structures"
function Loader.LoadServer(path: string)
	local node = Loader.ServerNode
	for part in path:gmatch("[^%.]+") do
		node = node.Children[part]
		assert(node, "no server module " .. path)
	end
	return requireNode(node)
end

-- Loads a module by dotted path under Shared, e.g. "Logic.Formulas"
function Loader.Load(path: string)
	local node = Loader.SharedNode
	for part in path:gmatch("[^%.]+") do
		node = node.Children[part]
		assert(node, "no shared module " .. path)
	end
	return requireNode(node)
end

-- Every ModuleScript under Shared as { Path, Node }
function Loader.SharedModules()
	local list = {}
	local function walk(node: Node, prefix: string)
		for _, child in node.Order do
			local path = if prefix == "" then child.Name else prefix .. "." .. child.Name
			if child.ClassName == "ModuleScript" then
				table.insert(list, { Path = path, File = child.File })
			end
			walk(child, path)
		end
	end
	walk(Loader.SharedNode, "")
	return list
end

return Loader
