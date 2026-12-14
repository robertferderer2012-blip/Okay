--[[
	Creatures
	Every creature is discovered through play - never through paid random rolls.
	Each entry says exactly how it is found (Spawn + Hint), what it likes to be
	offered to befriend it (Offering), and how it helps (Trait).

	Spawn.Type
		Always  : roams the main islands
		Day/Night: only appears during that part of the day cycle
		Timed   : appears for Duration seconds every Every seconds (shown in the Atlas)
		Cave    : lives inside the world's hidden cave
		Secret  : lives on the world's secret island (optional Condition = Day/Night)
		Vault   : lives inside the world's puzzle vault (solve the puzzle first)
		Hidden  : waits on the hidden paths (Shadow Sight helps)

	Trait.Type
		Yield      : +Value harvest yield (Target = resource id, "world:<id>" or "all")
		Coins      : +Value coins from selling and rewards
		XP         : +Value experience
		Speed      : +Value walk speed (studs/s)
		Luck       : +Value chance of a lucky double harvest
		Production : +Value island generator output
		Gather     : brings Value x Target resource every 30 seconds while equipped
		Cooldown   : -Value node regrow time
		Explorer   : senses undiscovered chests/artifacts within Value studs

	Archetype -> procedural model (Shared/Models/CreatureModels)
	Anim      -> Hop, Bob, Flap, Wiggle, Swim, Spin
	Effect    -> Sparkle, Glow, Fire, Smoke, Snow, Stars, Shadow, Rainbow, Aurora, Leaves, Clouds
]]

local function c(r, g, b)
	return Color3.fromRGB(r, g, b)
end

