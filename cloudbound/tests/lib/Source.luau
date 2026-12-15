--[[
	Source
	Light-weight static analysis of Luau files: strips comments and string
	contents (keeping positions), splits call arguments, finds requires and
	the names a module exports. Good enough to cross-check module APIs and
	remote names across the whole project without running the engine.
]]

local fs = require("@lune/fs")

local Source = {}

export type File = {
	Path: string, -- relative to the project root, e.g. src/client/UI/Kit.luau
	Text: string, -- original text
	Code: string, -- comments blanked, strings kept
	Bare: string, -- comments and string contents blanked (same length)
}

-- Returns the level of a long bracket opening at i ("[[" = 0, "[==[" = 2) or nil
local function longBracketLevel(text: string, i: number): number?
	if text:sub(i, i) ~= "[" then
		return nil
	end
	local j = i + 1
	while text:sub(j, j) == "=" do
		j += 1
	end
	if text:sub(j, j) == "[" then
		return j - i - 1
	end
	return nil
end

local function blank(segment: string): string
	return (segment:gsub("[^\n]", " "))
end

-- Produces Code and Bare variants with identical lengths
function Source.Analyze(text: string): (string, string)
	local code = table.create(#text)
	local bare = table.create(#text)
	local i = 1
	local n = #text
	local function emit(segment: string, codeVersion: string, bareVersion: string)
		table.insert(code, codeVersion)
		table.insert(bare, bareVersion)
		i += #segment
	end
	while i <= n do
		local c = text:sub(i, i)
		if c == "-" and text:sub(i + 1, i + 1) == "-" then
			local level = longBracketLevel(text, i + 2)
			local stop
			if level then
				local close = "]" .. string.rep("=", level) .. "]"
				local _, e = text:find(close, i + 2, true)
				stop = e or n
			else
				local e = text:find("\n", i, true)
				stop = if e then e - 1 else n
			end
			local segment = text:sub(i, stop)
			emit(segment, blank(segment), blank(segment))
		elseif c == '"' or c == "'" or c == "`" then
			local j = i + 1
			while j <= n do
				local d = text:sub(j, j)
				if d == "\\" then
					j += 2
				elseif d == c then
					break
				elseif d == "\n" and c ~= "`" then
					break
				else
					j += 1
				end
			end
			local segment = text:sub(i, j)
			emit(segment, segment, c .. string.rep(" ", math.max(0, #segment - 2)) .. (if #segment >= 2 then c else ""))
		elseif c == "[" and longBracketLevel(text, i) then
			local level = longBracketLevel(text, i) :: number
			local close = "]" .. string.rep("=", level) .. "]"
			local _, e = text:find(close, i + 2 + level, true)
			local segment = text:sub(i, e or n)
			emit(segment, segment, blank(segment))
		else
			-- copy a run of ordinary characters at once
			local e = text:find("[%-\"'`%[]", i + 1) or (n + 1)
			local segment = text:sub(i, e - 1)
			emit(segment, segment, segment)
		end
	end
	return table.concat(code), table.concat(bare)
end

function Source.Load(root: string, relative: string): File
	local text = fs.readFile(root .. "/" .. relative)
	local code, bare = Source.Analyze(text)
	assert(#code == #text and #bare == #text, "analysis changed the length of " .. relative)
	return { Path = relative, Text = text, Code = code, Bare = bare }
end

function Source.List(root: string, dir: string): { string }
	local list = {}
	local function walk(relative: string)
		for _, entry in fs.readDir(root .. "/" .. relative) do
			local path = relative .. "/" .. entry
			if fs.isDir(root .. "/" .. path) then
				walk(path)
			elseif entry:match("%.luau$") then
				table.insert(list, path)
			end
		end
	end
	walk(dir)
	table.sort(list)
	return list
end

function Source.LineOf(text: string, index: number): number
	local line = 1
	for _ in text:sub(1, index):gmatch("\n") do
		line += 1
	end
	return line
end

local OPEN = { ["("] = ")", ["{"] = "}", ["["] = "]" }

-- Splits the arguments of the call whose "(" is at `open`. Uses Bare for
-- structure and Code for the text. Returns { argText }, index of ")".
function Source.CallArgs(file: File, open: number): ({ string }, number)
	local bare, code = file.Bare, file.Code
	assert(bare:sub(open, open) == "(", "CallArgs expects an opening parenthesis")
	local depth = 0
	local args = {}
	local start = open + 1
	local i = open
	local stack = {}
	while i <= #bare do
		local c = bare:sub(i, i)
		if OPEN[c] then
			table.insert(stack, OPEN[c])
			depth += 1
		elseif c == ")" or c == "}" or c == "]" then
			table.remove(stack)
			depth -= 1
			if depth == 0 then
				local last = code:sub(start, i - 1)
				if last:match("%S") then
					table.insert(args, last)
				end
				return args, i
			end
		elseif c == "," and depth == 1 then
			table.insert(args, code:sub(start, i - 1))
			start = i + 1
		end
		i += 1
	end
	error("unbalanced call in " .. file.Path .. " at line " .. Source.LineOf(file.Text, open))
end

function Source.Trim(s: string): string
	return (s:gsub("^%s+", ""):gsub("%s+$", ""))
end

-- The string literal value of an argument, if it is one
function Source.StringValue(arg: string): string?
	local trimmed = Source.Trim(arg)
	return trimmed:match('^"([^"]*)"$') or trimmed:match("^'([^']*)'$")
end

-- `local X = require(...)` / `safeRequire(...)`: { Name, Expr, Module (last path segment) }
function Source.Requires(file: File)
	local list = {}
	for startIndex, name, fn, open in file.Bare:gmatch("()local%s+([%a_][%w_]*)%s*=%s*([%a_]*[Rr]equire)%s*()%(") do
		local args = Source.CallArgs(file, open)
		local expr = Source.Trim(args[1] or "")
		local module = expr:match('"([%w_]+)"%)%s*$') or expr:match("%.([%w_]+)%s*$") or expr:match('"([%w_]+)"%)$')
		table.insert(list, { Name = name, Expr = expr, Module = module, Line = Source.LineOf(file.Text, startIndex), Fn = fn })
	end
	return list
end

-- Names a module defines on its returned table (static, for engine-only modules)
function Source.Exports(file: File): ({ [string]: boolean }, string?)
	local bare = file.Bare
	local returned = bare:match("\nreturn%s+([%a_][%w_]*)%s*$") or bare:match("^return%s+([%a_][%w_]*)%s*$")
	local exports = {}
	if not returned then
		return exports, nil
	end
	local escaped = returned:gsub("%p", "%%%0")
	for name in bare:gmatch("\nfunction%s+" .. escaped .. "[%.:]([%a_][%w_]*)") do
		exports[name] = true
	end
	for name in bare:gmatch("\n" .. escaped .. "%.([%a_][%w_]*)%s*=") do
		exports[name] = true
	end
	-- fields of the table constructor: local Name = { ... } / local Name: T = { ... }
	local open = bare:match("\nlocal%s+" .. escaped .. "%s*:?[^=\n]*=%s*(){")
	if open then
		local depth = 0
		local i = open
		local fieldStart = true
		while i <= #bare do
			local c = bare:sub(i, i)
			if c == "{" or c == "(" or c == "[" then
				depth += 1
				if depth == 1 then
					fieldStart = true
				end
			elseif c == "}" or c == ")" or c == "]" then
				depth -= 1
				if depth == 0 then
					break
				end
			elseif c == "," or c == ";" then
				if depth == 1 then
					fieldStart = true
				end
			elseif depth == 1 and fieldStart and c:match("[%a_]") then
				local key = bare:match("^([%a_][%w_]*)%s*=[^=]", i)
				if key then
					exports[key] = true
				end
				fieldStart = false
			end
			i += 1
		end
	end
	return exports, returned
end

-- Every `X.Field` / `X:Field` use of a local name, with line numbers
function Source.FieldUses(file: File, name: string)
	local uses = {}
	local escaped = name:gsub("%p", "%%%0")
	for startIndex, sep, field in file.Bare:gmatch("()%f[%w_%.:]" .. escaped .. "([%.:])([%a_][%w_]*)") do
		-- skip assignments that define the field (X.Field = ...) - those are exports, not uses
		table.insert(uses, { Field = field, Method = sep == ":", Line = Source.LineOf(file.Text, startIndex), Index = startIndex })
	end
	return uses
end

return Source
