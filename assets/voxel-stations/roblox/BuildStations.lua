--[[
	BuildStations (Studio, Edit only)

	Turns the box data written by ../source/build.pl into the models the game
	clones:
	  ReplicatedStorage.TerrainAssets.Stations.<Id>     crafting stations, storage
	                                                    chests and their <Id>Open
	  ReplicatedStorage.TerrainAssets.WorldChests.<Id>  Cache, Stash, Hoard

	  <Id>          Model, WorldPivot = middle of the cell floor, front +Z
	    Body        union of the piece's boxes, each keeping its colour
	    BodyGlow    the glowing boxes (Neon), when there are any
	    Lid         a chest's lid (+ LidGlow); turns about Hinge
	    Glass       see-through glass
	    Accent      plain boxes ChestModels paints in the biome's colour
	    LidAccent   the same, on the lid (so it swings with it)
	    Hinge       invisible; its X axis is the lid's hinge line
	    Light       invisible, holds the PointLight of a lit station

	Load a Folder holding this module and the Data modules, then
	  require(folder.BuildStations)(require(folder.Data.Furnace), { parent = TerrainAssets.Stations })
]]

local function settle(part)
	part.Anchored = true
	part.CanCollide = true
	part.CanTouch = false
	part.CastShadow = true
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
end

-- One part from many. The CSG kernel sometimes refuses a large set, so a
-- refused set is halved and the halves joined.
local function union(parts, name)
	if #parts == 1 then
		return parts[1]
	end
	local first = parts[1]
	local rest = table.move(parts, 2, #parts, 1, {})
	local ok, result = pcall(function()
		return first:UnionAsync(rest, Enum.CollisionFidelity.Box, Enum.RenderFidelity.Precise)
	end)
	if ok then
		for _, p in parts do
			p:Destroy()
		end
		return result
	end
	local half = math.floor(#parts / 2)
	local a = table.move(parts, 1, half, 1, {})
	local b = table.move(parts, half + 1, #parts, 1, {})
	local left, right = union(a, name), union(b, name)
	local ok2, joined = pcall(function()
		return left:UnionAsync({ right }, Enum.CollisionFidelity.Box, Enum.RenderFidelity.Precise)
	end)
	if ok2 then
		left:Destroy()
		right:Destroy()
		return joined
	end
	warn("[BuildStations] " .. name .. " stays in two pieces: " .. tostring(joined))
	right.Name = name .. "Extra"
	right.Parent = left.Parent
	return left
end

-- An invisible helper part that is never solid, clicked or touched.
local function marker(model, name, position, size)
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size or Vector3.new(0.2, 0.2, 0.2)
	part.CFrame = CFrame.new(position)
	part.Transparency = 1
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	-- StationService keeps a part marked NoCollide out of collisions.
	part:SetAttribute("NoCollide", true)
	part.Parent = model
	return part
end

return function(data, opts)
	opts = opts or {}
	local voxel = data.voxel
	local origin = opts.origin or Vector3.new(0, 900, 0)

	local stage = Instance.new("Folder")
	stage.Name = "_StationBuild"
	stage.Parent = workspace

	local model = Instance.new("Model")
	model.Name = data.name
	local boxCount = 0

	for _, spec in data.parts do
		local plain, glowing = {}, {}
		for x, y, z, w, h, d, c in string.gmatch(spec.boxes, "(-?%d+),(-?%d+),(-?%d+),(%d+),(%d+),(%d+),(%d+)") do
			x, y, z, w, h, d, c = tonumber(x), tonumber(y), tonumber(z), tonumber(w), tonumber(h), tonumber(d), tonumber(c)
			local col = data.colors[c]
			local b = Instance.new("Part")
			settle(b)
			b.Size = Vector3.new(w, h, d) * voxel
			b.Position = origin + Vector3.new(x + w / 2, y + h / 2, z + d / 2) * voxel
			b.Color = Color3.fromRGB(col[1], col[2], col[3])
			b.Material = if col[4] then Enum.Material.Neon else Enum.Material.SmoothPlastic
			b.Parent = stage
			table.insert(if col[4] then glowing else plain, b)
		end
		boxCount += #plain + #glowing
		local accent = string.sub(spec.name, -6) == "Accent"
		for _, set in { { plain, spec.name }, { glowing, spec.name .. "Glow" } } do
			local list, name = set[1], set[2]
			if #list > 0 then
				local color = list[1].Color
				local part = union(list, name)
				part.Name = name
				if part:IsA("UnionOperation") then
					-- An accent takes one colour from code; everything else
					-- keeps the colour of each box.
					part.UsePartColor = accent
				end
				part.Color = color
				settle(part)
				if accent then
					part:SetAttribute("BiomeAccent", true)
				end
				if spec.name == "Glass" then
					part.Transparency = 0.45
					part.CastShadow = false
				end
				if list == glowing then
					part.Material = Enum.Material.Neon
					part:SetAttribute("Glow", true)
				end
				part.Parent = model
				task.wait()
			end
		end
	end

	if data.hinge then
		marker(model, "Hinge", origin + Vector3.new(data.hinge[1], data.hinge[2], data.hinge[3]))
	end
	for i, glow in data.glows or {} do
		local holder = marker(model, if i == 1 then "Light" else "Light" .. i, origin + Vector3.new(glow.at[1], glow.at[2], glow.at[3]))
		local light = Instance.new("PointLight")
		light.Range = glow.range
		light.Brightness = 1.2
		light.Color = Color3.fromRGB(glow.color[1], glow.color[2], glow.color[3])
		light.Shadows = false
		light.Parent = holder
	end

	model.WorldPivot = CFrame.new(origin)
	model:SetAttribute("VoxelSize", voxel)
	model:SetAttribute("Source", "assets/voxel-stations/vox/" .. data.name .. ".vox")
	model.Parent = opts.parent or workspace
	model:PivotTo(CFrame.new())
	stage:Destroy()
	return model, boxCount
end
