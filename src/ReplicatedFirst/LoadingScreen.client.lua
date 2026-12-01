--[[
	LoadingScreen  (ReplicatedFirst)

	Replaces Roblox's join screen with the game's own: a night sky with
	falling stars over voxel hills, a little floating island turning in the
	middle (plain Parts in a ViewportFrame: nothing to download), the title,
	and one slim progress bar. It preloads what the first minute of play
	needs, holds until the world the player spawns into is really there, and
	gets out of the way: GONE WITHIN TWENTY-ONE AND A HALF SECONDS of this script
	starting, on any device, whatever the network is doing - and as soon as
	everything below is in, which on a good join is much sooner.

	WHAT IT WAITS FOR (each one up to the deadline), in the order it loads
	  assets      the interface art, fonts, the player's clips and hotbar
	              tools (Shared.Loading.PreloadPlan, tier 1)
	  the biome   the spawn biome's ground blocks, trees and ground cover
	              (tier 1) and its creatures (tier 2): PreloadPlan:biome
	  character   the player's character, with its avatar appearance loaded
	  terrain     the server's build of the player's view, TERRAIN_TARGET of
	              it (player attribute TerrainLoaded, nearest chunks first)
	  the world   the area round the spawn point streamed in
	              (RequestStreamAroundAsync), then every mesh and texture in it
	              fetched. The village, its decor and the wings are MeshParts
	              (assets/voxel-meshes): a union's geometry cannot be preloaded
	              or waited for, a MeshPart's MeshId can. A union put back
	              there would pop in after the screen again
	  the village the open world's whole spawn village (StarfallHub): the
	              wishing shrine, the merchant, the Shopkeeper and their
	              stalls, every asset of it (PreloadPlan:landmark). Never
	              written off as slow: waited for up to the deadline
	  wings       when wings are worn, that pair's template, then the server's
	              WornWings model on the character (WingService)
	  your own    the equipped abilities' effects, the rest of the bag's
	              tools (tier 2): waited for at most ownGrace seconds once
	              the rest is in

	THE CLOCK
	  0.0     the screen is up, plain-coloured (nothing has to download for it)
	  ~0.1    the pixel art is in: the bar re-skins itself with PixelUI
	  ...     everything above in -> it continues on its own
	  20      DEADLINE: it continues regardless of what is still loading
	  +0.15   the bar runs to full
	  +0.35   the fade; at worst gone at 20.5
	  21.5    HARD CAP: the gui is destroyed even if a tween never finished

	Extras (every tool, the weapon shot library on a computer: tier 3) start
	once the essentials are in, and never hold the screen. Whatever is unfinished when the
	screen goes, and the background tier, keeps loading afterwards.

	THE BAR NEVER STALLS OR GOES BACKWARDS
	  It shows the greater of the real progress (asset weight plus the world
	  steps above) and a time floor that walks to 90% at the deadline,
	  smoothed, and it only ever moves forward.

	FOR OTHER SCRIPTS
	  LocalPlayer attribute LoadingScreenDone = true once the screen is gone,
	  LoadingReport = a one-line summary of the timings.

	TESTING (attributes on this script, set in Studio before pressing Play;
	nothing in the game sets them)
	  EmulateTouch (bool), EmulateViewport (Vector2)  copied to the
	      LocalPlayer, where Shared.UI.Responsive reads them, so the screen and
	      its budgets behave as on a phone
	  TestStall (number)  one essential that takes this many seconds, to check
	      the deadline holds
	  TestStallTier (number)  put that job in tier 2 instead
	  TestHold (bool)  never continue (until the hard cap is off too): for
	      looking at the screen. Also lifts the hard cap.
]]

local ContentProvider = game:GetService("ContentProvider")
local Players = game:GetService("Players")
local ReplicatedFirst = game:GetService("ReplicatedFirst")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local START = os.clock()
-- How long the engine had been running before this script: the join itself,
-- which nothing here controls. Reported alongside the screen's own time.
local JOIN_TIME = time()

local player = Players.LocalPlayer

local TEST_HOLD = script:GetAttribute("TestHold") == true

--[[
	Longer than it used to be (5.5 s), on purpose: a join that hit the old
	deadline dropped the player into a half-streamed world with its trees,
	creatures and bag still downloading. It still continues the moment
	everything is in; the deadline only bounds a slow join.
]]
local TIMING = {
	minimum = 0.9, -- never a flash: the title is up at least this long
	deadline = if TEST_HOLD then math.huge else 20, -- continue whatever is still loading
	fill = 0.15, -- the bar's run to full once continuing
	fade = 0.35,
	hardCap = if TEST_HOLD then math.huge else 21.5, -- destroyed now even if something above went wrong
	waitInventory = 4.0, -- the hotbar is essential, but the server is not
	-- Nor an essential running longer than this. At join even a cached image
	-- can take ~2.5 s to come back.
	slowEssential = 6.0,
	slowJob = 3.0, -- a tier-2 job running longer is not waited for
	ownGrace = 2.5, -- tier 2 is waited for at most this long after the rest
	settle = 0.12, -- after the world is in: a few frames to draw it once
}

-- How far round the spawn point the world has to be in, studs: the chunk
-- the player stands in and the ring round it.
local WORLD_RADIUS = 160

-- How much of the player's view the server must have built (the player
-- attribute TerrainLoaded, ChunkStreaming) before the screen goes. Nearest
-- first, so 0.8 is the ground they can see well and most of the horizon.
local TERRAIN_TARGET = 0.8

-- The biome a player starts in when the server has not said yet: the open
-- world's spawn (TerrainConfig.SpawnBiome), and an island's look.
local SPAWN_BIOME = "Plains"

-- The bar's time floor tops out here; the last stretch is the run to full.
local FLOOR_MAX = 0.9
local REAL_MAX = 0.97

local function elapsed(): number
	return os.clock() - START
end

for _, name in ipairs({ "EmulateTouch", "EmulateViewport" }) do
	local value = script:GetAttribute(name)
	if value ~= nil then
		player:SetAttribute(name, value)
	end
end
local TEST_STALL = tonumber(script:GetAttribute("TestStall"))

-- ---------------------------------------------------------------------------
-- Colours and fonts that need no download
-- ---------------------------------------------------------------------------

local rgb = Color3.fromRGB
local COLOR = {
	skyTop = rgb(9, 10, 30),
	skyMid = rgb(30, 30, 78),
	skyLow = rgb(84, 58, 112),
	horizon = rgb(255, 168, 118),
	hillFar = rgb(44, 38, 92),
	hillNear = rgb(20, 24, 52),
	star = rgb(255, 246, 214),
	title = rgb(255, 238, 186),
	titleLow = rgb(255, 184, 92),
	shadow = rgb(14, 10, 30),
	groove = rgb(46, 26, 14),
	grooveEdge = rgb(43, 24, 16),
	fill = rgb(255, 206, 92),
	text = rgb(246, 236, 214),
	textDim = rgb(190, 182, 214),
	outline = rgb(14, 10, 30),
}

