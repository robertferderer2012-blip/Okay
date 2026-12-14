--[[
	CLOUDBOUND - BEYOND THE SKY
	Server bootstrap: creates the remotes, validates content, then initializes
	and starts every service in dependency order. Player data starts loading
	only after every service is listening.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared:WaitForChild("Net"))
local Content = require(Shared:WaitForChild("Content"))

Net.SetupServer()

local problems = Content.Validate()
if #problems > 0 then
	for _, problem in problems do
		warn("[Content] " .. problem)
	end
else
	print("[Cloudbound] content validated")
end

local ServicesFolder = script:WaitForChild("Services")
local ORDER = {
	"DataService",
	"BonusService",
	"EconomyService",
	"AvatarService",
	"WorldService",
	"IslandService",
	"ResourceService",
	"CreatureService",
	"ExplorationService",
	"PuzzleService",
	"NpcService",
	"QuestService",
	"AchievementService",
	"SocialService",
	"TradeService",
	"CommunityService",
	"EventService",
	"AscensionService",
	"ProfileService",
}

local Services = {}
for _, name in ORDER do
	Services[name] = require(ServicesFolder:WaitForChild(name)) :: any
end

for _, name in ORDER do
	local ok, err = pcall(function()
		Services[name]:Init(Services)
	end)
	if not ok then
		warn(string.format("[Cloudbound] %s:Init failed: %s", name, tostring(err)))
	end
end

for _, name in ORDER do
	local started = os.clock()
	local ok, err = pcall(function()
		Services[name]:Start()
	end)
	if not ok then
		warn(string.format("[Cloudbound] %s:Start failed: %s", name, tostring(err)))
	elseif os.clock() - started > 0.5 then
		print(string.format("[Cloudbound] %s started in %.2fs", name, os.clock() - started))
	end
end

Services.DataService:BeginLoading()
ReplicatedStorage:SetAttribute("ServerReady", true)
print("[Cloudbound] server ready")
