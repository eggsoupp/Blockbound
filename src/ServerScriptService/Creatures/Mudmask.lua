--[[
	Mudmask - stocky masked tribesmen of the Plains and lake shores, roaming in
	bands, often with a Mudmask Brute, and guarding their villages (rig
	Shared.Enemies.VoxelRigs.Mudmask).

	THRUST (within 7). A stab with the stone spear.
	LEAP (6-15). Leaps at you with the spear raised and stabs down as it lands.
]]

local VoxelMoves = require(script.Parent.VoxelMoves)
local V = Vector3.new

local Trait = VoxelMoves.trait({
	rig = "Mudmask",
	walkSpeed = 9,
	closeTo = 5,
	gap = 0.6,
	moves = {
		VoxelMoves.melee({
			name = "thrust", range = { 0, 7 }, cooldown = 1.8, weight = 2.2, track = 0.3, turnRate = 7,
			reach = 7.5, arc = 30, damage = 8, knock = { 22, 6 }, arcFx = "jade", burst = "jadeHit",
		}),
		VoxelMoves.charge({
			name = "leap", range = { 6, 15 }, cooldown = 5, weight = 1.1, track = 0.3, turnRate = 6,
			speed = 28, front = V(0, 12, -7), reach = 3.5, damage = 10, knock = { 26, 14 }, burst = "dirtSpray",
		}),
	},
})
return Trait
