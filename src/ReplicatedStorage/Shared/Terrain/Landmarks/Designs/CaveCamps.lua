--[[
	Cave camps, one per cave area (LandmarkKit has the coordinates and the
	rules; underground, y 0 is the cave floor and `hollow` makes the room).

	Each is a fire, a chest and a few creatures, in a room carved round the
	cave node, with its own shelter and clutter:

	  ProspectorCamp  Caves           tarp lean-to or tent, ore cart and sluice
	  MossbedCamp     Lush Hollow     fern lean-to or root arch on moss, vines
	  SporeCamp       Glowshroom      a giant mushroom, spore sacks, a brew pot
	  ClimberCamp     Glacial Rift    a frozen tent, furs, rope, ice
	  ForgeCamp       Magma Depths    a basalt forge, anvil, ember bed, slag
	  CutterCamp      Prismatic Geode a cutting bench among raw crystal
]]

local CaveCamps = {}

-- The room, its floor laid with `floor` here and there. Returns its radii.
local function room(K, floor, share)
	local rx, rz = K:int(6, 8), K:int(6, 8)
	K:hollow(0, 0, rx, rz, K:int(5, 6), { edge = 3, floor = floor, share = share or 0.6, rough = 1.4 })
	return rx, rz
end

local function fireRing(K, x, z, stone)
	K:disc(x, -1, z, 1, stone or "Stone")
	K:set(x, 0, z, "Fire")
	-- Somewhere to sit by it.
	if K:chance(0.7) then
		local side = K:pick({ -1, 1 })
		K:set(x + side * 2, 0, z, "Seat", if side < 0 then 1 else 3)
	end
end

-- The first solid cell above (x, y, z), or nil within `reach`.
local function ceiling(K, x, y, z, reach)
	for up = y, y + reach do
		if not K:isOpen(x, up, z) then
			return up
		end
	end
	return nil
end

-- Hangs `role` down from the room's roof in `count` columns.
local function hang(K, count, role, rx, rz, longest)
	for _ = 1, count do
		local x, z = K:int(-rx + 1, rx - 1), K:int(-rz + 1, rz - 1)
		local top = ceiling(K, x, 2, z, 6)
		if top then
			for step = 1, K:int(1, longest or 2) do
				local y = top - step
				if y >= 2 and K:isOpen(x, y, z) then
					K:set(x, y, z, role)
				end
			end
		end
	end
end

-- A canvas ridge tent along z, door to +Z, the chest inside.
local function tent(K, cx, cz, canvas, patch)
	local length = K:int(3, 4)
	local z0 = cz - length
	for z = z0, cz do
		local role = if patch and K:chance(0.25) then patch else canvas
		K:set(cx - 2, 0, z, role)
		K:set(cx + 2, 0, z, role)
		K:set(cx - 1, 1, z, role)
		K:set(cx + 1, 1, z, role)
		K:set(cx, 2, z, role)
		K:air(cx - 1, 0, z, cx + 1, 0, z)
		K:set(cx, 1, z, "air")
	end
	K:box(cx - 1, 0, z0, cx + 1, 0, z0, canvas)
	K:set(cx, 1, z0, canvas)
	K:chest(cx, 0, z0 + 1, "Cache", 0)
	return z0
end

-- A lean-to against the back of the room: a roof row sloping down to +Z.
local function leanTo(K, cz, post, roof)
	local half = K:int(2, 3)
	for x = -half, half do
		K:set(x, 2, cz, roof)
		K:set(x, 2, cz + 1, roof)
		K:set(x, 1, cz + 2, roof)
	end
	for _, x in ipairs({ -half, half }) do
		K:pillar(x, cz + 2, 1, post, nil, 0)
		K:pillar(x, cz, 2, post, nil, 0)
	end
	K:chest(K:int(-half + 1, half - 1), 0, cz, "Cache", 0)
end

local function bedrolls(K, count, role, rx, rz)
	for _ = 1, count do
		for _ = 1, 4 do
			local x, z = K:int(-rx + 2, rx - 2), K:int(-1, rz - 2)
			if K:untouched(x, 0, z) and K:isOpen(x, 0, z) and not K:isOpen(x, -1, z) then
				K:set(x, 0, z, role)
				break
			end
		end
	end
