--[[
	Hallow structures (LandmarkKit has the coordinates and the rules).

	Conservatory  a broken glass nave round a pearl tree, two rolled garden
	              wings and a front terrace.
	PearlCircle   standing stones, arches or pearl-capped posts round a
	              middle that is pool, dais or tree.
]]

local Hallow = {}

local TAU = math.pi * 2

local function pearlTree(K, cx, cz, height, trunk, canopy)
	K:box(cx, -1, cz, cx, height, cz, trunk)
	for _, step in ipairs({ { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } }) do
		if K:chance(0.7) then
			K:set(cx + step[1], height - 1, cz + step[2], trunk)
			K:set(cx + step[1] * 2, height, cz + step[2] * 2, trunk)
		end
	end
	K:disc(cx, height + 1, cz, 3, canopy, nil, 0.8)
	K:disc(cx, height + 2, cz, 2, canopy, nil, 0.9)
	K:disc(cx, height + 3, cz, 1, canopy, nil, 0.8)
end

local function nave(K, half, z0, z1)
	local height = K:int(5, 6)
	local rise = math.max(1, math.floor(half * 0.6))
	local shatter = 0.25 + K:random() * 0.35
	local missing = K:int(1, 3)

	K:air(-half, 0, z0, half, height + rise, z1)
	K:floor(-half, z0, half, z1, "Tile", 0.85, "Marble")
	for z = z0, z1 do
		K:set(0, -1, z, "Marble")
	end

	local bay = 0
	for z = z0, z1 do
		local framed = (z - z0) % 3 == 0 or z == z1
		for _, x in ipairs({ -half, half }) do
			local doorway = math.abs(z - (z0 + z1) // 2) <= 1
			for y = math.min(0, K:ground(x, z)) - 1, height - 1 do
				if y <= 0 then
					K:set(x, y, z, if K:chance(0.15) then "Cracked" else "Marble")
				elseif framed then
					K:set(x, y, z, "Frame")
				elseif K:chance(1 - shatter * (y / height)) then
					K:set(x, y, z, if y == height - 2 then "RoseGlass" else "Glass")
				end
			end
			if doorway then
				K:air(x, 0, z, x, 2, z)
			end
		end

		-- The barrel vault: a gilded rib every bay, glass between.
		if framed then
			bay += 1
			K:arch("x", z, -half, half, height, "Frame", bay == missing + 1)
		else
			for x = -half + 1, half - 1 do
				local t = x / half
				local y = height + math.floor(rise * math.sqrt(math.max(0, 1 - t * t)) + 0.5) - 1
				if K:chance(1 - shatter * 1.4) and bay ~= missing then
					K:set(x, y, z, if x == 0 then "RoseGlass" else "Glass")
				end
			end
		end
	end

	-- The north end: a rose window over a marble sill.
	for x = -half + 1, half - 1 do
		K:set(x, 0, z0, "Marble")
		for y = 1, height do
			local d2 = x * x + (y - 3) * (y - 3)
			if d2 <= 5 then
				K:set(x, y, z0, "RoseGlass")
			elseif d2 <= 11 or x % 3 == 0 then
				K:set(x, y, z0, "Frame")
			elseif K:chance(1 - shatter) then
				K:set(x, y, z0, "Glass")
			end
		end
	end

	for z = z0 + 4, z1 - 2, 4 do
		for _, x in ipairs({ -half + 1, half - 1 }) do
			if math.abs(z - (z0 + z1) // 2) > 1 then
				K:set(x, 0, z, if K:chance(0.5) then "Pot" else "Crystal")
			end
		end
	end
end

local function rotunda(K, side)
	local cx, cz = 14 * side, -4
	K:disc(cx, -1, cz, 4, "Tile")
	K:disc(cx, -1, cz, 4, "Marble", 1)
	local whole = {}
	for i = 0, 7 do
		local angle = i * TAU / 8
		local x, z = math.floor(math.sin(angle) * 4 + 0.5), math.floor(math.cos(angle) * 4 + 0.5)
		whole[i] = K:chance(0.75)
		K:pillar(cx + x, cz + z, if whole[i] then 4 else K:int(1, 3), "Marble", nil, 0)
	end
	-- The ring over the standing pillars only, and the glass dome on the
	-- ring: where a pillar broke its stretch of ring came down with it
	-- (a gappy ring left whole stretches hanging between two broken ones).
	local function sectorOf(x, z)
		return math.floor((math.atan2(x, z) / TAU * 8) + 0.5) % 8
	end
	K:eachInRing(4, 1, function(x, z)
		if whole[sectorOf(x, z)] then
			K:set(cx + x, 4, cz + z, "Frame")
		end
	end)
	K:eachInRing(3, nil, function(x, z)
		if whole[sectorOf(x, z)] and (x * x + z * z >= 4 or K:chance(0.65)) then
			K:set(cx + x, 5, cz + z, "Glass")
		end
	end)
	K:set(cx, 0, cz, "Fountain")
	K:chest(cx, 0, cz + 2, "Stash", 0)
end

local function pools(K, side)
	local x0, x1 = math.min(10 * side, 17 * side), math.max(10 * side, 17 * side)
	K:floor(x0, -10, x1, 4, "Marble", 0.8)
	for _, z0 in ipairs({ -8, -1 }) do
		for x = x0 + 1, x1 - 1 do
			for z = z0, z0 + 4 do
				local rim = x == x0 + 1 or x == x1 - 1 or z == z0 or z == z0 + 4
				K:set(x, 0, z, if rim then "Marble" else "Pool")
			end
		end
	end
	K:set(x0, 0, -10, "Lamp")
	K:set(x1, 0, -10, "Lamp")
	K:chest((x0 + x1) // 2, 0, -10, "Stash", 0)
end

local function hedges(K, side)
	local cx, cz = 14 * side, -3
	for _, ring in ipairs({ 5, 2 }) do
		local gap = K:pick({ 0, 1, 2, 3 }) * math.pi / 2
		K:eachInRing(ring, 1.1, function(x, z)
			local away = (math.atan2(x, z) - gap + math.pi) % TAU - math.pi
			if math.abs(away) > (if ring > 3 then 0.45 else 0.8) then
				K:box(cx + x, 0, cz + z, cx + x, if K:chance(0.8) then 1 else 0, cz + z, "Hedge")
			end
		end)
	end
	K:chest(cx, 0, cz, "Stash", 0)
	K:scatter(3, { "Flower" }, cx - 4, cz - 4, cx + 4, cz + 4)
end

local function orchard(K, side)
	for _, z in ipairs({ -9, -1 }) do
		local x = K:int(12, 14) * side
		K:disc(x, -1, z, 2, "Soil")
		pearlTree(K, x, z, K:int(4, 5), "Bark", "Blossom")
	end
	K:set(11 * side, 0, 3, "Bench", if side < 0 then 1 else 3)
	K:chest(15 * side, 0, -5, "Stash", 0)
end

function Hallow.Conservatory(K)
	local half = K:int(6, 7)
	local z0, z1 = -K:int(15, 17), K:int(2, 4)
	K:pad(-18, z0, 18, 16)

	nave(K, half, z0, z1)

	-- The tree it was built round has gone up through the roof.
	local treeZ = (z0 + z1) // 2 - 3
	K:disc(0, -1, treeZ, 2, "Soil")
	pearlTree(K, 0, treeZ, K:int(9, 12), "Bark", "Blossom")
	K:box(1, 0, treeZ, 1, 1, treeZ, "Bark")
	K:set(-1, 0, treeZ, "Flower")
	K:chest(0, 0, z0 + 1, "Hoard", 0)
	K:set(-2, 0, z0 + 1, "Lamp")
	K:set(2, 0, z0 + 1, "Lamp")

	local wings = K:shuffled({ rotunda, pools, hedges, orchard })
	wings[1](K, 1)
	wings[2](K, -1)

	-- The terrace.
	K:eachInRing(6, nil, function(x, z)
		if K:chance(0.85) then
			K:set(x, -1, 10 + z, if x * x + z * z > 22 then "Marble" else "Tile")
		end
	end)
	for _, x in ipairs({ -5, 5 }) do
		for _, z in ipairs({ 7, 13 }) do
			local height = K:int(1, 4)
			K:pillar(x, z, height, "Marble", if height >= 3 then "Frame" else nil, 0)
		end
	end
	K:path(0, z1 + 1, 0, 19, "Marble", 3, 0.8)
	-- Fairy lanterns lighting the way up to the doors.
	for _, x in ipairs({ -3, 3 }) do
		for _, z in ipairs({ 7, 13 }) do
			if K:chance(0.75) then
				K:set(x, 0, z, "Fairy")
			end
		end
	end

	K:guard("Boss", 0, 10)
	K:guard("Squad", 9, 11)
	K:guard("Squad", -9, 11)
	K:guard("Squad", 0, z1 - 2, 0)

	K:scatter(K:int(5, 8), { "Flower", "Flower", "Crystal" }, -18, z0, 18, 16)
end

-- ---------------------------------------------------------------------------

function Hallow.PearlCircle(K)
	K:padDisc(7)
	local radius = K:int(5, 7)
	local style = K:pick({ "stones", "arches", "pearls" })

	K:disc(0, -1, 0, radius, "Tile", 1, 0.8)
	if style == "arches" then
		for _, side in ipairs({ -1, 1 }) do
			local reach = math.min(radius, 6) * side
			local height = K:int(2, 3)
			local broken = K:chance(0.25)
			K:arch("x", reach, -2, 2, K:int(2, 3), "Stone", K:chance(0.25))
			K:arch("z", reach, -2, 2, height, "Stone", broken)
			if not broken then
				-- On the keystone.
				K:set(reach, height + 1, 0, "Pearl")
			end
		end
	else
		local count = K:int(5, 9)
		local offset = K:random()
		for i = 1, count do
			local angle = (i + offset) / count * TAU
			local x, z = math.floor(math.sin(angle) * radius + 0.5), math.floor(math.cos(angle) * radius + 0.5)
			if style == "stones" then
				local height = K:int(2, 5)
				K:pillar(x, z, height, if K:chance(0.3) then "Worn" else "Stone", if K:chance(0.35) then "Pearl" else nil)
				if height >= 4 and K:chance(0.5) then
					K:pillar(x + (if x > 0 then -1 else 1), z, height - 2, "Worn")
				end
			elseif K:chance(0.2) then
				K:fallen(x, z, 2, "Worn")
			else
				K:pillar(x, z, K:int(1, 3), "Stone", "Pearl")
			end
		end
	end

	local middle = K:pick({ "pool", "dais", "tree" })
	if middle == "pool" then
		K:disc(0, 0, 0, 2, "Pool")
		K:disc(0, 0, 0, 3, "Stone", 1, 0.55)
		K:chest(0, 0, -4, "Cache", 0)
	elseif middle == "dais" then
		K:disc(0, 0, 0, 2, "Tile")
		K:set(-1, 1, 1, "Lamp")
		K:set(1, 1, 1, "Lamp")
		K:chest(0, 1, 0, "Cache", 0)
	else
		pearlTree(K, 0, -1, K:int(3, 4), "Stone", "Blossom")
		K:chest(1, 0, 1, "Cache", 0)
	end

	K:scatter(K:int(3, 5), { "Flower", "Flower", "Crystal" }, -radius, -radius, radius, radius)
	K:guard("Squad", 0, 4)
	K:guard("Squad", -3, 4)
end

return Hallow
