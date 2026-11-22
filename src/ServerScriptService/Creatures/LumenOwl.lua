--[[
	Lumen Owl - a glowing owl of the Hallow night that never lands (rig
	Shared.Enemies.VoxelRigs.LumenOwl, moves on VoxelMoves; Temperaments
	"kiter").

	VOLLEY (8-32). Four feathers flung on the wingbeat (a Blender mesh,
	VfxMeshes EnemyFeather).
	DIVE (6-26). Folds its wings and dives through you talons first.
	FLASH (within 12). Spreads its wings and flares: anyone facing it is
	dazzled.
]]

local VoxelMoves = require(script.Parent.VoxelMoves)
local Kit = VoxelMoves.Kit
local V = Vector3.new

local Tuning = {
	flashRadius = 12,
	flashDamage = 4,
	dazzleSeconds = 1.4,
}

return VoxelMoves.trait({
	rig = "LumenOwl",
	walkSpeed = 10,
	closeTo = 8,
	band = 12,
	gap = 0.6,
	moves = {
		VoxelMoves.shot({
			name = "volley", marks = { "f1", "f2", "f3", "f4" }, range = { 8, 32 }, cooldown = 4.5, weight = 2,
			track = 1.0, turnRate = 4, from = V(0, 22, -6), speed = 55, spread = 2,
			style = "featherShot", damage = 5, burst = "featherHit",
		}),
		VoxelMoves.charge({
			name = "dive", range = { 6, 26 }, cooldown = 6.5, weight = 1.3, track = 0.45, turnRate = 3,
			speed = 34, front = V(0, 14, -6), reach = 5, damage = 11, knock = { 45, 25 },
			trail = { "prismCharge", "chest", 0.9 }, burst = "featherHit",
		}),
		{
			name = "flash", range = { 0, 12 }, cooldown = 9, weight = 1, opener = 4,
			start = function(entry)
				VoxelMoves.fx("cast", "moon", entry.model, "LumenOwl", "eyes", 0.6)
			end,
			events = {
				flash = function(entry)
					local feet = Kit.feet(entry)
					VoxelMoves.fx("burst", "eyespot", VoxelMoves.point(entry, V(0, 30, -5)), 1.5)
					local caught = VoxelMoves.inCircle(feet, Tuning.flashRadius, 12)
					for _, player in ipairs(caught) do
						VoxelMoves.fxTo(player, "dazzle", Tuning.dazzleSeconds)
					end
					VoxelMoves.hit(entry, caught, Tuning.flashDamage)
				end,
			},
		},
	},
})
