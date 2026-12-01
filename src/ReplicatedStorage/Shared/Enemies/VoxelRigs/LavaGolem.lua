--[[
	Lava golem (rig/rigs/LavaGolem.pl): a hulking stone brute. A slow,
	heavy, rolling walk, the long arms swinging like weights.
	  punch  the right fist drawn back and driven forward at 0.55s
	  slam   both fists raised overhead and brought down at 0.9s (the
	         eruption, Creatures.LavaGolem)
]]
local B = require(script.Parent.Biped)

local H = 6.6
local cfg = {
	voxel = 0.09, height = H,
	legs = { L = { "LeftThigh", "LeftShin", "LeftFoot" }, R = { "RightThigh", "RightShin", "RightFoot" } },
	cycle = 3.6, duty = 0.64, lift = 0.3, full = 3, sway = 6, twist = 7, counter = 9,
	chest = "Chest", head = "Head", look = { 40, 15 }, nod = 3,
	arms = { L = { "LeftUpperArm", "LeftForearm" }, R = { "RightUpperArm", "RightForearm" } },
	swing = 22, bend = 10, outward = 4,
}
local Golem = B.make(cfg)
Golem.moves = {
	punch = B.thrust(cfg, "R", 0.55, 0.9),
	slam = B.slam(cfg, 0.9, 1.2),
}
return Golem
