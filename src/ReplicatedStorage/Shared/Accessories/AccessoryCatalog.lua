--[[
	AccessoryCatalog

	Every accessory in the game, one row each: what it does and where it comes
	from. Pure data; nothing here runs. The rest of the game reads it:

	  ItemDefinitions        turns each row into the item (merging into an
	                         existing entry, so an older item keeps its `look`)
	  CraftingRecipes        `craft`
	  EnemyDrops             `drops`
	  Landmarks.ChestLoot    `chests` (and `hoard`)
	  GearService            `buffs`, `dayBuffs`, `nightBuffs` (the stats)
	  Accessories.AccessoryService (server) and AccessoryFX (client) `effects`
	  Accessories.AccessoryText  the tooltip lines, from all of the above

	A new accessory is a row here and, if it needs one, an icon line in
	assets/item-icons/source/icons.txt. Nothing else.

	ROW FIELDS
	  id        item id (never rename: it is the save format)
	  name      display name
	  rarity    Theme.RarityOrder
	  tier      1-4, the progression step it belongs to (Tiers below)
	  sprite    atlas icon
	  text      a line of flavour, shown above the stat lines
	  buffs     always-on stats (STATS below)
	  dayBuffs / nightBuffs   stats only by day (06:00-18:00) / by night
	  effects   special behaviour (EFFECTS below), a list
	  gearGroup only one of a group may be worn ("Wings")
	  craft     { station = <StationConfig id or nil for hand>, ingredients = { Item = n } }
	  drops     { { <EnemyConfig name>, chance }, ... }
	  chests    { <ChestLoot biome>, ... }; `hoard = true` keeps it to Hoards
	  value     shop value

	STATS (GearService adds them up over every worn gear slot; caps there)
	  defense, maxHealth, maxMana          flat
	  weaponDamage, abilityDamage          fraction (0.1 = +10%)
	  summonDamage                         fraction: orbiters, auras, spirits,
	                                       bees, stars, spikes, death bursts
	  critChance                           fraction: a weapon hit deals double
	  attackSpeed                          fraction: faster swings
	  lifesteal                            fraction of weapon damage healed
	  thorns                               fraction of damage taken dealt back
	                                       to every enemy within 10 studs
	  dodge                                chance a hit misses you entirely
	  moveSpeed, jumpBoost                 fraction
	  extraJumps                           mid-air jumps
	  slowFall                             above 0: hold jump to glide down
	  dash                                 dash charges (R)
	  flight                               seconds of flight
	  healthRegen, manaRegen               per second
	  luck                                 chance an enemy drops its loot twice
	  miningSpeed                          fraction: faster mining
	  pickupRange                          fraction: drops fly to you from further
	  light                                radius in studs of a light you carry

	EFFECTS ({ kind = ..., ... })
	  On a weapon hit:
	    afflict  chance, style (poison|burn|cursed|bleed), power (per second,
	             as a fraction of the hit), seconds
	    freeze   chance, seconds: the enemy is held still (not bosses)
	    chain    chance, power, targets, range, style (lightning|prism)
	    explode  chance, power, radius, style (fire|blood)
	    knock    speed: hits throw enemies back
	  When you are hit:
	    nova     chance, radius, seconds: freezes every enemy around you
	    spikes   chance, damage, radius
	    bees     chance, count, damage: bees fly out at nearby enemies
	    starfall chance, count, damage, radius: stars fall on nearby enemies
	    mend     chance, heal
	  On a kill:
	    soulMana amount (mana)
	    burst    chance, damage, radius, style (blood|frost), freeze?
	  All the time:
	    orbit    count, damage, radius, style (a library piece): blades or orbs
	             circling you, hurting what they pass through
	    aura     radius, damage (per second), style (spore|cursed|ember)
	    spirit   damage, every, range, style (spirit|dragon): a companion
	             that shoots the nearest enemy
	    pulse    heal, radius, every: heals you and every player near you
	  Guards:
	    cheatDeath  cooldown, heal (fraction of max): survive a killing blow
	    ward        cooldown: blocks one hit, then recharges
]]

local AccessoryCatalog = {}

-- The progression steps, in the order biomes are meant to be tackled.
AccessoryCatalog.Tiers = {
	{ name = "Plains", places = "Plains, Lakeland, caves, Lush Hollow" },
	{ name = "Snow & Desert", places = "Snow, Desert, Glowshroom Grotto" },
	{ name = "Crimson & Corruption", places = "Crimson, Corruption, Magma Depths, Glacial Rift" },
	{ name = "Hallow", places = "Hallow, Prismatic Geode, Starfall Hollow" },
}

