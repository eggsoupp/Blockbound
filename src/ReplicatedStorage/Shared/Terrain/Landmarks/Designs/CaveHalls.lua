--[[
	The mid-size cave structures (LandmarkKit has the coordinates and the
	rules; underground, y 0 is the cave floor and `hollow` makes the room).
	One design each, dressed per cave area by its palette: a role only some
	palettes have (Ember, Cap) is drawn only where it exists.

	  MinersOutpost  a timber lodge against the back wall, a forge corner, a
	                 rail spur into an adit that ends in a cave-in
	  SunkenShrine   a dais and altar in a ring of pillars, one side swallowed
	                 by the cave's own growth
	  SmugglersDen   a barricaded hall: awnings, crate stacks, a lookout ledge
	                 and their takings
]]

local CaveHalls = {}

local function has(K, role)
	return K.palette[role] ~= nil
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

local function hang(K, count, role, x0, z0, x1, z1, longest)
	for _ = 1, count do
		local x, z = K:int(x0, x1), K:int(z0, z1)
		local top = ceiling(K, x, 2, z, 9)
		if top then
			for step = 1, K:int(1, longest) do
				local y = top - step
				if y >= 2 and K:isOpen(x, y, z) then
					K:set(x, y, z, role)
				end
			end
		end
	end
end

-- ---------------------------------------------------------------------------

