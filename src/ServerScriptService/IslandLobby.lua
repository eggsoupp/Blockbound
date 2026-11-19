--[[
	IslandLobby

	Runs the islands of one Island server. Island place only; started by
	IslandService.

	A SERVER IS A LOBBY OF SIX ISLANDS

	The place is cut into plots (Shared.Terrain.IslandPlots) and every player
	who arrives is given one. Their island - the shared template plus what
	they changed, from IslandStore - is put on it, everyone in the server can
	see it across the sky, and it is saved and cleared away again when they
	leave. A plot nobody has is the bare template, and nobody can change it.

	Whose island a plot holds is simply who was given it, which the server
	knows from the Player. There is no directory of servers to look anything
	up in, and so nothing to fail to find: that lookup is what used to send
	players back to the world with "your island couldn't be opened".

	PUTTING AN ISLAND ON A PLOT

	Edits are replayed when a chunk is BUILT (ChunkEdits), and a plot's chunks
	are usually standing already. So an island is put down by swapping the
	plot's stored edits and stations for the island's, then building again
	every chunk whose edits changed (TerrainManager:RebuildChunk). Characters
	standing there are held still until the ground is back. Clearing a plot is
	the same thing with an empty island.

	A saved island's positions are relative to its own centre; the plot's
	offset is added on the way in and taken off on the way out, so an island
	saved on one plot loads on any other, and islands saved when each had a
	server to itself load unchanged.

	EACH PLOT IS ITS OWN SAVE SESSION

	  loading   claiming the save. The owner is held where they spawned.
	  ready     the island is down and may be changed by whoever is allowed.
	  waiting   another server still holds the save (the one the player just
	            left, finishing its last write). The island is shown as last
	            saved and NOBODY can change it; the claim is tried again every
	            few seconds and the island becomes ready by itself.
	  failed    the save could not be read. Bare, unchangeable, retried.
	  closing   the owner has left; saving, then clearing.
	  vacant    nobody's.

	An island that cannot be saved cannot be built on. It used to be the other
	way round - build now, find out later that none of it was kept.

	WHO MAY DO WHAT

	The owner, and the builders the owner has named, may mine, place, pick up
	stations and open chests on an island: one question, asked by the terrain
	itself (TerrainManager:SetEditGuard). Who may set foot on it is the
	island's visit setting, checked a couple of times a second; someone who
	may not is put back on their own island. Both are saved with the island.

	State the client draws from is on ReplicatedStorage.IslandPlots.Plot<n>:
	OwnerId, OwnerName, Slot, IslandName, State, Saving, Visit, Builders
	("id:name|id:name"), Centre, Backdrop.

	THE BACKDROP

	An island looks like the plains (sky, light, water) until someone who may
	build there awakens an altar on it (DecorCatalog kind "altar"): then it
	has that altar's biome look, `Backdrop`, until another altar is awakened,
	the same one is awakened again (back to the plains), or the last altar of
	that biome is picked up. Saved with the island. IslandBackdrop.client
	shows it to whoever stands on the plot.
]]

local MemoryStoreService = game:GetService("MemoryStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local TerrainShared = Shared:WaitForChild("Terrain")
local TerrainConfig = require(TerrainShared:WaitForChild("TerrainConfig"))
local IslandConfig = require(TerrainShared:WaitForChild("IslandConfig"))
local IslandPlots = require(TerrainShared:WaitForChild("IslandPlots"))
local ChunkEdits = require(TerrainShared:WaitForChild("ChunkEdits"))
local BlockConfig = require(Shared:WaitForChild("Blocks"):WaitForChild("BlockConfig"))
local DecorCatalog = require(Shared:WaitForChild("Building"):WaitForChild("DecorCatalog"))

local TerrainManager = require(ServerScriptService:WaitForChild("TerrainManager"))
local StationService = require(ServerScriptService:WaitForChild("StationService"))
local IslandStore = require(ServerScriptService:WaitForChild("IslandStore"))
local IslandSlots = require(ServerScriptService:WaitForChild("IslandSlots"))
local CommandFeedback = require(ServerScriptService:WaitForChild("CommandFeedback"))
local Travel = require(ServerScriptService:WaitForChild("Travel"))

local IslandLobby = {}

local tell = CommandFeedback.tell

local CHUNK_STUDS = TerrainConfig.ChunkStuds
local STUD_SIZE = TerrainConfig.StudSize

-- How often the save loop looks for work.
local AUTOSAVE_TICK = 5

-- A held character is let go after this long whatever happens, so nothing
-- that hangs can leave a player frozen for good.
local CHARACTER_HOLD_LIMIT = 60

-- How long to wait for a player's choice of island to be known (their pass
-- and their saved choice) before loading island 1.
local SLOT_WAIT_SECONDS = 20

-- Between tries at a save another server holds, and at one that would not read.
local RETRY_LOCKED_SECONDS = 6
local RETRY_FAILED_SECONDS = 20

-- Chunks round each plot's centre kept built with nobody near, so the other
-- islands are there to be seen: the island itself is about 5 chunks across.
local KEEP_RADIUS = 3

-- How long a rebuild may wait on chunks that are mid-build or pinned.
local REBUILD_LIMIT = 30

local VISIT_CHECK_SECONDS = 0.5
local FRIEND_CACHE_SECONDS = 300
local SENT_HOME_NOTICE_SECONDS = 4
local REQUEST_COOLDOWN = 0.35

local VISIT_MODES = { everyone = true, friends = true, builders = true }

-- index -> plot. See newPlot for the fields.
local plots = {}
-- player -> the plot that is theirs.
local plotOf = {}
-- A save key with a load, a final save or a release in flight on this server.
-- A second load of the same key waits for it rather than racing it.
local keyBusy = {}

