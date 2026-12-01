--[[
	WeatherConfig

	Storms: when they happen (ServerScriptService.WeatherService) and what
	they look like where each player stands (StarterPlayerScripts.WeatherClient
	draws the particles; WorldLighting darkens the sky from
	Shared.Terrain.BiomeLighting.Weather). Data only.

	WHEN. The day is cut into `RollsPerDay` parts (four: midnight, 06:00,
	noon and 18:00 on the world clock, three real minutes each) and each part
	rolls once: a storm with chance `Chance`, lasting that whole part. The
	roll is a function of the part's number on WorldClock's shared timeline,
	so every server, the world and every island, has the same storm at the
	same moment without telling each other anything. The server publishes
	it as the Workspace attribute `Weather` ("Storm", or none) and
	`WeatherWind` (degrees: where the wind blows toward, fixed per storm).

	WHAT. One storm everywhere, dressed by biome (`KindFor`): rain on the
	Plains, a blizzard in the Tundra, a sandstorm in the Desert, tinted rain
	in the Hallow, the Crimson and the Corruption. An island follows its
	backdrop, like its sky. Underground, and under a roof, nothing falls.

	COST. Every layer is one ParticleEmitter on one invisible Part that
	follows this player's camera, made on the client and never replicated.
	Particles alive = Rate x Lifetime, written beside each layer; the worst
	case (a blizzard) is under a thousand small sprites. Roblox lowers every
	emitter's rate on its own at low graphics quality, which is what a phone
	runs at. The textures are the SoulShroud pack's (Workspace.Weather VFX in
	that place), measured to load in BlockBound.
]]

local WeatherConfig = {}

local rgb = Color3.fromRGB

-- One chance in fifteen per roll, four rolls a day: a storm about every four
-- days, or every 45 real minutes.
WeatherConfig.Chance = 1 / 15
WeatherConfig.RollsPerDay = 4
-- Mixed into the roll, so storms do not line up with anything else that is
-- numbered off the clock.
WeatherConfig.Salt = 52711

-- How fast the client brings a storm in and out (1/seconds of an exponential
-- ease: about 10 s to arrive and to clear), and how fast rain stops when the
-- player walks under cover.
WeatherConfig.FadeRate = 0.3
WeatherConfig.CoverRate = 3

-- Depth (PlayerBiome, blocks of ground overhead) at which nothing falls.
WeatherConfig.UndergroundDepth = 3
-- Studs straight up from the camera that count as a roof.
WeatherConfig.RoofCheck = 60

-- Surface biome (or island backdrop) -> kind. Anything unlisted rains.
WeatherConfig.KindFor = {
	Snow = "Blizzard",
	Desert = "Sandstorm",
	Hallow = "PrismRain",
	Crimson = "BloodRain",
	Corruption = "BlightRain",
}

function WeatherConfig.kindFor(biome: string?): string
	return (biome and WeatherConfig.KindFor[biome]) or "Rain"
end

--[[
	Emitter layers. Each is one box that follows the camera:

	  box        size in studs
	  above      studs from the camera to the box's centre (negative: below)
	  ground     true: sits on the ground under the character instead
	  wind       studs/s^2 of sideways push along WeatherWind, added to the
	             emitter's Acceleration (the box is moved upwind by half the
	             drift, so what blows in lands round the camera)
	  emitter    ParticleEmitter properties; Rate is at full strength

	Rain is the pack's "Realistic Rain": its streaks (Top) and its splash
	flipbook (Bottom) as they come, with the box made a slab tall enough
	that streaks reach the ground from any camera height.
]]
local RAIN_TEXTURE = "rbxassetid://111815981784289"
local SPLASH_TEXTURE = "rbxassetid://138425851936839"
local SNOW_TEXTURE = "rbxassetid://114075840123875"
local FLAKE_TEXTURE = "rbxassetid://121114307164171"
local FOG_TEXTURE = "rbxassetid://88156674947942"

local function rainLayers(color: Color3, splash: Color3)
	return {
		-- 1100/s x 0.55 s = ~600 streaks, packed close round the camera:
		-- spread over a wider box the same count reads as a drizzle.
		{
			box = Vector3.new(60, 30, 60),
			above = 12,
			wind = 6,
			emitter = {
				Texture = RAIN_TEXTURE,
				Color = ColorSequence.new(color),
				Transparency = NumberSequence.new(0.5),
				Size = NumberSequence.new(0.3),
				Squash = NumberSequence.new({
					NumberSequenceKeypoint.new(0, 1.5),
					NumberSequenceKeypoint.new(1, 1.25),
				}),
				Orientation = Enum.ParticleOrientation.VelocityParallel,
				EmissionDirection = Enum.NormalId.Bottom,
				Speed = NumberRange.new(101),
				Acceleration = Vector3.new(0, -36, 0),
				Drag = 4,
				Lifetime = NumberRange.new(0.55),
				Rotation = NumberRange.new(-90),
				LightEmission = 1,
				LightInfluence = 0,
				Brightness = 7,
				ZOffset = -1,
				Rate = 1100,
			},
		},
		-- 160/s x 0.25 s = ~40 splashes, in a patch round the character.
		{
			box = Vector3.new(34, 0.2, 34),
			ground = true,
			emitter = {
				Texture = SPLASH_TEXTURE,
				Color = ColorSequence.new(splash),
				Transparency = NumberSequence.new(0.1),
				Size = NumberSequence.new(0.55),
				Orientation = Enum.ParticleOrientation.VelocityPerpendicular,
				EmissionDirection = Enum.NormalId.Top,
				Speed = NumberRange.new(0.001),
				Lifetime = NumberRange.new(0.25),
				Rotation = NumberRange.new(-360, 360),
				FlipbookLayout = Enum.ParticleFlipbookLayout.Grid4x4,
				FlipbookMode = Enum.ParticleFlipbookMode.OneShot,
				LightEmission = 0,
				LightInfluence = 0,
				Brightness = 5,
				ZOffset = 0.5,
				Rate = 160,
			},
		},
	}
