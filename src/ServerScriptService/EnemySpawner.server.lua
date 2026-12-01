--[[
	EnemySpawner

	Puts the world's creatures in it, at fixed SITES. The long note, and every
	number, is EnemyConfig.Spawning:

	    world seed -> a site in about one chunk in nine, and on cave floors
	         |
	    a player comes within populateChunks of it
	         |
	    filled the moment its chunk is drawn, or later where nobody can see it
	         |
	    put away when everyone is far and nobody is looking; remembered

	Structures add sites of their own (Landmarks.LandmarkGarrison): fixed
	posts with a named guard, some promoted to mini bosses. The same rules
	fill and empty them.

	Nothing here names a creature or a biome: each creature's `spawnBiomes`
	says where it lives, and when (EnemyConfig's WHEN): a site's roll is
	made among the creatures that may be out at this hour and in this
	weather (WorldClock, WeatherService), and its creatures are made as
	hard as the place (EnemyService.setTier, BiomeProgression.EnemyScale).

	WHY SITES. The old spawner rolled a pack near each player every few
	seconds, wherever the camera was not pointing, and took it away thirty
	seconds later. The same stretch was empty one minute and held three
	packs the next, cave rolls mostly landed in rock, and a pack you walked
	away from vanished while you watched it. A site is part of the place:
	evenly spread, the same creature on the same hill, filled as the terrain
	streams in, and only ever filled or emptied where no one can see it.

	DEBUG. Attributes on this script: Sites (filled now), Wild (their
	creatures), Waiting (sites in view, waiting for the camera to turn).
	Setting the attribute Reset (to anything) forgets every empty site's
	cooldown and memory.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Shared = ReplicatedStorage:WaitForChild("Shared")

-- Islands are home: nothing spawns there on its own. The enemy system itself
-- still runs, so a boss summoned or an enemy spawned by command still works.
if require(Shared:WaitForChild("PlaceConfig")).isIsland() then
	return
end

local TerrainShared = Shared:WaitForChild("Terrain")
local EnemyConfig = require(Shared:WaitForChild("Enemies"):WaitForChild("EnemyConfig"))
local TerrainConfig = require(TerrainShared:WaitForChild("TerrainConfig"))
local TerrainGrid = require(TerrainShared:WaitForChild("TerrainGrid"))
local BiomeMap = require(TerrainShared:WaitForChild("BiomeMap"))
local CaveMap = require(TerrainShared:WaitForChild("CaveMap"))
local CaveBiomeMap = require(TerrainShared:WaitForChild("CaveBiomeMap"))
local EnemyScale = require(Shared:WaitForChild("Combat"):WaitForChild("BiomeProgression")).EnemyScale
local Remotes = require(Shared:WaitForChild("Net"):WaitForChild("Remotes"))
local Profiler = require(Shared:WaitForChild("Debug"):WaitForChild("Profiler"))

local EnemyService = require(ServerScriptService:WaitForChild("EnemyService"))
local TerrainManager = require(ServerScriptService:WaitForChild("TerrainManager"))
local WorldClock = require(ServerScriptService:WaitForChild("WorldClock"))
local WeatherService = require(ServerScriptService:WaitForChild("WeatherService"))
local LandmarkGarrison = require(ServerScriptService:WaitForChild("Landmarks"):WaitForChild("LandmarkGarrison"))
local Landmarks = require(TerrainShared:WaitForChild("Landmarks"):WaitForChild("Landmarks"))

local DEBUG = false
local function log(...)
	if DEBUG then
		print("[EnemySpawner]", ...)
	end
end

local S = EnemyConfig.Spawning
local Definitions = EnemyConfig.Definitions
local STUD = TerrainConfig.StudSize
local CHUNK_STUDS = TerrainConfig.ChunkStuds
local chunkKey = TerrainGrid.chunkKey
local isChunkInBounds = TerrainGrid.isChunkInBounds

local PASS_SECONDS = 0.25
local RELEASE_EVERY = 4 -- fill passes between put-away passes
local PLAN_SECONDS = 8 -- a waiting site's chosen spot is trusted this long
local BLOCKED_SECONDS = 20 -- a site with no room for anything is asked again after this
local CACHE_LIMIT = 8000 -- layout entries kept before the caches are cleared
-- Server time one pass may spend filling sites. A pass that filled several
-- packs at once (a clone and a set-up per creature) measured up to 19 ms in
-- one frame; past this, the sites still to go wait for the next pass, in the
-- same order, a quarter of a second later.
local PASS_FILL_SECONDS = 0.004
local passStartedAt = 0

local function passSpent(): boolean
	return os.clock() - passStartedAt > PASS_FILL_SECONDS
end

-- Sites keep their whole pack out of the spawn clearing.
local SAFE_RADIUS = S.safeBlocks * STUD + S.packSpread
local COS_HIDDEN = math.cos(math.rad(S.hiddenAngle))
-- EnemyService.findStandingSpot's own room, for anything that fits in it.
local DEFAULT_CLEARANCE = Vector3.new(6, 8, 6)

--[[
	Where -> who lives there, from every creature's `spawnBiomes`: one
	habitant { name, rule, weight } per creature per place. `rule` is "Day",
	"Night", "Storm" or nil (any time); see EnemyConfig's WHEN. Sorted, so a
	site's roll names the same creature in every session.
]]
type Habitant = { name: string, rule: string?, weight: number }

local RULES = { Day = true, Night = true, Storm = true, Any = true }
local habitats: { [string]: { Habitant } } = {}

local function addHabitant(name: string, where: any, rule: any, weight: any)
	if type(where) ~= "string" or (rule ~= nil and not RULES[rule]) then
		warn(string.format("[EnemySpawner] %s: bad spawnBiomes entry %s = %s", name, tostring(where), tostring(rule)))
		return
	end
	local list = habitats[where]
	if not list then
		list = {}
		habitats[where] = list
	end
	table.insert(list, {
		name = name,
		rule = if rule == "Any" then nil else rule,
		weight = tonumber(weight) or Definitions[name].spawnWeight or 1,
	})
end

for name, def in pairs(Definitions) do
	if type(def.spawnBiomes) == "table" then
		for key, value in pairs(def.spawnBiomes) do
			if type(key) == "number" then
				addHabitant(name, value, def.spawnTime, nil)
			elseif type(value) == "table" then
				addHabitant(name, key, value.time or def.spawnTime, value.weight)
			else
				addHabitant(name, key, value, nil)
			end
		end
	end
end
for _, list in pairs(habitats) do
	table.sort(list, function(a, b)
		return a.name < b.name
	end)
end

--[[
	The hour and the sky, read once a pass. Night is EnemyConfig's
	nightStarts to dayStarts on the world clock; a storm is WeatherService's.
]]
local isNight = false
local isStorm = false

local function readConditions()
	local hour = WorldClock.minutes() / 60
	isNight = hour >= S.nightStarts or hour < S.dayStarts
	isStorm = WeatherService.isStorm()
end

-- Whether a habitant (or a site's state, which carries the same `rule`) may
-- be out now. Underground there is no hour and no sky.
local function inSeason(habitant, cave: boolean): boolean
	local rule = habitant.rule
	if rule == nil then
		return true
	elseif rule == "Storm" then
		return isStorm and not cave
	elseif cave then
		return true
	elseif rule == "Night" then
		return isNight
	end
	return not isNight
end

local function weightOf(habitant: Habitant, cave: boolean): number
	if isStorm and not cave then
		return habitant.weight * (Definitions[habitant.name].stormWeight or 1)
	end
	return habitant.weight
end

-- ---------------------------------------------------------------------------
-- The layout: pure functions of the seed, like the terrain
-- ---------------------------------------------------------------------------

local seed = nil

--[[
	A fixed number in [0, 1) for (a, b, salt) in this world. Random seeded
	exactly rather than multiply-and-xor, which overflows Luau's doubles long
	before it has finished mixing. Never in a per-block loop: a few hundred
	calls per chunk that comes into range, then cached.
]]
local function roll(a: number, b: number, salt: number): number
	return Random.new((a * 73856093 + b * 19349663 + salt * 83492791 + seed) % 4294967291):NextNumber()
end

local chunkRolls = {} -- chunk key -> its roll
local surfaceSites = {} -- chunk key -> site, or false
local caveSites = {} -- chunk key -> site, or false
local cached = 0

local function chunkRoll(cx: number, cz: number): number
	local key = chunkKey(cx, cz)
	local value = chunkRolls[key]
	if not value then
		value = roll(cx, cz, 1)
		chunkRolls[key] = value
		cached += 1
	end
	return value
end

--[[
	The chunk's surface site: there is one when its roll beats all eight
	neighbours'. About one chunk in nine, never two side by side, and nothing
	about it depends on which chunks happen to be loaded.
]]
local function surfaceSite(cx: number, cz: number)
	local key = chunkKey(cx, cz)
	local site = surfaceSites[key]
	if site ~= nil then
		return site
	end

	site = false
	local mine = chunkRoll(cx, cz)
	local best = true
	for dx = -1, 1 do
		for dz = -1, 1 do
			if (dx ~= 0 or dz ~= 0) and chunkRoll(cx + dx, cz + dz) >= mine then
				best = false
			end
		end
	end
	if best then
		site = { key = "s" .. key, cx = cx, cz = cz, cave = false, pick = roll(cx, cz, 2), size = roll(cx, cz, 3) }
	end

	surfaceSites[key] = site
	cached += 1
	return site
end

--[[
	The chunk's cave site: in `caveShare` of chunks, the cave floor CaveMap
	planned here (a node of a tunnel, room or cavern, seated on its carved
	floor) that its roll prefers, deep enough not to be an entrance.
]]
local function caveSite(cx: number, cz: number)
	local key = chunkKey(cx, cz)
	local site = caveSites[key]
	if site ~= nil then
		return site
	end
	if not CaveMap.isReady() then
		return false
	end

	site = false
	if roll(cx, cz, 20) < S.caveShare then
		local best, bestRoll = nil, -1
		for _, candidate in ipairs(CaveMap.getCandidatesInChunk(cx, cz)) do
			if candidate.floorSupported
				and candidate.clearance >= 3
				and candidate.depth >= S.caveDepth + S.caveSiteDepth
			then
				local value = roll(candidate.x, candidate.z, 21 + candidate.y)
				if value > bestRoll then
					best, bestRoll = candidate, value
				end
			end
		end
		if best then
			site = {
				key = "c" .. key,
				cx = cx,
				cz = cz,
				cave = true,
				bx = best.x,
				by = best.y,
				bz = best.z,
				pick = roll(cx, cz, 22),
				size = roll(cx, cz, 23),
			}
		end
	end

	caveSites[key] = site
	cached += 1
	return site
end

local function clearLayout()
	table.clear(chunkRolls)
	table.clear(surfaceSites)
	table.clear(caveSites)
	cached = 0
end

-- ---------------------------------------------------------------------------
-- What a site holds, and where it stands
-- ---------------------------------------------------------------------------

-- A creature's size at the most its spawn jitter can make it.
local sizes = {}
local function sizeOf(name: string): Vector3
	local size = sizes[name]
	if size then
		return size
	end

	size = Vector3.new(4, 4, 4)
	local folder = ReplicatedStorage:FindFirstChild(EnemyConfig.AssetsFolder)
	local template = folder and EnemyConfig.findAsset(folder, Definitions[name].asset)
	if template and template:IsA("Model") then
		size = template:GetExtentsSize()
	elseif template and template:IsA("BasePart") then
		size = template.Size
	end
	size *= 1 + (Definitions[name].sizeVariance or EnemyConfig.SizeVariance)

	sizes[name] = size
	return size
end

-- Studs a flyer waits above the ground: its hover height and a little more.
local function liftOf(def): number
	return if def.movement == "Fly" then (def.hoverHeight or 2) + S.flyerLift else 0
end

local function clearanceFor(name: string, scale: number?): Vector3
	local size = sizeOf(name) * (scale or 1)
	local wide = math.max(DEFAULT_CLEARANCE.X, math.max(size.X, size.Z) + 1)
	local tall = math.max(DEFAULT_CLEARANCE.Y, size.Y + 1 + liftOf(Definitions[name]))
	return Vector3.new(wide, tall, wide)
end

local function outsideClearing(x: number, z: number): boolean
	return x * x + z * z >= SAFE_RADIUS * SAFE_RADIUS
end

-- The `try`th fixed point in the site's chunk, if it is open ground (not
-- water, a tree, a cliff, or a cave mouth) with `clearance` of room.
local function surfaceSpot(site, clearance: Vector3, try: number): Vector3?
	local span = CHUNK_STUDS - 2 * S.edgeMargin
	local x = site.cx * CHUNK_STUDS + S.edgeMargin + roll(site.cx, site.cz, 30 + try) * span
	local z = site.cz * CHUNK_STUDS + S.edgeMargin + roll(site.cx, site.cz, 60 + try) * span
	if not outsideClearing(x, z) then
		return nil
	end
	-- A structure's ground is its garrison's.
	if Landmarks.blocksFootprint(math.floor(x / STUD), math.floor(z / STUD)) then
		return nil
	end

	local ok, height, _biome, _top, _under, _variant, waterTop =
		pcall(BiomeMap.sampleColumn, math.floor(x / STUD), math.floor(z / STUD))
	if not ok or type(height) ~= "number" then
		return nil
	end
	-- A sea, lake or river column, as generated: never stand a creature on
	-- its bed (findStandingSpot asks the loaded chunk too).
	if type(waterTop) == "number" and waterTop > height then
		return nil
	end

	local y = EnemyService.findStandingSpot(x, z, height * STUD, 4, clearance)
	if not y or height - math.floor(y / STUD) >= S.caveDepth then
		return nil
	end
	return Vector3.new(x, y, z)
end

-- The planned floor cell, else the nearest of its neighbours with room: a
-- cave floor is rarely flat, and a step beside the cell fills the room
-- check (measured: six cave sites in seven refused on the cell alone).
local CAVE_STEPS = {
	{ 0, 0 }, { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 },
	{ 1, 1 }, { -1, -1 }, { 1, -1 }, { -1, 1 },
	{ 2, 0 }, { -2, 0 }, { 0, 2 }, { 0, -2 },
}

local function caveSpot(site, clearance: Vector3): Vector3?
	for _, step in ipairs(CAVE_STEPS) do
		local x, z = (site.bx + step[1] + 0.5) * STUD, (site.bz + step[2] + 0.5) * STUD
		if outsideClearing(x, z) then
			local y = EnemyService.findStandingSpot(x, z, site.by * STUD, 2, clearance)
			if y then
				return Vector3.new(x, y, z)
			end
		end
	end
	return nil
end

local function findSpot(site, clearance: Vector3): Vector3?
	if site.cave then
		return caveSpot(site, clearance)
	end
	for try = 1, S.spotTries do
		local spot = surfaceSpot(site, clearance, try)
		if spot then
			return spot
		end
	end
	return nil
end

--[[
	Who lives where `spot` is, and the place's name for EnemyService.setTier:
	the cave biome's own, else any cave's; on the surface a landform's own,
	else the biome's. A cave biome with no creatures of its own lends out the
	Caves' but stays itself for how hard they are.
]]
local function habitatAt(site, spot: Vector3): ({ Habitant }?, string?)
	local bx, bz = math.floor(spot.X / STUD), math.floor(spot.Z / STUD)

	if site.cave then
		local ok, height = pcall(BiomeMap.sampleColumn, bx, bz)
		local zone = if ok and type(height) == "number"
			then CaveBiomeMap.biomeAtPoint(bx, math.floor(spot.Y / STUD), bz, height)
			else nil
		return (zone and habitats[zone]) or habitats.Caves, zone or "Caves"
	end

	-- The place first ("Beach": the shore's own, footed piranhas and crabs),
	-- then the landform, then the biome. How hard they are is the landform's
	-- when EnemyScale lists it (Lakeland), else the biome's: a landform's
	-- name alone ("Dunes", "Frost Peaks") used to tier them as Plains ones.
	local ok, biome, place, landform = pcall(BiomeMap.describe, bx, bz)
	if not ok or type(biome) ~= "string" then
		return nil, nil
	end
	local tier = if landform and EnemyScale[landform] then landform else biome
	if place and habitats[place] then
		return habitats[place], tier
	end
	if landform and habitats[landform] then
		return habitats[landform], tier
	end
	return habitats[biome], tier
end

--[[
	One of `list` that may be out now, by weight, at the fixed point `at` in
	[0, 1), leaving out `skip`. The same site names the same creature for
	the same hour and sky.
]]
local function pickFrom(list: { Habitant }, at: number, skip, cave: boolean): Habitant?
	local total = 0
	for _, habitant in ipairs(list) do
		if not skip[habitant.name] and inSeason(habitant, cave) then
			total += weightOf(habitant, cave)
		end
	end
	if total <= 0 then
		return nil
	end

	local left = at * total
	local last = nil
	for _, habitant in ipairs(list) do
		if not skip[habitant.name] and inSeason(habitant, cave) then
			last = habitant
			left -= weightOf(habitant, cave)
			if left <= 0 then
				return habitant
			end
		end
	end
	return last
end

-- The post, then outward round it, for a creature that does not fit on it.
local GUARD_STEPS = { { 0, 0 } }
for ring = 1, 4 do
	for dx = -ring, ring do
		for dz = -ring, ring do
			if math.max(math.abs(dx), math.abs(dz)) == ring then
				table.insert(GUARD_STEPS, { dx, dz })
			end
		end
	end
end

--[[
	A post's creature and where it stands: the one it wants, else the next
	of its list that has room there.
]]
local function guardPlan(site)
	local guard = site.guard
	local scale = if guard.rank then guard.rank.scale else 1
	for _, name in ipairs(guard.names) do
		local clearance = clearanceFor(name, scale)
		for _, step in ipairs(GUARD_STEPS) do
			local x, z = (guard.bx + step[1] + 0.5) * STUD, (guard.bz + step[2] + 0.5) * STUD
			local y = EnemyService.findStandingSpot(x, z, guard.by * STUD, 3, clearance)
			if y then
				return {
					name = name,
					spot = Vector3.new(x, y, z),
					clearance = clearance,
					where = guard.where,
					scale = scale,
					range = guard.ranges[name],
				}
			end
		end
	end
	return nil
end

--[[
	What this site holds and where it stands, or nil when nothing that lives
	here has room. A creature too big for every spot gives way to the next
	pick that fits: a Kraken's site in a narrow cove holds crabs.
]]
local function planFor(site)
	if site.guard then
		return guardPlan(site)
	end
	local skip = {}
	for _ = 1, 4 do
		local spot = findSpot(site, DEFAULT_CLEARANCE)
		local list, where = nil, nil
		if spot then
			list, where = habitatAt(site, spot)
		end
		local habitant = list and pickFrom(list, site.pick, skip, site.cave)
		if not habitant then
			return nil
		end

		local name = habitant.name
		local clearance = clearanceFor(name)
		if clearance ~= DEFAULT_CLEARANCE then
			spot = findSpot(site, clearance)
		end
		if spot then
			return {
				name = name,
				rule = habitant.rule,
				spot = spot,
				clearance = clearance,
				where = where,
				list = list,
				skip = skip,
			}
		end
		skip[name] = true
	end
	return nil
end

local function packCount(def, at: number): number
	local range = def.packSize
	local low = if range then range.Min else S.groupMin
	local high = if range then range.Max else S.groupMax
	return math.min(high, low + math.floor(at * (high - low + 1)))
end

-- ---------------------------------------------------------------------------
-- Who could see what
-- ---------------------------------------------------------------------------

--[[
	Where each player's CAMERA is pointing, as their client last said
	(StarterPlayerScripts.CameraFacing): standing still and swinging the
	camera round does not turn the body, so the body's facing is only the
	fallback when a client has not reported lately.
]]
local CameraFacing = Remotes.ensure("CameraFacing", "UnreliableRemoteEvent")
local cameraLook = setmetatable({}, { __mode = "k" })
local CAMERA_LOOK_FRESH = 3 -- seconds a report is trusted for

CameraFacing.OnServerEvent:Connect(function(player, look, offset)
	-- Only ever used to hide spawns from this player, so a lie gains nothing;
	-- checked anyway so a bad value cannot break the maths below.
	if typeof(look) == "Vector3" and look == look and look.Magnitude > 0.5 and look.Magnitude < 1.5 then
		-- Where the camera sits from the character: a third-person camera
		-- sees over ridges the head does not (measured: wasps appearing in
		-- view behind a rise the head's line of sight grazed).
		local valid = typeof(offset) == "Vector3" and offset == offset and offset.Magnitude < 80
		cameraLook[player] = { look = look.Unit, offset = if valid then offset else nil, at = os.clock() }
	end
end)

-- The camera's look and its offset from the character, or the body's facing
-- and nil when the client has not reported lately.
local function viewDirection(player: Player, root: BasePart): (Vector3, Vector3?)
	local reported = cameraLook[player]
	if reported and os.clock() - reported.at < CAMERA_LOOK_FRESH then
		return reported.look, reported.offset
	end
	return root.CFrame.LookVector, nil
end

-- Each player's last view, so somebody between lives still counts as being
-- there: dying must not empty the land round you.
local lastView = setmetatable({}, { __mode = "k" })

local function gatherViewers()
	local list = {}
	for _, player in ipairs(Players:GetPlayers()) do
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		local view = nil

		if root then
			local position = root.Position
			local look, cameraOffset = viewDirection(player, root)
			local flat = Vector3.new(look.X, 0, look.Z)
			local depth = player:GetAttribute("Depth")
			view = {
				position = position,
				eye = position + Vector3.new(0, 2, 0),
				camera = if cameraOffset then position + cameraOffset else nil,
				look = if flat.Magnitude > 1e-3 then flat.Unit else Vector3.new(0, 0, -1),
				cx = math.floor(position.X / CHUNK_STUDS),
				cz = math.floor(position.Z / CHUNK_STUDS),
				depth = if type(depth) == "number" then depth else 0,
				alive = humanoid ~= nil and humanoid.Health > 0,
			}
			lastView[player] = view
		else
			view = lastView[player]
			if view then
				view.alive = false
			end
		end

		if view then
			table.insert(list, view)
		end
	end
	return list
end

local sightRay = RaycastParams.new()
sightRay.FilterType = Enum.RaycastFilterType.Include
sightRay.IgnoreWater = true
local sightRoot = nil

local function clearLine(from: Vector3, offset: Vector3): boolean
	local terrain = workspace:FindFirstChild("GeneratedTerrain")
	if not terrain then
		return true
	end
	if terrain ~= sightRoot then
		sightRoot = terrain
		sightRay.FilterDescendantsInstances = { terrain }
	end
	return workspace:Raycast(from, offset, sightRay) == nil
end

--[[
	Whether `view` could see something `tall` studs high standing at `point`.

	On the surface: inside the camera's cone, and either near (hiddenWithin -
	nobody wants a pack turning up a few steps ahead, wall or no wall) or in
	plain line of sight. Behind you or round a hill does not count. Under the
	ground sight lines are short and turning round is all it takes, so there
	any direction counts and only rock hides. Nearer than nearAlways is seen
	whatever the camera does: it is right next to you.

	Lines go to the creature's TOP, from the head and from the camera: a
	head over a ridge is a head you can see.
]]
local function clearToEither(view, target: Vector3): boolean
	return clearLine(view.eye, target - view.eye)
		or (view.camera ~= nil and clearLine(view.camera, target - view.camera))
end

local function sees(view, point: Vector3, tall: number, cave: boolean): boolean
	local target = point + Vector3.new(0, tall, 0)
	local offset = target - view.eye
	local distance = offset.Magnitude
	if distance < S.nearAlways then
		return true
	end

	if cave or view.depth >= S.caveDepth then
		return distance < S.caveSightRange and clearToEither(view, target)
	end

	local flat = Vector3.new(offset.X, 0, offset.Z)
	if flat.Magnitude < 1e-3 or flat.Unit:Dot(view.look) < COS_HIDDEN then
		return false
	end
	return distance < S.hiddenWithin or clearToEither(view, target)
end

local function anyoneSees(views, point: Vector3, tall: number, cave: boolean): boolean
	for _, view in ipairs(views) do
		if sees(view, point, tall, cave) then
			return true
		end
	end
	return false
end

--[[
	Whether something may appear at `point` now. In a chunk that has only
	just been drawn nobody was looking at it, so only distance matters: a
	teleport or a join builds the chunk you land in too, and its site must
	not fill on top of you (`freshNear`).
]]
local function mayAppear(views, point: Vector3, tall: number, cave: boolean, fresh: boolean): boolean
	if not fresh then
		return not anyoneSees(views, point, tall, cave)
	end
	for _, view in ipairs(views) do
		if (point - view.position).Magnitude < S.freshNear then
			return false
		end
	end
	return true
end

local function chunkShownAt(cx: number, cz: number): number?
	-- Out of the world the key packing would name some other chunk.
	if not isChunkInBounds(cx, cz) then
		return nil
	end
	local chunk = TerrainManager:GetChunk(cx, cz)
	return chunk and chunk.shownAt
end

-- ---------------------------------------------------------------------------
-- Filling and putting away
-- ---------------------------------------------------------------------------

--[[
	site key -> what has happened there. Only for sites that hold something or
	remember something; a site nobody has been near has no state at all.

	  members        model -> true, the creatures it put out
	  count          how many of them are still about
	  putAway, lost  this round's tally: put away by us, gone otherwise
	  remaining      a thinned pack's size, until rememberUntil
	  cooldownUntil  killed: empty until then
	  plan           { name, spot, clearance } chosen while waiting, at planAt
	  blockedUntil   no room for anything here; asked again then
]]
local states = {}
local waiting = 0

local function stateOf(site)
	local state = states[site.key]
	if not state then
		state = { site = site, members = {}, count = 0, putAway = 0, lost = 0 }
		states[site.key] = state
	end
	return state
end

local random = Random.new()

--[[
	Fills a site now if it should be and can be. Returns whether it searched
	for a spot (the expensive part, which the caller rations).
]]
local function tryFill(site, views, fresh: boolean, now: number): boolean
	local state = states[site.key]
	if state and (state.count > 0
		or (state.cooldownUntil and now < state.cooldownUntil)
		or (state.blockedUntil and now < state.blockedUntil))
	then
		return false
	end
	state = state or stateOf(site)

	local searched = false
	if not state.plan or now - state.planAt > PLAN_SECONDS then
		searched = true
		state.plan = planFor(site)
		state.planAt = now
		if not state.plan then
			state.blockedUntil = now + BLOCKED_SECONDS
			return true
		end
	end

	local plan = state.plan
	local def = Definitions[plan.name]
	local lift = Vector3.new(0, liftOf(def), 0)
	local tall = sizeOf(plan.name).Y * (plan.scale or 1)

	-- Already on somebody's screen (or, in a new chunk, right beside them):
	-- wait for them to look away or move off.
	if not mayAppear(views, plan.spot + lift, tall, site.cave, fresh) then
		waiting += 1
		return searched
	end

	-- A thinned pack stays thinned, unless the hour has brought another kind.
	local count = if state.remaining and state.remainingName == plan.name
		then state.remaining
		elseif plan.range then plan.range[1] + math.floor(site.size * (plan.range[2] - plan.range[1] + 1))
		else packCount(def, site.size)
	if plan.range then
		count = math.min(count, plan.range[2])
	end
	for index = 1, count do
		local at = if index == 1 then plan.spot else nil
		-- The rest scatter round the first, each on ground of its own, and
		-- out of sight too unless the chunk is new.
		-- A post is hemmed in by walls, so its pack looks harder for room.
		local tries = if index == 1 then 0 elseif site.guard then 12 else 4
		for _ = 1, tries do
			local x = plan.spot.X + random:NextNumber(-1, 1) * S.packSpread
			local z = plan.spot.Z + random:NextNumber(-1, 1) * S.packSpread
			local y = EnemyService.findStandingSpot(x, z, plan.spot.Y, 3, plan.clearance)
			if y then
				local here = Vector3.new(x, y, z)
				if mayAppear(views, here + lift, tall, site.cave, fresh) then
					at = here
					break
				end
			end
		end

		local model = at and EnemyService.spawn(plan.name, at + lift, true, plan.scale)
		if model then
			EnemyService.setTier(model, plan.where)
			if site.guard and site.guard.rank then
				EnemyService.promote(model, site.guard.rank, site.guard.title)
			end
			state.members[model] = true
			state.count += 1
		end
	end

	-- A pack may bring others along (EnemyConfig `escort`: a goblin pack its
	-- bomber and sometimes its ogre). Not at a post: a garrison is its own list.
	if def.escort and not site.guard and state.count > 0 then
		for _, escort in ipairs(def.escort) do
			local other = Definitions[escort.name]
			for _ = 1, (if other and random:NextNumber() < (escort.chance or 1) then (escort.count or 1) else 0) do
				for _ = 1, 6 do
					local x = plan.spot.X + random:NextNumber(-1, 1) * S.packSpread
					local z = plan.spot.Z + random:NextNumber(-1, 1) * S.packSpread
					local y = EnemyService.findStandingSpot(x, z, plan.spot.Y, 3, clearanceFor(escort.name))
					local lifted = y and Vector3.new(x, y, z) + Vector3.new(0, liftOf(other), 0)
					if lifted and mayAppear(views, lifted, sizeOf(escort.name).Y, site.cave, fresh) then
						local model = EnemyService.spawn(escort.name, lifted, true)
						if model then
							EnemyService.setTier(model, plan.where)
							state.members[model] = true
							state.count += 1
						end
						break
					end
				end
			end
		end
	end

	if state.count > 0 then
		log(string.format("%d %s at %.0f,%.0f,%.0f%s", state.count, plan.name, plan.spot.X, plan.spot.Y, plan.spot.Z,
			if fresh then " (new chunk)" else ""))
		-- What it holds, for the out-of-season check in releasePass.
		state.name, state.rule, state.list, state.skip = plan.name, plan.rule, plan.list, plan.skip
		state.remaining, state.remainingName, state.rememberUntil, state.plan = nil, nil, nil, nil
	end
	return true
end

local function crowdAround(position: Vector3): number
	local count = 0
	EnemyService.forEachNear(position, S.countRadius, function()
		count += 1
	end)
	return count
end

local function fillPass(views, now: number)
	local budget = S.perPass

	for _, view in ipairs(views) do
		if view.alive and crowdAround(view.position) < S.perPlayerCap then
			local surface = view.depth * STUD <= S.surfaceBand
			local reach = S.populateChunks
			for dx = -reach, reach do
				for dz = -reach, reach do
					if budget <= 0 or passSpent() then
						return
					end

					local cx, cz = view.cx + dx, view.cz + dz
					local shownAt = chunkShownAt(cx, cz)
					if shownAt then
						local fresh = now - shownAt <= S.freshSeconds

						local site = if surface then surfaceSite(cx, cz) else nil
						if site and tryFill(site, views, fresh, now) then
							budget -= 1
						end

						if math.abs(dx) <= S.cavePopulateChunks and math.abs(dz) <= S.cavePopulateChunks then
							site = caveSite(cx, cz)
							if site
								and math.abs(site.by * STUD - view.position.Y) <= S.caveBand
								and tryFill(site, views, fresh, now)
							then
								budget -= 1
							end
						end
					end
				end
			end
		end
	end
end

--[[
	When the ground a post's pack spreads over was last drawn, or nil while
	any of it has not been: a guard never stands on a wall still to come.
]]
local function postShownAt(guard): number?
	local x, z = (guard.bx + 0.5) * STUD, (guard.bz + 0.5) * STUD
	local spread, latest = S.packSpread, 0
	for dx = -1, 1 do
		for dz = -1, 1 do
			local cx = math.floor((x + dx * spread) / CHUNK_STUDS)
			local cz = math.floor((z + dz * spread) / CHUNK_STUDS)
			local shownAt = chunkShownAt(cx, cz)
			if not shownAt then
				return nil
			end
			latest = math.max(latest, shownAt)
		end
	end
	return latest
end

--[[
	The structures' posts. Their own budget and reach, and no crowd cap: a
	garrison is meant to be more than the land would hold.
]]
local function guardPass(views, now: number)
	local budget = S.guardPerPass
	local reach = S.guardChunks * TerrainConfig.ChunkSize
	local asked = {}

	for _, view in ipairs(views) do
		if view.alive then
			local bx, bz = math.floor(view.position.X / STUD), math.floor(view.position.Z / STUD)
			for _, site in ipairs(LandmarkGarrison.near(bx, bz, reach)) do
				if budget <= 0 or passSpent() then
					return
				end
				local guard = site.guard
				-- An underground post (a cave structure's) fills only for
				-- players near its own depth, not for one walking overhead.
				local band = if site.cave then S.caveBand else S.guardBand
				if not asked[site.key] and math.abs(guard.by * STUD - view.position.Y) <= band then
					asked[site.key] = true
					local shownAt = postShownAt(guard)
					if shownAt and tryFill(site, views, now - shownAt <= S.freshSeconds, now) then
						budget -= 1
					end
				end
			end
		end
	end
end

-- Whether any player is within a site's release distance of `position`.
local function anyoneNear(views, position: Vector3, cave: boolean, guarding: boolean?): boolean
	local cx, cz = math.floor(position.X / CHUNK_STUDS), math.floor(position.Z / CHUNK_STUDS)
	-- A guard keeps its own reach underground too: it fills from guardChunks
	-- away, and must not be put away again inside that.
	local reach = if guarding then S.guardReleaseChunks elseif cave then S.caveReleaseChunks else S.releaseChunks
	local band = 1.5 * (if cave then S.caveBand elseif guarding then S.guardBand else S.surfaceBand)
	for _, view in ipairs(views) do
		if math.max(math.abs(view.cx - cx), math.abs(view.cz - cz)) <= reach
			and math.abs(view.position.Y - position.Y) <= band
		then
			return true
		end
	end
	return false
end

--[[
	Whether a surface site's creatures should make way: their time is over
	(a night creature at dawn, a storm's after it), or the site's roll now
	names a creature of this hour or this sky. A roll that only moved to
	another any-hour creature leaves the site alone, so nothing churns.
]]
local function outOfSeason(state): boolean
	if state.site.cave or not state.name or not state.list then
		return false
	end
	if not inSeason(state, false) then
		return true
	end
	local pick = pickFrom(state.list, state.site.pick, state.skip or {}, false)
	return pick ~= nil and pick.name ~= state.name and pick.rule ~= nil
end

-- Not busy with anybody: CreatureBrain's Awareness is "calm" or "return"
-- (heading home), or unset for a creature without a brain.
local function calm(model): boolean
	local awareness = model:GetAttribute("Awareness")
	return awareness == nil or awareness == "calm" or awareness == "return"
end

local function releasePass(views, now: number)
	local filled, wild = 0, 0

	for key, state in pairs(states) do
		local cave = state.site.cave
		local leaving = state.count > 0 and outOfSeason(state)

		for model in pairs(state.members) do
			if not EnemyService.isAlive(model) then
				-- Killed (or taken by something else): gone for good.
				state.members[model] = nil
				state.count -= 1
				state.lost += 1
			elseif leaving then
				-- Its time is over: away as soon as nobody is looking, unless
				-- it is busy with somebody. Not remembered: the site fills
				-- with the new hour's pick.
				if calm(model) and not anyoneSees(views, model:GetPivot().Position, 4, cave) then
					EnemyService.despawn(model, "out of season")
					state.members[model] = nil
					state.count -= 1
				end
			else
				local position = model:GetPivot().Position
				if not anyoneNear(views, position, cave, state.site.guard ~= nil) then
					local cx = math.floor(position.X / CHUNK_STUDS)
					local cz = math.floor(position.Z / CHUNK_STUDS)
					-- With its chunk, or when nobody is looking.
					if not chunkShownAt(cx, cz) or not anyoneSees(views, position, 4, cave) then
						EnemyService.despawn(model, "put away")
						state.members[model] = nil
						state.count -= 1
						state.putAway += 1
					end
				end
			end
		end

		if state.count > 0 then
			filled += 1
			wild += state.count
		else
			if state.putAway > 0 then
				state.remaining = state.putAway
				state.remainingName = state.name
				state.rememberUntil = now + S.rememberSeconds
			elseif state.lost > 0 then
				state.remaining, state.rememberUntil = nil, nil
				state.cooldownUntil = now + (if state.site.guard then state.site.guard.respawn else S.respawnSeconds)
				log("cleared", key)
			end
			state.putAway, state.lost = 0, 0

			local holding = (state.cooldownUntil and now < state.cooldownUntil)
				or (state.rememberUntil and now < state.rememberUntil)
				or (state.blockedUntil and now < state.blockedUntil)
				or (state.plan and now - state.planAt <= PLAN_SECONDS)
			if not holding then
				states[key] = nil
			end
		end
	end

	script:SetAttribute("Sites", filled)
	script:SetAttribute("Wild", wild)
	script:SetAttribute("Waiting", waiting)
	script:SetAttribute("Night", isNight)
	script:SetAttribute("Storm", isStorm)
end

-- A new world (/seed) is a new layout: everything out there goes with it.
local function newWorld(newSeed: number)
	for _, state in pairs(states) do
		for model in pairs(state.members) do
			EnemyService.despawn(model, "new world")
		end
	end
	table.clear(states)
	clearLayout()
	seed = newSeed
end

script:GetAttributeChangedSignal("Reset"):Connect(function()
	for key, state in pairs(states) do
		if state.count == 0 then
			states[key] = nil
		end
	end
end)

task.spawn(function()
	local passes = 0
	while true do
		task.wait(PASS_SECONDS)

		-- Isolated: one bad pass must not stop the loop, and this runs forever.
		Profiler.enter("Enemy.spawner")
		local ok, err = pcall(function()
			local current = TerrainManager:GetSeed()
			if type(current) ~= "number" then
				return
			end
			if current ~= seed then
				newWorld(current)
			end
			if cached > CACHE_LIMIT then
				clearLayout()
			end

			local now = os.clock()
			passStartedAt = now
			readConditions()
			local views = gatherViewers()
			waiting = 0
			guardPass(views, now)
			fillPass(views, now)

			passes += 1
			if passes % RELEASE_EVERY == 0 then
				releasePass(views, now)
			end
		end)
		Profiler.leave("Enemy.spawner")
		if not ok then
			warn("[EnemySpawner] pass failed:", err)
		end
	end
end)