end

local function guards(K, rz)
	K:guard("Squad", K:int(-2, 2), math.max(2, rz - 3), 0)
	if K:chance(0.6) then
		K:guard("Squad", K:pick({ -4, 4 }), K:int(0, 2), 0)
	end
end

-- ---------------------------------------------------------------------------

function CaveCamps.ProspectorCamp(K)
	local rx, rz = room(K, "Gravel", 0.45)
	fireRing(K, 0, 1)
	local shelter = K:int(1, 2)
	if shelter == 1 then
		tent(K, K:int(-1, 1), -2, "Canvas", "Tarp")
	else
		leanTo(K, -rz + 2, "Timber", "Tarp")
	end
	bedrolls(K, K:int(2, 3), "Bedroll", rx, rz)

	-- The dig: a cart on a short run of rail, a spoil heap and the sluice.
	local side = K:pick({ -1, 1 })
	local x = side * (rx - 2)
	local z0 = K:int(-2, 1)
	for z = z0, z0 + K:int(2, 4) do
		K:set(x, -1, z, "Rail")
	end
	K:set(x, 0, z0 + 1, "Cart")
	K:drift(x - side, z0 - 1, 1, 2, "OrePile")
	K:set(x - side * 2, 0, z0 + 3, "Pan")
	K:set(-side * (rx - 2), 0, K:int(-2, 2), "Rack", if side > 0 then 1 else 3)

	K:set(K:int(-2, 2), 0, 3, "Lamp")
	K:scatter(K:int(3, 5), { "Crate", "Barrel", "Firewood", "Lamp", "Rope", "Stool" }, -rx + 1, -rz + 1, rx - 1, rz - 1)
	hang(K, K:int(0, 2), "Cobweb", rx, rz, 1)
	guards(K, rz)
end

function CaveCamps.MossbedCamp(K)
	local rx, rz = room(K, "Moss", 0.75)
	fireRing(K, 0, 1)
	if K:chance(0.5) then
		leanTo(K, -rz + 2, "Root", "Leaves")
	else
		-- A root arch over a moss bed, the chest at its foot.
		local z = -rz + 3
		for x = -3, 3 do
			local y = 3 - math.floor(math.abs(x) * 0.7)
			K:set(x, y, z, "Root")
			if math.abs(x) == 3 then
				K:pillar(x, z, y, "Root", nil, 0)
			end
		end
		K:floor(-2, z - 1, 2, z + 1, "Moss")
		K:chest(0, 0, z - 1, "Cache", 0)
	end
	bedrolls(K, K:int(1, 2), "Bedroll", rx, rz)
	K:set(K:int(-2, 2), 0, 3, "Lamp")
	K:scatter(K:int(3, 5), { "Basket", "Basket", "Lamp", "Firewood", "Pot", "Moss" }, -rx + 1, -rz + 1, rx - 1, rz - 1)
	hang(K, K:int(4, 7), "Vine", rx, rz, 3)
	guards(K, rz)
end

function CaveCamps.SporeCamp(K)
	local rx, rz = room(K, "Mycelium", 0.7)
	fireRing(K, 0, 1)
	K:set(1, 0, 2, "Pot")

	-- A giant mushroom off to one side, its cap under the roof.
	local mx, mz = K:pick({ -1, 1 }) * (rx - 3), K:int(-rz + 3, 0)
	local stem = K:int(2, 3)
	K:pillar(mx, mz, stem, "Stem", nil, 0)
	K:disc(mx, stem, mz, K:int(1, 2), "Cap")

	-- Spore sacks stacked as a wall at the back, the chest in front.
	local z = -rz + 2
	for x = -2, 2 do
		K:pillar(x, z, K:int(1, 2), "Sack", nil, 0)
	end
	K:chest(K:int(-1, 1), 0, z + 1, "Cache", 0)

	K:set(-mx, 0, K:int(-1, 2), "Table")
	K:set(-mx + 1, 0, K:int(-1, 2), "Stool")
	K:set(K:int(-2, 2), 0, 3, "Lamp")
	K:scatter(K:int(3, 5), { "Sack", "Lamp", "Stool", "Crate", "Barrel" }, -rx + 1, -rz + 1, rx - 1, rz - 1)
	guards(K, rz)
