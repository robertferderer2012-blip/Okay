--[[
	Rarity definitions for creatures (and rarity-colored rewards).
	Order drives sorting, Color drives UI + VFX, Xp is awarded on first discovery.
]]

local Rarity = {}

Rarity.Order = { "Common", "Uncommon", "Rare", "Epic", "Legendary", "Mythic", "Secret" }

Rarity.Info = {
	Common = { Order = 1, Color = Color3.fromRGB(181, 196, 204), Xp = 25, TradeValue = 50 },
	Uncommon = { Order = 2, Color = Color3.fromRGB(96, 214, 120), Xp = 50, TradeValue = 200 },
	Rare = { Order = 3, Color = Color3.fromRGB(74, 163, 255), Xp = 120, TradeValue = 1000 },
	Epic = { Order = 4, Color = Color3.fromRGB(176, 98, 255), Xp = 260, TradeValue = 5000 },
	Legendary = { Order = 5, Color = Color3.fromRGB(255, 192, 56), Xp = 520, TradeValue = 25000 },
	Mythic = { Order = 6, Color = Color3.fromRGB(255, 84, 144), Xp = 900, TradeValue = 100000 },
	Secret = { Order = 7, Color = Color3.fromRGB(70, 60, 110), Xp = 1400, TradeValue = 250000 },
}

function Rarity.Get(name: string)
	return Rarity.Info[name] or Rarity.Info.Common
end

return Rarity
