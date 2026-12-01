--[[
	The Abandoned Mineshaft (LandmarkKit has the coordinates and the rules;
	underground, y 0 is the floor of the cave tunnel it was dug from).

	A grid of 3x3 timbered tunnels on the layer's `levels` levels,
	`levelDrop` blocks apart, nodes every SPACING blocks inside REACH of the
	centre. Each level is a main drift with rails through its first node,
	grown into a maze of crosscuts that favour running straight, with a few
	loops (some caved in). A stair joins each level to the next from a node
	far from where the level was entered, so the way down is a walk.

	  level 1   the entry hall where the cave tunnel crosses it; perhaps a
	            spiral stair up to a headframe on the surface (site.headframe)
	  any       dead ends become rooms: storage, bunks, ore, a collapse,
	            webs; each a place for a chest
	  last      the deepest level's furthest node is the boss hall and its
	            hoard

	Only level 1 can come near the surface; a corridor or node whose roof
	would leave less than the layer's cover is not dug. Where a cave crosses
	a tunnel the floor is bridged with boards; the walls stay open to it.
	All placement is by explicit height (ground() looks only near level 1).
]]

local Mineshaft = {}

local SPACING = 10
local HALF = 5
local REACH = 54
local NODE_TARGET = { 34, 30, 26 }
local STRAIGHT = 0.6
local LOOP_CHANCE = 0.12
local COLLAPSE_CHANCE = 0.3
local ROOMS_PER_LEVEL = 4

local DIRS = { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } }

local function key(i, j)
	return (i + 8) * 32 + (j + 8)
end

local function edgeKey(a, b)
	if a < b then
		return a * 1024 + b
	end
	return b * 1024 + a
end

local function sign(value)
	return if value > 0 then 1 elseif value < 0 then -1 else 0
end

