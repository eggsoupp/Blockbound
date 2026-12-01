--[[
	CaveBiomeMap

	Which cave biome (CaveBiomeConfig) a cave cell belongs to. Pure function
	of the seed and the caves' sites, so every chunk, and every query about
	an unloaded one, agrees.

	  CaveBiomeMap.init(seed, getSite)       CaveMap.init calls it
	  CaveBiomeMap.zonesFor(minX, minZ)      -> zones?, terms?  for a chunk record
	  CaveBiomeMap.biomeAt(record, cell, by, depth)   -> name?   hot path
	  CaveBiomeMap.skinFor(biome, face, x, by, z)     -> block name
	  CaveBiomeMap.biomeAtPoint(x, by, z, height)     -> name?   queries
	  CaveBiomeMap.findNearest(name?, x, z, radius)   -> zone?
	  CaveBiomeMap.census(onProgress?)       -> { [name] = count }, zones

	ZONES. A zone belongs to one cave's SITE (CaveMap: a grid cell's origin
	and hub). Whether a site hosts a biome, which one and how big is a hash
	of its cell, so it needs nothing but the site: no plan is walked to
	answer. The zone is centred just above the hub, which is always carved
	(the first chamber, lobe or tunnel node), so a zone always has a cave in
	it.

	A chunk's record keeps the zones that reach it (record.zones) and, per
	zone, every column's horizontal term (record.zoneTerms[z][cell], the
	squared horizontal distance over the squared, wobbled radius; 2 outside).
	A cell's test is then that term plus the squared vertical one, against 1,
	and the depth minimum: two multiplies and a compare, no noise. Chunks no
	zone reaches have record.zones == nil and pay nothing.

	All coordinates are BLOCK coordinates; a block is tested at its centre.
]]

local TerrainFolder = script.Parent
local TerrainConfig = require(TerrainFolder:WaitForChild("TerrainConfig"))
local CaveConfig = require(TerrainFolder:WaitForChild("CaveConfig"))
local CaveBiomeConfig = require(TerrainFolder:WaitForChild("CaveBiomeConfig"))
local BiomeConfig = require(TerrainFolder:WaitForChild("BiomeConfig"))

local CaveBiomeMap = {}

-- Skin faces, for skinFor. Numbers, not strings: it runs per block.
local FLOOR, CEILING, WALL = 1, 2, 3
CaveBiomeMap.FLOOR, CaveBiomeMap.CEILING, CaveBiomeMap.WALL = FLOOR, CEILING, WALL
local FACE_NAME = { "floor", "ceiling", "wall" }

local CHUNK_SIZE = TerrainConfig.ChunkSize
local CHUNK_AREA = CHUNK_SIZE * CHUNK_SIZE
local WORLD_RADIUS = TerrainConfig.WorldRadiusBlocks
local WOBBLE = CaveBiomeConfig.EdgeWobble
local INV_WOBBLE_SCALE = 1 / CaveBiomeConfig.EdgeWobbleScaleBlocks
local ZONE_CACHE_LIMIT = CaveBiomeConfig.ZoneCacheLimit
-- A horizontal term that fails every test.
local OUTSIDE = 2

local SALT_PICK = 31
local SALT_RADIUS = 32
local SALT_ACCENT = 33
local SALT_SINGLE = 34

-- Flattened config. biome name -> { rank, skin = { floor, ceiling, wall },
-- accent = { block, share, invPatch, on = { [face] = true } }? }
local flat = {}
-- Categories that host biomes: { index (in CaveConfig.CategoryOrder), name, cell }
local hostCategories = {}
-- Furthest a zone's edge lies from its hub, in blocks.
local maxReach = 0

local getSite = nil
local hashSeed = 0
local noiseX, noiseZ = 0, 0
local isReady = false

-- site key -> zone or false
local zoneCache = {}
-- biome name -> true when this world has it at all (CaveBiomeConfig
-- `worldChance`, rolled once per seed).
local worldHas = {}
local zoneCacheCount = 0

-- Scratch, never held across a yield.
local scratch = {}

-- Same family as CaveMap.hashUnit.
local function hashUnit(a, b, c, salt)
	local x = a * 127.1 + b * 311.7 + c * 74.7 + salt * 269.5 + hashSeed
	local y = a * 269.5 + b * 183.3 + c * 246.1 + salt * 113.5 + hashSeed
	local v = math.sin(x) * 43758.5453 + math.sin(y) * 28001.8384
	return v - math.floor(v)
end

-- biome name -> the site key of the one cave a one-per-world biome took.
local singleSite = {}

