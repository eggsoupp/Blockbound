--[[
	Goat shaman (rig/rigs/GoatShaman.pl): an old robed goat on goat legs,
	a crook in its right hand, beard swaying. Slow, stooped steps.
	  lob    the left arm swung up from behind, lobbing at 0.5s
	  chant  both arms raised to the sky, swaying, calling the storm
	  jab    the crook stabbed forward at 0.25s
]]
local P = require(script.Parent.Player)
local B = require(script.Parent.Biped)
local clip, add = P.clip, P.add

local H = 5.25
local cfg = {
	voxel = 0.075, height = H,
	legs = { L = { "LeftThigh", "LeftShin", "LeftFoot" }, R = { "RightThigh", "RightShin", "RightFoot" } },
	cycle = 2.4, duty = 0.6, lift = 0.25, full = 3.5, sway = 4, twist = 4,
	chest = "Chest", head = "Head", look = { 50, 20 }, nod = 3,
	arms = { L = { "LeftUpperArm", "LeftForearm" }, R = { "RightUpperArm", "RightForearm" } },
	swing = 12, bend = 10, outward = 2,
	flop = { { "Beard", 6, 0 } },
}
local Goat = B.make(cfg)

Goat.moves = {
	lob = clip({
		keys = {
			{ 0, {} },
			{ 0.35, { LeftUpperArm = { -50, 0, -10 }, LeftForearm = { 20 }, Chest = { -4, 15, 0 }, Head = { 4 } }, "io" },
			{ 0.55, { LeftUpperArm = { 140, 0, -10 }, LeftForearm = { 5 }, Chest = { 6, -10, 0 }, Head = { 10 }, Root = { 3, 0, 0, 0, 0.02 * H, -0.02 * H } }, "snap" },
			{ 0.95, {}, "io" },
		},
	}),
	chant = clip({
		keys = {
			{ 0, {} },
			{ 0.6, { LeftUpperArm = { 150, 0, -35 }, RightUpperArm = { 150, 0, 35 }, LeftForearm = { 20 }, RightForearm = { 20 }, Chest = { 10 }, Head = { 28 }, Root = { 4 } }, "back" },
		},
		extra = function(out, t)
			if t < 0.6 then return end
			local s = math.sin(t * 3)
			add(out, "Root", { 0, s * 10, s * 5 })
			add(out, "LeftUpperArm", { math.sin(t * 6) * 6 })
			add(out, "RightUpperArm", { math.sin(t * 6 + 1.5) * 6 })
			add(out, "Head", { 0, -s * 8, 0 })
		end,
	}),
	jab = B.thrust(cfg, "R", 0.25, 0.6),
}
return Goat
