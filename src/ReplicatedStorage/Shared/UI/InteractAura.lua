--[[
	InteractAura

	The ring on the ground round a landmark (the merchant, the wishing shrine,
	the notice board), client only. Modelled on the reference clip: a crisp
	band that is brightest at its outer edge, a thin light rim and a dark
	hairline round it, a faint fill fading towards the middle, and white bars
	and glints floating up off the edge. Small
	pieces (campfires, lanterns, stations) have no ring at all; InteractClient
	gives them only the "Interact" text.

		local aura = InteractAura.new(ring, groundCentre, radius)
		aura:setActive(true)    -- drawn (false: hidden, particles cleared)
		aura:setFocused(true)   -- the player is in range: brighter, livelier
		aura:pulse()            -- a ripple goes out (used, or came in range)
		aura:step(now)          -- per frame while active: the sheen turns
		aura:destroy()

	`ring` is a kind's colours from InteractStyle (deep, main, light, edge,
	fill).

	HOW IT IS DRAWN

	The ring is UI on the top face of a flat invisible part: circles made of
	UIStroke, so every edge is exact at any size, and LightInfluence 0, so it
	reads the same by day, by night and under a roof. Sizes below are canvas
	pixels on a 1000 x 1000 canvas whose outer band edge is at RING_OUT; the
	part is sized so that edge lands on the ring's radius.
]]

local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local InteractStyle = require(script.Parent:WaitForChild("InteractStyle"))

local InteractAura = {}
InteractAura.__index = InteractAura

local TEX = InteractStyle.Textures

local CANVAS = 1000
local HALF = CANVAS / 2
-- Canvas radius of the band's outer edge.
local RING_OUT = 400
-- Lifted off the floor so the ring never sinks into it: voxel floor tiles
-- have raised pixels above their collision box.
local LIFT = 0.22

local DARK = Color3.fromRGB(46, 22, 30)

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

local function invisiblePart(name: string, size: Vector3, cf: CFrame): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Transparency = 1
	p.Size = size
	p.CFrame = cf
	return p
end

-- A circle of canvas radius `radius` with a stroke `thickness` wide drawn
-- outside it: covers radius .. radius + thickness.
local function circle(parent: Instance, name: string, radius: number, thickness: number, color: Color3, transparency: number, z: number)
	local frame = Instance.new("Frame")
	frame.Name = name
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.Position = UDim2.fromOffset(HALF, HALF)
	frame.Size = UDim2.fromOffset(radius * 2, radius * 2)
	frame.BackgroundTransparency = 1
	frame.ZIndex = z
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.5, 0)
	corner.Parent = frame
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = thickness
	stroke.Color = color
	stroke.Transparency = transparency
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Parent = frame
	frame.Parent = parent
	return frame, stroke
end

local function image(parent: Instance, name: string, texture: string, size: number, color: Color3, transparency: number, z: number)
	local img = Instance.new("ImageLabel")
	img.Name = name
	img.AnchorPoint = Vector2.new(0.5, 0.5)
	img.Position = UDim2.fromOffset(HALF, HALF)
	img.Size = UDim2.fromOffset(size, size)
	img.BackgroundTransparency = 1
	img.Image = texture
	img.ImageColor3 = color
	img.ImageTransparency = transparency
	img.ZIndex = z
	img.Parent = parent
	return img
end

