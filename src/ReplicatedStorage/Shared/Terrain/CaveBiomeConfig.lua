--[[
	CaveBiomeConfig

	The underground biomes: places deep in the caves that look, light and
	grow differently from the caves around them, as Terraria's glowing
	mushroom biome does. CaveBiomeMap reads this; nothing in here is code.

	===========================================================================
	WHERE ONE IS
	===========================================================================

	A cave biome is a ZONE round the hub of one cave (CaveMap: the first
	chamber of a Large system, the first lobe of a Colossal hall, the start of
	a Network). Each such cave rolls once, by a hash of its grid cell, whether
	it hosts a biome and which: so a zone always has a real cave in it, and
	the same seed always puts the same biome in the same cave, whatever order
	the chunks load in.

	The zone is a rounded blob `radius` blocks across the ground and a
	fraction of that tall, its edge wobbled by noise so it does not read as a
	circle. Every cave cell inside it belongs to the biome - the hub's own
	cave and any tunnel of another cave that passes through. A cell above
	`minDepth` never does, whatever the zone covers: that is the biome's
	DEPTH MINIMUM, measured in blocks below the generated ground of that
	column. A cave only hosts a biome when its hub is deep enough for the
	zone's middle to clear it.

	Some biomes only form under certain surface biomes: `surface` lists the
	surface biomes (at the cave's origin column) that may host one, each
	with a chance multiplier. A surface biome left out never hosts it.
	Corruption and Crimson are left out of every list: their caves already
	belong to the infection.

	When two zones overlap, the one earlier in Order wins the shared cells.

	===========================================================================
	WHAT CHANGES INSIDE
	===========================================================================

	  skin      the blocks facing the cave air, by face: `floor` (air above
	            it), `ceiling` (air below it) and `wall` (anything else
	            beside the air). Only that one-block skin: dig past it and
	            you are in the ordinary stone. Ore the walls show
	            (OreConfig.CaveExposure) still shows through the skin.
	  accent    optional { block, share, patchBlocks, on = { floor = true,
	            wall = true, ceiling = true } }: patches of another block in
	            the skin - magma pools in an ash floor, moss up a wall. A
	            hashed grid of patchBlocks-sized cubes, so a patch is solid
	            and merges into a few Parts rather than speckling.
	  decorations   CaveDecorConfig.Biomes[<this biome's key>]
	  light     BiomeLighting.CaveBiomes[<key>] (WorldLighting, per player)
	  scroll    BiomeProgression.Biomes[<key>] (BiomeScroll: "ENTERING ...")

	The new blocks and decorations are placeholders until their models are
	in ReplicatedStorage.TerrainAssets.Blocks (SurfaceBlockConfig and
	CaveDecorConfig `note` say what each should look like).

	===========================================================================
	FIELDS
	===========================================================================

	  minDepth   blocks below the column's ground before a cell can belong.
	  maxDepth   optional: a cave whose zone middle lies deeper than this
	             does not host the biome (Lush Hollow stays near the top).
	  hosts      { [category] = chance }: the chance one cave of that
	             category (Small, Network, Large, Colossal) hosts this biome,
	             before the surface multiplier. A category left out never
	             does. Small caves are shallow and short; none host one.
	  surface    { [surface biome] = multiplier }.
	  radius     { min, max } blocks, the zone's horizontal radius.
	  heightScale   the zone's vertical radius as a fraction of `radius`.
	  rise       how far above the hub the zone's middle sits, as a fraction
	             of `radius`. Halls rise from their floor, so a little up.
	  skin, accent   see above.
	  sideCaves  { min, max }: extra side tunnels the host cave grows from
	             near its hub, each ending in a pocket, a loop or a mouth, so
	             the biome is a place to explore and not one room. Only cells
	             inside the zone wear the biome.
	  worldChance   optional: the chance a world has this biome at all,
	             rolled once per seed. Without it every world can.
	  onePerWorld   optional: a world that has the biome has exactly one,
	             in a cave chosen once per seed among every cave of a
	             `hosts` kind (the chances are not used) under an allowed
	             surface, deep enough for minDepth and at least
	             `minDistance` blocks from spawn. No such cave, no biome.

	RARITY, measured over six seeds on the 6160-block world at
	DensityMultiplier 1 (mean per world, and the range): Glowshroom Grotto
	6.8 (2-10), Magma Depths 5.3 (2-10, most under Desert), Lush Hollow 4.7
	(1-8, as much Plains as the seed has), Glacial Rift 4.0 (2-6, Snow
	only), Prismatic Geode 1.2 (0-3: some worlds have none). In game,
	/tp cavebiome count says a seed's; CaveBiomeMap.census in code.
]]

local CaveBiomeConfig = {}

-- Master switch. Off, and no cave is anything but its surface biome's.
CaveBiomeConfig.Enabled = true

-- Earlier wins where two zones overlap. Rarest first, so a geode is never
-- painted over by the grotto next door.
CaveBiomeConfig.Order = { "StarfallHollow", "PrismaticGeode", "MagmaDepths", "GlacialRift", "MushroomGrotto", "LushHollow" }

-- How far the zone's edge wobbles, as a fraction of its radius, and the
-- scale of that wobble in blocks.
CaveBiomeConfig.EdgeWobble = 0.22
CaveBiomeConfig.EdgeWobbleScaleBlocks = 18

CaveBiomeConfig.Biomes = {
	-- Moss, ferns and glowing berry vines: the surface's green reaching
	-- down into a Plains cave. The first cave biome most players find.
	LushHollow = {
		minDepth = 18,
		maxDepth = 90,
		hosts = { Network = 0.4, Large = 0.3 },
		surface = { Plains = 1 },
		radius = { min = 58, max = 80 },
		sideCaves = { min = 3, max = 5 },
		heightScale = 0.5,
		rise = 0.1,
		skin = { floor = "MossBlock", wall = "MossyStone", ceiling = "RootedDirt" },
		accent = { block = "MossBlock", share = 0.3, patchBlocks = 3, on = { wall = true } },
	},

	-- Terraria's glowing mushroom biome: blue mushroom grass, giant
	-- glowing mushrooms, hanging spores. Under any clean ground but the
	-- Snow, whose deep caves are the Glacial Rift's.
	MushroomGrotto = {
		minDepth = 40,
		hosts = { Large = 0.16, Colossal = 0.24 },
		surface = { Plains = 1, Desert = 0.7, Hallow = 1 },
		radius = { min = 66, max = 92 },
		sideCaves = { min = 3, max = 5 },
		heightScale = 0.5,
		rise = 0.15,
		skin = { floor = "Mycelium", wall = "MushroomMud", ceiling = "MushroomMud" },
	},

	-- Blue glacier ice, ice spires and frozen remains, under the Snow only.
	GlacialRift = {
		minDepth = 36,
		hosts = { Network = 0.35, Large = 0.55, Colossal = 0.6 },
		surface = { Snow = 1 },
		radius = { min = 62, max = 88 },
		sideCaves = { min = 3, max = 5 },
		heightScale = 0.55,
		rise = 0.1,
		skin = { floor = "Permafrost", wall = "GlacierIce", ceiling = "GlacierIce" },
	},

	-- The volcano layer: basalt, ash, pools of cracked magma and ember
	-- crystals, deep down. Anywhere clean, most often under the Desert.
	MagmaDepths = {
		minDepth = 100,
		hosts = { Large = 0.12, Colossal = 0.2 },
		surface = { Plains = 1, Desert = 2, Snow = 0.5, Hallow = 1 },
		radius = { min = 70, max = 96 },
		sideCaves = { min = 3, max = 6 },
		heightScale = 0.5,
		rise = 0.15,
		skin = { floor = "Ashstone", wall = "Basalt", ceiling = "Basalt" },
		accent = { block = "MagmaRock", share = 0.35, patchBlocks = 4, on = { floor = true } },
	},

	-- Very rare: a small hollow lined with crystal, very deep. Most often
	-- under the Hallow.
	PrismaticGeode = {
		minDepth = 110,
		hosts = { Large = 0.06, Colossal = 0.1 },
		surface = { Plains = 1, Desert = 1, Snow = 1, Hallow = 2.5 },
		radius = { min = 34, max = 48 },
		sideCaves = { min = 2, max = 3 },
		heightScale = 0.7,
		rise = 0.2,
		skin = { floor = "Calcite", wall = "GeodeCrystal", ceiling = "GeodeCrystal" },
	},

	-- The legend: where a star fell and burned down into the earth. About
	-- one world in fifty has one, and never more than one: a cave near the
	-- bottom of the world, far from spawn.
	StarfallHollow = {
		worldChance = 0.02,
		onePerWorld = true,
		minDistance = 1200,
		minDepth = 140,
		hosts = { Large = 1, Colossal = 1 },
		surface = { Plains = 1, Desert = 1, Snow = 1, Hallow = 1 },
		radius = { min = 60, max = 84 },
		sideCaves = { min = 3, max = 5 },
		heightScale = 0.5,
		rise = 0.15,
		skin = { floor = "Stardust", wall = "Meteorite", ceiling = "Meteorite" },
		accent = { block = "StarIron", share = 0.18, patchBlocks = 2, on = { wall = true, ceiling = true } },
	},
}

-- Zones per seed are cached by cave; this many before the cache is cleared.
CaveBiomeConfig.ZoneCacheLimit = 4096

--[[
	Fails loudly at init. `categories` is CaveConfig.Categories and
	`surfaceBiomes` BiomeConfig.Definitions, passed in by CaveBiomeMap so
	this file needs nothing but itself.
]]
function CaveBiomeConfig.validate(categories, surfaceBiomes)
	local seen = {}
	for _, name in ipairs(CaveBiomeConfig.Order) do
		assert(CaveBiomeConfig.Biomes[name], "[CaveBiomeConfig] Order names unknown biome " .. name)
		assert(not seen[name], "[CaveBiomeConfig] Order lists " .. name .. " twice")
		seen[name] = true
	end
	assert(CaveBiomeConfig.EdgeWobble >= 0 and CaveBiomeConfig.EdgeWobble < 0.5,
		"[CaveBiomeConfig] EdgeWobble must be in [0, 0.5)")
	assert(CaveBiomeConfig.EdgeWobbleScaleBlocks > 0, "[CaveBiomeConfig] EdgeWobbleScaleBlocks must be positive")

	for name, def in pairs(CaveBiomeConfig.Biomes) do
		local label = "[CaveBiomeConfig] " .. name
		assert(seen[name], label .. " is not in Order")
		assert(type(def.minDepth) == "number" and def.minDepth >= 8, label .. ".minDepth must be at least 8")
		assert(def.maxDepth == nil or (type(def.maxDepth) == "number" and def.maxDepth > def.minDepth + 4),
			label .. ".maxDepth must lie below minDepth")
		assert(type(def.hosts) == "table" and next(def.hosts) ~= nil, label .. ".hosts needs a category")
		for category, chance in pairs(def.hosts) do
			assert(categories[category], label .. ".hosts names unknown category " .. tostring(category))
			assert(type(chance) == "number" and chance >= 0 and chance <= 1, label .. ".hosts chances must be in [0, 1]")
		end
		assert(type(def.surface) == "table" and next(def.surface) ~= nil, label .. ".surface needs a biome")
		for biome, multiplier in pairs(def.surface) do
			assert(surfaceBiomes[biome], label .. ".surface names unknown biome " .. tostring(biome))
			assert(type(multiplier) == "number" and multiplier > 0, label .. ".surface multipliers must be positive")
		end
		assert(type(def.radius) == "table" and def.radius.min >= 8 and def.radius.max >= def.radius.min,
			label .. ".radius needs 8 <= min <= max")
		assert(def.radius.max <= 110, label .. ".radius.max over 110 would make the chunk search wide")
		assert(type(def.sideCaves) == "table" and def.sideCaves.min >= 0 and def.sideCaves.max >= def.sideCaves.min
			and def.sideCaves.max <= 8, label .. ".sideCaves needs 0 <= min <= max <= 8")
		assert(def.worldChance == nil or (type(def.worldChance) == "number" and def.worldChance > 0 and def.worldChance <= 1),
			label .. ".worldChance must be in (0, 1]")
		assert(not def.onePerWorld or (type(def.minDistance) == "number" and def.minDistance >= 0),
			label .. ": a onePerWorld biome needs minDistance (blocks from spawn)")
		assert(type(def.heightScale) == "number" and def.heightScale > 0.2 and def.heightScale <= 1,
			label .. ".heightScale must be in (0.2, 1]")
		assert(type(def.rise) == "number" and def.rise >= 0 and def.rise < 0.5, label .. ".rise must be in [0, 0.5)")
		assert(type(def.skin) == "table", label .. ".skin is required")
		for _, face in ipairs({ "floor", "wall", "ceiling" }) do
			assert(type(def.skin[face]) == "string" and def.skin[face] ~= "", label .. ".skin." .. face .. " must be a block name")
		end
		local accent = def.accent
		if accent then
			assert(type(accent.block) == "string" and accent.block ~= "", label .. ".accent.block must be a block name")
			assert(type(accent.share) == "number" and accent.share > 0 and accent.share < 1, label .. ".accent.share must be in (0, 1)")
			assert(type(accent.patchBlocks) == "number" and accent.patchBlocks >= 1, label .. ".accent.patchBlocks must be at least 1")
			assert(type(accent.on) == "table" and next(accent.on) ~= nil, label .. ".accent.on needs a face")
		end
	end
end

return CaveBiomeConfig
