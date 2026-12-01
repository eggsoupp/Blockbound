--[[
	Rimeback Yeti - a shaggy ape of the Tundra (rig
	Shared.Enemies.VoxelRigs.RimebackYeti, moves on VoxelMoves).

	HURL (10-34). Digs out a snow boulder (a Blender mesh, VfxMeshes
	EnemyRockChunk, packed white) and lobs it at you: it bursts where it
	lands, chilling everyone near.
	POUND (within 10). Beats its chest, roaring, and slams the ground: ice
	spikes burst up in a ring round it.
	SWIPE (within 8). A raking backhand.
]]

local VoxelMoves = require(script.Parent.VoxelMoves)
local Kit = VoxelMoves.Kit
local V = Vector3.new

local Tuning = {
	walkSpeed = 9,
	boulderFlight = 1.0,
	boulderGravity = 70,
	boulderRadius = 6,
	boulderDamage = 14,
	chill = { 0.6, 2.5 },
	poundRadius = 10,
	poundDamage = 15,
	spikeCount = 7,
	swipeReach = 8,
	swipeArc = 70,
	swipeDamage = 12,
}

return VoxelMoves.trait({
	rig = "RimebackYeti",
	walkSpeed = Tuning.walkSpeed,
	closeTo = 6,
	gap = 0.6,
	moves = {
		{
			name = "hurl", range = { 10, 34 }, cooldown = 6, weight = 1.5,
			track = 1.0, turnRate = 3,
			events = {
				grab = function(entry)
					VoxelMoves.fx("burst", "snowBoulder", VoxelMoves.ground(VoxelMoves.ahead(entry, 3)), 0.6)
				end,
				throw = function(entry, move)
					local from = VoxelMoves.point(entry, V(0, 66, -4))
					local goal = VoxelMoves.ground(VoxelMoves.aimOf(entry, move))
					local g = Tuning.boulderGravity
					VoxelMoves.projectile({
						origin = from, velocity = VoxelMoves.lob(from, goal, Tuning.boulderFlight, g), gravity = g,
						radius = 2.4, maxLife = Tuning.boulderFlight + 0.4, style = "snowBoulder",
						onHit = function(at)
							VoxelMoves.fx("burst", "snowBoulder", at, 1.2)
							VoxelMoves.fx("ring", "frost", at, Tuning.boulderRadius)
							VoxelMoves.hit(entry, VoxelMoves.inCircle(at, Tuning.boulderRadius, 6), Tuning.boulderDamage, {
								slow = Tuning.chill, knock = { from = at, speed = 30, lift = 30 },
							})
						end,
					})
				end,
			},
		},
		{
			name = "pound", range = { 0, 10 }, cooldown = 8, weight = 1.2,
			start = function(entry)
				VoxelMoves.fx("cast", "frost", entry.model, "RimebackYeti", "mouth", 0.7)
			end,
			events = {
				thump1 = function(entry)
					VoxelMoves.fx("burst", "chestPound", VoxelMoves.point(entry, V(0, 40, -10)), 1)
				end,
				thump2 = function(entry)
					VoxelMoves.fx("burst", "chestPound", VoxelMoves.point(entry, V(0, 40, -10)), 1.2)
					VoxelMoves.fx("shake", Kit.feet(entry), 0.4, 30)
				end,
				slam = function(entry)
					local feet = Kit.feet(entry)
					VoxelMoves.fx("burst", "snowBoulder", VoxelMoves.ground(VoxelMoves.ahead(entry, 4)), 1.4)
					VoxelMoves.fx("ring", "frost", feet, Tuning.poundRadius)
					VoxelMoves.fx("shake", feet, 0.9, 45)
					for i = 1, Tuning.spikeCount do
						local a = (i / Tuning.spikeCount) * math.pi * 2
						local at = VoxelMoves.ground(feet + Vector3.new(math.cos(a), 0, math.sin(a)) * Tuning.poundRadius * 0.7)
						task.delay(i * 0.04, function()
							VoxelMoves.fx("spike", "frost", at, 4)
						end)
					end
					VoxelMoves.hit(entry, VoxelMoves.inCircle(feet, Tuning.poundRadius, 7), Tuning.poundDamage, {
						slow = Tuning.chill, knock = { from = feet, speed = 25, lift = 50 },
					})
				end,
			},
		},
		{
			name = "swipe", range = { 0, 8 }, cooldown = 2.4, weight = 2,
			track = 0.3, turnRate = 5,
			events = {
				hit = function(entry)
					local feet = Kit.feet(entry)
					local look = VoxelMoves.look(entry)
					VoxelMoves.fx("arc", "frost", feet + Vector3.yAxis * 5, look, Tuning.swipeReach)
					VoxelMoves.hit(entry, VoxelMoves.inCone(feet, look, Tuning.swipeReach, Tuning.swipeArc, 8), Tuning.swipeDamage, {
						knock = { from = feet, speed = 35, lift = 18 }, hitFx = "frostBite",
					})
				end,
			},
		},
	},
})