local spawnSurfaceY = 0
local folder = nil

local function log(...)
	print("[IslandLobby]", ...)
end

-- The key IslandStore keeps an island under: the owner's UserId for island
-- 1, as it always was, and "<UserId>_<slot>" for a later one.
local function keyFor(userId, slot)
	return if slot > 1 then tostring(userId) .. "_" .. slot else userId
end

-- ---------------------------------------------------------------------------
-- Plots
-- ---------------------------------------------------------------------------

local function encodeBuilders(builders)
	local list = {}
	for userId, name in pairs(builders) do
		table.insert(list, { userId, name })
	end
	table.sort(list, function(a, b)
		return string.lower(a[2]) < string.lower(b[2])
	end)
	local parts = {}
	for _, entry in ipairs(list) do
		table.insert(parts, entry[1] .. ":" .. string.gsub(entry[2], "[:|]", ""))
	end
	return table.concat(parts, "|"), list
end

local function publish(plot)
	local config = plot.config
	local owner = plot.player
	config:SetAttribute("OwnerId", plot.ownerId or 0)
	config:SetAttribute("OwnerName", plot.ownerName or "")
	config:SetAttribute("Slot", plot.slot)
	config:SetAttribute(
		"IslandName",
		if owner then owner:GetAttribute("IslandName" .. plot.slot) or ("Island " .. plot.slot) else ""
	)
	config:SetAttribute("State", plot.state)
	config:SetAttribute("Saving", plot.state == "ready" and not plot.readOnly)
	config:SetAttribute("Visit", plot.visit)
	config:SetAttribute("Builders", (encodeBuilders(plot.builders)))
	config:SetAttribute("Backdrop", plot.backdrop)
end

local function resetPlot(plot)
	plot.player = nil
	plot.ownerId = nil
	plot.ownerName = nil
	plot.slot = 1
	plot.key = nil
	plot.state = "vacant"
	plot.readOnly = true
	plot.editable = false
	plot.dirty = false
	plot.saving = false
	plot.lastSaveAt = 0
	plot.lastLockAt = 0
	plot.visit = "everyone"
	plot.builders = {}
	plot.backdrop = nil
	plot.shownSavedAt = nil
	plot.editCount = nil
	-- Parts of the save that lie outside the plot's cell; see applyRecord.
	plot.carriedChunks = {}
	plot.carriedStations = {}
end

local function newPlot(index)
	local centre = IslandPlots.centre(index)

	local config = Instance.new("Configuration")
	config.Name = "Plot" .. index
	config:SetAttribute("Index", index)
	config:SetAttribute("Centre", Vector3.new(centre.X, spawnSurfaceY, centre.Z))
	config.Parent = folder

	-- Where this plot's owner appears. Sunk into the ground, invisible and
	-- untouchable, like SpawnServer's own: the middle of an island is as
	-- buildable as the rest of it.
	local spawn = Instance.new("SpawnLocation")
	spawn.Name = "IslandSpawn" .. index
	spawn.Size = Vector3.new(12, 1, 12)
	spawn.Anchored = true
	spawn.Neutral = true
	spawn.Duration = 0
	spawn.Transparency = 1
	spawn.CanCollide = false
	spawn.CanQuery = false
	spawn.CanTouch = false
	spawn.CFrame = CFrame.new(centre.X, spawnSurfaceY - 0.5, centre.Z)
	spawn.Parent = workspace

	local plot = {
		index = index,
		config = config,
		spawn = spawn,
		home = Vector3.new(centre.X, spawnSurfaceY + 5, centre.Z),
		-- Raised whenever the plot changes hands or islands, so a coroutine
		-- still working for the previous one can tell and stop.
		token = 0,
		-- True while an island is being put down or cleared (applyRecord).
		busy = false,
	}
	resetPlot(plot)
	publish(plot)
	return plot
end

local function plotAtPosition(position)
	local index = IslandPlots.indexAtPosition(position)
	return index and plots[index]
end

-- How many block changes a plot holds, for the build limit. Summed over its
-- chunks and kept until the next change there.
local function editCount(plot)
	local count = plot.editCount
	if count == nil then
		count = 0
		IslandPlots.forEachChunk(plot.index, function(cx, cz)
			count += ChunkEdits.countIn(TerrainManager:ChunkKey(cx, cz))
		end)
		plot.editCount = count
	end
	return count
end

-- ---------------------------------------------------------------------------
-- Characters
-- ---------------------------------------------------------------------------

-- Is the ground under this position built? Checks the chunks under a small
-- square, because a player standing on a chunk corner rests on up to four.
local function groundReadyAt(position)
	for dx = -1, 1, 2 do
		for dz = -1, 1, 2 do
			local cx = math.floor((position.X + dx * 2) / CHUNK_STUDS)
			local cz = math.floor((position.Z + dz * 2) / CHUNK_STUDS)
			if not TerrainManager:GetChunk(cx, cz) then
				return false
			end
		end
	end
	return true
end

local holding = setmetatable({}, { __mode = "k" })

--[[
	Keeps a character still while the ground it is over is not to be trusted:
	its own island still loading, the plot under it being put down or cleared,
	or the chunks there not built yet. Nobody falls through an island that is
	in the middle of changing.
]]
local function holdCharacter(character)
	local root = character:WaitForChild("HumanoidRootPart", 10)
	if not root or holding[character] then
		return
	end
	local player = Players:GetPlayerFromCharacter(character)

	local function settled()
		local own = player and plotOf[player]
		if own and own.state == "loading" then
			return false
		end
		local under = plotAtPosition(root.Position)
		if under and under.busy then
			return false
		end
		return groundReadyAt(root.Position)
	end

	if settled() then
		return
	end

	holding[character] = true
	root.Anchored = true

	local startedAt = os.clock()
	while root.Parent and character.Parent and os.clock() - startedAt < CHARACTER_HOLD_LIMIT do
		if settled() then
			break
		end
		task.wait(0.1)
	end

	if root.Parent then
		root.Anchored = false
	end
	holding[character] = nil
