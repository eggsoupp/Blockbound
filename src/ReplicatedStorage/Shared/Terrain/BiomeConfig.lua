--[[
	BiomeConfig

	Which biomes exist, how much of the world each gets, what landforms each
	contains, which ones must stay apart, and what shape the ground takes.

	HOW THE SURFACE IS LAID OUT

	The world is cut into REGION CELLS on a jittered grid (RegionCellBlocks).
	BiomeLayout plans the whole grid once from the seed, before any chunk is
	built, and BiomeMap blends the cells around each column:

	  terrain biome  Plains, Snow, Desert, Hallow. Plains is the fabric; the
	                 others are grown as whole regions of several cells, so a
	                 biome is broad and contiguous rather than a scatter.
	  landform       each cell of a region is one of its biome's `landforms`
	                 (Snow: Snowfield, Ice Basin, Frost Peaks). Every region
	                 gets all of its biome's landforms, placed where the shared
	                 geography suits them, so one region shows the whole biome.
	  infection      Corruption and Crimson are grown as regions too, but OVER
	                 the terrain layer: an infected desert keeps its dunes and
	                 sandstone and is reshaped and recoloured (see INFECTIONS).
	                 The column still reports "Corruption" or "Crimson" as its
	                 biome, which is what enemies, skies and caves read.

	Three separate dials:

	  RegionCellBlocks / RegionCells   how big a region is
	  share                            how much of the world a biome gets
	  climate + `prefers`              where it is placed

	ADDING A BIOME
	  1. Add an entry to Definitions (with at least one landform).
	  2. Add its name to Order.
	  3. Give it a share and a row in Regions.
	The generator has no per-biome branches.

	UNITS
	  every height, amplitude and line : blocks
]]

local TerrainFolder = script.Parent
local LandformConfig = require(TerrainFolder:WaitForChild("LandformConfig"))

local BiomeConfig = {}

-- ===========================================================================
-- REGIONS  (how big a biome is, and how much of the world it gets)
-- ===========================================================================

-- One region cell. A landform zone is at least one cell, so this is also the
-- smallest landform: 560 blocks is 2,240 studs, a couple of minutes on foot.
BiomeConfig.RegionCellBlocks = 560

--[[
	How far a region's site may sit from the centre of its cell, as a fraction.

	A CORRECTNESS bound, not a style knob. A column only tests the 3x3 cells
	around it, so no site outside that window may ever be close enough to
	deserve weight (see validate). The grid is hidden by the domain warp below,
	which displaces the whole lookup by hundreds of blocks.
]]
BiomeConfig.RegionJitter = 0.15

-- How wide a border is, in blocks. Every terrain number cross-fades over it,
-- which is what makes the approach to a mountain region foothills, not a wall.
BiomeConfig.RegionBlendBlocks = 200

--[[
	What the planner aims for, per biome.

	  share    fraction of the land cells outside the starting Plains. Plains
	           takes whatever is left, which keeps it the most common.
	  regions  how many separate regions the share is split into. More regions
	           means the biome is met more often; fewer means bigger ones.
	  minCells a region smaller than this is not worth finding and is dropped
	  minDistanceBlocks  no cell of this biome has its site nearer the world
	           spawn than this (the starting Plains is larger still, see
	           TerrainConfig.SpawnPlainsRadiusBlocks)

	Rough order, most common first: Plains, then Snow and Desert, then
	Corruption and Crimson, then Hallow. Infections are laid over the terrain
	layer, so a tenth of the world infected comes out of Plains, Snow and
	Desert in proportion; Snow and Desert are given a little extra for it.

	Counts are jittered per seed (ShareJitter), so equal shares do not mean
	equal counts in every world.
]]
BiomeConfig.Regions = {
	-- `climate` is where a region is seeded: weights on the cell's temperature
	-- and humidity (0..1 each). Snow takes the coldest cells, Desert the
	-- hottest and driest. A biome without one is placed by chance alone.
	Snow = {
		share = 0.19, regions = 2, minCells = 5, minDistanceBlocks = 1150,
		climate = { temperature = -1 },
	},
	Desert = {
		share = 0.19, regions = 2, minCells = 5, minDistanceBlocks = 1150,
		climate = { temperature = 1, humidity = -0.5 },
	},
	Hallow = { share = 0.065, regions = 1, minCells = 5, minDistanceBlocks = 1400 },
	Corruption = { share = 0.10, regions = 1, minCells = 5, minDistanceBlocks = 1400 },
	Crimson = { share = 0.10, regions = 1, minCells = 5, minDistanceBlocks = 1400 },
}

