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
	recommendation. Placeholder values until the enemies are balanced.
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
		recommendedDefense = 5,
	},
	Snow = {
		displayName = "Tundra",
		epithet = "Cold enough to stop a heart",
		recommendedDefense = 5,
	},
	Hallow = {
		displayName = "Hallow",
		epithet = "Beautiful, and not kind",
		recommendedDefense = 15,
	},
	Crimson = {
		displayName = "Crimson",
		epithet = "The land itself is bleeding",
		recommendedDefense = 15,
	},
	Corruption = {
		displayName = "Corruption",
		epithet = "Nothing here was meant to live",
		recommendedDefense = 15,
	},

	-- Cave biomes (Shared.Terrain.CaveBiomeConfig), announced on the way in.
	LushHollow = {
		displayName = "Lush Hollow",
		epithet = "Something down here still grows",
		recommendedDefense = 3,
	},
	MushroomGrotto = {
		displayName = "Glowshroom Grotto",
		epithet = "Lit by things that are not quite alive",
		recommendedDefense = 8,
	},
	GlacialRift = {
		displayName = "Glacial Rift",
		epithet = "Ice older than the sky above it",
		recommendedDefense = 10,
	},
	MagmaDepths = {
		displayName = "Magma Depths",
		epithet = "The world's heart, and it is burning",
		recommendedDefense = 20,
	},
	StarfallHollow = {
		displayName = "Starfall Hollow",
		epithet = "Where a star came down to sleep",
		recommendedDefense = 20,
	},
	PrismaticGeode = {
		displayName = "Prismatic Geode",
		epithet = "Few have seen it. Fewer have left it",
		recommendedDefense = 20,
	},
}

-- Islands have no biomes (PlayerBiome publishes none there); the scroll shows
-- this instead, with the island's own name.
BiomeProgression.Island = {
	displayName = "Island",
	epithet = "A safe harbour",
	recommendedDefense = 0,
}

local NONE = { displayName = "", epithet = "", recommendedDefense = 0 }

function BiomeProgression.get(biome: string?)
	return (biome and BiomeProgression.Biomes[biome]) or NONE
end

function BiomeProgression.recommendedDefense(biome: string?): number
	return BiomeProgression.get(biome).recommendedDefense or 0
end

return BiomeProgression
