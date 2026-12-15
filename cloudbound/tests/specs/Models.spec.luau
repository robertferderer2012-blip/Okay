-- Smoke-builds every procedural model with real Roblox instances (Lune's
-- instance implementation): no errors, sane parts, and buildings that stay
-- inside their own grid footprint.
return function(t)
	local describe, it, expect = t.describe, t.it, t.expect
	local Content = t.Load("Content")
	local CreatureModels = t.Load("Models.CreatureModels")
	local BuildingModels = t.Load("Models.BuildingModels")
	local NpcModels = t.Load("Models.NpcModels")

	local ANIM_PARTS = { Wing = true, SideWing = true, Tail = true, Ear = true, Arm = true, Orbit = true, Tentacle = true, Segment = true, Fluke = true }
	local EFFECTS = { Sparkle = true, Fire = true, Smoke = true, Shadow = true, Clouds = true, Snow = true, Stars = true, Rainbow = true, Aurora = true, Leaves = true, Glow = true }

	local function finite(v: number): boolean
		return v == v and v ~= math.huge and v ~= -math.huge
	end

	-- Returns problems found in a built model
	local function inspect(model, label: string, minParts: number)
		local problems = {}
		if not model then
			return { label .. ": builder returned nil" }
		end
		if not model.PrimaryPart then
			table.insert(problems, label .. ": no PrimaryPart")
		end
		local parts = 0
		for _, d in model:GetDescendants() do
			if d:IsA("BasePart") then
				parts += 1
				local s, p = d.Size, d.CFrame.Position
				if not (finite(s.X) and finite(s.Y) and finite(s.Z) and s.X > 0 and s.Y > 0 and s.Z > 0) then
					table.insert(problems, label .. ": bad size on " .. d.Name)
				end
				if not (finite(p.X) and finite(p.Y) and finite(p.Z)) then
					table.insert(problems, label .. ": bad position on " .. d.Name)
				end
				if not d.Anchored then
					table.insert(problems, label .. ": unanchored part " .. d.Name)
				end
			end
			local kind = d:GetAttribute("AnimPart")
			if kind ~= nil and not ANIM_PARTS[kind] then
				table.insert(problems, label .. ": unknown AnimPart " .. tostring(kind))
			end
		end
		if parts < minParts then
			table.insert(problems, string.format("%s: only %d parts", label, parts))
		end
		return problems
	end

	describe("creatures", function()
		it("builds every creature in every display mode", function()
			local problems = {}
			for _, creature in Content.Creatures do
				for _, options in { {}, { Starlit = true }, { Silhouette = true }, { ReducedEffects = true } } do
					local ok, result = pcall(CreatureModels.Build, creature.Id, options)
					if not ok then
						table.insert(problems, creature.Id .. ": " .. tostring(result))
					else
						for _, p in inspect(result, creature.Id, 3) do
							table.insert(problems, p)
						end
						if ok and result and result:GetAttribute("CreatureId") ~= creature.Id then
							table.insert(problems, creature.Id .. ": missing CreatureId attribute")
						end
						result:Destroy()
					end
				end
			end
			expect(problems).toBeEmpty()
		end)

		it("uses only particle presets the builder knows", function()
			local problems = {}
			for _, creature in Content.Creatures do
				if creature.Effect and not EFFECTS[creature.Effect] then
					table.insert(problems, creature.Id .. ": " .. creature.Effect)
				end
			end
			expect(problems).toBeEmpty()
		end)

		it("shows silhouettes without effects that would reveal the creature", function()
			local model = CreatureModels.Build(Content.Creatures[1].Id, { Silhouette = true })
			for _, d in model:GetDescendants() do
				if d:IsA("ParticleEmitter") or d:IsA("PointLight") then
					error("silhouette has " .. d.ClassName)
				end
			end
		end)
	end)

	describe("buildings", function()
		it("builds every building at every level inside its footprint", function()
			local problems = {}
			local cell = Content.IslandConfig.CellSize
			local maxLevel = Content.BuildingConfig.MaxGeneratorLevel
			for _, building in Content.Buildings do
				local levels = if building.Produces then maxLevel else 1
				for level = 1, levels do
					local label = building.Id .. " lv" .. level
					local ok, model = pcall(BuildingModels.Build, building.Id, level)
					if not ok then
						table.insert(problems, label .. ": " .. tostring(model))
						continue
					end
					for _, p in inspect(model, label, 2) do
						table.insert(problems, p)
					end
					if model.PrimaryPart and model.PrimaryPart.Name ~= "Base" then
						table.insert(problems, label .. ": PrimaryPart must be Base")
					end
					-- every part's center stays over the building's own cells (small overhang allowed)
					local half = building.Size * cell / 2 + 1.5
					for _, d in model:GetDescendants() do
						if d:IsA("BasePart") then
							local p = d.CFrame.Position
							if math.abs(p.X) > half or math.abs(p.Z) > half then
								table.insert(problems, string.format("%s: %s sticks out of the footprint (%.1f, %.1f)", label, d.Name, p.X, p.Z))
								break
							end
						end
					end
					model:Destroy()
				end
			end
			expect(problems).toBeEmpty()
		end)

		it("returns nil for unknown buildings instead of erroring", function()
			expect(BuildingModels.Build("no_such_building")).toBe(nil)
			expect(CreatureModels.Build("no_such_creature")).toBe(nil)
		end)
	end)

	describe("npcs", function()
		it("builds every NPC with a known hat", function()
			local problems = {}
			for npcId, npc in Content.Npcs do
				local ok, model = pcall(NpcModels.Build, npcId, npc)
				if not ok then
					table.insert(problems, npcId .. ": " .. tostring(model))
				else
					for _, p in inspect(model, npcId, 6) do
						table.insert(problems, p)
					end
					if npc.Appearance.Hat then
						-- the hat adds parts compared with the same NPC bare-headed
						local bare = table.clone(npc)
						bare.Appearance = table.clone(npc.Appearance)
						bare.Appearance.Hat = nil
						local function count(m)
							local n = 0
							for _, d in m:GetDescendants() do
								if d:IsA("BasePart") then
									n += 1
								end
							end
							return n
						end
						if count(model) <= count(NpcModels.Build(npcId, bare)) then
							table.insert(problems, npcId .. ": hat " .. npc.Appearance.Hat .. " not built")
						end
					end
				end
			end
			expect(problems).toBeEmpty()
		end)
	end)

	describe("portals", function()
		local Structures = t.Loader.LoadServer("World.Structures")
		local G = t.Loader.Globals

		it("are walked into: a touch trigger and no button prompt", function()
			local folder = G.Instance.new("Folder")
			local gate, portal, trigger = Structures.Gate(folder, G.CFrame.new(0, 50, 0), G.Color3.new(1, 1, 1), "Test", nil)
			expect(trigger ~= nil and trigger.Name == "PortalTrigger").toBeTruthy()
			expect(trigger.CanTouch).toBe(true)
			expect(trigger.CanCollide).toBe(false)
			expect(trigger.Transparency).toBe(1)
			-- thick enough that a Wind Dash cannot skip it, and covers the opening
			expect(trigger.Size.Z).toBeAtLeast(2)
			expect(trigger.Size.X).toBeAtLeast(portal.Size.X - 1)
			expect(trigger.Size.Y).toBeAtLeast(portal.Size.Y - 1)
			expect(portal.CanCollide).toBe(false)
			for _, d in gate:GetDescendants() do
				if d:IsA("ProximityPrompt") then
					error("a gate still has a button prompt")
				end
			end
			local label = portal:FindFirstChild("Label")
			expect(label ~= nil and label:FindFirstChild("Sub") ~= nil).toBeTruthy()
		end)

		it("is connected wherever the server builds a gate", function()
			local fs = require("@lune/fs")
			local problems = {}
			for _, path in t.Source.List(t.Root, "src/server") do
				local text = fs.readFile(t.Root .. "/" .. path)
				local _, gates = text:gsub("Structures%.Gate%(", "")
				local _, connects = text:gsub("ConnectPortal%(", "")
				if path:find("Structures%.luau$") then
					gates -= 1 -- the definition
				end
				if path:find("WorldService%.luau$") then
					connects -= 1 -- the definition
				end
				if gates > connects then
					table.insert(problems, path .. " builds " .. gates .. " gate(s) but connects " .. connects)
				end
			end
			expect(problems).toBeEmpty()
		end)
	end)
end
