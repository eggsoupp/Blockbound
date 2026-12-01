--[[
	VoxelRigs.Gait

	Locomotion pieces for the creature specs next to it, written into the
	same `out` pose table the Player reads (degrees, studs before scale):

	  Gait.rest(rig)            rest geometry from the Motor6Ds (call in setup)
	  Gait.leg(rig, upper, lower, foot?, bend?)
	                            a two-bone leg (hip, knee, optional foot)
	  Gait.place(rig, out, leg, target, toe?)
	                            bends the leg so its sole lands on `target`
	                            (model space, studs) with the body where the
	                            Root pose puts it: the foot stays planted
	                            while the body bobs and leans over it
	  Gait.step(phase, duty, stride, lift)
	                            where a foot is in its cycle: forward/back
	                            offset and height, planted for `duty` of it
	  Gait.spring(rig, key, target, hz, damping, dt)
	                            a value that follows `target` with weight:
	                            tails, ears, heads, a cape lag and overshoot
	  Gait.look(rig, ctx, joint, maxYaw, maxPitch)
	                            yaw and pitch (degrees) to turn a head toward
	                            the nearest player, eased by a spring

	Model space here is the RootPart's frame at rest: +X the creature's right,
	+Y up, front -Z, the floor at `rig.floor`. A leg "angle" is measured in
	the creature's side plane: 0 hangs straight down, positive reaches
	forward, which is also a positive rx on the joint.
]]

local Gait = {}

local DEG = 180 / math.pi

--[[
	Every joint's pivot, every part's rest centre and size, in the
	RootPart's frame. All C0/C1 are axis-aligned at their pivots
	(BuildEnemyRigs), so a pivot is its parent's pivot plus the step
	between the two joints within the parent part.
]]
function Gait.rest(rig)
	local byPart = {}
	for _, joint in pairs(rig.joints) do
		if joint.Part1 then
			byPart[joint.Part1] = joint
		end
	end
	local parent = {}
	for _, joint in pairs(rig.joints) do
		local up = byPart[joint.Part0]
		parent[joint.Name] = up and up.Name
	end
	rig.parentOf = parent
	local pivot, centre, size = {}, {}, {}
	local function solve(joint)
		if pivot[joint.Name] then
			return pivot[joint.Name]
		end
		local parentJoint = byPart[joint.Part0]
		local at = if parentJoint
			then solve(parentJoint) - parentJoint.C1.Position + joint.C0.Position
			else joint.C0.Position
		pivot[joint.Name] = at
		centre[joint.Name] = at - joint.C1.Position
		size[joint.Name] = joint.Part1.Size
		return at
	end
	local floor = math.huge
	for _, joint in pairs(rig.joints) do
		if joint.Part1 then
			solve(joint)
			floor = math.min(floor, centre[joint.Name].Y - size[joint.Name].Y / 2)
		end
	end
	rig.pivot, rig.centre, rig.size, rig.floor = pivot, centre, size, floor
	rig.springs = rig.springs or {}
end

-- Angle in the side plane: 0 straight down, positive toward the front (-Z).
local function angle(dz: number, dy: number): number
	return math.atan2(-dz, -dy)
end

