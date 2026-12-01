--[[
	BiomeScroll

	An old parchment scroll that unrolls under the hotbar when the player walks
	into a new biome (or onto an island plot): the name, a line of flavour, and
	the Defense the place recommends - left off where none is (Plains). Advice
	only - the numbers are
	Shared.Combat.BiomeProgression's and change nothing in combat. The player's
	own Defense is on the shield beside the armour slot (InventoryLayout).

	The art is one pixel sheet (assets/pixel-ui/sprites/biome_scroll.png, built
	by assets/pixel-ui/source/build_biome_scroll.ps1, group upload): the paper,
	and a rolled end drawn twice. The paper is cut in three - its two torn ends
	and as much of its middle as the writing needs - so the scroll is only as
	wide as what is written on it. It sits still behind a mask that widens from
	the middle while the rolls ride the mask's edges, so the sheet comes off
	them. The writing only appears once the scroll is fully open, and is gone
	before it rolls back up.

	World: follows the Biome attribute PlayerBiome publishes (a biome must
	already hold two samples there), and only the biome: walking onto a beach,
	a lake or another landform of the same biome shows nothing. Crimson to
	Plains shows Plains; Snow to Corruption shows Corruption. A biome announced
	in the last REPEAT_SECONDS is not announced again, so walking a border does
	not flap.
	Island: the plot under the player (IslandPlots), named after its owner.
	The biome or plot the player joins in is not announced, only one they
	walk into after it.

	QA: set the LocalPlayer attribute BiomeScrollTest to a biome name (or
	"Island") to show it now, cooldown or not.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local ContentProvider = game:GetService("ContentProvider")
local TextService = game:GetService("TextService")

local player = Players.LocalPlayer

local Shared = ReplicatedStorage:WaitForChild("Shared")
local UI = Shared:WaitForChild("UI")
local Theme = require(UI:WaitForChild("Theme"))
local PixelUI = require(UI:WaitForChild("PixelUI"))
local Responsive = require(UI:WaitForChild("Responsive"))
local Sounds = require(Shared:WaitForChild("Audio"):WaitForChild("Sounds"))
local LoadingGate = require(Shared:WaitForChild("Loading"):WaitForChild("LoadingGate"))
local BiomeProgression = require(Shared:WaitForChild("Combat"):WaitForChild("BiomeProgression"))
local isIsland = require(Shared:WaitForChild("PlaceConfig")).isIsland()

-- ---------------------------------------------------------------------------
-- Tuning
-- ---------------------------------------------------------------------------

local SHEET = "rbxassetid://104548691101291"
local SCALE = 3 -- screen pixels per texel, as the rest of the pixel kit

-- Rects on the sheet, in texels. The paper's two ends (CAP wide each) are
-- always drawn; its middle is cropped to fit.
local PAPER_SIZE = Vector2.new(168, 44)
local CAP = 14
local ROLL_OFFSET, ROLL_SIZE = Vector2.new(172, 0), Vector2.new(12, 56)
-- How far the paper tucks under each roll when open.
local TUCK = 3 * SCALE

local PAPER_H = PAPER_SIZE.Y * SCALE
local ROLL_W, ROLL_H = ROLL_SIZE.X * SCALE, ROLL_SIZE.Y * SCALE
-- Clear paper between the writing and each roll, in screen pixels.
local MARGIN = 26
local MIN_TEXELS = CAP * 2 + 24

local REPEAT_SECONDS = 90
local HOLD_SECONDS = 4.2
-- A newer biome may cut the hold short, but not before this.
local MIN_HOLD = 1.4
local TOP_GAP = 12

-- Old ink on old paper.
local INK = Color3.fromRGB(56, 34, 18)
local INK_SOFT = Color3.fromRGB(86, 56, 30)

local CAPTION_FONT, CAPTION_SIZE = Theme.Fonts.BodyBold, 12
local TITLE_FONT, TITLE_SIZE = Theme.Fonts.Heading, 30
local EPITHET_FONT, EPITHET_SIZE = Theme.Fonts.Body, 13
local ROW_FONT, ROW_SIZE = Theme.Fonts.BodyBold, 14
local SHIELD_SCALE = 1.5
local ROW_GAP = 6

-- Each title's ink, already faded towards the sepia.
local ACCENT = {
	Plains = Color3.fromRGB(70, 104, 40),
	Desert = Color3.fromRGB(140, 90, 30),
	Snow = Color3.fromRGB(52, 86, 120),
	Hallow = Color3.fromRGB(120, 60, 118),
	Crimson = Color3.fromRGB(132, 26, 26),
	Corruption = Color3.fromRGB(80, 44, 110),
	Island = Color3.fromRGB(36, 94, 104),
	LushHollow = Color3.fromRGB(56, 100, 44),
	MushroomGrotto = Color3.fromRGB(40, 70, 132),
	GlacialRift = Color3.fromRGB(46, 96, 132),
	MagmaDepths = Color3.fromRGB(150, 62, 24),
	PrismaticGeode = Color3.fromRGB(116, 60, 140),
	StarfallHollow = Color3.fromRGB(52, 60, 128),
}

-- ---------------------------------------------------------------------------
-- Building
-- ---------------------------------------------------------------------------

local function tween(instance, seconds, goal, style, direction)
	local t = TweenService:Create(
		instance,
		TweenInfo.new(seconds, style or Enum.EasingStyle.Quad, direction or Enum.EasingDirection.Out),
		goal
	)
	t:Play()
	return t
end

local function sprite(parent, name, offset, size, z)
	local image = Instance.new("ImageLabel")
	image.Name = name
	image.BackgroundTransparency = 1
	image.BorderSizePixel = 0
	image.Image = SHEET
	image.ImageRectOffset = offset
	image.ImageRectSize = size
	image.ResampleMode = Enum.ResamplerMode.Pixelated
	image.Size = UDim2.fromOffset(size.X * SCALE, size.Y * SCALE)
	image.ZIndex = z
	image.Parent = parent
	return image
end

local function label(parent, name, font, size, color, order)
	local t = Instance.new("TextLabel")
	t.Name = name
	t.BackgroundTransparency = 1
	t.FontFace = font
	t.TextSize = size
	t.TextColor3 = color
	t.AutomaticSize = Enum.AutomaticSize.XY
	t.Size = UDim2.new()
	t.LayoutOrder = order or 0
	t.ZIndex = 4
	t.Text = ""
	t.Parent = parent
	return t
end

-- Unscaled width of a line of text, so UIScale and the HUD scale stay out of it.
local function textWidth(text, font, size)
	local params = Instance.new("GetTextBoundsParams")
	params.Text = text
	params.Font = font
	params.Size = size
	params.Width = 4000
	local ok, bounds = pcall(TextService.GetTextBoundsAsync, TextService, params)
	return if ok then bounds.X else #text * size * 0.7
end

local screen = Instance.new("ScreenGui")
screen.Name = "BiomeScroll"
screen.ResetOnSpawn = false
screen.IgnoreGuiInset = true
screen.DisplayOrder = 6
screen.Enabled = false
screen.Parent = player:WaitForChild("PlayerGui")

local canvas = Responsive.canvas(screen)

local root = Instance.new("Frame")
root.Name = "Scroll"
root.AnchorPoint = Vector2.new(0.5, 0)
root.BackgroundTransparency = 1
root.Size = UDim2.fromOffset(PAPER_SIZE.X * SCALE + ROLL_W * 2, ROLL_H)
root.Parent = canvas

local pop = Instance.new("UIScale")
pop.Parent = root

-- Under the hotbar, which runs along the top of the screen.
Responsive.bind(function()
	local top = math.max(Responsive.topbarBottom(), Responsive.hotbarBottom() or 0)
	root.Position = UDim2.new(0.5, 0, 0, top / Responsive.hudScale() + TOP_GAP)
end)

local reveal = Instance.new("Frame")
reveal.Name = "Reveal"
reveal.BackgroundTransparency = 1
reveal.AnchorPoint = Vector2.new(0.5, 0.5)
reveal.Position = UDim2.fromScale(0.5, 0.5)
reveal.Size = UDim2.fromOffset(0, PAPER_H)
reveal.ClipsDescendants = true
reveal.ZIndex = 2
reveal.Parent = root

-- The paper, as wide as the current writing: left end, cropped middle, right end.
local sheet = Instance.new("Frame")
sheet.Name = "Paper"
sheet.BackgroundTransparency = 1
sheet.AnchorPoint = Vector2.new(0.5, 0.5)
sheet.Position = UDim2.fromScale(0.5, 0.5)
sheet.ZIndex = 2
sheet.Parent = reveal

local leftEnd = sprite(sheet, "LeftEnd", Vector2.new(0, 0), Vector2.new(CAP, PAPER_SIZE.Y), 2)
local middle = sprite(sheet, "Middle", Vector2.new(CAP, 0), Vector2.new(1, PAPER_SIZE.Y), 2)
middle.Position = UDim2.fromOffset(CAP * SCALE, 0)
local rightEnd = sprite(sheet, "RightEnd", Vector2.new(PAPER_SIZE.X - CAP, 0), Vector2.new(CAP, PAPER_SIZE.Y), 2)
rightEnd.AnchorPoint = Vector2.new(1, 0)
rightEnd.Position = UDim2.fromScale(1, 0)

local paperW = MIN_TEXELS * SCALE

local function setPaperTexels(texels)
	local middleTexels = texels - CAP * 2
	-- The middle of the sheet's middle, so the stains stay centred.
	local spare = (PAPER_SIZE.X - CAP * 2) - middleTexels
	middle.ImageRectOffset = Vector2.new(CAP + spare // 2, 0)
	middle.ImageRectSize = Vector2.new(middleTexels, PAPER_SIZE.Y)
	middle.Size = UDim2.fromOffset(middleTexels * SCALE, PAPER_H)
	paperW = texels * SCALE
	sheet.Size = UDim2.fromOffset(paperW, PAPER_H)
end
setPaperTexels(MIN_TEXELS)

local rollLeft = sprite(root, "RollLeft", ROLL_OFFSET, ROLL_SIZE, 5)
local rollRight = sprite(root, "RollRight", ROLL_OFFSET, ROLL_SIZE, 5)
for _, roll in ipairs({ rollLeft, rollRight }) do
	roll.AnchorPoint = Vector2.new(0.5, 0.5)
end

-- If the sheet will not load, plain colours stand in, as PixelUI does.
task.spawn(function()
	ContentProvider:PreloadAsync({ middle }, function(_, status)
		if status ~= Enum.AssetFetchStatus.Success then
			warn("[BiomeScroll] scroll art did not load (" .. tostring(status) .. "); drawing plain colours")
			sheet.BackgroundColor3 = Color3.fromRGB(214, 186, 136)
			sheet.BackgroundTransparency = 0
			for _, roll in ipairs({ rollLeft, rollRight }) do
				roll.BackgroundColor3 = Color3.fromRGB(176, 140, 90)
				roll.BackgroundTransparency = 0
				roll.Size = UDim2.fromOffset(ROLL_W, PAPER_H + 12)
			end
		end
	end)
end)

local content = Instance.new("Frame")
content.Name = "Content"
content.BackgroundTransparency = 1
content.AnchorPoint = Vector2.new(0.5, 0.5)
content.Position = UDim2.fromScale(0.5, 0.5)
content.Size = UDim2.new(1, -2 * MARGIN, 1, -24)
content.ZIndex = 4
content.Parent = sheet

local list = Instance.new("UIListLayout")
list.FillDirection = Enum.FillDirection.Vertical
list.HorizontalAlignment = Enum.HorizontalAlignment.Center
list.VerticalAlignment = Enum.VerticalAlignment.Center
list.SortOrder = Enum.SortOrder.LayoutOrder
list.Padding = UDim.new(0, 2)
list.Parent = content

local caption = label(content, "Caption", CAPTION_FONT, CAPTION_SIZE, INK_SOFT, 1)
local title = label(content, "Title", TITLE_FONT, TITLE_SIZE, INK, 2)
local epithet = label(content, "Epithet", EPITHET_FONT, EPITHET_SIZE, INK_SOFT, 3)

local defenseRow = Instance.new("Frame")
defenseRow.Name = "Defense"
defenseRow.BackgroundTransparency = 1
defenseRow.AutomaticSize = Enum.AutomaticSize.XY
defenseRow.Size = UDim2.new()
defenseRow.LayoutOrder = 4
defenseRow.ZIndex = 4
defenseRow.Parent = content

local rowLayout = Instance.new("UIListLayout")
rowLayout.FillDirection = Enum.FillDirection.Horizontal
rowLayout.VerticalAlignment = Enum.VerticalAlignment.Center
rowLayout.SortOrder = Enum.SortOrder.LayoutOrder
rowLayout.Padding = UDim.new(0, ROW_GAP)
rowLayout.Parent = defenseRow

local rowTop = Instance.new("UIPadding")
rowTop.PaddingTop = UDim.new(0, 3)
rowTop.Parent = defenseRow

local shield = PixelUI.image(defenseRow, "icon_shield", SHIELD_SCALE)
shield.LayoutOrder = 1
shield.ZIndex = 4
-- Faded into the paper rather than printed on it.
shield.ImageColor3 = Color3.fromRGB(214, 190, 150)
local recommendLabel = label(defenseRow, "Recommended", ROW_FONT, ROW_SIZE, INK, 2)

-- ---------------------------------------------------------------------------
-- What is on it
-- ---------------------------------------------------------------------------

local function fill(info)
	caption.Text = info.caption
	title.Text = info.title
	epithet.Text = info.epithet
	title.TextColor3 = info.accent or INK

	-- The shield row only when there is something to say: a recommendation, or
	-- the island's own line. A biome that needs no Defense (Plains) has none,
	-- and the other lines centre without it.
	local rowText = if info.recommended > 0
		then string.format("RECOMMENDED DEFENSE %d", info.recommended)
		else info.safeText
	defenseRow.Visible = rowText ~= nil
	recommendLabel.Text = rowText or ""

	-- Only as wide as the widest line.
	local widest = math.max(
		textWidth(caption.Text, CAPTION_FONT, CAPTION_SIZE),
		textWidth(title.Text, TITLE_FONT, TITLE_SIZE),
		textWidth(epithet.Text, EPITHET_FONT, EPITHET_SIZE),
		if rowText then shield.Size.X.Offset + ROW_GAP + textWidth(rowText, ROW_FONT, ROW_SIZE) else 0
	)
	local texels = math.ceil((widest + MARGIN * 2) / SCALE)
	setPaperTexels(math.clamp(texels, MIN_TEXELS, PAPER_SIZE.X))
end

-- Everything written on the paper, in the order the ink comes up.
local writing = { caption, title, epithet, shield, recommendLabel }

local function setWriting(alpha)
	for _, gui in ipairs(writing) do
		if gui:IsA("TextLabel") then
			gui.TextTransparency = alpha
		else
			gui.ImageTransparency = alpha
		end
	end
end

local function fadeWriting(alpha, seconds, stagger)
	for i, gui in ipairs(writing) do
		task.delay((i - 1) * (stagger or 0), function()
			if gui:IsA("TextLabel") then
				tween(gui, seconds, { TextTransparency = alpha })
			else
				tween(gui, seconds, { ImageTransparency = alpha })
			end
		end)
	end
end

local open = Instance.new("NumberValue")
local function layoutOpen()
	local w = math.floor(paperW * open.Value + 0.5)
	reveal.Size = UDim2.fromOffset(w, PAPER_H)
	-- Rolled up the two ends touch; open, the paper tucks under each one.
	local x = w / 2 + ROLL_W / 2 - TUCK * math.min(1, w / (2 * TUCK))
	rollLeft.Position = UDim2.new(0.5, -x, 0.5, 0)
	rollRight.Position = UDim2.new(0.5, x, 0.5, 0)
end
open.Changed:Connect(layoutOpen)
layoutOpen()

-- ---------------------------------------------------------------------------
-- The show
-- ---------------------------------------------------------------------------

local pending = nil
local wake = Instance.new("BindableEvent")

local function waitOrInterrupt(seconds)
	local deadline = os.clock() + seconds
	local minimum = os.clock() + MIN_HOLD
	while os.clock() < deadline do
		if pending and os.clock() >= minimum then
			return
		end
		task.wait(0.1)
	end
end

local function play(info)
	fill(info)
	open.Value = 0
	layoutOpen()
	setWriting(1)
	rollLeft.ImageTransparency = 1
	rollRight.ImageTransparency = 1
	pop.Scale = 0.8
	screen.Enabled = true

	-- The rolled scroll drops in.
	tween(pop, 0.25, { Scale = 1 }, Enum.EasingStyle.Back)
	tween(rollLeft, 0.18, { ImageTransparency = 0 })
	tween(rollRight, 0.18, { ImageTransparency = 0 })
	task.wait(0.28)

	-- Unrolled bare; the writing waits for it to stop.
	Sounds.play("ui.open")
	tween(open, 0.55, { Value = 1 }, Enum.EasingStyle.Quart)
	task.wait(0.57)
	fadeWriting(0, 0.35, 0.06)

	waitOrInterrupt(HOLD_SECONDS)

	-- The writing goes first, then it rolls up.
	fadeWriting(1, 0.25)
	task.wait(0.3)
	Sounds.play("ui.close")
	tween(open, 0.4, { Value = 0 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	task.wait(0.42)
	tween(pop, 0.18, { Scale = 0.8 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	tween(rollLeft, 0.18, { ImageTransparency = 1 })
	tween(rollRight, 0.18, { ImageTransparency = 1 })
	task.wait(0.2)

	screen.Enabled = false
end

task.spawn(function()
	while true do
		if not pending then
			wake.Event:Wait()
		end
		local info = pending
		pending = nil
		if info then
			play(info)
		end
	end
end)

local function queue(info)
	pending = info
	wake:Fire()
end

-- ---------------------------------------------------------------------------
-- What to announce
-- ---------------------------------------------------------------------------

local lastAnnounced = {} -- key -> os.clock()
local current = nil

local function biomeInfo(biome)
	local entry = BiomeProgression.Biomes[biome]
	if not entry then
		return nil
	end
	return {
		key = biome,
		caption = "ENTERING",
		title = string.upper(entry.displayName or biome),
		epithet = entry.epithet or "",
		recommended = entry.recommendedDefense or 0,
		accent = ACCENT[biome],
	}
end

local function islandInfo(plot)
	local entry = BiomeProgression.Island
	local ownerId = plot and plot:GetAttribute("OwnerId") or 0
	local ownerName = plot and plot:GetAttribute("OwnerName") or ""
	local mine = ownerId == player.UserId
	local name = plot and plot:GetAttribute("IslandName") or ""
	return {
		key = plot and plot.Name or "Island",
		caption = if mine then "WELCOME HOME" else "ARRIVING AT",
		title = string.upper(if name ~= "" then name else entry.displayName),
		epithet = if mine or ownerName == ""
			then entry.epithet
			else string.format("%s's island", ownerName),
		recommended = entry.recommendedDefense or 0,
		accent = ACCENT.Island,
		safeText = "NO ENEMIES ROAM HERE",
	}
end

-- The place the player joins in is not announced: the scroll is for walking
-- into somewhere new. The first biome (or plot) seen is only remembered.
local arrived = false

local function announce(info, force)
	if not info then
		return
	end
	local now = os.clock()
	if current == info.key and not force then
		return
	end
	current = info.key
	if not arrived and not force then
		arrived = true
		lastAnnounced[info.key] = now
		return
	end
	arrived = true
	local last = lastAnnounced[info.key]
	if last and now - last < REPEAT_SECONDS and not force then
		return
	end
	lastAnnounced[info.key] = now
	queue(info)
end

LoadingGate.defer(function()
	if isIsland then
		local IslandPlots = require(Shared:WaitForChild("Terrain"):WaitForChild("IslandPlots"))
		local folder = ReplicatedStorage:WaitForChild("IslandPlots", 30)
		task.spawn(function()
			while true do
				local character = player.Character
				local hrp = character and character:FindFirstChild("HumanoidRootPart")
				if hrp and folder then
					local index = IslandPlots.indexAtPosition(hrp.Position)
					local plot = index and folder:FindFirstChild("Plot" .. index)
					if plot and (plot:GetAttribute("OwnerId") or 0) ~= 0 then
						announce(islandInfo(plot))
					elseif not plot then
						current = nil
					end
				end
				task.wait(1)
			end
		end)
	else
		local function onBiome()
			announce(biomeInfo(player:GetAttribute("Biome")))
		end
		player:GetAttributeChangedSignal("Biome"):Connect(onBiome)
		onBiome()

		-- A cave biome is announced on the way in; leaving one says nothing
		-- (the cave around it is still the same surface biome's).
		player:GetAttributeChangedSignal("CaveBiome"):Connect(function()
			local caveBiome = player:GetAttribute("CaveBiome")
			if caveBiome then
				announce(biomeInfo(caveBiome))
			end
		end)
	end
end)

player:GetAttributeChangedSignal("BiomeScrollTest"):Connect(function()
	local test = player:GetAttribute("BiomeScrollTest")
	if type(test) ~= "string" or test == "" then
		return
	end
	if test == "Island" then
		local folder = ReplicatedStorage:FindFirstChild("IslandPlots")
		local plot = folder and folder:FindFirstChild("Plot" .. tostring(player:GetAttribute("IslandPlot") or 1))
		announce(islandInfo(plot), true)
	else
		announce(biomeInfo(test), true)
	end
end)
