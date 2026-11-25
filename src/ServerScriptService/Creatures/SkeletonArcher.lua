--[[
	Skeleton Archer - walks the Plains at night, keeps its distance and
	looses arrows (rig Shared.Enemies.VoxelRigs.SkeletonArcher).

	SHOOT (8-40). Draws to the cheek, trembles, and looses an arrow.
	BASH (within 4). Swings the bow across at you.
]]

local VoxelMoves = require(script.Parent.VoxelMoves)
local V = Vector3.new

return VoxelMoves.trait({
	rig = "SkeletonArcher",
	walkSpeed = 7.5,
	closeTo = 10,
	band = 14,
	gap = 0.7,
	moves = {
		VoxelMoves.shot({
			name = "shoot", range = { 8, 40 }, cooldown = 2.6, weight = 2.4, track = 1.0, turnRate = 4,
			from = V(-5, 30, -6), speed = 70, aimUp = 1.4, style = "featherShot", hitRadius = 1.8,
			damage = 8, burst = "featherHit",
		}),
		VoxelMoves.melee({
			name = "bash", range = { 0, 4 }, cooldown = 1.8, weight = 1.2, track = 0.3, turnRate = 6,
			reach = 5, arc = 60, damage = 6, knock = { 26, 8 }, arcFx = "dust", burst = "rockHit",
		}),
	},
})
