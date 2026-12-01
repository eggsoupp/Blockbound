--[[
	Zombie rat (rig/rigs/ZombieRat.pl): hunched on its hind legs, shambling
	with a limp, little paws dangling, head lolling, tail dragging.
	  bite  lunges, head snapped forward at 0.3s (Creatures.ZombieRat)
	  down  collapses onto its side (it is not dead yet)
	  rise  heaves itself back up over 0.7s
]]
local P = require(script.Parent.Player)
local G = require(script.Parent.Gait)
local B = require(script.Parent.Biped)
local add, clip = P.add, P.clip

local H = 2.25
local cfg = {
	voxel = 0.055, height = H,
	legs = { L = { "LeftThigh", "LeftShin" }, R = { "RightThigh", "RightShin" } },
	cycle = 1.5, duty = 0.62, lift = 0.12, full = 4, sway = 6, twist = 6,
	chest = "Chest", head = "Head", tail = { "Tail1", "Tail2", "Tail3" }, tailYaw = 8, tailDroop = -6,
	flop = { { "LeftPaw", 3, 10 }, { "RightPaw", 3, 10 } },
	-- The limp: one hip dips harder, and the head lolls about.
	extra = function(rig, ctx, out)
		local w = rig.w or 0
		add(out, "Root", { 0, 0, math.max(0, math.sin(w)) * 6 * rig.moving })
		add(out, "Head", { 0, G.wander(ctx.t * 0.8, 4) * 10, G.wander(ctx.t * 0.6, 5) * 12 })
	end,
}
local Rat = B.make(cfg)

local DOWN = {
	Root = { -6, 0, 82, 0, -0.32 * H, 0 }, Chest = { 10, 0, 8 }, Head = { -8, 0, 18 },
	LeftThigh = { 30 }, RightThigh = { 18 }, LeftShin = { -35 }, RightShin = { -20 },
	LeftPaw = { 40 }, RightPaw = { 25 }, Tail1 = { 0, 20, 0 },
}

Rat.moves = {
	bite = clip({
		keys = {
			{ 0, {} },
			{ 0.3, { Chest = { 10 }, Head = { 22 }, LeftPaw = { 50 }, RightPaw = { 50 }, Root = { 6, 0, 0, 0, 0, 0.05 * H } }, "io" },
			{ 0.38, { Chest = { -18 }, Head = { -26 }, LeftPaw = { 80 }, RightPaw = { 80 }, Root = { -10, 0, 0, 0, -0.05 * H, -0.14 * H } }, "snap" },
			{ 0.6, {}, "io" },
		},
	}),
	down = clip({ keys = { { 0, {} }, { 0.35, DOWN, "in" } } }),
	rise = clip({
		keys = {
			{ 0, DOWN },
			{ 0.4, { Root = { 25, 0, 15, 0, -0.15 * H, 0 }, Chest = { 15 }, Head = { -10 }, LeftThigh = { 40 }, RightThigh = { 40 }, LeftShin = { -50 }, RightShin = { -50 } }, "io" },
			{ 0.7, {}, "back" },
		},
	}),
}
return Rat
