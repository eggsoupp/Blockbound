--[[
	WorldLighting

	Lights the world for where this player is: the clock (day, dusk, night),
	the biome they stand in, a storm (WeatherService), and how far
	underground they are. The looks are data in Shared/Terrain/BiomeLighting.
	A client write to Lighting does not replicate, so every player sees their
	own.

	The server's LightingPreset sets the static parts (style, shadows, which
	effects exist) and a plain day look for anyone without this script; from
	here on this script owns Ambient, OutdoorAmbient, Brightness, exposure,
	the Atmosphere and the BlockboundColor grade.

	Underground = server Depth (blocks below the generated ground, from
	PlayerBiome) AND cover (rays up from the head stopped by terrain). Depth
	alone would darken the bottom of an open pit; cover alone would darken
	the shade of a tree or a roof. Underground, the sun and moon are off
	(BiomeLighting.Cave), so a cave looks the same at any hour, and a faint
	light on the player's own character (CaveGlow) fades in. In a cave
	biome (PlayerBiome's CaveBiome) its mood is laid over the cave look.

	Steps aside while a cinematic holds the light: Signus's phase-two dusk
	(SignusDuskGrade) and the wish night (WishGrade) write the same
	properties. They capture what this script last wrote and restore it, so
	the light picks up again without a jump.
]]

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local BiomeLighting = require(
	ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Terrain"):WaitForChild("BiomeLighting")
)
local WeatherConfig = require(
	ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Weather"):WaitForChild("WeatherConfig")
)

local player = Players.LocalPlayer

local DAY = BiomeLighting.Day
local NIGHT = BiomeLighting.Night
local DUSK = BiomeLighting.Dusk
local CAVE = BiomeLighting.Cave
local BIOMES = BiomeLighting.Biomes
local CAVE_BIOMES = BiomeLighting.CaveBiomes
local WEATHER = BiomeLighting.Weather
local VILLAGE = BiomeLighting.Village
local DETECT = BiomeLighting.CaveDetect
local RATES = BiomeLighting.Rates

local GLOW = BiomeLighting.CaveGlow

local HOLDS = { "SignusDuskGrade", "WishGrade" }
local COVER_INTERVAL = 0.25
local villageWeight = 0

local FIELDS = {}
for key in DAY do
	table.insert(FIELDS, key)
end

local function lerp(a, b, t)
	if typeof(a) == "Color3" then
		return a:Lerp(b, t)
	end
	return a + (b - a) * t
end

local function copyInto(dst, src)
	for _, key in FIELDS do
		dst[key] = src[key]
	end
end

-- Moves the keys `partial` names toward its values by t.
local function overlay(dst, partial, t)
	if t <= 0 or not partial then
		return
	end
	for key, value in partial do
		local current = dst[key]
		if current ~= nil then
			dst[key] = lerp(current, value, t)
		end
	end
end

-- 0 at night, 1 from 08:00 to 17:00, eased through dawn and dusk. The same
-- curve SignusSky reads, so its dusk agrees with this light.
local function daylight(hour)
	local d = math.clamp(math.min((hour - 5) / 3, (20 - hour) / 3), 0, 1)
	return d * d * (3 - 2 * d)
end

local function approach(current, target, rate, dt)
	return current + (target - current) * (1 - math.exp(-rate * dt))
end

-- Cover: how many of five rays up from the head hit terrain -------------------

local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Include
rayParams.IgnoreWater = true

local rayDirections
do
	local tilt = math.rad(DETECT.TiltDegrees)
	local up, side = math.cos(tilt) * DETECT.RayLength, math.sin(tilt) * DETECT.RayLength
	rayDirections = {
		Vector3.new(0, DETECT.RayLength, 0),
		Vector3.new(side, up, 0),
		Vector3.new(-side, up, 0),
		Vector3.new(0, up, side),
		Vector3.new(0, up, -side),
	}
end

local terrainRoot = nil
local function coverWeight()
	terrainRoot = terrainRoot or workspace:FindFirstChild("GeneratedTerrain")
	local character = player.Character
	local head = character and character:FindFirstChild("Head")
	if not (terrainRoot and head) then
		return 0
	end
	rayParams.FilterDescendantsInstances = { terrainRoot }
	local origin = head.Position
	local hits = 0
	for _, direction in rayDirections do
		if workspace:Raycast(origin, direction, rayParams) then
			hits += 1
		end
	end
	return DETECT.CoverByHits[hits] or 0
