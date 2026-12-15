# Cloudbound – game design

## Pillars

1. **Discovery first.** Every region hides caves, a secret island, chests,
   artifacts, a puzzle vault and creatures that only show up at night, for a
   short time window, or behind a puzzle. Exploring pays more than grinding.
2. **Your island is your story.** Everything you gather flows back into a
   personal floating island that visibly grows: buildings, generators,
   decorations, themes, and showcases for creatures and artifacts.
3. **Fair and honest.** No paid random rewards, no loot boxes, no energy
   timers, no fake notifications. Every lock tells you exactly what opens it.
   Idle production is capped so being away never feels like falling behind,
   and logging in is never required to keep progress.
4. **Other players are allies.** Visiting, liking, trading, community goals
   and small capped friend / teamwork bonuses. Nobody is punished for playing
   solo.

## Core loop

explore a world → harvest resources, open chests, find artifacts, befriend
creatures → sell or spend resources → upgrade gatherer, skills and island →
reach the next world's requirements → unlock it → repeat with new mechanics.

Short loop (minutes): harvest nodes, befriend a creature, finish a quest step.
Medium loop (a session): finish a world's story chapter, expand the island,
solve the world's puzzle vault.
Long loop (days): unlock all eight worlds, complete the Atlas, Sky Ascension.

## Worlds

| # | World | Mechanics | Puzzle vault |
|---|---|---|---|
| 1 | Green Cloud Island | bounce mushrooms | rune sequence |
| 2 | Crystal Kingdom | crystal bounce pads | rune sequence |
| 3 | Frozen Sky | sliding ice lakes, wind gusts | pressure plates |
| 4 | Lava Dimension | lava pools (damage), geysers that launch you | rune sequence |
| 5 | Rainbow Paradise | bounce pads, daily wish fountain | color matching |
| 6 | Ancient Sky Ruins | crumbling platforms | pressure plates |
| 7 | Shadow Dimension | hidden platforms, darkness (Shadow Sight reveals) | rune sequence |
| 8 | Celestial Kingdom | low gravity, star pads | color matching |

Each world has its own 4 resources, 8 creatures, 4 artifacts, 6 chests,
named landmark islands, a hidden cave, a secret island, an NPC with a story
chapter (5 main quests plus side quests) and a Sky Trial obelisk. A world is
unlocked by finishing the previous world's story plus a level and coin
requirement. All of this is data: new worlds need no code (see
[ADDING_CONTENT.md](ADDING_CONTENT.md)).

## Progression

- **Level & XP** (cap 100): from harvesting, quests, discoveries and creatures.
- **Coins:** from selling resources and coin generators. They pay for
  upgrades, buildings, island expansion and world unlocks.
- **Crystals:** the rarer currency, from quests, achievements, chests and
  missions. They pay for premium-feeling but earnable things (for example the
  Sky Glide ability). They are never sold.
- **Gatherer tools** (8 tiers, Twig → Astral): multiply harvest yield and are
  required for higher-tier resource nodes. They are crafted from coins plus
  resources.
- **Skills** (7 upgrades): regrow speed, luck, coins, island production,
  walk speed, creature slots, XP.
- **Abilities** (6): Cloud Hop, Sky Glide, Wind Dash, Ember Ward, Shadow
  Sight, Star Leap. Mostly story rewards; each opens new routes and secrets.
- **World mastery:** harvesting in a world slowly raises yield there.

## Creatures

Rarities: Common, Uncommon, Rare, Epic, Legendary, Mythic, Secret. Every
creature is found by playing: roaming, day / night only, timed windows,
caves, secret islands, puzzle vaults or hidden paths. Each Atlas entry
explains how to find it. To befriend one you offer it the resource it likes,
so no random rolls are involved. Equipped creatures follow you and give a
trait (yield, coins, XP, luck, production, speed, auto-gathering, treasure
sense). Bond grows the more you play with them and strengthens the trait.
After Sky Ascension, a larger offering awakens a creature's Starlit form.
Favorite creatures are locked from trading.

## Island building

The island grows through 10 levels (Tiny Islet → Floating Kingdom), each
adding space and a higher building limit. Buildings snap to a grid and can be
moved, rotated, upgraded and removed (with a partial refund shown before
confirming):

- **Production:** farms, gardens, mills, drills, forges, coin fountains.
  Generators fill up to a cap (about two hours of output) and are collected by
  hand or all at once.
- **Homes:** hut → palace, adding island charm.
- **Decor:** lamps, trees, fountains, world-themed pieces; charm adds a capped
  coin bonus.
- **Showcase:** creature habitats and artifact pedestals.

Ten unlockable island themes change the ground materials.

## Quests

- **Main story:** one chapter per world, told by the world's NPC.
- **Side quests:** exploration, collection and world tasks.
- **Daily (3) and weekly (3) missions:** picked deterministically from a pool
  (no rerolls to buy), with targets and rewards scaled to the player's
  progress.
- **Achievements:** tiered goals (harvests, discoveries, buildings, trades,
  ...) with titles, auras and crystals.

## Sky Ascension (prestige)

Available from Rainbow Paradise and level 30 onward (later ranks need further
worlds and levels). Ascending resets level, coins, resources, gatherer, coin
upgrades, most world unlocks, chests and story quests. It **keeps** creatures,
bonds, the Atlas, artifacts, achievements, crystals and the entire island.
In exchange you get Aether Stars (more for more progress) to spend on
permanent talents (for example more harvest yield, a better starting gatherer
or keeping more worlds unlocked), a rank reward (titles, auras, island themes,
special buildings) and permanently larger chest and quest rewards. Rank 1+ unlocks Starlit creatures
and Sky Trials: 90-second harvesting runs with Bronze, Silver and Gold medals
per world.

## Multiplayer

- **Visits & showcase:** browse every island in the server, visit, like once
  per island per day.
- **Trading:** both players must accept the request. Offers are validated on
  the server on every change, and any change clears both "ready" flags. A
  review screen shows both sides with a 3-second confirm delay and warns about
  very unbalanced trades. The server re-checks both inventories at the swap,
  and the swap is atomic. Favorites are locked, and a minimum level applies.
- **Friend bonus:** +5% coins and XP per friend in the server, capped at
  +20%. Both sides benefit, and nobody loses anything without friends.
- **Teamwork:** +10% yield while harvesting near another player.
- **Community goals:** a weekly cross-server challenge with milestone rewards
  for everyone who helped, and a per-server harvest goal that grants a short
  server-wide Sky Blessing.

## Events

Seasonal events repeat yearly by date (UTC). While one runs, its region,
resources, creatures and shop appear. Event currency is earned only by
playing, shop prices are fixed, and everything bought is permanent. Event
data is stored separately per event, so adding or removing events never
touches existing saves. An event without content is never shown to players.

## UI

One consistent UI kit scaled to the screen, with layouts for PC, tablet and
phone. The HUD shows currencies, the tracked quest and menu buttons with
notification dots that only appear when something can actually be claimed or
unlocked. Every action button calls the server and shows its real answer
(success, or the exact reason it failed). Destructive actions ask for
confirmation. A short tutorial guides the first minutes and can be skipped or
replayed.
