--[[
	Crimson structures (LandmarkKit has the coordinates and the rules).

	Reliquary  the inside of a colossal skeleton used as a church: a skull
	           gate, ribs over the nave, a relic altar and two rolled vaults.
	MarrowPit  a stepped pit of bone and flesh, climbable all round.
]]

local Crimson = {}

local TAU = math.pi * 2

-- One rib from the ground at x = `reach` up to the spine.
local function rib(K, z, reach, height, upTo)
	local steps = math.ceil((math.abs(reach) + height) * 2)
	for i = 0, math.floor(steps * upTo) do
		local angle = i / steps * math.pi / 2
		local x = reach * math.cos(angle)
		local y = height * math.sin(angle)
		local lean = if y > height * 0.6 then 1 else 0
		K:set(x, y, z + lean, if i < 3 then "OldBone" else "Bone")
	end
	K:set(reach, -1, z, "OldBone")
end

local function skullGate(K, cz)
	local z0, z1 = cz - 2, cz + 2
	-- A flat face: a rounded one hid its own eyes from anybody on the path.
	K:box(-4, 4, z0, 4, 7, z1, "Bone")
	K:box(-5, 5, z0 + 1, 5, 7, z1 - 1, "Bone")
	K:box(-3, 8, z0 + 1, 3, 8, z1, "Bone")
	K:box(-2, 9, z0 + 1, 2, 9, z1 - 1, "Bone")
	for _, side in ipairs({ -1, 1 }) do
		K:box(3 * side, 2, z0 + 1, 4 * side, 3, z1, "Bone")
		K:box(3 * side, 0, z0 + 1, 4 * side, 1, z1, "OldBone")
		K:air(4 * side, 2, z1, 4 * side, 2, z1)
		K:air(4 * side, 7, z1, 4 * side, 7, z1)
	end
	K:air(-2, 0, z0 - 1, 2, 3, z1 + 1)
	-- Eyes and nose, with the relic's red at the back of the eyes.
	for _, side in ipairs({ -1, 1 }) do
		K:air(2 * side, 5, z1 - 1, 3 * side, 6, z1 + 1)
		K:box(2 * side, 5, z1 - 2, 3 * side, 5, z1 - 2, "Heart")
		K:box(2 * side, 6, z1 - 2, 3 * side, 6, z1 - 2, "Dark")
	end
	K:set(0, 4, z1, "Dark")
	K:set(-2, 3, z1, "Bone")
	K:set(0, 3, z1, "Bone")
	K:set(2, 3, z1, "Bone")
	K:set(-2, 0, z1, "OldBone")
	K:set(2, 0, z1, "OldBone")
end

local function altar(K, z0)
	K:box(-4, 0, z0, 4, 0, z0 + 3, "Dark")
	K:box(-3, 1, z0, 3, 1, z0 + 1, "Dark")
	K:box(-2, 0, z0 + 4, 2, 0, z0 + 4, "Wall")
	K:box(-5, 0, z0 - 1, 5, 3, z0 - 1, "Skulls")
	K:box(-3, 4, z0 - 1, 3, 5, z0 - 1, "Skulls")
	K:box(0, 2, z0, 0, 3, z0, "Bone")
	K:box(0, 4, z0, 0, 5, z0, "Heart")
	K:set(-1, 4, z0, "Flesh")
	K:set(1, 4, z0, "Flesh")
	K:set(-3, 2, z0, "Candles", 0)
	K:set(3, 2, z0, "Candles", 0)
	K:chest(0, 1, z0 + 2, "Hoard", 0)
end

