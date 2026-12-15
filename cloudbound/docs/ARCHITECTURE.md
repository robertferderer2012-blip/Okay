# Cloudbound – architecture

## Principles

- **Server authoritative.** The client never changes currency, inventory,
  trades or progression. It asks; the server validates and answers. The
  client keeps a read-only mirror of the save for display.
- **Data-driven content.** Worlds, creatures, buildings, quests, events and
  achievements are plain tables in `src/shared/Config`. Systems are keyed by
  string ids, so new content needs no code changes.
- **Shared rules.** Anything both sides must agree on (costs, requirements,
  bonuses, quest progress, placement, refunds, trade validation) lives in
  `src/shared/Logic` as pure functions. The UI shows exactly what the server
  will enforce.
- **Isolation.** Every remote handler, service start and client controller is
  wrapped, so one failing system logs a warning instead of taking the game
  down.

## Runtime layout (Rojo)

| Folder | Instance | Role |
|---|---|---|
| `src/shared` | `ReplicatedStorage.Shared` | content, rules, models, `Net` |
| `src/server` | `ServerScriptService.Server` (Script) | services and world generation |
| `src/client` | `StarterPlayer.StarterPlayerScripts.Client` (LocalScript) | UI and presentation |

## Server

`init.server.luau` requires every service, calls `Init(Services)` on all of
them in order, then `Start()`, then `DataService:BeginLoading()`. Services
reach each other through the shared `Services` table
(`Services.EconomyService:Grant(...)`). Order:

Data, Bonus, Economy, Avatar, World, Island, Resource, Creature, Exploration,
Puzzle, Npc, Quest, Achievement, Social, Trade, Community, Event, Ascension,
Profile.

`GameEvents` is a server-side event bus: systems report what a player did
(`Harvest`, `Befriend`, `OpenChest`, ...), and quests, achievements, community
goals and events listen. Adding a listener never touches the sender.

### Remotes (`src/shared/Net.luau`)

All remotes are declared in `Net.Functions` / `Net.Events`. Server handlers
are registered with `Net.Handle(name, handler, { Args = {...}, Rate, Burst })`
and wrapped with:

- argument count and type validation (`"string"` up to 200 characters,
  `"number"`, `"integer"`, `"boolean"`, `"table"`, `"any"`, optional
  `"type?"`; NaN and infinity rejected),
- a per-player token-bucket rate limit,
- a "save loaded" check,
- `pcall` isolation (clients only ever see a friendly message).

Handlers return `(ok, message, result)`. Client code calls them through
`UI/Actions.luau`, which prevents double submits and shows the server's
message as a toast.

### Saving (`DataService`)

- Session locking: a save stores `{ Data, Lock = { JobId, Session, Time } }`.
  A server only loads a profile whose lock is free, its own, or stale. Every
  write verifies the lock is still held, which prevents duplication across
  servers.
- Retries with exponential backoff, respecting the DataStore request budget.
- Autosave on an interval (also refreshes the lock), final save and lock
  release on leave and in `BindToClose`.
- Saves are validated (serializable, no NaN) before writing. A bad save never
  overwrites good data.
- Versioned migrations (`Logic/Migrations`) plus reconcile against
  `Logic/DataTemplate` for new fields. Unknown ids from removed content are
  ignored, never deleted.
- In Studio without API access, an in-memory store keeps the game testable.

## Client

`init.client.luau` loads `State` and `UI/Router`, registers every module in
`UI/Panels`, then runs `Init` and `Start` on each controller, each step
isolated.

- **State** mirrors the save from `DataInit` / `DataChanged`.
  `State.Watch(keys, cb)` callbacks are coalesced per frame.
- **Router** owns the UI root, scaled from a 1180×660 design canvas, with
  layers World / Hud / Panels / Modals / Toasts. One panel is open at a time,
  plus modal helpers (`Confirm`, `PromptNumber`).
- **Panels** are tables `{ Id, Title, Icon, Size, Build, Open?, Close? }` and
  refresh only while open.
- **Controllers:** Feedback (sounds, toasts, effects), Hud, World (lighting,
  mechanics, prompts, puzzle visuals), AmbientAnimator, Creature (pets, wild
  creatures, habitats), Ability, Build (placement and edit mode), Tutorial.

## World contract (tags and attributes)

The server builds worlds procedurally and marks interactive parts; the client
reads only these markers:

| Marker | Meaning |
|---|---|
| tag `PortalTrigger` + attr `Destination` | walk-in portal: the server travels on touch, the client bounces off locked ones |
| tag `WorldGate` (portal surface) | its sign shows "Walk in to travel" or what is still missing |
| tag `BouncePad` + attr `Launch` | launches players |
| tag `Geyser` + attrs `Active`, `Launch` | periodic launcher |
| tag `HiddenPlatform` + attr `RevealTransparency` | revealed by Shadow Sight or proximity |
| tags `Crumble`, `Lava`, `VaultDoor` (+ `PuzzleWorld`) | mechanics and puzzle doors |
| attrs `ChestId` / `ArtifactId` | exploration targets |
| attrs `NodeId` (+ prompt `Tier`) | resource nodes |
| `WildCreature` anchors (`CreatureId`, `Active`, `SpawnType`) | wild creatures |
| folder `workspace.Islands.Island_<userId>` (`Center`) | player islands; building models carry `Uid`, `Display` |
| player attrs `World`, `IslandOwner`, `Creatures`, `FriendsOnline` | presence for other clients |
| attrs `Spin` / `Bob` / `Sway` | ambient animation, done on the client |

## Tests

`tests/run.luau` (Lune) mirrors the Rojo tree with fake instances so the real
shared modules load outside the engine, with Lune's Roblox data types and
instances. Specs:

- `Modules`: every shared module loads.
- `Content`: id references, reachable objectives, curves, events.
- `Logic`: formulas, grid, requirements, trading, quests, saves, bonuses.
- `Models`: every creature, building and NPC builds; buildings stay inside
  their footprint.
- `References`: static analysis across all files. Module fields, service
  methods, nested config fields, remote names, argument counts and literal
  types against each handler's `Args`, events, effects and sounds.

Engine behaviour (physics, rendering, DataStores, replication) still needs
playtesting in Studio.
