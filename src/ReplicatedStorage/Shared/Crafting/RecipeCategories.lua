--[[
	RecipeCategories

	The crafting window's menu: the tabs down its left side, in order, and
	which tab a recipe sits under. A recipe goes where the item it makes
	belongs, read from that item's definition, so a new item lands in the
	right tab with no change here.

		RecipeCategories.List            the tabs, top to bottom
		RecipeCategories.of("Barrel")    -> "Furniture"

	`icon` is the item a tab is drawn with ("All" has the kit's star).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ItemDefinitions = require(ReplicatedStorage:WaitForChild("ItemDefinitions"))

local RecipeCategories = {}

RecipeCategories.All = "All"

RecipeCategories.List = {
	{ id = "All", label = "All" },
	{ id = "Tools", label = "Tools", icon = "WoodPickaxe" },
	{ id = "Weapons", label = "Weapons", icon = "WoodSword" },
	{ id = "Armour", label = "Armour", icon = "LeatherArmor" },
	{ id = "Accessories", label = "Accessories", icon = "VitalityAmulet" },
	{ id = "Blocks", label = "Blocks", icon = "StoneBricks" },
	{ id = "Stations", label = "Stations", icon = "CraftingTable" },
	{ id = "Furniture", label = "Furniture", icon = "WoodenChair" },
	{ id = "Materials", label = "Materials", icon = "IronIngot" },
	{ id = "Supplies", label = "Supplies", icon = "HealthPotion" },
}

-- ItemDefinitions classification -> tab. Anything else is a material.
local BY_CLASSIFICATION = {
	Pickaxe = "Tools",
	Tool = "Tools",
	Weapon = "Weapons",
	Armor = "Armour",
	Accessory = "Accessories",
	Block = "Blocks",
	Workbench = "Stations",
	Consumable = "Supplies",
	Food = "Supplies",
	Ammo = "Supplies",
}

function RecipeCategories.of(itemName: string): string
	local def = ItemDefinitions[itemName]
	if not def then
		return "Materials"
	end
	-- Furniture is placed like a station, but it is not one.
	if def.decor then
		return "Furniture"
	end
	return BY_CLASSIFICATION[def.classification] or "Materials"
end

return RecipeCategories
