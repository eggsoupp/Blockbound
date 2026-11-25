--[[
	CaveReveal

	Which loaded chunks draw their caves, and moving a chunk between drawing
	them and not, a little each frame. Part of TerrainManager; see
	TerrainManager for the map of terrain modules.

	WHY. A cave is sealed in rock: from the surface it shows only through a
	mouth. Drawing every wall, floor and ceiling of every cave inside the view
	distance nearly doubled the Parts where caves are common, and Parts are
	what clients run out of memory on. Measured above a colossal hall, view
	distance 7, same spot both ways (/bbreveal all, /bbreveal auto):

	                         Parts    instances
	    above a colossal hall
	      every cave        30,799      86,550
	      CaveReveal        12,653      44,997
	    three chunks from a large cave's mouth
	      every cave        25,315      72,764
	      CaveReveal        10,272      41,671

	119,025 rays cast from the sky over the whole view (straight down and at
	35, 65 and 78 degrees, every 12 studs) hit exactly the same blocks both
	ways. Going underground there drew the caves within 4 chunks in about 2
	seconds, nearest first.

	WHAT IS HIDDEN. In a chunk with data.hideDeep set, ColumnVisibility draws
	nothing under a column's surface band (the lowest open ground round it),
	except in the columns of data.mouthNear: those within MouthReachBlocks of
	an opening (a mouth on top, or a side opening on a slope), fixed when the
	chunk is built (mouthCells). The data is untouched: mining, placing,
	support, enemies, structures and saves read the same cells as before,
	and nothing in a hidden cave needs its Parts (creatures move on the block
	grid, and a cave site only fills for a player near its depth).

	WHEN A CHUNK DRAWS ALL ITS CAVES (TerrainConfig.CaveReveal):
	  * a player is within NearChunks of it
	  * a player who is underground is within UndergroundChunks of it
	It stops HideDelaySeconds after the last of those went.

	DRAWING IN AND OUT is a job per chunk: re-run visibility over its columns
	(a quarter of the chunk a step), then rebuild its dirty layers one a step
	(ChunkMesher.flushOneLayer). Steps run from Heartbeat inside
	BudgetSeconds, charged to the generation allowance. Chunks being drawn in
	go before chunks being drawn out, nearest a player first. A chunk still
	being built decides for itself when it starts drawing (ChunkBuilder asks
	wantsShown) and is picked up here once it is done.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local TerrainShared = Shared:WaitForChild("Terrain")
local TerrainConfig = require(TerrainShared:WaitForChild("TerrainConfig"))
local TerrainGrid = require(TerrainShared:WaitForChild("TerrainGrid"))
local CaveMap = require(TerrainShared:WaitForChild("CaveMap"))
local Profiler = require(Shared:WaitForChild("Debug"):WaitForChild("Profiler"))

local GeneratedColumns = require(script.Parent:WaitForChild("GeneratedColumns"))
local ChunkData = require(script.Parent:WaitForChild("ChunkData"))
local ChunkMesher = require(script.Parent:WaitForChild("ChunkMesher"))
local ColumnVisibility = require(script.Parent:WaitForChild("ColumnVisibility"))
local GenerationBudget = require(script.Parent:WaitForChild("GenerationBudget"))

local CaveReveal = {}

local CONFIG = TerrainConfig.CaveReveal
local ENABLED = CONFIG.Enabled and GeneratedColumns.cavesEnabled
local NEAR_CHUNKS = CONFIG.NearChunks
local UNDERGROUND_CHUNKS = CONFIG.UndergroundChunks
local UNDERGROUND_DEPTH = CONFIG.UndergroundDepth
local HIDE_DELAY = CONFIG.HideDelaySeconds
local BUDGET = CONFIG.BudgetSeconds

local CHUNK_SIZE = TerrainConfig.ChunkSize
local CHUNK_AREA = TerrainGrid.CHUNK_AREA
local COLUMNS_PER_STEP = CHUNK_AREA // 4
local DIR_X = TerrainGrid.DIR_X
local DIR_Z = TerrainGrid.DIR_Z

local chunks = ChunkData.chunks
local generatingChunks = ChunkData.generating
local getGeneratedColumn = GeneratedColumns.get
local updateColumnVisibility = ColumnVisibility.updateColumnVisibility
local flushOneLayer = ChunkMesher.flushOneLayer
local chargeBudget = GenerationBudget.chargeBudget

-- chunkKey -> data, for loaded chunks that have caves of their own.
local tracked = {}
local trackedCount = 0

-- player -> { cx, cz, underground, reach }
local players = setmetatable({}, { __mode = "k" })

-- chunkKey -> { data, cx, cz, show, column, priority }
local jobs = {}
local jobCount = 0

-- Set when a player moved chunk or went in or out of the ground: the next
-- step re-decides every tracked chunk instead of waiting for the timer.
local dirty = false
local nextEvaluate = 0
local EVALUATE_SECONDS = 1

local stats = {
	shownChunks = 0,
	hiddenChunks = 0,
	revealed = 0,
	concealed = 0,
	undergroundPlayers = 0,
}

-- ---------------------------------------------------------------------------
-- Openings
-- ---------------------------------------------------------------------------

local MOUTH_REACH = math.clamp(math.floor(CONFIG.MouthReachBlocks), 0, CHUNK_SIZE)
local NO_OPENINGS = table.freeze({})

-- record -> the slots of its columns whose cave air meets the open air.
-- Weak: records come and go with CaveMap's cache, and are never written to.
local openingsCache = setmetatable({}, { __mode = "k" })

--[[
	The columns of a record whose cave air meets the open air: a mouth on
	top (record.entrance), or air at or above the ground of a column beside
	it, a tunnel coming out of a hillside. Neighbour columns inside the chunk
	read the record; across the border, the generated heightmap.
]]
local function openings(record, cx, cz)
	if record.empty then
		return NO_OPENINGS
	end
	local known = openingsCache[record]
	if known then
		return known
	end

	local list = {}
	local cells, ground, surface, entrance = record.cells, record.ground, record.surface, record.entrance
	local minX, minZ = cx * CHUNK_SIZE, cz * CHUNK_SIZE
	for slot, intervals in pairs(cells) do
		local open = entrance[slot] == true
		if not open then
			local top = intervals[#intervals]
			local index = slot - 1
			local bx, bz = index // CHUNK_SIZE, index % CHUNK_SIZE
			for d = 1, 4 do
				local nbx, nbz = bx + DIR_X[d], bz + DIR_Z[d]
				local height
				if nbx >= 0 and nbx < CHUNK_SIZE and nbz >= 0 and nbz < CHUNK_SIZE then
					local nslot = nbx * CHUNK_SIZE + nbz + 1
					height = surface[nslot] or ground[nslot]
				end
				if height == nil then
					height = getGeneratedColumn(minX + nbx, minZ + nbz)
				end
				if top >= height then
					open = true
					break
				end
			end
		end
		if open then
			list[#list + 1] = slot
		end
	end

	if #list == 0 then
		list = NO_OPENINGS
	end
	openingsCache[record] = list
	return list
end

--[[
	The columns of chunk (cx, cz) within MouthReachBlocks of an opening in it
	or in a neighbour: cell -> true, or nil when there are none. Their caves
	are always drawn (ColumnVisibility). For chunk generation, after the
	records around the chunk have been prepared; `slice` may yield.
]]
function CaveReveal.mouthCells(cx, cz, slice)
	if not ENABLED then
		return nil
	end
	local mark = nil
	for dx = -1, 1 do
		for dz = -1, 1 do
			local ncx, ncz = cx + dx, cz + dz
			if TerrainGrid.isChunkInBounds(ncx, ncz) then
				local record = CaveMap.prepareRecord(ncx, ncz, slice)
				local list = openings(record, ncx, ncz)
				for i = 1, #list do
					local index = list[i] - 1
					-- The opening, in blocks from this chunk's corner.
					local ox = dx * CHUNK_SIZE + index // CHUNK_SIZE
					local oz = dz * CHUNK_SIZE + index % CHUNK_SIZE
					local x0, x1 = math.max(0, ox - MOUTH_REACH), math.min(CHUNK_SIZE - 1, ox + MOUTH_REACH)
					local z0, z1 = math.max(0, oz - MOUTH_REACH), math.min(CHUNK_SIZE - 1, oz + MOUTH_REACH)
					if x0 <= x1 and z0 <= z1 then
						if not mark then
							mark = table.create(CHUNK_AREA, false)
						end
						for bx = x0, x1 do
							local base = bx * CHUNK_SIZE + 1
							for bz = z0, z1 do
								mark[base + bz] = true
							end
						end
					end
					if slice and i % 32 == 0 then
						slice()
					end
				end
				if slice then
					slice()
				end
			end
		end
	end
	return mark
end

-- ---------------------------------------------------------------------------
-- Who wants caves drawn
-- ---------------------------------------------------------------------------

-- /bbreveal all: every cave drawn, as before CaveReveal (for A/B checks).
local revealAll = false

local function wantsShown(cx, cz, _data)
	if revealAll then
		return true
	end
	for _, info in pairs(players) do
		local dx, dz = info.cx - cx, info.cz - cz
		if dx < 0 then
			dx = -dx
		end
		if dz < 0 then
			dz = -dz
		end
		local distance = if dx > dz then dx else dz
		if distance <= NEAR_CHUNKS or (info.underground and distance <= info.reach) then
			return true
		end
	end
	return false
end

-- Whether a chunk being built should start with its caves drawn.
function CaveReveal.wantsShown(cx, cz, data)
	if not ENABLED then
		return true
	end
	return wantsShown(cx, cz, data)
end

-- How far a chunk is from the nearest player, for ordering jobs.
local function nearestPlayer(cx, cz)
	local best = math.huge
	for _, info in pairs(players) do
		local dx, dz = math.abs(info.cx - cx), math.abs(info.cz - cz)
		local distance = if dx > dz then dx else dz
		if distance < best then
			best = distance
		end
	end
	return best
end

--[[
	Where a player is, and whether they are underground: their feet at least
	UndergroundDepth blocks under the generated ground of their column (a pit
	they dug counts; they are about to break into whatever is down there).
	Called by ChunkStreaming on every movement check.
]]
function CaveReveal.notePlayer(player, position, cx, cz, viewDistance)
	if not ENABLED then
		return
	end
	local studs = TerrainConfig.StudSize
	local blockX = math.floor(position.X / studs)
	local blockZ = math.floor(position.Z / studs)
	local height = getGeneratedColumn(blockX, blockZ)
	local underground = height - math.floor(position.Y / studs) >= UNDERGROUND_DEPTH
	local reach = math.min(UNDERGROUND_CHUNKS, viewDistance)

	local info = players[player]
	if not info then
		players[player] = { cx = cx, cz = cz, underground = underground, reach = reach }
		dirty = true
		return
	end
	if info.cx ~= cx or info.cz ~= cz or info.underground ~= underground or info.reach ~= reach then
		info.cx, info.cz, info.underground, info.reach = cx, cz, underground, reach
		dirty = true
	end
end

function CaveReveal.forgetPlayer(player)
	if players[player] then
		players[player] = nil
		dirty = true
	end
end

-- ---------------------------------------------------------------------------
-- Tracking chunks
-- ---------------------------------------------------------------------------

--[[
	A chunk with caves, from the moment it starts drawing (ChunkBuilder).
	data.hideDeep is already decided; data.revealWantedAt remembers when it
	last had a reason to draw them.
]]
function CaveReveal.track(key, data)
	if not ENABLED then
		return
	end
	if tracked[key] == nil then
		trackedCount += 1
	end
	tracked[key] = data
	data.revealWantedAt = if data.hideDeep then nil else os.clock()
end

function CaveReveal.forget(key)
	if tracked[key] ~= nil then
		tracked[key] = nil
		trackedCount -= 1
	end
	if jobs[key] then
		jobs[key] = nil
		jobCount -= 1
	end
end

local function setJob(key, data, show)
	local job = jobs[key]
	if job then
		if job.show ~= show then
			if not job.started and show == not data.hideDeep then
				-- Wanted back as it already is before it began: nothing to do.
				jobs[key] = nil
				jobCount -= 1
			else
				-- Changed its mind half way: start the columns again.
				job.show = show
				job.column = 0
			end
		end
	else
		jobs[key] = { data = data, cx = data.cx, cz = data.cz, show = show, column = 0, priority = 0 }
		jobCount += 1
	end
end

local function evaluate(now)
	local shown, hidden, underground = 0, 0, 0
	for _, info in pairs(players) do
		if info.underground then
			underground += 1
		end
	end

	for key, data in pairs(tracked) do
		if chunks[key] ~= data then
			-- Unloaded without telling us (it always does; belt and braces).
			CaveReveal.forget(key)
		elseif not generatingChunks[key] then
			local want = wantsShown(data.cx, data.cz, data)
			if want then
				data.revealWantedAt = now
			end
			local job = jobs[key]
			local current = if job then job.show else not data.hideDeep

			if want and not current then
				setJob(key, data, true)
			elseif not want and current then
				local since = data.revealWantedAt
				if since == nil or now - since >= HIDE_DELAY then
					setJob(key, data, false)
				end
			end

			if current then
				shown += 1
			else
				hidden += 1
			end
		end
	end

	for _, job in pairs(jobs) do
		job.priority = nearestPlayer(job.cx, job.cz) + (if job.show then 0 else 1000)
	end

	stats.shownChunks, stats.hiddenChunks, stats.undergroundPlayers = shown, hidden, underground
end

-- ---------------------------------------------------------------------------
-- Drawing in and out
-- ---------------------------------------------------------------------------

local function pickJob()
	local bestKey, best = nil, nil
	for key, job in pairs(jobs) do
		if best == nil or job.priority < best.priority then
			bestKey, best = key, job
		end
	end
	return bestKey, best
end

-- One step of a job; true once it is finished.
local function stepJob(key, job)
	local data = job.data
	if chunks[key] ~= data or generatingChunks[key] then
		-- Gone, or being rebuilt: the builder decides again.
		return true
	end

	if job.column == 0 then
		job.started = true
		data.hideDeep = not job.show
	end

	if job.column < CHUNK_AREA then
		local cx, cz = data.cx, data.cz
		local last = math.min(job.column + COLUMNS_PER_STEP, CHUNK_AREA)
		for index = job.column, last - 1 do
			updateColumnVisibility(cx, cz, index // CHUNK_SIZE, index % CHUNK_SIZE)
		end
		job.column = last
		return false
	end

	if flushOneLayer(data) then
		return data.dirtyCount == 0
	end
	return true
end

--[[
	Heartbeat: re-decide chunks (at once after a player moved chunk or went
	underground, otherwise once a second for the hide delay), then work
	through the jobs inside the budget. At least one step a frame.
]]
function CaveReveal.step()
	if not ENABLED then
		return
	end
	local now = os.clock()
	if dirty or now >= nextEvaluate then
		dirty = false
		nextEvaluate = now + EVALUATE_SECONDS
		evaluate(now)
	end
	if jobCount == 0 then
		return
	end

	local deadline = now + BUDGET
	local steps = 0
	local key, job = pickJob()
	while job do
		steps += 1
		if stepJob(key, job) then
			if job.started and chunks[key] == job.data then
				if job.show then
					stats.revealed += 1
					Profiler.count("Terrain.caveRevealed")
				else
					stats.concealed += 1
					Profiler.count("Terrain.caveConcealed")
				end
			end
			jobs[key] = nil
			jobCount -= 1
			key, job = pickJob()
		end
		if os.clock() >= deadline then
			break
		end
	end

	local spent = os.clock() - now
	chargeBudget(spent)
	Profiler.sample("Terrain.caveRevealMs", spent * 1000, "ms")
	Profiler.sample("Terrain.caveRevealSteps", steps, "steps")
end

--[[
	"all" draws every cave, as before (hidden ones are drawn in at once and
	stay); "auto" goes back to drawing only what can be seen, with no hide
	delay for chunks nothing wants. For measuring and for ruling it out.
]]
function CaveReveal.setMode(mode)
	if not ENABLED then
		return "disabled"
	end
	revealAll = mode == "all"
	if not revealAll then
		for _, data in pairs(tracked) do
			data.revealWantedAt = nil
		end
	end
	dirty = true
	return if revealAll then "all" else "auto"
end

function CaveReveal.getStats()
	return {
		enabled = ENABLED,
		tracked = trackedCount,
		shownChunks = stats.shownChunks,
		hiddenChunks = stats.hiddenChunks,
		pendingJobs = jobCount,
		revealed = stats.revealed,
		concealed = stats.concealed,
		undergroundPlayers = stats.undergroundPlayers,
	}
end

return CaveReveal