end

local function holdCharactersOn(plot)
	for _, player in ipairs(Players:GetPlayers()) do
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if root and plotAtPosition(root.Position) == plot then
			task.spawn(holdCharacter, character)
		end
	end
end

local function sendTo(player, plot)
	local character = player.Character
	if not character or not character:FindFirstChild("HumanoidRootPart") then
		return false
	end
	character:PivotTo(CFrame.new(plot.home))
	local root = character:FindFirstChild("HumanoidRootPart")
	if root then
		root.AssemblyLinearVelocity = Vector3.zero
	end
	task.spawn(holdCharacter, character)
	return true
end

-- ---------------------------------------------------------------------------
-- Snapshots
-- ---------------------------------------------------------------------------

-- A plot's island as plain data for IslandStore, relative to its own centre.
-- Copies out of ChunkEdits' maps without yielding, as ChunkEdits.read asks.
local function snapshotPlot(plot)
	local offsetCX, offsetCZ = IslandPlots.chunkOffset(plot.index)
	local offsetX, offsetZ = IslandPlots.blockOffset(plot.index)
	local chunks = {}

	IslandPlots.forEachChunk(plot.index, function(cx, cz)
		local removed, placed = ChunkEdits.read(TerrainManager:ChunkKey(cx, cz))
		if not removed then
			return
		end

		local chunk = { cx = cx - offsetCX, cz = cz - offsetCZ, removed = {}, placed = {} }
		for cell, column in pairs(removed) do
			for by in pairs(column) do
				table.insert(chunk.removed, { cell, by })
			end
		end
		for cell, column in pairs(placed) do
			for by, name in pairs(column) do
				table.insert(chunk.placed, { cell, by, name })
			end
		end
		table.insert(chunks, chunk)
	end)

	local stations = {}
	for _, station in ipairs(StationService.exportAll()) do
		if IslandPlots.indexAtBlock(station.x, station.z) == plot.index then
			table.insert(stations, {
				id = station.id,
				x = station.x - offsetX,
				y = station.y,
				z = station.z - offsetZ,
				items = station.items,
				facing = station.facing,
			})
		end
	end

	-- What the save held outside this plot's cell goes back exactly as it came.
	for _, chunk in ipairs(plot.carriedChunks) do
		table.insert(chunks, chunk)
	end
	for _, station in ipairs(plot.carriedStations) do
		table.insert(stations, station)
	end

	local _, builders = encodeBuilders(plot.builders)
	return {
		chunks = chunks,
		stations = stations,
		access = { visit = plot.visit, builders = builders },
		backdrop = plot.backdrop,
	}
end

-- Is an altar giving `backdrop` standing on this plot?
local function hasAltarFor(plot, backdrop)
	local altar = DecorCatalog.AltarByBackdrop[backdrop]
	if not altar then
		return false
	end
	for _, station in ipairs(StationService.exportAll()) do
		if station.id == altar.id and IslandPlots.indexAtBlock(station.x, station.z) == plot.index then
			return true
		end
	end
	return false
end

--[[
	Puts an island on a plot, or with `record` nil clears the plot back to the
	bare template. Yields while the chunks that changed are built again.

	Returns block changes loaded, stations restored and entries skipped: a
	block or station that no longer exists in the game, a station cell already
	taken, or anything a save places outside its own plot.
]]
local function applyRecord(plot, record)
	plot.busy = true
	holdCharactersOn(plot)

	local snapshot, problems = IslandStore.decode(record)
	local offsetCX, offsetCZ = IslandPlots.chunkOffset(plot.index)
	local offsetX, offsetZ = IslandPlots.blockOffset(plot.index)
	local edits, stations, skipped = 0, 0, problems

	-- Every chunk whose edits are about to change, by key.
	local affected = {}

	-- Out with whatever stood here.
	IslandPlots.forEachChunk(plot.index, function(cx, cz)
		local key = TerrainManager:ChunkKey(cx, cz)
		if ChunkEdits.countIn(key) > 0 then
			ChunkEdits.discard(key)
			affected[key] = { cx, cz }
		end
		StationService.removeInChunk(cx, cz)
	end)

	--[[
		In with the island. A chunk or station the save places outside this
		plot's cell - built when an island had far more sky round it - cannot
		stand here, where it would be on a neighbour's plot. It is not thrown
		away either: it is carried, and written back with every save.
	]]
	plot.carriedChunks = {}
	plot.carriedStations = {}

	for _, chunk in ipairs(snapshot.chunks) do
		local cx, cz = chunk.cx + offsetCX, chunk.cz + offsetCZ
		if IslandPlots.indexAtChunk(cx - offsetCX, cz - offsetCZ) ~= 1 then
			table.insert(plot.carriedChunks, chunk)
			skipped += #chunk.removed + #chunk.placed
			continue
		end

		local list = {}
		for _, edit in ipairs(chunk.removed) do
			table.insert(list, { edit[1], edit[2], false })
		end
		for _, edit in ipairs(chunk.placed) do
			if BlockConfig.isPlaceable(edit[3]) then
				table.insert(list, { edit[1], edit[2], edit[3] })
			else
				skipped += 1
			end
		end

		local key = TerrainManager:ChunkKey(cx, cz)
		edits += ChunkEdits.importChunk(key, list)
		affected[key] = { cx, cz }
	end

	for _, station in ipairs(snapshot.stations) do
		local x, z = station.x + offsetX, station.z + offsetZ
		if IslandPlots.indexAtBlock(station.x, station.z) ~= 1 then
			table.insert(plot.carriedStations, station)
			skipped += 1
		elseif StationService.restore(station.id, x, station.y, z, plot.ownerId, station.items, station.facing) then
			stations += 1
		else
			skipped += 1
		end
	end

	plot.visit = if VISIT_MODES[snapshot.access.visit] then snapshot.access.visit else "builders"
	plot.builders = {}
	for _, entry in ipairs(snapshot.access.builders) do
		plot.builders[entry[1]] = entry[2]
	end
	-- Only while its altar came back with it (one that no longer exists in
	-- the game, or could not be restored, takes its sky with it).
	plot.backdrop = if snapshot.backdrop and hasAltarFor(plot, snapshot.backdrop) then snapshot.backdrop else nil
	plot.editCount = nil

	-- Build again what changed. A chunk that is mid-build may have replayed
	-- the old edits, and one holding blocks in flight cannot be taken down
	-- yet: both say "not now" and are asked again.
	local deadline = os.clock() + REBUILD_LIMIT
	while next(affected) ~= nil do
		for key, coord in pairs(affected) do
			if TerrainManager:RebuildChunk(coord[1], coord[2]) then
				affected[key] = nil
			end
		end
		if next(affected) == nil then
			break
		end
		if os.clock() >= deadline then
			warn(string.format("[IslandLobby] Plot %d: some chunks could not be rebuilt in time.", plot.index))
			break
		end
		task.wait(0.1)
	end

	plot.busy = false
	return edits, stations, skipped
