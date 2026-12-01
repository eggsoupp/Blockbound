--[[
	PotionModels

	The potion bottles, built from the box data in Models/ (written by
	assets/voxel-potions/source/build.pl from the same voxels as its .vox
	files). Built in code rather than kept as a place asset, so the open
	world and the islands always have the same bottles and nothing has to be
	copied between places by hand.

		PotionModels.clone(itemName) -> Model?   a new copy, nil for a non-potion

	The Model's PrimaryPart is `Handle` (invisible, massless) at the middle of
	the bottle's body; every other part is welded to it, unanchored, with no
	collision, so it can be welded into a hand. The glass is see-through,
	a Super potion's brew glows.

	One template is built per potion the first time it is asked for, then
	cloned.
]]

local Models = script.Parent:WaitForChild("Models")

local PotionModels = {}

local GLASS_TRANSPARENCY = 0.55

local templates = {}

local function settle(part: BasePart)
	part.Anchored = false
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.Massless = true
	part.CastShadow = false
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
end

local function build(itemName: string): Model?
	local source = Models:FindFirstChild(itemName)
	if not source then
		return nil
	end
	local data = require(source)
	local voxel = data.voxel

	local model = Instance.new("Model")
	model.Name = itemName

	-- Body centre: half way up the voxels, on the axis.
	local top = 0
	for _, spec in data.parts do
		for y, h in string.gmatch(spec.boxes, "-?%d+,(-?%d+),-?%d+,%d+,(%d+),%d+,%d+") do
			top = math.max(top, tonumber(y) + tonumber(h))
		end
	end
	local centre = Vector3.new(0, (top / 2 - 0.5) * voxel, 0)

	local handle = Instance.new("Part")
	handle.Name = "Handle"
	handle.Size = Vector3.new(0.2, 0.2, 0.2)
	handle.Transparency = 1
	settle(handle)
	handle.CFrame = CFrame.new(centre)
	handle.Parent = model
	model.PrimaryPart = handle

	for _, spec in data.parts do
		local glass = spec.name == "Glass"
		for x, y, z, w, h, d, c in string.gmatch(spec.boxes, "(-?%d+),(-?%d+),(-?%d+),(%d+),(%d+),(%d+),(%d+)") do
			x, y, z, w, h, d, c = tonumber(x), tonumber(y), tonumber(z), tonumber(w), tonumber(h), tonumber(d), tonumber(c)
			local colour = data.colors[c]
			local part = Instance.new("Part")
			part.Name = spec.name
			settle(part)
			part.Size = Vector3.new(w, h, d) * voxel
			-- Voxel i is centred on i, so a box from x spans x - 0.5 .. x + w - 0.5.
			part.CFrame = CFrame.new(Vector3.new(x + (w - 1) / 2, y + (h - 1) / 2, z + (d - 1) / 2) * voxel)
			part.Color = Color3.fromRGB(colour[2], colour[3], colour[4])
			if glass then
				part.Material = Enum.Material.Glass
				part.Transparency = GLASS_TRANSPARENCY
			elseif colour[5] then
				part.Material = Enum.Material.Neon
			else
				part.Material = Enum.Material.SmoothPlastic
			end
			local weld = Instance.new("WeldConstraint")
			weld.Part0 = handle
			weld.Part1 = part
			weld.Parent = part
			part.Parent = model
		end
	end

	model:SetAttribute("Source", "assets/voxel-potions/vox/" .. itemName .. ".vox")
	return model
end

function PotionModels.clone(itemName: string): Model?
	local template = templates[itemName]
	if template == nil then
		template = build(itemName) or false
		templates[itemName] = template
	end
	return if template then template:Clone() else nil
end

return PotionModels
