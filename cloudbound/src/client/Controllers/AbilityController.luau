--[[
	AbilityController
	Movement abilities unlocked through play (quests / level), never bought
	with Robux. Each one has a keyboard key, a gamepad button and an on-screen
	button for touch devices (created only once the ability is unlocked).

		cloud_hop    : jump again in mid-air (Space / jump button)
		sky_glide    : hold jump while falling to glide
		wind_dash    : Q / ButtonX - dash forward (also resists gusts)
		star_leap    : R / ButtonY - launch high into the sky
		shadow_sight : F / DPadUp - toggle seeing hidden paths
		ember_ward   : passive, checked by the server for lava
]]

local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Client = script.Parent.Parent
local State = require(Client:WaitForChild("State"))

local AbilityController = {}
local Feedback, WorldController, CreatureController -- set in Init

local player = Players.LocalPlayer

local DASH_COOLDOWN = 2.5
local LEAP_COOLDOWN = 6
local GLIDE_FALL_SPEED = 10

local hopsUsed = 0
local groundedAt = 0
local glideHeld = false
local touchGlide = false
local lastDash = -math.huge
local lastLeap = -math.huge
local bound: { [string]: boolean } = {}
local glideTrail: ParticleEmitter? = nil
local blocker: (() -> boolean)? = nil -- e.g. build mode uses R / Q for its own controls

local function blocked(): boolean
	return blocker ~= nil and blocker()
end

local function has(id: string): boolean
	local data = State.Data
	return data ~= nil and data.Abilities[id] == true
end

local function parts(): (Humanoid?, BasePart?)
	local character = player.Character
	if not character then
		return nil, nil
	end
	return character:FindFirstChildOfClass("Humanoid"), character:FindFirstChild("HumanoidRootPart") :: BasePart?
end

local function airborne(humanoid: Humanoid): boolean
	local state = humanoid:GetState()
	return state == Enum.HumanoidStateType.Freefall or state == Enum.HumanoidStateType.Jumping
end

----------------------------------------------------------------------------------------------------

local function onJumpRequest()
	if not has("cloud_hop") then
		return
	end
	local humanoid, root = parts()
	if not humanoid or not root or humanoid.Health <= 0 then
		return
	end
	-- JumpRequest repeats while the button is held: ignore the takeoff itself
	if airborne(humanoid) and hopsUsed < 1 and os.clock() - groundedAt > 0.2 and root.AssemblyLinearVelocity.Y < 40 then
		hopsUsed += 1
		local power = math.max(humanoid.JumpPower, 50)
		if Workspace.Gravity < 150 then
			power *= 0.85
		end
		root.AssemblyLinearVelocity = Vector3.new(root.AssemblyLinearVelocity.X, power, root.AssemblyLinearVelocity.Z)
		humanoid:ChangeState(Enum.HumanoidStateType.Jumping)
		Feedback.Play("Whoosh")
		Feedback.Float(root.Position - Vector3.new(0, 2.5, 0), "☁️", nil, false)
	end
end

local function dash()
	if blocked() then
		return
	end
	if not has("wind_dash") then
		return
	end
	local now = os.clock()
	if now - lastDash < DASH_COOLDOWN then
		return
	end
	local humanoid, root = parts()
	if not humanoid or not root or humanoid.Health <= 0 then
		return
	end
	lastDash = now
	local direction = if humanoid.MoveDirection.Magnitude > 0.1 then humanoid.MoveDirection else root.CFrame.LookVector
	direction = Vector3.new(direction.X, 0, direction.Z).Unit
	local velocity = direction * 85 + Vector3.new(0, 18, 0)
	root.AssemblyLinearVelocity = velocity
	Feedback.Play("Whoosh")
	-- keep the burst for a moment so friction does not eat it
	local started = os.clock()
	local connection
	connection = RunService.Heartbeat:Connect(function()
		if os.clock() - started > 0.22 or not root.Parent then
			connection:Disconnect()
			return
		end
		local v = root.AssemblyLinearVelocity
		root.AssemblyLinearVelocity = Vector3.new(velocity.X, v.Y, velocity.Z)
	end)
end

local function leap()
	if blocked() then
		return
	end
	if not has("star_leap") then
		return
	end
	local now = os.clock()
	if now - lastLeap < LEAP_COOLDOWN then
		return
	end
	local humanoid, root = parts()
	if not humanoid or not root or humanoid.Health <= 0 then
		return
	end
	lastLeap = now
	local forward = Vector3.new(root.CFrame.LookVector.X, 0, root.CFrame.LookVector.Z) * 30
	WorldController.Launch(forward + Vector3.new(0, 150, 0))
	Feedback.Float(root.Position, "🌠", nil, true)
end

