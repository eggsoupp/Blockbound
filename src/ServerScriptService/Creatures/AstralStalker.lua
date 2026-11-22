--[[
	Astral Stalker - a starry panther of Starfall Hollow (rig
	Shared.Enemies.VoxelRigs.AstralStalker, moves on VoxelMoves builders).

	BLINK (6-30). Fades into the dark and comes out of it behind you,
	swiping.
	POUNCE (7-16). A crouch and a spring (the hop lunge).
	NOVA (within 9). Arches and slams down: a burst of stars round it.
]]

local VoxelMoves = require(script.Parent.VoxelMoves)

return VoxelMoves.trait({
	rig = "AstralStalker",
	walkSpeed = 12,
	closeTo = 4.5,
	gap = 0.45,
	moves = {
		VoxelMoves.blink({
			name = "blink", range = { 6, 30 }, cooldown = 7, weight = 1.4, opener = 2,
			vanishFx = "starBurst", behind = 5, reach = 6.5, arc = 60, damage = 12,
			arcFx = "astral", hitFx = "starBurst",
		}),
		{ name = "pounce", range = { 7, 16 }, cooldown = 5.5, weight = 1.2, lunge = true },
		VoxelMoves.slam({
			name = "nova", range = { 0, 9 }, cooldown = 6, weight = 1.3,
			cast = { "astral", "chest", 0.8 },
			radius = 9, damage = 10, knock = { 45, 30 }, burst = "starNova", burstSize = 1.3, burstHeight = 2,
			ring = "astral", shake = 0.5,
		}),
	},
})
