--[[
	Woolly Tusker - a young Tundra mammoth that grazes in herds and only
	fights back (EnemyConfig `passive`; rig Shared.Enemies.VoxelRigs.WoollyTusker,
	moves on VoxelMoves builders).

	CHARGE (8-28). Rears, trumpets, and charges tusks first.
	STOMP (within 9). Rears and stamps down: a quake in front of it.
]]

local VoxelMoves = require(script.Parent.VoxelMoves)
local V = Vector3.new

return VoxelMoves.trait({
	rig = "WoollyTusker",
	walkSpeed = 8,
	closeTo = 6,
	gap = 0.7,
	moves = {
		VoxelMoves.charge({
			name = "charge", range = { 8, 28 }, cooldown = 7, weight = 1.5, track = 0.7, turnRate = 2.5,
			cast = { "snowGrip", "trunk", 0.7 },
			speed = 26, front = V(0, 20, -32), reach = 6, damage = 14, knock = { 70, 45 },
			trail = { "frostTail", "body", 1.2 }, burst = "rockHit",
		}),
		VoxelMoves.slam({
			name = "stomp", range = { 0, 9 }, cooldown = 5, weight = 1.6,
			ahead = 6, radius = 8, damage = 12, knock = { 20, 50 }, shake = 0.9,
			burst = "quake", burstSize = 1.2, ring = "dust",
		}),
	},
})
