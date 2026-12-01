--[[
	Landmarks

	Where the open world's built structures stand, and what each one is, as
	pure functions of the seed: independent of chunk load order, the same on
	every reload and for every player. See LandmarkConfig for what there is.

	  Landmarks.init(options)              TerrainManager, at Init and Reseed
	  Landmarks.prepare(cx, cz, slice?)    ChunkBuilder: the costly part
	    -> what stands in that chunk, for apply
	  Landmarks.apply(prepared, cx, cz, writer)  before the visibility pass
	  Landmarks.blocksFootprint(x, z, radius)    trees and ambient sites ask
	  Landmarks.knownSitesNear(x, z, reach)      sites a chunk has built
	  Landmarks.spotsOf(site)                    its chests and posts, never builds
	  Landmarks.layoutOf(site)                   the whole layout (may build: tools)
	  Landmarks.findNearest(x, z, wanted, reach, slice?)
	  Landmarks.siteInCell(layerName, gx, gz)    the audit's way in

	HOW A SITE IS PLANNED

	Each layer's grid cell tries a few points. The first whose ground is dry,
	level enough and one biome is the cell's CANDIDATE; the biome picks the
	kind. The point keeps far enough from the cell's edge that two sites of a
	layer cannot touch, and a small site asks the large layer's candidates,
	never the other way round, so there is no contest and no cycle.

	A candidate STANDS unless a cave has hollowed the ground under it, and a
	cell whose candidate does not is left empty. That is asked only once
	something is within reach of it: a cave probe builds whole chunk records,
	and asking while cells were planned was 70% of the planner's cost, spent
	on chunks most of which were not going to load.

	The plan reads the GENERATED ground and never changes it: a site levels
	its ground with block operations when the chunk is built. So caves and
	columns never have to ask about structures, which would be a cycle.

	HOW A SITE IS BUILT

	Its design draws into a LandmarkKit once, the first time a chunk of it
	builds, and the result is kept as packed operations per chunk. A chunk
	applies only its own list, so a structure crossing nine chunks costs each
	its ninth.

	OPERATIONS
	One number each, so a whole farmhold is a few numeric arrays:

	    group (1 bit) | height (10 bits) | cell (9 bits) | name index (10 bits)

	group 0 digs, highest first (removing a top lowers the column instead of
	leaving a recorded hole); group 1 puts blocks, lowest first. Sorting the
	numbers is what orders them.

	UNDERGROUND
	A cave layer's cells are planned by CaveSites (on cave plan nodes), and
	its sites are probed against the carved record instead of the ground.
	Before such a site's design runs, the records of the chunks it covers
	are prepared in slices, so the design can ask where the cave is open
	without building one. They are nothing to trees and ground cover, bar a
	mineshaft's headframe.
]]

local TerrainFolder = script.Parent.Parent
local TerrainConfig = require(TerrainFolder:WaitForChild("TerrainConfig"))
local TerrainGrid = require(TerrainFolder:WaitForChild("TerrainGrid"))
local LandmarkConfig = require(script.Parent:WaitForChild("LandmarkConfig"))
local LandmarkBlocks = require(script.Parent:WaitForChild("LandmarkBlocks"))
local LandmarkKit = require(script.Parent:WaitForChild("LandmarkKit"))
local CaveSites = require(script.Parent:WaitForChild("CaveSites"))

local Landmarks = {}

local CHUNK_SIZE = TerrainConfig.ChunkSize
local CEILING_Y = TerrainConfig.WorldCeilingY
local chunkKey = TerrainGrid.chunkKey
local seeThrough = LandmarkBlocks.seeThrough

-- StructureRegistry asks about the 5x5 chunks round the one being built, at
-- up to its largest footprint beyond them: plan that far, while we may yield.
local PREPARE_MARGIN = 3 * CHUNK_SIZE
-- The tallest design, above its floor.
local HEADROOM = 30
local LAYOUT_CACHE_LIMIT = 64

local GROUP_PUT = 536870912 -- 2^29
local HEIGHT_STEP = 524288 -- 2^19
local CELL_STEP = 1024 -- 2^10
local HEIGHT_OFFSET = 256
local HEIGHT_TOP = 1023

