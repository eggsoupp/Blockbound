--[[
	Sand Wyrm - a giant worm that only surfaces in a Desert sandstorm (rig
	Shared.Enemies.VoxelRigs.SandWyrm, moves on VoxelMoves builders). It
	cannot be hurt while it is under the sand.

	BURROW (8-32). Dives, tunnels toward you and bursts up underneath.
	STRIKE (within 9). Rears and lunges down, maw open.
	SPRAY (within 12). Blasts sand: a slow and steady scouring.
]]

local VoxelMoves = require(script.Parent.VoxelMoves)

return VoxelMoves.trait({
	rig = "SandWyrm",
	walkSpeed = 7,
	closeTo = 6,
	gap = 0.6,
	guard = VoxelMoves.burrowGuard,
	moves = {
		VoxelMoves.burrow({
			name = "burrow", range = { 8, 32 }, cooldown = 8, weight = 1.6,
			speed = 22, radius = 6, damage = 16, knock = { 15, 75 }, burst = "sandErupt", ring = "sand",
		}),
		VoxelMoves.melee({
			name = "strike", range = { 0, 9 }, cooldown = 2.6, weight = 2, track = 0.35, turnRate = 5,
			reach = 9, arc = 35, damage = 14, knock = { 35, 20 }, hitFx = "rockHit",
		}),
		VoxelMoves.stream({
			name = "spray", range = { 0, 12 }, cooldown = 6.5, weight = 1.2, track = 1.6, turnRate = 1.6,
			reach = 12, arc = 35, damage = 3, slow = { 0.6, 1.2 }, fx = { "sand", "maw" },
		}),
	},
})
