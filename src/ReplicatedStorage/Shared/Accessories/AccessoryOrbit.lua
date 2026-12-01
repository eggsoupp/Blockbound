--[[
	AccessoryOrbit

	Where an orbiting accessory's blades are, from the shared server clock
	(workspace:GetServerTimeNow()). The server hurts what each blade passes
	through (Accessories.AccessoryService) and every client draws the blade
	at the same spot (AccessoryFX), so what you see is what hits.

	  AccessoryOrbit.offset(serverTime, ring, index, count, radius) -> Vector3
	      from the wearer's root; ring is the accessory's place among the
	      orbits worn (they turn opposite ways and at different heights)
	  AccessoryOrbit.angle(serverTime, ring, index, count) -> radians
]]

local AccessoryOrbit = {}

AccessoryOrbit.Speed = 2.4 -- radians per second
AccessoryOrbit.Height = 0.6 -- studs above the root, first ring

function AccessoryOrbit.angle(serverTime: number, ring: number, index: number, count: number): number
	local direction = if ring % 2 == 1 then 1 else -1
	return direction * serverTime * AccessoryOrbit.Speed + (index - 1) * (2 * math.pi / count) + ring * 0.7
end

function AccessoryOrbit.offset(serverTime: number, ring: number, index: number, count: number, radius: number): Vector3
	local angle = AccessoryOrbit.angle(serverTime, ring, index, count)
	local height = AccessoryOrbit.Height + (ring - 1) * 1.4 + math.sin(serverTime * 1.7 + index) * 0.35
	return Vector3.new(math.cos(angle) * radius, height, math.sin(angle) * radius)
end

return AccessoryOrbit
