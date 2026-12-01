--[[
	BiomeLayout

	Plans the whole surface layout of a world from its seed, once, before any
	chunk is built: which region cell is which terrain biome, which landform of
	that biome it is, and which cells Corruption or Crimson have taken over.
	BiomeMap asks for a plan at init and blends the planned cells per column.

	  BiomeLayout.plan(seed, context) -> layout

	  layout.profile[key]    BiomeMap profile index of a cell (biome + landform)
	  layout.infection[key]  infection index of a cell, or nil for clean ground
	  layout.regions         { { biome, cells, x, z }, ... } for review tools
	  layout.missing         biome names that found no room on this seed

	A cell that is not in `profile` is the fallback biome's first landform.

	WHY A PLAN AND NOT A LOTTERY PER CELL

	Drawing each cell on its own cannot promise anything about a whole world:
	on one seed Desert was 4% of the land and Corruption 17%, biomes came as
	three to sixteen separate patches each, and nothing stopped Corruption
	being drawn 190 blocks from spawn. A plan can hold a biome to its share,
	grow it as a few broad regions, keep two biomes a set distance apart and
	give every region each of its biome's landforms.

	The world is about 11 cells across, so the plan is a few hundred cells and
	costs a few milliseconds. It is a pure function of the seed and of the
	context it is handed: it never looks at a chunk, a player or the clock, so
	the order chunks load in cannot change it.

	`context` (all supplied by BiomeMap, which owns the fields):
	  cellBlocks, worldRadius, reachBlocks, coreBlocks
	  siteOf(cx, cz)          -> x, z of the cell's jittered site
	  climateAt(x, z)         -> temperature, humidity (0..1)
	  geographyAt(x, z)       -> continent, ranges, basin (0..1)
	  profileIndex[biome][landform] -> index
]]

local TerrainFolder = script.Parent
local BiomeConfig = require(TerrainFolder:WaitForChild("BiomeConfig"))

local BiomeLayout = {}

-- Same packing as BiomeMap's cell caches.
local KEY_OFFSET = 8192
local KEY_STRIDE = 65536

-- A region may run this close to the world's edge, in blocks. Past it the
-- ground is already falling into the border sea.
local LAND_MARGIN = 160

-- The most of any one terrain region an infection may lie over.
local MAX_INFECTED_SHARE = 0.4

-- How many seed cells a region tries before the biome gives up on it.
local SEED_ATTEMPTS = 8

local function hashCell(x, z, salt)
	local v = math.sin(x * 127.1 + z * 311.7 + salt) * 43758.5453
	return v - math.floor(v)
end

