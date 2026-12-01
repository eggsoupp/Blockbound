--[[
	BiomeMap

	Turns a world position into (surfaceHeight, biome, topBlock, underBlock,
	variant, waterTop), and says what the place there is called.

	This is the hot path of the whole generator, built around five ideas:

	1. ONE SHARED SET OF LANDFORMS.
	   Every biome reuses the same continental, mountain, hill and river
	   fields and only contributes AMPLITUDES to a blend, so a mountain range
	   or a river crosses a border and tapers instead of stopping at it. The
	   fields live in Landform; this decides how much of each one shows.

	2. A GLOBAL LATTICE.
	   The domain warp and every slow field are evaluated on a lattice every
	   TerrainConfig.LatticeStep blocks and bilinearly interpolated. The
	   lattice is keyed on absolute block coordinates, so a column sampled on
	   its own and the same column sampled during chunk generation go through
	   identical arithmetic and cannot disagree.

	3. A PLANNED LAYOUT.
	   The world is cut into region cells, looked up in warped space so they
	   come out as organic territories. BiomeLayout plans every cell once from
	   the seed - its biome, its LANDFORM within that biome, and whether
	   Corruption or Crimson has taken it - and a column blends the cells
	   around it. Each (biome, landform) pair is a PROFILE with its own
	   terrain numbers; the blend is over profiles, so a snowfield grades into
	   the peaks beside it exactly as one biome grades into another.

	4. BORDERS THAT FOLLOW THE LAND.
	   Heights blend across a border. The surface changes where the weights
	   cross, and that line is bent by the ground it runs over (snow reaches
	   along ridges, sand pools in hollows), broken into coherent patches, and
	   tightened along river banks and cliffs. See BiomeConfig.Transition.

	5. INFECTIONS ARE AN OVERLAY.
	   An infected column keeps its host biome's terrain profile. It reports
	   the infection as its biome, wears the infected form of the host's
	   blocks, and Landform reshapes it by how deep in it is.

	Public API:
	  BiomeMap.init(seed)
	  BiomeMap.sampleColumn(bx, bz) -> height, biomeName, topBlock, underBlock,
	                                   variantName?, waterTop
	  BiomeMap.describe(bx, bz)     -> biomeName, placeName, landformName?
	  BiomeMap.sampleClimate(bx, bz) -> temperature, humidity
	  BiomeMap.clearCaches()
	  BiomeMap.getStats() -> table

	`waterTop` is the block y of the water surface, or 0 for a dry column. The
	land height is the BED, so water occupies [height, waterTop).

	This describes the SURFACE only. What sits underneath is StrataConfig's
	job, and which of that is ore is OreRegistry's.

	All coordinates are BLOCK coordinates (world studs / TerrainConfig.StudSize).
]]

local TerrainFolder = script.Parent
local TerrainConfig = require(TerrainFolder:WaitForChild("TerrainConfig"))
local BiomeConfig = require(TerrainFolder:WaitForChild("BiomeConfig"))
local LandformConfig = require(TerrainFolder:WaitForChild("LandformConfig"))
local Landform = require(TerrainFolder:WaitForChild("Landform"))
local BiomeLayout = require(TerrainFolder:WaitForChild("BiomeLayout"))
local NoiseField = require(TerrainFolder:WaitForChild("NoiseField"))

local BiomeMap = {}

-- ---------------------------------------------------------------------------
-- Localised config (these are read hundreds of times per chunk)
-- ---------------------------------------------------------------------------

local LATTICE_STEP = TerrainConfig.LatticeStep
local INV_LATTICE_STEP = 1 / LATTICE_STEP
local WORLD_RADIUS = TerrainConfig.WorldRadiusBlocks
local WORLD_SPAN = WORLD_RADIUS * 2
local EDGE_FALLOFF = TerrainConfig.EdgeFalloffBlocks

local CLIMATE_SCALE = BiomeConfig.ClimateScaleBlocks
local WARP_SCALE = BiomeConfig.ClimateWarpScaleBlocks
local WARP_STRENGTH = BiomeConfig.ClimateWarpStrengthBlocks
local BORDER_WARP_SCALE = BiomeConfig.BorderWarpScaleBlocks
local BORDER_WARP_STRENGTH = BiomeConfig.BorderWarpStrengthBlocks
local MEANDER_SCALE = BiomeConfig.MeanderWarpScaleBlocks
local MEANDER_STRENGTH = BiomeConfig.MeanderWarpStrengthBlocks
local CONTRAST = BiomeConfig.ClimateContrast
local TEMP_LAPSE = BiomeConfig.TemperatureLapseRate
local HUMID_LOWLAND = BiomeConfig.HumidityLowlandBias
local TEMP_BIAS = BiomeConfig.TemperatureBias
local HUMID_BIAS = BiomeConfig.HumidityBias

local REGION_CELL = BiomeConfig.RegionCellBlocks
local INV_REGION_CELL = 1 / REGION_CELL
local REGION_JITTER = BiomeConfig.RegionJitter
local REGION_BLEND = BiomeConfig.RegionBlendBlocks
local INV_REGION_BLEND = 1 / REGION_BLEND

local T_LEAN = BiomeConfig.Transition.LeanStrength
local T_PATCH = BiomeConfig.Transition.PatchStrength
local T_MATERIAL = BiomeConfig.Transition.MaterialPatchStrength
local T_SHARPEN = BiomeConfig.Transition.SharpenOnBanks
local T_BAND = BiomeConfig.Transition.TransitionBand

local VARIANT_SCALE = BiomeConfig.VariantScaleBlocks
local VARIANT_EDGE_JITTER = BiomeConfig.VariantEdgeJitter or 0

local CONTINENT_PIVOT = LandformConfig.ContinentPivot
local SEA_LEVEL = LandformConfig.SeaLevel

local ROCK_BLOCK = LandformConfig.RockBlock
local SNOW_BLOCK = LandformConfig.SnowBlock
local ICE_BLOCK = LandformConfig.IceBlock
local ROCK_RIDGE = LandformConfig.RockRidgeThreshold
local ROCK_FACE = LandformConfig.RockFaceThreshold
local ROCK_HEIGHT = LandformConfig.RockHeight
local CONTOUR_VARIATION = LandformConfig.SurfaceContourVariationBlocks
local ROCK_MIN_AMPLITUDE = LandformConfig.RockMinMountainAmplitude
local SHORE_BLOCK = LandformConfig.ShoreBlock
local SHORE_HEIGHT = LandformConfig.ShoreHeightBlocks

-- An infection reshapes the ground from this share of the blend, reaching
-- full strength INFECT_SPAN further in. Its blocks appear from about half.
local INFECT_START = 0.5
local INV_INFECT_SPAN = 1 / 0.4

-- A lake is named on the player's map only when its long semi-axis is at
-- least this many blocks; a pond is part of the country it sits in.
local NAMED_LAKE_REACH = 44

-- Places that are named for what generated there rather than for a landform.
local LABEL_SEA = "Sea"
local LABEL_LAKE = "Lake"
local LABEL_FROZEN_LAKE = "Frozen Lake"
local LABEL_BEACH = "Beach"

-- Lattice keys are packed into a single number so the cache needs no strings.
local KEY_OFFSET = 8192
local KEY_STRIDE = 65536

