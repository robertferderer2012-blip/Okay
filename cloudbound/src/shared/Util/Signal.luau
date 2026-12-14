--[[
	Signal
	A tiny, dependency-free signal implementation used for in-process events
	(server GameEvents bus, client data store change notifications, etc.).
	Handlers are invoked in protected mode so one faulty listener can never
	break the others.
]]

local Signal = {}
Signal.__index = Signal

export type Connection = { Connected: boolean, Disconnect: (self: Connection) -> () }

function Signal.new()
	local self = setmetatable({}, Signal)
	self._handlers = {}
	return self
end

function Signal:Connect(fn: (...any) -> ())
	local handlers = self._handlers
	local connection = { Connected = true }
	function connection.Disconnect(conn)
		if not conn.Connected then
			return
		end
		conn.Connected = false
		local index = table.find(handlers, fn)
		if index then
			table.remove(handlers, index)
		end
	end
	table.insert(handlers, fn)
	return connection
end

function Signal:Once(fn: (...any) -> ())
	local connection
	connection = self:Connect(function(...)
		connection:Disconnect()
		fn(...)
	end)
	return connection
end

function Signal:Fire(...)
	-- copy so listeners may disconnect while we iterate
	local snapshot = table.clone(self._handlers)
	for _, handler in snapshot do
		local ok, err = pcall(handler, ...)
		if not ok then
			warn("[Signal] listener error: " .. tostring(err))
		end
	end
end

function Signal:Wait()
	local thread = coroutine.running()
	self:Once(function(...)
		task.spawn(thread, ...)
	end)
	return coroutine.yield()
end

function Signal:DisconnectAll()
	table.clear(self._handlers)
end

return Signal
