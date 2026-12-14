--[[
	NPCs
	Characters who introduce each world. Dialog lines are shown in order; the
	dialog window also shows the NPC's current story quest for the player.
	Appearance drives the procedural NPC model.
]]

local function c(r, g, b)
	return Color3.fromRGB(r, g, b)
end

local Npcs = {
	captain_nimbus = {
		Name = "Captain Nimbus", Role = "Sky Ship Captain", World = "green",
		Appearance = { Skin = c(255, 214, 170), Shirt = c(60, 90, 160), Pants = c(240, 240, 245), Hat = "Captain", HatColor = c(30, 40, 70) },
		Lines = {
			"Ahoy there, sky sailor! Welcome to Green Cloud Island!",
			"My ship crashed here years ago... best thing that ever happened to me.",
			"Gather resources, befriend creatures, grow your island. The whole sky is waiting!",
			"See those glowing gates near the plaza? Each one leads to a whole new world.",
		},
	},
	pip_builder = {
		Name = "Pip", Role = "Island Builder", World = "green",
		Appearance = { Skin = c(240, 190, 150), Shirt = c(255, 180, 60), Pants = c(90, 70, 50), Hat = "HardHat", HatColor = c(255, 210, 40) },
		Lines = {
			"Hiya! I'm Pip. I build things. Big things! Small things! Floating things!",
			"Use the Build menu on your own island to place farms, homes and decorations.",
			"Every building adds Charm to your island - and charming islands earn more coins!",
			"Expand your island to unlock more space. One day it'll be a whole floating kingdom!",
		},
	},
	keeper_mira = {
		Name = "Mira", Role = "Creature Keeper", World = "green",
		Appearance = { Skin = c(200, 150, 110), Shirt = c(110, 190, 120), Pants = c(70, 90, 60), Hat = "Leaf", HatColor = c(90, 170, 80) },
		Lines = {
			"Shh... you'll scare the Fluffkins! Oh, hello there.",
			"Every creature likes a different gift. Check the Creature Atlas to learn what they love.",
			"Some only come out at night. Some only appear for a few minutes. And some... are secret.",
			"Equip creatures and they'll help you. Spend time together and your bond will grow!",
		},
	},
	queen_lumina = {
		Name = "Queen Lumina", Role = "Ruler of the Crystal Kingdom", World = "crystal",
		Appearance = { Skin = c(230, 220, 255), Shirt = c(170, 120, 255), Pants = c(120, 90, 200), Hat = "Crown", HatColor = c(150, 230, 255) },
		Lines = {
			"Welcome, traveler, to the Crystal Kingdom. Listen... can you hear them sing?",
			"Long ago the Great Resonance shattered my crown. Its pieces are scattered across my realm.",
			"Deep within the Heart Geode lies something precious. Few have found the way in.",
		},
	},
	frostbeard = {
		Name = "Old Frostbeard", Role = "Glacier Hermit", World = "frozen",
		Appearance = { Skin = c(230, 200, 180), Shirt = c(70, 110, 160), Pants = c(60, 60, 80), Hat = "Beanie", HatColor = c(200, 60, 60), Beard = c(245, 248, 255) },
		Lines = {
			"Brrr! Another visitor? Come closer to the fire, young one.",
			"Mind the ice lakes. Slippery as a Pengling's belly, they are.",
			"When the north wind howls, plant your feet - or ride it, if you're brave.",
		},
	},
	cinder = {
		Name = "Cinder", Role = "Forge Keeper", World = "lava",
		Appearance = { Skin = c(140, 80, 60), Shirt = c(90, 60, 50), Pants = c(50, 40, 40), Hat = "Goggles", HatColor = c(255, 140, 40) },
		Lines = {
			"Careful where you step! The lava here bites.",
			"My family has kept the forge burning for a hundred generations.",
			"Bring me Ember Coal and I'll forge you a ward against the heat.",
		},
	},
	jester_prism = {
		Name = "Prism", Role = "The Rainbow Jester", World = "rainbow",
		Appearance = { Skin = c(255, 230, 210), Shirt = c(255, 120, 180), Pants = c(120, 200, 255), Hat = "Jester", HatColor = c(255, 220, 80) },
		Lines = {
			"Ta-daaa! Welcome to the most colorful place in ALL the skies!",
			"Did you know? I painted the first rainbow. With a very big brush.",
			"The Wish Fountain gives a gift to everyone, every single day. No tricks! Well, mostly.",
		},
	},
	archivist = {
		Name = "The Archivist", Role = "Keeper of Memories", World = "ruins",
		Appearance = { Skin = c(190, 180, 160), Shirt = c(150, 120, 80), Pants = c(110, 90, 60), Hat = "Hood", HatColor = c(120, 100, 70) },
		Lines = {
			"Ah. A living visitor. It has been... eight hundred years.",
			"The sky people built these islands from nothing. Their knowledge must not be lost.",
			"The Seal of the Four Winds can only be opened by many feet - or very fast ones.",
		},
	},
	umbra = {
		Name = "Umbra", Role = "Shadow Walker", World = "shadow",
		Appearance = { Skin = c(110, 90, 140), Shirt = c(40, 30, 60), Pants = c(30, 20, 45), Hat = "Hood", HatColor = c(30, 20, 50) },
		Lines = {
			"You can see me? Interesting. Most cannot.",
			"There are paths here that only the dark reveals. Learn to see them.",
			"The lanterns remember the order in which they were lit. Do you?",
		},
	},
	seraph_astra = {
		Name = "Seraph Astra", Role = "Guardian of the Stars", World = "celestial",
		Appearance = { Skin = c(255, 240, 225), Shirt = c(255, 250, 235), Pants = c(255, 215, 120), Hat = "Halo", HatColor = c(255, 225, 120) },
		Lines = {
			"You have climbed higher than anyone in an age. Welcome to the top of the sky.",
			"Every star above was once a dream someone made down below.",
			"When you are ready, Sky Ascension will let you begin again - stronger, wiser, brighter.",
		},
	},
	elder_holly = {
		Name = "Elder Holly", Role = "Festival Host", World = "frostlight",
		Appearance = { Skin = c(240, 210, 190), Shirt = c(200, 40, 50), Pants = c(40, 110, 60), Hat = "Beanie", HatColor = c(230, 50, 60), Beard = c(255, 255, 255) },
		Lines = {
			"Happy Frostlight! Welcome to the festival, dear!",
			"Collect Frostlight Ornaments all around the village. Together we'll light the Great Tree!",
			"Visit my festival shop - everything you earn here stays with you forever.",
		},
	},
}

return Npcs
