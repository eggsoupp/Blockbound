--[[
	Dread Dominion (Chaos; saved id RiftMaelstrom): one clock for the
	server's hits and every observer's picture.

	The caster stands still and lets their will out. A glassy bubble swells
	round them and turns into a red dome, black-cored red lightning lashing
	out of it in every direction. Every Tick the lashes find whatever stands
	near; at Collapse the dome bursts outwards and throws everything back.

	The dome goes where the caster goes: each hit is measured from where the
	caster stands at that moment.
]]
local Plan = {}

Plan.Tuning = {
	-- The bubble swells to full size over Open.
	Open = 0.42,
	-- The dome's radius as drawn, and how far its lashes reach.
	DomeRadius = 15,
	Radius = 24,
	Ticks = { 0.6, 1.2, 1.8, 2.4 },
	TickDamage = 10,
	-- The most targets one tick lashes (the nearest ones).
	TickTargets = 6,
	Collapse = 3.0,
	FinalRadius = 26,
	FinalDamage = 42,
	FinalPush = 42,
	FinalLift = 26,
	-- What is left on screen after the burst.
	Aftermath = 0.9,
	-- Ambient lashes per second while the dome stands (visual only).
	LashRate = 30,
}

local T = Plan.Tuning

function Plan.duration()
	return T.Collapse + T.Aftermath
end

-- The ground under the caster, or a stand-in when they are in the air.
function Plan.centre(rootPosition: Vector3, params)
	local hit = workspace:Raycast(rootPosition, Vector3.new(0, -14, 0), params)
	return if hit then hit.Position else rootPosition - Vector3.new(0, 3, 0)
end

return Plan
