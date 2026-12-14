--[[
	AscensionService
	SKY ASCENSION - the prestige loop.

	Ascending trades short-term progress (level, coins, resources, gatherer,
	coin upgrades, most world unlocks, chests, story quests) for permanent
	Aether Stars, talents, cosmetics and new challenges. Creatures, bonds, the
	Atlas, artifacts, achievements, crystals and the whole island are kept, so
	nothing you built or befriended is ever lost.

	Also runs SKY TRIALS (rank 1+): 90-second harvesting challenges at each
	world's trial obelisk with Bronze / Silver / Gold medals.
]]

local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Content = require(Shared:WaitForChild("Content"))
local Net = require(Shared:WaitForChild("Net"))
local Format = require(Shared:WaitForChild("Util"):WaitForChild("Format"))
local Formulas = require(Shared:WaitForChild("Logic"):WaitForChild("Formulas"))
local Build = require(Shared:WaitForChild("Models"):WaitForChild("Build"))

local Server = script.Parent.Parent
local GameEvents = require(Server:WaitForChild("GameEvents"))
local Notify = require(Server:WaitForChild("Notify"))
local Structures = require(Server:WaitForChild("World"):WaitForChild("Structures"))

local AscensionService = {}
local Services
local Config = Content.AscensionConfig
local MEDALS = { "Bronze", "Silver", "Gold" }
local MEDAL_RANK = { Bronze = 1, Silver = 2, Gold = 3 }

type Trial = {
	Player: Player,
	World: any,
	Count: number,
	Ends: number,
	Orbs: { BasePart },
	Ready: { number },
	Folder: Folder,
	Targets: { [string]: number },
}
local trials: { [Player]: Trial } = {}

function AscensionService:Init(services)
	Services = services
end

local function getData(player: Player)
	return Services.DataService:Get(player)
end

function AscensionService:IsInTrial(player: Player): boolean
	return trials[player] ~= nil
end

----------------------------------------------------------------------------------------------------
-- Ascending
----------------------------------------------------------------------------------------------------

function AscensionService:CanAscend(data): (boolean, string?)
	local req = Formulas.AscensionRequirement(data.Ascension.Rank)
	if data.Level < req.Level then
		return false, "Reach level " .. req.Level
	end
	if req.World and not data.Worlds[req.World] then
		local world = Content.World[req.World]
		return false, "Unlock " .. (world and world.Name or req.World)
	end
	return true
end

function AscensionService:Ascend(player: Player): (boolean, string?)
	local data = getData(player)
	local ok, reason = self:CanAscend(data)
	if not ok then
		return false, reason
	end
	if Services.TradeService:IsTrading(player) then
		return false, "Finish your trade first"
	end
	if trials[player] then
		return false, "Finish your Sky Trial first"
	end

	-- collect island production first so nothing stored is lost
	for _, placed in table.clone(data.Island.Buildings) do
		local building = Content.Building[placed.Id]
		if building and building.Produces then
			Services.IslandService:Collect(player, placed.Uid)
		end
	end

	local stars = Formulas.AscensionStars(data)
	local talents = data.Ascension.Talents
	local rank = data.Ascension.Rank + 1

	-- RESET
	data.Level = 1
	data.XP = 0
	data.Coins = 0
	data.Resources = {}
	data.Upgrades = {}
	data.ToolTier = math.clamp(1 + (talents.head_start or 0), 1, Content.MaxToolTier)
	local keepWorlds = 1 + (talents.world_memory or 0)
	local worlds = {}
	for _, world in Content.StoryWorlds do
		if world.Order <= keepWorlds and data.Worlds[world.Id] then
			worlds[world.Id] = true
		end
	end
	worlds.green = true
	data.Worlds = worlds
	data.Exploration.Chests = {}
	for questId in table.clone(data.Quests.Done) do
		local quest = Content.Quest[questId]
		if quest and quest.Kind == "Main" then
			data.Quests.Done[questId] = nil
		end
	end
	for questId in table.clone(data.Quests.Active) do
		local quest = Content.Quest[questId]
		if quest and quest.Kind == "Main" then
			data.Quests.Active[questId] = nil
		end
	end
	data.Quests.Tracked = ""

	-- GAIN
	data.Ascension.Rank = rank
	data.Ascension.Stars += stars
	data.Ascension.TotalStars += stars
	data.Ascension.TrialCooldown = 0
	local reward = Config.RankRewards[rank]
	local lines = { string.format("🌟 %d Aether Stars", stars) }
	if reward then
		for _, line in Services.EconomyService:Grant(player, { Title = reward.Title, Aura = reward.Aura }) do
			table.insert(lines, line)
		end
		if reward.IslandTheme then
			data.Cosmetics.Themes[reward.IslandTheme] = true
			local theme = Content.IslandTheme[reward.IslandTheme]
			table.insert(lines, "🏝️ Island theme: " .. (theme and theme.Name or reward.IslandTheme))
		end
		if reward.Aura then
			data.Cosmetics.Aura = reward.Aura
		end
		if reward.Title then
			data.Cosmetics.Title = reward.Title
		end
	end

	for _, key in { "Level", "XP", "Coins", "Resources", "Upgrades", "ToolTier", "Worlds", "Exploration", "Quests", "Ascension", "Cosmetics" } do
		Services.DataService:Changed(player, key)
	end
	Services.BonusService:Invalidate(player)
	Services.CreatureService:TrimEquipped(player)
	Services.QuestService:Refresh(player)
	local leaderstats = player:FindFirstChild("leaderstats")
	if leaderstats then
		local level = leaderstats:FindFirstChild("Level") :: IntValue?
		local asc = leaderstats:FindFirstChild("Ascension") :: IntValue?
		if level then
			level.Value = 1
		end
		if asc then
			asc.Value = rank
		end
	end
	Services.AvatarService:Refresh(player)
	Services.IslandService:SendHome(player)
	Notify.Effect(player, "Ascend", { Rank = rank, Lines = lines })
	Notify.Announce(string.format("🌟 %s reached Sky Ascension %d!", player.DisplayName, rank), Color3.fromRGB(255, 225, 140))
	GameEvents.Fire(player, "Ascend", { Amount = rank })
	task.spawn(Services.DataService.SaveNow, Services.DataService, player)
	return true, "Sky Ascension " .. rank .. "! " .. table.concat(lines, "  ")
