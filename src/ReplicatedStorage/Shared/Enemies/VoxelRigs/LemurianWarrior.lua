--[[
	Lemurian warrior (rig/rigs/LemurianWarrior.pl): a ring-tailed lemur
	swordsman, light on its feet, the great striped tail curling and swaying.
	  slash   sword whipped across at 0.3s
	  crouch  coiled, before the vault
	  vault   springing over you
]]
local B = require(script.Parent.Biped)

local H = 4.9
local cfg = {
	voxel = 0.07, height = H,
	legs = { L = { "LeftThigh", "LeftShin", "LeftFoot" }, R = { "RightThigh", "RightShin", "RightFoot" } },
	cycle = 2.6, duty = 0.55, lift = 0.3, full = 5, sway = 3, twist = 6,
	chest = "Chest", head = "Head", look = { 65, 25 },
	arms = { L = { "LeftUpperArm", "LeftForearm" }, R = { "RightUpperArm", "RightForearm" } },
	swing = 20, bend = 12, outward = 3,
	tail = { "Tail1", "Tail2", "Tail3" }, tailYaw = 9, tailDroop = 0,
}
local Lemur = B.make(cfg)
Lemur.moves = {
	slash = B.slash(cfg, "R", 0.3, 0.7),
	crouch = B.crouch(cfg),
	vault = B.leap(cfg),
}
return Lemur