-- Each biome's cell count is scaled by a per-seed factor in 1 +- this.
BiomeConfig.ShareJitter = 0.15

-- A biome split into two regions gives the first this fraction of its cells,
-- drawn per seed between the two numbers.
BiomeConfig.RegionSplit = { 0.5, 0.64 }

--[[
	Which biomes must not be neighbours, as a gap in whole cells.

	  gap = 1   the two never occupy adjacent cells (diagonals included)
	  gap = 2   at least two clean cells between them: 1,100 blocks on the
	            grid and never less than about 600 on the ground after the
	            warp, with ordinary terrain in between

	Corruption and Crimson keep the widest gap: their visible influence ends
	at the edge of their cells' blend band, so two clean cells is several
	hundred blocks of untouched ground between the two at the closest.
]]
BiomeConfig.Separation = {
	{ a = "Corruption", b = "Crimson", gap = 2 },
	{ a = "Desert", b = "Snow", gap = 1 },
	{ a = "Hallow", b = "Corruption", gap = 1 },
	{ a = "Hallow", b = "Crimson", gap = 1 },
}

-- ===========================================================================
-- CLIMATE  (where a region is placed)
-- ===========================================================================
-- Two slow fields, read at cell sites only. Snow regions are seeded on the
-- coldest cells and deserts on the hottest and driest, so the two sit at
-- opposite ends of the world. High ground is colder (the lapse), which is
-- what puts the snow country on the ground the mountains already stand on.

BiomeConfig.ClimateScaleBlocks = 1500
BiomeConfig.ClimateOctaves = 1
BiomeConfig.ClimatePersistence = 0.5
BiomeConfig.ClimateContrast = 1.75
BiomeConfig.TemperatureBias = -0.02
BiomeConfig.HumidityBias = 0.0
BiomeConfig.TemperatureLapseRate = 0.34
BiomeConfig.HumidityLowlandBias = 0.13

--[[
	Domain warp, at two scales.

	CONTINENTAL warp displaces the cell lookup by hundreds of blocks, which is
	what turns a grid of cells into long, interlocking, organic territories.
	BORDER warp is a couple of dozen blocks at a 150-block scale and only
	roughens the last stretch of an edge.

	Strength has to stay well under the scale or the map folds back on itself.
]]
BiomeConfig.ClimateWarpScaleBlocks = 2025
BiomeConfig.ClimateWarpStrengthBlocks = 495
BiomeConfig.BorderWarpScaleBlocks = 150
BiomeConfig.BorderWarpStrengthBlocks = 22

-- MEANDER warp sits between the two: about the size of a region cell, so a
-- border bends several times along one cell's edge. Without it a region is a
-- union of nearly square cells and its borders run straight for 500 blocks.
BiomeConfig.MeanderWarpScaleBlocks = 460
BiomeConfig.MeanderWarpStrengthBlocks = 175

-- ===========================================================================
-- TRANSITIONS  (how a border looks on the ground)
-- ===========================================================================

--[[
	Heights always cross-fade over RegionBlendBlocks. The biome a column
	REPORTS changes where the two biomes' weights cross: a clean line, so a
	region is one piece. The SURFACE (blocks, and so what grows) changes along
	a line of its own that is bent by the land it runs over:

	  Lean     each biome may prefer high or low ground (`altitudeLean`), so
	           snow runs out along ridges and stops short in valleys, and sand
	           pools in hollows before it takes the crests.
	  Patches  a coherent noise moves the line by up to PatchStrength, so the
	           last stretch interleaves in patches a few dozen blocks across
	           rather than block by block.
	  Sharpen  on a river bank or a cliff face both are scaled down, so the
	           change follows the bank or the cliff instead of wandering.

	Inside TransitionBand of the line the surface is the pair's transition
	block if it has one (TransitionBlocks), which is the grass drying out
	before the sand starts.
]]
BiomeConfig.Transition = {
	LeanStrength = 0.30,
	PatchStrength = 0.14,
	-- The transition block has patches of its own on top of that.
	MaterialPatchStrength = 0.14,
	SharpenOnBanks = 0.75,
	TransitionBand = 0.14,
}

