--[[
	Landform

	The geography of the world: continents, mountain ranges, dunes, rivers,
	lakes, landmarks and what an infection does to the ground it takes.
	LandformConfig holds the numbers; this holds the arithmetic.

	  Landform.init(seed)
	  Landform.setSiteProbe(fn)   -> how to ask BiomeMap what a POSITION is like
	  Landform.setTreatments(t)   -> the infections' landform numbers
	  Landform.sampleLow(bx, bz)  -> the six slow fields, for BiomeMap's lattice
	  Landform.geographyAt(x, z)  -> continent, ranges, basin, for BiomeLayout
	  Landform.detail(bx, bz)     -> per-block roughness, -1..1
	  Landform.compose(bx, bz, ...) -> land, waterTop, mountain, shoreLevel,
	                                   face, bankMix, lakeLevel, lakeReach, stone,
	                                   lakeAbove

	WHERE THIS SITS

	BiomeMap decides WHICH biome and landform a column is and blends their
	parameters; this decides what the ground actually does. Every field here is
	world-wide and shared: a biome contributes only amplitudes, so a mountain
	range crossing out of the snow does not stop at the border, it tapers.

	Everything is a pure function of (blockX, blockZ) and the seed. Nothing
	here looks at a neighbouring column, which is what lets BiomeMap cache the
	slow half on a lattice and lets any column be sampled entirely on its own.

	THE PROFILE

	`compose` needs about fifteen blended numbers. They arrive in
	Landform.Profile, a shared table BiomeMap fills in before each call.

	THE SITE PROBE

	Lakes and landmarks are OBJECTS on a cell grid rather than fields, and an
	object has to settle its properties once for its whole body: a lake has to
	choose one surface height and hold it, or the water runs downhill.

	Choosing it needs the real ground around the lake, which is a biome
	question, and BiomeMap already requires this module. So the dependency is
	inverted: BiomeMap installs a probe that fills Landform.Site with the
	blended profile of any position, and this calls it a few dozen times per
	lake cell, memoised.

	The probe must not touch Landform.Profile - it is called from inside
	compose, which is reading it.
]]

local TerrainFolder = script.Parent
local TerrainConfig = require(TerrainFolder:WaitForChild("TerrainConfig"))
local LandformConfig = require(TerrainFolder:WaitForChild("LandformConfig"))
local NoiseField = require(TerrainFolder:WaitForChild("NoiseField"))

local Landform = {}

-- ---------------------------------------------------------------------------
-- Localised config
-- ---------------------------------------------------------------------------

local MIN_HEIGHT = TerrainConfig.MinHeight
local MAX_HEIGHT = TerrainConfig.MaxHeight
local WORLD_SPAN = TerrainConfig.WorldRadiusBlocks * 2
local PLAINS_RADIUS = TerrainConfig.SpawnPlainsRadiusBlocks

local CONTINENT_SCALE = LandformConfig.ContinentScaleBlocks
local CONTINENT_CONTRAST = LandformConfig.ContinentContrast
local CONTINENT_PIVOT = LandformConfig.ContinentPivot
local RANGE_SCALE = LandformConfig.RangeScaleBlocks
local RANGE_CONTRAST = LandformConfig.RangeContrast
local RANGE_THRESHOLD = LandformConfig.RangeThreshold
local RANGE_FEATHER = LandformConfig.RangeFeather
local MOUNTAIN_SCALE = LandformConfig.MountainScaleBlocks
local MOUNTAIN_GAIN = LandformConfig.MountainGain
local MOUNTAIN_LIFT = LandformConfig.MountainContinentLift
local HILL_SCALE = LandformConfig.HillScaleBlocks
local HILL_CONTRAST = LandformConfig.HillContrast
local DETAIL_SCALE = LandformConfig.DetailScaleBlocks

local INV_DUNE_WAVELENGTH = 1 / LandformConfig.DuneWavelengthBlocks
local DUNE_WANDER = LandformConfig.DuneWander
local DUNE_TROUGH = LandformConfig.DuneTrough

local RIVER_SCALE = LandformConfig.RiverScaleBlocks
local RIVER_GAIN = LandformConfig.RiverGain
local RIVER_WIDTH_HIGH = LandformConfig.RiverWidthHigh
local RIVER_WIDTH_LOW = LandformConfig.RiverWidthLow
local RIVER_BANK_WIDTH = LandformConfig.RiverBankWidth
local RIVER_DRAINAGE_BIAS = LandformConfig.RiverDrainageBias
local RIVER_FREEBOARD = LandformConfig.RiverFreeboardBlocks
local SEA_LEVEL = LandformConfig.SeaLevel
local SPAWN_DRY_HEIGHT = LandformConfig.SpawnDryHeightBlocks
local RIVER_DEPTH_HIGH = LandformConfig.RiverDepthHigh
local RIVER_DEPTH_LOW = LandformConfig.RiverDepthLow
local RIVER_MAX_LAND = LandformConfig.RiverMaxLandHeight
local RIVER_FADE = LandformConfig.RiverFadeBlocks

local SHELF = LandformConfig.BeachShelfBlocks
local INV_SHELF = 1 / SHELF
local SHELF_SLOPE = LandformConfig.BeachShelfSlope

local BASIN_SCALE = LandformConfig.BasinScaleBlocks
local BASIN_CONTRAST = LandformConfig.BasinContrast
local BASIN_THRESHOLD = LandformConfig.BasinThreshold
local BASIN_FEATHER = LandformConfig.BasinFeather
local BASIN_DEPTH = LandformConfig.BasinDepthBlocks
local MAX_WATER_DEPTH = LandformConfig.MaxWaterDepth

local LAKE_CELL = LandformConfig.LakeCellBlocks
local INV_LAKE_CELL = 1 / LAKE_CELL
local LAKE_CHANCE = LandformConfig.LakeChance
local LAKE_JITTER = LandformConfig.LakeJitter
local LAKE_FREEBOARD = LandformConfig.LakeFreeboardBlocks
local LAKE_NATURAL_FREEBOARD = LandformConfig.LakeNaturalFreeboardBlocks
local LAKE_SILL = LandformConfig.LakeSillBlocks
local LAKE_SEA_MARGIN = LandformConfig.LakeSeaMarginBlocks
local LAKE_RANGE_CEILING = LandformConfig.LakeRangeCeiling
local LAKE_RISE_TOLERANCE = LandformConfig.LakeRiseToleranceBlocks
local LAKE_RISE_FADE = LandformConfig.LakeRiseFadeBlocks
local LAKE_CANDIDATES = LandformConfig.LakeCandidates
local LAKE_MIN_WET = LandformConfig.LakeMinWetFraction
local LAKE_RIVER_MIX = LandformConfig.LakeRiverMix
local INV_LAKE_LEVEE = 1 / LandformConfig.LakeLeveeBand

local LANDMARK_CELL = LandformConfig.LandmarkCellBlocks
local INV_LANDMARK_CELL = 1 / LANDMARK_CELL
local LANDMARK_CHANCE = LandformConfig.LandmarkChance

--[[
	How far a river valley may pull the surrounding ground down, and how deep
	the channel itself may cut. Bounds on APPEARANCE and on COST at once: every
	block of extra depth is another exposed side face on both walls.
]]
local MAX_BANK_DROP = 18
local MAX_RIVER_CUT = 28