local ready = false
local epoch = 0
local baseSeed = 0
local getColumn, isInWorld, airBelow, prepareAir
local caveMap = nil

-- layer name -> { name, index, config, kinds = { [biome] = { kind... } }, cells }
local layers = {}
local largeLayer = nil
local designs = {}

local layouts, oldLayouts, layoutCount = {}, {}, 0
local failedKinds = {}

do
	local folder = script.Parent:WaitForChild("Designs")
	for _, kind in ipairs(LandmarkConfig.Kinds) do
		local module = require(folder:WaitForChild(kind.module))
		designs[kind.id] = assert(module[kind.design], "[Landmarks] no design for " .. kind.id)
		assert(LandmarkBlocks.palette(kind.palette), "[Landmarks] no palette for " .. kind.id)
	end

	for index, name in ipairs(LandmarkConfig.LayerOrder) do
		local config = LandmarkConfig.Layers[name]
		assert(config.cellBlocks > 2 * config.radiusBlocks + 4, "[Landmarks] " .. name .. ": cell too small for its radius")
		config.letter = config.letter or string.sub(name, 1, 1)
		local layer = { name = name, index = index, config = config, kinds = {}, cells = {}, cave = config.cave == true }
		for _, kind in ipairs(LandmarkConfig.Kinds) do
			if kind.layer == name then
				layer.kinds[kind.biome] = layer.kinds[kind.biome] or {}
				table.insert(layer.kinds[kind.biome], kind)
			end
		end
		layers[index] = layer
		layers[name] = layer
	end
	largeLayer = layers[1]
end

local function cellKey(gx, gz)
	return (gx + 32768) * 65536 + (gz + 32768)
end

local function seedOf(gx, gz, salt)
	return (gx * 73856093 + gz * 19349663 + salt * 83492791 + baseSeed) % 4294967291
end

-- ---------------------------------------------------------------------------
-- Planning
-- ---------------------------------------------------------------------------

local planCell

