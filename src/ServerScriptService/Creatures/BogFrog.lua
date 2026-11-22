--[[
	Bog Frog - squat frogs of the lakes, out more in the rain. Rig
	Shared.Enemies.VoxelRigs.BogFrog.

	TONGUE (3-10). Lashes its tongue out and reels you in.
	HOP (4-9). A crouched leap at you (EnemyConfig's lunge numbers).
]]

local VoxelMoves = require(script.Parent.VoxelMoves)
local V = Vector3.new

local Tuning = {
	tongueReach = 10,
	tongueDamage = 3,
	tonguePull = 34,
}

return VoxelMoves.trait({
	rig = "BogFrog",
	walkSpeed = 8,
	closeTo = 4,
	gap = 0.6,
	moves = {
		{
			name = "tongue", range = { 3, 10 }, cooldown = 4, weight = 2, track = 0.3, turnRate = 5,
			events = {
				hit = function(entry, active)
					local from = VoxelMoves.point(entry, V(0, 5.6, -8))
					local aim = VoxelMoves.aimOf(entry, active)
					local flat = Vector3.new(aim.X - from.X, 0, aim.Z - from.Z)
					local dir = if flat.Magnitude > 0.1 then flat.Unit else VoxelMoves.look(entry)
					local to = from + dir * math.min(flat.Magnitude + 1, Tuning.tongueReach)
					VoxelMoves.fx("lash", "heart", from, to)
					VoxelMoves.hit(entry, VoxelMoves.along(from, to, 2), Tuning.tongueDamage, {
						pull = { to = from, speed = Tuning.tonguePull, lift = 10 },
					})
				end,
			},
		},
		{ name = "hop", lunge = true, range = { 4, 9 }, cooldown = 4, weight = 1 },
	},
})
