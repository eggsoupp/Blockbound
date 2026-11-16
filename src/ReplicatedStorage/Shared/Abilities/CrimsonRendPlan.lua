--[[
	Crimson Rend (Chaos; saved id VioletTempest): one clock for the server's
	hits and every observer's picture.

	The caster raises the blade overhead and brings it straight down. A row of
	tall crimson crescents tears up out of the ground along the swing, from
	the caster's feet forward, each a beat after the one before, crackling
	with red lightning and black ink while they stand. Then they sink, smoke,
	and leave scorched ground behind.

	  0 ......... WindUp        the blade goes up; a red glint at the hand
	  WindUp ..   + Stagger*i   crescent i erupts (the first hit lands here)
	  ........... + Crackles    lightning keeps biting whatever is still inside
	  ........... + Hold        the wall stands
	  ........... + Wane        it sinks and darkens
	  ........... + Scorch      the burns fade off the ground
]]
local Plan = {}

Plan.Tuning = {
	WindUp = 0.36,
	Crescents = 5,
	-- Distance from the caster to the first crescent, and between crescents.
	First = 4.5,
	Spacing = 8.5,
	-- The reference's row breaks out almost as one mass.
	Stagger = 0.03,
	-- Crescent heights above the ground, near to far: the row grows a
	-- little as it runs. In the reference they stand three or four times
	-- the caster's height and overlap until they shrink apart.
	Heights = { 15, 17, 18.5, 20, 21 },
	Hold = 0.65,
	Wane = 0.45,
	Scorch = 1.6,

	-- Hits: anything within HitRadius of a crescent's foot (across the
	-- ground) and HitHeight above or below it.
	HitRadius = 8,
	HitHeight = 16,
	EruptDamage = 42,
	-- Seconds after the eruption at which the lightning bites again.
	Crackles = { 0.25, 0.5 },
	CrackleDamage = 12,
	Push = 34,
	Lift = 22,
}

local T = Plan.Tuning

-- When crescent `index` (1 = nearest) breaks the ground.
function Plan.eruptAt(index)
	return T.WindUp + (index - 1) * T.Stagger
end

-- When the whole row starts to sink.
function Plan.waneAt()
	return Plan.eruptAt(T.Crescents) + T.Hold
end

function Plan.duration()
	return Plan.waneAt() + T.Wane + T.Scorch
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

-- The ground under `position`, searched from a little above it.
local function ground(position, params, drop)
	local hit = workspace:Raycast(position + Vector3.new(0, 8, 0), Vector3.new(0, -(drop or 30), 0), params)
	return hit and hit.Position
end

-- How high a rise the row climbs from one crescent to the next: voxel
-- ground is stepped, and a block or two is not a wall.
local CLIMB = 8

--[[
	Where each crescent stands: on the ground along the swing, following it
	up and down steps. The row stops at the first wall taller than CLIMB;
	crescents past it are left out, so the list can be shorter than
	T.Crescents (or empty, facing straight into a wall).
]]
function Plan.points(origin: Vector3, forward: Vector3, params)
	local feet = ground(origin, params, 14) or origin - Vector3.new(0, 3, 0)
	local lift = Vector3.new(0, CLIMB, 0)
	local points = {}
	local last = feet
	for i = 1, T.Crescents do
		local distance = T.First + (i - 1) * T.Spacing
		local base = feet + forward * distance
		base = Vector3.new(base.X, last.Y, base.Z)
		if workspace:Raycast(last + lift, base - last, params) then
			break
		end
		local hit = workspace:Raycast(base + lift, Vector3.new(0, -(CLIMB + 30), 0), params)
		-- Over a drop with nothing below, the row runs on level.
		local point = if hit then hit.Position else base
		points[i] = point
		last = point
	end
	return points
end

return Plan
