--[[
	AddTreeLODs (Studio, Edit only: command bar or an MCP Edit execute)

	Gives every heavy tree template in ReplicatedStorage.TerrainAssets.Trees
	a far copy: a MeshPart named "FarLOD" beside the tree's own mesh, built
	from the same voxels at half resolution (2 x 2 x 2 voxels -> 1), the
	way a distant tree looks anyway. StarterPlayerScripts.TreeLOD shows it
	past ~220 studs and the original nearer. Nothing changes up close.

	Run it on the World place AND the Island place (each keeps its own
	TerrainAssets, place-only), then save. Safe to run again: it replaces
	any FarLOD already there.

	How the far copies were made (2026-11-26, in Studio, Luau +
	EditableMesh, recipe in README.md next to this file):
	- the tree's voxel grid is rebuilt from its mesh;
	- each 2x2x2 block with any voxel is solid;
	- each far face takes the average colour of the original faces it
	  stands for, read from each recolour's own texture into a small
	  palette image (the original textures' faces have dark voxel edges, so
	  a single texel would read lighter than the tree does at a distance);
	- same-coloured faces are merged.
	Oaks 11,126 -> ~3,300 triangles, maples 12,842 -> ~4,100, pines
	4,434 -> ~1,600, palm 6,300 -> 2,020. The leafless trees are left alone:
	mostly 1-voxel branches, which half resolution would thicken.

	Per source mesh id:
	  far          the far mesh (group 275555347)
	  sizeRatio    far bounds / original bounds (1 = same box)
	  offsetRatio  far centre - original centre, in original sizes
	  templates    per template: its palette image, and for the Hallow
	               trees the TintMask SurfaceAppearance's palette too
]]

local LODS = {
	["103606333788297"] = {
		far = "rbxassetid://101640864991757", -- 3314 triangles
		sizeRatio = Vector3.new(1.000000, 1.000000, 1.000001),
		offsetRatio = Vector3.new(0.000000, 0.000000, 0.000001),
		templates = {
			CorruptTreeOak2 = { texture = "rbxassetid://138336649176307" },
			CrimsonTreeOak2 = { texture = "rbxassetid://75686782439093" },
			HallowTreeOak2 = { texture = "rbxassetid://116311702911698", colorMap = "rbxassetid://114763920333166" },
			OakTreeFitted2 = { texture = "rbxassetid://103524475494834" },
		},
	},
	["104667285254729"] = {
		far = "rbxassetid://119758373916419", -- 1618 triangles
		sizeRatio = Vector3.new(1.000000, 0.999999, 0.999997),
		offsetRatio = Vector3.new(0.000000, -0.000001, -0.000001),
		templates = {
			PineTreeFitted2 = { texture = "rbxassetid://133021459271029" },
		},
	},
	["132741144429098"] = {
		far = "rbxassetid://126081270547699", -- 4144 triangles
		sizeRatio = Vector3.new(1.000000, 1.000000, 1.000000),
		offsetRatio = Vector3.new(0.000000, 0.000000, 0.000000),
		templates = {
			maple_tree_autumn = { texture = "rbxassetid://132996904840307" },
		},
	},
	["139341665112800"] = {
		far = "rbxassetid://95136628029171", -- 1570 triangles
		sizeRatio = Vector3.new(1.000000, 1.000000, 0.999999),
		offsetRatio = Vector3.new(0.000000, 0.000000, -0.000001),
		templates = {
			PineTreeFitted1 = { texture = "rbxassetid://77568009323384" },
		},
	},
	["140628675438442"] = {
		far = "rbxassetid://115247634128566", -- 1658 triangles
		sizeRatio = Vector3.new(1.000000, 0.999999, 0.999997),
		offsetRatio = Vector3.new(0.000000, -0.000001, -0.000001),
		templates = {
			pine_tree_autumn = { texture = "rbxassetid://85306604035362" },
		},
	},
	["89018371886857"] = {
		far = "rbxassetid://113437076039597", -- 3336 triangles
		sizeRatio = Vector3.new(1.000000, 0.999999, 1.000000),
		offsetRatio = Vector3.new(0.000000, 0.000000, 0.000000),
		templates = {
			CorruptTreeOak1 = { texture = "rbxassetid://82015865593741" },
			CrimsonTreeOak1 = { texture = "rbxassetid://109840058120505" },
			HallowTreeOak1 = { texture = "rbxassetid://137093631049005", colorMap = "rbxassetid://123319791839854" },
			OakTreeFitted1 = { texture = "rbxassetid://139491703537383" },
		},
	},
	["89676919238493"] = {
		far = "rbxassetid://83097341135519", -- 3380 triangles
		sizeRatio = Vector3.new(1.000000, 1.000000, 1.000001),
		offsetRatio = Vector3.new(0.000000, 0.000000, 0.000001),
		templates = {
			oak_tree_autumn = { texture = "rbxassetid://117034696235258" },
		},
	},
	["91529691795818"] = {
		far = "rbxassetid://115858263096585", -- 2020 triangles
		sizeRatio = Vector3.new(1.000000, 1.000000, 1.000000),
		offsetRatio = Vector3.new(0.000000, 0.000000, 0.000000),
		templates = {
			palm_tree = { texture = "rbxassetid://104140707865346" },
		},
	},
	["97634256309182"] = {
		far = "rbxassetid://88264613981098", -- 4084 triangles
		sizeRatio = Vector3.new(1.000000, 1.000001, 1.000001),
		offsetRatio = Vector3.new(0.000000, 0.000000, 0.000000),
		templates = {
			CorruptTreeMaple = { texture = "rbxassetid://124231973442508" },
			CrimsonTreeMaple = { texture = "rbxassetid://111373648855239" },
			HallowTreeMaple = { texture = "rbxassetid://108858351728013", colorMap = "rbxassetid://114906634423153" },
			maple_tree_summer = { texture = "rbxassetid://92427104125543" },
		},
	},
	["99456486145207"] = {
		far = "rbxassetid://132434576277287", -- 4154 triangles
		sizeRatio = Vector3.new(1.000000, 1.000000, 1.000000),
		offsetRatio = Vector3.new(0.000000, 0.000000, 0.000000),
		templates = {
			maple_tree_spring = { texture = "rbxassetid://125529274251357" },
		},
	},
}

