--[[
	Goblin Ogre - the brute that lumbers along with a goblin pack, and the
	boss of a goblin camp (rig Shared.Enemies.VoxelRigs.GoblinOgre).

	SMASH (within 9). The club raised overhead in both hands and brought
	down: a quake round where it lands.
	SWEEP (within 10). The club swung across in front of it.
	STOMP (within 8). Rears back and stamps: a shockwave that slows.
]]

local VoxelMoves = require(script.Parent.VoxelMoves)

return VoxelMoves.trait({
	rig = "GoblinOgre",
	walkSpeed = 6,
	closeTo = 6,
	gap = 0.9,
	moves = {
		VoxelMoves.slam({
			name = "smash", range = { 0, 9 }, cooldown = 4.5, weight = 1.6, track = 0.6, turnRate = 3,
			ahead = 9, radius = 6.5, damage = 22, knock = { 40, 24 }, burst = "quake", burstSize = 1.4, shake = 0.6,
			ring = "ghost",
		}),
		VoxelMoves.melee({
			name = "sweep", range = { 0, 10 }, cooldown = 3, weight = 1.8, track = 0.4, turnRate = 4,
			reach = 11, arc = 75, damage = 15, knock = { 44, 16 }, arcFx = "dust", burst = "rockHit",
		}),
		VoxelMoves.slam({
			name = "stomp", range = { 0, 8 }, cooldown = 7, weight = 0.9, track = 0.2, turnRate = 3,
			radius = 9, damage = 10, slow = { 0.6, 2 }, knock = { 26, 14 }, burst = "quake", burstSize = 1.6, shake = 0.8,
			ring = "ghost",
		}),
	},
})
