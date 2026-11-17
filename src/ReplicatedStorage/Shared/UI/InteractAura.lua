--[[
	InteractAura

	The glowing ground ring round an interactable (client only). InteractClient
	makes one per prompt and switches it on near the player; the look of each
	kind is data in InteractStyle.

		local aura = InteractAura.new(style, groundCentre, radius)
		aura:setActive(true)     -- drawn (false: emitters off and cleared)
		aura:setFocused(true)    -- brighter, more motes, and a wave goes out
		aura:destroy()

	The ring is built the way the VFX library's "Floor Aura" is: flat
	particles (VelocityPerpendicular, all but no speed) that fade in and out
	on top of each other, so it shimmers a little and never pops. Additive and
	unlit, so it glows the same at noon, at night and in a cave.

	Each layer's size is the texture's width, chosen so that the bright part of
	that texture lands on the ring's radius (the fractions in RING_AT).
]]

local Workspace = game:GetService("Workspace")

local InteractStyle = require(script.Parent:WaitForChild("InteractStyle"))

local InteractAura = {}
InteractAura.__index = InteractAura

local TEX = InteractStyle.Textures
local WHITE = Color3.new(1, 1, 1)

-- Where the bright ring sits in each texture, as a fraction of its width
-- (radius / width), measured off the images.
local RING_AT = {
	Glow = 0.36,
	Band = 0.45,
	Lines = 0.465,
	Ornate = 0.47,
}

-- Lifted off the floor so the flat particles never sink into it.
local LIFT = 0.18

local folder: Folder? = nil
local function auraFolder(): Folder
	if folder and folder.Parent then
		return folder
	end
	folder = Instance.new("Folder")
	folder.Name = "InteractAuras"
	folder.Parent = Workspace
	return folder :: Folder
end

-- Fades in, holds, fades out: with rate x lifetime about 2, two copies are
-- always overlapping and the ring looks steady.
local function steady(alpha: number): NumberSequence
	return NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.3, alpha),
		NumberSequenceKeypoint.new(0.7, alpha),
		NumberSequenceKeypoint.new(1, 1),
	})
end

local function flat(parent: Instance, name: string, texture: string, width: number, spec)
	local e = Instance.new("ParticleEmitter")
	e.Name = name
	e.Texture = texture
	e.Orientation = Enum.ParticleOrientation.VelocityPerpendicular
	e.EmissionDirection = Enum.NormalId.Top
	e.Speed = NumberRange.new(0.01)
	e.SpreadAngle = Vector2.zero
	e.Size = NumberSequence.new(width)
	e.Transparency = steady(spec.alpha)
	e.Lifetime = NumberRange.new(spec.life)
	e.Rate = 2 / spec.life
	e.Rotation = NumberRange.new(-180, 180)
	e.RotSpeed = NumberRange.new(spec.spin or 0)
	e.Color = ColorSequence.new(spec.color)
	e.LightEmission = spec.emission or 1
	e.LightInfluence = 0
	e.Brightness = spec.brightness
	e.LockedToPart = true
	e.Enabled = false
	e.Parent = parent
	return e
end

