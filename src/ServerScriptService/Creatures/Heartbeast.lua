--[[
	Heartbeast - a flesh golem of the Crimson with a heart in its open chest
	(rig Shared.Enemies.VoxelRigs.Heartbeast, moves on VoxelMoves).

	SLAM (within 9). Both fists overhead and down: a quake in front of it
	that throws you up.
	SWIPE (within 10). A wide backhand that sends you flying sideways.
	PULSE (within 14). The heart bursts out a shockwave round it, and every
	Crimson creature it reaches is healed.
]]

local ServerScriptService = game:GetService("ServerScriptService")

local VoxelMoves = require(script.Parent.VoxelMoves)
local Kit = VoxelMoves.Kit
local V = Vector3.new

local Tuning = {
	walkSpeed = 7,
	slamRadius = 9,
	slamDamage = 17,
	swipeReach = 10,
	swipeArc = 75,
	swipeDamage = 13,
	pulseRadius = 14,
	pulseDamage = 9,
	healShare = 0.15,
	healRadius = 30,
}

local function service()
	return require(ServerScriptService.EnemyService)
end

return VoxelMoves.trait({
	rig = "Heartbeast",
	walkSpeed = Tuning.walkSpeed,
	closeTo = 7,
	gap = 0.7,
	moves = {
		{
			name = "slam", range = { 0, 9 }, cooldown = 5, weight = 1.6,
			track = 0.6, turnRate = 3,
			start = function(entry)
				VoxelMoves.fx("cast", "heart", entry.model, "Heartbeast", "heart", 1)
			end,
			events = {
				hit = function(entry)
					local at = VoxelMoves.ground(VoxelMoves.ahead(entry, 6))
					VoxelMoves.fx("burst", "fleshSlam", at, 1.4)
					VoxelMoves.fx("ring", "blood", at, Tuning.slamRadius)
					VoxelMoves.fx("shake", at, 1, 50)
					VoxelMoves.hit(entry, VoxelMoves.inCircle(at, Tuning.slamRadius, 7), Tuning.slamDamage, {
						knock = { from = at, speed = 30, lift = 60 },
					})
				end,
			},
		},
		{
			name = "swipe", range = { 0, 10 }, cooldown = 2.6, weight = 2,
			track = 0.35, turnRate = 4,
			events = {
				hit = function(entry)
					local feet = Kit.feet(entry)
					local look = VoxelMoves.look(entry)
					VoxelMoves.fx("arc", "blood", feet + Vector3.yAxis * 5, look, Tuning.swipeReach)
					VoxelMoves.hit(entry, VoxelMoves.inCone(feet, look, Tuning.swipeReach, Tuning.swipeArc, 8), Tuning.swipeDamage, {
						knock = { from = feet - Kit.flat(look:Cross(Vector3.yAxis)) * 6, speed = 55, lift = 25 }, hitFx = "bloodHit",
					})
				end,
			},
		},
		{
			name = "pulse", range = { 0, 14 }, cooldown = 10, weight = 1, opener = 4,
			start = function(entry)
				VoxelMoves.fx("cast", "heart", entry.model, "Heartbeast", "heart", 0.9)
			end,
			events = {
				pulse = function(entry)
					local heart = VoxelMoves.point(entry, V(0, 45, -11))
					local feet = Kit.feet(entry)
					VoxelMoves.fx("burst", "heartPulse", heart, 1.6)
					VoxelMoves.fx("ring", "heart", feet, Tuning.pulseRadius)
					VoxelMoves.fx("shake", feet, 0.6, 40)
					VoxelMoves.hit(entry, VoxelMoves.inCircle(feet, Tuning.pulseRadius, 9), Tuning.pulseDamage, {
						knock = { from = feet, speed = 60, lift = 30 },
					})
					-- The Crimson heals round it.
					local Service = service()
					Service.forEachNear(feet, Tuning.healRadius, function(model)
						local name, _, maxHealth = Service.describe(model)
						local def = name and require(game:GetService("ReplicatedStorage").Shared.Enemies.EnemyConfig).Definitions[name]
						local crimson = def and type(def.spawnBiomes) == "table" and (table.find(def.spawnBiomes, "Crimson") or def.spawnBiomes.Crimson)
						if crimson and maxHealth then
							Service.heal(model, maxHealth * Tuning.healShare)
						end
					end)
				end,
			},
		},
	},
})
