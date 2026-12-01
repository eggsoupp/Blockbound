--[[
	Cave Troll - a huge hunched troll, rare in the caves (and now and then
	the Glowshroom Grotto). Rig Shared.Enemies.VoxelRigs.CaveTroll, moves
	on VoxelMoves.

	SMASH (within 11). The spiked club comes down in front of it.
	BOULDER (10-36). Rips a boulder out of the floor and throws it (a
	Blender mesh, VfxMeshes EnemyRockChunk, troll-sized).
	POUND (within 14). Hammers the ground with both fists: a shockwave, and
	rubble falls round you a moment later (each fall is marked first).
	SWIPE (within 9). A backhand of the left fist.
]]

local VoxelMoves = require(script.Parent.VoxelMoves)
local Kit = VoxelMoves.Kit
local V = Vector3.new

local Tuning = {
	rubbleCount = 5,
	rubbleSpread = 9,
	rubbleRadius = 2.5,
	rubbleDamage = 6,
	rubbleWarning = 0.5,
}

local function rubble(entry, active)
	local aim = VoxelMoves.ground(VoxelMoves.aimOf(entry, active))
	for i = 1, Tuning.rubbleCount do
		local a = math.random() * math.pi * 2
		local r = if i == 1 then 0 else 2 + math.random() * Tuning.rubbleSpread
		local p = VoxelMoves.ground(aim + Vector3.new(math.cos(a) * r, 0, math.sin(a) * r))
		task.delay(i * 0.12, function()
			if not entry.model.Parent then
				return
			end
			VoxelMoves.fx("mark", "wood", p, Tuning.rubbleRadius, Tuning.rubbleWarning + 0.2)
			task.delay(Tuning.rubbleWarning, function()
				VoxelMoves.fx("fall", "dust", p)
				task.delay(0.32, function()
					VoxelMoves.fx("burst", "rockHit", p, 1)
					VoxelMoves.hit(entry, VoxelMoves.inCircle(p, Tuning.rubbleRadius, 7), Tuning.rubbleDamage)
				end)
			end)
		end)
	end
end

local boulder = VoxelMoves.shot({
	name = "boulder", range = { 10, 36 }, cooldown = 6, weight = 1.4, track = 1.0, turnRate = 3,
	from = V(0, 80, -4), flight = 1.1, gravity = 70, style = "boulder",
	radius = 5, damage = 15, knock = { 30, 30 }, burst = "moleErupt", burstSize = 1.2, ring = "dust",
})
boulder.events.grab = function(entry)
	local at = VoxelMoves.ahead(entry, 4)
	VoxelMoves.fx("burst", "rockHit", at, 1.4)
	VoxelMoves.fx("burst", "dirtSpray", at, 1.2)
end

local pound = VoxelMoves.slam({
	name = "pound", range = { 0, 14 }, cooldown = 8, weight = 1.1, opener = 3, track = 0.6,
	ahead = 2, radius = 13, damage = 13, knock = { 30, 50 }, shake = 1.4,
	burst = "quake", burstSize = 1.5, ring = "dust",
})
pound.events.rubble = rubble

return VoxelMoves.trait({
	rig = "CaveTroll",
	walkSpeed = 6,
	closeTo = 8,
	gap = 0.9,
	moves = {
		VoxelMoves.slam({
			name = "smash", range = { 0, 11 }, cooldown = 4.5, weight = 2, track = 0.55, turnRate = 2.5,
			ahead = 8, radius = 6, damage = 18, knock = { 20, 55 }, shake = 1.0,
			burst = "quake", burstSize = 1.4, ring = "dust",
		}),
		boulder,
		pound,
		VoxelMoves.melee({
			name = "swipe", range = { 0, 9 }, cooldown = 3, weight = 1.6, track = 0.3, turnRate = 4,
			reach = 9, arc = 90, damage = 12, knock = { 60, 20 }, burst = "rockHit",
		}),
	},
})
