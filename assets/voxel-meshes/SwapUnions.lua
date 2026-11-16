--[[
	SwapUnions (Studio, Edit only)

	Replaces the voxel unions in a folder of models with MeshParts built from
	the meshes build_meshes.py exported and that were uploaded as one Model
	asset per folder (objects named "<Model>__<Piece>"). Same name, CFrame,
	size, collision, physics, attributes, tags and children; every joint,
	weld and PrimaryPart that pointed at a union points at its MeshPart.
	Colours come from the mesh's vertex colours, so Color is white (Roblox
	multiplies the two).

	Why: a union's geometry streams in with no signal anything can wait on
	(PreloadAsync ignores unions), so the loading screen could not hold
	until the village and the wings were drawn. A MeshPart's MeshId is an
	asset PreloadAsync fetches and waits for. The meshes are greedy-meshed and
	have fewer triangles than the unions they replace.

		local SwapUnions = require(path.to.SwapUnions)
		SwapUnions.run(ServerStorage.VillageAssets, <assetId>, { dryRun = true })  -- checks only
		SwapUnions.run(ServerStorage.VillageAssets, <assetId>)                    -- swaps

	Every union must have a mesh of the same size (to 0.01 studs), or nothing
	is swapped. Before swapping, the folder is copied to
	ServerStorage.UnionBackup.<FolderName>, so it can be put back.
]]

local AssetService = game:GetService("AssetService")
local CollectionService = game:GetService("CollectionService")
local InsertService = game:GetService("InsertService")
local ServerStorage = game:GetService("ServerStorage")

local SwapUnions = {}

-- The imported meshes come in at 100 times the FBX's studs.
local IMPORT_SCALE = 100
local TOLERANCE = 0.01

local COPY = {
	"Name", "CFrame", "Size", "Anchored", "CanCollide", "CanQuery", "CanTouch", "CastShadow", "Massless",
	"Material", "MaterialVariant", "Transparency", "Reflectance", "Locked", "CollisionGroup",
	"CustomPhysicalProperties", "RootPriority", "PivotOffset", "Archivable", "EnableFluidForces",
}

local function meshLibrary(assetId: number)
	local asset = InsertService:LoadAsset(assetId)
	local meshes = {}
	for _, item in ipairs(asset:GetDescendants()) do
		if item:IsA("MeshPart") then
			meshes[item.Name] = item
		end
	end
	return meshes, asset
end

local function unionsOf(folder: Instance)
	local list = {}
	for _, model in ipairs(folder:GetChildren()) do
		for _, item in ipairs(model:GetDescendants()) do
			if item:IsA("UnionOperation") then
				table.insert(list, { model = model, union = item, key = model.Name .. "__" .. item.Name })
			end
		end
	end
	return list
end

local function makeMeshPart(union: UnionOperation, mesh: MeshPart): MeshPart
	local ok, part = pcall(function()
		return AssetService:CreateMeshPartAsync(Content.fromUri(mesh.MeshId), {
			CollisionFidelity = union.CollisionFidelity,
			RenderFidelity = Enum.RenderFidelity.Precise,
		})
	end)
	if not ok then
		error("CreateMeshPartAsync failed for " .. union:GetFullName() .. ": " .. tostring(part))
	end
	for _, property in ipairs(COPY) do
		pcall(function()
			part[property] = union[property]
		end)
	end
	part.Color = Color3.new(1, 1, 1)
	for name, value in pairs(union:GetAttributes()) do
		part:SetAttribute(name, value)
	end
	for _, tag in ipairs(CollectionService:GetTags(union)) do
		CollectionService:AddTag(part, tag)
	end
	return part
end

-- Every reference to `from` inside `root` now points at `to`.
local function repoint(root: Instance, from: Instance, to: Instance)
	local function fix(item)
		if item:IsA("JointInstance") or item:IsA("WeldConstraint") or item:IsA("NoCollisionConstraint") then
			if item.Part0 == from then
				item.Part0 = to
			end
			if item.Part1 == from then
				item.Part1 = to
			end
		elseif item:IsA("ObjectValue") and item.Value == from then
			item.Value = to
		elseif item:IsA("Model") and item.PrimaryPart == from then
			item.PrimaryPart = to
		end
	end
	fix(root)
	for _, item in ipairs(root:GetDescendants()) do
		fix(item)
	end
end

function SwapUnions.run(folder: Instance, assetId: number, options)
	options = options or {}
	local meshes, asset = meshLibrary(assetId)
	local unions = unionsOf(folder)

	local report = { unions = #unions, missing = {}, mismatched = {}, swapped = 0, unionTris = 0 }
	for _, entry in ipairs(unions) do
		report.unionTris += entry.union.TriangleCount
		local mesh = meshes[entry.key]
		if not mesh then
			table.insert(report.missing, entry.key)
		else
			local size = mesh.Size / IMPORT_SCALE
			local d = size - entry.union.Size
			if math.max(math.abs(d.X), math.abs(d.Y), math.abs(d.Z)) > TOLERANCE then
				table.insert(report.mismatched, string.format("%s mesh %s union %s", entry.key, tostring(size), tostring(entry.union.Size)))
			end
		end
	end

	if options.dryRun or #report.missing > 0 or #report.mismatched > 0 then
		asset:Destroy()
		report.done = false
		return report
	end

	local backups = ServerStorage:FindFirstChild("UnionBackup")
	if not backups then
		backups = Instance.new("Folder")
		backups.Name = "UnionBackup"
		backups.Parent = ServerStorage
	end
	if not backups:FindFirstChild(folder.Name) then
		folder:Clone().Parent = backups
	end

	for index, entry in ipairs(unions) do
		local union = entry.union
		local part = makeMeshPart(union, meshes[entry.key])
		for _, child in ipairs(union:GetChildren()) do
			child.Parent = part
		end
		part.Parent = union.Parent
		repoint(entry.model, union, part)
		union:Destroy()
		report.swapped += 1
		if index % 20 == 0 then
			task.wait()
		end
	end

	asset:Destroy()
	report.done = true
	return report
end

return SwapUnions
