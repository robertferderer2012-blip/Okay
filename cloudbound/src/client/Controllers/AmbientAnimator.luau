--[[
	AmbientAnimator
	Gives life to the world without costing server bandwidth: any part or model
	the server marks with these attributes is animated locally.

		Spin     = radians per second (around world Y, or SpinAxis "Z" = the object's facing axis)
		Bob      = vertical amplitude in studs
		Sway     = rocking amplitude in radians

	Only objects near the camera are animated (re-checked every second), and
	parts are moved in one BulkMoveTo call per frame.
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local AmbientAnimator = {}

local RANGE = 260
local player = Players.LocalPlayer

type Entry = {
	Target: Instance,
	Parts: { BasePart },
	Offsets: { CFrame },
	Last: { CFrame },
	Center: Vector3,
	Axis: Vector3,
	SwayAxis: Vector3,
	Spin: number,
	Bob: number,
	Sway: number,
	Phase: number,
}

local entries: { [Instance]: Entry } = {}
local active: { Entry } = {}
local partsBuffer: { BasePart } = {}
local cframeBuffer: { CFrame } = {}

local function isAnimated(instance: Instance): boolean
	return instance:GetAttribute("Spin") ~= nil or instance:GetAttribute("Bob") ~= nil or instance:GetAttribute("Sway") ~= nil
end

local function collect(target: Instance): { BasePart }
	if target:IsA("BasePart") then
		local parts = { target }
		-- welded decorations directly under the part move with it
		for _, d in target:GetChildren() do
			if d:IsA("BasePart") then
				table.insert(parts, d)
			end
		end
		return parts
	end
	local parts = {}
	for _, d in target:GetDescendants() do
		if d:IsA("BasePart") then
			table.insert(parts, d)
		end
	end
	return parts
end

local function build(target: Instance): Entry?
	local parts = collect(target)
	if #parts == 0 then
		return nil
	end
	local center: Vector3
	local facing: CFrame
	if target:IsA("BasePart") then
		center = target.Position
		facing = target.CFrame
	else
		local cf = (target :: Model):GetBoundingBox()
		center = cf.Position
		facing = parts[1].CFrame
	end
	local base = CFrame.new(center)
	local offsets, last = {}, {}
	for i, part in parts do
		offsets[i] = base:ToObjectSpace(part.CFrame)
		last[i] = part.CFrame
	end
	local axisName = target:GetAttribute("SpinAxis")
	local spin = target:GetAttribute("Spin")
	local bob = target:GetAttribute("Bob")
	local sway = target:GetAttribute("Sway")
	return {
		Target = target,
		Parts = parts,
		Offsets = offsets,
		Last = last,
		Center = center,
		Axis = if axisName == "Z" then facing.LookVector else Vector3.yAxis,
		SwayAxis = facing.RightVector,
		Spin = if type(spin) == "number" then spin else 0,
		Bob = if type(bob) == "number" then bob else 0,
		Sway = if type(sway) == "number" then sway else 0,
		Phase = (center.X * 0.37 + center.Z * 0.21) % (math.pi * 2),
	}
end

local function register(instance: Instance)
	if entries[instance] or not (instance:IsA("BasePart") or instance:IsA("Model")) then
		return
	end
	if not isAnimated(instance) then
		return
	end
	task.defer(function()
		if not instance.Parent or entries[instance] then
			return
		end
		-- parts inside an animated model move with that model
		local parent = instance.Parent
		while parent and parent ~= Workspace do
			if isAnimated(parent) then
				return
			end
			parent = parent.Parent
		end
		local entry = build(instance)
		if entry then
			entries[instance] = entry
		end
	end)
end

local function refreshActive()
	table.clear(active)
	local camera = Workspace.CurrentCamera
	if not camera then
		return
	end
	local origin = camera.CFrame.Position
	for target, entry in entries do
		if not target.Parent then
			entries[target] = nil
			continue
		end
		if (entry.Center - origin).Magnitude < RANGE then
			-- something (the server) moved it since we last wrote: rebase
			local first = entry.Parts[1]
			if first.Parent == nil then
				entries[target] = nil
				continue
			end
			if (first.Position - entry.Last[1].Position).Magnitude > 1.5 then
				local rebuilt = build(target)
				if rebuilt then
					entries[target] = rebuilt
					entry = rebuilt
				end
			end
			table.insert(active, entry)
		end
	end
end

local function step()
	if #active == 0 then
		return
	end
	local t = os.clock()
	table.clear(partsBuffer)
	table.clear(cframeBuffer)
	for _, entry in active do
		local rotation = CFrame.identity
		if entry.Spin ~= 0 then
			rotation = CFrame.fromAxisAngle(entry.Axis, (t * entry.Spin + entry.Phase) % (math.pi * 2))
		end
		if entry.Sway ~= 0 then
			rotation = CFrame.fromAxisAngle(entry.SwayAxis, math.sin(t * 1.4 + entry.Phase) * entry.Sway) * rotation
		end
		local lift = if entry.Bob ~= 0 then math.sin(t * 1.6 + entry.Phase) * entry.Bob else 0
		local pivot = CFrame.new(entry.Center + Vector3.new(0, lift, 0)) * rotation
		for i, part in entry.Parts do
			if part.Parent then
				local cf = pivot * entry.Offsets[i]
				entry.Last[i] = cf
				table.insert(partsBuffer, part)
				table.insert(cframeBuffer, cf)
			end
		end
	end
	if #partsBuffer > 0 then
		Workspace:BulkMoveTo(partsBuffer, cframeBuffer, Enum.BulkMoveMode.FireCFrameChanged)
	end
end

function AmbientAnimator.Start()
	Workspace.DescendantAdded:Connect(register)
	for _, d in Workspace:GetDescendants() do
		register(d)
	end
	task.spawn(function()
		while true do
			refreshActive()
			task.wait(1)
		end
	end)
	RunService.RenderStepped:Connect(step)
	player.CharacterAdded:Connect(function()
		task.defer(refreshActive)
	end)
end

return AmbientAnimator
