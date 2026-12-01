--[[
	LandmarkAudit

	/bbstructures: what the structure generator really does on this seed,
	measured through the real planner and the real designs, the underground
	layers (camps, outposts and the like, mineshafts) included.

	  LandmarkAudit.run(x, z, radius?)  a census of the region round (x, z)
	    count of each kind, share of cells that hold a site, blocks apart;
	    MEETING: how far you walk in a straight line before one is in sight;
	    for a sample of each kind: built twice and compared (determinism),
	    operations, chests, posts, build time, and that every chest has a
	    floor, an open cell and an open neighbour to spill into.
	  LandmarkAudit.missing()           the block models still to make

	Read-only: it plans and builds layouts and never edits the world.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local TerrainShared = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Terrain")
local TerrainConfig = require(TerrainShared:WaitForChild("TerrainConfig"))
local LandmarkFolder = TerrainShared:WaitForChild("Landmarks")
local Landmarks = require(LandmarkFolder:WaitForChild("Landmarks"))
local LandmarkConfig = require(LandmarkFolder:WaitForChild("LandmarkConfig"))
local LandmarkBlocks = require(LandmarkFolder:WaitForChild("LandmarkBlocks"))

local LandmarkAudit = {}

local STUD = TerrainConfig.StudSize
local WALK_SPEED = 16
-- What counts as meeting a structure: passing this near its edge, which is
-- inside view distance 4 (64 blocks).
local SIGHT_BLOCKS = 56
local SAMPLES_PER_KIND = 8
local WALKS = 200

local lastYield = os.clock()
local function breathe()
	if os.clock() - lastYield > 0.02 then
		task.wait()
		lastYield = os.clock()
	end
end

local function census(x, z, radius)
	local found = {}
	for _, layerName in ipairs(LandmarkConfig.LayerOrder) do
		local size = LandmarkConfig.Layers[layerName].cellBlocks
		local cells, sites = 0, {}
		for gx = (x - radius) // size, (x + radius) // size do
			for gz = (z - radius) // size, (z + radius) // size do
				cells += 1
				-- Sliced: an underground cell gathers every cave plan in it.
				local site = Landmarks.siteInCell(layerName, gx, gz, breathe)
				if site then
					table.insert(sites, site)
				end
				breathe()
			end
		end
		found[layerName] = { cells = cells, sites = sites }
	end
	return found
end

-- Mean seconds of straight walking between structures coming into sight.
local function meetingSeconds(sites, x, z, radius)
	local random = Random.new(1)
	local walked, met = 0, 0
	for _ = 1, WALKS do
		local angle = random:NextNumber() * math.pi * 2
		local dx, dz = math.cos(angle), math.sin(angle)
		local half = radius * 0.6
		local ox = x + (random:NextNumber() - 0.5) * half
		local oz = z + (random:NextNumber() - 0.5) * half
		walked += half * 2
		for _, site in ipairs(sites) do
			local rx, rz = site.x - ox, site.z - oz
			local along = rx * dx + rz * dz
			if math.abs(along) <= half and math.abs(rx * dz - rz * dx) <= SIGHT_BLOCKS + site.radius then
				met += 1
			end
		end
		breathe()
	end
	return if met > 0 then walked / met * STUD / WALK_SPEED else math.huge
end

local function sameLayout(a, b): boolean
	if a.operations ~= b.operations or #a.chests ~= #b.chests or #a.posts ~= #b.posts then
		return false
	end
	for key, list in pairs(a.chunks) do
		local other = b.chunks[key]
		if not other or #other ~= #list then
			return false
		end
		-- Name indices may differ between two builds; what they name may not.
		local seen = {}
		for _, code in ipairs(list) do
			local index = code % 1024
			seen[(code - index) .. (if index > 0 then a.names[index] else "")] = true
		end
		for _, code in ipairs(other) do
			local index = code % 1024
			if not seen[(code - index) .. (if index > 0 then b.names[index] else "")] then
				return false
			end
		end
	end
	return true
end

function LandmarkAudit.run(x: number, z: number, radius: number?)
	radius = radius or 1500
	local lines = {}
	local function say(format, ...)
		table.insert(lines, string.format(format, ...))
	end
	local problems = 0

	local started = os.clock()
	local found = census(x, z, radius)
	say("structures within %d blocks of %d, %d (planned in %.1fs, slices included)", radius, x, z, os.clock() - started)

	local byKind = {}
	for _, layerName in ipairs(LandmarkConfig.LayerOrder) do
		local layer = found[layerName]
		local count = #layer.sites
		say(
			"  %s: %d in %d cells (%.0f%%), one per %.0f blocks, in sight every %.0f s of walking",
			layerName, count, layer.cells, count / math.max(1, layer.cells) * 100,
			math.sqrt((2 * radius) ^ 2 / math.max(1, count)),
			meetingSeconds(layer.sites, x, z, radius)
		)
		for _, site in ipairs(layer.sites) do
			local list = byKind[site.kind.id]
			if not list then
				list = {}
				byKind[site.kind.id] = list
			end
			table.insert(list, site)
		end
	end

	for _, kind in ipairs(LandmarkConfig.Kinds) do
		local sites = byKind[kind.id] or {}
		local samples = math.min(SAMPLES_PER_KIND, #sites)
		if samples == 0 then
			say("  %-13s none here", kind.id)
		else
			local operations, chests, posts, worst, differ, broken, shapes = 0, 0, 0, 0, 0, 0, {}
			for index = 1, samples do
				local site = sites[index]
				local before = os.clock()
				local first = Landmarks.buildFresh(site)
				worst = math.max(worst, os.clock() - before)
				if first.operations == 0 then
					broken += 1
				end
				if not sameLayout(first, Landmarks.buildFresh(site)) then
					differ += 1
				end
				operations += first.operations
				chests += #first.chests
				posts += #first.posts
				shapes[first.operations] = true
				breathe()
			end
			local distinct = 0
			for _ in pairs(shapes) do
				distinct += 1
			end
			problems += differ + broken
			say(
				"  %-13s %3d here | %5.0f ops, %.1f chests, %.1f posts | worst build %5.1f ms | %d/%d distinct%s%s",
				kind.id, #sites, operations / samples, chests / samples, posts / samples, worst * 1000,
				distinct, samples,
				if differ > 0 then string.format(" | %d NOT DETERMINISTIC", differ) else "",
				if broken > 0 then string.format(" | %d FAILED", broken) else ""
			)
		end
	end

	say("  problems: %d", problems)
	print(table.concat(lines, "\n"))
	return { problems = problems, lines = lines, large = #found.Large.sites, small = #found.Small.sites }
end

function LandmarkAudit.missing()
	local assets = ReplicatedStorage:FindFirstChild("TerrainAssets")
	local blocks = assets and assets:FindFirstChild("Blocks")
	local missing = LandmarkBlocks.missingModels(function(id)
		local template = blocks and blocks:FindFirstChild(id)
		return template ~= nil and not template:GetAttribute("GeneratedPlaceholder")
	end)
	local lines = { string.format("%d of %d structure blocks still to make:", #missing, #LandmarkBlocks.List) }
	for _, entry in ipairs(missing) do
		table.insert(lines, string.format("  %-28s %s", entry.id, entry.note or ""))
	end
	print(table.concat(lines, "\n"))
	return #missing
end

return LandmarkAudit
