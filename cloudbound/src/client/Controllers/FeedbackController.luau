--[[
	FeedbackController
	Sounds, music, toasts, big banners, floating world text and server-wide
	announcements. Every notification shown here comes from a real event on
	the server - nothing is invented to create pressure.
]]

local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local SoundService = game:GetService("SoundService")
local Workspace = game:GetService("Workspace")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Content = require(Shared:WaitForChild("Content"))
local Net = require(Shared:WaitForChild("Net"))
local Format = require(Shared:WaitForChild("Util"):WaitForChild("Format"))

local Client = script.Parent.Parent
local State = require(Client:WaitForChild("State"))
local UI = Client:WaitForChild("UI")
local Kit = require(UI:WaitForChild("Kit"))
local Router = require(UI:WaitForChild("Router"))
local Actions = require(UI:WaitForChild("Actions"))
local Theme = Kit.Theme
local C = Theme.Colors

local FeedbackController = {}
local player = Players.LocalPlayer

local toastFrame: Frame
local bannerQueue = {}
local bannerBusy = false
local announceFrame: Frame
local musicSound: Sound? = nil
local musicTrack = ""

----------------------------------------------------------------------------------------------------
-- Sound
----------------------------------------------------------------------------------------------------

function FeedbackController.Play(name: string)
	local info = Content.Sounds.Effects[name]
	if not info then
		return
	end
	local data = State.Data
	local volume = if data then data.Settings.Sfx else 0.7
	if volume <= 0 then
		return
	end
	local sound = Instance.new("Sound")
	sound.SoundId = info.Id
	sound.Volume = (info.Volume or 0.5) * volume
	if info.Pitch then
		sound.PlaybackSpeed = info.Pitch[1] + math.random() * (info.Pitch[2] - info.Pitch[1])
	end
	sound.Parent = SoundService
	sound:Play()
	Debris:AddItem(sound, 4)
end

local function updateMusic(location: string?)
	local data = State.Data
	local track = Content.Sounds.Music[location or ""] or ""
	local volume = if data then data.Settings.Music else 0.5
	if track == "" or volume <= 0 then
		if musicSound then
			musicSound:Stop()
		end
		musicTrack = ""
		return
	end
	if track ~= musicTrack then
		musicTrack = track
		if musicSound then
			musicSound:Destroy()
		end
		local sound = Instance.new("Sound")
		sound.SoundId = track
		sound.Looped = true
		sound.Volume = 0.35 * volume
		sound.Parent = SoundService
		sound:Play()
		musicSound = sound
	elseif musicSound then
		musicSound.Volume = 0.35 * volume
	end
end

-- true when at least one music track is configured (Settings shows the slider)
function FeedbackController.HasMusic(): boolean
	for _, id in Content.Sounds.Music do
		if id ~= "" then
			return true
		end
	end
	return false
end

----------------------------------------------------------------------------------------------------
-- Toasts
----------------------------------------------------------------------------------------------------

function FeedbackController.Toast(text: string, kind: string?, icon: string?)
	local k = kind or "Info"
	local color = Theme.KindColors[k] or C.Primary
	local toast = Kit.card(toastFrame, { Size = UDim2.new(1, 0, 0, 0), AutoY = true, Color = C.PanelDark, Transparency = 0.08 })
	toast.LayoutOrder = -math.floor(os.clock() * 100)
	Kit.stroke(toast, color, 2, 0.2)
	Kit.padding(toast, 8, 10)
	local accent = Kit.make("Frame", { BackgroundColor3 = color, Size = UDim2.new(0, 4, 1, 0), Position = UDim2.fromOffset(-6, 0), Parent = toast })
	Kit.corner(accent, 2)
	Kit.label(toast, (icon or Theme.KindIcons[k] or "💬") .. "  " .. text, {
		Size = UDim2.new(1, 0, 0, 0),
		AutoY = true,
		TextSize = 16,
		Font = Theme.BoldFont,
	})
	local children = {}
	for _, child in toastFrame:GetChildren() do
		if child:IsA("Frame") then
			table.insert(children, child)
		end
	end
	table.sort(children, function(a, b)
		return a.LayoutOrder < b.LayoutOrder
	end)
	for i = 5, #children do
		children[i]:Destroy()
	end
	if k == "Error" then
		FeedbackController.Play("Error")
	elseif k == "Reward" or k == "Discovery" or k == "Rare" then
		FeedbackController.Play("Discover")
	else
		FeedbackController.Play("Notify")
	end
	task.delay(if k == "Error" then 3.5 else 5, function()
		if toast.Parent then
			Kit.tween(toast, 0.3, { BackgroundTransparency = 1 })
			for _, d in toast:GetDescendants() do
				if d:IsA("TextLabel") then
					Kit.tween(d, 0.3, { TextTransparency = 1 })
				elseif d:IsA("UIStroke") then
					Kit.tween(d, 0.3, { Transparency = 1 })
				end
			end
			task.wait(0.3)
			toast:Destroy()
		end
	end)
