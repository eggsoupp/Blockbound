--[[
	Frozen Zombie - the Zombie's kin in the Snow at night: its claws and bite chill you, slowing you.
	Rig Shared.Enemies.VoxelRigs.Zombie (FrozenZombie and Husk recolour the
	Zombie model), moves on VoxelMoves builders.

	CLAW (within 6). Both arms hauled up and raked down.
	BITE (within 5). Lunges, grabs and bites.
]]

local VoxelMoves = require(script.Parent.VoxelMoves)

return VoxelMoves.trait({
	rig = "Zombie",
	walkSpeed = 5.5,
	closeTo = 3.5,
	gap = 0.8,
	moves = {
		VoxelMoves.melee({
			name = "claw", range = { 0, 6 }, cooldown = 2.2, weight = 1.8, track = 0.5, turnRate = 3,
			reach = 6.5, arc = 55, damage = 9, slow = { 0.65, 2 }, knock = { 20, 6 }, arcFx = "frost", burst = "iceShatter",
		}),
		VoxelMoves.melee({
			name = "bite", range = { 0, 5 }, cooldown = 4, weight = 1.2, track = 0.6, turnRate = 3,
			reach = 6, arc = 40, damage = 11, slow = { 0.65, 2 }, dot = { 3, 2, 1, "chill" }, burst = "frostBite",
		}),
	},
})
