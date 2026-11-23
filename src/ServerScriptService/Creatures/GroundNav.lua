--[[
	GroundNav

	How a walking creature gets across the block grid. Every ordinary walker
	moves through here (CreatureKit.slide, CreatureBrain), so climbing,
	dropping, walls and detours behave the same for all of them.

	  GroundNav.walk(entry, dirX, dirZ, distance, look?, opts?) -> status, climbable?
	      One step along the ground. Steps of one block are eased up (or down)
	      without stopping; a wall slides it along the wall; a drop deeper than
	      it will take stops it at the edge; a deeper one it will take is a
	      fall (the hop movement's airborne state lands it). Turning is
	      limited to the body's turn rate. Status: "moved", "fall", "blocked",
	      "ledge", "air". `climbable` (blocks) is how high a wall it ran into
	      is, when it could jump it.
	  GroundNav.seek(entry, goal, speed, dt, now, opts?) -> status
	      Walks toward a point: direct when it can, jumping walls it can
	      climb, round the rest on a path (local A* over the blocks). Status:
	      "moving", "arrived", "crouch", "jump", "air", "blocked", "unreachable".
	  GroundNav.hold(entry, look?, dt, now)       stand, turning toward `look`
	  GroundNav.jump(entry, dirX, dirZ, rise)     a real jump onto a ledge
	  GroundNav.hopPlan(entry, position, dirX, dirZ, reach, power)
	      For the slime state machine: a hop direction that is not into a
	      wall, and the power that clears what is in the way.
	  GroundNav.floorAt(x, z, feetY, up, down) -> y?   where a body would stand
	  GroundNav.canSee(from, to) -> boolean        a clear line through the blocks
	  GroundNav.setCrowd(list)                     EnemyService's per-tick snapshot
	  GroundNav.unreachable(entry, now) -> boolean the last path fell short
	  GroundNav.reset(entry)                       after it was thrown about

	BODIES. A creature is a column of `room` blocks over its feet with a
	leading edge `reach` studs ahead of its centre, measured once from its
	model (entry.nav). How high it jumps (`climb`), how far it will step down
	calmly (`drop`) and how fast it turns (`turn`) are its temperament
	(Creatures.Temperaments).

	COST. Everything is asked of the voxel data (TerrainManager:IsObstacleAt),
	a few lookups per step. Paths are rare (only when the straight line is
	blocked), capped at MAX_EXPAND nodes, and share a budget of about ten a
	second across every creature; a creature waiting for budget keeps walking
	straight. Nothing here allocates per block.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local TerrainConfig = require(Shared:WaitForChild("Terrain"):WaitForChild("TerrainConfig"))
local Profiler = require(Shared:WaitForChild("Debug"):WaitForChild("Profiler"))
local TerrainManager = require(ServerScriptService:WaitForChild("TerrainManager"))

local CreatureKit = require(script.Parent.CreatureKit)
local Temperaments = require(script.Parent.Temperaments)

local STUD = TerrainConfig.StudSize
local INV = 1 / STUD
local TICK = 1 / 30

local floor = math.floor
local sqrt = math.sqrt
local abs = math.abs
local IsObstacleAt = TerrainManager.IsObstacleAt
local place = CreatureKit.place

local GroundNav = {}

local EMPTY = {}

local function solid(bx: number, by: number, bz: number): boolean
	return IsObstacleAt(TerrainManager, bx, by, bz)
end

-- ---------------------------------------------------------------------------
-- Bodies
-- ---------------------------------------------------------------------------

local function bodyOf(entry)
	local nav = entry.nav
	if nav then
		return nav
	end
	local mind = entry.mind or Temperaments.of(entry.name, entry.def)
	local radius = entry.bodyRadius or 1
	local big = radius > 3 or entry.height > 9
	nav = {
		-- A little short of the whole radius: the bounding box includes
		-- weapons and tails, and a creature should still fit a gap its body
		-- fits.
		reach = math.clamp(radius * 0.55, 0.45, 2.4),
		room = math.clamp(math.ceil((entry.height - 0.4) * INV), 1, 4),
		climb = mind.climb or 2,
		drop = mind.drop or 3,
		turn = mind.turn or (if big then 4.5 elseif radius < 1.2 then 11 else 7.5),
		gravity = entry.def.gravity or 120,

		pathIndex = 0,
		pathAt = -math.huge,
		nextPathAt = 0,
		lookAheadAt = 0,
		progressAt = 0,
		stuck = 0,
		unreachableUntil = 0,
		walkedAt = 0,
	}
	entry.nav = nav
	return nav
end
GroundNav.body = bodyOf

--[[
	The floor a body whose feet are in cell `f` reaches in column (bx, bz),
	as the cell its feet would be in, or nil and why:
	  1  a wall (nothing open within `up` blocks), or no room over the step
	  2  open, but no floor within `down` blocks: a drop
	  3  open at the feet, but rock where its body would be (an overhang)
]]
local function columnFloor(bx: number, bz: number, f: number, up: number, down: number, room: number): (number?, number)
	if solid(bx, f, bz) then
		for k = 1, up do
			local g = f + k
			if not solid(bx, g, bz) then
				for r = 1, room - 1 do
					if solid(bx, g + r, bz) then
						return nil, 1
					end
				end
				return g, 0
			end
		end
		return nil, 1
	end
	for r = 1, room - 1 do
		if solid(bx, f + r, bz) then
			return nil, 3
		end
	end
	for k = 1, down do
		if solid(bx, f - k, bz) then
			return f - k + 1, 0
		end
	end
	return nil, 2
end

-- Open cells over the feet in a column, up to `room`.
local function freeAbove(bx: number, f: number, bz: number, room: number): number
	for r = 1, room - 1 do
		if solid(bx, f + r, bz) then
			return r
		end
	end
	return room
end

--[[
	How many blocks up the top of a wall in column (lbx, lbz) is, when a
	jump of at most `limit` blocks could land on it with room to stand and
	there is room over the jumper's own head (column cbx, cbz) to rise into.
]]
local function climbHeight(lbx, lbz, f, limit, room, cbx, cbz): number?
	for k = 1, limit do
		local g = f + k
		if not solid(lbx, g, lbz) then
			for r = 1, room - 1 do
				if solid(lbx, g + r, lbz) then
					return nil
				end
			end
			for r = f + room, g + room - 1 do
				if solid(cbx, r, cbz) then
					return nil
				end
			end
			return k
		end
	end
	return nil
end

function GroundNav.floorAt(x: number, z: number, feetY: number, up: number?, down: number?): number?
	local g = columnFloor(floor(x * INV), floor(z * INV), floor(feetY * INV + 0.001), up or 2, down or 4, 1)
	return g and g * STUD
end

-- A clear line through the blocks (2-stud stride; a block is 4).
function GroundNav.canSee(from: Vector3, to: Vector3): boolean
	local delta = to - from
	local length = delta.Magnitude
	if length < 1 then
		return true
	end
	local step = delta * (2 / length)
	local point = from
	for _ = 1, floor(length / 2) do
		point += step
		if solid(floor(point.X * INV), floor(point.Y * INV), floor(point.Z * INV)) then
			return false
		end
	end
	return true
end

-- ---------------------------------------------------------------------------
-- Crowds
-- ---------------------------------------------------------------------------

local crowd = nil

-- EnemyService hands over its per-tick snapshot ({ entry, position }).
function GroundNav.setCrowd(list)
	crowd = list
end

-- A flat push away from bodies overlapping this one, capped at 1.
local function crowdPush(entry, x: number, y: number, z: number): (number, number)
	if not crowd then
		return 0, 0
	end
	local px, pz = 0, 0
	local mine = entry.bodyRadius or 1
	for i = 1, #crowd do
		local other = crowd[i]
		local oe = other.entry
		if oe ~= entry then
			local p = other.position
			local ox, oz = x - p.X, z - p.Z
			local reach = (mine + (oe.bodyRadius or 1)) * 0.7 + 0.4
			if ox > -reach and ox < reach and oz > -reach and oz < reach and abs(y - p.Y) < 6 then
				local d2 = ox * ox + oz * oz
				if d2 < reach * reach then
					local d = sqrt(d2)
					local w = (reach - d) / reach
					if d > 1e-3 then
						px += ox / d * w
						pz += oz / d * w
					else
						local a = math.random() * math.pi * 2
						px += math.cos(a) * w
						pz += math.sin(a) * w
					end
				end
			end
		end
	end
	local m = sqrt(px * px + pz * pz)
	if m > 1 then
		px, pz = px / m, pz / m
	end
	return px, pz
end

-- ---------------------------------------------------------------------------
-- Turning
-- ---------------------------------------------------------------------------

--[[
	The facing after turning from the current one toward `want` by at most
	`maxAngle` radians. Positive yaw turns -Z toward -X, as CFrame.Angles.
]]
local function turned(entry, wx: number, wz: number, maxAngle: number): Vector3?
	local wl = sqrt(wx * wx + wz * wz)
	if wl < 1e-3 then
		return nil
	end
	wx, wz = wx / wl, wz / wl
	local have = entry.facing
	if not have then
		return Vector3.new(wx, 0, wz)
	end
	local hx, hz = have.X, have.Z
	local hl = sqrt(hx * hx + hz * hz)
	if hl < 1e-3 then
		return Vector3.new(wx, 0, wz)
	end
	hx, hz = hx / hl, hz / hl
	local angle = math.atan2(hz * wx - hx * wz, hx * wx + hz * wz)
	if abs(angle) <= maxAngle then
		return Vector3.new(wx, 0, wz)
	end
	local a = if angle > 0 then maxAngle else -maxAngle
	local c, s = math.cos(a), math.sin(a)
	return Vector3.new(hx * c + hz * s, 0, -hx * s + hz * c)
end

-- ---------------------------------------------------------------------------
-- Walking
-- ---------------------------------------------------------------------------

--[[
	Where a step of `len` studs along (dx, dz) takes a body standing in cell
	`f`, tested at its leading edge and its centre:
	  "ok", nx, nz, g      flat, or down one block
	  "step", nx, nz, g    up one block
	  "fall", nx, nz, g    down more than a block (within maxDown)
	  "wall", climbable?   rock in the way (climbable blocks when it could jump it)
	  "ledge"              a drop deeper than maxDown
]]
local function tryMove(nav, x, z, f, dx, dz, len, room, maxDown)
	local nx, nz = x + dx * len, z + dz * len
	local reach = nav.reach
	local cbx, cbz = floor(x * INV), floor(z * INV)
	local lbx, lbz = floor((nx + dx * reach) * INV), floor((nz + dz * reach) * INV)

	local lead, code = columnFloor(lbx, lbz, f, 1, maxDown, room)
	if not lead then
		if code == 2 then
			return "ledge"
		end
		return "wall", climbHeight(lbx, lbz, f, nav.climb, room, cbx, cbz)
	end
	if lead > f and solid(cbx, f + room, cbz) then
		return "wall", nil
	end

	local nbx, nbz = floor(nx * INV), floor(nz * INV)
	local centre, ccode = columnFloor(nbx, nbz, f, 1, maxDown, room)
	if not centre then
		if ccode == 2 then
			return "ledge"
		end
		return "wall", nil
	end
	-- It rests on the highest floor under its footprint: half over a ledge
	-- it is still on the ledge, until its centre has gone over too.
	local support = if lead > centre then lead else centre
	if support > f then
		if solid(cbx, f + room, cbz) then
			return "wall", nil
		end
		return "step", nx, nz, support
	end
	if support < f - 1 then
		return "fall", nx, nz, support
	end
	return "ok", nx, nz, support
end

local function startEase(nav, fromY: number, toY: number, now: number, seconds: number)
	nav.climbFrom, nav.climbTo, nav.climbAt, nav.climbFor = fromY, toY, now, seconds
end

-- The feet height this tick (an eased step in progress, or the pivot's),
-- and the level walls are tested at.
local function feetNow(entry, nav, now: number): (number, number)
	local feetY = entry.model:GetPivot().Position.Y - entry.feetOffset
	if now - nav.walkedAt > 0.25 then
		-- Something else moved it since (a trait's dash, a knockback): an
		-- old ease would drag it back.
		nav.climbTo = nil
	end
	nav.walkedAt = now
	local climbTo = nav.climbTo
	if not climbTo then
		return feetY, feetY
	end
	local t = (now - nav.climbAt) / nav.climbFor
	if t >= 1 then
		nav.climbTo = nil
		return climbTo, climbTo
	end
	t = t * t * (3 - 2 * t)
	return nav.climbFrom + (climbTo - nav.climbFrom) * t, climbTo
end

--[[
	opts:
	  maxDrop   blocks it will step or fall down (default its calm `drop`)
	  speed     horizontal speed carried into a fall (default distance / tick)
	  dt        for the turn rate (default one tick)
	  turnScale multiplies the turn rate
	  tilt      cosmetic lean, as CreatureKit.place
	  noSlide   a wall stops it rather than sliding it along (charges)
	  jumps     false: never report a wall as climbable
	  strafe    moving sideways on purpose: no slow-down for facing away
]]
function GroundNav.walk(entry, dirX: number, dirZ: number, distance: number, look: Vector3?, opts)
	opts = opts or EMPTY
	if entry.state ~= "Grounded" then
		return "air"
	end
	local nav = bodyOf(entry)
	local now = os.clock()
	local pivot = entry.model:GetPivot().Position
	local x, z = pivot.X, pivot.Z
	local y, levelY = feetNow(entry, nav, now)
	local f = floor(levelY * INV + 0.001)
	local cbx, cbz = floor(x * INV), floor(z * INV)
	-- Squeezed somewhere lower than it is tall (a bad spawn, a block placed
	-- over it): it may move about at that height rather than be stuck.
	local room = math.min(nav.room, freeAbove(cbx, f, cbz, nav.room))
	local maxDown = opts.maxDrop or nav.drop
	local dt = opts.dt or TICK

	local wantX, wantZ = dirX, dirZ
	if look then
		wantX, wantZ = look.X, look.Z
	end
	local facing = turned(entry, wantX, wantZ, nav.turn * (opts.turnScale or 1) * dt)

	-- Walking somewhere it is not facing is slower: it turns into it.
	local len = distance
	if not look and not opts.strafe and entry.facing then
		local fx, fz = entry.facing.X, entry.facing.Z
		local fl = sqrt(fx * fx + fz * fz)
		if fl > 1e-3 then
			local dot = (fx * dirX + fz * dirZ) / fl
			len *= math.clamp(0.3 + 0.7 * dot, 0.3, 1)
		end
	end

	if len < 1e-4 then
		place(entry, Vector3.new(x, y, z), facing, opts.tilt)
		return "moved"
	end

	local status, a, b, g = tryMove(nav, x, z, f, dirX, dirZ, len, room, maxDown)
	local climbable = nil

	if status == "wall" or status == "ledge" then
		climbable = if status == "wall" then a else nil
		local jumpable = climbable and opts.jumps ~= false
		if not jumpable and not opts.noSlide then
			-- Along the wall: the larger component first.
			local ax, az = abs(dirX), abs(dirZ)
			local first, second = (ax >= az), (ax < az)
			for pass = 1, 2 do
				local alongX = if pass == 1 then first else second
				local sx = if alongX then (if dirX >= 0 then 1 else -1) else 0
				local sz = if alongX then 0 else (if dirZ >= 0 then 1 else -1)
				local share = if alongX then ax else az
				if share > 0.15 then
					local s2, a2, b2, g2 = tryMove(nav, x, z, f, sx, sz, len * share, room, maxDown)
					if s2 == "ok" or s2 == "step" or s2 == "fall" then
						status, a, b, g = s2, a2, b2, g2
						break
					end
				end
			end
		end
		if status == "wall" or status == "ledge" then
			place(entry, Vector3.new(x, y, z), facing, opts.tilt)
			return (if status == "ledge" then "ledge" else "blocked"), if opts.jumps == false then nil else climbable
		end
	end

	local nx, nz = a, b
	local floorY = g * STUD
	if status == "step" then
		-- Up one block, eased while it keeps walking: a stride up, not a hop.
		startEase(nav, y, floorY, now, math.clamp((floorY - y) / 26, 0.12, 0.28))
	elseif status == "fall" then
		nav.climbTo = nil
		nav.jumpedAt = now
		local speed = opts.speed or (distance / TICK)
		entry.velocity = Vector3.new(dirX * speed * 0.8, 0, dirZ * speed * 0.8)
		entry.state = "Airborne"
		entry.lunging = false
		entry.landingAt = nil
		place(entry, Vector3.new(nx, y, nz), facing, opts.tilt)
		return "fall"
	elseif not nav.climbTo and abs(floorY - y) > 0.01 then
		if floorY < y - 0.6 then
			startEase(nav, y, floorY, now, math.clamp((y - floorY) / 34, 0.08, 0.2))
		else
			y = floorY
		end
	end

	place(entry, Vector3.new(nx, y, nz), facing, opts.tilt)
	entry.groundY = floorY
	return "moved"
end

--[[
	Stands still, turning toward `look`, and notices the floor going: dug
	out from under it, it steps or falls down.
]]
function GroundNav.hold(entry, look: Vector3?, dt: number, now: number, tilt: CFrame?)
	if entry.state ~= "Grounded" then
		return
	end
	local nav = bodyOf(entry)
	local pivot = entry.model:GetPivot().Position
	local y, levelY = feetNow(entry, nav, now)
	local facing = if look then turned(entry, look.X, look.Z, nav.turn * (dt or TICK)) else nil

	if not nav.climbTo and now >= (nav.supportAt or 0) then
		nav.supportAt = now + 0.25
		local f = floor(levelY * INV + 0.001)
		local g = columnFloor(floor(pivot.X * INV), floor(pivot.Z * INV), f, 1, 64, 1)
		-- The edge it faces may be what it stands on (see tryMove).
		local fc = entry.facing
		if fc and (not g or g < f) then
			local lx, lz = pivot.X + fc.X * nav.reach, pivot.Z + fc.Z * nav.reach
			local lg = columnFloor(floor(lx * INV), floor(lz * INV), f, 0, 1, 1)
			if lg and (not g or lg > g) then
				g = lg
			end
		end
		if not g or g < f - 1 then
			entry.velocity = Vector3.zero
			entry.state = "Airborne"
			entry.lunging = false
			nav.jumpedAt = now
			return
		elseif g ~= f then
			startEase(nav, y, g * STUD, now, 0.15)
		end
	end

	-- Standing quite still, facing the same way: nothing to move. Most idle
	-- creatures spend most ticks here, and a PivotTo is the costly part.
	local have = entry.facing
	if not tilt and not nav.climbTo and abs(y - (pivot.Y - entry.feetOffset)) < 1e-3
		and (not facing or (have and abs(facing.X - have.X) < 1e-4 and abs(facing.Z - have.Z) < 1e-4))
	then
		return
	end
	place(entry, Vector3.new(pivot.X, y, pivot.Z), facing, tilt)
end

-- ---------------------------------------------------------------------------
-- Jumping
-- ---------------------------------------------------------------------------

--[[
	A jump onto a ledge `rise` studs above its feet, toward (dirX, dirZ).
	Solved, not picked: high enough to clear the top with a margin, and
	forward fast enough to come down a body's length past the edge in the
	time between clearing the top and landing. The airborne state
	(EnemyService.stepHop) flies it and lands it; a body still rising
	against the face keeps its forward speed and goes over once clear.
]]
function GroundNav.jump(entry, dirX: number, dirZ: number, rise: number)
	local nav = bodyOf(entry)
	local g = nav.gravity
	local power = sqrt(2 * g * (rise + 1.4))
	local clear = math.max(power * power - 2 * g * (rise + 0.15), 0)
	local land = math.max(power * power - 2 * g * rise, 0)
	local t1 = (power - sqrt(clear)) / g
	local t2 = (power + sqrt(land)) / g
	local forward = math.clamp((nav.reach + 1.6) / math.max(t2 - t1, 0.15), 3, 24)

	nav.climbTo = nil
	nav.crouchUntil = nil
	nav.jumpedAt = os.clock()
	entry.velocity = Vector3.new(dirX * forward, power, dirZ * forward)
	entry.state = "Airborne"
	entry.lunging = false
	entry.facing = Vector3.new(dirX, 0, dirZ)
	entry.landingAt = entry.model:GetPivot().Position + Vector3.new(dirX, 0, dirZ) * forward * t2
	Profiler.count("Enemy.climbJump")
end

-- Forget eases, crouches and paths: it was thrown, grabbed or put down.
function GroundNav.reset(entry)
	local nav = entry.nav
	if nav then
		nav.climbTo = nil
		nav.crouchUntil = nil
		nav.path = nil
		nav.jumpedAt = os.clock()
	end
end

-- Down from a jump or a fall: any ease is stale, the path still good.
function GroundNav.landed(entry)
	local nav = entry.nav
	if nav then
		nav.climbTo = nil
		nav.crouchUntil = nil
		nav.jumpedAt = os.clock()
	end
end

-- When it last left the ground on its own or was thrown (nil: never).
function GroundNav.airborneAt(entry): number?
	local nav = entry.nav
	return nav and nav.jumpedAt
end

--[[
	For hoppers. The highest floor (blocks over its feet) along a hop of
	`dist` studs in (dx, dz), or nil when something too high is in the way.
]]
local function hopRise(nav, position: Vector3, f: number, dx, dz, dist): number?
	local top = 0
	local s = 1.5
	local last = dist + nav.reach
	while s <= last do
		local bx, bz = floor((position.X + dx * s) * INV), floor((position.Z + dz * s) * INV)
		local g, code = columnFloor(bx, bz, f, nav.climb, 10, nav.room)
		if not g then
			if code ~= 2 then
				return nil
			end
		elseif g - f > top then
			top = g - f
		end
		s += 2
	end
	return top
end

function GroundNav.hopPlan(entry, position: Vector3, dirX: number, dirZ: number, reach: number, power: number)
	local nav = bodyOf(entry)
	local feetY = position.Y - entry.feetOffset
	local f = floor(feetY * INV + 0.001)
	local rise = hopRise(nav, position, f, dirX, dirZ, reach)

	if rise == nil then
		-- Into a wall: the nearest way round, starting on its own side.
		local side = entry.hopSide or 1
		for _, angle in ipairs({ 0.6, -0.6, 1.2, -1.2, 1.9, -1.9 }) do
			local a = angle * side
			local c, s = math.cos(a), math.sin(a)
			local rx, rz = dirX * c + dirZ * s, -dirX * s + dirZ * c
			local short = math.min(reach, 8)
			local r = hopRise(nav, position, f, rx, rz, short)
			if r ~= nil then
				dirX, dirZ, reach, rise = rx, rz, short, r
				if angle < 0 then
					entry.hopSide = -side
				end
				break
			end
		end
	end

	if rise and rise > 0 then
		local need = sqrt(2 * nav.gravity * (f * STUD + rise * STUD - feetY + 1.4))
		if need > power then
			power = need
		end
	end
	return dirX, dirZ, reach, power
end

-- ---------------------------------------------------------------------------
-- Paths
-- ---------------------------------------------------------------------------

--[[
	A* over block columns in a window of (2R+1)^2 around the start. A node is
	a column and the floor level it was reached at; moves go to the 8
	neighbours, up as far as the body can jump (with room overhead), down as
	far as it will drop, diagonals only where both sides are open. The
	arrays are reused between searches (stamped, never cleared).
]]
local R = 16
local W = R * 2 + 1
local CELLS = W * W
local MAX_EXPAND = 260

local stampOf = table.create(CELLS, 0)
local closedOf = table.create(CELLS, 0)
local gOf = table.create(CELLS, 0)
local fKey = table.create(CELLS, 0)
local levelOf = table.create(CELLS, 0)
local parentOf = table.create(CELLS, 0)
local heap = table.create(CELLS, 0)
local heapSize = 0
local searchStamp = 0

local DIR_X = { 1, -1, 0, 0, 1, 1, -1, -1 }
local DIR_Z = { 0, 0, 1, -1, 1, -1, 1, -1 }

local function heapPush(idx: number)
	heapSize += 1
	local i = heapSize
	local key = fKey[idx]
	while i > 1 do
		local p = i // 2
		local up = heap[p]
		if fKey[up] <= key then
			break
		end
		heap[i] = up
		i = p
	end
	heap[i] = idx
end

local function heapPop(): number
	local top = heap[1]
	local last = heap[heapSize]
	heapSize -= 1
	local n = heapSize
	if n > 0 then
		local key = fKey[last]
		local i = 1
		while true do
			local c = i * 2
			if c > n then
				break
			end
			if c < n and fKey[heap[c + 1]] < fKey[heap[c]] then
				c += 1
			end
			if fKey[heap[c]] >= key then
				break
			end
			heap[i] = heap[c]
			i = c
		end
		heap[i] = last
	end
	return top
end

local function octile(dx: number, dz: number): number
	dx, dz = abs(dx), abs(dz)
	return if dx > dz then dx + 0.4142 * dz else dz + 0.4142 * dx
end

local function search(nav, from: Vector3, goal: Vector3, drop: number)
	Profiler.enter("Enemy.path")
	searchStamp += 1
	local stamp = searchStamp
	heapSize = 0

	local sx, sz = floor(from.X * INV), floor(from.Z * INV)
	local sf = floor(from.Y * INV + 0.001)
	local tx = math.clamp(floor(goal.X * INV) - sx, -R, R)
	local tz = math.clamp(floor(goal.Z * INV) - sz, -R, R)
	local gf = floor(goal.Y * INV + 0.001)
	local room, climb = nav.room, nav.climb

	local start = R * W + R + 1
	stampOf[start] = stamp
	gOf[start] = 0
	levelOf[start] = sf
	parentOf[start] = 0
	fKey[start] = octile(tx, tz)
	heapPush(start)

	local best, bestH = start, fKey[start]
	local found = nil
	local expanded = 0

	while heapSize > 0 and expanded < MAX_EXPAND do
		local cur = heapPop()
		if closedOf[cur] ~= stamp then
			closedOf[cur] = stamp
			expanded += 1
			local ci = (cur - 1) // W - R
			local cj = (cur - 1) % W - R
			local cl = levelOf[cur]
			local hx, hz = tx - ci, tz - cj
			local h = octile(hx, hz) + abs(cl - gf) * 0.5
			if h < bestH then
				best, bestH = cur, h
			end
			if abs(hx) <= 1 and abs(hz) <= 1 and abs(cl - gf) <= 1 then
				found = cur
				break
			end

			local bx, bz = sx + ci, sz + cj
			for d = 1, 8 do
				local ni, nj = ci + DIR_X[d], cj + DIR_Z[d]
				if ni >= -R and ni <= R and nj >= -R and nj <= R then
					local nidx = (ni + R) * W + (nj + R) + 1
					if closedOf[nidx] ~= stamp then
						local nbx, nbz = bx + DIR_X[d], bz + DIR_Z[d]
						local nl = columnFloor(nbx, nbz, cl, climb, drop, room)
						local ok = nl ~= nil
						if ok and nl > cl then
							-- Room over its own column to rise into.
							for r = cl + room, nl + room - 1 do
								if solid(bx, r, bz) then
									ok = false
									break
								end
							end
						end
						if ok and d > 4 then
							ok = abs(nl - cl) <= 1
							if ok then
								local a = columnFloor(nbx, bz, cl, 1, 1, room)
								local b = columnFloor(bx, nbz, cl, 1, 1, room)
								ok = a ~= nil and b ~= nil
							end
						end
						if ok then
							local up = nl - cl
							local cost = (if d > 4 then 1.4142 else 1)
								+ (if up > 1 then up * 1.3 elseif up == 1 then 0.4 elseif up < 0 then -up * 0.25 else 0)
							local gNew = gOf[cur] + cost
							if stampOf[nidx] ~= stamp or gNew < gOf[nidx] then
								stampOf[nidx] = stamp
								gOf[nidx] = gNew
								levelOf[nidx] = nl
								parentOf[nidx] = cur
								fKey[nidx] = gNew + octile(tx - ni, tz - nj) * 1.05
								heapPush(nidx)
							end
						end
					end
				end
			end
		end
	end

	local finish = found or best
	local points = nil
	if finish ~= start then
		-- Back to front, then reversed; only the corners and level changes.
		local cells = {}
		local node = finish
		while node ~= 0 and node ~= start do
			table.insert(cells, node)
			node = parentOf[node]
		end
		points = {}
		local lastLevel = sf
		local prevI, prevJ = 0, 0
		for i = #cells, 1, -1 do
			local idx = cells[i]
			local ci = (idx - 1) // W - R
			local cj = (idx - 1) % W - R
			local level = levelOf[idx]
			local ddx, ddz = ci - prevI, cj - prevJ
			local nextIdx = cells[i - 1]
			local keep = i == 1 or level ~= lastLevel
			if not keep and nextIdx then
				local ni = (nextIdx - 1) // W - R
				local nj = (nextIdx - 1) % W - R
				keep = (ni - ci) ~= ddx or (nj - cj) ~= ddz or levelOf[nextIdx] ~= level
			end
			if keep then
				table.insert(points, Vector3.new((sx + ci + 0.5) * STUD, level * STUD, (sz + cj + 0.5) * STUD))
			end
			lastLevel = level
			prevI, prevJ = ci, cj
		end
	end

	Profiler.leave("Enemy.path")
	Profiler.count("Enemy.pathSearch")
	return points, found == nil
end

-- Shared across every creature: about ten searches a second, three banked.
local budget, budgetAt = 3, 0

local function takeBudget(now: number): boolean
	budget = math.min(3, budget + (now - budgetAt) * 10)
	budgetAt = now
	if budget >= 1 then
		budget -= 1
		return true
	end
	return false
end

local function requestPath(nav, feet: Vector3, goal: Vector3, now: number, drop: number)
	if now < nav.nextPathAt or not takeBudget(now) then
		return
	end
	nav.nextPathAt = now + 1.2
	local points, partial = search(nav, feet, goal, drop)
	if points and #points > 0 then
		nav.path, nav.pathIndex, nav.pathGoal, nav.pathAt = points, 1, goal, now
		if partial then
			nav.unreachableUntil = now + 2.5
		end
	else
		nav.path = nil
		nav.unreachableUntil = now + 2.5
	end
end

function GroundNav.unreachable(entry, now: number): boolean
	local nav = entry.nav
	return nav ~= nil and now < nav.unreachableUntil
end

-- ---------------------------------------------------------------------------
-- Seeking
-- ---------------------------------------------------------------------------

--[[
	opts (besides walk's):
	  arrive   studs from the goal that count as there (default 1)
	  look     face this way instead of the way it walks
	  noPath   never search; a wall stops it (calm strolls)
	  noCrowd  ignore the others
]]
function GroundNav.seek(entry, goal: Vector3, speed: number, dt: number, now: number, opts)
	opts = opts or EMPTY
	if entry.state ~= "Grounded" then
		return "air"
	end
	local nav = bodyOf(entry)

	-- Gathering itself for a jump.
	if nav.crouchUntil then
		if now >= nav.crouchUntil then
			GroundNav.jump(entry, nav.crouchX, nav.crouchZ, nav.crouchRise)
			return "jump"
		end
		GroundNav.hold(entry, Vector3.new(nav.crouchX, 0, nav.crouchZ), dt, now)
		return "crouch"
	end

	local pivot = entry.model:GetPivot().Position
	local feetY = pivot.Y - entry.feetOffset
	local gx, gz = goal.X - pivot.X, goal.Z - pivot.Z
	local dist = sqrt(gx * gx + gz * gz)
	local drop = opts.maxDrop or nav.drop

	if dist <= (opts.arrive or 1) then
		nav.path = nil
		nav.stuck = 0
		nav.progressPos = nil
		GroundNav.hold(entry, opts.look, dt, now, opts.tilt)
		return "arrived"
	end

	-- The waypoint: the next corner of a path, or the goal itself.
	local wx, wz = goal.X, goal.Z
	local path = nav.path
	if path then
		local pathGoal = nav.pathGoal
		if now - nav.pathAt > 5 or (pathGoal - goal).Magnitude > 10 then
			nav.path = nil
		else
			local i = nav.pathIndex
			local near = nav.reach + 0.8
			while i <= #path do
				local p = path[i]
				local px, pz = p.X - pivot.X, p.Z - pivot.Z
				if px * px + pz * pz <= near * near and abs(p.Y - feetY) < 2.5 then
					i += 1
				else
					break
				end
			end
			nav.pathIndex = i
			if i > #path then
				nav.path = nil
			else
				wx, wz = path[i].X, path[i].Z
			end
		end
	elseif now >= nav.lookAheadAt and not opts.noPath then
		-- Something between here and there, or the goal well above: look
		-- for the way round before walking into it.
		nav.lookAheadAt = now + 0.6
		if dist > STUD * 2.5 then
			local lift = math.min(entry.height * 0.5, 3)
			local from = Vector3.new(pivot.X, feetY + lift, pivot.Z)
			local to = Vector3.new(goal.X, goal.Y + lift, goal.Z)
			if (to - from).Magnitude > 48 then
				to = from + (to - from).Unit * 48
			end
			if goal.Y - feetY > STUD * 1.5 or not GroundNav.canSee(from, to) then
				requestPath(nav, Vector3.new(pivot.X, feetY, pivot.Z), goal, now, drop)
			end
		end
	end

	local dx, dz = wx - pivot.X, wz - pivot.Z
	local dl = sqrt(dx * dx + dz * dz)
	if dl < 1e-3 then
		GroundNav.hold(entry, opts.look, dt, now, opts.tilt)
		return "arrived"
	end
	dx, dz = dx / dl, dz / dl
	local aimX, aimZ = dx, dz

	if not opts.noCrowd then
		local px, pz = crowdPush(entry, pivot.X, pivot.Y, pivot.Z)
		if px ~= 0 or pz ~= 0 then
			dx, dz = dx + px * 0.9, dz + pz * 0.9
			local m = sqrt(dx * dx + dz * dz)
			if m > 1e-3 then
				dx, dz = dx / m, dz / m
			end
		end
	end

	local step = math.min(speed * dt, dist)
	local status, climbable = GroundNav.walk(entry, dx, dz, step, opts.look, {
		maxDrop = drop, speed = speed, dt = dt, tilt = opts.tilt, strafe = opts.strafe,
		turnScale = opts.turnScale, jumps = opts.jumps,
	})

	-- Progress: a creature that has not got anywhere for a while looks for
	-- a way round, and in the end gives up on the goal.
	if now >= nav.progressAt then
		local last = nav.progressPos
		if last and (pivot - last).Magnitude < 0.8 then
			nav.stuck += 1
		else
			nav.stuck = 0
		end
		nav.progressPos = pivot
		nav.progressAt = now + 1
		if nav.stuck >= 2 and not opts.noPath then
			nav.path = nil
			requestPath(nav, Vector3.new(pivot.X, feetY, pivot.Z), goal, now, drop)
		end
		if nav.stuck >= 4 then
			nav.unreachableUntil = now + 3
		end
	end

	if status == "moved" or status == "fall" then
		return "moving"
	elseif status == "air" then
		return "air"
	end

	if climbable and climbable >= 2 and climbable <= nav.climb then
		local f = floor(feetY * INV + 0.001)
		nav.crouchUntil = now + 0.08 + 0.05 * climbable
		nav.crouchX, nav.crouchZ = aimX, aimZ
		nav.crouchRise = (f + climbable) * STUD - feetY
		return "crouch"
	end

	if not opts.noPath then
		requestPath(nav, Vector3.new(pivot.X, feetY, pivot.Z), goal, now, drop)
	end
	return if now < nav.unreachableUntil then "unreachable" else "blocked"
end

return GroundNav
