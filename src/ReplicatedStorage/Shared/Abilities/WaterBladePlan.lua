--[[
	Water Blade (Tide): one clock for the server's hits and every observer's
	picture. Built after the user's water-slash reference (2026-11-16).

	The caster raises the blade overhead while water winds round it, then
	brings it down: a fat crescent of water sweeps through the swing and
	slams the ground a few studs ahead. The water bursts there into a splash
	crown and a geyser of spikes, spreads into a puddle, and the shock runs
	on along the ground as smaller geysers, one after another. Bubbles drift
	up off the puddle while it drains.

	  0 ........... WindUp        blade overhead, water gathering at the hand
	  WindUp ...... + Sweep       the crescent sweeps down
	  impactAt() .. the slam: crown, geyser, puddle (the big hit)
	  surgeAt(i) .. geyser i along the ground (the follow-up hits)
	  ............. + Drain       the puddle drains, bubbles rise
]]
local Plan = {}

Plan.Tuning = {
	WindUp = 0.32,
	Sweep = 0.12,
	-- The slam lands this far ahead of the caster's feet.
	Reach = 9,
	SlamRadius = 10,
	-- Above the slam's ground point that still counts (below: 3 studs).
	HitHeight = 12,
	SlamDamage = 24,
	SlamPush = 24,
	SlamLift = 30,

	-- The surge: smaller geysers further along the swing.
	Surges = { 15.5, 22, 28.5 },
	SurgeDelay = 0.1,
	SurgeStep = 0.09,
	SurgeRadius = 6,
	SurgeDamage = 12,
	SurgePush = 18,
	SurgeLift = 22,

	Drain = 2.1,
}

local T = Plan.Tuning

function Plan.impactAt()
	return T.WindUp + T.Sweep
end

-- When surge geyser `index` (1 = nearest) breaks.
function Plan.surgeAt(index)
	return Plan.impactAt() + T.SurgeDelay + (index - 1) * T.SurgeStep
end

function Plan.duration()
	return Plan.impactAt() + T.Drain
end

-- The flat direction of the swing.
function Plan.forward(origin: CFrame, target: Vector3?)
	local look = if target then target - origin.Position else origin.LookVector
	look = Vector3.new(look.X, 0, look.Z)
	if look.Magnitude < 0.5 then
		look = Vector3.new(origin.LookVector.X, 0, origin.LookVector.Z)
	end
	return if look.Magnitude > 0.01 then look.Unit else Vector3.new(0, 0, -1)
end

-- How high a rise the surge climbs from one geyser to the next: voxel
-- ground is stepped, and a block or two is not a wall.
local CLIMB = 8

--[[
	Ground points along the swing: [1] is the slam, then one per surge. The
	run follows steps up and down and stops at the first wall taller than
	CLIMB, so the list can be shorter than 1 + #T.Surges. The slam point
	is always there (it falls back to the level of the caster's feet).
]]
function Plan.points(origin: Vector3, forward: Vector3, params)
	local down = workspace:Raycast(origin + Vector3.new(0, 2, 0), Vector3.new(0, -16, 0), params)
	local feet = if down then down.Position else origin - Vector3.new(0, 3, 0)
	local lift = Vector3.new(0, CLIMB, 0)
	local points = {}
	local last = feet
	local distances = { T.Reach }
	for _, d in ipairs(T.Surges) do
		table.insert(distances, d)
	end
	for i, distance in ipairs(distances) do
		local base = feet + forward * distance
		base = Vector3.new(base.X, last.Y, base.Z)
		if workspace:Raycast(last + lift, base - last, params) then
			if i == 1 then
				-- Facing a wall: the water slams against its foot.
				points[1] = last + forward * math.min(2, distance)
			end
			break
		end
		local hit = workspace:Raycast(base + lift, Vector3.new(0, -(CLIMB + 30), 0), params)
		local point = if hit then hit.Position else base
		points[i] = point
		last = point
	end
	return points, feet
end

return Plan
