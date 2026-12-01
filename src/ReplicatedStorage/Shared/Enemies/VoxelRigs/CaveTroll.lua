--[[
	Cave Troll: a hunched, lumbering walk, knuckles low, the spiked club
	dragged in the right hand; standing, it breathes through its jaw and
	stares about.

	  smash    heaves the club overhead and brings it down at `hit`
	  boulder  digs both hands into the floor at `grab`, lifts a boulder
	           overhead and throws it at `fire`
	  pound    raises both fists and hammers the ground at `hit`; rubble
	           falls round you from `rubble`
	  swipe    a backhand of the left fist at `hit`

	A negative Root pitch hunches it forward. The club points forward from
	the hand at rest; its pitch adds to the arm's.
]]

local P = require(script.Parent.Player)
local Strides = require(script.Parent.Strides)
local add, clip = P.add, P.clip
local V = Vector3.new

local Troll = { voxel = 0.2 }

Troll.sockets = {
	clubTip = { part = "Club", at = V(20, 13, -34), pivot = V(20, 11, -5) },
	rightHand = { part = "RightForearm", at = V(20, 11, -5), pivot = V(19, 32, -2) },
	leftHand = { part = "LeftForearm", at = V(-20, 11, -5), pivot = V(-19, 32, -2) },
	mouth = { part = "Head", at = V(0, 54, -19), pivot = V(0, 54, -8) },
}

function Troll.base(rig, ctx, out)
	local t = ctx.t
	local s, moving = P.gait(rig, ctx, 10, 7)
	Strides.walk(out, s, moving, { swing = 20, fold = 30, armSwing = 14 })
	local step = math.sin(s)
	add(out, "Root", { -6 * moving, step * 4 * moving, step * 5 * moving, 0, math.abs(step) * 0.3 * moving + math.sin(t * 0.9) * 0.06, 0 })
	add(out, "Head", { math.sin(t * 0.7) * 4, math.sin(t * 0.4) * 18, 0 })
	add(out, "Jaw", { -4 - math.abs(math.sin(t * 0.9)) * 6 })
	add(out, "RightForearm", { 25 })
	add(out, "Club", { -10 })
end

local REST = {}

local SMASHED = {
	Root = { -20, -15, 0, 0, -0.9, -0.8 },
	RightUpperArm = { 70, 0, -5 }, RightForearm = { 10 }, Club = { -80 },
	LeftUpperArm = { -10, 0, -20 }, Head = { -8 }, Jaw = { -30 },
	["*Thigh"] = { 40 }, ["*Shin"] = { -45 },
}

local POUNDED = {
	Root = { -25, 0, 0, 0, -1.0, -0.8 },
	["*UpperArm"] = { 40, 0, 12 }, ["*Forearm"] = { 15 },
	Head = { -10 }, Jaw = { -35 },
	["*Thigh"] = { 45 }, ["*Shin"] = { -50 },
}

Troll.moves = {
	smash = clip({
		marks = { hit = 0.9 },
		keys = {
			{ 0, REST },
			{ 0.6, { Root = { 8, 20, 0, 0, 0.3, 0.4 }, RightUpperArm = { 170, 0, 5 }, RightForearm = { 40 }, Club = { 0 }, LeftUpperArm = { 40, 0, -20 }, Head = { 12 }, Jaw = { -20 } }, "io" },
			{ 0.9, SMASHED, "in" },
			{ 1.5, SMASHED, "lin" },
			{ 2.0, REST, "io" },
		},
	}),

	boulder = clip({
		marks = { grab = 0.6, fire = 1.25 },
		keys = {
			{ 0, REST },
			{ 0.6, { Root = { -32, 0, 0, 0, -1.0, -0.8 }, ["*UpperArm"] = { 15, 0, -8 }, ["*Forearm"] = { 10 }, ["*Thigh"] = { 50 }, ["*Shin"] = { -60 }, Head = { 25 } }, "io" },
			{ 0.95, { Root = { 10, 0, 0, 0, 0.3, 0.4 }, ["*UpperArm"] = { 175, 0, -15 }, ["*Forearm"] = { 30 }, Head = { 20 }, Jaw = { -15 } }, "io" },
			{ 1.25, { Root = { -15, 0, 0, 0, -0.3, -0.6 }, ["*UpperArm"] = { 70, 0, -10 }, ["*Forearm"] = { 0 }, Head = { -10 }, Jaw = { -30 } }, "snap" },
			{ 1.8, REST, "io" },
		},
	}),

	pound = clip({
		marks = { hit = 1.0, rubble = 1.2 },
		keys = {
			{ 0, REST },
			{ 0.7, { Root = { 10, 0, 0, 0, 0.4, 0.4 }, ["*UpperArm"] = { 160, 0, 20 }, ["*Forearm"] = { 30 }, Head = { 20 }, Jaw = { -35 } }, "io" },
			{ 1.0, POUNDED, "in" },
			{ 1.6, POUNDED, "lin" },
			{ 2.1, REST, "io" },
		},
		extra = function(out, t)
			if t > 1.0 and t < 1.6 then
				add(out, "Head", { 0, math.sin(t * 28) * 8, 0 })
			end
		end,
	}),

	swipe = clip({
		marks = { hit = 0.45 },
		keys = {
			{ 0, REST },
			{ 0.3, { Root = { 0, -35, 0, 0, -0.1, 0 }, LeftUpperArm = { 0, 40, -80 }, LeftForearm = { 10 }, Head = { 0, -15, 0 } }, "io" },
			{ 0.45, { Root = { -6, 40, 0, 0, -0.2, -0.3 }, LeftUpperArm = { 0, -60, -75 }, LeftForearm = { 0 }, Head = { 0, 15, 0 } }, "snap" },
			{ 0.6, { Root = { -4, 50, 0, 0, -0.1, -0.2 }, LeftUpperArm = { 0, -80, -65 }, LeftForearm = { 6 } }, "out" },
			{ 1.0, REST, "io" },
		},
	}),
}

return Troll
