--[[
	Starseer - the rare watcher of Starfall Hollow (rig
	Shared.Enemies.VoxelRigs.Starseer, moves on VoxelMoves). Keeps its
	distance (Temperaments "kiter").

	METEOR (8-40). Marks the ground under you and calls a star down on the
	mark a moment later: step out of the circle.
	BEAM (6-30). Stares a beam out of its eye along a line at you.
	GRAVITY (within 14). Drags everyone near toward it, then crushes them
	in a burst of stars.
]]

local VoxelMoves = require(script.Parent.VoxelMoves)
local Kit = VoxelMoves.Kit
local V = Vector3.new

local Tuning = {
	walkSpeed = 7,
	meteorRadius = 5,
	meteorDamage = 18,
	beamRange = 30,
	beamDamage = 13,
	gravityRadius = 14,
	gravityDamage = 8,
}

local gravity = VoxelMoves.slam({
	name = "gravity", mark = "pull", range = { 0, 14 }, cooldown = 9, weight = 1, opener = 3,
	cast = { "astral", "eye", 0.9 },
	radius = Tuning.gravityRadius, damage = Tuning.gravityDamage, pull = { 70, 10 },
	burst = "starNova", burstSize = 1.6, burstHeight = 4, ring = "astral",
})

return VoxelMoves.trait({
	rig = "Starseer",
	walkSpeed = Tuning.walkSpeed,
	closeTo = 10,
	band = 14,
	gap = 0.8,
	moves = {
		{
			name = "meteor", range = { 8, 40 }, cooldown = 5.5, weight = 1.8,
			start = function(entry)
				VoxelMoves.fx("cast", "astral", entry.model, "Starseer", "rightHand", 1.3)
				VoxelMoves.fx("cast", "astral", entry.model, "Starseer", "leftHand", 1.3)
			end,
			events = {
				mark = function(entry, move)
					move.spot = VoxelMoves.ground(VoxelMoves.aimOf(entry, move))
					VoxelMoves.fx("mark", "astral", move.spot, Tuning.meteorRadius, 0.9)
				end,
				strike = function(entry, move)
					local at = move.spot or VoxelMoves.ground(VoxelMoves.aimOf(entry, move))
					VoxelMoves.fx("fall", "astral", at)
					task.delay(0.32, function()
						VoxelMoves.fx("burst", "starNova", at, 1.1)
						VoxelMoves.fx("shake", at, 0.6, 35)
						VoxelMoves.hit(entry, VoxelMoves.inCircle(at, Tuning.meteorRadius, 7), Tuning.meteorDamage, {
							knock = { from = at, speed = 25, lift = 40 },
						})
					end)
				end,
			},
		},
		{
			name = "beam", range = { 6, 30 }, cooldown = 6, weight = 1.4, track = 0.5, turnRate = 3,
			start = function(entry)
				VoxelMoves.fx("cast", "astral", entry.model, "Starseer", "eye", 0.6)
			end,
			events = {
				hit = function(entry, move)
					local from = VoxelMoves.point(entry, V(0, 43, -5))
					local aim = VoxelMoves.aimOf(entry, move) + Vector3.new(0, 1.5, 0)
					local to = from + (aim - from).Unit * Tuning.beamRange
					VoxelMoves.fx("lash", "astral", from, to)
					VoxelMoves.hit(entry, VoxelMoves.along(from, to, 2.4), Tuning.beamDamage, { hitFx = "starBurst" })
				end,
			},
		},
		gravity,
	},
})