end

----------------------------------------------------------------------------------------------------
-- Banners (big centered moments)
----------------------------------------------------------------------------------------------------

local function showBanner(banner)
	bannerBusy = true
	local frame = Kit.make("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.26),
		Size = UDim2.fromOffset(620, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		Parent = Router.Layers.Toasts,
	})
	Kit.list(frame, 2, false, Enum.HorizontalAlignment.Center)
	Kit.label(frame, banner.Title, {
		Size = UDim2.new(1, 0, 0, 56),
		TextSize = 48,
		XAlign = Enum.TextXAlignment.Center,
		Color = banner.Color or C.Gold,
		Stroke = true,
		LayoutOrder = 1,
	})
	if banner.Subtitle then
		Kit.label(frame, banner.Subtitle, {
			Size = UDim2.new(1, 0, 0, 0),
			AutoY = true,
			TextSize = 22,
			XAlign = Enum.TextXAlignment.Center,
			Stroke = true,
			LayoutOrder = 2,
		})
	end
	local scale = Kit.make("UIScale", { Scale = 0.4, Parent = frame })
	Kit.tween(scale, 0.35, { Scale = 1 }, Enum.EasingStyle.Back)
	if banner.Sound then
		FeedbackController.Play(banner.Sound)
	end
	task.wait(banner.Duration or 2.4)
	Kit.tween(scale, 0.25, { Scale = 0.6 })
	for _, d in frame:GetDescendants() do
		if d:IsA("TextLabel") then
			Kit.tween(d, 0.25, { TextTransparency = 1 })
		elseif d:IsA("UIStroke") then
			Kit.tween(d, 0.25, { Transparency = 1 })
		end
	end
	task.wait(0.3)
	frame:Destroy()
	bannerBusy = false
	local nextBanner = table.remove(bannerQueue, 1)
	if nextBanner then
		task.spawn(showBanner, nextBanner)
	end
end

function FeedbackController.Banner(title: string, subtitle: string?, color: Color3?, sound: string?, duration: number?)
	local banner = { Title = title, Subtitle = subtitle, Color = color, Sound = sound, Duration = duration }
	if bannerBusy then
		if #bannerQueue < 4 then
			table.insert(bannerQueue, banner)
		end
	else
		task.spawn(showBanner, banner)
	end
end

----------------------------------------------------------------------------------------------------
-- Floating text in the world
----------------------------------------------------------------------------------------------------

