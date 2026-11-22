--[[
	Crystal Mite - swarming mites of the Prismatic Geode. Rig
	Shared.Enemies.VoxelRigs.CrystalMite.

	BITE (within 4). A quick bite.
	FLARE (within 5). Its crystals flare: shards burst out of the ground
	round it.
]]

local VoxelMoves = require(script.Parent.VoxelMoves)

return VoxelMoves.trait({
	rig = "CrystalMite",
	walkSpeed = 11,
	closeTo = 3,
	gap = 0.6,
	moves = {
		VoxelMoves.melee({
			name = "bite", range = { 0, 4 }, cooldown = 1.8, weight = 2, track = 0.15,
			reach = 3.5, arc = 50, damage = 3, hitFx = "crystalSnap",
		}),
		VoxelMoves.slam({
			name = "flare", range = { 0, 5 }, cooldown = 5, weight = 1, track = 0.2,
			ahead = 0, radius = 4, damage = 4, burst = "crystalSnap", ring = "crystal",
			spikes = { "crystal", 4, 2.5 },
		}),
	},
})
