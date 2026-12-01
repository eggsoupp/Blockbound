--[[
	Bumblebee - fat bumblebees over the Plains by day (an animal: they mind
	their own business until you hit one). Rig
	Shared.Enemies.VoxelRigs.Bumblebee.

	STING (2-12). Curls its abdomen under and dives at you: a sting that
	keeps hurting for a moment.
]]

local VoxelMoves = require(script.Parent.VoxelMoves)
local V = Vector3.new

return VoxelMoves.trait({
	rig = "Bumblebee",
	walkSpeed = 9,
	closeTo = 4,
	gap = 0.8,
	moves = {
		VoxelMoves.charge({
			name = "sting", range = { 2, 12 }, cooldown = 3, weight = 1, track = 0.4, turnRate = 5,
			speed = 24, front = V(0, 10, -2), reach = 3, damage = 4,
			dot = { 2, 1, 0.8, "poison" }, burst = "stingHit",
		}),
	},
})
