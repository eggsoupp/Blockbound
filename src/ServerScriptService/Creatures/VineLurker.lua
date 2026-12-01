--[[
	Vine Lurker - a carnivorous plant of the Lush Hollow (rig
	Shared.Enemies.VoxelRigs.VineLurker, moves on VoxelMoves).

	SNAP (within 7). Strikes and snaps its trap shut on you.
	LASH (5-14). Whips a thorned vine out: whoever it catches is cut and
	hauled in toward the trap.
	SPIT (8-28). Three thorns spat one after another (a Blender mesh,
	VfxMeshes EnemyThorn): each one poisons.
]]

local VoxelMoves = require(script.Parent.VoxelMoves)
local V = Vector3.new

local Tuning = {
	lashReach = 14,
	lashDamage = 6,
}

return VoxelMoves.trait({
	rig = "VineLurker",
	walkSpeed = 3,
	closeTo = 6,
	gap = 0.6,
	moves = {
		VoxelMoves.melee({
			name = "snap", range = { 0, 7 }, cooldown = 1.8, weight = 2, track = 0.3, turnRate = 6,
			reach = 7.5, arc = 40, damage = 11, burst = "jadeHit", hitFx = "jadeHit",
		}),
		{
			name = "lash", range = { 5, 14 }, cooldown = 5.5, weight = 1.4, track = 0.4, turnRate = 5,
			events = {
				hit = function(entry)
					local from = VoxelMoves.point(entry, V(5, 9, -2))
					local to = from + VoxelMoves.look(entry) * Tuning.lashReach
					VoxelMoves.fx("lash", "jade", from, to)
					local caught = VoxelMoves.along(from, to, 2.6)
					if caught[1] then
						VoxelMoves.hit(entry, { caught[1] }, Tuning.lashDamage, {
							pull = { to = VoxelMoves.ahead(entry, 4), speed = 75, lift = 15 },
							dot = { 2, 2, 0.8, "bleed" }, hitFx = "jadeHit",
						})
					end
				end,
			},
		},
		VoxelMoves.shot({
			name = "spit", marks = { "f1", "f2", "f3" }, range = { 8, 28 }, cooldown = 4.5, weight = 1.4,
			track = 1.0, turnRate = 4, from = V(0, 25, -16), speed = 55, spread = 2,
			style = "thornShot", damage = 6, dot = { 2, 2, 0.8, "poison" }, burst = "jadeHit",
		}),
	},
})
