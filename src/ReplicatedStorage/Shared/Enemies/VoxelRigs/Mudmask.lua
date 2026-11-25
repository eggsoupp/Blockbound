--[[
	Mudmask (designs/Mudmask.pl): a bouncy, springy trot with a bob on every
	step, the spear held upright at its side; standing, it sways to a beat
	only it hears, the masked head bobbing on it.

	  thrust  spear dropped level and drawn back (0-0.25s), stabbed out at
	          `hit` (0.38s)
	  leap    crouches, leaps in between `go` and `stop` with the spear
	          raised in both hands, and stabs down as it lands (`hit`)
]]

local P = require(script.Parent.Player)
local B = require(script.Parent.Biped)
local add, clip = P.add, P.clip
local V = Vector3.new

local H = 5.6
local cfg = {
	voxel = 0.2, height = H,
	legs = { L = { "LeftThigh", "LeftShin" }, R = { "RightThigh", "RightShin" } },
	cycle = 2.4, duty = 0.5, lift = 0.55, full = 6, sway = 4, twist = 8, counter = 10, nod = 5,
	chest = "Torso", head = "Head", look = { 60, 25 },
	arms = { L = { "LeftUpperArm", "LeftForearm" }, R = { "RightUpperArm", "RightForearm" } },
	swing = 22, bend = 16, outward = 6,
}
function cfg.extra(rig, ctx, out)
	local moving = rig.moving or 0
	local idle = 1 - moving
	local t = ctx.t
	local w = rig.w or 0
	-- A spring in every step.
	add(out, "Root", { 0, 0, 0, 0, math.abs(math.sin(w)) * 0.07 * H * moving, 0 })
	-- Swaying to a beat at rest, the head bobbing on it.
	local beat = math.sin(t * 3.2)
	add(out, "Torso", { -4, 0, beat * 6 * idle })
	add(out, "Head", { math.abs(beat) * 8 * idle, 0, -beat * 4 * idle })
	add(out, "Root", { 0, 0, -beat * 2 * idle, 0, -math.abs(beat) * 0.015 * H * idle, 0 })
	-- The spear upright in the right fist.
	add(out, "RightUpperArm", { 18, 0, 8 })
	add(out, "RightForearm", { 50 })
	add(out, "Spear", { -50 })
end

local Mask = B.make(cfg)
Mask.voxel = 0.2

Mask.sockets = {
	tip = { part = "Spear", at = V(5.6, 28, -1.3), pivot = V(5.6, 8.7, -1.3) },
	mask = { part = "Head", at = V(0, 23, -4.6), pivot = V(0, 19.6, 0) },
}

local REST = {}

Mask.moves = {
	thrust = clip({
		marks = { hit = 0.38 },
		keys = {
			{ 0, REST },
			{ 0.25, { Root = { 6, -20, 0, 0.02 * H, 0, 0.06 * H }, Torso = { 6, -28, 0 }, Head = { -4, 20, 0 },
				RightUpperArm = { -10, 0, 30 }, RightForearm = { 100 }, Spear = { -95 },
				LeftUpperArm = { 50, 0, -20 }, LeftForearm = { 40 } }, "io" },
			{ 0.38, { Root = { -10, 18, 0, -0.02 * H, -0.04 * H, -0.16 * H }, Torso = { -14, 24, 0 }, Head = { 10, -14, 0 },
				RightUpperArm = { 85, 0, 6 }, RightForearm = { 6 }, Spear = { -88 },
				LeftUpperArm = { -30, 0, -30 }, LeftForearm = { 20 } }, "snap" },
			{ 0.52, { Root = { -8, 16, 0, -0.02 * H, -0.04 * H, -0.14 * H }, Torso = { -12, 22, 0 }, Head = { 8, -12, 0 },
				RightUpperArm = { 80, 0, 6 }, RightForearm = { 10 }, Spear = { -88 },
				LeftUpperArm = { -26, 0, -30 }, LeftForearm = { 20 } }, "out" },
			{ 0.85, REST, "io" },
		},
	}),
	leap = clip({
		marks = { go = 0.32, stop = 0.62, hit = 0.66 },
		keys = {
			{ 0, REST },
			{ 0.3, { Root = { -10, 0, 0, 0, -0.16 * H, 0.04 * H }, Torso = { -16, 0, 0 }, Head = { 18, 0, 0 },
				RightUpperArm = { 150, 0, 20 }, RightForearm = { 40 }, Spear = { -160 },
				LeftUpperArm = { 140, 0, -10 }, LeftForearm = { 50 } }, "io" },
			{ 0.4, { Root = { -14, 0, 0, 0, 0.14 * H, 0 }, Torso = { 6, 0, 0 }, Head = { 0, 0, 0 },
				["*Thigh"] = { 50 }, ["*Shin"] = { -80 },
				RightUpperArm = { 175, 0, 10 }, RightForearm = { 30 }, Spear = { -175 },
				LeftUpperArm = { 170, 0, -10 }, LeftForearm = { 40 } }, "snap" },
			{ 0.6, { Root = { -14, 0, 0, 0, 0.1 * H, 0 }, Torso = { 8, 0, 0 },
				["*Thigh"] = { 40 }, ["*Shin"] = { -60 },
				RightUpperArm = { 178, 0, 10 }, RightForearm = { 30 }, Spear = { -178 },
				LeftUpperArm = { 172, 0, -10 }, LeftForearm = { 40 } }, "lin" },
			{ 0.66, { Root = { -20, 0, 0, 0, -0.18 * H, -0.06 * H }, Torso = { -24, 0, 0 }, Head = { 20, 0, 0 },
				RightUpperArm = { 60, 0, 10 }, RightForearm = { 30 }, Spear = { -120 },
				LeftUpperArm = { 55, 0, -10 }, LeftForearm = { 40 } }, "in" },
			{ 1.05, REST, "io" },
		},
	}),
}

return Mask
