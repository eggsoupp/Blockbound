--[[
	Geode Golem - a stone golem of the Prismatic Geode (rig
	Shared.Enemies.VoxelRigs.GeodeGolem, moves on VoxelMoves builders).

	SLAM (within 9). Both fists into the ground in front: crystals erupt
	round the impact and throw you up.
	THROW (10-34). Breaks a crystal off its shoulder and throws it (a
	Blender mesh, VfxMeshes EnemyIceSpear, cut violet).
	PUNCH (within 7). A straight right.
]]

local VoxelMoves = require(script.Parent.VoxelMoves)
local V = Vector3.new

return VoxelMoves.trait({
	rig = "GeodeGolem",
	walkSpeed = 7,
	closeTo = 6,
	gap = 0.7,
	moves = {
		VoxelMoves.slam({
			name = "slam", range = { 0, 9 }, cooldown = 6, weight = 1.4, track = 0.6, turnRate = 3,
			cast = { "crystal", "core", 0.9 },
			ahead = 5, radius = 8, damage = 15, knock = { 20, 55 }, shake = 0.8,
			burst = "crystalSnap", burstSize = 1.5, ring = "crystal", spikes = { "crystal", 7, 4 },
		}),
		VoxelMoves.shot({
			name = "throw", range = { 10, 34 }, cooldown = 5, weight = 1.3, track = 0.7, turnRate = 3,
			from = V(13, 44, -4), speed = 50, style = "crystalShard",
			damage = 11, burst = "crystalSnap",
		}),
		VoxelMoves.melee({
			name = "punch", range = { 0, 7 }, cooldown = 2.4, weight = 2, track = 0.3,
			reach = 7, arc = 40, damage = 12, knock = { 45, 20 }, hitFx = "crystalSnap",
		}),
	},
})
