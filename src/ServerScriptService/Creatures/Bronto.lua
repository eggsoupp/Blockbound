--[[
	Bronto - a long-necked giant of the Lakeland, about 13 studs tall (its
	EnemyAssets model is scaled up 1.7x; the reaches below match that size).
	An animal, and a gentle one until you hurt it (EnemyConfig `passive`). Then: it rears up and stomps
	the ground, a quake that hurts and slows everyone around it; it sweeps its
	great tail through anyone behind or beside it; and it bites from the end of
	its long neck. (Creatures.Beast; rig Shared.Enemies.VoxelRigs.Bronto.)
]]

local Beast = require(script.Parent.Beast)

return Beast.trait({
	rig = "Bronto",
	walkSpeed = 4.5,
	closeEnough = 6,
	moves = {
		{
			pose = "sweep", windup = 0.45, seconds = 1.1, cooldown = 3, where = "behind", range = 11,
			hit = { shape = "behind", radius = 13, damage = 16 },
		},
		{
			pose = "stomp", windup = 0.9, seconds = 1.5, cooldown = 6, where = "near", range = 10, lean = 0.35,
			hit = { shape = "around", radius = 11, damage = 14, slow = { 0.5, 1.5 }, fx = "slam" },
		},
		{
			pose = "bite", windup = 0.35, seconds = 0.8, cooldown = 1.6, where = "front", range = 9,
			hit = { shape = "reach", radius = 5, damage = 12, fx = "cut" },
		},
	},
})