function CaveHalls.MinersOutpost(K)
	local rx, rz = K:int(13, 15), K:int(10, 12)
	K:hollow(0, 0, rx, rz, 8, { edge = 3, floor = "Gravel", share = 0.35, rough = 1.6 })

	-- The lodge, its back to the far wall.
	local w, d = K:int(10, 12), K:int(6, 7)
	local x0 = -w // 2 + K:int(-2, 2)
	local x1 = x0 + w
	local z0 = -rz + 2
	local z1 = z0 + d
	local height = 4
	K:air(x0, 0, z0, x1, height, z1)
	K:floor(x0, z0, x1, z1, "Floor", 0.9, "Plank")
	K:walls({
		x0 = x0, z0 = z0, x1 = x1, z1 = z1, height = height,
		body = "Wall", base = "Foundation", trim = "Timber", corner = "Timber",
		window = "Window", every = 4, doors = { S = 2 }, ruin = 0.04,
	})
	K:box(x0 - 1, height, z0 - 1, x1 + 1, height, z1 + 1, "Roof")
	-- Inside: bunks along the west wall, a table, a shelf, the hoard.
	for z = z0 + 1, z1 - 2, 2 do
		K:set(x0 + 1, 0, z, "Bedroll")
		K:set(x0 + 1, 2, z, "Bunk")
	end
	K:set(x0 + 4, 0, z0 + 3, "Table")
	K:set(x0 + 4, 0, z0 + 4, "Stool")
	K:set(x1 - 1, 0, z0 + 1, "Shelf", 2)
	K:set(x1 - 3, 2, z0 + 1, "Lamp")
	K:set(x1 - 3, 1, z0 + 1, "Crate")
	K:set(x1 - 3, 0, z0 + 1, "Crate")
	K:chest(x1 - 1, 0, z1 - 1, "Hoard", 3)

	-- The forge corner by the lodge's east end.
	local fx = math.min(x1 + 3, rx - 3)
	local fz = z0 + 2
	K:set(fx, 0, fz - 1, "Forge", 0)
	K:set(fx - 1, 0, fz + 1, "Anvil")
	K:set(fx + 1, 0, fz + 1, "Brazier")
	K:set(fx, 0, fz + 3, "Rack", 3)
	if has(K, "Ember") then
		K:set(fx - 1, -1, fz - 1, "Ember")
		K:set(fx + 1, -1, fz - 1, "Ember")
	end
	K:chest(fx + 1, 0, fz + 3, "Stash", 3)

	-- A rail spur from the yard into an adit through the west wall, where a
	-- cart waits at the cave-in.
	local ax = -rx + 1
	local az = K:int(-1, 3)
	-- Inside the site's extent whatever the room's size.
	local length = math.min(K:int(7, 10), K.extent + ax - 1)
	for x = ax + 4, -2 do
		K:set(x, -1, az, "Rail")
	end
	for step = 0, length - 1 do
		local x = ax - step
		K:air(x, 0, az - 1, x, 2, az + 1)
		K:set(x, -1, az, "Rail")
		if step % 4 == 2 then
			K:box(x, 0, az - 2, x, 2, az - 2, "Timber")
			K:box(x, 0, az + 2, x, 2, az + 2, "Timber")
			K:box(x, 3, az - 2, x, 3, az + 2, "Beam")
		end
	end
	local endX = ax - length + 1
	K:drift(endX - 1, az, 2, 3, "Rubble")
	K:set(endX + 2, 0, az, "Cart")
	K:set(endX + 2, 0, az + 1, "OrePile")
	K:chest(endX + 3, 0, az - 1, "Stash", 1)
	K:set(ax + 1, 0, az + 2, "Torch")

	-- The yard.
	K:set(0, 0, rz - 3, "Sign", 0)
	K:set(K:int(-3, 3), 0, K:int(2, 5), "Cart")
	K:set(-4, 0, rz - 4, "Torch")
	K:set(4, 0, rz - 4, "Torch")
	-- A step further in than the corner: the room's wobbling rim can come
	-- in that far (rx - 4 sat on the very edge of the oval).
	K:chest(K:pick({ -rx + 5, rx - 5 }), 0, rz - 4, "Stash", 0)
	K:scatter(K:int(6, 9), { "Crate", "Barrel", "OrePile", "Firewood", "Strongbox", "Lamp" }, -rx + 2, z1 + 2, rx - 2, rz - 2)
	if has(K, "Ember") then
		for _ = 1, K:int(2, 4) do
			K:set(K:int(-rx + 3, rx - 3), -1, K:int(z1 + 2, rz - 2), "Ember")
		end
	end
	hang(K, K:int(2, 4), "Cobweb", -rx + 2, -rz + 2, rx - 2, rz - 2, 1)

	K:guard("Boss", 0, z1 + 4, 0)
	K:guard("Squad", ax + 2, az, 0)
	K:guard("Squad", fx - 2, fz + 4, 0)
	K:guard("Squad", K:int(-4, 4), rz - 3, 0)
	if K:chance(0.5) then
		K:guard("Squad", (x0 + x1) // 2, z1 + 2, 0)
	end
end

function CaveHalls.SunkenShrine(K)
	local r = K:int(13, 15)
	K:hollow(0, 0, r, r, 9, { edge = 3, rough = 1.8 })
	-- Paving, a dais one step up, the altar on it.
	K:disc(0, -1, 0, 8, "Floor")
	K:disc(0, 0, 0, 3, "Brick")
	K:box(-1, 0, 4, 1, 0, 4, "Worn")
	K:set(0, 1, 0, "Altar")
	K:set(0, 2, 0, "Accent")
	K:set(-2, 1, -1, "Brazier")
	K:set(2, 1, -1, "Brazier")
	K:chest(0, 1, -2, "Hoard", 0)

	-- The ring of pillars, some broken, one fallen; lintels on the whole ones.
	local height = K:int(5, 6)
	local tops = {}
	for i = 0, 7 do
		local angle = i * math.pi / 4
		local x, z = K.round(math.sin(angle) * 6.5), K.round(math.cos(angle) * 6.5)
		local tall = if K:chance(0.3) then K:int(1, height - 2) else height
		for y = 0, tall - 1 do
			K:set(x, y, z, if K:chance(0.15) then "Worn" else "Pillar")
		end
		tops[i] = if tall == height then { x, z } else false
	end
	for i = 0, 7 do
		local a, b = tops[i], tops[(i + 1) % 8]
		if a and b then
			local steps = math.max(math.abs(b[1] - a[1]), math.abs(b[2] - a[2]))
			for step = 0, steps do
				local t = if steps == 0 then 0 else step / steps
				local x, z = K.round(a[1] + (b[1] - a[1]) * t), K.round(a[2] + (b[2] - a[2]) * t)
				K:set(x, height, z, "Brick")
			end
		end
	end
	K:fallen(K:int(-9, -7), K:int(-3, 3), K:int(3, 4), "Pillar")

	-- One side swallowed by the cave's own growth.
	local side = K:pick({ -1, 1 })
	K:drift(side * 9, K:int(-3, 3), 5, 5, "Growth")
	K:drift(side * 7, K:int(-6, 6), 3, 3, "Worn")

	-- What hangs from the roof here, or stands about where it is a prop.
	if K.palette.Vine.decor then
		K:scatter(K:int(6, 9), { "Vine" }, -r + 2, -r + 2, r - 2, r - 2)
	else
		hang(K, K:int(8, 12), "Vine", -r + 2, -r + 2, r - 2, r - 2, 3)
	end
	-- Giant mushrooms pushing through, where the palette grows them.
	if has(K, "Cap") then
		for _ = 1, K:int(1, 2) do
			local x, z = -side * K:int(8, 10), K:int(-6, 6)
			local stem = K:int(3, 5)
			K:pillar(x, z, stem, "Stem", nil, K:ground(x, z))
			K:disc(x, K:ground(x, z) + stem, z, K:int(2, 3), "Cap")
		end
	end
	for _, corner in ipairs({ { -3, 3 }, { 3, 3 }, { -3, -3 }, { 3, -3 } }) do
		if K:chance(0.7) then
			K:set(corner[1], K:ground(corner[1], corner[2]), corner[2], "Accent")
		end
	end

	-- Side alcoves cut into the wall, each a place for a chest.
	for _, dir in ipairs({ { -1, 0, 1 }, { 1, 0, 3 }, { 0, -1, 0 } }) do
		local x, z = dir[1] * (r - 1), dir[2] * (r - 1)
		K:air(x - 1 + dir[1], 0, z - 1 + dir[2], x + 1 + dir[1], 2, z + 1 + dir[2])
		K:floor(x - 1 + dir[1], z - 1 + dir[2], x + 1 + dir[1], z + 1 + dir[2], "Floor")
		K:chest(x + dir[1], 0, z + dir[2], "Stash", dir[3])
		K:set(x + dir[1] - dir[2], 0, z + dir[2] + dir[1], "Accent")
	end

	K:guard("Boss", 0, 5, 0)
	K:guard("Squad", -6, -6, 0)
	K:guard("Squad", 6, -6, 0)
	K:guard("Squad", K:int(-4, 4), 9, 0)
end

function CaveHalls.SmugglersDen(K)
	local rx, rz = K:int(12, 13), K:int(14, 16)
	K:hollow(0, 0, rx, rz, 7, { edge = 3, floor = "Plank", share = 0.25, rough = 1.4 })

	-- The barricade across the front, with a gap.
	local bz = rz - 4
	local gap = K:int(-3, 3)
	for x = -rx + 1, rx - 1 do
		if math.abs(x - gap) > 1 then
			local tall = if K:chance(0.2) then 2 else 3
			for y = 0, tall - 1 do
				K:set(x, y, bz, "Barricade")
			end
			if K:chance(0.25) then
				K:set(x, 0, bz - 1, "Crate")
			end
		end
	end
	K:set(gap - 2, 0, bz + 1, "Lamp")
	K:set(gap + 2, 0, bz + 1, "Lamp")

	-- Awnings over two sleeping corners.
	for _, side in ipairs({ -1, 1 }) do
		local cx, cz = side * (rx - 4), K:int(-2, 3)
		for _, dx in ipairs({ -2, 2 }) do
			for _, dz in ipairs({ -2, 2 }) do
				K:pillar(cx + dx, cz + dz, 3, "Timber", nil, 0)
			end
		end
		K:box(cx - 2, 3, cz - 2, cx + 2, 3, cz + 2, "Cloth")
		for z = cz - 1, cz + 1, 2 do
			K:set(cx, 0, z, if has(K, "Fur") then "Fur" else "Bedroll")
		end
		K:set(cx - side, 0, cz, "Rug")
		K:chest(cx + side, 0, cz, "Stash", if side > 0 then 3 else 1)
	end

	-- The lookout ledge at the back, on posts, with stairs up.
	local lx0 = K:int(-6, -2)
	local lx1 = lx0 + 6
	local lz0, lz1 = -rz + 2, -rz + 6
	local deck = 3
	for _, x in ipairs({ lx0, lx1 }) do
		for _, z in ipairs({ lz0, lz1 }) do
			K:pillar(x, z, deck, "Timber", nil, 0)
		end
	end
	K:box(lx0, deck, lz0, lx1, deck, lz1, "Plank")
	K:air(lx0, deck + 1, lz0, lx1, deck + 3, lz1)
	-- Up to the deck's front edge; its last step is one jump below the deck.
	K:stairs(lx0 + 2, 0, lz1 + deck, 0, -1, deck, "Plank", 2)
	K:set(lx0 + 1, deck + 1, lz0 + 1, "Strongbox")
	K:set(lx0 + 2, deck + 1, lz0, "Banner", 0)
	K:chest(lx0 + 3, deck + 1, lz0 + 1, "Stash", 0)
	K:set(lx1 - 1, deck + 1, lz1, "Lamp")

	-- Their takings, and the hoard at the very back: in a back corner, but
	-- inside the oval (rx - 4 there was out in the rock, a sealed pocket).
	local hz = -rz + 3
	local reach = math.floor((rx + 0.5) * math.sqrt(1 - (hz / (rz + 0.5)) ^ 2)) - 3
	-- On the side away from the lookout ledge, not under its deck.
	local hx = (if lx0 + 3 < 0 then 1 else -1) * math.clamp(reach, 2, rx - 4)
	K:chest(hx, 0, -rz + 3, "Hoard", 0)
	K:set(hx - 1, 0, -rz + 3, "Treasure")
	K:set(hx + 1, 0, -rz + 3, "Treasure")
	K:set(hx, 0, -rz + 5, "Strongbox")
	-- Partition boards boxing the takings into a nook, open to the hall.
	for _, x in ipairs({ hx - 3, hx + 3 }) do
		for z = -rz + 2, -rz + 5 do
			local tall = if z == -rz + 5 then 2 else 3
			for y = 0, tall - 1 do
				K:set(x, y, z, "Wall")
			end
		end
	end
	for _ = 1, K:int(3, 5) do
		local x, z = K:int(-rx + 3, rx - 3), K:int(-rz + 4, bz - 3)
		local tall = K:int(1, 2)
		for y = 0, tall - 1 do
			if K:untouched(x, y, z) then
				K:set(x, y, z, K:pick({ "Crate", "Crate", "Strongbox", "Barrel" }))
			end
		end
	end
	K:set(K:int(-2, 2), 0, K:int(-2, 2), "Table")
	K:scatter(K:int(4, 6), { "Stool", "Barrel", "Rug", "Lamp", "Treasure" }, -rx + 2, -rz + 3, rx - 2, bz - 2)
	K:set(0, 0, -rz + 2, "Banner", 0)
	hang(K, K:int(1, 3), "Cobweb", -rx + 2, -rz + 2, rx - 2, rz - 2, 1)

	K:guard("Boss", hx, -rz + 7, 0)
	K:guard("Squad", gap, bz - 2, 0)
	K:guard("Squad", -rx + 4, K:int(-2, 3) + 3, 0)
	K:guard("Squad", rx - 4, K:int(-2, 3) + 3, 0)
	K:guard("Squad", lx0 + 3, lz1 + 2, 0)
end

return CaveHalls