function FeedbackController.Float(position: Vector3, text: string, color: Color3?, big: boolean?)
	local data = State.Data
	local attachment = Instance.new("Attachment")
	attachment.WorldPosition = position + Vector3.new(0, 3, 0)
	attachment.Parent = Workspace.Terrain
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromOffset(if big then 260 else 180, if big then 54 else 40)
	gui.AlwaysOnTop = true
	gui.LightInfluence = 0
	gui.MaxDistance = 120
	gui.Adornee = attachment
	local label = Kit.label(gui, text, {
		Size = UDim2.fromScale(1, 1),
		TextSize = if big then 34 else 26,
		XAlign = Enum.TextXAlignment.Center,
		Color = color or Color3.new(1, 1, 1),
		Stroke = true,
	})
	gui.Parent = player:WaitForChild("PlayerGui")
	local rise = if data and data.Settings.ReducedEffects then 2 else 5
	task.spawn(function()
		local start = os.clock()
		while os.clock() - start < 1.1 do
			local t = (os.clock() - start) / 1.1
			attachment.WorldPosition = position + Vector3.new(0, 3 + t * rise, 0)
			label.TextTransparency = math.max(0, (t - 0.6) / 0.4)
			task.wait()
		end
		gui:Destroy()
		attachment:Destroy()
	end)
end

local function characterPosition(): Vector3?
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	return root and root.Position
end

----------------------------------------------------------------------------------------------------
-- Announcements
----------------------------------------------------------------------------------------------------

function FeedbackController.Announce(text: string, color: Color3?)
	local label = Kit.label(announceFrame, text, {
		Size = UDim2.new(1, 0, 0, 0),
		AutoY = true,
		TextSize = 16,
		Color = color or C.Gold,
		Stroke = true,
		XAlign = Enum.TextXAlignment.Center,
	})
	label.LayoutOrder = math.floor(os.clock() * 100)
	local labels = {}
	for _, child in announceFrame:GetChildren() do
		if child:IsA("TextLabel") then
			table.insert(labels, child)
		end
	end
	table.sort(labels, function(a, b)
		return a.LayoutOrder > b.LayoutOrder
	end)
	for i = 4, #labels do
		labels[i]:Destroy()
	end
	task.delay(7, function()
		if label.Parent then
			Kit.tween(label, 0.5, { TextTransparency = 1 })
			task.wait(0.5)
			label:Destroy()
		end
	end)
end

----------------------------------------------------------------------------------------------------
-- Server effects
----------------------------------------------------------------------------------------------------

local function linesText(lines): string?
	if type(lines) == "table" and #lines > 0 then
		return table.concat(lines, "   ")
	end
	return nil
end

local Effects = {}

function Effects.Travel(payload)
	FeedbackController.Play("Whoosh")
	local fade = Kit.make("Frame", { BackgroundColor3 = Color3.fromRGB(235, 245, 255), Size = UDim2.fromScale(1, 1), BackgroundTransparency = 0, Parent = Router.Layers.Toasts })
	Kit.tween(fade, 0.8, { BackgroundTransparency = 1 })
	task.delay(0.85, function()
		fade:Destroy()
	end)
	FeedbackController.Banner(payload.Name or "", nil, Color3.new(1, 1, 1), nil, 1.8)
end

function Effects.LevelUp(payload)
	FeedbackController.Banner("LEVEL " .. tostring(payload.Level) .. "!", "You grow stronger.", C.Gold, "LevelUp")
	local position = characterPosition()
	if position then
		FeedbackController.Float(position + Vector3.new(0, 3, 0), "⭐ Level up!", C.Gold, true)
	end
end

function Effects.Burn()
	local flash = Kit.make("Frame", { BackgroundColor3 = Color3.fromRGB(255, 80, 40), BackgroundTransparency = 0.6, Size = UDim2.fromScale(1, 1), Parent = Router.Layers.Toasts })
	Kit.tween(flash, 0.5, { BackgroundTransparency = 1 })
	task.delay(0.55, function()
		flash:Destroy()
	end)
end

function Effects.OpenPanel(payload)
	if payload.Panel and Router.Get(payload.Panel) then
		Router.Open(payload.Panel, payload)
	end
end

function Effects.WorldUnlocked(payload)
	local world = Content.World[payload.World]
	if world then
		FeedbackController.Banner(world.Icon .. " " .. world.Name .. " unlocked!", "Travel there from the Worlds menu or its gate.", world.Theme.AtmosphereColor, "LevelUp")
	end
end

