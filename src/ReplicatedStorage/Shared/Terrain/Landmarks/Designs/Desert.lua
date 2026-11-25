--[[
	Desert structures (LandmarkKit has the coordinates and the rules).

	Observatory  a domed drum half under sand with a crypt beneath it, a
	             front court and two rolled wings.
	Caravan      one or two wrecked wagons or an awning, sand over all of it.
]]

local Desert = {}

local TAU = math.pi * 2
local ROOM_DEPTH = 6

local function dome(K, cx, cz, radius, base)
	local rise = radius * 0.85
	local inner = (radius - 1.2) / radius
	local holes = {}
	for _ = 1, K:int(2, 4) do
		local angle = K:random() * TAU
		table.insert(holes, {
			math.sin(angle) * radius * 0.7,
			rise * (0.2 + K:random() * 0.6),
			math.cos(angle) * radius * 0.7,
			1.5 + K:random() * 1.5,
		})
	end
	local slit = K:pick({ 0.6, 1.2 })

	for y = 0, math.ceil(rise) do
		K:eachInRing(radius, nil, function(x, z, d2)
			local v = y / (rise + 0.5)
			local value = math.sqrt(d2 / ((radius + 0.5) ^ 2) + v * v)
			if value > 1 or value < inner then
				return
			end
			-- The slit the telescope looked out of.
			if math.abs(x) <= slit and z >= -1 then
				return
			end
			for _, hole in ipairs(holes) do
				if (x - hole[1]) ^ 2 + (y - hole[2]) ^ 2 + (z - hole[3]) ^ 2 < hole[4] ^ 2 then
					return
				end
			end
			local rib = x == 0 or z == 0 or math.abs(math.abs(x) - math.abs(z)) < 1
			K:set(cx + x, base + y, cz + z, if rib then "Brass" else "Copper")
		end)
	end
end

local function crypt(K, cz)
	local bottom = -ROOM_DEPTH
	local z0, z1 = cz - 4, cz + 3
	K:box(-4, bottom, z0 - 1, 4, -2, z1 + 1, "Worn")
	K:air(-3, bottom + 1, z0, 3, -2, z1)
	K:box(-3, bottom, z0, 3, bottom, z1, "Floor")
	K:box(-1, bottom, z0 + 1, 0, bottom, z0 + 2, "Star")

	-- The stair down: a hole in the drum's floor along the east side.
	for step = 1, ROOM_DEPTH - 1 do
		local z = cz + 4 - step
		local tread = -1 - step
		K:box(2, bottom, z, 3, tread, z, "Wall")
		K:air(2, tread + 1, z, 3, 2, z)
	end

	K:set(-3, bottom + 1, z0, "Torch")
	K:set(1, bottom + 1, z0, "Torch")
	K:set(-3, bottom + 1, z1, "Urn")
	K:set(-3, bottom + 1, cz, "Shelf", 1)
	K:chest(-1, bottom + 1, z0 + 1, "Hoard", 0)
end

local function study(K, side, z0)
	local x0 = if side < 0 then -18 else 11
	local x1, z1 = x0 + 7, z0 + K:int(6, 8)
	K:air(x0, 0, z0, x1, 5, z1)
	K:floor(x0, z0, x1, z1, "Floor", 0.8, "Drift")
	K:walls({
		x0 = x0, z0 = z0, x1 = x1, z1 = z1, height = K:int(4, 5),
		body = "Wall", base = "Base", trim = "Trim", crack = "Worn",
		doors = { [if side < 0 then "E" else "W"] = 2 }, ruin = 0.2,
	})
	local back = if side < 0 then x0 + 1 else x1 - 1
	local facing = if side < 0 then 1 else 3
	K:set(back, 0, z0 + 2, "Desk", facing)
	K:set(back, 0, z0 + 3, "Globe")
	K:set(back, 0, z0 + 5, "Shelf", facing)
	K:chest(back, 0, z0 + 1, "Stash", facing)
	K:drift(if side < 0 then x0 else x1, z1, 3, 3, "Drift")
end

local function colonnade(K, side, z0)
	local last = z0 + 12
	for z = z0, last, 3 do
		for _, x in ipairs({ 12 * side, 16 * side }) do
			if K:chance(0.65) then
				local height = K:int(4, 6)
				K:pillar(x, z, height, "Wall", if height >= 5 then "Trim" else nil, 0)
			elseif K:chance(0.5) then
				K:set(x, 0, z, "Base")
				K:fallen(x, z + 1, K:int(2, 4), "Worn")
			end
		end
	end
	K:floor(math.min(13 * side, 15 * side), z0, math.max(13 * side, 15 * side), last, "Floor", 0.6)
	K:chest(14 * side, 0, last, "Stash", 0)
