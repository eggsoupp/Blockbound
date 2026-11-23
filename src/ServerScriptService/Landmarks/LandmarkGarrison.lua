--[[
	LandmarkGarrison

	Who guards the structures: turns each layout's posts into spawn sites for
	EnemySpawner, which fills, puts away and remembers them like any other
	site. Nothing here spawns or moves a creature.

	  LandmarkGarrison.near(blockX, blockZ, reach) -> guard sites

	A guard site is a spawner site with `guard`:

	  bx, by, bz   the post (by = the first open block)
	  names        who may stand there, the wanted one first; the others are
	               for when it has no room (the wide one gives way)
	  ranges       name -> { min, max } to a pack
	  rank         LandmarkConfig.Ranks entry of a promoted creature, or nil
	  title        its name plate's format for a promoted creature
	  where        the biome, for EnemyService.setTier
	  respawn      seconds it stays empty once killed

	Guards keep no hours and mind no weather: they live there.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local TerrainShared = Shared:WaitForChild("Terrain")
local TerrainConfig = require(TerrainShared:WaitForChild("TerrainConfig"))
local EnemyConfig = require(Shared:WaitForChild("Enemies"):WaitForChild("EnemyConfig"))
local LandmarkFolder = TerrainShared:WaitForChild("Landmarks")
local Landmarks = require(LandmarkFolder:WaitForChild("Landmarks"))
local LandmarkConfig = require(LandmarkFolder:WaitForChild("LandmarkConfig"))

local LandmarkGarrison = {}

local CHUNK_SIZE = TerrainConfig.ChunkSize
local RANKS = LandmarkConfig.Ranks
local ONE = { 1, 1 }

local function known(name, where)
	if EnemyConfig.Definitions[name] then
		return true
	end
	warn(string.format("[LandmarkGarrison] %s: no enemy called '%s'; left out", where, tostring(name)))
	return false
end

-- kind id -> its garrison, checked against EnemyConfig once.
local rosters = {}
for _, kind in ipairs(LandmarkConfig.Kinds) do
	local garrison = kind.garrison or {}
	local roster = { squad = {}, boss = {}, total = 0 }
	for _, row in ipairs(garrison.squad or {}) do
		if known(row[1], kind.id) then
			table.insert(roster.squad, { name = row[1], weight = row[2], range = { row[3], row[4] } })
			roster.total += row[2]
		end
	end
	for _, name in ipairs(garrison.boss or {}) do
		if known(name, kind.id) then
			table.insert(roster.boss, name)
		end
	end
	rosters[kind.id] = roster
end

-- `list`, starting from the one `at` (0..1) picks.
local function rotated(list, at)
	local out = {}
	local first = math.min(#list - 1, math.floor(at * #list))
	for i = 0, #list - 1 do
		table.insert(out, list[(first + i) % #list + 1])
	end
	return out
end

-- Who may fill a post: names in order of preference, and each one's pack.
-- `taken` holds who this structure's other posts already asked for: three
-- posts of the same spider was the whole garrison, now and then.
local function squadFor(roster, at, taken)
	local first = 1
	local left = at * roster.total
	for index, row in ipairs(roster.squad) do
		left -= row.weight
		if left <= 0 then
			first = index
			break
		end
	end
	for step = 0, #roster.squad - 1 do
		local index = (first - 1 + step) % #roster.squad + 1
		if not taken[roster.squad[index].name] then
			first = index
			taken[roster.squad[index].name] = true
			break
		end
	end
	local names, ranges = {}, {}
	for i = 0, #roster.squad - 1 do
		local row = roster.squad[(first - 1 + i) % #roster.squad + 1]
		table.insert(names, row.name)
		ranges[row.name] = row.range
	end
	return names, ranges
end

local function guardFor(site, post, taken)
	local kind = site.kind
	local roster = rosters[kind.id]
	local names, ranges, rank, title

	if post.role == "Squad" then
		names, ranges = squadFor(roster, post.pick, taken)
	else
		names = rotated(roster.boss, post.pick)
		ranges = {}
		for _, name in ipairs(names) do
			ranges[name] = ONE
		end
		rank = RANKS.Boss
		title = string.format(rank.title, "%s", kind.lord or kind.name)
	end
	if #names == 0 then
		return nil
	end

	return {
		key = "g" .. post.id,
		cx = post.x // CHUNK_SIZE,
		cz = post.z // CHUNK_SIZE,
		-- Underground guards follow the cave sites' sight rules.
		cave = site.cave == true,
		pick = post.pick,
		size = post.size,
		guard = {
			bx = post.x,
			by = post.y,
			bz = post.z,
			names = names,
			ranges = ranges,
			rank = rank,
			title = title,
			-- A cave kind's biome is its cave area ("Caves" or a cave biome).
			where = kind.biome,
			respawn = if rank then rank.respawnSeconds else LandmarkConfig.GuardRespawnSeconds,
		},
	}
end

-- A structure's guard sites, made once. A new world's sites are new tables,
-- so this empties itself with the old one.
local bySite = setmetatable({}, { __mode = "k" })

local function guardsOf(site)
	local guards = bySite[site]
	if guards then
		return guards
	end
	guards = {}
	local taken = {}
	for _, post in ipairs(Landmarks.spotsOf(site).posts) do
		local guard = guardFor(site, post, taken)
		if guard then
			-- The promoted first: if the world is at its enemy cap, the mini
			-- boss is the one worth the room.
			if guard.guard.rank then
				table.insert(guards, 1, guard)
			else
				table.insert(guards, guard)
			end
		end
	end
	bySite[site] = guards
	return guards
end

-- Every guard site posted within `reach` blocks, square.
function LandmarkGarrison.near(blockX: number, blockZ: number, reach: number)
	local out = {}
	for _, site in ipairs(Landmarks.knownSitesNear(blockX, blockZ, reach)) do
		for _, entry in ipairs(guardsOf(site)) do
			local guard = entry.guard
			if math.abs(guard.bx - blockX) <= reach and math.abs(guard.bz - blockZ) <= reach then
				table.insert(out, entry)
			end
		end
	end
	return out
end

return LandmarkGarrison
