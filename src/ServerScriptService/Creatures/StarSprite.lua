--[[
	Star Sprite - little living stars of Starfall Hollow. Rig
	Shared.Enemies.VoxelRigs.StarSprite; Temperaments "kiter".

	TWINKLE (5-26). Flicks a mote of starlight.
	NOVA (within 7). Spins up and bursts in a ring of starlight.
]]

local VoxelMoves = require(script.Parent.VoxelMoves)
local V = Vector3.new

return VoxelMoves.trait({
	rig = "StarSprite",
	walkSpeed = 9,
	closeTo = 6,
	band = 10,
	gap = 0.6,
	moves = {
		VoxelMoves.shot({
			name = "twinkle", range = { 5, 26 }, cooldown = 2.8, weight = 2, track = 0.4, turnRate = 5,
			from = V(0, 16, -3), speed = 45, style = "starMote", damage = 4, burst = "starBurst",
		}),
		VoxelMoves.slam({
			name = "nova", range = { 0, 7 }, cooldown = 6, weight = 1, track = 0.2,
			ahead = 0, radius = 6, damage = 5, knock = { 30, 15 },
			burst = "starNova", burstHeight = 2, ring = "astral",
		}),
	},
})
