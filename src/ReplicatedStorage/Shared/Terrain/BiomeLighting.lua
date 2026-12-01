--[[
	BiomeLighting

	The looks WorldLighting.client.lua blends between, as data. Each player's
	client lights the world for where that player is, so two players in two
	biomes (or one in a cave) each see their own.

	A look is a flat record of these keys:

	  Ambient                  light in places the sky cannot see (caves,
	                           under roofs). Kept LOW on purpose: it is what
	                           makes a cave dark and a lantern worth placing.
	  OutdoorAmbient           extra light wherever the sky can see. Carries
	                           the night: moonlit, not black.
	  Brightness               the sun (and the moon).
	  ExposureCompensation
	  EnvironmentDiffuseScale  sky light bounced into shade.
	  AirColor AirDecay AirDensity AirOffset AirHaze AirGlare
	                           the Atmosphere. In a cave it turns to dark fog,
	                           so the far end of a tunnel is unexplored black.
	  Tint Saturation Contrast GradeBrightness
	                           the BlockboundColor ColorCorrectionEffect.

	Day and Night are complete looks; the clock blends them (dawn 05:00-08:00,
	dusk 17:00-20:00). Dusk is laid over both at sunrise and sunset. A biome
	gives partial looks, `day` and `night`, laid over the result; keys it
	leaves out keep the base. Cave is laid over everything, by how far
	underground the player is. It is a complete look, so a cave is the same
	at any hour (see Cave).

	The night rule: a night must be readable without a torch. The day/night
	cycle exists so certain enemies come out at certain hours, not to blind
	the player. Darkness belongs underground.
]]

local BiomeLighting = {}

local rgb = Color3.fromRGB

BiomeLighting.Day = {
	Ambient = rgb(72, 72, 78),
	OutdoorAmbient = rgb(168, 168, 176),
	Brightness = 2.2,
	ExposureCompensation = 0,
	EnvironmentDiffuseScale = 0.7,
	AirColor = rgb(220, 225, 235),
	AirDecay = rgb(125, 130, 140),
	AirDensity = 0.22,
	AirOffset = 0.15,
	AirHaze = 0.7,
	AirGlare = 0.05,
	Tint = rgb(255, 255, 255),
	Saturation = -0.1,
	Contrast = 0,
	GradeBrightness = 0,
}

-- Moonlight: blue and a little grey, but bright enough to read terrain,
-- ores and enemies by at a distance.
BiomeLighting.Night = {
	Ambient = rgb(40, 44, 62),
	OutdoorAmbient = rgb(106, 117, 154),
	Brightness = 2.2,
	ExposureCompensation = 0.22,
	EnvironmentDiffuseScale = 0.45,
	AirColor = rgb(120, 135, 175),
	AirDecay = rgb(60, 70, 105),
	AirDensity = 0.2,
	AirOffset = 0.1,
	AirHaze = 0.4,
	AirGlare = 0,
	Tint = rgb(225, 233, 255),
	Saturation = -0.22,
	Contrast = 0.04,
	GradeBrightness = 0.02,
}

-- Laid over the base by how much of a sunrise or sunset it is (peaks at the
-- middle of dawn and dusk).
BiomeLighting.Dusk = {
	OutdoorAmbient = rgb(175, 140, 125),
	AirColor = rgb(240, 175, 140),
	AirDecay = rgb(150, 95, 85),
	AirGlare = 0.3,
	Tint = rgb(255, 232, 214),
}

-- Fully underground. Dim enough that a cave reads as unexplored and a
-- placed light makes a real difference, not so dark that the walls next to
-- the player vanish.
--
-- A cave must look the same at noon and at midnight, so this look is
-- COMPLETE (every key) and nothing in it comes from the sky:
--
--   Brightness 0   the sun and the moon are off underground. The engine's
--                  sun shadows do not hold under deep block terrain: by day
--                  sunlight landed on cave floors 14 blocks down in patches
--                  (the "random shadows"), and at night the far weaker moon
--                  left the same cave black. Measured 2026-11-17: identical
--                  Lighting values, noon bright, midnight unreadable.
--   OutdoorAmbient = Ambient
--                  so the engine's sky-visibility guess (coarse, and wrong
--                  in places under merged block Parts) changes nothing.
--   EnvironmentDiffuseScale 0
--                  the skybox's bounce light, which is dark at night.
--
-- The Atmosphere thins out too: it scatters the SKY's light whatever its
-- Color is, so any density glows teal-grey inside a sealed cave.
--
-- With the sun gone every face is lit alike, so CaveGlow below (a faint
-- light carried by the player) gives the walls their shape back.
BiomeLighting.Cave = {
	Ambient = rgb(74, 72, 86),
	OutdoorAmbient = rgb(74, 72, 86),
	Brightness = 0,
	ExposureCompensation = 0,
	EnvironmentDiffuseScale = 0,
	AirColor = rgb(14, 14, 19),
	AirDecay = rgb(8, 8, 12),
	AirDensity = 0.03,
	AirOffset = 0,
	AirHaze = 0,
	AirGlare = 0,
	Tint = rgb(248, 248, 255),
	Saturation = -0.12,
	Contrast = 0.1,
	GradeBrightness = 0,
}

