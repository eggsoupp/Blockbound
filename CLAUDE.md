# BlockBound: notes for agents

Read `README.md` (Rojo layout, the 200-local limit) and `AGENTS.md` (VFX
authoring rules) first. This file says where new code goes.

## Extend the owning module, do not grow the big scripts

Large scripts are coordinators. When you add behaviour, find the module that
already owns that job and extend it. Do not append new sections to the
coordinator. Make a new module only when the job has no owner yet. It must be
one cohesive responsibility, not "the next 500 lines".

### Terrain (server)

`ServerScriptService/TerrainManager.lua` is the public API and wiring only:
Init, delegation and stats. Every caller still uses `TerrainManager:X()`.
The work lives in `ServerScriptService/Terrain/`:

| Module | Owns |
| --- | --- |
| `GeneratedColumns` | column source (BiomeMap / IslandShape), caves on/off, generated-column cache |
| `ChunkData` | loaded chunks + residency state (generating, wanted, pending unload, pins, reservations, player chunks); cell queries; edit primitives; structure writer |
| `BlockParts` | block templates, face-variant templates, part pools, `partRect`, part counters |
| `FaceCulling` | which faces of a drawn Part show images |
| `ChunkMesher` | visible blocks -> merged Parts, layer plans, flushes, visible-block counter |
| `ColumnVisibility` | which blocks of a column are drawn; post-edit and chunk-border refresh |
| `EditZones` | per-block drawing around recent edits |
| `TerrainWater` | water as Terrain voxels |
| `ChunkQueue` | generation queue, priorities, re-ordering by player heading |
| `GenerationBudget` | shared adaptive frame budget, slices, urgency (distant chunks keep a small share while urgent ones build) |
| `CaveReveal` | which chunks draw their caves: under the surface band only near a mouth (`data.mouthNear`), within `NearChunks` of a player, or within `UndergroundChunks` of an underground one (`data.hideDeep`); `/bbreveal all\|auto` |
| `ChunkBuilder` | building and unloading one chunk |
| `ChunkStreaming` | view distances, active sets, unload grace, pump, Heartbeat work, buried-player rescue |
| `BlockEdits` | click resolution, inspect / break / place |
| `TerrainExcavation` | craters, boss bites, block walls, boss displacement |
| `OreDepletion` | harvested ore cells (regrown rock does not carry its ore again); `data.oreGone` |
| `ChunkRegeneration` | abandoned open-world chunks back to as generated; inactivity timers; reset listeners. A chunk still in view is rebuilt in place (`ChunkBuilder.replaceChunk`: the old Parts stay until the new build is parented, `ChunkData.replacing`), never unloaded and re-queued |

`ReplicatedStorage/Shared/Terrain/WorldZones.lua` says which columns are the
protected spawn or the starter area (`TerrainConfig.SpawnZones`). Anything
that changes terrain must go through `BlockEdits.removeResolvedBlock` or pass
`BlockEdits.CheckBuildZone`, which enforce it. Islands have no zones and never
regenerate.

`ReplicatedStorage/Shared/Terrain/TerrainGrid.lua` holds the coordinate
helpers and the chunk-key packing. The packing is part of the save format
through ChunkEdits, so never change it. CaveMap and StructureRegistry use it
too.

The surface is planned in `ReplicatedStorage/Shared/Terrain`, as pure
functions of the seed (independent of chunk load order):

| Module | Owns |
| --- | --- |
| `BiomeConfig` | biomes and their landforms (Snow: Snowfield, Ice Basin, Frost Peaks...), shares and region counts (`Regions`), which biomes stay apart (`Separation`), border looks (`Transition`, `TransitionBlocks`), removed biomes (`Legacy`: Swamp) |
| `BiomeLayout` | the per-seed plan: each region cell's biome and landform, and where Corruption / Crimson lie over it |
| `BiomeMap` | per column: blend of the planned cells, surface block, the biome gameplay reads (`sampleColumn`), the place name players see (`describe`) |
| `Landform` / `LandformConfig` | the shared fields, dunes, beach shelf, lakes fitted to the natural ground, what an infection does to the ground |
| `SurfaceBlockConfig` | surface blocks still waiting for a model: stable ids, placeholders, drops |

The starting Plains (`TerrainConfig.SpawnPlainsRadiusBlocks`) is enforced
twice: BiomeLayout keeps other biomes' cells out of `SpawnPlainsCoreBlocks`,
and BiomeMap forces the blend to Plains inside the radius. Corruption and
Crimson are an overlay: a column keeps its host's terrain profile and
reports the infection as its biome. Enemies, skies and caves key on the
biome. The biome scroll announces only a change of biome; PlayerBiome also
publishes the local name as a voted, held `Place` attribute, unused by any UI.

