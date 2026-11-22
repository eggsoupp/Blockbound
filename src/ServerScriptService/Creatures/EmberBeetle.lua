--[[
	Ember Beetle - basalt bombardier beetles of the Magma Depths. Rig
	Shared.Enemies.VoxelRigs.EmberBeetle.

	SPRAY (within 9). Turns its back on you and sprays burning spray from
	its rear vent: steady damage and a burn.
	BUTT (within 4). Lowers its horn and butts.
]]

local VoxelMoves = require(script.Parent.VoxelMoves)

return VoxelMoves.trait({
	rig = "EmberBeetle",
	walkSpeed = 9,
	closeTo = 4,
	gap = 0.7,
	moves = {
		VoxelMoves.stream({
			name = "spray", range = { 0, 9 }, cooldown = 5.5, weight = 1.3, track = 0.4, turnRate = 3,
			reach = 9, arc = 25, damage = 3, every = 0.25, dot = { 2, 1, 0.5, "burn" },
			fx = { "ember", "vent" },
		}),
		VoxelMoves.melee({
			name = "butt", range = { 0, 4 }, cooldown = 2.4, weight = 1.5, track = 0.2,
			reach = 4, arc = 45, damage = 4, knock = { 35, 15 }, hitFx = "emberBurst",
		}),
	},
})