end

----------------------------------------------------------------------------------------------------
-- Sky Trials
----------------------------------------------------------------------------------------------------

local function trialTargets(rank: number): { [string]: number }
	local scale = 1 + math.max(0, rank - 1) * Config.Trial.RankScaling
	local targets = {}
	for medal, value in Config.Trial.Targets do
		targets[medal] = math.floor(value * scale + 0.5)
	end
	return targets
end

local function finishTrial(trial: Trial)
	local player = trial.Player
	trials[player] = nil
	trial.Folder:Destroy()
	local data = getData(player)
	if not data then
		return
	end
	local medal = nil
	for _, name in MEDALS do
		if trial.Count >= trial.Targets[name] then
			medal = name
		end
	end
	data.Ascension.TrialCooldown = os.time() + Config.Trial.Cooldown
	Services.DataService:Changed(player, "Ascension")
	if not medal then
		Net.Fire(player, "TrialState", { Active = false, Count = trial.Count, Medal = nil })
		Notify.Send(player, string.format("Sky Trial over: %d harvests. Bronze needs %d - try again soon!", trial.Count, trial.Targets.Bronze), "Info")
		return
	end
	local worldId = trial.World.Id
	local previous = data.Ascension.Trials[worldId]
	local improved = previous == nil or MEDAL_RANK[medal] > MEDAL_RANK[previous]
	local rewards = Config.Trial.Rewards[medal]
	local lines = Services.EconomyService:Grant(player, { Crystals = rewards.Crystals })
	if improved then
		data.Ascension.Trials[worldId] = medal
		-- Aether Stars only for a new best medal in this world (no endless farming)
		local previousStars = if previous then Config.Trial.Rewards[previous].Stars else 0
		local stars = math.max(0, rewards.Stars - previousStars)
		if stars > 0 then
			data.Ascension.Stars += stars
			data.Ascension.TotalStars += stars
			table.insert(lines, "🌟 " .. stars .. " Aether Star" .. (if stars > 1 then "s" else ""))
		end
		if medal == "Gold" then
			data.Stats.TrialsGold += 1
			Services.DataService:Changed(player, "Stats")
		end
		Services.DataService:Changed(player, "Ascension")
	end
	Net.Fire(player, "TrialState", { Active = false, Count = trial.Count, Medal = medal, Lines = lines })
	Notify.Send(player, string.format("🏅 %s medal in the %s Sky Trial! (%d harvests) %s", medal, trial.World.Name, trial.Count, table.concat(lines, "  ")), "Reward")
	GameEvents.Fire(player, "Trial", { Target = medal, World = worldId })
end

