--[[
	Scarab Beetle - a golden desert scarab that comes in small swarms by day
	(rig Shared.Enemies.VoxelRigs.ScarabBeetle, moves on VoxelMoves builders).

	ROLL (6-22). Tucks in and rolls at you.
	PINCH (within 4.5). A snap of the toothed head plate.
]]

local VoxelMoves = require(script.Parent.VoxelMoves)
local V = Vector3.new

return VoxelMoves.trait({
	rig = "ScarabBeetle",
	walkSpeed = 9,
	closeTo = 3,
	gap = 0.4,
	moves = {
		VoxelMoves.charge({
			name = "roll", range = { 6, 22 }, cooldown = 5, weight = 1.4, track = 0.35, turnRate = 4,
			speed = 26, front = V(0, 7, -8), reach = 3.5, damage = 7, knock = { 40, 25 },
			trail = { "dust", "body", 1 }, burst = "rockHit",
		}),
		VoxelMoves.melee({
			name = "pinch", range = { 0, 4.5 }, cooldown = 1.5, weight = 2.4, track = 0.2, turnRate = 7,
			reach = 4.5, arc = 45, damage = 6, hitFx = "featherHit",
		}),
	},
})
