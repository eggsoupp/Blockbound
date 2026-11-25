--[[
	Goblin - wiry Plains goblins that roam in packs, often with a Goblin
	Ogre lumbering along, and guard goblin camps (rig
	Shared.Enemies.VoxelRigs.Goblin, moves on VoxelMoves builders).

	SLASH (within 5). Hops in and chops down with its cleaver.
	POUNCE (6-14). Crouches and leaps at you, cleaver high.
]]

local VoxelMoves = require(script.Parent.VoxelMoves)
local V = Vector3.new

return VoxelMoves.trait({
	rig = "Goblin",
	walkSpeed = 10,
	closeTo = 3,
	gap = 0.5,
	moves = {
		VoxelMoves.melee({
			name = "slash", range = { 0, 5 }, cooldown = 1.4, weight = 2.4, track = 0.3, turnRate = 8,
			reach = 5.5, arc = 60, damage = 7, knock = { 18, 6 }, arcFx = "dust", burst = "smallBite",
		}),
		VoxelMoves.charge({
			name = "pounce", range = { 6, 14 }, cooldown = 4.5, weight = 1.2, track = 0.3, turnRate = 6,
			speed = 26, front = V(0, 12, -6), reach = 3.5, damage = 8, knock = { 24, 10 }, burst = "dirtSpray",
		}),
	},
})
