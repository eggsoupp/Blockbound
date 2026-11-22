--[[
	Sand Sphinx - a sandstone sphinx, a rare giant of the Desert. Rig
	Shared.Enemies.VoxelRigs.SandSphinx, moves on VoxelMoves.

	SWIPE (within 9). A raking forepaw.
	GAZE (8-28). Lowers its head and its eyes beam: a narrow line that
	follows you slowly, burning and slowing while you stand in it.
	POUNCE (8-24). Crouches and leaps on you.
	ROAR (within 16). Rears and roars: a ring of sand blows you away and a
	sand vortex whirls round it for a few seconds.
]]

local VoxelMoves = require(script.Parent.VoxelMoves)
local V = Vector3.new

return VoxelMoves.trait({
	rig = "SandSphinx",
	walkSpeed = 9,
	closeTo = 9,
	gap = 0.8,
	moves = {
		VoxelMoves.melee({
			name = "swipe", range = { 0, 9 }, cooldown = 3, weight = 2, track = 0.3, turnRate = 4,
			reach = 9, arc = 60, damage = 13, knock = { 40, 15 },
			arcFx = "sand", arcHeight = 3, hitFx = "rockHit",
		}),
		VoxelMoves.stream({
			name = "gaze", range = { 8, 28 }, cooldown = 8, weight = 1.3, track = 2.1, turnRate = 1.2,
			cast = { "gaze", "eyes", 0.7 },
			reach = 26, arc = 8, height = 10, damage = 3, every = 0.3, slow = { 0.6, 1 },
			fx = { "gaze", "eyes" },
		}),
		VoxelMoves.charge({
			name = "pounce", range = { 8, 24 }, cooldown = 6, weight = 1.4, track = 0.45, turnRate = 3,
			speed = 40, front = V(0, 30, -34), reach = 6, damage = 15, knock = { 50, 30 },
			trail = { "dust", "chest", 0.6 }, burst = "sandErupt",
		}),
		VoxelMoves.slam({
			name = "roar", range = { 0, 16 }, cooldown = 9, weight = 1, opener = 3, track = 0.4,
			ahead = 0, radius = 14, damage = 9, knock = { 60, 25 }, shake = 0.8,
			burst = "sandRoar", burstHeight = 4, burstSize = 1.2, ring = "sand",
			zone = { 4, 0.5, 3, "sandVortex", { 0.7, 1 }, radius = 9 },
		}),
	},
})