function InteractAura.new(style, centre: Vector3, radius: number)
	local self = setmetatable({}, InteractAura)
	self.style = style
	self.radius = radius
	self.active = false
	self.focused = false

	local holder = Instance.new("Part")
	holder.Name = "Aura"
	holder.Anchored = true
	holder.CanCollide = false
	holder.CanQuery = false
	holder.CanTouch = false
	holder.CastShadow = false
	holder.Transparency = 1
	holder.Size = Vector3.new(radius * 2, 0.2, radius * 2)
	holder.CFrame = CFrame.new(centre + Vector3.new(0, LIFT, 0))
	self.holder = holder

	local ring = Instance.new("Attachment")
	ring.Name = "Ring"
	ring.Parent = holder

	local tint = style.color
	local soft = style.color:Lerp(WHITE, 0.45)

	-- name -> { emitter, resting brightness }
	self.layers = {}
	local function layer(name, texture, spec)
		local e = flat(ring, name, texture, radius / RING_AT[name], spec)
		self.layers[name] = { emitter = e, brightness = spec.brightness }
	end

	-- The halo is pure light (it is what glows at night). The band and the
	-- lines are only partly additive: pure light vanishes on sunlit grass, so
	-- they keep some of their own colour by day. The inside of the ring is
	-- left clear, as in the reference.
	layer("Glow", TEX.Glow, { color = tint, alpha = 0.35, life = 2.6, brightness = 1 })
	layer("Band", TEX.Band, { color = tint, alpha = 0.2, life = 2.2, brightness = 1.1, emission = 0.4 })
	-- Just outside the band, in the accent colour (the cool edge round a
	-- warm ring).
	local lines = flat(ring, "Lines", TEX.Lines, radius * 1.12 / RING_AT.Lines, {
		color = style.edge:Lerp(WHITE, 0.3), alpha = 0.1, life = 2.4, brightness = 1, spin = 14, emission = 0.4,
	})
	self.layers.Lines = { emitter = lines, brightness = 1 }
	if style.ornate then
		-- Inside the main ring, turning slowly the other way.
		local e = flat(ring, "Ornate", TEX.Ornate, radius * 0.8 / RING_AT.Ornate, {
			color = soft, alpha = 0.35, life = 3, brightness = 1, spin = -8, emission = 0.4,
		})
		self.layers.Ornate = { emitter = e, brightness = 1 }
	end

	-- The wave sent out when the player comes into range.
	local wave = Instance.new("ParticleEmitter")
	wave.Name = "Wave"
	wave.Texture = TEX.Lines
	wave.Orientation = Enum.ParticleOrientation.VelocityPerpendicular
	wave.EmissionDirection = Enum.NormalId.Top
	wave.Speed = NumberRange.new(0.01)
	wave.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, radius * 0.7 / RING_AT.Lines),
		NumberSequenceKeypoint.new(1, radius * 1.35 / RING_AT.Lines),
	})
	wave.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.1),
		NumberSequenceKeypoint.new(1, 1),
	})
	wave.Lifetime = NumberRange.new(0.6)
	wave.Rate = 0
	wave.Color = ColorSequence.new(soft)
	wave.LightEmission = 1
	wave.LightInfluence = 0
	wave.Brightness = 2
	wave.LockedToPart = true
	wave.Parent = ring
	self.wave = wave

	-- Motes rising off the ring's edge: a ring of attachments would cost one
	-- emitter each, so they come off the holder's own cylinder surface.
	local motes = Instance.new("ParticleEmitter")
	motes.Name = "Motes"
	motes.Texture = TEX.Mote
	motes.Shape = Enum.ParticleEmitterShape.Cylinder
	motes.ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface
	motes.ShapeInOut = Enum.ParticleEmitterShapeInOut.Outward
	motes.Speed = NumberRange.new(0.2, 0.6)
	motes.Acceleration = Vector3.new(0, 2.4, 0)
	motes.Drag = 0.6
	motes.Lifetime = NumberRange.new(1.2, 2)
	motes.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(0.25, 0.32),
		NumberSequenceKeypoint.new(1, 0),
	})
	motes.Transparency = NumberSequence.new(0.1)
	motes.Rotation = NumberRange.new(0, 360)
	motes.Color = ColorSequence.new(soft)
	motes.LightEmission = 1
	motes.LightInfluence = 0
	motes.Brightness = 2
	motes.Rate = style.motes or 1
	motes.Enabled = false
	motes.Parent = holder
	self.motes = motes

	holder.Parent = auraFolder()
	return self
end

function InteractAura:setActive(active: boolean)
	if active == self.active then
		return
	end
	self.active = active
	for _, l in pairs(self.layers) do
		l.emitter.Enabled = active
		if active then
			-- Already there when it comes into view, not fading in from nothing.
			l.emitter:Emit(1)
		else
			l.emitter:Clear()
		end
	end
	self.motes.Enabled = active
	if not active then
		self.motes:Clear()
		self.wave:Clear()
	end
end

function InteractAura:setFocused(focused: boolean)
	if focused == self.focused then
		return
	end
	self.focused = focused
	local boost = if focused then InteractStyle.FocusBoost else 1
	for _, l in pairs(self.layers) do
		l.emitter.Brightness = l.brightness * boost
	end
	self.motes.Rate = (self.style.motes or 1) * (if focused then 2.5 else 1)
	if focused and self.active then
		self.wave:Emit(1)
	end
end

function InteractAura:destroy()
	self.holder:Destroy()
end

return InteractAura
