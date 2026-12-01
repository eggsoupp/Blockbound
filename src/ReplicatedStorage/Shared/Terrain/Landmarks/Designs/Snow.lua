--[[
	Snow structures (LandmarkKit has the coordinates and the rules).

	Frostwatch  a palisade with one to three climbable towers, a longhall and
	            a yard that is barracks, training ground or ice breach.
	Expedition  tents, a survey hut or a sled frozen where it stopped.
]]

local Snow = {}

-- The eight cells round a tower's middle, each a step from the last.
local SPIRAL = { { 0, 1 }, { 1, 1 }, { 1, 0 }, { 1, -1 }, { 0, -1 }, { -1, -1 }, { -1, 0 }, { -1, 1 } }

-- Where the spiral starts for a door in each wall.
local SPIRAL_START = { S = 0, E = 2, N = 4, W = 6 }

local function tower(K, cx, cz, door)
	local height = K:int(7, 9)
	local x0, x1, z0, z1 = cx - 2, cx + 2, cz - 2, cz + 2
	local ruined = K:chance(0.25)

	K:air(x0 + 1, 0, z0 + 1, x1 - 1, height + 2, z1 - 1)
	K:floor(x0, z0, x1, z1, "Stone")
	K:walls({
		x0 = x0, z0 = z0, x1 = x1, z1 = z1, height = height,
		body = "Stone", base = "Stone", trim = "Timber", corner = "Timber", crack = "Cracked",
		window = "Slit", every = 4, doors = { [door] = 1 }, ruin = if ruined then 0.35 else 0,
	})

	-- The lookout floor, open over the top of the stair.
	local start = SPIRAL_START[door]
	for step = 0, 7 do
		local at = SPIRAL[(start + step) % 8 + 1]
		K:set(cx + at[1], height - 1, cz + at[2], "Plank")
	end
	K:set(cx, height - 1, cz, "Plank")
	for step = math.max(0, height - 5), height - 2 do
		local at = SPIRAL[(start + step) % 8 + 1]
		K:set(cx + at[1], height - 1, cz + at[2], "air")
	end
	for step = 0, height - 1 do
		local at = SPIRAL[(start + step) % 8 + 1]
		K:set(cx + at[1], step, cz + at[2], "Plank")
	end
	for y = 0, height - 2 do
		K:set(cx, y, cz, "Timber")
	end

	for x = x0, x1 do
		for z = z0, z1 do
			if (x == x0 or x == x1 or z == z0 or z == z1) and (x + z) % 2 == 0 and (not ruined or K:chance(0.5)) then
				K:set(x, height, z, "Stone")
				K:set(x, height + 1, z, "Cap")
			end
		end
	end
	if not ruined then
		for _, x in ipairs({ x0, x1 }) do
			for _, z in ipairs({ z0, z1 }) do
				K:box(x, height, z, x, height + 2, z, "Timber")
			end
		end
		K:box(x0 - 1, height + 3, z0 - 1, x1 + 1, height + 3, z1 + 1, "Roof")
		K:box(x0, height + 4, z0, x1, height + 4, z1, "Cap")
		K:box(cx, height + 5, cz, cx, height + 6, cz, "Timber")
	end
	K:chest(cx, height, cz, "Stash", 0)
end

local function longhall(K, zNorth)
	local half = K:int(5, 7)
	local x0, x1, z0, z1 = -half, half, zNorth, zNorth + K:int(7, 8)
	local height = K:int(4, 5)
	K:air(x0, 0, z0, x1, height + 2, z1)
	K:floor(x0, z0, x1, z1, "Plank", 0.9, "Path")
	K:walls({
		x0 = x0, z0 = z0, x1 = x1, z1 = z1, height = height,
		body = "Plank", base = "Stone", trim = "Timber", corner = "Timber",
		crack = "Cracked", worn = 0.08, window = "Slit", every = 3, doors = { "S" }, ruin = 0.06,
	})
	K:gable(x0, z0, x1, z1, height, "Roof", "Plank", "x", K:int(0, 2), "Cap")

	for x = x0 + 3, x1 - 3, 2 do
		K:set(x, 0, z0 + 3, "Table")
		K:set(x, 0, z0 + 4, "Bench", 2)
	end
	K:set(0, 0, z0 + 1, "Fire", 0)
	K:set(x0 + 1, 0, z0 + 1, "Barrel")
	K:set(x0 + 1, 0, z1 - 1, "Rack", 1)
	K:set(x1 - 1, 0, z1 - 1, "Rack", 3)
	K:chest(x1 - 1, 0, z0 + 1, "Hoard", 3)

	for _, x in ipairs({ -3, 3 }) do
		K:box(x, height - 2, z1 + 1, x, height - 1, z1 + 1, "Banner")
	end
	return z1