--[[
	Cave biomes (CaveBiomeConfig), laid over Cave by how much the player is
	underground and how far into the cave biome they are (PlayerBiome's
	CaveBiome). Partial looks: what they leave out stays the cave's. They
	keep Brightness 0 and the thin Atmosphere (both from Cave) for the same
	reasons; the mood comes from Ambient, the fog colour and the grade.
]]
BiomeLighting.CaveBiomes = {
	-- Green and soft, like light through leaves.
	LushHollow = {
		Ambient = rgb(100, 122, 88),
		OutdoorAmbient = rgb(100, 122, 88),
		AirColor = rgb(18, 28, 14),
		AirDecay = rgb(10, 18, 8),
		Tint = rgb(240, 255, 232),
		Saturation = 0,
	},

	-- Lit blue by the mushrooms themselves: brighter than a plain cave.
	MushroomGrotto = {
		Ambient = rgb(66, 86, 134),
		OutdoorAmbient = rgb(66, 86, 134),
		AirColor = rgb(10, 18, 46),
		AirDecay = rgb(6, 10, 30),
		Tint = rgb(224, 236, 255),
		Saturation = 0.06,
		Contrast = 0.14,
	},

	-- Cold, pale and clear.
	GlacialRift = {
		Ambient = rgb(88, 106, 126),
		OutdoorAmbient = rgb(88, 106, 126),
		AirColor = rgb(20, 32, 46),
		AirDecay = rgb(10, 18, 30),
		Tint = rgb(232, 246, 255),
		Saturation = -0.08,
	},

	-- A red-orange glow from below. Brighter than a plain cave: the magma
	-- lights it, and basalt is dark.
	MagmaDepths = {
		Ambient = rgb(156, 102, 76),
		OutdoorAmbient = rgb(156, 102, 76),
		AirColor = rgb(40, 14, 6),
		AirDecay = rgb(24, 8, 4),
		Tint = rgb(255, 230, 212),
		Saturation = 0.06,
		Contrast = 0.14,
	},

	-- A deep night-sky blue, lit pale by the stars.
	StarfallHollow = {
		Ambient = rgb(92, 98, 140),
		OutdoorAmbient = rgb(92, 98, 140),
		AirColor = rgb(14, 16, 40),
		AirDecay = rgb(8, 8, 26),
		Tint = rgb(232, 236, 255),
		Saturation = 0.1,
		Contrast = 0.12,
	},

	-- Violet, rich colour.
	PrismaticGeode = {
		Ambient = rgb(100, 80, 124),
		OutdoorAmbient = rgb(100, 80, 124),
		AirColor = rgb(30, 16, 44),
		AirDecay = rgb(18, 8, 30),
		Tint = rgb(250, 236, 255),
		Saturation = 0.14,
	},
}

-- The player's own faint light underground, scaled by how far underground
-- they are (none on the surface). Only the local player's client makes it,
-- so each player sees by their own. Kept weak: near walls read, the far end
-- of a tunnel stays dark, and a placed light is still worth placing.
-- Offset is from the HumanoidRootPart (above and behind, so it is never
-- inside a hat).
BiomeLighting.CaveGlow = {
	Brightness = 0.3,
	Range = 32,
	Color = rgb(255, 236, 210),
	Offset = Vector3.new(0, 5, 3),
}

