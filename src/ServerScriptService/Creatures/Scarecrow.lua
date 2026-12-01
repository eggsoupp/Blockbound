--[[
	Scarecrow - what walks the Plains fields at night (rig
	Shared.Enemies.VoxelRigs.Scarecrow, moves on VoxelMoves builders).

	SLASH (within 8). Reaps across in front of it with the sickle.
	CROWS (8-30). Crows burst from its coat and dive at you (a Blender
	mesh, VfxMeshes EnemyFeather, black).
	FLARE (within 7). Its straw bursts out burning: a burn round it.
]]

local VoxelMoves = require(script.Parent.VoxelMoves)
local V = Vector3.new

return VoxelMoves.trait({
	rig = "Scarecrow",
	walkSpeed = 7,
	closeTo = 6,
	gap = 0.6,
	moves = {
		VoxelMoves.melee({
			name = "slash", range = { 0, 8 }, cooldown = 2.2, weight = 2.2, track = 0.4, turnRate = 5,
			reach = 8, arc = 70, damage = 11, knock = { 30, 12 }, arcFx = "fire", dot = { 2, 2, 0.8, "bleed" },
		}),
		VoxelMoves.shot({
			name = "crows", marks = { "c1", "c2", "c3", "c4" }, range = { 8, 30 }, cooldown = 6, weight = 1.4,
			track = 1.0, turnRate = 3, from = V(0, 30, -4), speed = 42, spread = 3,
			style = "crow", damage = 5, burst = "featherHit",
		}),
		VoxelMoves.slam({
			name = "flare", range = { 0, 7 }, cooldown = 7, weight = 1.1,
			cast = { "ember", "chest", 0.8 },
			radius = 7, damage = 9, dot = { 3, 2, 0.6, "burn" }, knock = { 40, 20 },
			burst = "strawFlare", burstSize = 1.3, burstHeight = 4, ring = "fire",
		}),
	},
})