end

local function palisade(K, W, breach)
	for along = -W, W do
		for _, side in ipairs({ "N", "S", "E", "W" }) do
			local x, z = along, along
			if side == "N" then
				z = -W
			elseif side == "S" then
				z = W
			elseif side == "E" then
				x = W
			else
				x = -W
			end
			local gate = side == "S" and math.abs(along) <= 2
			local broken = side == breach and math.abs(along - 4) <= 2
			if not gate then
				local height = if broken then K:int(0, 1) else (if along % 2 == 0 then 4 else 3)
				for y = math.min(0, K:ground(x, z)) - 1, height - 1 do
					K:set(x, y, z, "Stake")
				end
				if not broken and along % 2 == 0 and K:chance(0.5) then
					K:set(x, height, z, "Cap")
				end
			end
		end
	end
	for _, x in ipairs({ -3, 3 }) do
		K:box(x, 0, W, x, 5, W, "Timber")
		K:set(x, 6, W, "Cap")
	end
	K:box(-2, 5, W, 2, 5, W, "Timber")
	K:box(-1, 3, W, -1, 4, W, "Banner")
	K:box(1, 4, W, 1, 4, W, "Banner")
end

local function barracks(K, side)
	local x0 = if side < 0 then -13 else 8
	local x1, z0, z1 = x0 + 5, -3, 5
	K:air(x0, 0, z0, x1, 3, z1)
	K:floor(x0, z0, x1, z1, "Plank")
	K:walls({
		x0 = x0, z0 = z0, x1 = x1, z1 = z1, height = 3,
		body = "Plank", base = "Stone", trim = "Timber", corner = "Timber",
		doors = { [if side < 0 then "E" else "W"] = 2 }, ruin = 0.1,
	})
	K:gable(x0, z0, x1, z1, 3, "Roof", "Plank", "z", K:int(0, 2), "Cap")
	local back = if side < 0 then x0 + 1 else x1 - 1
	local facing = if side < 0 then 1 else 3
	for z = z0 + 2, z1 - 2, 2 do
		K:set(back, 0, z, "Bed", facing)
	end
	K:chest(back, 0, z0 + 1, "Stash", facing)
end

local function trainingYard(K, side)
	local x = 11 * side
	K:floor(math.min(8 * side, 13 * side), -3, math.max(8 * side, 13 * side), 5, "Path", 0.6)
	for z = -2, 4, 3 do
		K:set(x, 0, z, "Dummy", if side < 0 then 1 else 3)
		K:set(12 * side, 0, z + 1, "Rack", if side < 0 then 1 else 3)
	end
	K:set(8 * side, 0, 5, "Armor")
	K:chest(12 * side, 0, -3, "Stash", 0)
end

