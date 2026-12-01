--[[
	Mosquito - crow-sized lake mosquitoes at night. Rig
	Shared.Enemies.VoxelRigs.Mosquito.

	DRAIN (within 5). Dips its needle into you: you bleed for a moment and
	it heals on what it drinks.
]]

local VoxelMoves = require(script.Parent.VoxelMoves)
local Kit = VoxelMoves.Kit

local Tuning = {
	reach = 4.5,
	damage = 3,
	bleed = { 3, 1, 0.6, "bleed" },
	drink = 6,
}

return VoxelMoves.trait({
	rig = "Mosquito",
	walkSpeed = 11,
	closeTo = 3,
	gap = 0.7,
	moves = {
		{
			name = "drain", range = { 0, 5 }, cooldown = 3.5, weight = 1, track = 0.35, turnRate = 6,
			events = {
				stab = function(entry)
					local feet = Kit.feet(entry)
					local caught = VoxelMoves.inCone(feet, VoxelMoves.look(entry), Tuning.reach, 50, 8)
					local n = VoxelMoves.hit(entry, caught, Tuning.damage, { dot = Tuning.bleed, hitFx = "bloodHit" })
					if n > 0 then
						Kit.service().heal(entry.model, Tuning.drink * n)
					end
				end,
			},
		},
	},
})
