--[[
	Corruption structures (LandmarkKit has the coordinates and the rules).

	Cloister  a chapel, a bell tower and an arcade round a garth, with one
	          rolled yard outside it.
	Waystone  a ring of rune stones round a monolith, altar or hanging cage.
]]

local Corruption = {}

local TAU = math.pi * 2

local function chapel(K, cx, z0)
	local x0, x1, z1 = cx - 5, cx + 5, z0 + 10
	local height = K:int(6, 7)
	K:air(x0, 0, z0, x1, height + 2, z1)
	K:floor(x0, z0, x1, z1, "Floor", 0.9, "Soil")
	K:walls({
		x0 = x0, z0 = z0, x1 = x1, z1 = z1, height = height,
		body = "Wall", base = "Base", trim = "Base", corner = "Base", crack = "Cracked",
		window = "Window", every = 3, doors = { S = 3 }, doorHeight = 4, ruin = 0.12,
	})
	for z = z0, z1, 5 do
		K:pillar(x0 - 1, z, height - 2, "Base", nil, 0)
		K:pillar(x1 + 1, z, height - 2, "Base", nil, 0)
	end
	K:gable(x0, z0, x1, z1, height, "Roof", "Wall", "z", K:int(2, 4))

	for z = z0 + 5, z1 - 2, 2 do
		for _, x in ipairs({ cx - 3, cx - 2, cx + 2, cx + 3 }) do
			if K:chance(0.7) then
				K:set(x, 0, z, "Pew", 2)
			end
		end
	end
	K:box(cx - 2, 0, z0 + 1, cx + 2, 0, z0 + 2, "Base")
	K:box(cx, 1, z0 + 1, cx, 3, z0 + 1, "Rune")
	K:set(cx - 1, 2, z0 + 1, "Rune")
	K:set(cx + 1, 2, z0 + 1, "Rune")
	K:set(cx - 2, 1, z0 + 2, "Candles")
	K:set(cx + 2, 1, z0 + 2, "Candles")
	K:chest(cx, 0, z0 + 3, "Hoard", 0)
	return z1
end

local function bellTower(K, cx, cz, door)
	local height = K:int(10, 13)
	local x0, x1, z0, z1 = cx - 2, cx + 2, cz - 2, cz + 2
	K:air(x0, 0, z0, x1, height + 2, z1)
	K:floor(x0, z0, x1, z1, "Floor")
	K:walls({
		x0 = x0, z0 = z0, x1 = x1, z1 = z1, height = height,
		body = "Wall", base = "Base", trim = "Base", corner = "Base", crack = "Cracked",
		window = "Window", every = 4, doors = { [door] = 2 }, ruin = 0.12,
	})
	-- The open belfry, then the spire.
	local belfry = height - 3
	K:air(cx - 1, belfry, z0, cx + 1, height - 2, z0)
	K:air(cx - 1, belfry, z1, cx + 1, height - 2, z1)
	K:air(x0, belfry, cz - 1, x0, height - 2, cz + 1)
	K:air(x1, belfry, cz - 1, x1, height - 2, cz + 1)
	K:box(x0 + 1, height - 1, cz, x1 - 1, height - 1, cz, "Base")
	K:set(cx, height - 2, cz, "Bell")

	if K:chance(0.65) then
		for step, half in ipairs({ 2, 1, 1, 0, 0 }) do
			K:box(cx - half, height + step - 1, cz - half, cx + half, height + step - 1, cz + half, "Roof")
		end
		K:set(cx, height + 5, cz, "Rune")
	else
		K:fallen(x0, z1 + 2, 3, "Roof")
	end
	K:chest(cx, 0, cz, "Stash", 0)
end

