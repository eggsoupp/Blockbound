--[[
	CraftingRecipes

	Every recipe in the game. Shared.Crafting.RecipeBook validates and indexes
	this; the server and the GUI both read it from there.

		<OutputItemName> = {
			ingredients = { <ItemName> = <count>, ... },
			station     = "CraftingTable",          -- omit for hand crafting
			output      = { item = "X", count = 4 } -- omit for 1x the key
		}

	The key is the recipe id and, by default, the item it produces. `station`
	must name a StationConfig entry; leaving it out makes the recipe craftable
	anywhere. Adding a recipe is one row - no server or GUI change - and a row
	naming something that does not exist is dropped with a warning at startup.
]]

local CraftingRecipes = {
	-- =======================================================================
	-- Hand crafting. Available anywhere, and the route to your first station.
	-- =======================================================================
	WoodPlank = {
		ingredients = { Wood = 1 },
		output = { item = "WoodPlank", count = 4 },
	},
	Stick = {
		ingredients = { WoodPlank = 2 },
		output = { item = "Stick", count = 4 },
	},
	CraftingTable = {
		ingredients = { WoodPlank = 4 },
	},

	-- =======================================================================
	-- Crafting table. Basic tools, and the rest of the stations.
	-- =======================================================================
	Cobblestone   = { ingredients = { Stone = 1 }, station = "CraftingTable" },
	StoneBricks   = {
		ingredients = { Cobblestone = 4 },
		output = { item = "StoneBricks", count = 4 },
		station = "CraftingTable",
	},
	Furnace       = { ingredients = { Cobblestone = 8 }, station = "CraftingTable" },
	BasicChest    = { ingredients = { WoodPlank = 8 }, station = "CraftingTable" },
	-- Each chest is the one below it, improved: nothing is thrown away by
	-- moving up a tier.
	RareChest     = { ingredients = { BasicChest = 1, IronIngot = 6 }, station = "Anvil" },
	LegendaryChest = { ingredients = { RareChest = 1, MythrilIngot = 4, EssenceShard = 3 }, station = "ArcaneForge" },
	Anvil         = { ingredients = { IronIngot = 5, Stone = 3 }, station = "CraftingTable" },
	AlchemyBench  = { ingredients = { WoodPlank = 4, Bottle = 2 }, station = "CraftingTable" },

	-- Basic Tools
	CopperPickaxe = { ingredients = { CopperIngot = 3, Stick = 2 }, station = "CraftingTable" },
	CopperSword   = { ingredients = { CopperIngot = 2, Stick = 1 }, station = "CraftingTable" },
	WoodAxe       = { ingredients = { WoodPlank = 3, Stick = 2 }, station = "CraftingTable" },
	WoodPickaxe   = { ingredients = { WoodPlank = 3, Stick = 2 }, station = "CraftingTable" },
	WoodSword     = { ingredients = { WoodPlank = 2, Stick = 1 }, station = "CraftingTable" },
	StonePickaxe  = { ingredients = { Cobblestone = 3, Stick = 2 }, station = "CraftingTable" },
	StoneSword    = { ingredients = { Cobblestone = 2, Stick = 1 }, station = "CraftingTable" },
	StoneAxe      = { ingredients = { Cobblestone = 3, Stick = 2 }, station = "CraftingTable" },

	-- Armor
	LeatherArmor  = { ingredients = { Leather = 6 }, station = "CraftingTable" },

	-- =======================================================================
	-- Furnace. Ore in, metal out - this is what the depth progression feeds.
	-- =======================================================================
	CopperIngot  = { ingredients = { CopperOre = 2, Coal = 1 }, station = "Furnace" },
	IronIngot    = { ingredients = { IronOre = 2, Coal = 1 }, station = "Furnace" },
	GoldIngot    = { ingredients = { GoldOre = 2, Coal = 1 }, station = "Furnace" },
	MythrilIngot = { ingredients = { MythrilOre = 2, Coal = 2 }, station = "Furnace" },
	Bottle       = { ingredients = { Sand = 3 }, station = "Furnace" },
	Sandstone    = {
		ingredients = { Sand = 4 },
		output = { item = "Sandstone", count = 4 },
		station = "Furnace",
	},

	-- The only thing magma ore is for. Fired, not smelted.
	MagmaBrick   = {
		ingredients = { MagmaOre = 1, Stone = 2 },
		output = { item = "MagmaBrick", count = 2 },
		station = "Furnace",
	},

	-- =======================================================================
	-- Anvil. Iron-tier gear, and the gateway to the arcane bench.
	-- =======================================================================
	IronPickaxe = { ingredients = { IronIngot = 3, Stick = 2 }, station = "Anvil" },
	IronSword   = { ingredients = { IronIngot = 2, Stick = 1 }, station = "Anvil" },
	IronArmor   = { ingredients = { IronIngot = 8 }, station = "Anvil" },
	GoldArmor   = { ingredients = { GoldIngot = 8 }, station = "Anvil" },
	GoldPickaxe = { ingredients = { GoldIngot = 3, Stick = 2 }, station = "Anvil" },
	GoldSword   = { ingredients = { GoldIngot = 2, Stick = 1 }, station = "Anvil" },
	ArcaneForge = { ingredients = { Stone = 8, GoldIngot = 2 }, station = "Anvil" },

	-- The Slime Emperor's summon. A hundred Gel is fifty to a hundred slimes;
	-- the gold and iron are what make it a crown and not a lump. Used on an
	-- altar (StructureConfig.Altar) - see ServerScriptService.AltarSummon.
	GelatinousCrown = {
		ingredients = { Gel = 100, GoldIngot = 10, IronIngot = 10 },
		station = "Anvil",
	},

	-- Accessories: Shared.Accessories.AccessoryCatalog, added at the bottom.

	-- =======================================================================
	-- Alchemy bench. Consumables, and the essence the deep recipes need.
	-- =======================================================================
	HealthPotion = { ingredients = { Herb = 3, Bottle = 1 }, station = "AlchemyBench" },
	ManaPotion   = { ingredients = { EssenceShard = 1, Bottle = 1 }, station = "AlchemyBench" },
	-- The potion tiers (Shared.Potions.PotionConfig): each tier brews from two of
	-- the one below and something found further out.
	LesserHealingPotion  = { ingredients = { Herb = 1, Bottle = 1 }, station = "AlchemyBench" },
	GreaterHealingPotion = { ingredients = { HealthPotion = 2, FrostShard = 1 }, station = "AlchemyBench" },
	SuperHealingPotion   = { ingredients = { GreaterHealingPotion = 2, EmberDust = 2, MythrilIngot = 1 }, station = "AlchemyBench" },
	LesserManaPotion     = { ingredients = { Mushroom = 2, Bottle = 1 }, station = "AlchemyBench" },
	GreaterManaPotion    = { ingredients = { ManaPotion = 2, MushroomGlowing = 1 }, station = "AlchemyBench" },
	SuperManaPotion      = { ingredients = { GreaterManaPotion = 2, EmberDust = 2, MythrilIngot = 1 }, station = "AlchemyBench" },
	EssenceShard = { ingredients = { MythrilOre = 1, Bottle = 1 }, station = "AlchemyBench" },

	-- =======================================================================
	-- Arcane forge. Endgame, and only reachable from the bottom of the world.
	-- =======================================================================
	MythrilSword    = { ingredients = { MythrilIngot = 5, Stick = 1 }, station = "ArcaneForge" },
	MythrilPickaxe  = { ingredients = { MythrilIngot = 4, Stick = 2 }, station = "ArcaneForge" },
	MythrilArmor    = { ingredients = { MythrilIngot = 10 }, station = "ArcaneForge" },
	VoidCore        = { ingredients = { VoidCrystal = 4, EssenceShard = 2 }, station = "ArcaneForge" },
	EnchantingTable = {
		ingredients = { Stone = 6, MythrilIngot = 2, EssenceShard = 3 },
		station = "ArcaneForge",
	},

	-- =======================================================================
	-- Enchanting table. One recipe, and it is the end of the line: the only
	-- thing a VoidCore is for, and the only pickaxe worth the walk to the
	-- bottom of the world.
	-- =======================================================================
	VoidPickaxe = {
		ingredients = { VoidCore = 1, MythrilIngot = 4, Stick = 2 },
		station = "EnchantingTable",
	},
}

