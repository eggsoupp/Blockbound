--[[
	Lizard warrior (rig/rigs/LizardWarrior.pl), animated around its own
	rest pose rather than the Biped generators' hanging arms: both upper
	arms stick straight out to the sides; the RIGHT forearm stands straight
	up, its sickle (Scimitar) curling over the head; the LEFT forearm points
	forward, its blade (Spear) held across the front. It walks low on bent
	legs with a guard bob in both blades, the long tail balancing it.

	Joint axes (model frame at rest): for an arm pointing out along X, +ry
	swings it forward (right arm) / back (left arm) and +rz lifts the right
	one (+rz LOWERS the left one); for the upright right forearm +rx tips the blade back over the
	shoulder; for the forward left forearm +rx lifts its tip and +ry turns it
	out to the left.

	  combo  right sickle hooked back (0-0.3s), chopped down across at 0.35s;
	         left blade drawn out wide, swept across low at 0.62s
	  sweep  crouch and twist, the tail lashed round at 0.25s
	  leap   in the air: both blades up, legs drawn under
]]
local P = require(script.Parent.Player)
local B = require(script.Parent.Biped)
local G = require(script.Parent.Gait)
local clip, add = P.clip, P.add

local H = 4.75
local cfg = {
	voxel = 0.065, height = H,
	legs = { L = { "LeftThigh", "LeftShin", "LeftFoot" }, R = { "RightThigh", "RightShin", "RightFoot" } },
	cycle = 2.6, duty = 0.6, lift = 0.32, full = 5, sway = 4, twist = 9, counter = 9,
	chest = "Chest", head = "Head", look = { 55, 20 }, nod = 3,
	tail = { "Tail1", "Tail2", "Tail3" }, tailYaw = 12, tailDroop = 2,
}

--[[
	The blades on guard: the sickle rocks back and forth with the steps and
	the off blade bobs, both breathing at rest; a slow hiss of the jaw now
	and then.
]]
function cfg.extra(rig, ctx, out)
	local moving = rig.moving or 0
	local idle = 1 - moving
	local w = rig.w or 0
	local t = ctx.t
	local breath = math.sin(t * 1.5)
	add(out, "RightUpperArm", { 0, math.sin(w) * 6 * moving, -4 + breath * 2 * idle })
	add(out, "RightForearm", { -math.sin(w) * 10 * moving + breath * 3 * idle })
	add(out, "LeftUpperArm", { 0, math.sin(w) * 6 * moving, 4 - breath * 2 * idle })
	add(out, "LeftForearm", { math.cos(w) * 6 * moving - breath * 2 * idle, G.wander(t * 0.5, 4) * 6 * idle, 0 })
	add(out, "Scimitar", { G.spring(rig, "scimitar", math.sin(w) * 6 * moving, 3, 0.4, ctx.dt) })
	local hiss = math.max(0, G.wander(t * 0.3, 9) - 0.6) * 2.5
	add(out, "Jaw", { -12 * hiss * idle })
	-- Walks crouched, the hips a little lower and pitched forward.
	add(out, "Root", { -4 * moving, 0, 0, 0, -0.03 * H * moving, 0 })
	add(out, "Chest", { -6 * moving, 0, 0 })
end

local Lizard = B.make(cfg)

