--[[
	Bronto (rig/rigs/Bronto.pl): a long-necked sauropod. A slow, rolling
	walk, the long neck bobbing and gazing round, the tail swaying low.
	  bite   the neck drawn up, then the head snapped down
	  stomp  rears onto its hind legs and drops its forefeet like hammers
	  sweep  the tail swung round behind it
]]
local Quad = require(script.Parent.Quad)

return Quad.make({
	voxel = 0.09, length = 8.9,
	legs = { LF = { "LeftFrontUpper", "LeftFrontLower" }, RF = { "RightFrontUpper", "RightFrontLower" },
		LB = { "LeftBackUpper", "LeftBackLower" }, RB = { "RightBackUpper", "RightBackLower" } },
	cycle = 3.2, duty = 0.66, lift = 0.3, full = 3,
	chest = "Chest", head = "Head", neck = { "Neck1", "Neck2" }, tail = { "Tail1", "Tail2", "Tail3" },
	tailYaw = 9, tailDroop = 0, nod = 2, counter = 3, look = { 40, 25 },
	moves = { bite = { windup = 0.35 }, stomp = { windup = 0.9 }, sweep = { windup = 0.45 } },
})
