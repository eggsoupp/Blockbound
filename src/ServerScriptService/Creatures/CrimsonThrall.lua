--[[
	Crimson Thrall - a hooded husk of the Crimson with whip tendrils (rig
	Shared.Enemies.VoxelRigs.CrimsonThrall, moves on VoxelMoves).

	LASH (within 11). The right tendril cracked across in front of it:
	a bleeding cut that throws you back.
	HOOK (6-14). Both tendrils flung at you: the first player along them is
	hooked and hauled in, and bitten if they arrive.
	FRENZY (within 8). Three quick alternating cracks.
]]

local VoxelMoves = require(script.Parent.VoxelMoves)
local Kit = VoxelMoves.Kit
local V = Vector3.new

local Tuning = {
	walkSpeed = 8,
	lashReach = 11,
	lashArc = 60,
	lashDamage = 11,
	hookReach = 14,
	hookDamage = 6,
	biteDamage = 10,
	frenzyReach = 8,
	frenzyArc = 70,
	frenzyDamage = 6,
}

local function crack(entry, reach, arc, damage, side)
	local feet = Kit.feet(entry)
	local look = VoxelMoves.look(entry)
	VoxelMoves.fx("arc", "blood", feet + Vector3.yAxis * 3, look, reach)
	VoxelMoves.fx("slash", "blood", entry.model, "CrimsonThrall", side, 0.25)
	VoxelMoves.hit(entry, VoxelMoves.inCone(feet, look, reach, arc, 7), damage, {
		knock = { from = feet, speed = 28, lift = 12 }, dot = { 2, 2, 0.8, "bleed" }, hitFx = "bloodHit",
	})
end

return VoxelMoves.trait({
	rig = "CrimsonThrall",
	walkSpeed = Tuning.walkSpeed,
	closeTo = 6,
	gap = 0.6,
	moves = {
		{
			name = "lash", range = { 0, 11 }, cooldown = 2.6, weight = 2,
			track = 0.4, turnRate = 5,
			events = { hit = function(entry) crack(entry, Tuning.lashReach, Tuning.lashArc, Tuning.lashDamage, "rightHook") end },
		},
		{
			name = "hook", range = { 6, 14 }, cooldown = 7, weight = 1.4,
			track = 0.5, turnRate = 5,
			events = {
				hook = function(entry, move)
					local from = VoxelMoves.point(entry, V(0, 30, -8))
					local look = VoxelMoves.look(entry)
					local to = from + look * Tuning.hookReach
					VoxelMoves.fx("lash", "blood", from, to)
					local caught = VoxelMoves.along(from, to, 2.6)
					if caught[1] then
						move.hooked = caught[1]
						VoxelMoves.hit(entry, { caught[1] }, Tuning.hookDamage, {
							pull = { to = VoxelMoves.ahead(entry, 3), speed = 70, lift = 18 }, hitFx = "bloodHit",
						})
					end
				end,
				bite = function(entry, move)
					local player = move.hooked
					if not player then
						return
					end
					local front = VoxelMoves.ahead(entry, 3)
					for _, p in ipairs(VoxelMoves.inCircle(front, 5, 7)) do
						if p == player then
							VoxelMoves.hit(entry, { p }, Tuning.biteDamage, { dot = { 3, 2, 0.8, "bleed" }, hitFx = "bloodHit" })
						end
					end
				end,
			},
		},
		{
			name = "frenzy", range = { 0, 8 }, cooldown = 6, weight = 1.2,
			track = 0.8, turnRate = 6,
			events = {
				a = function(entry) crack(entry, Tuning.frenzyReach, Tuning.frenzyArc, Tuning.frenzyDamage, "rightHook") end,
				b = function(entry) crack(entry, Tuning.frenzyReach, Tuning.frenzyArc, Tuning.frenzyDamage, "leftHook") end,
				c = function(entry) crack(entry, Tuning.frenzyReach, Tuning.frenzyArc, Tuning.frenzyDamage, "rightHook") end,
			},
		},
	},
})
