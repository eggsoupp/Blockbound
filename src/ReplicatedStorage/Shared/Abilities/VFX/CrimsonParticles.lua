--[[
	Layers for Crimson Rend and Dread Dominion (the two Chaos abilities made
	from the user's Shanks references, 2026-11-13). Every texture is an
	authored SoulShroud Ultimate VFX Pack V1.9 texture; its source emitter is
	named above it. Code-backed like the other <Ability>Particles tables, so
	a Rojo install does not depend on the demo pack. The VFX modules colour,
	size and time each layer; these are the shared starting points.

	Beam textures (CrimsonParticles.Beams) are drawn as beams: the image's
	top lands on Attachment0 and its width runs across the beam.
]]
local function seq(...)
	local points = {}
	for _, p in ipairs({ ... }) do
		table.insert(points, NumberSequenceKeypoint.new(p[1], p[2], p[3] or 0))
	end
	return NumberSequence.new(points)
end
local white = ColorSequence.new(Color3.new(1, 1, 1))

local Particles = {}

Particles.Beams = {
	-- SoulShroud Alternate Effects Pack / SS_AVFX #1 (Beam): a soft column,
	-- the red halo round each lightning lash.
	Halo = "rbxassetid://138696843794151",
}

Particles.Library = {
	-- Weather VFX / Stylized Thunder / Lightning: a white forked bolt.
	Lightning = {
		Texture = "rbxassetid://139545976449735",
		Color = white,
		Size = seq({ 0, 4 }, { 1, 5 }),
		Transparency = seq({ 0, 0 }, { 0.7, 0.2 }, { 1, 1 }),
		Lifetime = NumberRange.new(0.06, 0.14),
		Speed = NumberRange.new(0),
		Rotation = NumberRange.new(-180, 180),
		LightEmission = 1,
		LightInfluence = 0,
		Brightness = 4,
		ZOffset = 1,
		Orientation = Enum.ParticleOrientation.FacingCamera,
	},
	-- Weather VFX / Weather II / Lightning Surge: a tangle of small arcs.
	Surge = {
		Texture = "rbxassetid://135287534795115",
		Color = white,
		Size = seq({ 0, 3 }, { 1, 4 }),
		Transparency = seq({ 0, 0 }, { 0.6, 0.15 }, { 1, 1 }),
		Lifetime = NumberRange.new(0.05, 0.12),
		Speed = NumberRange.new(0),
		Rotation = NumberRange.new(-180, 180),
		LightEmission = 1,
		LightInfluence = 0,
		Brightness = 4,
		ZOffset = 1,
		Orientation = Enum.ParticleOrientation.FacingCamera,
	},
	-- Weather VFX / Stylized Thunder / Lightning: the dark-edged bolts,
	-- drawn black as the ink that whips round the crescents.
	Ink = {
		Texture = "rbxassetid://77602851801307",
		Color = ColorSequence.new(Color3.new(0, 0, 0)),
		Size = seq({ 0, 5 }, { 1, 7 }),
		Transparency = seq({ 0, 0.05 }, { 0.6, 0.25 }, { 1, 1 }),
		Lifetime = NumberRange.new(0.12, 0.26),
		Speed = NumberRange.new(0),
		Rotation = NumberRange.new(-180, 180),
		LightEmission = 0,
		LightInfluence = 0,
		Brightness = 1,
		ZOffset = 0.5,
		Orientation = Enum.ParticleOrientation.FacingCamera,
	},
	InkB = {
		Texture = "rbxassetid://139187164230986",
		Color = ColorSequence.new(Color3.new(0, 0, 0)),
		Size = seq({ 0, 5 }, { 1, 7 }),
		Transparency = seq({ 0, 0.05 }, { 0.6, 0.25 }, { 1, 1 }),
		Lifetime = NumberRange.new(0.12, 0.26),
		Speed = NumberRange.new(0),
		Rotation = NumberRange.new(-180, 180),
		LightEmission = 0,
		LightInfluence = 0,
		Brightness = 1,
		ZOffset = 0.5,
		Orientation = Enum.ParticleOrientation.FacingCamera,
	},
	-- SoulShroud Alternate Effects Pack / SS_AVFX #2: a spiky flame shard,
	-- drawn black as flicks of ink flung off the crescents and the dome.
	Shard = {
		Texture = "rbxassetid://79669381703104",
		Color = ColorSequence.new(Color3.new(0, 0, 0)),
		Size = seq({ 0, 1.6 }, { 1, 0.4 }),
		Transparency = seq({ 0, 0 }, { 0.7, 0.2 }, { 1, 1 }),
		Lifetime = NumberRange.new(0.25, 0.5),
		Speed = NumberRange.new(10, 22),
		Drag = 3,
		Rotation = NumberRange.new(0),
		LightEmission = 0,
		LightInfluence = 0,
		Brightness = 1,
		Orientation = Enum.ParticleOrientation.VelocityParallel,
	},
	-- SoulShroud Alternate Effects Pack / SS_AVFX #1: a soft white glow.
	Ember = {
		Texture = "rbxassetid://91037278071871",
		Color = white,
		Size = seq({ 0, 0.45 }, { 1, 0 }),
		Transparency = seq({ 0, 0 }, { 1, 0.3 }),
		Lifetime = NumberRange.new(0.5, 1.1),
		Speed = NumberRange.new(8, 22),
		Acceleration = Vector3.new(0, -14, 0),
		Drag = 2,
		SpreadAngle = Vector2.new(70, 70),
		LightEmission = 1,
		LightInfluence = 0,
		Brightness = 3,
		Orientation = Enum.ParticleOrientation.FacingCamera,
	},
	-- SoulShroud Alternate Effects Pack / SS_AVFX #1: the soft round glow,
	-- laid flat under the crescents and filling the dome.
	Glow = {
		Texture = "rbxassetid://85515362580614",
		Color = white,
		Size = seq({ 0, 10 }, { 1, 10 }),
		Transparency = seq({ 0, 0.4 }, { 1, 1 }),
		Lifetime = NumberRange.new(0.6),
		Speed = NumberRange.new(0.01),
		LightEmission = 1,
		LightInfluence = 0,
		Brightness = 2,
		Orientation = Enum.ParticleOrientation.FacingCamera,
	},
	-- SoulShroud Alternate Effects Pack / SS_AVFX #1: a thin white ring, the
	-- shockwave at the caster's feet.
	Ring = {
		Texture = "rbxassetid://75132140222535",
		Color = white,
		Size = seq({ 0, 3 }, { 1, 26 }),
		Transparency = seq({ 0, 0.15 }, { 1, 1 }),
		Lifetime = NumberRange.new(0.4),
		Speed = NumberRange.new(0.01),
		EmissionDirection = Enum.NormalId.Top,
		LightEmission = 0.6,
		LightInfluence = 0,
		Brightness = 2,
		Orientation = Enum.ParticleOrientation.VelocityPerpendicular,
	},
	-- SoulShroud Alternate Effects Pack / SS_AVFX #2: a thin lens streak,
	-- stretched along its flight as the speed lines of the swing.
	Streak = {
		Texture = "rbxassetid://126075946032869",
		Color = white,
		Size = seq({ 0, 7 }, { 1, 4 }),
		Transparency = seq({ 0, 0 }, { 0.7, 0.3 }, { 1, 1 }),
		Lifetime = NumberRange.new(0.18, 0.3),
		Speed = NumberRange.new(110, 160),
		Drag = 4,
		LightEmission = 1,
		LightInfluence = 0,
		Brightness = 3,
		Orientation = Enum.ParticleOrientation.VelocityParallel,
	},
	-- SoulShroud Alternate Effects Pack / SS_AVFX #9: a four-point red star,
	-- the glint on the blade before the swing.
	Star = {
		Texture = "rbxassetid://71219839071909",
		Color = white,
		Size = seq({ 0, 1 }, { 0.25, 7 }, { 1, 0 }),
		Transparency = seq({ 0, 0 }, { 1, 0.4 }),
		Lifetime = NumberRange.new(0.28),
		Speed = NumberRange.new(0),
		Rotation = NumberRange.new(-20, 20),
		RotSpeed = NumberRange.new(-90, 90),
		LightEmission = 1,
		LightInfluence = 0,
		Brightness = 4,
		ZOffset = 2,
		Orientation = Enum.ParticleOrientation.FacingCamera,
	},
	-- SoulShroud Alternate Effects Pack / SS_AVFX #2: the rolling smoke
	-- flipbook (8x8), drawn dark as the crescents burn out.
	Smoke = {
		Texture = "rbxassetid://101111025572123",
		FlipbookLayout = Enum.ParticleFlipbookLayout.Grid8x8,
		FlipbookMode = Enum.ParticleFlipbookMode.OneShot,
		Color = ColorSequence.new(Color3.fromRGB(40, 18, 18)),
		Size = seq({ 0, 4 }, { 1, 9 }),
		Transparency = seq({ 0, 0.35 }, { 1, 1 }),
		Lifetime = NumberRange.new(1, 1.6),
		Speed = NumberRange.new(2, 5),
		Acceleration = Vector3.new(0, 3, 0),
		Rotation = NumberRange.new(-180, 180),
		RotSpeed = NumberRange.new(-30, 30),
		LightEmission = 0,
		LightInfluence = 0,
		Brightness = 1,
		Orientation = Enum.ParticleOrientation.FacingCamera,
	},
	-- SoulShroud VFX Pack #1 / BZ1_SS1 VFX PART #72: a black disc with a
	-- red rim, laid flat as the burnt ground and as the dome's dark floor.
	Scorch = {
		Texture = "rbxassetid://140591998765907",
		Color = white,
		Size = seq({ 0, 7 }, { 1, 7 }),
		Transparency = seq({ 0, 0.2 }, { 1, 1 }),
		Lifetime = NumberRange.new(1.6),
		Speed = NumberRange.new(0.01),
		EmissionDirection = Enum.NormalId.Top,
		Rotation = NumberRange.new(-180, 180),
		LightEmission = 0,
		LightInfluence = 0,
		Brightness = 1,
		Orientation = Enum.ParticleOrientation.VelocityPerpendicular,
	},
}

return Particles
