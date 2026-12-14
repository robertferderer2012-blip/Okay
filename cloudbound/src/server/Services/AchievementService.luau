--[[
	AchievementService
	Long-term goals. Tiers are checked whenever something meaningful happens
	and rewarded automatically (crystals + occasional titles).
]]

local Players = game:GetService("Players")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Content = require(Shared:WaitForChild("Content"))
local AchievementLogic = require(Shared:WaitForChild("Logic"):WaitForChild("AchievementLogic"))

local Server = script.Parent.Parent
local GameEvents = require(Server:WaitForChild("GameEvents"))
local Notify = require(Server:WaitForChild("Notify"))

local AchievementService = {}
local Services
local pending: { [Player]: boolean } = {}

function AchievementService:Init(services)
	Services = services
end

function AchievementService:Check(player: Player)
	local data = Services.DataService:Get(player)
	if not data then
		return
	end
	for _, achievement in Content.Achievements do
		local current = data.Achievements[achievement.Id] or 0
		local reached = AchievementLogic.TierReached(achievement, data)
		if reached > current then
			for tier = current + 1, reached do
				local rewards = { Crystals = achievement.Crystals and achievement.Crystals[tier] or 0 }
				local title = achievement.Titles and achievement.Titles[tier]
				if title then
					rewards.Title = title
				end
				data.Achievements[achievement.Id] = tier
				Services.DataService:Changed(player, "Achievements")
				local lines = Services.EconomyService:Grant(player, rewards)
				Notify.Effect(player, "Achievement", { Id = achievement.Id, Tier = tier, Lines = lines })
				Notify.Send(player, string.format("🏆 Achievement: %s %s (tier %d)", achievement.Icon, achievement.Name, tier), "Reward", { Lines = lines })
			end
		end
	end
end

function AchievementService:Start()
	-- batch checks: many events can fire per second while harvesting
	GameEvents.Connect(function(player)
		pending[player] = true
	end)
	Services.DataService.Loaded:Connect(function(player)
		pending[player] = true
	end)
	task.spawn(function()
		while true do
			task.wait(2)
			for player in pending do
				if player.Parent == Players then
					local ok, err = pcall(AchievementService.Check, AchievementService, player)
					if not ok then
						warn("[AchievementService] " .. tostring(err))
					end
				end
			end
			table.clear(pending)
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		pending[player] = nil
	end)
end

return AchievementService
