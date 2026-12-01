--[[
	Sand Scorpion - a desert scorpion. Rig Shared.Enemies.VoxelRigs.SandScorpion.

	PINCH (within 5). Snaps one pincer, then the other.
	STING (within 7). Strikes over its head with the tail: poison that keeps
	hurting.
]]

local VoxelMoves = require(script.Parent.VoxelMoves)

return VoxelMoves.trait({
	rig = "SandScorpion",
	walkSpeed = 9,
	closeTo = 4,
	gap = 0.6,
	moves = {
		VoxelMoves.melee({
			name = "pinch", marks = { "p1", "p2" }, range = { 0, 5 }, cooldown = 2.4, weight = 2, track = 0.25,
			reach = 5, arc = 50, damage = 4, hitFx = "smallBite",
		}),
		VoxelMoves.melee({
			name = "sting", range = { 0, 7 }, cooldown = 4.5, weight = 1.2, track = 0.3,
			reach = 7, arc = 35, damage = 5, dot = { 4, 2, 0.8, "poison" }, hitFx = "stingHit",
		}),
	},
})
