# Cloudbound – Beyond the Sky

An original Roblox exploration / collection / island-building game. Every
player starts on a tiny floating island above the clouds and grows it into a
floating kingdom while exploring eight sky regions, befriending creatures and
uncovering secrets.

**Core loop:** explore → collect → upgrade → discover → unlock new worlds → expand.

| | |
|---|---|
| Worlds | 8 story regions (Green Cloud Island → Celestial Kingdom) + a seasonal event region |
| Creatures | 67 across 7 rarities (Common → Secret), each with its own model, animation, trait and way to be found |
| Island | 10 island levels, 35 buildings (production, homes, decor, showcases), 10 themes |
| Quests | 78 story & side quests, 8 daily and 6 weekly mission types, 19 achievements with tiers |
| Endgame | Sky Ascension (6 ranks, 8 talents), Sky Trials with medals |
| Social | island visits & likes, protected trading, friend & teamwork bonuses, community and server goals |

Fair by design: there is no monetization code at all, no paid random rewards,
no loot boxes and no forced waiting. Everything is earned by playing, and every
locked thing in the UI says exactly what unlocks it.

## Playing it in Roblox Studio

**Option A – open the place file:** open `Cloudbound.rbxlx` in Roblox Studio
and press Play. The file is a snapshot built from this commit with Rojo.

**Option B – live sync with Rojo** (recommended while developing):

```bash
rojo serve default.project.json
```

Then connect with the Rojo plugin in Studio. To rebuild the place file yourself:

```bash
rojo build default.project.json -o Cloudbound.rbxlx
```

### Studio / game settings

- **Saving:** Game Settings → Security → *Enable Studio Access to API Services*
  (the place must be published first). Without it the game still runs, using
  an in-memory store, so progress is not kept between test sessions.
- **Max players:** 12 is recommended (one island plot per player around the
  hub). Larger servers still work: extra plots are added on an outer ring.
- **Testing events:** set `Events.ForceActive.<eventId> = true` in
  `src/shared/Config/Events.luau`. The Frostlight Festival runs Dec 1 – Jan 7.
- **Music:** none by default. Put your own audio ids into
  `src/shared/Config/Sounds.luau` (the Music volume slider only appears when a
  track is configured). Sound effects use sounds bundled with Roblox.

### Controls

| Action | Keyboard / mouse | Gamepad | Touch |
|---|---|---|---|
| Travel to another world / home | walk into the glowing portal | walk in | walk in |
| Harvest, befriend, open chests, talk | **E** on the prompt | X | tap the prompt |
| Double jump (Cloud Hop) | **Space** in the air | A in the air | jump button |
| Glide (Sky Glide) | hold **Space** while falling | hold A | Glide button |
| Wind Dash / Star Leap / Shadow Sight | **Q** / **R** / **F** | X / Y / D-pad up | on-screen buttons |
| Menus | **B** bag, **C** creatures, **J** quests, **M** worlds, **U** upgrades, **N** island, **P** players | HUD | HUD |
| Build mode | click to place, **R** rotate, **Esc** leave | R2 place, L1 rotate, B leave | tap to aim, Place button |

Abilities unlock through the story (or crystals for Sky Glide) and only show
buttons once you have them.

## Project layout

```
default.project.json   Rojo project
src/shared/            ReplicatedStorage.Shared – data and rules used by both sides
  Config/              all game content as data (worlds, creatures, buildings, quests, ...)
  Logic/               pure rules: formulas, bonuses, quests, trading, island grid, requirements, saves
  Models/              procedural models (creatures, buildings, NPCs) – no external assets
  Net.luau             remote registry + secure server handler wrapper
src/server/            ServerScriptService.Server – authoritative services
  Services/            Data, Economy, World, Island, Creature, Quest, Trade, Ascension, ...
  World/               procedural world generation
src/client/            StarterPlayerScripts.Client – UI and presentation only
  UI/                  router, UI kit, panels
  Controllers/         HUD, world effects, creatures, abilities, build mode, tutorial
tests/                 Lune test suite (see below)
docs/                  design, architecture and how to add content
```

## Checks

Requires [Lune](https://lune-org.github.io/docs) and optionally
[selene](https://github.com/Kampfkarren/selene):

```bash
lune run tests/run.luau
```

```bash
selene src
```

The test suite loads the real shared modules outside the engine and checks
content integrity (every referenced id exists, every quest objective can be
completed, curves only go up), the shared rules (XP, production caps, island
placement, refunds, trade sanitizing, missions, save migration), builds every
creature / building / NPC model, and statically cross-checks the whole code
base: every `Module.Field` used exists, every remote the client calls is
handled by the server with matching arguments, and every event, effect and
sound has a handler.

## Status

What has been verified: all 89 source files compile, selene reports no
errors, the 114 automated checks pass, and the Rojo build produces a place
with the expected structure.

What has **not** been verified yet: the game has not been playtested inside
the Roblox engine (it was built in an environment without Roblox Studio).
Physics feel, visuals, performance, real DataStore behaviour and the layout on
real phones and tablets still need a playtest, and some tuning is expected.

Working foundations rather than finished features:

- Bloomfest and Sunsplash are calendar entries without content yet. They stay
  hidden from players until a region or shop is added (see
  [docs/ADDING_CONTENT.md](docs/ADDING_CONTENT.md)).
- Music is opt-in (no tracks are bundled).

More: [docs/DESIGN.md](docs/DESIGN.md) · [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md) · [docs/ADDING_CONTENT.md](docs/ADDING_CONTENT.md)
