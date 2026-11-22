--[[
	Penguin - waddling Tundra penguins in groups (an animal: harmless until
	you hit one). Rig Shared.Enemies.VoxelRigs.Penguin.

	SLIDE (3-16). Flops onto its belly and toboggans into you.
]]

local VoxelMoves = require(script.Parent.VoxelMoves)
local V = Vector3.new

return VoxelMoves.trait({
	rig = "Penguin",
	walkSpeed = 6,
	closeTo = 4,
	gap = 0.8,
	moves = {
		VoxelMoves.charge({
			name = "slide", range = { 3, 16 }, cooldown = 3.5, weight = 1, track = 0.3, turnRate = 4,
			speed = 22, front = V(0, 4, -6), reach = 3, damage = 4, knock = { 30, 10 },
			trail = { "frostTail", "body", 0.9 }, burst = "snowSlide",
		}),
	},
})
