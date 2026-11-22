--[[
	Mire Hydra - a three-headed swamp hydra, rare on the lakes and out more
	in the rain. Rig Shared.Enemies.VoxelRigs.MireHydra, moves on
	VoxelMoves.

	BITE (within 10). The three heads strike one after another.
	SPIT (8-32). Each head spits a glob of venom that bursts where it lands
	and leaves a poison pool.
	RAIN (8-30). All three heads spew venom high: it rains down round you.
	SWEEP (within 12). Spins round once, its tail sweeping everything near.
]]

local VoxelMoves = require(script.Parent.VoxelMoves)
local V = Vector3.new

local MOUTHS = { V(-14, 45, -30), V(0, 53, -36), V(14, 45, -30) }

local Tuning = {
	rainCount = 7,
	rainSpread = 6,
	rainRadius = 2.5,
	rainDamage = 6,
	rainPools = 3,
}

local function spitAt(mark, from)
	return VoxelMoves.shot({
		name = "spit", marks = { mark }, from = from,
		flight = 0.9, gravity = 60, style = "bileGlob",
		radius = 3, damage = 6, burst = "venomSplash", ring = "bile",
		zone = { 3, 0.5, 2, "bilePool", { 0.75, 1 } },
	})
end

local spit = spitAt("s1", MOUTHS[1])
spit.range, spit.cooldown, spit.weight, spit.track, spit.turnRate = { 8, 32 }, 5, 1.6, 0.9, 3
spit.events.s2 = spitAt("s2", MOUTHS[2]).events.s2
spit.events.s3 = spitAt("s3", MOUTHS[3]).events.s3

local function rain(entry, active)
	local aim = VoxelMoves.ground(VoxelMoves.aimOf(entry, active))
	for i = 1, Tuning.rainCount do
		local from = VoxelMoves.point(entry, MOUTHS[(i - 1) % 3 + 1])
		local a = math.random() * math.pi * 2
		local r = if i == 1 then 0 else 2 + math.random() * Tuning.rainSpread
		local goal = VoxelMoves.ground(aim + Vector3.new(math.cos(a) * r, 0, math.sin(a) * r))
		local flight = 1.2 + math.random() * 0.4
		VoxelMoves.projectile({
			origin = from, velocity = VoxelMoves.lob(from, goal, flight, 60), gravity = 60,
			radius = 2, maxLife = flight + 0.4, style = "bileGlob",
			onHit = function(at)
				local ground = VoxelMoves.ground(at)
				VoxelMoves.fx("burst", "venomSplash", ground, 1)
				VoxelMoves.hit(entry, VoxelMoves.inCircle(ground, Tuning.rainRadius, 6), Tuning.rainDamage)
				if i <= Tuning.rainPools then
					VoxelMoves.zone(entry, ground, 3, 3, 0.5, 2, "bilePool", { 0.75, 1 })
				end
			end,
		})
	end
end

return VoxelMoves.trait({
	rig = "MireHydra",
	walkSpeed = 6,
	closeTo = 8,
	gap = 0.8,
	moves = {
		VoxelMoves.melee({
			name = "bite", marks = { "b1", "b2", "b3" }, range = { 0, 10 }, cooldown = 3.2, weight = 2,
			track = 0.8, turnRate = 3, reach = 10, arc = 55, damage = 8, hitFx = "venomBite",
		}),
		spit,
		{
			name = "rain", range = { 8, 30 }, cooldown = 9, weight = 1, opener = 4, track = 0.8,
			start = function(entry)
				VoxelMoves.fx("cast", "bile", entry.model, "MireHydra", "mouthM", 1.0)
			end,
			events = { spew = rain },
		},
		VoxelMoves.slam({
			name = "sweep", range = { 0, 12 }, cooldown = 6, weight = 1.2, track = 0.2,
			ahead = 0, radius = 12, damage = 12, knock = { 50, 20 },
			burst = "tailSweep", burstSize = 1.4, ring = "dust",
		}),
	},
})