-- How far the banks stand above the water they grade down to.
local BANK_RISE = 2

-- How hard the flood plain is pulled toward the water level.
local BANK_STRENGTH = 0.62

-- Cliff terracing. More steps means finer ledges; the strength is per biome.
local CLIFF_STEPS = 7

-- A lake's rim is probed every this many blocks, within these counts, and its
-- inside at this many points halfway out. See rawLakeCell.
local LAKE_PROBE_SPACING = 48
local LAKE_PROBE_MIN = 7
local LAKE_PROBE_MAX = 16
local LAKE_INTERIOR_PROBES = 5

-- How far the two sets of lobes pull a lake's outline in from its ellipse.
local LAKE_LOBE_3 = 0.26
local LAKE_LOBE_5 = 0.12

-- Sizes a lake is tried at, largest first, before it is skipped. Two, not
-- more: each one is a full survey, and nine cells can resolve in one column
-- call when a player first comes over a hill (measured: 16 ms with three
-- sizes and denser probes, against a 6 ms generation slice).
local LAKE_FIT_SCALES = { 1.0, 0.58 }

-- ---------------------------------------------------------------------------
-- Shared scratch
-- ---------------------------------------------------------------------------

local function newProfile()
	return {
		baseHeight = 30,
		continentAmplitude = 20,
		hillAmplitude = 10,
		mountainAmplitude = 8,
		ridgeSharpness = 1.5,
		roughness = 1,
		cliffStrength = 0,
		duneAmplitude = 0,

		-- Shifts along the mountain-belt ramp; the belt FIELD is shared.
		rangeBias = 0,

		riverAffinity = 1,
		lakeAffinity = 1,
		landmarkAffinity = 1,
		aridity = 0,

		-- Which infection has this column (an index into the treatments, 0 for
		-- none) and how deep into it the column is, 0 at its edge to 1.
		infection = 0,
		infectionDepth = 0,

		-- 0..1, the spawn guarantee: the ground is lifted clear of the water
		-- table where it is low, so the starting area cannot come up flooded.
		waterAllowed = 1,

		-- Site probes only: how far the continent is eased toward neutral at
		-- this position (the spawn guarantee again), and the world-border
		-- falloff there (1 well inside the world).
		continentEase = 0,
		edge = 1,
	}
end

-- Filled by BiomeMap before every compose() call. Never survives a yield.
Landform.Profile = newProfile()

-- Filled by the site probe, for a position rather than for the column being
-- composed. Separate, because the probe runs while compose is reading Profile.
Landform.Site = newProfile()

-- A third, for the one probe a landmark cell makes (see landmarkCell).
Landform.MarkSite = newProfile()

-- ---------------------------------------------------------------------------
-- Helpers
-- ---------------------------------------------------------------------------

local function clamp01(v)
	if v < 0 then
		return 0
	elseif v > 1 then
		return 1
	end
	return v
end

local function smoothstep(v)
	return v * v * (3 - 2 * v)
end

-- 0 below `low`, 1 above `high`, eased between.
local function band(v, low, high)
	if high <= low then
		return if v >= high then 1 else 0
	end
	return smoothstep(clamp01((v - low) / (high - low)))
end

-- The project's usual position hash: cheap, deterministic, no allocation.
local function hash(x, z, salt)
	local v = math.sin(x * 127.1 + z * 311.7 + salt) * 43758.5453
	return v - math.floor(v)
end

-- ---------------------------------------------------------------------------
-- Fields
-- ---------------------------------------------------------------------------

local continentField, rangeField, mountainField
local hillField, detailField, riverField, basinField, scarField
local activeSeed = 0

-- Memoised cells; see lakeCell / landmarkCell / featureCell. Declared here so
-- init can drop them on a reseed.
local landmarkCells = {}
local lakeCells = {}
local rawLakeCells = {}

-- The 3x3 cell windows a column reads, held between calls.
local lakeWindow, lakeWindowCount = {}, 0
local lakeWindowX, lakeWindowZ = math.huge, math.huge
local markWindow, markWindowCount = {}, 0
local markWindowX, markWindowZ = math.huge, math.huge

-- Infection treatments by index, and their feature cells. See INFECTIONS.
local Infect = { treatments = {}, cells = {}, window = {}, windowCount = 0, windowKey = nil }

--[[
	What a position is like, for the cell grids. Installed by BiomeMap as
	probe(x, z, into), filling the profile table it is handed. Nil until BiomeMap.init runs, and the cell code copes:
	without it lakes simply do not form.
]]
local siteProbe = nil

local function dropCells()
	table.clear(landmarkCells)
	table.clear(lakeCells)
	table.clear(rawLakeCells)
	table.clear(Infect.cells)
	Infect.windowKey = nil
	lakeWindowX, lakeWindowZ = math.huge, math.huge
	markWindowX, markWindowZ = math.huge, math.huge
end

function Landform.setSiteProbe(fn)
	siteProbe = fn
	dropCells()
end

-- `list[index]` is an infection's `treatment` table from BiomeConfig.
function Landform.setTreatments(list)
	Infect.treatments = list or {}
	table.clear(Infect.cells)
	Infect.windowKey = nil
end

function Landform.init(seed)
	LandformConfig.validate()
	activeSeed = seed or 0
	dropCells()

	--[[
		Each field gets its own Y plane so they do not correlate, and its own
		span so NoiseField can keep the world inside one Perlin period.
		`rotate` turns the sampling frame off the world axes for every field
		slow enough that its lattice would otherwise read as a square grid.
	]]
	local function field(salt, plane, scale, octaves, persistence, lacunarity, rotate)
		return NoiseField.new(
			activeSeed + salt, plane, octaves, persistence, lacunarity,
			WORLD_SPAN / scale, rotate
		)
	end

	continentField = field(
		11, 211.7, CONTINENT_SCALE,
		LandformConfig.ContinentOctaves, LandformConfig.ContinentPersistence, 2, true
	)
	rangeField = field(
		12, 233.9, RANGE_SCALE,
		LandformConfig.RangeOctaves, LandformConfig.RangePersistence, 2, true
	)
	mountainField = field(
		13, 257.3, MOUNTAIN_SCALE,
		LandformConfig.MountainOctaves, LandformConfig.MountainPersistence,
		LandformConfig.MountainLacunarity
	)
	hillField = field(
		14, 281.1, HILL_SCALE,
		LandformConfig.HillOctaves, LandformConfig.HillPersistence,
		LandformConfig.HillLacunarity
	)
	detailField = field(15, 307.5, DETAIL_SCALE, 1, 0.5, 2)
	riverField = field(
		16, 331.9, RIVER_SCALE,
		LandformConfig.RiverOctaves, LandformConfig.RiverPersistence,
		LandformConfig.RiverLacunarity, true
	)
	basinField = field(
		17, 359.3, BASIN_SCALE,
		LandformConfig.BasinOctaves, LandformConfig.BasinPersistence, 2, true
	)

	-- The creases an infection cuts or raises along. One octave, sampled only
	-- on infected ground. Its span is set for the finest scale a treatment
	-- may ask for (LandformConfig.InfectionLineMinScaleBlocks).
	scarField = field(18, 383.3, LandformConfig.InfectionLineMinScaleBlocks, 1, 0.5, 2, true)
end