end

-- ---------------------------------------------------------------------------
-- Saving
-- ---------------------------------------------------------------------------

local openPlot -- defined below; a lost lock opens the island again

--[[
	Writes a plot's island now. `release` makes this the session's final save,
	giving up the lock in the same write. Returns whether it was written.
]]
local function savePlot(plot, reason, release)
	if plot.readOnly or plot.key == nil then
		return false
	end

	-- One save at a time: an autosave and a final save can overlap.
	while plot.saving do
		task.wait(0.1)
	end
	if plot.readOnly or plot.key == nil then
		return false
	end

	local key, ownerId = plot.key, plot.ownerId
	plot.saving = true
	-- Cleared before the snapshot rather than after the write, so an edit made
	-- while the save is in flight marks the island unsaved again.
	plot.dirty = false

	local ok, saved, err = pcall(function()
		local payload, skipped = IslandStore.encode(
			snapshotPlot(plot), TerrainConfig.WorldFloorY, IslandConfig.TemplateVersion
		)
		if skipped > 0 then
			warn(string.format("[IslandLobby] %d island entries could not be encoded and were left out.", skipped))
		end
		return IslandStore.save(key, payload, reason, release)
	end)

	plot.saving = false

	if not ok then
		err = saved
		saved = false
	end

	if saved then
		plot.lastSaveAt = os.clock()
		plot.lastLockAt = plot.lastSaveAt
	else
		plot.dirty = true
		warn(string.format("[IslandLobby] Island %s was not saved (%s): %s", tostring(key), reason, tostring(err)))
		IslandStore.journal(ownerId, "save failed (" .. reason .. ")", err)
	end

	if release then
		if not saved then
			IslandStore.release(key)
		end
		plot.readOnly = true
	end

	return saved == true, err
end

-- Another server has claimed this island: this copy is the older one. Stop
-- all building on it and open it again from the store.
local function lockLost(plot)
	if plot.state ~= "ready" then
		return
	end
	plot.readOnly = true
	plot.editable = false
	plot.token += 1
	IslandStore.journal(plot.ownerId, "lock lost")
	if plot.player then
		tell(plot.player, "Your island was opened on another server. Loading it again here...", "bad")
	end
	task.spawn(openPlot, plot, plot.token)
end

local function autosaveLoop()
	while true do
		task.wait(AUTOSAVE_TICK)
		for _, plot in ipairs(plots) do
			if plot.state == "ready" and not plot.readOnly and not plot.saving then
				local now = os.clock()
				if plot.dirty and now - plot.lastSaveAt >= IslandConfig.AutosaveInterval then
					task.spawn(function()
						local _, err = savePlot(plot, "autosave")
						if err == "lock lost" then
							lockLost(plot)
						end
					end)
				elseif now - plot.lastLockAt >= IslandStore.LockRefreshInterval then
					-- Nothing to save, but the lock must not be left to look
					-- abandoned while its owner is still here.
					plot.saving = true
					plot.lastLockAt = now
					local key = plot.key
					task.spawn(function()
						local ok, held, err = pcall(IslandStore.touch, key)
						plot.saving = false
						if ok and not held and err == "lock lost" and plot.key == key then
							lockLost(plot)
						end
					end)
				end
			end
		end
	end
end

-- ---------------------------------------------------------------------------
-- Opening and closing
-- ---------------------------------------------------------------------------

