--[[
	LandmarkKit

	What a design draws with. One kit builds one site, then Landmarks takes
	its finished layout and the kit is thrown away.

	COORDINATES, in blocks, local to the site
	  x, z   from the centre. +Z is the design's front; the whole thing is
	         mirrored and turned per site afterwards.
	  y      0 is the first open block on levelled ground, -1 the floor block.
	  turn   quarter turns of a prop's front: 0 +Z, 1 +X, 2 -Z, 3 -X.
	  side   "N" -Z, "S" +Z, "W" -X, "E" +X.

	GROUND
	`pad` levels a rectangle to the site's floor and eases it into the land
	round it. Everything outside a pad is natural ground: stand things on
	`ground(x, z)`. Lay pads before asking for the ground.

	The last write to a cell wins. All randomness comes from the site's own
	seed, and a design must never yield (but through `breathe`) or read
	anything that changes at run time: a site is built again whenever its
	cache entry is dropped, and has to come out the same.

	UNDERGROUND (a cave layer's site)
	y 0 is the first open block of the cave floor the site was planned on.
	There are no pads: `hollow` carves the room and levels its floor, filling
	any cave air under it down to the rock. `ground` is the nearest floor to
	y 0 (built cells and the cave's own air both count), `surface` the
	natural surface far above, and an "air" cell the cave already left open
	costs nothing.

	FINISHING (what `finish` does to every design, so no roll of the dice
	can break one)
	  dropLoose  a solid piece touching nothing but air goes (a roof over
	             a ruined wall, a ring whose posts fell)
	  openWay    underground: a room that cannot be walked out of into its
	             cave gets a stepped passage dug to the nearest cave floor
	  freeSpot   a chest or post the design later drew a block over moves to
	             the nearest free spot instead of carving that block out
	The levelling's skirt also lengthens where the ground is far off the
	floor (`skirtFor`), so a site never stands in cliffs.
]]

local TerrainFolder = script.Parent.Parent
local TerrainConfig = require(TerrainFolder:WaitForChild("TerrainConfig"))
local LandmarkBlocks = require(script.Parent:WaitForChild("LandmarkBlocks"))

local Kit = {}
Kit.__index = Kit

local CHUNK_SIZE = TerrainConfig.ChunkSize
local MIN_Y, MAX_Y = TerrainConfig.WorldFloorY + 4, TerrainConfig.WorldCeilingY

-- A cell key packs x, z in [-64, 63] and y in [-128, 383].
local OFFSET = 64
local SPAN = 128
local Y_OFFSET = 128
local Y_SPAN = 512
-- What a surface design may draw, below and above its floor; a cave
-- layer says its own (LandmarkConfig lowY / highY).
local LOW_Y, HIGH_Y = -24, 50

local AIR = false

local function keyOf(x, y, z)
	return ((x + OFFSET) * SPAN + (z + OFFSET)) * Y_SPAN + (y + Y_OFFSET)
end

local function round(value)
	return math.floor(value + 0.5)
end
Kit.round = round

local function smooth(t)
	return t * t * (3 - 2 * t)
end

--[[
	`caves` (CaveMap) only for an underground site: its records must be
	ready for the chunks the site covers (Landmarks prepares them), or a
	natural-air question builds one.
]]
function Kit.new(site, getColumn, caves)
	local self = setmetatable({}, Kit)
	self.site = site
	self.kind = site.kind
	self.extent = site.radius
	self.skirt = site.layer.skirtBlocks
	-- How far the levelling's edge wanders, so it does not draw the pad's
	-- square round it in terraces.
	self.wander = self.skirt * 0.35
	self.phase = site.seed % 997
	self.getColumn = getColumn
	self.rng = Random.new(site.seed)
	self.cave = site.cave == true
	self.caves = if self.cave then caves else nil
	self.lowY = math.max(-Y_OFFSET, site.layer.lowY or LOW_Y)
	self.highY = math.min(Y_SPAN - Y_OFFSET - 1, site.layer.highY or HIGH_Y)
	self.cover = site.layer.cover or 4
	self.airColumns = {} -- column key -> cave air intervals, or false
	self.palette = assert(LandmarkBlocks.palette(site.kind.palette), "no palette for " .. site.kind.palette)
	-- The palette's blocks nobody walks through (walls, crates; not lamps,
	-- fires, water or vines).
	self.solid = {}
	for _, entry in pairs(self.palette) do
		if entry.collides ~= false then
			for _, name in ipairs(entry.names) do
				self.solid[name] = true
			end
		end
	end
	self.cells = {} -- key -> block name, or AIR
	self.natural = {} -- column key -> { height, top, under, water }
	-- Columns read and cells written so far, for when to breathe.
	self.reads = 0
	self.writes = 0
	self.pads = {}
	self.chests = {}
	self.posts = {}
	return self
end

--[[
	The one way a design may give the frame back: a long design (a
	mineshaft) calls it between pieces. It changes nothing a design draws,
	so the layout comes out the same with or without it.
]]
function Kit:breathe()
	local slice = self.slice
	if slice then
		slice()
	end
end

-- ---------------------------------------------------------------------------
-- Randomness
-- ---------------------------------------------------------------------------

function Kit:random(): number
	return self.rng:NextNumber()
end

function Kit:int(low: number, high: number): number
	if high <= low then
		return low
	end
	return self.rng:NextInteger(low, high)
end

function Kit:chance(share: number): boolean
	return self.rng:NextNumber() < share
end

function Kit:pick(list)
	return list[self.rng:NextInteger(1, #list)]
end

function Kit:shuffled(list)
	local out = table.clone(list)
	for i = #out, 2, -1 do
		local j = self.rng:NextInteger(1, i)
		out[i], out[j] = out[j], out[i]
	end
	return out
end

-- ---------------------------------------------------------------------------
-- World transform
-- ---------------------------------------------------------------------------

function Kit:toWorld(x: number, z: number): (number, number)
	local site = self.site
	if site.mirror then
		x = -x
	end
	for _ = 1, site.turn do
		x, z = z, -x
	end
	return site.x + x, site.z + z
end

function Kit:toWorldTurn(turn: number): number
	local site = self.site
	if site.mirror then
		turn = -turn
	end
	return (turn + site.turn) % 4
end

-- ---------------------------------------------------------------------------
-- Ground
-- ---------------------------------------------------------------------------

function Kit:pad(x0: number, z0: number, x1: number, z1: number)
	table.insert(self.pads, { x0, z0, x1, z1 })
end

function Kit:padDisc(radius: number)
	table.insert(self.pads, { disc = radius })
end

function Kit:naturalAt(x: number, z: number)
	local key = (x + OFFSET) * SPAN + (z + OFFSET)
	local column = self.natural[key]
	if not column then
		local wx, wz = self:toWorld(x, z)
		local height, _biome, top, under, _variant, water = self.getColumn(wx, wz)
		column = { height, top, under, water }
		self.natural[key] = column
		-- A column nobody has sampled yet costs up to a tenth of a millisecond,
		-- and a design reads a few hundred: give the frame back now and then.
		-- Only the designs that never call breathe themselves needed it, but
		-- it changes nothing drawn (see breathe), so it is done for all.
		local reads = self.reads + 1
		self.reads = reads
		if reads % 24 == 0 then
			self:breathe()
		end
	end
	return column
end

-- How far (x, z) lies outside the nearest pad.
function Kit:padDistance(x: number, z: number): number
	local best = math.huge
	for _, pad in ipairs(self.pads) do
		local distance
		if pad.disc then
			distance = math.max(0, math.sqrt(x * x + z * z) - pad.disc)
		else
			local dx = math.max(pad[1] - x, 0, x - pad[3])
			local dz = math.max(pad[2] - z, 0, z - pad[4])
			distance = math.sqrt(dx * dx + dz * dz)
		end
		if distance < best then
			best = distance
		end
	end
	return best
end

-- A pad's distance, pushed in and out by a slow wave.
function Kit:skirtDistance(x: number, z: number): number
	local distance = self:padDistance(x, z)
	if distance <= 0.5 then
		return distance
	end
	local p = self.phase
	local wave = (math.sin(x * 0.42 + p) + math.sin(z * 0.37 + p * 1.7) + 0.7 * math.sin((x + z) * 0.8 + p * 0.3)) / 2.7
	return math.max(0.51, distance + wave * self.wander * math.min(1, distance / 2))
end

--[[
	The longest the levelling may ease out: what is left of the site beyond
	its furthest pad. Worked out once, after the pads are laid.
]]
function Kit:skirtRoom(): number
	local room = self.skirtLimit
	if not room then
		local furthest = 0
		for _, pad in ipairs(self.pads) do
			if pad.disc then
				furthest = math.max(furthest, pad.disc)
			else
				furthest = math.max(furthest, math.abs(pad[1]), math.abs(pad[2]), math.abs(pad[3]), math.abs(pad[4]))
			end
		end
		room = math.max(self.skirt, self.extent - furthest - self.wander - 1)
		self.skirtLimit = room
	end
	return room
end

--[[
	Over how far a column eases back from the floor: the layer's skirt, or
	longer where the ground is far off the floor (an infection's boils and
	chasms let a site stand 20 blocks off its surroundings), so the edge
	slopes at about a block a step instead of standing in cliffs.
]]
function Kit:skirtFor(rise: number): number
	return math.clamp(math.abs(rise) / 1.25, self.skirt, self:skirtRoom())
end

-- The levelled height of a column, in world blocks (first open block).
function Kit:levelled(x: number, z: number): number
	local natural = self:naturalAt(x, z)[1]
	local floor = self.site.floor
	local distance = self:skirtDistance(x, z)
	if distance <= 0.5 then
		return floor
	end
	local skirt = self:skirtFor(natural - floor)
	if distance >= skirt + 0.5 then
		return natural
	end
	local t = (distance - 0.5) / skirt
	return round(floor + (natural - floor) * smooth(t))
end

-- The first open block on the ground at (x, z), local y. Underground: the
-- open block over a solid one nearest y 0, searched 4 down and 3 up.
local NEAREST = { 0, -1, 1, -2, 2, -3, 3, -4 }
function Kit:ground(x: number, z: number): number
	x, z = round(x), round(z)
	if self.cave then
		for _, y in ipairs(NEAREST) do
			if self:isOpen(x, y, z) and not self:isOpen(x, y - 1, z) then
				return y
			end
		end
		return 0
	end
	return self:levelled(x, z) - self.site.floor
end

-- The natural surface's first open block at (x, z), local y.
function Kit:surface(x: number, z: number): number
	return self:naturalAt(round(x), round(z))[1] - self.site.floor
end

-- Underground: whether the generated world (caves, and the open air above
-- the surface) is open at local (x, y, z), before anything is built.
function Kit:naturalAir(x: number, y: number, z: number): boolean
	x, y, z = round(x), round(y), round(z)
	local worldY = y + self.site.floor
	local natural = self:naturalAt(x, z)
	if worldY >= natural[1] then
		return true
	end
	local caves = self.caves
	if not caves then
		return false
	end
	local key = (x + OFFSET) * SPAN + (z + OFFSET)
	local intervals = self.airColumns[key]
	if intervals == nil then
		local wx, wz = self:toWorld(x, z)
		intervals = caves.columnAir(wx, wz) or false
		self.airColumns[key] = intervals
	end
	return intervals ~= false and caves.intervalsContain(intervals, worldY)
end

-- ---------------------------------------------------------------------------
-- Cells
-- ---------------------------------------------------------------------------

function Kit:set(x: number, y: number, z: number, role: string, turn: number?)
	local writes = self.writes + 1
	self.writes = writes
	if writes % 1500 == 0 then
		self:breathe()
	end
	x, y, z = round(x), round(y), round(z)
	local extent = self.extent
	if x < -extent or x > extent or z < -extent or z > extent or y < self.lowY or y > self.highY then
		return
	end

	if role == "air" then
		self.cells[keyOf(x, y, z)] = AIR
		return
	end

	local entry = self.palette[role]
	if not entry then
		error(string.format("%s has no block role '%s'", self.kind.id, tostring(role)), 2)
	end
	self.cells[keyOf(x, y, z)] = LandmarkBlocks.nameOf(entry, if entry.turn then self:toWorldTurn(turn or 0) else 0)
end

-- Nothing has been drawn here yet, and nothing was cleared here.
function Kit:untouched(x: number, y: number, z: number): boolean
	return self.cells[keyOf(round(x), round(y), round(z))] == nil
end

-- Open once built: cleared, or untouched and above the ground.
function Kit:isOpen(x: number, y: number, z: number): boolean
	x, y, z = round(x), round(y), round(z)
	local cell = self.cells[keyOf(x, y, z)]
	if cell ~= nil then
		return cell == AIR
	end
	if self.cave then
		return self:naturalAir(x, y, z)
	end
	return y >= self:ground(x, z)
end

function Kit:box(x0, y0, z0, x1, y1, z1, role: string)
	for x = math.min(x0, x1), math.max(x0, x1) do
		for z = math.min(z0, z1), math.max(z0, z1) do
			for y = math.min(y0, y1), math.max(y0, y1) do
				self:set(x, y, z, role)
			end
		end
	end
end

function Kit:air(x0, y0, z0, x1, y1, z1)
	self:box(x0, y0, z0, x1, y1, z1, "air")
end

--[[
	Underground: a room carved round (cx, cz), an ellipse rx by rz with its
	floor at y 0, whose roof rises from `edge` blocks at the rim to `height`
	in the middle, its outline wandering by `rough` blocks. The roof stops
	`cover` (the layer's) under the surface.

	  floor   the floor row's role, about `share` of it in broad patches
	          (patches, not single cells: a speckled floor is one Part a
	          cell, measured 35 for one camp); elsewhere the rock stays
	  fill    what fills cave air under the floor, down to the rock but at
	          most `depth` (6) rows, so the room never stands on nothing
]]
function Kit:hollow(cx, cz, rx: number, rz: number, height: number, spec)
	spec = spec or {}
	local edge = math.min(spec.edge or 3, height)
	local rough = spec.rough or 1.2
	local fill = spec.fill or "Fill"
	local depth = spec.depth or 6
	local average = (rx + rz) / 2
	local p = self.phase
	local reach = math.ceil(math.max(rx, rz) + rough + 1)
	-- A slow field over the floor: laid where it is above this.
	local patchAbove = if spec.share then 1 - 2 * spec.share else -2

	for x = round(cx) - reach, round(cx) + reach do
		for z = round(cz) - reach, round(cz) + reach do
			local dx, dz = (x - cx) / (rx + 0.5), (z - cz) / (rz + 0.5)
			local wobble = (math.sin(x * 0.61 + p) + math.sin(z * 0.53 + p * 1.3) + 0.7 * math.sin((x - z) * 0.9 + p * 0.7)) / 2.7
			local u = math.sqrt(dx * dx + dz * dz) / (1 + wobble * rough / average)
			if u < 1 then
				local top = round(edge + (height - edge) * (1 - u * u))
				top = math.min(top, self:surface(x, z) - self.cover)
				if top >= 2 then
					self:air(x, 0, z, x, top - 1, z)
					local field = (math.sin(x * 0.47 + p) + math.sin(z * 0.41 + p * 1.9) + math.sin((x + z) * 0.29 + p * 0.6)) / 3
					if spec.floor and field > patchAbove then
						self:set(x, -1, z, spec.floor)
					elseif self:naturalAir(x, -1, z) then
						self:set(x, -1, z, fill)
					end
					for y = -2, -depth, -1 do
						if not self:naturalAir(x, y, z) then
							break
						end
						self:set(x, y, z, fill)
					end
				end
			end
		end
	end
end

-- The floor layer, `share` of it (worn paving).
function Kit:floor(x0, z0, x1, z1, role: string, share: number?, other: string?)
	for x = x0, x1 do
		for z = z0, z1 do
			if share == nil or self:chance(share) then
				self:set(x, -1, z, role)
			elseif other then
				self:set(x, -1, z, other)
			end
		end
	end
end

-- A path on whatever the ground is doing, `width` blocks wide.
function Kit:path(x0, z0, x1, z1, role: string, width: number?, share: number?)
	local steps = math.max(math.abs(x1 - x0), math.abs(z1 - z0))
	local low = -math.floor(((width or 1) - 1) / 2)
	local high = low + (width or 1) - 1
	local alongX = math.abs(x1 - x0) >= math.abs(z1 - z0)
	for step = 0, steps do
		local t = if steps == 0 then 0 else step / steps
		local x, z = round(x0 + (x1 - x0) * t), round(z0 + (z1 - z0) * t)
		for across = low, high do
			local px = if alongX then x else x + across
			local pz = if alongX then z + across else z
			if share == nil or self:chance(share) then
				self:set(px, self:ground(px, pz) - 1, pz, role)
			end
		end
	end
end

-- Visits every column of a ring `width` wide whose outer radius is `radius`.
function Kit:eachInRing(radius: number, width: number?, visit)
	local outer = (radius + 0.5) ^ 2
	local inner = if width then math.max(0, radius + 0.5 - width) ^ 2 else 0
	for x = -math.ceil(radius), math.ceil(radius) do
		for z = -math.ceil(radius), math.ceil(radius) do
			local d2 = x * x + z * z
			if d2 < outer and (width == nil or d2 >= inner) then
				visit(x, z, d2)
			end
		end
	end
end

-- A disc, or with `width` a ring, at height y.
function Kit:disc(cx, y, cz, radius, role: string, width: number?, share: number?)
	self:eachInRing(radius, width, function(x, z)
		if share == nil or self:chance(share) then
			self:set(cx + x, y, cz + z, role)
		end
	end)
end

-- A post from the ground (or from y) `height` blocks tall, with an optional cap.
function Kit:pillar(x, z, height: number, role: string, cap: string?, y: number?)
	local base = y or self:ground(x, z)
	for step = 0, height - 1 do
		self:set(x, base + step, z, role)
	end
	if cap then
		self:set(x, base + height, z, cap)
	end
	return base + height
end

-- A fallen column lying on the ground.
function Kit:fallen(x, z, length: number, role: string)
	local alongX = self:chance(0.5)
	for step = 0, length - 1 do
		local px = if alongX then x + step else x
		local pz = if alongX then z else z + step
		local y = self:ground(px, pz)
		if self:untouched(px, y, pz) and self:chance(0.85) then
			self:set(px, y, pz, role)
		end
	end
end

-- A heap of `role` leaning on whatever is there; never replaces built blocks.
function Kit:drift(cx, cz, radius: number, height: number, role: string)
	for x = cx - radius, cx + radius do
		for z = cz - radius, cz + radius do
			local distance = math.sqrt((x - cx) ^ 2 + (z - cz) ^ 2) / (radius + 0.5)
			if distance < 1 then
				local tall = math.floor(height * (1 - distance * distance) + self:random() * 0.8)
				local base = self:ground(x, z)
				for step = 0, tall - 1 do
					if self:untouched(x, base + step, z) then
						self:set(x, base + step, z, role)
					else
						break
					end
				end
			end
		end
	end
end

-- Loose things on open ground inside a rectangle.
function Kit:scatter(count: number, roles: { string }, x0, z0, x1, z1)
	for _ = 1, count do
		for _ = 1, 4 do
			local x, z = self:int(x0, x1), self:int(z0, z1)
			local y = self:ground(x, z)
			local under = self.cells[keyOf(x, y - 1, z)]
			if under ~= AIR and self:untouched(x, y, z) and self:untouched(x, y + 1, z) then
				self:set(x, y, z, self:pick(roles), self:int(0, 3))
				break
			end
		end
	end
end

-- ---------------------------------------------------------------------------
-- Buildings
-- ---------------------------------------------------------------------------

--[[
	Four walls.

	  x0, z0, x1, z1, height
	  body        the wall
	  base, trim  its bottom and top row (body when left out)
	  corner      the four corners, full height
	  crack       worn body, in short runs so rows still merge into few Parts
	  worn        how much of it is `crack` (0.15)
	  window      role, every `every` blocks (4), or left out
	  doors       { side = width } or { "S", "N" } for two-wide doors
	  doorHeight  3
	  ruin        0..1: how broken down the top is
	  open        { side = true } for a side that is not built
	  y           where the bottom row sits (0)

	Walls reach down to the ground under them, so nothing floats on a slope.
]]
function Kit:walls(spec)
	local x0, z0, x1, z1, height = spec.x0, spec.z0, spec.x1, spec.z1, spec.height
	local body = spec.body
	local base = spec.base or body
	local trim = spec.trim or body
	local crack = spec.crack
	local worn = spec.worn or 0.15
	local ruin = spec.ruin or 0
	local every = spec.every or 4
	local bottom = spec.y or 0
	local doorHeight = math.min(spec.doorHeight or 3, height - 1)
	local open = spec.open or {}

	local doors = {}
	for key, value in pairs(spec.doors or {}) do
		if type(key) == "number" then
			doors[value] = 2
		else
			doors[key] = value
		end
	end

	local runs = {
		{ side = "N", length = x1 - x0, x = x0, z = z0, dx = 1, dz = 0 },
		{ side = "S", length = x1 - x0, x = x0, z = z1, dx = 1, dz = 0 },
		{ side = "W", length = z1 - z0, x = x0, z = z0, dx = 0, dz = 1 },
		{ side = "E", length = z1 - z0, x = x1, z = z0, dx = 0, dz = 1 },
	}

	for _, run in ipairs(runs) do
		if not open[run.side] then
			local length = run.length
			local width = doors[run.side]
			local doorFrom = if width then math.floor((length - width + 1) / 2) else nil
			local drop = 0
			local cracked = {}

			for i = 0, length do
				local x, z = run.x + run.dx * i, run.z + run.dz * i
				local isCorner = i == 0 or i == length

				if i % 3 == 0 then
					drop = if ruin > 0 and self:chance(ruin) then self:int(1, math.max(1, math.ceil(height * 0.7))) else 0
					for row = 1, height do
						cracked[row] = crack ~= nil and self:chance(worn)
					end
				end

				local top = height - (if isCorner then math.floor(drop / 3) else drop)
				top = math.max(1, top)
				local inDoor = doorFrom ~= nil and i >= doorFrom and i < doorFrom + width

				if bottom == 0 then
					for y = math.min(0, self:ground(x, z)) - 1, -1 do
						self:set(x, y, z, base)
					end
				end

				for row = 0, height - 1 do
					local y = bottom + row
					if inDoor and row < doorHeight then
						self:set(x, y, z, "air")
					elseif row < top then
						local role = body
						if isCorner and spec.corner then
							role = spec.corner
						elseif row == 0 then
							role = base
						elseif row == height - 1 then
							role = trim
						elseif spec.window
							and not isCorner
							and not inDoor
							and i % every == math.floor(every / 2)
							and (row == 1 or (row == 2 and height >= 6))
						then
							role = spec.window
						elseif cracked[row + 1] then
							role = crack
						end
						self:set(x, y, z, role)
					end
				end
			end
		end
	end
end

--[[
	A stepped gable roof over walls whose top row is y - 1. The ridge runs
	along `axis`; `fill` closes the two gable ends; `holes` collapses that
	many patches.
]]
function Kit:gable(x0, z0, x1, z1, y, role: string, fill: string, axis: string, holes: number?, cap: string?)
	local alongX = axis == "x"
	local a0, a1 = if alongX then x0 else z0, if alongX then x1 else z1
	local b0, b1 = if alongX then z0 else x0, if alongX then z1 else x1

	local broken = {}
	for _ = 1, holes or 0 do
		table.insert(broken, { self:int(a0, a1), self:int(b0, b1), 1.2 + self:random() * 1.6 })
	end

	local function put(a, b, py, what)
		for _, hole in ipairs(broken) do
			if (a - hole[1]) ^ 2 + (b - hole[2]) ^ 2 < hole[3] * hole[3] then
				return
			end
		end
		if alongX then
			self:set(a, py, b, what)
		else
			self:set(b, py, a, what)
		end
	end

	local low, high = b0 - 1, b1 + 1
	local step = 0
	while low <= high do
		local py = y + step
		for a = a0 - 1, a1 + 1 do
			put(a, low, py, role)
			put(a, high, py, role)
			if cap and (step % 2 == 0 or high - low <= 1) then
				put(a, low, py + 1, cap)
				put(a, high, py + 1, cap)
			end
		end
		for _, a in ipairs({ a0, a1 }) do
			for b = low + 1, high - 1 do
				put(a, b, py, fill)
			end
		end
		low += 1
		high -= 1
		step += 1
	end
end

-- An arch standing across `axis` at `at`, between a0 and a1.
function Kit:arch(axis: string, at: number, a0: number, a1: number, height: number, role: string, broken: boolean?, y: number?)
	local middle = (a0 + a1) / 2
	local half = (a1 - a0) / 2
	local base = y or 0

	local function put(a, py)
		if broken and a > middle - 0.5 and py > base + height * 0.45 then
			return
		end
		if axis == "x" then
			self:set(a, py, at, role)
		else
			self:set(at, py, a, role)
		end
	end

	for py = base, base + height - 1 do
		put(a0, py)
		put(a1, py)
	end

	local rise = math.max(1, math.floor(half * 0.6))
	local last = base + height
	for a = a0 + 1, math.floor(middle) do
		local t = (middle - a) / half
		local top = base + height + math.floor(rise * math.sqrt(math.max(0, 1 - t * t)) + 0.5) - 1
		for py = math.min(last, top), math.max(last, top) do
			put(a, py)
			put(a0 + a1 - a, py)
		end
		last = top
	end
end

--[[
	A ring of wall in a circle. `gaps` are { angle, half width in blocks,
	height } openings, angle in radians from +Z toward +X.
]]
function Kit:roundWall(cx, cz, radius: number, height: number, roles, gaps, ruin: number?)
	local drops = {}
	for sector = 0, 15 do
		drops[sector] = if ruin and self:chance(ruin) then self:int(1, math.ceil(height * 0.6)) else 0
	end
	self:eachInRing(radius, 1.15, function(x, z)
		local angle = math.atan2(x, z)
		local sector = math.floor((angle + math.pi) / (2 * math.pi) * 16) % 16
		local top = math.max(1, height - drops[sector])
		for y = math.min(0, self:ground(cx + x, cz + z)) - 1, top - 1 do
			local role = roles.body
			if y <= 0 then
				role = roles.base
			elseif y == height - 1 then
				role = roles.trim
			elseif roles.crack and self:chance(0.1) then
				role = roles.crack
			end
			for _, gap in ipairs(gaps or {}) do
				local along = x * math.sin(gap[1]) + z * math.cos(gap[1])
				local across = math.abs(x * math.cos(gap[1]) - z * math.sin(gap[1]))
				if along > 0 and across <= gap[2] and y >= 0 and y < gap[3] then
					role = "air"
				end
			end
			self:set(cx + x, y, cz + z, role)
		end
	end)
end

--[[
	A flight of steps rising from (x, y, z) toward (dx, dz), one block a step
	(a jump), `width` wide to the left of travel, with headroom cut over it.
]]
function Kit:stairs(x, y, z, dx, dz, steps: number, role: string, width: number?, fill: boolean?)
	local sideX, sideZ = -dz, dx
	for step = 0, steps - 1 do
		for across = 0, (width or 1) - 1 do
			local px = x + dx * step + sideX * across
			local pz = z + dz * step + sideZ * across
			self:set(px, y + step, pz, role)
			if fill then
				for py = y, y + step - 1 do
					self:set(px, py, pz, role)
				end
			end
			self:air(px, y + step + 1, pz, px, y + step + 3, pz)
		end
	end
end

-- ---------------------------------------------------------------------------
-- What lives there
-- ---------------------------------------------------------------------------

--[[
	A place a chest may go. "Hoard" is always built (the first one named);
	Landmarks builds some of the "Stash" spots and perhaps the "Cache".
]]
function Kit:chest(x, y, z, tier: string, turn: number?)
	table.insert(self.chests, { x = round(x), y = round(y), z = round(z), tier = tier, turn = turn or 0 })
end

-- A post: "Boss" (one promoted creature) or "Squad" (an ordinary pack).
function Kit:guard(role: string, x, z, y: number?)
	x, z = round(x), round(z)
	table.insert(self.posts, { role = role, x = x, z = z, y = y or self:ground(x, z), pick = self:random(), size = self:random() })
end

-- ---------------------------------------------------------------------------
-- Nothing hangs in the air
-- ---------------------------------------------------------------------------

local AROUND = {}
for dx = -1, 1 do
	for dy = -1, 1 do
		for dz = -1, 1 do
			if dx ~= 0 or dy ~= 0 or dz ~= 0 then
				table.insert(AROUND, dx * SPAN * Y_SPAN + dz * Y_SPAN + dy)
			end
		end
	end
end

--[[
	Ruin is random: a wall's top knocked down under a roof, holes in a dome
	over a broken drum, a ring whose posts fell. Whatever solid piece that
	leaves touching nothing but air (not the ground, not rock, not anything
	that does) is taken away, so no roll of the dice leaves a roof hanging.
	Hanging vines and webs are not solid and are left alone.
]]
function Kit:dropLoose()
	local cells, solid = self.cells, self.solid
	local done = {}
	local visits = 0
	for start, name in pairs(cells) do
		if name ~= AIR and solid[name] and not done[start] then
			done[start] = true
			local members, stack, grounded = { start }, { start }, false
			while #stack > 0 do
				local key = table.remove(stack)
				for _, offset in ipairs(AROUND) do
					local other = key + offset
					local cell = cells[other]
					if cell == nil then
						if not grounded then
							local y = other % Y_SPAN - Y_OFFSET
							local column = other // Y_SPAN
							local x, z = column // SPAN - OFFSET, column % SPAN - OFFSET
							if not self:isOpen(x, y, z) then
								grounded = true
							end
						end
					elseif cell ~= AIR and solid[cell] and not done[other] then
						done[other] = true
						table.insert(members, other)
						table.insert(stack, other)
					end
				end
				visits += 1
				if visits % 2000 == 0 then
					self:breathe()
				end
			end
			if not grounded then
				for _, key in ipairs(members) do
					cells[key] = nil
				end
			end
		end
	end
end

-- ---------------------------------------------------------------------------
-- Getting about
-- ---------------------------------------------------------------------------

-- Walked through once built: open, or a lamp, a fire, water, vines.
function Kit:passable(x: number, y: number, z: number): boolean
	local cell = self.cells[keyOf(x, y, z)]
	if cell == nil then
		return self:isOpen(x, y, z)
	end
	return cell == AIR or not self.solid[cell]
end

function Kit:standable(x: number, y: number, z: number): boolean
	return self:passable(x, y, z) and self:passable(x, y + 1, z) and not self:passable(x, y - 1, z)
end

-- Something the design drew there that nobody walks through.
function Kit:built(x: number, y: number, z: number): boolean
	local cell = self.cells[keyOf(x, y, z)]
	return cell ~= nil and cell ~= AIR and self.solid[cell] == true
end

--[[
	Where a chest or a post really goes: its own spot, unless the design
	drew something solid over it afterwards (a standing stone on a post, a
	crate stack on a chest). Clearing that would leave the rest floating,
	so the nearest spot with room within three blocks is used instead.
]]
local SPOT_RISE = { 0, 1, -1 }
function Kit:freeSpot(x: number, y: number, z: number, taken)
	if not self:built(x, y, z) and not self:built(x, y + 1, z) then
		return x, y, z
	end
	local extent = self.extent
	for reach = 1, 3 do
		for dx = -reach, reach do
			for dz = -reach, reach do
				if math.max(math.abs(dx), math.abs(dz)) == reach then
					local px, pz = x + dx, z + dz
					if math.abs(px) <= extent and math.abs(pz) <= extent then
						for _, dy in ipairs(SPOT_RISE) do
							local py = y + dy
							if not taken[keyOf(px, py, pz)] and self:standable(px, py, pz) then
								return px, py, pz
							end
						end
					end
				end
			end
		end
	end
	return x, y, z
end

--[[
	UNDERGROUND: a way in. A site is planned on a node of a cave, but the
	cave may leave that node sloping down under the new floor (a dead end,
	a tunnel), and `hollow` fills what it finds under the floor, so a room
	could come out sealed. This walks from the middle of the site; if it
	never reaches the natural cave outside what the design drew, it digs a
	stepped passage, three wide and three high, from the nearest place it
	did reach to the nearest open cave floor.
]]
local STEPS = { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } }
local WAY_RISE = 16 -- how far up or down the passage may look for the cave
local WAY_LIMIT = 40000 -- cells walked before giving up
local WAY_OUT = 40 -- cells of open cave walked that count as a way out

function Kit:openWay()
	local extent = self.extent
	local low, high = math.max(self.lowY + 1, -WAY_RISE), math.min(self.highY - 3, WAY_RISE)

	local drawn = {}
	for key in pairs(self.cells) do
		drawn[key // Y_SPAN] = true
	end
	local function columnOf(x, z)
		return (x + OFFSET) * SPAN + (z + OFFSET)
	end

	local seen, queue = {}, {}
	local function push(x, y, z)
		local key = keyOf(x, y, z)
		if not seen[key] then
			seen[key] = true
			table.insert(queue, { x, y, z })
		end
	end
	for x = -3, 3 do
		for z = -3, 3 do
			for y = -1, 3 do
				if self:standable(x, y, z) then
					push(x, y, z)
				end
			end
		end
	end
	if #queue == 0 then
		return
	end

	-- Out into the cave: this many cells walked outside the drawing (one
	-- cramped step past the wall is not a way in).
	local outside = 0
	local head = 1
	while queue[head] do
		local at = queue[head]
		head += 1
		local x, y, z = at[1], at[2], at[3]
		if not drawn[columnOf(x, z)] then
			outside += 1
			if outside >= WAY_OUT then
				return
			end
		end
		if head > WAY_LIMIT then
			return
		end
		if head % 2000 == 0 then
			self:breathe()
		end
		for _, step in ipairs(STEPS) do
			local nx, nz = x + step[1], z + step[2]
			if math.abs(nx) <= extent and math.abs(nz) <= extent then
				if y + 1 <= high and self:passable(x, y + 2, z) and self:standable(nx, y + 1, nz) then
					push(nx, y + 1, nz)
				end
				-- Down a block at most: every step can be walked back, so a
				-- room that only drops onto a cave floor below still gets
				-- its stair.
				if self:standable(nx, y, nz) then
					push(nx, y, nz)
				elseif y - 1 >= low and self:passable(nx, y + 1, nz) and self:standable(nx, y - 1, nz) then
					push(nx, y - 1, nz)
				end
			end
		end
	end

	-- Sealed. The open cave floors outside the drawing: the bottom of each
	-- stretch of cave air at least two high.
	local floor = self.site.floor
	local caves = self.caves
	if not caves then
		return
	end
	-- How far each column is from somewhere reached (columns, not cells).
	local far, ring = {}, {}
	for index = 1, head - 1 do
		local at = queue[index]
		local column = columnOf(at[1], at[3])
		if far[column] == nil then
			far[column] = 0
			table.insert(ring, { at[1], at[3] })
		end
	end
	local distance = 0
	while #ring > 0 do
		distance += 1
		local nextRing = {}
		for _, at in ipairs(ring) do
			for dx = -1, 1 do
				for dz = -1, 1 do
					local x, z = at[1] + dx, at[2] + dz
					if math.abs(x) <= extent and math.abs(z) <= extent then
						local column = columnOf(x, z)
						if far[column] == nil then
							far[column] = distance
							table.insert(nextRing, { x, z })
						end
					end
				end
			end
		end
		ring = nextRing
	end

	local targets = {}
	for x = -extent, extent do
		for z = -extent, extent do
			local column = columnOf(x, z)
			local steps = far[column]
			if steps and steps >= 2 and not drawn[column] then
				local intervals = self.airColumns[column]
				if intervals == nil then
					local wx, wz = self:toWorld(x, z)
					intervals = caves.columnAir(wx, wz) or false
					self.airColumns[column] = intervals
				end
				if intervals then
					for i = 1, #intervals, 2 do
						local y = intervals[i] - floor
						if intervals[i + 1] - intervals[i] >= 2 and y >= low and y <= high then
							table.insert(targets, { x, y, z, steps })
						end
					end
				end
			end
		end
	end
	if #targets == 0 then
		return
	end
	table.sort(targets, function(a, b)
		if a[4] ~= b[4] then
			return a[4] < b[4]
		end
		return a[1] * 1000 + a[3] + a[2] * 0.001 < b[1] * 1000 + b[3] + b[2] * 0.001
	end)

	--[[
		The shortest passage that is a stair, not a shaft: it may climb one
		block a step and no more, so somebody who drops in can climb out.
	]]
	-- Whether the passage's middle line runs into something built (a wall,
	-- a stair): it never digs those, so that line would stay shut.
	local function blocked(a, b)
		local length = math.max(math.abs(b[1] - a[1]), math.abs(b[3] - a[3]), math.abs(b[2] - a[2]), 1)
		for i = 0, length do
			local t = i / length
			local x, z = round(a[1] + (b[1] - a[1]) * t), round(a[3] + (b[3] - a[3]) * t)
			local y = round(a[2] + (b[2] - a[2]) * t)
			if self:built(x, y, z) or self:built(x, y + 1, z) then
				return true
			end
		end
		return false
	end

	local from, best
	local refused = {}
	for _ = 1, 6 do
		local bestScore = math.huge
		from, best = nil, nil
		for index = 1, math.min(#targets, 60) do
			local target = targets[index]
			if not refused[target] then
				for reached = 1, head - 1 do
					local at = queue[reached]
					local steps = math.max(math.abs(at[1] - target[1]), math.abs(at[3] - target[3]))
					local climb = math.abs(at[2] - target[2])
					local score = steps + (if climb > steps then 100 + (climb - steps) * 4 else 0)
					if score < bestScore then
						from, best, bestScore = at, target, score
					end
				end
			end
		end
		self:breathe()
		if not best or not blocked(from, best) then
			break
		end
		-- That stretch of cave, not just that cell: its neighbours would
		-- run into the same wall.
		for _, target in ipairs(targets) do
			if math.max(math.abs(target[1] - best[1]), math.abs(target[3] - best[3])) <= 3 then
				refused[target] = true
			end
		end
		best = nil
	end
	if not best then
		return
	end

	local tx, ty, tz = best[1], best[2], best[3]
	-- Never dig out the floor under something the design stood there, or
	-- under a chest's or a guard's spot.
	local spots = {}
	for _, list in ipairs({ self.chests, self.posts }) do
		for _, spot in ipairs(list) do
			spots[keyOf(spot.x, spot.y, spot.z)] = true
		end
	end
	local function holdsUp(x, y, z)
		local above = self.cells[keyOf(x, y + 1, z)]
		return (above ~= nil and above ~= AIR) or spots[keyOf(x, y + 1, z)] == true
	end

	local sx, sy, sz = from[1], from[2], from[3]
	local length = math.max(math.abs(tx - sx), math.abs(tz - sz), math.abs(ty - sy), 1)
	local fill = if self.palette.Fill then "Fill" else nil
	local fillName = if fill then LandmarkBlocks.nameOf(self.palette.Fill) else false
	for i = 0, length do
		local t = i / length
		local x, z = round(sx + (tx - sx) * t), round(sz + (tz - sz) * t)
		local y = round(sy + (ty - sy) * t)
		for px = x - 1, x + 1 do
			for pz = z - 1, z + 1 do
				if fill
					and self.cells[keyOf(px, y - 1, pz)] == nil
					and self:isOpen(px, y - 1, pz)
					and not spots[keyOf(px, y - 1, pz)]
					and not spots[keyOf(px, y - 2, pz)]
				then
					self:set(px, y - 1, pz, fill)
				end
				-- Rock, and the fill `hollow` packed into the cave (what sealed
				-- the room): never anything else the design built (a passage
				-- once cut the treads out of a mineshaft's stair).
				for py = y, y + 2 do
					local cell = self.cells[keyOf(px, py, pz)]
					local diggable = if cell == nil then not self:isOpen(px, py, pz) else cell == fillName
					if diggable and not holdsUp(px, py, pz) then
						self:set(px, py, pz, "air")
					end
				end
			end
		end
	end
end

-- ---------------------------------------------------------------------------
-- Finishing
-- ---------------------------------------------------------------------------

function Kit:chooseChests()
	local layer = self.site.layer
	local hoard, stashes, cache = nil, {}, {}
	for _, chest in ipairs(self.chests) do
		if chest.tier == "Hoard" then
			hoard = hoard or chest
		elseif chest.tier == "Stash" then
			table.insert(stashes, chest)
		else
			table.insert(cache, chest)
		end
	end

	local chosen = {}
	if hoard then
		table.insert(chosen, hoard)
	end
	if #stashes > 0 and layer.stashes then
		local shuffled = self:shuffled(stashes)
		for i = 1, math.min(#shuffled, self:int(layer.stashes.min, layer.stashes.max)) do
			table.insert(chosen, shuffled[i])
		end
	end
	if #cache > 0 and self:chance(layer.cacheChance or 1) then
		table.insert(chosen, self:pick(cache))
	end
	return chosen
end

function Kit:choosePosts()
	return table.clone(self.posts)
end

--[[
	The layout Landmarks keeps:

	  chunks   chunk key -> sorted packed operations (see Landmarks OPERATIONS)
	  names    the block names those index
	  chests   in world blocks
	  posts    in world blocks
]]
function Kit:finish(chunkKey, encode, slice)
	local site = self.site
	local floor = site.floor

	self:dropLoose()
	if self.cave then
		self:openWay()
	end

	local chests = self:chooseChests()
	local posts = self:choosePosts()
	local taken = {}
	for _, spot in ipairs(chests) do
		spot.x, spot.y, spot.z = self:freeSpot(spot.x, spot.y, spot.z, taken)
		taken[keyOf(spot.x, spot.y, spot.z)] = true
	end
	for _, spot in ipairs(posts) do
		spot.x, spot.y, spot.z = self:freeSpot(spot.x, spot.y, spot.z, taken)
		taken[keyOf(spot.x, spot.y, spot.z)] = true
	end
	for _, chest in ipairs(chests) do
		self:set(chest.x, chest.y, chest.z, "air")
		self:set(chest.x, chest.y + 1, chest.z, "air")
	end
	for _, post in ipairs(posts) do
		for y = post.y, post.y + 1 do
			self:set(post.x, y, post.z, "air")
		end
	end

	local names, nameIndex = {}, {}
	local buckets = {}
	local operations = 0

	local function emit(x, worldY, z, name)
		if worldY < MIN_Y or worldY > MAX_Y then
			return
		end
		local wx, wz = self:toWorld(x, z)
		local cx, cz = wx // CHUNK_SIZE, wz // CHUNK_SIZE
		local index = 0
		if name then
			index = nameIndex[name]
			if not index then
				table.insert(names, name)
				index = #names
				nameIndex[name] = index
			end
		end
		local key = chunkKey(cx, cz)
		local bucket = buckets[key]
		if not bucket then
			bucket = {}
			buckets[key] = bucket
		end
		table.insert(bucket, encode((wx - cx * CHUNK_SIZE) * CHUNK_SIZE + (wz - cz * CHUNK_SIZE) + 1, worldY, index))
		operations += 1
	end

	-- The levelling, wherever the design drew nothing over it.
	local cells = self.cells
	local visited = 0
	if #self.pads > 0 then
		for x = -self.extent, self.extent do
			for z = -self.extent, self.extent do
				if self:padDistance(x, z) < self:skirtRoom() + 0.5 + self.wander then
					local column = self:naturalAt(x, z)
					local height, top, under, water = column[1], column[2], column[3], column[4]
					local target = self:levelled(x, z)
					if target < height and water <= height then
						for worldY = height - 1, target, -1 do
							if cells[keyOf(x, worldY - floor, z)] == nil then
								emit(x, worldY, z, nil)
							end
						end
						if cells[keyOf(x, target - 1 - floor, z)] == nil then
							emit(x, target - 1, z, top)
						end
					elseif target > height then
						for worldY = height, target - 1 do
							if cells[keyOf(x, worldY - floor, z)] == nil then
								emit(x, worldY, z, if worldY == target - 1 then top else under)
							end
						end
					end
				end
				visited += 1
				-- Each column may read the ground for the first time (a few
				-- dozen microseconds cold): 150 between slices measured 15 ms.
				if slice and visited % 40 == 0 then
					slice()
				end
			end
		end
	end

	local cave = self.cave
	for key, name in pairs(cells) do
		local y = key % Y_SPAN - Y_OFFSET
		local column = key // Y_SPAN
		local x, z = column // SPAN - OFFSET, column % SPAN - OFFSET
		local worldY = y + floor
		if name then
			emit(x, worldY, z, name)
		elseif cave then
			-- Under the ground the cover keeps water out; what a cave
			-- already opened is not an operation.
			if not self:naturalAir(x, y, z) then
				emit(x, worldY, z, nil)
			end
		else
			-- Clearing what is already open is not an operation, and never
			-- dig a hole under standing water.
			local natural = self:naturalAt(x, z)
			if worldY < natural[1] and natural[4] <= natural[1] then
				emit(x, worldY, z, nil)
			end
		end
		visited += 1
		if slice and visited % 250 == 0 then
			slice()
		end
	end

	for _, bucket in pairs(buckets) do
		table.sort(bucket)
		if slice then
			slice()
		end
	end

	local worldChests, worldPosts = {}, {}
	for index, chest in ipairs(chests) do
		local wx, wz = self:toWorld(chest.x, chest.z)
		table.insert(worldChests, {
			id = string.format("%s/%d", site.id, index),
			x = wx,
			y = chest.y + floor,
			z = wz,
			tier = chest.tier,
			turn = self:toWorldTurn(chest.turn),
		})
	end
	for index, post in ipairs(posts) do
		local wx, wz = self:toWorld(post.x, post.z)
		table.insert(worldPosts, {
			id = string.format("%s/%d", site.id, index),
			role = post.role,
			x = wx,
			y = post.y + floor,
			z = wz,
			pick = post.pick,
			size = post.size,
		})
	end

	return {
		chunks = buckets,
		names = names,
		chests = worldChests,
		posts = worldPosts,
		operations = operations,
	}
end

return Kit
