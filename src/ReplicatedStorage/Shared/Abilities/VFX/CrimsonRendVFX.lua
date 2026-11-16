--[[
	Crimson Rend (Chaos; saved id VioletTempest), drawn on every client near
	enough to see it. Built frame by frame after the user's "shanks
	slashes" reference:

	  wind-up   the blade goes up overhead in a red aura; a red star glints
	            at the hand
	  release   the blade comes straight down: a crimson slash curls through
	            the swing at the caster, white rings snap out at the feet, a
	            slight shake
	  burst     the whole row of crescents breaks out of the ground almost as
	            one mass: fat ")" waves, rounded back to the front, hollow
	            toward the caster, glowing red-orange with white-hot lightning
	            crawling over them, big white bolts leaping off their tops,
	            black ink scribbled round them and orange sparks spraying;
	            long red speed lines shoot from the caster out through them
	  hold      each wave shrinks apart from its neighbours and darkens, its
	            edges going black; the speed lines burn to black
	  wane      they shrink, sink and smoke away, leaving scorched ground

	The waves and the slash are meshes made in Blender (VfxMeshes
	CrimsonWave and CrimsonSwingArc). A wave is four copies of its mesh: a
	narrow hot core, the glowing body, a faint larger halo and a dark copy
	that shows as the body burns down. (A ForceField skin textured with
	lightning was tried: in daylight it draws as dark cracks.) Speed lines
	are beams; everything else is particles.
]]
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")

local Plan = require(script.Parent.Parent.CrimsonRendPlan)
local Kit = require(script.Parent.AbilityKit)
local ImpactFX = require(script.Parent.ImpactFX)
local CastPose = require(script.Parent.CastPose)
local Pack = require(script.Parent.PackAssembly)
local Particles = require(script.Parent.CrimsonParticles)
local Meshes = require(script.Parent.VfxMeshes)
local CombatCues = require(RS.Shared.Audio.CombatCues)

local VFX = {}
local T = Plan.Tuning
local L = Particles.Library
local rot = CastPose.rot

local CRIMSON = Color3.fromRGB(255, 24, 16)
local FIRE = Color3.fromRGB(255, 72, 36)
local HOT = Color3.fromRGB(255, 165, 140)
local WHITE_HOT = Color3.fromRGB(255, 232, 222)
local DEEP = Color3.fromRGB(120, 0, 6)
local CHAR = Color3.fromRGB(20, 0, 2)
local EMBER = Color3.fromRGB(255, 120, 40)
local PALE = Color3.fromRGB(240, 236, 236)
local UP = Vector3.yAxis

local WAVE = Meshes.Shape.CrimsonWave
local ARC = Meshes.Shape.CrimsonSwingArc
-- Where the ground cuts a wave, below its arc's centre, in mesh units: the
-- bottom tip stays buried and the visible wave stands WAVE_TALL tall.
local WAVE_GROUND = 0.27
local WAVE_TALL = 0.55 + WAVE_GROUND

