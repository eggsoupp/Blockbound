--[[
	Water bodies shared by the Tide aspect's VFX (Water Blade, Deluge,
	Tidecaller), 2026-11-16: the splash where water hits the ground and the
	water orbs that are thrown, held or circled.

	  splash  a crown and a geyser of shards burst up (VfxMeshes TideCrown,
	          TideSpikes), an optional puddle spreads and drains (TidePuddle),
	          and TideFlipbooks throw toon splashes, drops, ripple and foam
	          rings, glints and bubbles. `splash` returns pose(t), to call
	          every frame with the cast's time, and land(), to fire when it
	          lands.
	  orb     a ball of water: a bright core inside a translucent body inside
	          a faint glow, each a stretched sphere, so it can wobble and
	          stretch along its flight. Bubble highlights are the caller's.

	Meshes are layered copies in different materials: Neon for anything
	that should glow, SmoothPlastic for a sheen. Glass was tried and takes on
	whatever is behind it (on grass the water read teal).
]]
local Kit = require(script.Parent.AbilityKit)
local Flipbooks = require(script.Parent.TideFlipbooks)
local Meshes = require(script.Parent.VfxMeshes)

local TideWater = {}
local L = Flipbooks.Library
local UP = Vector3.yAxis

local WATER = Color3.fromRGB(28, 160, 255)
local AQUA = Color3.fromRGB(110, 225, 255)
local FOAM = Color3.fromRGB(225, 250, 255)
local DEEP = Color3.fromRGB(12, 86, 200)
local SHEEN = Color3.fromRGB(170, 236, 255)
local BUBBLE = Color3.fromRGB(200, 245, 255)
local GLOSS = Color3.fromRGB(160, 230, 255)

TideWater.Colors = { WATER = WATER, AQUA = AQUA, FOAM = FOAM, DEEP = DEEP, SHEEN = SHEEN, BUBBLE = BUBBLE, GLOSS = GLOSS }

local CROWN = Meshes.Shape.TideCrown
local SPIKES = Meshes.Shape.TideSpikes
local PUDDLE = Meshes.Shape.TidePuddle

-- Mesh layers: { name, material, colour, opacity, size (on the mesh's
-- proportions, X Y Z) }.
local CROWN_LAYERS = {
	{ "CrownGlow", Enum.Material.Neon, AQUA, 0.3, Vector3.new(1.04, 1.03, 1.04) },
	{ "CrownBody", Enum.Material.Neon, WATER, 0.5, Vector3.one },
}
local SPIKE_LAYERS = {
	{ "SpikeBody", Enum.Material.Neon, AQUA, 0.5, Vector3.one },
	{ "SpikeCore", Enum.Material.Neon, FOAM, 0.65, Vector3.new(0.55, 0.92, 0.55) },
}
local PUDDLE_LAYERS = {
	{ "PuddleSheen", Enum.Material.SmoothPlastic, SHEEN, 0.45, Vector3.one },
	{ "PuddleBody", Enum.Material.Neon, WATER, 0.28, Vector3.new(0.86, 1, 0.86) },
}
local ORB_LAYERS = {
	{ "OrbGlow", AQUA, 0.22, 1.2 },
	{ "OrbBody", WATER, 0.55, 1 },
	{ "OrbCore", FOAM, 0.7, 0.55 },
}

function TideWater.preload()
	Meshes.preload("TideCrescent", "TideCrown", "TideSpikes", "TidePuddle")
end

function TideWater.emitter(kind, parent, props)
	return Kit.emitter(L, kind, parent, props)
end
local emitter = TideWater.emitter

-- `sequence` times `factor`, each value given +-`jitter` of itself.
function TideWater.scaled(sequence, factor, jitter)
	local points = {}
	for _, key in ipairs(sequence.Keypoints) do
		local value = key.Value * factor
		table.insert(points, NumberSequenceKeypoint.new(key.Time, value, value * (jitter or 0)))
	end
	return NumberSequence.new(points)
end
local scaled = TideWater.scaled

function TideWater.backOut(t)
	t = math.clamp(t, 0, 1) - 1
	return 1 + t * t * (2.6 * t + 1.6)
end
local backOut = TideWater.backOut

function TideWater.easeOut(t)
	t = math.clamp(t, 0, 1)
	return 1 - (1 - t) ^ 3
end
local easeOut = TideWater.easeOut

-- Fresh copies of mesh `name` for `layers`, parented to `folder`. A mesh
-- still loading is left out (the cast draws without it).
function TideWater.meshes(folder, name, layers)
	local list = {}
	for _, spec in ipairs(layers) do
		local part = Meshes.get(name, spec[2])
		if part then
			part.Name = spec[1]
			part.Color = spec[3]
			-- Small until first posed: the template is the mesh's import size.
			part.Size = Vector3.one * 0.1
			part.Parent = folder
			table.insert(list, { part = part, spec = spec })
		end
	end
	return list
