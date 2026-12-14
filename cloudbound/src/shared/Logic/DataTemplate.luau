--[[
	DataTemplate
	The shape of a player's save. New fields can be added here at any time:
	TableUtil.Reconcile fills them into old saves on load. Structural changes
	that cannot be expressed by reconcile go into Migrations (bump Version).

	Rules for safe saves:
	  * dictionaries are keyed by content ids (strings), arrays are real arrays
	  * never store Instances, Vector3s or functions
	  * unknown ids from removed content are ignored, never deleted automatically
]]

local DataTemplate = {}

DataTemplate.Version = 2

DataTemplate.Template = {
	Version = DataTemplate.Version,
	Coins = 0,
	Crystals = 0,
	Level = 1,
	XP = 0,
	ToolTier = 1,

	Resources = {}, -- [resourceId] = amount
	Upgrades = {}, -- [upgradeId] = level
	Abilities = {}, -- [abilityId] = true
	Worlds = { green = true }, -- unlocked worlds
	Mastery = {}, -- [worldId] = harvests in that world

	Creatures = {}, -- [creatureId] = { Bond, BondXP, Starlit, Time }
	Discovered = {}, -- [creatureId] = true (Atlas - kept even if traded away)
	Equipped = {}, -- { creatureId }
	Favorites = {}, -- [creatureId] = true (locked from trading)

	Island = {
		Level = 1,
		Theme = "meadow",
		NextUid = 1,
		Buildings = {}, -- { {Uid, Id, X, Z, R, Lv, T, Disp} }
		Likes = 0,
	},

	Exploration = {
		Chests = {}, -- [chestId] = true (refills on ascension)
		Artifacts = {}, -- [artifactId] = true
		Zones = {}, -- [zoneId] = true
		Puzzles = {}, -- [worldId] = true
		Anomalies = 0,
	},

	Quests = {
		Active = {}, -- [questId] = { P = { progress per objective } }
		Done = {}, -- [questId] = true
		Tracked = "",
		Daily = { Day = -1, List = {} },
		Weekly = { Week = -1, List = {} },
		Wish = -1, -- day number of last wish fountain gift
	},

	Achievements = {}, -- [achievementId] = highest tier reached

	Stats = {
		Harvests = 0,
		ResourcesCollected = 0,
		CoinsEarned = 0,
		ChestsOpened = 0,
		ArtifactsFound = 0,
		PuzzlesSolved = 0,
		BuildingsPlaced = 0,
		QuestsCompleted = 0,
		LikesGiven = 0,
		LikesReceived = 0,
		IslandsVisited = 0,
		Trades = 0,
		Anomalies = 0,
		TrialsGold = 0,
		PlayTime = 0,
		Joins = 0,
	},

	Ascension = {
		Rank = 0,
		Stars = 0, -- unspent Aether Stars
		TotalStars = 0,
		Talents = {}, -- [talentId] = level
		Trials = {}, -- [worldId] = best medal ("Bronze"/"Silver"/"Gold")
		TrialCooldown = 0,
	},

	Cosmetics = {
		Titles = {}, -- [title] = true
		Title = "",
		Auras = {}, -- [auraId] = true
		Aura = "",
		Themes = { meadow = true },
	},

	Social = {
		LikeDay = -1,
		LikedToday = {}, -- [userIdString] = true
		TradeLog = {}, -- last trades (array of small summaries)
	},

	Events = {}, -- [eventId] = { Bought = {itemId = true}, Collected = n }
	Community = {}, -- [challengeKey] = { Contributed = n, Claimed = { [milestone] = true } }
	Boosts = {}, -- { {Stat, Value, Expires, Name} }

	Settings = {
		Sfx = 0.7,
		Music = 0.5,
		ShowCreatures = true,
		ReducedEffects = false,
	},

	Tutorial = 1,
	FirstJoin = 0,
	LastSeen = 0,
}

return DataTemplate