local function ossuary(K, side)
	local x0 = if side < 0 then -18 else 12
	local x1, z0, z1 = x0 + 6, K:int(-11, -8), K:int(-1, 2)
	K:air(x0, 0, z0, x1, 4, z1)
	K:floor(x0, z0, x1, z1, "Floor")
	K:walls({
		x0 = x0, z0 = z0, x1 = x1, z1 = z1, height = 4,
		body = "Skulls", base = "Dark", trim = "Wall", corner = "OldBone",
		doors = { [if side < 0 then "E" else "W"] = 2 }, ruin = 0.15,
	})
	for z = z0, z1, 2 do
		K:box(x0, 4, z, x1, 4, z, "OldBone")
	end
	local back = if side < 0 then x0 + 1 else x1 - 1
	local facing = if side < 0 then 1 else 3
	K:chest(back, 0, z0 + 1, "Stash", facing)
	K:set(back, 0, z1 - 1, "Candles", facing)
	K:set(back, 0, (z0 + z1) // 2, "Bones")
end

local function boneyard(K, side)
	local x0, x1 = math.min(12 * side, 17 * side), math.max(12 * side, 17 * side)
	for z = -10, 4, 3 do
		for x = x0, x1, 2 do
			if K:chance(0.7) then
				K:set(x, 0, z, "Grave", 0)
				K:set(x, -1, z + 1, "Flesh")
			end
		end
	end
	K:chest(14 * side, 0, -8, "Stash", 0)
end

local function renderingFloor(K, side)
	local cx, cz = 15 * side, -3
	K:disc(cx, -1, cz, 4, "Flesh")
	K:disc(cx, 0, cz, 2, "Blood")
	K:set(cx, 0, cz, "Cauldron")
	for i = 0, 3 do
		local angle = (i + 0.5) / 4 * TAU
		local x, z = cx + math.floor(math.sin(angle) * 4 + 0.5), cz + math.floor(math.cos(angle) * 4 + 0.5)
		local height = K:int(3, 5)
		K:pillar(x, z, height, "OldBone", nil, 0)
		K:set(x + (if x < cx then 1 else -1), height, z, "Bone")
	end
	K:chest(cx, 0, cz - 4, "Stash", 0)
end

local function tendrils(K, side)
	for _ = 1, K:int(3, 5) do
		local x, z = K:int(12, 16) * side, K:int(-10, 4)
		local height = K:int(3, 7)
		for y = 0, height - 1 do
			K:set(x - math.floor(y / 3) * side, y, z, "Flesh")
		end
		K:set(x - math.floor(height / 3) * side, height, z, "Heart")
	end
	K:chest(17 * side, 0, 5, "Stash", 0)
end

function Crimson.Reliquary(K)
	K:pad(-18, -17, 18, 16)

	local reach, height = K:int(8, 9), K:int(8, 10)
	local z0 = -16
	local gateZ = K:int(12, 13)

	K:floor(-5, z0, 5, gateZ, "Floor", 0.85, "Flesh")
	for z = z0, gateZ + 3 do
		K:set(0, -1, z, "Dark")
	end

	local last = gateZ - 5
	local missing = K:int(z0 + 4, last)
	for z = z0 + 1, last, 4 do
		for _, side in ipairs({ -1, 1 }) do
			local upTo = 1
			if math.abs(z - missing) <= 2 and side > 0 then
				upTo = 0.35
			elseif K:chance(0.2) then
				upTo = 0.7
			end
			rib(K, z, reach * side, height, upTo)
		end
	end
	for z = z0, last + 1 do
		if math.abs(z - missing) > 1 then
			K:set(0, height, z, if z % 2 == 0 then "OldBone" else "Bone")
			if z % 4 == 0 then
				K:set(0, height + 1, z, "Bone")
			end
		end
	end

	skullGate(K, gateZ)
	altar(K, z0)

	for z = z0 + 6, gateZ - 4, 6 do
		K:set(-4, 0, z, "Brazier")
		K:set(4, 0, z, "Brazier")
		-- Votives left between the braziers.
		for _, x in ipairs({ -3, 3 }) do
			if K:chance(0.5) then
				K:set(x, 0, z + 3, "Candle")
			end
		end
	end
	for _, side in ipairs({ -1, 1 }) do
		if K:chance(0.6) then
			local cx, cz = 5 * side, K:int(-7, -4)
			K:disc(cx, 0, cz, 1, "Blood")
			K:disc(cx, -1, cz, 2, "Flesh")
		end
	end

	local vaults = K:shuffled({ ossuary, boneyard, renderingFloor, tendrils })
	vaults[1](K, 1)
	vaults[2](K, -1)

	K:guard("Boss", 0, 0)
	K:guard("Squad", 8, 10)
	K:guard("Squad", -8, 10)
	K:guard("Squad", 0, gateZ + 5)

	K:scatter(K:int(5, 8), { "Bones", "Bones", "Grave" }, -18, -17, 18, 16)
end

-- ---------------------------------------------------------------------------

function Crimson.MarrowPit(K)
	K:padDisc(8)
	local depth = K:int(2, 4)
	local radius = math.min(7, depth + K:int(2, 3))

	-- Terraces a jump apart, so nobody is trapped at the bottom.
	K:eachInRing(radius, nil, function(x, z, d2)
		local sunk = math.min(depth, math.ceil(radius + 0.5 - math.sqrt(d2)))
		if sunk >= 1 then
			K:air(x, -sunk, z, x, 0, z)
			K:set(x, -sunk - 1, z, if sunk == depth then "Flesh" else "Wall")
		end
	end)

	local style = K:pick({ "tusks", "gantry", "spine" })
	if style == "tusks" then
		local count = K:int(5, 7)
		for i = 1, count do
			local angle = (i + K:random() * 0.4) / count * TAU
			local height = K:int(2, 4)
			for y = 0, height do
				local out = radius + 1 - (if y >= height - 1 then 1 else 0)
				K:set(math.sin(angle) * out, y, math.cos(angle) * out, if y == 0 then "OldBone" else "Bone")
			end
		end
	elseif style == "gantry" then
		for _, x in ipairs({ -radius - 1, radius + 1 }) do
			K:pillar(x, 0, 3, "Beam", nil, 0)
		end
		K:box(-radius - 1, 3, 0, radius + 1, 3, 0, "Beam")
		K:box(1, 1, 0, 1, 2, 0, "Bone")
	else
		for z = -radius - 1, radius + 1 do
			-- Whole: a gap left half the spine hanging in the air.
			K:set(0, 2, z, "OldBone")
			if z % 3 == 0 and math.abs(z) <= radius then
				K:set(-1, 2, z, "Bone")
				K:set(1, 2, z, "Bone")
			end
		end
		K:box(0, 0, -radius - 1, 0, 1, -radius - 1, "OldBone")
		K:box(0, 0, radius + 1, 0, 1, radius + 1, "OldBone")
	end

	if K:chance(0.6) then
		K:set(-1, -depth, 0, "Blood")
		K:set(-1, -depth, -1, "Blood")
	end
	if K:chance(0.5) then
		K:set(-1, -depth, 1, "Cauldron")
	end
	K:chest(0, -depth, 0, "Cache", 0)

	-- Skull candles burning on the rim.
	for _ = 1, K:int(2, 3) do
		local angle = K:random() * TAU
		local x, z = K.round(math.sin(angle) * (radius + 1)), K.round(math.cos(angle) * (radius + 1))
		local y = K:ground(x, z)
		if K:untouched(x, y, z) and K:untouched(x, y + 1, z) then
			K:set(x, y, z, "Candle", K:int(0, 3))
		end
	end

	K:scatter(K:int(2, 4), { "Bones" }, -8, -8, 8, 8)
	K:guard("Squad", 0, radius + 2)
	K:guard("Squad", -radius - 2, 1)
end

return Crimson
