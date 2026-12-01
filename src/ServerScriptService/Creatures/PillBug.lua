--[[
	Pill Bug - cave woodlice. Rig Shared.Enemies.VoxelRigs.PillBug.

	ROLL (4-18). Curls into an armoured ball and rolls into you.
	NIP (within 4). A quick nip.
]]

local VoxelMoves = require(script.Parent.VoxelMoves)
local V = Vector3.new

return VoxelMoves.trait({
	rig = "PillBug",
	walkSpeed = 8,
	closeTo = 3,
	gap = 0.6,
	moves = {
		VoxelMoves.charge({
			name = "roll", range = { 4, 18 }, cooldown = 4.5, weight = 1.5, track = 0.4, turnRate = 4,
			speed = 24, front = V(0, 4, -6), reach = 3, damage = 5, knock = { 35, 15 }, burst = "rockHit",
		}),
		VoxelMoves.melee({
			name = "nip", range = { 0, 4 }, cooldown = 2, weight = 1, track = 0.2,
			reach = 3.5, arc = 50, damage = 3, hitFx = "smallBite",
		}),
	},
})
