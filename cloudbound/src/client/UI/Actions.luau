--[[
	Actions
	Every button that changes the game calls the server through here. The
	server's answer is shown to the player (success or the exact reason it
	failed), and a request that is still running cannot be sent twice.
]]

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Net = require(Shared:WaitForChild("Net"))

local Actions = {}
Actions.ToastHook = nil :: ((string, string) -> ())?
Actions.SoundHook = nil :: ((string) -> ())?

local busy: { [string]: boolean } = {}

-- opts.Quiet: don't toast success messages
function Actions.Call(name: string, ...): (boolean, any)
	return Actions.CallWith({}, name, ...)
end

function Actions.CallWith(opts: { Quiet: boolean?, Key: string? }, name: string, ...): (boolean, any)
	local key = opts.Key or name
	if busy[key] then
		return false, nil
	end
	busy[key] = true
	local ok, message, result = Net.Invoke(name, ...)
	busy[key] = nil
	if message and message ~= "" and Actions.ToastHook then
		if ok then
			if not opts.Quiet then
				Actions.ToastHook(message, "Success")
			end
		else
			Actions.ToastHook(message, "Error")
		end
	end
	if not ok and Actions.SoundHook then
		Actions.SoundHook("Error")
	end
	return ok == true, result
end

return Actions