local FONT = {
	heading = Font.new("rbxasset://fonts/families/HighwayGothic.json", Enum.FontWeight.Bold),
	body = Font.new("rbxasset://fonts/families/SourceSansPro.json", Enum.FontWeight.SemiBold),
}

local TIPS = {
	desktop = {
		"Press E to open your bag.",
		"Z, X, V and F cast your abilities.",
		"Tab opens your quests and the bestiary.",
		"Make a wish at the Starfall Shrine for new aspects.",
		"Wings let you fly: double-tap jump.",
	},
	mobile = {
		"Tap Bag to open your inventory.",
		"Your ability buttons sit beside ATTACK.",
		"Menu opens your quests and the bestiary.",
		"Make a wish at the Starfall Shrine for new aspects.",
	},
}

local STATUS = {
	interface = "Loading the interface",
	animations = "Loading animations",
	effects = "Loading effects",
	tools = "Loading tools",
	["your hotbar"] = "Loading your gear",
	["your wings"] = "Loading your wings",
	["your abilities"] = "Loading your abilities",
	["weapon effects"] = "Loading weapon effects",
	["your character"] = "Dressing your character",
	["the world"] = "Building the village",
	["the village"] = "Lighting the Starfall Shrine",
	["your inventory"] = "Unpacking your inventory",
	["the ground"] = "Laying the ground",
	["its plants"] = "Growing the trees",
	["its creatures"] = "Waking the creatures",
}

-- ---------------------------------------------------------------------------
-- The screen
-- ---------------------------------------------------------------------------

local gui = Instance.new("ScreenGui")
gui.Name = "LoadingScreen"
gui.IgnoreGuiInset = true
gui.ScreenInsets = Enum.ScreenInsets.None
gui.ResetOnSpawn = false
gui.DisplayOrder = 1000
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling

-- The device area: the whole screen, or the emulated phone inside it.
local root = Instance.new("Frame")
root.Name = "Root"
root.AnchorPoint = Vector2.new(0.5, 0.5)
root.Position = UDim2.fromScale(0.5, 0.5)
root.Size = UDim2.fromScale(1, 1)
-- White, so the gradient below is the colour (a UIGradient multiplies).
root.BackgroundColor3 = Color3.new(1, 1, 1)
root.BorderSizePixel = 0
root.ClipsDescendants = true
root.Parent = gui

local sky = Instance.new("UIGradient")
sky.Rotation = 90
sky.Color = ColorSequence.new({
	ColorSequenceKeypoint.new(0, COLOR.skyTop),
	ColorSequenceKeypoint.new(0.55, COLOR.skyMid),
	ColorSequenceKeypoint.new(1, COLOR.skyLow),
})
sky.Parent = root

-- Everything that fades at the end, with its resting transparency.
local fadeTargets = {}
local function fades(object: Instance, property: string)
	table.insert(fadeTargets, { object, property, object[property] })
end

-- A warm glow behind the hills.
local glow = Instance.new("Frame")
glow.Name = "Horizon"
glow.AnchorPoint = Vector2.new(0, 1)
glow.Position = UDim2.fromScale(0, 1)
glow.Size = UDim2.fromScale(1, 0.42)
glow.BackgroundColor3 = COLOR.horizon
glow.BorderSizePixel = 0
glow.ZIndex = 0
glow.Parent = root
local glowFade = Instance.new("UIGradient")
glowFade.Rotation = 90
glowFade.Transparency = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 1),
	NumberSequenceKeypoint.new(0.7, 0.72),
	NumberSequenceKeypoint.new(1, 0.55),
})
glowFade.Parent = glow
fades(glow, "BackgroundTransparency")

-- Stars, and the odd falling one, behind everything.
local starLayer = Instance.new("Frame")
starLayer.Name = "Stars"
starLayer.BackgroundTransparency = 1
starLayer.Size = UDim2.fromScale(1, 1)
starLayer.ZIndex = 1
starLayer.Parent = root

-- Stepped voxel hills along the bottom: two rows of columns.
local function hills(name: string, color: Color3, columns: number, base: number, amplitude: number, seed: number, z: number)
	local layer = Instance.new("Frame")
	layer.Name = name
	layer.BackgroundTransparency = 1
	layer.Size = UDim2.fromScale(1, 1)
	layer.ZIndex = z
	layer.Parent = root
	local width = 1 / columns
	for index = 0, columns - 1 do
		local x = index / columns
		local height = base
			+ amplitude * (0.55 * math.sin(x * 9.1 + seed) + 0.3 * math.sin(x * 23.7 + seed * 2.3) + 0.15 * math.sin(x * 51 + seed))
		-- Snap to steps, so the silhouette reads as blocks.
		height = math.floor(height / 0.018 + 0.5) * 0.018
		local column = Instance.new("Frame")
		column.AnchorPoint = Vector2.new(0, 1)
		column.Position = UDim2.fromScale(x, 1)
		column.Size = UDim2.new(width, 1, height, 0)
		column.BackgroundColor3 = color
		column.BorderSizePixel = 0
		column.ZIndex = z
		column.Parent = layer
		fades(column, "BackgroundTransparency")
	end
	return layer
end

local function text(parent: Instance, name: string, font: Font, size: number, color: Color3): TextLabel
	local label = Instance.new("TextLabel")
	label.Name = name
	label.BackgroundTransparency = 1
	label.FontFace = font
	label.TextSize = size
	label.TextColor3 = color
	label.Text = ""
	label.ZIndex = 6
	label.Parent = parent
	return label
end

local function outline(label: TextLabel, thickness: number)
	local stroke = Instance.new("UIStroke")
	stroke.Color = COLOR.outline
	stroke.Thickness = thickness
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
	stroke.Parent = label
	return stroke
end

-- The centre column: title, island, bar. Sized in its own units and scaled
-- to fit the device.
local COLUMN_SIZE = Vector2.new(560, 470)

local column = Instance.new("Frame")
column.Name = "Column"
column.AnchorPoint = Vector2.new(0.5, 0.5)
column.Position = UDim2.fromScale(0.5, 0.46)
column.Size = UDim2.fromOffset(COLUMN_SIZE.X, COLUMN_SIZE.Y)
column.BackgroundTransparency = 1
column.ZIndex = 5
column.Parent = root

local columnScale = Instance.new("UIScale")
columnScale.Parent = column

-- The island turns in here.
local viewport = Instance.new("ViewportFrame")
viewport.Name = "Island"
viewport.AnchorPoint = Vector2.new(0.5, 0)
viewport.Position = UDim2.new(0.5, 0, 0, 58)
viewport.Size = UDim2.fromOffset(COLUMN_SIZE.X, 300)
viewport.BackgroundTransparency = 1
viewport.Ambient = rgb(120, 112, 160)
viewport.LightColor = rgb(255, 228, 196)
viewport.LightDirection = Vector3.new(-0.55, -1, -0.35)
viewport.ZIndex = 5
viewport.Parent = column
fades(viewport, "ImageTransparency")

