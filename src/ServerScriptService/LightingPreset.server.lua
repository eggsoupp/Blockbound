-- Blockbound's base lighting: the static setup and which effects exist.
-- The Day/Night Cycle owns the clock. Everything that changes with the clock,
-- the biome or going underground (ambient, brightness, exposure, atmosphere,
-- the BlockboundColor grade) is lit per player by WorldLighting.client.lua
-- from Shared/Terrain/BiomeLighting. This script only writes its Day look once,
-- and never again: a server write replicates and would fight the client.
-- LightingStyle and PrioritizeLightingQuality are also set in the Rojo project
-- because some Studio versions restrict changing them from gameplay scripts.
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local DAY = require(
	ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Terrain"):WaitForChild("BiomeLighting")
).Day

local function configureStudioProperty(property, value)
	local ok = pcall(function()
		if Lighting[property] ~= value then
			Lighting[property] = value
		end
	end)
	if not ok then
		warn("[LightingPreset] Set Lighting." .. property .. " to " .. tostring(value) .. " in Studio (or sync the Rojo project).")
	end
end

configureStudioProperty("LightingStyle", Enum.LightingStyle.Soft)
configureStudioProperty("PrioritizeLightingQuality", true)
Lighting.GlobalShadows = true
Lighting.Brightness = DAY.Brightness
Lighting.ExposureCompensation = DAY.ExposureCompensation
Lighting.EnvironmentDiffuseScale = DAY.EnvironmentDiffuseScale
Lighting.Ambient = DAY.Ambient
Lighting.OutdoorAmbient = DAY.OutdoorAmbient
-- Pixel-textured blocks should read as matte rather than glossy plastic.
Lighting.EnvironmentSpecularScale = 0
Lighting.ShadowSoftness = 0.25

-- Reuse the existing default effects rather than stacking extra bloom/haze.
-- Color correction has its own name so boss tints remain independent.
local function effect(className, name, reuseClass)
	local existing = Lighting:FindFirstChild(name)
	if existing and existing:IsA(className) then
		return existing
	end
	if reuseClass then
		existing = Lighting:FindFirstChildOfClass(className)
		if existing then
			return existing
		end
	end
	local created = Instance.new(className)
	created.Name = name
	created.Parent = Lighting
	return created
end

local correction = effect("ColorCorrectionEffect", "BlockboundColor", false)
-- Gently temper the vivid block palette, especially grass and foliage.
correction.Saturation = DAY.Saturation
correction.Contrast = DAY.Contrast
correction.Brightness = DAY.GradeBrightness
correction.TintColor = DAY.Tint
correction.Enabled = true

local atmosphere = effect("Atmosphere", "Atmosphere", true)
atmosphere.Density = DAY.AirDensity
atmosphere.Offset = DAY.AirOffset
atmosphere.Color = DAY.AirColor
atmosphere.Decay = DAY.AirDecay
atmosphere.Haze = DAY.AirHaze
atmosphere.Glare = DAY.AirGlare

local bloom = effect("BloomEffect", "Bloom", true)
bloom.Intensity = 0.08
bloom.Size = 24
bloom.Threshold = 2
bloom.Enabled = false

-- Off: at Intensity 0.01 the rays could not be seen, but the effect still
-- cost a full-screen pass every frame on every device.
local rays = effect("SunRaysEffect", "SunRays", true)
rays.Intensity = 0.01
rays.Spread = 0.8
rays.Enabled = false

for _, child in Lighting:GetChildren() do
	if child:IsA("DepthOfFieldEffect") then
		child.Enabled = false
	end
end