--[[
	The arcade: a low outer wall, a covered walk three wide, and posts round
	the open garth.
]]
local function arcade(K, x0, z0, x1, z1)
	K:floor(x0, z0, x1, z1, "Floor", 0.7, "Soil")
	K:walls({
		x0 = x0, z0 = z0, x1 = x1, z1 = z1, height = 4,
		body = "Wall", base = "Base", trim = "Base", corner = "Base", crack = "Cracked",
		window = "Window", every = 4,
		doors = { S = 3, N = 3 }, ruin = 0.12,
	})
	-- Lancets two high, and a pinnacle on each outer corner.
	for x = x0 + 2, x1 - 2, 4 do
		if math.abs(x - (x0 + x1) // 2) > 2 then
			K:box(x, 1, z1, x, 2, z1, "Window")
		end
	end
	local ix0, ix1, iz0, iz1 = x0 + 3, x1 - 3, z0 + 3, z1 - 3
	local function post(x, z)
		if K:chance(0.85) then
			K:pillar(x, z, 4, "Base", nil, 0)
			if K:chance(0.35) then
				K:set(x, 2, z, "Rune")
			end
		else
			K:set(x, 0, z, "Cracked")
		end
	end
	for x = ix0, ix1, 4 do
		if math.abs(x - (x0 + x1) // 2) > 1 then
			post(x, iz0)
			post(x, iz1)
		end
	end
	for z = iz0 + 4, iz1 - 1, 4 do
		post(ix0, z)
		post(ix1, z)
	end

	local collapse = { x = K:pick({ x0 + 1, x1 - 1 }), z = K:int(z0, z1) }
	for x = x0, x1 do
		for z = z0, z1 do
			if x <= ix0 or x >= ix1 or z <= iz0 or z >= iz1 then
				if (x - collapse.x) ^ 2 + (z - collapse.z) ^ 2 > 16 and K:chance(0.97) then
					K:set(x, 4, z, "Roof")
				end
			end
		end
	end
	-- Whole from the ground: on a corner the ruin had lowered, a pinnacle
	-- set on the roof line hung in the air.
	for _, x in ipairs({ x0, x1 }) do
		for _, z in ipairs({ z0, z1 }) do
			K:box(x, 0, z, x, 5, z, "Base")
			K:set(x, 6, z, "Rune")
		end
	end
	K:chest(x0 + 1, 0, z1 - 1, "Stash", 1)
	K:set(x1 - 1, 0, z1 - 1, "Shelf", 3)
end

local function graveyard(K, side)
	local x0, x1 = math.min(13 * side, 18 * side), math.max(13 * side, 18 * side)
	K:floor(x0, -3, x1, 12, "Soil", 0.6)
	for z = -2, 11, 3 do
		for x = x0 + 1, x1 - 1, 2 do
			if K:chance(0.75) then
				K:set(x, 0, z, "Grave", 0)
			end
		end
	end
	K:set(x0, 0, 12, "Skull", 0)
	K:chest(x1 - 1, 0, 12, "Stash", 2)
end

local function blightNest(K, side)
	local cx = 16 * side
	for _ = 1, K:int(3, 5) do
		local x, z = cx + K:int(-1, 1), K:int(-1, 10)
		local height = K:int(3, 6)
		for y = 0, height - 1 do
			K:set(x + (y // 3) * side, y, z, "Growth")
		end
		K:set(x + (height // 3) * side, height, z, "Rune")
		K:set(x, 0, z + 1, "Growth")
	end
	K:chest(cx - 2 * side, 0, 12, "Stash", 0)
end

local function scriptorium(K, side)
	local x0 = if side < 0 then -18 else 13
	local x1, z0, z1 = x0 + 5, 0, 8
	K:air(x0, 0, z0, x1, 3, z1)
	K:floor(x0, z0, x1, z1, "Floor")
	K:walls({
		x0 = x0, z0 = z0, x1 = x1, z1 = z1, height = 4,
		body = "Wall", base = "Base", trim = "Base", crack = "Cracked",
		doors = { [if side < 0 then "W" else "E"] = 2 }, ruin = 0.18,
	})
	local back = if side < 0 then x1 - 1 else x0 + 1
	local facing = if side < 0 then 3 else 1
	K:set(back, 0, z0 + 2, "Shelf", facing)
	K:set(back, 0, z0 + 5, "Cauldron")
	K:chest(back, 0, z0 + 1, "Stash", facing)
end

function Corruption.Cloister(K)
	K:pad(-18, -17, 18, 15)

	local chapelX = K:int(-1, 1)
	local chapelFront = chapel(K, chapelX, -17)

	arcade(K, -11, chapelFront + 1, 11, 14)
	-- The chapel opens straight onto the walk.
	K:air(-1, 0, chapelFront + 1, 1, 2, chapelFront + 1)

	local towerSide = K:pick({ -1, 1 })
	bellTower(K, 11 * towerSide, -12, "S")

	local yard = K:pick({ graveyard, blightNest, scriptorium })
	yard(K, -towerSide)
	if K:chance(0.35) then
		graveyard(K, towerSide)
	end

	local middle = (chapelFront + 15) // 2
	for _, x in ipairs({ -3, 3 }) do
		K:set(x, 0, middle - 1, "Brazier")
	end
	K:path(0, chapelFront + 1, 0, 18, "Floor", 2, 0.9)

	K:guard("Boss", 0, middle + 1)
	K:guard("Squad", -5, middle)
	K:guard("Squad", 5, middle + 2)
	K:guard("Squad", 0, 18)

	for _ = 1, K:int(2, 5) do
		K:drift(K:pick({ -13, 13 }), K:int(-5, 14), 1, 2, "Growth")
	end
	K:scatter(K:int(5, 8), { "Thorn", "Thorn", "Grave" }, -18, -17, 18, 15)
end

-- ---------------------------------------------------------------------------

function Corruption.Waystone(K)
	K:padDisc(7)
	local count = K:int(3, 7)
	local radius = K:int(4, 6)
	local offset = K:random()

	K:disc(0, -1, 0, radius, "Floor", nil, 0.45)
	for i = 1, count do
		local angle = (i + offset) / count * TAU
		local x, z = math.floor(math.sin(angle) * radius + 0.5), math.floor(math.cos(angle) * radius + 0.5)
		if K:chance(0.85) then
			local height = K:int(2, 6)
			local base = K:ground(x, z)
			K:pillar(x, z, height, if K:chance(0.4) then "Dark" else "Stone")
			if height >= 3 then
				K:set(x, base + height - 2, z, "Rune")
			end
		else
			K:fallen(x, z, 3, "Dark")
		end
	end

	local middle = K:pick({ "monolith", "altar", "cage" })
	if middle == "monolith" then
		local height = K:int(6, 9)
		K:box(-1, -1, -1, 1, 0, -1, "Dark")
		K:box(0, 0, -1, 0, height, -1, "Dark")
		K:box(-1, 0, -1, -1, height // 2, -1, "Stone")
		for y = 2, height - 1, 2 do
			K:set(0, y, -1, "Rune")
		end
		K:chest(0, 0, 1, "Cache", 0)
	elseif middle == "altar" then
		K:box(-1, 0, -1, 1, 0, 0, "Dark")
		K:set(0, 0, 0, "Rune")
		K:set(-1, 1, -1, "Candles")
		K:set(1, 1, -1, "Skull", 0)
		K:chest(0, 1, -1, "Cache", 0)
		K:set(0, 0, 2, "Cauldron")
	else
		for _, x in ipairs({ -3, 2 }) do
			K:pillar(x, -1, 5, "Post", nil, 0)
		end
		K:box(-3, 5, -1, 2, 5, -1, "Post")
		K:box(-1, 2, -1, 0, 3, -1, "Cloth")
		K:set(0, 4, -1, "Post")
		K:chest(-1, 0, 0, "Cache", 0)
	end

	if K:chance(0.4) then
		K:drift(K:pick({ -7, 7 }), K:int(-3, 3), 1, 2, "Growth")
	end
	K:scatter(K:int(2, 4), { "Thorn" }, -7, -7, 7, 7)
	K:guard("Squad", 0, 4)
	K:guard("Squad", 3, 4)
end

return Corruption
