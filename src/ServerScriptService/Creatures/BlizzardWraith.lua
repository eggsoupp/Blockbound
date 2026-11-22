--[[
	Blizzard Wraith - a snow spirit that walks only in a Tundra blizzard
	(rig Shared.Enemies.VoxelRigs.BlizzardWraith, moves on VoxelMoves).

	SHARDS (8-36). Three ice spears thrown one after another (a Blender
	mesh, VfxMeshes EnemyIceSpear): each one chills.
	GUST (within 14). A freezing blast poured out of its claws: steady
	damage and a heavy slow while you stand in it.
	BLINK (any range, now and then). It folds into the snow, reappears
	behind you and rakes.
]]

local VoxelMoves = require(script.Parent.VoxelMoves)
local Kit = VoxelMoves.Kit
local V = Vector3.new

local Tuning = {
	walkSpeed = 9,
	shardSpeed = 60,
	shardDamage = 8,
	shardChill = { 0.7, 1.5 },
	gustReach = 14,
	gustArc = 30,
	gustDamage = 3,
	gustChill = { 0.45, 1 },
	blinkBehind = 6,
	rakeReach = 7,
	rakeArc = 70,
	rakeDamage = 12,
}

local function throw(entry, move, side)
	local from = VoxelMoves.point(entry, V(side * 9, 34, -10))
	local goal = VoxelMoves.aimOf(entry, move) + Vector3.new(math.random() * 2 - 1, 1.5, math.random() * 2 - 1)
	local direction = (goal - from).Unit
	VoxelMoves.projectile({
		origin = from, velocity = direction * Tuning.shardSpeed, gravity = 0, radius = 2, maxLife = 1.2,
		style = "iceSpear",
		onHit = function(at, players)
			VoxelMoves.fx("burst", "iceShatter", at, 1)
			VoxelMoves.hit(entry, players, Tuning.shardDamage, { slow = Tuning.shardChill })
		end,
	})
end

return VoxelMoves.trait({
	rig = "BlizzardWraith",
	walkSpeed = Tuning.walkSpeed,
	closeTo = 8,
	band = 10,
	gap = 0.6,
	moves = {
		{
			name = "shards", range = { 8, 36 }, cooldown = 4.5, weight = 2,
			track = 1.1, turnRate = 4,
			start = function(entry)
				VoxelMoves.fx("cast", "frost", entry.model, "BlizzardWraith", "rightClaw", 0.75)
				VoxelMoves.fx("cast", "frost", entry.model, "BlizzardWraith", "leftClaw", 0.75)
			end,
			events = {
				s1 = function(entry, move) throw(entry, move, 1) end,
				s2 = function(entry, move) throw(entry, move, -1) end,
				s3 = function(entry, move) throw(entry, move, 0) end,
			},
		},
		{
			name = "gust", range = { 0, 14 }, cooldown = 7, weight = 1.4,
			track = 1.7, turnRate = 1.6,
			events = {
				start = function(entry)
					VoxelMoves.fx("cone", "frost", entry.model, "BlizzardWraith", "core", Tuning.gustReach, Tuning.gustArc, 1.2)
				end,
			},
			tick = function(entry, move, t)
				local marks = move.clip.marks
				if t >= marks.start and t < marks.stop and t >= (move.nextTick or 0) then
					move.nextTick = t + 0.25
					local feet = Kit.feet(entry)
					local caught = VoxelMoves.inCone(feet, VoxelMoves.look(entry), Tuning.gustReach, Tuning.gustArc, 8)
					VoxelMoves.hit(entry, caught, Tuning.gustDamage, { slow = Tuning.gustChill })
				end
			end,
		},
		{
			name = "blink", range = { 0, 30 }, cooldown = 11, weight = 0.8, opener = 5,
			events = {
				vanish = function(entry)
					local feet = Kit.feet(entry)
					VoxelMoves.fx("burst", "snowGust", feet + Vector3.yAxis * 3, 1.3)
					VoxelMoves.fx("trail", "frostVeil", entry.model, "BlizzardWraith", "core", 0.6)
				end,
				appear = function(entry, move)
					local aim = VoxelMoves.aimOf(entry, move)
					local back = -VoxelMoves.look(entry)
					local spot = VoxelMoves.ground(aim + Kit.flat(aim - Kit.feet(entry)) * Tuning.blinkBehind)
					if (spot - aim).Magnitude > 12 then
						spot = VoxelMoves.ground(aim + back * Tuning.blinkBehind)
					end
					Kit.place(entry, spot, Kit.flat(aim - spot))
					VoxelMoves.fx("burst", "snowGust", spot + Vector3.yAxis * 3, 1.1)
				end,
				hit = function(entry)
					local feet = Kit.feet(entry)
					local look = VoxelMoves.look(entry)
					VoxelMoves.fx("arc", "frost", feet + Vector3.yAxis * 4, look, Tuning.rakeReach)
					VoxelMoves.hit(entry, VoxelMoves.inCone(feet, look, Tuning.rakeReach, Tuning.rakeArc, 8), Tuning.rakeDamage, {
						slow = Tuning.shardChill, hitFx = "iceShatter",
					})
				end,
			},
		},
	},
})
