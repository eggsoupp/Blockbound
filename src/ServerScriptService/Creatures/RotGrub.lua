--[[
	Rot Grub - fat corruption maggots in clutches. Rig
	Shared.Enemies.VoxelRigs.RotGrub.

	BITE (within 4). Rears and bites: festering bile that keeps hurting.
	SPEW (2-8). Retches a short stream of bile.
]]

local VoxelMoves = require(script.Parent.VoxelMoves)

return VoxelMoves.trait({
	rig = "RotGrub",
	walkSpeed = 5,
	closeTo = 3,
	gap = 0.7,
	moves = {
		VoxelMoves.melee({
			name = "bite", range = { 0, 4 }, cooldown = 2.5, weight = 2, track = 0.25,
			reach = 4, arc = 45, damage = 4, dot = { 3, 1, 0.7, "bile" }, hitFx = "venomBite",
		}),
		VoxelMoves.stream({
			name = "spew", range = { 2, 8 }, cooldown = 6, weight = 1, track = 1.5, turnRate = 2,
			reach = 8, arc = 25, damage = 2, every = 0.3, fx = { "bile", "mouth" },
		}),
	},
})