end

-- The great brass rings of a broken orrery.
local function orrery(K, side, z0)
	local cx, cz = 14 * side, z0 + 5
	K:disc(cx, -1, cz, 4, "Floor")
	K:disc(cx, -1, cz, 3, "Star", 1, 0.8)
	K:box(cx, 0, cz, cx, 2, cz, "Base")
	for i = 0, 35 do
		local angle = i / 36 * TAU
		local x, y = math.cos(angle) * 3.4, 4 + math.sin(angle) * 3.4
		if y >= 1 and not (i > 4 and i < 8) then
			K:set(cx + x, y, cz, "Brass")
		end
		if i % 2 == 0 then
			K:set(cx + math.cos(angle) * 2.4, 4, cz + math.sin(angle) * 2.4, "Brass")
		end
	end
	-- The sun on its spindle, not hanging in the middle of the rings.
	K:set(cx, 3, cz, "Brass")
	K:set(cx, 4, cz, "Star")
	K:chest(cx, 0, cz + 2, "Stash", 0)
end

local function obelisks(K, side, z0)
	for i = 0, K:int(1, 2) do
		local cx, cz = K:int(12, 15) * side, z0 + 1 + i * 5
		local height = K:int(5, 9)
		K:box(cx - 1, 0, cz - 1, cx + 1, 0, cz + 1, "Base")
		K:box(cx, 1, cz, cx, height, cz, "Wall")
		K:set(cx, height // 2 + 1, cz, "Trim")
		if K:chance(0.6) then
			K:set(cx, height + 1, cz, "Brass")
		else
			K:fallen(cx + side, cz + 2, 3, "Worn")
		end
		K:drift(cx + side, cz + 1, 2, 2, "Drift")
	end
	K:chest(17 * side, 0, z0 + 3, "Stash", 0)
end

function Desert.Observatory(K)
	local radius = K:int(7, 8)
	local cz = -7
	local height = K:int(6, 7)

	K:pad(-18, -16, 18, 17)
	K:eachInRing(radius - 1, nil, function(x, z)
		K:air(x, 0, cz + z, x, height, cz + z)
	end)
	K:disc(0, -1, cz, radius, "Floor")
	K:disc(0, -1, cz, radius - 2, "Star", 1, 0.45)

	local gaps = { { 0, 1.3, 4 } }
	if K:chance(0.5) then
		table.insert(gaps, { K:pick({ math.pi / 2, -math.pi / 2, math.pi * 0.75 }), 1, 3 })
	end
	K:roundWall(0, cz, radius, height, { body = "Wall", base = "Base", trim = "Trim", crack = "Worn" }, gaps, 0.1)

	-- Buttresses.
	for i = 1, 7 do
		local angle = i * TAU / 8
		K:pillar(math.floor(math.sin(angle) * (radius + 1) + 0.5), cz + math.floor(math.cos(angle) * (radius + 1) + 0.5),
			K:int(2, height), "Base", nil, 0)
	end

	dome(K, 0, cz, radius, height)
	crypt(K, cz)

	K:box(-1, 0, cz - 1, 0, 0, cz, "Base")
	K:set(-1, 1, cz - 1, "Trim")
	K:set(0, 1, cz, "Telescope", 0)
	K:set(-4, 0, cz - 3, "Brazier")
	K:set(4, 0, cz - 3, "Urn")
	K:chest(-4, 0, cz + 2, "Stash", 1)

	-- The court, with the constellation walk up to the door.
	local front = cz + radius + 1
	K:floor(-6, front, 6, 15, "Floor", 0.5)
	for z = front, 16 do
		for x = -1, 1 do
			K:set(x, -1, z, if x == 0 and z % 3 == 0 then "Star" else "Floor")
		end
	end
	for z = front + 2, 14, 4 do
		for _, x in ipairs({ -4, 4 }) do
			local tall = K:int(1, 4)
			K:pillar(x, z, tall, "Wall", if tall > 2 then "Trim" else nil, 0)
		end
	end
	K:set(-2, 0, front, "Brazier")
	K:set(2, 0, front, "Brazier")

	local wings = K:shuffled({ study, colonnade, orrery, obelisks })
	wings[1](K, 1, K:int(-9, -5))
	wings[2](K, -1, K:int(-9, -5))

	-- Buried: sand piled on the windward side and in through the walls.
	local wind = K:pick({ -1, 1 })
	for _ = 1, K:int(4, 7) do
		local angle = wind * (0.8 + K:random() * 1.8)
		K:drift(math.floor(math.sin(angle) * (radius + 2)), cz + math.floor(math.cos(angle) * (radius + 2)), K:int(3, 4), K:int(2, 5), "Drift")
	end
	K:drift(-wind * 5, cz + 1, 2, 1, "Drift")

	K:guard("Boss", 0, 11)
	K:guard("Squad", 7, 9)
	K:guard("Squad", -7, 10)
	K:guard("Squad", -2, cz + 4, 0)

	K:scatter(K:int(5, 8), { "Rubble", "Rubble", "Scrub" }, -18, -16, 18, 17)
end

-- ---------------------------------------------------------------------------

local function wagon(K, cx, cz, broken)
	local x0, x1 = cx - 3, cx + 2
	for _, x in ipairs({ x0 + 1, x1 - 1 }) do
		for _, z in ipairs({ cz - 2, cz + 2 }) do
			if not (broken and x > cx and z > cz) then
				K:set(x, 0, z, "Wheel")
			end
		end
		K:set(x, 0, cz, "Wheel")
	end
	K:box(x0, 1, cz - 1, x1, 1, cz + 1, "Wagon")
	for x = x0, x1 do
		if not (broken and x >= cx and K:chance(0.7)) then
			-- A striped cover on hoops, open in the middle of each side.
			local role = if (x - x0) % 2 == 0 then "Cloth" else "Linen"
			if x ~= cx then
				K:set(x, 2, cz - 1, role)
				K:set(x, 2, cz + 1, role)
			end
			K:set(x, 3, cz, role)
		end
	end
	K:set(x1 + 1, 0, cz, "Pole")
	K:set(x0 + 1, 2, cz, "Crate")
	if broken then
		K:drift(x1, cz + 2, 2, 2, "Drift")
	end
end

local function awning(K, cx, cz)
	local half = K:int(2, 3)
	for _, x in ipairs({ cx - half, cx + half }) do
		K:pillar(x, cz - 2, 3, "Pole", nil, 0)
		K:pillar(x, cz + 1, 2, "Pole", nil, 0)
	end
	for x = cx - half, cx + half do
		local role = if x % 2 == 0 then "Cloth" else "Linen"
		for z = cz - 2, cz + 1 do
			if K:chance(0.9) then
				K:set(x, if z < cz then 3 else 2, z, role)
			end
		end
	end
	K:set(cx, 0, cz - 1, "Rug")
	K:set(cx + 1, 0, cz - 1, "Urn")
end

local function beast(K, cx, cz)
	local length = K:int(2, 4)
	for i = 0, length do
		local x = cx - length + i * 2
		K:set(x, 0, cz - 2, "Bone")
		K:set(x, 1, cz - 2, "Bone")
		K:set(x, 2, cz - 1, "Bone")
		if K:chance(0.7) then
			K:set(x, 2, cz + 1, "Bone")
			K:set(x, 1, cz + 2, "Bone")
			K:set(x, 0, cz + 2, "Bone")
		end
	end
	K:box(cx - length, 3, cz, cx + length, 3, cz, "Bone")
	K:box(cx + length + 1, 1, cz, cx + length + 1, 2, cz, "Bone")
end

function Desert.Caravan(K)
	K:padDisc(7)
	local scene = K:pick({ "wagons", "camp", "beast" })
	if scene == "wagons" then
		wagon(K, 0, -4, K:chance(0.5))
		wagon(K, K:pick({ -2, 2 }), 4, true)
		K:chest(0, 0, 0, "Cache", 0)
		K:set(1, 0, 0, "Strongbox")
		K:guard("Squad", -5, 0)
	elseif scene == "camp" then
		awning(K, 0, -3)
		if K:chance(0.5) then
			wagon(K, 0, 5, true)
		end
		K:set(0, 0, 1, "Fire")
		K:chest(-1, 0, -4, "Cache", 0)
		K:guard("Squad", 5, 0)
	else
		beast(K, 0, -3)
		wagon(K, 0, 4, true)
		K:chest(0, 0, -3, "Cache", 0)
		K:guard("Squad", -5, 1)
	end

	for _ = 1, K:int(1, 3) do
		local angle = K:random() * TAU
		K:drift(math.floor(math.sin(angle) * 6), math.floor(math.cos(angle) * 6), 2, K:int(1, 3), "Drift")
	end
	K:scatter(K:int(2, 4), { "Crate", "Barrel", "Strongbox" }, -7, -6, 7, 6)
	-- Dead scrub and the bones of what did not make it.
	K:scatter(K:int(2, 4), { "Scrub", "Scrub", "Bones" }, -7, -7, 7, 7)
	K:guard("Squad", 6, 1)
end

return Desert
