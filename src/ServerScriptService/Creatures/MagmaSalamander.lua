--[[
	Magma Salamander - a lava lizard of the Magma Depths (rig
	Shared.Enemies.VoxelRigs.MagmaSalamander, moves on VoxelMoves builders).

	BREATH (within 12). Pours fire in a cone: steady burns.
	TAILWHIP (within 8). Whips its tail round: thrown aside.
	SPIT (8-26). A glob of magma that leaves a burning pool.
]]

local VoxelMoves = require(script.Parent.VoxelMoves)
local V = Vector3.new

return VoxelMoves.trait({
	rig = "MagmaSalamander",
	walkSpeed = 8,
	closeTo = 6,
	gap = 0.6,
	moves = {
		VoxelMoves.stream({
			name = "breath", range = { 0, 12 }, cooldown = 6, weight = 1.6, track = 1.7, turnRate = 1.8,
			cast = { "ember", "mouth", 0.5 },
			reach = 12, arc = 25, damage = 4, dot = { 2, 2, 0.6, "burn" }, fx = { "fire", "mouth" },
		}),
		VoxelMoves.slam({
			name = "tailwhip", range = { 0, 8 }, cooldown = 3.5, weight = 1.6,
			radius = 8, damage = 11, knock = { 45, 20 }, burst = "emberBurst", burstHeight = 2, ring = "fire",
		}),
		VoxelMoves.shot({
			name = "spit", mark = "spit", range = { 8, 26 }, cooldown = 5, weight = 1.2, track = 0.5,
			from = V(0, 10, -27), flight = 0.9, gravity = 60, style = "magmaGlob",
			radius = 4, damage = 10, burst = "magmaSplash", zone = { 3, 0.5, 3, "lavaPool" },
		}),
	},
})
