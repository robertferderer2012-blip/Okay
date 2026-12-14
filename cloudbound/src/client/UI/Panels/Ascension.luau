--[[
	Sky Ascension
	Ascend : requirements, exactly what you KEEP and what RESETS, the Aether
	         Stars you would earn, and the next rank's permanent rewards.
	         Ascending asks for confirmation with a short delay.
	Talents: permanent upgrades bought with Aether Stars.
	Trials : Sky Trial medals per world (timed harvesting challenges at the
	         obelisks, unlocked from rank 1). Stars come only from better medals.
]]

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Content = require(Shared:WaitForChild("Content"))
local Format = require(Shared:WaitForChild("Util"):WaitForChild("Format"))
local Formulas = require(Shared:WaitForChild("Logic"):WaitForChild("Formulas"))

local UI = script.Parent.Parent
local Client = UI.Parent
local State = require(Client:WaitForChild("State"))
local Kit = require(UI:WaitForChild("Kit"))
local Actions = require(UI:WaitForChild("Actions"))
local Theme = Kit.Theme
local C = Theme.Colors

local Panel = { Id = "Ascension", Title = "Sky Ascension", Icon = "🌟", Size = Vector2.new(880, 570) }

local router
local list: ScrollingFrame
local header: TextLabel
local tabs
local tab = "Ascend"

local KEEP = {
	"🐾 Creatures, bonds and your Atlas",
	"🏝️ Island level, buildings and themes",
	"💎 Crystals, artifacts, landmarks and puzzles",
	"🏆 Achievements, titles and auras",
	"🌟 Talents and Aether Stars",
}
local RESET = {
	"⭐ Level and XP (back to 1)",
	"💰 Coins and resources",
	"⛏️ Gatherer tier and coin upgrades",
	"🌍 World unlocks (World Memory keeps some)",
	"🎁 Treasure chests refill - with bigger rewards",
	"📖 Story quests - replay them for bigger rewards",
}

-- Mirrors the server check (AscensionService:CanAscend)
function Panel.Requirement(data)
	local req = Formulas.AscensionRequirement(data.Ascension.Rank)
	local checks = {
		{ Text = "Reach level " .. req.Level, Ok = data.Level >= req.Level },
	}
	if req.World then
		local world = Content.World[req.World]
		table.insert(checks, { Text = "Unlock " .. (world and world.Name or req.World), Ok = data.Worlds[req.World] == true })
	end
	local ok = true
	for _, check in checks do
		ok = ok and check.Ok
	end
	return ok, checks
end

local function bulletList(parent: Instance, title: string, lines: { string }, color: Color3, order: number)
	local card = Kit.card(parent, { Size = UDim2.new(0.5, -6, 0, 0), AutoY = true, LayoutOrder = order, Color = C.Inset })
	Kit.padding(card, 8, 10)
	Kit.list(card, 2)
	Kit.label(card, title, { Size = UDim2.new(1, 0, 0, 22), TextSize = 17, Color = color, LayoutOrder = 0 })
	for index, line in lines do
		Kit.label(card, line, { Size = UDim2.new(1, 0, 0, 0), AutoY = true, TextSize = 13, Font = Theme.BodyFont, LayoutOrder = index })
	end
end

