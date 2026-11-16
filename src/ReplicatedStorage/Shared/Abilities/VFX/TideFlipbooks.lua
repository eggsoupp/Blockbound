--[[
	Water flipbooks shared by the Tide aspect (Water Blade, Deluge,
	Tidecaller), 2026-11-16. Every texture comes from
	ReplicatedStorage["assets(VFX for use)"]["VFX :D"] (its preview name is
	above it); those previews carry no authored settings, so the timings and
	sizes here are this library's own. Code-backed like the other
	<Ability>Particles tables, so a Rojo install does not depend on the
	demo packs. The VFX modules colour, size and time each layer.

	A OneShot flipbook plays its frames once over the particle's Lifetime;
	a Loop flipbook cycles at FlipbookFramerate.
]]
local function seq(...)
	local points = {}
	for _, p in ipairs({ ... }) do
		table.insert(points, NumberSequenceKeypoint.new(p[1], p[2], p[3] or 0))
	end
	return NumberSequence.new(points)
end
local white = ColorSequence.new(Color3.new(1, 1, 1))

local Flipbooks = {}

Flipbooks.Library = {
	-- "bubble": a wobbling soap bubble, sixteen frames that loop.
	Bubble = {
		Texture = "rbxassetid://16924362907",
		FlipbookLayout = Enum.ParticleFlipbookLayout.Grid4x4,
		FlipbookMode = Enum.ParticleFlipbookMode.Loop,
		FlipbookFramerate = NumberRange.new(10, 14),
		FlipbookStartRandom = true,
		Color = white,
		Size = seq({ 0, 0 }, { 0.12, 1 }, { 0.85, 1.05 }, { 1, 1.3 }),
		Transparency = seq({ 0, 1 }, { 0.12, 0.15 }, { 0.8, 0.25 }, { 1, 1 }),
		Lifetime = NumberRange.new(1.6, 2.4),
		Speed = NumberRange.new(2, 5),
		SpreadAngle = Vector2.new(50, 50),
		Acceleration = Vector3.new(0, 1.5, 0),
		Drag = 1,
		Rotation = NumberRange.new(-180, 180),
		RotSpeed = NumberRange.new(-30, 30),
		LightEmission = 0.55,
		LightInfluence = 0,
		Brightness = 1.3,
		ZOffset = 0.5,
		Orientation = Enum.ParticleOrientation.FacingCamera,
	},
	-- "Day 12 - Bubbles" (Model/Model/Model): one glossy bubble on black,
	-- drawn additively so the black drops out.
	Gloss = {
		Texture = "rbxassetid://1084987256",
		Color = white,
		Size = seq({ 0, 0 }, { 0.1, 1 }, { 0.9, 1 }, { 1, 1.2 }),
		Transparency = seq({ 0, 1 }, { 0.1, 0.1 }, { 0.75, 0.2 }, { 1, 1 }),
		Lifetime = NumberRange.new(1.4, 2.2),
		Speed = NumberRange.new(2, 4),
		SpreadAngle = Vector2.new(60, 60),
		Acceleration = Vector3.new(0, 2, 0),
		Drag = 1,
		LightEmission = 1,
		LightInfluence = 0,
		Brightness = 1.6,
		ZOffset = 0.6,
		Orientation = Enum.ParticleOrientation.FacingCamera,
	},
	-- "smokewater": a crescent of water curling through a slash.
	WaterArc = {
		Texture = "rbxassetid://16924704235",
		FlipbookLayout = Enum.ParticleFlipbookLayout.Grid4x4,
		FlipbookMode = Enum.ParticleFlipbookMode.OneShot,
		Color = white,
		Size = seq({ 0, 6 }, { 1, 7.5 }),
		Transparency = seq({ 0, 0 }, { 0.7, 0.1 }, { 1, 1 }),
		Lifetime = NumberRange.new(0.38, 0.5),
		Speed = NumberRange.new(0),
		Rotation = NumberRange.new(-180, 180),
		LightEmission = 0.35,
		LightInfluence = 0,
		Brightness = 1.5,
		ZOffset = 1,
		Orientation = Enum.ParticleOrientation.FacingCamera,
	},
	-- "Splash": a column of water shooting up and falling back.
	Geyser = {
		Texture = "rbxassetid://14816608240",
		FlipbookLayout = Enum.ParticleFlipbookLayout.Grid4x4,
		FlipbookMode = Enum.ParticleFlipbookMode.OneShot,
		Color = white,
		Size = seq({ 0, 12 }, { 1, 13 }),
		Transparency = seq({ 0, 0 }, { 0.8, 0.1 }, { 1, 1 }),
		Lifetime = NumberRange.new(0.7, 0.8),
		Speed = NumberRange.new(0),
		Rotation = NumberRange.new(-6, 6),
		LightEmission = 0.25,
		LightInfluence = 0,
		Brightness = 1.4,
		ZOffset = 0.8,
		Orientation = Enum.ParticleOrientation.FacingCamera,
	},
	-- "splash 1": a toon splat flung out of the water.
	Splat = {
		Texture = "rbxassetid://11794599322",
		FlipbookLayout = Enum.ParticleFlipbookLayout.Grid4x4,
		FlipbookMode = Enum.ParticleFlipbookMode.OneShot,
		Color = white,
		Size = seq({ 0, 3 }, { 1, 5 }),
		Transparency = seq({ 0, 0 }, { 0.8, 0.1 }, { 1, 1 }),
		Lifetime = NumberRange.new(0.45, 0.6),
		Speed = NumberRange.new(16, 26),
		SpreadAngle = Vector2.new(60, 60),
		Acceleration = Vector3.new(0, -40, 0),
		Drag = 2,
		Rotation = NumberRange.new(-180, 180),
		LightEmission = 0.25,
		LightInfluence = 0,
		Brightness = 1.4,
		ZOffset = 0.7,
		Orientation = Enum.ParticleOrientation.FacingCamera,
	},
	-- "WaterFB1": a soft burst of spray.
	Burst = {
		Texture = "rbxassetid://84551112950263",
		FlipbookLayout = Enum.ParticleFlipbookLayout.Grid4x4,
		FlipbookMode = Enum.ParticleFlipbookMode.OneShot,
		Color = white,
		Size = seq({ 0, 6 }, { 1, 9 }),
		Transparency = seq({ 0, 0 }, { 0.75, 0.15 }, { 1, 1 }),
		Lifetime = NumberRange.new(0.5, 0.6),
		Speed = NumberRange.new(2, 4),
		SpreadAngle = Vector2.new(40, 40),
		Rotation = NumberRange.new(-25, 25),
		LightEmission = 0.3,
		LightInfluence = 0,
		Brightness = 1.4,
		ZOffset = 0.9,
		Orientation = Enum.ParticleOrientation.FacingCamera,
	},
	-- "Water_ripple": a ring of water running out across the ground.
	-- Lies flat: emitted straight up and drawn across its velocity.
	Ripple = {
		Texture = "rbxassetid://15011478368",
		FlipbookLayout = Enum.ParticleFlipbookLayout.Grid4x4,
		FlipbookMode = Enum.ParticleFlipbookMode.OneShot,
		Color = white,
		Size = seq({ 0, 4 }, { 1, 16 }),
		Transparency = seq({ 0, 0.1 }, { 0.7, 0.3 }, { 1, 1 }),
		Lifetime = NumberRange.new(0.6, 0.7),
		Speed = NumberRange.new(0.01),
		EmissionDirection = Enum.NormalId.Top,
		Rotation = NumberRange.new(-180, 180),
		LightEmission = 0.4,
		LightInfluence = 0,
		Brightness = 1.4,
		ZOffset = 0.2,
		Orientation = Enum.ParticleOrientation.VelocityPerpendicular,
	},
	-- Anime/Splash-01: a splash ring seen from above, flat on the ground.
	FoamRing = {
		Texture = "rbxassetid://17063077953",
		FlipbookLayout = Enum.ParticleFlipbookLayout.Grid4x4,
		FlipbookMode = Enum.ParticleFlipbookMode.OneShot,
		Color = white,
		Size = seq({ 0, 6 }, { 1, 20 }),
		Transparency = seq({ 0, 0 }, { 0.75, 0.2 }, { 1, 1 }),
		Lifetime = NumberRange.new(0.55, 0.65),
		Speed = NumberRange.new(0.01),
		EmissionDirection = Enum.NormalId.Top,
		Rotation = NumberRange.new(-180, 180),
		LightEmission = 0.6,
		LightInfluence = 0,
		Brightness = 1.5,
		ZOffset = 0.3,
		Orientation = Enum.ParticleOrientation.VelocityPerpendicular,
	},
	-- "spark": four-point glints.
	Sparkle = {
		Texture = "rbxassetid://120067432715909",
		FlipbookLayout = Enum.ParticleFlipbookLayout.Grid2x2,
		FlipbookMode = Enum.ParticleFlipbookMode.OneShot,
		Color = white,
		Size = seq({ 0, 1.5 }, { 0.4, 2.6 }, { 1, 0.4 }),
		Transparency = seq({ 0, 0 }, { 0.7, 0 }, { 1, 1 }),
		Lifetime = NumberRange.new(0.3, 0.45),
		Speed = NumberRange.new(4, 10),
		SpreadAngle = Vector2.new(180, 180),
		Drag = 4,
		Rotation = NumberRange.new(-30, 30),
		LightEmission = 1,
		LightInfluence = 0,
		Brightness = 3,
		ZOffset = 1.2,
		Orientation = Enum.ParticleOrientation.FacingCamera,
	},
	-- "Drops_01": falling drops.
	Drop = {
		Texture = "rbxassetid://82581730437358",
		FlipbookLayout = Enum.ParticleFlipbookLayout.Grid2x2,
		FlipbookMode = Enum.ParticleFlipbookMode.Random,
		Color = white,
		Size = seq({ 0, 0.9 }, { 1, 0.5 }),
		Transparency = seq({ 0, 0 }, { 0.8, 0.1 }, { 1, 1 }),
		Lifetime = NumberRange.new(0.6, 1),
		Speed = NumberRange.new(25, 45),
		SpreadAngle = Vector2.new(70, 70),
		Acceleration = Vector3.new(0, -70, 0),
		Drag = 0.6,
		Rotation = NumberRange.new(-180, 180),
		LightEmission = 0.4,
		LightInfluence = 0,
		Brightness = 1.5,
		ZOffset = 0.8,
		Orientation = Enum.ParticleOrientation.FacingCamera,
	},
}

return Flipbooks
