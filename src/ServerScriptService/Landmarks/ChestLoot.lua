--[[
	ChestLoot

	What world chests pay out. Data and one roll; server only, so nobody's
	client knows the odds or the result before it lands.

	  ChestLoot.roll(biome, tier, random) -> { { item, amount }, ... }
	  ChestLoot.itemSources()             -> { [item] = where } (ContentAudit)

	TIERS (a design's chest spots)
	  Cache   a small structure's chest
	  Stash   a large structure's side chests
	  Hoard   the large structure's main chest, by its mini boss

	Each tier takes so many different rows from the biome's `common` list and
	so many from its `good` list. Only a Hoard rolls `gear`, and only the
	hardest places' Hoards (Crimson, Corruption, Magma Depths, Prismatic
	Geode) can give a Legendary weapon.

	The underground tables are named by the site (CaveSites `loot`): a cave
	biome's own, else Caves / DeepCaves by depth, and Mineshaft for a mine
	under no cave biome.

	NEVER Scroll Chests or anything else that grants an aspect: those come
	from the wish banner and the shop. The check at the bottom holds that.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ItemDefinitions = require(ReplicatedStorage:WaitForChild("ItemDefinitions"))

local ChestLoot = {}

ChestLoot.Forbidden = { ScrollChest = true, GelatinousCrown = true }

ChestLoot.Tiers = {
	Cache = { common = { 2, 3 }, good = { 0, 1 }, amount = 1, accessory = 0.06 },
	Stash = { common = { 2, 4 }, good = { 1, 1 }, amount = 1.3, accessory = 0.15 },
	Hoard = { common = { 3, 4 }, good = { 2, 3 }, amount = 1.8, gear = true, accessory = 0.35 },
}

local LEGENDARY = { "BloodmoonGiantSword", "DragonSword", "ValhallaAxe", "VoidReaver", "Thunderveil", "LightLance" }

-- Rows: { item, min, max, weight }. Gear: { item, weight }.
ChestLoot.Biomes = {
	Plains = {
		common = {
			{ "Wood", 4, 8, 3 }, { "Coal", 2, 5, 3 }, { "CopperOre", 3, 6, 3 }, { "Wheat", 2, 5, 2 },
			{ "Leather", 1, 3, 2 }, { "Rope", 1, 3, 1 }, { "Herb", 1, 3, 2 }, { "HealthPotion", 1, 2, 2 },
			{ "Mushroom", 1, 3, 1 }, { "Pumpkin", 1, 2, 1 },
		},
		good = {
			{ "CopperIngot", 2, 4, 3 }, { "IronOre", 2, 4, 3 }, { "HealthPotion", 2, 3, 2 },
			{ "IronIngot", 1, 2, 1 }, { "EssenceShard", 1, 2, 1 },
		},
		gearChance = 0.6,
		gear = {
			{ "Katana", 3 }, { "SteelHammer", 3 }, { "SpikedClub", 3 }, { "SteelSpear", 2 },
			{ "LeatherArmor", 2 }, { "LeatherBoots", 2 }, { "VitalityAmulet", 1 },
		},
	},

	Desert = {
		common = {
			{ "Coal", 3, 6, 2 }, { "CopperIngot", 2, 5, 3 }, { "IronOre", 2, 5, 3 }, { "Bone", 2, 4, 2 },
			{ "Rope", 1, 3, 1 }, { "RedCloth", 1, 3, 1 }, { "Glass", 2, 4, 2 }, { "HealthPotion", 1, 2, 2 },
			{ "ManaPotion", 1, 2, 1 },
		},
		good = {
			{ "IronIngot", 2, 4, 3 }, { "GoldOre", 1, 3, 2 }, { "Gear", 1, 3, 1 },
			{ "EssenceShard", 1, 2, 2 }, { "HealthPotion", 2, 4, 1 },
		},
		gearChance = 0.65,
		gear = {
			{ "SteelTomahawk", 3 }, { "Scythe", 3 }, { "IronSword", 2 }, { "SteelAxe", 2 },
			{ "IronPickaxe", 2 }, { "ManaAmulet", 1 }, { "IronArmor", 1 },
		},
	},

	Snow = {
		common = {
			{ "IronOre", 3, 6, 3 }, { "Coal", 4, 8, 2 }, { "Pelt", 1, 3, 2 }, { "Wool", 2, 4, 1 },
			{ "FrostShard", 1, 2, 2 }, { "Shiverthorn", 1, 3, 2 }, { "HealthPotion", 2, 3, 2 }, { "ManaPotion", 1, 2, 1 },
		},
		good = {
			{ "IronIngot", 3, 5, 3 }, { "GoldOre", 2, 4, 3 }, { "GoldIngot", 1, 2, 1 },
			{ "FrostShard", 2, 4, 2 }, { "EssenceShard", 2, 3, 2 },
		},
		gearChance = 0.7,
		gear = {
			{ "IronArmor", 2 }, { "HeroSword", 2 }, { "SteelGreatsword", 3 }, { "WaterSword", 2 },
			{ "GoldenSpear", 2 }, { "BattleRing", 1 }, { "SpellRing", 1 },
		},
	},

	Hallow = {
		common = {
			{ "IronIngot", 2, 5, 3 }, { "GoldOre", 2, 4, 3 }, { "Hallowlily", 1, 3, 2 }, { "Feather", 2, 4, 1 },
			{ "Silk", 1, 3, 1 }, { "HealthPotion", 2, 4, 2 }, { "ManaPotion", 2, 3, 2 },
		},
		good = {
			{ "GoldIngot", 2, 4, 3 }, { "EssenceShard", 2, 5, 3 }, { "Amethyst", 1, 3, 2 },
			{ "MythrilOre", 1, 3, 1 },
		},
		gearChance = 0.75,
		gear = {
			{ "GoldArmor", 2 }, { "GoldSword", 3 }, { "EarthSword", 2 }, { "GoldPickaxe", 2 },
			{ "MagicSword", 1 }, { "PaladinHammer", 1 }, { "SpellRing", 1 },
		},
	},

	Crimson = {
		common = {
			{ "GoldOre", 2, 5, 3 }, { "IronIngot", 3, 5, 2 }, { "BloodSac", 1, 3, 2 }, { "FleshChunk", 2, 4, 1 },
			{ "CrimsonShard", 1, 3, 2 }, { "HealthPotion", 2, 4, 2 }, { "ManaPotion", 2, 3, 1 },
		},
		good = {
			{ "GoldIngot", 2, 5, 3 }, { "MythrilOre", 2, 4, 3 }, { "MythrilIngot", 1, 2, 1 },
			{ "EssenceShard", 3, 6, 2 }, { "CrimsonShard", 2, 4, 2 },
		},
		gearChance = 0.8,
		gear = {
			{ "GoldArmor", 3 }, { "Bloodfang", 2 }, { "BloodKatana", 2 }, { "SkullSword", 2 },
			{ "FlameCurvedSword", 2 }, { "SkullScythe", 1 }, { "MythrilPickaxe", 1 }, { "MythrilArmor", 0.5 },
		},
		legendaryChance = 0.02,
		legendary = LEGENDARY,
	},

	Corruption = {
		common = {
			{ "GoldOre", 2, 5, 3 }, { "IronIngot", 3, 5, 2 }, { "VenomSac", 1, 3, 1 }, { "Ectoplasm", 1, 3, 2 },
			{ "CorruptedShard", 1, 3, 2 }, { "HealthPotion", 2, 4, 2 }, { "ManaPotion", 2, 3, 1 },
		},
		good = {
			{ "GoldIngot", 2, 5, 3 }, { "MythrilOre", 2, 4, 3 }, { "MythrilIngot", 1, 2, 1 },
			{ "EssenceShard", 3, 6, 2 }, { "VoidCrystal", 1, 1, 1 },
		},
		gearChance = 0.8,
		gear = {
			{ "GoldArmor", 3 }, { "DarkSword", 2 }, { "BlackHalberd", 2 }, { "SkullScythe", 2 },
			{ "LightningSword", 1 }, { "MythrilPickaxe", 1 }, { "MythrilArmor", 0.5 },
		},
		legendaryChance = 0.02,
		legendary = LEGENDARY,
	},

	-- Underground (the table a cave structure names: CaveSites `loot`) -----
	-- Ore, ingots and mining tools on top of the gear, each step matching
	-- its creatures' tier (BiomeProgression.EnemyScale).

	-- Plain caves above 60 blocks down: about Desert's step.
	Caves = {
		common = {
			{ "Coal", 3, 6, 3 }, { "CopperOre", 3, 6, 3 }, { "IronOre", 2, 4, 2 }, { "Cobblestone", 4, 8, 1 },
			{ "Rope", 1, 3, 1 }, { "Bone", 1, 3, 1 }, { "HealthPotion", 1, 2, 2 }, { "Mushroom", 1, 3, 1 },
		},
		good = {
			{ "CopperIngot", 2, 4, 3 }, { "IronOre", 2, 4, 2 }, { "IronIngot", 1, 2, 2 }, { "EssenceShard", 1, 2, 1 },
		},
		gearChance = 0.6,
		gear = {
			{ "StonePickaxe", 2 }, { "IronPickaxe", 2 }, { "Katana", 2 }, { "SteelHammer", 2 },
			{ "SteelSpear", 2 }, { "LeatherArmor", 2 }, { "LeatherBoots", 1 },
		},
	},

	DeepCaves = {
		common = {
			{ "Coal", 4, 8, 3 }, { "IronOre", 3, 6, 3 }, { "GoldOre", 1, 3, 2 }, { "CopperIngot", 2, 4, 2 },
			{ "HealthPotion", 1, 3, 2 }, { "ManaPotion", 1, 2, 1 }, { "Bone", 2, 4, 1 },
		},
		good = {
			{ "IronIngot", 2, 4, 3 }, { "GoldOre", 2, 3, 2 }, { "EssenceShard", 1, 3, 2 }, { "Amethyst", 1, 2, 1 },
		},
		gearChance = 0.65,
		gear = {
			{ "IronPickaxe", 3 }, { "IronSword", 2 }, { "SteelAxe", 2 }, { "Scythe", 2 },
			{ "IronArmor", 1 }, { "BattleRing", 1 },
		},
	},

	-- A mineshaft under no cave biome: the miners' own stores.
	Mineshaft = {
		common = {
			{ "Coal", 5, 10, 3 }, { "CopperOre", 4, 8, 3 }, { "IronOre", 3, 6, 3 }, { "GoldOre", 1, 3, 1 },
			{ "CopperIngot", 2, 4, 2 }, { "Rope", 2, 4, 1 }, { "HealthPotion", 1, 3, 2 }, { "Cobblestone", 6, 12, 1 },
		},
		good = {
			{ "IronIngot", 2, 4, 3 }, { "GoldOre", 2, 4, 2 }, { "GoldIngot", 1, 2, 1 }, { "MythrilOre", 1, 2, 1 },
			{ "EssenceShard", 1, 3, 1 },
		},
		gearChance = 0.85,
		gear = {
			{ "IronPickaxe", 3 }, { "GoldPickaxe", 2 }, { "MythrilPickaxe", 1 }, { "IronArmor", 2 },
			{ "SteelHammer", 2 }, { "SteelAxe", 2 }, { "BattleRing", 1 }, { "VitalityAmulet", 1 },
		},
	},

	LushHollow = {
		common = {
			{ "Herb", 2, 4, 3 }, { "Wood", 3, 6, 2 }, { "CopperOre", 3, 5, 3 }, { "IronOre", 2, 4, 2 },
			{ "Mushroom", 1, 3, 1 }, { "HealthPotion", 1, 2, 2 }, { "Coal", 2, 4, 2 },
		},
		good = {
			{ "IronIngot", 1, 3, 3 }, { "CopperIngot", 2, 4, 2 }, { "EssenceShard", 1, 2, 2 }, { "HealthPotion", 2, 3, 1 },
		},
		gearChance = 0.6,
		gear = {
			{ "Katana", 3 }, { "SteelSpear", 2 }, { "SpikedClub", 2 }, { "IronPickaxe", 2 },
			{ "LeatherArmor", 2 }, { "VitalityAmulet", 1 },
		},
	},

	MushroomGrotto = {
		common = {
			{ "MushroomGlowing", 1, 3, 2 }, { "Spores", 1, 3, 2 }, { "Mushroom", 2, 4, 2 }, { "IronOre", 2, 5, 3 },
			{ "Coal", 3, 6, 2 }, { "ManaPotion", 1, 2, 2 }, { "HealthPotion", 1, 2, 2 },
		},
		good = {
			{ "IronIngot", 2, 3, 3 }, { "GoldOre", 1, 3, 2 }, { "EssenceShard", 1, 2, 2 }, { "ManaPotion", 2, 3, 1 },
		},
		gearChance = 0.65,
		gear = {
			{ "IronSword", 3 }, { "Scythe", 2 }, { "SteelTomahawk", 2 }, { "IronPickaxe", 2 },
			{ "ManaAmulet", 1 }, { "SpellRing", 1 },
		},
	},

	GlacialRift = {
		common = {
			{ "FrostShard", 1, 3, 2 }, { "IronOre", 3, 6, 3 }, { "Coal", 4, 8, 2 }, { "Pelt", 1, 3, 2 },
			{ "HealthPotion", 2, 3, 2 }, { "ManaPotion", 1, 2, 1 },
		},
		good = {
			{ "IronIngot", 3, 5, 3 }, { "GoldOre", 2, 4, 3 }, { "GoldIngot", 1, 2, 1 }, { "FrostShard", 2, 4, 2 },
		},
		gearChance = 0.7,
		gear = {
			{ "IronArmor", 2 }, { "HeroSword", 2 }, { "SteelGreatsword", 3 }, { "WaterSword", 2 },
			{ "GoldenSpear", 2 }, { "GoldPickaxe", 1 }, { "BattleRing", 1 },
		},
	},

	MagmaDepths = {
		common = {
			{ "MagmaOre", 2, 4, 3 }, { "GoldOre", 2, 5, 3 }, { "Coal", 4, 8, 2 }, { "MagmaBrick", 2, 4, 1 },
			{ "EmberDust", 1, 3, 2 }, { "HealthPotion", 2, 4, 2 }, { "ManaPotion", 2, 3, 1 },
		},
		good = {
			{ "GoldIngot", 2, 5, 3 }, { "MythrilOre", 2, 4, 3 }, { "MythrilIngot", 1, 2, 1 },
			{ "EssenceShard", 3, 6, 2 }, { "MagmaOre", 3, 5, 1 },
		},
		gearChance = 0.8,
		gear = {
			{ "GoldArmor", 3 }, { "FlameCurvedSword", 2 }, { "FlameHammer", 2 }, { "SkullScythe", 1 },
			{ "MythrilPickaxe", 1 }, { "MythrilArmor", 0.5 },
		},
		legendaryChance = 0.02,
		legendary = LEGENDARY,
	},

	PrismaticGeode = {
		common = {
			{ "Amethyst", 2, 4, 3 }, { "GoldOre", 2, 5, 3 }, { "Glass", 2, 4, 1 }, { "IronIngot", 3, 5, 2 },
			{ "HealthPotion", 2, 4, 2 }, { "ManaPotion", 2, 3, 2 },
		},
		good = {
			{ "GoldIngot", 2, 5, 3 }, { "MythrilOre", 2, 4, 3 }, { "MythrilIngot", 1, 2, 1 },
			{ "EssenceShard", 3, 6, 2 }, { "VoidCrystal", 1, 1, 1 },
		},
		gearChance = 0.8,
		gear = {
			{ "GoldArmor", 3 }, { "MagicSword", 2 }, { "LightningSword", 1 }, { "GoldPickaxe", 2 },
			{ "MythrilPickaxe", 1 }, { "SpellRing", 1 }, { "MythrilArmor", 0.5 },
		},
		legendaryChance = 0.02,
		legendary = LEGENDARY,
	},

	-- The legend, one world in fifty: the richest chests there are.
	StarfallHollow = {
		common = {
			{ "GoldOre", 3, 6, 3 }, { "MythrilOre", 2, 4, 3 }, { "IronIngot", 3, 5, 2 },
			{ "HealthPotion", 2, 4, 2 }, { "ManaPotion", 2, 4, 2 },
		},
		good = {
			{ "MythrilIngot", 2, 3, 3 }, { "EssenceShard", 4, 8, 3 }, { "VoidCrystal", 1, 2, 2 },
			{ "GoldIngot", 3, 5, 1 },
		},
		gearChance = 0.85,
		gear = {
			{ "MagicSword", 2 }, { "LightningSword", 2 }, { "MythrilPickaxe", 2 }, { "MythrilArmor", 1 },
		},
		legendaryChance = 0.06,
		legendary = LEGENDARY,
	},
}

--[[
	Accessories (Shared.Accessories.AccessoryCatalog `chests`): every biome
	gets an `accessories` pool, weighted rarest-last. A tier's `accessory` is
	the chance one comes out; `hoard` rows (wings) only from a Hoard.
]]
local ACCESSORY_WEIGHT = { Common = 5, Uncommon = 4, Rare = 3, Epic = 2, Legendary = 1 }
do
	local AccessoryCatalog = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Accessories"):WaitForChild("AccessoryCatalog"))
	for _, entry in ipairs(AccessoryCatalog.Entries) do
		for _, biome in ipairs(entry.chests or {}) do
			local loot = ChestLoot.Biomes[biome]
			if loot then
				loot.accessories = loot.accessories or {}
				table.insert(loot.accessories, { entry.id, ACCESSORY_WEIGHT[entry.rarity] or 1, hoard = entry.hoard })
			else
				warn(string.format("[ChestLoot] accessory %s names unknown chest biome '%s'", entry.id, tostring(biome)))
			end
		end
	end
end

local function usable(item, where)
	local definition = ItemDefinitions[item]
	if type(definition) ~= "table" then
		warn(string.format("[ChestLoot] %s: no item called '%s'; left out", where, tostring(item)))
		return false
	elseif ChestLoot.Forbidden[item] then
		warn(string.format("[ChestLoot] %s: '%s' may not come from chests; left out", where, item))
		return false
	elseif definition.catalogOnly then
		warn(string.format("[ChestLoot] %s: '%s' is catalogOnly; left out", where, item))
		return false
	end
	return true
end

for biome, loot in pairs(ChestLoot.Biomes) do
	for _, field in ipairs({ "common", "good", "gear", "accessories" }) do
		local list = loot[field] or {}
		for index = #list, 1, -1 do
			if not usable(list[index][1], biome .. "." .. field) then
				table.remove(list, index)
			end
		end
	end
	if loot.legendary then
		local kept = {}
		for _, item in ipairs(loot.legendary) do
			if usable(item, biome .. ".legendary") then
				table.insert(kept, item)
			end
		end
		loot.legendary = kept
	end
end

-- The index of a weighted pick from `rows`, leaving out `taken`, or nil.
local function pick(rows, weightAt, random: Random, taken)
	local total = 0
	for index, row in ipairs(rows) do
		if not taken[index] then
			total += row[weightAt]
		end
	end
	if total <= 0 then
		return nil
	end
	local left, last = random:NextNumber() * total, nil
	for index, row in ipairs(rows) do
		if not taken[index] then
			last = index
			left -= row[weightAt]
			if left <= 0 then
				return index
			end
		end
	end
	return last
end

function ChestLoot.roll(biome: string, tierName: string, random: Random): { { item: string, amount: number } }
	local loot = ChestLoot.Biomes[biome] or ChestLoot.Biomes.Plains
	local tier = ChestLoot.Tiers[tierName] or ChestLoot.Tiers.Cache
	local out, byItem = {}, {}

	-- An item in both lists is one pile on the floor, not two.
	local function give(item, amount)
		local entry = byItem[item]
		if entry then
			entry.amount += amount
		else
			entry = { item = item, amount = amount }
			byItem[item] = entry
			table.insert(out, entry)
		end
	end

	local function draw(rows, range)
		local taken = {}
		for _ = 1, random:NextInteger(range[1], range[2]) do
			local index = pick(rows, 4, random, taken)
			if not index then
				break
			end
			taken[index] = true
			local row = rows[index]
			give(row[1], math.max(1, math.floor(random:NextInteger(row[2], row[3]) * tier.amount + 0.5)))
		end
	end

	draw(loot.common, tier.common)
	draw(loot.good, tier.good)

	-- An accessory, before the gear, so the gear stays the last thing out.
	if loot.accessories and random:NextNumber() < (tier.accessory or 0) then
		local taken = {}
		if not tier.gear then
			for index, row in ipairs(loot.accessories) do
				if row.hoard then
					taken[index] = true
				end
			end
		end
		local index = pick(loot.accessories, 2, random, taken)
		if index then
			give(loot.accessories[index][1], 1)
		end
	end

	-- Last, so it is the last thing out of the chest.
	if tier.gear then
		if loot.legendary and #loot.legendary > 0 and random:NextNumber() < (loot.legendaryChance or 0) then
			give(loot.legendary[random:NextInteger(1, #loot.legendary)], 1)
		elseif random:NextNumber() < loot.gearChance then
			local index = pick(loot.gear, 2, random, {})
			if index then
				give(loot.gear[index][1], 1)
			end
		end
	end

	return out
end

function ChestLoot.itemSources(): { [string]: string }
	local out = {}
	for biome, loot in pairs(ChestLoot.Biomes) do
		for _, field in ipairs({ "common", "good", "gear", "accessories" }) do
			for _, row in ipairs(loot[field] or {}) do
				out[row[1]] = biome .. " structure chests"
			end
		end
		for _, item in ipairs(loot.legendary or {}) do
			out[item] = biome .. " structure Hoards (very rare)"
		end
	end
	return out
end

return ChestLoot