The underground is planned in `ReplicatedStorage/Shared/Terrain`, as pure
functions of the seed:

| Module | Owns |
| --- | --- |
| `CaveConfig` / `CaveMap` | where caves are and their shape (four categories: Small, Network, Large, Colossal); a chunk's carve record of air intervals |
| `CaveDecorConfig` / `CaveDecor` | biome cave decorations: cells left solid on cave floors and ceilings (`record.decor`), registered as blocks |
| `OreConfig` / `OreRegistry` | ore at a block: `blockAt` for sealed rock, `exposedBlockAt` for rock lining a generated cave |
| `BiomeConfig` `stoneBlock` | each biome's own stone, used below the soil and for bare rock |
| `CaveBiomeConfig` / `CaveBiomeMap` | cave biomes (Lush Hollow, Glowshroom Grotto, Glacial Rift, Magma Depths, Prismatic Geode): zones round cave hubs, depth minimum, surface-biome locks, skin blocks; `record.zones` |

`ChunkBuilder.applyCaves` is the only place these reach chunk data: it carves
the record, writes exposed ore, a cave biome's skin (same pass, ore first)
and decorations as overrides, and skips anything `OreDepletion` remembers
as harvested. A cave biome's decorations are `CaveDecorConfig.Biomes[<cave
biome>]`, its light `BiomeLighting.CaveBiomes`, its scroll
`BiomeProgression`; PlayerBiome publishes the `CaveBiome` attribute
(`/tp cavebiome [name|count]` in Studio). A cave costs Parts by how
many layers its walls cross (layers never merge with each other), so keep
new cave shapes low and level; see `CaveConfig.DensityMultiplier`. Caves
nobody can see are not drawn at all (`Terrain/CaveReveal`,
`TerrainConfig.CaveReveal`): only the data exists, so anything that needs
a cave's Parts (physics, raycasts against terrain) must not assume a
hidden cave has them. Check visual changes with `/bbreveal all` vs `auto`.
Within `CaveConfig.Starter.RadiusBlocks` of spawn the deep kinds are
planned more often, shallower, and always open: a hall or chamber system
too deep for a ramp gets a stair to a mouth picked on dry ground
(`CaveMap` addDeepStair). Outside the ring nothing changes.

To add a new public terrain call, write it in the owning module and add
one line to TerrainManager: `TerrainManager.X = Module.X`, or a short wrapper.

### Structures ("landmarks")

The open world's built structures are "landmarks" in code (StructureRegistry
is trees and ground cover). Pure functions of the seed, in
`ReplicatedStorage/Shared/Terrain/Landmarks`:

| Module | Owns |
| --- | --- |
| `LandmarkConfig` | the kinds (one large, one small per biome), placement per layer, ranks, garrisons |
| `LandmarkBlocks` | each kind's palette: block ids (never rename), placeholders, the no-drop rule |
| `Landmarks` | the seed planner (grid cell -> candidate -> stands), layout cache, per-chunk operations |
| `LandmarkKit` | what designs draw with: pads (levelled ground), walls, roofs, chest spots, guard posts; underground `hollow` (carved room, levelled floor), `naturalAir`, `surface` |
| `CaveSites` | where the underground layers' sites stand: cave plan nodes (`CaveMap.plansInBox`), cave area -> kind, the floor probe, the mineshaft headframe |
| `Designs/<module>` | one function per design; random only through the kit; yields only through `K:breathe()` |

ChunkBuilder calls `Landmarks.prepare` (sliced) before StructureRegistry
and `apply` before the visibility pass. The planner reads generated columns
and caves and never changes them: levelling is block operations, so
GeneratedColumns and CaveMap must never ask Landmarks (that is a cycle).
Islands never init it. A structure block drops what it is made of by its name (`LandmarkBlocks`
`drop`: base block, decor item, material); do not add per-cell drop state.

Server side: `WorldChests` (walk-up chests, per player once per world, not
blocks: occupied cells, fall and climb), `Landmarks/ChestLoot` (tables;
never Scroll Chests or anything granting an aspect), `Landmarks/ChestModels`,
`Landmarks/LandmarkGarrison` (posts -> EnemySpawner guard sites; mini bosses
are `EnemyService.promote`, after setTier). `Terrain/PlaceholderArt` dresses
prop blocks that have no art yet.

A new kind is a Kinds row, a palette and a design of the same id. Check it
with `/bbstructures` (determinism, spacing, cost) and
`/tp structure <name> [inside]`.

The kit's `finish` guards every design against its own randomness (see
LandmarkKit FINISHING): loose solid pieces are dropped, a chest or post
drawn over moves to a free spot, and an underground room that cannot be
walked out of gets a stair dug to its cave. Designs still keep chests and
doors where they can be reached: a diagonal door is a cell with a roof at
head height, and an oval room's corners are rock.

Underground structures are three more layers (`cave = true`): `CaveSmall`
(a camp per cave area: Designs/CaveCamps), `CaveMid` (Miner's Outpost,
Sunken Shrine, Smugglers' Den: Designs/CaveHalls) and `Mine` (the
Abandoned Mineshaft: Designs/Mineshaft, one design for all six areas).
A cave kind's `biome` is its cave area ("Caves" or a cave biome); kinds
sharing a design name it with `module` / `design`, and palettes share
blocks through `base` (CaveKit). Sites sit on cave plan nodes and carve
their own room, so they never depend on the cave's exact shape; site ids
are L, S, M, H, K by layer. `avoid` lists the layers a site keeps clear of.
Chests use the site's `loot` table (ChestLoot: a cave biome's own, else
Caves / DeepCaves / Mineshaft); guards keep guard reach but the cave
vertical band (EnemySpawner). A mineshaft costs Parts by tunnel length:
measured 166 Parts per chunk over its ~49 chunks against 60 elsewhere;
`Mineshaft` NODE_TARGET is the dial. `/tp structure mineshaft` (or
cavesmall, cavemid, minersoutpost, sunkenshrine, smugglersden, a kind id).

### Enemies (server)

`EnemyService` spawns, moves, damages and kills enemies. What a hit looks
like (name plate, flash, damage number, death burst) is in `EnemyFeedback`.
Per-creature behaviour goes in `Creatures/` (CreatureKit, VoxelMoves) or
`Bosses/`, never in EnemyService.

The mind and legs of every ordinary (non-boss) creature:

| Module | Owns |
| --- | --- |
| `Creatures/Temperaments` | per-creature behaviour data: gait, fight style (brute, duelist, skirmisher, stalker, swarm, kiter), wander, notice beat, sight/hearing, memory, climb/drop blocks, flee, shy/herd/curious |
| `Creatures/CreatureBrain` | who it is after (`target`: notice beat, line of sight, hunt last-known spot, search, go home), idle life (`idle`), melee footwork with attack turns (`engage`), casters' band (`keepBand`), flyer swoops (`flyGoal`); sets the model's `Awareness` attribute |
| `Creatures/GroundNav` | walking the block grid: body-tested steps, wall slide, ledges, crowd spacing, turn rate, solved jumps, budgeted local A* (`seek`), slime hop planning |

A trait with nothing to do this tick hands it over with
`CreatureKit.engage` (melee) or `CreatureKit.keepBand` (casters) rather than
walking itself; `CreatureKit.slide` (dashes, charges) goes through
GroundNav too. `StarterPlayerScripts/CreatureAwareness` pops the "!"/"?"
from `Awareness`.

Ambient spawning is `EnemySpawner`: fixed spawn sites laid out from the seed
(surface: one chunk in nine, never neighbours; caves: on CaveMap's planned
floors), filled when their chunk is first drawn (`shownAt`, set by
ChunkBuilder) or later only out of every player's sight, and put away out of
sight. Where a creature lives is its own `spawnBiomes` (biome, landform,
cave biome or "Caves"); every number is `EnemyConfig.Spawning`. Wild enemies
have no give-up timer: the spawner owns them. A pack may bring others along
(`escort = { { name, chance, count } }`: a goblin pack its Bomber and Ogre),
never at a landmark post, whose garrison list decides alone.

New creature models are solid meshes, not unions: a VoxLib design (`unit = 2`
for 0.1-stud voxels) -> `assets/voxel-creatures/meshes/voxmesh.py` (Blender,
headless) -> group Model + palette Decal -> `source/BuildMeshRig.lua` in
Studio. See `assets/voxel-creatures/meshes/README.md`.

When it comes out is data too (EnemyConfig's WHEN): `spawnTime` "Day" /
"Night", `stormWeight`, and keyed `spawnBiomes` entries giving one place its
own rule or weight (`Plains = { time = "Night", weight = 0.5 }`, `Snow =
"Storm"`). Caves ignore time and weather. At a change of hour or weather a
site whose creature's time is over is put away out of sight and refilled.

How hard a creature is comes from where it lives, not from its definition
(which holds its Plains numbers): `BiomeProgression.EnemyScale` multiplies
damage and health, applied once by `EnemyService.setTier` (spawner and
/spawn; bosses and their summons are never tiered). Read max health as
`entry.maxHealth`, never `def.health`. Armour defense (Leather 10, Iron 25,
Gold 45, Mythril 75) against `CombatConfig.DefenseScale` is the other half;
`recommendedDefense` per biome is the matching step.

### Worn armour and the body

`ServerScriptService/ArmorWear` welds the armour slot's suit onto the body as
voxel MeshParts made at run time (`CreateMeshPartAsync`) from
`Shared/Armor/ArmorMeshes` (generated; never edit by hand) through
`Shared/Armor/ArmorLooks` (item name -> suit and pieces). Designs, rebuild
and upload steps: `assets/voxel-armor/README.md`. The pieces fit the classic
blocky R15 body, which `ServerScriptService/AvatarStyle` gives every player
(the default R15 body with the avatar's skin, classic clothes and
rigid accessories; the animated head is hidden under a welded `ClassicHead`). Anything worn on the back reads the
character's `ArmorBack` attribute (WingService does).

### Weather

`ServerScriptService/WeatherService` rolls a storm once per quarter day
(`WeatherConfig.Chance`) from `WorldClock.seconds()`, so every server and
island agrees without messaging; it publishes Workspace `Weather` ("Storm")
and `WeatherWind`. Day/Night Cycle requires it, which starts it.
`StarterPlayerScripts/WeatherClient` draws the particles (SoulShroud pack
textures, camera-following boxes, data in `Shared/Weather/WeatherConfig`);
the kind follows the biome (`WeatherConfig.KindFor`) or island backdrop.
`/weather [on|off|auto]` forces it in one server; the LocalPlayer attribute
`WeatherTest` = kind forces the particles on one client.

### Lighting (client)

`StarterPlayerScripts/WorldLighting` owns Ambient, OutdoorAmbient,
Brightness, exposure, the Atmosphere and the `BlockboundColor` grade, per
player: clock, then biome mood, then storm (`BiomeLighting.Weather`), then
cave. The looks are data in
`Shared/Terrain/BiomeLighting`; tune there. `LightingPreset` (server) only
sets the static setup once. Underground = the server's `Depth` attribute
(PlayerBiome) AND rays up hitting `GeneratedTerrain`. A cinematic that needs
the light creates `SignusDuskGrade` / `WishGrade` in Lighting or sets the
Lighting attribute `LightingHold = true`; WorldLighting stops writing while
either holds.

On an island the sky, light and water follow the island's backdrop instead
of a biome: the client-only player attribute `Backdrop`
(`IslandBackdrop.client`), which BiomeSky, WorldLighting and BiomeWater read
before `Biome`. It is "Plains" until an altar (DecorCatalog kind "altar") is
awakened there; IslandLobby keeps and saves it as the plot's `Backdrop`.

## Dependency rules

- Dependencies point one way. Terrain modules form a DAG, roughly:
  OreDepletion -> GeneratedColumns -> ChunkData -> PlaceholderArt -> BlockParts / FaceCulling -> ChunkMesher
  -> ColumnVisibility -> EditZones -> ChunkQueue -> GenerationBudget ->
  CaveReveal -> ChunkBuilder -> ChunkStreaming / ChunkRegeneration, plus
  BlockEdits -> TerrainExcavation.
  Never require upward. If two modules both need some state, it belongs in
  the lower module (usually ChunkData), not in a cycle.
- Shared tables (`ChunkData.chunks`, `.generating`, `.usage`...) keep their
  identity for the whole server life, so other modules may hold them in
  locals. Never reassign them. Clear them with `table.clear`.
- Mutable counters that other modules read are exposed as getters
  (`ChunkQueue.count()`, `ChunkMesher.visibleBlocks()`). Mutating
  another module's private number is not allowed.

## Performance rules (measured, keep them)

- **Luau inlines only `local function`s from the same script.** Calling a
  tiny helper across modules in a per-block loop cost about 10%
  (`Terrain.columnVisibility` went from 2.37 to 2.61 us per call). For that
  reason `ChunkData`, `FaceCulling`, `ColumnVisibility` and `ChunkMesher`
  keep their own copies of `chunkKey` / `isChunkInBounds` / `normalizeCell`
  / `cellOf`, identical to TerrainGrid. Do the same for any new per-block
  path, and keep the copies identical. `NoiseField` (plane-specialised) and
  `CaveMap` likewise keep copies of `ReplicatedStorage.Perlin`'s noise:
  bit-identical arithmetic, keep them so.
- Localise module functions at the top of a module
  (`local isPresentInData = ChunkData.isPresentInData`). Never call
  `Module.fn` in a hot loop.
- Do not add allocations, closures or string keys in per-cell or per-block
  code. The terrain comments explain each existing cache, pool and
  schedule. Read them before changing one.
- Chunk containers must stay Models, not Folders. See ChunkBuilder.
- **Nothing in chunk generation may run long between slices.** Anything that
  can take more than a few ms in one call either takes the `slice` (cave
  plans through `plan.slice`/`breathe`, cave records every 4 columns,
  StructureRegistry candidates every 4 sampled cells, LandmarkKit every 24
  column reads) or is warmed in slices first (lake cells:
  `BiomeMap.prepareArea`, called by ChunkBuilder before the columns). A
  first-time computation hidden inside a per-column call (a lake survey,
  14-20 ms) is a frame spike nobody sees in the averages.
- **No huge single tables in a cache.** A Luau table rehashes everything
  when it outgrows a power of two: six parallel 65k-entry tables cost 12 ms
  in one insert. GeneratedColumns shards its column cache 64 ways for this.
- Gameplay code must never build terrain data unsliced for a whole cave or
  site: `CaveMap.getCandidatesInChunk` builds only that chunk's nodes (it
  used to read every chunk a colossal cave crosses: 300-500 ms in one
  spawner pass). EnemySpawner passes stop filling sites after 4 ms.
- Unload time is charged to the generation allowance
  (ChunkStreaming.processPendingUnloads), so an unload and a full allowance
  of generation do not stack in one frame.
- **Client: no ViewportFrame per slot or row.** A ViewportFrame renders again
  each time it is shown, at about 0.5 ms of render CPU. A bag of ~30 weapons
  was a 120-300 ms hitch on every inventory open. An item with a model gets a
  picture on the `Shared.UI.ItemRenders` atlas instead
  (`assets/item-icons/renders`).
- **Client: write Lighting, Atmosphere and effect properties only when they
  change.** Each write redoes the engine's lighting work. WorldLighting skips
  writes under a visible step.
- **Spawn-visible models are MeshParts, not unions.** A union cannot be
  preloaded, and on live servers the village's unions took ~30 s to appear
  (`assets/voxel-meshes`).
- **Heavy trees carry a far copy.** Roblox's automatic LOD does nothing for
  the pack trees, which drew ~87% of the triangles. A new or changed tree
  template needs a `FarLOD` (`assets/voxel-trees/lod`,
  `StarterPlayerScripts/TreeLOD`); without one it draws full detail
  everywhere. Anything that walks a tree model's parts must skip `FarLOD`
  (no collision, no query, invisible on the server).

## Checks

- After any change to `default.project.json`, run
  `C:/Users/Elias/Documents/Rojo/rojo.exe build default.project.json -o <scratch>.rbxlx`.
  A new module needs an entry there.
- There is no local Luau compiler. Compile and behaviour checks run in
  Studio. Sync with the rbxm route: rojo build a small project, copy the
  `.rbxm` into Studio's `content` folder, `game:GetObjects`, then
  `ScriptEditorService:UpdateSourceAsync`.
- Terrain equivalence test: pin `TerrainConfig.WorldSeed` in the Studio
  copy only (never commit it). Run `/tp desert`, then `PivotTo` the
  character to a fixed spot. Hash every chunk's parts (name, position,
  size, face set) and models (name, pivot). Dig fixed cells with
  TestPickaxe via `RequestMineBlock`, then hash again after the 30 s edit
  zone closes. Compare per-chunk hashes, never totals from different spots.
- Surface: `/where` gives seed, block coordinates, biome and place;
  `/tp <x> <z>` (blocks), `/tp place <name>` (`/tp place ice basin`). In
  Studio only, a number attribute `WorldSeed` on Workspace pins the seed;
  remove it afterwards.
- Caves: `/bbcaves` runs CaveAudit (determinism, chunk borders, cover,
  spawn, decorations, connectivity, counts per category). `/tp cave
  <small|network|large|colossal> inside` puts you in the nearest one.
- Performance: `/bbprof on` ... `/bbprof`. Compare `Terrain.columnVisibility`
  per call, `chunkCpuMs`, `gen.*` and `chunkUnloadMs` on identical
  sequences. Studio runs differ by about 3%.

## Still oversized (candidates, refactor the same way)

`ItemDefinitions` and `EnemyConfig` are data tables, so leave them as they
are. These are logic scripts that would benefit:
`Bosses/SlimeEmperor` (3.1k lines), `Bosses/Blightborer`, `Bosses/AllSeeingEye`,
`CreatureFX.client`, `CraftingClient.client`, `UI/AbilityPanel`,
`EnemyService` (movement and spawning). EnemyService movement runs per enemy
per frame, so the inlining rule above applies to it.
