--[[
	NpcService
	Quest givers and helpers. Each world has a host NPC who introduces it; the
	hub also has Pip (building) and Mira (creatures). Talking opens a dialog
	that shows their lines and the story quest they have for you, with a
	working Claim button when it is complete.
]]

local Players = game:GetService("Players")
local CollectionService = game:GetService("CollectionService")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Content = require(Shared:WaitForChild("Content"))
local Net = require(Shared:WaitForChild("Net"))
local NpcModels = require(Shared:WaitForChild("Models"):WaitForChild("NpcModels"))

local Server = script.Parent.Parent
local GameEvents = require(Server:WaitForChild("GameEvents"))

local NpcService = {}
local Services

local npcParts: { [string]: BasePart } = {}
local talkDebounce: { [Player]: number } = {}
local HELPERS = { "pip_builder", "keeper_mira" }

function NpcService:Init(services)
	Services = services
end

local function nameplate(root: BasePart, npc)
	local gui = Instance.new("BillboardGui")
	gui.Name = "Nameplate"
	gui.Size = UDim2.fromOffset(200, 50)
	gui.StudsOffset = Vector3.new(0, 4.2, 0)
	gui.MaxDistance = 80
	gui.LightInfluence = 0
	local name = Instance.new("TextLabel")
	name.BackgroundTransparency = 1
	name.Size = UDim2.fromScale(1, 0.6)
	name.Font = Enum.Font.FredokaOne
	name.TextScaled = true
	name.TextColor3 = Color3.new(1, 1, 1)
	name.TextStrokeTransparency = 0.4
	name.Text = npc.Name
	name.Parent = gui
	local role = name:Clone()
	role.Position = UDim2.fromScale(0, 0.6)
	role.Size = UDim2.fromScale(1, 0.4)
	role.TextColor3 = Color3.fromRGB(255, 230, 150)
	role.Text = npc.Role
	role.Parent = gui
	gui.Parent = root
end

function NpcService:Talk(player: Player, npcId: string): (boolean, string?)
	local npc = Content.Npcs[npcId]
	local part = npcParts[npcId]
	if not npc or not part then
		return false, "Nobody here"
	end
	local now = os.clock()
	if (talkDebounce[player] or 0) > now then
		return false
	end
	talkDebounce[player] = now + 0.5
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root or (root.Position - part.Position).Magnitude > 20 then
		return false, "Walk closer to talk"
	end
	GameEvents.Fire(player, "TalkTo", { Target = npcId, World = npc.World })
	Net.Fire(player, "Dialog", {
		NpcId = npcId,
		Name = npc.Name,
		Role = npc.Role,
		Lines = npc.Lines,
		Quest = Services.QuestService:NpcQuest(player, npcId),
	})
	return true
end

local function spawnNpc(npcId: string, cf: CFrame, parent: Instance)
	local npc = Content.Npcs[npcId]
	if not npc then
		warn("[NpcService] unknown npc " .. npcId)
		return
	end
	local model = NpcModels.Build(npcId, npc)
	model:PivotTo(cf * CFrame.new(0, 3, 0))
	model.Parent = parent
	local root = model.PrimaryPart or model:FindFirstChild("Root") :: BasePart
	root:SetAttribute("NpcId", npcId)
	CollectionService:AddTag(root, "Npc")
	nameplate(root, npc)
	local prompt = Services.WorldService.AddPrompt(root, "Talk", npc.Name, 0)
	prompt.Name = "TalkPrompt"
	prompt.MaxActivationDistance = 12
	prompt.Triggered:Connect(function(player)
		NpcService:Talk(player, npcId)
	end)
	npcParts[npcId] = root
end

function NpcService:Start()
	Services.WorldService:ForEachWorld(function(info)
		local folder = Instance.new("Folder")
		folder.Name = "Npcs"
		folder.Parent = info.Folder
		if info.World.Npc and info.NpcCFrame then
			spawnNpc(info.World.Npc, info.NpcCFrame, folder)
		end
		if info.HelperNpcs then
			for i, cf in info.HelperNpcs do
				if HELPERS[i] then
					spawnNpc(HELPERS[i], cf, folder)
				end
			end
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		talkDebounce[player] = nil
	end)
	Net.Handle("NpcTalk", function(player, npcId: string)
		return self:Talk(player, npcId)
	end, { Args = { "string" }, Rate = 2, Burst = 4 })
end

return NpcService
