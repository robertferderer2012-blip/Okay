--[[
	ProfileService
	Small player-owned preferences: settings, equipped title and aura, and the
	tutorial step. Values are validated against what the player actually owns.
]]

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Content = require(Shared:WaitForChild("Content"))
local Net = require(Shared:WaitForChild("Net"))

local ProfileService = {}
local Services

local SETTINGS = {
	Sfx = "volume",
	Music = "volume",
	ShowCreatures = "boolean",
	ReducedEffects = "boolean",
}
local MAX_TUTORIAL_STEP = 50

function ProfileService:Init(services)
	Services = services
end

function ProfileService:Start()
	Net.Handle("SaveSettings", function(player, raw)
		local data = Services.DataService:Get(player)
		if type(raw) ~= "table" then
			return false, "Invalid settings"
		end
		for key, kind in SETTINGS do
			local value = raw[key]
			if value ~= nil then
				if kind == "volume" then
					if type(value) ~= "number" or value ~= value then
						return false, "Invalid settings"
					end
					data.Settings[key] = math.clamp(math.floor(value * 100 + 0.5) / 100, 0, 1)
				elseif kind == "boolean" then
					if type(value) ~= "boolean" then
						return false, "Invalid settings"
					end
					data.Settings[key] = value
				end
			end
		end
		Services.DataService:Changed(player, "Settings")
		return true
	end, { Args = { "table" }, Rate = 2, Burst = 5 })

	Net.Handle("EquipTitle", function(player, title: string)
		local data = Services.DataService:Get(player)
		if title ~= "" and not data.Cosmetics.Titles[title] then
			return false, "You haven't earned that title yet"
		end
		data.Cosmetics.Title = title
		Services.DataService:Changed(player, "Cosmetics")
		Services.AvatarService:Refresh(player)
		return true
	end, { Args = { "string" }, Rate = 2, Burst = 4 })

	Net.Handle("EquipAura", function(player, auraId: string)
		local data = Services.DataService:Get(player)
		if auraId ~= "" and (not data.Cosmetics.Auras[auraId] or not Content.AscensionConfig.Auras[auraId]) then
			return false, "You haven't unlocked that aura yet"
		end
		data.Cosmetics.Aura = auraId
		Services.DataService:Changed(player, "Cosmetics")
		Services.AvatarService:Refresh(player)
		return true
	end, { Args = { "string" }, Rate = 2, Burst = 4 })

	Net.Handle("TutorialStep", function(player, step: number)
		local data = Services.DataService:Get(player)
		if step < 0 or step > MAX_TUTORIAL_STEP then
			return false
		end
		-- the tutorial only moves forward (0 = skipped / finished)
		if step == 0 or step > data.Tutorial then
			data.Tutorial = step
			Services.DataService:Changed(player, "Tutorial")
		end
		return true
	end, { Args = { "integer" }, Rate = 3, Burst = 6 })
end

return ProfileService
