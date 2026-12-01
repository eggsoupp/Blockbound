--[[
	CoinService

	Every player's coins: the one place they are held, saved and spent.
	The Shopkeeper pays them out and takes them for his wares
	(ShopkeeperService); the Starfall Merchant takes them for wishes
	(WishService).

		CoinService.get(player)            -> coins, or nil before the save loads
		CoinService.add(player, amount)    -> true when added
		CoinService.spend(player, amount)  -> true only when the whole amount was
		                                      there and has been taken
		CoinService.isReady(player)        -> the save is loaded and writable

	Saved as the "coins" section of InventoryStore's record, so coins share the
	inventory's session lock and autosave, and mirrored to the player attribute
	`Coins` for the UI (CoinCounter, the shop windows).
]]

local ServerScriptService = game:GetService("ServerScriptService")

local InventoryStore = require(ServerScriptService:WaitForChild("InventoryStore"))

local CoinService = {}

-- The most a save holds, so a bug or exploit cannot write a number that
-- breaks the record.
CoinService.Max = 10000000

-- player -> { coins }. Weak-keyed and never cleared on PlayerRemoving: the
-- leave save may read it after scripts' own PlayerRemoving handlers ran.
local records = setmetatable({}, { __mode = "k" })

local function set(player: Player, coins: number)
	local record = records[player]
	record.coins = math.clamp(math.floor(coins), 0, CoinService.Max)
	player:SetAttribute("Coins", record.coins)
	InventoryStore.markDirty(player)
end

function CoinService.get(player: Player): number?
	local record = records[player]
	return record and record.coins
end

function CoinService.isReady(player: Player): boolean
	return records[player] ~= nil and not InventoryStore.isReadOnly(player)
end

function CoinService.add(player: Player, amount: number): boolean
	amount = math.floor(tonumber(amount) or 0)
	if amount <= 0 or not CoinService.isReady(player) then
		return false
	end
	set(player, records[player].coins + amount)
	return true
end

function CoinService.spend(player: Player, amount: number): boolean
	amount = math.floor(tonumber(amount) or 0)
	if amount < 0 or not CoinService.isReady(player) or records[player].coins < amount then
		return false
	end
	set(player, records[player].coins - amount)
	return true
end

InventoryStore.registerSection("coins", function(player)
	local record = records[player]
	return record and { coins = record.coins } or nil
end, function(player, value)
	value = if type(value) == "table" then value else {}
	records[player] = { coins = math.clamp(math.floor(tonumber(value.coins) or 0), 0, CoinService.Max) }
	player:SetAttribute("Coins", records[player].coins)
end)

return CoinService