-- The title, with a hard pixel shadow under it.
local titleHolder = Instance.new("Frame")
titleHolder.Name = "Title"
titleHolder.BackgroundTransparency = 1
titleHolder.Size = UDim2.new(1, 0, 0, 76)
titleHolder.ZIndex = 6
titleHolder.Parent = column

local titleShadow = text(titleHolder, "Shadow", FONT.heading, 66, COLOR.shadow)
titleShadow.Position = UDim2.fromOffset(0, 5)
titleShadow.Size = UDim2.fromScale(1, 1)
titleShadow.Text = "BLOCKBOUND"
titleShadow.TextTransparency = 0.35
titleShadow.ZIndex = 6
fades(titleShadow, "TextTransparency")

local title = text(titleHolder, "Label", FONT.heading, 66, Color3.new(1, 1, 1))
title.Size = UDim2.fromScale(1, 1)
title.Text = "BLOCKBOUND"
title.ZIndex = 7
local titleStroke = outline(title, 4)
fades(title, "TextTransparency")
fades(titleStroke, "Transparency")
local titleGradient = Instance.new("UIGradient")
titleGradient.Rotation = 90
titleGradient.Color = ColorSequence.new(COLOR.title, COLOR.titleLow)
titleGradient.Parent = title

-- The bar: a groove and a fill, 13 texels tall at 2 pixels a texel.
local BAR_SCALE = 2
local BAR_WIDTH = 420
local BAR_Y = 372

local bar = Instance.new("ImageLabel")
bar.Name = "Bar"
bar.AnchorPoint = Vector2.new(0.5, 0)
bar.Position = UDim2.new(0.5, 0, 0, BAR_Y)
bar.Size = UDim2.fromOffset(BAR_WIDTH, 13 * BAR_SCALE)
bar.Image = ""
bar.BackgroundColor3 = COLOR.groove
bar.BorderSizePixel = 0
bar.ZIndex = 6
bar.Parent = column
local barEdge = Instance.new("UIStroke")
barEdge.Name = "PlainEdge"
barEdge.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
barEdge.Color = COLOR.grooveEdge
barEdge.Thickness = 2
barEdge.Parent = bar

-- Inside the groove (PixelUI.Grooves.bar_frame, in texels): 4 in, 3 up.
local groove = Instance.new("Frame")
groove.Name = "Groove"
groove.BackgroundTransparency = 1
groove.Position = UDim2.fromOffset(4 * BAR_SCALE, 4 * BAR_SCALE)
groove.Size = UDim2.new(1, -8 * BAR_SCALE, 1, -7 * BAR_SCALE)
groove.ZIndex = 6
groove.Parent = bar

local fill = Instance.new("ImageLabel")
fill.Name = "Fill"
fill.Size = UDim2.fromScale(0, 1)
fill.Image = ""
fill.ImageColor3 = COLOR.fill
fill.BackgroundColor3 = COLOR.fill
fill.BorderSizePixel = 0
fill.ClipsDescendants = true
fill.Visible = false
fill.ZIndex = 7
fill.Parent = groove

-- A glint running along the fill, so a slow stretch still moves.
local glint = Instance.new("Frame")
glint.Name = "Glint"
glint.BackgroundColor3 = Color3.new(1, 1, 1)
glint.BackgroundTransparency = 0.6
glint.BorderSizePixel = 0
glint.Size = UDim2.new(0, 12, 1, 0)
glint.ZIndex = 8
glint.Parent = fill

local statusRow = Instance.new("Frame")
statusRow.Name = "Status"
statusRow.AnchorPoint = Vector2.new(0.5, 0)
statusRow.BackgroundTransparency = 1
statusRow.Position = UDim2.new(0.5, 0, 0, BAR_Y + 13 * BAR_SCALE + 8)
statusRow.Size = UDim2.fromOffset(BAR_WIDTH, 22)
statusRow.ZIndex = 6
statusRow.Parent = column

local status = text(statusRow, "Label", FONT.body, 18, COLOR.text)
status.Size = UDim2.fromScale(0.8, 1)
status.TextXAlignment = Enum.TextXAlignment.Left
status.TextTruncate = Enum.TextTruncate.AtEnd
status.Text = "Loading"
local statusStroke = outline(status, 1.5)
fades(status, "TextTransparency")
fades(statusStroke, "Transparency")

local percent = text(statusRow, "Percent", FONT.heading, 19, COLOR.text)
percent.AnchorPoint = Vector2.new(1, 0)
percent.Position = UDim2.fromScale(1, 0)
percent.Size = UDim2.fromScale(0.2, 1)
percent.TextXAlignment = Enum.TextXAlignment.Right
percent.Text = "0%"
local percentStroke = outline(percent, 1.5)
fades(percent, "TextTransparency")
fades(percentStroke, "Transparency")

-- The tip sits at the bottom of the screen, over the hills.
local tipHolder = Instance.new("Frame")
tipHolder.Name = "Tip"
tipHolder.AnchorPoint = Vector2.new(0.5, 1)
tipHolder.Position = UDim2.new(0.5, 0, 1, -16)
tipHolder.Size = UDim2.fromOffset(640, 24)
tipHolder.BackgroundTransparency = 1
tipHolder.ZIndex = 6
tipHolder.Parent = root

local tipScale = Instance.new("UIScale")
tipScale.Parent = tipHolder

local tip = text(tipHolder, "Label", FONT.body, 18, COLOR.textDim)
tip.Size = UDim2.fromScale(1, 1)
local tipStroke = outline(tip, 1.5)
fades(tip, "TextTransparency")
fades(tipStroke, "Transparency")

-- ---------------------------------------------------------------------------
-- Fitting the screen
-- ---------------------------------------------------------------------------

local function deviceArea(): Vector2
	local emulated = player:GetAttribute("EmulateViewport")
	if typeof(emulated) == "Vector2" then
		return emulated
	end
	return gui.AbsoluteSize
end

local function layout()
	local area = deviceArea()
	if area.X < 2 or area.Y < 2 then
		return
	end

	if typeof(player:GetAttribute("EmulateViewport")) == "Vector2" then
		root.Size = UDim2.fromOffset(area.X, area.Y)
	else
		root.Size = UDim2.fromScale(1, 1)
	end

	-- As big as fits with a margin (room for the tip below), up to a size
	-- where the pixel bar still looks like pixel art.
	local scale = math.min((area.X - 32) / COLUMN_SIZE.X, (area.Y - 64) / COLUMN_SIZE.Y, 1.3)
	columnScale.Scale = math.max(scale, 0.35)
	tipScale.Scale = math.clamp(scale, 0.6, 1.15)
end

gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(layout)
player:GetAttributeChangedSignal("EmulateViewport"):Connect(layout)

gui.Parent = player:WaitForChild("PlayerGui")
layout()
ReplicatedFirst:RemoveDefaultLoadingScreen()

-- ---------------------------------------------------------------------------
-- State
-- ---------------------------------------------------------------------------

local device = if UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled then "mobile" else "desktop"