local function renderAscend()
	local data = State.Data
	local rank = data.Ascension.Rank
	local ready, checks = Panel.Requirement(data)
	local stars = Formulas.AscensionStars(data)
	local boost = 1 + (rank + 1) * Content.AscensionConfig.RewardBoostPerRank
	header.Text = string.format("Rank %d  ·  🌟 %d Aether Stars to spend  ·  %d earned in total", rank, data.Ascension.Stars, data.Ascension.TotalStars)

	local top = Kit.card(list, { Size = UDim2.new(1, -6, 0, 0), AutoY = true, LayoutOrder = 1, Stroke = C.Star })
	Kit.padding(top, 10, 12)
	Kit.list(top, 6)
	Kit.label(top, string.format("Ascend to rank %d", rank + 1), { Size = UDim2.new(1, 0, 0, 28), TextSize = 23, Color = C.Star, LayoutOrder = 1 })
	for index, check in checks do
		Kit.label(top, (if check.Ok then "✅ " else "❌ ") .. check.Text, { Size = UDim2.new(1, 0, 0, 20), TextSize = 15, Color = if check.Ok then C.Success else C.Text, LayoutOrder = 1 + index })
	end
	Kit.label(top, string.format("You would earn 🌟 %d Aether Stars (more for every level above the requirement and every world unlocked).", stars), {
		Size = UDim2.new(1, 0, 0, 0), AutoY = true, TextSize = 15, Color = C.Gold, LayoutOrder = 10,
	})
	Kit.label(top, string.format("Next run: chests and story quests give x%s coins and XP.", tostring(boost)), { Size = UDim2.new(1, 0, 0, 20), TextSize = 14, Font = Theme.BodyFont, Color = C.SubText, LayoutOrder = 11 })
	local reward = Content.AscensionConfig.RankRewards[rank + 1]
	if reward then
		Kit.label(top, "🎁 Rank reward: " .. reward.Text, { Size = UDim2.new(1, 0, 0, 0), AutoY = true, TextSize = 14, Color = C.Star, LayoutOrder = 12 })
	end
	local button = Kit.button(top, if ready then "🌟 Ascend" else "Not ready yet", {
		Style = "Gold",
		Size = UDim2.fromOffset(260, 46),
		LayoutOrder = 20,
		OnClick = function()
			router.Confirm({
				Title = string.format("Ascend to rank %d?", rank + 1),
				Body = string.format("You gain 🌟 %d Aether Stars and permanent rewards.\n<b>Resets:</b> level, coins, resources, gatherer, coin upgrades, world unlocks, chests and story quests.\n<b>Kept:</b> creatures, island, crystals, artifacts, achievements, cosmetics and talents.", stars),
				ConfirmText = "Ascend",
				Style = "Gold",
				Delay = 3,
				Height = 290,
			}, function()
				if Actions.CallWith({ Key = "ascend" }, "Ascend") then
					router.Close()
				end
			end)
		end,
	})
	Kit.setEnabled(button, ready)

	local row = Kit.make("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, -6, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = 2, Parent = list })
	Kit.list(row, 12, true)
	bulletList(row, "✅ You keep", KEEP, C.Success, 1)
	bulletList(row, "🔄 Resets", RESET, C.Warning, 2)

	Kit.label(list, "Rank rewards", { Size = UDim2.new(1, -6, 0, 26), TextSize = 19, LayoutOrder = 3 })
	for r = 1, #Content.AscensionConfig.RankRewards do
		local info = Content.AscensionConfig.RankRewards[r]
		Kit.label(list, string.format("%s Rank %d: %s", if rank >= r then "✅" else "🔒", r, info.Text), {
			Size = UDim2.new(1, -6, 0, 0), AutoY = true, TextSize = 14, Font = Theme.BodyFont, Color = if rank >= r then C.Success else C.SubText, LayoutOrder = 3 + r,
		})
	end
end

local function renderTalents()
	local data = State.Data
	header.Text = string.format("🌟 %d Aether Stars to spend. Talents are permanent and survive every ascension.", data.Ascension.Stars)
	for index, talent in Content.Talents do
		local level = data.Ascension.Talents[talent.Id] or 0
		local maxed = level >= talent.Max
		local card = Kit.row(list, talent.Icon, string.format("%s  ·  %d/%d", talent.Name, level, talent.Max), talent.Description, { LayoutOrder = index, Height = 72 })
		if maxed then
			Kit.label(card, "✨ Maxed", { Size = UDim2.fromOffset(160, 40), Position = UDim2.new(1, -174, 0.5, -20), TextSize = 18, Color = C.Gold, XAlign = Enum.TextXAlignment.Center })
		else
			local cost = talent.Cost[level + 1] or talent.Cost[#talent.Cost]
			local button = Kit.button(card, "🌟 " .. cost, {
				Style = "Gold",
				Size = UDim2.fromOffset(160, 42),
				Position = UDim2.new(1, -174, 0.5, -21),
				OnClick = function()
					Actions.CallWith({ Key = "talent" }, "BuyTalent", talent.Id)
				end,
			})
			Kit.setEnabled(button, data.Ascension.Stars >= cost)
		end
	end
end

local function renderTrials()
	local data = State.Data
	local trial = Content.AscensionConfig.Trial
	local scale = 1 + math.max(0, data.Ascension.Rank - 1) * trial.RankScaling
	header.Text = string.format("Harvest as much as you can in %ds at a world's Sky Obelisk. Medal targets: 🥉 %d  🥈 %d  🥇 %d",
		trial.Duration, math.floor(trial.Targets.Bronze * scale + 0.5), math.floor(trial.Targets.Silver * scale + 0.5), math.floor(trial.Targets.Gold * scale + 0.5))
	if data.Ascension.Rank < 1 then
		Kit.label(list, "🔒 Sky Trials unlock at Sky Ascension rank 1.", { Size = UDim2.new(1, -6, 0, 40), TextSize = 18, Color = C.SubText })
		return
	end
	local medalIcon = { Bronze = "🥉", Silver = "🥈", Gold = "🥇" }
	for index, world in Content.StoryWorlds do
		local best = data.Ascension.Trials[world.Id]
		local subtitle = if best then "Best medal: " .. medalIcon[best] .. " " .. best else "No medal yet"
		local card = Kit.row(list, world.Icon, world.Name, subtitle, { LayoutOrder = index, Height = 60 })
		if not data.Worlds[world.Id] then
			card.BackgroundTransparency = 0.4
		end
	end
	local cooldown = data.Ascension.TrialCooldown - os.time()
	Kit.label(list, string.format("Rewards: 🥉 💎%d  ·  🥈 💎%d + 🌟%d  ·  🥇 💎%d + 🌟%d (stars only when you beat your best medal)%s",
		trial.Rewards.Bronze.Crystals, trial.Rewards.Silver.Crystals, trial.Rewards.Silver.Stars, trial.Rewards.Gold.Crystals, trial.Rewards.Gold.Stars,
		if cooldown > 0 then "\nNext trial available in " .. Format.Duration(cooldown) else ""), {
		Size = UDim2.new(1, -6, 0, 0), AutoY = true, TextSize = 14, Color = C.Gold, LayoutOrder = 100,
	})
end

local function refresh()
	if not State.Data or not list then
		return
	end
	Kit.clear(list)
	if tab == "Ascend" then
		renderAscend()
	elseif tab == "Talents" then
		renderTalents()
	else
		renderTrials()
	end
end

function Panel:Build(content: Frame, r)
	router = r
	tabs = Kit.tabs(content, {
		{ Id = "Ascend", Text = "🌟 Ascend" },
		{ Id = "Talents", Text = "📈 Talents" },
		{ Id = "Trials", Text = "🏅 Sky Trials" },
	}, function(id)
		tab = id
		refresh()
	end, { TabWidth = 150 })
	header = Kit.label(content, "", { Size = UDim2.new(1, 0, 0, 24), Position = UDim2.fromOffset(0, 44), TextSize = 14, Color = C.SubText, Wrap = true })
	list = Kit.scroll(content, { Size = UDim2.new(1, 0, 1, -76), Position = UDim2.fromOffset(0, 76), Padding = 8 })
	State.Watch({ "Ascension", "Level", "Worlds" }, function()
		if r.IsOpen(Panel.Id) then
			refresh()
		end
	end)
end

function Panel:Open(args)
	if args and args.Tab then
		tab = args.Tab
	end
	tabs:Select(tab)
end

return Panel