--[[
	The slow half, all six fields at once, for BiomeMap's lattice. Everything
	with a THRESHOLD downstream of it goes through :shaped rather than
	:sample01, because raw fbm does not reach the ends of its own range.
]]
function Landform.sampleLow(bx, bz)
	local continent = continentField:shaped(bx, bz, CONTINENT_SCALE, CONTINENT_CONTRAST)
	local ranges = rangeField:shaped(bx, bz, RANGE_SCALE, RANGE_CONTRAST)
	local ridge = mountainField:ridged(bx, bz, MOUNTAIN_SCALE, MOUNTAIN_GAIN)
	local hills = hillField:shaped(bx, bz, HILL_SCALE, HILL_CONTRAST)
	local riverness = riverField:ridged(bx, bz, RIVER_SCALE, RIVER_GAIN)
	local basin = basinField:shaped(bx, bz, BASIN_SCALE, BASIN_CONTRAST)

	return continent, ranges, ridge, hills, riverness, basin
end

-- Per-block roughness. The one field not on the lattice: it exists precisely
-- to vary between adjacent columns.
function Landform.detail(bx, bz)
	return detailField:sample(bx, bz, DETAIL_SCALE)
end

-- Continental elevation on its own, for BiomeMap's climate lapse.
function Landform.continentAt(x, z)
	return continentField:shaped(x, z, CONTINENT_SCALE, CONTINENT_CONTRAST)
end

-- The geography that exists before any biome is chosen, for BiomeLayout:
-- where the land is high, where the ranges run, where the basins are.
function Landform.geographyAt(x, z)
	return continentField:shaped(x, z, CONTINENT_SCALE, CONTINENT_CONTRAST),
		rangeField:shaped(x, z, RANGE_SCALE, RANGE_CONTRAST),
		basinField:shaped(x, z, BASIN_SCALE, BASIN_CONTRAST)
end

-- How far open the basin field is here, 0..1, before the biome's lake affinity
-- scales it.
local function basinOpenness(basin, lakeAffinity)
	local open = band(basin, BASIN_THRESHOLD, BASIN_THRESHOLD + BASIN_FEATHER) * lakeAffinity
	return if open > 1 then 1 else open
end

-- Forward declaration: landmarks are defined further down.
local landmarkAt

-- ---------------------------------------------------------------------------
-- The ground before water
-- ---------------------------------------------------------------------------

