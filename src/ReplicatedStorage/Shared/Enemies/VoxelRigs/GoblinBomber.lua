--[[
	Goblin Bomber (designs/GoblinBomber.pl): the goblin body and personality
	(VoxelRigs.Goblin), the lit bomb bobbing in its fist.

	  throw   bomb hauled back behind the head (0-0.38s), lobbed overhand at
	          `fire` (0.48s), the arm following through
	  scratch a quick backhand with the empty left claw at `hit` (0.26s)
	  pounce  the goblin leap (Goblin.pounce), bomb held high
]]

local P = require(script.Parent.Player)
local B = require(script.Parent.Biped)
local Goblin = require(script.Parent.Goblin)
local clip = P.clip
local V = Vector3.new

local H = 5.1
local cfg = Goblin.config(false)
local Bomber = B.make(cfg)
Bomber.voxel = 0.2

Bomber.sockets = {
	bomb = { part = "Bomb", at = V(5.6, 8.1, -2.9), pivot = V(5.6, 8.4, -1.4) },
	head = { part = "Head", at = V(0, 22, -5), pivot = V(0, 18.8, -0.4) },
}

local REST = {}

Bomber.moves = {
	throw = clip({
		marks = { fire = 0.48 },
		keys = {
			{ 0, REST },
			{ 0.38, {
				Root = { 10, -18, 0, 0.03 * H, 0.02 * H, 0.08 * H },
				Torso = { 14, -26, -6 }, Head = { -6, 20, 0 },
				RightUpperArm = { 175, -20, 40 }, RightForearm = { 95 },
				LeftUpperArm = { 70, 0, -30 }, LeftForearm = { 20 },
			}, "io" },
			{ 0.48, {
				Root = { -10, 14, 0, -0.02 * H, -0.03 * H, -0.08 * H },
				Torso = { -20, 22, 4 }, Head = { 14, -10, 0 },
				RightUpperArm = { 70, 10, 0 }, RightForearm = { 10 },
				LeftUpperArm = { -30, 0, -30 }, LeftForearm = { 30 },
			}, "snap" },
			{ 0.62, {
				Root = { -8, 12, 0, -0.02 * H, -0.03 * H, -0.06 * H },
				Torso = { -18, 18, 4 }, Head = { 12, -8, 0 },
				RightUpperArm = { 30, 30, -10 }, RightForearm = { 30 },
				LeftUpperArm = { -20, 0, -26 }, LeftForearm = { 30 },
			}, "out" },
			{ 0.95, REST, "io" },
		},
	}),
	scratch = clip({
		marks = { hit = 0.26 },
		keys = {
			{ 0, REST },
			{ 0.18, { Torso = { 0, -30, 0 }, Root = { 0, -12, 0 }, LeftUpperArm = { 80, -55, 10 }, LeftForearm = { 70 }, Head = { 0, 14, 0 } }, "io" },
			{ 0.26, { Torso = { -10, 30, 0 }, Root = { -6, 14, 0, 0, -0.03 * H, -0.08 * H }, LeftUpperArm = { 85, 60, -20 }, LeftForearm = { 10 }, Head = { 8, -12, 0 } }, "snap" },
			{ 0.36, { Torso = { -10, 34, 0 }, Root = { -5, 12, 0, 0, -0.03 * H, -0.07 * H }, LeftUpperArm = { 80, 70, -24 }, LeftForearm = { 16 } }, "out" },
			{ 0.65, REST, "io" },
		},
	}),
	pounce = Goblin.pounce({ RightUpperArm = { 170, 0, 30 }, RightForearm = { 30 }, LeftUpperArm = { 110, 0, -40 }, LeftForearm = { 30 } }),
}

return Bomber
