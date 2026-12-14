--[[
	Community challenges
	Global (cross-server) weekly goals. Each server batches its players'
	contributions and adds them to a shared DataStore counter. Everyone who
	contributed at least MinContribution can claim each reached milestone.

	Server goals are per-server and reset when reached: when the whole server
	reaches the goal, everyone present gets a temporary "Sky Blessing" boost.
]]

local Community = {}

-- Rotates by ISO week number
Community.Weekly = {
	{ Id = "harvest", Name = "The Great Harvest", Stat = "Harvest", Goal = 2000000, Description = "Harvest 2,000,000 resources together.", MinContribution = 150 },
	{ Id = "friends", Name = "Friends of the Sky", Stat = "Offer", Goal = 60000, Description = "Offer 60,000 gifts to creatures together.", MinContribution = 5 },
	{ Id = "builders", Name = "Sky Builders", Stat = "Build", Goal = 80000, Description = "Place or upgrade 80,000 buildings together.", MinContribution = 5 },
	{ Id = "anomalies", Name = "Rift Watch", Stat = "Anomaly", Goal = 120000, Description = "Catch 120,000 Sky Anomalies together.", MinContribution = 6 },
}

Community.Milestones = { 0.25, 0.5, 0.75, 1 }
Community.MilestoneRewards = {
	{ Crystals = 10 },
	{ Crystals = 20 },
	{ Crystals = 30 },
	{ Crystals = 50, Title = "Community Hero" },
}

Community.ServerGoal = {
	Stat = "Harvest",
	Base = 600, -- scales with players in server
	PerPlayer = 250,
	Boost = { Stat = "Yield", Value = 0.25, Duration = 600 },
	Name = "Sky Blessing",
}

Community.FlushInterval = 60

return Community
