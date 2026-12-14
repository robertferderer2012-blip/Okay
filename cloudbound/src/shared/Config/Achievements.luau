--[[
	Achievements
	Long-term tiered goals driven by lifetime stats (data.Stats / derived counts).
	Rewards are granted automatically the moment a tier is reached.
	Stat names are resolved by Shared/Logic/AchievementLogic.GetStat.
]]

local Achievements = {
	{ Id = "harvester", Name = "Harvester", Icon = "🧺", Stat = "Harvests", Description = "Harvest resource nodes",
		Tiers = { 50, 500, 3000, 15000, 60000 }, Crystals = { 5, 15, 30, 60, 120 }, Titles = { [4] = "Master Harvester", [5] = "Sky Reaper" } },
	{ Id = "tycoon", Name = "Tycoon", Icon = "💰", Stat = "CoinsEarned", Description = "Earn coins in total",
		Tiers = { 5000, 250000, 10000000, 500000000, 25000000000 }, Crystals = { 5, 15, 30, 60, 120 }, Titles = { [5] = "Cloud Tycoon" } },
	{ Id = "collector", Name = "Creature Collector", Icon = "🐾", Stat = "CreaturesDiscovered", Description = "Discover different creatures",
		Tiers = { 3, 10, 25, 45, 64 }, Crystals = { 10, 20, 40, 80, 200 }, Titles = { [3] = "Creature Whisperer", [5] = "Keeper of the Atlas" } },
	{ Id = "explorer", Name = "Treasure Hunter", Icon = "🗝️", Stat = "ChestsOpened", Description = "Open treasure chests",
		Tiers = { 3, 12, 25, 48 }, Crystals = { 5, 15, 30, 80 }, Titles = { [4] = "Treasure Legend" } },
	{ Id = "archaeologist", Name = "Archaeologist", Icon = "🏺", Stat = "ArtifactsFound", Description = "Find artifacts",
		Tiers = { 2, 8, 18, 32 }, Crystals = { 10, 20, 40, 100 }, Titles = { [4] = "Lorekeeper" } },
	{ Id = "cartographer", Name = "Cartographer", Icon = "🗺️", Stat = "ZonesDiscovered", Description = "Discover landmarks",
		Tiers = { 5, 15, 30, 56 }, Crystals = { 5, 15, 30, 80 }, Titles = { [4] = "Sky Cartographer" } },
	{ Id = "puzzler", Name = "Puzzle Master", Icon = "🧩", Stat = "PuzzlesSolved", Description = "Solve world puzzles",
		Tiers = { 1, 4, 8 }, Crystals = { 10, 30, 80 }, Titles = { [3] = "Puzzle Master" } },
	{ Id = "builder", Name = "Builder", Icon = "🔨", Stat = "BuildingsPlaced", Description = "Place buildings",
		Tiers = { 5, 25, 75, 200 }, Crystals = { 5, 15, 30, 60 }, Titles = { [4] = "Grand Architect" } },
	{ Id = "kingdom", Name = "Floating Kingdom", Icon = "🏝️", Stat = "IslandLevel", Description = "Expand your island",
		Tiers = { 3, 5, 8, 10 }, Crystals = { 10, 20, 40, 100 }, Titles = { [4] = "Sky Monarch" } },
	{ Id = "worldwalker", Name = "World Walker", Icon = "🌍", Stat = "WorldsUnlocked", Description = "Unlock worlds",
		Tiers = { 2, 4, 6, 8 }, Crystals = { 10, 25, 50, 100 }, Titles = { [4] = "World Walker" } },
	{ Id = "questor", Name = "Questor", Icon = "📜", Stat = "QuestsCompleted", Description = "Complete quests and missions",
		Tiers = { 10, 40, 120, 400 }, Crystals = { 5, 15, 40, 100 }, Titles = { [4] = "Hero of the Sky" } },
	{ Id = "bond", Name = "Best Friends", Icon = "💞", Stat = "MaxBond", Description = "Reach a creature bond level",
		Tiers = { 3, 6, 10 }, Crystals = { 10, 25, 60 }, Titles = { [3] = "Soulbound" } },
	{ Id = "socialite", Name = "Socialite", Icon = "👋", Stat = "LikesGiven", Description = "Like other islands",
		Tiers = { 3, 15, 60 }, Crystals = { 5, 15, 40 }, Titles = { [3] = "Good Neighbor" } },
	{ Id = "beloved", Name = "Beloved Island", Icon = "❤️", Stat = "LikesReceived", Description = "Receive likes on your island",
		Tiers = { 5, 30, 150, 500 }, Crystals = { 10, 25, 60, 150 }, Titles = { [3] = "Island Celebrity", [4] = "Sky Icon" } },
	{ Id = "trader", Name = "Trader", Icon = "🤝", Stat = "Trades", Description = "Complete trades",
		Tiers = { 1, 10, 40 }, Crystals = { 10, 20, 40 }, Titles = { [3] = "Merchant Prince" } },
	{ Id = "anomalies", Name = "Anomaly Chaser", Icon = "🌀", Stat = "Anomalies", Description = "Catch Sky Anomalies",
		Tiers = { 5, 40, 200 }, Crystals = { 5, 20, 60 }, Titles = { [3] = "Rift Runner" } },
	{ Id = "ascended", Name = "Ascended", Icon = "✨", Stat = "AscensionRank", Description = "Reach Sky Ascension ranks",
		Tiers = { 1, 3, 5, 10 }, Crystals = { 50, 100, 200, 500 }, Titles = { [1] = "Ascended", [3] = "Starborn", [4] = "Sky Sovereign" } },
	{ Id = "trialist", Name = "Trialist", Icon = "⏱️", Stat = "TrialsGold", Description = "Earn gold in Sky Trials",
		Tiers = { 1, 4, 8 }, Crystals = { 20, 50, 120 }, Titles = { [3] = "Trial Champion" } },
	{ Id = "starlit", Name = "Starlit Collector", Icon = "🌠", Stat = "StarlitCreatures", Description = "Awaken Starlit creatures",
		Tiers = { 1, 10, 30, 64 }, Crystals = { 20, 50, 100, 300 }, Titles = { [4] = "Starlit Sovereign" } },
}

return Achievements
