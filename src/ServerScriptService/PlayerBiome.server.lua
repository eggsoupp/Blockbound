--[[
	PlayerBiome

	Publishes, on each Player, what per-player presentation needs to know
	about where they stand. The server answers because it holds the
	initialised column source; clients do not.

	  Biome  the biome name (open world only), for the sky, water and light.
	         A new biome must hold for two samples, so walking a blended
	         border does not flicker between skies.
	  Depth  whole blocks between the player and the generated ground above
	         them: 0 on the surface, 5 five blocks down a cave or a shaft.
	         WorldLighting reads it to tell a cave from a tree or a roof.
	         Published in both places (the island's column source too).
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local TerrainShared = Shared:WaitForChild("Terrain")

local isIsland = require(Shared:WaitForChild("PlaceConfig")).isIsland()
local ColumnSource = require(TerrainShared:WaitForChild(if isIsland then "IslandShape" else "BiomeMap"))

local TerrainConfig = require(TerrainShared:WaitForChild("TerrainConfig"))

local SAMPLE_INTERVAL = 1
local STUD_SIZE = TerrainConfig.StudSize
-- Depth is only told apart this far; below it every cave looks the same.
local MAX_DEPTH = 64

local pending = {}

Players.PlayerRemoving:Connect(function(player)
	pending[player] = nil
end)

while true do
	task.wait(SAMPLE_INTERVAL)

	for _, player in Players:GetPlayers() do
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")

		if root then
			local position = root.Position
			-- pcall: the column source errors until TerrainManager has called init.
			local ok, height, biome = pcall(
				ColumnSource.sampleColumn,
				math.floor(position.X / STUD_SIZE),
				math.floor(position.Z / STUD_SIZE)
			)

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
			end
		end
	end
end