-- ===========================================================================
-- Crafting parts: what the furniture and curio recipes are built from. Each
-- is one step from something a player already gathers.
-- ===========================================================================
CraftingRecipes.String = { ingredients = { Silk = 1 }, output = { item = "String", count = 3 } }
CraftingRecipes.StringFromWool = { ingredients = { Wool = 1 }, output = { item = "String", count = 2 } }
CraftingRecipes.Rope = { ingredients = { String = 3 } }
CraftingRecipes.Dye = { ingredients = { Daybloom = 1 }, output = { item = "Dye", count = 2 } }
CraftingRecipes.Clay = { ingredients = { Dirt = 2, Sand = 1 }, output = { item = "Clay", count = 2 } }
CraftingRecipes.RedCloth = { ingredients = { Wool = 2, Dye = 1 }, output = { item = "RedCloth", count = 2 }, station = "CraftingTable" }
CraftingRecipes.Canvas = { ingredients = { String = 4 }, station = "CraftingTable" }
CraftingRecipes.Glass = { ingredients = { Sand = 2 }, output = { item = "Glass", count = 2 }, station = "Furnace" }
CraftingRecipes.Wax = { ingredients = { Gel = 2 }, station = "Furnace" }
CraftingRecipes.Nails = { ingredients = { IronIngot = 1 }, output = { item = "Nails", count = 8 }, station = "Anvil" }
CraftingRecipes.Gear = { ingredients = { CopperIngot = 1 }, output = { item = "Gear", count = 2 }, station = "Anvil" }

-- Building pieces and furniture: each Shared.Building.DecorCatalog row
-- carries its own recipe.
do
	local Shared = script.Parent:WaitForChild("Shared")
	local DecorCatalog = require(Shared:WaitForChild("Building"):WaitForChild("DecorCatalog"))
	for _, entry in ipairs(DecorCatalog.Entries) do
		local recipe = entry.recipe
		if recipe and not CraftingRecipes[entry.id] then
			CraftingRecipes[entry.id] = {
				ingredients = recipe.ingredients,
				station = recipe.station,
				output = if recipe.count and recipe.count > 1 then { item = entry.id, count = recipe.count } else nil,
			}
		end
	end
end

-- Accessories: each Shared.Accessories.AccessoryCatalog row with a `craft`.
do
	local Shared = script.Parent:WaitForChild("Shared")
	local AccessoryCatalog = require(Shared:WaitForChild("Accessories"):WaitForChild("AccessoryCatalog"))
	for _, entry in ipairs(AccessoryCatalog.Entries) do
		if entry.craft then
			CraftingRecipes[entry.id] = {
				ingredients = entry.craft.ingredients,
				station = entry.craft.station,
			}
		end
	end
end

return CraftingRecipes
