--[[
	Shroomling - a walking glowcap of the Glowshroom Grotto (rig
	Shared.Enemies.VoxelRigs.Shroomling, moves on VoxelMoves builders).

	HEADBUTT (within 5). Throws its cap at you.
	PUFF (within 7). Pops up and bursts spores round itself: poison, a
	slow, and a cloud that lingers.
]]

local VoxelMoves = require(script.Parent.VoxelMoves)

return VoxelMoves.trait({
	rig = "Shroomling",
	walkSpeed = 7,
	closeTo = 3.5,
	gap = 0.6,
	moves = {
		VoxelMoves.melee({
			name = "headbutt", range = { 0, 5 }, cooldown = 1.8, weight = 2, track = 0.3, turnRate = 6,
			reach = 5, arc = 50, damage = 7, knock = { 25, 15 }, hitFx = "sporePuff",
		}),
		VoxelMoves.slam({
			name = "puff", mark = "puff", range = { 0, 7 }, cooldown = 6, weight = 1.2,
			radius = 6, damage = 4, dot = { 3, 2, 0.8, "poison" }, slow = { 0.75, 2 },
			burst = "sporePuff", burstSize = 1.4, burstHeight = 2, ring = "spore",
			zone = { 3, 0.5, 2, "sporeCloud" },
		}),
	},
})