function Effects.Harvest(payload)
	if payload.Position then
		local color = if payload.Lucky then C.Gold else (payload.Color or Color3.new(1, 1, 1))
		local text = payload.Text .. (if payload.Lucky then " Lucky!" else "")
		FeedbackController.Float(payload.Position, text, color, payload.Rare or payload.Lucky)
	end
	FeedbackController.Play("Harvest")
end

function Effects.Gather(payload)
	local position = characterPosition()
	if position then
		FeedbackController.Float(position + Vector3.new(2, 1, 0), "🐾 " .. payload.Text, C.Success)
	end
end

function Effects.Collect(payload)
	local position = characterPosition()
	if position then
		FeedbackController.Float(position, payload.Text, C.Gold, true)
	end
	FeedbackController.Play("Coins")
end

function Effects.Build()
	FeedbackController.Play("Build")
end

function Effects.Coins(payload)
	FeedbackController.Play("Coins")
	local position = characterPosition()
	if position and payload.Amount then
		FeedbackController.Float(position + Vector3.new(0, 2, 0), "💰 +" .. Format.Abbreviate(payload.Amount), C.Gold)
	end
end

function Effects.Upgrade(payload)
	FeedbackController.Play("LevelUp")
	local position = characterPosition()
	if position then
		local text = "⬆️ Upgraded!"
		if payload.Id == "tool" then
			local tier = State.Data and State.Data.ToolTier
			local tool = tier and Content.Tool[tier]
			text = "⚒️ " .. (if tool then tool.Name else "New gatherer")
		else
			local upgrade = Content.Upgrade[payload.Id]
			if upgrade then
				text = upgrade.Icon .. " " .. upgrade.Name .. " up!"
			end
		end
		FeedbackController.Float(position + Vector3.new(0, 3, 0), text, C.Success, true)
	end
end

function Effects.IslandExpanded(payload)
	local info = Content.IslandLevel[payload.Level]
	FeedbackController.Banner("Island level " .. tostring(payload.Level) .. "!", info and ("Your island is now a " .. info.Title) or nil, C.Success, "LevelUp")
end

function Effects.Befriend(payload)
	local creature = Content.Creature[payload.CreatureId]
	if not creature then
		return
	end
	FeedbackController.Play("Befriend")
	if payload.Position then
		FeedbackController.Float(payload.Position, if payload.New then "💖" else "💕", Color3.fromRGB(255, 150, 200), true)
	end
	local rarity = Content.Rarity.Get(creature.Rarity)
	if payload.New then
		FeedbackController.Banner("New friend: " .. creature.Name, creature.Rarity .. " · " .. creature.Lore, rarity.Color)
	elseif payload.Starlit then
		FeedbackController.Banner("🌟 Starlit " .. creature.Name, "Its trait is 25% stronger!", C.Star)
	end
end

function Effects.Bond(payload)
	local creature = Content.Creature[payload.CreatureId]
	local position = characterPosition()
	if creature and position then
		FeedbackController.Float(position + Vector3.new(0, 2, 0), "💞 " .. creature.Name .. " bond " .. payload.Bond, Color3.fromRGB(255, 150, 200), true)
	end
end

function Effects.Chest(payload)
	FeedbackController.Play("Chest")
	if payload.Position then
		FeedbackController.Float(payload.Position, linesText(payload.Lines) or "🎁", C.Gold, true)
	end
end

function Effects.Artifact(payload)
	local artifact = Content.Artifact[payload.ArtifactId]
	if artifact then
		FeedbackController.Banner(artifact.Icon .. " " .. artifact.Name, artifact.Lore, Color3.fromRGB(255, 225, 160), "Discover", 3)
	end
end

function Effects.Discover(payload)
	FeedbackController.Banner((if payload.Secret then "🗝️ " else "🧭 ") .. payload.Name, if payload.Secret then "Secret place discovered!" else "New landmark discovered", if payload.Secret then Color3.fromRGB(200, 160, 255) else Color3.new(1, 1, 1), "Discover", 2)
end

