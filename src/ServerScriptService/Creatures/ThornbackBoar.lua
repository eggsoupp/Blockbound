--[[
	Thornback Boar - a bristly Plains boar that minds its own business until
	it is hit (EnemyConfig `passive`; rig Shared.Enemies.VoxelRigs.ThornbackBoar,
	moves on VoxelMoves builders).

	CHARGE (7-26). Paws, snorts, and barrels into you, tusks first.
	TOSS (within 5). Heaves you up on its tusks.
]]

local VoxelMoves = require(script.Parent.VoxelMoves)
local V = Vector3.new

return VoxelMoves.trait({
	rig = "ThornbackBoar",
	walkSpeed = 10,
	closeTo = 4,
	gap = 0.5,
	moves = {
		VoxelMoves.charge({
			name = "charge", range = { 7, 26 }, cooldown = 6, weight = 1.6, track = 0.6, turnRate = 3,
			speed = 32, front = V(0, 13, -22), reach = 5, damage = 11, knock = { 60, 40 },
			trail = { "dust", "body", 1.1 }, burst = "rockHit",
		}),
		VoxelMoves.melee({
			name = "toss", range = { 0, 5 }, cooldown = 2, weight = 2, track = 0.25, turnRate = 6,
			reach = 5.5, arc = 45, damage = 8, knock = { 15, 60 }, hitFx = "rockHit",
		}),
	},
})