local function kindFor(layer, biome, roll)
	local list = layer.kinds[biome]
	if not list then
		return nil
	end
	local total = 0
	for _, kind in ipairs(list) do
		total += kind.weight
	end
	local left = roll * total
	for _, kind in ipairs(list) do
		left -= kind.weight
		if left <= 0 then
			return kind
		end
	end
	return list[#list]
end

-- Whether (x, z) lies too near a candidate of `other` for a site of `radius`.
local function nearSiteOf(other, x, z, radius, slice)
	local config = other.config
	local reach = config.radiusBlocks + radius + 4
	local size = config.cellBlocks
	for gx = (x - reach) // size, (x + reach) // size do
		for gz = (z - reach) // size, (z + reach) // size do
			local site = planCell(other, gx, gz, slice)
			if site then
				local dx, dz = site.x - x, site.z - z
				if dx * dx + dz * dz < reach * reach then
					return true
				end
			end
		end
	end
	return false
end

-- The layers a site of `layer` keeps clear of (LandmarkConfig `avoid`).
local function touches(layer, x, z, radius, slice)
	for _, otherName in ipairs(layer.config.avoid or {}) do
		if nearSiteOf(layers[otherName], x, z, radius, slice) then
			return true
		end
	end
	return false
end

-- Whether a surface structure stands near (x, z): a mineshaft's headframe
-- keeps out of them.
local function touchesSurface(x, z, radius)
	for _, layer in ipairs(layers) do
		if not layer.cave and nearSiteOf(layer, x, z, radius) then
			return true
		end
	end
	return false
end

-- The site's floor if (x, z) can hold `kind`, else nil. Cheapest tests first.
local function groundFor(layer, kind, x, z, centre, slice)
	local config = layer.config
	local radius = config.radiusBlocks
	local ground = kind.ground
	-- What every sample has to keep within; with `ground`, the outliers too.
	local relief = if ground then ground.outlierRelief else config.maxRelief

	-- Four corners of the middle throw out most bad ground for four columns.
	local low, high = centre, centre
	local near = math.floor(radius * 0.55)
	for i = 1, 4 do
		local dx = if i <= 2 then near else -near
		local dz = if i % 2 == 0 then near else -near
		local height, biome, _top, _under, _variant, water = getColumn(x + dx, z + dz)
		if water > height or biome ~= kind.biome then
			return nil
		end
		low, high = math.min(low, height), math.max(high, height)
		if high - low > relief then
			return nil
		end
	end

	local reach = math.floor(radius * 0.85)
	local step = config.sampleStep
	local heights, matching = {}, 0
	for dx = -reach, reach, step do
		for dz = -reach, reach, step do
			if dx * dx + dz * dz <= reach * reach then
				local height, biome, _top, _under, _variant, water = getColumn(x + dx, z + dz)
				if water > height then
					return nil
				end
				low, high = math.min(low, height), math.max(high, height)
				if high - low > relief then
					return nil
				end
				if biome == kind.biome then
					matching += 1
				end
				table.insert(heights, height)
			end
		end
		if slice then
			slice()
		end
	end
	if #heights == 0 or matching < #heights * config.biomeShare then
		return nil
	end

	table.sort(heights)
	if ground then
		local cut = math.floor(#heights * ground.trim)
		if heights[#heights - cut] - heights[1 + cut] > ground.maxRelief then
			return nil
		end
	end
	local floor = heights[math.ceil(#heights / 2)]
	if floor + HEADROOM > CEILING_Y then
		return nil
	end

	return floor
end

-- Whether a candidate stands (see HOW A SITE IS PLANNED). Remembered on it.
local function stands(site, slice)
	local known = site.standing
	if known ~= nil then
		return known
	end
	if site.cave then
		local started = epoch
		local standing = CaveSites.stands(site, slice)
		if started == epoch then
			site.standing = standing
		end
		return standing
	end
	local solid = true
	if airBelow then
		local depth = site.layer.caveDepth + site.kind.dig
		local near = math.floor(site.radius * 0.55)
		for i = 0, 8 do
			local x, z = site.x, site.z
			if i > 0 then
				x += math.floor(math.cos(i * math.pi / 4) * near + 0.5)
				z += math.floor(math.sin(i * math.pi / 4) * near + 0.5)
			end
			-- The record in slices first; the probe then only reads it.
			if slice and prepareAir then
				prepareAir(x // CHUNK_SIZE, z // CHUNK_SIZE, slice)
			end
			-- Measured from the floor: ground above it is levelled away.
			local above = math.max(0, (getColumn(x, z)) - site.floor)
			if airBelow(x, z, depth + above) then
				solid = false
				break
			end
		end
	end
	site.standing = solid
	return solid
end

local function computeSite(layer, gx, gz, slice)
	local config = layer.config
	local size, radius = config.cellBlocks, config.radiusBlocks
	local margin = radius + 2
	local rng = Random.new(seedOf(gx, gz, 100 + layer.index))
	local keep = rng:NextNumber()
	local choice = rng:NextNumber()
	local minSquared = config.minSpawnBlocks * config.minSpawnBlocks

	for attempt = 1, config.tries do
		local x = gx * size + rng:NextInteger(margin, size - margin - 1)
		local z = gz * size + rng:NextInteger(margin, size - margin - 1)

		if x * x + z * z >= minSquared
			and isInWorld(x - radius, z - radius)
			and isInWorld(x + radius, z + radius)
			and isInWorld(x - radius, z + radius)
			and isInWorld(x + radius, z - radius)
		then
			local height, biome, _top, _under, _variant, water = getColumn(x, z)
			local kind = if water <= height then kindFor(layer, biome, choice) else nil
			if kind
				and keep < kind.chance
				and not touches(layer, x, z, radius, slice)
			then
				local floor = groundFor(layer, kind, x, z, height, slice)
				if floor then
					local shape = Random.new(seedOf(gx, gz, 200 + layer.index + attempt * 8))
					return {
						id = string.format("%s%d:%d", string.sub(layer.name, 1, 1), gx, gz),
						kind = kind,
						layer = config,
						layerName = layer.name,
						radius = radius,
						x = x,
						z = z,
						floor = floor,
						turn = shape:NextInteger(0, 3),
						mirror = shape:NextNumber() < 0.5,
						seed = shape:NextInteger(1, 2147483646),
					}
				end
			end
		end
		if slice then
			slice()
		end
	end
	return false
end

--[[
	The cell's site, or false. Two chunks may work one cell out at once when
	the first yields; they get the same answer, and the first one stored is
	the one everybody holds.
]]
function planCell(layer, gx, gz, slice)
	local key = cellKey(gx, gz)
	local site = layer.cells[key]
	if site ~= nil then
		return site
	end

	local started = epoch
	if layer.cave then
		site = CaveSites.compute(layer, gx, gz, slice)
	else
		site = computeSite(layer, gx, gz, slice)
	end
	if started ~= epoch then
		return false -- reseeded while this waited
	end
	local stored = layer.cells[key]
	if stored ~= nil then
		return stored
	end
	layer.cells[key] = site
	return site
end

-- ---------------------------------------------------------------------------
-- Layouts
-- ---------------------------------------------------------------------------

local EMPTY_LAYOUT = { chunks = {}, names = {}, chests = {}, posts = {}, operations = 0 }

local function encode(cell, by, nameIndex)
	if nameIndex == 0 then
		return (HEIGHT_TOP - (by + HEIGHT_OFFSET)) * HEIGHT_STEP + cell * CELL_STEP
	end
	return GROUP_PUT + (by + HEIGHT_OFFSET) * HEIGHT_STEP + cell * CELL_STEP + nameIndex
end

local function storeLayout(site, layout)
	if layoutCount >= LAYOUT_CACHE_LIMIT then
		oldLayouts = layouts
		layouts = {}
		layoutCount = 0
	end
	layouts[site] = layout
	layoutCount += 1
end

local function getLayout(site, slice)
	local layout = layouts[site]
	if layout then
		return layout
	end
	layout = oldLayouts[site]
	if layout then
		oldLayouts[site] = nil
		storeLayout(site, layout)
		return layout
	end

	-- Underground, the records of every chunk the site covers, in slices:
	-- the design asks them where the cave is open, and must not yield.
	if site.cave and slice and prepareAir then
		local radius = site.radius
		for cx = (site.x - radius) // CHUNK_SIZE, (site.x + radius) // CHUNK_SIZE do
			for cz = (site.z - radius) // CHUNK_SIZE, (site.z + radius) // CHUNK_SIZE do
				prepareAir(cx, cz, slice)
			end
		end
		local cached = layouts[site]
		if cached then
			return cached
		end
	end

	local kit = LandmarkKit.new(site, getColumn, caveMap)
	-- A design yields only through kit:breathe(), which changes nothing it
	-- draws; the finishing slices on its own.
	kit.slice = slice
	local ok, err = pcall(designs[site.kind.id], kit)
	if slice then
		slice()
	end
	if ok then
		layout = kit:finish(chunkKey, encode, slice)
	else
		-- One broken design must not stop the chunks under it from building.
		if not failedKinds[site.kind.id] then
			failedKinds[site.kind.id] = true
			warn(string.format("[Landmarks] %s failed to build at %d, %d: %s", site.kind.id, site.x, site.z, tostring(err)))
		end
		layout = EMPTY_LAYOUT
	end

	local built = layouts[site]
	if built then
		return built
	end
	storeLayout(site, layout)
	-- The few spots outlive the operations' cache, on the site itself: the
	-- chests and the spawner poll them, and a poll must never build a layout
	-- (25-50 ms unsliced, and with a full server of players every poll).
	site.spots = site.spots or { chests = layout.chests, posts = layout.posts }
	return layout
end

-- ---------------------------------------------------------------------------
-- The chunk builder's side
-- ---------------------------------------------------------------------------

function Landmarks.init(options)
	ready = false
	epoch += 1
	for _, layer in ipairs(layers) do
		table.clear(layer.cells)
	end
	table.clear(layouts)
	table.clear(oldLayouts)
	table.clear(failedKinds)
	layoutCount = 0

	if not LandmarkConfig.Enabled or not options then
		return
	end
	baseSeed = options.seed
	getColumn = options.getColumn
	isInWorld = options.isInWorld
	airBelow = options.airBelow
	prepareAir = options.prepareAir
	caveMap = options.caves
	CaveSites.init({
		caves = caveMap,
		getColumn = getColumn,
		isInWorld = isInWorld,
		seedOf = seedOf,
		kindFor = kindFor,
		touches = touches,
		touchesSurface = touchesSurface,
		isStarterTaken = function(layer, gx, gz, slice)
			local site = planCell(layer, gx, gz, slice)
			return site and site.starter == true and stands(site, slice)
		end,
	})
	ready = true
end

function Landmarks.isReady(): boolean
	return ready
end

function Landmarks.prepare(cx: number, cz: number, slice)
	if not ready then
		return nil
	end

	local minX, minZ = cx * CHUNK_SIZE, cz * CHUNK_SIZE
	local maxX, maxZ = minX + CHUNK_SIZE - 1, minZ + CHUNK_SIZE - 1
	local here = nil

	for _, layer in ipairs(layers) do
		local size, radius = layer.config.cellBlocks, layer.config.radiusBlocks
		-- Ground cover never asks about the underground.
		local reach = if layer.cave then radius else radius + PREPARE_MARGIN
		for gx = (minX - reach) // size, (maxX + reach) // size do
			for gz = (minZ - reach) // size, (maxZ + reach) // size do
				local site = planCell(layer, gx, gz, slice)
				if site
					-- Whatever StructureRegistry may ask about this pass.
					and site.x + reach >= minX and site.x - reach <= maxX
					and site.z + reach >= minZ and site.z - reach <= maxZ
					and stands(site, slice)
					-- And of those, the ones in this chunk.
					and site.x + radius >= minX and site.x - radius <= maxX
					and site.z + radius >= minZ and site.z - radius <= maxZ
				then
					local layout = getLayout(site, slice)
					local operations = layout.chunks[chunkKey(cx, cz)]
					if operations then
						here = here or {}
						table.insert(here, { operations = operations, names = layout.names })
					end
				end
			end
		end
	end

	return here
end

function Landmarks.apply(prepared, cx: number, cz: number, writer)
	if not prepared then
		return
	end
	local minX, minZ = cx * CHUNK_SIZE, cz * CHUNK_SIZE
	local carve, putBlock = writer.carve, writer.putBlock

	for _, entry in ipairs(prepared) do
		local names = entry.names
		for _, code in ipairs(entry.operations) do
			local put = code >= GROUP_PUT
			if put then
				code -= GROUP_PUT
			end
			local packedHeight = code // HEIGHT_STEP
			local rest = code % HEIGHT_STEP
			local cell = rest // CELL_STEP - 1
			local x, z = minX + cell // CHUNK_SIZE, minZ + cell % CHUNK_SIZE

			if put then
				local name = names[rest % CELL_STEP]
				putBlock(x, z, packedHeight - HEIGHT_OFFSET, name, seeThrough[name])
			else
				carve(x, z, HEIGHT_TOP - packedHeight - HEIGHT_OFFSET)
			end
		end
	end
end

-- ---------------------------------------------------------------------------
-- Questions
-- ---------------------------------------------------------------------------

--[[
	Does a footprint of `radius` at (x, z) run into a structure? Trees keep
	out of the whole site; small ground cover may grow up to its outskirts.
]]
function Landmarks.blocksFootprint(x: number, z: number, radius: number?): boolean
	if not ready then
		return false
	end
	radius = radius or 0
	for _, layer in ipairs(layers) do
		local size = layer.config.cellBlocks
		local reach = if radius >= 2 then layer.config.radiusBlocks + radius else layer.config.radiusBlocks * 0.8
		for gx = (x - reach) // size, (x + reach) // size do
			for gz = (z - reach) // size, (z + reach) // size do
				-- Underground cells are only read, never planned here: planning
				-- one gathers every cave plan in it, far too much to do unsliced
				-- for a tree. A headframe's own chunk planned and probed its
				-- mine before any tree asks (prepare).
				local site
				if layer.cave then
					site = layer.config.levels and layer.cells[cellKey(gx, gz)]
					if site and site.standing ~= true then
						site = nil
					end
				else
					site = planCell(layer, gx, gz)
				end
				if site then
					local dx, dz = site.x - x, site.z - z
					if dx * dx + dz * dz < reach * reach and stands(site) then
						if not layer.cave then
							return true
						end
						-- Underground: only a mineshaft's headframe is up here.
						local frame = site.headframe
						if frame then
							local near = 7 + radius
							if math.abs(frame.wx - x) <= near and math.abs(frame.wz - z) <= near then
								return true
							end
						end
					end
				end
			end
		end
	end
	return false
end

-- Sites built within `reach` blocks: every site of every loaded chunk is,
-- by that chunk. Never plans and never builds, so it is cheap enough to poll.
function Landmarks.knownSitesNear(x: number, z: number, reach: number)
	local out = {}
	if not ready then
		return out
	end
	for _, layer in ipairs(layers) do
		local size = layer.config.cellBlocks
		local far = reach + layer.config.radiusBlocks
		for gx = (x - far) // size, (x + far) // size do
			for gz = (z - far) // size, (z + far) // size do
				local site = layer.cells[cellKey(gx, gz)]
				if site and site.spots and math.max(math.abs(site.x - x), math.abs(site.z - z)) <= far then
					table.insert(out, site)
				end
			end
		end
	end
	return out
end

-- The chests and posts of a site knownSitesNear gave.
function Landmarks.spotsOf(site)
	return site.spots
end

function Landmarks.layoutOf(site)
	return getLayout(site)
end

-- A layout built again from nothing, uncached: what the audit compares.
function Landmarks.buildFresh(site)
	local kit = LandmarkKit.new(site, getColumn, caveMap)
	local ok, err = pcall(designs[site.kind.id], kit)
	if not ok then
		warn(string.format("[Landmarks] %s failed to build at %d, %d: %s", site.kind.id, site.x, site.z, tostring(err)))
		return EMPTY_LAYOUT
	end
	return kit:finish(chunkKey, encode)
end

function Landmarks.siteInCell(layerName: string, gx: number, gz: number, slice)
	local layer = layers[layerName]
	if not ready or not layer then
		return false
	end
	local site = planCell(layer, gx, gz, slice)
	return if site and stands(site, slice) then site else false
end

--[[
	The nearest site, searched outward cell ring by cell ring. `wanted` is a
	kind id or a layer name, in any case, or nil for any.
]]
function Landmarks.findNearest(x: number, z: number, wanted: string?, reach: number, slice)
	if not ready then
		return nil
	end
	local best, bestSquared = nil, reach * reach
	for _, layer in ipairs(layers) do
		local size = layer.config.cellBlocks
		local gx0, gz0 = x // size, z // size
		-- A kind's id or its design's name ("mineshaft" is all six).
		local kindOnly = nil
		local searched = wanted == nil or string.lower(layer.name) == wanted
		if not searched then
			for _, kind in ipairs(LandmarkConfig.Kinds) do
				if kind.layer == layer.name and (string.lower(kind.id) == wanted or string.lower(kind.design) == wanted) then
					searched = true
					kindOnly = kindOnly or {}
					kindOnly[kind] = true
				end
			end
		end

		if searched then
			for ring = 0, reach // size + 1 do
				-- Nothing further out than the best found can beat it.
				if ring > 0 and ((ring - 1) * size) ^ 2 > bestSquared then
					break
				end
				for dx = -ring, ring do
					local step = if math.abs(dx) == ring then 1 else 2 * ring
					for dz = -ring, ring, math.max(1, step) do
						local site = planCell(layer, gx0 + dx, gz0 + dz, slice)
						if site and (kindOnly == nil or kindOnly[site.kind]) then
							local squared = (site.x - x) ^ 2 + (site.z - z) ^ 2
							if squared < bestSquared and stands(site, slice) then
								best, bestSquared = site, squared
							end
						end
					end
				end
			end
		end
	end
	return best
end

return Landmarks
