--[[
	Text
	Formatting of costs, rewards, requirements and traits for the UI, so every
	screen describes things the same way. Costs are RichText: parts the player
	cannot afford yet are shown in red.
]]

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Content = require(Shared:WaitForChild("Content"))
local Format = require(Shared:WaitForChild("Util"):WaitForChild("Format"))

local Text = {}

local RED = "#ff7a86"

local function colored(text: string, ok: boolean): string
	if ok then
		return text
	end
	return string.format('<font color="%s">%s</font>', RED, text)
end

function Text.ResourceIcon(id: string): string
	local resource = Content.Resource[id]
	return resource and resource.Icon or "📦"
end

function Text.ResourceName(id: string): string
	local resource = Content.Resource[id]
	return resource and resource.Name or id
end

-- { Coins, Crystals, Resources } -> "💰 900  🌲 40  🍇 30" (rich text when data is given)
function Text.Cost(cost, data): string
	if not cost then
		return "Free"
	end
	local parts = {}
	if (cost.Coins or 0) > 0 then
		table.insert(parts, colored("💰 " .. Format.Abbreviate(cost.Coins), data == nil or data.Coins >= cost.Coins))
	end
	if (cost.Crystals or 0) > 0 then
		table.insert(parts, colored("💎 " .. Format.Abbreviate(cost.Crystals), data == nil or data.Crystals >= cost.Crystals))
	end
	local ids = {}
	for id in (cost.Resources or {}) do
		table.insert(ids, id)
	end
	table.sort(ids)
	for _, id in ids do
		local amount = cost.Resources[id]
		local have = if data then data.Resources[id] or 0 else math.huge
		table.insert(parts, colored(Text.ResourceIcon(id) .. " " .. Format.Abbreviate(amount), have >= amount))
	end
	if #parts == 0 then
		return "Free"
	end
	return table.concat(parts, "   ")
end

-- Reward tables used by quests / missions / chests / milestones
function Text.Rewards(rewards): string
	if not rewards then
		return ""
	end
	local parts = {}
	if (rewards.Coins or 0) > 0 then
		table.insert(parts, "💰 " .. Format.Abbreviate(rewards.Coins))
	end
	if (rewards.Crystals or 0) > 0 then
		table.insert(parts, "💎 " .. Format.Abbreviate(rewards.Crystals))
	end
	if (rewards.XP or 0) > 0 then
		table.insert(parts, "⭐ " .. Format.Abbreviate(rewards.XP) .. " XP")
	end
	if (rewards.Stars or 0) > 0 then
		table.insert(parts, "🌟 " .. rewards.Stars .. " Aether Stars")
	end
	for id, amount in (rewards.Resources or {}) do
		table.insert(parts, Text.ResourceIcon(id) .. " " .. Format.Abbreviate(amount))
	end
	if rewards.Boost then
		local boost = rewards.Boost
		table.insert(parts, string.format("⚡ %s %s for %s", Format.Bonus(boost.Value or 0), string.lower(boost.Stat or ""), Format.Duration(boost.Duration or 0)))
	end
	if rewards.Ability then
		local ability = Content.Ability[rewards.Ability]
		table.insert(parts, (ability and ability.Icon or "✨") .. " " .. (ability and ability.Name or rewards.Ability))
	end
	if rewards.Title then
		table.insert(parts, "🏷️ Title: " .. rewards.Title)
	end
	if rewards.Aura then
		table.insert(parts, "🌈 Aura")
	end
	if rewards.Theme then
		local theme = Content.IslandTheme[rewards.Theme]
		table.insert(parts, "🎨 " .. (theme and theme.Name or rewards.Theme) .. " theme")
	end
	if rewards.Creature then
		local creature = Content.Creature[rewards.Creature]
		table.insert(parts, "🐾 " .. (creature and creature.Name or rewards.Creature))
	end
	return table.concat(parts, "   ")
end

-- A creature's trait in plain words ("+10% Cloud Cotton yield")
function Text.Trait(trait): string
	if not trait then
		return ""
	end
	local value = trait.Value or 0
	local kind = trait.Type
	local function target(): string
		local t = trait.Target
		if t == nil or t == "all" then
			return "all resources"
		end
		if type(t) == "string" and t:sub(1, 6) == "world:" then
			local world = Content.World[t:sub(7)]
			return (world and world.Name or t:sub(7)) .. " resources"
		end
		return Text.ResourceName(t)
	end
	if kind == "Yield" then
		return Format.Bonus(value) .. " " .. target() .. " yield"
	elseif kind == "Coins" then
		return Format.Bonus(value) .. " coins"
	elseif kind == "XP" then
		return Format.Bonus(value) .. " experience"
	elseif kind == "Speed" then
		return "+" .. value .. " walk speed"
	elseif kind == "Luck" then
		return Format.Bonus(value) .. " lucky double harvest chance"
	elseif kind == "Production" then
		return Format.Bonus(value) .. " island production"
	elseif kind == "Gather" then
		return string.format("Brings %d %s every 30s", value, Text.ResourceName(trait.Target or ""))
	elseif kind == "Cooldown" then
		return "-" .. Format.Percent(value) .. " node regrow time"
	elseif kind == "Explorer" then
		return string.format("Senses chests and artifacts within %d studs", value)
	end
	return kind or ""
end

function Text.Plural(n: number, word: string): string
	return string.format("%s %s%s", Format.Abbreviate(n), word, if n == 1 then "" else "s")
end

return Text