end

function CaveCamps.ClimberCamp(K)
	local rx, rz = room(K, "Snow", 0.5)
	K:set(0, 0, 1, "Brazier")
	tent(K, K:int(-1, 1), -2, "Canvas")
	-- Furs to sleep on, inside and by the brazier.
	K:set(-2, 0, 2, "Fur")
	if K:chance(0.6) then
		K:set(2, 0, 2, "Fur")
	end

	-- Ice crept in at one side, and the climber who did not leave.
	local side = K:pick({ -1, 1 })
	K:drift(side * (rx - 1), K:int(-2, 2), 2, 3, "Ice")
	K:set(-side * (rx - 2), 0, K:int(-2, 2), "Bones")
	K:pillar(-side * (rx - 2), -rz + 2, K:int(1, 2), "Rope", nil, 0)

	K:scatter(K:int(3, 5), { "Rope", "Crate", "Snow", "Lamp", "Firewood" }, -rx + 1, -rz + 1, rx - 1, rz - 1)
	guards(K, rz)
end

function CaveCamps.ForgeCamp(K)
	local rx, rz = room(K, "Basalt", 0.6)
	-- The forge: a basalt back wall with the hearth in it, an anvil in front.
	local z = -rz + 2
	K:box(-2, 0, z - 1, 2, 2, z - 1, "Basalt")
	K:set(0, 0, z, "Hearth", 0)
	K:set(-2, 0, z, "Basalt")
	K:set(2, 0, z, "Basalt")
	K:set(K:pick({ -1, 1 }), 0, z + 2, "Anvil")
	K:chest(K:pick({ -2, 2 }), 0, z + 1, "Cache", 0)

	-- An ember bed in a basalt ring, and the slag thrown aside.
	local ex, ez = K:pick({ -1, 1 }) * K:int(2, 3), K:int(1, 3)
	K:disc(ex, -1, ez, 1, "Basalt")
	K:set(ex, -1, ez, "Ember")
	K:set(ex, 0, ez, "Fire")
	local side = K:pick({ -1, 1 })
	K:drift(side * (rx - 1), K:int(-1, 3), 2, 2, "Slag")

	K:set(-side * (rx - 2), 0, 0, "Rack", if side > 0 then 3 else 1)
	K:set(-side * (rx - 2), 0, 2, "Brazier")
	bedrolls(K, 1, "Bedroll", rx, rz)
	K:scatter(K:int(2, 4), { "Crate", "Barrel", "Slag", "Firewood" }, -rx + 1, -rz + 1, rx - 1, rz - 1)
	guards(K, rz)
end

function CaveCamps.CutterCamp(K)
	local rx, rz = room(K, "Calcite", 0.6)
	fireRing(K, 0, 1, "Calcite")
	-- The cutting bench and what it has cut.
	local z = -rz + 2
	K:set(0, 0, z, "Bench", 0)
	K:set(-1, 0, z, "Crystal")
	K:set(1, 0, z, "Shard")
	K:chest(K:pick({ -2, 2 }), 0, z, "Cache", 0)

	-- Raw crystal piled at the sides.
	for _ = 1, K:int(2, 3) do
		local x = K:pick({ -1, 1 }) * K:int(rx - 3, rx - 1)
		K:drift(x, K:int(-rz + 2, rz - 2), 1, 2, "Shard")
	end
	bedrolls(K, K:int(1, 2), "Bedroll", rx, rz)
	K:set(K:int(-2, 2), 0, 3, "Lamp")
	K:scatter(K:int(3, 5), { "Crystal", "Crystal", "Lamp", "Crate", "Stool" }, -rx + 1, -rz + 1, rx - 1, rz - 1)
	guards(K, rz)
end

return CaveCamps