-- ---------------------------------------------------------------------------
-- Flattened tables
-- ---------------------------------------------------------------------------
-- Arrays instead of hash lookups: the per-column loop touches these once per
-- contributing profile, and array reads are meaningfully cheaper in Luau.

-- Everything a column can REPORT as its biome, terrain and infection alike.
local biomeCount = 0
local biomeNames = {}
local biomeIndexByName = {}
local biomeTop = {}
local biomeUnder = {}
-- The biome's own stone, or the world's rock block for a biome with none.
local biomeRock = {}
-- True for a biome whose ground is snow: cold shores, frozen beds.
local biomeCold = {}
-- How the biome's edge follows the land (BiomeConfig altitudeLean).
local biomeLean = {}
-- transitionBlock[a][b]: what a's top block becomes just before b, or nil.
local transitionBlock = {}

local biomeVariantNames = {}
local biomeVariantThresholds = {}
local anyBiomeHasVariants = false

--[[
	Profiles: one per (terrain biome, landform). The blend is over these.

	Held in one table rather than a local per array - a script may only hold
	200 locals - and localised inside the functions that loop over them.
]]
local profileCount = 0
local Prof = {
	biome = {}, -- terrain biome index
	label = {}, -- the landform's name for players
	top = {}, -- its surface block
	snowLine = {},
	spawn = {}, -- true for the spawn biome's profiles

	base = {}, continent = {}, hill = {}, rangeBias = {}, mountain = {},
	sharpness = {}, roughness = {}, cliff = {}, dune = {}, frost = {},
	river = {}, lake = {}, landmark = {}, aridity = {},
}
local profileBiome = Prof.biome
local profileIndex = {} -- [biomeName][landformName] = index
local defaultProfile = 1
-- firstProfile[biomeIndex]: a profile to fall back on for that biome.
local firstProfile = {}

-- Infections, by index. `biome` is the infection's index among biomeNames.
local infectionCount = 0
local Inf = { biome = {}, blocks = {}, top = {}, under = {}, stone = {}, lean = {}, prefix = {} }
local infectionIndexByName = {}

local spawnRadius = TerrainConfig.SpawnSafeRadiusBlocks
local spawnGuarantee = TerrainConfig.SpawnGuaranteeBlocks

local PLAINS_RADIUS = TerrainConfig.SpawnPlainsRadiusBlocks
local PLAINS_FADE = TerrainConfig.SpawnPlainsFadeBlocks
local PLAINS_VARY = TerrainConfig.SpawnPlainsEdgeVaryBlocks
-- Past this nothing is forced, so the test is skipped without a square root.
local PLAINS_OUTER_SQUARED = (PLAINS_RADIUS + PLAINS_FADE + PLAINS_VARY + 8) ^ 2

