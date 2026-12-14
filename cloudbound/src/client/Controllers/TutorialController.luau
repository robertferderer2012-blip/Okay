--[[
	TutorialController
	A short, skippable first-time guide (four steps, each completed by simply
	doing it). Progress is saved by the server; it can be replayed from Settings.

		1  fly through the Sky Gate to Green Cloud Island (a guide line shows the way)
		2  harvest 3 resources
		3  open the Bag
		4  open the Quests journal
		0  finished / skipped
]]

local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")

local Client = script.Parent.Parent
local State = require(Client:WaitForChild("State"))
local UI = Client:WaitForChild("UI")
local Kit = require(UI:WaitForChild("Kit"))
local Router = require(UI:WaitForChild("Router"))
local Actions = require(UI:WaitForChild("Actions"))
local Theme = Kit.Theme
local C = Theme.Colors

local TutorialController = {}
local Feedback -- set in Init

local player = Players.LocalPlayer

local STEPS = {
	{ Title = "Welcome to Cloudbound!", Text = "This tiny island is yours. Walk through the glowing Sky Gate to fly to Green Cloud Island." },
	{ Title = "Gather resources", Text = "Walk up to plants, cotton puffs and logs and harvest them (hold E or tap the prompt). Harvest 3 things.", Goal = 3 },
	{ Title = "Check your Bag", Text = "Open your Bag (🎒 button or B) to see what you collected - you can sell it for coins there." },
	{ Title = "Follow the story", Text = "Open the Quests journal (📜 button or J). Captain Nimbus has a job for you!" },
}

local card: Frame
local title: TextLabel
local body: TextLabel
local beam: Beam? = nil
local attachments: { Attachment } = {}
local harvestStart: number? = nil
local sending = false

local function step(): number
	local data = State.Data
	return if data then data.Tutorial else 0
end

local function clearGuide()
	if beam then
		beam:Destroy()
		beam = nil
	end
	for _, a in attachments do
		a:Destroy()
	end
	table.clear(attachments)
end

local function advance(to: number)
	if sending then
		return
	end
	sending = true
	local ok = Actions.CallWith({ Quiet = true, Key = "tutorial" }, "TutorialStep", to)
	sending = false
	if ok then
		if to == 0 then
			Feedback.Banner("You're ready!", "Explore, befriend creatures and grow your island into a kingdom.", C.Success, "LevelUp")
		else
			Feedback.Play("Discover")
		end
	end
end

local function updateGuide()
	clearGuide()
	if step() ~= 1 or player:GetAttribute("World") ~= "island" then
		return
	end
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local islands = Workspace:FindFirstChild("Islands")
	local folder = islands and islands:FindFirstChild("Island_" .. player.UserId)
	local gate = folder and folder:FindFirstChild("HubGate", true)
	if not root or not gate or not gate:IsA("Model") then
		return
	end
	local target = Instance.new("Attachment")
	target.Name = "TutorialTarget"
	target.WorldPosition = gate:GetPivot().Position + Vector3.new(0, 3, 0)
	target.Parent = Workspace.Terrain
	local origin = Instance.new("Attachment")
	origin.Name = "TutorialOrigin"
	origin.Position = Vector3.new(0, -2, 0)
	origin.Parent = root
	local b = Instance.new("Beam")
	b.Attachment0 = origin
	b.Attachment1 = target
	b.Width0 = 1.2
	b.Width1 = 1.2
	b.FaceCamera = true
	b.LightEmission = 0.8
	b.Color = ColorSequence.new(C.Gold)
	b.Transparency = NumberSequence.new(0.35)
	b.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	b.TextureMode = Enum.TextureMode.Wrap
	b.TextureLength = 3
	b.TextureSpeed = 1.5
	b.Parent = Workspace.Terrain
	beam = b
	attachments = { target, origin }
end

local function render()
	local current = step()
	local info = STEPS[current]
	if not info then
		card.Visible = false
		clearGuide()
		return
	end
	card.Visible = true
	title.Text = string.format("%s  (%d/%d)", info.Title, current, #STEPS)
	body.Text = info.Text
	if info.Goal and State.Data then
		harvestStart = harvestStart or State.Data.Stats.Harvests
		local done = math.min(State.Data.Stats.Harvests - harvestStart, info.Goal)
		body.Text = string.format("%s  (%d/%d)", info.Text, done, info.Goal)
	end
	updateGuide()
end

local function check()
	local data = State.Data
	if not data then
		return
	end
	local current = data.Tutorial
	if current == 1 and player:GetAttribute("World") == "green" then
		advance(2)
	elseif current == 2 then
		harvestStart = harvestStart or data.Stats.Harvests
		if data.Stats.Harvests - harvestStart >= STEPS[2].Goal then
			advance(3)
		end
	end
end

function TutorialController.Init(feedback)
	Feedback = feedback
	card = Kit.card(Router.Layers.Hud, { Size = UDim2.fromOffset(470, 122), Color = C.PanelDark, Transparency = 0.06, Name = "Tutorial" })
	card.AnchorPoint = Vector2.new(0.5, 1)
	card.Position = UDim2.new(0.5, 0, 1, -146)
	card.Visible = false
	Kit.stroke(card, C.Gold, 2, 0.2)
	title = Kit.label(card, "", { Size = UDim2.new(1, -24, 0, 26), Position = UDim2.fromOffset(12, 8), TextSize = 20, Color = C.Gold })
	body = Kit.label(card, "", { Size = UDim2.new(1, -24, 0, 52), Position = UDim2.fromOffset(12, 36), TextSize = 15, Font = Theme.BodyFont, Wrap = true, YAlign = Enum.TextYAlignment.Top })
	Kit.button(card, "Skip tutorial", {
		Style = "Ghost",
		Size = UDim2.fromOffset(120, 26),
		Position = UDim2.new(1, -132, 1, -32),
		TextSize = 13,
		OnClick = function()
			advance(0)
		end,
	})
end

function TutorialController.Start()
	State.Watch({ "Tutorial", "Stats" }, function()
		check()
		render()
	end)
	player:GetAttributeChangedSignal("World"):Connect(function()
		check()
		render()
	end)
	player.CharacterAdded:Connect(function()
		task.wait(1)
		render()
	end)
	Router.OpenChanged:Connect(function(id)
		local current = step()
		if current == 3 and id == "Inventory" then
			task.spawn(advance, 4)
		elseif current == 4 and id == "Quests" then
			task.spawn(advance, 0)
		end
	end)
	-- the island streams in after the character: retry the guide line briefly
	task.spawn(function()
		for _ = 1, 10 do
			task.wait(2)
			if step() == 1 and not beam then
				updateGuide()
			end
		end
	end)
end

-- Settings: replay from the start
function TutorialController.Replay()
	harvestStart = nil
	task.spawn(advance, 1)
end

return TutorialController
