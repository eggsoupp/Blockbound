--[[
	Frost Titan: a giant's slow stride, the glacier club held low in the
	right hand; standing, it breathes and looks about.

	  smash  hauls the club overhead and brings it down at `hit`; an ice
	         wave runs out along the ground from `wave`
	  hail   raises the club to the sky at `raise`; icicles are called down
	         at `call`
	  roar   rears and breathes a freezing gale between `start` and `stop`
	  stomp  lifts the right foot and stamps at `hit`

	The root is the hips; the torso leans on its own joint (negative pitch
	= forward). The club rides the right forearm and points forward at rest.
]]

local P = require(script.Parent.Player)
local Strides = require(script.Parent.Strides)
local add, addBoth, clip = P.add, P.addBoth, P.clip
local V = Vector3.new

local Titan = { voxel = 0.2 }

Titan.sockets = {
	clubTip = { part = "Club", at = V(21, 26, -40), pivot = V(21, 33, -5) },
	mouth = { part = "Head", at = V(0, 79, -12), pivot = V(0, 76, -4) },
	chest = { part = "Torso", at = V(0, 60, -14), pivot = V(0, 44, 0) },
	rightHand = { part = "RightForearm", at = V(21, 33, -5), pivot = V(20, 52, -2) },
	leftHand = { part = "LeftForearm", at = V(-21, 33, -5), pivot = V(-20, 52, -2) },
}

function Titan.base(rig, ctx, out)
	local t = ctx.t
	local s, moving = P.gait(rig, ctx, 12, 6)
	Strides.walk(out, s, moving, { swing = 18, fold = 26, armSwing = 12 })
	local step = math.sin(s)
	add(out, "Root", { 0, step * 3 * moving, step * 3 * moving, 0, math.abs(step) * 0.3 * moving + math.sin(t * 0.8) * 0.06, 0 })
	add(out, "Torso", { -3 + math.sin(t * 0.8) * 1.5, -step * 4 * moving, 0 })
	add(out, "Head", { math.sin(t * 0.6) * 3, math.sin(t * 0.3) * 14, 0 })
	addBoth(out, "Forearm", { 14 })
	add(out, "Club", { -24 })
end

local REST = {}

local SMASHED = {
	Root = { 0, -10, 0, 0, -1.0, -0.6 }, Torso = { -30, -10, 0 },
	RightUpperArm = { 60, 0, -6 }, RightForearm = { 10 }, Club = { -55 },
	LeftUpperArm = { -10, 0, -15 }, Head = { -10 },
	["*Thigh"] = { 35 }, ["*Shin"] = { -45 },
}

local BREATH = { Torso = { -14 }, Head = { -8 }, ["*UpperArm"] = { -10, 0, 55 }, ["*Forearm"] = { 40 }, Club = { -40 } }

Titan.moves = {
	smash = clip({
		marks = { hit = 0.95, wave = 1.05 },
		keys = {
			{ 0, REST },
			{ 0.65, { Root = { 0, 15, 0, 0, 0.2, 0.4 }, Torso = { 12, 20, 0 }, RightUpperArm = { 170, 0, 10 }, RightForearm = { 25 }, Club = { 10 }, LeftUpperArm = { 40, 0, -10 }, Head = { 10 } }, "io" },
			{ 0.95, SMASHED, "in" },
			{ 1.5, SMASHED, "lin" },
			{ 2.0, REST, "io" },
		},
	}),

	hail = clip({
		marks = { raise = 0.6, call = 0.9 },
		keys = {
			{ 0, REST },
			{ 0.6, { Torso = { 14 }, RightUpperArm = { 175, 0, 6 }, RightForearm = { 0 }, Club = { -85 }, Head = { 30 }, LeftUpperArm = { 20, 0, -30 } }, "io" },
			{ 0.9, { Torso = { 18 }, RightUpperArm = { 180, 0, 0 }, RightForearm = { 0 }, Club = { -90 }, Head = { 35 }, LeftUpperArm = { 30, 0, -40 } }, "lin" },
			{ 1.6, { Torso = { 16 }, RightUpperArm = { 178, 0, 2 }, RightForearm = { 0 }, Club = { -88 }, Head = { 30 }, LeftUpperArm = { 25, 0, -35 } }, "lin" },
			{ 2.1, REST, "io" },
		},
		extra = function(out, t)
			if t > 0.9 and t < 1.6 then
				add(out, "RightUpperArm", { math.sin(t * 38) * 1.5, 0, 0 })
			end
		end,
	}),

	roar = clip({
		marks = { start = 0.7, stop = 2.2 },
		keys = {
			{ 0, REST },
			{ 0.55, { Torso = { 16 }, Head = { 25 }, ["*UpperArm"] = { 30, 0, 30 }, ["*Forearm"] = { 50 } }, "io" },
			{ 0.7, BREATH, "snap" },
			{ 2.2, BREATH, "lin" },
			{ 2.6, REST, "io" },
		},
		extra = function(out, t)
			if t > 0.7 and t < 2.2 then
				add(out, "Head", { 0, math.sin(t * 2.4) * 16, 0 })
			end
		end,
	}),

	stomp = clip({
		marks = { hit = 0.75 },
		keys = {
			{ 0, REST },
			{ 0.5, { Root = { 0, 0, -8, 0, 0.3, 0 }, RightThigh = { 80 }, RightShin = { -70 }, Torso = { 10, 0, 6 }, ["*UpperArm"] = { 10, 0, 25 } }, "io" },
			{ 0.75, { Root = { 0, 0, 4, 0, -0.5, 0 }, RightThigh = { 10 }, RightShin = { -5 }, LeftThigh = { 12 }, LeftShin = { -16 }, Torso = { -10, 0, -3 }, ["*UpperArm"] = { 20, 0, 30 } }, "in" },
			{ 1.2, REST, "io" },
		},
	}),
}

return Titan
