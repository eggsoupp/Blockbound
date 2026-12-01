--[[
	Spotted demon (rig/rigs/SpottedDemon.pl): a hunched, horned brute that
	walks on its long arms and crouched hind legs, knuckles planted, the
	body rolling over them (Gait.walker, like the Gorilla).
	  claw    the right arm reared back and raked across at 0.35s
	  crouch  sunk low and still, waiting (its camouflage)
	  pounce  springing at you (0.55s windup, then airborne)
]]
local P = require(script.Parent.Player)
local G = require(script.Parent.Gait)
local clip = P.clip

local H = 5.8
local Demon = { voxel = 0.07 }
local walk = G.walker({
	cycle = 3.4, duty = 0.58, lift = 0.35, full = 4,
	limbs = {
		LeftLeg = { "LeftThigh", "LeftShin", "LeftFoot", -1, phase = 0 },
		RightArm = { "RightUpperArm", "RightForearm", "RightHand", -1, phase = 0.25, front = true },
		RightLeg = { "RightThigh", "RightShin", "RightFoot", -1, phase = 0.5 },
		LeftArm = { "LeftUpperArm", "LeftForearm", "LeftHand", -1, phase = 0.75, front = true },
	},
	sway = 4, twist = 5, chest = "Chest", counter = 7,
	head = "Head", look = { 50, 25 }, nod = 3, breathe = 2,
})
Demon.setup, Demon.base, Demon.post = walk.setup, walk.base, walk.post

Demon.moves = {
	claw = clip({
		keys = {
			{ 0, {} },
			{ 0.35, { Root = { 8, -14, -6, 0.04 * H, 0.03 * H, 0 }, Chest = { 10, -28, -6 }, Head = { -6, 18, 0 },
				RightUpperArm = { 100, -30, 75 }, RightForearm = { 45 }, RightHand = { 20 } }, "io" },
			{ 0.45, { Root = { -4, 16, 4, -0.04 * H, -0.02 * H, -0.06 * H }, Chest = { -6, 32, 6 }, Head = { 6, -14, 0 },
				RightUpperArm = { 85, 70, -10 }, RightForearm = { 15 }, RightHand = { -15 } }, "snap" },
			{ 0.62, { Root = { -3, 18, 4, -0.04 * H, -0.02 * H, -0.05 * H }, Chest = { -5, 35, 6 }, Head = { 6, -15, 0 },
				RightUpperArm = { 75, 80, -15 }, RightForearm = { 20 }, RightHand = { -10 } }, "out" },
			{ 0.95, {}, "io" },
		},
	}),
	crouch = clip({
		keys = { { 0, {} }, { 0.4, { Root = { -6, 0, 0, 0, -0.12 * H, 0 }, Chest = { -6 }, Head = { 10 } }, "out" } },
	}),
	pounce = clip({
		keys = {
			{ 0, {} },
			{ 0.5, { Root = { -10, 0, 0, 0, -0.15 * H, 0.06 * H }, Chest = { -8 }, Head = { 14 } }, "io" },
			{ 0.62, { Root = { 12, 0, 0, 0, 0.05 * H, -0.05 * H }, Chest = { 6 }, Head = { -4 },
				LeftUpperArm = { 140, 0, -20 }, RightUpperArm = { 140, 0, 20 }, LeftForearm = { -20 }, RightForearm = { -20 },
				LeftThigh = { -40 }, RightThigh = { -40 }, LeftShin = { 30 }, RightShin = { 30 } }, "snap" },
		},
	}),
}
return Demon
