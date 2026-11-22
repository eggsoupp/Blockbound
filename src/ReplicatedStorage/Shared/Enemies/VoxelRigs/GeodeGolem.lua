--[[
	Geode Golem: a heavy, stiff stride; the core in its chest pulses and the
	head grinds slowly side to side.

	  slam   raises both fists overhead and drives them into the ground at
	         `hit`, crystals erupting round it
	  throw  breaks a crystal off its shoulder (`grab`) and throws it at `fire`
	  punch  a straight right at `hit`
]]

local P = require(script.Parent.Player)
local Strides = require(script.Parent.Strides)
local add, clip = P.add, P.clip
local V = Vector3.new

local Golem = { voxel = 0.2 }

Golem.sockets = {
	core = { part = "Body", at = V(0, 34, -8), pivot = V(0, 26, 0) },
	rightFist = { part = "RightForearm", at = V(13, 12, -6), pivot = V(13, 27, -1) },
	leftFist = { part = "LeftForearm", at = V(-13, 12, -6), pivot = V(-13, 27, -1) },
}

function Golem.base(rig, ctx, out)
	local t = ctx.t
	local s, moving = P.gait(rig, ctx, 8, 6)
	Strides.walk(out, s, moving, { swing = 20, fold = 26, armSwing = 16 })
	add(out, "RightForearm", { 10 })
	add(out, "LeftForearm", { 10 })
	local step = math.sin(s)
	add(out, "Root", { -4 * moving, step * 4 * moving, step * 3 * moving, 0, math.abs(step) * 0.3 * moving + math.sin(t * 1.2) * 0.04, 0 })
	add(out, "Head", { math.sin(t * 0.8) * 2, math.sin(t * 0.3) * 16, 0 })
end

local REST = {}

Golem.moves = {
	slam = clip({
		marks = { hit = 0.95 },
		keys = {
			{ 0, REST },
			{ 0.65, { Root = { 12, 0, 0, 0, 0.5, 0.4 }, Head = { 14 }, ["*UpperArm"] = { 165, 0, -10 }, ["*Forearm"] = { 30 } }, "io" },
			{ 0.95, { Root = { -24, 0, 0, 0, -0.9, -1.0 }, Head = { -10 }, ["*UpperArm"] = { 50, 0, -8 }, ["*Forearm"] = { -10 }, ["*Thigh"] = { 30 }, ["*Shin"] = { -40 } }, "in" },
			{ 1.3, { Root = { -20, 0, 0, 0, -0.8, -0.9 }, ["*UpperArm"] = { 48, 0, -8 }, ["*Thigh"] = { 28 }, ["*Shin"] = { -38 } }, "lin" },
			{ 1.8, REST, "io" },
		},
	}),

	throw = clip({
		marks = { grab = 0.35, fire = 0.75 },
		keys = {
			{ 0, REST },
			{ 0.35, { Root = { 0, 20, 0 }, RightUpperArm = { 140, 0, -60 }, RightForearm = { 90 }, Head = { 0, 30, 0 } }, "io" },
			{ 0.6, { Root = { 8, 34, 0, 0, 0, 0.3 }, RightUpperArm = { 170, 0, 20 }, RightForearm = { 40 }, LeftUpperArm = { 50, 0, -20 } }, "io" },
			{ 0.75, { Root = { -14, -26, 0, 0, 0, -0.5 }, RightUpperArm = { 80, 0, -10 }, RightForearm = { 0 }, LeftUpperArm = { -10, 0, -20 }, Head = { 0, -10, 0 } }, "snap" },
			{ 1.2, REST, "io" },
		},
	}),

	punch = clip({
		marks = { hit = 0.4 },
		keys = {
			{ 0, REST },
			{ 0.25, { Root = { 4, 30, 0 }, RightUpperArm = { 40, 0, 20 }, RightForearm = { 80 } }, "io" },
			{ 0.4, { Root = { -10, -30, 0, 0, 0, -0.6 }, RightUpperArm = { 92, 0, -6 }, RightForearm = { 0 }, LeftUpperArm = { 20 } }, "snap" },
			{ 0.55, { Root = { -8, -32, 0, 0, 0, -0.5 }, RightUpperArm = { 88, 0, -6 } }, "out" },
			{ 0.95, REST, "io" },
		},
	}),
}

return Golem
