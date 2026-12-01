--[[
	BiomeProgression

	How geared a player should be before walking into each biome. Advice only:
	nothing here blocks a door or changes a hit. The biome-entry scroll
	(StarterPlayerScripts.BiomeScroll) shows it beside the player's own Defense;
	the danger itself is meant to come from the biome's enemies being balanced
	to it.

		BiomeProgression.get(biome)                -> entry (never nil)
		BiomeProgression.recommendedDefense(biome) -> number

	BALANCING

	Edit `Biomes` below. `recommendedDefense` is compared with
	CombatService.getDefense (armour slot + gear `buffs.defense`); 0 means no
	recommendation. The steps are the armour you can make (ItemDefinitions):
	Leather 10, Iron 25, Gold 45, Mythril 75.

	The danger is `EnemyScale`, at the bottom: how much harder every creature
	that lives in a place hits, and how much more health it has, than the
	numbers in its EnemyConfig definition (which are its Plains numbers).
	Nothing here looks at the player. A biome is hard because its creatures
	hit hard, and armour is what you can do about it (CombatConfig.mitigate).
	Worked through for a 100-health player and a typical big hit of 15:

	  Plains      x1   15     anyone
	  Desert      x1.8 27     Leather takes 19
	  Tundra      x2.6 39     3 hits kill the unarmoured; Iron takes 20
	  Corruption  x8   120    one hit kills without armour; Gold takes 43
	  Magma       x10  150    Mythril takes 38
]]

local BiomeProgression = {}

BiomeProgression.Biomes = {
	Plains = {
		displayName = "Plains",
		epithet = "Where every journey begins",
		recommendedDefense = 0,
	},
	Desert = {
		displayName = "Desert",
		epithet = "The sun is not the only thing that bites",
		recommendedDefense = 10,
	},
	Snow = {
		displayName = "Tundra",
		epithet = "Cold enough to stop a heart",
		recommendedDefense = 25,
	},
	Hallow = {
		displayName = "Hallow",
		epithet = "Beautiful, and not kind",
		recommendedDefense = 45,
	},
	Crimson = {
		displayName = "Crimson",
		epithet = "The land itself is bleeding",
		recommendedDefense = 45,
	},
	Corruption = {
		displayName = "Corruption",
		epithet = "Nothing here was meant to live",
		recommendedDefense = 45,
	},

	-- Cave biomes (Shared.Terrain.CaveBiomeConfig), announced on the way in.
	LushHollow = {
		displayName = "Lush Hollow",
		epithet = "Something down here still grows",
		recommendedDefense = 10,
	},
	MushroomGrotto = {
		displayName = "Glowshroom Grotto",
		epithet = "Lit by things that are not quite alive",
		recommendedDefense = 10,
	},
	GlacialRift = {
		displayName = "Glacial Rift",
		epithet = "Ice older than the sky above it",
		recommendedDefense = 25,
	},
	MagmaDepths = {
		displayName = "Magma Depths",
		epithet = "The world's heart, and it is burning",
		recommendedDefense = 75,
	},
	StarfallHollow = {
		displayName = "Starfall Hollow",
		epithet = "Where a star came down to sleep",
		recommendedDefense = 75,
	},
	PrismaticGeode = {
		displayName = "Prismatic Geode",
		epithet = "Few have seen it. Fewer have left it",
		recommendedDefense = 75,
	},
}

-- Islands have no biomes (PlayerBiome publishes none there); the scroll shows
-- this instead, with the island's own name.
BiomeProgression.Island = {
	displayName = "Island",
	epithet = "A safe harbour",
	recommendedDefense = 0,
}

--[[
	How much harder the creatures of each place are than their definition:
	`damage` multiplies every hit they land (contact, lunge and every trait
	attack, through EnemyService's damageScale), `health` their hit points.
	Keyed by where a creature lives, as EnemyConfig's `spawnBiomes` names it:
	a surface biome, a landform, a cave biome, or "Caves". Applied by
	EnemyService.setTier to wild creatures (EnemySpawner) and to /spawn; a
	boss and anything a boss summons keep their own numbers.
]]
BiomeProgression.EnemyScale = {
	Plains = { damage = 1, health = 1 },
	Lakeland = { damage = 1.3, health = 1.15 },
	Desert = { damage = 1.8, health = 1.3 },
	Snow = { damage = 2.6, health = 1.5 },
	Hallow = { damage = 7, health = 1.9 },
	Crimson = { damage = 8, health = 2 },
	Corruption = { damage = 8, health = 2 },

	Caves = { damage = 1.3, health = 1.15 },
	LushHollow = { damage = 1.5, health = 1.2 },
	MushroomGrotto = { damage = 2, health = 1.35 },
	GlacialRift = { damage = 3, health = 1.6 },
	MagmaDepths = { damage = 10, health = 2.4 },
	StarfallHollow = { damage = 10, health = 2.4 },
	PrismaticGeode = { damage = 10, health = 2.4 },
}

local UNSCALED = { damage = 1, health = 1 }

-- Damage and health multipliers for creatures living at `where` (1, 1 when
-- the place has no entry).
function BiomeProgression.enemyScale(where: string?): (number, number)
	local scale = (where and BiomeProgression.EnemyScale[where]) or UNSCALED
	return scale.damage, scale.health
end

local NONE = { displayName = "", epithet = "", recommendedDefense = 0 }

function BiomeProgression.get(biome: string?)
	return (biome and BiomeProgression.Biomes[biome]) or NONE
end

function BiomeProgression.recommendedDefense(biome: string?): number
	return BiomeProgression.get(biome).recommendedDefense or 0
end

return BiomeProgression