-- Keyed "A|B": what biome A's ordinary top block becomes just before B.
BiomeConfig.TransitionBlocks = {
	["Plains|Desert"] = "DryGrass",
	["Plains|Snow"] = "FrostGrass",
}

-- ===========================================================================
-- VARIANTS  (sub-regions that differ in what grows: forests within Plains)
-- ===========================================================================

BiomeConfig.VariantScaleBlocks = 260
BiomeConfig.VariantOctaves = 2
BiomeConfig.VariantPersistence = 0.45
BiomeConfig.VariantEdgeJitter = 0.04

-- ===========================================================================
-- BIOME DEFINITIONS
-- ===========================================================================
--
-- IDENTITY
--  topBlock         block name for the exposed surface layer
--  underBlock       the few layers of soil beneath it
--  stoneBlock       the biome's own stone below the soil, and what its bare
--                   ridges and cold shores show. Left out = plain stone
--  structureDensity global multiplier on structures rolled in this biome
--  altitudeLean     -1..1, how the biome's EDGE follows the land: positive
--                   reaches along high ground, negative along low ground
--  variants         optional sub-regions that differ in what grows
--  landforms        the biome's terrain types (see below)
--  infection        true for Corruption and Crimson (see INFECTIONS)
--
-- TERRAIN PROFILE
--  Every number here scales a field shared by the whole world (see Landform)
--  and is blended with the neighbouring cells, so a mountain range crosses a
--  border and tapers instead of stopping at it. A landform overrides any of
--  them for its own cells.
--
--  baseHeight         the height the ground averages at a neutral continent
--  continentAmplitude how far the slowest field moves it, up and down
--  hillAmplitude      rolling relief, centred on baseHeight
--  rangeBias          shifts along the mountain-belt ramp: positive gets more
--                     of the shared ranges, negative fewer
--  mountainAmplitude  how much of the ridged mountain field shows
--  ridgeSharpness     exponent on the ridge. Low is massive, high is spiky
--  roughness          per-block jitter
--  cliffStrength      0..1, how far the mountain term is terraced into cliffs
--  duneAmplitude      height of long parallel dune crests
--  frost              0..1. Above 0.5 standing water freezes into an ice
--                     sheet; near 1 low ground shows bare ice
--  riverAffinity      multiplier on river width. 0 is a biome with none
--  lakeAffinity       multiplier on standing water
--  landmarkAffinity   multiplier on rare large features
--  aridity            0..1. Gates the landmarks that only belong in dry country
--  snowLine           height above which the surface goes white regardless
--
-- LANDFORMS
--  name     stable id (never shown)
--  label    what the player is told the place is called
--  weight   relative share of the biome's cells
--  minDistanceBlocks  (fallback biome only) no cell of this landform has
--           its site nearer the world spawn than this
--  prefers  { range = , continent = , basin = , continentNear = { v, w } }
--           where in the shared geography it is placed: mountains where
--           the ranges already run, basins on low ground. continentNear
--           asks for a continent value near v (0.46 is neutral) rather than
--           the lowest there is, which is under the sea
--  ...      any terrain profile field
--
-- Block names must exist in ReplicatedStorage.TerrainAssets.Blocks or in
-- SurfaceBlockConfig (which builds a placeholder and says which model to add).

