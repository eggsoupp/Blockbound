--[[
	IslandService

	Starts the island side of whichever place this is, and answers the Island
	Settings window (the IslandSettings remote).

	  Island place   IslandLobby runs the server's six islands: plots, loading,
	                 saving, permissions. Every request goes to it.
	  World          no islands here. The one thing the window can do is take
	                 the player to a friend's island ("travel").

	  client -> server   "visit", mode            who may set foot on my island
	                     "addBuilder", id | name   may build on my island
	                     "removeBuilder", id
	                     "goTo", plot              to an island in this server
	                     "home"                    back to my own
	                     "travel", id | name       to a player's island anywhere

	The server answers in the message feed (CommandFeedback) and by changing
	the plots' attributes; nothing is sent back over the remote.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local PlaceConfig = require(Shared:WaitForChild("PlaceConfig"))
local Remotes = require(Shared:WaitForChild("Net"):WaitForChild("Remotes"))

local Settings = Remotes.ensure("IslandSettings", "RemoteEvent")

if PlaceConfig.isIsland() then
	local IslandLobby = require(ServerScriptService:WaitForChild("IslandLobby"))
	IslandLobby.start()

	Settings.OnServerEvent:Connect(function(player, action, value)
		local ok, err = pcall(IslandLobby.handle, player, action, value)
		if not ok then
			warn("[IslandService] request failed:", err)
		end
	end)
	return
end

-- The world: only the trip to somebody's island.
local CommandFeedback = require(ServerScriptService:WaitForChild("CommandFeedback"))
local Travel = require(ServerScriptService:WaitForChild("Travel"))

local COOLDOWN = 2
local lastAt = {}

local function travel(player, who)
	local userId, name
	if type(who) == "number" then
		userId = who
		local ok, found = pcall(Players.GetNameFromUserIdAsync, Players, who)
		name = if ok then found else tostring(who)
	elseif type(who) == "string" then
		name = string.match(who, "^%s*@?([%w_]+)%s*$")
		if not name or #name < 3 or #name > 20 then
			CommandFeedback.tell(player, "That isn't a Roblox username.", "bad")
			return
		end
		local ok, found = pcall(Players.GetUserIdFromNameAsync, Players, name)
		if not ok or type(found) ~= "number" then
			CommandFeedback.tell(player, string.format("Couldn't find a player called %s.", name), "bad")
			return
		end
		userId = found
	else
		return
	end

	if userId == player.UserId then
		Travel.go(player, "island")
	else
		Travel.toPlayer(player, userId, name)
	end
end

Settings.OnServerEvent:Connect(function(player, action, value)
	if action ~= "travel" then
		return
	end
	local now = os.clock()
	if now - (lastAt[player] or -math.huge) < COOLDOWN then
		return
	end
	lastAt[player] = now

	local ok, err = pcall(travel, player, value)
	if not ok then
		warn("[IslandService] travel failed:", err)
	end
end)

Players.PlayerRemoving:Connect(function(player)
	lastAt[player] = nil
end)
