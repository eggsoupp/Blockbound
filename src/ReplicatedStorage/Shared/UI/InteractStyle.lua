--[[
	InteractStyle

	How each kind of interactable looks (InteractClient draws it, InteractAura
	builds the ring). Data only: tune here.

	Every interactable is a ProximityPrompt with Style = Custom, so Roblox
	still decides range, the E / gamepad key, hold time and which one is
	"showing", and the server handlers keep hearing PromptTriggered. What the
	player sees instead of the grey prompt is:

	  aura    a glowing ring on the ground round the object, with motes rising
	          off its edge; it brightens and sends out a wave while you are in
	          range
	  header  (landmarks only) a floating icon, a category word and the name,
	          seen from across the plaza
	  label   the verb ("Make a Wish", "Craft", "Douse") over the one you would
	          use now, with its key; clicking or tapping it uses it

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
	  InteractHeaderLift  studs between the model's top and the header
]]

local InteractStyle = {}

-- Pack textures (all already used elsewhere in the game's VFX library).
InteractStyle.Textures = {
	-- A soft halo ring on black, for additive light (Magic Ting6 "Circle").
	Glow = "rbxassetid://8099292743",
	-- A crisp solid ring band (VFX PACK "Sharp Ring").
	Band = "rbxassetid://2866648598",
	-- Two thin bright rings with glints (Floor Aura "Images/10").
	Lines = "rbxassetid://16878090342",
	-- An ornate ring with four diamond points (Floor Aura), landmarks only.
	Ornate = "rbxassetid://92606481798283",
	-- A four-point sparkle (Radiant Treasure "Sparkles").
	Mote = "rbxassetid://1053546634",
}

--[[
	color      the ring's main colour
	edge       the outer halo's colour (the cool rim round a warm ring)
	radius     fixed ring radius; nil = fit the model
	ornate     add the slow-turning ornate ring
	motes      motes per second rising off the edge, at rest
	range      studs from the player within which the aura is drawn
	header     { icon = text or "sprite:<PixelSprites name>", title, color }
]]
InteractStyle.Kinds = {
	shop = {
		color = Color3.fromRGB(96, 236, 112),
		edge = Color3.fromRGB(180, 255, 150),
		ornate = true,
		motes = 3,
		range = 110,
		header = { icon = "$", title = "SHOP", color = Color3.fromRGB(110, 240, 120) },
	},
	wish = {
		color = Color3.fromRGB(255, 196, 92),
		edge = Color3.fromRGB(150, 130, 255),
		ornate = true,
		motes = 4,
		range = 110,
		header = { icon = "sprite:icon_star", title = "WISH", color = Color3.fromRGB(255, 214, 120) },
	},
	notice = {
		color = Color3.fromRGB(110, 196, 255),
		edge = Color3.fromRGB(190, 230, 255),
		ornate = true,
		motes = 2,
		range = 110,
		header = { icon = "!", title = "NEWS", color = Color3.fromRGB(130, 210, 255) },
	},
	-- Small pieces: only the nearest dozen within range show a ring at once
	-- (InteractClient MAX_SMALL_AURAS), so a built-up island stays readable.
	station = {
		color = Color3.fromRGB(255, 226, 170),
		edge = Color3.fromRGB(255, 190, 120),
		motes = 1.5,
		range = 36,
	},
	chest = {
		color = Color3.fromRGB(255, 196, 80),
		edge = Color3.fromRGB(255, 240, 180),
		motes = 1.5,
		range = 36,
	},
	light = {
		color = Color3.fromRGB(255, 150, 60),
		edge = Color3.fromRGB(255, 210, 120),
		motes = 1.5,
		range = 36,
	},
	door = {
		color = Color3.fromRGB(235, 220, 190),
		edge = Color3.fromRGB(200, 180, 150),
		motes = 0.5,
		range = 24,
	},
	decor = {
		color = Color3.fromRGB(235, 225, 255),
		edge = Color3.fromRGB(190, 170, 255),
		motes = 1,
		range = 30,
	},
	scroll = {
		color = Color3.fromRGB(140, 196, 255),
		edge = Color3.fromRGB(210, 170, 255),
		motes = 3,
		range = 80,
		radius = 2.6,
	},
	default = {
		color = Color3.fromRGB(240, 240, 240),
		edge = Color3.fromRGB(170, 210, 255),
		motes = 1.5,
		range = 60,
	},
}

-- Ring size limits when it is fitted to a model, and the margin round it.
InteractStyle.MinRadius = 2.2
InteractStyle.MaxRadius = 8
InteractStyle.RadiusPad = 1

-- How much brighter the ring is while you are in range of it.
InteractStyle.FocusBoost = 1.7

function InteractStyle.get(kind: string?)
	return InteractStyle.Kinds[kind or "default"] or InteractStyle.Kinds.default
end

return InteractStyle
