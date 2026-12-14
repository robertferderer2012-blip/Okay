--[[
	Sounds
	All audio ids in one place. The defaults use sounds bundled with the Roblox
	client (rbxasset://) so the game works out of the box; replace them with
	your own uploaded audio (rbxassetid://123...) for a custom soundscape.
	Music is optional: leave a track empty to disable it (the Music volume
	setting only appears when at least one track is configured).
]]

local Sounds = {
	Effects = {
		Click = { Id = "rbxasset://sounds/clickfast.wav", Volume = 0.5 },
		Harvest = { Id = "rbxasset://sounds/snap.wav", Volume = 0.45, Pitch = { 0.9, 1.25 } },
		Coins = { Id = "rbxasset://sounds/electronicpingshort.wav", Volume = 0.35, Pitch = { 1.2, 1.4 } },
		Discover = { Id = "rbxasset://sounds/electronicpingshort.wav", Volume = 0.6, Pitch = { 0.8, 0.8 } },
		LevelUp = { Id = "rbxasset://sounds/victory.wav", Volume = 0.6 },
		Befriend = { Id = "rbxasset://sounds/electronicpingshort.wav", Volume = 0.6, Pitch = { 1.5, 1.5 } },
		Error = { Id = "rbxasset://sounds/uuhhh.mp3", Volume = 0.3, Pitch = { 1.4, 1.4 } },
		Build = { Id = "rbxasset://sounds/bass.wav", Volume = 0.5, Pitch = { 1.1, 1.3 } },
		Whoosh = { Id = "rbxasset://sounds/swoosh.wav", Volume = 0.5 },
		Chest = { Id = "rbxasset://sounds/electronicpingshort.wav", Volume = 0.6, Pitch = { 0.6, 0.6 } },
		Notify = { Id = "rbxasset://sounds/electronicpingshort.wav", Volume = 0.25, Pitch = { 1.8, 1.8 } },
		Bounce = { Id = "rbxasset://sounds/swoosh.wav", Volume = 0.4, Pitch = { 1.4, 1.6 } },
	},
	Music = {
		-- world id -> "rbxassetid://..." (empty = no music for that world)
		green = "",
		crystal = "",
		frozen = "",
		lava = "",
		rainbow = "",
		ruins = "",
		shadow = "",
		celestial = "",
		event = "",
		island = "",
	},
}

return Sounds
