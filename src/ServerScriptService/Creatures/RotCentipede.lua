--[[
	Rot Centipede - a long plated centipede of the Corruption (rig
	Shared.Enemies.VoxelRigs.RotCentipede, moves on VoxelMoves builders).

	BITE (within 7). Rears and strikes: a poisoning bite.
	COIL (within 9). Curls and whips its whole body round: thrown aside.
	SPIT (8-24). Bile lobbed at you, leaving a burning pool.
]]

local VoxelMoves = require(script.Parent.VoxelMoves)
local V = Vector3.new

return VoxelMoves.trait({
	rig = "RotCentipede",
	walkSpeed = 10,
	closeTo = 5,
	gap = 0.5,
	moves = {
		VoxelMoves.melee({
			name = "bite", range = { 0, 7 }, cooldown = 1.8, weight = 2.4, track = 0.3, turnRate = 7,
			reach = 7.5, arc = 40, damage = 10, dot = { 3, 2, 0.6, "bile" }, hitFx = "bileSplash",
		}),
		VoxelMoves.slam({
			name = "coil", range = { 0, 9 }, cooldown = 5, weight = 1.4,
			radius = 9, damage = 9, knock = { 50, 20 }, burst = "bileSplash", burstHeight = 2, ring = "bile",
		}),
		VoxelMoves.shot({
			name = "spit", mark = "spit", range = { 8, 24 }, cooldown = 5, weight = 1.2, track = 0.5,
			from = V(0, 10, -20), flight = 0.85, gravity = 60, style = "bileGlob",
			radius = 4, damage = 8, burst = "bileSplash", zone = { 3, 0.5, 2, "bilePool", { 0.7, 0.6 } },
		}),
	},
})