--[[
	Claims a plot's island and puts it down, trying again for as long as the
	save is held elsewhere or will not read. Runs in its own coroutine and
	stops the moment the plot's token moves on.
]]
function openPlot(plot, token)
	local player, ownerId, key = plot.player, plot.ownerId, plot.key
	local toldWaiting, toldFailed = false, false

	while plot.token == token do
		plot.state = "loading"
		publish(plot)

		-- A load or a final save of this same island still in flight here
		-- (its owner left this server and came straight back).
		while keyBusy[key] and plot.token == token do
			task.wait(0.2)
		end
		if plot.token ~= token then
			return
		end

		keyBusy[key] = true
		local ok, record, info = pcall(IslandStore.load, key)
		if not ok then
			warn("[IslandLobby] Loading island", key, "errored:", record)
			record, info = nil, { readOnly = true, reason = "load error" }
		end

		if plot.token ~= token then
			-- The owner left, or chose another island, while this was loading.
			if not info.readOnly then
				IslandStore.release(key)
			end
			keyBusy[key] = nil
			return
		end
		keyBusy[key] = nil

		local writable = not info.readOnly
		local memoryOnly = info.reason == "datastore unavailable"

		if writable or memoryOnly then
			local applied, edits, stations, skipped = pcall(applyRecord, plot, record)
			if not applied then
				-- Whatever made it in is a partial island. Never write that
				-- over the real save; hand the lock back and try again.
				warn("[IslandLobby] Putting island", key, "down failed:", edits)
				plot.busy = false
				IslandStore.journal(ownerId, "apply failed", edits)
				if writable then
					IslandStore.release(key)
				end
			elseif plot.token ~= token then
				if writable then
					IslandStore.release(key)
				end
				return
			else
				plot.readOnly = not writable
				plot.editable = true
				plot.dirty = false
				plot.lastSaveAt = os.clock()
				plot.lastLockAt = plot.lastSaveAt
				plot.state = "ready"
				publish(plot)

				log(string.format(
					"Plot %d is island %s: %d block changes, %d stations%s%s.",
					plot.index, tostring(key), edits, stations,
					if skipped > 0 then string.format(" (%d entries skipped)", skipped) else "",
					if memoryOnly then " - NOT SAVED, DataStores are unavailable" else ""
				))
				IslandStore.journal(ownerId, "opened", string.format("plot %d, %d edits", plot.index, edits))

				if memoryOnly and player.Parent then
					tell(player, "Island saving is off: DataStores are unavailable. In Studio, turn on "
						.. "Game Settings > Security > Enable Studio Access to API Services.", "bad")
				elseif toldWaiting and player.Parent then
					tell(player, "Your island is ready - you can build again.", "good")
				end
				return
			end
		elseif info.reason == "locked" then
			-- Shown as it was last saved, so the wait is not spent looking at
			-- an empty island; put down again only if that save has changed.
			local savedAt = type(record) == "table" and record.savedAt or 0
			if plot.shownSavedAt ~= savedAt then
				local applied = pcall(applyRecord, plot, record)
				plot.busy = false
				if plot.token ~= token then
					return
				end
				if applied then
					plot.shownSavedAt = savedAt
				end
			end
			plot.state = "waiting"
			publish(plot)
			if not toldWaiting then
				toldWaiting = true
				IslandStore.journal(ownerId, "waiting", "held by another server")
				if player.Parent then
					tell(player, "Your island is still being saved by the server you just left. "
						.. "It unlocks by itself in a moment - building is paused until then.", "bad")
				end
			end
		else
			plot.state = "failed"
			publish(plot)
			if not toldFailed then
				toldFailed = true
				IslandStore.journal(ownerId, "load failed", info.reason)
				if player.Parent then
					tell(player, if info.reason == "unreadable"
						then "Your island's save can't be read by this version of the game. Nothing was changed."
						else "Your island couldn't be loaded just now. Nothing was lost - trying again...", "bad")
				end
			end
			if info.reason == "unreadable" then
				return
			end
		end

		local wait = if info.reason == "locked" then RETRY_LOCKED_SECONDS else RETRY_FAILED_SECONDS
		local waited = 0
		while waited < wait and plot.token == token do
			task.wait(0.5)
			waited += 0.5
		end
	end
end

--[[
	Saves a plot's island one last time, gives up its lock and clears the plot.
	`after` runs once the plot is empty, with the plot still marked closing.
]]
local function closeIsland(plot, reason, after)
	plot.token += 1

	-- Already closing (the owner switched islands and then left): one close
	-- runs to the end, and only what happens after it changes. Two at once
	-- could have the slower one clear the plot after it had been given to
	-- somebody else - and their island would then save as an empty one.
	if plot.closing then
		plot.afterClose = after
		return
	end
	plot.closing = true
	plot.afterClose = after

	local wasWritable = plot.state == "ready" and not plot.readOnly
	local key = plot.key

	plot.state = "closing"
	plot.editable = false
	publish(plot)

	task.spawn(function()
		-- An island still being put down finishes first.
		while plot.busy do
			task.wait(0.1)
		end

		if wasWritable and key ~= nil then
			keyBusy[key] = true
			local ok, err = pcall(savePlot, plot, reason, true)
			if not ok then
				warn("[IslandLobby] Final save errored:", err)
				IslandStore.release(key)
			end
			keyBusy[key] = nil
		end
		plot.readOnly = true
		plot.key = nil

		local cleared, err = pcall(applyRecord, plot, nil)
		if not cleared then
			warn("[IslandLobby] Clearing plot", plot.index, "failed:", err)
			plot.busy = false
		end

		local finish = plot.afterClose
		plot.closing = false
		plot.afterClose = nil
		finish()
	end)
end

local function vacate(plot)
	closeIsland(plot, "owner left", function()
		resetPlot(plot)
		publish(plot)
	end)
end

-- Starts loading the island a plot's owner has chosen.
local function beginOpen(plot)
	local player = plot.player
	local token = plot.token

	task.spawn(function()
		-- Which island: not known until the pass has been asked about and
		-- the saved choice has loaded (IslandSlots.settled).
		local deadline = os.clock() + SLOT_WAIT_SECONDS
		while player.Parent and not IslandSlots.settled(player) and os.clock() < deadline do
			task.wait(0.25)
		end
		if plot.token ~= token or not player.Parent then
			return
		end

		plot.slot = IslandSlots.active(player)
		plot.key = keyFor(plot.ownerId, plot.slot)
		openPlot(plot, token)
	end)