local queue = nil -- Shared.Loading.PreloadQueue, once Shared is here
local plan = nil
local budget = nil
local planned = false

local inventoryKnown = false
local essentialsAt = nil
-- When things happened, for the report: the first time each was seen.
local marks = {}
local function mark(name: string)
	marks[name] = marks[name] or elapsed()
end

-- The world round the spawn point (see the header).
local world = {
	character = nil, -- the character the steps below were done for
	position = nil, -- where it stood
	streamed = false,
	nearbyQueued = false,
	dressed = false, -- its appearance queued for preload
	wingsWanted = nil, -- the pair worn in the accessory column, if any
	wingsQueued = false,
	villageQueued = false, -- the whole spawn village queued (PreloadPlan:landmark)
	readyAt = nil,
}

local phase = "loading" -- "loading" -> "filling" -> "fading" -> "gone"
local phaseAt = START
local finishReason = nil
local finishedAt = nil
local shown = 0

local connections = {}
local unsubscribeInventory = nil

local Modules = {} -- Theme, PixelUI once required

local random = Random.new()

-- ---------------------------------------------------------------------------
-- The sky: stars, falling stars, hills
-- ---------------------------------------------------------------------------

local stars = {}
local function makeStars(count: number)
	for _, star in ipairs(stars) do
		star.frame:Destroy()
	end
	table.clear(stars)
	for _ = 1, count do
		local size = if random:NextNumber() < 0.15 then 4 else (if random:NextNumber() < 0.5 then 3 else 2)
		local frame = Instance.new("Frame")
		frame.AnchorPoint = Vector2.new(0.5, 0.5)
		frame.Position = UDim2.fromScale(random:NextNumber(0.01, 0.99), random:NextNumber(0.01, 0.7) ^ 1.3)
		frame.Size = UDim2.fromOffset(size, size)
		frame.BackgroundColor3 = COLOR.star
		frame.BorderSizePixel = 0
		frame.ZIndex = 1
		frame.Parent = starLayer
		table.insert(stars, {
			frame = frame,
			base = random:NextNumber(0.1, 0.55),
			speed = random:NextNumber(1.2, 3.2),
			phase = random:NextNumber(0, math.pi * 2),
		})
	end
end

-- A falling star: a short streak with a fading tail, crossing the sky.
local falling = {}
local nextFallAt = 0.4
local function launchFallingStar(now: number)
	local holder = Instance.new("Frame")
	holder.AnchorPoint = Vector2.new(1, 0.5)
	holder.BackgroundColor3 = COLOR.star
	holder.BorderSizePixel = 0
	holder.Size = UDim2.fromOffset(random:NextInteger(70, 120), 3)
	holder.Rotation = random:NextNumber(18, 32)
	holder.ZIndex = 2
	local tail = Instance.new("UIGradient")
	tail.Transparency = NumberSequence.new(1, 0)
	tail.Parent = holder
	holder.Parent = starLayer
	local fromX = random:NextNumber(0.15, 0.85)
	local fromY = random:NextNumber(0.02, 0.3)
	table.insert(falling, {
		frame = holder,
		x = fromX,
		y = fromY,
		angle = math.rad(holder.Rotation),
		born = now,
		life = random:NextNumber(0.7, 1.0),
	})
end

local function stepSky(dt: number, now: number, fade: number)
	for _, star in ipairs(stars) do
		local twinkle = 0.5 + 0.5 * math.sin(now * star.speed + star.phase)
		star.frame.BackgroundTransparency = 1 - (1 - star.base - 0.35 * twinkle) * (1 - fade)
	end

	if now - START >= nextFallAt and fade == 0 then
		nextFallAt = now - START + random:NextNumber(0.9, 1.8)
		launchFallingStar(now)
	end
	for index = #falling, 1, -1 do
		local streak = falling[index]
		local age = (now - streak.born) / streak.life
		if age >= 1 then
			streak.frame:Destroy()
			table.remove(falling, index)
		else
			local travel = age * 0.35
			streak.frame.Position = UDim2.fromScale(
				streak.x + math.cos(streak.angle) * travel,
				streak.y + math.sin(streak.angle) * travel * 1.6
			)
			-- In fast, out slow.
			local alpha = math.min(age / 0.15, 1) * (1 - age) ^ 0.7
			streak.frame.BackgroundTransparency = 1 - alpha * (1 - fade)
		end
	end
end

hills("HillsFar", COLOR.hillFar, 64, 0.2, 0.07, 1.7, 2)
hills("HillsNear", COLOR.hillNear, 40, 0.11, 0.05, 4.2, 3)
makeStars(if device == "mobile" then 40 else 80)

-- ---------------------------------------------------------------------------
-- The island
-- ---------------------------------------------------------------------------

--[[
	A floating voxel island built from plain Parts: a grassy top with a small
	hill, a tree, flowers, a pond spilling over the edge, a tapering rock
	underside, and a star crystal over the hill - the Starfall shrine in
	miniature. Seeded, so it is the same island every time. About 250 parts,
	built in one go before anything else needs the main thread.
]]

local island = Instance.new("Model")
island.Name = "Island"
local crystal = nil
local pebbles = {}

local function block(position: Vector3, size: Vector3, color: Color3, transparency: number?): Part
	local part = Instance.new("Part")
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Material = Enum.Material.SmoothPlastic
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Size = size
	part.Position = position
	part.Color = color
	part.Transparency = transparency or 0
	part.Parent = island
	return part
end

local function shade(color: Color3, amount: number): Color3
	return color:Lerp(if amount > 0 then Color3.new(1, 1, 1) else Color3.new(0, 0, 0), math.abs(amount))
end

