--[[
	AvatarService
	Character lifecycle and how a player looks to others:
	* spawns characters only once data + island are ready (CharacterAutoLoads off)
	* respawns at the home island after a short delay
	* nameplate with title + level, ascension aura, gatherer staff on the back
	* replicates equipped creatures as an attribute so every client renders followers
	* leaderstats (Level, Creatures, Ascension)
]]

local Players = game:GetService("Players")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Content = require(Shared:WaitForChild("Content"))
local Build = require(Shared:WaitForChild("Models"):WaitForChild("Build"))

local AvatarService = {}
local Services

function AvatarService:Init(services)
	Services = services
	Players.CharacterAutoLoads = false
end

local function creatureAttribute(data): string
	local parts = {}
	for _, creatureId in data.Equipped do
		local owned = data.Creatures[creatureId]
		if owned then
			table.insert(parts, creatureId .. (if owned.Starlit then "*" else ""))
		end
	end
	return table.concat(parts, ",")
end

local function countDiscovered(data): number
	local n = 0
	for _ in data.Discovered do
		n += 1
	end
	return n
end

local function setupLeaderstats(player: Player, data)
	local folder = player:FindFirstChild("leaderstats") or Instance.new("Folder")
	folder.Name = "leaderstats"
	local function stat(name: string, value: number)
		local v = folder:FindFirstChild(name) :: IntValue? or Instance.new("IntValue")
		v.Name = name;
		(v :: IntValue).Value = value
		v.Parent = folder
	end
	stat("Level", data.Level)
	stat("Creatures", countDiscovered(data))
	stat("Ascension", data.Ascension.Rank)
	folder.Parent = player
end

local function buildNameplate(character: Model, player: Player, data)
	local head = character:FindFirstChild("Head")
	if not head then
		return
	end
	local old = head:FindFirstChild("Nameplate")
	if old then
		old:Destroy()
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	end
	local gui = Instance.new("BillboardGui")
	gui.Name = "Nameplate"
	gui.Size = UDim2.fromOffset(200, 54)
	gui.StudsOffset = Vector3.new(0, 2.6, 0)
	gui.MaxDistance = 90
	gui.LightInfluence = 0
	local name = Instance.new("TextLabel")
	name.BackgroundTransparency = 1
	name.Size = UDim2.fromScale(1, 0.55)
	name.Font = Enum.Font.FredokaOne
	name.TextScaled = true
	name.TextColor3 = Color3.new(1, 1, 1)
	name.TextStrokeTransparency = 0.4
	name.Text = player.DisplayName .. "  ·  Lv " .. data.Level
	name.Parent = gui
	local title = Instance.new("TextLabel")
	title.BackgroundTransparency = 1
	title.Position = UDim2.fromScale(0, 0.55)
	title.Size = UDim2.fromScale(1, 0.4)
	title.Font = Enum.Font.GothamBold
	title.TextScaled = true
	title.TextColor3 = if data.Ascension.Rank > 0 then Color3.fromRGB(255, 225, 130) else Color3.fromRGB(190, 225, 255)
	title.TextStrokeTransparency = 0.5
	local titleText = data.Cosmetics.Title
	if data.Ascension.Rank > 0 then
		titleText = (if titleText ~= "" then titleText .. "  ·  " else "") .. "✨" .. data.Ascension.Rank
	end
	title.Text = titleText
	title.Visible = titleText ~= ""
	title.Parent = gui
	gui.Parent = head
end

local function buildAura(character: Model, data)
	local root = character:FindFirstChild("HumanoidRootPart")
	if not root then
		return
	end
	local old = root:FindFirstChild("Aura")
	if old then
		old:Destroy()
	end
	local auraId = data.Cosmetics.Aura
	local aura = Content.AscensionConfig.Auras[auraId]
	if not aura or not data.Cosmetics.Auras[auraId] then
		return
	end
	local attachment = Instance.new("Attachment")
	attachment.Name = "Aura"
	attachment.Position = Vector3.new(0, -2.5, 0)
	attachment.Parent = root
	local emitter = Build.Particles(attachment, "Stars", aura.Color, 1)
	emitter.Rate = 12
	emitter.Speed = NumberRange.new(1, 3)
	emitter.Acceleration = Vector3.new(0, 2, 0)
	emitter.SpreadAngle = Vector2.new(60, 60)
	local light = Build.Light(attachment, aura.Color, 10, 0.8)
	light.Name = "AuraLight"