--[[
	A leg from its joints. The sole is the bottom of the last part, under
	its centre; `bend` says which way the knee folds (1: knee forward like a
	person's, -1: backward like a dog's hock or a bird's ankle); left out,
	it is read from the rest pose, and a straight leg folds forward.
]]
function Gait.leg(rig, upper: string, lower: string?, foot: string?, bend: number?)
	if not lower then
		-- A stub leg in one piece: it only swings to point at its foot.
		local hip = rig.pivot[upper]
		local c, s = rig.centre[upper], rig.size[upper]
		local sole = Vector3.new(c.X, c.Y - s.Y / 2, c.Z)
		return { upper = upper, single = true, hip = hip, sole = sole, ankle = sole, soleOffset = Vector3.zero,
			a1 = angle(sole.Z - hip.Z, sole.Y - hip.Y), l1 = (sole - hip).Magnitude, l2 = 0, reach = (sole - hip).Magnitude, bend = 1 }
	end
	local hip, knee = rig.pivot[upper], rig.pivot[lower]
	local last = foot or lower
	local c, s = rig.centre[last], rig.size[last]
	local sole = Vector3.new(c.X, c.Y - s.Y / 2, c.Z)
	-- With a foot, the leg proper ends at the ankle (the foot's pivot) and
	-- the foot rides along, kept flat.
	local ankle = if foot then rig.pivot[foot] else sole
	local a1 = angle(knee.Z - hip.Z, knee.Y - hip.Y)
	local a2 = angle(ankle.Z - knee.Z, ankle.Y - knee.Y)
	local leg = {
		upper = upper, lower = lower, foot = foot,
		hip = hip, knee = knee, ankle = ankle, sole = sole,
		soleOffset = sole - ankle,
		l1 = math.sqrt((knee.Z - hip.Z) ^ 2 + (knee.Y - hip.Y) ^ 2),
		l2 = math.sqrt((ankle.Z - knee.Z) ^ 2 + (ankle.Y - knee.Y) ^ 2),
		a1 = a1, a2 = a2,
		bend = bend or (if math.abs(a1 - a2) > 0.05 then math.sign(a1 - a2) else 1),
	}
	leg.reach = leg.l1 + leg.l2
	-- Rest directions and the hinge axis for Gait.reach: a bent rest limb
	-- says its own hinge; a straight one folds about X, the knee forward
	-- (shin back) or the elbow back (forearm forward).
	leg.u0 = (knee - hip).Unit
	leg.f0 = (ankle - knee).Unit
	local h0 = leg.u0:Cross(leg.f0)
	if h0.Magnitude < 0.05 then
		h0 = Vector3.xAxis * -leg.bend
	end
	leg.h0 = (h0 - leg.u0 * h0:Dot(leg.u0)).Unit
	return leg
end

--[[
	Where the pose in `out` puts a bone: its model-space CFrame (rest =
	identity), composed down the chain from the root, so a leg hanging off
	the chest knows where the chest has gone.
]]
local function frame(rig, out, name: string): CFrame
	local p = rig.pivot[name]
	if not p then
		return CFrame.identity
	end
	local up = rig.parentOf[name]
	local base = if up then frame(rig, out, up) else CFrame.identity
	local v = out[name]
	if not v then
		return base
	end
	local scale = rig.scale or 1
	return base
		* CFrame.new(p + Vector3.new(v[4], v[5], v[6]) * scale)
		* CFrame.fromEulerAnglesYXZ(v[1] / DEG, v[2] / DEG, v[3] / DEG)
		* CFrame.new(-p)
end
Gait.frame = frame

local function rootFrame(rig, out)
	return frame(rig, out, "Root")
end
Gait.rootFrame = rootFrame

local function set(out, name, rx, rz)
	local a = out[name]
	if a then
		a[1], a[2], a[3] = rx, 0, rz or 0
	else
		out[name] = { rx, 0, rz or 0, 0, 0, 0 }
	end
end

--[[
	Bends `leg` so its sole is at `target` (model space), from wherever the
	poses already in `out` put the bone it hangs from. Sets the leg's own
	joints outright. `toe` tips the foot (degrees, positive = toe down) on
	top of keeping it flat. Returns how far short the leg fell (0 when it
	reached).
]]
function Gait.place(rig, out, leg, target: Vector3, toe: number?)
	local up = rig.parentOf[leg.upper]
	local frame = if up then Gait.frame(rig, out, up) else CFrame.identity
	local localTarget = frame:PointToObjectSpace(target) - leg.soleOffset
	local dz, dy = localTarget.Z - leg.hip.Z, localTarget.Y - leg.hip.Y
	if leg.single then
		-- Pitched to point at the foot; a lifted foot tucks a little forward.
		local lift = math.max(0, localTarget.Y - leg.sole.Y)
		set(out, leg.upper, (angle(dz, dy) - leg.a1) * DEG + lift / math.max(leg.l1, 0.05) * 25)
		return 0
	end
	local l1, l2 = leg.l1, leg.l2
	local want = math.sqrt(dz * dz + dy * dy)
	local dist = math.clamp(want, math.abs(l1 - l2) + 1e-3, (l1 + l2) * 0.999)
	local base = angle(dz, dy)
	local cosA = math.clamp((l1 * l1 + dist * dist - l2 * l2) / (2 * l1 * dist), -1, 1)
	local upper = base + math.acos(cosA) * leg.bend
	local kz, ky = -math.sin(upper) * l1, -math.cos(upper) * l1
	local lower = angle(dz - kz, dy - ky)
	local t1 = upper - leg.a1
	local t2 = (lower - leg.a2) - t1
	-- A little roll at the hip takes up the sideways part (the body swaying
	-- over the foot), which the side-plane solve above leaves out.
	local roll = math.atan2(localTarget.X - leg.hip.X, leg.hip.Y - localTarget.Y)
		- math.atan2(leg.ankle.X - leg.hip.X, leg.hip.Y - leg.ankle.Y)
	set(out, leg.upper, t1 * DEG, roll * DEG)
	set(out, leg.lower, t2 * DEG)
	if leg.foot then
		-- Undo the body's pitch too, so the sole stays level on the ground.
		local bodyPitch = frame:ToEulerAnglesYXZ()
		set(out, leg.foot, -(t1 + t2 + bodyPitch) * DEG + (toe or 0))
	end
	return math.max(0, want - dist)
end

--[[
	Full 3D reach: bends `leg` so its end (ankle, or sole for a leg without
	a foot) gets to `target` (model space), with the middle joint (knee,
	elbow) pointing toward `pole` (a model-space direction). For arms
	that punch, grab, beat the chest, slam the ground; legs that step
	sideways. The hinge keeps its rest axis, so an elbow only ever bends
	the way it bends. Sets the upper and lower joints outright; a foot or
	hand is left to the caller.
]]
local function frameFrom(h: Vector3, u: Vector3): CFrame
	return CFrame.fromMatrix(Vector3.zero, h, u)
end

function Gait.reach(rig, out, leg, target: Vector3, pole: Vector3, keepFoot: boolean?)
	local up = rig.parentOf[leg.upper]
	local F = if up then Gait.frame(rig, out, up) else CFrame.identity
	local s = leg.hip
	local t = F:PointToObjectSpace(target) - (if keepFoot then Vector3.zero else leg.soleOffset)
	local p = F:VectorToObjectSpace(pole)
	local d = t - s
	local l1, l2 = leg.l1, leg.l2
	local dist = math.clamp(d.Magnitude, math.abs(l1 - l2) + 1e-3, (l1 + l2) * 0.999)
	local dh = if d.Magnitude > 1e-4 then d.Unit else Vector3.new(0, -1, 0)
	local side = p - dh * p:Dot(dh)
	if side.Magnitude < 1e-4 then
		side = if math.abs(dh.Y) < 0.9 then Vector3.yAxis - dh * dh.Y else Vector3.zAxis
	end
	side = side.Unit
	local cosA = math.clamp((l1 * l1 + dist * dist - l2 * l2) / (2 * l1 * dist), -1, 1)
	local sinA = math.sqrt(1 - cosA * cosA)
	local elbow = s + dh * (l1 * cosA) + side * (l1 * sinA)
	local u = (elbow - s).Unit
	local f = (s + dh * dist - elbow).Unit
	local h = side:Cross(dh).Unit

	local R1 = frameFrom(h, u) * frameFrom(leg.h0, leg.u0):Inverse()
	local fl = R1:VectorToObjectSpace(f)
	local turn = math.atan2(leg.f0:Cross(fl):Dot(leg.h0), leg.f0:Dot(fl))
	local R2 = CFrame.fromAxisAngle(leg.h0, turn)

	local rx, ry, rz = R1:ToEulerAnglesYXZ()
	local a = out[leg.upper] or { 0, 0, 0, 0, 0, 0 }
	a[1], a[2], a[3] = rx * DEG, ry * DEG, rz * DEG
	out[leg.upper] = a
	rx, ry, rz = R2:ToEulerAnglesYXZ()
	if math.abs(leg.h0.X) > 0.999 then
		-- A plain X hinge: the angle itself, not an Euler triple that may
		-- read as a half turn about the other two axes.
		rx, ry, rz = turn * math.sign(leg.h0.X), 0, 0
	end
	local b = out[leg.lower] or { 0, 0, 0, 0, 0, 0 }
	b[1], b[2], b[3] = rx * DEG, ry * DEG, rz * DEG
	out[leg.lower] = b
	return R1 * R2
end

--[[
	How far (studs, 0 or less) the hip would have to sink from rest for a
	planted foot at `target` to sit within `comfort` (0..1) of the leg's
	full reach. Rest legs are straight, so a foot planted ahead or behind
	pulls the body down over it: averaged over the planted feet this is the
	natural rise and fall of walking, and front against back is the rock.
]]
function Gait.drop(leg, target: Vector3, comfort: number): number
	local ankle = target - leg.soleOffset
	local dz, dx = ankle.Z - leg.hip.Z, ankle.X - leg.hip.X
	local reach = (leg.l1 + leg.l2) * comfort
	local flat = dz * dz + dx * dx
	local allowed = math.sqrt(math.max(0, reach * reach - flat))
	return math.min(0, allowed - (leg.hip.Y - ankle.Y))
end

--[[
	A foot's place in its cycle at `phase` (any real; one cycle per 1):
	planted for the first `duty` of it, sliding from +half to -half of
	`stride` (forward to back, as the body passes over), then swung forward
	through the air, highest `lift` mid-swing. Returns forward offset (studs,
	toward the front) and height.
]]
function Gait.step(phase: number, duty: number, stride: number, lift: number): (number, number)
	local p = phase % 1
	if p < duty then
		local u = p / duty
		return stride * (0.5 - u), 0
	end
	local u = (p - duty) / (1 - duty)
	local eased = u * u * (3 - 2 * u)
	return stride * (eased - 0.5), lift * math.sin(math.pi * u)
end

--[[
	The model-space point under a leg's rest sole, `forward` studs toward
	the front and `up` above the floor.
]]
function Gait.foot(leg, forward: number, up: number, side: number?, dir: Vector3?): Vector3
	-- `dir`: which way "forward" is in model space (travel direction), -Z if not given.
	local dx, dz = if dir then dir.X else 0, if dir then dir.Z else -1
	return Vector3.new(leg.sole.X + (side or 0) + dx * forward, leg.sole.Y + up, leg.sole.Z + dz * forward)
end

--[[
	A damped spring on a number: `hz` how fast it follows, `damping` 1 for no
	overshoot, below for a wobble. Kept per rig under `key`.
]]
function Gait.spring(rig, key, target: number, hz: number, damping: number, dt: number): number
	local s = rig.springs[key]
	if not s then
		s = { x = target, v = 0 }
		rig.springs[key] = s
	end
	local w = 2 * math.pi * hz
	-- Substeps keep a stiff spring stable through a long frame.
	local steps = math.max(1, math.ceil(dt / (1 / 120)))
	local h = math.min(dt, 0.1) / steps
	for _ = 1, steps do
		s.v += (w * w * (target - s.x) - 2 * damping * w * s.v) * h
		s.x += s.v * h
	end
	return s.x
end

--[[
	Yaw and pitch (degrees) that turn `joint` (a head or neck) toward the
	player CreatureFX says is nearest, within the limits, eased. 0, 0 with
	nobody about.
]]
function Gait.look(rig, ctx, joint: string, maxYaw: number, maxPitch: number, weight: number?): (number, number)
	local yaw, pitch = 0, 0
	local look = ctx.look
	if look and rig.body and rig.pivot[joint] then
		local here = rig.body.CFrame
		local d = here:VectorToObjectSpace(look - here:PointToWorldSpace(rig.pivot[joint]))
		local flat = math.sqrt(d.X * d.X + d.Z * d.Z)
		if flat > 0.5 then
			yaw = math.clamp(math.atan2(-d.X, -d.Z) * DEG, -maxYaw, maxYaw)
			pitch = math.clamp(math.atan2(d.Y, flat) * DEG, -maxPitch, maxPitch)
		end
	end
	weight = weight or 1
	return Gait.spring(rig, joint .. ".lookYaw", yaw * weight, 2.2, 0.9, ctx.dt),
		Gait.spring(rig, joint .. ".lookPitch", pitch * weight, 2.2, 0.9, ctx.dt)
end

-- Adds a pose value into `out` (the same as Player.add; Gait has no requires).
local function add(out, name, v)
	local a = out[name]
	if not a then
		out[name] = { v[1] or 0, v[2] or 0, v[3] or 0, v[4] or 0, v[5] or 0, v[6] or 0 }
		return
	end
	for i = 1, 6 do
		a[i] += v[i] or 0
	end
end
Gait.add = add

--[[
	A whole walking creature from a table, so each creature module only
	says what is particular to it. Returns setup, base and post for the
	spec (a creature adds its own lines by wrapping base):

	  cycle, duty, lift   studs per stride, planted share, foot lift (studs)
	  full                studs/second that counts as fully walking
	  limbs               name -> { upper, lower, foot?, bend?, phase,
	                      front = true for the forward set, lift = a scale on
	                      `lift` for this limb (a knuckle swung higher) }
	  sway, twist         body roll and yaw per stride (degrees)
	  chest, counter      a spine joint twisted against the hips (degrees)
	  head, look          head joint; { maxYaw, maxPitch } to watch players
	  nod                 head bob per step (degrees)
	  breathe             { joint, degrees } at rest
	  comfort             how straight a planted leg may get (0..1)
	  toe                 foot tilt for limbs with a foot part (degrees)
	  surge               lean per stud/s^2 of speed change (0.7; 0 for none)

	The body height and pitch come from the planted feet (Gait.drop), the
	limbs are bent to their feet after any clip (Gait.place), and a clip's
	extra can send a limb anywhere with rig.reach[name] = { target, pole,
	wrist } (Gait.reach).
]]
function Gait.walker(cfg)
	local W = {}
	local comfort = cfg.comfort or 0.97

	function W.setup(rig)
		Gait.rest(rig)
		rig.limbs, rig.feet, rig.reach = {}, {}, {}
		local front, back = 0, 0
		local nf, nb = 0, 0
		for name, l in pairs(cfg.limbs) do
			local leg = Gait.leg(rig, l[1], l[2], l[3], l[4])
			leg.phase, leg.front = l.phase or 0, l.front
			leg.liftScale = l.lift or 1
			rig.limbs[name] = leg
			if l.front then front += leg.hip.Z; nf += 1 else back += leg.hip.Z; nb += 1 end
		end
		-- Fore-aft distance between the two sets, for the rock.
		rig.span = if nf > 0 and nb > 0 then math.max(0.5, back / nb - front / nf) else 0
	end

	function W.base(rig, ctx, out)
		local t, dt = ctx.t, ctx.dt
		local turn = ctx.turn or 0
		local travel = ctx.speed + math.abs(turn) * (cfg.turnStep or 1.2)
		-- A faster gait (a gallop, a scurry) for some poses or past a speed.
		local fast = cfg.fast and ((cfg.fast.poses and cfg.fast.poses[ctx.pose]) or travel > (cfg.fast.speed or math.huge))
		local gait = if fast then cfg.fast else cfg
		local cycle, duty = gait.cycle or cfg.cycle, gait.duty or cfg.duty
		rig.stride = (rig.stride or 0) + dt * travel / cycle
		local p = rig.stride
		local w = math.pi * 2 * p
		local moving = Gait.spring(rig, "moving", math.clamp(travel / (cfg.full or 4), 0, 1), 3, 1, dt)
		local idle = 1 - moving
		local lean = Gait.spring(rig, "lean", math.clamp(turn * 5, -9, 9), 2.5, 0.8, dt)
		local breath = math.sin(t * 1.5 + (rig.seed or 0))
		rig.fast = fast

		-- Feet step the way it is actually going (sideways, backward), else forward.
		local d = ctx.dir
		local travelDir = if d and (d.X * d.X + d.Z * d.Z) > 0.04 then Vector3.new(d.X, 0, d.Z).Unit else Vector3.new(0, 0, -1)
		local stride = duty * cycle * moving
		local sums, counts = { 0, 0 }, { 0, 0 }
		for name, leg in pairs(rig.limbs) do
			local phase = if fast and cfg.fast.phases and cfg.fast.phases[name] then cfg.fast.phases[name] else leg.phase
			local fwd, up = Gait.step(p + phase, duty, stride, (gait.lift or cfg.lift) * leg.liftScale * moving)
			local target = Gait.foot(leg, fwd, up, 0, travelDir)
			rig.feet[name] = target
			if up == 0 then
				local i = if leg.front then 1 else 2
				sums[i] += Gait.drop(leg, target, comfort)
				counts[i] += 1
			end
		end
		local backDrop = Gait.spring(rig, "back", sums[2] / math.max(1, counts[2]), 6, 0.9, dt)
		local rock = 0
		local height = backDrop
		if rig.span > 0 then
			local frontDrop = Gait.spring(rig, "front", sums[1] / math.max(1, counts[1]), 6, 0.9, dt)
			rock = math.deg(math.atan2(frontDrop - backDrop, rig.span))
		end
		rig.rock, rig.moving, rig.w, rig.lean, rig.height = rock, moving, w, lean, height

		-- Weight: it leans into a start and rocks back on a stop (the change
		-- in speed, overshooting a little), and sinks on landing from a fall
		-- or a leap and springs back.
		local accel = (travel - (rig.lastTravel or travel)) / math.max(dt, 1 / 240)
		rig.lastTravel = travel
		local surge = Gait.spring(rig, "surge", math.clamp(accel * (cfg.surge or 0.7), -8, 8), 2.5, 0.55, dt)
		local fall = ctx.vy or 0
		local land = Gait.spring(rig, "land", 0, 2.5, 0.45, dt)
		if (rig.falling or 0) < -12 and fall > -3 then
			rig.springs.land.v -= math.clamp((-(rig.falling or 0) - 10) * 0.25, 0, 6)
		end
		rig.falling = fall
		rig.surge = surge

		local sway = cfg.sway or 3
		add(out, "Root", {
			rock + breath * 0.5 * idle - surge,
			math.sin(w) * (cfg.twist or 4) * moving + Gait.wander(t * 0.4, 1) * 4 * idle,
			math.sin(w) * sway * moving + lean + Gait.wander(t * 0.5, 2) * 2 * idle,
			Gait.wander(t * 0.5, 2) * 0.06 * idle,
			height / (rig.scale or 1) + breath * 0.02 * idle + land,
			0,
		})
		if cfg.chest then
			add(out, cfg.chest, {
				breath * (cfg.breathe or 1.8) * idle,
				-math.sin(w) * (cfg.counter or 6) * moving,
				-math.sin(w) * sway * 0.6 * moving,
			})
		end
		if cfg.head then
			local look = cfg.look or { 50, 25 }
			local yaw, pitch = Gait.look(rig, ctx, cfg.head, look[1], look[2])
			local glance = if ctx.look then 0 else Gait.wander(t * 0.35, 3) * 30 * idle
			add(out, cfg.head, {
				pitch - rock * 0.7 + surge * 0.6 + math.sin(w * 2 + 0.6) * (cfg.nod or 2) * moving - breath * 1.2 * idle,
				yaw + glance,
				-(math.sin(w) * sway * moving + lean) * 0.8,
			})
		end
	end

	function W.post(rig, _ctx, out, active)
		local taken = active and active.joints or {}
		for name, leg in pairs(rig.limbs) do
			local goal = rig.reach[name]
			if goal then
				Gait.reach(rig, out, leg, goal[1], goal[2], goal[3])
			elseif not taken[leg.upper] then
				Gait.place(rig, out, leg, rig.feet[name], if leg.foot then (cfg.toe or 0) else 0)
			end
		end
		table.clear(rig.reach)
	end

	return W
end

--[[
	A tail (or neck, or tentacle) down `names`, root first: a wave that runs
	toward the tip (each joint `lag` radians behind the one before), wider
	at the tip, swinging faster as the creature walks, and swung the other
	way by turning, a beat late, as a real tail is. `yaw` and `pitch` are
	the swing in degrees per joint; `droop` a steady pitch (+ lifts).
]]
function Gait.chain(rig, ctx, out, names, yaw: number, pitch: number?, droop: number?, lag: number?)
	local moving = rig.moving or 0
	local rate = 1.6 + 3 * moving
	rig.chainClock = (rig.chainClock or 0) + ctx.dt * rate
	local c = rig.chainClock
	local turn = Gait.spring(rig, "chainTurn", math.clamp(-(ctx.turn or 0) * 10, -25, 25), 1.6, 0.6, ctx.dt)
	local n = #names
	for i, name in ipairs(names) do
		local k = i / n
		local phase = c * math.pi - i * (lag or 0.9)
		add(out, name, {
			(droop or 0) + math.sin(phase * 0.5 + 1) * (pitch or 0) * (0.5 + k),
			math.sin(phase) * yaw * (0.6 + k * 0.8) * (0.6 + 0.6 * moving) + turn * k,
			0,
		})
	end
end

--[[
	Arms swinging with the walk: each arm swings opposite its own side's
	leg (left arm back as the left foot lands), the elbow bending more as
	the arm comes forward and lagging behind it, so the forearm trails.
	`arms` = { { upper, lower, side = -1 or 1 }, ... }; swing and bend in
	degrees, `out` holds the arms a little away from the body.
]]
function Gait.arms(rig, ctx, out, arms, swing: number, bend: number, outward: number?)
	local moving = rig.moving or 0
	local w = rig.w or 0
	local idle = 1 - moving
	local breath = math.sin(ctx.t * 1.5)
	for _, a in ipairs(arms) do
		-- +rz rolls a right-hand limb out, so "out" is +side.
		local s = math.cos(w) * a.side
		local fwd = s * swing * moving
		local elbow = Gait.spring(rig, (a.lower or a.upper) .. ".swing", bend * (0.6 + 0.4 * math.max(0, s) * moving), 4, 0.5, ctx.dt)
		add(out, a.upper, { fwd + breath * 1.5 * idle, 0, (outward or 4) * a.side * (1 + 0.3 * breath * idle) })
		if a.lower then
			add(out, a.lower, { elbow })
		end
	end
end

--[[
	Something hanging off the body that bounces with it: ears, a hat, a
	beard, a cape. A loose spring on the body's rise and fall and on the
	stride, about X (pitch) by default; `rest` its steady angle.
]]
function Gait.flop(rig, ctx, out, name: string, amount: number, rest: number?, axis: number?)
	local moving = rig.moving or 0
	local push = (rig.height or 0) * 40 + math.sin((rig.w or 0) * 2) * moving * 0.6
		+ math.sin(ctx.t * 1.3 + #name) * 0.15 * (1 - moving)
	local v = Gait.spring(rig, name .. ".flop", push * amount, 2.2, 0.35, ctx.dt)
	local value = { 0, 0, 0 }
	value[axis or 1] = (rest or 0) + v
	add(out, name, value)
end

--[[
	Smooth wandering noise in -1..1 (sums of slow sines at unrelated rates),
	for idle weight shifts and glances. `seed` keeps two uses apart.
]]
function Gait.wander(t: number, seed: number): number
	return (math.sin(t * 0.71 + seed * 1.7) + math.sin(t * 1.13 + seed * 3.1) * 0.6 + math.sin(t * 0.29 + seed * 5.3) * 0.8) / 2.4
end

return Gait
