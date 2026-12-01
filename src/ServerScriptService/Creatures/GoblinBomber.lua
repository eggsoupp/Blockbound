--[[
	Goblin Bomber - the goblin pack's thrower: keeps its distance and lobs lit
	bombs that burst where they land (rig Shared.Enemies.VoxelRigs.GoblinBomber).

	THROW (7-30). A lit bomb lobbed onto where you stand; it bursts.
	SCRATCH (within 4). A quick backhand with its claws.
	POUNCE (5-10). The goblin leap, to get clear or get in.
]]

local VoxelMoves = require(script.Parent.VoxelMoves)
local V = Vector3.new

return VoxelMoves.trait({
	rig = "GoblinBomber",
	walkSpeed = 9,
	closeTo = 8,
	band = 10,
	gap = 0.6,
	moves = {
		VoxelMoves.shot({
			name = "throw", range = { 7, 30 }, cooldown = 3.2, weight = 2.2, track = 0.8, turnRate = 5,
			from = V(5.6, 24, -1), flight = 0.9, gravity = 70, style = "magmaGlob", hitRadius = 2,
			radius = 4, ring = "blood", damage = 10, knock = { 30, 18 }, burst = "emberBurst", burstSize = 1.2,
		}),
		VoxelMoves.melee({
			name = "scratch", range = { 0, 4 }, cooldown = 1.6, weight = 1.2, track = 0.3, turnRate = 8,
			reach = 4.5, arc = 60, damage = 5, arcFx = "dust", burst = "smallBite",
		}),
		VoxelMoves.charge({
			name = "pounce", range = { 5, 10 }, cooldown = 6, weight = 0.6, track = 0.3, turnRate = 6,
			speed = 24, front = V(0, 12, -6), reach = 3.5, damage = 6, knock = { 20, 8 }, burst = "dirtSpray",
		}),
	},
})
