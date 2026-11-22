--[[
	Moss Tortoise - a huge slow tortoise of the Lush Hollow (rig
	Shared.Enemies.VoxelRigs.MossTortoise, moves on VoxelMoves builders).
	Its shell takes much of a blow while it is spinning in it.

	SPIN (6-24). Pulls in and spins in its shell, sliding through you.
	STOMP (within 9). Rears and crashes down: a quake in front of it.
	BITE (within 6). A snap of the beak.
]]

local VoxelMoves = require(script.Parent.VoxelMoves)
local V = Vector3.new

return VoxelMoves.trait({
	rig = "MossTortoise",
	walkSpeed = 4,
	closeTo = 6,
	gap = 0.8,
	-- Hard to hurt while it is tucked in its shell.
	guard = function(entry)
		local move = entry.move
		return if move and move.def.name == "spin" then 0.25 else 1
	end,
	moves = {
		VoxelMoves.charge({
			name = "spin", range = { 6, 24 }, cooldown = 8, weight = 1.3, track = 0.5, turnRate = 2,
			speed = 22, front = V(0, 12, -12), reach = 7, damage = 13, knock = { 55, 30 },
			trail = { "dust", "shell", 1.3 }, burst = "rockHit",
		}),
		VoxelMoves.slam({
			name = "stomp", range = { 0, 9 }, cooldown = 6, weight = 1.4,
			ahead = 5, radius = 9, damage = 14, knock = { 20, 45 }, shake = 0.8,
			burst = "mudQuake", burstSize = 1.3, ring = "dust",
		}),
		VoxelMoves.melee({
			name = "bite", range = { 0, 6 }, cooldown = 2.4, weight = 2, track = 0.3,
			reach = 6.5, arc = 35, damage = 10, hitFx = "rockHit",
		}),
	},
})