BiomeConfig.Definitions = {
	--[[
		Home, and the fabric of the world. Three kinds of country: open meadow
		with long sightlines, rolling wooded hills, and low lakeland where the
		water gathers (which is also where the old Swamp's reeds, bamboo and
		wading creatures live now).
	]]
	Plains = {
		topBlock = "Grass",
		underBlock = "Dirt",
		structureDensity = 1.0,
		altitudeLean = 0,

		baseHeight = 56,
		continentAmplitude = 70,
		hillAmplitude = 26,
		rangeBias = 0.05,
		-- Kept under LandformConfig.RockMinMountainAmplitude so grass stays grass.
		mountainAmplitude = 14,
		ridgeSharpness = 1.75,
		roughness = 1.2,
		cliffStrength = 0.0,
		riverAffinity = 1.15,
		lakeAffinity = 1.15,
		landmarkAffinity = 1.0,
		aridity = 0.10,
		snowLine = 170,

		landforms = {
			{
				name = "Meadow", label = "Meadow", weight = 1.25,
				hillAmplitude = 15, mountainAmplitude = 6, rangeBias = -0.05, roughness = 1.0,
			},
			{
				name = "Hills", label = "Rolling Hills", weight = 1.0,
				prefers = { range = 1 },
				baseHeight = 58, hillAmplitude = 34, mountainAmplitude = 20, rangeBias = 0.12,
				roughness = 1.3,
			},
			{
				name = "Lakeland", label = "Lakeland", weight = 0.55,
				prefers = { continentNear = { 0.40, 2 }, basin = 0.6 },
				-- Not in the starting area: the creatures of the old Swamp live
				-- here (EnemyConfig `spawnBiomes = { "Lakeland" }`).
				minDistanceBlocks = 1500,
				baseHeight = 52, continentAmplitude = 50, hillAmplitude = 16, mountainAmplitude = 4,
				rangeBias = -0.1, riverAffinity = 1.4, lakeAffinity = 2.0,
			},
		},

		--[[
			Oak woodland, birch woodland, and open ground between them. Open is
			weighted heaviest on purpose: the clearings are what make the woods
			read as woods, and they are where there is room to build.
		]]
		variants = {
			{ name = "OakForest", weight = 1.0, structureDensity = 1.35 },
			{ name = "BirchForest", weight = 0.85, structureDensity = 1.25 },
			{ name = "Open", weight = 1.5, structureDensity = 0.06 },
		},
	},

	--[[
		Three deserts in one: rolling dunes, open gravel flats you can see
		across, and wind-carved sandstone ridges that stand over both.
	]]
	Desert = {
		topBlock = "Sand",
		underBlock = "Sandstone",
		stoneBlock = "Sandstone",
		structureDensity = 0.22,
		-- Sand settles in the low ground first.
		altitudeLean = -0.5,

		baseHeight = 53,
		continentAmplitude = 58,
		hillAmplitude = 30,
		rangeBias = -0.02,
		mountainAmplitude = 20,
		ridgeSharpness = 2.4,
		roughness = 2.0,
		cliffStrength = 0.60,
		riverAffinity = 0.35,
		lakeAffinity = 0.35,
		landmarkAffinity = 1.30,
		aridity = 1.0,
		snowLine = 260,

		landforms = {
			{
				name = "Dunes", label = "Dunes", weight = 1.3,
				hillAmplitude = 22, mountainAmplitude = 8, cliffStrength = 0, roughness = 1.3,
				duneAmplitude = 8,
			},
			{
				name = "GravelFlats", label = "Gravel Flats", weight = 0.8,
				prefers = { continentNear = { 0.42, 2 }, range = -0.6 },
				topBlock = "Gravel",
				baseHeight = 50, hillAmplitude = 6, mountainAmplitude = 0, rangeBias = -0.3,
				roughness = 0.5, cliffStrength = 0, landmarkAffinity = 0.4,
			},
			{
				name = "SandstoneRidges", label = "Sandstone Ridges", weight = 0.9,
				prefers = { range = 1, continent = 0.4 },
				baseHeight = 58, hillAmplitude = 18, mountainAmplitude = 54, rangeBias = 0.42,
				ridgeSharpness = 1.7, cliffStrength = 0.9, roughness = 1.2, duneAmplitude = 2,
				landmarkAffinity = 1.6,
			},
		},
	},

	--[[
		The cold country: a broad snowfield, an icy basin of exposed ice and
		frozen pools, and tall mountains with rocky faces and white peaks.

		Where a range RUNS still comes from the shared ridged field, so the
		same range continues out of the peaks and dies away across the
		snowfield and whatever the region borders. The landforms only decide
		how much of it shows.
	]]
	Snow = {
		topBlock = "Snow",
		underBlock = "Dirt",
		structureDensity = 0.40,
		-- Snow runs out along the high ground and stops short in valleys.
		altitudeLean = 0.8,

		baseHeight = 63,
		continentAmplitude = 82,
		hillAmplitude = 34,
		rangeBias = 0.13,
		mountainAmplitude = 96,
		ridgeSharpness = 1.12,
		roughness = 1.2,
		cliffStrength = 0.50,
		riverAffinity = 0.95,
		lakeAffinity = 0.95,
		landmarkAffinity = 1.50,
		aridity = 0.20,
		snowLine = 78,
		frost = 0.3,

		landforms = {
			{
				name = "Snowfield", label = "Snowfield", weight = 1.2,
				baseHeight = 62, continentAmplitude = 60, hillAmplitude = 11, mountainAmplitude = 8,
				rangeBias = -0.25, roughness = 0.7, cliffStrength = 0, lakeAffinity = 0.6,
				landmarkAffinity = 0.3, frost = 0.35,
			},
			{
				name = "IceBasin", label = "Ice Basin", weight = 0.8,
				prefers = { continentNear = { 0.42, 2 }, range = -0.6, basin = 0.6 },
				baseHeight = 51, continentAmplitude = 40, hillAmplitude = 7, mountainAmplitude = 0,
				rangeBias = -0.4, roughness = 0.5, cliffStrength = 0, riverAffinity = 1.2,
				lakeAffinity = 2.2, landmarkAffinity = 0, frost = 1.0,
			},
			{
				name = "Peaks", label = "Frost Peaks", weight = 1.0,
				prefers = { range = 1, continent = 0.5 },
				baseHeight = 68, continentAmplitude = 60, hillAmplitude = 30, mountainAmplitude = 104,
				rangeBias = 0.42, ridgeSharpness = 1.1, cliffStrength = 0.55, lakeAffinity = 0.7,
				landmarkAffinity = 1.6, frost = 0.5,
			},
		},
	},

	-- Bright and strange: gentle pearl-coloured glades, and a district of
	-- tall narrow spires standing out of them.
	Hallow = {
		topBlock = "HallowedDirt",
		underBlock = "HallowedStone",
		stoneBlock = "HallowedStone",
		structureDensity = 0.40,
		altitudeLean = 0,

		baseHeight = 56,
		continentAmplitude = 68,
		hillAmplitude = 27,
		rangeBias = 0.05,
		mountainAmplitude = 46,
		ridgeSharpness = 1.95,
		roughness = 1.3,
		cliffStrength = 0.25,
		riverAffinity = 1.05,
		lakeAffinity = 1.10,
		landmarkAffinity = 1.20,
		aridity = 0.20,
		snowLine = 168,

		landforms = {
			{
				name = "Glades", label = "Hallowed Glades", weight = 1.3,
				hillAmplitude = 22, mountainAmplitude = 12, cliffStrength = 0,
			},
			{
				name = "Spires", label = "Crystal Spires", weight = 1.0,
				prefers = { range = 1 },
				baseHeight = 58, mountainAmplitude = 76, rangeBias = 0.36, ridgeSharpness = 2.8,
				cliffStrength = 0.3, landmarkAffinity = 1.5,
			},
		},
	},

	--[[
		INFECTIONS

		Corruption and Crimson do not have terrain of their own. They take
		over whatever they are laid on and change it:

		  CORRUPTION  cuts. It creeps in through sheltered hollows first, and
		              deeper in splits the high ground with narrow chasms and
		              raises thorn spires on the crests.
		  CRIMSON     swells. It shows first on exposed crests and faces, and
		              deeper in raises round boils, opens maws in some of them
		              and runs raised veins of crimson stone across the ground.

		topBlock / underBlock / stoneBlock are what infected grassland uses;
		`blocks` maps every other host block to its infected form, so a
		corrupted desert is corrupted sand over corrupted sandstone.

		  creepLean    which ground the edge takes first: negative = hollows,
		               positive = crests (same sign convention as altitudeLean)
		  prefix       put before the host landform's label ("Corrupted Dunes")
		  treatment    the landform numbers, read by Landform
	]]
	Crimson = {
		infection = true,
		prefix = "Crimson",
		topBlock = "CrimsonDirt",
		underBlock = "CrimsonStone",
		stoneBlock = "CrimsonStone",
		structureDensity = 0.28,
		creepLean = 0.55,
		blocks = {
			Grass = "CrimsonDirt", Dirt = "CrimsonStone", DryGrass = "CrimsonDirt",
			Sand = "CrimsonSand", Sandstone = "CrimsonSandstone", Gravel = "CrimsonStone",
			Snow = "CrimsonSnow", FrostGrass = "CrimsonSnow", Ice = "CrimsonIce", Stone = "CrimsonStone",
		},
		treatment = {
			kind = "Swell",
			roughness = 0.8,
			-- Boils: round mounds on a cell grid.
			cellBlocks = 34, chance = 0.6, radiusMin = 7, radiusMax = 13, lift = 0.55,
			-- Share of boils with a maw sunk in the crown, and how deep.
			mawChance = 0.3, mawDepth = 9,
			-- Veins: raised lines of stone following the creases of a noise field.
			lineScaleBlocks = 96, lineWidth = 0.05, lineHeight = 2.5,
		},
	},

	Corruption = {
		infection = true,
		prefix = "Corrupted",
		topBlock = "CorruptedDirt",
		underBlock = "CorruptedStone",
		stoneBlock = "CorruptedStone",
		structureDensity = 0.28,
		creepLean = -0.55,
		blocks = {
			Grass = "CorruptedDirt", Dirt = "CorruptedStone", DryGrass = "CorruptedDirt",
			Sand = "CorruptedSand", Sandstone = "CorruptedSandstone", Gravel = "CorruptedStone",
			Snow = "CorruptedSnow", FrostGrass = "CorruptedSnow", Ice = "CorruptedIce", Stone = "CorruptedStone",
		},
		treatment = {
			kind = "Cut",
			roughness = 1.4,
			-- Thorn spires: narrow cones on a cell grid, on high ground.
			cellBlocks = 44, chance = 0.45, radiusMin = 4, radiusMax = 7, lift = 3.4,
			-- Chasms: narrow cuts following the creases of a noise field, only
			-- through ground that stands this far above the valley floors.
			lineScaleBlocks = 120, lineWidth = 0.055, lineDepth = 22, lineMinRise = 5,
		},
	},
}