AccessoryCatalog.Entries = {
	-- =======================================================================
	-- Tier 1: Plains, Lakeland, caves, Lush Hollow
	-- =======================================================================
	{
		id = "LeatherBoots", name = "Leather Boots", rarity = "Common", tier = 1, sprite = "boots_leather",
		text = "Light boots made for running.",
		buffs = { dash = 1 },
		craft = { station = "CraftingTable", ingredients = { Leather = 3 } },
		value = 30,
	},
	{
		id = "WoodShield", name = "Wooden Buckler", rarity = "Common", tier = 1, sprite = "shield_wood",
		text = "Planks and rope. Better than an empty arm.",
		buffs = { defense = 4 },
		craft = { station = "CraftingTable", ingredients = { WoodPlank = 12, Rope = 1 } },
		value = 20,
	},
	{
		id = "IronShield", name = "Iron Buckler", rarity = "Uncommon", tier = 1, sprite = "shield_iron",
		text = "The wooden buckler, faced with iron.",
		buffs = { defense = 9 },
		craft = { station = "Anvil", ingredients = { WoodShield = 1, IronIngot = 6 } },
		value = 60,
	},
	{
		id = "VitalityAmulet", name = "Vitality Amulet", rarity = "Uncommon", tier = 1, sprite = "amulet_vitality",
		text = "A red gem that beats like a second heart.",
		buffs = { maxHealth = 25 },
		craft = { station = "Anvil", ingredients = { GoldIngot = 2, Herb = 4 } },
		value = 60,
	},
	{
		id = "ManaAmulet", name = "Mana Amulet", rarity = "Uncommon", tier = 1, sprite = "amulet_mana",
		text = "A blue gem that hums when you cast.",
		buffs = { maxMana = 25 },
		craft = { station = "Anvil", ingredients = { GoldIngot = 2, Bottle = 2 } },
		value = 60,
	},
	{
		id = "HorseshoeIron", name = "Iron Horseshoe", rarity = "Common", tier = 1, sprite = "horseshoe_iron",
		text = "Nailed to a boot heel, it puts a spring in your step.",
		buffs = { jumpBoost = 0.15, moveSpeed = 0.04 },
		craft = { station = "Anvil", ingredients = { IronIngot = 3, Nails = 4 } },
		value = 35,
	},
	{
		id = "CloudInBottle", name = "Cloud in a Bottle", rarity = "Uncommon", tier = 1, sprite = "cloud_in_bottle",
		text = "Uncork it mid-air for a second jump.",
		buffs = { extraJumps = 1 },
		chests = { "Plains", "Caves", "LushHollow" },
		value = 80,
	},
	{
		id = "HorseshoeLucky", name = "Lucky Horseshoe", rarity = "Rare", tier = 1, sprite = "horseshoe_lucky",
		text = "Gold, and worn smooth by a lot of good fortune.",
		buffs = { luck = 0.12 },
		chests = { "Plains", "Caves", "Mineshaft" },
		value = 90,
	},
	{
		id = "LuckyClover", name = "Four-Leaf Clover", rarity = "Uncommon", tier = 1, sprite = "lucky_clover",
		text = "Hares keep them, apparently.",
		buffs = { luck = 0.06, critChance = 0.03 },
		drops = { { "MeadowHare", 0.03 } },
		value = 50,
	},
	{
		id = "RedCape", name = "Traveller's Cape", rarity = "Uncommon", tier = 1, sprite = "cape_red",
		text = "Faded by a hundred roads.",
		buffs = { moveSpeed = 0.08 },
		chests = { "Plains", "LushHollow" },
		value = 50,
	},
	{
		id = "Compass", name = "Explorer's Compass", rarity = "Uncommon", tier = 1, sprite = "compass",
		text = "It points at whatever you dropped.",
		buffs = { pickupRange = 0.75, moveSpeed = 0.03 },
		chests = { "Caves", "DeepCaves", "Mineshaft" },
		value = 50,
	},
	{
		id = "SpeedBoots", name = "Windrunner Boots", rarity = "Rare", tier = 1, sprite = "boots_speed",
		text = "Feathers stitched into the heels.",
		buffs = { moveSpeed = 0.12 },
		chests = { "DeepCaves", "Mineshaft" },
		value = 100,
	},
	{
		id = "MinersLantern", name = "Miner's Lantern", rarity = "Uncommon", tier = 1, sprite = "lantern",
		text = "Hooked to the belt: light where you dig.",
		buffs = { light = 28, miningSpeed = 0.1 },
		craft = { station = "Anvil", ingredients = { IronIngot = 3, Glass = 2, Wax = 2 } },
		value = 45,
	},
	{
		id = "MoleClaw", name = "Rockjaw Claw", rarity = "Rare", tier = 1, sprite = "claw_mole",
		text = "Still sharp enough to dig with.",
		buffs = { miningSpeed = 0.3 },
		drops = { { "RockjawMole", 0.04 } },
		value = 90,
	},
	{
		id = "HoneyLocket", name = "Honey Locket", rarity = "Uncommon", tier = 1, sprite = "amulet_honey",
		text = "Something inside it buzzes.",
		effects = { { kind = "bees", chance = 0.35, count = 2, damage = 8 } },
		drops = { { "Bumblebee", 0.05 } },
		value = 70,
	},
	{
		id = "VenomFang", name = "Venom Fang", rarity = "Uncommon", tier = 1, sprite = "fang_venom",
		text = "Still wet.",
		effects = { { kind = "afflict", chance = 0.2, style = "poison", power = 0.2, seconds = 4 } },
		drops = { { "GreenSpider", 0.04 } },
		value = 70,
	},
	{
		id = "PowerGlove", name = "Power Glove", rarity = "Rare", tier = 1, sprite = "glove_power",
		text = "Every hit sends them flying.",
		buffs = { weaponDamage = 0.08 },
		effects = { { kind = "knock", speed = 30 } },
		drops = { { "Gorilla", 0.05 } },
		value = 90,
	},
	{
		id = "MantisClaw", name = "Mantis Scythe-Claw", rarity = "Rare", tier = 1, sprite = "claw_mantis",
		text = "Fast, and it finds the gaps.",
		buffs = { critChance = 0.06, attackSpeed = 0.06 },
		drops = { { "MantisReaver", 0.08 } },
		value = 110,
	},
	{
		id = "TreantHeart", name = "Heartwood Amulet", rarity = "Rare", tier = 1, sprite = "amulet_heartwood",
		text = "Cut from an old tree's heart. It keeps growing.",
		buffs = { maxHealth = 40, healthRegen = 0.75 },
		drops = { { "AncientTreant", 0.1 } },
		value = 120,
	},
	{
		id = "Skull", name = "Grinning Skull", rarity = "Uncommon", tier = 1, sprite = "skull",
		text = "It laughs at the exact moment you should strike.",
		buffs = { critChance = 0.05 },
		drops = { { "SkeletonWarrior", 0.02 }, { "SkeletonArcher", 0.02 } },
		value = 60,
	},
	{
		id = "CrowFeather", name = "Crow Feather", rarity = "Uncommon", tier = 1, sprite = "feather_crow",
		text = "Hold jump in the air to glide.",
		buffs = { slowFall = 1, moveSpeed = 0.04 },
		drops = { { "Scarecrow", 0.05 } },
		value = 60,
	},
	{
		id = "PowderCharm", name = "Powder Keg Charm", rarity = "Rare", tier = 1, sprite = "bomb",
		text = "Handle with care. Or don't.",
		effects = { { kind = "explode", chance = 0.12, power = 0.8, radius = 10, style = "fire" } },
		drops = { { "Cannon", 0.05 } },
		value = 100,
	},
	{
		id = "Dreamcatcher", name = "Dreamcatcher", rarity = "Rare", tier = 1, sprite = "dreamcatcher",
		text = "Catches bad dreams, and the odd blow.",
		buffs = { dodge = 0.06 },
		drops = { { "MudmaskBrute", 0.08 }, { "Mudmask", 0.01 } },
		value = 100,
	},
	{
		id = "BlueCape", name = "Tidewalker's Cape", rarity = "Uncommon", tier = 1, sprite = "cape_blue",
		text = "Always a little damp.",
		buffs = { moveSpeed = 0.06, maxMana = 15 },
		drops = { { "LizardWarrior", 0.04 } },
		value = 60,
	},
	{
		id = "HydraFang", name = "Hydra Tooth Necklace", rarity = "Rare", tier = 1, sprite = "amulet_hydra",
		text = "Teeth from a head that grew back.",
		buffs = { healthRegen = 0.5 },
		effects = { { kind = "afflict", chance = 0.3, style = "poison", power = 0.25, seconds = 5 } },
		drops = { { "MireHydra", 0.08 } },
		value = 130,
	},
	{
		id = "TidePearl", name = "Tide Pearl", rarity = "Rare", tier = 1, sprite = "pearl_tide",
		text = "From the deepest part of the lake.",
		buffs = { maxMana = 30, manaRegen = 1 },
		drops = { { "AbyssalKraken", 0.08 } },
		value = 120,
	},
	{
		id = "FeralGlove", name = "Feral Glove", rarity = "Rare", tier = 1, sprite = "glove_feral",
		text = "Stitched from a troll's hide. Swing faster.",
		buffs = { attackSpeed = 0.12 },
		drops = { { "CaveTroll", 0.08 } },
		value = 110,
	},
	{
		id = "MossShell", name = "Mossback Shell", rarity = "Rare", tier = 1, sprite = "shell_moss",
		text = "Anything that bites it regrets it.",
		buffs = { defense = 10, thorns = 0.25 },
		drops = { { "MossTortoise", 0.05 } },
		value = 110,
	},
	{
		id = "NatureRing", name = "Ring of Growth", rarity = "Uncommon", tier = 1, sprite = "ring_nature",
		text = "Moss grows on it overnight.",
		buffs = { healthRegen = 1 },
		chests = { "LushHollow" },
		value = 70,
	},
	{
		id = "GreenCape", name = "Moss Cloak", rarity = "Uncommon", tier = 1, sprite = "cape_green",
		text = "Woven from hanging moss.",
		buffs = { moveSpeed = 0.05, healthRegen = 0.5 },
		chests = { "LushHollow" },
		value = 70,
	},
	{
		id = "NatureAmulet", name = "Verdant Amulet", rarity = "Rare", tier = 1, sprite = "amulet_nature",
		text = "A green stone steeped in herbs.",
		buffs = { maxHealth = 20, healthRegen = 0.5, moveSpeed = 0.04 },
		craft = { station = "AlchemyBench", ingredients = { Herb = 12, GoldIngot = 2, HealthPotion = 2 } },
		value = 100,
	},

	-- =======================================================================
	-- Tier 2: Snow, Desert, Glowshroom Grotto (rare, better)
	-- =======================================================================
	{
		id = "SpellRing", name = "Spell Ring", rarity = "Rare", tier = 2, sprite = "ring_spell",
		text = "A violet gem that sharpens a spell.",
		buffs = { abilityDamage = 0.15 },
		craft = { station = "Anvil", ingredients = { GoldIngot = 3, IronIngot = 1 } },
		value = 90,
	},
	{
		id = "BattleRing", name = "Battle Ring", rarity = "Rare", tier = 2, sprite = "ring_battle",
		text = "A fiery gem that sharpens a blade.",
		buffs = { weaponDamage = 0.15 },
		craft = { station = "Anvil", ingredients = { IronIngot = 4, GoldIngot = 1 } },
		value = 90,
	},
	{
		id = "RegenerationRing", name = "Band of Regeneration", rarity = "Rare", tier = 2, sprite = "ring_regeneration",
		text = "Warm to the touch.",
		buffs = { healthRegen = 1.5 },
		craft = { station = "AlchemyBench", ingredients = { HealthPotion = 5, GoldIngot = 2 } },
		value = 100,
	},
	{
		id = "ManaRing", name = "Band of Starpower", rarity = "Rare", tier = 2, sprite = "ring_mana",
		text = "Cold to the touch.",
		buffs = { maxMana = 20, manaRegen = 1 },
		craft = { station = "AlchemyBench", ingredients = { ManaPotion = 5, GoldIngot = 2 } },
		value = 100,
	},
	{
		id = "RocketBoots", name = "Rocket Boots", rarity = "Epic", tier = 2, sprite = "boots_rocket",
		text = "Clockwork and coal. A few seconds of lift.",
		buffs = { flight = 5, moveSpeed = 0.06 },
		craft = { station = "Anvil", ingredients = { SpeedBoots = 1, Gear = 6, GoldIngot = 4, Coal = 10 } },
		value = 160,
	},
	{
		id = "FrostBoots", name = "Frostwalker Boots", rarity = "Rare", tier = 2, sprite = "boots_frost",
		text = "Ice never slows them down.",
		buffs = { moveSpeed = 0.12, dash = 1 },
		chests = { "Snow" },
		value = 120,
	},
	{
		id = "FrostRing", name = "Rime Ring", rarity = "Rare", tier = 2, sprite = "ring_frost",
		text = "What it touches freezes solid.",
		effects = { { kind = "freeze", chance = 0.12, seconds = 1.2 } },
		drops = { { "FrostfangWolf", 0.04 } },
		value = 120,
	},
	{
		id = "FrostAmulet", name = "Frost Amulet", rarity = "Rare", tier = 2, sprite = "amulet_frost",
		text = "Strike its wearer and the air itself freezes.",
		buffs = { defense = 6 },
		effects = { { kind = "nova", chance = 0.25, radius = 12, seconds = 1.5 } },
		chests = { "Snow", "GlacialRift" },
		value = 130,
	},
	{
		id = "YetiMantle", name = "Yeti Mantle", rarity = "Rare", tier = 2, sprite = "cape_yeti",
		text = "Heavy, warm, and it still smells of yeti.",
		buffs = { defense = 12, maxHealth = 20 },
		drops = { { "RimebackYeti", 0.05 } },
		value = 130,
	},
	{
		id = "FrozenHeart", name = "Titan's Frozen Heart", rarity = "Epic", tier = 2, sprite = "heart_frozen",
		text = "It still beats, once a minute.",
		buffs = { maxHealth = 50, thorns = 0.3 },
		drops = { { "FrostTitan", 0.1 } },
		value = 200,
	},
	{
		id = "BlackCape", name = "Wraith Shroud", rarity = "Rare", tier = 2, sprite = "cape_black",
		text = "Blows pass through it like through fog.",
		buffs = { dodge = 0.1 },
		drops = { { "BlizzardWraith", 0.05 } },
		value = 140,
	},
	{
		id = "MoonCharm", name = "Moon Charm", rarity = "Rare", tier = 2, sprite = "moon_charm",
		text = "Comes alive after dark.",
		nightBuffs = { weaponDamage = 0.15, moveSpeed = 0.1 },
		chests = { "Snow" },
		value = 120,
	},
	{
		id = "GoldBoots", name = "Sandstrider Boots", rarity = "Rare", tier = 2, sprite = "boots_gold",
		text = "Made for dunes. Good on anything.",
		buffs = { moveSpeed = 0.16 },
		chests = { "Desert" },
		value = 140,
	},
	{
		id = "ScorpionTail", name = "Scorpion Stinger", rarity = "Rare", tier = 2, sprite = "stinger_scorpion",
		text = "Tipped with something that burns going in.",
		effects = { { kind = "afflict", chance = 0.25, style = "poison", power = 0.3, seconds = 4 } },
		drops = { { "SandScorpion", 0.04 } },
		value = 120,
	},
	{
		id = "Ankh", name = "Ankh of Renewal", rarity = "Epic", tier = 2, sprite = "ankh",
		text = "Once every three minutes, death lets you go.",
		effects = { { kind = "cheatDeath", cooldown = 180, heal = 0.3 } },
		drops = { { "DuneMummy", 0.03 } },
		value = 250,
	},
	{
		id = "SunCharm", name = "Sun Charm", rarity = "Rare", tier = 2, sprite = "sun_charm",
		text = "Bright in the hand by day.",
		dayBuffs = { weaponDamage = 0.15, abilityDamage = 0.1 },
		chests = { "Desert" },
		value = 120,
	},
	{
		id = "MoonCharmGold", name = "Eclipse Charm", rarity = "Epic", tier = 2, sprite = "moon_charm_gold",
		text = "Sun and moon, bound in gold. It never sleeps.",
		buffs = { weaponDamage = 0.15, abilityDamage = 0.1, moveSpeed = 0.08 },
		craft = { station = "ArcaneForge", ingredients = { SunCharm = 1, MoonCharm = 1, GoldIngot = 4 } },
		value = 260,
	},
	{
		id = "StormBangle", name = "Storm Bangle", rarity = "Epic", tier = 2, sprite = "ring_storm",
		text = "A djinn's bracelet. Lightning jumps from your blade.",
		effects = { { kind = "chain", chance = 0.18, power = 0.6, targets = 3, range = 18, style = "lightning" } },
		drops = { { "TempestDjinn", 0.08 } },
		value = 220,
	},
	{
		id = "GoldGlove", name = "Gilded Gauntlet", rarity = "Rare", tier = 2, sprite = "glove_gold",
		text = "Brass plates off a sentinel's hand.",
		buffs = { weaponDamage = 0.1, defense = 6 },
		drops = { { "BrassSentinel", 0.06 } },
		value = 140,
	},
	{
		id = "Hourglass", name = "Sandglass", rarity = "Rare", tier = 2, sprite = "hourglass",
		text = "Time runs a little faster for you.",
		buffs = { attackSpeed = 0.1, manaRegen = 0.5 },
		chests = { "Desert" },
		value = 130,
	},
	{
		id = "RangerEmblem", name = "Ranger Emblem", rarity = "Rare", tier = 2, sprite = "emblem_ranger",
		text = "For those who strike first.",
		buffs = { critChance = 0.08, attackSpeed = 0.08 },
		chests = { "Desert", "Snow" },
		value = 150,
	},
	{
		id = "SporeCrown", name = "Sporeking's Crown", rarity = "Epic", tier = 2, sprite = "crown_spore",
		text = "It sheds spores that choke whatever comes close.",
		effects = { { kind = "aura", radius = 11, damage = 10, style = "spore" } },
		drops = { { "Sporeking", 0.12 } },
		value = 240,
	},
	{
		id = "GlowcapCharm", name = "Glowcap Charm", rarity = "Rare", tier = 2, sprite = "mushroom_glowcap",
		text = "A mushroom that never stops glowing.",
		buffs = { light = 32, manaRegen = 1.5 },
		drops = { { "Shroomling", 0.04 } },
		value = 140,
	},
	{
		id = "MothPendant", name = "Moth-Dust Pendant", rarity = "Rare", tier = 2, sprite = "amulet_moth",
		text = "Light as a wing. Hold jump to glide.",
		buffs = { dodge = 0.1, slowFall = 1 },
		drops = { { "GlowMoth", 0.04 } },
		value = 150,
	},
	{
		id = "AnglerLure", name = "Angler's Lure", rarity = "Rare", tier = 2, sprite = "lure_angler",
		text = "The light that lured so many to the angler.",
		buffs = { light = 24, critChance = 0.06 },
		drops = { { "LanternAngler", 0.05 } },
		value = 140,
	},
	{
		id = "CrystalBall", name = "Seer's Crystal", rarity = "Epic", tier = 2, sprite = "crystal_ball",
		text = "It shows how the spell will land.",
		buffs = { abilityDamage = 0.15, maxMana = 20, manaRegen = 1 },
		chests = { "MushroomGrotto" },
		value = 220,
	},
	{
		id = "LeafWings", name = "Leaf Wings", rarity = "Epic", tier = 2, sprite = "wings_leaf",
		text = "Leaves that remember the wind.",
		buffs = { flight = 12 },
		gearGroup = "Wings",
		chests = { "MushroomGrotto" }, hoard = true,
		value = 300,
	},
	{
		id = "BatWings", name = "Bat Wings", rarity = "Epic", tier = 2, sprite = "wings_bat",
		text = "Leathery, and quieter than they look.",
		buffs = { flight = 13 },
		gearGroup = "Wings",
		drops = { { "BatMutant", 0.015 } },
		value = 300,
	},

	-- =======================================================================
	-- Tier 3: Crimson, Corruption, Magma Depths, Glacial Rift
	-- =======================================================================
	{
		id = "CrimsonShield", name = "Crimson Aegis", rarity = "Epic", tier = 3, sprite = "shield_crimson",
		text = "It drinks a little of every wound you deal.",
		buffs = { defense = 15, lifesteal = 0.04 },
		chests = { "Crimson" },
		value = 260,
	},
	{
		id = "BeatingHeart", name = "Beating Heart", rarity = "Epic", tier = 3, sprite = "heart_beating",
		text = "Still beating. Still hungry.",
		buffs = { maxHealth = 35, lifesteal = 0.06 },
		drops = { { "Heartbeast", 0.08 } },
		value = 280,
	},
	{
		id = "GoreFang", name = "Gorehound Fang", rarity = "Rare", tier = 3, sprite = "fang_gore",
		text = "Wounds it opens do not close.",
		effects = { { kind = "afflict", chance = 0.25, style = "bleed", power = 0.35, seconds = 4 } },
		drops = { { "Gorehound", 0.04 } },
		value = 180,
	},
	{
		id = "SkullCrimson", name = "Crimson Skull", rarity = "Epic", tier = 3, sprite = "skull_crimson",
		text = "What you kill bursts and takes its friends along.",
		effects = { { kind = "burst", chance = 0.35, damage = 45, radius = 12, style = "blood" } },
		chests = { "Crimson" },
		value = 260,
	},
	{
		id = "CrystalBallBlood", name = "Blood Orb", rarity = "Epic", tier = 3, sprite = "crystal_ball_blood",
		text = "Two red spheres circle you and burn what they touch.",
		effects = { { kind = "orbit", count = 2, damage = 30, radius = 7, style = "OrbRed" } },
		craft = { station = "ArcaneForge", ingredients = { CrimsonShard = 8, BloodSac = 6, GoldIngot = 4, Glass = 2 } },
		value = 300,
	},
	{
		id = "DemonWings", name = "Demon Wings", rarity = "Epic", tier = 3, sprite = "wings_demon",
		text = "Torn from something that will want them back.",
		buffs = { flight = 19 },
		gearGroup = "Wings",
		drops = { { "PinkyDemon", 0.04 } },
		value = 400,
	},
	{
		id = "AvengerEmblem", name = "Avenger Emblem", rarity = "Epic", tier = 3, sprite = "emblem_avenger",
		text = "Every kind of damage, a little more.",
		buffs = { weaponDamage = 0.12, abilityDamage = 0.12 },
		chests = { "Corruption" },
		value = 280,
	},
	{
		id = "LichPhylactery", name = "Lich Phylactery", rarity = "Epic", tier = 3, sprite = "soul_lich",
		text = "It feeds you a little of every soul it takes.",
		buffs = { abilityDamage = 0.15 },
		effects = { { kind = "soulMana", amount = 12 } },
		drops = { { "AshenLich", 0.08 } },
		value = 280,
	},
	{
		id = "CultistCandle", name = "Cultist's Candle", rarity = "Epic", tier = 3, sprite = "candle_purple",
		text = "Its cursed flame licks at anything near you.",
		effects = { { kind = "aura", radius = 10, damage = 14, style = "cursed" } },
		drops = { { "BlightCultist", 0.04 } },
		value = 260,
	},
	{
		id = "BottledSpirit", name = "Bottled Spirit", rarity = "Epic", tier = 3, sprite = "flask_ecto",
		text = "A ghost that fights for you now.",
		effects = { { kind = "spirit", damage = 18, every = 1.6, range = 30, style = "spirit" } },
		drops = { { "Ghost", 0.03 } },
		value = 300,
	},
	{
		id = "WrithingEye", name = "Writhing Eye", rarity = "Epic", tier = 3, sprite = "eye_writhing",
		text = "Your blows leave a green fire that will not go out.",
		effects = { { kind = "afflict", chance = 0.22, style = "cursed", power = 0.4, seconds = 4 } },
		drops = { { "WormyHorror", 0.05 } },
		value = 260,
	},
	{
		id = "SummonerEmblem", name = "Summoner Emblem", rarity = "Epic", tier = 3, sprite = "emblem_summoner",
		text = "Everything that fights beside you hits harder.",
		buffs = { summonDamage = 0.3 },
		chests = { "Corruption", "Crimson" },
		value = 260,
	},
	{
		id = "PhantomBlades", name = "Phantom Blades", rarity = "Epic", tier = 3, sprite = "blades_phantom",
		text = "Three ghostly swords, always on guard.",
		effects = { { kind = "orbit", count = 3, damage = 26, radius = 7.5, style = "BladePink" } },
		craft = { station = "ArcaneForge", ingredients = { CorruptedShard = 8, Ectoplasm = 6, MythrilIngot = 3 } },
		value = 320,
	},
	{
		id = "GloomSpurs", name = "Gloomrider Spurs", rarity = "Epic", tier = 3, sprite = "boots_gloom",
		text = "The gloomrider never had to walk.",
		buffs = { moveSpeed = 0.18, dash = 1 },
		drops = { { "Gloomrider", 0.06 } },
		value = 280,
	},
	{
		id = "LavaBoots", name = "Magma Treads", rarity = "Epic", tier = 3, sprite = "boots_lava",
		text = "The ground smoulders where you stand.",
		buffs = { moveSpeed = 0.14 },
		effects = { { kind = "aura", radius = 7, damage = 16, style = "ember" } },
		chests = { "MagmaDepths" },
		value = 300,
	},
	{
		id = "ObsidianShield", name = "Obsidian Shield", rarity = "Epic", tier = 3, sprite = "shield_obsidian",
		text = "Cooled from a golem's core. Hitting it burns.",
		buffs = { defense = 22, thorns = 0.35 },
		drops = { { "LavaGolem", 0.06 } },
		value = 320,
	},
	{
		id = "EmberRing", name = "Ember Ring", rarity = "Rare", tier = 3, sprite = "ring_ember",
		text = "Your blows set things alight.",
		effects = { { kind = "afflict", chance = 0.25, style = "burn", power = 0.45, seconds = 3 } },
		drops = { { "EmberImp", 0.04 } },
		value = 200,
	},
	{
		id = "SalamanderScale", name = "Salamander Scale", rarity = "Epic", tier = 3, sprite = "scale_salamander",
		text = "Salamanders heal in the fire. Now so do you.",
		buffs = { healthRegen = 2.5, defense = 6 },
		drops = { { "MagmaSalamander", 0.06 } },
		value = 280,
	},
	{
		id = "WarriorEmblem", name = "Warrior Emblem", rarity = "Epic", tier = 3, sprite = "emblem_warrior",
		text = "For those who settle things up close.",
		buffs = { weaponDamage = 0.2 },
		drops = { { "PitDevil", 0.04 } },
		value = 280,
	},
	{
		id = "FlameWings", name = "Flame Wings", rarity = "Epic", tier = 3, sprite = "wings_flame",
		text = "They burn, but never down.",
		buffs = { flight = 18 },
		gearGroup = "Wings",
		chests = { "MagmaDepths" }, hoard = true,
		value = 400,
	},
	{
		id = "FrostbiteGauntlet", name = "Frostbite Gauntlet", rarity = "Epic", tier = 3, sprite = "glove_frostbite",
		text = "A drake's cold, in a glove.",
		buffs = { attackSpeed = 0.1 },
		effects = { { kind = "freeze", chance = 0.2, seconds = 1.5 } },
		drops = { { "RimewyrmDrake", 0.08 } },
		value = 300,
	},
	{
		id = "GlacierShell", name = "Glacier Carapace", rarity = "Rare", tier = 3, sprite = "shell_glacier",
		text = "Ice as hard as iron.",
		buffs = { defense = 16 },
		drops = { { "GlacierCrab", 0.05 } },
		value = 200,
	},
	{
		id = "SkullFrost", name = "Frozen Skull", rarity = "Epic", tier = 3, sprite = "skull_frost",
		text = "What you kill shatters and freezes everything near it.",
		effects = { { kind = "burst", chance = 0.4, damage = 30, radius = 12, style = "frost", freeze = 1.5 } },
		chests = { "GlacialRift" },
		value = 260,
	},
	{
		id = "FrostWings", name = "Frost Wings", rarity = "Epic", tier = 3, sprite = "wings_frost",
		text = "Every beat leaves frost in the air.",
		buffs = { flight = 15 },
		gearGroup = "Wings",
		chests = { "GlacialRift" }, hoard = true,
		value = 400,
	},
	{
		id = "SorcererEmblem", name = "Sorcerer Emblem", rarity = "Epic", tier = 3, sprite = "emblem_sorcerer",
		text = "For those who settle things from afar.",
		buffs = { abilityDamage = 0.25 },
		craft = { station = "ArcaneForge", ingredients = { SpellRing = 1, EssenceShard = 6, Amethyst = 2 } },
		value = 280,
	},

	-- =======================================================================
	-- Tier 4: Hallow, Prismatic Geode (rare), Starfall Hollow (super rare)
	-- =======================================================================
	{
		id = "HolyShield", name = "Paladin's Aegis", rarity = "Epic", tier = 4, sprite = "shield_holy",
		text = "When you are struck, the light sometimes answers.",
		buffs = { defense = 25 },
		effects = { { kind = "mend", chance = 0.25, heal = 12 } },
		chests = { "Hallow" },
		value = 360,
	},
	{
		id = "FairyWings", name = "Fairy Wings", rarity = "Epic", tier = 4, sprite = "wings_fairy",
		text = "They shed a little glitter wherever you go.",
		buffs = { flight = 14 },
		gearGroup = "Wings",
		drops = { { "Pixie", 0.02 } },
		value = 450,
	},
	{
		id = "AngelWings", name = "Angel Wings", rarity = "Legendary", tier = 4, sprite = "wings_angel",
		text = "The longest flight there is.",
		buffs = { flight = 20 },
		gearGroup = "Wings",
		drops = { { "Seraph", 0.04 } },
		value = 600,
	},
	{
		id = "UnicornHorn", name = "Unicorn Horn", rarity = "Epic", tier = 4, sprite = "horn_unicorn",
		text = "Run like the thing it came from.",
		buffs = { moveSpeed = 0.2, dash = 1, jumpBoost = 0.2 },
		drops = { { "StarhornUnicorn", 0.05 } },
		value = 360,
	},
	{
		id = "OwlEye", name = "Owl's Eye", rarity = "Epic", tier = 4, sprite = "eye_owl",
		text = "Sees the weak spot, and the dark.",
		buffs = { critChance = 0.1, light = 20 },
		drops = { { "LumenOwl", 0.05 } },
		value = 340,
	},
	{
		id = "MoonmothPendant", name = "Moonmoth Pendant", rarity = "Epic", tier = 4, sprite = "amulet_moonmoth",
		text = "Dust from the matriarch's wings. Hold jump to glide.",
		buffs = { dodge = 0.12, slowFall = 1, manaRegen = 1 },
		drops = { { "MoonmothMatriarch", 0.1 } },
		value = 360,
	},
	{
		id = "BellSilver", name = "Sanctuary Bell", rarity = "Epic", tier = 4, sprite = "bell_silver",
		text = "Its toll mends you and everyone beside you.",
		effects = { { kind = "pulse", heal = 10, radius = 22, every = 6 } },
		chests = { "Hallow" },
		value = 340,
	},
	{
		id = "StarlightBlades", name = "Starlight Blades", rarity = "Legendary", tier = 4, sprite = "blades_starlight",
		text = "Three swords of starlight, turning around you.",
		effects = { { kind = "orbit", count = 3, damage = 45, radius = 8, style = "BladeCyan" } },
		craft = { station = "EnchantingTable", ingredients = { Hallowlily = 10, MythrilIngot = 6, EssenceShard = 8, Amethyst = 3 } },
		value = 600,
	},
	{
		id = "PrismCore", name = "Prismatic Gel Core", rarity = "Epic", tier = 4, sprite = "gel_prism",
		text = "Bounces in every colour at once.",
		buffs = { jumpBoost = 0.35, extraJumps = 1 },
		drops = { { "RainbowSlime", 0.1 } },
		value = 360,
	},
	{
		id = "GeodeHeart", name = "Geode Heart", rarity = "Epic", tier = 4, sprite = "gem_geode",
		text = "The core of a golem. Nothing gets through.",
		buffs = { defense = 30 },
		drops = { { "GeodeGolem", 0.08 } },
		value = 380,
	},
	{
		id = "ShardRing", name = "Shard Ring", rarity = "Epic", tier = 4, sprite = "ring_shard",
		text = "Your blows split into crystal bolts.",
		effects = { { kind = "chain", chance = 0.2, power = 0.7, targets = 4, range = 20, style = "prism" } },
		drops = { { "CrystalMite", 0.03 } },
		value = 380,
	},
	{
		id = "PrismCarapace", name = "Prism Carapace", rarity = "Epic", tier = 4, sprite = "shell_prism",
		text = "It bends light into every blow.",
		buffs = { weaponDamage = 0.12, abilityDamage = 0.12, defense = 8 },
		drops = { { "PrismBeetle", 0.05 } },
		value = 380,
	},
	{
		id = "GoldRing", name = "Gemmed Gold Ring", rarity = "Epic", tier = 4, sprite = "ring_gold",
		text = "The kind of luck you can wear.",
		buffs = { luck = 0.3 },
		chests = { "PrismaticGeode" },
		value = 400,
	},
	{
		id = "CobaltShield", name = "Bulwark of the Deep", rarity = "Epic", tier = 4, sprite = "shield_cobalt",
		text = "Blocks one blow completely, then recharges.",
		buffs = { defense = 20 },
		effects = { { kind = "ward", cooldown = 8 } },
		drops = { { "Shardstinger", 0.06 } },
		value = 400,
	},
	{
		id = "TitanGlove", name = "Titan Glove", rarity = "Legendary", tier = 4, sprite = "glove_titan",
		text = "Three gloves, forged into one.",
		buffs = { weaponDamage = 0.22, attackSpeed = 0.15 },
		effects = { { kind = "knock", speed = 40 } },
		craft = { station = "EnchantingTable", ingredients = { PowerGlove = 1, FeralGlove = 1, GoldGlove = 1, MythrilIngot = 6 } },
		value = 600,
	},
	{
		id = "PurpleCape", name = "Astral Cloak", rarity = "Legendary", tier = 4, sprite = "cape_purple",
		text = "Woven from the space between stars.",
		buffs = { dodge = 0.15, moveSpeed = 0.2 },
		drops = { { "AstralStalker", 0.05 } },
		value = 600,
	},
	{
		id = "StarseerEye", name = "Starseer's Eye", rarity = "Legendary", tier = 4, sprite = "eye_starseer",
		text = "Hurt its wearer and the sky falls on the culprit.",
		effects = { { kind = "starfall", chance = 0.5, count = 3, damage = 60, radius = 30 } },
		drops = { { "Starseer", 0.1 } },
		value = 650,
	},
	{
		id = "StarCharm", name = "Fallen Star Charm", rarity = "Legendary", tier = 4, sprite = "fallen_star",
		text = "Still warm from the fall.",
		buffs = { maxMana = 40, manaRegen = 3, abilityDamage = 0.1 },
		drops = { { "StarSprite", 0.04 } },
		value = 600,
	},
	{
		id = "DragonIdol", name = "Spirit Dragon Idol", rarity = "Legendary", tier = 4, sprite = "idol_dragon",
		text = "A dragon's spirit, bound to you. It breathes on your enemies.",
		effects = { { kind = "spirit", damage = 70, every = 2.2, range = 40, style = "dragon" } },
		chests = { "StarfallHollow" },
		value = 800,
	},
	{
		id = "VoidRing", name = "Void Ring", rarity = "Legendary", tier = 4, sprite = "ring_void",
		text = "A ring with nothing at its centre.",
		buffs = { critChance = 0.15, lifesteal = 0.05 },
		chests = { "StarfallHollow" },
		value = 700,
	},
	{
		id = "VoidAmulet", name = "Void Heart", rarity = "Legendary", tier = 4, sprite = "amulet_void",
		text = "Vitality and mana, fed through a void core.",
		buffs = { maxHealth = 60, maxMana = 60, weaponDamage = 0.1, abilityDamage = 0.1 },
		craft = { station = "EnchantingTable", ingredients = { VoidCore = 1, VitalityAmulet = 1, ManaAmulet = 1, MythrilIngot = 4 } },
		value = 700,
	},

	-- =======================================================================
	-- Boss trophies: a third of kills drop one
	-- =======================================================================
	{
		id = "RoyalGel", name = "Royal Gel", rarity = "Epic", tier = 1, sprite = "gel_royal",
		text = "The Slime Emperor's own jelly. Very bouncy.",
		buffs = { extraJumps = 1, jumpBoost = 0.2, maxHealth = 20 },
		drops = { { "SlimeEmperor", 0.33 } },
		value = 300,
	},
	{
		id = "EyeOfInsight", name = "Eye of Insight", rarity = "Epic", tier = 3, sprite = "eye_insight",
		text = "Everything has a weak spot. It shows you where.",
		buffs = { critChance = 0.12, light = 24 },
		drops = { { "AllSeeingEye", 0.33 } },
		value = 400,
	},
	{
		id = "BlightScale", name = "Blightborer's Scale", rarity = "Legendary", tier = 3, sprite = "scale_blight",
		text = "Bite it and it bites back, twice as hard.",
		buffs = { defense = 20, thorns = 0.5 },
		drops = { { "Blightborer", 0.33 } },
		value = 500,
	},
	{
		id = "SignusSigil", name = "Sigil of Signus", rarity = "Legendary", tier = 4, sprite = "sigil_signus",
		text = "The eclipse remembers you. So do the stars.",
		buffs = { abilityDamage = 0.25 },
		effects = { { kind = "starfall", chance = 0.3, count = 2, damage = 50, radius = 30 } },
		drops = { { "Signus", 0.33 } },
		value = 700,
	},
}

AccessoryCatalog.byId = {}
for _, entry in ipairs(AccessoryCatalog.Entries) do
	assert(AccessoryCatalog.byId[entry.id] == nil, "AccessoryCatalog: duplicate id " .. entry.id)
	AccessoryCatalog.byId[entry.id] = entry
end

return AccessoryCatalog
