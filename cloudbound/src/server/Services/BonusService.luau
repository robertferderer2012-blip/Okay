--[[
	BonusService
	Computes each player's combined bonuses (see Shared/Logic/Bonuses) with the
	server-only context: friends online, nearby teammates and server boosts.
	Also keeps the character's walk speed in sync with the Speed bonus.
]]

local Players = game:GetService("Players")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Bonuses = require(Shared:WaitForChild("Logic"):WaitForChild("Bonuses"))

local BonusService = {}
local Services

local cache: { [Player]: { Value: any, Time: number } } = {}
local friends: { [Player]: { [number]: boolean } } = {}
BonusService.ServerBoosts = {} -- { {Stat, Value, Expires, Name} }

function BonusService:Init(services)
	Services = services
end

local function friendCount(player: Player): number
	local set = friends[player]
	if not set then
		return 0
	end
	local n = 0
	for userId in set do
		if Players:GetPlayerByUserId(userId) then
			n += 1
		end
	end
	return n
end

function BonusService:FriendCount(player: Player): number
	return friendCount(player)
end

function BonusService:IsFriend(player: Player, userId: number): boolean
	local set = friends[player]
	return set ~= nil and set[userId] == true
end

function BonusService:IsTeamwork(player: Player): boolean
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return false
	end
	for _, other in Players:GetPlayers() do
		if other ~= player then
			local otherRoot = other.Character and other.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
			if otherRoot and (otherRoot.Position - root.Position).Magnitude < 45 then
				return true
			end
		end
	end
	return false
end

function BonusService:Get(player: Player, teamwork: boolean?)
	local data = Services.DataService:Get(player)
	if not data then
		return nil
	end
	local now = os.time()
	local entry = cache[player]
	if entry and not teamwork and os.clock() - entry.Time < 1 then
		return entry.Value
	end
	local value = Bonuses.Compute(data, {
		Friends = friendCount(player),
		Teamwork = teamwork,
		Now = now,
		ServerBoosts = BonusService.ServerBoosts,
	})
	if not teamwork then
		cache[player] = { Value = value, Time = os.clock() }
	end
	return value
end

function BonusService:Invalidate(player: Player)
	cache[player] = nil
	self:ApplySpeed(player)
end

function BonusService:ApplySpeed(player: Player)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local bonus = self:Get(player)
	if humanoid and bonus then
		humanoid.WalkSpeed = Bonuses.WalkSpeed(bonus)
	end
end

function BonusService:AddServerBoost(boost)
	table.insert(BonusService.ServerBoosts, boost)
	table.clear(cache)
	for _, player in Players:GetPlayers() do
		self:ApplySpeed(player)
	end
end

local function refreshFriends(player: Player)
	local set = {}
	for _, other in Players:GetPlayers() do
		if other ~= player then
			local ok, isFriend = pcall(player.IsFriendsWith, player, other.UserId)
			if ok and isFriend then
				set[other.UserId] = true
				local otherSet = friends[other]
				if otherSet then
					otherSet[player.UserId] = true
					other:SetAttribute("FriendsOnline", friendCount(other))
					cache[other] = nil
				end
			end
		end
	end
	friends[player] = set
	player:SetAttribute("FriendsOnline", friendCount(player))
	cache[player] = nil
end

function BonusService:Start()
	Players.PlayerAdded:Connect(function(player)
		task.spawn(refreshFriends, player)
		player.CharacterAdded:Connect(function(character)
			local humanoid = character:WaitForChild("Humanoid", 10)
			if humanoid then
				task.wait()
				self:ApplySpeed(player)
			end
		end)
	end)
	for _, player in Players:GetPlayers() do
		task.spawn(refreshFriends, player)
	end
	Players.PlayerRemoving:Connect(function(player)
		cache[player] = nil
		friends[player] = nil
		for _, other in Players:GetPlayers() do
			if other ~= player and friends[other] and friends[other][player.UserId] then
				friends[other][player.UserId] = nil
				other:SetAttribute("FriendsOnline", friendCount(other))
				cache[other] = nil
			end
		end
	end)
	Services.DataService.Loaded:Connect(function(player)
		self:ApplySpeed(player)
	end)

	-- expire server boosts
	task.spawn(function()
		while true do
			task.wait(5)
			local now = os.time()
			for i = #BonusService.ServerBoosts, 1, -1 do
				if BonusService.ServerBoosts[i].Expires <= now then
					table.remove(BonusService.ServerBoosts, i)
					table.clear(cache)
				end
			end
		end
	end)
end

return BonusService