-- Keys for the two blades (see the axis note at the top).
local REST = {}
local HOOK = { -- right sickle drawn back behind the head, weight back
	Root = { 5, -14, 0, 0.04 * H, 0, 0.04 * H },
	Chest = { 8, -18, -4 },
	Head = { -6, 14, 0 },
	RightUpperArm = { 0, -22, 22 },
	RightForearm = { 55, 0, 0 },
	Scimitar = { 20 },
	LeftUpperArm = { 0, -10, -6 },
	LeftForearm = { 10, 15, 0 },
	Jaw = { -10 },
}
local CHOP = { -- driven forward and down across the body
	Root = { -8, 16, 0, -0.02 * H, -0.05 * H, -0.1 * H },
	Chest = { -14, 22, 4 },
	Head = { 8, -12, 0 },
	RightUpperArm = { 0, 50, -28 },
	RightForearm = { -105, 0, 0 },
	Scimitar = { -25 },
	LeftUpperArm = { 0, 12, -6 },
	LeftForearm = { 5, -10, 0 },
	Jaw = { -22 },
}
local CHOP_HELD = {
	Root = { -7, 14, 0, -0.02 * H, -0.05 * H, -0.09 * H },
	Chest = { -12, 20, 4 },
	Head = { 6, -10, 0 },
	RightUpperArm = { 0, 46, -26 },
	RightForearm = { -96, 0, 0 },
	Scimitar = { -18 },
	LeftUpperArm = { 0, 8, -4 },
	LeftForearm = { 8, -6, 0 },
	Jaw = { -18 },
}
local DRAW = { -- the off blade drawn out wide to the left, low
	Root = { -4, 20, 0, -0.03 * H, -0.06 * H, -0.06 * H },
	Chest = { -8, 30, 0 },
	Head = { 4, -18, 0 },
	RightUpperArm = { 0, 30, -10 },
	RightForearm = { -60, 0, 0 },
	Scimitar = { -10 },
	LeftUpperArm = { 0, 30, 8 },
	LeftForearm = { -18, 55, 0 },
	Jaw = { -14 },
}
local SWEEP = { -- swept across low to the right, the hips turning through
	Root = { -6, -18, 0, 0.02 * H, -0.07 * H, -0.08 * H },
	Chest = { -10, -30, 2 },
	Head = { 6, 16, 0 },
	RightUpperArm = { 0, 8, 6 },
	RightForearm = { -30, 0, 0 },
	Scimitar = { 0 },
	LeftUpperArm = { 0, -38, 6 },
	LeftForearm = { -22, -70, 0 },
	Jaw = { -20 },
}
local SWEEP_HELD = {
	Root = { -5, -20, 0, 0.02 * H, -0.06 * H, -0.07 * H },
	Chest = { -8, -32, 2 },
	Head = { 5, 15, 0 },
	RightUpperArm = { 0, 6, 4 },
	RightForearm = { -24, 0, 0 },
	LeftUpperArm = { 0, -42, 4 },
	LeftForearm = { -18, -78, 0 },
	Jaw = { -16 },
}

-- A tail curled the other way first, then whipped round (yaw per joint).
local function tail(y1, y2, y3, droop)
	return { Tail1 = { droop or -4, y1, 0 }, Tail2 = { 0, y2, 0 }, Tail3 = { 0, y3, 0 } }
end
local function merge(a, b)
	local t = {}
	for k, v in pairs(a) do t[k] = v end
	for k, v in pairs(b) do t[k] = v end
	return t
end

local legs = cfg.legs
local TUCK = {
	[legs.L[1]] = { 55 }, [legs.R[1]] = { 40 },
	[legs.L[2]] = { -75 }, [legs.R[2]] = { -60 },
}

Lizard.moves = {
	combo = clip({
		keys = {
			{ 0, REST },
			{ 0.28, HOOK, "io" },
			{ 0.35, CHOP, "snap" },
			{ 0.44, CHOP_HELD, "out" },
			{ 0.56, DRAW, "io" },
			{ 0.62, SWEEP, "snap" },
			{ 0.74, SWEEP_HELD, "out" },
			{ 0.95, REST, "io" },
		},
	}),

	-- Tail lash at 0.25s (Creatures.LizardWarrior lashWindup), 0.6s in all.
	sweep = clip({
		keys = {
			{ 0, REST },
			{ 0.2, merge(tail(-35, -30, -25), {
				Root = { -6, 28, 0, 0, -0.05 * H, 0 }, Chest = { -6, 14, 0 }, Head = { 6, -18, 0 },
				RightUpperArm = { 0, 0, 14 }, LeftUpperArm = { 0, 0, -14 },
			}), "io" },
			{ 0.25, merge(tail(-20, -10, 0), {
				Root = { -6, 5, 0, 0, -0.06 * H, 0 }, Chest = { -6, 4, 0 }, Head = { 6, -8, 0 },
			}), "lin" },
			{ 0.38, merge(tail(48, 44, 40), {
				Root = { -4, -38, 0, 0, -0.05 * H, 0 }, Chest = { -4, -14, 0 }, Head = { 4, 20, 0 },
				RightUpperArm = { 0, 0, 20 }, LeftUpperArm = { 0, 0, -20 },
			}), "snap" },
			{ 0.48, merge(tail(30, 34, 40), {
				Root = { -3, -24, 0, 0, -0.03 * H, 0 }, Chest = { -2, -8, 0 }, Head = { 2, 12, 0 },
			}), "out" },
			{ 0.6, REST, "io" },
		},
	}),

	-- Airborne (Creatures.LizardWarrior leapWindup, the hop's lunge).
	leap = clip({
		blendIn = 0.12,
		keys = {
			{ 0, merge(TUCK, {
				Root = { -14, 0, 0 }, Chest = { -6, 0, 0 }, Head = { 10, 0, 0 },
				RightUpperArm = { 0, 10, 30 }, RightForearm = { 20, 0, 0 }, Scimitar = { 15 },
				LeftUpperArm = { 0, 10, -30 }, LeftForearm = { 70, 0, 0 },
				Tail1 = { -10, 0, 0 }, Tail2 = { -8, 0, 0 }, Tail3 = { -6, 0, 0 }, Jaw = { -20 },
			}) },
		},
	}),
}
return Lizard
