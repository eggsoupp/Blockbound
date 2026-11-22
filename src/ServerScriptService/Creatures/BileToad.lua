--[[
	Bile Toad - a bloated toad of the Corruption (rig
	Shared.Enemies.VoxelRigs.BileToad, moves on VoxelMoves).

	SPIT (7-26). A glob of bile lobbed at you: it splashes, poisons, and
	leaves a burning pool that slows anyone standing in it.
	TONGUE (5-14). The tongue lashes out; whoever it catches is reeled in
	and chomped.
	SLAM (within 7). A big hop and a belly-flop: a splash of bile round it.
]]

local VoxelMoves = require(script.Parent.VoxelMoves)
local Kit = VoxelMoves.Kit
local V = Vector3.new

local Tuning = {
	walkSpeed = 7,
	globFlight = 0.9,
	globGravity = 60,
	globRadius = 4,
	globDamage = 9,
	poison = { 3, 2, 0.6, "bile" },
	poolRadius = 5,
	poolSeconds = 4,
	poolDamage = 2,
	poolSlow = { 0.7, 0.6 },
	tongueReach = 14,
	tongueDamage = 6,
	chompDamage = 9,
	slamRadius = 7,
	slamDamage = 12,
}

return VoxelMoves.trait({
	rig = "BileToad",
	walkSpeed = Tuning.walkSpeed,
	closeTo = 5,
	gap = 0.6,
	moves = {
		{
			name = "spit", range = { 7, 26 }, cooldown = 4.5, weight = 2,
			track = 0.5, turnRate = 5,
			start = function(entry)
				VoxelMoves.fx("cast", "bile", entry.model, "BileToad", "sac", 0.55)
			end,
			events = {
				spit = function(entry, move)
					local from = VoxelMoves.point(entry, V(0, 14, -21))
					local goal = VoxelMoves.ground(VoxelMoves.aimOf(entry, move))
					local g = Tuning.globGravity
					VoxelMoves.projectile({
						origin = from, velocity = VoxelMoves.lob(from, goal, Tuning.globFlight, g), gravity = g,
						radius = 2, maxLife = Tuning.globFlight + 0.4, style = "bileGlob",
						onHit = function(at)
							local ground = VoxelMoves.ground(at)
							VoxelMoves.fx("burst", "bileSplash", ground, 1.1)
							VoxelMoves.hit(entry, VoxelMoves.inCircle(ground, Tuning.globRadius, 6), Tuning.globDamage, { dot = Tuning.poison })
							VoxelMoves.zone(entry, ground, Tuning.poolRadius, Tuning.poolSeconds, 0.5, Tuning.poolDamage, "bilePool", Tuning.poolSlow)
						end,
					})
				end,
			},
		},
		{
			name = "tongue", range = { 5, 14 }, cooldown = 6, weight = 1.4,
			track = 0.3, turnRate = 6,
			events = {
				out = function(entry, move)
					local from = VoxelMoves.point(entry, V(0, 13, -20))
					local to = from + VoxelMoves.look(entry) * Tuning.tongueReach
					VoxelMoves.fx("lash", "blood", from, to)
					local caught = VoxelMoves.along(from, to, 2.4)
					if caught[1] then
						move.caught = caught[1]
						VoxelMoves.hit(entry, { caught[1] }, Tuning.tongueDamage, {
							pull = { to = VoxelMoves.ahead(entry, 3), speed = 80, lift = 15 },
						})
					end
				end,
				back = function(entry, move)
					if not move.caught then
						return
					end
					for _, p in ipairs(VoxelMoves.inCircle(VoxelMoves.ahead(entry, 3), 5, 6)) do
						if p == move.caught then
							VoxelMoves.hit(entry, { p }, Tuning.chompDamage, { dot = Tuning.poison, hitFx = "bileSplash" })
						end
					end
				end,
			},
		},
		{
			name = "slam", range = { 0, 7 }, cooldown = 6, weight = 1.2,
			events = {
				land = function(entry)
					local feet = Kit.feet(entry)
					VoxelMoves.fx("burst", "bileSlam", feet, 1.3)
					VoxelMoves.fx("ring", "bile", feet, Tuning.slamRadius)
					VoxelMoves.fx("shake", feet, 0.5, 30)
					VoxelMoves.hit(entry, VoxelMoves.inCircle(feet, Tuning.slamRadius, 6), Tuning.slamDamage, {
						knock = { from = feet, speed = 40, lift = 30 }, dot = Tuning.poison,
					})
				end,
			},
		},
	},
})