local Creatures = {
	-- GREEN CLOUD ISLAND -----------------------------------------------------------------------------------
	{ Id = "fluffkin", Name = "Fluffkin", World = "green", Rarity = "Common", Archetype = "Puff", Colors = { c(250, 250, 255), c(255, 190, 210), c(60, 60, 80) }, Anim = "Hop",
		Trait = { Type = "Yield", Target = "cloud_cotton", Value = 0.10 }, Offering = { Resource = "sky_berry", Amount = 5 }, Spawn = { Type = "Always", Count = 4 },
		Hint = "Bounces happily across the meadows.", Lore = "Made of the same fluff as the clouds below. Loves berries." },
	{ Id = "berrybun", Name = "Berrybun", World = "green", Rarity = "Common", Archetype = "Bunny", Colors = { c(150, 130, 255), c(240, 230, 255), c(255, 120, 170) }, Anim = "Hop",
		Trait = { Type = "Yield", Target = "sky_berry", Value = 0.10 }, Offering = { Resource = "cloud_cotton", Amount = 6 }, Spawn = { Type = "Always", Count = 3 },
		Hint = "Hops between the berry bushes.", Lore = "Its fur is stained purple from eating too many Sky Berries." },
	{ Id = "twiglet", Name = "Twiglet", World = "green", Rarity = "Uncommon", Archetype = "Golem", Colors = { c(140, 96, 60), c(110, 190, 80), c(255, 230, 120) }, Anim = "Wiggle",
		Trait = { Type = "Gather", Target = "skywood", Value = 2 }, Offering = { Resource = "sky_berry", Amount = 15 }, Spawn = { Type = "Always", Count = 2 },
		Hint = "Looks like a little tree stump... until it waves.", Lore = "Twiglets collect fallen branches and bring them home." },
	{ Id = "breezy_finch", Name = "Breezy Finch", World = "green", Rarity = "Rare", Archetype = "Bird", Colors = { c(110, 190, 255), c(255, 220, 90), c(255, 150, 60) }, Anim = "Flap", Effect = "Sparkle",
		Trait = { Type = "Speed", Value = 2 }, Offering = { Resource = "skywood", Amount = 20 }, Spawn = { Type = "Day", Count = 2 },
		Hint = "Only sings while the sun is up.", Lore = "Rides the warm daytime winds between islands." },
	{ Id = "glowmoth", Name = "Glowmoth", World = "green", Rarity = "Epic", Archetype = "Moth", Colors = { c(170, 255, 170), c(240, 255, 220), c(90, 200, 120) }, Anim = "Flap", Effect = "Glow",
		Trait = { Type = "Luck", Value = 0.04 }, Offering = { Resource = "sunpetal", Amount = 3 }, Spawn = { Type = "Night", Count = 2 },
		Hint = "Lights up the meadows at night.", Lore = "Glowmoths are drawn to Sunpetals, which store sunlight." },
	{ Id = "meadow_drake", Name = "Meadow Drake", World = "green", Rarity = "Legendary", Archetype = "Dragon", Colors = { c(90, 200, 110), c(255, 230, 140), c(255, 255, 255) }, Anim = "Flap", Effect = "Leaves",
		Trait = { Type = "Yield", Target = "world:green", Value = 0.25 }, Offering = { Resource = "sunpetal", Amount = 8 }, Spawn = { Type = "Cave" },
		Hint = "Sleeps behind falling water.", Lore = "The guardian of Green Cloud Island. Shy, but loyal forever." },
	{ Id = "sky_whale_calf", Name = "Sky Whale Calf", World = "green", Rarity = "Mythic", Archetype = "Whale", Colors = { c(150, 205, 255), c(240, 250, 255), c(70, 120, 200) }, Anim = "Bob", Effect = "Clouds", Size = 1.3,
		Trait = { Type = "Production", Value = 0.20 }, Offering = { Resource = "skywood", Amount = 60 }, Spawn = { Type = "Vault" },
		Hint = "Waits behind the Runestone Circle's sealed door.", Lore = "Its mother is said to carry entire islands on her back." },
	{ Id = "grove_spirit", Name = "Grove Spirit", World = "green", Rarity = "Secret", Archetype = "Wisp", Colors = { c(140, 255, 160), c(230, 255, 230), c(40, 120, 60) }, Anim = "Spin", Effect = "Leaves",
		Trait = { Type = "XP", Value = 0.20 }, Offering = { Resource = "sunpetal", Amount = 12 }, Spawn = { Type = "Secret", Condition = "Night" },
		Hint = "???  Some say a grove nobody can find glows at night.", Lore = "The very first spirit of the sky. It remembers when the islands were seeds." },

	-- CRYSTAL KINGDOM --------------------------------------------------------------------------------------
	{ Id = "shardling", Name = "Shardling", World = "crystal", Rarity = "Common", Archetype = "Golem", Colors = { c(140, 210, 255), c(220, 240, 255), c(60, 90, 160) }, Anim = "Wiggle",
		Trait = { Type = "Yield", Target = "crystal_shard", Value = 0.10 }, Offering = { Resource = "cloud_cotton", Amount = 20 }, Spawn = { Type = "Always", Count = 4 },
		Hint = "Clinks softly when it walks.", Lore = "Tiny crystal golems that love soft things like Cloud Cotton." },
	{ Id = "prism_pup", Name = "Prism Pup", World = "crystal", Rarity = "Common", Archetype = "Fox", Colors = { c(255, 180, 230), c(255, 240, 250), c(180, 120, 255) }, Anim = "Hop",
		Trait = { Type = "Yield", Target = "prism_dust", Value = 0.10 }, Offering = { Resource = "skywood", Amount = 15 }, Spawn = { Type = "Always", Count = 3 },
		Hint = "Leaves a trail of glitter.", Lore = "Prism Pups roll in Prism Dust to keep their coats shiny." },
	{ Id = "gemback", Name = "Gemback Tortoise", World = "crystal", Rarity = "Uncommon", Archetype = "Turtle", Colors = { c(150, 90, 230), c(170, 140, 110), c(220, 200, 255) }, Anim = "Bob",
		Trait = { Type = "Gather", Target = "amethyst", Value = 1 }, Offering = { Resource = "crystal_shard", Amount = 15 }, Spawn = { Type = "Always", Count = 2 },
		Hint = "Its shell grows real amethyst.", Lore = "Gembacks shed a crystal from their shell every so often." },
	{ Id = "echo_bat", Name = "Echo Bat", World = "crystal", Rarity = "Rare", Archetype = "Bird", Colors = { c(90, 70, 140), c(200, 170, 255), c(255, 120, 220) }, Anim = "Flap", Effect = "Sparkle",
		Trait = { Type = "Explorer", Value = 120 }, Offering = { Resource = "prism_dust", Amount = 20 }, Spawn = { Type = "Night", Count = 2 },
		Hint = "Hunts with echoes after dark.", Lore = "Its echoes reveal hidden treasure through solid crystal." },
	{ Id = "lumen_jelly", Name = "Lumen Jelly", World = "crystal", Rarity = "Epic", Archetype = "Jelly", Colors = { c(255, 170, 230), c(255, 230, 250), c(160, 240, 255) }, Anim = "Bob", Effect = "Glow",
		Trait = { Type = "Coins", Value = 0.08 }, Offering = { Resource = "amethyst", Amount = 15 }, Spawn = { Type = "Timed", Count = 1, Every = 480, Duration = 180 },
		Hint = "Drifts in for 3 minutes every 8 minutes.", Lore = "Lumen Jellies glow brighter when someone nearby is happy." },
	{ Id = "crystal_stag", Name = "Crystal Stag", World = "crystal", Rarity = "Legendary", Archetype = "Deer", Colors = { c(240, 240, 255), c(140, 220, 255), c(255, 255, 255) }, Anim = "Hop", Effect = "Sparkle",
		Trait = { Type = "Yield", Target = "world:crystal", Value = 0.25 }, Offering = { Resource = "starlight_gem", Amount = 4 }, Spawn = { Type = "Cave" },
		Hint = "Guards the heart of the great geode.", Lore = "Its antlers are a single flawless crystal." },
	{ Id = "prismatic_serpent", Name = "Prismatic Serpent", World = "crystal", Rarity = "Mythic", Archetype = "Serpent", Colors = { c(255, 120, 200), c(120, 220, 255), c(255, 255, 150) }, Anim = "Swim", Effect = "Rainbow",
		Trait = { Type = "Luck", Value = 0.08 }, Offering = { Resource = "starlight_gem", Amount = 8 }, Spawn = { Type = "Vault" },
		Hint = "Sleeps in the vault of the Resonance Choir.", Lore = "Light bends around it. Nobody has seen its true color." },
	{ Id = "echo_of_lumina", Name = "Echo of Lumina", World = "crystal", Rarity = "Secret", Archetype = "Wisp", Colors = { c(240, 230, 255), c(255, 255, 255), c(170, 140, 255) }, Anim = "Spin", Effect = "Stars",
		Trait = { Type = "Coins", Value = 0.15 }, Offering = { Resource = "amethyst", Amount = 60 }, Spawn = { Type = "Secret" },
		Hint = "???  A voice echoes from a hall that is not on any map.", Lore = "A memory of the Crystal Queen from a thousand years ago." },

	-- FROZEN SKY -------------------------------------------------------------------------------------------
	{ Id = "snowpuff", Name = "Snowpuff", World = "frozen", Rarity = "Common", Archetype = "Puff", Colors = { c(245, 250, 255), c(170, 220, 255), c(50, 70, 110) }, Anim = "Hop", Effect = "Snow",
		Trait = { Type = "Yield", Target = "frost_ice", Value = 0.10 }, Offering = { Resource = "crystal_shard", Amount = 10 }, Spawn = { Type = "Always", Count = 4 },
		Hint = "Rolls around in the snow.", Lore = "If you squeeze it, it makes a perfect snowball." },
	{ Id = "pengling", Name = "Pengling", World = "frozen", Rarity = "Common", Archetype = "Owl", Colors = { c(40, 50, 70), c(250, 250, 255), c(255, 170, 60) }, Anim = "Wiggle",
		Trait = { Type = "Yield", Target = "snowflower", Value = 0.10 }, Offering = { Resource = "prism_dust", Amount = 10 }, Spawn = { Type = "Always", Count = 3 },
		Hint = "Waddles near the frozen lakes.", Lore = "Penglings slide across the ice lakes on their bellies." },
	{ Id = "frost_fox", Name = "Frost Fox", World = "frozen", Rarity = "Uncommon", Archetype = "Fox", Colors = { c(235, 245, 255), c(150, 210, 255), c(80, 110, 160) }, Anim = "Hop",
		Trait = { Type = "Speed", Value = 2 }, Offering = { Resource = "frost_ice", Amount = 15 }, Spawn = { Type = "Always", Count = 2 },
		Hint = "Fast and curious.", Lore = "Frost Foxes can outrun a blizzard." },
	{ Id = "glacier_turtle", Name = "Glacier Turtle", World = "frozen", Rarity = "Rare", Archetype = "Turtle", Colors = { c(170, 230, 255), c(110, 150, 190), c(240, 250, 255) }, Anim = "Bob", Effect = "Snow",
		Trait = { Type = "Gather", Target = "glacier_pearl", Value = 1 }, Offering = { Resource = "snowflower", Amount = 25 }, Spawn = { Type = "Day", Count = 2 },
		Hint = "Sunbathes on the ice during the day.", Lore = "Pearls form slowly inside its frozen shell." },
	{ Id = "aurora_owl", Name = "Aurora Owl", World = "frozen", Rarity = "Epic", Archetype = "Owl", Colors = { c(110, 255, 190), c(170, 120, 255), c(240, 255, 250) }, Anim = "Flap", Effect = "Aurora",
		Trait = { Type = "Explorer", Value = 150 }, Offering = { Resource = "glacier_pearl", Amount = 12 }, Spawn = { Type = "Night", Count = 2 },
		Hint = "Watches the northern lights at night.", Lore = "Its eyes see through snow, ice and stone." },
	{ Id = "yeti_cub", Name = "Yeti Cub", World = "frozen", Rarity = "Legendary", Archetype = "Golem", Colors = { c(245, 248, 255), c(150, 190, 230), c(80, 90, 120) }, Anim = "Wiggle", Effect = "Snow", Size = 1.2,
		Trait = { Type = "Yield", Target = "world:frozen", Value = 0.25 }, Offering = { Resource = "aurora_shard", Amount = 4 }, Spawn = { Type = "Cave" },
		Hint = "Naps deep in the Frost Cavern.", Lore = "Frostbeard has been looking after it for years." },
	{ Id = "borealis_dragon", Name = "Borealis Dragon", World = "frozen", Rarity = "Mythic", Archetype = "Dragon", Colors = { c(160, 230, 255), c(110, 255, 200), c(255, 255, 255) }, Anim = "Flap", Effect = "Aurora",
		Trait = { Type = "XP", Value = 0.15 }, Offering = { Resource = "aurora_shard", Amount = 8 }, Spawn = { Type = "Vault" },
		Hint = "Sealed behind the Glacier Seals.", Lore = "When it breathes, the sky turns green and violet." },
	{ Id = "frozen_heart", Name = "Frozen Heart", World = "frozen", Rarity = "Secret", Archetype = "Wisp", Colors = { c(200, 240, 255), c(255, 255, 255), c(90, 160, 255) }, Anim = "Spin", Effect = "Snow",
		Trait = { Type = "Production", Value = 0.30 }, Offering = { Resource = "glacier_pearl", Amount = 50 }, Spawn = { Type = "Secret", Condition = "Night" },
		Hint = "???  The glacier sleeps, but something beats inside it at night.", Lore = "The heart of winter itself." },

	-- LAVA DIMENSION ---------------------------------------------------------------------------------------
	{ Id = "emberling", Name = "Emberling", World = "lava", Rarity = "Common", Archetype = "Slime", Colors = { c(255, 120, 40), c(255, 220, 90), c(60, 20, 10) }, Anim = "Hop", Effect = "Fire",
		Trait = { Type = "Yield", Target = "magma_ore", Value = 0.10 }, Offering = { Resource = "frost_ice", Amount = 12 }, Spawn = { Type = "Always", Count = 4 },
		Hint = "A bouncing blob of warm magma.", Lore = "Emberlings love ice. They hiss happily when they eat it." },
	{ Id = "coal_crab", Name = "Coal Crab", World = "lava", Rarity = "Common", Archetype = "Turtle", Colors = { c(50, 45, 50), c(255, 100, 40), c(255, 200, 80) }, Anim = "Wiggle",
		Trait = { Type = "Yield", Target = "ember_coal", Value = 0.10 }, Offering = { Resource = "snowflower", Amount = 10 }, Spawn = { Type = "Always", Count = 3 },
		Hint = "Scuttles sideways around coal piles.", Lore = "Its shell is made of compressed coal." },
	{ Id = "cinder_cat", Name = "Cinder Cat", World = "lava", Rarity = "Uncommon", Archetype = "Cat", Colors = { c(150, 40, 30), c(255, 150, 60), c(255, 230, 120) }, Anim = "Hop", Effect = "Fire",
		Trait = { Type = "Coins", Value = 0.05 }, Offering = { Resource = "magma_ore", Amount = 15 }, Spawn = { Type = "Always", Count = 2 },
		Hint = "Naps on warm rocks.", Lore = "Cinder Cats bring luck to traders - or so the traders say." },
	{ Id = "magma_salamander", Name = "Magma Salamander", World = "lava", Rarity = "Rare", Archetype = "Serpent", Colors = { c(255, 110, 30), c(255, 210, 60), c(80, 20, 10) }, Anim = "Swim", Effect = "Fire",
		Trait = { Type = "Gather", Target = "obsidian", Value = 1 }, Offering = { Resource = "ember_coal", Amount = 25 }, Spawn = { Type = "Day", Count = 2 },
		Hint = "Swims through lava rivers by day.", Lore = "Lava cools into obsidian wherever it sleeps." },
	{ Id = "ash_raven", Name = "Ash Raven", World = "lava", Rarity = "Epic", Archetype = "Bird", Colors = { c(60, 55, 60), c(140, 130, 135), c(255, 90, 40) }, Anim = "Flap", Effect = "Smoke",
		Trait = { Type = "Cooldown", Value = 0.08 }, Offering = { Resource = "obsidian", Amount = 15 }, Spawn = { Type = "Timed", Count = 1, Every = 600, Duration = 180 },
		Hint = "Circles the volcano for 3 minutes every 10 minutes.", Lore = "Where ash ravens fly, new ore grows faster." },
	{ Id = "phoenix_chick", Name = "Phoenix Chick", World = "lava", Rarity = "Legendary", Archetype = "Bird", Colors = { c(255, 200, 60), c(255, 90, 40), c(255, 255, 200) }, Anim = "Flap", Effect = "Fire",
		Trait = { Type = "Yield", Target = "world:lava", Value = 0.25 }, Offering = { Resource = "phoenix_ember", Amount = 4 }, Spawn = { Type = "Cave" },
		Hint = "Hatched in the heart of the forge.", Lore = "One day it will become a great Phoenix." },
	{ Id = "volcano_titan", Name = "Volcano Titan", World = "lava", Rarity = "Mythic", Archetype = "Golem", Colors = { c(40, 32, 40), c(255, 100, 30), c(255, 220, 90) }, Anim = "Wiggle", Effect = "Fire", Size = 1.3,
		Trait = { Type = "Production", Value = 0.25 }, Offering = { Resource = "phoenix_ember", Amount = 8 }, Spawn = { Type = "Vault" },
		Hint = "Slumbers behind the Brazier Ritual door.", Lore = "Ancient forges were built inside titans like this one." },
	{ Id = "eternal_flame", Name = "Eternal Flame", World = "lava", Rarity = "Secret", Archetype = "Wisp", Colors = { c(255, 170, 60), c(255, 255, 200), c(255, 60, 30) }, Anim = "Spin", Effect = "Fire",
		Trait = { Type = "Luck", Value = 0.12 }, Offering = { Resource = "obsidian", Amount = 60 }, Spawn = { Type = "Secret" },
		Hint = "???  The Phoenix left something burning in its nest.", Lore = "It has been burning since the first sunrise." },

	-- RAINBOW PARADISE -------------------------------------------------------------------------------------
	{ Id = "gumdrop", Name = "Gumdrop", World = "rainbow", Rarity = "Common", Archetype = "Slime", Colors = { c(255, 140, 190), c(255, 230, 240), c(120, 40, 80) }, Anim = "Hop",
		Trait = { Type = "Yield", Target = "rainbow_petal", Value = 0.10 }, Offering = { Resource = "magma_ore", Amount = 10 }, Spawn = { Type = "Always", Count = 4 },
		Hint = "Squishy and sweet.", Lore = "Gumdrops are 100% sugar and 0% worries." },
	{ Id = "sprinkle_bunny", Name = "Sprinkle Bunny", World = "rainbow", Rarity = "Common", Archetype = "Bunny", Colors = { c(255, 240, 200), c(160, 230, 255), c(255, 150, 200) }, Anim = "Hop",
		Trait = { Type = "Yield", Target = "sugar_cloud", Value = 0.10 }, Offering = { Resource = "ember_coal", Amount = 10 }, Spawn = { Type = "Always", Count = 3 },
		Hint = "Covered in colorful sprinkles.", Lore = "Each sprinkle is a tiny rainbow." },
	{ Id = "lollipup", Name = "Lollipup", World = "rainbow", Rarity = "Uncommon", Archetype = "Fox", Colors = { c(255, 200, 120), c(255, 120, 160), c(130, 220, 255) }, Anim = "Hop",
		Trait = { Type = "XP", Value = 0.06 }, Offering = { Resource = "rainbow_petal", Amount = 15 }, Spawn = { Type = "Always", Count = 2 },
		Hint = "Wags a swirly tail.", Lore = "Lollipups learn tricks surprisingly fast." },
	{ Id = "bubble_whale", Name = "Bubble Whale", World = "rainbow", Rarity = "Rare", Archetype = "Whale", Colors = { c(180, 220, 255), c(255, 200, 240), c(120, 140, 220) }, Anim = "Bob",
		Trait = { Type = "Gather", Target = "prism_fruit", Value = 1 }, Offering = { Resource = "sugar_cloud", Amount = 25 }, Spawn = { Type = "Day", Count = 2 },
		Hint = "Blows bubbles in the daylight.", Lore = "Its bubbles sometimes carry fruit back from far away." },
	{ Id = "candy_moth", Name = "Candy Moth", World = "rainbow", Rarity = "Epic", Archetype = "Moth", Colors = { c(255, 130, 200), c(130, 230, 255), c(255, 240, 130) }, Anim = "Flap", Effect = "Rainbow",
		Trait = { Type = "Coins", Value = 0.10 }, Offering = { Resource = "prism_fruit", Amount = 15 }, Spawn = { Type = "Night", Count = 2 },
		Hint = "Its wings shimmer at night.", Lore = "Candy Moths are attracted to anything shiny - especially coins." },
	{ Id = "unicorn_foal", Name = "Unicorn Foal", World = "rainbow", Rarity = "Legendary", Archetype = "Deer", Colors = { c(255, 255, 255), c(255, 180, 230), c(255, 220, 120) }, Anim = "Hop", Effect = "Rainbow",
		Trait = { Type = "Yield", Target = "world:rainbow", Value = 0.25 }, Offering = { Resource = "wishstone", Amount = 4 }, Spawn = { Type = "Cave" },
		Hint = "Hides in the Sugar Grotto.", Lore = "Where it walks, flowers bloom in every color." },
	{ Id = "rainbow_dragon", Name = "Rainbow Dragon", World = "rainbow", Rarity = "Mythic", Archetype = "Dragon", Colors = { c(255, 120, 160), c(120, 200, 255), c(255, 240, 120) }, Anim = "Flap", Effect = "Rainbow",
		Trait = { Type = "Coins", Value = 0.20 }, Offering = { Resource = "wishstone", Amount = 8 }, Spawn = { Type = "Vault" },
		Hint = "Locked within the Chromatic Pillars' vault.", Lore = "Every rainbow in the sky was once one of its scales." },
	{ Id = "wish_spirit", Name = "Wish Spirit", World = "rainbow", Rarity = "Secret", Archetype = "Wisp", Colors = { c(255, 255, 255), c(255, 220, 250), c(200, 170, 255) }, Anim = "Spin", Effect = "Stars",
		Trait = { Type = "XP", Value = 0.25 }, Offering = { Resource = "prism_fruit", Amount = 60 }, Spawn = { Type = "Secret", Condition = "Day" },
		Hint = "???  At the end of the rainbow, in broad daylight...", Lore = "It grants exactly one wish - to anyone who never asks for one." },

	-- ANCIENT SKY RUINS ------------------------------------------------------------------------------------
	{ Id = "pebble_golem", Name = "Pebble Golem", World = "ruins", Rarity = "Common", Archetype = "Golem", Colors = { c(200, 190, 160), c(150, 140, 120), c(120, 220, 255) }, Anim = "Wiggle",
		Trait = { Type = "Yield", Target = "ancient_stone", Value = 0.10 }, Offering = { Resource = "rainbow_petal", Amount = 10 }, Spawn = { Type = "Always", Count = 4 },
		Hint = "Stacks stones when nobody is looking.", Lore = "Built by the sky people to carry building stones." },
	{ Id = "scroll_mouse", Name = "Scroll Mouse", World = "ruins", Rarity = "Common", Archetype = "Bunny", Colors = { c(210, 180, 140), c(250, 235, 210), c(120, 80, 60) }, Anim = "Hop",
		Trait = { Type = "Yield", Target = "relic_fragment", Value = 0.10 }, Offering = { Resource = "sugar_cloud", Amount = 10 }, Spawn = { Type = "Always", Count = 3 },
		Hint = "Nibbles on old scrolls.", Lore = "It has read every book in the ruins. Twice." },
	{ Id = "temple_cat", Name = "Temple Cat", World = "ruins", Rarity = "Uncommon", Archetype = "Cat", Colors = { c(40, 40, 50), c(255, 200, 70), c(80, 200, 255) }, Anim = "Hop",
		Trait = { Type = "Luck", Value = 0.04 }, Offering = { Resource = "ancient_stone", Amount = 15 }, Spawn = { Type = "Always", Count = 2 },
		Hint = "Sits perfectly still on old steps.", Lore = "Once worshipped as a guardian of good fortune." },
	{ Id = "sky_scarab", Name = "Sky Scarab", World = "ruins", Rarity = "Rare", Archetype = "Turtle", Colors = { c(255, 200, 60), c(60, 140, 120), c(255, 240, 180) }, Anim = "Bob", Effect = "Sparkle",
		Trait = { Type = "Gather", Target = "sky_gold", Value = 1 }, Offering = { Resource = "relic_fragment", Amount = 25 }, Spawn = { Type = "Day", Count = 2 },
		Hint = "Rolls golden dust in the sunlight.", Lore = "Scarabs polish Sky Gold until it shines." },
	{ Id = "guardian_owl", Name = "Guardian Owl", World = "ruins", Rarity = "Epic", Archetype = "Owl", Colors = { c(180, 170, 150), c(120, 110, 100), c(120, 220, 255) }, Anim = "Flap", Effect = "Glow",
		Trait = { Type = "Explorer", Value = 180 }, Offering = { Resource = "sky_gold", Amount = 15 }, Spawn = { Type = "Night", Count = 2 },
		Hint = "A statue... that blinks at night.", Lore = "It still guards secrets for masters long gone." },
	{ Id = "sphinx_kitten", Name = "Sphinx Kitten", World = "ruins", Rarity = "Legendary", Archetype = "Cat", Colors = { c(240, 200, 120), c(60, 120, 200), c(255, 240, 200) }, Anim = "Hop", Effect = "Sparkle",
		Trait = { Type = "Yield", Target = "world:ruins", Value = 0.25 }, Offering = { Resource = "sun_tablet", Amount = 4 }, Spawn = { Type = "Cave" },
		Hint = "Asks riddles in the Tomb of the Builders.", Lore = "The answer to its riddle is always 'friendship'." },
	{ Id = "ancient_colossus", Name = "Ancient Colossus", World = "ruins", Rarity = "Mythic", Archetype = "Golem", Colors = { c(170, 160, 140), c(110, 100, 90), c(90, 230, 255) }, Anim = "Wiggle", Effect = "Glow", Size = 1.3,
		Trait = { Type = "XP", Value = 0.20 }, Offering = { Resource = "sun_tablet", Amount = 8 }, Spawn = { Type = "Vault" },
		Hint = "Rests behind the Seal of the Four Winds.", Lore = "The last guardian built by the sky people." },
	{ Id = "last_librarian", Name = "Last Librarian", World = "ruins", Rarity = "Secret", Archetype = "Wisp", Colors = { c(255, 230, 150), c(255, 255, 230), c(200, 150, 60) }, Anim = "Spin", Effect = "Stars",
		Trait = { Type = "Production", Value = 0.35 }, Offering = { Resource = "sky_gold", Amount = 60 }, Spawn = { Type = "Secret" },
		Hint = "???  Someone still keeps the last library tidy.", Lore = "It remembers every blueprint the sky people ever drew." },

	-- SHADOW DIMENSION -------------------------------------------------------------------------------------
	{ Id = "shade_puff", Name = "Shade Puff", World = "shadow", Rarity = "Common", Archetype = "Puff", Colors = { c(80, 60, 120), c(160, 120, 255), c(255, 255, 255) }, Anim = "Hop", Effect = "Shadow",
		Trait = { Type = "Yield", Target = "shadow_essence", Value = 0.10 }, Offering = { Resource = "ancient_stone", Amount = 10 }, Spawn = { Type = "Always", Count = 4 },
		Hint = "A tiny puff of living shadow.", Lore = "Shade Puffs are scared of the dark. Ironically." },
	{ Id = "gloom_bat", Name = "Gloom Bat", World = "shadow", Rarity = "Common", Archetype = "Bird", Colors = { c(50, 40, 70), c(120, 90, 180), c(255, 80, 120) }, Anim = "Flap",
		Trait = { Type = "Yield", Target = "void_crystal", Value = 0.10 }, Offering = { Resource = "relic_fragment", Amount = 10 }, Spawn = { Type = "Always", Count = 3 },
		Hint = "Hangs from the shadow spires.", Lore = "Gloom Bats hum lullabies to void crystals." },
	{ Id = "lantern_wisp", Name = "Lantern Wisp", World = "shadow", Rarity = "Uncommon", Archetype = "Wisp", Colors = { c(190, 140, 255), c(255, 240, 200), c(90, 50, 150) }, Anim = "Bob", Effect = "Glow",
		Trait = { Type = "Explorer", Value = 140 }, Offering = { Resource = "shadow_essence", Amount = 15 }, Spawn = { Type = "Always", Count = 2 },
		Hint = "Floats near the lanterns.", Lore = "It lights the way for lost travelers." },
	{ Id = "void_jelly", Name = "Void Jelly", World = "shadow", Rarity = "Rare", Archetype = "Jelly", Colors = { c(60, 30, 100), c(170, 90, 255), c(20, 10, 30) }, Anim = "Bob", Effect = "Shadow",
		Trait = { Type = "Gather", Target = "moonstone", Value = 1 }, Offering = { Resource = "void_crystal", Amount = 25 }, Spawn = { Type = "Night", Count = 2 },
		Hint = "Only visible in the deepest night.", Lore = "Moonstones form where its tentacles touch." },
	{ Id = "nightmare_fox", Name = "Nightmare Fox", World = "shadow", Rarity = "Epic", Archetype = "Fox", Colors = { c(30, 25, 40), c(150, 70, 255), c(255, 60, 120) }, Anim = "Hop", Effect = "Shadow",
		Trait = { Type = "Speed", Value = 4 }, Offering = { Resource = "moonstone", Amount = 15 }, Spawn = { Type = "Hidden", Count = 1 },
		Hint = "Waits at the end of a path nobody can see.", Lore = "It only trusts those who walk the invisible roads." },
	{ Id = "eclipse_wyrm", Name = "Eclipse Wyrm", World = "shadow", Rarity = "Legendary", Archetype = "Serpent", Colors = { c(20, 15, 30), c(255, 200, 80), c(120, 60, 200) }, Anim = "Swim", Effect = "Shadow",
		Trait = { Type = "Yield", Target = "world:shadow", Value = 0.25 }, Offering = { Resource = "eclipse_pearl", Amount = 4 }, Spawn = { Type = "Cave" },
		Hint = "Coiled inside the Nightmare Burrow.", Lore = "It swallowed the sun once. It apologized." },
	{ Id = "umbral_dragon", Name = "Umbral Dragon", World = "shadow", Rarity = "Mythic", Archetype = "Dragon", Colors = { c(30, 20, 50), c(140, 60, 255), c(255, 80, 160) }, Anim = "Flap", Effect = "Shadow",
		Trait = { Type = "Luck", Value = 0.12 }, Offering = { Resource = "eclipse_pearl", Amount = 8 }, Spawn = { Type = "Vault" },
		Hint = "Hidden in the vault of the Lantern Vigil.", Lore = "Its wings are made of starless night." },
	{ Id = "the_watcher", Name = "The Watcher", World = "shadow", Rarity = "Secret", Archetype = "Wisp", Colors = { c(255, 255, 255), c(20, 10, 30), c(255, 60, 90) }, Anim = "Spin", Effect = "Shadow", Size = 1.4,
		Trait = { Type = "Coins", Value = 0.25 }, Offering = { Resource = "moonstone", Amount = 60 }, Spawn = { Type = "Secret", Condition = "Night" },
		Hint = "???  It has been watching you this whole time.", Lore = "Nobody knows what it watches for. It knows." },

	-- CELESTIAL KINGDOM ------------------------------------------------------------------------------------
	{ Id = "star_puff", Name = "Star Puff", World = "celestial", Rarity = "Common", Archetype = "Puff", Colors = { c(255, 245, 200), c(255, 210, 100), c(90, 70, 40) }, Anim = "Hop", Effect = "Stars",
		Trait = { Type = "Yield", Target = "star_fragment", Value = 0.10 }, Offering = { Resource = "shadow_essence", Amount = 10 }, Spawn = { Type = "Always", Count = 4 },
		Hint = "Twinkles as it bounces.", Lore = "Fell from the sky as a falling star - and liked it here." },
	{ Id = "comet_finch", Name = "Comet Finch", World = "celestial", Rarity = "Common", Archetype = "Bird", Colors = { c(240, 245, 255), c(120, 180, 255), c(255, 220, 120) }, Anim = "Flap", Effect = "Sparkle",
		Trait = { Type = "Yield", Target = "celestial_silk", Value = 0.10 }, Offering = { Resource = "void_crystal", Amount = 10 }, Spawn = { Type = "Always", Count = 3 },
		Hint = "Leaves a sparkling trail.", Lore = "Comet Finches weave nests out of Celestial Silk." },
	{ Id = "halo_bunny", Name = "Halo Bunny", World = "celestial", Rarity = "Uncommon", Archetype = "Bunny", Colors = { c(255, 255, 255), c(255, 220, 120), c(255, 190, 210) }, Anim = "Hop", Effect = "Glow",
		Trait = { Type = "XP", Value = 0.08 }, Offering = { Resource = "star_fragment", Amount = 15 }, Spawn = { Type = "Always", Count = 2 },
		Hint = "Wears a tiny golden halo.", Lore = "Its halo glows brighter when you learn something new." },
	{ Id = "nebula_jelly", Name = "Nebula Jelly", World = "celestial", Rarity = "Rare", Archetype = "Jelly", Colors = { c(120, 90, 255), c(255, 140, 220), c(150, 220, 255) }, Anim = "Bob", Effect = "Stars",
		Trait = { Type = "Gather", Target = "aether_core", Value = 1 }, Offering = { Resource = "celestial_silk", Amount = 25 }, Spawn = { Type = "Night", Count = 2 },
		Hint = "Drifts among the stars at night.", Lore = "A tiny galaxy swirls inside its bell." },
	{ Id = "astral_stag", Name = "Astral Stag", World = "celestial", Rarity = "Epic", Archetype = "Deer", Colors = { c(250, 250, 255), c(255, 215, 120), c(150, 200, 255) }, Anim = "Hop", Effect = "Stars",
		Trait = { Type = "Production", Value = 0.15 }, Offering = { Resource = "aether_core", Amount = 15 }, Spawn = { Type = "Timed", Count = 1, Every = 600, Duration = 200 },
		Hint = "Gallops across the sky every 10 minutes.", Lore = "Its hoofprints become new stars." },
	{ Id = "seraph_owl", Name = "Seraph Owl", World = "celestial", Rarity = "Legendary", Archetype = "Owl", Colors = { c(255, 250, 235), c(255, 210, 90), c(150, 200, 255) }, Anim = "Flap", Effect = "Stars",
		Trait = { Type = "Yield", Target = "world:celestial", Value = 0.25 }, Offering = { Resource = "nova_heart", Amount = 4 }, Spawn = { Type = "Cave" },
		Hint = "Keeps watch inside the Astral Vault.", Lore = "Messenger of the Celestial court." },
	{ Id = "cosmic_whale", Name = "Cosmic Whale", World = "celestial", Rarity = "Mythic", Archetype = "Whale", Colors = { c(40, 50, 120), c(150, 120, 255), c(255, 240, 200) }, Anim = "Bob", Effect = "Stars", Size = 1.5,
		Trait = { Type = "Yield", Target = "all", Value = 0.15 }, Offering = { Resource = "nova_heart", Amount = 8 }, Spawn = { Type = "Vault" },
		Hint = "Beyond the Constellation Lock.", Lore = "The mother of all sky whales. Galaxies drift in her wake." },
	{ Id = "first_star", Name = "First Star", World = "celestial", Rarity = "Secret", Archetype = "Wisp", Colors = { c(255, 255, 240), c(255, 230, 150), c(255, 255, 255) }, Anim = "Spin", Effect = "Stars", Size = 1.2,
		Trait = { Type = "XP", Value = 0.40 }, Offering = { Resource = "aether_core", Amount = 80 }, Spawn = { Type = "Secret", Condition = "Night" },
		Hint = "???  The quietest star shines only at night.", Lore = "Every wish ever made was first made upon it." },

	-- FROSTLIGHT FESTIVAL (seasonal; collectable again every year) ----------------------------------------
	{ Id = "snow_sprite", Name = "Snow Sprite", World = "frostlight", Event = "frostlight", Rarity = "Rare", Archetype = "Wisp", Colors = { c(220, 240, 255), c(255, 255, 255), c(120, 180, 255) }, Anim = "Bob", Effect = "Snow",
		Trait = { Type = "Gather", Target = "frostlight_ornament", Value = 1 }, Offering = { Resource = "frostlight_ornament", Amount = 10 }, Spawn = { Type = "Always", Count = 2 },
		Hint = "Dances in the festival snow.", Lore = "Snow Sprites hang ornaments on every tree they find." },
	{ Id = "jingle_puff", Name = "Jingle Puff", World = "frostlight", Event = "frostlight", Rarity = "Epic", Archetype = "Puff", Colors = { c(230, 50, 60), c(255, 255, 255), c(60, 160, 80) }, Anim = "Hop", Effect = "Snow",
		Trait = { Type = "Coins", Value = 0.10 }, Offering = { Resource = "frostlight_ornament", Amount = 25 }, Spawn = { Type = "Always", Count = 3 },
		Hint = "Jingles around Frostlight Village.", Lore = "It wears a little bell and refuses to take it off." },
	{ Id = "aurora_reindeer", Name = "Aurora Reindeer", World = "frostlight", Event = "frostlight", Rarity = "Legendary", Archetype = "Deer", Colors = { c(150, 100, 70), c(255, 245, 235), c(255, 60, 60) }, Anim = "Hop", Effect = "Aurora",
		Trait = { Type = "Speed", Value = 4 }, Offering = { Resource = "frostlight_ornament", Amount = 120 }, Spawn = { Type = "Secret" },
		Hint = "Rests where the northern lights touch the island.", Lore = "It pulls the festival sleigh across all eight skies." },
}

return Creatures
