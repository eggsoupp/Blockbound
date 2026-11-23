--[[
	Plains structures (LandmarkKit has the coordinates and the rules).

	Farmhold  a yard with a farmhouse and three rolled corners: a barn, silo,
	          field, orchard or animal pen, round a well, dead tree or rick.
	Camp      one of four shelters round a fire.
]]

local Plains = {}

local function farmhouse(K, cx, zNorth)
	local w, d, height = K:int(9, 12), K:int(7, 9), K:int(4, 5)
	local x0, x1 = cx - w // 2, cx - w // 2 + w
	local z0, z1 = zNorth, zNorth + d
	local roof = K:pick({ "Thatch", "Thatch", "Shingle" })

	K:air(x0, 0, z0, x1, height + 2, z1)
	K:floor(x0, z0, x1, z1, "Floor", 0.9, "Path")
	K:walls({
		x0 = x0, z0 = z0, x1 = x1, z1 = z1, height = height,
		body = "Wall", base = "Foundation", trim = "Timber", corner = "Timber",
		crack = "Rot", window = "Glass", every = K:int(3, 4),
		doors = if K:chance(0.4) then { "S", "E" } else { "S" },
		ruin = if K:chance(0.3) then 0.12 else 0.03,
	})
	K:gable(x0, z0, x1, z1, height, roof, "Wall", "x", K:int(1, 4))

	-- Timber posts down the long walls.
	for x = x0 + 2, x1 - 2, 4 do
		if math.abs(x - cx) > 2 then
			K:pillar(x, z0, height, "Timber", nil, 0)
			K:pillar(x, z1, height, "Timber", nil, 0)
		end
	end

	-- The chimney climbs the end wall past the ridge.
	local chimneyZ = z0 + d // 2
	K:box(x0 - 1, 0, chimneyZ, x0 - 1, height + d // 2 + 2, chimneyZ, "Foundation")
	K:set(x0 + 1, 0, chimneyZ, "Hearth", 1)

	K:set(cx + 1, 0, z0 + d // 2, "Table")
	K:set(cx + 1, 0, z0 + d // 2 + 1, "Chair", 2)
	for x = cx - 1, cx + 2 do
		if K:chance(0.6) then
			K:set(x, 0, z0 + 1, "Shelf", 0)
		end
	end
	K:set(x1 - 1, 0, z1 - 1, "Barrel")
	K:set(x1 - 1, 2, z0 + 1, "Lamp")
	K:set(x1 - 1, 1, z0 + 1, "Crate")
	K:set(x1 - 1, 0, z0 + 1, "Crate")
	K:chest(x0 + 1, 0, z0 + 1, "Hoard", 1)

	-- Ivy up a wall.
	for _ = 1, K:int(2, 5) do
		local x = K:int(x0 + 1, x1 - 1)
		for y = 0, K:int(1, height - 1) do
			if K:untouched(x, y, z0 - 1) then
				K:set(x, y, z0 - 1, "Leaves")
			end
		end
	end
	return z1
end

local function barn(K, x0, z0, x1, z1)
	local height = 4
	K:air(x0, 0, z0, x1, height, z1)
	K:floor(x0, z0, x1, z1, "Path", 0.9)
	local inner = if x0 < 0 then "E" else "W"
	K:walls({
		x0 = x0, z0 = z0, x1 = x1, z1 = z1, height = height,
		body = "Barn", base = "Foundation", trim = "Timber", corner = "Timber", crack = "Rot",
		doors = { [inner] = 3 }, ruin = K:random() * 0.15,
	})
	K:gable(x0, z0, x1, z1, height, "Shingle", "Barn", "z", K:int(1, 3))
	K:set(x0 + 1, 0, z0 + 1, "Hay")
	K:set(x0 + 2, 0, z0 + 1, "Hay", 1)
	K:set(x0 + 1, 1, z0 + 1, "Hay")
	K:set(x1 - 1, 0, z0 + 1, "Barrel")
	K:chest((x0 + x1) // 2, 0, z1 - 1, "Stash", 2)
end

local function silo(K, x0, z0, x1, z1)
	local cx, cz = (x0 + x1) // 2, (z0 + z1) // 2
	local height = K:int(8, 11)
	local door = if cx < 0 then math.pi / 2 else -math.pi / 2
	K:disc(cx, -1, cz, 3, "Foundation")
	K:eachInRing(2, nil, function(x, z)
		K:air(cx + x, 0, cz + z, cx + x, height + 2, cz + z)
	end)
	K:roundWall(cx, cz, 3, height, { body = "Wall", base = "Foundation", trim = "Timber", crack = "Rot" }, { { door, 0.8, 3 } }, 0.2)
	if K:chance(0.65) then
		K:disc(cx, height, cz, 3, "Thatch", nil, 0.9)
		K:disc(cx, height + 1, cz, 2, "Thatch")
		K:set(cx, height + 2, cz, "Timber")
	end
	K:chest(cx, 0, cz, "Stash", if cx < 0 then 1 else 3)
	K:scatter(3, { "Barrel", "Hay", "Crate" }, x0, z1, x1, z1 + 1)
end

local function field(K, x0, z0, x1, z1)
	for x = x0, x1 do
		for z = z0, z1 do
			if x % 2 == 0 then
				K:set(x, -1, z, "Soil")
				if K:chance(0.6) then
					K:set(x, 0, z, "Crop")
				end
			else
				K:set(x, -1, z, "Path")
			end
		end
	end
	local cx, cz = (x0 + x1) // 2, (z0 + z1) // 2
	K:pillar(cx, cz, 1, "Timber", nil, 0)
	K:set(cx, 1, cz, "Scarecrow", K:int(0, 3))
	K:chest(x0, 0, z1, "Stash", 0)
end

local function orchard(K, x0, z0, x1, z1)
	for x = x0 + 1, x1 - 1, 4 do
		for z = z0 + 1, z1, 5 do
			local height = K:int(3, 5)
			K:pillar(x, z, height, "Timber", nil, 0)
			if K:chance(0.8) then
				K:disc(x, height - 1, z, 2, "Leaves", nil, 0.75)
				K:disc(x, height, z, 1, "Leaves")
				K:set(x, height - 1, z, "Timber")
			end
		end
	end
	K:set(x0, 0, z1, "Crate")
	K:chest(x0 + 1, 0, z1, "Stash", 0)
end

local function pen(K, x0, z0, x1, z1)
	K:floor(x0, z0, x1, z1, "Path", 0.65)
	for x = x0, x1 do
		for _, z in ipairs({ z0, z1 }) do
			if K:chance(0.75) and math.abs(x - (x0 + x1) // 2) > 0 then
				K:set(x, 0, z, "Fence", 0)
			end
		end
	end
	for z = z0 + 1, z1 - 1 do
		for _, x in ipairs({ x0, x1 }) do
			if K:chance(0.75) then
				K:set(x, 0, z, "Fence", 1)
			end
		end
	end
	K:set(x0 + 2, 0, z0 + 1, "Trough", 0)
	K:set(x1 - 1, 0, z0 + 1, "Hay", 1)
	K:chest(x0 + 1, 0, z1 - 1, "Stash", 2)
end

local function well(K, cx, cz)
	K:disc(cx, 0, cz, 2, "MossStone", 1)
	K:disc(cx, -1, cz, 2, "Foundation")
	K:disc(cx, 0, cz, 1, "Water")
	for _, x in ipairs({ cx - 2, cx + 2 }) do
		K:box(x, 1, cz, x, 3, cz, "Timber")
	end
	K:box(cx - 2, 4, cz - 1, cx + 2, 4, cz + 1, "Shingle")
end

local function deadTree(K, cx, cz)
	local height = K:int(6, 8)
	K:box(cx, -1, cz, cx + 1, height - 2, cz + 1, "Timber")
	K:pillar(cx, cz, height, "Timber", nil, 0)
	for _, step in ipairs({ { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } }) do
		if K:chance(0.8) then
			local y = K:int(height - 4, height - 1)
			for i = 1, K:int(2, 3) do
				K:set(cx + step[1] * i, y + i // 2, cz + step[2] * i, "Timber")
			end
		end
	end
	K:scatter(3, { "Weed", "Leaves" }, cx - 3, cz - 3, cx + 4, cz + 4)
end

local function rick(K, cx, cz)
	K:disc(cx, -1, cz, 3, "Soil")
	K:drift(cx, cz, 2, 3, "Thatch")
	K:pillar(cx, cz, 4, "Timber", nil, 0)
end

function Plains.Farmhold(K)
	local W = K:int(15, 18)
	K:pad(-W, -W, W, W)

	local houseX = K:int(-3, 3)
	local houseFront = farmhouse(K, houseX, -W + 1)

	local plots = K:shuffled({ barn, silo, field, orchard, pen })
	local eastZ, westZ = K:int(-3, 0), K:int(-3, 0)
	plots[1](K, W - 7, eastZ, W - 1, eastZ + K:int(7, 9))
	plots[2](K, -W + 1, westZ, -W + 7, westZ + K:int(7, 9))

	-- The front corners: a smaller plot in one, and often in both.
	local first = K:pick({ -1, 1 })
	local kinds = K:shuffled({ "field", "shed" })
	for index, side in ipairs({ first, -first }) do
		if index == 2 and not K:chance(0.5) then
			break
		end
		local x0 = if side < 0 then -W + 2 else W - 7
		if kinds[index] == "field" then
			field(K, x0, W - 5, x0 + 5, W - 1)
		else
			K:walls({
				x0 = x0, z0 = W - 5, x1 = x0 + 5, z1 = W - 1, height = 3,
				body = "Rot", base = "MossStone", open = { N = true }, ruin = 0.3,
			})
			K:set(x0 + 2, 0, W - 2, "Barrel")
		end
	end

	local centre = K:pick({ well, well, deadTree, rick })
	local centreZ = houseFront + 4
	-- Off the line from the door to the gate.
	local centreX = if houseX > 0 then -5 elseif houseX < 0 then 5 else K:pick({ -5, 5 })
	centre(K, centreX, centreZ)

	K:path(houseX, houseFront + 1, 0, W + 4, "Path", 2, 0.85)
	K:path(0, eastZ + 4, W - 8, eastZ + 4, "Path", 1, 0.6)
	K:path(0, westZ + 4, -W + 8, westZ + 4, "Path", 1, 0.6)

	-- What is left of the fence.
	for along = -W, W do
		local broken = math.sin(along * 0.9 + W) > 0.7
		if not broken then
			if math.abs(along) > 2 and K:untouched(along, 0, W) then
				K:set(along, 0, W, "Fence", 0)
			end
			for _, x in ipairs({ -W, W }) do
				if K:chance(0.7) and K:untouched(x, 0, along) then
					K:set(x, 0, along, "Fence", 1)
				end
			end
		end
	end
	for _, x in ipairs({ -2, 2 }) do
		K:pillar(x, W, K:int(2, 4), "Timber", nil, 0)
	end
	K:set(2, 0, W - 1, "Barrel")

	K:guard("Boss", 0, W - 5)
	K:guard("Squad", 6, centreZ + 4)
	K:guard("Squad", -6, centreZ + 5)
	K:guard("Squad", houseX, houseFront + 2)

	K:scatter(K:int(5, 8), { "Weed", "Crate", "Hay" }, -W, -W, W, W)
end

-- ---------------------------------------------------------------------------

local function ridgeTent(K, cx, cz)
	local length = K:int(3, 5)
	local z0 = cz - length
	for z = z0, cz do
		local role = if K:chance(0.2) then "Patch" else "Canvas"
		K:set(cx - 2, 0, z, role)
		K:set(cx + 2, 0, z, role)
		K:set(cx - 2, 1, z, role)
		K:set(cx + 2, 1, z, role)
		K:set(cx - 1, 2, z, role)
		K:set(cx + 1, 2, z, role)
		K:set(cx, 3, z, role)
		K:air(cx - 1, 0, z, cx + 1, 1, z)
	end
	K:box(cx - 1, 0, z0, cx + 1, 1, z0, "Canvas")
	K:set(cx, 2, z0, "Canvas")
	K:pillar(cx, cz + 1, 1, "Log", nil, 3)
	K:chest(cx, 0, z0 + 1, "Cache", 0)
end

local function leanTo(K, cx, cz)
	local half = K:int(2, 3)
	for x = cx - half, cx + half do
		K:box(x, 0, cz - 3, x, 1, cz - 3, "Log")
		K:set(x, 2, cz - 3, "Leaves")
		K:set(x, 2, cz - 2, "Leaves")
		K:set(x, 3, cz - 1, "Leaves")
		if K:chance(0.7) then
			K:set(x, 3, cz, "Leaves")
		end
	end
	for _, x in ipairs({ cx - half, cx + half }) do
		K:pillar(x, cz, 3, "Log", nil, 0)
	end
	K:chest(cx, 0, cz - 2, "Cache", 0)
	K:set(cx - 1, 0, cz - 2, "Basket")
end

local function lookout(K, cx, cz)
	local deck = 3
	local x0, x1, z0, z1 = cx - 2, cx + 2, cz - 4, cz
	for _, x in ipairs({ x0, x1 }) do
		for _, z in ipairs({ z0, z1 }) do
			K:pillar(x, z, deck + 3, "Log", nil, 0)
		end
	end
	K:box(x0, deck - 1, z0, x1, deck - 1, z1, "Plank")
	for x = x0 - 1, x1 + 1 do
		K:box(x, deck + 3, z0, x, deck + 3, z1, if K:chance(0.8) then "Canvas" else "Patch")
	end
	K:box(x0, deck, z0, x1, deck, z0, "Log")
	K:stairs(cx + 1, 0, cz + 2, 0, -1, deck, "Plank", 1)
	K:chest(cx - 1, deck, z0 + 1, "Cache", 0)
end

local function hut(K, cx, cz)
	local x0, x1, z0, z1 = cx - 2, cx + 2, cz - 4, cz
	K:air(x0, 0, z0, x1, 4, z1)
	K:floor(x0, z0, x1, z1, "Plank", 0.85)
	K:walls({
		x0 = x0, z0 = z0, x1 = x1, z1 = z1, height = 3,
		body = "Plank", base = "Log", trim = "Log", corner = "Log", doors = { S = 1 }, ruin = 0.2,
	})
	K:gable(x0, z0, x1, z1, 3, "Leaves", "Plank", "z", K:int(0, 1))
	K:chest(x0 + 1, 0, z0 + 1, "Cache", 0)
end

function Plains.Camp(K)
	K:padDisc(7)
	K:disc(0, -1, 0, K:int(4, 5), "Ground", nil, 0.75)

	local shelter = K:pick({ ridgeTent, leanTo, lookout, hut })
	local shelterX = K:int(-1, 1)
	shelter(K, shelterX, -2)
	if shelter ~= lookout and K:chance(0.4) then
		leanTo(K, K:pick({ -5, 5 }), 3)
	end

	K:disc(0, -1, 2, 1, "Stone")
	K:set(0, 0, 2, "Fire")
	if K:chance(0.8) then
		K:set(-2, 0, 2, "Seat", 1)
	end
	if K:chance(0.6) then
		K:set(2, 0, 2, "Seat", 3)
	end
	if K:chance(0.5) then
		K:set(1, 0, 4, "Pot")
	end
	if K:chance(0.5) then
		K:set(-3, 0, 5, "Sign", 0)
	end

	K:scatter(K:int(4, 8), { "Crate", "Barrel", "Firewood", "Rack", "Basket", "Lamp" }, -6, -4, 6, 6)

	K:guard("Squad", 0, 6)
	K:guard("Squad", 4, 6)
end

return Plains