-- Iteration order for everything a column can report. Deterministic ordering
-- matters for tie-breaking.
BiomeConfig.Order = { "Plains", "Desert", "Snow", "Hallow", "Crimson", "Corruption" }

-- Used when a lookup somehow fails, for the starting area and as the fabric.
BiomeConfig.Fallback = "Plains"

--[[
	Biomes that no longer generate. New worlds never produce these names; the
	table is only for data written before they were removed (a saved bestiary
	or quest entry, a cave plan cached by name), which resolves to the biome
	given here instead of to nothing.

	Swamp was removed in the surface revamp of November 2026: its low wet
	ground became Plains' Lakeland landform.
]]
BiomeConfig.Legacy = {
	Swamp = "Plains",
}

-- A biome name as new worlds know it: itself, or a legacy name's successor.
function BiomeConfig.resolveName(biomeName)
	if BiomeConfig.Definitions[biomeName] then
		return biomeName
	end
	return BiomeConfig.Legacy[biomeName] or BiomeConfig.Fallback
end

-- The stone a biome's ground is made of, or `default` for a biome that names
-- none (and for a name that is not a biome at all, such as the Island's).
function BiomeConfig.stoneFor(biomeName, default)
	local def = BiomeConfig.Definitions[biomeName]
	return (def and def.stoneBlock) or default
end

-- Every biome-specific stone block name, as a set.
function BiomeConfig.stoneBlocks()
	local set = {}
	for _, def in pairs(BiomeConfig.Definitions) do
		if def.stoneBlock then
			set[def.stoneBlock] = true
		end
	end
	return set
end

--[[
	Every terrain-profile field, with the default used when a biome omits it.
	Read by BiomeMap when it flattens the definitions into arrays, and by
	validate below, so a new knob is added in exactly one place.
]]
BiomeConfig.TerrainDefaults = {
	baseHeight = 54,
	continentAmplitude = 62,
	hillAmplitude = 22,
	rangeBias = 0.0,
	mountainAmplitude = 6,
	ridgeSharpness = 1.6,
	roughness = 1.0,
	cliffStrength = 0.0,
	duneAmplitude = 0.0,
	frost = 0.0,
	riverAffinity = 1.0,
	lakeAffinity = 1.0,
	landmarkAffinity = 1.0,
	aridity = 0.0,
	snowLine = 200,
}

-- Structural sanity check. Runs at BiomeMap.init.
function BiomeConfig.validate()
	assert(#BiomeConfig.Order > 0, "[BiomeConfig] Order is empty")

	--[[
		THE 3x3 WINDOW BOUND.

		A column only looks at the nine region cells around it. That is sound
		only while every cell outside the window is provably too far to earn
		any weight; otherwise a cell jumps in at full strength as it enters the
		window and the map grows a seam along every cell boundary.
	]]
	local jitter = BiomeConfig.RegionJitter
	assert(
		jitter >= 0 and jitter < 0.5,
		"[BiomeConfig] RegionJitter is a fraction of a cell and must be under 0.5"
	)

	local nearestOutside = (1.5 - jitter) * BiomeConfig.RegionCellBlocks
	local furthestInside = math.sqrt(2) * (0.5 + jitter) * BiomeConfig.RegionCellBlocks
	local room = nearestOutside - furthestInside
	assert(
		BiomeConfig.RegionBlendBlocks < room,
		string.format(
			"[BiomeConfig] RegionBlendBlocks (%d) must stay under %.0f at RegionCellBlocks %d "
				.. "and RegionJitter %.2f, or a region cell outside the 3x3 window a column "
				.. "tests can still deserve weight and the biome map seams along the grid.",
			BiomeConfig.RegionBlendBlocks, room, BiomeConfig.RegionCellBlocks, jitter
		)
	)

	local fallback = BiomeConfig.Definitions[BiomeConfig.Fallback]
	assert(fallback and not fallback.infection, "[BiomeConfig] Fallback must be a terrain biome")
	assert(
		BiomeConfig.Regions[BiomeConfig.Fallback] == nil,
		"[BiomeConfig] the Fallback biome takes what is left and has no Regions row"
	)

	local totalShare = 0
	for name, row in pairs(BiomeConfig.Regions) do
		local def = BiomeConfig.Definitions[name]
		assert(def, string.format("[BiomeConfig] Regions names an unknown biome '%s'", name))
		assert(
			type(row.share) == "number" and row.share > 0 and row.share < 1,
			string.format("[BiomeConfig] Regions.%s.share must be a fraction", name)
		)
		assert(
			type(row.regions) == "number" and row.regions >= 1 and row.regions <= 2,
			string.format("[BiomeConfig] Regions.%s.regions must be 1 or 2", name)
		)
		if not def.infection then
			totalShare += row.share
		end
	end
	assert(totalShare < 0.8, "[BiomeConfig] terrain shares leave no room for the Fallback biome")

	for name in pairs(BiomeConfig.Legacy) do
		assert(
			BiomeConfig.Definitions[name] == nil,
			string.format("[BiomeConfig] '%s' is both live and Legacy", name)
		)
	end

	for _, name in ipairs(BiomeConfig.Order) do
		local def = BiomeConfig.Definitions[name]
		assert(def, string.format("[BiomeConfig] '%s' is in Order but has no definition", name))
		assert(
			type(def.topBlock) == "string" and type(def.underBlock) == "string",
			string.format("[BiomeConfig] '%s' needs topBlock and underBlock names", name)
		)
		assert(
			def.stoneBlock == nil or (type(def.stoneBlock) == "string" and def.stoneBlock ~= ""),
			string.format("[BiomeConfig] '%s' stoneBlock must be a block name or left out", name)
		)

		if def.infection then
			assert(
				type(def.blocks) == "table" and type(def.treatment) == "table" and type(def.prefix) == "string",
				string.format("[BiomeConfig] infection '%s' needs blocks, treatment and prefix", name)
			)
			assert(
				BiomeConfig.Regions[name],
				string.format("[BiomeConfig] infection '%s' needs a Regions row", name)
			)
		else
			assert(
				type(def.landforms) == "table" and #def.landforms > 0,
				string.format("[BiomeConfig] '%s' needs at least one landform", name)
			)

			local seen = {}
			for index, landform in ipairs(def.landforms) do
				local label = string.format("[BiomeConfig] '%s' landforms[%d]", name, index)
				assert(type(landform.name) == "string" and landform.name ~= "", label .. " needs a name")
				assert(type(landform.label) == "string" and landform.label ~= "", label .. " needs a label")
				assert(not seen[landform.name], label .. " reuses the name " .. landform.name)
				seen[landform.name] = true
				assert(
					type(landform.weight) == "number" and landform.weight > 0,
					label .. " needs a positive weight"
				)

				for field in pairs(BiomeConfig.TerrainDefaults) do
					local value = landform[field]
					if value == nil then
						value = def[field]
					end
					assert(
						value == nil or type(value) == "number",
						string.format("%s %s must be a number", label, field)
					)

					if field == "cliffStrength" and value then
						assert(value >= 0 and value <= 1, label .. " cliffStrength must be a fraction")
					elseif field == "ridgeSharpness" and value then
						assert(value > 0, label .. " ridgeSharpness must be positive")
					end
				end

				--[[
					Where this landform's RIVERS sit against the sea. Every water
					level is measured down from baseHeight - hillAmplitude/2 less
					the dune troughs; at or under the sea the whole river network
					clamps to sea level and the valleys come out as flooded
					gullies. A warning: a deliberately drowned landform is a
					reasonable thing to want.
				]]
				local defaults = BiomeConfig.TerrainDefaults
				local base = landform.baseHeight or def.baseHeight or defaults.baseHeight
				local hill = landform.hillAmplitude or def.hillAmplitude or defaults.hillAmplitude
				local reference = base - hill * 0.5
				if reference <= LandformConfig.SeaLevel + 2 then
					warn(string.format(
						"%s has baseHeight %d and hillAmplitude %d, so its reference surface sits "
							.. "at %d - at or under the water table (SeaLevel %d).",
						label, base, hill, reference, LandformConfig.SeaLevel
					))
				end
			end
		end

		if def.variants ~= nil then
			assert(
				type(def.variants) == "table" and #def.variants > 0,
				string.format("[BiomeConfig] '%s' variants must be a non-empty array", name)
			)

			local seenVariant = {}
			for index, variant in ipairs(def.variants) do
				local label = string.format("[BiomeConfig] '%s' variants[%d]", name, index)
				assert(type(variant.name) == "string" and variant.name ~= "", label .. " needs a name")
				assert(not seenVariant[variant.name], label .. " reuses the name " .. variant.name)
				seenVariant[variant.name] = true
				assert(
					type(variant.weight) == "number" and variant.weight > 0,
					label .. " needs a positive weight"
				)
				assert(
					variant.structureDensity == nil
						or (type(variant.structureDensity) == "number" and variant.structureDensity >= 0),
					label .. " structureDensity must be a non-negative number"
				)
			end
		end
	end

	for name in pairs(BiomeConfig.Definitions) do
		if not table.find(BiomeConfig.Order, name) then
			warn(string.format(
				"[BiomeConfig] '%s' is defined but missing from Order, so it will never generate.",
				name
			))
		end
	end

	for index, rule in ipairs(BiomeConfig.Separation) do
		local label = string.format("[BiomeConfig] Separation[%d]", index)
		assert(BiomeConfig.Definitions[rule.a], label .. ": unknown biome " .. tostring(rule.a))
		assert(BiomeConfig.Definitions[rule.b], label .. ": unknown biome " .. tostring(rule.b))
		assert(rule.a ~= rule.b, label .. ": a and b are the same biome")
		assert(type(rule.gap) == "number" and rule.gap >= 1, label .. ": gap must be at least 1 cell")
	end
end

return BiomeConfig