local function iceBreach(K, side)
	for _ = 1, K:int(3, 5) do
		local cx, cz = K:int(8, 12) * side, K:int(-3, 5)
		local height = K:int(3, 7)
		K:pillar(cx, cz, height, "Ice", nil, 0)
		K:pillar(cx + side, cz, math.max(1, height - 2), "Ice", nil, 0)
		K:pillar(cx, cz + 1, math.max(1, height // 2), "Ice", nil, 0)
	end
	K:chest(9 * side, 0, 6, "Stash", 0)
end

function Snow.Frostwatch(K)
	local W = K:int(15, 17)
	K:pad(-W, -W, W, W)

	local breach = K:pick({ "E", "W", "N" })
	palisade(K, W, breach)
	local hallFront = longhall(K, -W + 2)

	local inset = W - 2
	local corners = K:shuffled({
		{ -inset, inset, "E" },
		{ inset, inset, "W" },
		{ -inset, -inset, "S" },
		{ inset, -inset, "S" },
	})
	for i = 1, K:int(1, 3) do
		tower(K, corners[i][1], corners[i][2], corners[i][3])
	end

	local yards = K:shuffled({ barracks, trainingYard, iceBreach })
	yards[1](K, 1)
	yards[2](K, -1)

	K:path(0, hallFront + 1, 0, W + 3, "Path", 2, 0.85)
	for _, x in ipairs({ -2, 3 }) do
		K:set(x, 0, hallFront + 2, "Brazier")
		K:set(x, 0, W - 2, "Torch")
	end

	K:guard("Boss", 0, 6)
	K:guard("Squad", 5, 9)
	K:guard("Squad", -5, 9)
	K:guard("Squad", 0, W + 4)

	for _ = 1, K:int(3, 6) do
		-- Against the palisade, never in the gate.
		K:drift(K:int(7, W) * K:pick({ -1, 1 }), K:pick({ -W - 1, W + 1 }), 2, 2, "Cap")
	end
	K:scatter(K:int(10, 18), { "Cap", "Cap", "Barrel", "Armor" }, -W + 1, -W + 1, W - 1, W - 1)
end

-- ---------------------------------------------------------------------------

local function tent(K, cx, cz)
	local length = K:int(3, 4)
	local torn = K:chance(0.4)
	for z = cz - length, cz do
		local role = if z % 2 == 0 then "Tent" else "TentShade"
		K:air(cx - 1, 0, z, cx + 1, 1, z)
		K:box(cx - 2, 0, z, cx - 2, 1, z, role)
		K:box(cx + 2, 0, z, cx + 2, 1, z, role)
		K:set(cx - 1, 2, z, role)
		if not (torn and z > cz - 2) then
			K:set(cx + 1, 2, z, role)
			K:set(cx, 3, z, if K:chance(0.4) then "Cap" else role)
		end
	end
	K:box(cx - 1, 0, cz - length, cx + 1, 2, cz - length, "TentShade")
	K:chest(cx, 0, cz - length + 1, "Cache", 0)
end

local function hut(K, cx, cz)
	local x0, x1, z0, z1 = cx - 3, cx + 2, cz - 5, cz
	K:air(x0, 0, z0, x1, 3, z1)
	K:floor(x0, z0, x1, z1, "Hull")
	K:walls({
		x0 = x0, z0 = z0, x1 = x1, z1 = z1, height = 3,
		body = "Cabin", base = "Hull", trim = "Hull", corner = "Hull", doors = { "S" }, ruin = 0.3,
	})
	K:gable(x0, z0, x1, z1, 3, "Hull", "Cabin", "z", K:int(1, 2), "Cap")
	K:set(x0 + 1, 0, z0 + 1, "Scope", 0)
	K:chest(x1 - 1, 0, z0 + 1, "Cache", 0)
end

local function sled(K, cx, cz)
	for x = cx - 3, cx + 3 do
		K:set(x, 0, cz - 2, "Hull")
		K:set(x, 0, cz + 1, "Hull")
		if x > cx - 3 then
			K:box(x, 1, cz - 2, x, 1, cz + 1, "Cabin")
		end
	end
	K:set(cx + 3, 2, cz - 1, "Crate")
	K:set(cx + 2, 2, cz, "Barrel")
	K:set(cx + 3, 2, cz, "Crate")
	K:set(cx - 4, 1, cz - 2, "Hull")
	K:set(cx - 4, 1, cz + 1, "Hull")
	-- Caught in the ice.
	K:pillar(cx + 4, cz, K:int(2, 4), "Ice", nil, 0)
	K:pillar(cx + 4, cz + 1, K:int(1, 2), "Ice", nil, 0)
	-- Beside the runner: the deck is two blocks up, more than a jump.
	K:chest(cx - 1, 0, cz + 2, "Cache", 0)
end

function Snow.Expedition(K)
	K:padDisc(7)
	local main = K:pick({ tent, hut, sled })
	main(K, K:int(-1, 1), -1)
	if main ~= tent and K:chance(0.5) then
		tent(K, K:pick({ -5, 5 }), 6)
	elseif main == tent then
		tent(K, K:pick({ -5, 5 }), 5)
	end

	local cairnX = K:pick({ -6, 6 })
	local top = K:pillar(cairnX, -2, K:int(2, 3), "Cairn", "Cap", 0)
	if K:chance(0.5) then
		K:set(cairnX, top + 1, -2, "Lamp")
	end
	for _ = 1, K:int(1, 3) do
		K:drift(K:int(-6, 6), K:pick({ -7, 7 }), 2, 2, "Cap")
	end
	K:scatter(K:int(5, 9), { "Crate", "Barrel", "Firewood", "Sign", "Spike", "Cap" }, -7, -4, 7, 7)

	K:guard("Squad", 0, 5)
	K:guard("Squad", 3, 7)
end

return Snow
