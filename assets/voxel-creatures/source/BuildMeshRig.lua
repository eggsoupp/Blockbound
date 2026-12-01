--[[
	BuildMeshRig (Studio, Edit only)

	Builds an animation-ready creature rig out of solid voxel meshes, with no
	CSG at all: the layout and the meshes come from
	../meshes/voxmesh.py (run on a rig data file), the meshes uploaded as one
	group Model asset and the palette as a Decal.

	  require(BuildMeshRig)(layout, meshModel, "rbxassetid://<palette image>", { scale = 0.68 })

	`layout` is the <Name>_layout.lua table; `meshModel` the Model that
	InsertService:LoadAsset gives for the FBX (one MeshPart per object).
	Returns a Model laid out like every other rig in EnemyAssets:

	  <Name>                  PrimaryPart = RootPart, pivot = floor centre
	    AnimationController > Animator
	    RootPart              anchored, invisible, 0.2 studs (never changes the
	                          bounding box EnemyService measures feet from)
	    <Part>                MeshPart, palette-textured, massless
	      <Part> Motor6D      to its parent part at the pivot ("Root" for the
	                          first part, to RootPart); C0/C1 axis-aligned, so
	                          Transform turns it in model axes
	    <Part>__glow<i>       Neon MeshPart welded to its part (glow colours)

	Attributes: ArticulatedRig, VoxelSize, Meshed. ScaleTo(opts.scale) last.
]]

local function settle(part: BasePart)
	part.Anchored = true
	part.CanCollide = false
	part.CanTouch = false
	part.CastShadow = true
	pcall(function()
		part.RenderFidelity = Enum.RenderFidelity.Precise
	end)
	pcall(function()
		part.CollisionFidelity = Enum.CollisionFidelity.Box
	end)
end

return function(layout, meshModel: Model, texture: string, opts)
	opts = opts or {}
	local model = Instance.new("Model")
	model.Name = opts.name or layout.name
	local made = {}

	local function mesh(name: string): MeshPart
		local source = meshModel:FindFirstChild(name)
		assert(source and source:IsA("MeshPart"), "no mesh " .. name .. " in " .. meshModel:GetFullName())
		return source:Clone()
	end

	for _, spec in ipairs(layout.parts) do
		local glows = spec.glows or {}
		local body
		if spec.centre then
			body = mesh(spec.name)
			body.Size = spec.size
			body.CFrame = CFrame.new(spec.centre)
			body.TextureID = texture
			body.Color = Color3.new(1, 1, 1)
			body.Material = Enum.Material.SmoothPlastic
		else
			-- A part that is all glow: its first glow piece is the part.
			local g = table.remove(glows, 1)
			body = mesh(g.name)
			body.Size = g.size
			body.CFrame = CFrame.new(g.centre)
			body.TextureID = ""
			body.Color = g.colour
			body.Material = Enum.Material.Neon
		end
		body.Name = spec.name
		settle(body)
		body.Massless = true
		body.Parent = model
		made[spec.name] = body
		for _, g in ipairs(glows) do
			local piece = mesh(g.name)
			piece.Size = g.size
			piece.CFrame = CFrame.new(g.centre)
			piece.TextureID = ""
			piece.Color = g.colour
			piece.Material = Enum.Material.Neon
			settle(piece)
			piece.CastShadow = false
			piece.Massless = true
			piece.Parent = model
			local weld = Instance.new("WeldConstraint")
			weld.Part0, weld.Part1 = body, piece
			weld.Parent = piece
		end
	end

	local voxel = layout.voxel
	local rootPivot = layout.parts[1].pivot
	local root = Instance.new("Part")
	root.Name = "RootPart"
	settle(root)
	root.Transparency = 1
	root.CanQuery = false
	root.Size = Vector3.new(0.2, 0.2, 0.2)
	root.CFrame = CFrame.new(rootPivot)
	root.Parent = model

	for _, spec in ipairs(layout.parts) do
		local child = made[spec.name]
		local parent = if spec.parent then made[spec.parent] else root
		local at = CFrame.new(spec.pivot)
		local joint = Instance.new("Motor6D")
		joint.Name = if spec.parent then spec.name else "Root"
		joint.Part0, joint.Part1 = parent, child
		joint.C0 = parent.CFrame:ToObjectSpace(at)
		joint.C1 = child.CFrame:ToObjectSpace(at)
		joint:SetAttribute("Role", spec.role)
		joint.Parent = child
	end
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("BasePart") and d ~= root then
			d.Anchored = false
		end
	end

	local controller = Instance.new("AnimationController")
	Instance.new("Animator").Parent = controller
	controller.Parent = model

	model.PrimaryPart = root
	-- Voxel row 0 is centred on y = 0, so the floor is half a voxel lower.
	root.PivotOffset = root.CFrame:ToObjectSpace(CFrame.new(0, -voxel / 2, 0))
	model:SetAttribute("ArticulatedRig", true)
	model:SetAttribute("VoxelSize", voxel)
	model:SetAttribute("Meshed", true)
	model:PivotTo(CFrame.new())
	if opts.scale and opts.scale ~= 1 then
		model:ScaleTo(opts.scale)
	end
	return model
end
