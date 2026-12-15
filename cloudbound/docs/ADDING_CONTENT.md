# Adding content

All content lives in `src/shared/Config`. Each file starts with a comment
that documents its fields. Copy an existing entry and change it. After every
change run:

```bash
lune run tests/run.luau
```

The tests catch the usual mistakes: an id that does not exist, a quest
objective nothing can complete, a creature archetype or building model
without a builder, a model sticking out of its grid cell, or a remote called
with the wrong arguments.

**Never rename or delete an id that has shipped.** Saves store progress by
id. Removed ids are ignored safely, but players lose what was attached to
them.

## A new world

1. `Config/Worlds.luau`: add an entry with a unique `Id` and the next
   `Order`. `Origin` may be left out (one is derived from `Order`).
   - `Unlock = { Quest = "<previous world>_5", Level = n, Coins = n }`
   - `Theme` (materials, colors, fog, atmosphere), `Layout` (island sizes and
     the names of the landmark islands, cave and secret island), `Props`,
     `Chests`, `Artifacts`, `Puzzle = { Type = "Sequence" | "Plates" | "Colors", ... }`
   - `Mechanics`: any of BouncePads, IceLakes, Gusts, LavaPools, Geysers,
     Crumbling, HiddenPlatforms, LowGravity, WishFountain, Darkness
2. `Config/Resources.luau`: 3–4 resources with `World = "<id>"`.
3. `Config/Creatures.luau`: creatures with `World = "<id>"`, a `Spawn`, a
   `Hint` and the `Offering` they like.
4. `Config/Npcs.luau` and `Config/Quests.luau`: an NPC and a story chapter
   (`Kind = "Main"`, ids `<world>_1` … `<world>_5`).
5. Optional: gatherer tiers in `Config/Progression.luau`, buildings that need
   the world (`Requires = { World = "<id>" }`).

No code changes are needed: the server builds the region from the data, and
the Worlds panel, Atlas and quests pick it up.

## A new creature

Add an entry to `Config/Creatures.luau`:

- `Archetype`: one of the builders in `Models/CreatureModels.luau`
  (Puff, Bunny, Golem, Bird, Moth, Dragon, Whale, Wisp, Fox, Turtle, Jelly,
  Deer, Serpent, Owl, Slime, Cat). To add a new shape, add a function to
  `Archetypes`.
- `Colors` (1–3), `Size`, `Anim` (Hop, Bob, Flap, Wiggle, Swim, Spin),
  optional `Effect` (Sparkle, Fire, Smoke, Shadow, Clouds, Snow, Stars,
  Rainbow, Aurora, Leaves, Glow).
- `Rarity`, `Spawn` (Always, Day, Night, Timed, Cave, Secret, Vault, Hidden),
  `Hint` (how to find it, shown in the Atlas).
- `Offering = { Resource = id, Amount = n }`: what befriends it.
- `Trait`: `{ Type = "Yield" | "Gather" | "Explorer" | "Coins" | "XP" | "Luck" | "Production" | "Speed" | "Cooldown" | "Slots", Value = n, Target? }`.

Creatures are always earned by playing. Do not attach them to purchases or
random paid rolls.

## A new building

Add an entry to `List` in `Config/Buildings.luau`: `Id`, `Name`, `Icon`,
`Category` (Production, Homes, Decor, Showcase), `Size` in grid cells,
`Cost`, `Charm`, optional `Limit`, `Requires`, `Produces`
(`{ Resource = id, PerMinute = n }` or `{ Coins = true, PerMinute = n }`)
with `CapMinutes`, and `Model`, the name of a builder in
`Models/BuildingModels.luau`. A model must stay inside `Size × 8` studs; the
model test checks this.

## Quests, missions and achievements

- Story and side quests: `Config/Quests.luau`. The objective types are listed
  at the top of the file. A quest starts automatically once its `Requires`
  are met.
- Daily and weekly missions: `Quests.Daily` / `Quests.Weekly`. Amounts may use
  `$sell`, `$xp` or `$weeklycoins` and worlds may use `$highest`, so targets
  scale with the player (`QuestLogic.MakeMission`).
- Achievements: `Config/Achievements.luau`. `Stat` is a counter in the save's
  `Stats` (the server must update it) or a derived stat from
  `Logic/AchievementLogic.luau`.

## A seasonal event

1. `Config/Events.luau`: `Id`, `Name`, `Icon`, `Start` / `End`
   (`{ Month, Day }`, UTC, repeats yearly, may wrap over new year), a
   `Currency` resource id and `Shop` items (`{ Id, Name, Icon, Cost, Reward }`).
2. A world in `Config/Worlds.luau` with `Event = "<event id>"` and a high
   `Order` (it will not count as a story world), plus its resources (including
   the currency) and creatures.
3. Test it in Studio with `Events.ForceActive["<event id>"] = true`.

An event with neither a region nor shop items is treated as a placeholder:
it is never shown as running or upcoming. That is the current state of
Bloomfest and Sunsplash. Event progress is stored per event in
`data.Events[eventId]`, so adding, changing or removing events never breaks
saves.

## A new save field

Add it to `Logic/DataTemplate.luau`. Old saves get it automatically through
reconcile. Only if existing data must change shape: bump
`DataTemplate.Version` and add a step to `Logic/Migrations.luau` (and a test
in `tests/specs/Logic.spec.luau`).