end

-- The owner picked their other island: save this one, put that one down.
local function onSlotChanged(player)
	local plot = plotOf[player]
	if not plot or plot.key == nil or plot.state == "closing" then
		return
	end
	local wanted = IslandSlots.active(player)
	if wanted == plot.slot then
		return
	end

	tell(player, string.format("Switching to %s...", IslandSlots.name(player, wanted)), "good")
	closeIsland(plot, "switched island", function()
		if plotOf[player] ~= plot or not player.Parent then
			return
		end
		plot.visit = "everyone"
		plot.builders = {}
		plot.shownSavedAt = nil
		plot.dirty = false
		plot.state = "loading"
		publish(plot)
		sendTo(player, plot)
		beginOpen(plot)
	end)
end

-- ---------------------------------------------------------------------------
-- Finding each other across servers
-- ---------------------------------------------------------------------------

--[[
	Which server a player's island is in right now, so a friend elsewhere can
	come to it (Travel.toPlayer reads this). A MemoryStore entry that expires
	by itself, refreshed while the owner is here: a server that dies leaves
	nothing stale behind for long. Only public servers are listed - a private
	one cannot be joined by its id.
]]
local LISTED = game.JobId ~= "" and game.PrivateServerId == ""

local function listOwner(userId)
	if not LISTED then
		return
	end
	task.spawn(function()
		pcall(function()
			MemoryStoreService:GetHashMap(Travel.LobbyMapName)
				:SetAsync(tostring(userId), { job = game.JobId, t = os.time() }, Travel.LobbyEntrySeconds)
		end)
	end)
end

local function unlistOwner(userId)
	if not LISTED then
		return
	end
	task.spawn(function()
		pcall(function()
			MemoryStoreService:GetHashMap(Travel.LobbyMapName):RemoveAsync(tostring(userId))
		end)
	end)
end

-- ---------------------------------------------------------------------------
-- Who may do what
-- ---------------------------------------------------------------------------

-- visitorUserId -> { [ownerUserId] = { friends, at } }
local friendCache = {}

-- Whether two players are friends, without yielding: the answer if it is
-- known, and otherwise true while it is being asked - nobody is thrown off
-- an island because Roblox was slow to say.
local function areFriends(visitor, ownerId)
	local cache = friendCache[visitor.UserId]
	if not cache then
		cache = {}
		friendCache[visitor.UserId] = cache
	end

	local entry = cache[ownerId]
	if entry and (entry.pending or os.clock() - entry.at < FRIEND_CACHE_SECONDS) then
		return entry.friends
	end

	entry = { friends = if entry then entry.friends else true, at = os.clock(), pending = true }
	cache[ownerId] = entry
	task.spawn(function()
		local ok, result = pcall(visitor.IsFriendsWithAsync, visitor, ownerId)
		entry.pending = false
		entry.at = os.clock()
		if ok then
			entry.friends = result == true
		end
	end)
	return entry.friends
end

local function mayVisit(plot, player)
	if plot.ownerId == nil or plot.ownerId == player.UserId or plot.builders[player.UserId] then
		return true
	end
	if plot.visit == "everyone" then
		return true
	elseif plot.visit == "friends" then
		return areFriends(player, plot.ownerId)
	end
	return false
end

-- TerrainManager's edit guard: may this player change the ground here?
local function editGuard(player, blockX, blockZ, placing)
	local index = IslandPlots.indexAtBlock(blockX, blockZ)
	local plot = index and plots[index]
	if not plot then
		return false, "Nothing can be built out here"
	end
	if plot.state ~= "ready" or not plot.editable then
		return false, if plot.ownerId
			then "This island isn't ready yet"
			else "This island doesn't belong to anyone"
	end
	if typeof(player) ~= "Instance" or not player:IsA("Player") then
		return false, "Nobody to ask"
	end
	if player.UserId ~= plot.ownerId and not plot.builders[player.UserId] then
		return false, "You need the owner's permission to build here"
	end
	if placing and editCount(plot) >= IslandConfig.MaxEdits then
		return false, "This island has reached its build limit"
	end
	return true
end

local lastSentHome = setmetatable({}, { __mode = "k" })

local function visitLoop()
	while true do
		task.wait(VISIT_CHECK_SECONDS)
		for _, player in ipairs(Players:GetPlayers()) do
			local own = plotOf[player]
			local character = player.Character
			local root = character and character:FindFirstChild("HumanoidRootPart")
			if own and root then
				local under = plotAtPosition(root.Position)
				if under and under ~= own and not mayVisit(under, player) then
					sendTo(player, own)
					local now = os.clock()
					if now - (lastSentHome[player] or -math.huge) > SENT_HOME_NOTICE_SECONDS then
						lastSentHome[player] = now
						tell(player, string.format(
							"%s's island isn't open to you.", under.ownerName or "That"
						), "bad")
					end
				end
			end
		end
	end
end

-- ---------------------------------------------------------------------------
-- Requests (the IslandSettings remote; see IslandService)
-- ---------------------------------------------------------------------------

local lastRequestAt = setmetatable({}, { __mode = "k" })

