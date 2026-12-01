--[[
	IslandBackdrop

	Islands only. An island's backdrop is the sky, light and water it shows:
	the plains', until someone who may build there awakens an altar on it
	(DecorCatalog kind "altar"). IslandLobby keeps it as the plot's `Backdrop`
	attribute (nil = the plains). This script does the client's two jobs:

	  which one shows  this player's `Backdrop` attribute: the backdrop of the
	                   island under them, "Plains" when it has none. Over the
	                   open sky between islands it keeps the last one.
	                   BiomeSky, WorldLighting and BiomeWater read it before
	                   the player's Biome (which an island never sets).
	                   Client-only: it does not replicate, and the server
	                   never writes it.

	  the altars       an awake altar (its island's backdrop is its biome)
	                   lets a few motes drift up off its globe. Awakening one
	                   (DecorServer's AltarAwakened remote: model, backdrop
	                   or false) bursts glints off the globe and a ring along
	                   the ground, swells its light and chimes; anyone on that
	                   island also gets a short wash of the new colour over
	                   the screen while the sky changes under it.

	The effects are ParticleEmitters with pack textures (InteractStyle's),
	hosted on the altar's own invisible LightHost and PromptAnchor parts.
]]

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local PlaceConfig = require(Shared:WaitForChild("PlaceConfig"))
if not PlaceConfig.isIsland() then
	return
end

local IslandPlots = require(Shared:WaitForChild("Terrain"):WaitForChild("IslandPlots"))
local DecorCatalog = require(Shared:WaitForChild("Building"):WaitForChild("DecorCatalog"))
local StationConfig = require(Shared:WaitForChild("Crafting"):WaitForChild("StationConfig"))
local InteractStyle = require(Shared:WaitForChild("UI"):WaitForChild("InteractStyle"))
local Sounds = require(Shared:WaitForChild("Audio"):WaitForChild("Sounds"))
local Remotes = require(Shared:WaitForChild("Net"):WaitForChild("Remotes"))

local DEFAULT = "Plains"
local SAMPLE_SECONDS = 0.25

-- The wash when an island goes back to the plains: no altar colour to use.
local PLAINS_WASH = Color3.fromRGB(255, 244, 214)
local WASH_TINT = 0.55 -- how far the screen tints toward the colour
local WASH_BRIGHTNESS = 0.14
local WASH_RISE = TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local WASH_FADE = TweenInfo.new(1.6, Enum.EasingStyle.Sine, Enum.EasingDirection.Out)

local SWELL_UP = TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local SWELL_DOWN = TweenInfo.new(1.3, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)
local SWELL_BRIGHTNESS = 5
local SWELL_RANGE = 24

local GLINT = InteractStyle.Textures.Glint
local HALO = InteractStyle.Textures.Halo

local player = Players.LocalPlayer
-- From the first frame: an island looks like the plains until told otherwise.
player:SetAttribute("Backdrop", DEFAULT)

local plotsFolder = ReplicatedStorage:WaitForChild("IslandPlots")
local stations = workspace:WaitForChild(StationConfig.WorldFolderName)
local awakened = Remotes.wait("AltarAwakened")

-- ---------------------------------------------------------------------------
-- Which backdrop
-- ---------------------------------------------------------------------------

local function plotIndexAt(position)
	return IslandPlots.indexAtPosition(position)
end

-- The backdrop of the island at a position, or nil over open sky.
local function backdropAt(position)
	local index = plotIndexAt(position)
	local config = index and plotsFolder:FindFirstChild("Plot" .. index)
	if not config then
		return nil
	end
	return config:GetAttribute("Backdrop") or DEFAULT
end

local function rootPart()
	local character = player.Character
	return character and character:FindFirstChild("HumanoidRootPart")
end

local function updatePlayer()
	local root = rootPart()
	local backdrop = root and backdropAt(root.Position)
	if backdrop and player:GetAttribute("Backdrop") ~= backdrop then
		player:SetAttribute("Backdrop", backdrop)
	end
end

-- ---------------------------------------------------------------------------
-- Emitters
-- ---------------------------------------------------------------------------

local function numbers(points)
	local keys = {}
	for _, point in points do
		table.insert(keys, NumberSequenceKeypoint.new(point[1], point[2]))
	end
	return NumberSequence.new(keys)
end

-- One emitter on its own attachment under `host`, made once and reused.
local function emitterOn(host, name, offset, props)
	local attachment = host:FindFirstChild(name)
	if attachment then
		return attachment:FindFirstChildOfClass("ParticleEmitter")
	end
	attachment = Instance.new("Attachment")
	attachment.Name = name
	attachment.Position = offset
	local emitter = Instance.new("ParticleEmitter")
	emitter.LightEmission = 1
	emitter.LightInfluence = 0
	emitter.Rate = 0
	for key, value in props do
		emitter[key] = value
	end
	emitter.Parent = attachment
	attachment.Parent = host
	return emitter
end

-- Idle: a few glints drifting up off an awake altar's globe.
local function motesFor(host, color)
	return emitterOn(host, "AltarMotes", Vector3.zero, {
		Texture = GLINT,
		Color = ColorSequence.new(color),
		Rate = 4,
		Lifetime = NumberRange.new(1.6, 2.6),
		Speed = NumberRange.new(0.6, 1.4),
		SpreadAngle = Vector2.new(35, 35),
		EmissionDirection = Enum.NormalId.Top,
		Acceleration = Vector3.new(0, 0.4, 0),
		Drag = 0.5,
		Rotation = NumberRange.new(0, 360),
		Size = numbers({ { 0, 0 }, { 0.2, 0.22 }, { 1, 0 } }),
		Transparency = numbers({ { 0, 1 }, { 0.2, 0 }, { 1, 1 } }),
		Brightness = 2,
		Enabled = false,
	})
end

-- Awakening: glints thrown off the globe in every direction.
local function burstFor(host, color)
	return emitterOn(host, "AltarBurst", Vector3.zero, {
		Texture = GLINT,
		Color = ColorSequence.new(Color3.new(1, 1, 1), color),
		Lifetime = NumberRange.new(0.7, 1.3),
		Speed = NumberRange.new(5, 11),
		SpreadAngle = Vector2.new(180, 180),
		Acceleration = Vector3.new(0, 4, 0),
		Drag = 3,
		Rotation = NumberRange.new(0, 360),
		RotSpeed = NumberRange.new(-120, 120),
		Size = numbers({ { 0, 0.45 }, { 1, 0 } }),
		Transparency = numbers({ { 0, 0 }, { 0.7, 0.1 }, { 1, 1 } }),
		Brightness = 3,
	})
end

-- Awakening: a soft halo opening round the globe.
local function haloFor(host, color)
	return emitterOn(host, "AltarHalo", Vector3.zero, {
		Texture = HALO,
		Color = ColorSequence.new(color),
		Lifetime = NumberRange.new(0.6),
		Speed = NumberRange.new(0),
		LockedToPart = true,
		Size = numbers({ { 0, 1 }, { 1, 7 } }),
		Transparency = numbers({ { 0, 0.1 }, { 1, 1 } }),
		Brightness = 2,
		ZOffset = 0.5,
	})
end

-- Awakening: a ring running out along the ground. Lies flat: it faces along
-- its (tiny, upward) velocity.
local function ringFor(host, color)
	return emitterOn(host, "AltarRing", Vector3.new(0, 0.2, 0), {
		Texture = HALO,
		Color = ColorSequence.new(color),
		Orientation = Enum.ParticleOrientation.VelocityPerpendicular,
		EmissionDirection = Enum.NormalId.Top,
		Lifetime = NumberRange.new(1.1),
		Speed = NumberRange.new(0.01),
		LockedToPart = true,
		Size = numbers({ { 0, 1 }, { 1, 14 } }),
		Transparency = numbers({ { 0, 0.15 }, { 0.6, 0.5 }, { 1, 1 } }),
		-- Kept low: brighter, a red ring clips to orange.
		Brightness = 1.2,
	})
end

-- ---------------------------------------------------------------------------
-- Altars
-- ---------------------------------------------------------------------------

-- model -> its DecorCatalog row
local altars = {}

local function altarEntry(model)
	local id = model:IsA("Model") and model:GetAttribute("DecorId")
	local entry = type(id) == "string" and DecorCatalog.get(id)
	return if entry and entry.kind == "altar" then entry else nil
end

local function refreshAltar(model, entry)
	local host = model:FindFirstChild("LightHost")
	if not host then
		return
	end
	motesFor(host, entry.glow).Enabled = backdropAt(model:GetPivot().Position) == entry.backdrop
end

local function refreshAll()
	for model, entry in altars do
		if model.Parent then
			refreshAltar(model, entry)
		else
			altars[model] = nil
		end
	end
end

local function track(model)
	local entry = altarEntry(model)
	if entry then
		altars[model] = entry
		refreshAltar(model, entry)
	end
end

stations.ChildAdded:Connect(track)
stations.ChildRemoved:Connect(function(model)
	altars[model] = nil
end)
for _, model in stations:GetChildren() do
	track(model)
end

local function onBackdropChanged()
	updatePlayer()
	refreshAll()
end

local function watchPlot(config)
	if config:IsA("Configuration") then
		config:GetAttributeChangedSignal("Backdrop"):Connect(onBackdropChanged)
	end
end
plotsFolder.ChildAdded:Connect(watchPlot)
for _, config in plotsFolder:GetChildren() do
	watchPlot(config)
end

-- ---------------------------------------------------------------------------
-- Awakening
-- ---------------------------------------------------------------------------

local wash = Instance.new("ColorCorrectionEffect")
wash.Name = "AltarWash"
wash.Enabled = false
wash.Parent = Lighting
local washTween = nil

local function playWash(color)
	if washTween then
		washTween:Cancel()
	end
	wash.Enabled = true
	local rise = TweenService:Create(wash, WASH_RISE, {
		TintColor = Color3.new(1, 1, 1):Lerp(color, WASH_TINT),
		Brightness = WASH_BRIGHTNESS,
	})
	washTween = rise
	rise:Play()
	rise.Completed:Once(function(state)
		if state ~= Enum.PlaybackState.Completed then
			return
		end
		local fade = TweenService:Create(wash, WASH_FADE, { TintColor = Color3.new(1, 1, 1), Brightness = 0 })
		washTween = fade
		fade:Play()
		fade.Completed:Once(function(fadeState)
			if fadeState == Enum.PlaybackState.Completed then
				wash.Enabled = false
			end
		end)
	end)
end

-- The globe's light flares and settles back to what the server gave it.
local function swell(light)
	local base = light:GetAttribute("AltarBase")
	if not base then
		base = Vector2.new(light.Brightness, light.Range)
		light:SetAttribute("AltarBase", base)
	end
	local up = TweenService:Create(light, SWELL_UP, { Brightness = SWELL_BRIGHTNESS, Range = SWELL_RANGE })
	up:Play()
	up.Completed:Once(function()
		TweenService:Create(light, SWELL_DOWN, { Brightness = base.X, Range = base.Y }):Play()
	end)
end

awakened.OnClientEvent:Connect(function(model, backdrop)
	if typeof(model) ~= "Instance" or not model.Parent then
		return
	end
	local entry = altarEntry(model)
	local host = model:FindFirstChild("LightHost")
	if not (entry and host) then
		return
	end

	burstFor(host, entry.glow):Emit(28)
	haloFor(host, entry.glow):Emit(1)
	local anchor = model:FindFirstChild("PromptAnchor")
	if anchor then
		ringFor(anchor, entry.glow):Emit(1)
	end
	local light = host:FindFirstChildOfClass("PointLight")
	if light then
		swell(light)
	end
	Sounds.playAt("ability.magic_glow", host.Position, 0.8)

	-- Only the people on that island see their sky change.
	local root = rootPart()
	if root and plotIndexAt(root.Position) == plotIndexAt(model:GetPivot().Position) then
		playWash(if backdrop then entry.glow else PLAINS_WASH)
	end
end)

-- ---------------------------------------------------------------------------

task.spawn(function()
	while true do
		updatePlayer()
		task.wait(SAMPLE_SECONDS)
	end
end)