--[[
	The zone of biome `name` round `site`, or false where the hub is too
	shallow (the zone's middle must clear the depth minimum, or most of it
	would be cut away) or too deep (maxDepth).
]]
local function makeZone(site, rank, name)
	local def = CaveBiomeConfig.Biomes[name]
	local radius = def.radius.min + hashUnit(site.gx, site.gz, site.catIndex, SALT_RADIUS) * (def.radius.max - def.radius.min)
	local cy = site.hubY + radius * def.rise
	local middle = site.height - cy
	if middle < def.minDepth + 4 or (def.maxDepth and middle > def.maxDepth) then
		return false
	end
	local reach = radius * (1 + WOBBLE) + 1
	return {
		biome = name,
		rank = rank,
		key = site.key,
		category = CaveConfig.CategoryOrder[site.catIndex],
		surface = site.biome,
		hubX = site.hubX,
		hubY = site.hubY,
		hubZ = site.hubZ,
		cy = cy,
		radius = radius,
		invH = 1 / (radius * def.heightScale),
		minDepth = def.minDepth,
		sideCaves = def.sideCaves,
		minX = math.floor(site.hubX - reach),
		maxX = math.ceil(site.hubX + reach),
		minZ = math.floor(site.hubZ - reach),
		maxZ = math.ceil(site.hubZ + reach),
	}
end

--[[
	The zone a site hosts, or false. A one-per-world biome claims exactly the
	cave init chose for it. Otherwise the roll lands in one biome's slice of
	[0, 1) - every biome this category and surface allow, at its chance - and
	that biome forms only if the hub is deep enough for it. A shallow hub in
	the Magma slice hosts nothing rather than handing its chance to another
	biome, so each biome's rarity is exactly what CaveBiomeConfig says.
]]
local function buildZone(site)
	for rank, name in ipairs(CaveBiomeConfig.Order) do
		if singleSite[name] == site.key then
			return makeZone(site, rank, name)
		end
	end

	local category = CaveConfig.CategoryOrder[site.catIndex]
	local roll = hashUnit(site.gx, site.gz, site.catIndex, SALT_PICK)
	local start = 0
	for rank, name in ipairs(CaveBiomeConfig.Order) do
		local def = CaveBiomeConfig.Biomes[name]
		local chance = def.hosts[category]
		local multiplier = def.surface[site.biome]
		if chance and multiplier and worldHas[name] and not def.onePerWorld then
			local slice = chance * multiplier
			if roll < start + slice then
				return makeZone(site, rank, name)
			end
			start += slice
		end
	end
	return false
end

--[[
	For a one-per-world biome this world has: of every cave of a hosting
	kind, under an allowed surface, deep enough and at least minDistance
	from spawn, the one with the lowest hash. Reads every such site in the
	world once per seed (a few hundred column samples).
]]
local function chooseSingleSite(rank, name)
	local def = CaveBiomeConfig.Biomes[name]
	local best, bestRoll = nil, math.huge
	for index, categoryName in ipairs(CaveConfig.CategoryOrder) do
		if def.hosts[categoryName] then
			local cell = CaveConfig.Categories[categoryName].CellBlocks
			local cells = math.ceil(WORLD_RADIUS / cell)
			for gx = -cells, cells do
				for gz = -cells, cells do
					local site = getSite(index, gx, gz)
					if site and def.surface[site.biome]
						and site.hubX * site.hubX + site.hubZ * site.hubZ >= def.minDistance * def.minDistance
						and makeZone(site, rank, name)
					then
						local roll = hashUnit(gx, gz, index, SALT_SINGLE)
						if roll < bestRoll then
							best, bestRoll = site.key, roll
						end
					end
				end
			end
		end
	end
	return best
end

local function zoneOf(site)
	local key = site.key
	local zone = zoneCache[key]
	if zone == nil then
		zone = buildZone(site)
		if zoneCacheCount >= ZONE_CACHE_LIMIT then
			table.clear(zoneCache)
			zoneCacheCount = 0
		end
		zoneCache[key] = zone
		zoneCacheCount += 1
	end
	return zone
end

-- Squared horizontal distance from the zone's centre over its squared,
-- wobbled radius, at the centre of block column (x, z).
local function horizontalTerm(zone, x, z)
	local dx, dz = x + 0.5 - zone.hubX, z + 0.5 - zone.hubZ
	local radius = zone.radius * (1 + WOBBLE * math.noise(x * INV_WOBBLE_SCALE + noiseX, z * INV_WOBBLE_SCALE + noiseZ, zone.rank * 3.71))
	return (dx * dx + dz * dz) / (radius * radius)
end

local function byRank(a, b)
	if a.rank ~= b.rank then
		return a.rank < b.rank
	end
	return a.key < b.key
end