end

local function depthWeight()
	local depth = player:GetAttribute("Depth")
	if type(depth) ~= "number" then
		return 0
	end
	return math.clamp((depth - DETECT.StartDepth) / (DETECT.FullDepth - DETECT.StartDepth), 0, 1)
end

-- State ------------------------------------------------------------------------

local target = {}
local current = {}
copyInto(current, DAY)

local biomeWeights = {}
for name in BIOMES do
	biomeWeights[name] = 0
end

-- Cave biomes (PlayerBiome's CaveBiome), laid over the cave look.
local caveBiomeWeights = {}
for name in CAVE_BIOMES do
	caveBiomeWeights[name] = 0
end

-- Storms (WeatherService), by kind: how far each has rolled in here.
local weatherWeights = {}
for name in WEATHER do
	weatherWeights[name] = 0
end
local stormWeight = 0

local caveTarget = 0
local caveWeight = 0
local coverClock = 0
local firstFrame = true

local grade = Lighting:WaitForChild("BlockboundColor", 10)
local atmosphere = Lighting:FindFirstChildOfClass("Atmosphere")

local function held()
	for _, name in HOLDS do
		if Lighting:FindFirstChild(name) then
			return true
		end
	end
	return Lighting:GetAttribute("LightingHold") == true
end

--[[
	Written only when a value has moved by something you could see: a 1/255
	step in a colour, NUMBER_STEP in a number. Writing all fifteen every frame
	cost far more than the Lua: each Lighting or Atmosphere write makes the
	engine redo its lighting and sky work (Lighting.Ambient alone measured
	~0.04 ms per write in Studio), even when the value had barely moved. The
	look eases slowly, so most frames now write nothing at all.
]]
local COLOR_STEP = 1 / 255
local NUMBER_STEP = 0.003

-- object -> { [property] = last value written }; cleared to force a full write.
local written = setmetatable({}, { __mode = "k" })

local function set(object: Instance, property: string, value)
	local last = written[object]
	if not last then
		last = {}
		written[object] = last
	end
	local previous = last[property]
	if previous ~= nil then
		if typeof(value) == "Color3" then
			if math.abs(value.R - previous.R) < COLOR_STEP
				and math.abs(value.G - previous.G) < COLOR_STEP
				and math.abs(value.B - previous.B) < COLOR_STEP
			then
				return
			end
		elseif math.abs(value - previous) < NUMBER_STEP then
			return
		end
	end
	last[property] = value
	object[property] = value
end

local function write(look)
	set(Lighting, "Ambient", look.Ambient)
	set(Lighting, "OutdoorAmbient", look.OutdoorAmbient)
	set(Lighting, "Brightness", look.Brightness)
	set(Lighting, "ExposureCompensation", look.ExposureCompensation)
	set(Lighting, "EnvironmentDiffuseScale", look.EnvironmentDiffuseScale)

	if not (atmosphere and atmosphere.Parent) then
		atmosphere = Lighting:FindFirstChildOfClass("Atmosphere")
	end
	if atmosphere then
		set(atmosphere, "Color", look.AirColor)
		set(atmosphere, "Decay", look.AirDecay)
		set(atmosphere, "Density", look.AirDensity)
		set(atmosphere, "Offset", look.AirOffset)
		set(atmosphere, "Haze", look.AirHaze)
		set(atmosphere, "Glare", look.AirGlare)
	end

	if not (grade and grade.Parent) then
		grade = Lighting:FindFirstChild("BlockboundColor")
	end
	if grade then
		set(grade, "TintColor", look.Tint)
		set(grade, "Saturation", look.Saturation)
		set(grade, "Contrast", look.Contrast)
		set(grade, "Brightness", look.GradeBrightness)
	end
end

-- The cave glow: a faint light on this player's own character, made here
-- (client-side, so nobody else sees it) and faded in with the cave look.
local glow = nil
local glowShown = -1

local function updateGlow(weight)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not root then
		return
	end
	if not (glow and glow.Parent and glow.Parent.Parent == root) then
		local attachment = Instance.new("Attachment")
		attachment.Name = "CaveGlow"
		attachment.Position = GLOW.Offset
		glow = Instance.new("PointLight")
		glow.Range = GLOW.Range
		glow.Color = GLOW.Color
		glow.Shadows = false
		glow.Brightness = 0
		glow.Enabled = false
		glow.Parent = attachment
		attachment.Parent = root
		glowShown = -1
	end
	-- Written only when it visibly changes.
	local brightness = math.floor(GLOW.Brightness * weight * 100 + 0.5) / 100
	if brightness ~= glowShown then
		glowShown = brightness
		glow.Brightness = brightness
		glow.Enabled = brightness > 0
	end
end

RunService.Heartbeat:Connect(function(dt)
	-- Underground: sampled a few times a second, eased every frame.
	coverClock -= dt
	if coverClock <= 0 then
		coverClock = COVER_INTERVAL
		caveTarget = coverWeight() * depthWeight()
	end
	local caveRate = if caveTarget > caveWeight then RATES.CaveIn else RATES.CaveOut
	caveWeight = approach(caveWeight, caveTarget, caveRate, dt)
	updateGlow(caveWeight)

	-- On an island, the island's backdrop (IslandBackdrop.client) is the mood.
	local biome = player:GetAttribute("Backdrop") or player:GetAttribute("Biome")
	for name, weight in biomeWeights do
		local want = if name == biome then 1 else 0
		biomeWeights[name] = if firstFrame then want else approach(weight, want, RATES.Biome, dt)
	end

	-- The spawn town: by distance from its centre, open world only.
	local villageWant = 0
	local hub = if player:GetAttribute("Backdrop") == nil then workspace:FindFirstChild("StarfallHub") else nil
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if hub and root then
		local offset = root.Position - hub:GetPivot().Position
		local d = Vector2.new(offset.X, offset.Z).Magnitude
		villageWant = 1 - math.clamp((d - VILLAGE.InnerStuds) / (VILLAGE.OuterStuds - VILLAGE.InnerStuds), 0, 1)
	end
	villageWeight = if firstFrame then villageWant else approach(villageWeight, villageWant, RATES.Biome, dt)

	-- The storm, dressed for where the player is (WeatherConfig.KindFor).
	local storming = workspace:GetAttribute("Weather") ~= nil
	local stormWant = if storming then 1 else 0
	stormWeight = if firstFrame then stormWant else approach(stormWeight, stormWant, RATES.Weather, dt)
	local kind = WeatherConfig.kindFor(biome)
	for name, weight in weatherWeights do
		local want = if name == kind then 1 else 0
		weatherWeights[name] = if firstFrame then want else approach(weight, want, RATES.Biome, dt)
	end

	local caveBiome = player:GetAttribute("CaveBiome")
	for name, weight in caveBiomeWeights do
		local want = if name == caveBiome then 1 else 0
		caveBiomeWeights[name] = if firstFrame then want else approach(weight, want, RATES.CaveBiome, dt)
	end

	-- Build the look: clock, then dusk, then biome, then weather, then cave.
	local day = daylight(Lighting.ClockTime)
	for _, key in FIELDS do
		target[key] = lerp(NIGHT[key], DAY[key], day)
	end
	overlay(target, DUSK, 4 * day * (1 - day))
	for name, weight in biomeWeights do
		if weight > 0.001 then
			local mood = BIOMES[name]
			overlay(target, mood.night, weight * (1 - day))
			overlay(target, mood.day, weight * day)
		end
	end
	if villageWeight > 0.001 then
		overlay(target, VILLAGE.night, villageWeight * (1 - day))
		overlay(target, VILLAGE.day, villageWeight * day)
	end
	for name, weight in weatherWeights do
		local share = weight * stormWeight
		if share > 0.001 then
			local look = WEATHER[name]
			overlay(target, look.night, share * (1 - day))
			overlay(target, look.day, share * day)
		end
	end
	overlay(target, CAVE, caveWeight)
	for name, weight in caveBiomeWeights do
		if weight > 0.001 then
			overlay(target, CAVE_BIOMES[name], weight * caveWeight)
		end
	end

	local t = if firstFrame then 1 else 1 - math.exp(-RATES.Look * dt)
	for _, key in FIELDS do
		current[key] = lerp(current[key], target[key], t)
	end
	firstFrame = false

	if held() then
		-- A cinematic is writing the same properties; once it lets go,
		-- everything is written again rather than trusted to be ours.
		table.clear(written)
	else
		write(current)
	end
end)
