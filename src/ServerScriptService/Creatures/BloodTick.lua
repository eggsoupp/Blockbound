--[[
	Blood Tick - Crimson ticks at night. Rig Shared.Enemies.VoxelRigs.BloodTick.

	BITE (within 4). Sinks its barbed jaws in: you bleed for a moment and it
	heals on what it drinks.
	LEAP (4-10). Springs at you (EnemyConfig's lunge numbers).
]]

local VoxelMoves = require(script.Parent.VoxelMoves)
local Kit = VoxelMoves.Kit

local Tuning = {
	reach = 4,
	damage = 4,
	bleed = { 4, 1, 0.7, "bleed" },
	drink = 6,
}

return VoxelMoves.trait({
	rig = "BloodTick",
	walkSpeed = 10,
	closeTo = 3,
	gap = 0.6,
	moves = {
		{
			name = "bite", range = { 0, 4 }, cooldown = 3, weight = 2, track = 0.25, turnRate = 6,
			events = {
				hit = function(entry)
					local feet = Kit.feet(entry)
					local caught = VoxelMoves.inCone(feet, VoxelMoves.look(entry), Tuning.reach, 45, 7)
					local n = VoxelMoves.hit(entry, caught, Tuning.damage, { dot = Tuning.bleed, hitFx = "bloodHit" })
					if n > 0 then
						Kit.service().heal(entry.model, Tuning.drink * n)
					end
				end,
			},
		},
		{ name = "leap", lunge = true, range = { 4, 10 }, cooldown = 4.5, weight = 1 },
	},
})
