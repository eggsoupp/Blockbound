--[[
	Ember Imp - a small horned imp of the Magma Depths that hangs back and
	throws fire (rig Shared.Enemies.VoxelRigs.EmberImp, moves on VoxelMoves
	builders; Temperaments "kiter").

	THROW (6-30). A fireball from its hand: a burn.
	CLAW (within 5). Hops in and rakes.
]]

local VoxelMoves = require(script.Parent.VoxelMoves)
local V = Vector3.new

return VoxelMoves.trait({
	rig = "EmberImp",
	walkSpeed = 10,
	closeTo = 8,
	band = 10,
	gap = 0.5,
	moves = {
		VoxelMoves.shot({
			name = "throw", range = { 6, 30 }, cooldown = 2.4, weight = 2.2, track = 0.45,
			cast = { "ember", "hand", 0.45 },
			from = V(7, 12, -3), speed = 48, style = "emberBolt",
			damage = 8, dot = { 2, 2, 0.6, "burn" }, burst = "emberBurst",
		}),
		VoxelMoves.melee({
			name = "claw", range = { 0, 5 }, cooldown = 2, weight = 1.4, track = 0.2,
			reach = 5, arc = 55, damage = 7, arcFx = "fire", hitFx = "emberBurst",
		}),
	},
})
