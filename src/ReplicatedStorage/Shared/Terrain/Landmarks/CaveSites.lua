--[[
	CaveSites

	Where the underground structures stand: Landmarks asks this for every
	cell of a cave layer (LandmarkConfig `cave = true`), and it answers from
	the cave plans, as a pure function of the seed like everything else.

	  CaveSites.init(options)             Landmarks.init
	  CaveSites.compute(layer, gx, gz, slice?) -> site | false
	  CaveSites.stands(site, slice?)      -> boolean; seats site.floor

	A CANDIDATE is a node of a cave plan (CaveMap: a room, a chamber, a
	tunnel stretch) inside the cell, far enough from its edge that two sites
	of a layer never touch. Each weighs its layer's `nodes` weight, times
	`areaBias` where it lies in a cave biome: those are rare, and each has a
	kind of its own. Its CAVE AREA (the cave biome there, else "Caves") picks
	the kind. Nothing here builds a chunk record: plans and columns only.

	The node's floor is a guess from the plan's shapes. STANDS reads the
	carved record of the one column under the site (sliced, the first time
	a chunk near it builds) and seats the floor on the real first open
	block, or drops the site where the cave there is not what the plan said.

	A MINESHAFT (layer `levels`) may also come up to the surface: one grid
	corner whose ground is dry, level and close enough gets a stair shaft and
	a headframe (site.headframe, local coordinates). The design builds it;
	blocksFootprint keeps trees out of it.
]]

local TerrainFolder = script.Parent.Parent
local TerrainConfig = require(TerrainFolder:WaitForChild("TerrainConfig"))
local CaveBiomeMap = require(TerrainFolder:WaitForChild("CaveBiomeMap"))

local CaveSites = {}

local CHUNK_SIZE = TerrainConfig.ChunkSize

