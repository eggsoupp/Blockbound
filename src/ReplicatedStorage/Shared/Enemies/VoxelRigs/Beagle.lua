--[[
	Beagle (rig/rigs/Beagle.pl): a small hound trotting, tail up and wagging.
	  bark  head jerking up with each bark (calling the pack, Creatures.Beast)
	  bite  head up, then snapped down
]]
local Quad = require(script.Parent.Quad)

return Quad.make({
	voxel = 0.075, length = 3.3,
	legs = { LF = { "LeftFrontUpper", "LeftFrontLower" }, RF = { "RightFrontUpper", "RightFrontLower" },
		LB = { "LeftBackUpper", "LeftBackLower" }, RB = { "RightBackUpper", "RightBackLower" } },
	bend = { front = 1, back = -1 },
	cycle = 2, duty = 0.55, lift = 0.2, full = 5, gallop = 1.5, fastSpeed = 7,
	chest = "Chest", head = "Head", tail = { "Tail" },
	tailYaw = 22, tailDroop = 6, nod = 4, counter = 5,
	moves = { bark = {}, bite = { windup = 0.2 }, flee = {} },
})