-- A player from a UserId or a name somebody typed: userId, name, or nil and
-- why not.
local function resolveUser(value)
	if type(value) == "number" and value == math.floor(value) and value > 0 then
		local ok, name = pcall(Players.GetNameFromUserIdAsync, Players, value)
		return value, if ok then name else tostring(value)
	end
	if type(value) ~= "string" then
		return nil, "Who?"
	end
	local name = string.match(value, "^%s*@?([%w_]+)%s*$")
	if not name or #name < 3 or #name > 20 then
		return nil, "That isn't a Roblox username."
	end
	for _, other in ipairs(Players:GetPlayers()) do
		if string.lower(other.Name) == string.lower(name) then
			return other.UserId, other.Name
		end
	end
	local ok, userId = pcall(Players.GetUserIdFromNameAsync, Players, name)
	if not ok or type(userId) ~= "number" then
		return nil, string.format("Couldn't find a player called %s.", name)
	end
	local okName, exact = pcall(Players.GetNameFromUserIdAsync, Players, userId)
	return userId, if okName then exact else name
end
IslandLobby.resolveUser = resolveUser

local function ownPlotReady(player)
	local plot = plotOf[player]
	if not plot or plot.state ~= "ready" then
		tell(player, "Your island is still loading.", "bad")
		return nil
	end
	return plot
end

local function changed(plot)
	plot.dirty = true
	publish(plot)
end

-- Seconds between two changes of one island's backdrop, so an altar can't be
-- flicked on and off.
local BACKDROP_COOLDOWN = 1.5

--[[
	`player` awakened an altar giving `backdrop` at `position` (DecorServer).
	The plot takes that backdrop, or the plains back when it already had it.
	Asked like a block edit: only the owner and their builders, only on a
	ready island.

	Returns true and the plot's backdrop now (nil = plains), or false and why
	not (nil when it is just too soon).
]]
function IslandLobby.awakenAltar(player, position, backdrop)
	local plot = plotAtPosition(position)
	if not plot or not DecorCatalog.AltarByBackdrop[backdrop] then
		return false, "Nothing happens"
	end
	local allowed, why = editGuard(player, math.floor(position.X / STUD_SIZE), math.floor(position.Z / STUD_SIZE), false)
	if not allowed then
		return false, why
	end
	local now = os.clock()
	if now - (plot.backdropAt or -math.huge) < BACKDROP_COOLDOWN then
		return false, nil
	end
	plot.backdropAt = now
	plot.backdrop = if plot.backdrop == backdrop then nil else backdrop
	changed(plot)
	return true, plot.backdrop
end

local actions = {}

function actions.visit(player, mode)
	local plot = ownPlotReady(player)
	if not plot or not VISIT_MODES[mode] or plot.visit == mode then
		return
	end
	plot.visit = mode
	changed(plot)
	tell(player, if mode == "everyone"
		then "Anyone in the server can visit your island."
		elseif mode == "friends" then "Only your friends and builders can visit your island."
		else "Only your builders can visit your island.", "good")
end

function actions.addBuilder(player, who)
	local plot = ownPlotReady(player)
	if not plot then
		return
	end
	local count = 0
	for _ in pairs(plot.builders) do
		count += 1
	end
	if count >= IslandStore.MaxBuilders then
		tell(player, string.format("An island can have %d builders at most.", IslandStore.MaxBuilders), "bad")
		return
	end

	local userId, name = resolveUser(who)
	if not userId then
		tell(player, name, "bad")
		return
	end
	if userId == player.UserId then
		tell(player, "It's your island - you can already build here.", "bad")
		return
	end
	if plotOf[player] ~= plot or plot.state ~= "ready" or plot.builders[userId] then
		return
	end

	plot.builders[userId] = name
	changed(plot)
	tell(player, string.format("%s can now build on your island.", name), "good")
	local other = Players:GetPlayerByUserId(userId)
	if other then
		tell(other, string.format("%s has let you build on their island.", player.Name), "good")
	end
end

function actions.removeBuilder(player, userId)
	local plot = ownPlotReady(player)
	if not plot or type(userId) ~= "number" or not plot.builders[userId] then
		return
	end
	local name = plot.builders[userId]
	plot.builders[userId] = nil
	changed(plot)
	tell(player, string.format("%s can no longer build on your island.", name), "good")
end

-- To another island in this server, if its owner allows it.
function actions.goTo(player, index)
	local plot = type(index) == "number" and plots[index]
	local own = plotOf[player]
	if not plot or not own then
		return
	end
	if plot ~= own then
		if plot.ownerId == nil then
			tell(player, "Nobody lives there.", "bad")
			return
		end
		if not mayVisit(plot, player) then
			tell(player, string.format("%s's island isn't open to you.", plot.ownerName), "bad")
			return
		end
	end
	sendTo(player, plot)
end

function actions.home(player)
	local own = plotOf[player]
	if own then
		sendTo(player, own)
	end
end

-- To a player's island wherever it is: here, or in another server.
function actions.travel(player, who)
	local userId, name = resolveUser(who)
	if not userId then
		tell(player, name, "bad")
		return
	end
	for _, plot in ipairs(plots) do
		if plot.ownerId == userId then
			actions.goTo(player, plot.index)
			return
		end
	end
	Travel.toPlayer(player, userId, name)
end

function IslandLobby.handle(player, action, value)
	local now = os.clock()
	if now - (lastRequestAt[player] or -math.huge) < REQUEST_COOLDOWN then
		return
	end
	lastRequestAt[player] = now

	local handler = type(action) == "string" and actions[action]
	if handler then
		handler(player, value)
	end
end

-- ---------------------------------------------------------------------------
-- Players
-- ---------------------------------------------------------------------------

local function freePlot()
	for _, plot in ipairs(plots) do
		if plot.state == "vacant" then
			return plot
		end
	end
	return nil
end

