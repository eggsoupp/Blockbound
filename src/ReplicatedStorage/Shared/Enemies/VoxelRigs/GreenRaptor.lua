--[[
	Green raptor (rig/rigs/GreenRaptor.pl): a small two-legged hunter, body
	level, head low and forward, the long tail held out for balance and
	swinging against its steps. Little arms tucked.
	  dart  sprinting in: head down and out, tail up and stiff
	  bite  jaw open, head drawn up, then snapped down at 0.15s
	  hiss  head up and back, jaw open, tail lashing
]]
local P = require(script.Parent.Player)
local B = require(script.Parent.Biped)
local clip, add = P.clip, P.add

local H = 2.6
local cfg = {
	voxel = 0.06, height = H,
	legs = { L = { "LeftThigh", "LeftShin", "LeftFoot" }, R = { "RightThigh", "RightShin", "RightFoot" } },
	cycle = 2.4, duty = 0.5, lift = 0.25, full = 6, sway = 3, twist = 8, counter = 6,
	chest = "Chest", head = "Head", look = { 60, 25 }, nod = 4,
	tail = { "Tail1", "Tail2", "Tail3" }, tailYaw = 10, tailDroop = 2,
	flop = { { "LeftArm", 4, 15 }, { "RightArm", 4, 15 } },
}
local Raptor = B.make(cfg)

Raptor.moves = {
	dart = clip({
		keys = { { 0, {} }, { 0.2, { Chest = { -8 }, Head = { -10, 0, 0, 0, 0, -0.08 }, Tail1 = { 10 }, Tail2 = { 6 } }, "io" } },
	}),
	bite = clip({
		keys = {
			{ 0, {} },
			{ 0.15, { Head = { 20 }, Jaw = { -35 }, Chest = { 6 } }, "io" },
			{ 0.21, { Head = { -22, 0, 0, 0, 0, -0.15 }, Jaw = { 0 }, Chest = { -10 }, Root = { -6, 0, 0, 0, 0, -0.1 } }, "snap" },
			{ 0.45, {}, "io" },
		},
	}),
	hiss = clip({
		keys = { { 0, {} }, { 0.25, { Head = { 25 }, Jaw = { -40 }, Chest = { 8 } }, "back" } },
		extra = function(out, t)
			add(out, "Tail2", { 0, math.sin(t * 9) * 25, 0 })
			add(out, "Tail3", { 0, math.sin(t * 9 - 1) * 30, 0 })
			add(out, "Head", { math.sin(t * 30) * 2 })
		end,
	}),
}
return Raptor