local function buildIsland()
	local seeded = Random.new(20261116)
	local GRASS = { rgb(106, 178, 74), rgb(96, 166, 66), rgb(118, 188, 82) }
	local DIRT = rgb(134, 96, 62)
	local STONE = rgb(118, 118, 128)
	local DEEP = rgb(88, 86, 102)
	local WATER = rgb(84, 156, 232)

	local RADIUS = 5.6
	local columns = {}
	for x = -7, 7 do
		for z = -7, 7 do
			local d = math.sqrt(x * x + z * z) + seeded:NextNumber(-0.6, 0.6)
			if d <= RADIUS then
				local height = 0
				-- A hill on the back left.
				local hx, hz = x + 2, z + 2
				if hx * hx + hz * hz <= 3 then
					height = 2
				elseif hx * hx + hz * hz <= 7 then
					height = 1
				end
				local depth = math.max(1, math.floor((RADIUS - d) * 1.15 + seeded:NextNumber(0, 1.4)))
				table.insert(columns, { x = x, z = z, d = d, top = height, depth = depth })
			end
		end
	end

	-- A pond on the front right, running off the island's right edge.
	local water = {}
	local edgeX = -math.huge
	for _, c in ipairs(columns) do
		if c.z == 1 and c.top == 0 then
			edgeX = math.max(edgeX, c.x)
		end
	end
	for _, c in ipairs(columns) do
		local inPond = (c.x - 2) ^ 2 + (c.z - 2) ^ 2 <= 2.2
		local inStream = c.z == 1 and c.x >= 2
		if c.top == 0 and (inPond or inStream) then
			water[c.x .. "," .. c.z] = true
		end
	end

	local grassTops = {}
	for _, c in ipairs(columns) do
		local x, z = c.x, c.z
		local wet = water[x .. "," .. z]
		local topY = c.top
		-- The top block: grass on dirt, or water in a shallow bed.
		if wet then
			block(Vector3.new(x, topY - 0.15, z), Vector3.new(1, 0.7, 1), shade(WATER, seeded:NextNumber(-0.05, 0.08)), 0.15)
			block(Vector3.new(x, topY - 0.75, z), Vector3.new(1, 0.5, 1), DIRT)
		else
			block(Vector3.new(x, topY + 0.35, z), Vector3.new(1, 0.3, 1), GRASS[seeded:NextInteger(1, #GRASS)])
			block(Vector3.new(x, topY - 0.15, z), Vector3.new(1, 0.7, 1), shade(DIRT, seeded:NextNumber(-0.06, 0.06)))
			table.insert(grassTops, c)
		end
		-- Under it, dirt then stone, down to the column's depth, as one tall
		-- part per material (fewer parts than a cube per voxel).
		local bottom = -c.depth
		local dirtTo = math.max(bottom, -1)
		if topY - 0.5 > dirtTo then
			local height = (topY - 0.5) - dirtTo
			block(Vector3.new(x, dirtTo + height / 2, z), Vector3.new(1, height, 1), shade(DIRT, seeded:NextNumber(-0.12, 0.02)))
		end
		if dirtTo > bottom then
			local height = dirtTo - bottom
			local color = if c.depth > 3 then DEEP else STONE
			block(Vector3.new(x, bottom + height / 2, z), Vector3.new(1, height, 1), shade(color, seeded:NextNumber(-0.08, 0.06)))
		end
	end

	-- The waterfall off the edge, thinning as it falls.
	if edgeX > -math.huge then
		for step = 0, 5 do
			block(
				Vector3.new(edgeX + 0.62, -0.6 - step * 1.1, 1),
				Vector3.new(0.25, 1.1, 0.9 - step * 0.08),
				shade(WATER, step * 0.05),
				0.15 + step * 0.13
			)
		end
	end

	-- A tree on the front left.
	local trunk = rgb(116, 78, 48)
	local leaves = rgb(66, 140, 64)
	local tx, tz = -2, 2
	for y = 1, 3 do
		block(Vector3.new(tx, y, tz), Vector3.new(0.8, 1, 0.8), trunk)
	end
	block(Vector3.new(tx, 3.5, tz), Vector3.new(3, 1.6, 3), leaves)
	block(Vector3.new(tx, 4.7, tz), Vector3.new(2, 1, 2), shade(leaves, 0.08))
	block(Vector3.new(tx + 1.2, 3.1, tz + 0.4), Vector3.new(1, 1, 1.2), shade(leaves, -0.08))
	block(Vector3.new(tx - 0.6, 5.3, tz - 0.2), Vector3.new(0.8, 0.6, 0.8), shade(leaves, 0.14))

	-- A bush and some flowers on the open grass.
	block(Vector3.new(3, 0.95, -2), Vector3.new(1.2, 0.9, 1.2), rgb(78, 150, 70))
	local FLOWERS = { rgb(236, 84, 84), rgb(250, 214, 84), rgb(244, 244, 250), rgb(196, 120, 236) }
	local placed = 0
	for _, c in ipairs(grassTops) do
		if placed >= 9 then
			break
		end
		if c.top == 0 and seeded:NextNumber() < 0.28 and not (c.x == tx and c.z == tz) then
			placed += 1
			local ox, oz = seeded:NextNumber(-0.25, 0.25), seeded:NextNumber(-0.25, 0.25)
			block(Vector3.new(c.x + ox, 0.68, c.z + oz), Vector3.new(0.12, 0.36, 0.12), rgb(70, 130, 60))
			block(Vector3.new(c.x + ox, 0.9, c.z + oz), Vector3.new(0.3, 0.2, 0.3), FLOWERS[seeded:NextInteger(1, #FLOWERS)])
		end
	end

	-- The shrine: a little stone plinth on the hill, a star crystal over it.
	local plinth = rgb(214, 208, 226)
	block(Vector3.new(-2, 2.7, -2), Vector3.new(1.4, 0.4, 1.4), plinth)
	block(Vector3.new(-2, 3.1, -2), Vector3.new(0.8, 0.4, 0.8), shade(plinth, -0.1))
	crystal = block(Vector3.new(-2, 4.6, -2), Vector3.new(0.9, 0.9, 0.9), rgb(255, 214, 120))
	crystal.Material = Enum.Material.Neon

	-- Pebbles floating round the island.
	for index = 1, 3 do
		local size = 0.5 + index * 0.15
		local pebble = block(Vector3.zero, Vector3.new(size, size, size), shade(STONE, -0.05 * index))
		table.insert(pebbles, { part = pebble, radius = 7 + index * 0.8, height = -1.5 + index, speed = 0.25 + index * 0.07, phase = index * 2.1 })
	end
end

local islandBase = CFrame.new()
local camera = Instance.new("Camera")
camera.FieldOfView = 30
camera.CFrame = CFrame.lookAt(Vector3.new(0, 8.5, 27), Vector3.new(0, -0.3, 0))
camera.Parent = viewport
viewport.CurrentCamera = camera

local islandOk = pcall(buildIsland)
if islandOk then
	island.WorldPivot = islandBase
	island.Parent = viewport
else
	island:Destroy()
	island = nil
end

local function stepIsland(now: number, push: number)
	if not island then
		return
	end
	local t = now - START
	local bob = math.sin(t * 1.3) * 0.25
	island:PivotTo(CFrame.new(0, bob, 0) * CFrame.Angles(0, t * 0.32 - 0.6, 0))
	local spin = island:GetPivot()
	if crystal then
		crystal.CFrame = spin
			* CFrame.new(-2, 4.6 + math.sin(t * 2.4) * 0.18, -2)
			* CFrame.Angles(t * 1.1, t * 1.7, math.rad(45))
	end
	for _, pebble in ipairs(pebbles) do
		local a = t * pebble.speed + pebble.phase
		pebble.part.CFrame = CFrame.new(0, bob * 0.5, 0)
			* CFrame.new(math.cos(a) * pebble.radius, pebble.height + math.sin(t * 1.7 + pebble.phase) * 0.3, math.sin(a) * pebble.radius)
			* CFrame.Angles(a, a * 0.7, 0)
	end
	-- The push in at the end.
	camera.CFrame = CFrame.lookAt(Vector3.new(0, 8.5, 27 - push * 6), Vector3.new(0, -0.3, 0))
end

-- ---------------------------------------------------------------------------
-- Skinning, once Shared is here
-- ---------------------------------------------------------------------------

local skinned = false
local function skin()
	local PixelUI = Modules.PixelUI
	if skinned or not PixelUI then
		return
	end
	skinned = true

	bar.BackgroundTransparency = 1
	barEdge:Destroy()
	PixelUI.apply(bar, "bar_frame", BAR_SCALE)

	fill.BackgroundTransparency = 1
	PixelUI.apply(fill, "bar_fill", BAR_SCALE)
	fill.ImageColor3 = COLOR.fill
end

local fontsApplied = false
local function applyFonts()
	local Theme = Modules.Theme
	if fontsApplied or not (Theme and Theme.Fonts) then
		return
	end
	fontsApplied = true
	title.FontFace = Theme.Fonts.Heading
	titleShadow.FontFace = Theme.Fonts.Heading
	percent.FontFace = Theme.Fonts.Number
	status.FontFace = Theme.Fonts.BodyBold
	tip.FontFace = Theme.Fonts.Body
end

-- ---------------------------------------------------------------------------
-- The world round the spawn point
-- ---------------------------------------------------------------------------

local function wingsOn(character: Model): Instance?
	local worn = character:FindFirstChild("WornWings")
	if worn and worn:GetAttribute("ItemName") == world.wingsWanted then
		return worn
	end
	return nil
end

-- How far the server's build of the player's view has got, 0..1. Not
-- published yet: the server gets a moment after the character arrives
-- (ChunkStreaming writes it within half a second), then it is not waited on.
local function terrainLoaded(): number
	local value = player:GetAttribute("TerrainLoaded")
	if type(value) == "number" then
		return value
	end
	local since = marks.character
	return if since and elapsed() - since > 2 then 1 else 0
end

local function terrainReady(): boolean
	return terrainLoaded() >= TERRAIN_TARGET
end

-- Streams the area the character stands in, then hands its contents to the
-- plan. Runs once per character.
local function prepareWorld(character: Model)
	world.character = character
	world.streamed = false
	world.nearbyQueued = false
	world.dressed = false
	world.wingsQueued = false
	world.readyAt = nil

	local rootPart = character:WaitForChild("HumanoidRootPart", 3)
	if world.character ~= character then
		return
	end
	local position = if rootPart and rootPart:IsA("BasePart") then rootPart.Position else character:GetPivot().Position
	world.position = position

	-- The open world's village is built by the server (SpawnHub, parented
	-- only once complete). On a fresh server the first player can get here
	-- before it is: streaming would then send an empty plaza.
	local isWorld = false
	local Shared = ReplicatedStorage:FindFirstChild("Shared")
	local placeConfig = Shared and Shared:FindFirstChild("PlaceConfig")
	if placeConfig then
		local ok, PlaceConfig = pcall(require, placeConfig)
		isWorld = ok and type(PlaceConfig.isWorld) == "function" and PlaceConfig.isWorld()
	end
	if isWorld then
		while not workspace:FindFirstChild("StarfallHub") and elapsed() < TIMING.deadline do
			task.wait(0.05)
		end
		mark("hub")
		-- Start on the village's meshes with what has arrived so far; the
		-- pass after streaming adds only what this one did not have.
		if plan and world.character == character then
			pcall(plan.nearby, plan, position, WORLD_RADIUS, "the world")
		end
	end

	if workspace.StreamingEnabled then
		local ok, err = pcall(player.RequestStreamAroundAsync, player, position, TIMING.deadline)
		if not ok then
			warn("[LoadingScreen] streaming request failed:", err)
		end
	end

	-- Then until the area stops filling in: terrain chunks still being
	-- generated, the last of the village arriving.
	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { character }
	local last = -1
	while elapsed() < TIMING.deadline and world.character == character do
		local count = #workspace:GetPartBoundsInRadius(position, WORLD_RADIUS, params)
		-- Stable only counts once the server has built the ground round the
		-- player: before that a quiet moment is just the next chunk building.
		if count == last and count > 0 and terrainReady() then
			break
		end
		last = count
		task.wait(0.2)
	end
	marks.nearbyParts = last

	if world.character == character then
		world.streamed = true
		mark("streamed")
	end
end

-- Each frame while loading: queue what the world steps have made ready.
local function stepWorld()
	local character = player.Character
	if not character then
		return
	end
	mark("character")
	if world.character ~= character then
		task.spawn(prepareWorld, character)
		return
	end
	if not plan then
		return
	end

	if terrainReady() then
		mark("terrain")
	end

	-- The spawn village, all of it and not only what is near the spawn
	-- point: the wishing shrine, the merchant, the Shopkeeper and their
	-- stalls. A Persistent model, so it arrives whole. Held for to the
	-- deadline, never written off as slow.
	if not world.villageQueued then
		local hub = workspace:FindFirstChild("StarfallHub")
		if hub then
			world.villageQueued = true
			local ok, found = pcall(plan.landmark, plan, hub, "the village")
			if ok then
				marks.villageAssets = found
			end
		end
	end

	if world.streamed and not world.nearbyQueued then
		world.nearbyQueued = true
		local ok, found = pcall(plan.nearby, plan, world.position, WORLD_RADIUS, "the world")
		if ok then
			marks.nearbyAssets = found
		end
	end

	if not world.dressed and player:HasAppearanceLoaded() then
		world.dressed = true
		mark("appearance")
		pcall(plan.character, plan, character, "your character")
	end

	if world.wingsWanted and not world.wingsQueued then
		local worn = wingsOn(character)
		if worn then
			world.wingsQueued = true
			mark("wings")
			pcall(plan.character, plan, worn, "your wings")
		end
	end
end

-- The world steps, in the order the bar counts them.
local function worldSteps(): (number, number)
	local done = 0
	if player.Character then
		done += 1
	end
	-- The terrain counts as a step and a half, in proportion.
	done += math.min(terrainLoaded() / TERRAIN_TARGET, 1) * 1.5
	if world.streamed then
		done += 1
	end
	if world.dressed then
		done += 1
	end
	if not world.wingsWanted or world.wingsQueued then
		done += 1
	end
	return done, 5.5
end

local function worldReady(): boolean
	local done, total = worldSteps()
	if done < total or not world.nearbyQueued or not terrainReady() then
		world.readyAt = nil
		return false
	end
	world.readyAt = world.readyAt or os.clock()
	return os.clock() - world.readyAt >= TIMING.settle
end

-- ---------------------------------------------------------------------------
-- Progress
-- ---------------------------------------------------------------------------

local function essentialsDone(): boolean
	if not (planned and queue) then
		return false
	end
	-- An essential stuck this long (an asset failing or crawling) is not
	-- waited for either; it carries on loading underneath.
	if queue:waitingOn(1, TIMING.slowEssential) > 0 then
		return false
	end
	if not inventoryKnown and elapsed() < TIMING.waitInventory then
		return false
	end
	return worldReady()
end

-- Tier 2 (the player's own effects) is waited for while it is moving, and at
-- most ownGrace once everything else is in.
local function ownDone(): boolean
	if queue:waitingOn(2, TIMING.slowJob) == 0 then
		return true
	end
	return essentialsAt ~= nil and elapsed() - essentialsAt >= TIMING.ownGrace
end

local function targetProgress(): number
	local floor = FLOOR_MAX * math.clamp(elapsed() / TIMING.deadline, 0, 1)
	local real = 0
	if queue and planned then
		local done, total = queue:progress(2)
		local assets = if total > 0 then done / total else 0
		local stepsDone, steps = worldSteps()
		real = (assets * 0.7 + stepsDone / steps * 0.3) * REAL_MAX
	end
	return math.max(floor, real)
end

local lastStatusAt = 0
local function statusText(): string
	if essentialsAt then
		return "Ready!"
	end
	if queue and planned and queue:remaining(1) == 0 then
		if not player.Character then
			return "Finding your spawn"
		end
		if not terrainReady() then
			return string.format("Building the world %d%%", math.floor(terrainLoaded() * 100 + 0.5))
		end
		if not world.streamed then
			return "Building the village"
		end
		if not world.dressed then
			return "Dressing your character"
		end
		if world.wingsWanted and not world.wingsQueued then
			return "Fitting your wings"
		end
	end
	local job = queue and queue.current
	if job and job.state == "running" then
		return STATUS[job.label] or ("Loading " .. tostring(job.label))
	end
	return "Loading"
end

local function setProgress(value: number)
	shown = math.clamp(value, shown, 1)
	fill.Visible = shown > 0.005
	fill.Size = UDim2.fromScale(shown, 1)
	percent.Text = string.format("%d%%", math.floor(shown * 100 + 0.5))
end

-- ---------------------------------------------------------------------------
-- Continuing
-- ---------------------------------------------------------------------------

-- The engine's own download queue, shared with every other script: how
-- crowded it got while the screen was up. And the longest frame, since a
-- main thread busy with start-up delays every PreloadAsync's return.
local engineQueuePeak = 0
local longestFrame = 0
local frames = 0
local gameLoadedAt = if game:IsLoaded() then 0 else nil
if not gameLoadedAt then
	task.spawn(function()
		game.Loaded:Wait()
		gameLoadedAt = elapsed()
	end)
end

-- The three slowest jobs so far, finished or not: what to look at when the
-- deadline is what ended the screen.
local function slowest(): string
	if not queue then
		return ""
	end
	local now = os.clock()
	local list = {}
	for _, job in pairs(queue.jobs) do
		if job.startedAt and job.tier <= 2 then
			table.insert(list, { job = job, took = (job.finishedAt or now) - job.startedAt })
		end
	end
	table.sort(list, function(a, b)
		return a.took > b.took
	end)
	local parts = {}
	for index = 1, math.min(3, #list) do
		local job = list[index].job
		local key = if typeof(job.key) == "Instance" then job.key.Name else string.sub(tostring(job.key), 1, 36)
		table.insert(parts, string.format("%s %.2fs%s", key, list[index].took, if job.state == "done" then "" else "+"))
	end
	return table.concat(parts, ", ")
end

local function report(): string
	local doneJobs, jobs, extrasDone, extras = 0, 0, 0, 0
	if queue then
		local _, _, d, j = queue:progress(2)
		doneJobs, jobs = d, j
		local _, _, d3, j3 = queue:progress(3)
		extrasDone, extras = d3 - d, j3 - j
	end
	local markParts = {}
	for _, name in ipairs({ "inventory", "loadout", "biome", "character", "hub", "terrain", "streamed", "appearance", "wings" }) do
		if marks[name] then
			table.insert(markParts, string.format("%s %.2fs", name, marks[name]))
		end
	end
	return string.format(
		"device=%s join=%.2fs ready=%s finish=%.2fs(%s) gone=%.2fs terrain=%.2f screenJobs=%d/%d extras=%d/%d nearbyParts=%s nearbyAssets=%s villageAssets=%s wingsWanted=%s assetsOk=%d failed=%d engineQueuePeak=%d gameLoaded=%s frames=%d longestFrame=%.0fms marks=[%s] slowest=[%s]",
		device,
		JOIN_TIME,
		if essentialsAt then string.format("%.2fs", essentialsAt) else "never",
		finishedAt or -1,
		tostring(finishReason),
		elapsed(),
		terrainLoaded(),
		doneJobs,
		jobs,
		extrasDone,
		extras,
		tostring(marks.nearbyParts),
		tostring(marks.nearbyAssets),
		tostring(marks.villageAssets),
		tostring(world.wingsWanted),
		queue and queue.loaded or 0,
		queue and queue.failed or 0,
		engineQueuePeak,
		if gameLoadedAt then string.format("%.2fs", gameLoadedAt) else "no",
		frames,
		longestFrame * 1000,
		table.concat(markParts, ", "),
		slowest()
	)
end

local backgroundStarted = false
local function startBackground()
	if backgroundStarted or not (queue and plan and planned) then
		return
	end
	backgroundStarted = true

	queue:setWorkers(budget.backgroundWorkers)
	queue:setReserve(0)
	plan:background()
	queue:setMaxTier(4)

	print(string.format("[LoadingScreen] background: %d jobs left to load", queue:remaining(4)))

	local watch
	watch = queue.Progressed:Connect(function()
		if queue:remaining(4) == 0 then
			watch:Disconnect()
			print(string.format(
				"[LoadingScreen] background finished %.2fs after start: %d assets ok, %d failed",
				elapsed(),
				queue.loaded,
				queue.failed
			))
		end
	end)
end

local function gone()
	if phase == "gone" then
		return
	end
	phase = "gone"

	for _, connection in ipairs(connections) do
		connection:Disconnect()
	end
	if unsubscribeInventory then
		unsubscribeInventory()
	end
	gui:Destroy()

	local line = report()
	player:SetAttribute("LoadingReport", line)
	player:SetAttribute("LoadingScreenDone", true)
	print("[LoadingScreen] " .. line)

	startBackground()
end

local function proceed(reason: string)
	if phase ~= "loading" then
		return
	end
	phase = "filling"
	phaseAt = os.clock()
	finishReason = reason
	finishedAt = elapsed()
end

-- The bar's own parts join the fade once they are skinned.
local function collectBarFade()
	for _, object in ipairs({ bar, fill }) do
		fades(object, "BackgroundTransparency")
		fades(object, "ImageTransparency")
	end
	fades(glint, "BackgroundTransparency")
	if barEdge.Parent then
		fades(barEdge, "Transparency")
	end
	fades(root, "BackgroundTransparency")
end

-- ---------------------------------------------------------------------------
-- The frame loop
-- ---------------------------------------------------------------------------

local function step(dt: number)
	local now = os.clock()
	local t = now - START
	engineQueuePeak = math.max(engineQueuePeak, ContentProvider.RequestQueueSize)
	if phase == "loading" then
		frames += 1
		longestFrame = math.max(longestFrame, dt)
	end

	-- Alive: the title breathes, the glint runs, the island turns.
	titleHolder.Position = UDim2.fromOffset(0, math.sin(t * 2) * 3)
	glint.Position = UDim2.new((t * 0.8) % 1.5 - 0.25, 0, 0, 0)

	if phase == "loading" then
		stepWorld()
		if not essentialsAt and essentialsDone() then
			essentialsAt = elapsed()
			-- The worker held back for late essentials has nothing left to wait
			-- for, and the extras may start: before now they would only have
			-- crowded the engine's download queue ahead of what is on screen.
			if queue then
				queue:setReserve(0)
				queue:setMaxTier(3)
			end
		end
		if t >= TIMING.deadline then
			proceed("deadline")
		elseif t >= TIMING.minimum and essentialsAt and ownDone() and not TEST_HOLD then
			proceed("loaded")
		end
	end

	if phase == "loading" then
		local target = targetProgress()
		setProgress(shown + (target - shown) * (1 - math.exp(-dt * 9)))
		if now - lastStatusAt > 0.12 then
			lastStatusAt = now
			status.Text = statusText()
		end
		stepSky(dt, now, 0)
		stepIsland(now, 0)
	elseif phase == "filling" then
		local a = math.clamp((now - phaseAt) / TIMING.fill, 0, 1)
		setProgress(shown + (1 - shown) * a)
		status.Text = "Ready!"
		stepSky(dt, now, 0)
		stepIsland(now, 0)
		if a >= 1 then
			phase = "fading"
			phaseAt = now
			collectBarFade()
		end
	elseif phase == "fading" then
		local a = math.clamp((now - phaseAt) / TIMING.fade, 0, 1)
		local eased = a * a * (3 - 2 * a)
		for _, target in ipairs(fadeTargets) do
			local object, property, base = target[1], target[2], target[3]
			object[property] = base + (1 - base) * eased
		end
		columnScale.Scale *= 1 + 0.1 * dt / TIMING.fade -- a slight push in
		stepSky(dt, now, eased)
		stepIsland(now, eased)
		if a >= 1 then
			gone()
		end
	end
end

table.insert(connections, RunService.RenderStepped:Connect(function(dt)
	local ok, err = pcall(step, dt)
	if not ok then
		warn("[LoadingScreen] frame step failed, leaving now:", err)
		gone()
	end
end))

-- Independent of the frame loop: if rendering stalls, the clock still wins.
if TIMING.deadline < math.huge then
	task.delay(TIMING.deadline, function()
		proceed("deadline")
	end)
end
if TIMING.hardCap < math.huge then
	task.delay(TIMING.hardCap, function()
		if phase ~= "gone" then
			warn("[LoadingScreen] hard cap reached in phase " .. phase .. "; removing the screen")
			gone()
		end
	end)
end

-- ---------------------------------------------------------------------------
-- Booting the preload, once Shared has replicated
-- ---------------------------------------------------------------------------

local function watchInventory(Shared: Instance)
	local ok, InventoryMirror = pcall(function()
		return require(Shared:WaitForChild("Inventory"):WaitForChild("InventoryMirror"))
	end)
	if not ok then
		inventoryKnown = true
		return
	end

	local function apply(snapshot)
		if phase == "gone" then
			return
		end
		inventoryKnown = true
		mark("inventory")
		local worn = plan:inventory(snapshot)
		if worn ~= world.wingsWanted then
			world.wingsWanted = worn
			world.wingsQueued = false
		end
	end

	unsubscribeInventory = InventoryMirror.onChanged(apply)
	local current = InventoryMirror.get()
	if next(current) ~= nil then
		apply(current)
	end
end

local function watchAbilities()
	local function apply()
		if phase == "gone" then
			return
		end
		local value = player:GetAttribute("AbilityLoadout")
		if type(value) == "string" and value ~= "" then
			mark("loadout")
			plan:abilities(string.split(value, ","))
		end
	end
	table.insert(connections, player:GetAttributeChangedSignal("AbilityLoadout"):Connect(apply))
	apply()
end

local function boot()
	local Shared = ReplicatedStorage:WaitForChild("Shared", TIMING.deadline)
	if not Shared then
		warn("[LoadingScreen] ReplicatedStorage.Shared did not arrive; nothing preloaded")
		return
	end

	local UI = Shared:WaitForChild("UI")
	local Loading = Shared:WaitForChild("Loading")
	local PreloadQueue = require(Loading:WaitForChild("PreloadQueue"))
	local PreloadPlan = require(Loading:WaitForChild("PreloadPlan"))
	Modules.Theme = require(UI:WaitForChild("Theme"))
	Modules.PixelUI = require(UI:WaitForChild("PixelUI"))

	device = PreloadPlan.device()
	budget = PreloadPlan.Budgets[device]
	queue = PreloadQueue.new(budget.workers)
	plan = PreloadPlan.new(queue, device)

	if device == "mobile" and #stars > 40 then
		makeStars(40)
	end
	local tips = TIPS[device]
	tip.Text = tips[random:NextInteger(1, #tips)]
	if device == "mobile" then
		status.TextSize = 20
	end

	if TEST_STALL then
		queue:add({ key = "test:stall", label = "interface", holdScreen = true, run = function()
			task.wait(TEST_STALL)
		end }, tonumber(script:GetAttribute("TestStallTier")) or 1)
	end

	plan:essentials()

	-- Re-skin the moment the art is in; the fonts the same way.
	local function check()
		local atlas = Modules.Theme.Pixel and plan:owner(Modules.Theme.Pixel.Atlas)
		if not atlas or atlas.state == "done" then
			skin()
		end
		local fonts = queue:get("fonts")
		if not fonts or fonts.state == "done" then
			applyFonts()
		end
	end
	table.insert(connections, queue.Progressed:Connect(check))
	check()

	-- The biome the player starts in: its ground and plants with the
	-- essentials, its creatures with their own things. Again if the server
	-- names a different one while the screen is up.
	local biomesQueued = {}
	local function queueBiome(name)
		if type(name) ~= "string" or name == "" or biomesQueued[name] then
			return
		end
		biomesQueued[name] = true
		mark("biome")
		local ok, err = pcall(plan.biome, plan, name)
		if not ok then
			warn("[LoadingScreen] could not plan the " .. name .. " preload:", err)
		end
	end
	queueBiome(player:GetAttribute("Biome") or SPAWN_BIOME)
	table.insert(connections, player:GetAttributeChangedSignal("Biome"):Connect(function()
		if phase == "loading" then
			queueBiome(player:GetAttribute("Biome"))
		end
	end))

	task.spawn(watchInventory, Shared)
	task.spawn(watchAbilities)
	-- Queued now, started once the essentials are in (see step).
	plan:firstPass()
	planned = true

	-- The screen beat the boot (a very slow join): straight to background.
	if phase == "gone" then
		startBackground()
	end
end

task.spawn(function()
	local ok, err = pcall(boot)
	if not ok then
		warn("[LoadingScreen] preload did not start:", err)
		planned = true -- nothing to wait for: the screen continues on time
	end
end)