-- Where a node's floor lies under its point: the tunnel kinds are centred
-- `radius` above it, the chambers a fixed height (CaveMap's builders).
local BY_RADIUS = { tunnel = true, room = true, passage = true, junction = true, deadEnd = true }
local FIXED_DROP = { epicentre = 2, cavern = 2.5, ledge = 1, subChamber = 2 }

-- Mineshaft headframe spots, local, on the mine's 10-block grid.
local HEADFRAME_SPOTS = {
	{ 40, 40 }, { -40, 40 }, { 40, -40 }, { -40, -40 },
	{ 50, 0 }, { -50, 0 }, { 0, 50 }, { 0, -50 },
}
local HEADFRAME_CHANCE = 0.65
local HEADFRAME_MIN, HEADFRAME_MAX = 12, 56
-- Blocks down from which a plain cave's chests are the deep table.
local DEEP_CAVES = 60

local caves, getColumn, isInWorld, seedOf, kindFor, touches, touchesSurface, isStarterTaken
local floorLimit = 0

function CaveSites.init(options)
	caves = options.caves
	getColumn = options.getColumn
	isInWorld = options.isInWorld
	seedOf = options.seedOf
	kindFor = options.kindFor
	touches = options.touches
	touchesSurface = options.touchesSurface
	isStarterTaken = options.isStarterTaken
	floorLimit = if caves then caves.FloorLimit else 0
end

function CaveSites.ready(): boolean
	return caves ~= nil
end

local function floorGuess(node)
	if BY_RADIUS[node.kind] then
		return math.floor(node.y - node.radius + 0.5)
	end
	return math.floor(node.y - (FIXED_DROP[node.kind] or 1) + 0.5)
end

-- How far below its floor a layer's deepest level lies.
local function dropOf(config)
	return ((config.levels or 1) - 1) * (config.levelDrop or 0)
end

--[[
	The order the four cells round spawn are asked to hold a layer's
	`starter` site, by this seed: the first that can, does.
]]
local function starterRank(layer, gx, gz)
	if not layer.config.starter or gx < -1 or gx > 0 or gz < -1 or gz > 0 then
		return nil
	end
	local order = { { -1, -1 }, { -1, 0 }, { 0, -1 }, { 0, 0 } }
	local rng = Random.new(seedOf(7, 7, 900 + layer.index))
	for i = #order, 2, -1 do
		local j = rng:NextInteger(1, i)
		order[i], order[j] = order[j], order[i]
	end
	for rank, cell in ipairs(order) do
		if cell[1] == gx and cell[2] == gz then
			return rank, order
		end
	end
	return nil
end

-- A mineshaft's way up, in local coordinates, or nil.
local function headframeFor(site, rng)
	if rng:NextNumber() >= HEADFRAME_CHANCE then
		return nil
	end
	local spots = table.clone(HEADFRAME_SPOTS)
	for i = #spots, 2, -1 do
		local j = rng:NextInteger(1, i)
		spots[i], spots[j] = spots[j], spots[i]
	end
	for _, spot in ipairs(spots) do
		local lx, lz = spot[1], spot[2]
		local x, z = lx, lz
		if site.mirror then
			x = -x
		end
		for _ = 1, site.turn do
			x, z = z, -x
		end
		local wx, wz = site.x + x, site.z + z
		local height, _biome, _top, _under, _variant, water = getColumn(wx, wz)
		local depth = height - site.floor
		if water <= height and depth >= HEADFRAME_MIN and depth <= HEADFRAME_MAX and isInWorld(wx, wz) then
			-- The shaft's own 5x5 and the frame's legs round it: dry and
			-- within two blocks of level.
			local low, high, dry = height, height, true
			for dx = -3, 3, 3 do
				for dz = -3, 3, 3 do
					local h, _b, _t, _u, _v, w = getColumn(wx + dx, wz + dz)
					low, high = math.min(low, h), math.max(high, h)
					dry = dry and w <= h
				end
			end
			if dry and high - low <= 2 and not touchesSurface(wx, wz, 8) then
				return { x = lx, z = lz, wx = wx, wz = wz }
			end
		end
	end
	return nil
end

function CaveSites.compute(layer, gx: number, gz: number, slice)
	if not caves then
		return false
	end
	local config = layer.config
	local size, radius = config.cellBlocks, config.radiusBlocks
	local margin = radius + 2
	local rng = Random.new(seedOf(gx, gz, 100 + layer.index))
	local keep = rng:NextNumber()
	local choice = rng:NextNumber()

	-- One of the four cells round spawn must hold a starter site, unless a
	-- cell asked before it already does.
	local rank, order = starterRank(layer, gx, gz)
	local forced = false
	if rank then
		forced = true
		for earlier = 1, rank - 1 do
			if isStarterTaken(layer, order[earlier][1], order[earlier][2], slice) then
				forced = false
				break
			end
		end
	end
	local starter = config.starter
	local minSquared = config.minSpawnBlocks * config.minSpawnBlocks
	if forced then
		minSquared = starter.minBlocks * starter.minBlocks
	end
	local maxSquared = if forced then starter.maxBlocks * starter.maxBlocks else math.huge

	local x0, z0 = gx * size + margin, gz * size + margin
	local x1, z1 = (gx + 1) * size - margin - 1, (gz + 1) * size - margin - 1
	local drop = dropOf(config)

	-- Every node that could hold one, with its weight.
	local candidates, total = {}, 0
	for _, plan in ipairs(caves.plansInBox(x0, z0, x1, z1, slice)) do
		for _, node in ipairs(plan.nodes) do
			local weight = config.nodes[node.kind]
			if weight and node.x >= x0 and node.x <= x1 and node.z >= z0 and node.z <= z1 then
				local x, z = math.floor(node.x), math.floor(node.z)
				local squared = x * x + z * z
				local floor = floorGuess(node)
				if squared >= minSquared and squared <= maxSquared and floor - drop >= floorLimit + 2 then
					local height = getColumn(x, z)
					if height - floor >= config.minDepth and height - (floor + config.headroom) >= config.cover then
						local area = CaveBiomeMap.biomeAtPoint(x, floor + 1, z, height) or "Caves"
						if layer.kinds[area] then
							if area ~= "Caves" then
								weight *= config.areaBias or 1
							end
							total += weight
							table.insert(candidates, {
								x = x, z = z, floor = floor, area = area, depth = height - floor,
								weight = weight, plan = plan.id, node = node.kind,
							})
						end
					end
				end
			end
		end
		if slice then
			slice()
		end
	end

	for _ = 1, if forced then #candidates else config.tries do
		if total <= 0 then
			break
		end
		local left = rng:NextNumber() * total
		local pickedIndex = #candidates
		for index, candidate in ipairs(candidates) do
			left -= candidate.weight
			if left <= 0 then
				pickedIndex = index
				break
			end
		end
		local candidate = table.remove(candidates, pickedIndex)
		total -= candidate.weight

		local x, z = candidate.x, candidate.z
		local kind = kindFor(layer, candidate.area, choice)
		if kind
			and (forced or keep < kind.chance)
			and isInWorld(x - radius, z - radius)
			and isInWorld(x + radius, z + radius)
			and isInWorld(x - radius, z + radius)
			and isInWorld(x + radius, z - radius)
			and not touches(layer, x, z, radius, slice)
		then
			local shape = Random.new(seedOf(gx, gz, 300 + layer.index))
			local site = {
				id = string.format("%s%d:%d", config.letter, gx, gz),
				kind = kind,
				layer = config,
				layerName = layer.name,
				radius = radius,
				x = x,
				z = z,
				floor = candidate.floor,
				turn = shape:NextInteger(0, 3),
				mirror = shape:NextNumber() < 0.5,
				seed = shape:NextInteger(1, 2147483646),
				cave = true,
				area = candidate.area,
				-- The chest tables (ChestLoot): a cave biome's own; plain caves
				-- by depth, and a plain mineshaft its own.
				loot = if candidate.area ~= "Caves" then candidate.area
					elseif config.levels then "Mineshaft"
					elseif candidate.depth >= DEEP_CAVES then "DeepCaves"
					else "Caves",
				starter = forced or nil,
				planId = candidate.plan,
				nodeKind = candidate.node,
			}
			if config.levels then
				site.headframeRoll = shape:NextInteger(1, 2147483646)
			end
			return site
		end
		if slice then
			slice()
		end
	end
	return false
end

-- The first open block of the cave at (x, z) nearest `guess`, or nil.
local function floorNear(x, z, guess)
	local intervals = caves.columnAir(x, z)
	if not intervals then
		return nil
	end
	local best, bestGap = nil, 7
	for i = 1, #intervals, 2 do
		local lo, hi = intervals[i], intervals[i + 1]
		local gap = math.abs(lo - guess)
		if hi - lo >= 1 and gap < bestGap then
			best, bestGap = lo, gap
		end
	end
	return best
end

local PROBE = { { 0, 0 }, { 2, 0 }, { -2, 0 }, { 0, 2 }, { 0, -2 } }

function CaveSites.stands(site, slice)
	if not caves then
		return false
	end
	if slice then
		caves.prepareRecord(site.x // CHUNK_SIZE, site.z // CHUNK_SIZE, slice)
	end
	local floor = nil
	for _, step in ipairs(PROBE) do
		floor = floorNear(site.x + step[1], site.z + step[2], site.floor)
		if floor then
			break
		end
	end
	if not floor then
		return false
	end

	local config = site.layer
	local height = getColumn(site.x, site.z)
	if height - (floor + config.headroom) < config.cover or floor - dropOf(config) < floorLimit + 2 then
		return false
	end
	site.floor = floor
	if site.headframeRoll then
		site.headframe = headframeFor(site, Random.new(site.headframeRoll))
	end
	return true
end

return CaveSites
