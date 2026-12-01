--[[
	LandmarkConfig

	The open world's built structures ("landmarks" in code, because
	StructureRegistry already means trees and ground cover): which there are,
	where they may stand, and who guards them. Pure data.

	  LANDMARK          LandmarkConfig.Kinds, one large and one small per biome
	  its blocks        LandmarkBlocks.Palettes[id]
	  its shape         Designs/<biome>.lua, function <id>(kit)
	  its chest loot    ServerScriptService/Landmarks/ChestLoot
	  where they go     Landmarks (the seed planner)

	ADDING ONE
	  1. A Kinds row here. A biome may have several per layer; `weight`
	     decides between them.
	  2. A palette of that id in LandmarkBlocks.
	  3. A design of that id in Designs.
	Nothing in the generator names a structure.

	PLACEMENT (LandmarkConfig.Layers)
	The world is cut into a square grid per layer and a cell holds at most one
	site, so spacing needs no contest and cannot depend on chunk load order.

	  cellBlocks      the grid. Bigger = rarer.
	  radiusBlocks    what a site reserves: nothing is built further out, and
	                  trees keep out of it.
	  tries           spots tried in a cell before it is left empty
	  minSpawnBlocks  no site centre nearer the world spawn
	  maxRelief       most the ground may rise and fall under it, in blocks
	  sampleStep      how finely that ground is checked
	  biomeShare      share of that ground that must be the site's biome
	  caveDepth       no cave air this close under it (a kind's `dig` is added)
	  skirtBlocks     over how far levelled ground eases back to the natural

	Large sites are planned first; a small one never stands in a large one.
	`avoid` names the layers (planned earlier) a site keeps clear of.

	CAVE LAYERS (`cave = true`) stand underground, on a node of a cave plan
	(a room, a chamber, a tunnel), picked by Landmarks/CaveSites; a kind's
	`biome` is then its CAVE AREA: "Caves" (no cave biome) or a cave biome
	(CaveBiomeConfig). They carve their own room round the node and level
	its floor, so they never depend on the cave's exact shape.

	  nodes           node kind -> weight; kinds left out are never used
	  areaBias        a node in a cave biome weighs this many times more (they
	                  are rare, and each has its own kind)
	  minDepth        blocks from the surface down to the floor
	  cover           rock kept between the surface and the highest carved block
	  headroom        the highest carved block, above the floor
	  lowY, highY     how far below / above the floor a design may draw
	  starter         { minBlocks, maxBlocks }: one of the four cells round
	                  spawn always holds one, in that ring

	A kind:
	  module    the Designs module holding its design (its biome when left out)
	  design    the design's function name (its id when left out)
	  palette   its palette in LandmarkBlocks (its id when left out)
	  chance    share of suitable cells that really hold one
	  dig       blocks the design digs below its floor
	  ground    for ground that is broken by small features, like an
	            infection's boils, spires and chasms: { trim = share of the
	            highest and lowest samples the relief test leaves out,
	            maxRelief = for the rest, outlierRelief = for all of it }
	  garrison  who guards it, by the role of the post the design put down:
	              squad     { creature, weight, min, max } packs
	              boss      { creatures }: one, always, promoted (Ranks.Boss)
]]

local LandmarkConfig = {}

LandmarkConfig.Enabled = true

LandmarkConfig.LayerOrder = { "Large", "Small", "Mine", "CaveMid", "CaveSmall" }