local function buildTables()
	for _, array in ipairs({
		biomeNames, biomeTop, biomeUnder, biomeRock, biomeCold, biomeLean, transitionBlock,
		biomeVariantNames, biomeVariantThresholds, firstProfile,
	}) do
		table.clear(array)
	end
	for _, array in pairs(Prof) do
		table.clear(array)
	end
	for _, array in pairs(Inf) do
		table.clear(array)
	end
	table.clear(biomeIndexByName)
	table.clear(profileIndex)
	table.clear(infectionIndexByName)

	biomeCount = 0
	profileCount = 0
	infectionCount = 0
	anyBiomeHasVariants = false

	local defaults = BiomeConfig.TerrainDefaults
	local spawnName = if BiomeConfig.Definitions[TerrainConfig.SpawnBiome]
			and not BiomeConfig.Definitions[TerrainConfig.SpawnBiome].infection
		then TerrainConfig.SpawnBiome
		else BiomeConfig.Fallback

	for _, name in ipairs(BiomeConfig.Order) do
		local def = BiomeConfig.Definitions[name]
		if def then
			biomeCount += 1
			local b = biomeCount

			biomeNames[b] = name
			biomeIndexByName[name] = b
			biomeTop[b] = def.topBlock
			biomeUnder[b] = def.underBlock
			biomeRock[b] = BiomeConfig.stoneFor(name, ROCK_BLOCK)
			biomeCold[b] = def.topBlock == SNOW_BLOCK
			biomeLean[b] = def.altitudeLean or 0

			if def.infection then
				infectionCount += 1
				local k = infectionCount
				infectionIndexByName[name] = k
				Inf.biome[k] = b
				Inf.blocks[k] = def.blocks
				Inf.top[k] = def.topBlock
				Inf.under[k] = def.underBlock
				Inf.stone[k] = def.stoneBlock or def.underBlock
				Inf.lean[k] = def.creepLean or 0
				Inf.prefix[k] = def.prefix
			else
				profileIndex[name] = {}
				for _, landform in ipairs(def.landforms) do
					profileCount += 1
					local i = profileCount

					-- A landform names what makes it different; the biome fills
					-- in the rest, and TerrainDefaults what the biome leaves out.
					local function field(key)
						local value = landform[key]
						if value == nil then
							value = def[key]
						end
						return if value ~= nil then value else defaults[key]
					end

					profileIndex[name][landform.name] = i
					firstProfile[b] = firstProfile[b] or i

					Prof.biome[i] = b
					Prof.label[i] = landform.label
					Prof.top[i] = landform.topBlock or def.topBlock
					Prof.snowLine[i] = field("snowLine")
					Prof.spawn[i] = name == spawnName

					Prof.base[i] = field("baseHeight")
					Prof.continent[i] = field("continentAmplitude")
					Prof.hill[i] = field("hillAmplitude")
					Prof.rangeBias[i] = field("rangeBias")
					Prof.mountain[i] = field("mountainAmplitude")
					Prof.sharpness[i] = field("ridgeSharpness")
					Prof.roughness[i] = field("roughness")
					Prof.cliff[i] = field("cliffStrength")
					Prof.dune[i] = field("duneAmplitude")
					Prof.frost[i] = field("frost")
					Prof.river[i] = field("riverAffinity")
					Prof.lake[i] = field("lakeAffinity")
					Prof.landmark[i] = field("landmarkAffinity")
					Prof.aridity[i] = field("aridity")
				end
			end

			--[[
				Variant weights, turned into cumulative thresholds in 0..1 so a
				lookup is a short walk instead of a sum. Normalised here, which
				lets the weights in the config be any scale the author finds
				readable.
			]]
			if def.variants and #def.variants > 0 then
				local names = table.create(#def.variants)
				local thresholds = table.create(#def.variants)

				local total = 0
				for _, variant in ipairs(def.variants) do
					total += variant.weight
				end

				local running = 0
				for index, variant in ipairs(def.variants) do
					running += variant.weight
					names[index] = variant.name
					-- The last threshold is pinned to 1, so floating-point drift
					-- can never leave a sliver of the field matching nothing.
					thresholds[index] = if index == #def.variants then 1 else running / total
				end

				biomeVariantNames[b] = names
				biomeVariantThresholds[b] = thresholds
				anyBiomeHasVariants = true
			end
		end
	end

	defaultProfile = firstProfile[biomeIndexByName[spawnName]] or 1

	for b = 1, biomeCount do
		transitionBlock[b] = {}
	end
	for pair, block in pairs(BiomeConfig.TransitionBlocks) do
		local a, b = string.match(pair, "^(.-)|(.+)$")
		local ia, ib = biomeIndexByName[a], biomeIndexByName[b]
		if ia and ib then
			transitionBlock[ia][ib] = block
		end
	end
end

-- ---------------------------------------------------------------------------
-- Noise fields
-- ---------------------------------------------------------------------------
-- Only the warp, climate and the variant field live here. Everything that
-- shapes the ground is Landform's.

local warpFieldX, warpFieldZ
local borderWarpX, borderWarpZ
local meanderX, meanderZ
local temperatureField, humidityField
local variantField
local activeSeed = 0

local function buildNoiseFields(seed)
	activeSeed = seed

	local function field(salt, plane, scale, octaves, persistence)
		return NoiseField.new(seed + salt, plane, octaves, persistence, 2, WORLD_SPAN / scale)
	end

	-- Distinct Y planes keep the fields from correlating with each other.
	warpFieldX = field(1, 3.17, WARP_SCALE, 1, 0.5)
	warpFieldZ = field(2, 19.43, WARP_SCALE, 1, 0.5)

	borderWarpX = field(8, 53.11, BORDER_WARP_SCALE, 1, 0.5)
	borderWarpZ = field(9, 71.29, BORDER_WARP_SCALE, 1, 0.5)
	meanderX = field(21, 97.61, MEANDER_SCALE, 1, 0.5)
	meanderZ = field(22, 113.87, MEANDER_SCALE, 1, 0.5)

	temperatureField = field(
		3, 41.09, CLIMATE_SCALE, BiomeConfig.ClimateOctaves, BiomeConfig.ClimatePersistence
	)
	humidityField = field(
		4, 67.71, CLIMATE_SCALE, BiomeConfig.ClimateOctaves, BiomeConfig.ClimatePersistence
	)

	-- The sub-biome field. Its own plane and offset, so which forest you are
	-- standing in is uncorrelated with the shape of the ground.
	variantField = field(
		7, 149.33, VARIANT_SCALE, BiomeConfig.VariantOctaves, BiomeConfig.VariantPersistence
	)
end

--[[
	Calibration for the variant field, so that a variant's `weight` means the
	share of ground it actually covers. fbm is a bell clustered around the
	middle, so the field is mapped through its own distribution first, which
	turns it uniform; the cut points then land where the weights say.
]]
local variantMean = 0.5
local variantSigma = 0.15

local function calibrateVariantField()
	if not anyBiomeHasVariants then
		return
	end

	local STEPS = 81
	local step = WORLD_SPAN / (STEPS - 1)

	local count = 0
	local sum = 0
	local sumSquares = 0

	for i = 0, STEPS - 1 do
		local bx = -WORLD_RADIUS + i * step
		for j = 0, STEPS - 1 do
			local bz = -WORLD_RADIUS + j * step
			local value = variantField:sample01(bx, bz, VARIANT_SCALE)

			count += 1
			sum += value
			sumSquares += value * value
		end
	end

	variantMean = sum / count

	local variance = sumSquares / count - variantMean * variantMean
	variantSigma = math.max(1e-4, math.sqrt(math.max(0, variance)))
end

--[[
	Which sub-region of its biome a column belongs to, or nil when the biome
	declares no variants. The FIELD is read off the lattice; only the edge
	jitter is per column.
]]
local function variantAt(biomeIndex, raw, bx, bz)
	local names = biomeVariantNames[biomeIndex]
	if not names then
		return nil
	end

	-- Bell -> uniform. The logistic is a standard approximation to the normal
	-- CDF, accurate to about one percent.
	local value = 1 / (1 + math.exp(-1.702 * (raw - variantMean) / variantSigma))

	-- Roughen the border so the treeline is ragged at tree scale.
	if VARIANT_EDGE_JITTER > 0 then
		local jitter = math.sin(bx * 12.9898 + bz * 78.233) * 43758.5453
		jitter -= math.floor(jitter)
		value += (jitter - 0.5) * VARIANT_EDGE_JITTER

		if value < 0 then
			value = 0
		elseif value > 1 then
			value = 1
		end
	end

	local thresholds = biomeVariantThresholds[biomeIndex]
	for index = 1, #thresholds do
		if value <= thresholds[index] then
			return names[index]
		end
	end

	return names[#names]
end

-- ---------------------------------------------------------------------------
-- Lattice cache
-- ---------------------------------------------------------------------------
-- Eight parallel numeric maps rather than one map of tables: no per-point
-- allocation, and clearing is eight table.clear calls.
--
-- EVICTION. Held in two generations rather than one map that is emptied when it
-- fills. Wiping wholesale is O(1) and safe - these are pure functions of
-- position - but it throws away the points being used RIGHT NOW along with the
-- ones that went cold, so a player standing on a cache boundary pays to
-- recompute their own surroundings immediately after clearing them.
--
-- Instead, a full young generation is demoted to old and a fresh young one
-- starts. A lookup that misses young but hits old is promoted back, so anything
-- still in use survives every rotation, while anything genuinely cold is
-- dropped one rotation later. Lookups stay O(1) - at worst two hash probes -
-- and total residency is still bounded by LatticeCacheLimit.

local FIELD_COUNT = 9

local young = {}
local old = {}
local latticeCount = 0
local oldLatticeCount = 0

for i = 1, FIELD_COUNT do
	young[i] = {}
	old[i] = {}
end

local LATTICE_GENERATION_LIMIT = math.max(1, math.floor(TerrainConfig.LatticeCacheLimit / 2))

local function rotateLatticeGenerations()
	for i = 1, FIELD_COUNT do
		old[i] = young[i]
		young[i] = {}
	end
	oldLatticeCount = latticeCount
	latticeCount = 0
end

local function clamp01(v)
	if v < 0 then
		return 0
	elseif v > 1 then
		return 1
	end
	return v
end

--[[
	Stretches raw fbm toward the extremes and applies the world-wide bias.
	Clamping at the ends is deliberate: it turns the tails into plateaus, which
	is what gives large, coherent hot and cold regions instead of thin slivers.
]]
local function shapeClimate(raw, bias)
	return clamp01(0.5 + raw * CONTRAST * 0.5 + bias)
end

--[[
	The climate at a position, after the ground it sits on has had its say.

	Two noise fields alone know nothing about the land under them, so where a
	biome goes and what shape the ground there is were independent rolls -
	which is what let snow country turn up on the coastal plain and deserts in
	basins. The continent field is the one piece of geography that exists
	before any biome is chosen, so it is what both corrections read.

	  high ground is COLDER   (BiomeConfig.TemperatureLapseRate)
	  low ground is WETTER    (BiomeConfig.HumidityLowlandBias)

	Sampled at region and province SITES only - a few hundred times for a whole
	session - so the extra continent sample costs nothing per column, and the
	same function runs inside calibrateClimateFit so a biome's SHARE of the
	world is unchanged by either correction. Only where it sits changes.
]]
local function climateAt(x, z)
	local elevation = Landform.continentAt(x, z) - CONTINENT_PIVOT

	local temperature = shapeClimate(
		temperatureField:sample(x, z, CLIMATE_SCALE), TEMP_BIAS - TEMP_LAPSE * elevation
	)
	local humidity = shapeClimate(
		humidityField:sample(x, z, CLIMATE_SCALE), HUMID_BIAS - HUMID_LOWLAND * elevation
	)

	return temperature, humidity
end

--[[
	Evaluates and caches one lattice point. ix/iz are lattice indices, so the
	world position is (ix * LATTICE_STEP, iz * LATTICE_STEP).

	Returns warpedX, warpedZ, continent, ranges, ridge, hills, riverness,
	basin, variant - in that order, matching the field arrays.

	The first two used to be temperature and humidity. They are the WARPED
	POSITION now: the region grid is what selects a biome, and it is looked up
	in warped space so that its cells come out as organic territories rather
	than as squares. Climate is still sampled, but only at region sites - a few
	hundred times for a whole session - so it left the lattice entirely and took
	two Perlin calls per lattice point with it.
]]
local function latticeAt(ix, iz)
	local key = (ix + KEY_OFFSET) * KEY_STRIDE + (iz + KEY_OFFSET)

	local y1 = young[1]
	local cached = y1[key]
	if cached ~= nil then
		return cached, young[2][key], young[3][key], young[4][key], young[5][key],
			young[6][key], young[7][key], young[8][key], young[9][key]
	end

	-- Still warm, one generation back. Read it all out BEFORE any rotation,
	-- which would otherwise overwrite the tables these values live in.
	local aged = old[1][key]
	if aged ~= nil then
		local a2, a3, a4 = old[2][key], old[3][key], old[4][key]
		local a5, a6, a7 = old[5][key], old[6][key], old[7][key]
		local a8, a9 = old[8][key], old[9][key]

		if latticeCount >= LATTICE_GENERATION_LIMIT then
			rotateLatticeGenerations()
		end

		young[1][key] = aged
		young[2][key] = a2
		young[3][key] = a3
		young[4][key] = a4
		young[5][key] = a5
		young[6][key] = a6
		young[7][key] = a7
		young[8][key] = a8
		young[9][key] = a9
		latticeCount += 1

		return aged, a2, a3, a4, a5, a6, a7, a8, a9
	end

	if latticeCount >= LATTICE_GENERATION_LIMIT then
		rotateLatticeGenerations()
	end

	local wx = ix * LATTICE_STEP
	local wz = iz * LATTICE_STEP

	--[[
		Domain warp, in two stages.

		The continental warp displaces the region lookup by hundreds of blocks,
		which is what turns a grid of cells into long interlocking territories.
		The border warp adds a few blocks of high-frequency wobble on top, which
		roughens the last stretch of an edge without being able to move it - so
		borders come out bitten rather than drawn, and the regions themselves
		stay whole.

		Amplitude has to stay well under the warp SCALE or the map folds back on
		itself and tears regions into pieces. At 495 over 2025 the gradient is
		about a third, comfortably smooth.
	]]
	local warpedX = wx
		+ warpFieldX:sample(wx, wz, WARP_SCALE) * WARP_STRENGTH
		+ meanderX:sample(wx, wz, MEANDER_SCALE) * MEANDER_STRENGTH
		+ borderWarpX:sample(wx, wz, BORDER_WARP_SCALE) * BORDER_WARP_STRENGTH
	local warpedZ = wz
		+ warpFieldZ:sample(wx, wz, WARP_SCALE) * WARP_STRENGTH
		+ meanderZ:sample(wx, wz, MEANDER_SCALE) * MEANDER_STRENGTH
		+ borderWarpZ:sample(wx, wz, BORDER_WARP_SCALE) * BORDER_WARP_STRENGTH

	-- The landform fields are sampled at the UNWARPED position: the warp is
	-- about the shape of biome borders, and applying it to the geography as
	-- well would drag rivers and ranges sideways with the biome map.
	local continent, ranges, ridge, hills, riverness, basin = Landform.sampleLow(wx, wz)

	-- The sub-biome field. On the lattice like everything else slow: it is a
	-- 260-block fbm, so four interpolated neighbours reproduce it exactly, and
	-- sampling it per column was the single largest noise cost in a chunk.
	local variant = variantField:sample01(wx, wz, VARIANT_SCALE)

	young[1][key] = warpedX
	young[2][key] = warpedZ
	young[3][key] = continent
	young[4][key] = ranges
	young[5][key] = ridge
	young[6][key] = hills
	young[7][key] = riverness
	young[8][key] = basin
	young[9][key] = variant
	latticeCount += 1

	return warpedX, warpedZ, continent, ranges, ridge, hills, riverness, basin, variant
end

-- Bilinear read of the lattice, filled into the caller's scratch array so that
-- eight interpolated values cost no allocation.
local sampled = table.create(FIELD_COUNT, 0)

local function sampleLattice(bx, bz)
	local fx = bx * INV_LATTICE_STEP
	local fz = bz * INV_LATTICE_STEP
	local ix = math.floor(fx)
	local iz = math.floor(fz)
	local tx = fx - ix
	local tz = fz - iz

	local a1, a2, a3, a4, a5, a6, a7, a8, a9 = latticeAt(ix, iz)
	local b1, b2, b3, b4, b5, b6, b7, b8, b9 = latticeAt(ix + 1, iz)
	local c1, c2, c3, c4, c5, c6, c7, c8, c9 = latticeAt(ix, iz + 1)
	local d1, d2, d3, d4, d5, d6, d7, d8, d9 = latticeAt(ix + 1, iz + 1)

	-- Written out rather than looped through a helper: this runs once per
	-- column, and a closure here would allocate 256 of them per chunk.
	local t0, t1

	t0 = a1 + (b1 - a1) * tx
	t1 = c1 + (d1 - c1) * tx
	sampled[1] = t0 + (t1 - t0) * tz

	t0 = a2 + (b2 - a2) * tx
	t1 = c2 + (d2 - c2) * tx
	sampled[2] = t0 + (t1 - t0) * tz

	t0 = a3 + (b3 - a3) * tx
	t1 = c3 + (d3 - c3) * tx
	sampled[3] = t0 + (t1 - t0) * tz

	t0 = a4 + (b4 - a4) * tx
	t1 = c4 + (d4 - c4) * tx
	sampled[4] = t0 + (t1 - t0) * tz

	t0 = a5 + (b5 - a5) * tx
	t1 = c5 + (d5 - c5) * tx
	sampled[5] = t0 + (t1 - t0) * tz

	t0 = a6 + (b6 - a6) * tx
	t1 = c6 + (d6 - c6) * tx
	sampled[6] = t0 + (t1 - t0) * tz

	t0 = a7 + (b7 - a7) * tx
	t1 = c7 + (d7 - c7) * tx
	sampled[7] = t0 + (t1 - t0) * tz

	t0 = a8 + (b8 - a8) * tx
	t1 = c8 + (d8 - c8) * tx
	sampled[8] = t0 + (t1 - t0) * tz

	t0 = a9 + (b9 - a9) * tx
	t1 = c9 + (d9 - c9) * tx
	sampled[9] = t0 + (t1 - t0) * tz

	return sampled
end

--[[
	How strongly the spawn area asserts itself at a position, from 1 at the
	origin to 0 past SpawnSafeRadiusBlocks. This is the DRY guarantee: neutral
	elevation, no dug water, no landmarks, so nobody spawns in a lake.

	Inside SpawnGuaranteeBlocks it is exactly 1 and measured as a SQUARE, so
	it lines up with the chunk grid; from there it smoothsteps down to 0.
]]
local function spawnInfluence(bx, bz)
	if spawnRadius <= 0 then
		return 0
	end

	-- Chebyshev distance: the guarantee is a square of chunks, not a disc.
	local square = math.max(math.abs(bx), math.abs(bz))
	if square <= spawnGuarantee then
		return 1
	end

	local distance = math.sqrt(bx * bx + bz * bz)
	if distance >= spawnRadius then
		return 0
	end

	local inner = math.min(spawnGuarantee, spawnRadius - 1)
	local k = 1 - (distance - inner) / (spawnRadius - inner)
	if k <= 0 then
		return 0
	elseif k >= 1 then
		return 1
	end

	return k * k * (3 - 2 * k)
end

--[[
	The STARTING PLAINS (TerrainConfig): how hard the blend is forced to the
	spawn biome here, exactly 1 everywhere within SpawnPlainsRadiusBlocks.

	The edge follows the land rather than a circle: it stands further out over
	rising ground and nearer in hollows (`hills` is the rolling-relief field
	at the column, 0..1), so where another biome does come this close its
	limit runs along the lie of the hills.
]]
local function plainsGuarantee(bx, bz, hills)
	local squared = bx * bx + bz * bz
	if squared >= PLAINS_OUTER_SQUARED then
		return 0
	end

	local edge = PLAINS_RADIUS + 8 + PLAINS_FADE + hills * PLAINS_VARY
	local k = (edge - math.sqrt(squared)) / PLAINS_FADE
	if k <= 0 then
		return 0
	elseif k >= 1 then
		return 1
	end

	return k * k * (3 - 2 * k)
end

-- ---------------------------------------------------------------------------
-- Regions
-- ---------------------------------------------------------------------------

-- The project's usual position hash: cheap, deterministic, no allocation.
local function hashCell(x, z, salt)
	local v = math.sin(x * 127.1 + z * 311.7 + salt) * 43758.5453
	return v - math.floor(v)
end

-- The plan for this seed (BiomeLayout). Replaced whole at init, never edited.
local layout = { profile = {}, infection = {}, regions = {}, missing = {} }

-- Where a cell's site is. A pure function of the cell and the seed; the
-- planner and the per-column lookup both use it, so they agree exactly.
local function siteOf(cx, cz)
	local jx = 0.5 + (hashCell(cx, cz, activeSeed * 0.011 + 3.1) - 0.5) * 2 * REGION_JITTER
	local jz = 0.5 + (hashCell(cx, cz, activeSeed * 0.011 + 7.9) - 0.5) * 2 * REGION_JITTER
	return (cx + jx) * REGION_CELL, (cz + jz) * REGION_CELL
end

-- Memoised cells: four parallel maps rather than a table per cell.
local regionSiteX = {}
local regionSiteZ = {}
local regionProfile = {}
local regionInfection = {}

local function regionAt(cx, cz)
	local key = (cx + KEY_OFFSET) * KEY_STRIDE + (cz + KEY_OFFSET)

	local cached = regionProfile[key]
	if cached ~= nil then
		return regionSiteX[key], regionSiteZ[key], cached, regionInfection[key]
	end

	local siteX, siteZ = siteOf(cx, cz)
	local profile = layout.profile[key] or defaultProfile
	local infection = layout.infection[key] or 0

	regionSiteX[key] = siteX
	regionSiteZ[key] = siteZ
	regionProfile[key] = profile
	regionInfection[key] = infection

	return siteX, siteZ, profile, infection
end

-- ---------------------------------------------------------------------------
-- Blending
-- ---------------------------------------------------------------------------

--[[
	Scratch buffers, reused across calls. Generation is single-threaded per
	chunk and these never survive a yield.

	THERE ARE TWO SETS. Resolving a lake cell asks what the ground is like at
	positions around the lake, and that question is a blend, asked from inside
	compose while the COLUMN blend is still being read. Handing the buffers in
	keeps the two from overwriting each other, and means the site answer and
	the column answer go through identical arithmetic.
]]
local Column = {
	weight = table.create(16, 0), profile = table.create(9, 0), distance = table.create(9, 0),
	infection = table.create(9, 0), infectionWeight = table.create(4, 0),
}
local Site = {
	weight = table.create(16, 0), profile = table.create(9, 0), distance = table.create(9, 0),
	infection = table.create(9, 0), infectionWeight = table.create(4, 0),
}
local biomeWeight = table.create(8, 0)

--[[
	Turns a warped position into normalised profile weights in `set.weight`
	and infection weights in `set.infectionWeight`.

	Every one of the nine cells around the column contributes whatever the
	falloff gives it, which is nothing for most of them, and two cells with
	the SAME profile simply add together, which is what merges neighbouring
	cells into one territory. Nine is enough: BiomeConfig.validate refuses a
	jitter and blend width that would let a tenth cell matter.

	`guarantee` is the starting Plains, measured by the caller at the column's
	REAL position (the warped one can be hundreds of blocks away). At 1 the
	result is the spawn biome and nothing else: other biomes' weights and
	every infection are taken out and the spawn biome's own landforms keep
	their proportions.
]]
local function computeBlend(warpedX, warpedZ, guarantee, set)
	local weights = set.weight
	local cellProfile, cellDistance, cellInfection = set.profile, set.distance, set.infection
	local infectionWeight = set.infectionWeight

	for i = 1, profileCount do
		weights[i] = 0
	end
	for k = 1, infectionCount do
		infectionWeight[k] = 0
	end

	local cx = math.floor(warpedX * INV_REGION_CELL)
	local cz = math.floor(warpedZ * INV_REGION_CELL)

	local nearest = math.huge
	local slot = 0

	for ox = -1, 1 do
		for oz = -1, 1 do
			local siteX, siteZ, profile, infection = regionAt(cx + ox, cz + oz)
			local dx = warpedX - siteX
			local dz = warpedZ - siteZ
			local distance = dx * dx + dz * dz

			slot += 1
			cellProfile[slot] = profile
			cellInfection[slot] = infection
			cellDistance[slot] = distance

			if distance < nearest then
				nearest = distance
			end
		end
	end

	local total = 0
	nearest = math.sqrt(nearest)
	local cutoffSquared = (nearest + REGION_BLEND) ^ 2

	for i = 1, 9 do
		-- Most sites cannot contribute. Reject in squared distance, saving
		-- their square roots on every column.
		local squared = cellDistance[i]
		if squared < cutoffSquared then
			local falloff = 1 - (math.sqrt(squared) - nearest) * INV_REGION_BLEND
			if falloff > 0 then
				local weight = falloff * falloff
				local profile = cellProfile[i]
				weights[profile] += weight
				total += weight

				local infection = cellInfection[i]
				if infection ~= 0 then
					infectionWeight[infection] += weight
				end
			end
		end
	end

	if total <= 0 then
		-- Slot 5 is the column's own cell.
		weights[cellProfile[5]] = 1
		total = 1
	end

	local inverseTotal = 1 / total
	for i = 1, profileCount do
		weights[i] *= inverseTotal
	end
	for k = 1, infectionCount do
		infectionWeight[k] *= inverseTotal
	end

	if guarantee > 0 then
		local isSpawn = Prof.spawn
		local kept = 0
		for i = 1, profileCount do
			if isSpawn[i] then
				kept += weights[i]
			end
		end

		for i = 1, profileCount do
			local target = 0
			if isSpawn[i] then
				if kept > 1e-6 then
					target = weights[i] / kept
				elseif i == defaultProfile then
					target = 1
				end
			end
			weights[i] += (target - weights[i]) * guarantee
		end

		for k = 1, infectionCount do
			infectionWeight[k] *= 1 - guarantee
		end
	end
end

--[[
	Blends the PARAMETERS of the weighted profiles into a Landform profile
	table. One shared geography, many flavours, and every transition gradual
	because every one of these numbers crosses a border as a ramp.

	`dryness` is 1 minus the spawn influence. It scales the affinities for
	water that is CUT or DUG and for landmarks, so the channel is never carved
	in the first place, and it is the floor under the ground that keeps the
	sea out of the spawn area (see Landform.compose).

	Returns the blended mountain amplitude and frost, which the surface rules
	need and Landform does not keep.
]]
local function blendProfile(weights, into, dryness)
	local pBase, pContinent, pHill, pRangeBias = Prof.base, Prof.continent, Prof.hill, Prof.rangeBias
	local pMountain, pSharpness, pRoughness, pCliff = Prof.mountain, Prof.sharpness, Prof.roughness, Prof.cliff
	local pDune, pFrost, pRiver, pLake = Prof.dune, Prof.frost, Prof.river, Prof.lake
	local pLandmark, pAridity = Prof.landmark, Prof.aridity

	local base, continent, hill, rangeBias, mountain = 0, 0, 0, 0, 0
	local sharpness, roughness, cliff, dune, frost = 0, 0, 0, 0, 0
	local river, lake, landmark, aridity = 0, 0, 0, 0

	for i = 1, profileCount do
		local weight = weights[i]
		if weight > 0 then
			base += pBase[i] * weight
			continent += pContinent[i] * weight
			hill += pHill[i] * weight
			rangeBias += pRangeBias[i] * weight
			mountain += pMountain[i] * weight
			sharpness += pSharpness[i] * weight
			roughness += pRoughness[i] * weight
			cliff += pCliff[i] * weight
			dune += pDune[i] * weight
			frost += pFrost[i] * weight
			river += pRiver[i] * weight
			lake += pLake[i] * weight
			landmark += pLandmark[i] * weight
			aridity += pAridity[i] * weight
		end
	end

	into.baseHeight = base
	into.continentAmplitude = continent
	into.hillAmplitude = hill
	into.rangeBias = rangeBias
	into.mountainAmplitude = mountain
	into.ridgeSharpness = sharpness
	into.roughness = roughness
	into.cliffStrength = cliff
	into.duneAmplitude = dune
	into.riverAffinity = river * dryness
	into.lakeAffinity = lake * dryness
	into.landmarkAffinity = landmark * dryness
	into.aridity = aridity
	into.waterAllowed = dryness

	return mountain, frost
end

-- 1 well inside the world, easing to 0 at the boundary. Since MinHeight is
-- below the water table, that turns the border into a coastline.
local function edgeFactor(bx, bz)
	if EDGE_FALLOFF <= 0 then
		return 1
	end

	local marginX = WORLD_RADIUS - math.abs(bx)
	local marginZ = WORLD_RADIUS - math.abs(bz)
	local margin = if marginX < marginZ then marginX else marginZ

	if margin >= EDGE_FALLOFF then
		return 1
	elseif margin <= 0 then
		return 0
	end

	local k = margin / EDGE_FALLOFF
	return k * k * (3 - 2 * k)
end

--[[
	The surface block of a dry column, before any border or infection changes
	it. `biome` and `landform` are the terrain biome and the profile that won
	the column.

	Cliff faces show the biome's stone and the ledges between them keep their
	cover, which is what gives the snow peaks rocky faces under white tops and
	the desert ridges their banded sandstone. Reuses the coherent detail and
	variant fields for contour variation, so there is no per-block lottery.
]]
local function surfaceBlock(biome, landform, height, mountain, mountainAmplitude, detail, shoreLevel, face, frost, patch)
	local mountainous = mountainAmplitude >= ROCK_MIN_AMPLITUDE
	if mountainous and face > ROCK_FACE + detail * 0.08 then
		return biomeRock[biome]
	end

	local cold = biomeCold[biome]
	if cold or height >= Prof.snowLine[landform] + detail * CONTOUR_VARIATION then
		-- Bare ice on the floor of an ice basin, in broad patches.
		if frost > 0.72 and patch > -0.08 then
			return ICE_BLOCK
		end
		return SNOW_BLOCK
	end

	-- Warm country: bare rock on the crest of a ridge and on anything high.
	if mountainous and mountain > ROCK_RIDGE + 0.07 + detail * 0.025 then
		return biomeRock[biome]
	end
	if height >= ROCK_HEIGHT + detail * CONTOUR_VARIATION then
		return biomeRock[biome]
	end

	if shoreLevel > 0 and height >= shoreLevel and height <= shoreLevel + SHORE_HEIGHT then
		-- Inland temperate lakes keep grassy banks; sand belongs to the sea's
		-- coasts and to the desert.
		if biomeTop[biome] == SHORE_BLOCK or shoreLevel <= SEA_LEVEL then
			return SHORE_BLOCK
		end
	end

	return Prof.top[landform]
end

-- ---------------------------------------------------------------------------
-- The site probe
-- ---------------------------------------------------------------------------

--[[
	What the ground is like at an arbitrary POSITION, for Landform's cell
	grids: fills `into` (one of Landform's profile tables) with the blended
	profile there, exactly as sampleColumn would for a column at that spot.

	Called from inside Landform.compose while a column is halfway through
	being built, so it must not touch Landform.Profile, must use the Site
	buffers, and does not go through the lattice (which is sized and evicted
	for the columns a player is standing near): it warps its own position.

	`hills` is the rolling-relief field there if the caller has it, for the
	shape of the starting Plains' edge.
]]
local function probeSite(x, z, into, hills)
	local warpedX = x
		+ warpFieldX:sample(x, z, WARP_SCALE) * WARP_STRENGTH
		+ meanderX:sample(x, z, MEANDER_SCALE) * MEANDER_STRENGTH
		+ borderWarpX:sample(x, z, BORDER_WARP_SCALE) * BORDER_WARP_STRENGTH
	local warpedZ = z
		+ warpFieldZ:sample(x, z, WARP_SCALE) * WARP_STRENGTH
		+ meanderZ:sample(x, z, MEANDER_SCALE) * MEANDER_STRENGTH
		+ borderWarpZ:sample(x, z, BORDER_WARP_SCALE) * BORDER_WARP_STRENGTH

	local influence = spawnInfluence(x, z)
	computeBlend(warpedX, warpedZ, plainsGuarantee(x, z, hills or 0.5), Site)
	blendProfile(Site.weight, into, 1 - influence)

	into.infection = 0
	into.infectionDepth = 0
	into.continentEase = influence
	into.edge = edgeFactor(x, z)
end

-- ---------------------------------------------------------------------------
-- Public API
-- ---------------------------------------------------------------------------

-- What the last sampleColumn call found, for describe(). Plain upvalues, so
-- recording it costs the hot path three assignments and no allocation.
local lastLabel = ""
local lastLandform = ""
local lastInfection = 0

-- "Corrupted Dunes" and the like, built once each.
local prefixed = {}

--[[
	Must be called before sampling. Safe to call again to reseed; caches are
	dropped so nothing stale survives.
]]
function BiomeMap.init(seed)
	TerrainConfig.validate()
	BiomeConfig.validate()

	-- Perlin repeats every 256 lattice units; a scale below this makes the
	-- same layout tile across the map.
	local minScale = WORLD_SPAN / 200
	if CLIMATE_SCALE < minScale or WARP_SCALE < minScale then
		warn(string.format(
			"[BiomeMap] ClimateScaleBlocks (%d) / ClimateWarpScaleBlocks (%d) should exceed "
				.. "%.1f at this world radius, or the biome layout will visibly repeat.",
			CLIMATE_SCALE, WARP_SCALE, minScale
		))
	end

	spawnRadius = TerrainConfig.SpawnSafeRadiusBlocks
	spawnGuarantee = TerrainConfig.SpawnGuaranteeBlocks

	buildTables()
	buildNoiseFields(seed or 0)
	Landform.init(seed or 0)
	calibrateVariantField()

	local treatments = {}
	for name, k in pairs(infectionIndexByName) do
		treatments[k] = BiomeConfig.Definitions[name].treatment
	end
	Landform.setTreatments(treatments)

	-- The plan. Everything it reads is a pure function of the seed, so the
	-- same seed gives the same world whatever order its chunks load in.
	layout = BiomeLayout.plan(seed or 0, {
		cellBlocks = REGION_CELL,
		worldRadius = WORLD_RADIUS,
		-- How far from the origin a column's warped lookup can land, plus the
		-- ring of cells its blend reads.
		reachBlocks = WORLD_RADIUS + WARP_STRENGTH + MEANDER_STRENGTH + BORDER_WARP_STRENGTH + REGION_CELL,
		coreBlocks = TerrainConfig.SpawnPlainsCoreBlocks,
		siteOf = siteOf,
		climateAt = climateAt,
		geographyAt = Landform.geographyAt,
		profileIndex = profileIndex,
		infectionIndex = infectionIndexByName,
	})

	for _, name in ipairs(layout.missing) do
		warn(string.format(
			"[BiomeMap] seed %d has no room for a %s region; this world generates without one.",
			seed or 0, name
		))
	end

	-- Last: the probe runs a full blend, so everything it reads has to be
	-- standing. Installing it also drops Landform's cell caches.
	Landform.setSiteProbe(probeSite)

	table.clear(prefixed)
	BiomeMap.clearCaches()
end

function BiomeMap.clearCaches()
	for i = 1, FIELD_COUNT do
		table.clear(young[i])
		table.clear(old[i])
	end
	latticeCount = 0
	oldLatticeCount = 0

	-- Keyed on the seed, so a reseed has to drop them. Bounded by the cells
	-- of the plan - a few hundred - so they are never evicted, only cleared.
	table.clear(regionSiteX)
	table.clear(regionSiteZ)
	table.clear(regionProfile)
	table.clear(regionInfection)

	Landform.clearCaches()
end

--[[
	Climate at a block position, after warping and shaping: what the planner
	saw when it placed the regions. Useful for debugging.
]]
function BiomeMap.sampleClimate(bx, bz)
	local fields = sampleLattice(bx, bz)
	return climateAt(fields[1], fields[2])
end

--[[
	Works out, in slices, the costly cells the columns of a block rectangle
	will need (the lakes, see Landform.prepareLakes), so sampling them after
	is quick. Changes no answer; the chunk generator calls it before reading a
	chunk's columns. `slice` may yield.
]]
function BiomeMap.prepareArea(minX, minZ, maxX, maxZ, slice)
	Landform.prepareLakes(minX, minZ, maxX, maxZ, slice)
end

--[[
	The one function chunk generation calls per column.

	Returns: height (integer blocks - the top of the SOLID ground), biomeName,
	topBlockName, underBlockName, variantName (nil when the biome declares
	none), waterTop (block y of the water surface, 0 when dry), nearWater (a
	dry column a neighbour's water might stand above: see GeneratedColumns).

	Multiple values rather than a table on purpose - this runs 256 times per
	chunk and the table would be pure garbage.
]]
function BiomeMap.sampleColumn(bx, bz)
	-- Read out of the shared lattice buffer IMMEDIATELY: resolving a lake cell
	-- inside compose probes other positions and may overwrite it.
	local fields = sampleLattice(bx, bz)
	local warpedX, warpedZ = fields[1], fields[2]
	local continentValue, rangeValue, ridgeValue = fields[3], fields[4], fields[5]
	local hillValue, riverValue, basinValue = fields[6], fields[7], fields[8]
	local variantValue = fields[9]

	-- Both measured at the REAL position, not the warped one.
	local influence = spawnInfluence(bx, bz)
	computeBlend(warpedX, warpedZ, plainsGuarantee(bx, bz, hillValue), Column)

	local weights = Column.weight
	local profile = Landform.Profile
	local mountainAmp, frost = blendProfile(weights, profile, 1 - influence)

	-- The strongest infection here, if any.
	local infection, infectionShare = 0, 0
	local infectionWeight = Column.infectionWeight
	for k = 1, infectionCount do
		local share = infectionWeight[k]
		if share > infectionShare then
			infection = k
			infectionShare = share
		end
	end

	profile.infection = infection
	if infection ~= 0 and infectionShare > INFECT_START then
		local depth = (infectionShare - INFECT_START) * INV_INFECT_SPAN
		profile.infectionDepth = if depth > 1 then 1 else depth
	else
		profile.infectionDepth = 0
	end

	-- The starting area is pulled toward NEUTRAL ELEVATION, so a seed whose
	-- continental lowland lies under the origin does not open in a sea.
	-- Applied to the FIELD, so the river reference and the mountain lift stay
	-- consistent with the ground.
	local continentHere = continentValue
	if influence > 0 then
		continentHere += (CONTINENT_PIVOT - continentHere) * influence
	end

	local detail = Landform.detail(bx, bz)
	local height, waterTop, mountainTerm, shoreLevel, face, bankMix, lakeLevel, lakeReach, stone, lakeAbove =
		Landform.compose(
			bx, bz,
			continentHere, rangeValue, ridgeValue, hillValue, riverValue, basinValue,
			detail,
			edgeFactor(bx, bz)
		)

	-- Which terrain biomes share this column, and the two strongest.
	for b = 1, biomeCount do
		biomeWeight[b] = 0
	end
	for i = 1, profileCount do
		local weight = weights[i]
		if weight > 0 then
			biomeWeight[profileBiome[i]] += weight
		end
	end

	local winner, winnerWeight, runner, runnerWeight = 0, -1, 0, 0
	for b = 1, biomeCount do
		local weight = biomeWeight[b]
		if weight > winnerWeight then
			runner, runnerWeight = winner, winnerWeight
			winner, winnerWeight = b, weight
		elseif weight > runnerWeight then
			runner, runnerWeight = b, weight
		end
	end

	--[[
		How the land here leans a border: `altitude` is positive on rises and
		ridges and negative in hollows, `patch` is a coherent field a few
		dozen blocks across, and `sharpen` shrinks both on a river bank or a
		cliff, where the change should follow the bank or the cliff.
	]]
	local altitude = (hillValue - 0.5) * 2 + mountainTerm
	local patch = detail * 0.6 + (variantValue - 0.5) * 0.8
	local sharpen = 1 - T_SHARPEN * (if bankMix > face then bankMix else face)

	--[[
		WHAT A COLUMN REPORTS AND WHAT IT LOOKS LIKE ARE DECIDED SEPARATELY.

		`identity` is the biome with the larger share of the blend, with no
		leaning: a clean line, so a region is one piece and the biome a player
		is told they are in does not flip as they cross a ridge. `winner` is
		the biome whose SURFACE the column wears, and that line is the leaned,
		patchy one. Near a border they differ: a snow-capped rise just outside
		the snow country is still Plains, wearing snow.
	]]
	local identity = winner

	local transition = nil
	if runnerWeight > 0.02 then
		-- No leaning a border from deep inside one biome: nothing moves until
		-- the other biome holds a real share of the blend.
		local near = (runnerWeight - 0.08) * 4
		if near > 1 then
			near = 1
		elseif near < 0 then
			near = 0
		end

		local margin = winnerWeight - runnerWeight
			+ ((biomeLean[winner] - biomeLean[runner]) * altitude * T_LEAN + patch * T_PATCH)
				* sharpen * near
		if margin < 0 then
			winner, runner = runner, winner
			margin = -margin
		end
		-- The transition block comes and goes in patches of its own, so the
		-- last of the grass dries out in drifts rather than along a contour.
		if margin + (detail * 0.7 - (variantValue - 0.5)) * T_MATERIAL * near < T_BAND then
			transition = transitionBlock[winner][runner]
		end
	end

	-- The strongest landform here of the biome whose surface this is, and of
	-- the biome the column reports (the same one away from a border).
	local landform, landformWeight = firstProfile[winner], -1
	for i = 1, profileCount do
		if profileBiome[i] == winner and weights[i] > landformWeight then
			landform = i
			landformWeight = weights[i]
		end
	end

	local named = landform
	if identity ~= winner then
		named, landformWeight = firstProfile[identity], -1
		for i = 1, profileCount do
			if profileBiome[i] == identity and weights[i] > landformWeight then
				named = i
				landformWeight = weights[i]
			end
		end
	end

	local under = biomeUnder[winner]
	local top
	local frozen = false
	local beach = false

	if waterTop > 0 then
		if frost > 0.5 and waterTop > SEA_LEVEL then
			-- Frozen over: the water becomes a sheet of ice at its own level.
			height = waterTop
			waterTop = 0
			top = ICE_BLOCK
			under = ICE_BLOCK
			frozen = true
		else
			local cold = biomeCold[winner] or height >= Prof.snowLine[landform]
			top = if cold then biomeRock[winner]
				else if waterTop - height <= SHORE_HEIGHT then SHORE_BLOCK else under
		end
	else
		top = surfaceBlock(
			winner, landform, height, mountainTerm, mountainAmp, detail, shoreLevel, face, frost, patch
		)
		beach = top == SHORE_BLOCK and shoreLevel <= SEA_LEVEL and height <= SEA_LEVEL + SHORE_HEIGHT
		if transition and top == biomeTop[winner] then
			top = transition
		end
	end

	--[[
		The infection. A column REPORTS it where its share of the blend is over
		half - the same clean line as a biome's identity. Its SURFACE is leaned
		the way a border is: by creepLean (Corruption into the hollows first,
		Crimson onto the crests) and in patches, so its blocks show in pockets
		a little outside that line and leave gaps a little inside it. The lean
		is scaled by the share, so it cannot reach past the infection's own
		blend band.
	]]
	local reported = identity
	local infected = 0
	if infectionShare > 0.5 then
		reported = Inf.biome[infection]
		infected = infection
	end
	if infection ~= 0 then
		local near = infectionShare * 4
		if near > 1 then
			near = 1
		end

		local creep = infectionShare
			+ (Inf.lean[infection] * altitude * T_LEAN - patch * T_PATCH) * sharpen * near
		if creep > 0.5 then
			local blocks = Inf.blocks[infection]
			top = if stone >= 0.5 then Inf.stone[infection] else (blocks[top] or Inf.top[infection])
			under = blocks[under] or Inf.under[infection]
		end
	end

	-- What the place is called (see describe).
	if waterTop > 0 and waterTop <= SEA_LEVEL then
		lastLabel = LABEL_SEA
		infected = 0
	elseif lakeLevel > 0 and lakeReach >= NAMED_LAKE_REACH and (waterTop > 0 or frozen or height <= lakeLevel + 2) then
		lastLabel = if frozen then LABEL_FROZEN_LAKE else LABEL_LAKE
	elseif beach then
		lastLabel = LABEL_BEACH
	else
		lastLabel = Prof.label[named]
	end
	lastLandform = Prof.label[named]
	lastInfection = infected

	return height,
		biomeNames[reported],
		top,
		under,
		variantAt(reported, variantValue, bx, bz),
		waterTop,
		-- nearWater: a DRY column below the water it is near (its river's
		-- surface, its lake, a lake just past its rim), so a neighbour's water
		-- could stand above it.
		-- GeneratedColumns raises such a bank to the water (its levee pass).
		-- (At or below: the next column's surface can sit a block higher than
		-- this one's, as roughness varies, which is the one-block leak.)
		waterTop <= height and ((bankMix > 0 and shoreLevel >= height) or lakeAbove)
end

--[[
	The biome at a column, the name of the place it is part of, and the
	landform under it.

	The place is derived from what actually generated there: the landform
	("Ice Basin", "Dunes"), or "Lake", "Beach" and "Sea" where the column is
	one, with the infection's prefix on infected ground ("Corrupted Beach").
	The biome is the same name sampleColumn reports, which is what gameplay
	systems key on; the place is for the player.

	The third value is the terrain landform's label on clean ground ("Lakeland"
	even where the place is "Lake" or "Beach") and nil on infected ground. It is
	what lets a creature belong to one landform of a biome (EnemySpawner).

	A single column's answer changes block by block along a shore. Anything
	shown to a player should take a vote over a few columns and hold it for a
	moment, as PlayerBiome does.
]]
function BiomeMap.describe(bx, bz)
	local _height, biome = BiomeMap.sampleColumn(bx, bz)

	local label = lastLabel
	local infection = lastInfection
	if infection ~= 0 then
		local names = prefixed[infection]
		if not names then
			names = {}
			prefixed[infection] = names
		end
		local name = names[label]
		if not name then
			name = Inf.prefix[infection] .. " " .. label
			names[label] = name
		end
		label = name
	end

	return biome, label, if infection == 0 then lastLandform else nil
end

-- Every landform label a world can show, by biome name, for UI tables and
-- review tools: { Snow = { "Snowfield", "Ice Basin", "Frost Peaks" }, ... }.
function BiomeMap.placeLabels()
	local out = {}
	for i = 1, profileCount do
		local name = biomeNames[profileBiome[i]]
		out[name] = out[name] or {}
		table.insert(out[name], Prof.label[i])
	end
	return out
end

function BiomeMap.getStats()
	local regions = 0
	for _ in pairs(regionProfile) do
		regions += 1
	end

	local landform = Landform.getStats()

	return {
		seed = activeSeed,
		biomeCount = biomeCount,
		profileCount = profileCount,
		latticePoints = latticeCount + oldLatticeCount,
		latticeYoung = latticeCount,
		latticeOld = oldLatticeCount,
		regionCells = regions,

		-- The plan: one row per grown region, { biome, cells, x, z, landforms }.
		regions = layout.regions,
		missingBiomes = layout.missing,

		-- Lake cells resolved so far that hold water.
		lakeCells = landform.lakeCells,
		lakeKinds = landform.lakeKinds,
	}
end

return BiomeMap
