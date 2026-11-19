--[[
	Auroch (rig/rigs/Auroch.pl): a great wild bull. Fights like the
	Pentasaurus (Creatures.Auroch) - paw, charge, gore, stunned - on a
	slower, heavier walk, the hump rolling, the tail flicking.
]]
local Quad = require(script.Parent.Quad)

return Quad.make({
	voxel = 0.065, length = 6.5,
	legs = { LF = { "LeftFrontUpper", "LeftFrontLower" }, RF = { "RightFrontUpper", "RightFrontLower" },
		LB = { "LeftBackUpper", "LeftBackLower" }, RB = { "RightBackUpper", "RightBackLower" } },
	bend = { front = 1, back = -1 },
	cycle = 3, duty = 0.64, lift = 0.3, full = 4,
	chest = "Chest", head = "Head", tail = { "Tail1", "Tail2" },
	tailYaw = 14, tailDroop = -4, nod = 4, counter = 3,
	moves = { paw = {}, charge = {}, gore = { windup = 0.14 }, stunned = {} },
})
