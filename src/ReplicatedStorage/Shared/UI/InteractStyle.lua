--[[
	InteractStyle

	How interactables look (InteractClient draws them, InteractAura builds the
	ring). Data only: tune here.

	Every interactable is a ProximityPrompt with Style = Custom, so Roblox
	still decides range, the E / gamepad key, hold time and which one is
	"showing", and the server handlers keep hearing PromptTriggered. What the
	player sees instead of the grey prompt:

	  ring    landmarks only (a kind with `ring`): the glowing ground ring
	          with light rising off it, after the reference clip
	  header  landmarks only (`header`): a floating icon, a word and the name
	  label   everything: a plain "Interact" over the one in range, and only
	          while it is in range; click or tap it (or the object) to use it

	Campfires, lanterns, doors, stations, chests and scrolls get the label and
	nothing else.

	WHICH KIND A PROMPT IS

	  1. the prompt's `InteractKind` attribute, when its creator set one
	  2. a decor piece (`DecorId`): its DecorCatalog kind ("light", "door"),
	     anything else is "decor"
	  3. `StorageId` -> "chest", `StationId` -> "station"
	  4. an aspect scroll (ObjectText ends in "Aspect Scroll") -> "scroll"
	  5. otherwise "default"

	OPTIONAL PROMPT ATTRIBUTES (set by whoever creates the prompt)

	  InteractKind        one of the kinds below
	  InteractRadius      ring radius in studs (default: from the model's size)
	  InteractRingAt      world position for the ring's centre, when it should
	                      not be round the object (the merchant's counter)
	  InteractHeaderLift  studs between the model's top and the header
]]

local Theme = require(script.Parent:WaitForChild("Theme"))

local InteractStyle = {}

-- All already used elsewhere in the game's VFX library.
InteractStyle.Textures = {
	-- A disc that is opaque at a crisp edge and fades towards the middle.
	Fill = "rbxassetid://10847253852",
	-- A soft glowing ring (a VFX PACK texture decal, misnamed "Small 4
	-- Pointed star" there).
	Halo = "rbxassetid://6707322206",
	-- A four-point glint (VFX PACK "Star sparkle").
	Glint = "rbxassetid://298984512",
	-- A four-point star with an outline (VFX PACK "Big 4 Pointed star").
	Star = "rbxassetid://244221535",
}

-- Where the bright part of the round textures sits, as radius / half width
-- (measured off the images).
InteractStyle.FillEdge = 0.75
InteractStyle.HaloPeak = 0.84

InteractStyle.Fonts = {
	-- "Interact": the game's own pixel font, thinly outlined.
	Label = Theme.Fonts.Heading,
	-- The reference's plain bold sans for the landmark's name.
	Name = Font.new("rbxasset://fonts/families/SourceSansPro.json", Enum.FontWeight.SemiBold),
	-- Its condensed bold for "SHOP" / "QUEST".
	Title = Font.new("rbxasset://fonts/families/RobotoCondensed.json", Enum.FontWeight.Bold),
	-- A heavy round face for the "$" and "!" icons.
	Glyph = Font.new("rbxasset://fonts/families/GothamSSm.json", Enum.FontWeight.Heavy),
}

--[[
	ring     the ground ring's colours: deep (outer half of the band), main
	         (inner half), light (the bright inner line, streaks, glints),
	         edge (the rim outside the dark hairline, and the halo), fill (the
	         faint inside); hairline = that line's transparency (default 0.6)
	range    studs within which the ring and header are drawn
	header   { icon = text or "image:<id>", title, color }
]]
InteractStyle.Kinds = {
	-- The reference's quest giver: gold band, cyan rim.
	wish = {
		ring = {
			deep = Color3.fromRGB(232, 96, 30),
			main = Color3.fromRGB(255, 184, 44),
			light = Color3.fromRGB(255, 240, 160),
			edge = Color3.fromRGB(176, 236, 255),
			fill = Color3.fromRGB(255, 206, 80),
			-- The reference's gold ring has a distinct dark line inside its rim.
			hairline = 0.35,
		},
		range = 110,
		header = { icon = "image:Star", title = "WISH", color = Color3.fromRGB(255, 214, 92) },
	},
	-- The reference's shop: green.
	shop = {
		ring = {
			deep = Color3.fromRGB(88, 222, 64),
			main = Color3.fromRGB(160, 250, 110),
			light = Color3.fromRGB(220, 255, 196),
			edge = Color3.fromRGB(196, 255, 176),
			fill = Color3.fromRGB(120, 240, 96),
		},
		range = 110,
		header = { icon = "$", title = "SHOP", color = Color3.fromRGB(84, 220, 70) },
	},
	-- The reference's plain "Interact" NPC: white, cooled a little.
	notice = {
		ring = {
			deep = Color3.fromRGB(196, 222, 255),
			main = Color3.fromRGB(240, 248, 255),
			light = Color3.fromRGB(255, 255, 255),
			edge = Color3.fromRGB(150, 206, 255),
			fill = Color3.fromRGB(230, 242, 255),
		},
		range = 110,
		header = { icon = "!", title = "NEWS", color = Color3.fromRGB(120, 196, 255) },
	},
	-- Text only.
	station = {},
	chest = {},
	light = {},
	door = {},
	decor = {},
	scroll = {},
	default = {},
}

-- Ring size limits when it is fitted to a model, and the margin round it.
InteractStyle.MinRadius = 2.5
InteractStyle.MaxRadius = 8
-- Room between the object and its ring, as the reference leaves round its
-- NPCs (the shrine's dais is 11 studs across: ring at 7.3).
InteractStyle.RadiusPad = 1.8

-- The ring's glow, at rest and how much more while you are in range.
InteractStyle.RingBrightness = 1.15
InteractStyle.FocusBoost = 1.35
-- Degrees a second the sheen travels round the band.
InteractStyle.SheenSpeed = 40

--[[
	The white squares floating up off the ring: the asset place's square
	from "BZ1_SS1 VFX PART #108" (Diamond Spike, SoulShroud Pack #1), which
	pops its white squares out and lets them drift up, spinning. Here they
	rise steadily from the ring's edge.
	SquareRate is per second for a ring of radius 4 (it scales with the
	radius); SquareLift is the upward pull, SquareDrag holds them to a gentle
	rise (terminal speed = lift / drag); SquareSize their biggest, in studs.
]]
InteractStyle.Square = "rbxassetid://123915406179799"
InteractStyle.SquareRate = 16
InteractStyle.SquareLift = 6
InteractStyle.SquareDrag = 2.2
InteractStyle.SquareSize = 0.6
-- Glints per second at rest.
InteractStyle.GlintRate = 2.5

function InteractStyle.get(kind: string?)
	return InteractStyle.Kinds[kind or "default"] or InteractStyle.Kinds.default
end

return InteractStyle
