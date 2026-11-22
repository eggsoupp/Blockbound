--[[
	Rockjaw Mole - a giant cave mole (rig Shared.Enemies.VoxelRigs.RockjawMole,
	moves on VoxelMoves).

	BURROW (8-30). Digs in and tunnels toward you under the ground, a trail
	of dirt bursting up over it, then erupts beneath you and throws you up.
	It cannot be hurt while it is under.
	RAKE (within 7). Rears and rakes both claws down.
	TOSS (8-26). Scoops up a rock (a Blender mesh, VfxMeshes
	EnemyRockChunk) and flings it.
]]

local VoxelMoves = require(script.Parent.VoxelMoves)
local Kit = VoxelMoves.Kit
local V = Vector3.new

local Tuning = {
	walkSpeed = 7,
	tunnelSpeed = 20,
	eruptRadius = 5,
	eruptDamage = 15,
	rakeReach = 7,
	rakeArc = 60,
	rakeDamage = 11,
	rockFlight = 0.8,
	rockGravity = 70,
	rockRadius = 3.5,
	rockDamage = 10,
}

return VoxelMoves.trait({
	rig = "RockjawMole",
	walkSpeed = Tuning.walkSpeed,
	closeTo = 5,
	gap = 0.6,
	-- Out of reach while it tunnels (only while a burrow is really running,
	-- so an interrupted one cannot leave it untouchable).
	guard = function(entry)
		local move = entry.move
		if entry.underground and move and move.def.name == "burrow" then
			return 0
		end
		entry.underground = false
		return 1
	end,
	moves = {
		{
			name = "burrow", range = { 8, 30 }, cooldown = 9, weight = 1.4,
			events = {
				dive = function(entry)
					entry.underground = true
					VoxelMoves.fx("burst", "moleErupt", Kit.feet(entry), 0.8)
				end,
				erupt = function(entry)
					entry.underground = false
					local feet = Kit.feet(entry)
					VoxelMoves.fx("burst", "moleErupt", feet, 1.4)
					VoxelMoves.fx("ring", "dust", feet, Tuning.eruptRadius)
					VoxelMoves.fx("shake", feet, 0.8, 35)
					VoxelMoves.hit(entry, VoxelMoves.inCircle(feet, Tuning.eruptRadius, 7), Tuning.eruptDamage, {
						knock = { from = feet, speed = 15, lift = 70 },
					})
				end,
			},
			tick = function(entry, move, t, dt)
				local marks = move.clip.marks
				if t < marks.dive + 0.1 or t > marks.erupt - 0.1 then
					return
				end
				local feet = Kit.feet(entry)
				local aim = VoxelMoves.aimOf(entry, move)
				local flat = Vector3.new(aim.X - feet.X, 0, aim.Z - feet.Z)
				if flat.Magnitude > 1 then
					local step = math.min(flat.Magnitude, Tuning.tunnelSpeed * dt)
					local next = VoxelMoves.ground(feet + flat.Unit * step)
					Kit.place(entry, next, flat.Unit)
				end
				if t >= (move.nextDust or 0) then
					move.nextDust = t + 0.22
					VoxelMoves.fx("burst", "dirtSpray", Kit.feet(entry), 0.7)
				end
			end,
		},
		{
			name = "rake", range = { 0, 7 }, cooldown = 2.4, weight = 2,
			track = 0.3, turnRate = 6,
			events = {
				hit = function(entry)
					local feet = Kit.feet(entry)
					local look = VoxelMoves.look(entry)
					VoxelMoves.fx("burst", "dirtSpray", VoxelMoves.ahead(entry, 4), 1)
					VoxelMoves.fx("arc", "dust", feet + Vector3.yAxis * 2, look, Tuning.rakeReach)
					VoxelMoves.hit(entry, VoxelMoves.inCone(feet, look, Tuning.rakeReach, Tuning.rakeArc, 6), Tuning.rakeDamage, {
						knock = { from = feet, speed = 30, lift = 15 }, hitFx = "rockHit",
					})
				end,
			},
		},
		{
			name = "toss", range = { 8, 26 }, cooldown = 4.5, weight = 1.5,
			track = 0.8, turnRate = 5,
			events = {
				scoop = function(entry)
					VoxelMoves.fx("burst", "dirtSpray", VoxelMoves.ahead(entry, 3), 1)
				end,
				throw = function(entry, move)
					local from = VoxelMoves.point(entry, V(10, 26, -12))
					local goal = VoxelMoves.ground(VoxelMoves.aimOf(entry, move))
					local g = Tuning.rockGravity
					VoxelMoves.projectile({
						origin = from, velocity = VoxelMoves.lob(from, goal, Tuning.rockFlight, g), gravity = g,
						radius = 2, maxLife = Tuning.rockFlight + 0.4, style = "rockChunk",
						onHit = function(at)
							VoxelMoves.fx("burst", "rockHit", at, 1.2)
							VoxelMoves.hit(entry, VoxelMoves.inCircle(at, Tuning.rockRadius, 6), Tuning.rockDamage, {
								knock = { from = at, speed = 30, lift = 25 },
							})
						end,
					})
				end,
			},
		},
	},
})
