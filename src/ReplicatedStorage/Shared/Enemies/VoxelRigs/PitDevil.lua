--[[
	Pit devil (rig/rigs/PitDevil.pl): a horned imp on goat legs carrying a
	halberd crossways in both hands. It prowls on quick short steps, tail
	twitching.
	  swing  the halberd swept round from its side to the front at 0.3s
	  throw  the right arm hauled back overhead and flung at 0.5s
	  blink  crouched, about to vanish (Creatures.PitDevil fades it)
]]
local P = require(script.Parent.Player)
local B = require(script.Parent.Biped)
local clip = P.clip

local H = 5.6
local cfg = {
	voxel = 0.085, height = H,
	legs = { L = { "LeftThigh", "LeftShin", "LeftFoot" }, R = { "RightThigh", "RightShin", "RightFoot" } },
	knee = -1, cycle = 3, duty = 0.58, lift = 0.35, full = 5, sway = 3, twist = 6,
	chest = "Chest", head = "Head", look = { 60, 25 },
	arms = { L = { "LeftUpperArm", "LeftForearm" }, R = { "RightUpperArm", "RightForearm" } },
	swing = 4, bend = 0, outward = 0,
	tail = { "Tail1", "Tail2" }, tailYaw = 18, tailDroop = 4,
}
local Devil = B.make(cfg)

Devil.moves = {
	-- Both hands keep the haft; the twist of the body sweeps it round.
	swing = clip({
		keys = {
			{ 0, {} },
			{ 0.3, { Chest = { 6, 55, 0 }, Root = { 0, 25, 0, 0.02 * H, 0, 0.03 * H }, Head = { 0, -30, 0 }, RightUpperArm = { 20, 0, 10 }, LeftUpperArm = { -10, 0, -10 } }, "io" },
			{ 0.4, { Chest = { -10, -50, 0 }, Root = { -6, -25, 0, -0.03 * H, -0.04 * H, -0.08 * H }, Head = { 0, 25, 0 }, RightUpperArm = { 45, 0, 5 }, LeftUpperArm = { 30, 0, -5 } }, "snap" },
			{ 0.55, { Chest = { -8, -58, 0 }, Root = { -5, -28, 0, -0.03 * H, -0.04 * H, -0.07 * H }, Head = { 0, 25, 0 }, RightUpperArm = { 40, 0, 5 }, LeftUpperArm = { 28, 0, -5 } }, "out" },
			{ 0.95, {}, "io" },
		},
	}),
	throw = B.chop(cfg, "R", 0.5, 0.7),
	blink = B.crouch(cfg),
}
return Devil
