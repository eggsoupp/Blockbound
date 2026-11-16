--[[
	Meshes made in Blender for ability VFX (assets/vfx-meshes/CrimsonMeshes.blend,
	exported as the .fbx files beside it) and uploaded as group-owned Models.
	A MeshPart is built from each mesh id once per client, on demand, and
	cloned for every cast, so no place-only template is needed.

	Each mesh carries grayscale vertex colours (bright on the leading rim,
	darker towards the edges and tips), so a MeshPart's Color tints it. Both
	crescents are two-layer shells (outer face out, inner face in): they draw
	from either side.

	Geometry, in mesh units, with `scale` = the size of one unit in studs:

	  CrimsonWave      a ")" crescent in the X-Y plane, the round back
	                   (leading edge) toward +X, cupped across Z like a hood
	                   (a flattened band: thin in the crescent's plane, deep
	                   across it), the top tip curling back. Size (0.7557,
	                   1.0356, 0.5478) * scale. The arc's own centre (where
	                   its two tips aim) is 0.0821 * scale behind and 0.0322 *
	                   scale below the part's centre; the bottom tip reaches
	                   0.486 * scale below that centre and the top 0.55 above.
	  CrimsonSwingArc  a side-on crescent, ")" with its leading edge toward +X
	                   and the top tip curling back. Size (0.5617, 1.1009,
	                   0.3154) * scale; the arc's middle is near the centre.
	  DominionDome     a hemisphere shell of radius 1 reaching a little below
	                   the equator, UVs tiled 4 x 2 so a texture repeats as a
	                   pattern. Size (2, 1.1392, 2) * radius. The equator is
	                   0.4304 * radius below the centre.

	The Tide meshes (assets/vfx-meshes/TideMeshes.blend, 2026-11-16) are
	closed solids, so they need no second shell:

	  TideCrescent  a fat crescent moon in the X-Y plane, 166 degrees of a
	                circle of radius 1 round its arc centre, the round back
	                toward +X, thickest just above the middle, lens-shaped
	                across Z. Size (0.9348, 1.9067, 0.337) * radius; the
	                part's centre is `centre` * radius from the arc centre.
	                Bright on the outer edge.
	  TideCrown     a splash crown round +Y: an open ring of radius 1 at its
	                base flaring to spikes 0.45..1.12 high. Size (2.7324,
	                1.1225, 2.7196) * scale; the base is `ground` * scale
	                below the centre. Bright at the tips.
	  TideSpikes    a geyser of thirteen curved water shards fanning up from
	                one point. Size (1.4392, 1.0822, 1.8542) * scale; the root
	                is `ground` * scale below the centre.
	  TidePuddle    a flat irregular blob of radius about 1 with a low rim,
	                face up. Size (2.2496, 0.035, 2.1135) * scale.
]]
local AssetService = game:GetService("AssetService")

local VfxMeshes = {}

VfxMeshes.Ids = {
	CrimsonWave = "rbxassetid://111491736032419",
	CrimsonSwingArc = "rbxassetid://82299649648497",
	DominionDome = "rbxassetid://75248626800180",
	TideCrescent = "rbxassetid://77321158452661",
	TideCrown = "rbxassetid://122527155977276",
	TideSpikes = "rbxassetid://109220650698702",
	TidePuddle = "rbxassetid://109969317224269",
}

VfxMeshes.Shape = {
	CrimsonWave = { size = Vector3.new(0.7557, 1.0356, 0.5478), centre = Vector3.new(0.0821, 0.0322, 0) },
	CrimsonSwingArc = { size = Vector3.new(0.5617, 1.1009, 0.3154) },
	DominionDome = { size = Vector3.new(2, 1.1392, 2), ground = 0.4304 },
	TideCrescent = { size = Vector3.new(0.9348, 1.9067, 0.337), centre = Vector3.new(0.5316, -0.0315, 0) },
	TideCrown = { size = Vector3.new(2.7324, 1.1225, 2.7196), ground = 0.5612 },
	TideSpikes = { size = Vector3.new(1.4392, 1.0822, 1.8542), ground = 0.4576 },
	TidePuddle = { size = Vector3.new(2.2496, 0.035, 2.1135) },
}

local templates = {}
local loading = {}

-- Starts building the named meshes' templates in the background.
function VfxMeshes.preload(...)
	for _, name in ipairs({ ... }) do
		local id = VfxMeshes.Ids[name]
		if id and not templates[name] and not loading[name] then
			loading[name] = true
			task.spawn(function()
				local ok, part = pcall(function()
					return AssetService:CreateMeshPartAsync(Content.fromUri(id))
				end)
				if ok and part then
					part.Anchored, part.CanCollide, part.CanTouch, part.CanQuery = true, false, false, false
					part.CastShadow = false
					part.Massless = true
					templates[name] = part
				else
					warn("[VfxMeshes] could not build " .. name .. ": " .. tostring(part))
					loading[name] = nil
				end
			end)
		end
	end
end

--[[
	A fresh MeshPart of the named mesh, unparented, invisible (Transparency
	1) and with the given material, or nil while the template is still
	loading (the caller draws without it).
]]
function VfxMeshes.get(name, material)
	local template = templates[name]
	if not template then
		VfxMeshes.preload(name)
		return nil
	end
	local part = template:Clone()
	part.Material = material or Enum.Material.Neon
	part.Transparency = 1
	return part
end

return VfxMeshes
