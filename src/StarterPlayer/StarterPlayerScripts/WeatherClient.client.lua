--[[
	WeatherClient

	Draws a storm (WeatherService's Workspace attribute `Weather`) round this
	player's camera: rain, a blizzard or a sandstorm depending on where they
	stand (WeatherConfig.KindFor; an island's backdrop first, like the sky).
	WorldLighting darkens the sky to match. Everything here is local: one
	invisible Part per particle layer, parented to the camera, moved with it
	every frame, never replicated.

	Nothing falls underground (PlayerBiome's Depth) or indoors (three rays up
	from the head all stopped by something), and a storm rolls in and out
	over about ten seconds rather than switching. Crossing into another
	biome mid-storm cross-fades one kind into the next.

	Cost: a few CFrame writes a frame, and three rays a few times a second.
	Emitter rates are written only when they change. Particle counts per
	layer are in WeatherConfig.

	QA: the LocalPlayer attribute `WeatherTest` = a kind name ("Rain",
	"Blizzard", "Sandstorm", ...) shows that kind at full strength here,
	whatever the server says; remove it to go back.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local WeatherConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Weather"):WaitForChild("WeatherConfig"))

local player = Players.LocalPlayer

local CHECK_SECONDS = 0.3
-- A rate is rewritten only when it moves by more than this share.
local RATE_STEP = 0.03
local ROOF_TILT = math.rad(25)

local holder = Instance.new("Model")
holder.Name = "LocalWeather"

-- kind -> { { part, emitter, spec, rate, wind } }, built the first time
-- that kind is needed.
local built = {}

local function makeLayer(spec)
	local part = Instance.new("Part")
	part.Name = "WeatherLayer"
	part.Anchored = true
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.CastShadow = false
	part.Transparency = 1
	part.Size = spec.box
	part.Locked = true

	local emitter = Instance.new("ParticleEmitter")
	for key, value in spec.emitter do
		if key ~= "Rate" then
			emitter[key] = value
		end
	end
	emitter.Shape = Enum.ParticleEmitterShape.Box
	emitter.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
	emitter.Rate = 0
	emitter.Enabled = false
	emitter.Parent = part
	part.Parent = holder

	return { part = part, emitter = emitter, spec = spec, rate = 0, wind = nil }
end

local function layersOf(kind: string)
	local layers = built[kind]
	if not layers then
		layers = {}
		local definition = WeatherConfig.Kinds[kind]
		for _, spec in (definition and definition.layers) or {} do
			table.insert(layers, makeLayer(spec))
		end
		built[kind] = layers
	end
	return layers
end

-- State --------------------------------------------------------------------

local stormWeight = 0
local kindWeights = {}
for kind in WeatherConfig.Kinds do
	kindWeights[kind] = 0
end
local open = 1 -- 1 under open sky, 0 indoors or underground
local openTarget = 1
local groundY: number? = nil
local checkClock = 0

local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude
rayParams.IgnoreWater = true

local roofDirections = {
	Vector3.new(0, 1, 0),
	Vector3.new(math.sin(ROOF_TILT), math.cos(ROOF_TILT), 0),
	Vector3.new(-math.sin(ROOF_TILT) * 0.5, math.cos(ROOF_TILT), math.sin(ROOF_TILT) * 0.87),
}

local function approach(current: number, target: number, rate: number, dt: number): number
	return current + (target - current) * (1 - math.exp(-rate * dt))
end

-- Open sky over the player, and the ground under them, a few times a second.
local function survey()
	local character = player.Character
	local head = character and character:FindFirstChild("Head")
	if not head then
		openTarget, groundY = 0, nil
		return
	end
	rayParams.FilterDescendantsInstances = { character, holder }

	local depth = player:GetAttribute("Depth")
	if type(depth) == "number" and depth >= WeatherConfig.UndergroundDepth then
		openTarget = 0
	else
		local covered = true
		for _, direction in roofDirections do
			if not workspace:Raycast(head.Position, direction * WeatherConfig.RoofCheck, rayParams) then
				covered = false
				break
			end
		end
		openTarget = if covered then 0 else 1
	end

	local hit = workspace:Raycast(head.Position, Vector3.new(0, -60, 0), rayParams)
	groundY = hit and hit.Position.Y or nil
end

local function windVector(): Vector3
	local degrees = workspace:GetAttribute("WeatherWind")
	local angle = math.rad(if type(degrees) == "number" then degrees else 0)
	return Vector3.new(math.cos(angle), 0, math.sin(angle))
end

local function setRate(layer, rate: number)
	local old = layer.rate
	if rate <= 0.5 then
		if old > 0 then
			layer.rate = 0
			layer.emitter.Rate = 0
			layer.emitter.Enabled = false
		end
		return
	end
	if old <= 0 or math.abs(rate - old) > old * RATE_STEP then
		layer.rate = rate
		layer.emitter.Rate = rate
		layer.emitter.Enabled = true
	end
end

local function step(dt: number)
	checkClock -= dt
	if checkClock <= 0 then
		checkClock = CHECK_SECONDS
		survey()
	end

	local camera = workspace.CurrentCamera
	if not camera then
		return
	end
	if holder.Parent ~= camera then
		holder.Parent = camera
	end

	-- What should be falling here, and how much of it.
	local test = player:GetAttribute("WeatherTest")
	local forced = type(test) == "string" and WeatherConfig.Kinds[test] ~= nil
	local storming = forced or workspace:GetAttribute("Weather") ~= nil
	stormWeight = approach(stormWeight, if storming then 1 else 0, if forced then 8 else WeatherConfig.FadeRate, dt)
	open = approach(open, openTarget, WeatherConfig.CoverRate, dt)

	local kind = if forced
		then test
		else WeatherConfig.kindFor(player:GetAttribute("Backdrop") or player:GetAttribute("Biome"))
	for name, weight in kindWeights do
		kindWeights[name] = approach(weight, if name == kind then 1 else 0, if forced then 8 else 0.45, dt)
	end

	local cameraPosition = camera.CFrame.Position
	local wind = windVector()
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")

	for name, weight in kindWeights do
		local share = weight * stormWeight * open
		local layers = if share > 0.002 or built[name] then layersOf(name) else nil
		if layers then
			for _, layer in layers do
				local spec = layer.spec
				setRate(layer, spec.emitter.Rate * share)
				if layer.rate > 0 then
					local windPush = spec.wind or 0
					if layer.wind ~= wind then
						layer.wind = wind
						layer.emitter.Acceleration = (spec.emitter.Acceleration or Vector3.zero) + wind * windPush
					end

					local at
					if spec.ground then
						at = if root and groundY then Vector3.new(root.Position.X, groundY + 0.1, root.Position.Z) else nil
					else
						-- Upwind by half of what the wind carries a particle
						-- over its life, so the drift lands round the camera.
						local life = spec.emitter.Lifetime.Max
						at = cameraPosition + Vector3.new(0, spec.above or 0, 0) - wind * (windPush * life * life * 0.25)
					end
					if at then
						layer.part.CFrame = CFrame.new(at)
					else
						setRate(layer, 0)
					end
				end
			end
		end
	end
end

RunService:BindToRenderStep("LocalWeather", Enum.RenderPriority.Camera.Value + 1, step)
