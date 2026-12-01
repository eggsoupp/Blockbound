--[[
	IslandPlots

	Where the islands of one Island server stand. Pure numbers, shared by the
	server and the client.

	An Island server is a lobby of up to IslandPlots.Count players, and each of
	them has their own island in it. The place is cut into square cells of
	SpanChunks x SpanChunks chunks; six of those cells are plots, laid out three
	by two, and every plot holds one copy of the island template.

	WHY THE CELL IS 9 CHUNKS

	Close enough to see. The sky's haze swallows anything much past 600 studs,
	and at 9 chunks the islands stand 576 studs apart centre to centre, about
	300 between their edges: the neighbours are plainly there. An island is
	about 5 chunks across, so that still leaves two chunks of sky on every
	side to build out into.

	A save stores positions relative to its island's centre; a plot only
	decides where that centre is. When an island had a server to itself its
	owner could build 6 chunks out; every island saved up to the change sat
	within 3, and anything a save holds beyond its cell is kept in the save
	untouched rather than dropped (IslandLobby carries it through).

	TEMPLATE SPACE

	Everything that generates an island - its shape, trees, ore, soil depth -
	is a function of block position. To make every plot an identical copy, each
	of them asks with the position folded back into the cell round the origin:

		local lx, lz = IslandPlots.toTemplate(blockX, blockZ)

	Plot 1 is the cell round the origin, where folding changes nothing, so a
	lone player's island generates through exactly the path it always did.
]]

local IslandPlots = {}

local CHUNK_SIZE = 16
local STUD_SIZE = 4

IslandPlots.SpanChunks = 9
IslandPlots.SpanBlocks = IslandPlots.SpanChunks * CHUNK_SIZE
IslandPlots.Count = 6

-- A cell covers chunks -HALF .. HALF round its centre.
local SPAN = IslandPlots.SpanChunks
local HALF = (SPAN - 1) / 2
local SPAN_BLOCKS = IslandPlots.SpanBlocks
local LOW_BLOCK = HALF * CHUNK_SIZE -- blocks from a cell's first block to its centre chunk's first

-- Which cell each plot is, in cells from the origin. Plot 1 is the origin so
-- a server with one player in it is the island place as it always was.
local CELLS = {
	{ 0, 0 },
	{ 1, 0 },
	{ -1, 0 },
	{ 0, 1 },
	{ 1, 1 },
	{ -1, 1 },
}
assert(#CELLS == IslandPlots.Count)

-- The grid of chunks the place needs to hold every cell, as a square.
IslandPlots.GridChunks = SPAN * 3

local CELL_STRIDE = 16
local indexByCell = {}
for index, cell in ipairs(CELLS) do
	indexByCell[(cell[1] + 8) * CELL_STRIDE + (cell[2] + 8)] = index
end

-- Which plot a chunk belongs to, or nil for open sky between and round them.
function IslandPlots.indexAtChunk(cx: number, cz: number): number?
	return indexByCell[((cx + HALF) // SPAN + 8) * CELL_STRIDE + ((cz + HALF) // SPAN + 8)]
end

function IslandPlots.indexAtBlock(blockX: number, blockZ: number): number?
	return indexByCell[
		((blockX + LOW_BLOCK) // SPAN_BLOCKS + 8) * CELL_STRIDE + ((blockZ + LOW_BLOCK) // SPAN_BLOCKS + 8)
	]
end

function IslandPlots.indexAtPosition(position: Vector3): number?
	return IslandPlots.indexAtBlock(math.floor(position.X / STUD_SIZE), math.floor(position.Z / STUD_SIZE))
end

--[[
	A block position folded into the cell round the origin, and whether the
	cell it came from is a plot. Sky cells fold too; the flag is what says
	nothing generates there.
]]
function IslandPlots.toTemplate(blockX: number, blockZ: number): (number, number, boolean)
	local cellX = (blockX + LOW_BLOCK) // SPAN_BLOCKS
	local cellZ = (blockZ + LOW_BLOCK) // SPAN_BLOCKS
	return blockX - cellX * SPAN_BLOCKS,
		blockZ - cellZ * SPAN_BLOCKS,
		indexByCell[(cellX + 8) * CELL_STRIDE + (cellZ + 8)] ~= nil
end

--[[
	The same for a whole chunk: the template chunk it is a copy of, and how
	many blocks that copy is moved by. nil for a chunk of open sky.
]]
function IslandPlots.templateChunk(cx: number, cz: number): (number?, number?, number?, number?)
	local cellX = (cx + HALF) // SPAN
	local cellZ = (cz + HALF) // SPAN
	if indexByCell[(cellX + 8) * CELL_STRIDE + (cellZ + 8)] == nil then
		return nil
	end
	return cx - cellX * SPAN, cz - cellZ * SPAN, cellX * SPAN_BLOCKS, cellZ * SPAN_BLOCKS
end

-- A plot's centre chunk: add it to a saved chunk coordinate to place it.
function IslandPlots.chunkOffset(index: number): (number, number)
	local cell = CELLS[index]
	return cell[1] * SPAN, cell[2] * SPAN
end

-- The same in blocks.
function IslandPlots.blockOffset(index: number): (number, number)
	local cell = CELLS[index]
	return cell[1] * SPAN_BLOCKS, cell[2] * SPAN_BLOCKS
end

-- The centre of a plot's island in studs, at height 0.
function IslandPlots.centre(index: number): Vector3
	local cell = CELLS[index]
	return Vector3.new(cell[1] * SPAN_BLOCKS * STUD_SIZE, 0, cell[2] * SPAN_BLOCKS * STUD_SIZE)
end

-- Calls visit(cx, cz) for every chunk of a plot.
function IslandPlots.forEachChunk(index: number, visit: (number, number) -> ())
	local ox, oz = IslandPlots.chunkOffset(index)
	for cx = ox - HALF, ox + HALF do
		for cz = oz - HALF, oz + HALF do
			visit(cx, cz)
		end
	end
end

return IslandPlots