function BiomeLayout.plan(seed, context)
	local cellBlocks = context.cellBlocks
	local extent = math.ceil(context.reachBlocks / cellBlocks) + 1
	local rng = Random.new(seed + 7919)
	local salt = (seed % 100003) * 0.0137

	-- ---------------------------------------------------------------------
	-- Cells
	-- ---------------------------------------------------------------------
	local cells = {} -- array, in a fixed order
	local byKey = {}

	for cx = -extent, extent - 1 do
		for cz = -extent, extent - 1 do
			local x, z = context.siteOf(cx, cz)
			local temperature, humidity = context.climateAt(x, z)
			local continent, ranges, basin = context.geographyAt(x, z)
			local reach = math.max(math.abs(x), math.abs(z))

			local cell = {
				cx = cx, cz = cz, x = x, z = z,
				key = (cx + KEY_OFFSET) * KEY_STRIDE + (cz + KEY_OFFSET),
				distance = math.sqrt(x * x + z * z),
				usable = reach <= context.worldRadius - LAND_MARGIN,
				temperature = temperature, humidity = humidity,
				continent = continent, range = ranges, basin = basin,
				terrain = nil, -- biome name, nil = the fallback
				infection = nil, -- infection name
				landform = nil,
			}
			cells[#cells + 1] = cell
			byKey[cell.key] = cell
		end
	end

	local function at(cx, cz)
		return byKey[(cx + KEY_OFFSET) * KEY_STRIDE + (cz + KEY_OFFSET)]
	end

	-- How many cells the shares are fractions of: land outside the starting
	-- Plains.
	local open = 0
	for _, cell in ipairs(cells) do
		if cell.usable and cell.distance >= context.coreBlocks then
			open += 1
		end
	end

	-- ---------------------------------------------------------------------
	-- Rules
	-- ---------------------------------------------------------------------
	local gaps = {} -- gaps[a][b] = cells
	for _, rule in ipairs(BiomeConfig.Separation) do
		gaps[rule.a] = gaps[rule.a] or {}
		gaps[rule.b] = gaps[rule.b] or {}
		gaps[rule.a][rule.b] = rule.gap
		gaps[rule.b][rule.a] = rule.gap
	end

	local function canTake(biome, isInfection, row, cell)
		if not cell.usable or cell.distance < math.max(row.minDistanceBlocks or 0, context.coreBlocks) then
			return false
		end
		if isInfection then
			if cell.infection ~= nil then
				return false
			end

			--[[
				An infection lies over other biomes; it does not replace them.
				It may take at most MAX_INFECTED_SHARE of any one region, and
				never the last clean cell of one of that region's landforms,
				so every Snow region still has a snowfield, an ice basin and
				peaks that are simply Snow.
			]]
			local region = cell.region
			if region then
				if region.infected + 1 > math.floor(region.cells * MAX_INFECTED_SHARE) then
					return false
				end
				if (region.clean[cell.landform] or 0) <= 1 then
					return false
				end
			end
		elseif cell.terrain ~= nil then
			return false
		end

		local rules = gaps[biome]
		if rules then
			for other, gap in pairs(rules) do
				for dx = -gap, gap do
					for dz = -gap, gap do
						local near = at(cell.cx + dx, cell.cz + dz)
						if near and (near.terrain == other or near.infection == other) then
							return false
						end
					end
				end
			end
		end

		return true
	end

	local function climateFit(row, cell)
		local climate = row.climate
		if not climate then
			return 0
		end
		return (climate.temperature or 0) * cell.temperature + (climate.humidity or 0) * cell.humidity
	end

	-- ---------------------------------------------------------------------
	-- Growing one region
	-- ---------------------------------------------------------------------
	local regions = {}
	local missing = {}

	local function claim(cell, biome, isInfection)
		if isInfection then
			cell.infection = biome
			local region = cell.region
			if region then
				region.infected += 1
				region.clean[cell.landform] -= 1
			end
		else
			cell.terrain = biome
		end
	end

	local function release(cell, isInfection)
		if isInfection then
			cell.infection = nil
			local region = cell.region
			if region then
				region.infected -= 1
				region.clean[cell.landform] += 1
			end
		else
			cell.terrain = nil
		end
	end

	local function growRegion(biome, isInfection, row, target, regionSalt, avoid)
		local tried = {}

		for _ = 1, SEED_ATTEMPTS do
			-- The seed: somewhere that suits the biome and has room around it.
			local best, bestScore = nil, -math.huge
			for _, cell in ipairs(cells) do
				if not tried[cell] and canTake(biome, isInfection, row, cell) then
					local room, mixed = 0, 0
					for dx = -1, 1 do
						for dz = -1, 1 do
							local near = at(cell.cx + dx, cell.cz + dz)
							if near and (dx ~= 0 or dz ~= 0) then
								if canTake(biome, isInfection, row, near) then
									room += 1
								end
								if near.terrain ~= cell.terrain then
									mixed = 1
								end
							end
						end
					end

					local score = climateFit(row, cell) * 2.2
						+ room * 0.22
						+ hashCell(cell.cx, cell.cz, salt + regionSalt) * 0.9

					-- An infection is more interesting across a border, where it
					-- shows on two kinds of country.
					if isInfection then
						score += mixed * 0.7
					end

					-- A biome's second region goes somewhere else.
					if avoid then
						local dx, dz = cell.x - avoid.x, cell.z - avoid.z
						score += math.min(1, math.sqrt(dx * dx + dz * dz) / (cellBlocks * 6)) * 1.6
					end

					if score > bestScore then
						best, bestScore = cell, score
					end
				end
			end

			if not best then
				return nil
			end
			tried[best] = true

			local members = { best }
			local inRegion = { [best] = true }
			claim(best, biome, isInfection)

			while #members < target do
				local pick, pickScore = nil, -math.huge
				for _, member in ipairs(members) do
					for dx = -1, 1 do
						for dz = -1, 1 do
							if (dx == 0) ~= (dz == 0) then
								local near = at(member.cx + dx, member.cz + dz)
								if near and not inRegion[near] and canTake(biome, isInfection, row, near) then
									local adjacent = 0
									for ox = -1, 1 do
										for oz = -1, 1 do
											local other = at(near.cx + ox, near.cz + oz)
											if other and inRegion[other] then
												adjacent += if ox == 0 or oz == 0 then 1 else 0.5
											end
										end
									end

									-- Adjacency keeps a region in one piece without making
									-- it a square: the hash is allowed to outvote it.
									local score = adjacent * 0.55
										+ climateFit(row, near) * 0.8
										+ hashCell(near.cx, near.cz, salt + regionSalt + 3.3) * 1.3
									if score > pickScore then
										pick, pickScore = near, score
									end
								end
							end
						end
					end
				end

				if not pick then
					break
				end
				members[#members + 1] = pick
				inRegion[pick] = true
				claim(pick, biome, isInfection)
			end

			if #members >= math.min(row.minCells or 1, target) then
				local sumX, sumZ = 0, 0
				for _, member in ipairs(members) do
					sumX += member.x
					sumZ += member.z
				end
				local region = {
					biome = biome, infection = isInfection, cells = #members, members = members,
					x = sumX / #members, z = sumZ / #members,
					infected = 0, clean = {},
				}
				if not isInfection then
					for _, member in ipairs(members) do
						member.region = region
					end
				end
				regions[#regions + 1] = region
				return region
			end

			-- Too cramped to be worth finding. Give the cells back and try
			-- another seed.
			for _, member in ipairs(members) do
				release(member, isInfection)
			end
		end

		return nil
	end

	local function plantBiome(biome)
		local def = BiomeConfig.Definitions[biome]
		local row = BiomeConfig.Regions[biome]
		if not def or not row then
			return
		end

		local jitter = 1 + (rng:NextNumber() * 2 - 1) * BiomeConfig.ShareJitter
		local total = math.max(row.minCells or 1, math.floor(open * row.share * jitter + 0.5))
		local isInfection = def.infection == true
		local baseSalt = #regions * 17.3 + #biome

		local first = total
		if row.regions >= 2 then
			local low, high = BiomeConfig.RegionSplit[1], BiomeConfig.RegionSplit[2]
			first = math.floor(total * (low + rng:NextNumber() * (high - low)) + 0.5)
		end

		local placed = growRegion(biome, isInfection, row, first, baseSalt, nil)
		if placed and total - first >= (row.minCells or 1) then
			growRegion(biome, isInfection, row, total - first, baseSalt + 51.7, placed)
		end

		if not placed then
			missing[#missing + 1] = biome
		end
	end

	-- Terrain first, then the infections laid over it. Within each group the
	-- order is drawn per seed, so no biome always gets first pick of the map.
	local terrainOrder, infectionOrder = {}, {}
	for _, name in ipairs(BiomeConfig.Order) do
		local def = BiomeConfig.Definitions[name]
		if BiomeConfig.Regions[name] then
			table.insert(if def.infection then infectionOrder else terrainOrder, name)
		end
	end

	local function shuffled(list)
		for i = #list, 2, -1 do
			local j = rng:NextInteger(1, i)
			list[i], list[j] = list[j], list[i]
		end
		return list
	end

	for _, name in ipairs(shuffled(terrainOrder)) do
		plantBiome(name)
	end
	-- The infections are planted further down, once every region knows its
	-- landforms: what an infection may take depends on them.
	shuffled(infectionOrder)

	-- ---------------------------------------------------------------------
	-- Landforms
	-- ---------------------------------------------------------------------
	local function preference(landform, cell)
		local prefers = landform.prefers
		if not prefers then
			return 0
		end
		local score = (prefers.range or 0) * cell.range
			+ (prefers.continent or 0) * cell.continent
			+ (prefers.basin or 0) * cell.basin

		-- Low ground, but not the lowest: that is under the sea.
		local near = prefers.continentNear
		if near then
			score -= math.abs(cell.continent - near[1]) * near[2]
		end

		return score
	end

	-- Quotas that add up to `count`, every landform getting at least one cell
	-- while there are cells to give.
	local function quotas(landforms, count)
		local totalWeight = 0
		for _, landform in ipairs(landforms) do
			totalWeight += landform.weight
		end

		local out, given = {}, 0
		for index, landform in ipairs(landforms) do
			local share = math.max(1, math.floor(count * landform.weight / totalWeight + 0.5))
			out[index] = share
			given += share
		end

		-- Trim or pad the largest until the sum is right.
		while given ~= count do
			local largest = 1
			for index = 2, #out do
				if out[index] > out[largest] then
					largest = index
				end
			end
			local step = if given > count then -1 else 1
			if out[largest] + step < 0 then
				break
			end
			out[largest] += step
			given += step
		end

		return out
	end

	-- One grown region: each landform that cares where it goes is grown from
	-- its best cell as a connected zone; the rest of the region is the
	-- landform that does not care.
	local function assignRegion(biome, members)
		local landforms = BiomeConfig.Definitions[biome].landforms
		local quota = quotas(landforms, #members)
		local inRegion = {}
		for _, member in ipairs(members) do
			inRegion[member] = true
		end

		for index, landform in ipairs(landforms) do
			if landform.prefers then
				local zone = {}
				while #zone < quota[index] do
					local pick, pickScore = nil, -math.huge
					for _, member in ipairs(members) do
						if member.landform == nil then
							local adjacent = 0
							for _, placed in ipairs(zone) do
								if math.abs(placed.cx - member.cx) + math.abs(placed.cz - member.cz) == 1 then
									adjacent += 1
								end
							end
							local score = preference(landform, member) * 2
								+ adjacent * 1.1
								+ hashCell(member.cx, member.cz, salt + index * 9.1) * 0.25
							if score > pickScore then
								pick, pickScore = member, score
							end
						end
					end
					if not pick then
						break
					end
					pick.landform = landform.name
					zone[#zone + 1] = pick
				end
			end
		end

		local rest = landforms[1]
		for _, landform in ipairs(landforms) do
			if not landform.prefers then
				rest = landform
				break
			end
		end
		for _, member in ipairs(members) do
			if member.landform == nil then
				member.landform = rest.name
			end
		end
	end

	for _, region in ipairs(regions) do
		if not region.infection then
			assignRegion(region.biome, region.members)
			for _, member in ipairs(region.members) do
				region.clean[member.landform] = (region.clean[member.landform] or 0) + 1
			end
		end
	end

	for _, name in ipairs(infectionOrder) do
		plantBiome(name)
	end

	-- The fallback biome is everything left, so it is not one region to grow
	-- zones in. Its landforms are ranked over the whole map instead, with a
	-- coarse hash so they come in clumps of a few cells.
	do
		local fallback = BiomeConfig.Fallback
		local landforms = BiomeConfig.Definitions[fallback].landforms
		local plain = {}
		for _, cell in ipairs(cells) do
			if cell.terrain == nil then
				plain[#plain + 1] = cell
			end
		end

		local quota = quotas(landforms, #plain)
		for index, landform in ipairs(landforms) do
			if landform.prefers then
				local ranked = {}
				local minDistance = landform.minDistanceBlocks or 0
				for _, cell in ipairs(plain) do
					if cell.landform == nil and cell.distance >= minDistance then
						ranked[#ranked + 1] = cell
						cell.rank = preference(landform, cell)
							+ hashCell(math.floor(cell.cx / 2), math.floor(cell.cz / 2), salt + index * 5.7) * 0.35
							+ hashCell(cell.cx, cell.cz, salt + index * 2.9) * 0.12
					end
				end
				table.sort(ranked, function(a, b)
					if a.rank ~= b.rank then
						return a.rank > b.rank
					end
					return a.key < b.key
				end)
				for i = 1, math.min(quota[index], #ranked) do
					ranked[i].landform = landform.name
				end
			end
		end

		local rest = landforms[1]
		for _, landform in ipairs(landforms) do
			if not landform.prefers then
				rest = landform
				break
			end
		end
		for _, cell in ipairs(plain) do
			if cell.landform == nil then
				cell.landform = rest.name
			end
		end
	end

	-- ---------------------------------------------------------------------
	-- Result
	-- ---------------------------------------------------------------------
	local layout = { profile = {}, infection = {}, regions = {}, missing = missing, cells = #cells }
	local infectionIndex = context.infectionIndex

	for _, cell in ipairs(cells) do
		local biome = cell.terrain or BiomeConfig.Fallback
		local index = context.profileIndex[biome] and context.profileIndex[biome][cell.landform]
		if index then
			layout.profile[cell.key] = index
		end
		if cell.infection then
			layout.infection[cell.key] = infectionIndex[cell.infection]
		end
	end

	for _, region in ipairs(regions) do
		local landforms = {}
		if not region.infection then
			for _, member in ipairs(region.members) do
				landforms[member.landform] = (landforms[member.landform] or 0) + 1
			end
		end
		layout.regions[#layout.regions + 1] = {
			biome = region.biome,
			cells = region.cells,
			x = math.floor(region.x),
			z = math.floor(region.z),
			landforms = landforms,
		}
	end

	return layout
end

return BiomeLayout
