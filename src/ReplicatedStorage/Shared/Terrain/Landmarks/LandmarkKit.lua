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
	self.cells = {} -- key -> block name, or AIR
	self.natural = {} -- column key -> { height, top, under, water }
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

-- The levelled height of a column, in world blocks (first open block).
function Kit:levelled(x: number, z: number): number
	local natural = self:naturalAt(x, z)[1]
	local floor = self.site.floor
	local distance = self:skirtDistance(x, z)
	if distance <= 0.5 then
		return floor
	elseif distance >= self.skirt + 0.5 then
		return natural
	end
	local t = (distance - 0.5) / self.skirt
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

	local chests = self:chooseChests()
	local posts = self:choosePosts()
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
				if self:padDistance(x, z) < self.skirt + 0.5 + self.wander then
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
				if slice and visited % 150 == 0 then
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
		if slice and visited % 1000 == 0 then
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
