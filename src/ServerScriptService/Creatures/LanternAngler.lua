--[[
	Lantern Angler - a cave angler on stubby legs (rig
	Shared.Enemies.VoxelRigs.LanternAngler, moves on VoxelMoves).

	FLASH (within 14). Swings its lure in front of you and flashes it:
	anyone facing it is dazzled for a moment.
	BITE (within 6). A huge snapping underbite.
	LUNGE (7-14). Leaps at you jaws first (the hop lunge).
]]

local VoxelMoves = require(script.Parent.VoxelMoves)
local Kit = VoxelMoves.Kit
local V = Vector3.new

local Tuning = {
	flashReach = 14,
	flashArc = 60,
	flashDamage = 3,
	dazzleSeconds = 1.6,
}

return VoxelMoves.trait({
	rig = "LanternAngler",
	walkSpeed = 7,
	closeTo = 4,
	gap = 0.6,
	moves = {
		{
			name = "flash", range = { 0, 14 }, cooldown = 9, weight = 1.2, opener = 3, track = 0.4,
			start = function(entry)
				VoxelMoves.fx("cast", "lure", entry.model, "LanternAngler", "lure", 0.55)
			end,
			events = {
				flash = function(entry)
					local feet = Kit.feet(entry)
					VoxelMoves.fx("burst", "lureFlash", VoxelMoves.point(entry, V(0, 21, -14)), 1.4)
					local caught = VoxelMoves.inCone(feet, VoxelMoves.look(entry), Tuning.flashReach, Tuning.flashArc, 9)
					for _, player in ipairs(caught) do
						VoxelMoves.fxTo(player, "dazzle", Tuning.dazzleSeconds)
					end
					VoxelMoves.hit(entry, caught, Tuning.flashDamage)
				end,
			},
		},
		VoxelMoves.melee({
			name = "bite", range = { 0, 6 }, cooldown = 1.9, weight = 2.2, track = 0.3, turnRate = 6,
			reach = 6.5, arc = 45, damage = 12, hitFx = "abyssBite",
		}),
		{ name = "lunge", range = { 7, 14 }, cooldown = 6, weight = 1, lunge = true },
	},
})
