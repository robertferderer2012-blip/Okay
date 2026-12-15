-- Static cross-checks over every source file (server, client and shared):
--   * every `Module.Field` / `Module:Method` that code uses exists on that module
--   * every remote the client calls is registered, handled once, and called
--     with an argument count / literal types its server handler accepts
--   * every event and effect the server sends has a client handler
--   * every sound the client plays is configured
-- These catch the "button that silently does nothing" class of bug without
-- running the engine.
return function(t)
	local describe, it, expect = t.describe, t.it, t.expect
	local Source = t.Source

	local paths = Source.List(t.Root, "src")
	local files = {}
	for _, path in paths do
		files[path] = Source.Load(t.Root, path)
	end

	local function baseName(path: string): string?
		local name = path:match("([^/]+)%.luau$") :: string
		if name:match("%.server$") or name:match("%.client$") then
			return nil
		end
		return name
	end

	local byName: { [string]: { string } } = {}
	for _, path in paths do
		local name = baseName(path)
		if name then
			byName[name] = byName[name] or {}
			table.insert(byName[name], path)
		end
	end

	-- Real keys for modules that load under Lune, static exports for the rest
	local exportsCache = {}
	local function exportsOf(path: string)
		if exportsCache[path] ~= nil then
			return exportsCache[path]
		end
		local result = false
		local shared = path:match("^src/shared/(.+)%.luau$")
		if shared and shared ~= "Net" then
			local module = t.Load((shared:gsub("/", ".")))
			local set = {}
			for key in module do
				set[key] = true
			end
			result = { Set = set, Runtime = module }
		else
			local set, returned = Source.Exports(files[path])
			if returned then
				result = { Set = set }
			end
		end
		exportsCache[path] = result
		return result
	end

	-- Which file a require expression points at
	local function resolve(fromPath: string, req): string?
		local candidates = req.Module and byName[req.Module]
		if not candidates then
			return nil
		end
		if #candidates == 1 then
			return candidates[1]
		end
		-- ambiguous names (Config/Worlds vs Panels/Worlds): match the folder named in the expression
		for _, candidate in candidates do
			local folder = candidate:match("([^/]+)/[^/]+$")
			if req.Expr:find(folder, 1, true) then
				return candidate
			end
		end
		-- script.Parent:WaitForChild("X") style: prefer a sibling
		local dir = fromPath:match("^(.*)/[^/]+$")
		for _, candidate in candidates do
			if candidate:match("^(.*)/[^/]+$") == dir then
				return candidate
			end
		end
		return nil
	end

	describe("module APIs", function()
		it("resolves every require to a project module or engine API", function()
			local problems = {}
			for _, path in paths do
				for _, req in Source.Requires(files[path]) do
					local external = req.Expr == "module" or req.Expr:find("@", 1, true)
					if not external and req.Module and not resolve(path, req) then
						table.insert(problems, string.format("%s:%d require of unknown module %s", path, req.Line, req.Module))
					end
				end
			end
			expect(problems).toBeEmpty()
		end)

		it("uses only fields and methods that exist", function()
			local problems = {}
			for _, path in paths do
				local file = files[path]
				for _, req in Source.Requires(file) do
					local target = resolve(path, req)
					local exports = target and exportsOf(target)
					if exports then
						for _, use in Source.FieldUses(file, req.Name) do
							if not exports.Set[use.Field] then
								table.insert(problems, string.format("%s:%d %s.%s is not defined in %s", path, use.Line, req.Name, use.Field, target))
							end
						end
					end
				end
			end
			expect(problems).toBeEmpty()
		end)

		it("reads only existing nested Content and config fields", function()
			-- Content.Progression.BaseCreatureSlots, Content.BuildingConfig.Categories, ...
			local Content = t.Load("Content")
			local problems = {}
			for _, path in paths do
				local file = files[path]
				for _, req in Source.Requires(file) do
					if req.Module == "Content" then
						local escaped = req.Name:gsub("%p", "%%%0")
						for index, a, b in file.Bare:gmatch("()%f[%w_%.]" .. escaped .. "%.([%a_][%w_]*)%.([%a_][%w_]*)") do
							local value = Content[a]
							-- only plain config tables (not id -> entry lookups like Content.Creature)
							if type(value) == "table" and value[1] == nil and value[b] == nil then
								local isLookup = false
								for _, entry in value do
									if type(entry) == "table" and entry.Id ~= nil then
										isLookup = true
									end
									break
								end
								if not isLookup then
									table.insert(problems, string.format("%s:%d Content.%s.%s does not exist", path, Source.LineOf(file.Text, index), a, b))
								end
							end
						end
					end
				end
			end
			expect(problems).toBeEmpty()
		end)

		it("calls only service methods that exist", function()
			local problems = {}
			for _, path in paths do
				if path:find("^src/server/") then
					local file = files[path]
					for index, service, field in file.Bare:gmatch("()Services%.([%a_][%w_]*)[%.:]([%a_][%w_]*)") do
						local target = "src/server/Services/" .. service .. ".luau"
						if not files[target] then
							table.insert(problems, string.format("%s:%d unknown service %s", path, Source.LineOf(file.Text, index), service))
						else
							local exports = exportsOf(target)
							if exports and not exports.Set[field] then
								table.insert(problems, string.format("%s:%d %s.%s does not exist", path, Source.LineOf(file.Text, index), service, field))
							end
						end
					end
				end
			end
			expect(problems).toBeEmpty()
		end)
	end)

	describe("remotes", function()
		local net = files["src/shared/Net.luau"]
		local function listIn(name: string): { [string]: boolean }
			local open = net.Bare:match("\nNet%." .. name .. "%s*=%s*(){")
			assert(open, "Net." .. name .. " not found")
			local close = net.Bare:find("\n}", open, true)
			local set = {}
			for value in net.Code:sub(open, close):gmatch('"([%w_]+)"') do
				set[value] = true
			end
			return set
		end
		local functions = listIn("Functions")
		local events = listIn("Events")

		-- Server handlers: name -> { Args = spec?, Where }
		local handlers = {}
		local handlerProblems = {}
		for _, path in paths do
			local file = files[path]
			if path:find("^src/server/") then
				for open in file.Bare:gmatch("Net%.Handle%s*()%(") do
					local args = Source.CallArgs(file, open)
					local name = Source.StringValue(args[1] or "")
					local line = Source.LineOf(file.Text, open)
					if not name then
						table.insert(handlerProblems, string.format("%s:%d Net.Handle with a non-literal name", path, line))
					else
						-- the options table is the last argument (the handler body may
						-- contain top-level commas, so it cannot be found by position)
						local spec = nil
						local options = #args >= 3 and Source.Trim(args[#args])
						if options and options:match("^{") then
							local argsTable = options:match("Args%s*=%s*(%b{})")
							if argsTable then
								spec = {}
								for typeName in argsTable:gmatch('"([%w_%?]+)"') do
									table.insert(spec, typeName)
								end
							end
						end
						if handlers[name] then
							table.insert(handlerProblems, string.format("%s:%d %s is handled twice", path, line, name))
						end
						handlers[name] = { Args = spec, Where = path .. ":" .. line }
					end
				end
			end
		end

		it("registers each server handler once, for a declared remote", function()
			for name, handler in handlers do
				if not functions[name] then
					table.insert(handlerProblems, handler.Where .. " handles undeclared remote " .. name)
				end
			end
			for name in functions do
				if not handlers[name] then
					table.insert(handlerProblems, "remote " .. name .. " has no server handler")
				end
			end
			expect(handlerProblems).toBeEmpty()
		end)

		-- Client calls: Net.Invoke(name, ...), Actions.Call(name, ...), Actions.CallWith(opts, name, ...)
		local calls = {}
		for _, path in paths do
			local file = files[path]
			if path:find("^src/client/") then
				for _, pattern in { { "()Net%.Invoke%s*()%(", 1 }, { "()Actions%.Call%s*()%(", 1 }, { "()Actions%.CallWith%s*()%(", 2 } } do
					for start, open in file.Bare:gmatch(pattern[1]) do
						-- skip the wrapper's own definition (function Actions.Call(name, ...))
						if file.Bare:sub(math.max(1, start - 12), start - 1):match("function%s*$") then
							continue
						end
						local args = Source.CallArgs(file, open)
						table.insert(calls, {
							Where = path .. ":" .. Source.LineOf(file.Text, open),
							NameArg = args[pattern[2]] or "",
							Args = { table.unpack(args, pattern[2] + 1) },
						})
					end
				end
			end
		end

		it("finds the client's remote calls", function()
			expect(#calls).toBeAtLeast(40)
		end)

		it("calls only declared remotes", function()
			local problems = {}
			for _, call in calls do
				local name = Source.StringValue(call.NameArg)
				if name then
					if not functions[name] then
						table.insert(problems, call.Where .. " calls unknown remote " .. name)
					end
				else
					-- computed names (if a then "X" else "Y"): every candidate must exist
					local found = 0
					for candidate in call.NameArg:gmatch('"([%w_]+)"') do
						found += 1
						if not functions[candidate] then
							table.insert(problems, call.Where .. " may call unknown remote " .. candidate)
						end
					end
					if found == 0 and not Source.Trim(call.NameArg):match("^[%a_][%w_]*$") then
						table.insert(problems, call.Where .. " calls a remote it cannot name: " .. call.NameArg)
					end
				end
			end
			expect(problems).toBeEmpty()
		end)

		it("passes arguments the server accepts", function()
			local problems = {}
			for _, call in calls do
				local name = Source.StringValue(call.NameArg)
				local handler = name and handlers[name]
				if handler then
					local spec = handler.Args or {}
					local required = 0
					for _, typeName in spec do
						if typeName:sub(-1) ~= "?" then
							required += 1
						end
					end
					local count = #call.Args
					local last = call.Args[count] and Source.Trim(call.Args[count])
					local variadic = last == "..." or (last and last:match("%)$") and not last:match("^%(")) -- f(x) may return several values
					if count > #spec then
						table.insert(problems, string.format("%s %s gets %d args, server accepts %d", call.Where, name, count, #spec))
					elseif count < required and not variadic then
						table.insert(problems, string.format("%s %s gets %d args, server needs %d", call.Where, name, count, required))
					end
					for i, arg in call.Args do
						local expected = spec[i] and spec[i]:gsub("%?$", ""):gsub("^integer$", "number")
						local trimmed = Source.Trim(arg)
						local literal = if Source.StringValue(trimmed) then "string"
							elseif trimmed:match("^%-?%d+%.?%d*$") then "number"
							elseif trimmed == "true" or trimmed == "false" then "boolean"
							elseif trimmed:match("^{") then "table"
							else nil
						if literal and expected and expected ~= "any" and literal ~= expected then
							table.insert(problems, string.format("%s %s arg %d is a %s, server expects %s", call.Where, name, i, literal, expected))
						end
					end
				end
			end
			expect(problems).toBeEmpty()
		end)

		-- Events
		local sent, listened = {}, {}
		for _, path in paths do
			local file = files[path]
			if path:find("^src/server/") then
				for open in file.Bare:gmatch("Net%.Fire%s*()%(") do
					local args = Source.CallArgs(file, open)
					local name = Source.StringValue(args[2] or "")
					if name then
						sent[name] = path
					end
				end
				for open in file.Bare:gmatch("Net%.FireAll%s*()%(") do
					local args = Source.CallArgs(file, open)
					local name = Source.StringValue(args[1] or "")
					if name then
						sent[name] = path
					end
				end
			elseif path:find("^src/client/") then
				for open in file.Bare:gmatch("Net%.On%s*()%(") do
					local args = Source.CallArgs(file, open)
					local name = Source.StringValue(args[1] or "")
					if name then
						listened[name] = path
					end
				end
			end
		end

		it("sends and listens only to declared events, and every sent event is handled", function()
			local problems = {}
			for name, path in sent do
				if not events[name] then
					table.insert(problems, path .. " fires undeclared event " .. name)
				elseif not listened[name] then
					table.insert(problems, "the client never listens to " .. name .. " (sent by " .. path .. ")")
				end
			end
			for name, path in listened do
				if not events[name] then
					table.insert(problems, path .. " listens to undeclared event " .. name)
				elseif not sent[name] then
					table.insert(problems, path .. " listens to " .. name .. " but the server never sends it")
				end
			end
			expect(problems).toBeEmpty()
		end)

		it("has a client effect for every effect the server plays", function()
			local feedback = files["src/client/Controllers/FeedbackController.luau"]
			local handled = {}
			for name in feedback.Bare:gmatch("\nfunction Effects%.([%a_][%w_]*)") do
				handled[name] = true
			end
			local problems = {}
			for _, path in paths do
				local file = files[path]
				if path:find("^src/server/") then
					for _, pattern in { { "Notify%.Effect%s*()%(", 2 }, { "Notify%.EffectAll%s*()%(", 1 } } do
						for open in file.Bare:gmatch(pattern[1]) do
							local args = Source.CallArgs(file, open)
							local name = Source.StringValue(args[pattern[2]] or "")
							if name and not handled[name] then
								table.insert(problems, string.format("%s:%d effect %s has no client handler", path, Source.LineOf(file.Text, open), name))
							end
						end
					end
				end
			end
			expect(problems).toBeEmpty()
		end)
	end)

	describe("audio", function()
		it("plays only configured sounds", function()
			local Content = t.Load("Content")
			local problems = {}
			for _, path in paths do
				local file = files[path]
				if path:find("^src/client/") then
					for index, name in file.Code:gmatch('()[%.:]Play%(%s*"([%w_]+)"') do
						if not Content.Sounds.Effects[name] then
							table.insert(problems, string.format("%s:%d unknown sound %s", path, Source.LineOf(file.Text, index), name))
						end
					end
				end
			end
			expect(problems).toBeEmpty()
		end)
	end)
end
