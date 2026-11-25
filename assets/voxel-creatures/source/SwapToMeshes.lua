--[[
	SwapToMeshes (Studio, Edit only)

	Replaces the CSG unions of a jointed creature rig (BuildEnemyRigs) with
	solid voxel meshes made by ../meshes/voxmesh.py. A rig with many small
	voxels (Pinky Demon, 0.07) makes unions the CSG kernel renders with
	holes; a mesh built from the outward voxel faces is closed and cheaper.

	  1. blender -b --factory-startup -P assets/voxel-creatures/meshes/voxmesh.py --
	       assets/voxel-creatures/rigged/data/<Name>.lua assets/voxel-creatures/meshes
	     -> meshes/<Name>.fbx (one object per rig part) + <Name>_palette.png
	  2. Upload both to the group (Open Cloud POST /assets/v1/assets: the fbx
	     as a Model, the png as a Decal); LoadAsset the decal for its image id.
	  3. In an Edit execute:
	       local holder = InsertService:LoadAsset(<model id>)
	       require(this)(EnemyAssets.<Name>, holder:FindFirstChildWhichIsA("Model"), "rbxassetid://<image id>")

	Each MeshPart takes the union's CFrame and Size (the meshes are centred
	on their part's voxel box, which is where a union sits too), its
	children and every joint pointing at it, so C0/C1 and the animation are
	untouched. Returns a line per part with the size ratio (FBX units come in
	x100; a ratio far from 100 means the wrong mesh).
]]

return function(model: Model, meshModel: Model, texture: string): string
	local log = {}
	local joints = {}
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("Motor6D") or d:IsA("Weld") or d:IsA("WeldConstraint") then
			table.insert(joints, d)
		end
	end
	for _, mp in ipairs(meshModel:GetChildren()) do
		if not mp:IsA("MeshPart") then
			continue
		end
		local old = model:FindFirstChild(mp.Name)
		if not (old and old:IsA("BasePart")) then
			table.insert(log, "no part " .. mp.Name)
			continue
		end
		local new = mp:Clone()
		local ratio = Vector3.new(mp.Size.X / old.Size.X, mp.Size.Y / old.Size.Y, mp.Size.Z / old.Size.Z)
		new.Size = old.Size
		new.CFrame = old.CFrame
		new.TextureID = texture
		new.Color = Color3.new(1, 1, 1)
		new.Material = Enum.Material.SmoothPlastic
		new.Anchored = old.Anchored
		new.CanCollide = false
		new.CanTouch = old.CanTouch
		new.CanQuery = old.CanQuery
		new.Massless = old.Massless
		new.CastShadow = old.CastShadow
		new.Transparency = old.Transparency
		pcall(function()
			new.RenderFidelity = Enum.RenderFidelity.Precise
		end)
		pcall(function()
			new.CollisionFidelity = Enum.CollisionFidelity.Box
		end)
		for k, v in pairs(old:GetAttributes()) do
			new:SetAttribute(k, v)
		end
		for _, ch in ipairs(old:GetChildren()) do
			ch.Parent = new
		end
		for _, j in ipairs(joints) do
			if j.Part0 == old then
				j.Part0 = new
			end
			if j.Part1 == old then
				j.Part1 = new
			end
		end
		if model.PrimaryPart == old then
			model.PrimaryPart = new
		end
		new.Parent = old.Parent
		old:Destroy()
		table.insert(log, string.format("%s ratio %.1f %.1f %.1f", mp.Name, ratio.X, ratio.Y, ratio.Z))
	end
	model:SetAttribute("Meshed", true)
	return table.concat(log, "; ")
end