-- Per-biome moods. An island takes its backdrop's: the plains' until an
-- altar there is awakened (IslandBackdrop.client).
BiomeLighting.Biomes = {
	-- By day, the plains keep the light they had before this per-player
	-- lighting existed (LightingPreset's old Day values): brighter shade,
	-- softer open sky. The user preferred it there; the new base stays for
	-- every other biome and for the plains at night.
	Plains = {
		day = {
			Ambient = rgb(110, 110, 115),
			OutdoorAmbient = rgb(155, 155, 160),
		},
	},

	-- Murky green, thick and low.
	Swamp = {
		day = {
			OutdoorAmbient = rgb(150, 165, 140),
			AirColor = rgb(170, 188, 150),
			AirDecay = rgb(85, 105, 75),
			AirDensity = 0.38,
			AirHaze = 1.6,
			Tint = rgb(238, 248, 226),
			Saturation = -0.18,
		},
		night = {
			OutdoorAmbient = rgb(100, 128, 118),
			AirColor = rgb(70, 100, 80),
			AirDecay = rgb(35, 60, 45),
			AirDensity = 0.32,
			AirHaze = 1.2,
			Tint = rgb(212, 238, 220),
		},
	},

	-- Hot, bleached and hazy by day; a cold, clear night under a big moon.
	Desert = {
		day = {
			OutdoorAmbient = rgb(184, 166, 140),
			Brightness = 2.7,
			ExposureCompensation = 0.05,
			AirColor = rgb(245, 214, 168),
			AirDecay = rgb(205, 150, 100),
			AirDensity = 0.26,
			AirHaze = 1.7,
			AirGlare = 0.45,
			Tint = rgb(255, 241, 218),
			Saturation = 0.04,
			Contrast = 0.06,
		},
		night = {
			OutdoorAmbient = rgb(130, 136, 178),
			AirColor = rgb(95, 105, 150),
			AirDecay = rgb(45, 50, 90),
			AirDensity = 0.12,
			AirHaze = 0.2,
			Tint = rgb(222, 230, 255),
		},
	},

	-- Crisp, cold and blue-white; aurora green at night.
	Snow = {
		day = {
			OutdoorAmbient = rgb(168, 178, 198),
			ExposureCompensation = 0.05,
			AirColor = rgb(215, 230, 250),
			AirDecay = rgb(160, 185, 222),
			AirDensity = 0.3,
			AirHaze = 1.3,
			AirGlare = 0.3,
			Tint = rgb(228, 240, 255),
			Saturation = -0.16,
		},
		night = {
			OutdoorAmbient = rgb(110, 145, 160),
			AirColor = rgb(70, 125, 125),
			AirDecay = rgb(40, 95, 100),
			AirDensity = 0.22,
			AirGlare = 0.15,
			Tint = rgb(210, 242, 238),
		},
	},

	-- Pastel and luminous; the night glows violet.
	Hallow = {
		day = {
			OutdoorAmbient = rgb(178, 164, 186),
			AirColor = rgb(255, 214, 245),
			AirDecay = rgb(200, 168, 240),
			AirDensity = 0.3,
			AirHaze = 1.4,
			AirGlare = 0.35,
			Tint = rgb(255, 240, 252),
			Saturation = 0.08,
		},
		night = {
			OutdoorAmbient = rgb(150, 125, 185),
			AirColor = rgb(140, 95, 180),
			AirDecay = rgb(90, 60, 150),
			AirDensity = 0.24,
			AirGlare = 0.2,
			Tint = rgb(242, 222, 255),
			Saturation = -0.05,
		},
	},

	-- A red, fleshy haze; shade goes blood dark.
	Crimson = {
		day = {
			Ambient = rgb(84, 58, 58),
			OutdoorAmbient = rgb(170, 132, 126),
			AirColor = rgb(205, 112, 100),
			AirDecay = rgb(125, 40, 40),
			AirDensity = 0.36,
			AirHaze = 1.8,
			AirGlare = 0.1,
			Tint = rgb(255, 222, 216),
			Saturation = -0.04,
			Contrast = 0.08,
		},
		night = {
			Ambient = rgb(52, 28, 30),
			OutdoorAmbient = rgb(130, 82, 86),
			AirColor = rgb(115, 40, 40),
			AirDecay = rgb(70, 18, 20),
			AirDensity = 0.3,
			Tint = rgb(255, 205, 205),
		},
	},

	-- Sickly violet gloom, dimmer sun.
	Corruption = {
		day = {
			Ambient = rgb(64, 56, 80),
			OutdoorAmbient = rgb(138, 122, 162),
			Brightness = 1.8,
			AirColor = rgb(150, 124, 176),
			AirDecay = rgb(70, 50, 102),
			AirDensity = 0.38,
			AirHaze = 1.8,
			Tint = rgb(236, 222, 255),
			Saturation = -0.22,
			Contrast = 0.07,
		},
		night = {
			Ambient = rgb(38, 30, 54),
			OutdoorAmbient = rgb(104, 88, 140),
			AirColor = rgb(72, 50, 104),
			AirDecay = rgb(38, 22, 64),
			AirDensity = 0.3,
			Tint = rgb(222, 205, 255),
		},
	},
}

-- How a player counts as underground (see WorldLighting).
BiomeLighting.CaveDetect = {
	-- Blocks below the generated ground: none of the cave look at this depth,
	-- all of it at FullDepth. Trees and roofs are not generated ground, so a
	-- shallow FullDepth is safe; a deeper one left shallow caves half lit by
	-- the sun, which is what showed the hour underground.
	StartDepth = 1,
	FullDepth = 3,
	-- Rays cast up from the head; a tree canopy or a lone overhang stops few.
	RayLength = 160,
	TiltDegrees = 40,
	-- Cover weight by how many of the five rays hit terrain.
	CoverByHits = { [0] = 0, 0, 0, 0.35, 0.7, 1 },
}

-- Seconds-scale rates of the cross-fades (higher is faster).
BiomeLighting.Rates = {
	Biome = 0.45, -- a biome border takes a few seconds to settle
	CaveBiome = 0.6,
	CaveIn = 0.9,
	CaveOut = 1.4, -- coming out to daylight is quicker than going dark
	Look = 4, -- absorbs /time jumps
	Weather = 0.3, -- a storm rolls in (and clears) over about ten seconds
}

--[[
	Storms (WeatherService; the kind per biome is WeatherConfig.KindFor),
	laid over the biome's mood and under Cave, by how far the storm has
	rolled in. Partial looks with `day` and `night` like a biome's. Rain
	greys and dims the sky; the tinted rains leave the infected biomes'
	colour alone and only darken; a blizzard is a white-out and a sandstorm
	is mostly haze. Nights stay readable (the night rule above).
]]
local darkRain = {
	day = {
		Brightness = 1.3,
		AirDensity = 0.4,
		AirHaze = 2.2,
		AirGlare = 0,
		Saturation = -0.2,
		Contrast = 0.04,
	},
	night = {
		AirDensity = 0.3,
		AirHaze = 1.3,
		AirGlare = 0,
	},
}

BiomeLighting.Weather = {
	Rain = {
		day = {
			OutdoorAmbient = rgb(138, 144, 156),
			Brightness = 1.2,
			AirColor = rgb(158, 168, 182),
			AirDecay = rgb(96, 106, 122),
			AirDensity = 0.38,
			AirHaze = 2.1,
			AirGlare = 0,
			Tint = rgb(228, 234, 242),
			Saturation = -0.28,
		},
		night = {
			OutdoorAmbient = rgb(96, 106, 138),
			AirColor = rgb(92, 104, 132),
			AirDecay = rgb(52, 60, 84),
			AirDensity = 0.28,
			AirHaze = 1.2,
			AirGlare = 0,
			Saturation = -0.3,
		},
	},
	PrismRain = darkRain,
	BloodRain = darkRain,
	BlightRain = darkRain,

	Blizzard = {
		day = {
			OutdoorAmbient = rgb(176, 184, 200),
			Brightness = 1.4,
			AirColor = rgb(226, 234, 248),
			AirDecay = rgb(186, 200, 226),
			AirDensity = 0.5,
			AirHaze = 2.8,
			AirGlare = 0,
			Saturation = -0.3,
		},
		night = {
			AirColor = rgb(118, 140, 168),
			AirDecay = rgb(70, 90, 118),
			AirDensity = 0.36,
			AirHaze = 1.8,
			AirGlare = 0,
		},
	},

	Sandstorm = {
		day = {
			OutdoorAmbient = rgb(184, 154, 118),
			Brightness = 1.7,
			AirColor = rgb(232, 192, 134),
			AirDecay = rgb(178, 118, 66),
			AirDensity = 0.52,
			AirHaze = 3,
			AirGlare = 0.15,
			Tint = rgb(255, 236, 204),
			Saturation = -0.08,
		},
		night = {
			AirColor = rgb(118, 98, 78),
			AirDecay = rgb(66, 52, 40),
			AirDensity = 0.36,
			AirHaze = 1.8,
		},
	},
}

--[[
	The spawn town (SpawnHub), laid over the biome by how close the player is
	to its centre: full inside InnerStuds, gone by OuterStuds. A touch dimmer
	and warmer than the open plains, so the plaza tiles and plaster do not
	glare, and lamplit at night. Open world only (an island has its backdrop).
]]
BiomeLighting.Village = {
	InnerStuds = 100,
	OuterStuds = 135,
	day = {
		OutdoorAmbient = rgb(138, 134, 132),
		ExposureCompensation = -0.32,
		Tint = rgb(255, 246, 232),
		GradeBrightness = -0.02,
	},
	night = {
		ExposureCompensation = 0.08,
		Tint = rgb(240, 232, 236),
	},
}

return BiomeLighting