function Effects.Anomaly(payload)
	FeedbackController.Play("Discover")
	if payload.Position then
		FeedbackController.Float(payload.Position, linesText(payload.Lines) or "🌀", Color3.fromRGB(210, 170, 255), true)
	end
end

function Effects.Wish(payload)
	FeedbackController.Banner("🌈 Wish granted!", linesText(payload.Lines), Color3.fromRGB(255, 180, 230), "Discover")
end

function Effects.PuzzleSolved(payload)
	local world = Content.World[payload.World]
	FeedbackController.Banner("🔓 " .. (world and world.Puzzle and world.Puzzle.Name or "Puzzle") .. " solved!", "The vault is open. " .. (linesText(payload.Lines) or ""), C.Success, "LevelUp")
end

function Effects.PuzzleStep(payload)
	FeedbackController.Play(if payload.Correct then "Click" else "Error")
end

function Effects.QuestComplete(payload)
	local quest = payload.QuestId and Content.Quest[payload.QuestId]
	FeedbackController.Banner("Quest complete!", (if quest then quest.Title .. "  " else "") .. (linesText(payload.Lines) or ""), C.Success, "LevelUp", 2.4)
end

function Effects.Achievement(payload)
	local achievement = Content.Achievement[payload.Id]
	if achievement then
		FeedbackController.Banner("🏆 " .. achievement.Name .. " " .. string.rep("★", payload.Tier), linesText(payload.Lines), C.Gold, "LevelUp", 2.2)
	end
end

function Effects.Ascend(payload)
	FeedbackController.Banner("🌟 SKY ASCENSION " .. tostring(payload.Rank), linesText(payload.Lines), C.Star, "LevelUp", 4)
end

function Effects.Blessing()
	FeedbackController.Banner("✨ Sky Blessing!", "The whole server earns +25% harvest yield for 10 minutes.", Color3.fromRGB(160, 230, 255), "LevelUp", 3)
end

function Effects.Ability(payload)
	local ability = Content.Ability[payload.Id]
	if ability then
		FeedbackController.Banner(ability.Icon .. " New ability: " .. ability.Name, ability.Description, C.Primary, "LevelUp", 3)
	end
end

FeedbackController.Effects = Effects

----------------------------------------------------------------------------------------------------

function FeedbackController.Init()
	toastFrame = Kit.make("Frame", {
		Name = "Toasts",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -166, 0, 96),
		Size = UDim2.fromOffset(330, 400),
		BackgroundTransparency = 1,
		Parent = Router.Layers.Toasts,
	})
	Kit.list(toastFrame, 6)
	announceFrame = Kit.make("Frame", {
		Name = "Announcements",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 104),
		Size = UDim2.fromOffset(560, 100),
		BackgroundTransparency = 1,
		Parent = Router.Layers.Toasts,
	})
	Kit.list(announceFrame, 2, false, Enum.HorizontalAlignment.Center)

	Kit.ClickHook = function()
		FeedbackController.Play("Click")
	end
	Actions.ToastHook = function(text, kind)
		FeedbackController.Toast(text, kind)
	end
	Actions.SoundHook = FeedbackController.Play
end

function FeedbackController.Start()
	Net.On("Notify", function(payload)
		FeedbackController.Toast(payload.Text, payload.Kind, payload.Icon)
		if payload.Sound then
			FeedbackController.Play(payload.Sound)
		end
	end)
	Net.On("Announce", function(text, color)
		FeedbackController.Announce(text, color)
	end)
	Net.On("Effect", function(kind, payload)
		local handler = Effects[kind]
		if handler then
			local ok, err = pcall(handler, payload or {})
			if not ok then
				warn("[Feedback] effect " .. tostring(kind) .. " failed: " .. tostring(err))
			end
		end
	end)
	player:GetAttributeChangedSignal("World"):Connect(function()
		updateMusic(player:GetAttribute("World"))
	end)
	State.Watch({ "Settings" }, function()
		updateMusic(player:GetAttribute("World"))
	end)
end

return FeedbackController