--[[
	The land with no lake, river or infection in it yet, and the REFERENCE
	surface under it.

	The reference is the ground with everything that can only ADD height taken
	back off (see LandformConfig's header). It is a lower bound on the terrain
	and every river level is measured down from it.

	Two callers, and they must agree exactly or water stands above dry land:
	compose(), with the column's blended profile, and the lake cells, which ask
	the site probe for the profile of the positions they survey. That is why
	this takes the profile as an argument.

	Returns land, reference, mountain (the mountain term, 0..1) and face (0..1,
	how much this column is the riser of a cliff rather than a ledge).
]]
local function shapeLand(profile, bx, bz, continent, ranges, ridge, hills, basin, detail)
	local elevation = continent - CONTINENT_PIVOT

	-- The mountain belt, and the mountains in it. rangeBias shifts a profile
	-- along the ramp without giving it a field of its own.
	local belt = band(
		ranges + profile.rangeBias, RANGE_THRESHOLD, RANGE_THRESHOLD + RANGE_FEATHER
	)
	local mountain, face = 0, 0

	-- A range standing on high ground is a bigger range than the same one out
	-- on the plain.
	local mountainAmplitude = profile.mountainAmplitude
	if MOUNTAIN_LIFT ~= 0 then
		local scale = 1 + MOUNTAIN_LIFT * elevation
		if scale < 0.15 then
			scale = 0.15
		end
		mountainAmplitude *= scale
	end

	if belt > 0 and mountainAmplitude > 0 then
		mountain = ridge ^ profile.ridgeSharpness

		--[[
			Soft terracing: the slope is rounded toward a set of steps but
			eased across each riser, so the ground gets ledges and drops
			rather than a smooth slope. `face` is highest in the middle of a
			riser, which is where bare rock shows.
		]]
		local cliff = profile.cliffStrength
		if cliff > 0 then
			local scaled = mountain * CLIFF_STEPS
			local floored = math.floor(scaled)
			local frac = scaled - floored
			mountain += ((floored + smoothstep(frac)) / CLIFF_STEPS - mountain) * cliff
			face = 4 * frac * (1 - frac) * cliff * belt
		end

		mountain *= belt
	end

	-- Landmarks, before the relief they suppress is added.
	local lift, flatten, rim = landmarkAt(bx, bz, profile.landmarkAffinity)
	local relief = 1 - flatten
	local hillAmplitude = profile.hillAmplitude * relief
	local continental = elevation * profile.continentAmplitude

	-- The hill term is CENTRED: it digs as far as it lifts, so baseHeight is
	-- the height the ground averages. The reference takes off the same half.
	local land = profile.baseHeight
		+ continental
		+ (hills - 0.5) * hillAmplitude
		+ mountain * mountainAmplitude
		+ detail * profile.roughness * relief
		+ lift + rim

	local reference = profile.baseHeight - hillAmplitude * 0.5 + continental

	--[[
		Dunes: long parallel crests with a sharp top and a broad trough,
		running across a fixed wind direction and wandering with the hills so
		no two are straight. One sine per column, and only where a profile
		asks for dunes.
	]]
	local dune = profile.duneAmplitude * relief
	if dune > 0.05 then
		local u = (bx * 0.819 + bz * 0.574) * INV_DUNE_WAVELENGTH
			+ hills * DUNE_WANDER + ranges * (DUNE_WANDER * 0.6)
		local s = math.sin(u * math.pi)
		if s < 0 then
			s = -s
		end
		local crest = 1 - s
		land += (crest * math.sqrt(crest) - DUNE_TROUGH) * dune
		reference -= DUNE_TROUGH * dune
	end

	-- Basins: whole districts below their surroundings. Off the reference too,
	-- so a river runs down into one instead of standing on a levee above it.
	local basinOpen = basinOpenness(basin, profile.lakeAffinity)
	if basinOpen > 0 then
		land -= BASIN_DEPTH * basinOpen
		reference -= BASIN_DEPTH * basinOpen
	end

	-- A landmark that DIGS is the one addition that can go the other way.
	local hollow = lift + rim
	if hollow < 0 then
		reference += hollow
	end

	--[[
		The beach shelf. Ground within a few blocks above the sea is laid
		back, so a coast is a strand some blocks wide rather than the place a
		hillside happens to meet the water. The same curve is applied to the
		reference; it only rises, so the reference stays under the land.
	]]
	local above = land - SEA_LEVEL
	if above > 0 and above < SHELF then
		land = SEA_LEVEL + above * (SHELF_SLOPE + (1 - SHELF_SLOPE) * smoothstep(above * INV_SHELF))
	end
	above = reference - SEA_LEVEL
	if above > 0 and above < SHELF then
		reference = SEA_LEVEL + above * (SHELF_SLOPE + (1 - SHELF_SLOPE) * smoothstep(above * INV_SHELF))
	end

	return land, reference, mountain, face
end

--[[
	How much of a river this column is: `core` for the channel, `bankMix` for
	the flood plain around it, both 0..1.

	Rivers are the creases of a ridged field. Width is a fraction OF THE FIELD;
	it widens downstream, with the biome's affinity and as the ground falls
	away (the drainage bias), and gives out at altitude.
]]
local function riverMix(profile, land, continent, riverness)
	local riverAffinity = profile.riverAffinity
	if riverAffinity <= 0 then
		return 0, 0
	end

	local altitude = 1 - band(land, RIVER_MAX_LAND - RIVER_FADE, RIVER_MAX_LAND)
	if altitude <= 0 then
		return 0, 0
	end

	local drainage = 1
	if RIVER_DRAINAGE_BIAS ~= 0 then
		drainage = 1 - RIVER_DRAINAGE_BIAS * (continent - CONTINENT_PIVOT)
		if drainage < 0.25 then
			drainage = 0.25
		end
	end

	local downstream = 1 - continent
	local width = (RIVER_WIDTH_HIGH + downstream * (RIVER_WIDTH_LOW - RIVER_WIDTH_HIGH))
		* riverAffinity * drainage
	local bankWidth = RIVER_BANK_WIDTH * riverAffinity * drainage

	-- Three multipliers stack here, so the ceiling is enforced, not assumed.
	if width > 0.9 then
		width = 0.9
	end
	if bankWidth > 0.95 then
		bankWidth = 0.95
	end

	local core, bankMix = 0, 0
	if width > 0 then
		core = smoothstep(clamp01((riverness - (1 - width)) / width)) * altitude
	end
	if bankWidth > 0 then
		bankMix = smoothstep(clamp01((riverness - (1 - bankWidth)) / bankWidth)) * altitude
	end

	return core, bankMix
end

--[[
	The natural ground at an arbitrary position, for the lake cells: the land
	as it stands before any lake or river is cut, less the per-block roughness
	(so it is a floor under what the columns there will actually get).

	Returns land, reference, bankMix, edge.
]]
local function probeGround(x, z)
	local site = Landform.Site
	siteProbe(x, z, site)

	local continent, ranges, ridge, hills, riverness, basin = Landform.sampleLow(x, z)
	local ease = site.continentEase
	if ease > 0 then
		continent += (CONTINENT_PIVOT - continent) * ease
	end

	local land, reference = shapeLand(site, x, z, continent, ranges, ridge, hills, basin, 0)
	local _core, bankMix = riverMix(site, land, continent, riverness)

	return land - site.roughness, reference, bankMix, site.edge
end

-- ---------------------------------------------------------------------------
-- Weighted cell kinds
-- ---------------------------------------------------------------------------

-- Turns a weight list into cumulative thresholds in 0..1.
local function cumulative(list)
	local thresholds = table.create(#list)
	local total = 0
	for _, entry in ipairs(list) do
		total += entry.weight
	end

	local running = 0
	for index, entry in ipairs(list) do
		running += entry.weight
		-- The last is pinned to 1, so drift can never leave a sliver of the
		-- roll matching nothing.
		thresholds[index] = if index == #list then 1 else running / total
	end

	return thresholds
end

local function pick(thresholds, roll)
	for index = 1, #thresholds do
		if roll <= thresholds[index] then
			return index
		end
	end
	return #thresholds
end

-- ---------------------------------------------------------------------------
-- Lakes
-- ---------------------------------------------------------------------------

local lakeKinds = LandformConfig.LakeKinds
local lakeThresholds = cumulative(lakeKinds)

--[[
	Everything about a lake cell EXCEPT what its neighbours think, memoised.

	A LAKE IS FITTED TO THE GROUND THAT IS ALREADY THERE.

	It used to take its level from the reference surface - the ground with the
	hills removed - and dig a bowl down to it. In rolling country that put
	every lake at the bottom of a pit: measured on three seeds, the land stood
	17 blocks above the water 12 blocks back from the shore. The ground bent
	down to make room for the water.

	Now the cell looks at the land as it will actually stand:

	  WHERE    a few candidate sites in the cell are tried and the LOWEST is
	           kept, so a lake sits in a hollow, a valley floor or a mountain
	           basin when the cell has one.
	  LEVEL    the lowest natural ground around the rim, less a small
	           freeboard: the level the hollow would fill to before it spilled.
	           A lake on a river takes the river's level instead (the
	           reference), so the two meet without a step.
	  FIT      the inside is then surveyed. If enough of it is already under
	           that level the lake fills a real hollow and is kept; if not,
	           it is kept only when the digging needed is shallow for its size
	           (`dig` on the kind). Otherwise it is tried smaller, and if the
	           smallest still does not fit, there is no lake here.

	`false` is stored for an empty cell so a miss is one table read.
]]
local function rawLakeCell(cx, cz)
	local key = (cx + 4096) * 16384 + (cz + 4096)

	local entry = rawLakeCells[key]
	if entry ~= nil then
		return entry or nil
	end

	if siteProbe == nil or LAKE_CHANCE <= 0 then
		rawLakeCells[key] = false
		return nil
	end

	local site = Landform.Site

	local function siteAt(index)
		local jx = 0.5 + (hash(cx, cz, activeSeed * 0.031 + 5.17 + index * 13.7) - 0.5) * 2 * LAKE_JITTER
		local jz = 0.5 + (hash(cx, cz, activeSeed * 0.037 + 23.41 + index * 7.3) - 0.5) * 2 * LAKE_JITTER
		return (cx + jx) * LAKE_CELL, (cz + jz) * LAKE_CELL
	end

	--[[
		The affinity at the cell's first site scales the chance, so lakeland is
		riddled with water and a desert is not - asked ONCE, for the whole
		lake, so one that crosses a border is not carved into crescents. Rolled
		before anything is surveyed: most refusals cost one probe.
	]]
	local firstX, firstZ = siteAt(0)
	siteProbe(firstX, firstZ, site)
	if site.edge < 1 or hash(cx, cz, activeSeed * 0.041 + 61.29) >= LAKE_CHANCE * site.lakeAffinity then
		rawLakeCells[key] = false
		return nil
	end

	-- Not in the heart of a range. Foothills and flanks still get tarns.
	local ranges = rangeField:shaped(firstX, firstZ, RANGE_SCALE, RANGE_CONTRAST)
	if band(ranges, RANGE_THRESHOLD, RANGE_THRESHOLD + RANGE_FEATHER) > LAKE_RANGE_CEILING then
		rawLakeCells[key] = false
		return nil
	end

	-- WHERE: the lowest of the candidate sites.
	local centreX, centreZ = firstX, firstZ
	local centreLand, centreReference, centreMix = probeGround(firstX, firstZ)
	for index = 1, LAKE_CANDIDATES - 1 do
		local x, z = siteAt(index)
		local land, reference, mix, edge = probeGround(x, z)
		if edge >= 1 and land < centreLand then
			centreX, centreZ = x, z
			centreLand, centreReference, centreMix = land, reference, mix
		end
	end

	local kind = lakeKinds[pick(lakeThresholds, hash(cx, cz, activeSeed * 0.043 + 17.83))]

	--[[
		An ellipse rather than a circle, area preserved, at a random angle.

		The floor on the eccentricity is 1 / (1 + stretch), and it is a
		CORRECTNESS bound: the long axis is r * max(e, 1/e), and the config's
		3x3 window bound was checked against r * (1 + stretch).
	]]
	local stretch = kind.stretch or 0
	local eccentric = 1 + stretch * (hash(cx, cz, activeSeed * 0.047 + 7.61) * 2 - 1)
	local minEccentric = 1 / (1 + stretch)
	if eccentric < minEccentric then
		eccentric = minEccentric
	end

	local semiA = kind.radius * eccentric
	local semiB = kind.radius / eccentric
	local angle = hash(cx, cz, activeSeed * 0.053 + 29.11) * math.pi
	local axisCos = math.cos(angle)
	local axisSin = math.sin(angle)

	-- LEVEL and FIT for one size. Returns the level, or nil if a lake of this
	-- size does not fit here.
	local function survey(a, b)
		local perimeter = math.pi * (a + b)
		local ring = math.clamp(
			math.ceil(perimeter / LAKE_PROBE_SPACING), LAKE_PROBE_MIN, LAKE_PROBE_MAX
		)

		local rimLand, rimReference, mix = math.huge, centreReference, centreMix
		local rimSum = 0
		for i = 0, ring - 1 do
			local theta = (i / ring) * 2 * math.pi
			local ex = math.cos(theta) * a
			local ez = math.sin(theta) * b

			local land, reference, bank, edge = probeGround(
				centreX + ex * axisCos - ez * axisSin,
				centreZ + ex * axisSin + ez * axisCos
			)
			-- Out on the border falloff the ground is not what was probed.
			if edge < 1 then
				return nil
			end
			rimSum += land
			if land < rimLand then
				rimLand = land
			end
			if reference < rimReference then
				rimReference = reference
			end
			if bank > mix then
				mix = bank
			end
		end

		-- The lowest point of the rim, or a little above it where the rest of
		-- the rim stands higher: a notch in the rim is closed by a low sill
		-- (the levee in compose) rather than draining the whole hollow.
		local brim = rimLand + LAKE_SILL
		local rimMean = rimSum / ring
		if brim > rimMean then
			brim = rimMean
		end
		local level = math.floor(brim - LAKE_NATURAL_FREEBOARD)
		if mix > LAKE_RIVER_MIX then
			local riverLevel = math.floor(rimReference - LAKE_FREEBOARD)
			if riverLevel < level then
				level = riverLevel
			end
		end

		local wet, dig, count = 0, 0, 1
		if centreLand < level then
			wet = 1
		else
			dig = centreLand - level + 1
		end

		for i = 0, LAKE_INTERIOR_PROBES - 1 do
			local theta = ((i + 0.5) / LAKE_INTERIOR_PROBES) * 2 * math.pi
			local ex = math.cos(theta) * a * 0.55
			local ez = math.sin(theta) * b * 0.55
			local land = probeGround(
				centreX + ex * axisCos - ez * axisSin,
				centreZ + ex * axisSin + ez * axisCos
			)
			count += 1
			if land < level then
				wet += 1
			else
				dig += land - level + 1
			end
		end

		if wet / count >= LAKE_MIN_WET or dig / count <= kind.dig then
			return level
		end
		return nil
	end

	local level = nil
	for index = 1, #LAKE_FIT_SCALES do
		local scale = LAKE_FIT_SCALES[index]
		level = survey(semiA * scale, semiB * scale)
		if level then
			semiA *= scale
			semiB *= scale
			break
		end
	end

	if not level then
		rawLakeCells[key] = false
		return nil
	end

	entry = {
		centreX = centreX,
		centreZ = centreZ,
		cos = axisCos,
		sin = axisSin,
		invA = 1 / semiA,
		invB = 1 / semiB,
		reach = if semiA > semiB then semiA else semiB,
		invShore = 1 / kind.shore,
		depth = kind.depth,
		level = level,
		-- Where the outline's lobes sit (see lakeAt).
		lobe3 = hash(cx, cz, activeSeed * 0.059 + 41.3) * 2 * math.pi,
		lobe5 = hash(cx, cz, activeSeed * 0.061 + 53.9) * 2 * math.pi,
	}

	rawLakeCells[key] = entry
	return entry
end

--[[
	The same cell, after its neighbours have had their say.

	Two lakes whose discs overlap must hold the SAME surface, or the sheet of
	water steps where one disc ends and the other carries on. So a cell takes
	the lowest level among the lakes it overlaps, itself included. Lower is
	the only safe direction: it can shrink a lake (or leave its hollow dry),
	never spill it over ground its own rim survey cleared.

	The sea margin is applied here, after the merge, because it is the merged
	level that the water actually stands at.
]]
local function lakeCell(cx, cz)
	local key = (cx + 4096) * 16384 + (cz + 4096)

	local cached = lakeCells[key]
	if cached ~= nil then
		return cached or nil
	end

	local raw = rawLakeCell(cx, cz)
	if not raw then
		lakeCells[key] = false
		return nil
	end

	local level = raw.level

	for ox = -1, 1 do
		for oz = -1, 1 do
			if ox ~= 0 or oz ~= 0 then
				local other = rawLakeCell(cx + ox, cz + oz)
				if other and other.level < level then
					local dx = other.centreX - raw.centreX
					local dz = other.centreZ - raw.centreZ
					local span = raw.reach + other.reach
					if dx * dx + dz * dz < span * span then
						level = other.level
					end
				end
			end
		end
	end

	-- Under the sea there is already water, and a second higher level beside
	-- it would be a wall at the shoreline.
	if level <= SEA_LEVEL + LAKE_SEA_MARGIN or level > MAX_HEIGHT then
		lakeCells[key] = false
		return nil
	end

	local entry = table.clone(raw)
	entry.level = level

	lakeCells[key] = entry
	return entry
end

--[[
	Resolves, ahead of time, every lake cell the columns of a block rectangle
	will read (each column reads the 3x3 cells round its own, and each of those
	the 3x3 round it), calling `slice` - which may yield - after each cell that
	had to be surveyed.

	Fitting a lake to the ground probes it a hundred or so times, and the first
	column to meet a new cell paid all of it inside one sample: 14-20 ms in one
	piece, the longest stretches left in a chunk build. The chunk generator
	calls this first, so its columns only read cells already worked out. It
	fills the same caches the columns would have filled, from the same pure
	functions, so no column comes out different.
]]
function Landform.prepareLakes(minX, minZ, maxX, maxZ, slice)
	if siteProbe == nil or LAKE_CHANCE <= 0 then
		return
	end
	local x0, x1 = math.floor(minX * INV_LAKE_CELL), math.floor(maxX * INV_LAKE_CELL)
	local z0, z1 = math.floor(minZ * INV_LAKE_CELL), math.floor(maxZ * INV_LAKE_CELL)
	for cx = x0 - 2, x1 + 2 do
		for cz = z0 - 2, z1 + 2 do
			if rawLakeCells[(cx + 4096) * 16384 + (cz + 4096)] == nil then
				rawLakeCell(cx, cz)
				if slice then
					slice()
				end
			end
		end
	end
	for cx = x0 - 1, x1 + 1 do
		for cz = z0 - 1, z1 + 1 do
			lakeCell(cx, cz)
		end
	end
end

-- The 3x3 window of lake cells around a column, compacted to the cells that
-- hold one. A cell is hundreds of blocks and a chunk is sixteen, so every
-- column of a chunk almost always wants the same window.
local function lakeWindowAt(cellX, cellZ)
	if cellX ~= lakeWindowX or cellZ ~= lakeWindowZ then
		local count = 0
		for ox = -1, 1 do
			for oz = -1, 1 do
				local cell = lakeCell(cellX + ox, cellZ + oz)
				if cell then
					count += 1
					lakeWindow[count] = cell
				end
			end
		end

		-- Set last: resolving a cell surveys the ground, which is not allowed
		-- to leave a half-filled window behind if it errors.
		lakeWindowX = cellX
		lakeWindowZ = cellZ
		lakeWindowCount = count
	end

	return lakeWindowCount
end

--[[
	The lake covering a column, if any.

	  level   its surface
	  shape   how far into the bowl the column sits, 0 at the rim to 1
	  depth   how far below the surface the bowl's floor is
	  levee   1 on the very rim easing to 0 a little way in: where the ground
	          is kept above the water, so a dip in the rim between two survey
	          points cannot let the lake stand against open air
	  reach   the lake's long semi-axis, so callers can tell a pond from a lake

	Where two lakes overlap the LOWEST surface wins and the strongest bowl,
	and the levee only stands where no lake is deeper than its rim.
]]
local function lakeAt(bx, bz)
	if lakeWindowAt(math.floor(bx * INV_LAKE_CELL), math.floor(bz * INV_LAKE_CELL)) == 0 then
		return 0, 0, 0, 0, 0
	end

	local level, shape, depth, levee, reach = 0, 0, 0, 1, 0

	for i = 1, lakeWindowCount do
		local cell = lakeWindow[i]

		local dx = bx - cell.centreX
		local dz = bz - cell.centreZ
		local cellReach = cell.reach

		if dx > -cellReach and dx < cellReach and dz > -cellReach and dz < cellReach then
			local cos, sin = cell.cos, cell.sin
			local u = (dx * cos + dz * sin) * cell.invA
			local v = (dz * cos - dx * sin) * cell.invB
			local distance = u * u + v * v

			if distance < 1 then
				--[[
					The outline is the ellipse pulled IN by a few lobes, so a lake
					on level ground has bays and points instead of reading as a
					disc from a hilltop. Only ever inward: the ellipse is what the
					rim survey cleared and what the 3x3 window bound allows.
				]]
				local theta = math.atan2(v, u)
				local lobe = 1
					- LAKE_LOBE_3 * (0.5 + 0.5 * math.sin(3 * theta + cell.lobe3))
					- LAKE_LOBE_5 * (0.5 + 0.5 * math.sin(5 * theta + cell.lobe5))
				distance /= lobe * lobe
			end

			if distance < 1 then
				local t = 1 - math.sqrt(distance)
				local here = smoothstep(clamp01(t * cell.invShore))

				if here > 0 then
					if here > shape then
						shape = here
						depth = cell.depth
					end
					if level == 0 or cell.level < level then
						level = cell.level
					end
					if cellReach > reach then
						reach = cellReach
					end

					local rim = 1 - t * INV_LAKE_LEVEE
					if rim < 0 then
						rim = 0
					end
					if rim < levee then
						levee = rim
					end
				end
			end
		end
	end

	if shape <= 0 then
		return 0, 0, 0, 0, 0
	end

	return level, shape, depth, levee, reach
end

-- ---------------------------------------------------------------------------
-- Landmarks
-- ---------------------------------------------------------------------------

local landmarkList = LandformConfig.Landmarks
local landmarkThresholds = cumulative(landmarkList)

-- The slope fraction of each kind's radius: 1 is a dome, 0.25 a flat top with
-- steep sides. Derived from `flatten` so a kind declares its character once.
local function edgeFractionFor(mark)
	local flatten = mark.flatten or 0
	return 1 - flatten * 0.8
end

--[[
	What a landmark cell holds, memoised.

	Whether a cell hosts a landmark, which kind, where in the cell it sits AND
	WHETHER IT SUITS THE COUNTRY are all pure functions of the cell index and
	the seed, so they are worked out once instead of per column.

	Suitability moved here from the per-column path, and that is a fix rather
	than an optimisation. Tested per column it is a hard threshold on a smooth
	field passing through the middle of the feature: a great peak whose cell
	sat on the edge of a mountain belt was cut off along the line where the
	belt crossed its threshold, leaving a cliff down the middle of it.
]]
local function landmarkCell(cx, cz)
	local key = (cx + 4096) * 16384 + (cz + 4096)

	local entry = landmarkCells[key]
	if entry ~= nil then
		return entry or nil
	end

	if hash(cx, cz, activeSeed * 0.011 + 7.31) >= LANDMARK_CHANCE then
		landmarkCells[key] = false
		return nil
	end

	local mark = landmarkList[pick(landmarkThresholds, hash(cx, cz, activeSeed * 0.017 + 19.77))]

	local jitterX = hash(cx, cz, activeSeed * 0.023 + 3.19)
	local jitterZ = hash(cx, cz, activeSeed * 0.029 + 11.53)
	local centreX = (cx + jitterX) * LANDMARK_CELL
	local centreZ = (cz + jitterZ) * LANDMARK_CELL

	-- Suitability, at the centre. A great peak in flat farmland or a mesa in a
	-- swamp would read as something dropped on the map rather than something
	-- the map grew.
	local allowed = true

	if mark.needsRange then
		local ranges = rangeField:shaped(centreX, centreZ, RANGE_SCALE, RANGE_CONTRAST)
		allowed = ranges >= RANGE_THRESHOLD
	end

	if allowed and mark.needsLow then
		local continent = continentField:shaped(
			centreX, centreZ, CONTINENT_SCALE, CONTINENT_CONTRAST
		)
		allowed = continent <= 0.45
	end

	if allowed and mark.needsArid then
		if siteProbe then
			-- Its own table: this can run in the middle of a ground probe that
			-- is still reading Landform.Site.
			siteProbe(centreX, centreZ, Landform.MarkSite)
			allowed = Landform.MarkSite.aridity >= 0.5
		else
			allowed = false
		end
	end

	-- A landmark that belongs to one kind of country (a mesa, a great peak)
	-- stays wholly outside the starting Plains.
	if allowed and (mark.needsArid or mark.needsRange) then
		local reach = PLAINS_RADIUS + mark.radius
		allowed = centreX * centreX + centreZ * centreZ >= reach * reach
	end

	if not allowed then
		landmarkCells[key] = false
		return nil
	end

	entry = {
		mark = mark,
		centreX = centreX,
		centreZ = centreZ,
		radius = mark.radius,
		invRadius = 1 / mark.radius,
		invEdge = 1 / edgeFractionFor(mark),
		lift = mark.lift or 0,
		flatten = mark.flatten or 0,
		rimLift = mark.rimLift or 0,
	}

	landmarkCells[key] = entry
	return entry
end

-- The same window trick as lakes, and for the same reason: the cell is 620
-- blocks and a chunk is sixteen.
local function markWindowAt(cellX, cellZ)
	if cellX ~= markWindowX or cellZ ~= markWindowZ then
		markWindowX = cellX
		markWindowZ = cellZ
		markWindowCount = 0

		for ox = -1, 1 do
			for oz = -1, 1 do
				local cell = landmarkCell(cellX + ox, cellZ + oz)
				if cell then
					markWindowCount += 1
					markWindow[markWindowCount] = cell
				end
			end
		end
	end

	return markWindowCount
end

--[[
	The landmark influence on one column, if any.

	Returns lift (blocks to add), flatten (0..1, how much local relief to
	suppress) and rim (blocks to add in a ring). Zero for the overwhelming
	majority of columns, which reach that answer without touching a hash.

	The nine cells around the column are enough because LandformConfig.validate
	refuses a radius over half a cell, so nothing further away can reach here.
]]
function landmarkAt(bx, bz, affinity)
	if affinity <= 0 or LANDMARK_CHANCE <= 0 then
		return 0, 0, 0
	end

	if markWindowAt(math.floor(bx * INV_LANDMARK_CELL), math.floor(bz * INV_LANDMARK_CELL)) == 0 then
		return 0, 0, 0
	end

	local lift, flatten, rim = 0, 0, 0

	for i = 1, markWindowCount do
		local cell = markWindow[i]

		local dx = bx - cell.centreX
		local dz = bz - cell.centreZ
		local radius = cell.radius

		if dx > -radius and dx < radius and dz > -radius and dz < radius then
			local distance = math.sqrt(dx * dx + dz * dz)

			if distance < radius then
				-- 1 at the centre, 0 at the rim.
				local t = 1 - distance * cell.invRadius
				local shape = smoothstep(clamp01(t * cell.invEdge))

				lift += cell.lift * shape * affinity
				flatten += cell.flatten * shape

				local rimLift = cell.rimLift
				if rimLift ~= 0 then
					-- A soft ring just inside the rim: the crater wall.
					local offset = (t - 0.18) / 0.16
					local bump = 1 - offset * offset
					if bump > 0 then
						rim += rimLift * bump * affinity
					end
				end
			end
		end
	end

	if flatten > 1 then
		flatten = 1
	end

	return lift, flatten, rim
end

-- ---------------------------------------------------------------------------
-- Infections
-- ---------------------------------------------------------------------------

--[[
	What Corruption and Crimson do to the ground they have taken.

	The land under an infection is still the host biome's - the blended
	profile is the desert's or the snowfield's - and this is laid over it,
	scaled by how deep into the infection the column is, so at the edge the
	ground is only recoloured and the shapes grow as you walk in.

	Two treatments, picked by `kind` (BiomeConfig, INFECTIONS):

	  "Cut"    narrow chasms along the creases of the scar field, only through
	           ground that stands above the valley floors, and thorn spires:
	           steep cones on a cell grid.
	  "Swell"  raised veins along the same creases, and boils: round mounds on
	           a cell grid, some with a maw sunk into the crown.

	Returns the height change and `stone` (1 where the treatment's own stone
	should show: chasm walls, spires, veins, the lips of maws).
]]
local function featureCell(index, treatment, cx, cz)
	local cells = Infect.cells[index]
	if not cells then
		cells = {}
		Infect.cells[index] = cells
	end

	local key = (cx + 16384) * 65536 + (cz + 16384)
	local entry = cells[key]
	if entry ~= nil then
		return entry or nil
	end

	local salt = activeSeed * 0.013 + index * 41.3
	if hash(cx, cz, salt + 1.7) >= treatment.chance then
		cells[key] = false
		return nil
	end

	local radius = treatment.radiusMin
		+ hash(cx, cz, salt + 9.3) * (treatment.radiusMax - treatment.radiusMin)
	entry = {
		x = (cx + hash(cx, cz, salt + 3.1)) * treatment.cellBlocks,
		z = (cz + hash(cx, cz, salt + 5.9)) * treatment.cellBlocks,
		radius = radius,
		maw = hash(cx, cz, salt + 12.1) < (treatment.mawChance or 0),
	}
	cells[key] = entry
	return entry
end

-- The same window trick as lakes: a feature cell is a few dozen blocks, so
-- neighbouring columns share a window.
local function featureWindowAt(index, treatment, cellX, cellZ)
	local windowKey = index * 4294967296 + (cellX + 16384) * 65536 + (cellZ + 16384)
	if windowKey ~= Infect.windowKey then
		local count = 0
		local window = Infect.window
		for ox = -1, 1 do
			for oz = -1, 1 do
				local cell = featureCell(index, treatment, cellX + ox, cellZ + oz)
				if cell then
					count += 1
					window[count] = cell
				end
			end
		end
		Infect.windowKey = windowKey
		Infect.windowCount = count
	end
	return Infect.windowCount
end

local function infect(index, depth, bx, bz, land, reference, detail)
	local treatment = Infect.treatments[index]
	if not treatment then
		return 0, 0
	end

	local delta = detail * treatment.roughness * depth
	local stone = 0
	local cut = treatment.kind == "Cut"

	-- Creases of the scar field: a zero crossing of a continuous field is a
	-- curve, so these come out as connected lines rather than as pits.
	local line = scarField:sample(bx, bz, treatment.lineScaleBlocks)
	if line < 0 then
		line = -line
	end

	local width = treatment.lineWidth
	if line < width then
		local k = 1 - line / width
		if cut then
			-- Only through ground that stands up: ridges split, flats do not.
			local gate = band(land - reference, treatment.lineMinRise, treatment.lineMinRise + 8)
			if gate > 0 then
				-- Steep walls and a narrow floor.
				local dig = k * (2 - k) * treatment.lineDepth * band(depth, 0.15, 0.7) * gate
				-- Never down into the water table: a chasm is dry.
				local room = land - (SEA_LEVEL + 3)
				if dig > room then
					dig = if room > 0 then room else 0
				end
				delta -= dig
				if dig > 1.5 then
					stone = 1
				end
			end
		else
			delta += k * treatment.lineHeight * band(depth, 0.1, 0.5)
			if k > 0.35 then
				stone = 1
			end
		end
	end

	-- Spires or boils.
	local grown = band(depth, 0.2, 0.7)
	if grown > 0 then
		local cell = treatment.cellBlocks
		local count = featureWindowAt(
			index, treatment, math.floor(bx / cell), math.floor(bz / cell)
		)
		for i = 1, count do
			local feature = Infect.window[i]
			local dx = bx - feature.x
			local dz = bz - feature.z
			local radius = feature.radius
			if dx > -radius and dx < radius and dz > -radius and dz < radius then
				local q = (dx * dx + dz * dz) / (radius * radius)
				if q < 1 then
					if cut then
						-- A cone that steepens toward the tip.
						local k = 1 - math.sqrt(q)
						local lift = radius * treatment.lift * k * math.sqrt(k) * grown
						delta += lift
						if lift > 1.5 then
							stone = 1
						end
					else
						-- A dome, and for some a maw in the crown.
						delta += radius * treatment.lift * math.sqrt(1 - q) * grown
						if feature.maw then
							if q < 0.2 then
								delta -= treatment.mawDepth * (1 - q / 0.2) * grown
								stone = 1
							elseif q < 0.36 then
								stone = 1
							end
						end
					end
				end
			end
		end
	end

	return delta, stone
end

-- ---------------------------------------------------------------------------
-- Composition
-- ---------------------------------------------------------------------------

--[[
	Everything above, turned into one column.

	Takes the six interpolated slow fields plus the per-column detail, reads
	the blended numbers out of Landform.Profile, and returns:

	  land        the final integer land height
	  waterTop    the water surface above it, 0 for a dry column
	  mountain    the mountain term, so BiomeMap can put rock on bare ridges
	  shoreLevel  the water level this column is NEAR, wet or not, so BiomeMap
	              can lay a beach along the water line
	  face        0..1, how much this column is a cliff face
	  bankMix     0..1, how much it is a river's flood plain
	  lakeLevel   the surface of the lake this column lies in, 0 for none
	  lakeReach   that lake's long semi-axis in blocks
	  stone       1 where an infection's own stone should show

	`edge` is the world-border falloff, applied here so that water is decided
	against the height the column actually ends up with.
]]
function Landform.compose(bx, bz, continent, ranges, ridge, hills, riverness, basin, detail, edge)
	local profile = Landform.Profile

	-- 1. The ground before water, and the reference every river level is
	-- measured down from.
	local land, reference, mountain, face = shapeLand(
		profile, bx, bz, continent, ranges, ridge, hills, basin, detail
	)
	local roughness = profile.roughness

	-- 2. How much of a river this is. Worked out before the lake so the lake's
	-- rim knows to let a river through.
	local core, bankMix = riverMix(profile, land, continent, riverness)

	--[[
		3. Lakes.

		The bowl only takes ground that is already near the water: it fades
		out over LakeRiseFadeBlocks above LakeRiseToleranceBlocks, so higher
		ground inside the lake's outline is left standing as shore, headland
		or island. The lake's level was fitted to the natural ground (see
		rawLakeCell), so in a real hollow almost nothing is dug at all.
	]]
	local lakeLevel, lakeShape, lakeDepth, levee, lakeReach = lakeAt(bx, bz)

	if lakeShape > 0 then
		local rise = land - lakeLevel
		if rise > LAKE_RISE_TOLERANCE then
			lakeShape *= 1 - band(
				rise, LAKE_RISE_TOLERANCE, LAKE_RISE_TOLERANCE + LAKE_RISE_FADE
			)
		end

		if lakeShape > 0 then
			local target = lakeLevel - lakeDepth
			if land > target then
				land -= (land - target) * lakeShape
			end
		end

		-- The rim stays above the water, except where a river comes through.
		levee *= 1 - bankMix
		if levee > 0 then
			local floor = lakeLevel + 1
			if land < floor then
				land += (floor - land) * levee
			end
		end
	end

	--[[
		4. Rivers, and the valleys they run in.

		The channel is cut relative to the reference, less the roughness - the
		one term that can put the ground BELOW the reference, and therefore
		the one the freeboard has to cover.
	]]
	local downstream = 1 - continent
	local surface = reference - RIVER_FREEBOARD - roughness

	-- A river never runs below the sea it drains into: approaching the
	-- lowlands the channel flattens to sea level and merges with it.
	if surface < SEA_LEVEL then
		surface = SEA_LEVEL
	end

	-- A river meeting a lake takes the lake's level, graded over the lake's
	-- own extent.
	if lakeShape > 0 then
		surface += (lakeLevel - surface) * lakeShape
	end

	-- The border eases the ground down to a coastline, and the rivers with it.
	if edge < 1 then
		surface = SEA_LEVEL + (surface - SEA_LEVEL) * edge
	end

	if bankMix > 0 then
		-- Grade the flood plain toward the water, bounded so an upland river
		-- leaves a valley rather than a trench.
		local target = surface + BANK_RISE
		if land > target then
			local drop = (land - target) * bankMix * BANK_STRENGTH
			if drop > MAX_BANK_DROP then
				drop = MAX_BANK_DROP
			end
			land -= drop
		end
	end

	if core > 0 then
		-- Cut the channel, bounded the same way: far above the water table the
		-- river becomes a dry valley rather than a canyon.
		local depth = RIVER_DEPTH_HIGH + downstream * (RIVER_DEPTH_LOW - RIVER_DEPTH_HIGH)
		local bed = surface - depth
		local floor = land - MAX_RIVER_CUT
		if bed < floor then
			bed = floor
		end

		if land > bed then
			land += (bed - land) * core
		end
	end

	-- 5. What an infection does to the ground, away from the water so shores
	-- and river banks keep their shape.
	local stone = 0
	local infection = profile.infection
	if infection ~= 0 then
		local strength = profile.infectionDepth * (1 - lakeShape) * (1 - bankMix)
		if strength > 0.02 then
			local delta
			delta, stone = infect(infection, strength, bx, bz, land, reference, detail)
			land += delta
		end
	end

	-- 6. The world border, eased down so the map ends in a shore.
	if edge < 1 then
		land = MIN_HEIGHT + (land - MIN_HEIGHT) * edge
	end

	-- 7. The spawn guarantee, as a floor under the ground rather than as a
	-- veto on the water: the starting area is dry because it is high.
	local guarantee = 1 - profile.waterAllowed
	if guarantee > 0 then
		local dry = SEA_LEVEL + SPAWN_DRY_HEIGHT
		if land < dry then
			land += (dry - land) * guarantee
		end
	end

	if land < MIN_HEIGHT then
		land = MIN_HEIGHT
	elseif land > MAX_HEIGHT then
		land = MAX_HEIGHT
	end

	land = math.floor(land + 0.5)

	--[[
		8. Where the water actually stands.

		  A RIVER's surface follows the reference downhill.
		  A LAKE holds one number over its whole body.
		  THE SEA fills everything under one global level.

		Taking the highest of whichever apply is safe because each one is
		already below the dry ground beside it: the river by the freeboard,
		the lake by its rim survey and levee, and the sea because being under
		it is the test.
	]]
	local waterTop = 0

	if core > 0.02 then
		local top = math.floor(surface + 0.5)
		if top > land then
			waterTop = top
		end
	end

	if lakeShape > 0 and lakeLevel > land and lakeLevel > waterTop then
		waterTop = lakeLevel
	end

	if land < SEA_LEVEL and SEA_LEVEL > waterTop then
		waterTop = SEA_LEVEL
	end

	if waterTop > 0 then
		-- Shallow up anything past the cap by raising the BED, never by
		-- lowering the surface.
		if waterTop - land > MAX_WATER_DEPTH then
			land = waterTop - MAX_WATER_DEPTH
		end

		if waterTop > MAX_HEIGHT then
			waterTop = MAX_HEIGHT
		end
	end

	-- The water level this column is NEAR, wet or not. A dry column cannot
	-- see its neighbours, but it knows the three things that could put water
	-- beside it: the sea, a lake it is inside, and the river it computed.
	local shoreLevel = if lakeShape > 0 then lakeLevel else SEA_LEVEL

	if bankMix > 0 then
		local top = math.floor(surface + 0.5)
		if top > shoreLevel then
			shoreLevel = top
		end
	end

	if waterTop > shoreLevel then
		shoreLevel = waterTop
	end

	-- A lake standing above this column's ground, inside its outline or just
	-- past it (an infection can sink the rim): see BiomeMap's nearWater.
	local lakeAbove = lakeLevel > 0 and lakeLevel >= land

	if lakeShape <= 0 then
		lakeLevel = 0
		lakeReach = 0
	end

	return land, waterTop, mountain, shoreLevel, face, bankMix, lakeLevel, lakeReach, stone, lakeAbove
end

-- Drops the memoised cell grids. They are pure functions of position and the
-- seed, so this is only ever a speed cache and dropping it is always safe.
function Landform.clearCaches()
	dropCells()
end

function Landform.getStats()
	local lakes = 0
	for _, entry in pairs(lakeCells) do
		if entry then
			lakes += 1
		end
	end

	return {
		seed = activeSeed,
		landmarkKinds = #landmarkList,
		lakeKinds = #lakeKinds,
		lakeCells = lakes,
	}
end

return Landform