-- The copies of the wave mesh in one crescent: { name, material, colour,
-- opacity, size (multiplier on the mesh's proportions, X Y Z) }. The ink
-- copy sits just outside the body and only shows as the body burns down.
-- The core is a narrow copy: a hot streak down the middle of the hollow.
-- The halo is a larger, faint copy: the soft glow round the body.
local LAYERS = {
	{ "Core", Enum.Material.Neon, HOT, 0.65, Vector3.new(0.98, 0.95, 0.22) },
	{ "Body", Enum.Material.Neon, FIRE, 0.62, Vector3.one },
	{ "Ink", Enum.Material.SmoothPlastic, CHAR, 0, Vector3.new(1.03, 1.02, 1.04) },
	{ "Halo", Enum.Material.Neon, Color3.fromRGB(255, 90, 50), 0.22, Vector3.new(1.12, 1.07, 1.14) },
}

-- Scale of a wave over its life: punched past full size as it breaks out,
-- shrinking apart from its neighbours while it stands, smaller still as it
-- wanes.
local PEAK, HELD, GONE = 1.16, 0.78, 0.5
-- The reference's crescents are narrower front to back than the mesh.
local SQUASH = Vector3.new(0.75, 1, 1)
local PUNCH = 0.09

-- See CastPose's header for the joint directions.
local POSE = {
	-- Blade overhead in the right hand, leaning back into it.
	raise = {
		Waist = rot(10, 0, 0), Neck = rot(8, 0, 0),
		RightShoulder = rot(168, 0, 8), RightElbow = rot(25),
		LeftShoulder = rot(25, 0, -25), LeftElbow = rot(30),
	},
	-- Driven straight down and through, folded over the cut.
	cut = {
		Waist = rot(-24, 0, 0), Neck = rot(-6, 0, 0),
		RightShoulder = rot(38, 0, 4), RightElbow = rot(4),
		LeftShoulder = rot(-12, 0, -30), LeftElbow = rot(15),
		RightHip = rot(-14), RightKnee = rot(-10), LeftHip = rot(28), LeftKnee = rot(-26),
	},
}
local KEYS = {
	{ at = 0, w = 0, pose = POSE.raise },
	{ at = T.WindUp * 0.7, w = 1, pose = POSE.raise },
	{ at = T.WindUp - 0.02, w = 1, pose = POSE.raise },
	{ at = T.WindUp + 0.07, w = 1, pose = POSE.cut },
	{ at = T.WindUp + 0.75, w = 1, pose = POSE.cut },
	{ at = T.WindUp + 1.1, w = 0, pose = POSE.cut },
}

local live = 0
local preloaded = false

function VFX.preload()
	Meshes.preload("CrimsonWave", "CrimsonSwingArc")
	if preloaded then
		return
	end
	preloaded = true
	Kit.preload(Kit.textures(L), {})
end

function VFX.duration()
	return Plan.duration()
end

local function emitter(kind, parent, props)
	return Kit.emitter(L, kind, parent, props)
end

local function scaled(sequence, factor)
	local points = {}
	for _, key in ipairs(sequence.Keypoints) do
		table.insert(points, NumberSequenceKeypoint.new(key.Time, key.Value * factor, key.Envelope * factor))
	end
	return NumberSequence.new(points)
end

local function backOut(t)
	t = math.clamp(t, 0, 1) - 1
	return 1 + t * t * (2.6 * t + 1.6)
end

-- One wave: its mesh layers and particles, ready to break out.
local function crescent(folder, foot, forward, height, index, waneAt)
	local frame = CFrame.lookAt(foot, foot + forward)
	local host = Kit.host(folder, "Crescent" .. index, frame + UP * height * 0.5, Vector3.new(height * 0.6, height * 0.8, height * 0.5))
	local self = { foot = foot, forward = forward, height = height, layers = {}, streams = {} }
	local unit = height / WAVE_TALL
	-- Mesh +X along the swing, a slight random tilt so the row is not a
	-- stamp of one shape.
	local rng = Random.new(index * 7919)
	local tilt = CFrame.Angles(math.rad(rng:NextNumber(-7, 7)), math.rad(rng:NextNumber(-6, 6)), math.rad(rng:NextNumber(-4, 6)))
	local stand = CFrame.fromMatrix(foot, forward, UP) * tilt
	local born = Plan.eruptAt(index)

	for _, spec in ipairs(LAYERS) do
		local part = Meshes.get("CrimsonWave", spec[2])
		if part then
			part.Name = spec[1]
			part.Color = spec[3]
			part.Parent = folder
			table.insert(self.layers, { part = part, spec = spec })
		end
	end

	-- Places every layer for the cast's time `t`.
	function self.pose(t)
		local age = t - born
		if age < 0 then
			for _, layer in ipairs(self.layers) do
				layer.part.Transparency = 1
			end
			return
		end
		local held = Kit.smooth((t - born - PUNCH) / (waneAt - born - PUNCH))
		local wane = Kit.smooth((t - waneAt) / T.Wane)
		local grow = if age < PUNCH then backOut(age / PUNCH) * PEAK else PEAK + (HELD - PEAK) * held
		local scale = (grow + (GONE - HELD) * wane) * unit
		-- Burns from fire to blood to char as it stands and wanes.
		local burn = math.clamp(held * 0.35 + wane, 0, 1)
		local sink = height * 0.35 * wane * wane
		local drift = forward * (1.5 * held + 1 * wane)
		local base = stand + drift - UP * sink
		for _, layer in ipairs(self.layers) do
			local spec, part = layer.spec, layer.part
			part.Size = WAVE.size * SQUASH * spec[5] * scale
			-- The arc's centre sits WAVE_GROUND * scale above the ground.
			part.CFrame = base * CFrame.new(WAVE.centre.X * SQUASH.X * scale, (WAVE.centre.Y + WAVE_GROUND) * scale, 0)
			local opacity = spec[4]
			local name = spec[1]
			if name == "Core" then
				opacity *= math.clamp(1 - held * 0.6 - wane, 0, 1)
				part.Color = HOT:Lerp(FIRE, held)
			elseif name == "Body" then
				opacity *= 1 - wane ^ 1.4
				part.Color = FIRE:Lerp(CRIMSON, math.min(burn * 2, 1)):Lerp(DEEP, math.clamp(burn * 1.4 - 0.4, 0, 1))
			elseif name == "Ink" then
				-- The black edge shows only once the fire has burnt down.
				opacity = math.clamp((burn - 0.35) * 1.2, 0, 0.5) * (1 - wane ^ 2)
			else
				opacity *= math.clamp(1 - burn * 1.2, 0, 1)
			end
			part.Transparency = 1 - opacity
		end
	end
	self.pose(0)

	local s = height / 14
	local bolt = Kit.colors(WHITE_HOT, Color3.fromRGB(255, 70, 50))
	self.lightning = emitter("Lightning", host, { Color = bolt, Brightness = 2, Size = scaled(L.Lightning.Size, s * 0.6) })
	self.surge = emitter("Surge", host, { Color = bolt, Brightness = 2, Size = scaled(L.Surge.Size, s * 0.7) })
	self.ink = emitter("Ink", host, { Size = scaled(L.Ink.Size, s * 1.1) })
	self.inkB = emitter("InkB", host, { Size = scaled(L.InkB.Size, s * 1.1) })
	self.shard = emitter("Shard", host, { EmissionDirection = Enum.NormalId.Top, SpreadAngle = Vector2.new(80, 80), Size = scaled(L.Shard.Size, s) })
	self.ember = emitter("Ember", host, {
		Color = Kit.colors(Color3.fromRGB(255, 200, 120), EMBER), EmissionDirection = Enum.NormalId.Top,
		Size = scaled(L.Ember.Size, 0.5), Speed = NumberRange.new(10, 28),
	})
	self.smoke = emitter("Smoke", host, { EmissionDirection = Enum.NormalId.Top })
	self.streams = {
		{ self.lightning, 5 }, { self.surge, 3 }, { self.ink, 6 }, { self.inkB, 4 }, { self.shard, 5 }, { self.ember, 24 },
	}

	-- The red glow round the wave, so it lights what is behind it.
	local heart = Kit.attachment(host, CFrame.new(foot + UP * height * 0.45 + forward * height * 0.1))
	self.fill = emitter("Glow", heart, {
		Color = Kit.colors(Color3.fromRGB(255, 20, 8)), LockedToPart = true, Brightness = 1.4,
		Lifetime = NumberRange.new(waneAt - born + T.Wane * 0.6),
		Size = Kit.curve({ 0, height * 0.3 }, { 0.06, height * 0.75 }, { 0.6, height * 0.5 }, { 1, height * 0.3 }),
		Transparency = Kit.curve({ 0, 0.4 }, { 0.6, 0.6 }, { 1, 1 }),
	})

	-- Big white bolts leaping off the top, edged red.
	local crown = Kit.host(folder, "Crown" .. index, frame + UP * height * 1.05, Vector3.new(height * 0.5, height * 0.2, height * 0.3))
	self.leap = emitter("Lightning", crown, {
		Color = Kit.colors(WHITE_HOT, Color3.fromRGB(255, 60, 44)), Brightness = 2.5, Size = Kit.ns(height * 0.38),
		Rotation = NumberRange.new(-20, 20), Lifetime = NumberRange.new(0.07, 0.14),
	})

	-- The ground where it breaks out: a red glow, later the burn.
	local ground = Kit.attachment(host, CFrame.new(foot + UP * 0.25))
	self.glow = emitter("Glow", ground, {
		Color = Kit.colors(Color3.fromRGB(230, 12, 6)), Size = Kit.ns(height * 0.7), EmissionDirection = Enum.NormalId.Top,
		Orientation = Enum.ParticleOrientation.VelocityPerpendicular, Transparency = Kit.curve({ 0, 0.5 }, { 0.8, 0.8 }, { 1, 1 }),
		Lifetime = NumberRange.new(waneAt - born + T.Wane * 0.7),
	})
	local burn = Kit.attachment(host, CFrame.new(foot + UP * 0.12))
	self.scorch = emitter("Scorch", burn, {
		Size = Kit.ns(height * 0.3), Lifetime = NumberRange.new(T.Scorch + T.Wane + T.Hold),
		Transparency = Kit.curve({ 0, 0.45 }, { 0.6, 0.55 }, { 1, 1 }),
	})

	function self.stream(on)
		for _, pair in ipairs(self.streams) do
			pair[1].Rate = if on then pair[2] else 0
			pair[1].Enabled = on
		end
		self.leap.Rate = if on then 3 else 0
		self.leap.Enabled = on
	end

	function self.erupt()
		self.lightning:Emit(2)
		self.surge:Emit(2)
		self.ink:Emit(3)
		self.inkB:Emit(2)
		self.shard:Emit(8)
		self.ember:Emit(24)
		self.leap:Emit(2)
		self.glow:Emit(1)
		self.fill:Emit(1)
		self.scorch:Emit(1)
	end

	function self.sink()
		self.stream(false)
		self.smoke.Rate = 9
		self.smoke.Enabled = true
		self.ink:Emit(4)
		self.ember:Emit(10)
	end

	function self.crackle()
		self.lightning:Emit(1)
		self.surge:Emit(1)
		self.leap:Emit(1)
		self.ink:Emit(3)
	end

	return self
end

-- The blade's own slash: a crescent that curls down through the swing at
-- the caster and burns off.
local function swingArc(folder, feet, forward)
	local parts = {}
	local specs = {
		{ Enum.Material.Neon, WHITE_HOT, Vector3.new(0.6, 0.96, 0.6), 0.95 },
		{ Enum.Material.Neon, FIRE, Vector3.one, 0.85 },
	}
	for _, spec in ipairs(specs) do
		local part = Meshes.get("CrimsonSwingArc", spec[1])
		if part then
			part.Name = "SwingArc"
			part.Color = spec[2]
			part.Parent = folder
			table.insert(parts, { part = part, size = spec[3], opacity = spec[4] })
		end
	end
	local pivot = CFrame.fromMatrix(feet + UP * 3.5 + forward * 1.5, forward, UP)
	-- `t` 0..1 across the slash.
	return function(t)
		local sweep = math.rad(40 - 110 * Kit.smooth(math.min(t * 1.8, 1)))
		local k = 10 + 4 * t
		local fade = if t < 0.04 then t / 0.04 else 1 - Kit.smooth((t - 0.3) / 0.7)
		for _, layer in ipairs(parts) do
			layer.part.Size = ARC.size * layer.size * k * Vector3.new(1, 1, 1 - 0.5 * t)
			layer.part.CFrame = pivot * CFrame.Angles(0, 0, sweep) * CFrame.new(k * 0.2, 0, 0)
			layer.part.Transparency = if t >= 1 then 1 else 1 - math.clamp(fade, 0, 1) * layer.opacity
		end
	end
end

--[[
	The speed lines: long thin beams from the caster's feet out through the
	row, fanned a little, red-hot then burnt black. Returns a function of
	the cast's time.
]]
local function speedLines(folder, feet, forward, points, from)
	local host = Kit.host(folder, "SpeedLines", CFrame.new(feet))
	local rng = Random.new(#points * 31 + 7)
	local far = (points[#points] or feet + forward * 30) + forward * 10
	local length = (far - feet).Magnitude
	local side = forward:Cross(UP)
	local lines = {}
	for i = 1, 7 do
		local spread = (i - 4) / 3
		local a0 = Kit.attachment(host, CFrame.new(feet + UP * rng:NextNumber(0.3, 1.6)))
		local tip = feet + forward * length * rng:NextNumber(0.75, 1) + side * spread * rng:NextNumber(4, 9)
			+ UP * rng:NextNumber(0.5, 4)
		local a1 = Kit.attachment(host, CFrame.new(tip))
		local beam = Kit.beam(host, a0, a1, {
			Texture = "", Segments = 1, FaceCamera = true, LightEmission = 1, Brightness = 2,
			Width0 = rng:NextNumber(0.12, 0.3), Width1 = rng:NextNumber(0.25, 0.5),
			Color = Kit.colors(CRIMSON), Transparency = Kit.ns(1), Enabled = false,
		})
		lines[i] = { beam = beam, delay = rng:NextNumber(0, 0.06), step = -1 }
	end
	return function(t)
		for _, line in ipairs(lines) do
			local age = t - from - line.delay
			if age < 0 then
				Kit.opacity(line.beam, 0)
			else
				local burnt = Kit.smooth((age - 0.12) / 0.35)
				Kit.opacity(line.beam, 1 - Kit.smooth((age - 0.45) / 0.35))
				local step = math.floor(burnt * 10)
				if step ~= line.step then
					line.step = step
					line.beam.Color = ColorSequence.new(CRIMSON:Lerp(CHAR, burnt))
					line.beam.LightEmission = 1 - burnt
				end
			end
		end
	end
end

-- The caster's own client faces the swing and holds still through it.
local function face(scope, character, forward)
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local root = character:FindFirstChild("HumanoidRootPart")
	if not (humanoid and root) then
		return
	end
	root.CFrame = CFrame.lookAt(root.Position, root.Position + forward)
	local autoRotate = humanoid.AutoRotate
	humanoid.AutoRotate = false
	local restored = false
	local function restore()
		if not restored then
			restored = true
			if humanoid.Parent then
				humanoid.AutoRotate = autoRotate
			end
		end
	end
	scope:add(restore)
	scope:delay(T.WindUp + 0.45, restore)
end

function VFX.play(payload, scope)
	if typeof(payload.origin) ~= "CFrame" or typeof(payload.forward) ~= "Vector3" or type(payload.points) ~= "table"
		or type(payload.startedAt) ~= "number" then
		return false
	end
	for _, point in ipairs(payload.points) do
		if typeof(point) ~= "Vector3" then
			return false
		end
	end
	local total = Plan.duration()
	if workspace:GetServerTimeNow() - payload.startedAt >= total or live >= 3 then
		return false
	end
	live += 1
	scope:add(function()
		live -= 1
	end)
	VFX.preload()

	local forward = payload.forward.Unit
	local folder = scope:add(Instance.new("Folder"))
	folder.Name = "CrimsonRend"
	folder.Parent = workspace
	Pack.endWithCaster(scope, payload.caster)
	CombatCues.cast(payload, scope)

	local character = payload.caster and payload.caster.Character
	local function elapsed()
		return workspace:GetServerTimeNow() - payload.startedAt
	end
	if character then
		CastPose.play(scope, character, KEYS, elapsed)
		if payload.caster == Players.LocalPlayer and elapsed() < T.WindUp then
			face(scope, character, forward)
		end
	end

	local feet = (payload.points[1] or payload.origin.Position) - forward * T.First
	local waneAt = Plan.waneAt()
	local crescents = {}
	for i, point in ipairs(payload.points) do
		crescents[i] = crescent(folder, point, forward, T.Heights[i] or T.Heights[#T.Heights], i, waneAt)
	end
	local slash = swingArc(folder, feet, forward)
	local lines = speedLines(folder, feet, forward, payload.points, T.WindUp + 0.02)

	-- The swing's own layers, at the caster.
	local swingFrame = CFrame.lookAt(feet, feet + forward)
	local base = Kit.host(folder, "Swing", swingFrame)
	local floor = Kit.attachment(base, swingFrame + UP * 0.2)
	local ringPale = emitter("Ring", floor, {
		Color = Kit.colors(PALE), Size = Kit.curve({ 0, 2 }, { 1, 16 }), Transparency = Kit.curve({ 0, 0.2 }, { 1, 1 }),
		Lifetime = NumberRange.new(0.5),
	})
	local ringWide = emitter("Ring", floor, {
		Color = Kit.colors(PALE), Size = Kit.curve({ 0, 4 }, { 1, 26 }), Transparency = Kit.curve({ 0, 0.4 }, { 1, 1 }),
		Lifetime = NumberRange.new(0.7),
	})
	local ringRed = emitter("Ring", floor, {
		Color = Kit.colors(CRIMSON), LightEmission = 1, Size = Kit.curve({ 0, 1.5 }, { 1, 11 }), Lifetime = NumberRange.new(0.32),
	})
	local chest = Kit.attachment(base, swingFrame + UP * 3)
	local streaks = emitter("Streak", chest, {
		Color = Kit.colors(HOT, CRIMSON), EmissionDirection = Enum.NormalId.Front, SpreadAngle = Vector2.new(4, 9),
	})
	-- The red aura round the caster through the wind-up.
	local aura = emitter("Glow", Kit.attachment(base, swingFrame + UP * 2.5), {
		Color = Kit.colors(Color3.fromRGB(255, 30, 16)), LockedToPart = true, Size = Kit.curve({ 0, 3 }, { 1, 6 }),
		Lifetime = NumberRange.new(0.25), Transparency = Kit.curve({ 0, 0.5 }, { 1, 1 }),
	})
	local auraSparks = emitter("Ember", Kit.attachment(base, swingFrame + UP * 2.5), {
		Color = Kit.colors(Color3.fromRGB(255, 200, 150), EMBER), Size = scaled(L.Ember.Size, 0.4), Speed = NumberRange.new(4, 9),
		SpreadAngle = Vector2.new(180, 180),
	})

	-- The glint: at the right hand, wherever it is when the blade tops out.
	local function glint()
		local hand = character and (character:FindFirstChild("RightHand") or character:FindFirstChild("Right Arm"))
		local at = if hand then hand.Position else feet + UP * 6
		local spot = Kit.host(folder, "Glint", CFrame.new(at))
		local star = emitter("Star", spot, { Color = Kit.colors(Color3.fromRGB(255, 70, 60)) })
		local shine = emitter("Glow", spot, { Color = Kit.colors(CRIMSON), Size = Kit.curve({ 0, 3 }, { 1, 7 }), Lifetime = NumberRange.new(0.25) })
		local spark = emitter("Surge", spot, { Color = Kit.colors(HOT, CRIMSON), Size = Kit.ns(2.5) })
		star:Emit(1)
		shine:Emit(1)
		spark:Emit(2)
	end

	local slashFrom, slashFor = T.WindUp - 0.04, 0.4
	local timeline = Kit.drive(scope, payload.startedAt, total, function(t)
		slash(math.clamp((t - slashFrom) / slashFor, 0, 1))
		lines(t)
		for _, c in ipairs(crescents) do
			c.pose(t)
		end
	end, { folder })

	timeline.at(0, function()
		aura.Rate = 12
		aura.Enabled = true
		auraSparks.Rate = 30
		auraSparks.Enabled = true
	end)
	timeline.at(T.WindUp * 0.45, glint)
	timeline.at(T.WindUp, function()
		aura.Enabled, auraSparks.Enabled = false, false
		ringPale:Emit(1)
		ringWide:Emit(1)
		ringRed:Emit(1)
		streaks:Emit(16)
		ImpactFX.shake(feet, 0.9, 0.3, 90)
		CombatCues.packet({ ability = payload.ability, event = "strike", position = feet, startedAt = workspace:GetServerTimeNow() })
	end)
	timeline.at(waneAt, function()
		for _, c in ipairs(crescents) do
			c.sink()
		end
	end)
	timeline.at(waneAt + T.Wane * 0.8, function()
		for _, c in ipairs(crescents) do
			c.smoke.Enabled = false
		end
	end)
	for i, c in ipairs(crescents) do
		timeline.at(Plan.eruptAt(i), function()
			c.erupt()
			c.stream(true)
			if i == #crescents then
				ImpactFX.shake(c.foot, 0.5, 0.25, 90)
			end
		end)
		for _, after in ipairs(T.Crackles) do
			timeline.at(T.WindUp + after, c.crackle)
		end
	end
	return true
end

return VFX