local function toggleSight()
	if blocked() then
		return
	end
	if not has("shadow_sight") then
		return
	end
	local enabled = not WorldController.SightEnabled()
	WorldController.SetSight(enabled)
	CreatureController.RefreshWild()
	Feedback.Toast(if enabled then "👁️ Shadow Sight on" else "Shadow Sight off", "Info")
end

----------------------------------------------------------------------------------------------------

local ACTIONS = {
	{ Ability = "wind_dash", Name = "CB_Dash", Title = "Dash", Keys = { Enum.KeyCode.Q, Enum.KeyCode.ButtonX }, Run = dash, Position = UDim2.new(1, -170, 1, -150) },
	{ Ability = "star_leap", Name = "CB_Leap", Title = "Leap", Keys = { Enum.KeyCode.R, Enum.KeyCode.ButtonY }, Run = leap, Position = UDim2.new(1, -230, 1, -95) },
	{ Ability = "shadow_sight", Name = "CB_Sight", Title = "Sight", Keys = { Enum.KeyCode.F, Enum.KeyCode.DPadUp }, Run = toggleSight, Position = UDim2.new(1, -110, 1, -205) },
	{ Ability = "sky_glide", Name = "CB_Glide", Title = "Glide", Keys = {}, Touch = true, Position = UDim2.new(1, -230, 1, -205) },
}

local function bindActions()
	for _, action in ACTIONS do
		local unlocked = has(action.Ability)
		if unlocked and not bound[action.Name] then
			bound[action.Name] = true
			if action.Touch then
				-- touch-only toggle for gliding (keyboard / gamepad simply hold jump)
				ContextActionService:BindAction(action.Name, function(_, inputState)
					if inputState == Enum.UserInputState.Begin then
						touchGlide = not touchGlide
						ContextActionService:SetTitle(action.Name, if touchGlide then "Glide ✓" else "Glide")
					end
					return Enum.ContextActionResult.Sink
				end, true)
			else
				ContextActionService:BindAction(action.Name, function(_, inputState)
					if inputState == Enum.UserInputState.Begin then
						action.Run()
					end
					return Enum.ContextActionResult.Sink
				end, true, table.unpack(action.Keys))
			end
			ContextActionService:SetTitle(action.Name, action.Title)
			ContextActionService:SetPosition(action.Name, action.Position)
		elseif not unlocked and bound[action.Name] then
			bound[action.Name] = nil
			ContextActionService:UnbindAction(action.Name)
		end
	end
end

local function step()
	local humanoid, root = parts()
	if not humanoid or not root then
		return
	end
	if not airborne(humanoid) then
		hopsUsed = 0
		groundedAt = os.clock()
	end
	-- gliding
	local wantsGlide = has("sky_glide") and (glideHeld or touchGlide or UserInputService:IsGamepadButtonDown(Enum.UserInputType.Gamepad1, Enum.KeyCode.ButtonA))
	local v = root.AssemblyLinearVelocity
	local gliding = wantsGlide and humanoid:GetState() == Enum.HumanoidStateType.Freefall and v.Y < -GLIDE_FALL_SPEED
	if gliding then
		local forward = humanoid.MoveDirection * 34
		root.AssemblyLinearVelocity = Vector3.new(
			if forward.Magnitude > 1 then forward.X else v.X * 0.98,
			-GLIDE_FALL_SPEED,
			if forward.Magnitude > 1 then forward.Z else v.Z * 0.98
		)
	end
	if glideTrail and glideTrail.Parent ~= root then
		glideTrail:Destroy()
		glideTrail = nil
	end
	if not glideTrail then
		local emitter = Instance.new("ParticleEmitter")
		emitter.Name = "GlideTrail"
		emitter.Texture = "rbxasset://textures/particles/sparkles_main.dds"
		emitter.Rate = 18
		emitter.Lifetime = NumberRange.new(0.6, 1)
		emitter.Speed = NumberRange.new(0.5, 1.5)
		emitter.Size = NumberSequence.new(0.5, 0)
		emitter.LightEmission = 0.6
		emitter.Enabled = false
		emitter.Parent = root
		glideTrail = emitter
	end
	if glideTrail then
		glideTrail.Enabled = gliding
	end
end

function AbilityController.Init(feedback, worldController, creatureController)
	Feedback = feedback
	WorldController = worldController
	CreatureController = creatureController
end

function AbilityController.SetBlocker(fn: () -> boolean)
	blocker = fn
end

function AbilityController.Start()
	UserInputService.JumpRequest:Connect(onJumpRequest)
	UserInputService.InputBegan:Connect(function(input, processed)
		if processed then
			return
		end
		if input.KeyCode == Enum.KeyCode.Space then
			glideHeld = true
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		if input.KeyCode == Enum.KeyCode.Space then
			glideHeld = false
		end
	end)
	State.Watch({ "Abilities" }, bindActions)
	RunService.Heartbeat:Connect(step)
end

return AbilityController