-- Every zone whose box touches the block rectangle, into `out`, earlier
-- biomes in Order first. Returns how many.
local function gather(minX, minZ, maxX, maxZ, out)
	local count = 0
	for _, host in ipairs(hostCategories) do
		local cell = host.cell
		for gx = (minX - maxReach) // cell, (maxX + maxReach) // cell do
			for gz = (minZ - maxReach) // cell, (maxZ + maxReach) // cell do
				local site = getSite(host.index, gx, gz)
				if site then
					local zone = zoneOf(site)
					if zone and zone.minX <= maxX and zone.maxX >= minX and zone.minZ <= maxZ and zone.maxZ >= minZ then
						count += 1
						out[count] = zone
					end
				end
			end
		end
	end
	if count > 1 then
		table.sort(out, byRank)
	end
	return count
end

--[[
	The zones that reach chunk (minX, minZ) and each one's horizontal terms
	for the chunk's columns, or nil when none does (nearly every chunk).
	CaveMap stores them on the chunk's record.
]]
function CaveBiomeMap.zonesFor(minX, minZ)
	if not isReady then
		return nil, nil
	end

	local count = gather(minX, minZ, minX + CHUNK_SIZE - 1, minZ + CHUNK_SIZE - 1, scratch)
	local zones, terms = nil, nil
	for i = 1, count do
		local zone = scratch[i]
		local columnTerms = nil
		for bx = 0, CHUNK_SIZE - 1 do
			local x = minX + bx
			if x >= zone.minX and x <= zone.maxX then
				for bz = 0, CHUNK_SIZE - 1 do
					local z = minZ + bz
					if z >= zone.minZ and z <= zone.maxZ then
						local term = horizontalTerm(zone, x, z)
						if term < 1 then
							if not columnTerms then
								columnTerms = table.create(CHUNK_AREA, OUTSIDE)
							end
							columnTerms[bx * CHUNK_SIZE + bz + 1] = term
						end
					end
				end
			end
		end
		if columnTerms then
			if not zones then
				zones, terms = {}, {}
			end
			zones[#zones + 1] = zone
			terms[#terms + 1] = columnTerms
		end
	end
	table.clear(scratch)
	return zones, terms
end

--[[
	The cave biome of cell `cell` (1-based, as the record's) at row `by`,
	`depth` blocks below the column's generated ground, or nil. Per block:
	no allocation, no noise.
]]
function CaveBiomeMap.biomeAt(record, cell, by, depth)
	local zones = record.zones
	if not zones then
		return nil
	end
	local terms = record.zoneTerms
	for i = 1, #zones do
		local h = terms[i][cell]
		if h < 1 then
			local zone = zones[i]
			if depth >= zone.minDepth then
				local dy = (by + 0.5 - zone.cy) * zone.invH
				if h + dy * dy <= 1 then
					return zone.biome
				end
			end
		end
	end
	return nil
end

--[[
	The block a cave biome puts on one face of its skin at (x, by, z): its
	skin block, or the accent's where the accent's patch grid says so.
]]
function CaveBiomeMap.skinFor(biome, face, x, by, z)
	local def = flat[biome]
	local accent = def.accent
	if accent and accent.on[face] then
		local inv = accent.invPatch
		if hashUnit(math.floor(x * inv), math.floor(by * inv), math.floor(z * inv), SALT_ACCENT + def.rank) < accent.share then
			return accent.block
		end
	end
	return def.skin[face]
end

--[[
	The cave biome at block (x, by, z), where the column's generated ground
	is `height`, or nil. For queries (PlayerBiome, /where): looks the zones
	up afresh, which costs a few cached site reads.
]]
function CaveBiomeMap.biomeAtPoint(x, by, z, height)
	if not isReady then
		return nil
	end
	local count = gather(x, z, x, z, scratch)
	local found = nil
	for i = 1, count do
		local zone = scratch[i]
		if not found and height - by >= zone.minDepth then
			local dy = (by + 0.5 - zone.cy) * zone.invH
			if horizontalTerm(zone, x, z) + dy * dy <= 1 then
				found = zone.biome
			end
		end
	end
	table.clear(scratch)
	return found
end

-- Visits every zone whose hub lies within `radius` blocks of (x, z), or in
-- the whole world when radius is nil.
local function forEachZone(x, z, radius, visit, onProgress)
	local visited = 0
	for _, host in ipairs(hostCategories) do
		local cell = host.cell
		local loX, hiX, loZ, hiZ
		if radius then
			loX, hiX = (x - radius) // cell, (x + radius) // cell
			loZ, hiZ = (z - radius) // cell, (z + radius) // cell
		else
			local cells = math.ceil(WORLD_RADIUS / cell)
			loX, hiX, loZ, hiZ = -cells, cells, -cells, cells
		end
		for gx = loX, hiX do
			for gz = loZ, hiZ do
				local site = getSite(host.index, gx, gz)
				local zone = site and zoneOf(site)
				if zone then
					local dx, dz = zone.hubX - x, zone.hubZ - z
					if not radius or dx * dx + dz * dz <= radius * radius then
						visit(zone, dx * dx + dz * dz)
					end
				end
				visited += 1
				if onProgress and visited % 128 == 0 then
					onProgress()
				end
			end
		end
	end
end

-- The zone of biome `name` (any biome when nil) whose hub is nearest (x, z),
-- within `radius` blocks. `onProgress` may yield.
function CaveBiomeMap.findNearest(name, x, z, radius, onProgress)
	if not isReady then
		return nil
	end
	local best, bestD2 = nil, math.huge
	forEachZone(x, z, radius, function(zone, d2)
		if (name == nil or zone.biome == name) and d2 < bestD2 then
			best, bestD2 = zone, d2
		end
	end, onProgress)
	return best
end

-- How many zones of each biome this seed has, world-wide, and the list.
-- Reads every host site in the world: an audit, not a game path.
function CaveBiomeMap.census(onProgress)
	local counts, zones = {}, {}
	for _, name in ipairs(CaveBiomeConfig.Order) do
		counts[name] = 0
	end
	if not isReady then
		return counts, zones
	end
	forEachZone(0, 0, nil, function(zone)
		counts[zone.biome] += 1
		zones[#zones + 1] = zone
	end, onProgress)
	return counts, zones
end

-- The zone a CaveMap site hosts, or false. CaveMap asks while walking a plan,
-- to give a cave biome's cave its side caves.
CaveBiomeMap.siteZone = zoneOf

-- Does this world have the biome at all (CaveBiomeConfig `worldChance`; a
-- one-per-world biome also needs a cave deep and far enough to take it)?
function CaveBiomeMap.worldHas(name)
	if CaveBiomeConfig.Biomes[name].onePerWorld then
		return singleSite[name] ~= nil
	end
	return worldHas[name] == true
end

function CaveBiomeMap.clearCaches()
	table.clear(zoneCache)
	zoneCacheCount = 0
end

function CaveBiomeMap.isReady()
	return isReady
end

--[[
	`siteLookup(catIndex, gx, gz)` is CaveMap's: a cave's site, or false.
	Off (CaveBiomeConfig.Enabled false) every answer is nil and every record
	has no zones.
]]
function CaveBiomeMap.init(seed, siteLookup)
	CaveBiomeConfig.validate(CaveConfig.Categories, BiomeConfig.Definitions)
	assert(type(siteLookup) == "function", "[CaveBiomeMap] init needs CaveMap's site lookup")

	getSite = siteLookup
	hashSeed = ((seed or 0) % 4096) * 1.4142135624
	noiseX = hashUnit(11, 12, 13, 1) * 300
	noiseZ = hashUnit(14, 15, 16, 1) * 300
	CaveBiomeMap.clearCaches()

	table.clear(flat)
	table.clear(hostCategories)
	maxReach = 0
	local hosted = {}
	table.clear(worldHas)
	for rank, name in ipairs(CaveBiomeConfig.Order) do
		local def = CaveBiomeConfig.Biomes[name]
		worldHas[name] = def.worldChance == nil or hashUnit(17, 19, rank, 777) < def.worldChance
		local entry = { rank = rank, skin = { def.skin.floor, def.skin.ceiling, def.skin.wall } }
		if def.accent then
			local on = {}
			for face, faceName in ipairs(FACE_NAME) do
				on[face] = def.accent.on[faceName] == true
			end
			entry.accent = { block = def.accent.block, share = def.accent.share, invPatch = 1 / def.accent.patchBlocks, on = on }
		end
		flat[name] = entry
		for category in pairs(def.hosts) do
			hosted[category] = true
		end
		local reach = def.radius.max * (1 + WOBBLE) + 2
		if reach > maxReach then
			maxReach = reach
		end
	end
	for index, name in ipairs(CaveConfig.CategoryOrder) do
		if hosted[name] then
			table.insert(hostCategories, { index = index, name = name, cell = CaveConfig.Categories[name].CellBlocks })
		end
	end
	maxReach = math.ceil(maxReach)

	-- A one-per-world biome this world has takes its one cave now.
	table.clear(singleSite)
	if CaveBiomeConfig.Enabled then
		for rank, name in ipairs(CaveBiomeConfig.Order) do
			if worldHas[name] and CaveBiomeConfig.Biomes[name].onePerWorld then
				singleSite[name] = chooseSingleSite(rank, name)
			end
		end
	end

	isReady = CaveBiomeConfig.Enabled
end

return CaveBiomeMap
