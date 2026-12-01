--[[
	Glacier Crab - an ice-shelled crab of the Glacial Rift (rig
	Shared.Enemies.VoxelRigs.GlacierCrab, moves on VoxelMoves builders).

	PINCH (within 6). A snap of the right claw.
	SPRAY (within 11). Sprays frost from its claws: a heavy slow.
	SLAM (within 8). Both claws slammed down: ice spikes up round them.
]]

local VoxelMoves = require(script.Parent.VoxelMoves)

return VoxelMoves.trait({
	rig = "GlacierCrab",
	walkSpeed = 7,
	closeTo = 5,
	gap = 0.5,
	moves = {
		VoxelMoves.melee({
			name = "pinch", range = { 0, 6 }, cooldown = 1.8, weight = 2.2, track = 0.25, turnRate = 6,
			reach = 6.5, arc = 45, damage = 10, hitFx = "frostBite",
		}),
		VoxelMoves.stream({
			name = "spray", range = { 0, 11 }, cooldown = 6.5, weight = 1.3, track = 1.5, turnRate = 1.6,
			reach = 11, arc = 30, damage = 3, slow = { 0.5, 1.2 }, fx = { "frost", "mouth" },
		}),
		VoxelMoves.slam({
			name = "slam", range = { 0, 8 }, cooldown = 5.5, weight = 1.3,
			ahead = 4, radius = 7, damage = 12, slow = { 0.6, 2 }, knock = { 25, 35 },
			burst = "iceShatter", burstSize = 1.3, ring = "frost", spikes = { "frost", 6, 3.5 },
		}),
	},
})
