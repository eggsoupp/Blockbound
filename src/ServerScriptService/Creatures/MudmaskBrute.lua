--[[
	Mudmask Brute - the big one that leads a Mudmask band and guards their
	villages (rig Shared.Enemies.VoxelRigs.MudmaskBrute).

	SLAM (within 9). The stone maul brought down overhead: a quake.
	SWING (within 10). The maul swung across in front of it.
	CHARGE (8-22). Lowers its shoulder and runs you down.
]]

local VoxelMoves = require(script.Parent.VoxelMoves)
local V = Vector3.new

return VoxelMoves.trait({
	rig = "MudmaskBrute",
	walkSpeed = 6.5,
	closeTo = 6,
	gap = 0.9,
	moves = {
		VoxelMoves.slam({
			name = "slam", range = { 0, 9 }, cooldown = 4.5, weight = 1.6, track = 0.6, turnRate = 3,
			ahead = 8.5, radius = 6.5, damage = 20, knock = { 40, 24 }, burst = "mudQuake", burstSize = 1.4, shake = 0.6,
			ring = "ghost",
		}),
		VoxelMoves.melee({
			name = "swing", range = { 0, 10 }, cooldown = 3, weight = 1.8, track = 0.4, turnRate = 4,
			reach = 10.5, arc = 75, damage = 15, knock = { 44, 16 }, arcFx = "mud", burst = "rockHit",
		}),
		VoxelMoves.charge({
			name = "charge", range = { 8, 22 }, cooldown = 7, weight = 1.0, track = 0.5, turnRate = 3,
			speed = 24, front = V(0, 30, -10), reach = 5, damage = 14, knock = { 55, 22 }, burst = "mudQuake",
			trail = { "dust", "mask", 1.0 },
		}),
	},
})
