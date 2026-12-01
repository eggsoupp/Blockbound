--[[
	Rimeback Yeti: a lumbering ape walk, knuckles low and arms swinging
	against the legs; standing, it breathes heavily and scans about.

	  hurl   squats and digs both hands into the snow (`grab`), heaves a
	         boulder overhead and throws it at `throw`
	  pound  beats its chest twice (`thump1`, `thump2`) with a roar, leaps a
	         little and slams both fists into the ground at `slam`
	  swipe  a raking backhand of the right claw at `hit`
]]

local P = require(script.Parent.Player)
local add, clip = P.add, P.clip
local V = Vector3.new

local Yeti = { voxel = 0.2 }

Yeti.sockets = {
	rightHand = { part = "RightForearm", at = V(14, 14, -5), pivot = V(14, 32, -1) },
	leftHand = { part = "LeftForearm", at = V(-14, 14, -5), pivot = V(-14, 32, -1) },
	chest = { part = "Body", at = V(0, 40, -10), pivot = V(0, 26, 0) },
	mouth = { part = "Head", at = V(0, 47, -12), pivot = V(0, 47, -5) },
}

function Yeti.base(rig, ctx, out)
	local t = ctx.t
	local s, moving = P.gait(rig, ctx, 8, 8)
	local step = math.sin(s)
	add(out, "RightThigh", { step * 26 * moving })
	add(out, "LeftThigh", { -step * 26 * moving })
	add(out, "RightShin", { -math.max(0, math.cos(s)) * 38 * moving })
	add(out, "LeftShin", { -math.max(0, -math.cos(s)) * 38 * moving })
	add(out, "RightUpperArm", { -step * 26 * moving + math.sin(t * 1.2) * 3, 0, 6 })
	add(out, "LeftUpperArm", { step * 26 * moving + math.sin(t * 1.2 + 0.7) * 3, 0, -6 })
	add(out, "RightForearm", { 12 + math.max(0, step) * 16 * moving })
	add(out, "LeftForearm", { 12 + math.max(0, -step) * 16 * moving })

	local breathe = math.sin(t * 1.6)
	add(out, "Root", { -8 * moving + breathe * 1.5, step * 5 * moving, step * 3 * moving, 0, math.abs(step) * 0.45 * moving + breathe * 0.08, 0 })
	add(out, "Head", { 4 * moving + breathe * 2, math.sin(t * 0.33) * 20 * (1 - moving), 0 })
	add(out, "Jaw", { -(0.5 + 0.5 * breathe) * 6 })
end

local REST = {}

Yeti.moves = {
	hurl = clip({
		marks = { grab = 0.45, throw = 1.05 },
		keys = {
			{ 0, REST },
			{ 0.45, {
				Root = { -28, 0, 0, 0, -1.0, -0.4 },
				Head = { -10, 0, 0 },
				["*UpperArm"] = { 55, 0, -6 },
				["*Forearm"] = { 20 },
				["*Thigh"] = { 50 },
				["*Shin"] = { -60 },
			}, "io" },
			{ 0.85, {
				Root = { 14, 0, 0, 0, 0.3, 0.3 },
				Head = { 18, 0, 0 },
				Jaw = { -20 },
				["*UpperArm"] = { 168, 0, -14 },
				["*Forearm"] = { 40 },
			}, "io" },
			{ 1.05, {
				Root = { -18, 0, 0, 0, -0.3, -0.8 },
				Head = { -8, 0, 0 },
				Jaw = { -30 },
				["*UpperArm"] = { 70, 0, -8 },
				["*Forearm"] = { 0 },
				RightThigh = { -20 },
				LeftThigh = { 30 },
			}, "snap" },
			{ 1.6, REST, "io" },
		},
	}),

	pound = clip({
		marks = { thump1 = 0.35, thump2 = 0.6, slam = 1.25 },
		keys = {
			{ 0, REST },
			{ 0.25, { Root = { 10, 0, 0 }, Head = { 20, 0, 0 }, Jaw = { -30 }, RightUpperArm = { 80, 0, -50 }, RightForearm = { 100 }, LeftUpperArm = { 40, 0, -40 }, LeftForearm = { 70 } }, "io" },
			{ 0.35, { Root = { 14, 0, 0 }, Head = { 24, 0, 0 }, Jaw = { -36 }, RightUpperArm = { 60, 0, -62 }, RightForearm = { 112 }, LeftUpperArm = { 80, 0, -50 }, LeftForearm = { 100 } }, "snap" },
			{ 0.6, { Root = { 14, 0, 0 }, Head = { 26, 0, 0 }, Jaw = { -38 }, LeftUpperArm = { 60, 0, -62 }, LeftForearm = { 112 }, RightUpperArm = { 80, 0, -50 }, RightForearm = { 100 } }, "snap" },
			{ 0.95, { Root = { 10, 0, 0, 0, 1.6, 0 }, Head = { 10, 0, 0 }, Jaw = { -20 }, ["*UpperArm"] = { 170, 0, 10 }, ["*Forearm"] = { 20 }, ["*Thigh"] = { 20 }, ["*Shin"] = { -40 } }, "out" },
			{ 1.25, { Root = { -26, 0, 0, 0, -1.1, -0.6 }, Head = { -10, 0, 0 }, Jaw = { -10 }, ["*UpperArm"] = { 60, 0, 0 }, ["*Forearm"] = { -10 }, ["*Thigh"] = { 48 }, ["*Shin"] = { -56 } }, "in" },
			{ 1.55, { Root = { -22, 0, 0, 0, -0.9, -0.5 }, ["*UpperArm"] = { 58, 0, 0 }, ["*Thigh"] = { 44 }, ["*Shin"] = { -52 } }, "lin" },
			{ 2.1, REST, "io" },
		},
	}),

	swipe = clip({
		marks = { hit = 0.42 },
		keys = {
			{ 0, REST },
			{ 0.28, { Root = { 0, 30, 0 }, RightUpperArm = { 130, 0, 60 }, RightForearm = { 40 }, Head = { 0, -14, 0 }, Jaw = { -18 } }, "io" },
			{ 0.42, { Root = { -10, -34, 0 }, RightUpperArm = { 50, 0, -40 }, RightForearm = { 10 }, Head = { -6, 14, 0 }, Jaw = { -26 } }, "snap" },
			{ 0.62, { Root = { -10, -40, 0 }, RightUpperArm = { 30, 0, -46 }, RightForearm = { 20 } }, "out" },
			{ 1.0, REST, "io" },
		},
	}),
}

return Yeti