end

WeatherConfig.Kinds = {
	Rain = { layers = rainLayers(rgb(176, 225, 255), rgb(180, 220, 255)) },
	PrismRain = { layers = rainLayers(rgb(255, 205, 245), rgb(255, 215, 250)) },
	BloodRain = { layers = rainLayers(rgb(255, 110, 110), rgb(230, 90, 90)) },
	BlightRain = { layers = rainLayers(rgb(190, 150, 255), rgb(170, 130, 235)) },

	-- The pack's two snows: its soft flakes, and its small quick ones blown
	-- along by the wind.
	Blizzard = {
		layers = {
			-- 150/s x 3.5 s = ~520 soft flakes.
			{
				box = Vector3.new(70, 36, 70),
				above = 8,
				wind = 10,
				emitter = {
					Texture = SNOW_TEXTURE,
					Color = ColorSequence.new(rgb(255, 255, 255)),
					Transparency = NumberSequence.new({
						NumberSequenceKeypoint.new(0, 1),
						NumberSequenceKeypoint.new(0.05, 0),
						NumberSequenceKeypoint.new(0.95, 0),
						NumberSequenceKeypoint.new(1, 1),
					}),
					Size = NumberSequence.new({
						NumberSequenceKeypoint.new(0, 0),
						NumberSequenceKeypoint.new(0.5, 0.9),
						NumberSequenceKeypoint.new(1, 0),
					}),
					Orientation = Enum.ParticleOrientation.FacingCamera,
					EmissionDirection = Enum.NormalId.Bottom,
					Speed = NumberRange.new(5, 8),
					Lifetime = NumberRange.new(3, 4),
					Rotation = NumberRange.new(0, 360),
					RotSpeed = NumberRange.new(1, 160),
					LightEmission = 1,
					LightInfluence = 0,
					Rate = 150,
				},
			},
			-- 260/s x 1.6 s = ~420 small flakes.
			{
				box = Vector3.new(80, 30, 80),
				above = 6,
				wind = 34,
				emitter = {
					Texture = FLAKE_TEXTURE,
					Color = ColorSequence.new(rgb(255, 255, 255)),
					Transparency = NumberSequence.new({
						NumberSequenceKeypoint.new(0, 0),
						NumberSequenceKeypoint.new(0.8, 0),
						NumberSequenceKeypoint.new(1, 1),
					}),
					Size = NumberSequence.new(0.35),
					Orientation = Enum.ParticleOrientation.FacingCamera,
					EmissionDirection = Enum.NormalId.Bottom,
					Speed = NumberRange.new(9, 14),
					Lifetime = NumberRange.new(1.6),
					Rotation = NumberRange.new(-360, 360),
					RotSpeed = NumberRange.new(-25, 25),
					LightEmission = 1,
					LightInfluence = 1,
					Rate = 260,
				},
			},
		},
	},

	-- The pack's fog puffs, sand-coloured and driven sideways, with its rain
	-- streaks as blown sand. Most of a sandstorm is the haze
	-- (BiomeLighting.Weather).
	Sandstorm = {
		layers = {
			-- 26/s x 3 s = ~80 puffs.
			{
				box = Vector3.new(110, 26, 110),
				above = 2,
				wind = 40,
				emitter = {
					Texture = FOG_TEXTURE,
					Color = ColorSequence.new(rgb(222, 184, 128)),
					Transparency = NumberSequence.new({
						NumberSequenceKeypoint.new(0, 1),
						NumberSequenceKeypoint.new(0.25, 0.72),
						NumberSequenceKeypoint.new(0.75, 0.72),
						NumberSequenceKeypoint.new(1, 1),
					}),
					Size = NumberSequence.new(9, 14),
					Orientation = Enum.ParticleOrientation.FacingCamera,
					EmissionDirection = Enum.NormalId.Top,
					Speed = NumberRange.new(0.5),
					Lifetime = NumberRange.new(2.6, 3.4),
					Rotation = NumberRange.new(0, 360),
					RotSpeed = NumberRange.new(-12, 12),
					LightEmission = 0,
					LightInfluence = 1,
					Rate = 26,
				},
			},
			-- 420/s x 1 s = ~420 streaks of sand. The rain streak, sand-coloured
			-- and laid along its velocity, which the wind turns sideways (the
			-- small flake is a snowflake, and read as one even tinted).
			{
				box = Vector3.new(64, 20, 64),
				above = 0,
				wind = 110,
				emitter = {
					Texture = RAIN_TEXTURE,
					Color = ColorSequence.new(rgb(226, 186, 128)),
					Transparency = NumberSequence.new({
						NumberSequenceKeypoint.new(0, 1),
						NumberSequenceKeypoint.new(0.15, 0.45),
						NumberSequenceKeypoint.new(0.85, 0.45),
						NumberSequenceKeypoint.new(1, 1),
					}),
					Size = NumberSequence.new(0.2),
					Orientation = Enum.ParticleOrientation.VelocityParallel,
					EmissionDirection = Enum.NormalId.Bottom,
					Speed = NumberRange.new(3, 6),
					Lifetime = NumberRange.new(1),
					Rotation = NumberRange.new(-90),
					LightEmission = 0.3,
					LightInfluence = 0.7,
					Rate = 420,
				},
			},
		},
	},
}

return WeatherConfig
