--[[
	WorldChests

	The chests in the open world's structures. Walk up to one and it opens by
	itself: your items jump out onto the floor round it, and you pick them up.
	Not while a hostile creature is alive near it (GUARDED, below): the
	structure's guards are beaten first.

	PER PLAYER, ONCE PER WORLD
	Each player opens each chest once for as long as this world exists (a
	world lasts as long as its server; /seed starts a new one). The drops are
	GroundDrops' private kind, so nobody else is told of them, let alone able
	to take them. The chest looks shut to everyone who has not opened it.

	THE SERVER OWNS ALL OF IT
	A client sends only "sync", and is told only which chests it has opened.
	Opening is this script measuring its own copy of each character against
	its own chests, with nothing solid in between.

	A CHEST IS NOT A BLOCK
	The ground round it is the player's to dig and build: mine under a chest
	and it drops to what is below; bury it and it climbs out on top. Its own
	cell is marked occupied, so blocks are placed beside it, not inside it.

	A chest comes and goes with its chunk. Islands have none.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
if require(Shared:WaitForChild("PlaceConfig")).isIsland() then
	return
end

local TerrainShared = Shared:WaitForChild("Terrain")
local TerrainConfig = require(TerrainShared:WaitForChild("TerrainConfig"))
local Landmarks = require(TerrainShared:WaitForChild("Landmarks"):WaitForChild("Landmarks"))
local DropConfig = require(Shared:WaitForChild("Inventory"):WaitForChild("DropConfig"))
local Remotes = require(Shared:WaitForChild("Net"):WaitForChild("Remotes"))
local Profiler = require(Shared:WaitForChild("Debug"):WaitForChild("Profiler"))

local TerrainManager = require(ServerScriptService:WaitForChild("TerrainManager"))
local GroundDrops = require(ServerScriptService:WaitForChild("GroundDrops"))
local InventoryService = require(ServerScriptService:WaitForChild("InventoryService"))
local EnemyService = require(ServerScriptService:WaitForChild("EnemyService"))
local EnemyConfig = require(Shared:WaitForChild("Enemies"):WaitForChild("EnemyConfig"))
local Modules = ServerScriptService:WaitForChild("Landmarks")
local ChestLoot = require(Modules:WaitForChild("ChestLoot"))
local ChestModels = require(Modules:WaitForChild("ChestModels"))

--[[
	Server -> client: ("opened", chestId) | ("snapshot", { chestId, ... })
	Client -> server: ("sync") and nothing else.
]]
local ChestEvent = Remotes.ensure("WorldChests", "RemoteEvent")

local STUD = TerrainConfig.StudSize
local CHUNK_SIZE = TerrainConfig.ChunkSize
local CHEST = DropConfig.Chest
local TRIGGER_SQUARED = CHEST.TriggerRadius * CHEST.TriggerRadius

local STEP_SECONDS = 0.15
local HOUSEKEEP_EVERY = 3 -- steps
local FIND_BLOCKS = (TerrainConfig.MaxViewDistanceChunks + 1) * CHUNK_SIZE
local MAX_SETTLE = 64 -- blocks
local SYNC_COOLDOWN = 2
local OCCUPIED = "A chest is in the way"

local folder = Instance.new("Folder")
folder.Name = "WorldChests"
folder.Parent = workspace

local chests = {} -- id -> { id, x, y, z, home, turn, tier, biome, model }
local opened = {} -- user id -> { chest id -> true }
local lastSync = {}
local worldSeed = nil
local random = Random.new()

local lineRay = RaycastParams.new()
lineRay.FilterType = Enum.RaycastFilterType.Include
lineRay.IgnoreWater = true
-- Weeds and candles in front of a chest do not hide it.
lineRay.RespectCanCollide = true

local function solid(x, y, z)
	return TerrainManager:IsObstacleAt(x, y, z)
end

local function footOf(chest): Vector3
	return Vector3.new((chest.x + 0.5) * STUD, chest.y * STUD, (chest.z + 0.5) * STUD)
end

local function pivotOf(chest): CFrame
	return CFrame.new(footOf(chest)) * CFrame.Angles(0, chest.turn * math.pi / 2, 0)
end

local function chunkShown(x, z): boolean
	local chunk = TerrainManager:GetChunk(x // CHUNK_SIZE, z // CHUNK_SIZE)
	return chunk ~= nil and chunk.shownAt ~= nil
end

local function removeChest(chest)
	chests[chest.id] = nil
	TerrainManager:SetOccupied(chest.x, chest.y, chest.z, nil)
	chest.model:Destroy()
end

-- Down onto whatever is under it, or up out of whatever is in it.
local function settledY(chest): number
	local x, y, z = chest.x, chest.y, chest.z
	if solid(x, y, z) then
		local top = y + MAX_SETTLE
		while y < top and solid(x, y, z) do
			y += 1
		end
	else
		local bottom = math.max(TerrainConfig.WorldFloorY, y - MAX_SETTLE)
		while y > bottom and not solid(x, y - 1, z) do
			y -= 1
		end
	end
	return y
end

local function settle(chest)
	local y = settledY(chest)
	if y == chest.y then
		return
	end
	TerrainManager:SetOccupied(chest.x, chest.y, chest.z, nil)
	chest.y = y
	TerrainManager:SetOccupied(chest.x, y, chest.z, OCCUPIED)
	chest.model:PivotTo(pivotOf(chest))
end

local function addChest(spec, biome)
	local chest = {
		id = spec.id,
		x = spec.x,
		y = spec.y,
		z = spec.z,
		turn = spec.turn,
		tier = spec.tier,
		biome = biome,
	}
	chest.y = settledY(chest)
	chest.model = ChestModels.build(chest.id, biome, chest.tier)
	chest.model:PivotTo(pivotOf(chest))
	chest.model.Parent = folder
	chests[chest.id] = chest
	TerrainManager:SetOccupied(chest.x, chest.y, chest.z, OCCUPIED)
end

local function newWorld(seed)
	worldSeed = seed
	for _, chest in pairs(chests) do
		removeChest(chest)
	end
	table.clear(opened)
	ChestEvent:FireAllClients("snapshot", {})
end

local function housekeep()
	for _, chest in pairs(chests) do
		if chunkShown(chest.x, chest.z) then
			settle(chest)
		else
			removeChest(chest)
		end
	end

	local looked = {}
	for _, player in ipairs(Players:GetPlayers()) do
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		if root then
			local x, z = math.floor(root.Position.X / STUD), math.floor(root.Position.Z / STUD)
			for _, site in ipairs(Landmarks.knownSitesNear(x, z, FIND_BLOCKS)) do
				if not looked[site] then
					looked[site] = true
					for _, spec in ipairs(Landmarks.spotsOf(site).chests) do
						if not chests[spec.id] and chunkShown(spec.x, spec.z) then
							-- Underground sites name their own table (CaveSites).
							addChest(spec, site.loot or site.kind.biome)
						end
					end
				end
			end
		end
	end
end

-- ---------------------------------------------------------------------------
-- Opening
-- ---------------------------------------------------------------------------

-- The chest's front, its two sides, its back.
local TURN_STEPS = { [0] = { 0, 1 }, { 1, 0 }, { 0, -1 }, { -1, 0 } }
local TURN_ORDER = { 0, 1, 3, 2 }

--[[
	Cells items may land in: open, with a floor within two blocks, and
	reached from the chest through open cells, so nothing lands the other
	side of a wall. Front first.
]]
local function landingCells(chest)
	local found = {}
	local seen = { [chest.x .. ":" .. chest.z] = true }
	local frontier = { { chest.x, chest.z, chest.y } }

	for _ = 1, 2 do
		local nextFrontier = {}
		for _, from in ipairs(frontier) do
			for _, turn in ipairs(TURN_ORDER) do
				local step = TURN_STEPS[(chest.turn + turn) % 4]
				local x, z, y = from[1] + step[1], from[2] + step[2], from[3]
				local key = x .. ":" .. z
				if not seen[key] and not solid(x, y, z) then
					seen[key] = true
					if solid(x, y - 1, z) or solid(x, y - 2, z) or solid(x, y - 3, z) then
						table.insert(found, { x = x, y = y, z = z })
						table.insert(nextFrontier, { x, z, y })
					end
				end
			end
		end
		frontier = nextFrontier
	end

	if #found == 0 then
		-- Walled in on every side: in its own cell.
		found[1] = { x = chest.x, y = chest.y, z = chest.z }
	end
	return found
end

local function open(chest, player)
	local mine = opened[player.UserId]
	if not mine then
		mine = {}
		opened[player.UserId] = mine
	end
	-- Before anything spawns, so no second step can pay it twice.
	mine[chest.id] = true
	ChestEvent:FireClient(player, "opened", chest.id)

	local loot = ChestLoot.roll(chest.biome, chest.tier, random)
	local cells = landingCells(chest)
	local mouth = footOf(chest) + Vector3.new(0, 2.2, 0)

	for index, entry in ipairs(loot) do
		local cell = cells[(index - 1) % #cells + 1]
		GroundDrops.spawn(
			entry.item,
			entry.amount,
			Vector3.new((cell.x + 0.5) * STUD, (cell.y + 0.5) * STUD, (cell.z + 0.5) * STUD),
			player,
			true,
			{
				from = mouth,
				delay = CHEST.LidSeconds + (index - 1) * CHEST.StaggerSeconds,
				seconds = CHEST.FlightSeconds,
				reach = CHEST.PickupRadius,
				life = CHEST.DespawnSeconds,
			}
		)
	end

	Profiler.count("WorldChests.opened")
end

local function nothingBetween(root: BasePart, chest): boolean
	local terrain = workspace:FindFirstChild("GeneratedTerrain")
	if not terrain then
		return false
	end
	lineRay.FilterDescendantsInstances = { terrain }
	local target = footOf(chest) + Vector3.new(0, 2.4, 0)
	for _, rise in ipairs({ 0, 2 }) do
		local from = root.Position + Vector3.new(0, rise, 0)
		if not workspace:Raycast(from, target - from, lineRay) then
			return true
		end
	end
	return false
end

--[[
	GUARDED: a chest stays shut while a hostile creature is alive within
	CHEST.GuardRadius of it - the structure's garrison, or anything else that
	has wandered in. Passive animals do not count. Once per step per chest, and
	only for chests somebody is standing at.
]]
local DEFINITIONS = EnemyConfig.Definitions
local guardedCache = {} -- chest id -> boolean, this step only
local lockedNoticeAt = {} -- player -> { chest id -> os.clock() }

local function guarded(chest): boolean
	local cached = guardedCache[chest.id]
	if cached ~= nil then
		return cached
	end
	local found = false
	EnemyService.forEachNear(footOf(chest), CHEST.GuardRadius, function(model)
		if found then
			return
		end
		local name = EnemyService.describe(model)
		local def = name and DEFINITIONS[name]
		if def and not def.passive then
			found = true
		end
	end)
	guardedCache[chest.id] = found
	return found
end

local function tellLocked(player, chest)
	local notices = lockedNoticeAt[player]
	if not notices then
		notices = {}
		lockedNoticeAt[player] = notices
	end
	local now = os.clock()
	if notices[chest.id] and now - notices[chest.id] < CHEST.LockedNoticeSeconds then
		return
	end
	notices[chest.id] = now
	ChestEvent:FireClient(player, "locked", chest.id)
end

local function openPass()
	table.clear(guardedCache)
	for _, player in ipairs(Players:GetPlayers()) do
		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if root and humanoid and humanoid.Health > 0 then
			local mine = opened[player.UserId]
			local position = root.Position
			for id, chest in pairs(chests) do
				if not (mine and mine[id]) then
					local dx = (chest.x + 0.5) * STUD - position.X
					local dz = (chest.z + 0.5) * STUD - position.Z
					if dx * dx + dz * dz <= TRIGGER_SQUARED
						and math.abs(chest.y * STUD + 2.5 - position.Y) <= CHEST.TriggerHeight
						and not InventoryService.IsLoading(player)
						and nothingBetween(root, chest)
					then
						if guarded(chest) then
							tellLocked(player, chest)
						else
							open(chest, player)
							mine = opened[player.UserId]
						end
					end
				end
			end
		end
	end
end

ChestEvent.OnServerEvent:Connect(function(player, action)
	if action ~= "sync" then
		return
	end
	local now = os.clock()
	if lastSync[player] and now - lastSync[player] < SYNC_COOLDOWN then
		return
	end
	lastSync[player] = now

	local list = {}
	for id in pairs(opened[player.UserId] or {}) do
		table.insert(list, id)
	end
	ChestEvent:FireClient(player, "snapshot", list)
end)

-- What they opened stays with the world, so leaving and coming back pays
-- nothing twice.
Players.PlayerRemoving:Connect(function(player)
	lastSync[player] = nil
	lockedNoticeAt[player] = nil
end)

task.spawn(function()
	local steps = 0
	while true do
		task.wait(STEP_SECONDS)
		Profiler.enter("WorldChests.step")
		local ok, err = pcall(function()
			local seed = TerrainManager:GetSeed()
			if type(seed) ~= "number" or not Landmarks.isReady() then
				return
			end
			if seed ~= worldSeed then
				newWorld(seed)
			end
			steps += 1
			if steps % HOUSEKEEP_EVERY == 0 then
				housekeep()
			end
			openPass()
		end)
		Profiler.leave("WorldChests.step")
		if not ok then
			warn("[WorldChests] step failed:", err)
		end
	end
end)
