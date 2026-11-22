--[[
	Prism Beetle - a crystal-shelled beetle of the Prismatic Geode (rig
	Shared.Enemies.VoxelRigs.PrismBeetle, moves on VoxelMoves builders).

	ROLL (8-30). Tucks in and rolls straight at you, a prism trail behind.
	GORE (within 5). Tosses you on its horn.
	FLASH (within 7). Lifts its shell and flashes: a burst of light.
]]

local VoxelMoves = require(script.Parent.VoxelMoves)
local V = Vector3.new

return VoxelMoves.trait({
	rig = "PrismBeetle",
	walkSpeed = 9,
	closeTo = 4,
	gap = 0.5,
	moves = {
		VoxelMoves.charge({
			name = "roll", range = { 8, 30 }, cooldown = 6, weight = 1.5, track = 0.4, turnRate = 3,
			speed = 30, front = V(0, 8, -10), reach = 4.5, damage = 9, knock = { 50, 30 },
			trail = { "prismCharge", "body", 1.1 }, burst = "crystalSnap",
		}),
		VoxelMoves.melee({
			name = "gore", range = { 0, 5 }, cooldown = 2, weight = 2, track = 0.25,
			reach = 5, arc = 40, damage = 8, knock = { 15, 50 }, hitFx = "crystalSnap",
		}),
		VoxelMoves.slam({
			name = "flash", mark = "flash", range = { 0, 7 }, cooldown = 7, weight = 1,
			radius = 7, damage = 6, burst = "prismHit", burstSize = 1.4, burstHeight = 2, ring = "crystal",
		}),
	},
})
