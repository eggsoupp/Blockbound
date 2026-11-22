--[[
	Voltail Eel - a storm eel that crawls out of the lakes when it rains
	(rig Shared.Enemies.VoxelRigs.VoltailEel, moves on VoxelMoves).

	STRIKE (within 9). Coils and bites: a shock that slows.
	DISCHARGE (within 10). Coils tight, crackling, and lets go a ring of
	lightning round itself that stuns (a heavy slow).
	CALLBOLT (8-34). Rears to the sky and marks you; the storm's lightning
	lands on the mark a moment later.
]]

local VoxelMoves = require(script.Parent.VoxelMoves)
local Kit = VoxelMoves.Kit

local Tuning = {
	walkSpeed = 10,
	biteReach = 9,
	biteArc = 40,
	biteDamage = 12,
	shock = { 0.6, 1 },
	dischargeRadius = 10,
	dischargeDamage = 13,
	stun = { 0.3, 1.2 },
	boltRadius = 4.5,
	boltDamage = 17,
}

return VoxelMoves.trait({
	rig = "VoltailEel",
	walkSpeed = Tuning.walkSpeed,
	closeTo = 6,
	gap = 0.5,
	moves = {
		{
			name = "strike", range = { 0, 9 }, cooldown = 2.2, weight = 2.2,
			track = 0.3, turnRate = 7,
			events = {
				hit = function(entry)
					local feet = Kit.feet(entry)
					VoxelMoves.hit(entry, VoxelMoves.inCone(feet, VoxelMoves.look(entry), Tuning.biteReach, Tuning.biteArc, 7), Tuning.biteDamage, {
						slow = Tuning.shock, hitFx = "voltBite",
					})
				end,
			},
		},
		{
			name = "discharge", range = { 0, 10 }, cooldown = 7, weight = 1.2,
			start = function(entry)
				VoxelMoves.fx("trail", "voltCrackle", entry.model, "VoltailEel", "body", 0.9)
				VoxelMoves.fx("trail", "voltCrackle", entry.model, "VoltailEel", "mid", 0.9)
				VoxelMoves.fx("trail", "voltCrackle", entry.model, "VoltailEel", "tail", 0.9)
			end,
			events = {
				zap = function(entry)
					local feet = Kit.feet(entry)
					VoxelMoves.fx("burst", "discharge", feet + Vector3.yAxis * 2, 1.4)
					VoxelMoves.fx("ring", "storm", feet, Tuning.dischargeRadius)
					VoxelMoves.hit(entry, VoxelMoves.inCircle(feet, Tuning.dischargeRadius, 7), Tuning.dischargeDamage, {
						slow = Tuning.stun, knock = { from = feet, speed = 30, lift = 20 },
					})
				end,
			},
		},
		{
			name = "callbolt", range = { 8, 34 }, cooldown = 6, weight = 1.4,
			start = function(entry)
				VoxelMoves.fx("cast", "storm", entry.model, "VoltailEel", "mouth", 1.1)
			end,
			events = {
				mark = function(entry, move)
					move.spot = VoxelMoves.ground(VoxelMoves.aimOf(entry, move))
					VoxelMoves.fx("mark", "storm", move.spot, Tuning.boltRadius, 0.8)
				end,
				strike = function(entry, move)
					local at = move.spot or VoxelMoves.ground(VoxelMoves.aimOf(entry, move))
					VoxelMoves.fx("bolt", "storm", at)
					VoxelMoves.fx("burst", "thunderclap", at, 1)
					VoxelMoves.hit(entry, VoxelMoves.inCircle(at, Tuning.boltRadius, 8), Tuning.boltDamage, {
						slow = Tuning.shock, knock = { from = at, speed = 25, lift = 35 },
					})
				end,
			},
		},
	},
})
