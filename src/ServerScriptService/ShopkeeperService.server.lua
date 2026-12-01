--[[
	ShopkeeperService

	The village Shopkeeper, server side: coins, selling to him, buying his
	essentials. Prices are Shared.Economy.ItemPrices; the window is
	StarterPlayerScripts.ShopkeeperClient.

	  ShopkeeperRequest (RemoteFunction)
	      ("state")               -> state
	      ("sell", item, count)   -> { ok, message, state }
	      ("buy", item, count)    -> { ok, message, state }

	  state = { coins, sell = { { item, count, price } }, stock = { { item, price } } }

	The client is told prices so it can say them first; every number is worked
	out again here. A sale takes only from the ordinary bag and hotbar slots,
	never worn gear or the bin, and pays only what was actually taken.

	COINS are CoinService's (saved with the inventory, mirrored to the player
	attribute `Coins`).
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared:WaitForChild("Net"):WaitForChild("Remotes"))
local ItemPrices = require(Shared:WaitForChild("Economy"):WaitForChild("ItemPrices"))
local ItemDefinitions = require(ReplicatedStorage:WaitForChild("ItemDefinitions"))
local InventoryConstants = require(ReplicatedStorage:WaitForChild("InventoryConstants"))

local InventoryService = require(ServerScriptService:WaitForChild("InventoryService"))
local CoinService = require(ServerScriptService:WaitForChild("CoinService"))

local Request = Remotes.ensure("ShopkeeperRequest", "RemoteFunction")

-- How far from the Shopkeeper a trade is accepted (his prompt reaches 12).
local REACH = 24
local COOLDOWN = 0.15
-- The most of one item one buy may ask for.
local MAX_BUY = 999

local last = {}

local function shopkeeperRoot()
	local hub = workspace:FindFirstChild("StarfallHub")
	local keeper = hub and hub:FindFirstChild("Shopkeeper")
	return keeper and (keeper:FindFirstChild("HumanoidRootPart") or keeper.PrimaryPart)
end

local function inReach(player)
	local root = shopkeeperRoot()
	local body = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	return root ~= nil and body ~= nil and (root.Position - body.Position).Magnitude <= REACH
end

-- The ordinary slots, bag before hotbar: what a sale takes from, in order.
local function sellSlots()
	local slots = {}
	for index = InventoryConstants.SlotCount, 1, -1 do
		if InventoryConstants.isGeneralSlot(index) then
			table.insert(slots, index)
		end
	end
	return slots
end
local SELL_SLOTS = sellSlots()

local function bagCounts(inventory)
	local counts, order = {}, {}
	for _, index in ipairs(SELL_SLOTS) do
		local name, count = inventory:GetSlot(index)
		if name and count > 0 then
			if not counts[name] then
				table.insert(order, name)
			end
			counts[name] = (counts[name] or 0) + count
		end
	end
	return counts, order
end

local function state(player)
	local inventory = InventoryService.GetInventory(player)
	local sell = {}
	if inventory then
		local counts, order = bagCounts(inventory)
		for _, name in ipairs(order) do
			table.insert(sell, { item = name, count = counts[name], price = ItemPrices.sellPrice(name) })
		end
		-- Worth most first, junk last.
		table.sort(sell, function(a, b)
			if a.price ~= b.price then
				return a.price > b.price
			end
			return a.item < b.item
		end)
	end
	local stock = {}
	for _, entry in ipairs(ItemPrices.Stock) do
		table.insert(stock, { item = entry.item, price = entry.price })
	end
	return { coins = CoinService.get(player) or 0, sell = sell, stock = stock }
end

local function ready(player)
	return CoinService.isReady(player)
		and InventoryService.GetInventory(player) ~= nil
		and not InventoryService.IsLoading(player)
end

local function itemLabel(name)
	local def = ItemDefinitions[name]
	return def and def.displayName or name
end

local function sell(player, item, count)
	local price = ItemPrices.sellPrice(item)
	if price <= 0 then
		return { ok = false, message = "Not worth a coin to me, friend." }
	end
	local inventory = InventoryService.GetInventory(player)
	local counts = bagCounts(inventory)
	local have = counts[item] or 0
	count = math.min(count, have)
	if count <= 0 then
		return { ok = false, message = "You don't have any of that." }
	end

	local remaining = count
	for _, index in ipairs(SELL_SLOTS) do
		local name, slotCount = inventory:GetSlot(index)
		if name == item then
			local take = math.min(slotCount, remaining)
			inventory:SetSlot(index, if take == slotCount then nil else name, slotCount - take)
			remaining -= take
			if remaining <= 0 then
				break
			end
		end
	end
	local sold = count - remaining
	CoinService.add(player, sold * price)
	InventoryService.SaveAndSync(player)
	local earned = sold * price
	return { ok = true, message = string.format("Sold %d %s for %d %s.", sold, itemLabel(item), earned, if earned == 1 then "coin" else "coins") }
end

local function buy(player, item, count)
	local price = ItemPrices.buyPrice(item)
	if not price then
		return { ok = false, message = "I don't sell that." }
	end
	local cost = price * count
	if (CoinService.get(player) or 0) < cost then
		return { ok = false, message = "You can't afford that." }
	end
	if not InventoryService.CanAddItem(player, item, count) then
		return { ok = false, message = "Your bag is full." }
	end
	if not CoinService.spend(player, cost) then
		return { ok = false, message = "You can't afford that." }
	end
	local ok = InventoryService.AddItemByName(player, item, count)
	if not ok then
		CoinService.add(player, cost)
		return { ok = false, message = "Your bag is full." }
	end
	return { ok = true, message = string.format("Bought %d %s for %d %s.", count, itemLabel(item), cost, if cost == 1 then "coin" else "coins") }
end

Request.OnServerInvoke = function(player, action, item, count)
	if action == "state" then
		return state(player)
	end
	if os.clock() - (last[player] or -10) < COOLDOWN then
		return { ok = false, message = "One at a time.", state = state(player) }
	end
	last[player] = os.clock()

	if (action ~= "sell" and action ~= "buy") or type(item) ~= "string" or not ItemDefinitions[item] then
		return { ok = false, message = "What's that?", state = state(player) }
	end
	if type(count) ~= "number" or count ~= count then
		return { ok = false, message = "How many?", state = state(player) }
	end
	count = math.clamp(math.floor(count), 1, if action == "buy" then MAX_BUY else InventoryConstants.SlotCount * 999)
	if not ready(player) then
		return { ok = false, message = "Your save is not ready. Please try again.", state = state(player) }
	end
	if not inReach(player) then
		return { ok = false, message = "Come closer to the counter.", state = state(player) }
	end

	local ok, reply = pcall(if action == "sell" then sell else buy, player, item, count)
	if not ok then
		warn("[ShopkeeperService]", reply)
		reply = { ok = false, message = "Something went wrong. Please try again." }
	end
	reply.state = state(player)
	return reply
end

Players.PlayerRemoving:Connect(function(player)
	last[player] = nil
end)