LandmarkConfig.Layers = {
	Large = {
		cellBlocks = 448,
		radiusBlocks = 30,
		tries = 12,
		minSpawnBlocks = 220,
		maxRelief = 7,
		sampleStep = 5,
		biomeShare = 0.85,
		caveDepth = 4,
		skirtBlocks = 6,
		-- Built chests: one Hoard, and this many of the design's Stash spots.
		stashes = { min = 1, max = 3 },
	},
	Small = {
		cellBlocks = 208,
		radiusBlocks = 12,
		tries = 7,
		minSpawnBlocks = 110,
		maxRelief = 3,
		sampleStep = 3,
		biomeShare = 0.85,
		caveDepth = 3,
		skirtBlocks = 3,
		cacheChance = 0.65,
		avoid = { "Large" },
	},

	-- Underground ---------------------------------------------------------
	-- The mineshafts: a grid of timbered tunnels on `levels` levels dug
	-- through the rock round a cave tunnel, levelDrop blocks apart.
	Mine = {
		cave = true,
		cellBlocks = 896,
		radiusBlocks = 62,
		tries = 24,
		minSpawnBlocks = 150,
		minDepth = 20,
		cover = 6,
		headroom = 4,
		levels = 3,
		levelDrop = 8,
		lowY = -24,
		highY = 72,
		skirtBlocks = 0,
		nodes = { tunnel = 3, passage = 2, room = 2, junction = 2, deadEnd = 1 },
		areaBias = 3,
		starter = { minBlocks = 160, maxBlocks = 560 },
		stashes = { min = 3, max = 5 },
	},
	-- Outposts, shrines and dens, in the big rooms and chambers.
	CaveMid = {
		cave = true,
		letter = "H", -- site ids: L, S, M, H, K
		cellBlocks = 384,
		radiusBlocks = 24,
		tries = 10,
		minSpawnBlocks = 160,
		minDepth = 18,
		cover = 5,
		headroom = 9,
		lowY = -10,
		highY = 14,
		skirtBlocks = 0,
		nodes = { epicentre = 4, cavern = 3, subChamber = 3, room = 2, deadEnd = 1 },
		areaBias = 5,
		avoid = { "Mine" },
		stashes = { min = 2, max = 3 },
	},
	-- Camps: a fire, a chest and a few creatures.
	CaveSmall = {
		cave = true,
		letter = "K",
		cellBlocks = 224,
		radiusBlocks = 10,
		tries = 8,
		minSpawnBlocks = 80,
		minDepth = 12,
		cover = 4,
		headroom = 6,
		lowY = -8,
		highY = 10,
		skirtBlocks = 0,
		nodes = { room = 3, subChamber = 3, deadEnd = 2, epicentre = 2, passage = 1, tunnel = 1, cavern = 1 },
		areaBias = 5,
		avoid = { "Mine", "CaveMid" },
		cacheChance = 1,
	},
}

--[[
	RANKS. A promoted creature, on top of its biome's tier (EnemyService.setTier).
	`scale` is body size; the rigs' own clips hold up to about 1.4.
]]
LandmarkConfig.Ranks = {
	Boss = {
		title = "%s\n%s", -- creature, and under it the structure's `lord`
		scale = 1.2,
		health = 1.6,
		damage = 1.15,
		color = Color3.fromRGB(255, 196, 84),
		respawnSeconds = 1200,
	},
}

LandmarkConfig.GuardRespawnSeconds = 600

