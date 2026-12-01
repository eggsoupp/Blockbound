--[[
	Glow Moth - fluffy moths of the Glowshroom Grotto (and the Lush Hollow).
	Rig Shared.Enemies.VoxelRigs.GlowMoth.

	DUST (within 7). Claps its wings: glowing dust settles round it for a
	few seconds, stinging and slowing.
	DART (4-16). Dives straight at you.
]]

local VoxelMoves = require(script.Parent.VoxelMoves)
local V = Vector3.new

return VoxelMoves.trait({
	rig = "GlowMoth",
	walkSpeed = 9,
	closeTo = 4,
	gap = 0.7,
	moves = {
		VoxelMoves.slam({
			name = "dust", range = { 0, 7 }, cooldown = 7, weight = 1, track = 0.2,
			ahead = 0, radius = 6, damage = 2, burst = "mothDust", burstHeight = 2,
			zone = { 4, 0.6, 2, "glowDust", { 0.7, 1 } },
		}),
		VoxelMoves.charge({
			name = "dart", range = { 4, 16 }, cooldown = 3.5, weight = 1.5, track = 0.3, turnRate = 5,
			speed = 20, front = V(0, 14, -4), reach = 3, damage = 3, burst = "mothDust",
		}),
	},
})