function InteractAura.new(ring, centre: Vector3, radius: number)
	local self = setmetatable({}, InteractAura)
	self.ring = ring
	self.radius = radius
	self.active = false
	self.focused = false

	-- The flat part the ring is drawn on: its edge at `radius`.
	local span = radius * CANVAS / RING_OUT
	local base = CFrame.new(centre + Vector3.new(0, LIFT, 0))
	local holder = invisiblePart("Aura", Vector3.new(span, 0.05, span), base)
	self.holder = holder

	local gui = Instance.new("SurfaceGui")
	gui.Name = "Ring"
	gui.Face = Enum.NormalId.Top
	gui.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
	gui.CanvasSize = Vector2.new(CANVAS, CANVAS)
	gui.LightInfluence = 0
	gui.Brightness = InteractStyle.RingBrightness
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.ClipsDescendants = true
	gui.Enabled = false
	gui.Parent = holder
	self.gui = gui

	-- Back to front: soft halo, fill, the band in two tones, the bright inner
	-- line, the dark hairline and the light rim outside it.
	image(gui, "Halo", TEX.Halo, (RING_OUT + 14) * 2 / InteractStyle.HaloPeak, ring.edge, 0.55, 1)
	self.fill = image(gui, "Fill", TEX.Fill, (RING_OUT - 6) * 2 / InteractStyle.FillEdge, ring.fill, 0.3, 2)
	local _, bandInner = circle(gui, "BandInner", 352, 26, ring.main, 0, 3)
	local _, bandOuter = circle(gui, "BandOuter", 376, 24, ring.deep, 0, 4)
	local _, highlight = circle(gui, "Highlight", 344, 9, ring.light, 0.05, 5)
	circle(gui, "Hairline", RING_OUT, 4, DARK, ring.hairline or 0.6, 6)
	circle(gui, "Rim", RING_OUT + 4, 9, ring.edge, 0, 7)

	-- A sheen that travels round the band: a gradient across each stroke,
	-- turned a little every frame.
	local function sheen(stroke: UIStroke, strength: number)
		local g = Instance.new("UIGradient")
		g.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.new(1 - strength, 1 - strength, 1 - strength)),
			ColorSequenceKeypoint.new(0.5, Color3.new(1, 1, 1)),
			ColorSequenceKeypoint.new(1, Color3.new(1 - strength, 1 - strength, 1 - strength)),
		})
		g.Parent = stroke
		return g
	end
	self.sheens = { sheen(bandInner, 0.18), sheen(bandOuter, 0.22), sheen(highlight, 0.3) }

	-- The ripple: a light circle that grows past the rim and fades.
	local waveFrame, waveStroke = circle(gui, "Wave", RING_OUT, 7, ring.light, 1, 8)
	self.waveFrame, self.waveStroke = waveFrame, waveStroke

	-- Rising off the edge: white squares (InteractStyle.Square, from the asset
	-- place's Diamond Spike) and glints, emitted from the side of a cylinder
	-- the size of the ring. Each spins slowly as it floats up.
	local emit = invisiblePart("AuraEmit", Vector3.new(radius * 2, 0.1, radius * 2), base)
	self.emit = emit

	local squares = Instance.new("ParticleEmitter")
	squares.Name = "Squares"
	squares.Texture = InteractStyle.Square
	squares.Shape = Enum.ParticleEmitterShape.Cylinder
	squares.ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface
	squares.ShapeInOut = Enum.ParticleEmitterShapeInOut.Outward
	squares.Speed = NumberRange.new(0.2, 0.6)
	squares.Acceleration = Vector3.new(0, InteractStyle.SquareLift, 0)
	squares.Drag = InteractStyle.SquareDrag
	squares.Lifetime = NumberRange.new(1.3, 2.2)
	squares.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(0.25, InteractStyle.SquareSize),
		NumberSequenceKeypoint.new(1, 0),
	})
	squares.Rotation = NumberRange.new(-180, 180)
	squares.RotSpeed = NumberRange.new(-160, 160)
	squares.Color = ColorSequence.new(Color3.new(1, 1, 1):Lerp(ring.light, 0.35))
	squares.LightEmission = 0.6
	squares.LightInfluence = 0
	squares.Brightness = 2.5
	-- Rate scales with the ring's size, so a big ring is not sparse.
	squares.Rate = InteractStyle.SquareRate * radius / 4
	squares.Enabled = false
	squares.Parent = emit
	self.bars = { { emitter = squares, rate = squares.Rate } }

	local glints = Instance.new("ParticleEmitter")
	glints.Name = "Glints"
	glints.Texture = TEX.Glint
	glints.Shape = Enum.ParticleEmitterShape.Cylinder
	glints.ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface
	glints.ShapeInOut = Enum.ParticleEmitterShapeInOut.Outward
	glints.Speed = NumberRange.new(0.05)
	glints.Acceleration = Vector3.new(0, 1.2, 0)
	glints.Lifetime = NumberRange.new(0.7, 1.2)
	glints.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(0.35, 0.55),
		NumberSequenceKeypoint.new(1, 0),
	})
	glints.Rotation = NumberRange.new(0, 90)
	glints.Color = ColorSequence.new(ring.light)
	glints.LightEmission = 1
	glints.LightInfluence = 0
	glints.Brightness = 2
	glints.Rate = InteractStyle.GlintRate
	glints.Enabled = false
	glints.Parent = emit
	self.glints = glints

	local into = auraFolder()
	holder.Parent = into
	emit.Parent = into
	return self
end

function InteractAura:setActive(active: boolean)
	if active == self.active then
		return
	end
	self.active = active
	self.gui.Enabled = active
	for _, bar in self.bars do
		bar.emitter.Enabled = active
		if not active then
			bar.emitter:Clear()
		end
	end
	self.glints.Enabled = active
	if not active then
		self.glints:Clear()
	end
end

function InteractAura:setFocused(focused: boolean)
	if focused == self.focused then
		return
	end
	self.focused = focused
	local boost = if focused then InteractStyle.FocusBoost else 1
	self.gui.Brightness = InteractStyle.RingBrightness * boost
	for _, bar in self.bars do
		bar.emitter.Rate = bar.rate * (if focused then 2 else 1)
	end
	self.glints.Rate = InteractStyle.GlintRate * (if focused then 2 else 1)
	if focused then
		self:pulse()
	end
end

local WAVE = TweenInfo.new(0.55, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
function InteractAura:pulse()
	if not self.active then
		return
	end
	local frame, stroke = self.waveFrame, self.waveStroke
	frame.Size = UDim2.fromOffset(RING_OUT * 2, RING_OUT * 2)
	stroke.Transparency = 0.1
	TweenService:Create(frame, WAVE, { Size = UDim2.fromOffset((HALF - 8) * 2, (HALF - 8) * 2) }):Play()
	TweenService:Create(stroke, WAVE, { Transparency = 1 }):Play()
end

function InteractAura:step(now: number)
	local turn = (now * InteractStyle.SheenSpeed) % 360
	for i, g in self.sheens do
		g.Rotation = turn + i * 25
	end
	-- The fill breathes, gently.
	self.fill.ImageTransparency = 0.3 + 0.08 * math.sin(now * 2.1)
end

function InteractAura:destroy()
	self.holder:Destroy()
	self.emit:Destroy()
end

return InteractAura
