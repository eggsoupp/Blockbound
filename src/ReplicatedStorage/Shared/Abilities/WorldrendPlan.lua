-- One clock for Worldrend (Celestial), Signus's beam in a player's hands:
-- the server's hits and every client's pose read the same numbers.
--   charge  the beam's spell gates open in front of the caster's hands while
--           the aim follows the mouse freely
--   fire    the beam runs until it meets a block or fades at its range,
--           turning after the mouse at Turn degrees a second
--   collapse the beam folds away (SignusChoreography's last .35 s)
local Plan = {}

Plan.Tuning = {
	Charge = 1.35,
	Fire = 2.4,
	-- Spell gates drawn in front of the hands (Signus's second form has four).
	Gates = 2,
	-- The explosion where the beam first lands (SignusVFX "impact").
	LandingRadius = 14,
	-- The kick when it fires: studs/s the caster is thrown back, and degrees
	-- the camera's field of view punches out (WorldrendVFX).
	Recoil = 30,
	RecoilTime = 0.18,
	Punch = 9,
	-- SignusChoreography's RiftBeam folds away over the last .35 s it is given.
	Collapse = 0.35,
	-- After the beam: thrown ground still coming down.
	Aftermath = 1.2,

	Range = 130,
	-- The second-form beam is drawn 1.4x wider than the first.
	Radius = 6.5,
	Tick = 0.25,
	-- Per tick, on an enemy (scaled by gear like every ability) and on another
	-- player; a player takes at most PlayerCap from one beam.
	Damage = 9,
	PlayerCap = 45,

	-- Degrees a second the beam turns after the aim: freely while it charges,
	-- slowly once it fires, so it sweeps rather than snaps.
	Track = 360,
	Turn = 80,
	-- How often the caster's client reports its aim, and how far from the
	-- hands an aim point must be to steer the beam.
	AimEvery = 0.1,
	MinAim = 8,

	-- Ground: cells torn out where the beam meets natural ground, how often,
	-- how deep below where it first met it, and patches thrown up under the
	-- line when it fires. Never in the spawn, never on an island.
	Bore = 10,
	BoreEvery = 0.3,
	Depth = 2,
	Rend = 6,
}

local T = Plan.Tuning

-- Charge and fire: the beam's whole life before it collapses.
function Plan.total()
	return T.Charge + T.Fire
end

-- What the RiftBeam carrier is told it lasts (its Duration attribute).
function Plan.carrierDuration()
	return Plan.total() + T.Collapse
end

function Plan.duration()
	return Plan.total() + T.Aftermath + 0.3
end

local function flat(v)
	local f = Vector3.new(v.X, 0, v.Z)
	return if f.Magnitude > 1e-3 then f.Unit else Vector3.new(0, 0, -1)
end
Plan.flat = flat

-- Where the beam leaves the caster: in front of the chest, between the hands
-- the pose holds out (WorldrendVFX), on the side the beam points.
function Plan.origin(rootPosition, direction)
	return rootPosition + Vector3.yAxis * 0.8 + flat(direction) * 2.6
end

return Plan
