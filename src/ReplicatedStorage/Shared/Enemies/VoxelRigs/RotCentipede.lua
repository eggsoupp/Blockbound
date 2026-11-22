--[[
	Rot Centipede: crawls in a wave that runs from the neck to the tail,
	faster and wider the faster it goes; the raised head and antennae sway.

	  bite   rears the neck back and strikes down at `hit`
	  coil   curls its body round one way and whips it back at `hit`
	  spit   rears up and spits bile at `spit`
]]

local P = require(script.Parent.Player)
local Strides = require(script.Parent.Strides)
local add, clip = P.add, P.clip
local V = Vector3.new

local Centipede = { voxel = 0.2 }

Centipede.sockets = {
	mouth = { part = "Head", at = V(0, 9, -20), pivot = V(0, 9, -11) },
	body = { part = "Seg2", at = V(0, 8, 24), pivot = V(0, 5, 18) },
}

local SEGMENTS = { "Seg1", "Seg2", "Seg3", "Tail" }

function Centipede.base(rig, ctx, out)
	local t = ctx.t
	local s, moving = P.gait(rig, ctx, 5, 9)
	local phase = s * 1.5 + t * 1.1 * (1 - moving)
	Strides.wave(out, SEGMENTS, phase, 6 + 14 * moving, 0.9)
	add(out, "Root", { 0, math.sin(phase) * 5 * (0.3 + moving), 0, 0, math.sin(t * 6) * 0.03 * moving, 0 })
	add(out, "Neck", { 8 + math.sin(t * 1.2) * 4, math.sin(t * 0.7) * 14, 0 })
	add(out, "Head", { math.sin(t * 1.2 + 0.5) * 6, math.sin(t * 0.5) * 18, 0 })
end

local REST = {}

Centipede.moves = {
	bite = clip({
		marks = { hit = 0.38 },
		keys = {
			{ 0, REST },
			{ 0.26, { Root = { 0, 0, 0, 0, 0, 0.5 }, Neck = { 36 }, Head = { 20 } }, "out" },
			{ 0.38, { Root = { 0, 0, 0, 0, 0, -0.9 }, Neck = { -24 }, Head = { -20 } }, "snap" },
			{ 0.75, REST, "io" },
		},
	}),

	coil = clip({
		marks = { hit = 0.75 },
		keys = {
			{ 0, REST },
			{ 0.5, { Root = { 0, 30, 0 }, Neck = { 10, 30, 0 }, Seg1 = { 0, 35, 0 }, Seg2 = { 0, 40, 0 }, Seg3 = { 0, 40, 0 }, Tail = { 0, 40, 0 } }, "io" },
			{ 0.75, { Root = { 0, -30, 0 }, Neck = { 0, -20, 0 }, Seg1 = { 0, -40, 0 }, Seg2 = { 0, -50, 0 }, Seg3 = { 0, -50, 0 }, Tail = { 0, -60, 0 } }, "snap" },
			{ 1.2, REST, "io" },
		},
	}),

	spit = clip({
		marks = { spit = 0.5 },
		keys = {
			{ 0, REST },
			{ 0.38, { Neck = { 44 }, Head = { 30 } }, "io" },
			{ 0.5, { Neck = { 10 }, Head = { -10 } }, "snap" },
			{ 0.9, REST, "io" },
		},
	}),
}

return Centipede
