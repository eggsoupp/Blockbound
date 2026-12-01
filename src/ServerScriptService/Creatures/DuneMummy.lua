--[[
	Dune Mummy - a desert dead thing that walks at night (rig
	Shared.Enemies.VoxelRigs.DuneMummy, moves on VoxelMoves).

	LASH (5-14). Flings a bandage out: whoever it catches is wrapped,
	slowed and dragged in.
	BREATH (within 9). A cursed sand cloud: hurts over time.
	SLAM (within 6). Both fists down on you.
]]

local VoxelMoves = require(script.Parent.VoxelMoves)
local V = Vector3.new

local Tuning = {
	lashReach = 14,
	lashDamage = 7,
}

return VoxelMoves.trait({
	rig = "DuneMummy",
	walkSpeed = 6,
	closeTo = 5,
	gap = 0.7,
	moves = {
		{
			name = "lash", range = { 5, 14 }, cooldown = 6, weight = 1.5, track = 0.4, turnRate = 4,
			events = {
				hit = function(entry)
					local from = VoxelMoves.point(entry, V(6, 18, -5))
					local to = from + VoxelMoves.look(entry) * Tuning.lashReach
					VoxelMoves.fx("lash", "sand", from, to)
					local caught = VoxelMoves.along(from, to, 2.6)
					if caught[1] then
						VoxelMoves.hit(entry, { caught[1] }, Tuning.lashDamage, {
							pull = { to = VoxelMoves.ahead(entry, 3), speed = 65, lift = 10 },
							slow = { 0.5, 2 },
						})
					end
				end,
			},
		},
		VoxelMoves.stream({
			name = "breath", range = { 0, 9 }, cooldown = 7, weight = 1.2, track = 1.5, turnRate = 1.8,
			reach = 9, arc = 30, damage = 3, dot = { 3, 2, 0.8, "curse" }, every = 0.35, fx = { "sand", "mouth" },
		}),
		VoxelMoves.slam({
			name = "slam", range = { 0, 6 }, cooldown = 3, weight = 2,
			ahead = 3, radius = 5, damage = 11, knock = { 25, 25 }, burst = "quake", burstSize = 0.9,
		}),
	},
})
