--[[
	Meadow Hare - a shy Plains hare (an animal: it leaves you alone and
	bolts from you until you hit it). Rig Shared.Enemies.VoxelRigs.MeadowHare.

	KICK (within 5). Rears and boxes with its forepaws.
]]

local VoxelMoves = require(script.Parent.VoxelMoves)

return VoxelMoves.trait({
	rig = "MeadowHare",
	walkSpeed = 12,
	closeTo = 3,
	gap = 0.5,
	moves = {
		VoxelMoves.melee({
			name = "kick", range = { 0, 5 }, cooldown = 2.2, weight = 1, track = 0.2,
			reach = 4.5, arc = 60, damage = 3, knock = { 30, 12 }, hitFx = "smallBite",
		}),
	},
})
