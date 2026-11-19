--[[
	Pentasaurus (rig/rigs/Pentasaurus.pl): a frilled, horned dinosaur on
	pillar legs. A heavy four-beat walk with the head swinging low; it
	gallops when it charges.
	  paw      a forefoot scraping the ground, head down (the charge's tell)
	  charge   head lowered, horns forward, galloping
	  gore     head down, then tossed up through you
	  stunned  head wobbling after hitting a wall
]]
local Quad = require(script.Parent.Quad)

return Quad.make({
	voxel = 0.07, length = 7,
	legs = { LF = { "LeftFrontThigh", "LeftFrontShin" }, RF = { "RightFrontThigh", "RightFrontShin" },
		LB = { "LeftBackThigh", "LeftBackShin" }, RB = { "RightBackThigh", "RightBackShin" } },
	cycle = 2.4, duty = 0.62, lift = 0.25, full = 4,
	chest = "Chest", head = "Head", tail = { "Tail1", "Tail2", "Tail3" },
	tailYaw = 8, tailDroop = 0, nod = 4, counter = 4,
	moves = { paw = {}, charge = {}, gore = { windup = 0.14 }, stunned = {} },
})
