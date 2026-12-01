--[[
	GeneratedColumns

	What the generator says a column is, before anyone has touched it: the
	place's column source (the open world's BiomeMap, or the Island template),
	whether caves are carved here, and the two-generation speed cache in front
	of sampleColumn. Part of TerrainManager; see TerrainManager for the map of
	terrain modules.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local TerrainShared = Shared:WaitForChild("Terrain")
local TerrainConfig = require(TerrainShared:WaitForChild("TerrainConfig"))
local TerrainGrid = require(TerrainShared:WaitForChild("TerrainGrid"))
local BiomeMap = require(TerrainShared:WaitForChild("BiomeMap"))
local IslandShape = require(TerrainShared:WaitForChild("IslandShape"))
local CaveConfig = require(TerrainShared:WaitForChild("CaveConfig"))
local LandformConfig = require(TerrainShared:WaitForChild("LandformConfig"))
local PlaceConfig = require(Shared:WaitForChild("PlaceConfig"))
local Profiler = require(Shared:WaitForChild("Debug"):WaitForChild("Profiler"))

local GeneratedColumns = {}

local FLOOR_Y = TerrainConfig.WorldFloorY
local BLOCK_KEY_OFFSET = TerrainGrid.BLOCK_KEY_OFFSET
local BLOCK_KEY_STRIDE = TerrainGrid.BLOCK_KEY_STRIDE

--[[
	Where columns come from: the open world's BiomeMap, or in the Island place
	the island template. Both answer sampleColumn with the same six values, so
	nothing below this line knows which place it is in. TerrainConfig and
	OreConfig make the matching size, depth and ore adjustments themselves.
]]
local ColumnSource = if PlaceConfig.isIsland() then IslandShape else BiomeMap
GeneratedColumns.source = ColumnSource

--[[
	CAVES

	The heightmap says a column is solid from the floor to its height. Caves
	are the second thing, after the island's underside, that make that untrue
	for GENERATED ground - so every place that reads the heightmap for a chunk
	that is not loaded also asks CaveMap, and a loaded chunk has its cave
	cells marked removed at generation, before structures and before player
	edits are replayed. From then on cave air is mined-out space, which the
	renderer, mining, placement, support queries and persistence already
	understand: nothing stores it, and a chunk carves it again identically
	every time it streams in.
]]
local CAVES_ENABLED = CaveConfig.Enabled and (CaveConfig.EnabledOnIsland or not PlaceConfig.isIsland())
GeneratedColumns.cavesEnabled = CAVES_ENABLED

--[[
	THE VILLAGE PLATEAU

	The open world's spawn village stands on level ground: inside
	SpawnZones.VillageFlatBlocks every column is generated at one height, and
	over the next VillageBlendBlocks the ground eases back to its own height
	in whole-block terraces. The height is the median of the natural ground
	inside the flat circle, so the plateau sits in the land rather than on a
	mound or in a pit. Applied here, to the column source's answer, so every
	reader of generated ground (chunks, GetSurfaceY, structures) agrees.
	Water is dried out inside the ring. Caves never reach this far in
	(CaveConfig.SpawnExclusionBlocks). Islands have no village.
]]
local VILLAGE_ENABLED = not PlaceConfig.isIsland()
local VILLAGE_FLAT = TerrainConfig.SpawnZones.VillageFlatBlocks
local VILLAGE_OUTER = VILLAGE_FLAT + TerrainConfig.SpawnZones.VillageBlendBlocks
local VILLAGE_OUTER_SQUARED = VILLAGE_OUTER * VILLAGE_OUTER
local villageHeight = nil

local function plateauHeight()
	if villageHeight then
		return villageHeight
	end
	local heights = {}
	-- Every other column each way: the median of ~530 samples, the same cost
	-- as the old 13-block village's full survey (this runs once, unsliced).
	for bx = -VILLAGE_FLAT, VILLAGE_FLAT - 1, 2 do
		for bz = -VILLAGE_FLAT, VILLAGE_FLAT - 1, 2 do
			local x, z = bx + 0.5, bz + 0.5
			if x * x + z * z <= VILLAGE_FLAT * VILLAGE_FLAT then
				table.insert(heights, (ColumnSource.sampleColumn(bx, bz)))
			end
		end
	end
	table.sort(heights)
	villageHeight = heights[math.ceil(#heights / 2)]
	return villageHeight
end

--[[
	THE LEVEE PASS

	Water must be held. A lake fitted to its hollow, or a river cut below its
	banks, can still leave a dry column beside it whose ground is LOWER than
	the water's surface; Terrain water does not flow, so that stood a sheer
	face of water in the air - one block tall (a lone 4x4x4 "waterfall"
	cube) up to a whole lake hanging over a drop.

	So a dry column BiomeMap marks as near water (a river's flood plain, or
	below a nearby lake's level) looks at its four neighbours and is raised
	to the highest water standing beside it: a bank. Only those columns pay
	the four extra samples, and the answer depends on raw columns alone, so
	it is the same whichever order chunks are built in.
]]
local function leveeHeight(blockX, blockZ, height)
	local raise = height
	for i = 1, 4 do
		local nx = blockX + (if i == 1 then 1 elseif i == 2 then -1 else 0)
		local nz = blockZ + (if i == 3 then 1 elseif i == 4 then -1 else 0)
		local h, _, _, _, _, w = ColumnSource.sampleColumn(nx, nz)
		if w > h and w > raise then
			raise = w
		end
	end
	if raise > height then
		Profiler.count("Terrain.leveeRaised")
	end
	return raise
end

-- The plateau's own ground: a column raised out of water (or off a beach)
-- keeps the block it had down there unless told otherwise, which left the
-- plateau a disc of sand and seabed dirt where spawn met the sea.
local VILLAGE_TOP, VILLAGE_UNDER = "Grass", "Dirt"
local SHORE_BLOCK = LandformConfig.ShoreBlock

-- Height, water and surface blocks of a column after the plateau, or the
-- inputs unchanged. Only called on a cache miss, so its cost is per column,
-- not per query. Inside the flat circle the ground is always grass over dirt;
-- in the blend ring only a column that was wet or beach turns to grass.
local function villageColumn(blockX, blockZ, height, water, top, under)
	local x, z = blockX + 0.5, blockZ + 0.5
	local d2 = x * x + z * z
	if d2 >= VILLAGE_OUTER_SQUARED then
		return height, water, top, under
	end
	local target = plateauHeight()
	local d = math.sqrt(d2)
	if d <= VILLAGE_FLAT then
		return target, math.min(water, target), VILLAGE_TOP, VILLAGE_UNDER
	end
	local t = (d - VILLAGE_FLAT) / (VILLAGE_OUTER - VILLAGE_FLAT)
	local ease = t * t * (3 - 2 * t)
	local eased = math.floor(target + (height - target) * ease + 0.5)
	-- Still under the water there (the plateau meets the sea): the ring is a
	-- shore sloping into it. Drying it out instead left a sheer wall of water
	-- standing at the ring's edge. Lakes and rivers never come this close
	-- (the spawn guarantee keeps them out), only the sea.
	if water > eased then
		return eased, water, top, under
	end
	if water > height or top == SHORE_BLOCK then
		top, under = VILLAGE_TOP, VILLAGE_UNDER
	end
	return eased, water, top, under
end

-- The plateau's ground height in blocks (open world only).
function GeneratedColumns.villageHeight()
	return if VILLAGE_ENABLED then plateauHeight() else nil
end

-- ---------------------------------------------------------------------------
-- Generated column cache
-- ---------------------------------------------------------------------------
-- BiomeMap is a pure function of position, so this is purely a speed cache and
-- can be dropped at any time. It exists because visibility culling and
-- structure validation ask about neighbouring columns constantly, including
-- columns in chunks that are not loaded.

-- EVICTION. Two generations rather than one map wiped when it fills. Wiping is
-- correct - these are pure functions of position - but it discards the columns
-- in active use together with the cold ones, so a player crossing the boundary
-- pays to recompute the ground they are standing on. Worse here than for the
-- lattice, because the visibility pass asks about neighbouring columns
-- constantly, including columns in chunks that are not loaded.
--
-- A full young generation is demoted; a hit in old is promoted back into young.
-- Anything still in use therefore survives every rotation, and anything cold is
-- released one rotation after it stops being touched. Each generation is capped
-- at half of ColumnCacheLimit, so the configured ceiling is unchanged.
--
-- SHARDED. Each field is SHARDS tables, picked by the key (which here is the
-- column's z, mod SHARDS), rather than one table of up to 80000 columns. A
-- Luau table rehashes everything it holds when it outgrows a power of two,
-- and six parallel tables crossing 65536 together cost 12 ms inside one
-- column lookup - the longest stretches left in a chunk build. A shard holds
-- ~1/64 of that, so it rehashes in a fraction of a millisecond, and the
-- shards fill (and rehash) at different moments. Same columns kept, same
-- eviction, same answers.

local SHARDS = 64

local function newShards()
	local list = table.create(SHARDS)
	for index = 1, SHARDS do
		list[index] = {}
	end
	return list
end

local genHeight = newShards()
local genBiome = newShards()
local genTop = newShards()
local genUnder = newShards()
local genVariant = newShards()
local genWater = newShards()
local genCount = 0

local oldHeight = newShards()
local oldBiome = newShards()
local oldTop = newShards()
local oldUnder = newShards()
local oldVariant = newShards()
local oldWater = newShards()
local oldGenCount = 0

local COLUMN_GENERATION_LIMIT = math.max(1, math.floor(TerrainConfig.ColumnCacheLimit / 2))

local function rotateColumnGenerations()
	oldHeight, genHeight = genHeight, newShards()
	oldBiome, genBiome = genBiome, newShards()
	oldTop, genTop = genTop, newShards()
	oldUnder, genUnder = genUnder, newShards()
	oldVariant, genVariant = genVariant, newShards()
	oldWater, genWater = genWater, newShards()
	oldGenCount = genCount
	genCount = 0
	Profiler.count("Terrain.columnCacheRotated")
end

--[[
	height is the top of the SOLID ground; water, when there is any, stands in
	[height, waterTop). Both come from BiomeMap and are pure functions of
	position, so this is only ever a speed cache.
]]
local function getGeneratedColumn(blockX, blockZ)
	local key = (blockX + BLOCK_KEY_OFFSET) * BLOCK_KEY_STRIDE + (blockZ + BLOCK_KEY_OFFSET)
	local shard = key % SHARDS + 1

	local height = genHeight[shard][key]
	if height ~= nil then
		return height, genBiome[shard][key], genTop[shard][key], genUnder[shard][key], genVariant[shard][key], genWater[shard][key]
	end

	-- Read out of the old generation BEFORE any rotation, which would otherwise
	-- overwrite the table these values live in.
	local agedHeight = oldHeight[shard][key]
	if agedHeight ~= nil then
		local agedBiome = oldBiome[shard][key]
		local agedTop = oldTop[shard][key]
		local agedUnder = oldUnder[shard][key]
		local agedVariant = oldVariant[shard][key]
		local agedWater = oldWater[shard][key]

		if genCount >= COLUMN_GENERATION_LIMIT then
			rotateColumnGenerations()
		end

		genHeight[shard][key] = agedHeight
		genBiome[shard][key] = agedBiome
		genTop[shard][key] = agedTop
		genUnder[shard][key] = agedUnder
		genVariant[shard][key] = agedVariant
		genWater[shard][key] = agedWater
		genCount += 1

		Profiler.count("Terrain.columnPromoted")
		return agedHeight, agedBiome, agedTop, agedUnder, agedVariant, agedWater
	end

	if genCount >= COLUMN_GENERATION_LIMIT then
		rotateColumnGenerations()
	end

	local biome, top, under, variant, water, nearWater
	height, biome, top, under, variant, water, nearWater = ColumnSource.sampleColumn(blockX, blockZ)
	if nearWater then
		height = leveeHeight(blockX, blockZ, height)
	end
	if VILLAGE_ENABLED then
		height, water, top, under = villageColumn(blockX, blockZ, height, water, top, under)
	end

	--[[
		A dry column reports its water at or below its ground (BiomeMap uses 0).
		Pinned to the floor here so it stays dry however deep the column is dug:
		the renderer draws water wherever waterTop is above the CURRENT height,
		so a dry shaft dug below y = 0 used to grow a phantom water block, and an
		island's sky columns - whose ground IS the floor, below 0 - drew a ring
		of water around the island.
	]]
	if water <= height then
		water = FLOOR_Y
	end

	-- Indexed afresh: the sample above may have rotated the generations.
	genHeight[shard][key] = height
	genBiome[shard][key] = biome
	genTop[shard][key] = top
	genUnder[shard][key] = under
	genVariant[shard][key] = variant
	genWater[shard][key] = water
	genCount += 1

	Profiler.count("Terrain.columnSampled")
	return height, biome, top, under, variant, water
end
GeneratedColumns.get = getGeneratedColumn

-- How many columns the cache holds, across both generations.
function GeneratedColumns.count()
	return genCount + oldGenCount
end

-- Drops every cached column (benchmark cold starts). Pure cache: safe any time.
function GeneratedColumns.clear()
	for _, field in ipairs({ genHeight, genBiome, genTop, genUnder, genVariant, genWater,
		oldHeight, oldBiome, oldTop, oldUnder, oldVariant, oldWater }) do
		for _, shard in ipairs(field) do
			table.clear(shard)
		end
	end
	genCount = 0
	oldGenCount = 0
	-- Depends on the seed (TerrainManager:Reseed).
	villageHeight = nil
end

return GeneratedColumns
