--[[
	SurfaceBlockConfig

	The surface blocks the terrain rules use that have no finished model yet,
	and what stands in for each until it does.

	A block's `id` is its NAME. It is what the terrain rules ask for, what a
	chunk's cells hold, what an island save's palette stores and what the model
	in ReplicatedStorage.TerrainAssets.Blocks is called, so it never changes
	once a world has generated with it. Add blocks; do not rename them.

	DROPPING IN A FINISHED MODEL

	Put a Part (or a Model with a PrimaryPart) named exactly `id` in
	ReplicatedStorage.TerrainAssets.Blocks - a 4-stud cube like the other
	blocks, with a Texture or Decal on each face. That is all: authored blocks
	always win over placeholders (Terrain.BlockParts), so nothing here or in
	the terrain rules has to change. Until then BlockParts builds the
	placeholder described below and logs one warning per block that names the
	id, the model it looked for and the placeholder it used.

	  id        the block name
	  like      an existing block it behaves like: mined as fast, and the
	            donor for the placeholder part's size and settings
	  drop      the item mining it gives. These are all existing items, so
	            mining, crafting and progression are unchanged by the new
	            blocks. Give the block its own ItemDefinitions entry and remove
	            `drop` when it should drop itself.
	  color, material
	            the placeholder's look
	  soil      true if plants and trees may stand on it (StructureConfig
	            reads SurfaceBlockConfig.soil)
	  note      what the finished block should look like, for whoever makes it
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BlockConfig = require(script.Parent.Parent:WaitForChild("Blocks"):WaitForChild("BlockConfig"))
local ItemDefinitions = require(ReplicatedStorage:WaitForChild("ItemDefinitions"))

local SurfaceBlockConfig = {}

-- Where a finished model goes, for the warning and for anyone reading it.
SurfaceBlockConfig.ModelFolder = "ReplicatedStorage.TerrainAssets.Blocks"

SurfaceBlockConfig.Blocks = {
	-- Landforms -----------------------------------------------------------
	{
		id = "Ice", like = "Snow", drop = "Snow",
		color = Color3.fromRGB(150, 208, 240), material = Enum.Material.Ice,
		note = "Bare blue-white ice with a few cracks: frozen lakes and the floor of the Ice Basin.",
	},
	{
		id = "Gravel", like = "Dirt", drop = "Stone",
		color = Color3.fromRGB(146, 140, 130), material = Enum.Material.Pebble,
		note = "Loose grey-brown pebbles: the Desert's Gravel Flats.",
	},

	-- Borders -------------------------------------------------------------
	{
		id = "DryGrass", like = "Grass", drop = "Dirt", soil = true,
		color = Color3.fromRGB(170, 166, 84), material = Enum.Material.Grass,
		note = "Grass block with a straw-yellow dried top: where Plains runs out into Desert.",
	},
	{
		id = "FrostGrass", like = "Grass", drop = "Dirt", soil = true,
		color = Color3.fromRGB(176, 206, 180), material = Enum.Material.Grass,
		note = "Grass block with a frost-dusted pale top: where Plains runs out into Snow.",
	},

	-- Corruption over other biomes' ground -----------------------------------
	{
		id = "CorruptedSand", like = "Sand", drop = "Sand",
		color = Color3.fromRGB(150, 118, 172), material = Enum.Material.Sand,
		note = "Sand stained dull violet, in the style of CorruptedDirt.",
	},
	{
		id = "CorruptedSandstone", like = "Sandstone", drop = "Sandstone",
		color = Color3.fromRGB(110, 82, 132), material = Enum.Material.Sandstone,
		note = "Sandstone banding in dark violet: under corrupted sand and on corrupted desert ridges.",
	},
	{
		id = "CorruptedSnow", like = "Snow", drop = "Snow",
		color = Color3.fromRGB(198, 178, 228), material = Enum.Material.Snow,
		note = "Snow with a lilac cast and darker violet flecks.",
	},
	{
		id = "CorruptedIce", like = "Snow", drop = "Snow",
		color = Color3.fromRGB(146, 128, 220), material = Enum.Material.Ice,
		note = "Ice gone deep violet, as the Ice block but corrupted.",
	},

	-- Crimson over other biomes' ground --------------------------------------
	{
		id = "CrimsonSand", like = "Sand", drop = "Sand",
		color = Color3.fromRGB(206, 118, 100), material = Enum.Material.Sand,
		note = "Sand stained rust-red, in the style of CrimsonDirt.",
	},
	{
		id = "CrimsonSandstone", like = "Sandstone", drop = "Sandstone",
		color = Color3.fromRGB(150, 70, 60), material = Enum.Material.Sandstone,
		note = "Sandstone banding in dark blood-red: under crimson sand and on crimson desert ridges.",
	},
	{
		id = "CrimsonSnow", like = "Snow", drop = "Snow",
		color = Color3.fromRGB(236, 184, 184), material = Enum.Material.Snow,
		note = "Snow with a pink cast and red flecks.",
	},
	{
		id = "CrimsonIce", like = "Snow", drop = "Snow",
		color = Color3.fromRGB(222, 132, 150), material = Enum.Material.Ice,
		note = "Ice gone rose-red, as the Ice block but crimson.",
	},

	-- Cave biomes: the skin of their floors, walls and ceilings --------------
	-- (CaveBiomeConfig `skin` / `accent`). Only the blocks facing the cave air
	-- wear them; the rock behind is the biome's ordinary stone.

	-- Lush Hollow
	{
		id = "MossBlock", like = "Dirt", drop = "Dirt",
		color = Color3.fromRGB(86, 128, 54), material = Enum.Material.Grass,
		note = "Thick green moss over dirt, soft and a little uneven: the floor of a Lush Hollow, and patches creeping up its walls.",
	},
	{
		id = "MossyStone", like = "Stone", drop = "Stone",
		color = Color3.fromRGB(104, 118, 92), material = Enum.Material.Slate,
		note = "Grey stone with moss in its cracks and seams: the walls of a Lush Hollow.",
	},
	{
		id = "RootedDirt", like = "Dirt", drop = "Dirt",
		color = Color3.fromRGB(116, 84, 58), material = Enum.Material.Ground,
		note = "Dark dirt threaded with pale roots: the ceiling of a Lush Hollow, where the surface plants reach down.",
	},

	-- Glowshroom Grotto
	{
		id = "Mycelium", like = "Grass", drop = "Dirt",
		color = Color3.fromRGB(58, 92, 168), material = Enum.Material.Grass,
		note = "Mud topped with deep-blue mushroom grass, a few faintly glowing cyan specks: the floor of a Glowshroom Grotto.",
	},
	{
		id = "MushroomMud", like = "Dirt", drop = "Dirt",
		color = Color3.fromRGB(62, 54, 66), material = Enum.Material.Mud,
		note = "Dark violet-brown mud with blue threads of mycelium through it: the walls and ceiling of a Glowshroom Grotto.",
	},

	-- Glacial Rift
	{
		id = "GlacierIce", like = "Stone", drop = "Snow",
		color = Color3.fromRGB(104, 166, 226), material = Enum.Material.Ice,
		note = "Dense old blue ice with trapped bubbles and dark cracks, opaque: the walls and ceiling of a Glacial Rift.",
	},
	{
		id = "Permafrost", like = "Dirt", drop = "Dirt",
		color = Color3.fromRGB(138, 152, 160), material = Enum.Material.Ground,
		note = "Frozen grey-brown earth glazed with frost: the floor of a Glacial Rift.",
	},

	-- Magma Depths
	{
		id = "Basalt", like = "Stone", drop = "Stone",
		color = Color3.fromRGB(78, 74, 82), material = Enum.Material.Basalt,
		note = "Near-black basalt with faint columnar seams: the walls and ceiling of the Magma Depths.",
	},
	{
		id = "Ashstone", like = "Stone", drop = "Stone",
		color = Color3.fromRGB(112, 102, 98), material = Enum.Material.Slate,
		note = "Grey stone dusted with ash, a few dull embers: the floor of the Magma Depths between the magma patches.",
	},
	{
		id = "MagmaRock", like = "Stone", drop = "Stone",
		color = Color3.fromRGB(204, 86, 34), material = Enum.Material.CrackedLava,
		note = "Black crust split by glowing orange cracks (emissive, not neon-bright): patches of the Magma Depths floor.",
	},

	-- Prismatic Geode
	{
		id = "Calcite", like = "Stone", drop = "Stone",
		color = Color3.fromRGB(228, 226, 218), material = Enum.Material.Limestone,
		note = "Smooth chalk-white calcite: the floor of a Prismatic Geode, the layer between its shell and its crystal.",
	},
	{
		id = "GeodeCrystal", like = "Stone", drop = "Stone",
		color = Color3.fromRGB(170, 118, 230), material = Enum.Material.Glass,
		note = "Faceted violet crystal shading to pink and cyan, opaque: the walls and ceiling of a Prismatic Geode.",
	},

	-- Starfall Hollow (rare: about one world in fifty)
	{
		id = "Meteorite", like = "Stone", drop = "Stone",
		color = Color3.fromRGB(46, 42, 58), material = Enum.Material.Basalt,
		note = "Pitted near-black space rock with a faint violet sheen and tiny white specks: the walls and ceiling of a Starfall Hollow.",
	},
	{
		id = "Stardust", like = "Sand", drop = "Sand",
		color = Color3.fromRGB(70, 66, 104), material = Enum.Material.Sand,
		note = "Dark blue-violet dust with glittering pale specks, like a night sky on the ground: the floor of a Starfall Hollow.",
	},
	{
		id = "StarIron", like = "Stone", drop = "Stone",
		color = Color3.fromRGB(150, 170, 220), material = Enum.Material.Foil,
		note = "Meteorite shot through with bright blue-white metal veins: patches in a Starfall Hollow's walls.",
	},
}

-- id -> entry
SurfaceBlockConfig.ById = {}

-- Block names plants may stand on, for StructureConfig's `surfaces` lists.
SurfaceBlockConfig.soil = {}

for _, entry in ipairs(SurfaceBlockConfig.Blocks) do
	assert(
		type(entry.id) == "string" and SurfaceBlockConfig.ById[entry.id] == nil,
		"[SurfaceBlockConfig] every block needs a unique id"
	)
	SurfaceBlockConfig.ById[entry.id] = entry
	if entry.soil then
		table.insert(SurfaceBlockConfig.soil, entry.id)
	end

	-- The placeholder, built by Terrain.BlockParts only when no model of this
	-- name is in TerrainAssets.Blocks.
	BlockConfig.registerGenerated(entry.id, {
		color = entry.color,
		material = entry.material,
		donor = entry.like,
		placeholderFor = SurfaceBlockConfig.ModelFolder .. "." .. entry.id,
	})

	-- Mined like the block it resembles, dropping an item that already exists.
	local likeItem = ItemDefinitions[entry.like]
	local milliseconds = likeItem and tonumber(likeItem.miningTime)
	BlockConfig.registerBlock(entry.id, {
		drop = if ItemDefinitions[entry.id] then nil else entry.drop,
		breakSeconds = if ItemDefinitions[entry.id] or not milliseconds then nil else milliseconds / 1000,
	})
end

-- The models still to be made: { { id, path, note }, ... }. `present(id)`
-- says whether a model of that name already exists.
function SurfaceBlockConfig.missingModels(present)
	local out = {}
	for _, entry in ipairs(SurfaceBlockConfig.Blocks) do
		if not present(entry.id) then
			table.insert(out, {
				id = entry.id,
				path = SurfaceBlockConfig.ModelFolder .. "." .. entry.id,
				note = entry.note,
			})
		end
	end
	return out
end

return SurfaceBlockConfig