end

local function buildStaff(character: Model, data)
	local torso = character:FindFirstChild("UpperTorso") or character:FindFirstChild("Torso")
	if not torso then
		return
	end
	local old = character:FindFirstChild("GathererStaff")
	if old then
		old:Destroy()
	end
	local tool = Content.Tool[data.ToolTier] or Content.Tool[1]
	local staff = Instance.new("Model")
	staff.Name = "GathererStaff"
	local shaft = Build.Part({
		Name = "Shaft",
		Size = Vector3.new(0.25, 4.2, 0.25),
		CFrame = (torso :: BasePart).CFrame * CFrame.new(0, 0, 0.7) * CFrame.Angles(0, 0, math.rad(35)),
		Color = Color3.fromRGB(120, 85, 55),
		Material = Enum.Material.Wood,
		Parent = staff,
	})
	local gem = Build.Part({
		Name = "Gem",
		Size = Vector3.new(0.8, 0.8, 0.8),
		CFrame = shaft.CFrame * CFrame.new(0, 2.3, 0),
		Color = tool.Color,
		Material = Enum.Material.Neon,
		Shape = Enum.PartType.Ball,
		Parent = staff,
	})
	for _, part in { shaft, gem } do
		part.Anchored = false
		part.CanCollide = false
		part.Massless = true
		local weld = Instance.new("WeldConstraint")
		weld.Part0 = part
		weld.Part1 = torso :: BasePart
		weld.Parent = part
	end
	if data.ToolTier >= 4 then
		Build.Light(gem, tool.Color, 6, 0.8)
	end
	staff.Parent = character
end

function AvatarService:Refresh(player: Player)
	local data = Services.DataService:Get(player)
	if not data then
		return
	end
	player:SetAttribute("Creatures", creatureAttribute(data))
	player:SetAttribute("Level", data.Level)
	player:SetAttribute("Ascension", data.Ascension.Rank)
	player:SetAttribute("Title", data.Cosmetics.Title)
	player:SetAttribute("ToolTier", data.ToolTier)
	setupLeaderstats(player, data)
	local character = player.Character
	if character then
		buildNameplate(character, player, data)
		buildAura(character, data)
		buildStaff(character, data)
	end
end

function AvatarService:SpawnCFrame(player: Player): CFrame?
	return Services.IslandService:GetSpawn(player)
end

local function spawnCharacter(player: Player)
	if player.Parent ~= Players then
		return
	end
	local ok, err = pcall(function()
		player:LoadCharacter()
	end)
	if not ok then
		warn("[AvatarService] LoadCharacter failed: " .. tostring(err))
	end
end

function AvatarService:Start()
	local function hookPlayer(player: Player)
		player.CharacterAdded:Connect(function(character)
			local humanoid = character:WaitForChild("Humanoid", 10) :: Humanoid?
			local root = character:WaitForChild("HumanoidRootPart", 10) :: BasePart?
			if not humanoid or not root then
				return
			end
			local spawnCf = self:SpawnCFrame(player)
			if spawnCf then
				pcall(function()
					player:RequestStreamAroundAsync(spawnCf.Position, 5)
				end)
				character:PivotTo(spawnCf)
			end
			player:SetAttribute("World", "island")
			task.defer(function()
				self:Refresh(player)
			end)
			humanoid.Died:Connect(function()
				task.delay(3, spawnCharacter, player)
			end)
		end)
	end
	Players.PlayerAdded:Connect(hookPlayer)
	for _, player in Players:GetPlayers() do
		hookPlayer(player)
	end

	Services.DataService.Loaded:Connect(function(player, data)
		setupLeaderstats(player, data)
		self:Refresh(player)
		-- IslandService claims a plot on Loaded (connected earlier); spawn after it is built
		task.defer(spawnCharacter, player)
	end)
end

return AvatarService
