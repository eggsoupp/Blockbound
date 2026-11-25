--[[
	Mudmask Brute (designs/MudmaskBrute.pl): broad and heavy, a stomping
	gait, the maul carried across its body in both hands; standing, it rolls
	its shoulders and taps the maul's haft against its palm.

	  slam    maul heaved overhead (0-0.7s), brought down at `hit` (0.85s)
	  swing   wound back to the right (0-0.35s), swung across at `hit` (0.5s)
	  charge  lowers its shoulder and runs you down between `go` and `stop`
]]

local P = require(script.Parent.Player)
local B = require(script.Parent.Biped)
local add, clip = P.add, P.clip
local V = Vector3.new

local H = 11.1
local cfg = {
	voxel = 0.2, height = H,
	legs = { L = { "LeftThigh", "LeftShin" }, R = { "RightThigh", "RightShin" } },
	cycle = 4.6, duty = 0.62, lift = 0.6, full = 4.5, sway = 6, twist = 6, counter = 8, nod = 3,
	chest = "Torso", head = "Head", look = { 45, 20 },
	arms = { L = { "LeftUpperArm", "LeftForearm" }, R = { "RightUpperArm", "RightForearm" } },
	swing = 8, bend = 8, outward = 6,
}
function cfg.extra(rig, ctx, out)
	local moving = rig.moving or 0
	local idle = 1 - moving
	local t = ctx.t
	-- Shoulders rolling at rest.
	local roll = math.sin(t * 0.9)
	add(out, "Torso", { -4, roll * 4 * idle, roll * 3 * idle })
	-- The maul carried across the body: the right hand low on the haft, the
	-- left taking the head's weight in front, tapping the haft at rest.
	local tap = math.max(0, math.sin(t * 2.6)) ^ 3
	add(out, "RightUpperArm", { 30, 30, 0 })
	add(out, "RightForearm", { 50 })
	add(out, "Maul", { 0, 40, -10 })
	add(out, "LeftUpperArm", { 40 + tap * 8 * idle, -20, 0 })
	add(out, "LeftForearm", { 70 + tap * 12 * idle })
end

local Brute = B.make(cfg)
Brute.voxel = 0.2

Brute.sockets = {
	maul = { part = "Maul", at = V(14.4, 14.4, -21), pivot = V(14.4, 14.4, -2) },
	mask = { part = "Head", at = V(0, 42, -8), pivot = V(0, 38.6, -1) },
}

local REST = {}
local HIGH = {
	Root = { 14, 0, 0, 0, 0.03 * H, 0.04 * H }, Torso = { 16, 0, 0 }, Head = { -10, 0, 0 },
	RightUpperArm = { 172, 0, 10 }, RightForearm = { 40 }, Maul = { -30, 0, 0 },
	LeftUpperArm = { 168, 20, -10 }, LeftForearm = { 50 },
}
local DOWN = {
	Root = { -16, 0, 0, 0, -0.08 * H, -0.1 * H }, Torso = { -30, 0, 0 }, Head = { 22, 0, 0 },
	RightUpperArm = { 45, 0, 0 }, RightForearm = { 0 }, Maul = { 20, 0, 0 },
	LeftUpperArm = { 45, 20, 0 }, LeftForearm = { 10 },
}

Brute.moves = {
	slam = clip({
		marks = { hit = 0.85 },
		keys = {
			{ 0, REST },
			{ 0.62, HIGH, "io" },
			{ 0.72, HIGH, "lin" },
			{ 0.85, DOWN, "in" },
			{ 1.25, DOWN, "lin" },
			{ 1.75, REST, "io" },
		},
	}),
	swing = clip({
		marks = { hit = 0.5 },
		keys = {
			{ 0, REST },
			{ 0.35, { Root = { 0, -22, 0 }, Torso = { 4, -42, 0 }, Head = { 0, 26, 0 },
				RightUpperArm = { 88, -75, 0 }, RightForearm = { 20 }, Maul = { 0, 0, 0 },
				LeftUpperArm = { 80, -60, 0 }, LeftForearm = { 40 } }, "io" },
			{ 0.5, { Root = { -4, 26, 0, 0, -0.02 * H, -0.05 * H }, Torso = { -8, 42, 0 }, Head = { 6, -22, 0 },
				RightUpperArm = { 82, 55, 0 }, RightForearm = { 6 }, Maul = { 0, 0, 0 },
				LeftUpperArm = { 76, 70, 0 }, LeftForearm = { 30 } }, "snap" },
			{ 0.72, { Root = { -4, 32, 0, 0, -0.02 * H, -0.05 * H }, Torso = { -8, 48, 0 }, Head = { 6, -24, 0 },
				RightUpperArm = { 74, 76, 0 }, RightForearm = { 14 }, Maul = { 0, 0, 0 },
				LeftUpperArm = { 70, 85, 0 }, LeftForearm = { 30 } }, "out" },
			{ 1.15, REST, "io" },
		},
	}),
	charge = clip({
		marks = { go = 0.45, stop = 1.25 },
		keys = {
			{ 0, REST },
			{ 0.4, { Root = { -20, 10, 0, 0, -0.06 * H, 0 }, Torso = { -24, 20, 0 }, Head = { 26, -14, 0 },
				LeftUpperArm = { 60, -30, -20 }, LeftForearm = { 80 } }, "io" },
			{ 1.25, { Root = { -22, 12, 0, 0, -0.06 * H, 0 }, Torso = { -26, 22, 0 }, Head = { 28, -14, 0 },
				LeftUpperArm = { 60, -30, -20 }, LeftForearm = { 80 } }, "lin" },
			{ 1.6, REST, "io" },
		},
		extra = function(out, t)
			if t > 0.45 and t < 1.25 then
				-- Pounding along: a bob on each stride.
				add(out, "Root", { 0, 0, math.sin(t * 18) * 4, 0, math.abs(math.sin(t * 18)) * 0.04 * H, 0 })
			end
		end,
	}),
}

return Brute
