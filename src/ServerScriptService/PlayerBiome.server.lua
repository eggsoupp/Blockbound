--[[
	PlayerBiome

	Publishes, on each Player, what per-player presentation needs to know
	about where they stand. The server answers because it holds the
	initialised column source; clients do not.

	  Biome  the biome name (open world only), for the sky, water and light,
	         and what gameplay keys on. A new biome must hold for two samples,
	         so walking a blended border does not flicker between skies.
	  Place  the local name of where they are (open world only): the landform
	         ("Ice Basin", "Dunes"), or "Lake", "Beach" and "Sea" where the
	         ground is one, with an infection's prefix on infected ground
	         ("Corrupted Beach"). For the biome scroll; see STABLE PLACES.
	  Depth  whole blocks between the player and the generated ground above
	         them: 0 on the surface, 5 five blocks down a cave or a shaft.
	         WorldLighting reads it to tell a cave from a tree or a roof.
	         Published in both places (the island's column source too).
	  CaveBiome  the cave biome they are in (CaveBiomeConfig: "MushroomGrotto"
	         ...), or nil. Open world only. Held for two samples like Biome.
	         WorldLighting lays its light over the cave look; BiomeScroll
	         announces it.

	STABLE PLACES

	A single column's place changes block by block along a shore: one step is
	Beach, the next Meadow, the next Sea. So the place is VOTED over the
	column under the player and a ring of eight around it, and a new winner
	has to keep winning before it is published:

	  PLACE_HOLD_SAMPLES  consecutive samples a new place must win
	  PLACE_QUICK_VOTES   ... or one fewer, when this many of the nine agree
	  PLACE_MIN_SECONDS   the least time between two changes

	Walking a shoreline therefore reads as one place until the player has
	really left it, and none of it depends on chunk edges: the vote is over
	columns, which are pure functions of position.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local TerrainShared = Shared:WaitForChild("Terrain")

local isIsland = require(Shared:WaitForChild("PlaceConfig")).isIsland()
local ColumnSource = require(TerrainShared:WaitForChild(if isIsland then "IslandShape" else "BiomeMap"))

local TerrainConfig = require(TerrainShared:WaitForChild("TerrainConfig"))
local CaveBiomeMap = require(TerrainShared:WaitForChild("CaveBiomeMap"))

local SAMPLE_INTERVAL = 1
local STUD_SIZE = TerrainConfig.StudSize
-- Depth is only told apart this far; below it every cave looks the same.
local MAX_DEPTH = 64

-- The vote: the player's column and a ring this many blocks out.
local PLACE_RING = 5
local PLACE_OFFSETS = {
	{ 0, 0 },
	{ PLACE_RING, 0 }, { -PLACE_RING, 0 }, { 0, PLACE_RING }, { 0, -PLACE_RING },
	{ PLACE_RING, PLACE_RING }, { -PLACE_RING, PLACE_RING },
	{ PLACE_RING, -PLACE_RING }, { -PLACE_RING, -PLACE_RING },
}
local PLACE_HOLD_SAMPLES = 3
local PLACE_QUICK_VOTES = 7
local PLACE_MIN_SECONDS = 4

local pending = {}
-- player -> the cave biome seen last sample, or false for none
local pendingCave = {}
-- player -> { candidate, streak, changedAt }
local placeState = {}

Players.PlayerRemoving:Connect(function(player)
	pending[player] = nil
	pendingCave[player] = nil
	placeState[player] = nil
end)

local tally = {}

-- The place most of the columns around (blockX, blockZ) agree on, and how
-- many of them do. nil until the terrain can answer.
local function votePlace(blockX, blockZ)
	local describe = ColumnSource.describe
	if not describe then
		return nil, 0
	end

	table.clear(tally)
	local best, bestVotes = nil, 0
	for _, offset in ipairs(PLACE_OFFSETS) do
		local ok, _biome, place = pcall(describe, blockX + offset[1], blockZ + offset[2])
		if not ok then
			return nil, 0
		end
		if type(place) == "string" then
			local votes = (tally[place] or 0) + 1
			tally[place] = votes
			-- Strictly more, so a tie keeps the first seen: the centre column.
			if votes > bestVotes then
				best, bestVotes = place, votes
			end
		end
	end

	return best, bestVotes
end

local function updatePlace(player, blockX, blockZ)
	local place, votes = votePlace(blockX, blockZ)
	if not place then
		return
	end

	local state = placeState[player]
	if not state then
		state = { candidate = nil, streak = 0, changedAt = 0 }
		placeState[player] = state
	end

	local current = player:GetAttribute("Place")
	if current == nil then
		player:SetAttribute("Place", place)
		state.changedAt = os.clock()
		return
	end

	if place == current then
		state.candidate = nil
		state.streak = 0
		return
	end

	if place == state.candidate then
		state.streak += 1
	else
		state.candidate = place
		state.streak = 1
	end

	local needed = if votes >= PLACE_QUICK_VOTES then PLACE_HOLD_SAMPLES - 1 else PLACE_HOLD_SAMPLES
	if state.streak >= needed and os.clock() - state.changedAt >= PLACE_MIN_SECONDS then
		player:SetAttribute("Place", place)
		state.candidate = nil
		state.streak = 0
		state.changedAt = os.clock()
	end
end

while true do
	task.wait(SAMPLE_INTERVAL)

	for _, player in Players:GetPlayers() do
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")

		if root then
			local position = root.Position
			local blockX = math.floor(position.X / STUD_SIZE)
			local blockZ = math.floor(position.Z / STUD_SIZE)

			-- pcall: the column source errors until TerrainManager has called init.
			local ok, height, biome = pcall(ColumnSource.sampleColumn, blockX, blockZ)

			if ok and type(height) == "number" then
				-- Height is the top of the solid ground in blocks; the root
				-- stands about one block above the floor it is on.
				local depth = math.clamp(height - math.floor(position.Y / STUD_SIZE), 0, MAX_DEPTH)
				if player:GetAttribute("Depth") ~= depth then
					player:SetAttribute("Depth", depth)
				end
			end

			if not isIsland and ok and type(biome) == "string" then
				if pending[player] == biome then
					player:SetAttribute("Biome", biome)
				end
				pending[player] = biome

				updatePlace(player, blockX, blockZ)

				-- pcall: an error here must not end the loop for everyone.
				local okCave, found = pcall(CaveBiomeMap.biomeAtPoint, blockX, math.floor(position.Y / STUD_SIZE), blockZ, height)
				local caveBiome = okCave and found or false
				if pendingCave[player] == caveBiome and player:GetAttribute("CaveBiome") ~= (caveBiome or nil) then
					player:SetAttribute("CaveBiome", caveBiome or nil)
				end
				pendingCave[player] = caveBiome
			end
		end
	end
end