local function onCharacterAdded(player, character)
	local plot = plotOf[player]
	if not plot then
		return
	end

	local root = character:WaitForChild("HumanoidRootPart", 10)
	if not root then
		return
	end

	-- RespawnLocation puts them on their own island; this covers a character
	-- that spawned before the plot was theirs.
	task.wait()
	if character.Parent and plotAtPosition(root.Position) ~= plot then
		character:PivotTo(CFrame.new(plot.home))
	end
	holdCharacter(character)
end

local function onPlayerAdded(player)
	local plot = freePlot()

	-- Every plot taken or still being cleared: one may free up in a moment.
	local waited = 0
	while not plot and waited < 15 and player.Parent do
		task.wait(0.5)
		waited += 0.5
		plot = freePlot()
	end
	if not player.Parent then
		return
	end

	if not plot then
		-- More players than plots: the place's Maximum Players is set above
		-- IslandPlots.Count. Nothing here is theirs, so send them back.
		warn(string.format(
			"[IslandLobby] No plot for %s: set the Island place's Maximum Players to %d.",
			player.Name, IslandPlots.Count
		))
		IslandStore.journal(player.UserId, "lobby full")
		tell(player, "This island server is full. Taking you back to the world - try again in a moment.", "bad")
		task.delay(3, function()
			if player.Parent then
				pcall(Travel.go, player, "world")
			end
		end)
		return
	end

	plot.token += 1
	plot.player = player
	plot.ownerId = player.UserId
	plot.ownerName = player.Name
	plot.state = "loading"
	plotOf[player] = plot
	publish(plot)

	player.RespawnLocation = plot.spawn
	player:SetAttribute("IslandPlot", plot.index)
	listOwner(player.UserId)

	player.CharacterAdded:Connect(function(character)
		onCharacterAdded(player, character)
	end)
	if player.Character then
		task.spawn(onCharacterAdded, player, player.Character)
	end

	player:GetAttributeChangedSignal("ActiveIsland"):Connect(function()
		onSlotChanged(player)
	end)
	for slot = 1, 2 do
		player:GetAttributeChangedSignal("IslandName" .. slot):Connect(function()
			if plotOf[player] == plot then
				publish(plot)
			end
		end)
	end

	beginOpen(plot)
end

local function onPlayerRemoving(player)
	local plot = plotOf[player]
	plotOf[player] = nil
	friendCache[player.UserId] = nil
	if plot then
		unlistOwner(player.UserId)
		vacate(plot)
	end
end

-- ---------------------------------------------------------------------------
-- Lifecycle
-- ---------------------------------------------------------------------------

function IslandLobby.start()
	TerrainManager:Init()
	StationService.init(TerrainManager)

	spawnSurfaceY = TerrainManager:GetSurfaceY(0, 0) or (IslandConfig.SurfaceHeight * STUD_SIZE)

	folder = Instance.new("Folder")
	folder.Name = "IslandPlots"
	folder.Parent = ReplicatedStorage

	for index = 1, IslandPlots.Count do
		plots[index] = newPlot(index)
		local cx, cz = IslandPlots.chunkOffset(index)
		TerrainManager:KeepLoaded(cx, cz, KEEP_RADIUS)
	end

	TerrainManager:SetEditGuard(editGuard)

	ChunkEdits.setChangeListener(function(chunkKey)
		local cx, cz = TerrainManager:ChunkCoords(chunkKey)
		local index = IslandPlots.indexAtChunk(cx, cz)
		local plot = index and plots[index]
		if plot then
			plot.dirty = true
			plot.editCount = nil
		end
	end)

	StationService.setChangeListener(function(blockX, blockZ)
		local index = blockX and IslandPlots.indexAtBlock(blockX, blockZ)
		local changedPlots = if index then { plots[index] } else plots
		for _, plot in ipairs(changedPlots) do
			plot.dirty = true
			-- The awakened altar was picked up: the plains come back.
			if plot.backdrop and not hasAltarFor(plot, plot.backdrop) then
				plot.backdrop = nil
				publish(plot)
			end
		end
	end)

	for _, player in ipairs(Players:GetPlayers()) do
		task.spawn(onPlayerAdded, player)
	end
	Players.PlayerAdded:Connect(onPlayerAdded)
	Players.PlayerRemoving:Connect(onPlayerRemoving)

	task.spawn(autosaveLoop)
	task.spawn(visitLoop)

	-- Keeps each owner's listing alive while they are here.
	task.spawn(function()
		while true do
			task.wait(Travel.LobbyEntrySeconds / 2)
			for player in pairs(plotOf) do
				listOwner(player.UserId)
			end
		end
	end)

	game:BindToClose(function()
		-- Every island still open gets its final save, side by side: the
		-- server has about thirty seconds, not thirty each.
		local pending = 0
		for _, plot in ipairs(plots) do
			if plot.state == "ready" and not plot.readOnly then
				pending += 1
				task.spawn(function()
					pcall(savePlot, plot, "shutdown", true)
					pending -= 1
				end)
			end
		end

		local waited = 0
		while pending > 0 and waited < 25 do
			task.wait(0.25)
			waited += 0.25
		end
	end)

	log(string.format("Island lobby started: %d plots.", IslandPlots.Count))
end

-- For /savestatus: one line about this player's own island.
function IslandLobby.describe(player)
	local plot = plotOf[player]
	if not plot then
		return "Island: no plot in this server"
	end
	return string.format(
		"Island %s on plot %d: %s%s%s",
		tostring(plot.key or plot.ownerId), plot.index, plot.state,
		if plot.state == "ready" then (if plot.readOnly then ", saving OFF" else ", saving on") else "",
		if plot.dirty then ", unsaved changes" else ""
	)
end

return IslandLobby