end
local meshes = TideWater.meshes

function TideWater.hide(list)
	for _, layer in ipairs(list) do
		if layer.part.Transparency ~= 1 then
			layer.part.Transparency = 1
		end
	end
end
local hide = TideWater.hide

--[[
	One splash on the ground at `point`. Options:
	  scale       overall size (1 = Water Blade's slam: crown radius 6,
	              geyser 17 tall, puddle radius 8.5)
	  height      extra multiplier on the crown's and geyser's height
	  born        the cast time it lands at
	  puddleLife  seconds the puddle lasts; nil for no puddle
	  seed        for its random turn
	  crown       false to leave the crown out
	  spikes      false to leave the geyser of shards out
	  particles   multiplier on the particle counts (0 for none)
]]
function TideWater.splash(folder, point, options)
	local s = options.scale or 1
	local tall = options.height or 1
	local born = options.born or 0
	local puddleLife = options.puddleLife
	local amount = options.particles or 1
	local rng = Random.new(options.seed or 1)
	local yaw = CFrame.Angles(0, rng:NextNumber(0, math.pi * 2), 0)
	local crown = if options.crown == false then {} else meshes(folder, "TideCrown", CROWN_LAYERS)
	local spikes = if options.spikes == false then {} else meshes(folder, "TideSpikes", SPIKE_LAYERS)
	local puddle = if puddleLife then meshes(folder, "TidePuddle", PUDDLE_LAYERS) else {}
	local crownRadius, crownTall = 6 * s, 9 * s * tall
	local spikeWide, spikeTall = 7.5 * s, 17 * s * tall
	local puddleRadius = 8.5 * s
	local over = (puddleLife or 0.8) + 0.1

	local function pose(t)
		local a = t - born
		if a < 0 or a > over then
			hide(crown)
			hide(spikes)
			hide(puddle)
			return
		end
		-- Crown: bursts up and out, then falls back and fades.
		local r = 0.5 + 0.5 * easeOut(a / 0.14) + 0.25 * Kit.smooth((a - 0.14) / 0.6)
		local h = math.max(0.02, backOut(a / 0.14) * (1 - 0.85 * Kit.smooth((a - 0.22) / 0.5)))
		local o = 1 - Kit.smooth((a - 0.3) / 0.4)
		local sink = crownTall * 0.15 * Kit.smooth((a - 0.3) / 0.4)
		for _, layer in ipairs(crown) do
			local size = layer.spec[5]
			local height = crownTall * h * size.Y
			layer.part.Size = CROWN.size * Vector3.new(crownRadius * r * size.X, height, crownRadius * r * size.Z)
			layer.part.CFrame = (CFrame.new(point - UP * sink) * yaw) * CFrame.new(0, CROWN.ground * height, 0)
			layer.part.Transparency = 1 - layer.spec[4] * o
		end
		-- Geyser: shoots up past full height, then collapses into the splash.
		local gh = math.max(0.02, backOut(a / 0.1) * (1 - 0.9 * Kit.smooth((a - 0.18) / 0.45)))
		local gw = 0.7 + 0.3 * math.min(1, a / 0.1) + 0.35 * Kit.smooth((a - 0.18) / 0.45)
		local go = 1 - Kit.smooth((a - 0.25) / 0.38)
		for _, layer in ipairs(spikes) do
			local size = layer.spec[5]
			local height = spikeTall * gh * size.Y
			layer.part.Size = SPIKES.size * Vector3.new(spikeWide * gw * size.X, height, spikeWide * gw * size.Z)
			layer.part.CFrame = (CFrame.new(point) * yaw:Inverse()) * CFrame.new(0, SPIKES.ground * height, 0)
			layer.part.Transparency = 1 - layer.spec[4] * go
		end
		-- Puddle: spreads fast, sits, shrinks as it drains.
		if puddleLife then
			local spread = easeOut(a / 0.3)
			local drain = Kit.smooth((a - (puddleLife - 0.9)) / 0.9)
			local radius = puddleRadius * (0.3 + 0.7 * spread) * (1 - 0.25 * drain)
			local po = math.min(1, a / 0.08) * (1 - drain)
			for _, layer in ipairs(puddle) do
				local size = layer.spec[5]
				layer.part.Size = PUDDLE.size * Vector3.new(radius * size.X, 1.5, radius * size.Z)
				layer.part.CFrame = CFrame.new(point + UP * (0.06 + 0.02 * size.Y)) * yaw
				layer.part.Transparency = 1 - layer.spec[4] * po
			end
		end
	end
	pose(born - 1)

	if amount <= 0 then
		return pose, function() end
	end
	local host = Kit.host(folder, "Splash", CFrame.new(point))
	local ground = Kit.attachment(host, CFrame.new(point + UP * 0.3))
	local column = Kit.attachment(host, CFrame.new(point + UP * 5.5 * s * tall))
	local low = Kit.attachment(host, CFrame.new(point + UP * 2.5 * s))
	local geyser = emitter("Geyser", column, { Color = Kit.colors(FOAM, AQUA), Size = Kit.ns(14 * s * math.sqrt(tall)) })
	local burst = emitter("Burst", low, { Color = Kit.colors(FOAM, WATER), Size = Kit.curve({ 0, 6 * s }, { 1, 10 * s }) })
	local splat = emitter("Splat", ground, {
		Color = Kit.colors(AQUA, WATER), EmissionDirection = Enum.NormalId.Top, Size = scaled(L.Splat.Size, s, 0.3),
		Speed = NumberRange.new(16 * s, 26 * s),
	})
	local drop = emitter("Drop", ground, {
		Color = Kit.colors(FOAM, AQUA), EmissionDirection = Enum.NormalId.Top, Size = scaled(L.Drop.Size, 0.6 + 0.4 * s, 0.4),
		Speed = NumberRange.new(20 * s, 42 * s),
	})
	local ripple = emitter("Ripple", ground, { Color = Kit.colors(FOAM), Size = Kit.curve({ 0, 4 * s }, { 1, 20 * s }) })
	local rippleWide = emitter("Ripple", ground, {
		Color = Kit.colors(AQUA), Size = Kit.curve({ 0, 8 * s }, { 1, 30 * s }), Lifetime = NumberRange.new(0.9),
		Transparency = Kit.curve({ 0, 0.3 }, { 0.7, 0.5 }, { 1, 1 }),
	})
	local foam = emitter("FoamRing", ground, { Color = Kit.colors(FOAM), Size = Kit.curve({ 0, 5 * s }, { 1, 22 * s }) })
	local sparkle = emitter("Sparkle", low, { Color = Kit.colors(FOAM), Speed = NumberRange.new(6 * s, 14 * s) })
	local bubble = emitter("Bubble", low, {
		Color = Kit.colors(BUBBLE), EmissionDirection = Enum.NormalId.Top, Size = scaled(L.Bubble.Size, 2.2 * s, 0.45),
		Speed = NumberRange.new(4, 9), SpreadAngle = Vector2.new(70, 70),
	})
	local gloss = emitter("Gloss", low, {
		Color = Kit.colors(GLOSS), EmissionDirection = Enum.NormalId.Top, Size = scaled(L.Gloss.Size, 2 * s, 0.4),
		Speed = NumberRange.new(3, 8), SpreadAngle = Vector2.new(75, 75),
	})

	local function count(n)
		return math.max(1, math.round(n * amount))
	end
	local function land()
		geyser:Emit(if s >= 1 then 2 else 1)
		burst:Emit(if s >= 1 then 3 else 2)
		splat:Emit(count(9 * s))
		drop:Emit(count(32 * s))
		ripple:Emit(1)
		rippleWide:Emit(1)
		foam:Emit(1)
		sparkle:Emit(count(7 * s))
		bubble:Emit(count(18 * s))
		gloss:Emit(count(10 * s))
	end
	return pose, land
