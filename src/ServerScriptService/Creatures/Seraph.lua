--[[
	Seraph - a winged knight of the Hallow, a rare giant that hovers. Rig
	Shared.Enemies.VoxelRigs.Seraph, moves on VoxelMoves.

	THRUST (within 11). A long spear thrust.
	JAVELIN (10-40). A javelin of light (a Blender mesh, VfxMeshes
	EnemyJavelin) thrown hard and straight.
	JUDGEMENT (6-34). Raises its spear: a sigil marks the ground under
	everyone near, and a column of light falls on each mark a second later.
	Step out of it.
	GUST (within 14). Sweeps its wings forward and blows you away.
]]

local VoxelMoves = require(script.Parent.VoxelMoves)
local Kit = VoxelMoves.Kit
local V = Vector3.new

local Tuning = {
	judgeRange = 34,
	judgeRadius = 4,
	judgeDamage = 14,
}

local function mark(entry, active)
	active.spots = {}
	for _, player in ipairs(VoxelMoves.inCircle(Kit.feet(entry), Tuning.judgeRange, 20)) do
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		if root then
			table.insert(active.spots, VoxelMoves.ground(root.Position))
		end
	end
	if #active.spots == 0 then
		table.insert(active.spots, VoxelMoves.ground(VoxelMoves.aimOf(entry, active)))
	end
	for _, p in ipairs(active.spots) do
		VoxelMoves.fx("mark", "gold", p, Tuning.judgeRadius, 1.0)
	end
end

local function strike(entry, active)
	for _, p in ipairs(active.spots or {}) do
		VoxelMoves.fx("pillar", "holy", p, Tuning.judgeRadius)
		VoxelMoves.hit(entry, VoxelMoves.inCircle(p, Tuning.judgeRadius, 8), Tuning.judgeDamage, {
			knock = { from = p, speed = 10, lift = 40 },
		})
	end
end

return VoxelMoves.trait({
	rig = "Seraph",
	walkSpeed = 8,
	closeTo = 9,
	gap = 0.8,
	moves = {
		VoxelMoves.melee({
			name = "thrust", range = { 0, 11 }, cooldown = 2.8, weight = 2, track = 0.3, turnRate = 4,
			reach = 11, arc = 25, damage = 13, knock = { 45, 10 }, burst = "holyHit",
		}),
		VoxelMoves.shot({
			name = "javelin", range = { 10, 40 }, cooldown = 4.5, weight = 1.6, track = 0.8, turnRate = 3,
			cast = { "holy", "leftHand", 0.85 },
			from = V(-10, 70, -10), speed = 75, style = "javelin", hitRadius = 2.5,
			damage = 11, burst = "holyHit",
		}),
		{
			name = "judgement", range = { 6, 34 }, cooldown = 10, weight = 1.1, opener = 4, track = 0.6,
			start = function(entry)
				VoxelMoves.fx("cast", "holy", entry.model, "Seraph", "spearTip", 1.7)
			end,
			events = { call = mark, strike = strike },
		},
		VoxelMoves.slam({
			name = "gust", range = { 0, 14 }, cooldown = 7, weight = 1, track = 0.4,
			ahead = 0, radius = 14, damage = 6, knock = { 75, 25 },
			burst = "holyGust", burstHeight = 4, burstSize = 1.2, ring = "gold",
		}),
	},
})
