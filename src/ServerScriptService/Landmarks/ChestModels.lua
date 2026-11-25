--[[
	ChestModels

	A world chest's look.

	DROPPING IN FINISHED MODELS
	ReplicatedStorage.TerrainAssets.WorldChests.<Biome><Tier> (say
	"DesertHoard"), or .<Tier> for every biome: Cache, Stash, Hoard. The
	pivot is the middle of the bottom and the front faces +Z. Parts named
	"Lid..." swing about a part named "Hinge", whose X axis is the hinge line
	(WorldChestClient); a model without a Hinge just does not swing.

	Parts with the attribute BiomeAccent (an authored model's Accent and
	LidAccent unions, UsePartColor on) are painted the biome's colour, so one
	model per tier serves every biome. The voxel models are in
	assets/voxel-stations.

	Without a model: a plain box chest, sized and coloured by tier, banded in
	the biome's colour.
]]

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ChestModels = {}

ChestModels.FolderName = "WorldChests"
ChestModels.Tag = "WorldChest"

local rgb = Color3.fromRGB
local v3 = Vector3.new

local TIERS = {
	Cache = {
		size = v3(2.6, 1.5, 1.9), lid = 0.7,
		body = rgb(134, 92, 58), top = rgb(152, 108, 70), metal = rgb(92, 92, 100), shine = 2,
	},
	Stash = {
		size = v3(3, 1.7, 2.1), lid = 0.8,
		body = rgb(86, 62, 52), top = rgb(104, 76, 62), metal = rgb(188, 150, 70), shine = 3,
	},
	Hoard = {
		size = v3(3.6, 2, 2.4), lid = 1,
		body = rgb(52, 40, 70), top = rgb(70, 52, 92), metal = rgb(232, 190, 84), shine = 6,
	},
}

local BIOMES = {
	Plains = rgb(120, 200, 100),
	Desert = rgb(240, 196, 100),
	Snow = rgb(130, 200, 244),
	Hallow = rgb(244, 160, 224),
	Crimson = rgb(232, 70, 84),
	Corruption = rgb(176, 100, 255),
	-- Underground: the chest tables CaveSites names.
	Caves = rgb(176, 168, 156),
	DeepCaves = rgb(132, 140, 160),
	Mineshaft = rgb(206, 130, 70),
	LushHollow = rgb(110, 190, 90),
	MushroomGrotto = rgb(90, 140, 240),
	GlacialRift = rgb(150, 214, 246),
	MagmaDepths = rgb(250, 120, 50),
	PrismaticGeode = rgb(210, 150, 250),
}

local function box(model, name, size, cframe, color, material)
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.CFrame = cframe
	part.Color = color
	part.Material = material or Enum.Material.SmoothPlastic
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Anchored = true
	part.Parent = model
	return part
end

local function placeholder(biome, tierName)
	local tier = TIERS[tierName] or TIERS.Cache
	local w, h, d = tier.size.X, tier.size.Y, tier.size.Z
	local l = tier.lid
	local accent = BIOMES[biome] or tier.metal
	local WOOD = Enum.Material.WoodPlanks

	local model = Instance.new("Model")
	box(model, "Body", v3(w, h, d), CFrame.new(0, h / 2, 0), tier.body, WOOD)
	box(model, "Lid", v3(w, l, d), CFrame.new(0, h + l / 2, 0), tier.top, WOOD)
	for _, side in ipairs({ -1, 1 }) do
		local x = side * (w / 2 - 0.4)
		box(model, "Band", v3(0.3, h, d + 0.12), CFrame.new(x, h / 2, 0), tier.metal, Enum.Material.Metal)
		box(model, "LidBand", v3(0.3, l + 0.12, d + 0.12), CFrame.new(x, h + l / 2, 0), tier.metal, Enum.Material.Metal)
	end
	box(model, "Stripe", v3(w + 0.06, 0.25, d + 0.06), CFrame.new(0, 0.35, 0), accent)
	box(model, "LidClasp", v3(0.6, 0.6, 0.2), CFrame.new(0, h + 0.1, d / 2 + 0.1), accent, Enum.Material.Metal)

	local hinge = box(model, "Hinge", v3(0.1, 0.1, 0.1), CFrame.new(0, h, -d / 2), tier.body)
	hinge.Transparency = 1
	model.WorldPivot = CFrame.identity
	return model
end

local function authored(biome, tierName)
	local assets = ReplicatedStorage:FindFirstChild("TerrainAssets")
	local folder = assets and assets:FindFirstChild(ChestModels.FolderName)
	if not folder then
		return nil
	end
	local template = folder:FindFirstChild(biome .. tierName) or folder:FindFirstChild(tierName)
	if template and template:IsA("Model") then
		local model = template:Clone()
		model:PivotTo(CFrame.identity)
		return model
	end
	return nil
end

-- The VFX pack's drifting sparkle, the one the village shrine uses.
local sparkle = nil
local function findSparkle()
	if sparkle == nil then
		sparkle = false
		local pack = ReplicatedStorage:FindFirstChild("assets(VFX for use)")
		local treasure = pack and pack:FindFirstChild("Day 14 - Radiant Treasure", true)
		if treasure then
			for _, descendant in ipairs(treasure:GetDescendants()) do
				if descendant:IsA("ParticleEmitter") and descendant.Name == "Sparkles" then
					sparkle = descendant
					break
				end
			end
		end
	end
	return sparkle or nil
end

-- A closed chest at the origin, ready to be pivoted into place.
function ChestModels.build(id: string, biome: string, tierName: string): Model
	local tier = TIERS[tierName] or TIERS.Cache
	local accent = BIOMES[biome] or tier.metal
	local model = authored(biome, tierName) or placeholder(biome, tierName)
	model.Name = "WorldChest"

	for _, part in ipairs(model:GetDescendants()) do
		if part:IsA("BasePart") then
			part.Anchored = true
			-- One authored model serves every biome: its accent parts (the lock
			-- gem, the lid stripe) take the biome's colour.
			if part:GetAttribute("BiomeAccent") then
				part.Color = accent
			end
			part.CanTouch = false
			if part.Transparency >= 1 then
				part.CanCollide = false
				part.CanQuery = false
			end
		end
	end

	-- What tells a player from a way off that it is still theirs to open.
	-- Each client switches it off once they have (WorldChestClient).
	local shine = Instance.new("Part")
	shine.Name = "Shine"
	shine.Size = v3(tier.size.X + 1, 1.5, tier.size.Z + 1)
	shine.CFrame = CFrame.new(0, tier.size.Y + tier.lid, 0)
	shine.Transparency = 1
	shine.Anchored = true
	shine.CanCollide = false
	shine.CanQuery = false
	shine.CanTouch = false
	shine.CastShadow = false

	local template = findSparkle()
	if template then
		local emitter = template:Clone()
		emitter.Color = ColorSequence.new(accent:Lerp(Color3.new(1, 1, 1), 0.35))
		emitter.Rate = tier.shine
		emitter.Enabled = true
		emitter.Parent = shine
	end

	local light = Instance.new("PointLight")
	light.Color = accent
	light.Range = if tierName == "Hoard" then 14 else 9
	light.Brightness = 1.1
	light.Shadows = false
	light.Parent = shine
	shine.Parent = model

	model:SetAttribute("ChestId", id)
	model:SetAttribute("Tier", tierName)
	model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	CollectionService:AddTag(model, ChestModels.Tag)
	return model
end

return ChestModels