local function startTrial(player: Player, info, obelisk: BasePart): (boolean, string?)
	local data = getData(player)
	if not data then
		return false
	end
	if data.Ascension.Rank < 1 then
		return false, "Sky Trials unlock after your first Sky Ascension"
	end
	if not data.Worlds[info.World.Id] then
		return false, "This world is locked"
	end
	if trials[player] then
		return false, "You are already in a trial"
	end
	if Services.TradeService:IsTrading(player) then
		return false, "Finish your trade first"
	end
	local now = os.time()
	if data.Ascension.TrialCooldown > now then
		return false, "The obelisk is recharging: " .. Format.Duration(data.Ascension.TrialCooldown - now)
	end
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root or (root.Position - obelisk.Position).Magnitude > 25 then
		return false, "Move closer"
	end

	local folder = Instance.new("Folder")
	folder.Name = "Trial_" .. player.UserId
	folder.Parent = info.Folder
	local trial: Trial = {
		Player = player,
		World = info.World,
		Count = 0,
		Ends = os.clock() + Config.Trial.Duration,
		Orbs = {},
		Ready = {},
		Folder = folder,
		Targets = trialTargets(data.Ascension.Rank),
	}
	local center = info.TrialCFrame.Position
	local color = info.World.Theme.AtmosphereColor
	local orbCount = 10
	for i = 1, orbCount do
		local angle = (i / orbCount) * math.pi * 2
		local position = center + Vector3.new(math.cos(angle) * 15, 3, math.sin(angle) * 15)
		local orb = Build.Ball(folder, "TrialOrb", 2.4, CFrame.new(position), color, Enum.Material.Neon)
		orb.CanQuery = true
		orb:SetAttribute("Bob", 0.5)
		orb:SetAttribute("OwnerId", player.UserId)
		Build.Light(orb, color, 10, 1.2)
		local prompt = Services.WorldService.AddPrompt(orb, "Harvest", "Trial Orb", 0)
		prompt.MaxActivationDistance = 11
		prompt:SetAttribute("OwnerOnly", player.UserId)
		prompt.Triggered:Connect(function(who)
			if who ~= player or trials[player] ~= trial then
				return
			end
			local t = os.clock()
			if trial.Ready[i] > t or t > trial.Ends then
				return
			end
			local whoRoot = who.Character and who.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
			if not whoRoot or (whoRoot.Position - orb.Position).Magnitude > 16 then
				return
			end
			trial.Ready[i] = t + 2
			trial.Count += 1
			orb.Transparency = 0.7
			prompt.Enabled = false
			task.delay(2, function()
				if orb.Parent then
					orb.Transparency = 0
					prompt.Enabled = true
				end
			end)
			Net.Fire(player, "TrialState", {
				Active = true,
				Count = trial.Count,
				Targets = trial.Targets,
				Ends = Workspace:GetServerTimeNow() + (trial.Ends - t),
				World = info.World.Id,
			})
			Notify.Effect(player, "Harvest", { Position = orb.Position, Text = "+1", Color = color })
			GameEvents.Fire(player, "TrialHarvest", { World = info.World.Id })
		end)
		trial.Orbs[i] = orb
		trial.Ready[i] = 0
	end
	trials[player] = trial
	Net.Fire(player, "TrialState", {
		Active = true,
		Count = 0,
		Targets = trial.Targets,
		Ends = Workspace:GetServerTimeNow() + Config.Trial.Duration,
		World = info.World.Id,
	})
	task.delay(Config.Trial.Duration, function()
		if trials[player] == trial then
			finishTrial(trial)
		end
	end)
	return true
end

local function buildObelisk(info)
	if info.World.Event or not info.TrialCFrame then
		return
	end
	local _, shaft = Structures.Obelisk(info.Folder, info.TrialCFrame, info.World.Theme.AtmosphereColor)
	shaft:SetAttribute("TrialWorld", info.World.Id)
	local prompt = Services.WorldService.AddPrompt(shaft, "Start Sky Trial", "Trial Obelisk", 1)
	prompt.Name = "TrialPrompt"
	prompt.MaxActivationDistance = 14
	prompt.Triggered:Connect(function(player)
		local ok, message = startTrial(player, info, shaft)
		if not ok and message then
			Notify.Send(player, message, "Info", { Throttle = "trial", ThrottleTime = 2 })
		end
	end)
end

----------------------------------------------------------------------------------------------------

function AscensionService:Start()
	Services.WorldService:ForEachWorld(buildObelisk)

	Players.PlayerRemoving:Connect(function(player)
		local trial = trials[player]
		if trial then
			trials[player] = nil
			trial.Folder:Destroy()
		end
	end)

	Net.Handle("Ascend", function(player)
		return self:Ascend(player)
	end, { Rate = 0.2, Burst = 1 })

	Net.Handle("BuyTalent", function(player, talentId: string)
		local data = getData(player)
		local talent = Content.Talent[talentId]
		if not talent then
			return false, "Unknown talent"
		end
		local level = data.Ascension.Talents[talentId] or 0
		if level >= talent.Max then
			return false, talent.Name .. " is maxed"
		end
		local cost = talent.Cost[level + 1] or talent.Cost[#talent.Cost]
		if data.Ascension.Stars < cost then
			return false, string.format("You need %d Aether Stars", cost)
		end
		data.Ascension.Stars -= cost
		data.Ascension.Talents[talentId] = level + 1
		Services.DataService:Changed(player, "Ascension")
		Services.BonusService:Invalidate(player)
		GameEvents.Fire(player, "BuyTalent", { Target = talentId })
		return true, string.format("%s %s is now level %d", talent.Icon, talent.Name, level + 1)
	end, { Args = { "string" }, Rate = 2, Burst = 4 })
end

return AscensionService
