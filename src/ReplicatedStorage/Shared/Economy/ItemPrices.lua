--[[
	ItemPrices

	What the village Shopkeeper pays for an item, and what he sells his few
	essentials for. Shared, so the sell window can say the price BEFORE the
	player sells; the server (ShopkeeperService, not written yet) checks again.

	  ItemPrices.sellPrice(itemName) -> coins per item (0 = he won't take it)
	  ItemPrices.Stock                -> { { item, price } } in display order

	A SELL PRICE, in order:
	  1. ItemPrices.Sell[itemName], when set (junk he pays nothing for).
	  2. Not sellable at all: rarity "Unobtainable" (test and dev items).
	  3. floor(value * rate): ItemDefinitions `value`, or the rarity default
	     when an item has none; rate is DecorRate for placeables, else SellRate.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ItemDefinitions = require(ReplicatedStorage:WaitForChild("ItemDefinitions"))

local ItemPrices = {}

-- Half an item's value: coal (value 2) sells for 1.
ItemPrices.SellRate = 0.5
-- Crafted placeables pay less, so crafting furniture from free wood is not a mint.
ItemPrices.DecorRate = 0.25

-- The value of an item that has no `value` of its own.
ItemPrices.DefaultValue = { Common = 2, Uncommon = 8, Rare = 30, Epic = 100, Legendary = 300 }

-- Explicit sell prices. 0 = "not worth a coin to me".
ItemPrices.Sell = {
	Dirt = 0, Grass = 0, Sand = 0, Snow = 0, Stone = 0, Cobblestone = 0,
	Wood = 0, Stick = 0, WoodPlank = 0, Gel = 0, Wheat = 0,
}

-- What he sells. Always more than he pays (coal: buys at 1, sells at 5).
ItemPrices.Stock = {
	{ item = "Coal", price = 5 },
	{ item = "CopperOre", price = 8 },
	{ item = "CopperIngot", price = 14 },
	{ item = "Herb", price = 6 },
	{ item = "Bottle", price = 5 },
	{ item = "HealthPotion", price = 40 },
}

function ItemPrices.sellPrice(itemName: string): number
	local def = ItemDefinitions[itemName]
	if not def then
		return 0
	end
	local fixed = ItemPrices.Sell[itemName]
	if fixed then
		return fixed
	end
	if def.rarity == "Unobtainable" or def.catalogOnly or def.sellable == false then
		return 0
	end
	local value = tonumber(def.value) or ItemPrices.DefaultValue[def.rarity] or 2
	local rate = if def.decor or def.classification == "Workbench" then ItemPrices.DecorRate else ItemPrices.SellRate
	return math.max(0, math.floor(value * rate))
end

function ItemPrices.buyPrice(itemName: string): number?
	for _, entry in ipairs(ItemPrices.Stock) do
		if entry.item == itemName then
			return entry.price
		end
	end
	return nil
end

-- Every stocked item must cost more than he pays for it, or it is a coin loop.
for _, entry in ipairs(ItemPrices.Stock) do
	if entry.price <= ItemPrices.sellPrice(entry.item) then
		warn(string.format("[ItemPrices] %s sells for %d but is bought back for %d", entry.item, entry.price, ItemPrices.sellPrice(entry.item)))
	end
end

return ItemPrices
