--[[
	VoxelMoves

	What the ten big voxel creatures share (assets/voxel-enemies): a move
	runner that times every blow to the creature's animation clip, the shapes
	a blow can cover, what it does to the players it catches, projectiles and
	lingering zones. Each creature's trait is a declarative list of moves
	built with VoxelMoves.trait.

	TIMING. A move plays the clip of the same name from
	Shared.Enemies.VoxelRigs.<Rig>, and its events are keyed by that clip's
	marks, so the server lands a hit on the very beat the client shows it.

	EFFECTS. Everything visible goes to the clients as one VoxelRigFX message
	(StarterPlayerScripts.VoxelRigFX draws it from Shared.Enemies.VoxelRigs.
	Effects); this side never builds an effect itself.

	  VoxelMoves.trait(spec) -> trait table for EnemyService
	    spec.rig        rig module name (and the Rig attribute)
	    spec.walkSpeed  studs/second it walks after its target
	    spec.closeTo    how near it walks before it stops and turns
	    spec.gap        seconds of plain walking between two moves
	    spec.moves      { name, range = {min, max}, cooldown, weight, when,
	                      track, lunge, start, tick, events = { mark = fn } }
	    spec.guard      optional EnemyService guard hook
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local HttpService = game:GetService("HttpService")

local CreatureKit = require(script.Parent.CreatureKit)
local Remotes = require(ReplicatedStorage.Shared.Net.Remotes)
local Rigs = ReplicatedStorage.Shared.Enemies.VoxelRigs

local RigFX = Remotes.ensure("VoxelRigFX", "RemoteEvent")

local VoxelMoves = {}
VoxelMoves.Kit = CreatureKit

function VoxelMoves.fx(kind: string, ...)
	RigFX:FireAllClients(kind, ...)
end

function VoxelMoves.fxTo(player: Player, kind: string, ...)
	RigFX:FireClient(player, kind, ...)
end

-- ---------------------------------------------------------------------------
-- Where things are
-- ---------------------------------------------------------------------------

function VoxelMoves.scale(entry): number
	return entry.model:GetScale()
end

function VoxelMoves.look(entry): Vector3
	return CreatureKit.flat(entry.facing or Vector3.new(0, 0, -1))
end

-- A rest-pose point of the rig (voxel units, the design's axes) in the world.
function VoxelMoves.point(entry, voxel: Vector3): Vector3
	return entry.model:GetPivot() * (voxel * entry.rigSpec.voxel * entry.model:GetScale())
end

-- On the ground `studs` ahead of the feet (scaled with the model).
function VoxelMoves.ahead(entry, studs: number): Vector3
	return CreatureKit.feet(entry) + VoxelMoves.look(entry) * studs * VoxelMoves.scale(entry)
end

-- The ground under a point, so a mark lies on what the player stands on.
function VoxelMoves.ground(point: Vector3): Vector3
	local y = CreatureKit.service().groundAt(point.X, point.Z, point.Y + 4)
	return Vector3.new(point.X, y, point.Z)
end

local function living()
	local found = {}
	for _, player in ipairs(Players:GetPlayers()) do
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if root and humanoid and humanoid.Health > 0 then
			table.insert(found, { player = player, root = root })
		end
	end
	return found
end

-- Players whose root is within `radius` of `center` across the ground and
-- within `height` of it up and down.
function VoxelMoves.inCircle(center: Vector3, radius: number, height: number?): { Player }
	local found = {}
	for _, p in ipairs(living()) do
		local offset = p.root.Position - center
		if Vector3.new(offset.X, 0, offset.Z).Magnitude <= radius and math.abs(offset.Y) <= (height or 7) then
			table.insert(found, p.player)
		end
	end
	return found
end

-- Players inside a cone from `origin` along `direction`.
function VoxelMoves.inCone(origin: Vector3, direction: Vector3, range: number, halfAngle: number, height: number?): { Player }
	local found = {}
	local flat = CreatureKit.flat(direction)
	local cosine = math.cos(math.rad(halfAngle))
	for _, p in ipairs(living()) do
		local offset = p.root.Position - origin
		local across = Vector3.new(offset.X, 0, offset.Z)
		if across.Magnitude <= range and math.abs(offset.Y) <= (height or 8)
			and (across.Magnitude < 2 or across.Unit:Dot(flat) >= cosine) then
			table.insert(found, p.player)
		end
	end
	return found
end

function VoxelMoves.along(a: Vector3, b: Vector3, radius: number): { Player }
	return CreatureKit.playersAlong(a, b, radius)
end

-- ---------------------------------------------------------------------------
-- What a blow does
-- ---------------------------------------------------------------------------

-- Pushes a player's character: their client owns it, so it is asked to.
function VoxelMoves.knock(player: Player, velocity: Vector3)
	VoxelMoves.fxTo(player, "knock", velocity)
end

local function rootOf(player: Player)
	local character = player.Character
	return character and character:FindFirstChild("HumanoidRootPart")
end

--[[
	Hurts each player for `damage` (scaled like contact damage) and applies:
	  slow = { multiplier, seconds }
	  dot  = { ticks, damage, interval, style }   damage over time
	  knock = { from = Vector3, speed, lift }     pushed away from `from`
	  pull  = { to = Vector3, speed, lift }       hauled toward `to`
	  hitFx = style                               a hit spark on each one
	Returns how many it hit.
]]
function VoxelMoves.hit(entry, players: { Player }, damage: number, opts)
	opts = opts or {}
	if #players > 0 and damage > 0 and workspace:GetAttribute("VoxelDebug") then
		print(string.format("[VoxelMoves] %s hit %d player(s) for %s", entry.name, #players, tostring(damage)))
	end
	for _, player in ipairs(players) do
		if damage > 0 then
			CreatureKit.hurt(entry, player, damage)
		end
		local root = rootOf(player)
		if opts.slow then
			CreatureKit.slow(player, opts.slow[1], opts.slow[2])
		end
		if opts.dot then
			local ticks, each, interval, style = opts.dot[1], opts.dot[2], opts.dot[3], opts.dot[4]
			if style and player.Character then
				VoxelMoves.fx("afflict", player.Character, style, ticks * interval)
			end
			CreatureKit.afflict(player, style, ticks * interval)
			for i = 1, ticks do
				task.delay(i * interval, function()
					local humanoid = player.Parent and player.Character and player.Character:FindFirstChildOfClass("Humanoid")
					if humanoid and humanoid.Health > 0 then
						CreatureKit.hurt(entry, player, each)
					end
				end)
			end
		end
		if root and opts.knock then
			local away = CreatureKit.flat(root.Position - opts.knock.from)
			if away.Magnitude < 0.5 then
				away = VoxelMoves.look(entry)
			end
			VoxelMoves.knock(player, away * opts.knock.speed + Vector3.yAxis * (opts.knock.lift or 0))
		end
		if root and opts.pull then
			local toward = opts.pull.to - root.Position
			local flat = Vector3.new(toward.X, 0, toward.Z)
			local speed = math.min(opts.pull.speed, flat.Magnitude * 3)
			VoxelMoves.knock(player, (if flat.Magnitude > 0.5 then flat.Unit else Vector3.zero) * speed + Vector3.yAxis * (opts.pull.lift or 0))
		end
		if root and opts.hitFx then
			VoxelMoves.fx("burst", opts.hitFx, root.Position, 1)
		end
	end
	return #players
end

--[[
	A ground hazard: every `interval` seconds for `seconds`, players inside
	`radius` of `center` take `damage` (and `slow`, if given). Drawn by the
	clients from `style`.
]]
function VoxelMoves.zone(entry, center: Vector3, radius: number, seconds: number, interval: number, damage: number, style: string, slow)
	VoxelMoves.fx("zone", style, center, radius, seconds)
	local started = os.clock()
	local nextAt = started + interval
	local connection
	connection = RunService.Heartbeat:Connect(function()
		local now = os.clock()
		if now - started >= seconds then
			connection:Disconnect()
			return
		end
		if now >= nextAt then
			nextAt += interval
			local caught = VoxelMoves.inCircle(center, radius, 6)
			if #caught > 0 and entry.model.Parent then
				VoxelMoves.hit(entry, caught, damage, { slow = slow })
			end
		end
	end)
end

--[[
	A projectile on a real arc, simulated here; the clients draw it from the
	same launch numbers. Bursts on a block, a player, or after `maxLife`.
	spec: origin, velocity, gravity, radius, maxLife, style, onHit(point, players)
]]
function VoxelMoves.projectile(spec)
	local id = HttpService:GenerateGUID(false)
	local origin, velocity, gravity = spec.origin, spec.velocity, spec.gravity or 0
	local startedAt = os.clock()
	local last = origin
	VoxelMoves.fx("shot", spec.style, id, origin, velocity, gravity)

	local connection
	connection = RunService.Heartbeat:Connect(function()
		local t = os.clock() - startedAt
		local point = origin + velocity * t + Vector3.new(0, -0.5 * gravity * t * t, 0)
		local players = CreatureKit.playersAlong(last, point, spec.radius or 2)
		local block = (t > 0.08 and CreatureKit.firstBlock(last, point, 0.5)) or nil
		last = point
		if #players > 0 or block or t >= (spec.maxLife or 3) then
			connection:Disconnect()
			local at = block or point
			VoxelMoves.fx("shotEnd", spec.style, id, at)
			spec.onHit(at, players)
		end
	end)
end

-- ---------------------------------------------------------------------------
-- The move runner
-- ---------------------------------------------------------------------------

local function face(entry, toward: Vector3)
	local flat = CreatureKit.flat(toward)
	if flat.Magnitude > 0.1 then
		CreatureKit.place(entry, CreatureKit.feet(entry), flat)
	end
end
VoxelMoves.face = face

-- Turns toward a direction by at most `rate` radians this tick.
function VoxelMoves.turnToward(entry, toward: Vector3, rate: number)
	local want = CreatureKit.flat(toward)
	local have = VoxelMoves.look(entry)
	if want.Magnitude < 0.1 then
		return
	end
	local angle = math.acos(math.clamp(have:Dot(want), -1, 1))
	if angle <= rate then
		face(entry, want)
		return
	end
	local sign = if have:Cross(want).Y >= 0 then 1 else -1
	face(entry, CFrame.Angles(0, sign * rate, 0):VectorToWorldSpace(have))
end

local function begin(entry, spec, move, target, targetPosition, now)
	local clipData = entry.rigSpec.moves[move.clip or move.name]
	local active = {
		def = move,
		clip = clipData,
		started = now,
		target = target,
		aim = targetPosition,
		fired = {},
		hitSet = {},
		endAt = now + (move.duration or (clipData and clipData.duration) or 1),
	}
	entry.move = active
	entry.cooldowns[move.name] = now + (move.cooldown or 3)
	entry.nextMoveAt = now + (move.duration or (clipData and clipData.duration) or 1) + (spec.gap or 0.5)
	if targetPosition then
		face(entry, targetPosition - CreatureKit.feet(entry))
	end
	CreatureKit.pose(entry, move.clip or move.name)
	if workspace:GetAttribute("VoxelDebug") then
		print(string.format("[VoxelMoves] %s -> %s", entry.name, move.name))
	end
	if move.start then
		move.start(entry, active)
	end
	return active
end

-- When an event keyed by a mark name (or a number of seconds) is due.
local function markTime(active, key)
	if type(key) == "number" then
		return key
	end
	local marks = active.clip and active.clip.marks
	return (marks and marks[key]) or 0
end

local function runActive(entry, active, target, targetPosition, now, dt)
	local def = active.def
	local t = now - active.started
	active.target = target or active.target
	if targetPosition then
		active.targetPosition = targetPosition
	end
	if def.track and t < def.track and targetPosition then
		VoxelMoves.turnToward(entry, targetPosition - CreatureKit.feet(entry), (def.turnRate or 4) * dt)
	end
	if def.events then
		for key, fn in pairs(def.events) do
			if not active.fired[key] and t >= markTime(active, key) then
				active.fired[key] = true
				local ok, err = pcall(fn, entry, active)
				if not ok then
					warn(string.format("[VoxelMoves] %s.%s %s: %s", entry.name, def.name, tostring(key), tostring(err)))
				end
			end
		end
	end
	if def.tick then
		local ok, err = pcall(def.tick, entry, active, t, dt)
		if not ok then
			warn(string.format("[VoxelMoves] %s.%s tick: %s", entry.name, def.name, tostring(err)))
		end
	end
	if now >= active.endAt or active.cancel then
		entry.move = nil
		CreatureKit.pose(entry, "walk")
	end
end

local function pick(entry, spec, distance, now)
	local choices, total = {}, 0
	for _, move in ipairs(spec.moves) do
		local range = move.range or { 0, math.huge }
		if distance >= range[1] and distance <= range[2]
			and now >= (entry.cooldowns[move.name] or 0)
			and (not move.when or move.when(entry, distance)) then
			local weight = move.weight or 1
			table.insert(choices, { move = move, weight = weight })
			total += weight
		end
	end
	if total <= 0 then
		return nil
	end
	local roll = math.random() * total
	for _, c in ipairs(choices) do
		roll -= c.weight
		if roll <= 0 then
			return c.move
		end
	end
	return choices[#choices].move
end

function VoxelMoves.trait(spec)
	local rigSpec = require(Rigs:WaitForChild(spec.rig))
	local Trait = { Spec = spec }

	function Trait.start(entry)
		entry.rigSpec = rigSpec
		entry.cooldowns = {}
		-- A first move a moment after it notices you, never on the spot.
		entry.nextMoveAt = os.clock() + 1.2
		entry.model:SetAttribute("Rig", spec.rig)
		CreatureKit.pose(entry, "walk")
		-- First uses come staggered, so two of the same do not open in step.
		for _, move in ipairs(spec.moves) do
			entry.cooldowns[move.name] = os.clock() + (move.opener or math.random() * 2)
		end
		if spec.start then
			spec.start(entry)
		end
	end

	Trait.guard = spec.guard

	function Trait.finish(entry)
		entry.move = nil
	end

	function Trait.step(entry, target, targetPosition, position, dt, now)
		if not entry.rigSpec then
			Trait.start(entry)
		end
		local active = entry.move
		if active then
			if entry.state ~= "Grounded" and not active.def.airborne then
				entry.move = nil
				return false
			end
			runActive(entry, active, target, targetPosition, now, dt)
			return true
		end

		if entry.state ~= "Grounded" then
			return false
		end

		-- QA: ForceMove = "<move>" on the model starts that move now, in
		-- range or not, whatever its cooldown.
		local forced = entry.model:GetAttribute("ForceMove")
		if forced then
			entry.model:SetAttribute("ForceMove", nil)
			for _, move in ipairs(spec.moves) do
				if move.name == forced and not move.lunge then
					begin(entry, spec, move, target, targetPosition or VoxelMoves.ahead(entry, 12), now)
					return true
				end
			end
		end

		if not (target and targetPosition) then
			CreatureKit.pose(entry, "walk")
			return false
		end

		local toward = CreatureKit.flat(targetPosition - position)
		local distance = Vector3.new(targetPosition.X - position.X, 0, targetPosition.Z - position.Z).Magnitude

		if now >= (entry.nextMoveAt or 0) then
			local move = pick(entry, spec, distance, now)
			if move then
				if move.lunge then
					-- The ordinary hop's lunge carries it; the pose holds in the air.
					entry.cooldowns[move.name] = now + (move.cooldown or 5)
					entry.nextMoveAt = now + (spec.gap or 0.5) + 1
					face(entry, toward)
					CreatureKit.pose(entry, move.clip or move.name)
					entry.state = "Windup"
					entry.pendingLunge = true
					entry.stateUntil = now + (entry.def.lungeWindup or 0.4)
					if move.start then
						move.start(entry, { def = move, aim = targetPosition, target = target, started = now })
					end
					return false
				end
				begin(entry, spec, move, target, targetPosition, now)
				return true
			end
		end

		CreatureKit.pose(entry, "walk")
		local close = (spec.closeTo or 5) * VoxelMoves.scale(entry)
		-- Its temperament's footwork (Creatures.Temperaments): casters keep
		-- a band from `close` outward, the rest close to `close`.
		local mind = entry.mind
		if mind and mind.style == "kiter" then
			return CreatureKit.keepBand(entry, targetPosition, dt, spec.walkSpeed, close + 3, close + (spec.band or 13))
		end
		return CreatureKit.engage(entry, targetPosition, dt, spec.walkSpeed, close)
	end

	return Trait
end

-- The launch velocity that carries a projectile from `from` to `goal` in
-- `flight` seconds under `gravity` (studs/s^2): a lob that lands on the spot.
function VoxelMoves.lob(from: Vector3, goal: Vector3, flight: number, gravity: number): Vector3
	return (goal - from) / flight + Vector3.new(0, 0.5 * gravity * flight, 0)
end

-- Where a move's target stands now (updated every tick while the move runs),
-- else where it stood when the move began.
function VoxelMoves.aimOf(entry, move): Vector3
	return move.targetPosition or move.aim or VoxelMoves.ahead(entry, 12)
end

-- ---------------------------------------------------------------------------
-- Move builders: the common shapes of a move, as data
-- ---------------------------------------------------------------------------
--[[
	Each returns a move for VoxelMoves.trait. The usual move fields (name,
	clip, range, cooldown, weight, track, turnRate, opener, when) pass
	straight through; `cast = { style, socket, seconds }` adds a charge-up
	glow when the move starts. Everything that hits takes:

	  damage
	  knock = { speed, lift }        pushed away from the blow
	  pull = { speed, lift }         hauled toward the creature's front
	  slow = { multiplier, seconds }
	  dot = { ticks, damage, interval, style }
	  hitFx                          a burst on each player hit

	Marks name the clip's own beats (Shared.Enemies.VoxelRigs.<Rig>), so a
	blow lands on the frame the animation shows it.
]]

local function moveBase(o)
	local move = {
		name = o.name, clip = o.clip, range = o.range, cooldown = o.cooldown, weight = o.weight,
		track = o.track, turnRate = o.turnRate, opener = o.opener, when = o.when, lunge = o.lunge,
		events = {},
	}
	if o.cast then
		move.start = function(entry)
			VoxelMoves.fx("cast", o.cast[1], entry.model, entry.model:GetAttribute("Rig"), o.cast[2], o.cast[3] or 0.6)
		end
	end
	return move
end

local function blowOpts(entry, o, from: Vector3)
	return {
		knock = if o.knock then { from = from, speed = o.knock[1], lift = o.knock[2] or 0 } else nil,
		pull = if o.pull then { to = VoxelMoves.ahead(entry, 3), speed = o.pull[1], lift = o.pull[2] or 0 } else nil,
		slow = o.slow, dot = o.dot, hitFx = o.hitFx,
	}
end

local function zoneAt(entry, o, at: Vector3, radius: number)
	local z = o.zone
	if z then
		VoxelMoves.zone(entry, at, z.radius or radius, z[1], z[2], z[3], z[4], z[5])
	end
end

--[[
	MELEE: a cone in front at each of `marks` (default { "hit" }).
	reach, arc (half-angle, default 50), height; arcFx = style draws a cut
	across the cone; burst = style at the point of the blow.
]]
function VoxelMoves.melee(o)
	local move = moveBase(o)
	for _, mark in ipairs(o.marks or { "hit" }) do
		move.events[mark] = function(entry)
			local feet = CreatureKit.feet(entry)
			local look = VoxelMoves.look(entry)
			if o.arcFx then
				VoxelMoves.fx("arc", o.arcFx, feet + Vector3.yAxis * (o.arcHeight or 3), look, o.reach)
			end
			if o.burst then
				VoxelMoves.fx("burst", o.burst, feet + look * o.reach * 0.6 + Vector3.yAxis * 2, o.burstSize or 1)
			end
			VoxelMoves.hit(entry, VoxelMoves.inCone(feet, look, o.reach, o.arc or 50, o.height or 7), o.damage, blowOpts(entry, o, feet))
		end
	end
	return move
end

--[[
	SLAM: a circle on the ground at `mark` (default "hit"), `ahead` studs in
	front (scaled with the model; 0 = round its feet). radius, burst,
	burstSize, ring (style), shake (strength), spikes = { style, count,
	size } erupting round the rim, zone = { seconds, interval, damage,
	style, slow } left burning there.
]]
function VoxelMoves.slam(o)
	local move = moveBase(o)
	move.events[o.mark or "hit"] = function(entry)
		local at = if (o.ahead or 0) > 0 then VoxelMoves.ground(VoxelMoves.ahead(entry, o.ahead)) else CreatureKit.feet(entry)
		if o.burst then
			VoxelMoves.fx("burst", o.burst, at + Vector3.yAxis * (o.burstHeight or 0), o.burstSize or 1.2)
		end
		if o.ring then
			VoxelMoves.fx("ring", o.ring, at, o.radius)
		end
		if o.shake then
			VoxelMoves.fx("shake", at, o.shake, 40)
		end
		if o.spikes then
			local style, count, size = o.spikes[1], o.spikes[2] or 6, o.spikes[3] or 4
			for i = 1, count do
				local a = (i / count) * math.pi * 2
				local p = VoxelMoves.ground(at + Vector3.new(math.cos(a), 0, math.sin(a)) * o.radius * 0.7)
				task.delay(i * 0.03, function()
					VoxelMoves.fx("spike", style, p, size)
				end)
			end
		end
		VoxelMoves.hit(entry, VoxelMoves.inCircle(at, o.radius, o.height or 7), o.damage, blowOpts(entry, o, at))
		zoneAt(entry, o, at, o.radius)
	end
	return move
end

--[[
	SHOT: a projectile at each of `marks` (default { "fire" }) from `from`
	(a rest-pose voxel point of the rig). Straight at `speed`, or lobbed to
	land on the target in `flight` seconds under `gravity`. style (an
	Effects shot style), hitRadius (default 2.2), burst on landing,
	radius > 0 = splash damage round where it lands (with ring and zone),
	spread = studs of scatter when there are several marks.
]]
function VoxelMoves.shot(o)
	local move = moveBase(o)
	local marks = o.marks or { "fire" }
	for _, mark in ipairs(marks) do
		move.events[mark] = function(entry, active)
			local from = VoxelMoves.point(entry, o.from)
			local aim = VoxelMoves.aimOf(entry, active)
			if (o.spread or 0) > 0 and #marks > 1 then
				aim += Vector3.new((math.random() * 2 - 1) * o.spread, 0, (math.random() * 2 - 1) * o.spread)
			end
			local velocity, gravity, life
			if o.flight then
				gravity = o.gravity or 60
				velocity = VoxelMoves.lob(from, VoxelMoves.ground(aim), o.flight, gravity)
				life = o.flight + 0.4
			else
				gravity = 0
				velocity = ((aim + Vector3.new(0, o.aimUp or 1.2, 0)) - from).Unit * o.speed
				life = o.life or 1.5
			end
			VoxelMoves.projectile({
				origin = from, velocity = velocity, gravity = gravity, radius = o.hitRadius or 2.2,
				maxLife = life, style = o.style,
				onHit = function(at, players)
					if o.burst then
						VoxelMoves.fx("burst", o.burst, at, o.burstSize or 1)
					end
					local caught = players
					if (o.radius or 0) > 0 then
						local ground = VoxelMoves.ground(at)
						if o.ring then
							VoxelMoves.fx("ring", o.ring, ground, o.radius)
						end
						caught = VoxelMoves.inCircle(ground, o.radius, 6)
						zoneAt(entry, o, ground, o.radius)
					end
					VoxelMoves.hit(entry, caught, o.damage, blowOpts(entry, o, at))
				end,
			})
		end
	end
	return move
end

--[[
	CHARGE: driven straight ahead between marks `go` and `stop` at `speed`,
	hitting each player in reach of `front` (a rest-pose voxel point) once.
	trail = { style, socket, seconds }, burst on each hit and on a stop.
]]
function VoxelMoves.charge(o)
	local move = moveBase(o)
	local go, stop = o.go or "go", o.stop or "stop"
	move.events[go] = function(entry)
		if o.trail then
			VoxelMoves.fx("trail", o.trail[1], entry.model, entry.model:GetAttribute("Rig"), o.trail[2], o.trail[3] or 1.1)
		end
	end
	move.tick = function(entry, active, t, dt)
		local marks = active.clip.marks
		if t >= marks[go] and t < marks[stop] and not active.stopped then
			if not VoxelMoves.rush(entry, o.speed, dt) then
				active.stopped = true
				if o.burst then
					VoxelMoves.fx("burst", o.burst, VoxelMoves.point(entry, o.front), 1)
				end
			end
			local front = VoxelMoves.point(entry, o.front)
			for _, player in ipairs(VoxelMoves.inCircle(front, o.reach or 5, 8)) do
				if not active.hitSet[player] then
					active.hitSet[player] = true
					if o.burst then
						VoxelMoves.fx("burst", o.burst, front, 1)
					end
					VoxelMoves.hit(entry, { player }, o.damage, blowOpts(entry, o, CreatureKit.feet(entry)))
				end
			end
		end
	end
	return move
end

--[[
	STREAM: a cone poured out between marks `start` and `stop`, hurting
	everyone in it every `every` seconds (default 0.25). reach, arc,
	fx = { style, socket } (an Effects cone style).
]]
function VoxelMoves.stream(o)
	local move = moveBase(o)
	local startMark, stopMark = o.start or "start", o.stop or "stop"
	move.events[startMark] = function(entry, active)
		if o.fx then
			local marks = active.clip.marks
			VoxelMoves.fx("cone", o.fx[1], entry.model, entry.model:GetAttribute("Rig"), o.fx[2], o.reach, o.arc or 30, marks[stopMark] - marks[startMark])
		end
	end
	move.tick = function(entry, active, t)
		local marks = active.clip.marks
		if t >= marks[startMark] and t < marks[stopMark] and t >= (active.nextTick or 0) then
			active.nextTick = t + (o.every or 0.25)
			local feet = CreatureKit.feet(entry)
			VoxelMoves.hit(entry, VoxelMoves.inCone(feet, VoxelMoves.look(entry), o.reach, o.arc or 30, o.height or 8), o.damage, blowOpts(entry, o, feet))
		end
	end
	return move
end

--[[
	BURROW: sinks at `dive`, tunnels toward the target at `speed` (studs/s)
	with dirt bursting up over it, and erupts at `erupt` under whoever is
	there. Give the trait `guard = VoxelMoves.burrowGuard` so it cannot be
	hurt while under. radius, burst (style at the eruption), dust (style
	of the trail, default "dirtSpray"), ring.
]]
function VoxelMoves.burrow(o)
	local move = moveBase(o)
	move.burrows = true
	local dive, erupt = o.dive or "dive", o.erupt or "erupt"
	move.events[dive] = function(entry)
		entry.underground = true
		VoxelMoves.fx("burst", o.burst or "moleErupt", CreatureKit.feet(entry), 0.8)
	end
	move.events[erupt] = function(entry)
		entry.underground = false
		local feet = CreatureKit.feet(entry)
		VoxelMoves.fx("burst", o.burst or "moleErupt", feet, 1.4)
		VoxelMoves.fx("ring", o.ring or "dust", feet, o.radius)
		VoxelMoves.fx("shake", feet, 0.8, 35)
		VoxelMoves.hit(entry, VoxelMoves.inCircle(feet, o.radius, 7), o.damage, blowOpts(entry, o, feet))
	end
	move.tick = function(entry, active, t, dt)
		local marks = active.clip.marks
		if t < marks[dive] + 0.1 or t > marks[erupt] - 0.1 then
			return
		end
		local feet = CreatureKit.feet(entry)
		local aim = VoxelMoves.aimOf(entry, active)
		local flat = Vector3.new(aim.X - feet.X, 0, aim.Z - feet.Z)
		if flat.Magnitude > 1 then
			local step = math.min(flat.Magnitude, o.speed * dt)
			CreatureKit.place(entry, VoxelMoves.ground(feet + flat.Unit * step), flat.Unit)
		end
		if t >= (active.nextDust or 0) then
			active.nextDust = t + 0.22
			VoxelMoves.fx("burst", o.dust or "dirtSpray", CreatureKit.feet(entry), 0.7)
		end
	end
	return move
end

-- A trait guard for burrowers: nothing lands while a burrow is under way.
function VoxelMoves.burrowGuard(entry)
	local move = entry.move
	if entry.underground and move and move.clip and move.def.burrows then
		return 0
	end
	entry.underground = false
	return 1
end

--[[
	BLINK: vanishes at `vanish`, reappears `behind` studs past the target at
	`appear`, then strikes a cone at `hit`. vanishFx (burst style), reach,
	arc, arcFx.
]]
function VoxelMoves.blink(o)
	local move = VoxelMoves.melee(o)
	move.events[o.vanish or "vanish"] = function(entry)
		VoxelMoves.fx("burst", o.vanishFx, CreatureKit.feet(entry) + Vector3.yAxis * 3, 1.2)
	end
	move.events[o.appear or "appear"] = function(entry, active)
		local aim = VoxelMoves.aimOf(entry, active)
		local feet = CreatureKit.feet(entry)
		local across = CreatureKit.flat(aim - feet)
		if across.Magnitude < 0.1 then
			across = VoxelMoves.look(entry)
		end
		local spot = VoxelMoves.ground(aim + across * (o.behind or 6))
		if math.abs(spot.Y - aim.Y) > 10 then
			spot = VoxelMoves.ground(aim - across * (o.behind or 6))
		end
		CreatureKit.place(entry, spot, CreatureKit.flat(aim - spot))
		VoxelMoves.fx("burst", o.vanishFx, spot + Vector3.yAxis * 3, 1)
	end
	return move
end

--[[
	Drives the creature straight along its facing at `speed` for a tick (a
	charge, a rush). False when a wall or a drop stops it.
]]
function VoxelMoves.rush(entry, speed: number, dt: number): boolean
	local look = VoxelMoves.look(entry)
	return CreatureKit.slide(entry, look * speed * dt, look, nil, 2.5)
end

return VoxelMoves
