--[[
	Seasonal events
	An event is active between Start and End (UTC, month/day; repeats yearly).
	While active the server builds the event's region (a World with Event = id),
	enables its resources/creatures/quests and opens its shop.
	Everything earned in an event is permanent; event data lives in
	data.Events[eventId] so old saves are never affected by new events.

	ForceActive can be set to true while testing in Studio.
]]

local Events = {}

Events.List = {
	{
		Id = "frostlight",
		Name = "Frostlight Festival",
		Icon = "🎄",
		Start = { Month = 12, Day = 1 },
		End = { Month = 1, Day = 7 },
		World = "frostlight",
		Currency = "frostlight_ornament",
		Description = "Collect Frostlight Ornaments in Frostlight Village, befriend festive creatures and light the Great Tree together!",
		Shop = {
			{ Id = "frost_title", Name = "Title: Frostlight Hero", Icon = "🏅", Cost = 200, Reward = { Title = "Frostlight Hero" } },
			{ Id = "frost_aura", Name = "Frostlight Aura", Icon = "✨", Cost = 400, Reward = { Aura = "frostlight" } },
			{ Id = "frost_crystals", Name = "Crystal Bundle", Icon = "💎", Cost = 120, Reward = { Crystals = 25 }, Repeatable = true },
			{ Id = "frost_boost", Name = "Cozy Cocoa (+50% coins, 15 min)", Icon = "☕", Cost = 60, Reward = { Boost = { Stat = "Coins", Value = 0.5, Duration = 900 } }, Repeatable = true },
		},
		Community = { Id = "frostlight_tree", Name = "Light the Great Tree", Stat = "EventCollect", Goal = 250000,
			Milestones = { 0.25, 0.5, 0.75, 1 }, Rewards = { { Crystals = 15 }, { Crystals = 25 }, { Crystals = 40 }, { Crystals = 60, Title = "Tree Lighter" } },
			MinContribution = 25 },
	},
	{
		Id = "bloomfest",
		Name = "Bloomfest",
		Icon = "🌷",
		Start = { Month = 4, Day = 1 },
		End = { Month = 4, Day = 21 },
		Description = "Spring festival - foundation entry. Add a World with Event = \"bloomfest\" plus resources/creatures to enable it.",
		Shop = {},
	},
	{
		Id = "sunsplash",
		Name = "Sunsplash",
		Icon = "🏖️",
		Start = { Month = 7, Day = 1 },
		End = { Month = 7, Day = 31 },
		Description = "Summer festival - foundation entry, ready for content.",
		Shop = {},
	},
}

Events.ForceActive = {
	-- frostlight = true,
}

return Events
