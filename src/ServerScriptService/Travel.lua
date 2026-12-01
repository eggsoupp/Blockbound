--[[
	Travel

	Moving a player between BlockBound's two places. One copy, used by the
	admin chat commands (TravelCommands), the tutorial's island button, the
	island recall (IslandRecall) and Island Settings.

		Travel.go(player, "island" | "world") -> true when a teleport was sent
		Travel.toPlayer(player, userId, name) -> true when a teleport was sent

	WHERE "ISLAND" IS

	Any server of the Island place. Each one is a lobby of a few players, and
	whichever a player lands in gives them a plot and puts their island on it
	(IslandLobby), so there is no particular server to find. That replaced one
	reserved server per island and the directory that said which was whose:
	when that lookup failed the player was sent straight back to the world,
	and nothing can fail to be found now.

	Travel.toPlayer is the one trip that does want a particular server: the
	one a friend's island is in. Island servers list their owners in a
	MemoryStore map for exactly that.

	WHAT A TRIP COSTS

	The player leaves this server and joins another, so everything that saves
	on leaving - their inventory, and their island if they are leaving one -
	saves on the way out exactly as it would if they had quit. The server they
	arrive at waits for those saves to land before loading them; see the
	session locks in InventoryStore and IslandStore.

	Teleports do not work in Studio. Asking for one there says so instead of
	failing silently.
]]

local MemoryStoreService = game:GetService("MemoryStoreService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")
local TeleportService = game:GetService("TeleportService")

local PlaceConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("PlaceConfig"))
local CommandFeedback = require(ServerScriptService:WaitForChild("CommandFeedback"))
local IslandSlots = require(ServerScriptService:WaitForChild("IslandSlots"))

local tell = CommandFeedback.tell

local Travel = {}

-- userId -> { job, t }: the island server each player's island is in.
-- Written by IslandLobby, which refreshes an entry at half its lifetime.
Travel.LobbyMapName = "IslandLobbies_v1"
Travel.LobbyEntrySeconds = 120

local function teleport(player, placeId, serverInstanceId): boolean
	local options = Instance.new("TeleportOptions")
	if serverInstanceId then
		options.ServerInstanceId = serverInstanceId
	end

	local ok, err = pcall(TeleportService.TeleportAsync, TeleportService, placeId, { player }, options)
	if not ok then
		tell(player, "Teleport failed: " .. tostring(err), "bad")
	end
	return ok
end

-- Whether `player` is where their island is. In an island server it always
-- is: their plot there holds whichever island they have chosen.
function Travel.onOwnIsland(_player): boolean
	return PlaceConfig.isIsland()
end

local function studioRefusal(player): boolean
	if RunService:IsStudio() then
		tell(player, "Teleports don't work in Studio. Publish the game and try this in a live server.", "bad")
		return true
	end
	return false
end

function Travel.go(player, destination: string): boolean
	if studioRefusal(player) then
		return false
	end

	if destination == "world" then
		if PlaceConfig.isWorld() then
			tell(player, "You're already in the world.", "bad")
			return false
		end
		if PlaceConfig.WorldPlaceId == 0 then
			tell(player, "The World place ID isn't set in PlaceConfig.", "bad")
			return false
		end

		tell(player, "Heading to the world...", "good")
		return teleport(player, PlaceConfig.WorldPlaceId)
	end

	if PlaceConfig.isIsland() then
		tell(player, "You're already on your island.", "bad")
		return false
	end
	if PlaceConfig.IslandPlaceId == 0 then
		tell(player, "The Island place ID isn't set in PlaceConfig.", "bad")
		return false
	end

	tell(player, if IslandSlots.count(player) > 1
		then string.format("Heading to %s...", IslandSlots.name(player, IslandSlots.active(player)))
		else "Heading to your island...", "good")

	return teleport(player, PlaceConfig.IslandPlaceId)
end

--[[
	To the island server another player's island is in. Their island must be
	standing somewhere right now - its owner on it - and that server must have
	room; whether the visitor may then set foot on the island is the owner's
	visit setting, checked there.
]]
function Travel.toPlayer(player, userId: number, name: string?): boolean
	name = name or "That player"

	local ok, entry = pcall(function()
		return MemoryStoreService:GetHashMap(Travel.LobbyMapName):GetAsync(tostring(userId))
	end)
	if not ok then
		tell(player, "Couldn't look that up just now. Try again in a moment.", "bad")
		return false
	end
	if type(entry) ~= "table" or type(entry.job) ~= "string" then
		tell(player, string.format("%s isn't on their island right now.", name), "bad")
		return false
	end
	if entry.job == game.JobId then
		tell(player, string.format("%s's island is in this server.", name))
		return false
	end
	if studioRefusal(player) then
		return false
	end

	tell(player, string.format("Heading to %s's island...", name), "good")
	return teleport(player, PlaceConfig.IslandPlaceId, entry.job)
end

return Travel