LandmarkConfig.Kinds = {
	-- Plains ----------------------------------------------------------------
	{
		id = "Farmhold", name = "Overgrown Farmhold", biome = "Plains", layer = "Large",
		lord = "Keeper of the Farmhold",
		garrison = {
			boss = { "AncientTreant", "MantisReaver" },
			squad = {
				{ "Scarecrow", 3, 2, 3 },
				{ "ZombieRat", 2, 3, 4 },
				{ "GreenSpider", 2, 2, 3 },
				{ "Gorilla", 1, 1, 1 },
			},
		},
	},
	{
		id = "Camp", name = "Forager's Camp", biome = "Plains", layer = "Small",
		garrison = {
			squad = {
				{ "GreenSlime", 3, 3, 4 },
				{ "BlueSlime", 2, 3, 4 },
				{ "GreenWasp", 2, 2, 3 },
				{ "GreenSpider", 1, 2, 2 },
			},
		},
	},
	-- The goblins' and the Mudmasks' own camps: each guarded by its own kind
	-- only (never mixed), its big one the boss.
	{
		id = "GoblinCamp", name = "Goblin Camp", biome = "Plains", layer = "Small", weight = 1.2,
		lord = "Goblin Chief",
		garrison = {
			boss = { "GoblinOgre" },
			squad = {
				{ "Goblin", 3, 3, 4 },
				{ "GoblinBomber", 1, 1, 2 },
			},
		},
	},
	{
		id = "MudmaskVillage", name = "Mudmask Village", biome = "Plains", layer = "Small", weight = 0.8,
		lord = "Mudmask Chief",
		garrison = {
			boss = { "MudmaskBrute" },
			squad = {
				{ "Mudmask", 1, 3, 4 },
			},
		},
	},
	{
		id = "MudmaskVillageLake", name = "Mudmask Village", biome = "Lakeland", layer = "Small",
		module = "Plains", design = "MudmaskVillage", palette = "MudmaskVillage", lord = "Mudmask Chief",
		garrison = {
			boss = { "MudmaskBrute" },
			squad = {
				{ "Mudmask", 1, 3, 4 },
			},
		},
	},

	-- Desert ----------------------------------------------------------------
	{
		id = "Observatory", name = "Buried Observatory", biome = "Desert", layer = "Large",
		lord = "Warden of the Stars",
		dig = 6,
		garrison = {
			boss = { "SandSphinx", "BrassSentinel" },
			squad = {
				{ "DuneMummy", 3, 2, 3 },
				{ "ScarabBeetle", 3, 3, 4 },
				{ "SandScorpion", 2, 2, 3 },
				{ "AxeGolem", 1, 1, 1 },
			},
		},
	},
	{
		id = "Caravan", name = "Lost Caravan", biome = "Desert", layer = "Small",
		garrison = {
			squad = {
				{ "GreenRaptor", 3, 3, 4 },
				{ "SandScorpion", 2, 2, 3 },
				{ "ScarabBeetle", 2, 3, 4 },
			},
		},
	},

	-- Snow ------------------------------------------------------------------
	{
		id = "Frostwatch", name = "Frostwatch Outpost", biome = "Snow", layer = "Large",
		lord = "Frostwatch Captain",
		garrison = {
			boss = { "FrostTitan", "RimewyrmDrake" },
			squad = {
				{ "FrostfangWolf", 3, 2, 3 },
				{ "WoollyTusker", 2, 1, 2 },
				{ "Snowman", 2, 2, 3 },
				{ "RimebackYeti", 1, 1, 1 },
			},
		},
	},
	{
		id = "Expedition", name = "Frozen Expedition", biome = "Snow", layer = "Small",
		garrison = {
			squad = {
				{ "Snowman", 3, 2, 3 },
				{ "FrostfangWolf", 2, 2, 3 },
			},
		},
	},

	-- Hallow ----------------------------------------------------------------
	{
		id = "Conservatory", name = "Shattered Conservatory", biome = "Hallow", layer = "Large",
		lord = "Last Gardener",
		garrison = {
			boss = { "Seraph", "MoonmothMatriarch" },
			squad = {
				{ "Pixie", 3, 3, 4 },
				{ "StarhornUnicorn", 3, 1, 2 },
				{ "Shrike", 2, 1, 2 },
				{ "LumenOwl", 1, 1, 2 },
			},
		},
	},
	{
		id = "PearlCircle", name = "Pearl Circle", biome = "Hallow", layer = "Small",
		garrison = {
			squad = {
				{ "Pixie", 3, 3, 4 },
				{ "StarhornUnicorn", 2, 1, 2 },
			},
		},
	},

	-- Crimson ---------------------------------------------------------------
	{
		id = "Reliquary", name = "Bone Reliquary", biome = "Crimson", layer = "Large",
		lord = "Keeper of the Bones",
		ground = { trim = 0.1, maxRelief = 8, outlierRelief = 24 },
		garrison = {
			boss = { "Heartbeast", "PinkyDemon" },
			squad = {
				{ "CrimsonThrall", 3, 2, 3 },
				{ "Gorehound", 3, 2, 3 },
				{ "BloodTick", 2, 3, 4 },
				{ "SpottedDemon", 1, 1, 1 },
			},
		},
	},
	{
		id = "MarrowPit", name = "Marrow Pit", biome = "Crimson", layer = "Small",
		dig = 4,
		garrison = {
			squad = {
				{ "BloodTick", 3, 3, 4 },
				{ "EvilRat", 2, 3, 4 },
				{ "Gorehound", 2, 2, 2 },
			},
		},
	},

	-- Corruption ------------------------------------------------------------
	{
		id = "Cloister", name = "Blighted Cloister", biome = "Corruption", layer = "Large",
		lord = "Abbot of Blight",
		ground = { trim = 0.1, maxRelief = 8, outlierRelief = 24 },
		garrison = {
			boss = { "AshenLich", "Gloomrider" },
			squad = {
				{ "BlightCultist", 3, 2, 3 },
				{ "RotGrub", 2, 3, 4 },
				{ "SpottedDemon", 2, 1, 2 },
				{ "RotCentipede", 1, 1, 2 },
			},
		},
	},
	{
		id = "Waystone", name = "Cultist Waystones", biome = "Corruption", layer = "Small",
		garrison = {
			squad = {
				{ "BlightCultist", 3, 2, 3 },
				{ "ZombieRat", 2, 3, 4 },
				{ "RotGrub", 2, 2, 4 },
			},
		},
	},

	-- =======================================================================
	-- UNDERGROUND. `biome` is the cave area: "Caves" or a cave biome.
	-- =======================================================================

	-- Camps, one per cave area -----------------------------------------------
	{
		id = "ProspectorCamp", name = "Prospector's Camp", biome = "Caves", layer = "CaveSmall", module = "CaveCamps",
		garrison = { squad = {
			{ "GreenSpider", 3, 2, 3 }, { "RockjawMole", 3, 1, 2 }, { "BatMutant", 2, 2, 3 },
			{ "PillBug", 2, 2, 3 }, { "LanternAngler", 1, 1, 2 },
		} },
	},
	{
		id = "MossbedCamp", name = "Mossbed Camp", biome = "LushHollow", layer = "CaveSmall", module = "CaveCamps",
		garrison = { squad = {
			{ "VineLurker", 3, 1, 2 }, { "GreenSlime", 3, 2, 3 }, { "PillBug", 2, 2, 3 },
			{ "GlowMoth", 2, 2, 3 }, { "GreenSpider", 1, 2, 2 },
		} },
	},
	{
		id = "SporeCamp", name = "Spore Gatherer's Camp", biome = "MushroomGrotto", layer = "CaveSmall", module = "CaveCamps",
		garrison = { squad = {
			{ "Shroomling", 3, 2, 3 }, { "GlowMoth", 2, 2, 3 }, { "BlueSlime", 2, 2, 3 }, { "LanternAngler", 1, 1, 2 },
		} },
	},
	{
		id = "ClimberCamp", name = "Frozen Climbers' Camp", biome = "GlacialRift", layer = "CaveSmall", module = "CaveCamps",
		garrison = { squad = {
			{ "GlacierCrab", 3, 2, 3 }, { "FrostfangWolf", 2, 1, 2 }, { "BatMutant", 2, 2, 3 },
		} },
	},
	{
		id = "ForgeCamp", name = "Ashen Forge Camp", biome = "MagmaDepths", layer = "CaveSmall", module = "CaveCamps",
		garrison = { squad = {
			{ "EmberImp", 3, 2, 3 }, { "MagmaSalamander", 3, 1, 2 }, { "EmberBeetle", 2, 2, 3 }, { "PitDevil", 1, 1, 1 },
		} },
	},
	{
		id = "CutterCamp", name = "Crystal Cutters' Camp", biome = "PrismaticGeode", layer = "CaveSmall", module = "CaveCamps",
		garrison = { squad = {
			{ "CrystalMite", 3, 2, 4 }, { "PrismBeetle", 3, 1, 2 }, { "Shardstinger", 2, 1, 2 }, { "RainbowSlime", 1, 1, 2 },
		} },
	},

	-- Mid-size: outposts, shrines, dens ---------------------------------------
	{
		id = "OutpostCaves", name = "Miner's Outpost", biome = "Caves", layer = "CaveMid",
		module = "CaveHalls", design = "MinersOutpost", lord = "Outpost Overseer",
		garrison = {
			boss = { "CaveTroll" },
			squad = {
				{ "GreenSpider", 3, 2, 3 }, { "RockjawMole", 3, 1, 2 }, { "BatMutant", 2, 2, 3 },
				{ "LanternAngler", 2, 1, 2 }, { "PillBug", 1, 2, 3 },
			},
		},
	},
	{
		id = "OutpostMagma", name = "Miner's Outpost", biome = "MagmaDepths", layer = "CaveMid",
		module = "CaveHalls", design = "MinersOutpost", lord = "Forgemaster of the Deep",
		garrison = {
			boss = { "LavaGolem" },
			squad = {
				{ "EmberImp", 3, 2, 3 }, { "MagmaSalamander", 3, 1, 2 }, { "EmberBeetle", 2, 2, 3 }, { "PitDevil", 1, 1, 1 },
			},
		},
	},
	{
		id = "ShrineLush", name = "Sunken Shrine", biome = "LushHollow", layer = "CaveMid",
		module = "CaveHalls", design = "SunkenShrine", lord = "Warden of the Roots",
		garrison = {
			boss = { "AncientTreant" },
			squad = {
				{ "VineLurker", 3, 1, 2 }, { "GreenSlime", 3, 2, 3 }, { "MossTortoise", 2, 1, 1 }, { "GlowMoth", 2, 2, 3 },
			},
		},
	},
	{
		id = "ShrineGrotto", name = "Sunken Shrine", biome = "MushroomGrotto", layer = "CaveMid",
		module = "CaveHalls", design = "SunkenShrine", lord = "Warden of the Spores",
		garrison = {
			boss = { "Sporeking" },
			squad = {
				{ "Shroomling", 3, 2, 3 }, { "GlowMoth", 2, 2, 3 }, { "BlueSlime", 2, 2, 3 }, { "LanternAngler", 2, 1, 2 },
			},
		},
	},
	{
		id = "ShrineGeode", name = "Sunken Shrine", biome = "PrismaticGeode", layer = "CaveMid",
		module = "CaveHalls", design = "SunkenShrine", lord = "Prism Warden",
		garrison = {
			boss = { "GeodeGolem" },
			squad = {
				{ "CrystalMite", 3, 2, 4 }, { "PrismBeetle", 3, 1, 2 }, { "Shardstinger", 2, 1, 2 }, { "RainbowSlime", 1, 1, 2 },
			},
		},
	},
	{
		id = "DenCaves", name = "Smugglers' Den", biome = "Caves", layer = "CaveMid",
		module = "CaveHalls", design = "SmugglersDen", lord = "Smugglers' Enforcer",
		garrison = {
			boss = { "CaveTroll", "LizardWarrior" },
			squad = {
				{ "LizardWarrior", 3, 1, 2 }, { "GreenSpider", 2, 2, 3 }, { "BatMutant", 2, 2, 3 },
				{ "RockjawMole", 2, 1, 2 }, { "LanternAngler", 1, 1, 2 },
			},
		},
	},
	{
		id = "DenGlacial", name = "Smugglers' Den", biome = "GlacialRift", layer = "CaveMid",
		module = "CaveHalls", design = "SmugglersDen", lord = "Ice Smugglers' Enforcer",
		garrison = {
			boss = { "RimebackYeti", "RimewyrmDrake" },
			squad = {
				{ "FrostfangWolf", 3, 1, 2 }, { "GlacierCrab", 3, 2, 3 }, { "BatMutant", 2, 2, 3 }, { "BlizzardWraith", 1, 1, 1 },
			},
		},
	},

	-- Mineshafts: one design, any cave area -----------------------------------
	{
		id = "MineCaves", name = "Abandoned Mineshaft", biome = "Caves", layer = "Mine", chance = 0.75,
		module = "Mineshaft", design = "Mineshaft", lord = "Foreman of the Deep",
		garrison = {
			boss = { "CaveTroll" },
			squad = {
				{ "GreenSpider", 3, 2, 3 }, { "RockjawMole", 3, 1, 2 }, { "BatMutant", 3, 2, 3 },
				{ "PillBug", 2, 2, 3 }, { "LanternAngler", 2, 1, 2 },
			},
		},
	},
	{
		id = "MineLush", name = "Abandoned Mineshaft", biome = "LushHollow", layer = "Mine", chance = 0.75,
		module = "Mineshaft", design = "Mineshaft", lord = "Rootbound Foreman",
		garrison = {
			boss = { "AncientTreant" },
			squad = {
				{ "VineLurker", 3, 1, 2 }, { "GreenSlime", 3, 2, 3 }, { "PillBug", 2, 2, 3 },
				{ "GlowMoth", 2, 2, 3 }, { "MossTortoise", 1, 1, 1 },
			},
		},
	},
	{
		id = "MineGrotto", name = "Abandoned Mineshaft", biome = "MushroomGrotto", layer = "Mine", chance = 0.75,
		module = "Mineshaft", design = "Mineshaft", lord = "Sporebound Foreman",
		garrison = {
			boss = { "Sporeking" },
			squad = {
				{ "Shroomling", 3, 2, 3 }, { "GlowMoth", 2, 2, 3 }, { "BlueSlime", 2, 2, 3 },
				{ "LanternAngler", 2, 1, 2 }, { "BatMutant", 1, 2, 3 },
			},
		},
	},
	{
		id = "MineGlacial", name = "Abandoned Mineshaft", biome = "GlacialRift", layer = "Mine", chance = 0.75,
		module = "Mineshaft", design = "Mineshaft", lord = "Frozen Foreman",
		garrison = {
			boss = { "RimebackYeti" },
			squad = {
				{ "GlacierCrab", 3, 2, 3 }, { "FrostfangWolf", 2, 1, 2 }, { "BatMutant", 3, 2, 3 },
			},
		},
	},
	{
		id = "MineMagma", name = "Abandoned Mineshaft", biome = "MagmaDepths", layer = "Mine", chance = 0.75,
		module = "Mineshaft", design = "Mineshaft", lord = "Cinder Foreman",
		garrison = {
			boss = { "LavaGolem" },
			squad = {
				{ "EmberImp", 3, 2, 3 }, { "MagmaSalamander", 3, 1, 2 }, { "EmberBeetle", 2, 2, 3 }, { "PitDevil", 1, 1, 1 },
			},
		},
	},
	{
		id = "MineGeode", name = "Abandoned Mineshaft", biome = "PrismaticGeode", layer = "Mine", chance = 0.75,
		module = "Mineshaft", design = "Mineshaft", lord = "Crystal Foreman",
		garrison = {
			boss = { "GeodeGolem" },
			squad = {
				{ "CrystalMite", 3, 2, 4 }, { "PrismBeetle", 3, 1, 2 }, { "Shardstinger", 2, 1, 2 },
			},
		},
	},
}

LandmarkConfig.ById = {}
for index, kind in ipairs(LandmarkConfig.Kinds) do
	assert(LandmarkConfig.ById[kind.id] == nil, "[LandmarkConfig] duplicate id " .. kind.id)
	assert(LandmarkConfig.Layers[kind.layer], "[LandmarkConfig] " .. kind.id .. " names an unknown layer")
	kind.index = index
	kind.chance = kind.chance or 1
	kind.weight = kind.weight or 1
	kind.dig = kind.dig or 0
	kind.module = kind.module or kind.biome
	kind.design = kind.design or kind.id
	kind.palette = kind.palette or kind.id
	kind.cave = LandmarkConfig.Layers[kind.layer].cave == true
	LandmarkConfig.ById[kind.id] = kind
end

for index, name in ipairs(LandmarkConfig.LayerOrder) do
	for _, other in ipairs(LandmarkConfig.Layers[name].avoid or {}) do
		assert(table.find(LandmarkConfig.LayerOrder, other) < index, "[LandmarkConfig] " .. name .. " avoids " .. other .. ", which must be planned first")
	end
end

return LandmarkConfig