function Mineshaft.Mineshaft(K)
	local config = K.site.layer
	local levels, drop = config.levels, config.levelDrop
	local cover = K.cover
	local round = K.round

	local function levelY(level)
		return -(level - 1) * drop
	end

	-- Level 1 only: whether the roof over (x, z) keeps its cover.
	local function roofOk(level, x, z)
		return level > 1 or K:surface(x, z) - 4 >= cover
	end

	local function nodeOk(level, i, j)
		local x, z = i * SPACING, j * SPACING
		if math.abs(i) > HALF or math.abs(j) > HALF or x * x + z * z > REACH * REACH then
			return false
		end
		for dx = -3, 3, 3 do
			for dz = -3, 3, 3 do
				if not roofOk(level, x + dx, z + dz) then
					return false
				end
			end
		end
		return true
	end

	local function spanOk(level, i0, j0, i1, j1)
		if level > 1 then
			return true
		end
		local x0, z0, x1, z1 = i0 * SPACING, j0 * SPACING, i1 * SPACING, j1 * SPACING
		for step = 2, SPACING - 2, 2 do
			local t = step / SPACING
			local x, z = round(x0 + (x1 - x0) * t), round(z0 + (z1 - z0) * t)
			if not roofOk(level, x, z) or not roofOk(level, x + (z1 - z0) // 5, z + (x1 - x0) // 5) then
				return false
			end
		end
		return true
	end

	-- -----------------------------------------------------------------------
	-- Plan the levels
	-- -----------------------------------------------------------------------

	local plans = {}
	local frame = K.site.headframe
	local frameKey = if frame then key(frame.x // SPACING, frame.z // SPACING) else nil

	local function newLevel(level, si, sj)
		local L = {
			level = level, open = {}, list = {}, edges = {}, edgeSet = {}, degree = {},
			blocked = {}, start = { si, sj }, startKey = key(si, sj), stairs = {},
		}
		plans[level] = L
		return L
	end

	local function openNode(L, i, j)
		local k = key(i, j)
		if not L.open[k] then
			L.open[k] = { i, j }
			L.degree[k] = 0
			table.insert(L.list, { i, j })
		end
		return k
	end

	local function addEdge(L, a, b, main, loop)
		local ka, kb = key(a[1], a[2]), key(b[1], b[2])
		local ek = edgeKey(ka, kb)
		if L.edgeSet[ek] then
			return
		end
		L.edgeSet[ek] = true
		L.degree[ka] += 1
		L.degree[kb] += 1
		table.insert(L.edges, {
			a = a, b = b, main = main,
			collapsed = loop and K:chance(COLLAPSE_CHANCE),
		})
	end

	local function mayStep(L, i, j, d)
		local ni, nj = i + d[1], j + d[2]
		if not nodeOk(L.level, ni, nj) then
			return false
		end
		if L.blocked[edgeKey(key(i, j), key(ni, nj))] then
			return false
		end
		return spanOk(L.level, i, j, ni, nj)
	end

	local function grow(L)
		local si, sj = L.start[1], L.start[2]
		openNode(L, si, sj)

		-- The main drift: straight through the start, rails all along.
		local axis = K:pick({ 1, 3 })
		local active = { { si, sj } }
		for _, d in ipairs({ DIRS[axis], DIRS[axis + 1] }) do
			local i, j = si, sj
			for _ = 1, K:int(2, 4) do
				if not mayStep(L, i, j, d) then
					break
				end
				local ni, nj = i + d[1], j + d[2]
				openNode(L, ni, nj)
				addEdge(L, { i, j }, { ni, nj }, true)
				i, j = ni, nj
				table.insert(active, { i, j, dir = d })
			end
		end

		-- Crosscuts off it, favouring the way they were already going.
		local target = NODE_TARGET[L.level] or NODE_TARGET[#NODE_TARGET]
		while #active > 0 and #L.list < target do
			local index = if K:chance(0.7) then #active else K:int(1, #active)
			local node = active[index]
			local options = {}
			for _, d in ipairs(DIRS) do
				if not L.open[key(node[1] + d[1], node[2] + d[2])] and mayStep(L, node[1], node[2], d) then
					table.insert(options, d)
				end
			end
			if #options == 0 then
				table.remove(active, index)
			else
				local d = options[K:int(1, #options)]
				if node.dir and table.find(options, node.dir) and K:chance(STRAIGHT) then
					d = node.dir
				end
				local ni, nj = node[1] + d[1], node[2] + d[2]
				openNode(L, ni, nj)
				addEdge(L, { node[1], node[2] }, { ni, nj }, false)
				table.insert(active, { ni, nj, dir = d })
			end
		end

		-- A few loops between neighbours the maze left apart.
		for _, node in ipairs(L.list) do
			for d = 1, 3, 2 do
				local dir = DIRS[d]
				local ni, nj = node[1] + dir[1], node[2] + dir[2]
				local other = L.open[key(ni, nj)]
				if other
					and not L.edgeSet[edgeKey(key(node[1], node[2]), key(ni, nj))]
					and not L.blocked[edgeKey(key(node[1], node[2]), key(ni, nj))]
					and spanOk(L.level, node[1], node[2], ni, nj)
					and K:chance(LOOP_CHANCE)
				then
					addEdge(L, { node[1], node[2] }, { ni, nj }, false, true)
				end
			end
		end
	end

	-- Breadth-first distances from a node over the level's tunnels.
	local function distances(L, fromKey)
		local adjacency = {}
		for _, edge in ipairs(L.edges) do
			if not edge.collapsed then
				local ka, kb = key(edge.a[1], edge.a[2]), key(edge.b[1], edge.b[2])
				adjacency[ka] = adjacency[ka] or {}
				adjacency[kb] = adjacency[kb] or {}
				table.insert(adjacency[ka], kb)
				table.insert(adjacency[kb], ka)
			end
		end
		local dist = { [fromKey] = 0 }
		local queue, head = { fromKey }, 1
		while queue[head] do
			local current = queue[head]
			head += 1
			for _, nextKey in ipairs(adjacency[current] or {}) do
				if dist[nextKey] == nil then
					dist[nextKey] = dist[current] + 1
					table.insert(queue, nextKey)
				end
			end
		end
		return dist
	end

	-- Joins a node to the level's tunnels by the shortest way over valid nodes.
	local function connect(L, i, j)
		local startKey = key(i, j)
		if L.open[startKey] then
			return true
		end
		local cameFrom = { [startKey] = false }
		local queue, head = { { i, j } }, 1
		while queue[head] do
			local node = queue[head]
			head += 1
			for _, d in ipairs(DIRS) do
				local ni, nj = node[1] + d[1], node[2] + d[2]
				local nk = key(ni, nj)
				if cameFrom[nk] == nil and mayStep(L, node[1], node[2], d) then
					cameFrom[nk] = node
					if L.open[nk] then
						-- Walk back, opening the way.
						local at, previous = { ni, nj }, node
						while previous do
							openNode(L, previous[1], previous[2])
							addEdge(L, at, previous, false)
							at, previous = previous, cameFrom[key(previous[1], previous[2])]
						end
						return true
					end
					table.insert(queue, { ni, nj })
				end
			end
		end
		return false
	end

	newLevel(1, 0, 0)
	grow(plans[1])
	if frame and not connect(plans[1], frame.x // SPACING, frame.z // SPACING) then
		frame = nil
	end

	-- Each next level is entered by a stair from far across the one above.
	for level = 1, levels - 1 do
		local upper = plans[level]
		local dist = distances(upper, upper.startKey)
		local best, bestScore = nil, -1
		for _, node in ipairs(upper.list) do
			local k = key(node[1], node[2])
			if k ~= upper.startKey and k ~= frameKey and dist[k] then
				for _, d in ipairs(DIRS) do
					local bi, bj = node[1] + d[1], node[2] + d[2]
					if nodeOk(level + 1, bi, bj)
						and not upper.edgeSet[edgeKey(k, key(bi, bj))]
						and not upper.stairs[k]
					then
						local score = dist[k] + K:random() * 2
						if score > bestScore then
							best, bestScore = { node = node, d = d, b = { bi, bj } }, score
						end
					end
				end
			end
		end
		if not best then
			break
		end
		local lower = newLevel(level + 1, best.b[1], best.b[2])
		local span = edgeKey(key(best.node[1], best.node[2]), key(best.b[1], best.b[2]))
		upper.blocked[span] = true
		lower.blocked[span] = true
		upper.stairs[key(best.node[1], best.node[2])] = true
		lower.stairs[lower.startKey] = true
		lower.arrival = best
		grow(lower)
		K:breathe()
	end

	-- -----------------------------------------------------------------------
	-- Draw
	-- -----------------------------------------------------------------------

	local used = {}
	local function usedKey(x, y, z)
		return ((x + 64) * 128 + (z + 64)) * 256 + (y + 128)
	end

	-- Cobweb, vines and spore veils hang; ice, embers and crystal sit on
	-- the floor.
	local growth = K.palette.Growth
	local hangs = growth.seeThrough == true and growth.decor == nil

	-- Air for a box, boards wherever a cave left nothing under the floor.
	local function dig(x0, y0, z0, x1, y1, z1)
		K:air(x0, y0, z0, x1, y1, z1)
		for x = math.min(x0, x1), math.max(x0, x1) do
			for z = math.min(z0, z1), math.max(z0, z1) do
				if K:untouched(x, y0 - 1, z) and K:naturalAir(x, y0 - 1, z) then
					K:set(x, y0 - 1, z, "Floor")
				end
			end
		end
	end

	local function put(x, y, z, role, turn)
		local k = usedKey(x, y, z)
		if used[k] then
			return false
		end
		used[k] = true
		K:set(x, y, z, role, turn)
		return true
	end

	-- Something loose on the floor of a room, in a free cell.
	local function strew(count, roles, cx, Y, cz, half)
		for _ = 1, count do
			for _ = 1, 5 do
				local x, z = K:int(cx - half, cx + half), K:int(cz - half, cz + half)
				if not used[usedKey(x, Y, z)] and not K:isOpen(x, Y - 1, z) then
					put(x, Y, z, K:pick(roles), K:int(0, 3))
					break
				end
			end
		end
	end

	local function timberFrame(x, Y, z, sideX, sideZ)
		for _, across in ipairs({ -2, 2 }) do
			local px, pz = x + sideX * across, z + sideZ * across
			K:box(px, Y, pz, px, Y + 2, pz, "Post")
		end
		K:box(x - sideX * 2, Y + 3, z - sideZ * 2, x + sideX * 2, Y + 3, z + sideZ * 2, "Beam")
	end

	local function corridor(L, edge, lamp)
		local Y = levelY(L.level)
		local ax, az = edge.a[1] * SPACING, edge.a[2] * SPACING
		local bx, bz = edge.b[1] * SPACING, edge.b[2] * SPACING
		local dx, dz = sign(bx - ax), sign(bz - az)
		local sideX, sideZ = -dz, dx
		for t = 0, SPACING do
			local x, z = ax + dx * t, az + dz * t
			dig(x - math.abs(sideX), Y, z - math.abs(sideZ), x + math.abs(sideX), Y + 2, z + math.abs(sideZ))
			if edge.main then
				K:set(x, Y - 1, z, "Rail")
			end
		end
		timberFrame(ax + dx * 5, Y, az + dz * 5, sideX, sideZ)
		if lamp then
			put(ax + dx * 5 + sideX, Y, az + dz * 5 + sideZ, "Lamp")
		end
		if edge.collapsed then
			for t = 4, 6 do
				local x, z = ax + dx * t, az + dz * t
				local top = if t == 5 then Y + 2 else Y + 1
				K:box(x - math.abs(sideX), Y, z - math.abs(sideZ), x + math.abs(sideX), top, z + math.abs(sideZ), "Rubble")
			end
		elseif not edge.main and K:chance(0.35) then
			local t = K:int(2, 8)
			local across = K:pick({ -1, 1 })
			put(ax + dx * t + sideX * across, if hangs then Y + 2 else Y, az + dz * t + sideZ * across, "Growth")
		end
		if edge.main and K:chance(0.2) then
			put(ax + dx * 3, Y, az + dz * 3, "Cart")
		end
	end

	-- The stair between a level and the next, along the span it blocked.
	local function stair(lower)
		local arrival = lower.arrival
		local upperY, lowerY = levelY(lower.level - 1), levelY(lower.level)
		local bx, bz = arrival.b[1] * SPACING, arrival.b[2] * SPACING
		local dx, dz = -arrival.d[1], -arrival.d[2] -- from the lower node up
		local sideX, sideZ = -dz, dx
		local steps = upperY - lowerY
		K:stairs(bx + dx - sideX, lowerY, bz + dz - sideZ, dx, dz, steps, "Lift", 3)
		-- The landing at the top runs into the upper node.
		for t = steps, SPACING do
			local x, z = bx + dx * t, bz + dz * t
			dig(x - math.abs(sideX), upperY, z - math.abs(sideZ), x + math.abs(sideX), upperY + 2, z + math.abs(sideZ))
		end
		-- No frame over the steps: its beam would be in the headroom.
		put(bx + sideX, lowerY, bz + sideZ, "Lamp")
		K:guard("Squad", bx, bz, lowerY)
	end

	local stashTurn = 0
	local function room(L, node, kind)
		local Y = levelY(L.level)
		local x, z = node[1] * SPACING, node[2] * SPACING
		dig(x - 3, Y, z - 3, x + 3, Y + 3, z + 3)
		for _, cx in ipairs({ -3, 3 }) do
			for _, cz in ipairs({ -3, 3 }) do
				K:box(x + cx, Y, z + cz, x + cx, Y + 3, z + cz, "Post")
				used[usedKey(x + cx, Y, z + cz)] = true
			end
		end
		-- The chest at the back, away from where the tunnel comes in.
		local back = { 0, 0 }
		for _, d in ipairs(DIRS) do
			if not L.open[key(node[1] + d[1], node[2] + d[2])] or not L.edgeSet[edgeKey(key(node[1], node[2]), key(node[1] + d[1], node[2] + d[2]))] then
				back = d
			end
		end
		local chestX, chestZ = x + back[1] * 2, z + back[2] * 2
		used[usedKey(chestX, Y, chestZ)] = true
		stashTurn = (stashTurn + 1) % 4
		K:chest(chestX, Y, chestZ, "Stash", stashTurn)

		if kind == "storage" then
			strew(K:int(3, 5), { "Crate", "Crate", "Barrel", "Strongbox" }, x, Y, z, 2)
		elseif kind == "bunks" then
			strew(K:int(2, 3), { "Bedroll" }, x, Y, z, 2)
			strew(1, { "Table" }, x, Y, z, 1)
			strew(K:int(1, 2), { "Stool", "Shelf", "Barrel" }, x, Y, z, 2)
		elseif kind == "ore" then
			strew(K:int(3, 4), { "OrePile", "OrePile", "Gravel" }, x, Y, z, 2)
			strew(1, { "Cart" }, x, Y, z, 2)
			strew(1, { "Rack" }, x, Y, z, 2)
		elseif kind == "collapse" then
			for _ = 1, K:int(5, 8) do
				local rx, rz = K:int(x - 2, x + 2), K:int(z - 2, z + 2)
				local tall = K:int(1, 3)
				-- A heap stops at whatever is already there: rubble stacked
				-- over a chest's spot hung in the air once the chest cleared it.
				for y = Y, Y + tall - 1 do
					if used[usedKey(rx, y, rz)] then
						break
					end
					put(rx, y, rz, "Rubble")
				end
			end
			strew(1, { "Bones" }, x, Y, z, 2)
		else -- webs, or whatever has crept in
			for _ = 1, K:int(4, 7) do
				put(K:int(x - 2, x + 2), if hangs then Y + K:int(2, 3) else Y, K:int(z - 2, z + 2), "Growth")
			end
			strew(K:int(1, 2), { "Bones", "Crate" }, x, Y, z, 2)
		end
		put(x + back[2] * 2, Y, z + back[1] * 2, "Lamp")
	end

	local function hall(L, node)
		local Y = levelY(L.level)
		local x, z = node[1] * SPACING, node[2] * SPACING
		dig(x - 7, Y, z - 6, x + 7, Y + 6, z + 6)
		for _, cx in ipairs({ -4, 4 }) do
			for _, cz in ipairs({ -3, 3 }) do
				K:box(x + cx, Y, z + cz, x + cx, Y + 6, z + cz, "Post")
				used[usedKey(x + cx, Y, z + cz)] = true
			end
		end
		K:box(x - 4, Y + 6, z - 3, x + 4, Y + 6, z - 3, "Beam")
		K:box(x - 4, Y + 6, z + 3, x + 4, Y + 6, z + 3, "Beam")

		-- The hoard against the wall furthest from the way in.
		local inward = { 0, 1 }
		for _, d in ipairs(DIRS) do
			if L.edgeSet[edgeKey(key(node[1], node[2]), key(node[1] + d[1], node[2] + d[2]))] then
				inward = d
			end
		end
		local hx, hz = x - inward[1] * 6, z - inward[2] * 5
		used[usedKey(hx, Y, hz)] = true
		K:chest(hx, Y, hz, "Hoard", 0)
		put(hx + inward[2], Y, hz + inward[1], "Strongbox")
		put(hx - inward[2], Y, hz - inward[1], "Strongbox")
		for _, corner in ipairs({ { -6, -5 }, { 6, -5 }, { -6, 5 }, { 6, 5 } }) do
			put(x + corner[1], Y, z + corner[2], "Lamp")
		end
		strew(K:int(4, 6), { "OrePile", "Rubble", "Bones", "Crate", "Cart" }, x, Y, z, 5)
		K:guard("Boss", x, z, Y)
	end

	local function headframe(L)
		local Y = levelY(L.level)
		local hx, hz = frame.x, frame.z
		dig(hx - 2, Y, hz - 2, hx + 2, Y + 3, hz + 2)
		-- The ring round a pillar of rock, clockwise.
		local ring = {}
		for x = hx - 2, hx + 1 do
			table.insert(ring, { x, hz - 2 })
		end
		for z = hz - 2, hz + 1 do
			table.insert(ring, { hx + 2, z })
		end
		for x = hx + 2, hx - 1, -1 do
			table.insert(ring, { x, hz + 2 })
		end
		for z = hz + 2, hz - 1, -1 do
			table.insert(ring, { hx - 2, z })
		end
		local first = K:int(0, #ring - 1)
		local step = 0
		while step < 72 do
			local cell = ring[(first + step) % #ring + 1]
			if step + 1 >= K:surface(cell[1], cell[2]) then
				break
			end
			K:set(cell[1], Y + step, cell[2], "Lift")
			K:air(cell[1], Y + step + 1, cell[2], cell[1], Y + step + 3, cell[2])
			step += 1
		end

		-- The headframe over it: four legs, a frame, the wheel and its rope.
		local ground = K:surface(hx, hz)
		for _, cx in ipairs({ -3, 3 }) do
			for _, cz in ipairs({ -3, 3 }) do
				K:pillar(hx + cx, hz + cz, ground + 7 - K:surface(hx + cx, hz + cz), "Post", nil, K:surface(hx + cx, hz + cz))
			end
		end
		K:box(hx - 3, ground + 7, hz - 3, hx + 3, ground + 7, hz - 3, "Beam")
		K:box(hx - 3, ground + 7, hz + 3, hx + 3, ground + 7, hz + 3, "Beam")
		K:box(hx - 3, ground + 7, hz, hx + 3, ground + 7, hz, "Beam")
		K:set(hx, ground + 8, hz, "Wheel")
		K:box(hx, ground, hz, hx, ground + 6, hz, "Rope")
		K:box(hx - 3, ground + 8, hz - 3, hx + 3, ground + 8, hz - 1, "Roof")
		K:set(hx + 4, K:surface(hx + 4, hz), hz, "Sign", 1)
		K:set(hx - 4, K:surface(hx - 4, hz + 1), hz + 1, "Lamp")
	end

	-- Level 1's entry hall, where the cave tunnel crosses.
	local function entry(L)
		dig(-4, 0, -4, 4, 4, 4)
		for _, cx in ipairs({ -4, 4 }) do
			for _, cz in ipairs({ -4, 4 }) do
				K:box(cx, 0, cz, cx, 4, cz, "Post")
				used[usedKey(cx, 0, cz)] = true
			end
		end
		K:box(-4, 4, -4, 4, 4, -4, "Beam")
		K:box(-4, 4, 4, 4, 4, 4, "Beam")
		put(0, 0, 0, "Lamp")
		put(K:pick({ -3, 3 }), 0, K:pick({ -3, 3 }), "Sign", K:int(0, 3))
		strew(K:int(3, 5), { "Crate", "Barrel", "Cart", "Rack", "OrePile" }, 0, 0, 0, 3)
		K:guard("Squad", 2, -2, 0)
	end

	local ROOM_KINDS = { "storage", "bunks", "ore", "collapse", "webs" }

	for level, L in ipairs(plans) do
		local Y = levelY(level)
		local hallKey = nil
		if level == #plans then
			local dist = distances(L, L.startKey)
			local far = -1
			-- Not under the node the stair comes down from: the hall's dig is
			-- seven high and cut the treads out of the stair.
			local under = if L.arrival then key(L.arrival.node[1], L.arrival.node[2]) else nil
			for _, node in ipairs(L.list) do
				local k = key(node[1], node[2])
				if (dist[k] or -1) > far and k ~= L.startKey and k ~= under and not L.stairs[k] then
					far, hallKey = dist[k], k
				end
			end
		end

		for index, edge in ipairs(L.edges) do
			corridor(L, edge, edge.main and index % 2 == 0)
			if index % 6 == 0 then
				K:breathe()
			end
		end
		if L.arrival then
			stair(L)
		end
		if level == 1 then
			entry(L)
			if frame then
				headframe(L)
			end
		end

		-- Rooms at the dead ends; packs at junctions and in some rooms.
		local deadEnds, junctions = {}, {}
		for _, node in ipairs(L.list) do
			local k = key(node[1], node[2])
			if k ~= L.startKey and k ~= hallKey and not L.stairs[k] and not (level == 1 and k == frameKey) then
				if L.degree[k] == 1 then
					table.insert(deadEnds, node)
				elseif L.degree[k] >= 3 then
					table.insert(junctions, node)
				end
			end
		end
		deadEnds = K:shuffled(deadEnds)
		for index = 1, math.min(ROOMS_PER_LEVEL, #deadEnds) do
			local node = deadEnds[index]
			room(L, node, K:pick(ROOM_KINDS))
			if K:chance(0.5) then
				K:guard("Squad", node[1] * SPACING, node[2] * SPACING, Y)
			end
		end
		junctions = K:shuffled(junctions)
		for index = 1, math.min(2, #junctions) do
			local node = junctions[index]
			K:guard("Squad", node[1] * SPACING + 1, node[2] * SPACING, Y)
		end
		if hallKey then
			hall(L, L.open[hallKey])
		end
		K:breathe()
	end
end

return Mineshaft