-- The tag and names StarterPlayerScripts.TreeLOD reads.
local TAG = "TreeFarLOD"
local FAR_NAME = "FarLOD"

local AssetService = game:GetService("AssetService")
local CollectionService = game:GetService("CollectionService")

local trees = game:GetService("ReplicatedStorage"):WaitForChild("TerrainAssets"):WaitForChild("Trees")
local farParts = {}
local report = {}

for _, model in ipairs(trees:GetChildren()) do
	local near
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("MeshPart") and d.Name ~= FAR_NAME then
			near = d
			break
		end
	end
	local lod = near and LODS[string.match(near.MeshId, "%d+") or ""]
	local wanted = lod and lod.templates[model.Name]
	if wanted then
		local old = near.Parent:FindFirstChild(FAR_NAME)
		if old then
			old:Destroy()
		end

		local far = farParts[lod.far]
		if not far then
			far = AssetService:CreateMeshPartAsync(Content.fromUri(lod.far), {
				CollisionFidelity = Enum.CollisionFidelity.Box,
				RenderFidelity = Enum.RenderFidelity.Automatic,
			})
			farParts[lod.far] = far
		end
		far = far:Clone()
		far.Name = FAR_NAME
		far.Size = near.Size * lod.sizeRatio
		far.CFrame = near.CFrame * CFrame.new(near.Size * lod.offsetRatio)
		far.TextureID = wanted.texture
		far.Color = near.Color
		far.Material = near.Material
		far.Anchored = true
		far.CanCollide = false
		far.CanQuery = false
		far.CanTouch = false
		far.CastShadow = near.CastShadow
		far.Massless = true
		-- Hidden until TreeLOD shows it: a client without that script draws
		-- the original tree, never both.
		far.Transparency = 1
		far:SetAttribute("NearPart", near.Name)
		CollectionService:AddTag(far, TAG)

		local tint = near:FindFirstChildOfClass("SurfaceAppearance")
		if tint and wanted.colorMap then
			local copy = tint:Clone()
			copy.ColorMap = wanted.colorMap
			copy.Parent = far
		end

		-- StructureRegistry falls back to the first BasePart when a model has
		-- no PrimaryPart; that must stay the tree itself.
		if model:IsA("Model") and not model.PrimaryPart then
			model.PrimaryPart = near
		end
		far.Parent = near.Parent
		table.insert(report, model.Name)
	end
end

for _, part in pairs(farParts) do
	part:Destroy()
end

table.sort(report)
return string.format("FarLOD added to %d templates: %s", #report, table.concat(report, ", "))
