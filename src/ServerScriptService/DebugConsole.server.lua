--[[
	DebugConsole

	Chat commands for looking inside the running game. Restricted to the place
	owner (or high-rank group members), and inert
	for everyone else.

	  /bbstats            terrain, ore, edit, station and recipe counts
	  /bbprof on          start measuring
	  /bbprof off         stop measuring
	  /bbprof             print what has been measured since it was turned on
	  /bbprof reset       clear the accumulators, keep measuring
	  /bbreveal all|auto  draw every cave (as before) / only caves somebody
	                      can see (Terrain/CaveReveal)
	  /bbregen            what world regeneration is tracking (changed chunks,
	                      resets, depleted ores)
	  /bbregen <seconds>  set both regeneration timers for this server, to
	                      watch an abandoned area reset without the wait
	  /bbinv              inventory persistence state, and what would be saved
	  /bbinv save         force a save right now instead of waiting for autosave
	  /bbinv wipe         delete this player's save AND reset their live bag, so
	                      the next join exercises the "never played before" path
	  /bbart              what each item draws in its inventory slot: its model,
	                      a flat image, or nothing at all
	  /give <item> [n]    put items in your own bag; /give list to see the names
	  /spawn <enemy> [n]  drop enemies in a ring around you; /spawn list for names.
	                      They are made as hard as the biome you stand in
	  /weather [on|off|auto]
	                      alone, whether a storm is on; on / off forces one in
	                      THIS server (the others keep rolling), auto goes back
	  /despawn            remove every spawned enemy
	  /god                invulnerable, unlimited mana and no ability cooldowns
	                      or leave. For testing a boss without dying to it
	  /bosshp <percent>   bring every live boss down to that much health, through
	                      the real damage path, so its phase changes fire
	  /signus <spell>     make every Signus cast that spell next: spiral, lance,
	                      beam, thunder, blacksun, mirror, step or totality
	  /bbface <enemy> <n> turn an enemy's model n degrees about Y, live, on
	                      everything of that kind already in the world. For
	                      finding the right EnemyConfig `modelRotation` without
	                      a rebuild: try 0, 90, 180, 270 and keep the one that
	                      faces you
	  /bbvd <n>           set terrain view distance for everyone, now, without a
	                      restart. Discards any per-player choice made in the
	                      options menu
	  /bbbench            sweep view distance 2..5 and report what each costs
	  /bbbench quick      the same sweep with shorter windows
	  /bbbench 2 4        only those view distances
	  /bbcaves            audit the cave generator on this seed: determinism,
	                      chunk borders, spawn protection, cover and floor
	                      thickness, small-vs-large rarity. See CaveAudit
	  /bbcaves here       what cave you are in, or where the nearest one is
	  /tp <biome>         teleport to the nearest dry ground of that biome;
	                      /tp list for the names
	  /tp place <name>    ... of that place: /tp place ice basin, /tp place lake
	  /tp <x> <z>         teleport to block coordinates
	  /where              this world's seed, your block coordinates, biome and place
	  /tp structure [small|large|<name>] [inside]
	                      to the front of the nearest structure (farmhold,
	                      camp, observatory...); `inside` to its middle.
	                      Underground: cavesmall, cavemid, mine, a kind id
	                      (prospectorcamp, shrinelush...) or a design
	                      (mineshaft, minersoutpost, sunkenshrine,
	                      smugglersden); onto the cave floor, or for a
	                      mineshaft without `inside` to its headframe
	  /bbstructures       audit the structure generator round you: how many,
	                      how far apart, determinism, build cost. LandmarkAudit
	  /bbstructures missing
	                      the structure blocks that are still placeholders
	  /tp cave [small|network|large|colossal] [inside]
	                      teleport to the nearest cave mouth (or above the
	                      nearest cave's origin when it has no mouth). With
	                      `inside`, straight to the cave's hub underground
	  /tp cavebiome [name]
	                      straight into the nearest cave biome (any, or one of
	                      lush, mushroom, glacial, magma, geode, starfall);
	                      /tp cavebiome count says how many this seed has of each
	  /seed [number|text] alone, this world's seed; with one, swaps the whole
	                      open world for that seed's, live, for everyone on the
	                      server (edits and mined ore are forgotten)
	  /coords            your position in blocks, relative to spawn
	  /time [when]        the time of day, in EVERY server (see WorldClock): day,
	                      night, morning, dusk, noon, midnight, dawn, evening,
	                      an hour (8, 20.5) or a clock time (07:30). Alone, says
	                      what time it is
	  /tutorial           replay the tutorial from its first step. Takes back
	                      the ability the tutorial gave, so the choice is real
	  /bbstorage buy      in Studio only: a "+3 ability storage" purchase, granted
	                      and saved through the same path a real receipt takes
	  /bbstorage reset    in Studio only: take those purchases back off the save
	  /wish stars <n>     in Studio only: set your Wish Stars (the save is live)
	  /coins <n>          in Studio only: add n coins (CoinService; the save is live)
	  /givewishes <n> [player]
	                      give Wish Stars (one per wish) to yourself, or to the
	                      player whose name starts with that; "all" for everyone.
	                      Works on live servers too, admins only, and is saved
	  /bbcaves edit       standing in a cave: place, mine and refill through
	                      the real terrain API and confirm it is all recorded

	Every one of them answers on screen through CommandFeedback as well as in the
	output window - a command that printed into Studio and showed nothing in the
	game looked exactly like one that silently did nothing. The long reports
	still only print; what comes back on screen is the headline.

	The profiler is off by default and every instrumented call site is a single
	boolean test when it is, so leaving this in a shipped game costs nothing. It
	is the intended way to find the next bottleneck rather than guessing: turn it
	on, play for a minute, read the table.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Profiler = require(Shared:WaitForChild("Debug"):WaitForChild("Profiler"))
local Permissions = require(Shared:WaitForChild("Permissions"))
local RecipeBook = require(Shared:WaitForChild("Crafting"):WaitForChild("RecipeBook"))
local WeaponConfig = require(Shared:WaitForChild("Combat"):WaitForChild("WeaponConfig"))
local ItemDefinitions = require(ReplicatedStorage:WaitForChild("ItemDefinitions"))
local EnemyConfig = require(Shared:WaitForChild("Enemies"):WaitForChild("EnemyConfig"))

local TerrainManager = require(ServerScriptService:WaitForChild("TerrainManager"))
-- Required at startup rather than on first use: requiring it is what creates the
-- BenchTelemetry remote, and the client half waits for that remote as it loads.
local TerrainBench = require(ServerScriptService:WaitForChild("TerrainBench"))
local CaveAudit = require(ServerScriptService:WaitForChild("CaveAudit"))
local LandmarkAudit = require(ServerScriptService:WaitForChild("LandmarkAudit"))
local Landmarks = require(Shared:WaitForChild("Terrain"):WaitForChild("Landmarks"):WaitForChild("Landmarks"))
local TerrainConfig = require(Shared:WaitForChild("Terrain"):WaitForChild("TerrainConfig"))
local BiomeConfig = require(Shared:WaitForChild("Terrain"):WaitForChild("BiomeConfig"))
local BiomeMap = require(Shared:WaitForChild("Terrain"):WaitForChild("BiomeMap"))
local PlaceConfig = require(Shared:WaitForChild("PlaceConfig"))
local CaveMap = require(Shared:WaitForChild("Terrain"):WaitForChild("CaveMap"))
local CaveBiomeMap = require(Shared:WaitForChild("Terrain"):WaitForChild("CaveBiomeMap"))
local StationService = require(ServerScriptService:WaitForChild("StationService"))
local EnemyService = require(ServerScriptService:WaitForChild("EnemyService"))
local CombatService = require(ServerScriptService:WaitForChild("CombatService"))
local InventoryService = require(ServerScriptService:WaitForChild("InventoryService"))
local InventoryStore = require(ServerScriptService:WaitForChild("InventoryStore"))
local CommandFeedback = require(ServerScriptService:WaitForChild("CommandFeedback"))
local TutorialService = require(ServerScriptService:WaitForChild("TutorialService"))
local AbilityLoadout = require(ServerScriptService:WaitForChild("AbilityLoadout"))
local WorldClock = require(ServerScriptService:WaitForChild("WorldClock"))
local WeatherService = require(ServerScriptService:WaitForChild("WeatherService"))

--[[
	Says the same thing twice: once to the output window and once on the
	player's screen.

	Every command answers, even the ones whose real output is a table dump - a
	command that printed into Studio and showed nothing in game was
	indistinguishable from one that silently did nothing.

	The dumps themselves stay in the output window. What comes back on screen is
	the receipt: what ran, and how it went.
]]
local function reply(player, prefix, text, tone)
	print(string.format("[%s] %s", prefix, text))
	CommandFeedback.tell(player, text, tone)
end

local function describe(label, value, indent)
	indent = indent or ""

	if type(value) ~= "table" then
		print(string.format("%s%-22s %s", indent, label, tostring(value)))
		return
	end

	print(string.format("%s%s:", indent, label))

	local keys = {}
	for key in pairs(value) do
		table.insert(keys, key)
	end
	table.sort(keys, function(a, b)
		return tostring(a) < tostring(b)
	end)

	for _, key in ipairs(keys) do
		describe(tostring(key), value[key], indent .. "  ")
	end
end

local function printStats()
	print("======== blockbound stats ========")
	describe("terrain", TerrainManager:GetStats())
	describe("stations", StationService.getStats())
	describe("enemies", EnemyService.getStats())
	describe("combat", CombatService.getStats())
	describe("recipes", RecipeBook.getStats())
	describe("weapons", WeaponConfig.describe())
	print("==================================")
end

--[[
	Prints where a player's inventory persistence currently stands, plus the
	exact record that would be written if it saved this instant.
]]
local function printInventory(player)
	print("======== inventory persistence: " .. player.Name .. " ========")
	describe("session", InventoryStore.describe(player))

	local inv = InventoryService.GetInventory(player)
	if not inv then
		local why = if InventoryService.IsLoading(player)
			then "still loading from the DataStore"
			else "no inventory registered"
		print("  (" .. why .. ")")
		print("=========================================")
		return nil, why
	end

	local record = InventoryStore.preview(inv)
	print(string.format("  would save %d occupied slot(s):", #record.slots))
	for _, entry in ipairs(record.slots) do
		print(string.format("    slot %-3d %-16s x%d", entry.s, entry.n, entry.c))
	end
	print("=========================================")

	-- Returned so the caller can put the headline on screen; the slot-by-slot
	-- listing is only worth reading in Studio.
	return #record.slots
end

--[[
	Item names, indexed by their lowercased form.

	The chat handler lowercases the whole message before splitting it, so
	"IronOre" arrives as "ironore" and a direct lookup into ItemDefinitions
	always misses. Built once, on first use, because ItemDefinitions never
	changes at runtime.
]]
local itemNameByLower = nil

local function buildItemIndex()
	itemNameByLower = {}
	for name in pairs(ItemDefinitions) do
		if type(name) == "string" then
			itemNameByLower[string.lower(name)] = name
		end
	end
end

--[[
	Resolves what the player typed to a real item name.

	Falls back to a unique prefix match, so "/give iron" finds IronOre without
	anyone having to remember the exact casing. An ambiguous prefix is reported
	rather than guessed at - picking one of several silently is how you end up
	debugging why you were handed the wrong thing.
]]
local function resolveItemName(query)
	if not itemNameByLower then
		buildItemIndex()
	end

	local exact = itemNameByLower[query]
	if exact then
		return exact
	end

	local matches = {}
	for lower, actual in pairs(itemNameByLower) do
		if string.sub(lower, 1, #query) == query then
			table.insert(matches, actual)
		end
	end

	if #matches == 1 then
		return matches[1]
	end

	if #matches > 1 then
		table.sort(matches)
		return nil, "ambiguous: " .. table.concat(matches, ", ")
	end

	return nil, "no item matching '" .. query .. "'"
end

local function printItemList()
	if not itemNameByLower then
		buildItemIndex()
	end

	local names = {}
	for _, actual in pairs(itemNameByLower) do
		table.insert(names, actual)
	end
	table.sort(names)

	print(string.format("======== %d items ========", #names))
	for index = 1, #names, 4 do
		print("  " .. table.concat({
			names[index] or "",
			names[index + 1] or "",
			names[index + 2] or "",
			names[index + 3] or "",
		}, "   "))
	end
	print("=========================")
end

--[[
	Grants items to the caller.

	Goes through InventoryService like every other grant in the game, so the
	item is stack-limited, saved and synced exactly as a mined one would be -
	a debug command that wrote to the bag directly would be testing a path the
	real game never uses.
]]
local function giveItem(player, query, amount)
	local itemName, problem = resolveItemName(query)
	if not itemName then
		reply(player, "give", problem, "bad")
		return
	end

	amount = math.clamp(math.floor(tonumber(amount) or 1), 1, 999)

	local granted = 0
	for _ = 1, amount do
		local ok = InventoryService.AddItemByName(player, itemName, 1)
		if not ok then
			break
		end
		granted += 1
	end

	if granted == amount then
		reply(player, "give", string.format("%d x %s", granted, itemName), "good")
	elseif granted > 0 then
		reply(player, "give", string.format(
			"%d x %s - bag filled up, %d could not fit",
			granted, itemName, amount - granted
		), "good")
	else
		reply(player, "give", string.format("No room for %s.", itemName), "bad")
	end
end

--[[
	What each item will actually draw in its inventory slot.

	The inventory renders an item's own model wherever there is one, and falls
	back to a flat image where there is not - so the useful question is no
	longer "which items have art" but "which items have neither a model nor a
	picture", because those are the ones that come out empty.

	Grouped by what they will draw, most in need of attention last.
]]
local function printThumbnailReport()
	local rendered, imaged, empty = {}, {}, {}

	local toolsFolder = ReplicatedStorage:FindFirstChild("Tools")
	local terrainAssets = ReplicatedStorage:FindFirstChild("TerrainAssets")
	local blocksFolder = terrainAssets and terrainAssets:FindFirstChild("Blocks")

	for name, definition in pairs(ItemDefinitions) do
		if type(definition) == "table" then
			local model = (toolsFolder and toolsFolder:FindFirstChild(name))
				or (blocksFolder and blocksFolder:FindFirstChild(name))

			local override = definition.thumbnail
			local hasOverride = type(override) == "string" and override ~= ""

			local id = definition.modelId
			local hasId = (type(id) == "number" and id > 0) or (type(id) == "string" and id ~= "")

			local pose = definition.iconPose

			if hasOverride then
				table.insert(imaged, string.format("%s  <- thumbnail (forced)", name))
			elseif model then
				table.insert(rendered, if pose then string.format("%s (%s)", name, pose) else name)
			elseif hasId then
				table.insert(imaged, string.format("%s  <- modelId", name))
			elseif definition.icon then
				-- Listed as a maybe: most of the icon ids in this project are
				-- placeholders that do not resolve. The client checks each one
				-- and skips it when it fails; the server cannot check from here.
				table.insert(imaged, string.format("%s  <- icon (may not load)", name))
			else
				table.insert(empty, name)
			end
		end
	end

	table.sort(rendered)
	table.sort(imaged)
	table.sort(empty)

	print(string.format(
		"======== inventory art: %d rendered, %d flat, %d with nothing ========",
		#rendered, #imaged, #empty
	))

	if #rendered > 0 then
		print("  drawn from their model:")
		for index = 1, #rendered, 4 do
			print("    " .. table.concat({
				rendered[index] or "",
				rendered[index + 1] or "",
				rendered[index + 2] or "",
				rendered[index + 3] or "",
			}, "   "))
		end
	end

	if #imaged > 0 then
		print("  drawn from a flat image:")
		for _, line in ipairs(imaged) do
			print("    " .. line)
		end
	end

	if #empty > 0 then
		print("  NOTHING to draw - these need a model, an icon or a thumbnail:")
		for index = 1, #empty, 4 do
			print("    " .. table.concat({
				empty[index] or "", empty[index + 1] or "", empty[index + 2] or "", empty[index + 3] or "",
			}, "   "))
		end
	end

	print("==============================================================")

	return #rendered, #imaged, #empty
end

local BIOME_SEARCH_RADIUS = 4000 -- blocks
local BIOME_SEARCH_STEP = 16 -- blocks between samples on each ring

local function teleportToBlock(root, x, z)
	local studs = TerrainConfig.StudSize
	local worldX, worldZ = x * studs + studs * 0.5, z * studs + studs * 0.5
	local surfaceY = TerrainManager:GetSurfaceY(worldX, worldZ) or 0
	root.CFrame = CFrame.new(worldX, surfaceY + 6, worldZ)
end

-- To a point underground (blocks), held still until the chunk there exists,
-- or the character would fall through the hole it is put in. A far jump
-- can take a while to stream; past the deadline the character stays held
-- (safe) rather than dropped into rock that is not there yet.
local function teleportUnderground(root, x, y, z)
	local studs = TerrainConfig.StudSize
	local cx, cz = math.floor(x) // TerrainConfig.ChunkSize, math.floor(z) // TerrainConfig.ChunkSize
	root.Anchored = true
	root.CFrame = CFrame.new(x * studs, (y + 0.5) * studs, z * studs)
	task.spawn(function()
		local deadline = os.clock() + 60
		while os.clock() < deadline and not TerrainManager:GetChunk(cx, cz) do
			task.wait(0.2)
		end
		if not TerrainManager:GetChunk(cx, cz) then
			warn("[tp] the ground there has not loaded; still holding the character")
			return
		end
		task.wait(1)
		if root.Parent then
			root.Anchored = false
		end
	end)
end

-- What /tp cavebiome accepts, besides the CaveBiomeConfig keys themselves.
local CAVE_BIOME_ALIASES = {
	lush = "LushHollow", lushhollow = "LushHollow",
	mushroom = "MushroomGrotto", glowshroom = "MushroomGrotto", grotto = "MushroomGrotto", mushroomgrotto = "MushroomGrotto",
	glacial = "GlacialRift", ice = "GlacialRift", glacialrift = "GlacialRift",
	magma = "MagmaDepths", volcano = "MagmaDepths", magmadepths = "MagmaDepths",
	geode = "PrismaticGeode", prism = "PrismaticGeode", prismaticgeode = "PrismaticGeode",
	starfall = "StarfallHollow", star = "StarfallHollow", starfallhollow = "StarfallHollow",
}

--[[
	Nearest column of a biome, searched in square rings outward from the
	player. Dry land wins; a column under water is only kept as a fallback so
	a biome that is mostly lake still has an answer. Yields every few hundred
	samples - the far rings are tens of thousands of columns.
]]
-- "Ice Basin" and "icebasin" are the same place to /tp.
local function placeKey(name)
	return (string.gsub(string.lower(name), "[^%a]", ""))
end

-- With `byPlace`, `biomeName` is a placeKey and the column's PLACE is matched
-- (BiomeMap.describe) instead of its biome.
local function findNearestBiome(biomeName, fromX, fromZ, byPlace)
	local wet = nil
	-- A matching column on the place's edge, kept in case no inside one turns
	-- up within a few more rings (byPlace only).
	local edge, edgeRing = nil, nil
	local samples = 0
	local step = BIOME_SEARCH_STEP

	local function visit(x, z)
		local name, waterTop
		if byPlace then
			local _biome, place = BiomeMap.describe(x, z)
			name = placeKey(place or "")
			waterTop = 0
			if name == biomeName then
				waterTop = select(6, BiomeMap.sampleColumn(x, z))
				-- The nearest column of a place is on its edge, where the
				-- player's Place attribute (a vote over the ground around
				-- them) may well name the neighbour. Prefer one with the same
				-- place 12 blocks out on all four sides.
				if waterTop == 0 then
					for _, offset in ipairs({ { 12, 0 }, { -12, 0 }, { 0, 12 }, { 0, -12 } }) do
						local _b, near = BiomeMap.describe(x + offset[1], z + offset[2])
						if placeKey(near or "") ~= biomeName then
							edge = edge or { x, z }
							return false
						end
					end
				end
			end
		else
			local _
			_, name, _, _, _, waterTop = BiomeMap.sampleColumn(x, z)
		end
		samples += 1
		if samples % 400 == 0 then
			task.wait()
		end
		if name ~= biomeName then
			return false
		end
		if waterTop == 0 then
			return true
		end
		wet = wet or { x, z }
		return false
	end

	for ring = 0, BIOME_SEARCH_RADIUS // step do
		local r = ring * step
		-- The square ring at this radius: top and bottom rows in full, the
		-- side columns without their corners.
		local cells = {}
		if ring == 0 then
			cells[1] = { 0, 0 }
		else
			for i = -ring, ring do
				table.insert(cells, { i, -ring })
				table.insert(cells, { i, ring })
			end
			for i = -ring + 1, ring - 1 do
				table.insert(cells, { -ring, i })
				table.insert(cells, { ring, i })
			end
		end
		for _, cell in ipairs(cells) do
			local x, z = fromX + cell[1] * step, fromZ + cell[2] * step
			if visit(x, z) then
				return x, z, r
			end
		end
		if wet then
			return wet[1], wet[2], r
		end
		if edge then
			edgeRing = edgeRing or ring
			if ring - edgeRing >= 8 then
				return edge[1], edge[2], r
			end
		end
	end
	if edge then
		return edge[1], edge[2], BIOME_SEARCH_RADIUS
	end
	return nil
end

-- Named times for /time, as hours. Sunrise runs 05:00-08:00 and sunset
-- 17:00-20:00 (LightingPreset), so "dawn" and "dusk" land mid-change.
local NAMED_HOURS = {
	dawn = 6, sunrise = 6, morning = 8, day = 12, noon = 12, midday = 12,
	afternoon = 15, evening = 17.5, dusk = 19, sunset = 19, night = 22, midnight = 0,
}

-- "night", "8", "20.5" or "07:30" -> hours, or nil.
local function parseHour(word)
	if NAMED_HOURS[word] then
		return NAMED_HOURS[word]
	end
	local h, m = string.match(word, "^(%d%d?):(%d%d)$")
	if h then
		h, m = tonumber(h), tonumber(m)
		return if h <= 24 and m < 60 then h + m / 60 else nil
	end
	local number = tonumber(word)
	return if number and number >= 0 and number <= 24 then number else nil
end

local function onChatted(player, message)
	local words = string.split(string.lower(message), " ")
	local command = words[1]

	if command == "/bbstats" then
		printStats()
		reply(player, "bbstats", "Stats written to the output window.")
	elseif command == "/bbprof" then
		local argument = words[2]

		if argument == "on" then
			Profiler.setEnabled(true)
			reply(player, "Profiler", "Measuring.", "good")
		elseif argument == "off" then
			Profiler.setEnabled(false)
			reply(player, "Profiler", "Stopped.", "good")
		elseif argument == "reset" then
			Profiler.reset()
			reply(player, "Profiler", "Reset.", "good")
		else
			print(Profiler.format())
			reply(player, "Profiler", "Timings written to the output window.")
		end
	elseif command == "/give" then
		local query = words[2]
		if not query or query == "" then
			reply(player, "give", "Usage: /give <item> [count] - /give list for the names.", "bad")
		elseif query == "list" then
			printItemList()
			reply(player, "give", "Item names written to the output window.")
		else
			giveItem(player, query, words[3])
		end
	elseif command == "/bbart" then
		local rendered, imaged, empty = printThumbnailReport()
		reply(player, "bbart", string.format(
			"%d items drawn from a model, %d from an image, %d with nothing.",
			rendered, imaged, empty
		), (if empty > 0 then "bad" else "good"))
	elseif command == "/spawn" then
		local query = words[2]

		if not query or query == "" or query == "list" then
			reply(player, "spawn", "Usage: /spawn <enemy> [count].", "bad")
			reply(player, "spawn", "Available: " .. table.concat(EnemyConfig.Order, ", "))
		else
			-- Chat arrives lowercased, so "blueslime" has to find "BlueSlime".
			local resolved = nil
			for _, name in ipairs(EnemyConfig.Order) do
				if string.lower(name) == query then
					resolved = name
					break
				end
			end

			if not resolved then
				reply(player, "spawn", string.format(
					"No enemy called '%s'. Available: %s",
					query, table.concat(EnemyConfig.Order, ", ")
				), "bad")
			else
				local count, reason = EnemyService.spawnNear(player, resolved, words[3])
				if count > 0 then
					reply(player, "spawn", string.format("%d x %s", count, resolved), "good")
				else
					reply(player, "spawn", "Nothing spawned: " .. tostring(reason), "bad")
				end
			end
		end
	elseif command == "/bbface" then
		--[[
			The yaw dial.

			An imported model faces whichever way the artist left it, and
			working out which of four right angles corrects it by editing a
			config and waiting for a sync is four rebuilds. This writes the
			definition AND re-orients everything of that kind already standing
			in the world, so the answer is four chat messages instead.

			It writes EnemyConfig at runtime, which is exactly as temporary as
			it sounds: the number that survives a restart is the one you then
			put in `modelRotation`, and the reply says so.
		]]
		-- Chat arrives lowercased, so "slimeemperor" has to find "SlimeEmperor",
		-- exactly as /spawn does above.
		local query = words[2]
		local name = nil

		for _, candidate in ipairs(EnemyConfig.Order) do
			if query and string.lower(candidate) == query then
				name = candidate
				break
			end
		end

		local degrees = tonumber(words[3])
		local definition = name and EnemyConfig.Definitions[name]

		if not definition or not degrees then
			reply(player, "bbface", string.format(
				"Usage: /bbface <enemy> <degrees>. Available: %s",
				table.concat(EnemyConfig.Order, ", ")
			), "bad")
		else
			definition.modelRotation = Vector3.new(0, degrees, 0)

			local turned = 0
			for _, model in ipairs(EnemyService.allOf(name)) do
				EnemyService.reorient(model, definition.modelRotation)
				turned += 1
			end

			reply(player, "bbface", string.format(
				"%s turned to %d degrees on %d in the world. Keep it by putting "
					.. "modelRotation = Vector3.new(0, %d, 0) in EnemyConfig.",
				name, degrees, turned, degrees
			), "good")
		end
	elseif command == "/time" then
		local argument = words[2]
		if not argument or argument == "" then
			reply(player, "time", "It is " .. WorldClock.format(WorldClock.minutes()) .. " in every server. /time <day|night|morning|dusk|hour>.")
			return
		end
		local hour = parseHour(argument)
		if not hour then
			reply(player, "time", "Usage: /time day, night, morning, dusk, noon, midnight, dawn, evening, an hour (0-24) or 07:30.", "bad")
			return
		end
		local _, note = WorldClock.setHour(hour)
		reply(player, "time", string.format(
			"Time set to %s in every server%s.", WorldClock.format(hour * 60), if note then " (" .. note .. ")" else ""
		), "good")
	elseif command == "/weather" then
		local argument = words[2]
		if argument == "on" or argument == "off" or argument == "auto" then
			WeatherService.setOverride(if argument == "auto" then nil else argument == "on")
		end
		reply(player, "weather", string.format(
			"%s here (%s). Next roll in %d s. /weather on, off or auto.",
			if WeatherService.isStorm() then "A storm is on" else "Clear skies",
			if argument == "on" or argument == "off" then "forced in this server only" else "rolled from the world clock",
			math.floor(WeatherService.secondsLeft())
		), if argument and argument ~= "" and argument ~= "on" and argument ~= "off" and argument ~= "auto" then "bad" else nil)
	elseif command == "/god" then
		--[[
			Toggled rather than set, and reported either way.

			An invulnerability you can turn on but have to remember the syntax
			to turn off is one you leave on by accident and then wonder why the
			boss feels easy. It also clears itself when the player leaves - see
			CombatService.setInvulnerable.
		]]
		local on = CombatService.setInvulnerable(player, not CombatService.isInvulnerable(player))

		reply(player, "god", if on
			then "God mode: invulnerable, unlimited mana and no ability cooldowns. Type /god again to switch it off."
			else "Mortal again.", if on then "good" else nil)
	elseif command == "/bosshp" then
		local percent = tonumber(words[2])
		if not percent then
			reply(player, "bosshp", "Usage: /bosshp <percent>, e.g. /bosshp 45.", "bad")
			return
		end
		local touched = 0
		for _, name in ipairs(EnemyConfig.Order) do
			local definition = EnemyConfig.Definitions[name]
			if definition and definition.boss then
				for _, model in ipairs(EnemyService.allOf(name)) do
					local _, health, maxHealth = EnemyService.describe(model)
					local goal = maxHealth * math.clamp(percent, 1, 100) / 100
					if health and health > goal then
						EnemyService.damage(model, health - goal)
						touched += 1
					end
				end
			end
		end
		reply(player, "bosshp", string.format("%d boss(es) brought down to %d%%.", touched, percent), "good")
	elseif command == "/signus" then
		local spell = words[2]
		local models = EnemyService.allOf("Signus")
		for _, model in ipairs(models) do
			model:SetAttribute("SignusCast", spell)
		end
		reply(player, "signus", string.format("%d Signus will cast '%s' next.", #models, tostring(spell)),
			if #models > 0 then "good" else "bad")
	elseif command == "/bbstorage" then
		-- Studio only: in a live server this would be free paid slots.
		if not RunService:IsStudio() then
			reply(player, "bbstorage", "Only in Studio.", "bad")
		elseif words[2] == "buy" then
			local granted = AbilityLoadout.grantStoragePurchase(player, { PurchaseId = "studio-" .. os.time() .. "-" .. math.random(1e6) })
			reply(player, "bbstorage", if granted then "Purchase granted and saved." else "Not granted: save not ready or failed.",
				if granted then "good" else "bad")
		elseif words[2] == "reset" then
			local reset = AbilityLoadout.resetStoragePurchases(player)
			reply(player, "bbstorage", if reset then "Storage purchases set back to none." else "Not reset: save not ready or failed.",
				if reset then "good" else "bad")
		else
			reply(player, "bbstorage", "Usage: /bbstorage buy | reset", "bad")
		end
	elseif command == "/wish" then
		-- Studio only: free stars on a live server would be free wishes.
		local value = tonumber(words[3])
		if not RunService:IsStudio() then
			reply(player, "wish", "Only in Studio.", "bad")
		elseif words[2] == "stars" and value then
			local WishService = require(ServerScriptService:WaitForChild("WishService"))
			local done = WishService.debugSet(player, words[2], value)
			reply(player, "wish", if done then string.format("%s set to %d.", words[2], value) else "Your save has not loaded.",
				if done then "good" else "bad")
		else
			reply(player, "wish", "Usage: /wish stars <n>", "bad")
		end
	elseif command == "/coins" then
		-- Studio only, like /wish: free coins on a live server would be free wares.
		local value = math.floor(tonumber(words[2]) or 0)
		if not RunService:IsStudio() then
			reply(player, "coins", "Only in Studio.", "bad")
		elseif value > 0 then
			local CoinService = require(ServerScriptService:WaitForChild("CoinService"))
			local done = CoinService.add(player, value)
			reply(player, "coins", if done then string.format("+%d coins.", value) else "Your save has not loaded.",
				if done then "good" else "bad")
		else
			reply(player, "coins", "Usage: /coins <n>", "bad")
		end
	elseif command == "/givewishes" or command == "/givewish" then
		-- Adds rather than sets, through WishService.award, so the stars land
		-- in the recipient's save with a toast on their screen.
		local amount = math.floor(tonumber(words[2]) or 0)
		local query = words[3]
		if amount < 1 or amount > 10000 then
			reply(player, "givewishes", "Usage: /givewishes <1-10000> [player | all]", "bad")
		else
			local WishService = require(ServerScriptService:WaitForChild("WishService"))
			local targets = {}
			if not query then
				targets = { player }
			elseif query == "all" then
				targets = Players:GetPlayers()
			else
				for _, other in ipairs(Players:GetPlayers()) do
					local name, shown = string.lower(other.Name), string.lower(other.DisplayName)
					if string.sub(name, 1, #query) == query or string.sub(shown, 1, #query) == query then
						table.insert(targets, other)
					end
				end
			end
			if #targets == 0 then
				reply(player, "givewishes", "No player's name starts with '" .. query .. "'.", "bad")
			elseif #targets > 1 and query ~= "all" then
				reply(player, "givewishes", "More than one player matches '" .. query .. "'; type more of the name.", "bad")
			else
				local given = {}
				for _, target in ipairs(targets) do
					local from = if target == player then nil else player.Name
					if WishService.award(target, amount, if from then "from " .. from else "admin gift") then
						table.insert(given, target.Name)
					end
				end
				reply(player, "givewishes", if #given > 0
					then string.format("Gave %d Wish Star%s to %s.", amount, if amount == 1 then "" else "s", table.concat(given, ", "))
					else "Nobody's save has loaded yet; nothing given.",
					if #given > 0 then "good" else "bad")
			end
		end
	elseif command == "/tutorial" then
		if words[2] == "log" then
			-- What TutorialTelemetry sent this server (kept in Studio only).
			local lines = require(ServerScriptService:WaitForChild("TutorialTelemetry")).recent()
			for _, line in ipairs(lines) do
				print("[tutorial log]", line)
			end
			reply(player, "tutorial", string.format("%d telemetry line(s) printed to the output.", #lines), "good")
		else
			TutorialService.Reset(player)
			reply(player, "tutorial", "Tutorial restarted from the first step. /tutorial log prints telemetry.", "good")
		end
	elseif command == "/despawn" then
		local removed = EnemyService.despawnAll()
		reply(player, "despawn", string.format(
			"Removed %d enem%s.", removed, if removed == 1 then "y" else "ies"
		), (if removed > 0 then "good" else nil))
	elseif command == "/bbvd" then
		local requested = tonumber(words[2])
		if not requested then
			reply(player, "bbvd", string.format(
				"Default view distance is %d. Pass a number to change it for everyone.",
				TerrainManager:GetViewDistance()
			))
		else
			local applied = TerrainManager:SetViewDistance(requested)
			reply(player, "bbvd", string.format(
				"View distance now %d - %d chunks around each player.",
				applied, (2 * applied + 1) ^ 2
			), "good")
		end
	elseif command == "/bbreveal" then
		-- all: draw every cave as before; auto: only those somebody can see.
		local mode = TerrainManager:SetCaveRevealMode(if words[2] == "all" then "all" else "auto")
		reply(player, "bbreveal", "Caves drawn: " .. mode .. ".", "good")
	elseif command == "/bbregen" then
		-- /bbregen            what regeneration is tracking
		-- /bbregen <seconds>  both timers for this server, to watch it happen
		local seconds = tonumber(words[2])
		if seconds then
			TerrainManager:SetRegenerationTimers(seconds, seconds)
		end
		local stats = TerrainManager:GetStats()
		local regen, ores = stats.regeneration, stats.oreDepletion
		reply(player, "bbregen", string.format(
			"%s: %d changed chunks, %d reset (%d rebuilt in view), timers %ds starter / %ds wild, %d ores depleted.",
			if regen.active then "On" else "Off", regen.changedChunks, regen.resets, regen.rebuiltLoaded,
			regen.starterSeconds, regen.wildSeconds, ores.depletedOres
		), (if seconds then "good" else nil))
	elseif command == "/bbbench" then
		if TerrainBench.isRunning() then
			reply(player, "bbbench", "Already running.", "bad")
			return
		end

		local options = {}
		local distances = {}

		for index = 2, #words do
			local word = words[index]
			if word == "quick" then
				options.quick = true
			else
				local number = tonumber(word)
				if number then
					table.insert(distances, math.clamp(math.floor(number), 0, 12))
				end
			end
		end

		if #distances > 0 then
			options.viewDistances = distances
		end

		-- Spawned, not called: the sweep takes minutes and yields constantly,
		-- and the chat handler is not somewhere to block for that long.
		task.spawn(TerrainBench.run, options)
		reply(player, "bbbench", "Started. Results land in the output window.", "good")
	elseif command == "/coords" then
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if not root then
			reply(player, "coords", "No character.", "bad")
		else
			-- Spawn sits on the world origin, so blocks from spawn is just the
			-- position in blocks.
			local studs = TerrainConfig.StudSize
			local p = root.Position
			local x, y, z = math.floor(p.X / studs), math.floor(p.Y / studs), math.floor(p.Z / studs)
			reply(player, "coords", string.format(
				"X %d, Y %d, Z %d (blocks). %d blocks from spawn.",
				x, y, z, math.floor(math.sqrt(x * x + z * z))
			))
		end
	elseif command == "/tp" then
		local argument = words[2]
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		local studs = TerrainConfig.StudSize

		local biomeName = nil
		for _, candidate in ipairs(BiomeConfig.Order) do
			if argument and string.lower(candidate) == argument then
				biomeName = candidate
				break
			end
		end

		if not root then
			reply(player, "tp", "No character.", "bad")
		elseif argument == "cave" or argument == "caves" then
			if not TerrainManager:CavesEnabled() then
				reply(player, "tp", "Caves are off in this place.", "bad")
				return
			end
			local category = nil
			for _, name in ipairs(CaveMap.Categories) do
				if words[3] == string.lower(name) then
					category = name
				end
			end
			local plan = CaveMap.findNearestPlan(
				math.floor(root.Position.X / studs), math.floor(root.Position.Z / studs), 1500, category
			)
			if not plan then
				reply(player, "tp", "No cave plan within 1500 blocks.", "bad")
			elseif words[3] == "inside" or words[4] == "inside" then
				-- Straight to the cave's hub, underground: most of the deep ones
				-- have no mouth.
				teleportUnderground(root, plan.hubX, plan.hubY, plan.hubZ)
				reply(player, "tp", string.format(
					"Inside %s cave %s (%s), %d blocks down. %d blocks of tunnel, %d mouth(s), %d link(s), %d shaft(s).",
					string.lower(plan.category), plan.id, plan.biome, math.floor(plan.originY - plan.hubY),
					math.floor(plan.length), #plan.entrances, plan.links, plan.shafts
				), "good")
			else
				local x, z = plan.originX, plan.originZ
				if plan.entrance then
					x, z = plan.entrance.x, plan.entrance.z
				end
				teleportToBlock(root, x, z)
				reply(player, "tp", string.format(
					"Teleported to %s cave %s (%s), %s.", string.lower(plan.category), plan.id, plan.biome,
					if plan.entrance then "at its mouth" else "above its origin (no mouth; dig down)"
				), "good")
			end
		elseif argument == "structure" or argument == "structures" then
			if not Landmarks.isReady() then
				reply(player, "tp", "There are no structures in this place.", "bad")
				return
			end
			local inside = words[3] == "inside" or words[4] == "inside"
			local wanted = if words[3] ~= "inside" then words[3] else nil
			reply(player, "tp", "Searching for " .. (wanted or "a structure") .. "...")
			task.spawn(function()
				local fromX = math.floor(root.Position.X / studs)
				local fromZ = math.floor(root.Position.Z / studs)
				local steps = 0
				local site = Landmarks.findNearest(fromX, fromZ, wanted, 5000, function()
					steps += 1
					if steps % 80 == 0 then
						task.wait()
					end
				end)
				if not site then
					reply(player, "tp", "None found. /tp structure [small|large|farmhold|camp|observatory|caravan|frostwatch|expedition|conservatory|pearlcircle|reliquary|marrowpit|cloister|waystone|cavesmall|cavemid|mine|mineshaft|minersoutpost|sunkenshrine|smugglersden] [inside]", "bad")
				elseif root.Parent and site.cave then
					if site.headframe and not inside then
						local frame = site.headframe
						teleportToBlock(root, frame.wx + 4, frame.wz)
						reply(player, "tp", string.format("Teleported to the headframe of %s (%s) at X %d, Z %d.", site.kind.name, site.kind.biome, frame.wx, frame.wz), "good")
					else
						teleportUnderground(root, site.x + 0.5, site.floor, site.z + 0.5)
						reply(player, "tp", string.format(
							"Teleported into %s (%s) at X %d, Z %d, %d blocks down.", site.kind.name, site.kind.biome,
							site.x, site.z, math.floor(BiomeMap.sampleColumn(site.x, site.z) - site.floor)
						), "good")
					end
				elseif root.Parent then
					local x, z = site.x, site.z
					if not inside then
						-- The design's front is +Z, turned with the site.
						local angle = site.turn * math.pi / 2
						x += math.floor(math.sin(angle) * site.radius + 0.5)
						z += math.floor(math.cos(angle) * site.radius + 0.5)
					end
					teleportToBlock(root, x, z)
					reply(player, "tp", string.format("Teleported to %s at X %d, Z %d.", site.kind.name, site.x, site.z), "good")
				end
			end)
		elseif argument == "cavebiome" or argument == "cavebiomes" then
			local wanted = words[3] and CAVE_BIOME_ALIASES[placeKey(words[3])]
			if not (TerrainManager:CavesEnabled() and CaveBiomeMap.isReady()) then
				reply(player, "tp", "There are no cave biomes in this place.", "bad")
			elseif words[3] == "count" then
				reply(player, "tp", "Counting this seed's cave biomes...")
				task.spawn(function()
					local counts = CaveBiomeMap.census(function()
						task.wait()
					end)
					local lines = {}
					for name, count in pairs(counts) do
						table.insert(lines, string.format("%s %d", name, count))
					end
					table.sort(lines)
					reply(player, "tp", "Cave biomes on this seed: " .. table.concat(lines, ", ") .. ".", "good")
				end)
			elseif words[3] and not wanted then
				reply(player, "tp", "Usage: /tp cavebiome [lush|mushroom|glacial|magma|geode|starfall|count]", "bad")
			else
				reply(player, "tp", "Searching for " .. (wanted or "a cave biome") .. "...")
				task.spawn(function()
					local fromX = math.floor(root.Position.X / studs)
					local fromZ = math.floor(root.Position.Z / studs)
					local zone = CaveBiomeMap.findNearest(wanted, fromX, fromZ, 2 * TerrainConfig.WorldRadiusBlocks, function()
						task.wait()
					end)
					if not zone then
						reply(player, "tp", "No " .. (wanted or "cave biome") .. " on this seed.", "bad")
					elseif root.Parent then
						teleportUnderground(root, zone.hubX, zone.hubY, zone.hubZ)
						local hubX, hubZ = math.floor(zone.hubX), math.floor(zone.hubZ)
						reply(player, "tp", string.format(
							"Inside %s: a %s cave under %s at X %d, Z %d, %d blocks down.",
							zone.biome, string.lower(zone.category), zone.surface,
							hubX, hubZ, math.floor(BiomeMap.sampleColumn(hubX, hubZ) - zone.hubY)
						), "good")
					end
				end)
			end
		elseif tonumber(argument) and tonumber(words[3]) then
			-- Block coordinates, as the review notes and /where give them.
			local x, z = math.floor(tonumber(argument)), math.floor(tonumber(words[3]))
			teleportToBlock(root, x, z)
			local ok, biome, place = pcall(BiomeMap.describe, x, z)
			reply(player, "tp", string.format(
				"Teleported to X %d, Z %d (%s).", x, z,
				if ok then string.format("%s, %s", tostring(biome), tostring(place)) else "unknown ground"
			), "good")
		elseif argument == "place" then
			local wanted = placeKey(table.concat(words, " ", 3))
			if PlaceConfig.isIsland() or wanted == "" then
				reply(player, "tp", "Usage: /tp place <name>, e.g. /tp place ice basin, /tp place corrupted dunes, /tp place lake.", "bad")
			else
				reply(player, "tp", "Searching for that place...")
				task.spawn(function()
					local fromX = math.floor(root.Position.X / studs)
					local fromZ = math.floor(root.Position.Z / studs)
					local x, z, distance = findNearestBiome(wanted, fromX, fromZ, true)
					if not x then
						reply(player, "tp", string.format("No such place within %d blocks.", BIOME_SEARCH_RADIUS), "bad")
					elseif root.Parent then
						teleportToBlock(root, x, z)
						local _biome, place = BiomeMap.describe(x, z)
						reply(player, "tp", string.format(
							"Teleported to %s at X %d, Z %d (about %d blocks away).", tostring(place), x, z, distance
						), "good")
					end
				end)
			end
		elseif biomeName then
			if PlaceConfig.isIsland() then
				reply(player, "tp", "There are no biomes to search in the Island place.", "bad")
				return
			end
			reply(player, "tp", "Searching for " .. biomeName .. "...")
			-- Spawned: a far biome is thousands of samples, too long to block chat.
			task.spawn(function()
				local fromX = math.floor(root.Position.X / studs)
				local fromZ = math.floor(root.Position.Z / studs)
				local x, z, distance = findNearestBiome(biomeName, fromX, fromZ)
				if not x then
					reply(player, "tp", string.format(
						"No %s within %d blocks.", biomeName, BIOME_SEARCH_RADIUS
					), "bad")
				elseif root.Parent then
					teleportToBlock(root, x, z)
					reply(player, "tp", string.format(
						"Teleported to %s at X %d, Z %d (about %d blocks away).", biomeName, x, z, distance
					), "good")
				end
			end)
		else
			reply(player, "tp", string.format(
				"Usage: /tp <biome>, /tp place <name>, /tp <x> <z> (blocks), /tp cave [small|network|large|colossal] [inside] or /tp cavebiome [lush|mushroom|glacial|magma|geode|starfall|count]. Biomes: %s",
				table.concat(BiomeConfig.Order, ", ")
			), if argument == "list" then nil else "bad")
		end
	elseif command == "/seed" then
		local raw = string.match(message, "^%S+%s+(.-)%s*$")
		if not raw or raw == "" then
			reply(player, "seed", string.format("This world's seed is %d. /seed <number or text> loads another.", BiomeMap.getStats().seed))
		elseif PlaceConfig.isIsland() then
			reply(player, "seed", "Islands keep their seed.", "bad")
		else
			raw = string.gsub(raw, '^"(.*)"$', "%1")
			local seed = tonumber(raw)
			if not seed then
				-- Text seeds: the same text always makes the same world.
				seed = 0
				for i = 1, #raw do
					seed = (seed * 31 + string.byte(raw, i)) % 2147483647
				end
			end
			seed = math.floor(math.abs(seed)) % 2147483647
			reply(player, "seed", "Loading seed " .. seed .. "...")
			task.spawn(function()
				local oldY = TerrainManager:GetSurfaceY(0, 0) or 0
				EnemyService.despawnAll()
				TerrainManager:Reseed(seed)
				-- The village and the spawn stand on the plateau at the origin:
				-- lift (or lower) them onto the new ground.
				local shift = Vector3.new(0, (TerrainManager:GetSurfaceY(0, 0) or oldY) - oldY, 0)
				local hub = workspace:FindFirstChild("StarfallHub")
				if hub then
					hub:PivotTo(hub:GetPivot() + shift)
				end
				local spawn = workspace:FindFirstChildOfClass("SpawnLocation")
				if spawn then
					spawn.CFrame += shift
					local studs = TerrainConfig.StudSize
					local at = spawn.Position + Vector3.new(0, 5, 0)
					for _, other in ipairs(Players:GetPlayers()) do
						local root = other.Character and other.Character:FindFirstChild("HumanoidRootPart")
						if root then
							teleportUnderground(root, at.X / studs, at.Y / studs - 0.5, at.Z / studs)
						end
					end
				end
				reply(player, "seed", "Now on seed " .. seed .. ".", "good")
			end)
		end
	elseif command == "/where" then
		-- Seed, block coordinates, biome and place: what a review note needs.
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if not root or PlaceConfig.isIsland() then
			reply(player, "where", "No character, or not in the open world.", "bad")
		else
			local studs = TerrainConfig.StudSize
			local x, z = math.floor(root.Position.X / studs), math.floor(root.Position.Z / studs)
			local ok, biome, place = pcall(BiomeMap.describe, x, z)
			local stats = BiomeMap.getStats()
			local caveBiome = player:GetAttribute("CaveBiome")
			reply(player, "where", string.format(
				"Seed %d, X %d, Z %d (blocks), height %d. %s, %s%s.",
				stats.seed, x, z, math.floor(root.Position.Y / studs),
				if ok then tostring(biome) else "?", if ok then tostring(place) else "?",
				if caveBiome then ", in the " .. caveBiome else ""
			))
		end
	elseif command == "/bbstructures" then
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if not Landmarks.isReady() then
			reply(player, "bbstructures", "There are no structures in this place.", "bad")
		elseif words[2] == "missing" then
			reply(player, "bbstructures", string.format("%d structure blocks still to make (Output has the list).", LandmarkAudit.missing()))
		elseif root then
			reply(player, "bbstructures", "Auditing structures...")
			task.spawn(function()
				local studs = TerrainConfig.StudSize
				local report = LandmarkAudit.run(math.floor(root.Position.X / studs), math.floor(root.Position.Z / studs))
				reply(player, "bbstructures", string.format(
					"%d large and %d small nearby, %d problem(s). Output has the report.",
					report.large, report.small, report.problems
				), if report.problems == 0 then "good" else "bad")
			end)
		end
	elseif command == "/bbcaves" then
		local argument = words[2]
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")

		if not TerrainManager:CavesEnabled() then
			reply(player, "bbcaves", "Caves are off in this place.", "bad")
		elseif argument == "here" then
			if not root then
				reply(player, "bbcaves", "No character.", "bad")
			else
				reply(player, "bbcaves", CaveAudit.describe(root.Position))
			end
		elseif argument == "edit" then
			local ok, outcome = CaveAudit.editRoundTrip(player)
			reply(player, "bbcaves", outcome, if ok then "good" else "bad")
		else
			-- Spawned: the audit carves a few dozen chunks and walks every
			-- plan cell in the world, which is a second or two of work.
			task.spawn(function()
				local report = CaveAudit.printReport()
				reply(player, "bbcaves", CaveAudit.summarise(report), if report.errors == 0 then "good" else "bad")
			end)
		end
	elseif command == "/bbinv" then
		local argument = words[2]

		if argument == "save" then
			local inv = InventoryService.GetInventory(player)
			if not inv then
				reply(player, "bbinv", "No inventory registered yet.", "bad")
				return
			end

			local ok, err = InventoryStore.save(player, inv, "manual")
			if ok then
				reply(player, "bbinv", "Saved.", "good")
			else
				reply(player, "bbinv", "Save refused: " .. tostring(err), "bad")
			end
		elseif argument == "wipe" then
			local ok, err = InventoryStore.wipe(player)
			if not ok then
				reply(player, "bbinv", "Wipe failed: " .. tostring(err), "bad")
				return
			end

			-- Reset the live bag too. Wiping only the record would be undone by
			-- the next save, which writes whatever is still in memory.
			local fresh = InventoryStore.buildDefault()
			InventoryService.Register(player, fresh)
			InventoryService.SaveAndSync(player)
			reply(player, "bbinv", "Save deleted and inventory reset to default.", "good")
		else
			local slots, why = printInventory(player)
			if slots then
				reply(player, "bbinv", string.format(
					"%d occupied slot(s) would be written. Detail in the output window.", slots
				))
			else
				reply(player, "bbinv", "Nothing to save: " .. why .. ".", "bad")
			end
		end
	end
end

local function watch(player)
	if not Permissions.isAdmin(player) then
		return
	end

	player.Chatted:Connect(function(message)
		local ok, err = pcall(onChatted, player, message)
		if not ok then
			warn("[DebugConsole]", err)
		end
	end)
end

--[[
	Players already in the game as well as those still to come. This script
	requires most of the server before it reaches this line, so in Studio the
	player has usually joined by then - PlayerAdded alone never fired for them,
	and every command in this file silently did nothing. Spawned because
	isAdmin can ask the web for a group rank, and one slow answer should not
	hold up the next player.
]]
Players.PlayerAdded:Connect(watch)
for _, player in ipairs(Players:GetPlayers()) do
	task.spawn(watch, player)
end
