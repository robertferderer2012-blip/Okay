--[[
	SocialService
	Island showcase, visits and likes.

	* GetIslands lists every island in the server (for the Social panel)
	* each player can like each island once per day (likes are permanent on the
	  receiving island and feed achievements - no like farming)
]]

local Players = game:GetService("Players")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Net = require(Shared:WaitForChild("Net"))
local Formulas = require(Shared:WaitForChild("Logic"):WaitForChild("Formulas"))

local Server = script.Parent.Parent
local GameEvents = require(Server:WaitForChild("GameEvents"))
local Notify = require(Server:WaitForChild("Notify"))

local SocialService = {}
local Services

function SocialService:Init(services)
	Services = services
end

function SocialService:Start()
	Net.Handle("GetIslands", function(player)
		local list = {}
		local data = Services.DataService:Get(player)
		local today = Formulas.DayNumber(os.time())
		for _, other in Players:GetPlayers() do
			if Services.DataService:IsLoaded(other) then
				local summary = Services.IslandService:Summary(other)
				if summary then
					summary.IsMe = other == player
					summary.LikedToday = data.Social.LikeDay == today and data.Social.LikedToday[tostring(other.UserId)] == true
					summary.Friend = Services.BonusService:IsFriend(player, other.UserId)
					table.insert(list, summary)
				end
			end
		end
		table.sort(list, function(a, b)
			if a.IsMe ~= b.IsMe then
				return a.IsMe
			end
			return a.Likes > b.Likes
		end)
		return true, nil, list
	end, { Rate = 1, Burst = 3 })

	Net.Handle("LikeIsland", function(player, userId: number)
		local data = Services.DataService:Get(player)
		local owner = Players:GetPlayerByUserId(userId)
		if not owner or owner == player then
			return false, "You can't like that island"
		end
		local ownerData = Services.DataService:Get(owner)
		if not ownerData then
			return false, "That island is still loading"
		end
		local today = Formulas.DayNumber(os.time())
		if data.Social.LikeDay ~= today then
			data.Social.LikeDay = today
			data.Social.LikedToday = {}
		end
		local key = tostring(userId)
		if data.Social.LikedToday[key] then
			return false, "You already liked this island today"
		end
		data.Social.LikedToday[key] = true
		data.Stats.LikesGiven += 1
		Services.DataService:Changed(player, "Social")
		Services.DataService:Changed(player, "Stats")
		ownerData.Island.Likes += 1
		ownerData.Stats.LikesReceived += 1
		Services.DataService:Changed(owner, "Island")
		Services.DataService:Changed(owner, "Stats")
		Services.IslandService:RefreshNameplate(owner)
		Notify.Send(owner, "❤️ " .. player.DisplayName .. " liked your island!", "Social")
		GameEvents.Fire(player, "LikeIsland", { Target = key })
		GameEvents.Fire(owner, "IslandLiked", { Target = tostring(player.UserId) })
		return true, "You liked " .. owner.DisplayName .. "'s island!"
	end, { Args = { "integer" }, Rate = 1, Burst = 3 })
end

return SocialService
