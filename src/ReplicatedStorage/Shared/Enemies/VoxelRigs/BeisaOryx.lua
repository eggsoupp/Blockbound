--[[
	Beisa oryx (rig/rigs/BeisaOryx.pl): a long-horned antelope on slim legs,
	high-stepping, head carried up.
	  gore  horns lowered, then thrown up (also its alarm, Creatures.Beast)
	  kick  weight onto the forelegs, both hind legs lashed out behind
]]
local Quad = require(script.Parent.Quad)

return Quad.make({
	voxel = 0.07, length = 3.4,
	legs = { LF = { "LeftFrontUpper", "LeftFrontLower" }, RF = { "RightFrontUpper", "RightFrontLower" },
		LB = { "LeftBackUpper", "LeftBackLower" }, RB = { "RightBackUpper", "RightBackLower" } },
	bend = { front = 1, back = -1 },
	cycle = 2.8, duty = 0.58, lift = 0.32, full = 5, gallop = 1.6,
	chest = "Chest", head = "Head",
	nod = 5, counter = 3,
	moves = { gore = { windup = 0.3 }, kick = { windup = 0.25 }, flee = {} },
})