end

--[[
	A ball of water in `folder`; `coreOpacity` overrides the bright core's
	(small orbs read white with the default). Returns an object:
	  set(cframe, size, opacity)  size is a Vector3 (stretch it along the
	                              cframe's look to show speed)
	  hide()
]]
function TideWater.orb(folder, name, coreOpacity)
	local layers = {}
	for _, spec in ipairs(ORB_LAYERS) do
		local part = Instance.new("Part")
		part.Name = (name or "Orb") .. spec[1]
		part.Anchored, part.CanCollide, part.CanTouch, part.CanQuery = true, false, false, false
		part.CastShadow = false
		part.Material = Enum.Material.Neon
		part.Color = spec[2]
		part.Transparency = 1
		part.Size = Vector3.one * 0.2
		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType = Enum.MeshType.Sphere
		mesh.Parent = part
		part.Parent = folder
		local opacity = if spec[1] == "OrbCore" and coreOpacity then coreOpacity else spec[3]
		table.insert(layers, { part = part, opacity = opacity, scale = spec[4] })
	end
	local self = {}
	function self.set(cframe, size, opacity)
		for _, layer in ipairs(layers) do
			layer.part.Size = size * layer.scale
			layer.part.CFrame = cframe
			layer.part.Transparency = 1 - layer.opacity * math.clamp(opacity, 0, 1)
		end
	end
	function self.hide()
		for _, layer in ipairs(layers) do
			if layer.part.Transparency ~= 1 then
				layer.part.Transparency = 1
			end
		end
	end
	return self
end

return TideWater
