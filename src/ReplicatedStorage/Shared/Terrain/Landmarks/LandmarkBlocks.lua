--[[
	LandmarkBlocks

	Every structure's own blocks, and what stands in for each until it has a
	finished one. Designs ask for a ROLE ("Wall"); the block's name is the
	palette's prefix and the role ("FarmholdWall").

	  LandmarkBlocks.palette(id)     -> { [role] = entry }
	  LandmarkBlocks.nameOf(entry, turn) -> block name
	  LandmarkBlocks.seeThrough      block name -> true
	  LandmarkBlocks.missingModels(present)

	DROPS: a structure block drops what it is made of (`drop`): a cube its
	base block (planks give Wood Plank), furniture its placeable decor item,
	cloth, bone, flesh, glass and plants the nearest material; water and
	blood nothing. Otherwise it is a block in every way: mined, built
	against, built in place of, regrown when abandoned.

	MOSTLY WHOLE BLOCKS: everything but the furniture fills its 4x4x4 cell.
	Crops, weeds, flowers, bones and spikes are full blocks, not stalks.

	DROPPING IN A FINISHED BLOCK
	Put a 4-stud Part named exactly the block's name in
	ReplicatedStorage.TerrainAssets.Blocks with a Texture on each face. That is
	all: authored blocks always win. For a prop (kind "prop") give
	the Part the attribute CellArt and weld the art to it as children, like
	the cave decorations. A prop that turns needs only the un-suffixed name;
	BlockParts builds _R1.._R3 from it (Terrain.PlaceholderArt).

	The placeholders:
	  cube   an existing block's textures, tinted (`look`, `tint`)
	  flat   a plain colour and material, where no existing block is close
	  clear  a see-through cube
	  liquid a see-through cube walked through (water, blood)
	  prop   an existing decor model standing in the cell (`decor`)

	Never rename a block once a world has generated with it.

	SHARED BLOCKS: a palette with `base` = another palette's id has every role
	of that one it does not name itself, as the very same blocks (the cave
	structures share CaveKit's timber, crates and lamps this way, so a role
	is a new block only where a structure needs its own look).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = script.Parent.Parent.Parent
local BlockConfig = require(Shared:WaitForChild("Blocks"):WaitForChild("BlockConfig"))
local PlaceConfig = require(Shared:WaitForChild("PlaceConfig"))
local SoundConfig = require(Shared:WaitForChild("Audio"):WaitForChild("SoundConfig"))

local LandmarkBlocks = {}

LandmarkBlocks.ModelFolder = "ReplicatedStorage.TerrainAssets.Blocks"

local BREAK_SECONDS = { soft = 0.5, sand = 0.45, wood = 0.6, stone = 1.5 }

local rgb = Color3.fromRGB
local M = Enum.Material

-- What a cube built from an existing block drops: that block, as an item.
-- The plank looks are one item between them.
local LOOK_DROPS = { OakPlank = "WoodPlank", BirchPlank = "WoodPlank" }

local function cube(look, tint, group, note, drop)
	return { look = look, color = tint, group = group, note = note, drop = drop or LOOK_DROPS[look] or look }
end

local function flat(color, material, group, note, drop)
	return { color = color, material = material, group = group, note = note, drop = drop }
end

-- SmoothPlastic, not Glass: Glass panes vanished against a biome's sky.
local function clear(color, transparency, note)
	return {
		color = color, material = M.SmoothPlastic, group = "stone", note = note, drop = "Glass",
		transparency = transparency, seeThrough = true, collides = true,
	}
end

-- Water, a pool, blood: a whole cell of it, walked through, drops nothing.
local function liquid(color, transparency, note)
	return {
		color = color, material = M.SmoothPlastic, group = "soft", note = note, drop = false,
		transparency = transparency, seeThrough = true, collides = false,
	}
end

-- A whole cell of something walked through and seen through: hanging vines,
-- a spore veil, cobweb.
local function curtain(color, material, transparency, note, drop)
	return {
		color = color, material = material, group = "soft", note = note, drop = drop or false,
		transparency = transparency, seeThrough = true, collides = false,
	}
end

-- A piece of furniture, the placeable decor of that id: it drops that item.
-- options: turn (has a facing), walk (walked through).
local function prop(decor, note, options)
	options = options or {}
	return {
		decor = decor, note = note, group = options.group or "wood", drop = decor,
		turn = options.turn, seeThrough = true, collides = not options.walk,
		unmerged = true,
	}
end

local BONE = rgb(226, 214, 188)

LandmarkBlocks.Palettes = {
	Farmhold = { prefix = "Farmhold", roles = {
		Foundation = cube("Cobblestone", rgb(224, 214, 196), "stone", "Fieldstone footing, warm grey."),
		MossStone = cube("Cobblestone", rgb(150, 190, 120), "stone", "The fieldstone overgrown with moss."),
		Timber = cube("OakPlank", rgb(146, 108, 78), "wood", "Dark weathered oak beam."),
		Wall = cube("BirchPlank", rgb(255, 250, 242), "wood", "Pale clapboard wall."),
		Rot = cube("BirchPlank", rgb(210, 200, 188), "wood", "The clapboard gone grey and split."),
		Barn = cube("OakPlank", rgb(214, 104, 84), "wood", "Faded red barn board."),
		Floor = cube("OakPlank", rgb(222, 190, 150), "wood", "Worn floor boards."),
		Thatch = cube("Sand", rgb(206, 168, 92), "soft", "Straw thatch with a ragged edge."),
		Shingle = cube("OakPlank", rgb(104, 112, 120), "wood", "Slate-blue wooden shingles."),
		Path = cube("Dirt", rgb(255, 224, 188), "soft", "Packed dirt path."),
		Soil = cube("Dirt", rgb(150, 124, 108), "soft", "Tilled dark soil in furrows."),
		Leaves = flat(rgb(74, 116, 52), M.Grass, "soft", "Ivy and leaves, a full block.", "Herb"),
		Glass = clear(rgb(190, 214, 206), 0.45, "Dusty window pane."),
		Water = liquid(rgb(56, 108, 150), 0.25, "Still well water, a whole cell of it."),
		Crop = flat(rgb(214, 184, 90), M.Grass, "soft", "Ripe wild wheat, a full block.", "Wheat"),
		Weed = flat(rgb(94, 140, 62), M.Grass, "soft", "Overgrown weeds, a full block.", "Herb"),
		Fence = cube("OakPlank", rgb(150, 112, 80), "wood", "Split-rail fence, a full block."),
		Barrel = prop("Barrel", "Old farm barrel."),
		Crate = prop("SupplyCrate", "Produce crate."),
		Hay = prop("HayBale", "Mouldering hay bale.", { turn = true }),
		Trough = prop("WaterTrough", "Dry trough.", { turn = true }),
		Table = prop("WoodenTable", "Kitchen table."),
		Chair = prop("WoodenChair", "Kitchen chair.", { turn = true }),
		Shelf = prop("Bookshelf", "Pantry shelf.", { turn = true }),
		Hearth = prop("StoneFireplace", "Cold stone hearth.", { turn = true, group = "stone" }),
		Lamp = prop("Lantern", "Guttering lantern.", { walk = true }),
		Scarecrow = prop("Scarecrow", "Tattered scarecrow.", { turn = true }),
	} },

	Camp = { prefix = "Camp", roles = {
		Log = cube("OakPlank", rgb(134, 96, 70), "wood", "Rough log."),
		Plank = cube("OakPlank", rgb(226, 196, 156), "wood", "Split-log board."),
		Canvas = flat(rgb(198, 178, 136), M.Fabric, "soft", "Patched canvas.", "Canvas"),
		Patch = flat(rgb(132, 150, 98), M.Fabric, "soft", "Green canvas patch.", "Canvas"),
		Leaves = flat(rgb(88, 124, 56), M.Grass, "soft", "Woven branches.", "Stick"),
		Ground = cube("Dirt", rgb(240, 208, 176), "soft", "Trampled earth."),
		Stone = cube("Cobblestone", rgb(196, 196, 186), "stone", "Fire-ring stone."),
		Fire = prop("Campfire", "Campfire.", { walk = true }),
		Crate = prop("SupplyCrate", "Supply crate."),
		Barrel = prop("Barrel", "Water barrel."),
		Firewood = prop("FirewoodPile", "Stacked firewood.", { turn = true }),
		Seat = prop("WoodenBench", "Log seat.", { turn = true }),
		Rack = prop("WeaponRack", "Drying rack.", { turn = true }),
		Pot = prop("Cauldron", "Cooking pot."),
		Lamp = prop("Lantern", "Camp lantern.", { walk = true }),
		Sign = prop("Signpost", "Trail sign.", { turn = true }),
		Basket = prop("FlowerPot", "Basket of foraged plants.", { walk = true }),
	} },

	-- A goblin camp on the Plains: hide tents round a bonfire, stakes, loot.
	GoblinCamp = { prefix = "GoblinCamp", roles = {
		Hide = flat(rgb(150, 110, 70), M.Fabric, "soft", "Stitched goblin hide.", "Leather"),
		HideDark = flat(rgb(108, 76, 50), M.Fabric, "soft", "Patched dark hide.", "Leather"),
		Pole = cube("OakPlank", rgb(120, 86, 58), "wood", "Crooked tent pole."),
		Stake = cube("OakPlank", rgb(140, 104, 70), "wood", "Sharpened stake."),
		StakeTip = cube("OakPlank", rgb(196, 166, 124), "wood", "Whittled stake point."),
		Totem = cube("OakPlank", rgb(78, 58, 42), "wood", "Charred totem pole."),
		Paint = flat(rgb(170, 46, 40), M.SmoothPlastic, "wood", "A totem daubed in red.", "WoodPlank"),
		Mud = cube("Dirt", rgb(176, 140, 104), "soft", "Trampled mud."),
		Ash = cube("Dirt", rgb(96, 90, 88), "soft", "Ash and cinders."),
		Stone = cube("Cobblestone", rgb(170, 170, 160), "stone", "Fire-ring stone."),
		Fire = prop("Campfire", "Goblin bonfire.", { walk = true }),
		Brazier = prop("Brazier", "A stolen brazier."),
		Skulls = prop("SkullCandle", "A skull with a candle in it.", { walk = true }),
		Loot = prop("TreasurePile", "A heap of stolen loot."),
		Crate = prop("SupplyCrate", "A stolen supply crate."),
		Barrel = prop("Barrel", "A stolen barrel."),
		Rack = prop("WeaponRack", "A rack of crude weapons.", { turn = true }),
		Pot = prop("Cauldron", "The stew pot."),
		Firewood = prop("FirewoodPile", "A firewood heap.", { turn = true }),
		Banner = prop("Banner", "A tattered war banner.", { turn = true }),
		Stool = prop("Stool", "A crude stool."),
	} },

	-- A Mudmask village: round mud huts under reed thatch, a painted totem.
	MudmaskVillage = { prefix = "Mudmask", roles = {
		Wall = cube("Dirt", rgb(170, 128, 90), "soft", "Daubed mud wall."),
		Wattle = cube("OakPlank", rgb(150, 112, 74), "wood", "Woven wattle."),
		Thatch = cube("Sand", rgb(206, 176, 100), "soft", "Reed thatch."),
		ThatchDark = cube("Sand", rgb(168, 138, 72), "soft", "Old reed thatch."),
		Totem = cube("OakPlank", rgb(150, 100, 60), "wood", "Carved totem pole."),
		Teal = flat(rgb(52, 150, 148), M.SmoothPlastic, "wood", "Totem carving painted teal.", "WoodPlank"),
		Orange = flat(rgb(226, 120, 46), M.SmoothPlastic, "wood", "Totem carving painted orange.", "WoodPlank"),
		Leaves = flat(rgb(76, 150, 60), M.Grass, "soft", "Bound fronds.", "Stick"),
		Mud = cube("Dirt", rgb(150, 112, 80), "soft", "Packed mud floor."),
		Stone = cube("Cobblestone", rgb(170, 170, 160), "stone", "Hearth stone."),
		Fire = prop("Campfire", "The village fire.", { walk = true }),
		Torch = prop("StandingTorch", "A reed torch.", { walk = true }),
		Drum = prop("Barrel", "A hide drum."),
		Rack = prop("WeaponRack", "A spear rack.", { turn = true }),
		Pot = prop("Cauldron", "A clay pot."),
		Basket = prop("FlowerPot", "A woven basket.", { walk = true }),
		Rug = prop("Rug", "A woven mat.", { walk = true }),
	} },

	Observatory = { prefix = "Observatory", roles = {
		Wall = cube("Stone", rgb(255, 222, 176), "stone", "Cut sandstone ashlar."),
		Worn = cube("Cobblestone", rgb(232, 194, 150), "stone", "The ashlar, cracked and worn."),
		Base = cube("Cobblestone", rgb(210, 172, 128), "stone", "Heavy plinth stone."),
		Trim = cube("Stone", rgb(108, 160, 214), "stone", "Band of faded lapis glaze."),
		Floor = cube("Stone", rgb(150, 140, 160), "stone", "Dark star-chart floor tile."),
		Star = flat(rgb(246, 216, 128), M.Foil, "stone", "Floor tile with an inlaid gold star.", "Stone"),
		Brass = flat(rgb(176, 134, 62), M.Metal, "stone", "Tarnished brass.", "Nails"),
		Copper = flat(rgb(96, 158, 140), M.Metal, "stone", "Verdigris copper dome plate.", "Nails"),
		Drift = cube("Sand", rgb(255, 255, 255), "sand", "Wind-piled sand."),
		Rubble = cube("Cobblestone", rgb(186, 152, 112), "stone", "Fallen masonry."),
		Telescope = prop("Telescope", "The great telescope.", { turn = true, group = "stone" }),
		Globe = prop("Globe", "Star globe."),
		Desk = prop("Desk", "Astronomer's desk.", { turn = true }),
		Shelf = prop("Bookshelf", "Scroll shelf.", { turn = true }),
		Brazier = prop("Brazier", "Bronze brazier.", { group = "stone" }),
		Urn = prop("FlowerPot", "Clay urn."),
		Torch = prop("StandingTorch", "Standing torch.", { walk = true }),
		Scrub = flat(rgb(150, 132, 78), M.Grass, "soft", "Dead desert scrub, a full block.", "Stick"),
	} },

	Caravan = { prefix = "Caravan", roles = {
		Wagon = cube("OakPlank", rgb(190, 150, 110), "wood", "Sun-bleached wagon board."),
		Wheel = cube("OakPlank", rgb(106, 78, 58), "wood", "Wagon wheel and axle."),
		Cloth = flat(rgb(178, 84, 62), M.Fabric, "soft", "Faded red awning.", "RedCloth"),
		Linen = flat(rgb(222, 204, 168), M.Fabric, "soft", "Bleached wagon cover.", "Canvas"),
		Drift = cube("Sand", rgb(255, 255, 255), "sand", "Wind-piled sand."),
		Pole = cube("BirchPlank", rgb(176, 140, 100), "wood", "Tent pole."),
		Bone = flat(BONE, M.Limestone, "stone", "Bleached bone.", "Bone"),
		Bones = cube("Cobblestone", BONE, "stone", "A heap of bones, a full block.", "Bone"),
		Crate = prop("SupplyCrate", "Trade crate."),
		Strongbox = prop("SupplyCrate", "Trade crate, roped shut."),
		Barrel = prop("Barrel", "Water barrel."),
		Urn = prop("FlowerPot", "Trade urn."),
		Fire = prop("Campfire", "Last campfire.", { walk = true }),
		Rug = prop("Rug", "Woven rug.", { walk = true }),
		Scrub = flat(rgb(150, 132, 78), M.Grass, "soft", "Dead desert scrub, a full block.", "Stick"),
	} },

	Frostwatch = { prefix = "Frostwatch", roles = {
		Stone = cube("Cobblestone", rgb(176, 196, 214), "stone", "Frost-rimed blue-grey stone."),
		Cracked = cube("Stone", rgb(150, 170, 196), "stone", "The stone split by ice."),
		Timber = cube("OakPlank", rgb(112, 92, 88), "wood", "Black pine beam."),
		Plank = cube("OakPlank", rgb(172, 150, 140), "wood", "Weathered pine board."),
		Stake = cube("OakPlank", rgb(140, 110, 96), "wood", "Palisade log."),
		Cap = cube("Snow", rgb(255, 255, 255), "sand", "Settled snow."),
		Roof = cube("Stone", rgb(104, 132, 176), "wood", "Dark blue shingle."),
		Ice = flat(rgb(140, 198, 232), M.Ice, "stone", "Solid blue ice.", "Snow"),
		Banner = flat(rgb(56, 92, 150), M.Fabric, "soft", "Frostwatch banner cloth.", "BlueCloth"),
		Path = cube("Stone", rgb(196, 206, 216), "stone", "Icy flagstone."),
		Slit = clear(rgb(176, 216, 236), 0.4, "Iced-over arrow slit."),
		Brazier = prop("Brazier", "Watch brazier.", { group = "stone" }),
		Fire = prop("StoneFireplace", "Great hearth.", { turn = true, group = "stone" }),
		Rack = prop("WeaponRack", "Weapon rack.", { turn = true }),
		Armor = prop("SupplyCrate", "Armoury crate."),
		Bed = prop("Bed", "Bunk.", { turn = true }),
		Table = prop("WoodenTable", "Mess table."),
		Bench = prop("WoodenBench", "Mess bench.", { turn = true }),
		Barrel = prop("Barrel", "Frozen stores."),
		Torch = prop("StandingTorch", "Standing torch.", { walk = true }),
		Dummy = prop("ArcheryTarget", "Practice target.", { turn = true }),
	} },

	Expedition = { prefix = "Expedition", roles = {
		Hull = cube("OakPlank", rgb(152, 124, 112), "wood", "Frost-bitten sled board."),
		Cabin = cube("OakPlank", rgb(214, 208, 206), "wood", "Survey hut board."),
		Tent = flat(rgb(214, 112, 62), M.Fabric, "soft", "Orange expedition canvas.", "Canvas"),
		TentShade = flat(rgb(166, 84, 52), M.Fabric, "soft", "The canvas in shadow.", "Canvas"),
		Cap = cube("Snow", rgb(255, 255, 255), "sand", "Settled snow."),
		Ice = flat(rgb(150, 206, 236), M.Ice, "stone", "Solid blue ice.", "Snow"),
		Cairn = cube("Cobblestone", rgb(172, 184, 196), "stone", "Cairn stone."),
		Crate = prop("SupplyCrate", "Expedition crate."),
		Barrel = prop("Barrel", "Fuel barrel."),
		Lamp = prop("Lantern", "Dead lantern.", { walk = true }),
		Sign = prop("Signpost", "Survey marker.", { turn = true }),
		Scope = prop("Telescope", "Survey scope.", { turn = true }),
		Firewood = prop("FirewoodPile", "Frozen firewood.", { turn = true }),
		Spike = flat(rgb(164, 214, 240), M.Ice, "stone", "Ice spike block.", "Snow"),
	} },

	Conservatory = { prefix = "Conservatory", roles = {
		Marble = cube("HallowedStone", rgb(255, 250, 244), "stone", "White pearl-veined marble."),
		Cracked = cube("HallowedStone", rgb(190, 180, 206), "stone", "The marble, cracked."),
		Frame = flat(rgb(214, 176, 96), M.Metal, "stone", "Gilded window frame.", "Nails"),
		Glass = clear(rgb(180, 226, 232), 0.5, "Pale iridescent glass."),
		RoseGlass = clear(rgb(240, 170, 214), 0.45, "Rose stained glass."),
		Tile = cube("HallowedStone", rgb(170, 214, 206), "stone", "Teal mosaic tile."),
		Soil = cube("Dirt", rgb(170, 140, 160), "soft", "Planter soil."),
		Bark = cube("BirchPlank", rgb(236, 220, 240), "wood", "Pearl-white bark."),
		Blossom = flat(rgb(236, 168, 220), M.Grass, "soft", "Blossom canopy.", "Herb"),
		Hedge = flat(rgb(120, 186, 170), M.Grass, "soft", "Silver-teal hedge.", "Herb"),
		Pool = liquid(rgb(120, 206, 226), 0.3, "Reflecting water, a whole cell of it."),
		Flower = flat(rgb(228, 140, 210), M.Grass, "soft", "Moon flower bush, a full block.", "Herb"),
		Crystal = prop("CrystalCluster", "Grown crystal.", { group = "stone" }),
		Fountain = prop("Fountain", "Dry fountain.", { group = "stone" }),
		Lamp = prop("CrystalLamp", "Crystal lamp.", { walk = true, group = "stone" }),
		Fairy = prop("FairyLantern", "Fairy lantern.", { walk = true }),
		Bench = prop("StoneBench", "Garden bench.", { turn = true, group = "stone" }),
		Pot = prop("FlowerPot", "Planter."),
	} },

	PearlCircle = { prefix = "PearlCircle", roles = {
		Stone = cube("HallowedStone", rgb(232, 226, 240), "stone", "Standing pearl stone."),
		Worn = cube("HallowedStone", rgb(184, 176, 200), "stone", "The stone, weathered."),
		Pearl = flat(rgb(250, 232, 240), M.Marble, "stone", "A great lustrous pearl block.", "HallowedStone"),
		Tile = cube("HallowedStone", rgb(180, 206, 236), "stone", "Moon-blue ring tile."),
		Blossom = flat(rgb(236, 180, 226), M.Grass, "soft", "Creeping blossom.", "Herb"),
		Pool = liquid(rgb(150, 210, 236), 0.3, "Reflecting water, a whole cell of it."),
		Flower = flat(rgb(236, 160, 214), M.Grass, "soft", "Moon flower bush, a full block.", "Herb"),
		Crystal = prop("CrystalCluster", "Grown crystal.", { group = "stone" }),
		Lamp = prop("FairyLantern", "Fairy lantern.", { walk = true }),
	} },

	Reliquary = { prefix = "Reliquary", roles = {
		Bone = flat(BONE, M.Limestone, "stone", "Great bone.", "Bone"),
		OldBone = flat(rgb(184, 160, 134), M.Limestone, "stone", "Bone stained brown.", "Bone"),
		Wall = cube("CrimsonStone", rgb(236, 210, 210), "stone", "Crimson chapel stone."),
		Dark = cube("CrimsonStone", rgb(140, 110, 120), "stone", "Near-black crimson stone."),
		Skulls = cube("Cobblestone", rgb(224, 200, 176), "stone", "Wall of packed skulls."),
		Floor = cube("Stone", rgb(124, 84, 88), "stone", "Blood-dark flagstone."),
		Flesh = flat(rgb(150, 52, 66), M.Sand, "soft", "Living flesh.", "FleshChunk"),
		Heart = flat(rgb(230, 36, 62), M.SmoothPlastic, "soft", "The beating relic. Bright, but not neon: neon is for lamps.", "FleshChunk"),
		Blood = liquid(rgb(122, 22, 34), 0.15, "Pooled blood, a whole cell of it."),
		Bones = cube("Cobblestone", BONE, "stone", "A heap of bones, a full block.", "Bone"),
		Candles = prop("SkullCandle", "Skull candle.", { walk = true, turn = true, group = "stone" }),
		Candle = prop("Candle", "Votive candles.", { walk = true }),
		Brazier = prop("Brazier", "Blood brazier.", { group = "stone" }),
		Grave = prop("Gravestone", "Bone marker.", { turn = true, group = "stone" }),
		Cauldron = prop("Cauldron", "Rendering cauldron.", { group = "stone" }),
	} },

	MarrowPit = { prefix = "MarrowPit", roles = {
		Bone = flat(BONE, M.Limestone, "stone", "Jutting bone.", "Bone"),
		OldBone = flat(rgb(176, 150, 126), M.Limestone, "stone", "Bone stained brown.", "Bone"),
		Flesh = flat(rgb(140, 46, 60), M.Sand, "soft", "Flesh floor.", "FleshChunk"),
		Wall = cube("CrimsonStone", rgb(170, 130, 130), "stone", "Pit wall."),
		Beam = cube("OakPlank", rgb(120, 74, 70), "wood", "Blood-soaked beam."),
		Blood = liquid(rgb(122, 22, 34), 0.15, "Pooled blood, a whole cell of it."),
		Bones = cube("Cobblestone", BONE, "stone", "A heap of bones, a full block.", "Bone"),
		Candle = prop("SkullCandle", "Skull candle.", { walk = true, turn = true, group = "stone" }),
		Cauldron = prop("Cauldron", "Marrow pot.", { group = "stone" }),
	} },

	Cloister = { prefix = "Cloister", roles = {
		Wall = cube("CorruptedStone", rgb(220, 206, 226), "stone", "Violet abbey stone."),
		Cracked = cube("CorruptedStone", rgb(160, 140, 176), "stone", "The stone, cracked."),
		Base = cube("Cobblestone", rgb(206, 194, 214), "stone", "Pale ash plinth and columns, against the violet walls."),
		Roof = cube("Stone", rgb(126, 108, 164), "stone", "Violet-grey roof slate."),
		Floor = cube("Stone", rgb(172, 156, 184), "stone", "Worn abbey flag."),
		Window = clear(rgb(170, 96, 226), 0.35, "Violet lancet glass."),
		Growth = flat(rgb(118, 76, 144), M.Ground, "soft", "Blight growth.", "CorruptedDirt"),
		Rune = flat(rgb(186, 110, 255), M.SmoothPlastic, "stone", "Carved blight rune, bright violet. Not neon: neon is for lamps.", "CorruptedStone"),
		Bell = flat(rgb(128, 108, 70), M.Metal, "stone", "The cracked bell.", "Bell"),
		Soil = cube("CorruptedDirt", rgb(200, 180, 210), "soft", "Grave soil."),
		Thorn = flat(rgb(96, 62, 130), M.Grass, "soft", "Blight thorn bush, a full block.", "Stick"),
		Grave = prop("Gravestone", "Monk's grave.", { turn = true, group = "stone" }),
		Candles = prop("Candle", "Candles.", { walk = true }),
		Skull = prop("SkullCandle", "Skull candle.", { walk = true, turn = true, group = "stone" }),
		Pew = prop("WoodenBench", "Pew.", { turn = true }),
		Shelf = prop("PotionShelf", "Scriptorium shelf.", { turn = true }),
		Cauldron = prop("Cauldron", "Blight font.", { group = "stone" }),
		Brazier = prop("Brazier", "Brazier.", { group = "stone" }),
	} },

	Waystone = { prefix = "Waystone", roles = {
		Stone = cube("CorruptedStone", rgb(170, 152, 190), "stone", "Waystone."),
		Dark = cube("Stone", rgb(124, 108, 148), "stone", "Waystone, darker."),
		Rune = flat(rgb(186, 110, 255), M.SmoothPlastic, "stone", "Carved waystone rune, bright violet. Not neon: neon is for lamps.", "CorruptedStone"),
		Floor = cube("Cobblestone", rgb(124, 108, 140), "stone", "Ritual paving."),
		Growth = flat(rgb(118, 76, 144), M.Ground, "soft", "Blight growth.", "CorruptedDirt"),
		Cloth = flat(rgb(74, 40, 96), M.Fabric, "soft", "Cult cloth.", "PurpleCloth"),
		Post = cube("OakPlank", rgb(90, 70, 92), "wood", "Cult post."),
		Thorn = flat(rgb(96, 62, 130), M.Grass, "soft", "Blight thorn bush, a full block.", "Stick"),
		Candles = prop("Candle", "Ritual candles.", { walk = true }),
		Skull = prop("SkullCandle", "Skull candle.", { walk = true, turn = true, group = "stone" }),
		Cauldron = prop("Cauldron", "Ritual pot.", { group = "stone" }),
	} },

	-- =======================================================================
	-- UNDERGROUND (Designs/CaveCamps, CaveHalls, Mineshaft)
	-- =======================================================================

	-- What every cave structure shares.
	CaveKit = { prefix = "CaveKit", roles = {
		Timber = cube("OakPlank", rgb(122, 90, 64), "wood", "Mine timber, dark and tarred."),
		Beam = cube("OakPlank", rgb(150, 112, 80), "wood", "Cross beam of a timber frame."),
		Plank = cube("OakPlank", rgb(208, 172, 130), "wood", "Rough-sawn board."),
		Floor = cube("OakPlank", rgb(176, 140, 104), "wood", "Trodden boardwalk."),
		Rail = flat(rgb(96, 88, 84), M.DiamondPlate, "wood", "Mine rail on its sleepers, a full block.", "Nails"),
		Gravel = cube("Cobblestone", rgb(156, 150, 142), "stone", "Loose spoil and gravel."),
		Rubble = cube("Cobblestone", rgb(124, 118, 112), "stone", "Cave-in rubble."),
		Stone = cube("Cobblestone", rgb(196, 192, 184), "stone", "Fire-ring stone."),
		Fill = cube("Stone", rgb(176, 172, 166), "stone", "Packed fill under a levelled floor."),
		OrePile = cube("Cobblestone", rgb(168, 132, 104), "stone", "Spoil heap flecked with rust; only cobblestone in it."),
		Canvas = flat(rgb(180, 162, 126), M.Fabric, "soft", "Grimy canvas.", "Canvas"),
		Rope = flat(rgb(172, 142, 98), M.Fabric, "soft", "Coiled rope, a full block.", "Rope"),
		Bones = cube("Cobblestone", BONE, "stone", "A heap of bones, a full block.", "Bone"),
		Cobweb = curtain(rgb(236, 236, 240), M.Fabric, 0.55, "Cobweb across a corner, walked through.", "Silk"),
		Bedroll = prop("Rug", "Rolled-out bedroll.", { walk = true }),
		Fire = prop("Campfire", "Campfire.", { walk = true }),
		Lamp = prop("Lantern", "Miner's lantern.", { walk = true }),
		Torch = prop("StandingTorch", "Standing torch.", { walk = true }),
		Crate = prop("SupplyCrate", "Supply crate."),
		Strongbox = prop("SupplyCrate", "Stacked crate."),
		Cart = prop("SupplyCrate", "Ore cart on the rails (stand-in: a supply crate)."),
		Barrel = prop("Barrel", "Water barrel."),
		Rack = prop("WeaponRack", "Rack of old pickaxes.", { turn = true }),
		Seat = prop("WoodenBench", "Bench.", { turn = true }),
		Stool = prop("Stool", "Stool."),
		Table = prop("WoodenTable", "Table."),
		Shelf = prop("Bookshelf", "Shelf of ledgers.", { turn = true }),
		Pot = prop("Cauldron", "Cooking pot.", { group = "stone" }),
		Firewood = prop("FirewoodPile", "Firewood.", { turn = true }),
		Sign = prop("Signpost", "Signpost.", { turn = true }),
		Brazier = prop("Brazier", "Iron brazier.", { group = "stone" }),
	} },

	-- Camps -----------------------------------------------------------------
	ProspectorCamp = { prefix = "Prospector", base = "CaveKit", roles = {
		Tarp = flat(rgb(104, 128, 92), M.Fabric, "soft", "Oiled green tarp.", "Canvas"),
		Pan = flat(rgb(150, 132, 104), M.Metal, "stone", "Sluice box and panning tray, a full block.", "Nails"),
	} },
	MossbedCamp = { prefix = "Mossbed", base = "CaveKit", roles = {
		Moss = flat(rgb(98, 142, 72), M.Grass, "soft", "Moss bedding, a full block.", "Herb"),
		Leaves = flat(rgb(76, 120, 60), M.Grass, "soft", "Woven fern lean-to.", "Herb"),
		Root = cube("OakPlank", rgb(132, 104, 80), "wood", "Thick living root."),
		Vine = curtain(rgb(92, 150, 70), M.Grass, 0.25, "Hanging vines, walked through.", "Herb"),
		Basket = prop("FlowerPot", "Basket of glowberries.", { walk = true }),
		Lamp = prop("FairyLantern", "Jar of glowbugs.", { walk = true }),
	} },
	SporeCamp = { prefix = "SporeCamp", base = "CaveKit", roles = {
		Cap = flat(rgb(70, 124, 208), M.SmoothPlastic, "soft", "Giant mushroom cap, a full block.", "Mushroom"),
		Stem = flat(rgb(222, 216, 198), M.SmoothPlastic, "soft", "Giant mushroom stem.", "Mushroom"),
		Sack = flat(rgb(152, 132, 176), M.Fabric, "soft", "Bulging spore sack, a full block.", "Spores"),
		Mycelium = flat(rgb(96, 110, 150), M.Ground, "soft", "Trampled mycelium mat.", "Dirt"),
		Lamp = prop("MushroomLamp", "Mushroom lamp.", { walk = true }),
		Stool = prop("MushroomChair", "Mushroom stool."),
		Table = prop("MushroomTable", "Mushroom table."),
	} },
	ClimberCamp = { prefix = "Climber", base = "CaveKit", roles = {
		Fur = flat(rgb(222, 208, 188), M.Fabric, "soft", "Fur bedding, a full block.", "Pelt"),
		Ice = flat(rgb(150, 202, 236), M.Ice, "stone", "Clear blue ice.", "Snow"),
		Snow = cube("Snow", rgb(240, 248, 255), "sand", "Drifted snow."),
		Canvas = flat(rgb(98, 122, 152), M.Fabric, "soft", "Frost-stiff tent canvas.", "Canvas"),
	} },
	ForgeCamp = { prefix = "AshForge", base = "CaveKit", roles = {
		Basalt = cube("Stone", rgb(92, 86, 92), "stone", "Basalt block, cut square.", "Stone"),
		Slag = cube("Cobblestone", rgb(96, 74, 64), "stone", "Slag heap."),
		Ember = flat(rgb(232, 112, 46), M.SmoothPlastic, "stone", "Glowing ember bed. Not neon: neon is for lamps.", "Coal"),
		Anvil = flat(rgb(70, 70, 78), M.Metal, "stone", "Anvil on a stump, a full block.", "Nails"),
		Hearth = prop("StoneFireplace", "Forge hearth.", { turn = true, group = "stone" }),
	} },
	CutterCamp = { prefix = "Cutter", base = "CaveKit", roles = {
		Calcite = cube("Stone", rgb(242, 238, 228), "stone", "Calcite slab."),
		Shard = flat(rgb(196, 150, 236), M.Glass, "stone", "Raw crystal block, cloudy. Not neon.", "Amethyst"),
		Crystal = prop("CrystalCluster", "Cut crystal cluster.", { group = "stone" }),
		Lamp = prop("CrystalLamp", "Crystal lamp.", { walk = true, group = "stone" }),
		Bench = prop("Desk", "Cutting bench.", { turn = true }),
	} },

	-- Mid-size ----------------------------------------------------------------
	OutpostCaves = { prefix = "Outpost", base = "CaveKit", roles = {
		Wall = cube("OakPlank", rgb(190, 154, 116), "wood", "Lodge board wall."),
		Roof = cube("OakPlank", rgb(98, 82, 72), "wood", "Tarred roof board."),
		Foundation = cube("Cobblestone", rgb(186, 180, 170), "stone", "Fieldstone footing."),
		Window = clear(rgb(196, 214, 210), 0.45, "Grimy window pane."),
		Bunk = cube("BirchPlank", rgb(214, 196, 168), "wood", "Bunk frame, a full block."),
		Anvil = flat(rgb(70, 70, 78), M.Metal, "stone", "Anvil on a stump, a full block.", "Nails"),
		Forge = prop("StoneFireplace", "Forge hearth.", { turn = true, group = "stone" }),
	} },
	OutpostMagma = { prefix = "OutpostMagma", base = "OutpostCaves", roles = {
		Wall = cube("OakPlank", rgb(110, 84, 70), "wood", "Charred board wall."),
		Roof = flat(rgb(84, 70, 66), M.CorrodedMetal, "stone", "Rusted iron roof plate.", "Nails"),
		Foundation = cube("Stone", rgb(92, 86, 92), "stone", "Basalt footing.", "Stone"),
		Timber = cube("OakPlank", rgb(86, 64, 52), "wood", "Charred timber."),
		Ember = flat(rgb(232, 112, 46), M.SmoothPlastic, "stone", "Glowing ember bed. Not neon.", "Coal"),
	} },
	ShrineLush = { prefix = "ShrineLush", base = "CaveKit", roles = {
		Brick = cube("Stone", rgb(176, 196, 158), "stone", "Moss-green shrine brick."),
		Worn = cube("Cobblestone", rgb(146, 176, 124), "stone", "The brick, mossed over and cracked."),
		Pillar = cube("Stone", rgb(214, 222, 196), "stone", "Fluted pillar drum."),
		Floor = cube("Stone", rgb(160, 170, 146), "stone", "Shrine paving."),
		Altar = flat(rgb(214, 196, 140), M.Slate, "stone", "Altar stone with worn carvings.", "Stone"),
		Growth = flat(rgb(98, 142, 72), M.Grass, "soft", "Moss swallowing the stone, a full block.", "Herb"),
		Vine = curtain(rgb(92, 150, 70), M.Grass, 0.25, "Hanging vines, walked through.", "Herb"),
		Accent = prop("FairyLantern", "Jar of glowbugs left as an offering.", { walk = true }),
	} },
	ShrineGrotto = { prefix = "ShrineGrotto", base = "ShrineLush", roles = {
		Brick = cube("Stone", rgb(150, 160, 196), "stone", "Blue-grey shrine brick."),
		Worn = cube("Cobblestone", rgb(126, 138, 176), "stone", "The brick, split by mycelium."),
		Pillar = cube("Stone", rgb(196, 202, 226), "stone", "Fluted pillar drum."),
		Growth = flat(rgb(96, 110, 150), M.Ground, "soft", "Mycelium swallowing the stone.", "Dirt"),
		Vine = curtain(rgb(130, 170, 230), M.SmoothPlastic, 0.5, "Drifting spore veil, walked through.", "Spores"),
		Cap = flat(rgb(70, 124, 208), M.SmoothPlastic, "soft", "Giant mushroom cap, a full block.", "Mushroom"),
		Stem = flat(rgb(222, 216, 198), M.SmoothPlastic, "soft", "Giant mushroom stem.", "Mushroom"),
		Accent = prop("MushroomLamp", "Mushroom lamp.", { walk = true }),
	} },
	ShrineGeode = { prefix = "ShrineGeode", base = "ShrineLush", roles = {
		Brick = cube("Stone", rgb(236, 230, 240), "stone", "Pale calcite brick."),
		Worn = cube("Cobblestone", rgb(210, 200, 222), "stone", "The calcite, crazed with cracks."),
		Pillar = cube("Stone", rgb(246, 242, 236), "stone", "Calcite pillar drum."),
		Floor = cube("Stone", rgb(206, 198, 214), "stone", "Polished calcite paving."),
		Growth = flat(rgb(196, 150, 236), M.Glass, "stone", "Raw crystal swallowing the stone. Not neon.", "Amethyst"),
		Vine = prop("CrystalCluster", "Crystal cluster.", { group = "stone" }),
		Accent = prop("CrystalLamp", "Crystal lamp.", { walk = true, group = "stone" }),
	} },
	DenCaves = { prefix = "Den", base = "CaveKit", roles = {
		Barricade = cube("OakPlank", rgb(150, 116, 86), "wood", "Nailed-up barricade board."),
		Wall = cube("BirchPlank", rgb(196, 178, 150), "wood", "Partition board."),
		Cloth = flat(rgb(160, 60, 52), M.Fabric, "soft", "Smugglers' red awning.", "RedCloth"),
		Banner = prop("Banner", "Smugglers' banner.", { turn = true }),
		Treasure = prop("TreasurePile", "Heap of smuggled coin.", { walk = true, group = "stone" }),
		Rug = prop("Rug", "Stolen rug.", { walk = true }),
	} },
	DenGlacial = { prefix = "DenGlacial", base = "DenCaves", roles = {
		Barricade = flat(rgb(150, 202, 236), M.Ice, "stone", "Barricade of cut ice.", "Snow"),
		Wall = cube("Snow", rgb(226, 238, 250), "sand", "Packed snow wall."),
		Cloth = flat(rgb(70, 98, 150), M.Fabric, "soft", "Blue awning, frozen stiff.", "BlueCloth"),
		Fur = flat(rgb(222, 208, 188), M.Fabric, "soft", "Fur bedding, a full block.", "Pelt"),
	} },

	-- Mineshafts: CaveKit's timber, each cave area its own frame and light ----
	MineCaves = { prefix = "Mine", base = "CaveKit", roles = {
		Post = cube("OakPlank", rgb(126, 94, 66), "wood", "Pit prop, a full block."),
		Wheel = flat(rgb(88, 76, 70), M.CorrodedMetal, "stone", "Headframe wheel and axle, a full block.", "Nails"),
		Roof = cube("OakPlank", rgb(98, 82, 72), "wood", "Tarred roof board."),
		Lift = cube("OakPlank", rgb(168, 134, 96), "wood", "Stair tread worn hollow."),
		Growth = curtain(rgb(236, 236, 240), M.Fabric, 0.55, "Cobweb, walked through.", "Silk"),
	} },
	MineLush = { prefix = "MineLush", base = "MineCaves", roles = {
		Post = cube("OakPlank", rgb(112, 112, 70), "wood", "Pit prop, gone green with moss."),
		Beam = cube("OakPlank", rgb(132, 128, 86), "wood", "Cross beam, root-bound."),
		Growth = curtain(rgb(92, 150, 70), M.Grass, 0.25, "Hanging vines, walked through.", "Herb"),
		Lamp = prop("FairyLantern", "Jar of glowbugs.", { walk = true }),
	} },
	MineGrotto = { prefix = "MineGrotto", base = "MineCaves", roles = {
		Post = cube("OakPlank", rgb(96, 104, 132), "wood", "Pit prop, blue with spore stain."),
		Beam = cube("OakPlank", rgb(116, 124, 156), "wood", "Cross beam, spore-stained."),
		Growth = curtain(rgb(130, 170, 230), M.SmoothPlastic, 0.5, "Drifting spore veil, walked through.", "Spores"),
		Lamp = prop("MushroomLamp", "Mushroom lamp.", { walk = true }),
	} },
	MineGlacial = { prefix = "MineGlacial", base = "MineCaves", roles = {
		Post = cube("OakPlank", rgb(150, 160, 176), "wood", "Pit prop, rimed with frost."),
		Beam = cube("OakPlank", rgb(176, 188, 204), "wood", "Cross beam under a skin of ice."),
		Growth = flat(rgb(170, 214, 240), M.Ice, "stone", "Ice that crept in, a full block.", "Snow"),
		Lamp = prop("Brazier", "Brazier kept against the cold.", { group = "stone" }),
	} },
	MineMagma = { prefix = "MineMagma", base = "MineCaves", roles = {
		Post = cube("OakPlank", rgb(84, 62, 50), "wood", "Charred pit prop."),
		Beam = flat(rgb(80, 72, 70), M.CorrodedMetal, "stone", "Iron girder, a full block.", "Nails"),
		Growth = flat(rgb(232, 112, 46), M.SmoothPlastic, "stone", "Cooling ember spill. Not neon.", "Coal"),
		Lamp = prop("Brazier", "Iron brazier.", { group = "stone" }),
	} },
	MineGeode = { prefix = "MineGeode", base = "MineCaves", roles = {
		Post = cube("BirchPlank", rgb(226, 214, 200), "wood", "Pale pit prop."),
		Beam = cube("BirchPlank", rgb(206, 196, 214), "wood", "Pale cross beam."),
		Growth = prop("CrystalCluster", "Crystal cluster pushing through.", { group = "stone" }),
		Lamp = prop("CrystalLamp", "Crystal lamp.", { walk = true, group = "stone" }),
	} },
}

-- A palette whose `base` is another: the base's roles under its own.
local merged = {}
local function rolesOf(id)
	local cached = merged[id]
	if cached then
		return cached
	end
	local palette = LandmarkBlocks.Palettes[id]
	if not palette then
		return nil
	end
	local roles = {}
	if palette.base then
		for role, entry in pairs(assert(rolesOf(palette.base), "[LandmarkBlocks] " .. id .. ": no base palette " .. palette.base)) do
			roles[role] = entry
		end
	end
	for role, entry in pairs(palette.roles) do
		roles[role] = entry
	end
	merged[id] = roles
	return roles
end

LandmarkBlocks.seeThrough = {}

-- Every block, sorted by name: the list of models still to make.
LandmarkBlocks.List = {}

for _, palette in pairs(LandmarkBlocks.Palettes) do
	for role, entry in pairs(palette.roles) do
		entry.id = palette.prefix .. role
		entry.role = role
		entry.names = { entry.id }
		if entry.turn then
			for turn = 1, 3 do
				entry.names[turn + 1] = string.format("%s_R%d", entry.id, turn)
			end
		end
		if entry.seeThrough then
			for _, name in ipairs(entry.names) do
				LandmarkBlocks.seeThrough[name] = true
			end
		end
		table.insert(LandmarkBlocks.List, entry)
	end
end
table.sort(LandmarkBlocks.List, function(a, b)
	return a.id < b.id
end)

function LandmarkBlocks.palette(id: string)
	return rolesOf(id)
end

-- A block's name facing `turn` quarter turns from +Z (0..3).
function LandmarkBlocks.nameOf(entry, turn: number?): string
	return if entry.turn then entry.names[(turn or 0) % 4 + 1] else entry.id
end

--[[
	Tells BlockConfig, the one place the terrain, mining and the client look.
	Open world only: an island never generates these and has no need of their
	hundred-odd templates.
]]
local function register()
	for _, entry in ipairs(LandmarkBlocks.List) do
		for index, name in ipairs(entry.names) do
			local art = nil
			if entry.decor or entry.boxes then
				art = { decor = entry.decor, boxes = entry.boxes, base = entry.id, turn = index - 1 }
			end

			BlockConfig.registerGenerated(name, {
				donor = entry.look or "Stone",
				-- With a `look`, the donor's own face textures, multiplied by this.
				tint = if entry.look then entry.color else nil,
				color = entry.color,
				material = entry.material,
				transparency = entry.transparency,
				art = art,
				placeholderFor = LandmarkBlocks.ModelFolder .. "." .. entry.id,
			})
			BlockConfig.registerBlock(name, {
				drop = entry.drop,
				breakSeconds = if entry.unmerged then 0.4 else BREAK_SECONDS[entry.group],
				unmerged = entry.unmerged,
			})
			if entry.seeThrough then
				BlockConfig.registerSurface(name, { collides = entry.collides, transparency = entry.transparency })
			end
			if SoundConfig.BlockGroups[name] == nil then
				SoundConfig.BlockGroups[name] = entry.group
			end
		end
	end
end

if not PlaceConfig.isIsland() then
	register()
end

-- The blocks still drawn as placeholders: { { id, path, note }, ... }.
function LandmarkBlocks.missingModels(present)
	local out = {}
	for _, entry in ipairs(LandmarkBlocks.List) do
		if not present(entry.id) then
			table.insert(out, {
				id = entry.id,
				path = LandmarkBlocks.ModelFolder .. "." .. entry.id,
				note = entry.note,
			})
		end
	end
	return out
end

return LandmarkBlocks
