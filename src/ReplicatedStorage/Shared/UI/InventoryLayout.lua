--[[
	InventoryLayout

	Builds the inventory's screen: the hotbar, the bag, the bin and the gear
	column. Layout only - what a slot holds, dragging and equipping all belong
	to StarterPlayerScripts.InventoryClient, which is the one caller.

		local layout = InventoryLayout.build(playerGui)

		layout.gui         the ScreenGui, "InventoryUI"
		layout.slots       the tile for each slot index, 1 .. SlotCount
		layout.itemLabel   the name of the item in hand
		layout.openPanels  what is only on screen while the inventory is open
		layout.onMoved(fn) calls fn whenever the tiles move on screen
		layout.setOpen(b)  the bag opened or closed (tucks the hotbar marker)

	It used to be hand-placed in StarterGui, and was lost with the place file's
	other assets. Built here it cannot be lost, and it is made of the same Theme
	measurements as every other piece of UI.

	WHERE THINGS GO

	  Hotbar      top left, just under Roblox's top bar. Always on screen.
	  Bag         the rows under the hotbar, and the bin under their first column.
	  Item label  to the right of the hotbar.
	  Gear        bottom right: armor, then the accessories. Kept apart from the
	              grid so what you are wearing reads as a separate thing from
	              what you are carrying.

	SIZES ARE THEME PIXELS ON A 1080p SCREEN

	Everything is laid out in Theme's slot measurements, which are what a slot
	should be on a 1080p screen, and a UIScale on each group fits that to the
	real one: bigger at 1440p, never smaller than that on a shorter screen, and
	only shrunk when a window is too narrow to fit it. The tiles keep their pixel sizes
	underneath the scale, so code that measures a tile in Offset - the drag
	code does - still gets the numbers it expects.

	SLOT INDICES, and the names the hand-built UI gave them

	  1-9    Row1 (hotbar)
	  10-36  Row2-Row4
	  37-41  Row5 (accessories)
	  42     Row6 (armor)
	  43     Row7 (the bin)

	Kept, so the Explorer reads the same as it always did.

	THE PANELS BEHIND

	Drawn from the pixel-art kit (Shared.UI.PixelUI): opening the bag puts a
	wood-framed parchment panel behind the hotbar, the bag and the bin, and the
	gear column sits on a wooden one. Both are open panels, so a closed
	inventory is still just the hotbar's nine slots. The panels hang OUTSIDE
	their groups by FRAME_PAD, which is why the groups sit that much further
	in from the screen's edges than the tiles alone would need.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local InventoryConstants = require(ReplicatedStorage:WaitForChild("InventoryConstants"))
local Theme = require(script.Parent:WaitForChild("Theme"))
local SlotArt = require(script.Parent:WaitForChild("SlotArt"))
local PixelUI = require(script.Parent:WaitForChild("PixelUI"))
local Responsive = require(script.Parent:WaitForChild("Responsive"))

local InventoryLayout = {}

-- ---------------------------------------------------------------------------
-- Measurements, in 1080p pixels
-- ---------------------------------------------------------------------------

local SLOT = Theme.SlotSize
local PITCH = Theme.SlotPitch
local GAP = PITCH - SLOT

--[[
	Rows sit closer than columns. Theme's gap across read as too airy going
	down the bag, so the rows are pulled together; this and SECTION_GAP (the
	space over the bin) are the dials for it.
]]
local ROW_GAP = 1
local ROW_PITCH = SLOT + ROW_GAP
local SECTION_GAP = 6

-- The item picture inside the frame art: the 48-in-64 the tiles always had.
local ICON = math.round(SLOT * 0.75)
local ICON_INSET = (SLOT - ICON) / 2

local COUNT_HEIGHT = 20
local COUNT_INSET = 5

local COLUMNS = InventoryConstants.HotbarSlots
local HOTBAR_SLOTS = InventoryConstants.HotbarSlots
local ACCESSORIES = InventoryConstants.AccessoryRange
local ARMOR = InventoryConstants.ArmorRange
local BIN_SLOT = InventoryConstants.BinSlot

-- Every slot between the hotbar and the gear is bag.
local BAG_ROWS = (ACCESSORIES.first - 1 - HOTBAR_SLOTS) // COLUMNS

local GRID_WIDTH = COLUMNS * PITCH - GAP

-- The bag opens straight under the hotbar, one ROW_GAP down like every other
-- row: a wider gap here made the first two rows look further apart than the
-- rest. The bin keeps SECTION_GAP, since it is a different thing.
local BAG_TOP = ROW_PITCH
local BIN_TOP = BAG_TOP + BAG_ROWS * ROW_PITCH - ROW_GAP + SECTION_GAP
local BAG_HEIGHT = BIN_TOP + SLOT

local ITEM_LABEL_WIDTH = 280
local ITEM_LABEL_HEIGHT = 28

local TITLE_HEIGHT = Theme.TextSize.Small + 6

-- From a group's edge to the edge of the panel behind it: the frame art's
-- border, and a little parchment before the first tile.
local FRAME_PAD = (PixelUI.border("frame_parchment")) + 4

-- Between the bottom of Roblox's top bar and the top of the open panel.
local TOPBAR_CLEARANCE = 4

-- Either side of TouchControls' Bag/Craft/Menu row, as TouchControls has it.
local MENU_ROW_MARGIN = 10

-- The gear column is wider than its slots, so its titles fit inside its panel.
local GEAR_WIDTH = 104

-- Closed, the hotbar sits with the HUD; open, the bag goes over it (below the
-- crafting and chest windows at 10).
local CLOSED_DISPLAY_ORDER = 5
local OPEN_DISPLAY_ORDER = 7

-- ---------------------------------------------------------------------------
-- Fitting to the screen
-- ---------------------------------------------------------------------------

--[[
	Never smaller than the hand-built inventory was. That one was a fixed 64
	pixels a slot on every screen, and the first version of this scaled it by
	height from 1080p - which shrank it to two-thirds in a Studio window and on
	any laptop, and read as the inventory having got smaller. So the Theme
	size is the floor: a taller screen grows it, a shorter one keeps it.

	The one exception is width. A window too narrow for a 64-pixel grid gets a
	smaller one rather than a grid that runs off the side, down to MIN_SCALE.
]]
local DESIGN_HEIGHT = 1080

-- THE SIZE DIAL. Multiplies everything above: 1 is the hand-built UI's size,
-- 0.9 is a tenth smaller, 1.1 a tenth bigger.
local INVENTORY_SIZE = 0.9

-- 0.55 keeps a 64-pixel slot above 35 on a phone; 2 stops a 4K screen growing
-- it past where it helps.
local MIN_SCALE = 0.55
local MAX_SCALE = 2

-- The grid may take at most this share of the screen's width.
local MAX_WIDTH_SHARE = 0.6

--[[
	ON A TOUCH SCREEN a slot is something to put a finger on, so it is drawn
	full size and may take more of the width - which keeps a hotbar slot at 44
	points or more on the smallest phone. It is also capped by the height left
	under the top bar, so the open bag never runs off the bottom of a phone.
]]
local TOUCH_INVENTORY_SIZE = 1
local TOUCH_WIDTH_SHARE = 0.7
-- Held upright, the hotbar is most of the screen's width or its slots go
-- under a fingertip.
local PORTRAIT_WIDTH_SHARE = 0.92

local function scaleFor(screenSize: Vector2, heightRoom: number?): number
	local touch = Responsive.isTouch()
	local share = if not touch then MAX_WIDTH_SHARE
		elseif screenSize.Y > screenSize.X then PORTRAIT_WIDTH_SHARE
		else TOUCH_WIDTH_SHARE
	local scale = math.min(
		math.max(1, screenSize.Y / DESIGN_HEIGHT),
		screenSize.X * share / (GRID_WIDTH + FRAME_PAD * 2)
	)
	scale = math.clamp(scale * (if touch then TOUCH_INVENTORY_SIZE else INVENTORY_SIZE), MIN_SCALE, MAX_SCALE)
	if touch and heightRoom then
		scale = math.min(scale, heightRoom)
	end
	return scale
end

-- ---------------------------------------------------------------------------
-- The bin's picture
-- ---------------------------------------------------------------------------

-- The same drawing as the ability screen's bin, so the two mean the same thing
-- in both places. Shared.UI.AbilityPanel owns the original.
local BIN_SPRITE = {
	"....###....",
	".#########.",
	".#########.",
	"...........",
	"..#######..",
	"..#.#.#.#..",
	"..#.#.#.#..",
	"..#.#.#.#..",
	"..#.#.#.#..",
	"..#.#.#.#..",
	"..#.#.#.#..",
	"..#######..",
}

local BIN_ICON_SCALE = 0.62
local BIN_ICON_TRANSPARENCY = 0.45

--[[
	What goes in an empty gear slot, drawn the same way as the bin: a faint
	picture that says what the slot takes. Hidden while the slot holds
	something (the item is the picture then).
]]
local ARMOR_HINT = {
	"..##.....##..",
	".###.###.###.",
	"####.....####",
	"####.....####",
	"###.#####.###",
	"..#.#####.#..",
	"..#.#####.#..",
	"..#.......#..",
	"..#.#####.#..",
	"..#.......#..",
	"..#########..",
}

local RING_HINT = {
	"....###....",
	"...#...#...",
	"....###....",
	"..#######..",
	".##.....##.",
	"##.......##",
	"##.......##",
	"##.......##",
	".##.....##.",
	"..#######..",
}

-- Light on the gear column's dark slots.
local HINT_TRANSPARENCY = 0.8

-- Pixel art from rows of "#" and ".", as Frames, filling `scale` of the tile.
local function drawPixels(tile: GuiObject, name: string, sprite: { string }, scale: number, transparency: number, color: Color3): Frame
	local art = Instance.new("Frame")
	art.Name = name
	art.AnchorPoint = Vector2.new(0.5, 0.5)
	art.Position = UDim2.fromScale(0.5, 0.5)
	art.BackgroundTransparency = 1
	art.ZIndex = 1
	art.Parent = tile

	local rows = #sprite
	local columns = #sprite[1]
	-- Square pixels whatever the drawing's proportions.
	local longest = math.max(rows, columns)
	art.Size = UDim2.fromScale(scale * columns / longest, scale * rows / longest)

	for row, line in ipairs(sprite) do
		for column = 1, columns do
			if string.sub(line, column, column) == "#" then
				local pixel = Instance.new("Frame")
				pixel.BackgroundColor3 = color
				pixel.BackgroundTransparency = transparency
				pixel.BorderSizePixel = 0
				pixel.ZIndex = 1
				pixel.Position = UDim2.fromScale((column - 1) / columns, (row - 1) / rows)
				pixel.Size = UDim2.fromScale(1 / columns, 1 / rows)
				pixel.Parent = art
			end
		end
	end
	return art
end

--[[
	Drawn BEHIND the slot's icon and count rather than instead of them: an
	empty bin shows what it is, and a bin holding something shows the item over
	the picture - so the thing about to be destroyed is never hidden by the
	label saying it is about to be destroyed.
]]
local function drawBinIcon(tile: GuiObject)
	drawPixels(tile, "BinIcon", BIN_SPRITE, BIN_ICON_SCALE, BIN_ICON_TRANSPARENCY, Theme.PixelColor.Ink)
end

-- A gear slot's hint, shown only while the slot is empty.
local function drawGearHint(tile: GuiObject, sprite: { string })
	local art = drawPixels(tile, "Hint", sprite, 0.5, HINT_TRANSPARENCY, Theme.PixelColor.OnWood)
	local icon = tile:FindFirstChild("icon") :: GuiObject
	local function sync()
		art.Visible = not icon.Visible
	end
	icon:GetPropertyChangedSignal("Visible"):Connect(sync)
	sync()
end

-- ---------------------------------------------------------------------------
-- Pieces
-- ---------------------------------------------------------------------------

--[[
	One slot: the frame art, the item's picture, and its count in the bottom
	right corner - the same tile CraftingClient draws, so a stack looks the
	same in the bag as it does in a recipe.

	The icon is a BUTTON because a drag starts from it; the tile is one so it
	sinks clicks that would otherwise go through to the world and swing
	whatever is in hand.
]]
local function newTile(parent: Instance, name: string, position: UDim2, variant: string?): ImageButton
	local tile = Instance.new("ImageButton")
	tile.Name = name
	tile.AutoButtonColor = false
	tile.BackgroundTransparency = 1
	tile.BorderSizePixel = 0
	tile.Size = UDim2.fromOffset(SLOT, SLOT)
	tile.Position = position
	tile.ZIndex = 1
	tile.Parent = parent
	SlotArt.apply(tile, variant)

	local icon = Instance.new("ImageButton")
	icon.Name = "icon"
	icon.AutoButtonColor = false
	icon.BackgroundTransparency = 1
	icon.Image = ""
	icon.Size = UDim2.fromOffset(ICON, ICON)
	icon.Position = UDim2.fromOffset(ICON_INSET, ICON_INSET)
	icon.Visible = false
	icon.ZIndex = 2
	icon.Parent = tile

	local count = Instance.new("TextLabel")
	count.Name = "num"
	count.BackgroundTransparency = 1
	count.Size = UDim2.fromOffset(SLOT - COUNT_INSET, COUNT_HEIGHT)
	count.Position = UDim2.fromOffset(0, SLOT - COUNT_HEIGHT - COUNT_INSET + 2)
	count.FontFace = Theme.Fonts.Number
	count.TextSize = Theme.TextSize.Count
	count.TextColor3 = Color3.new(1, 1, 1)
	count.TextStrokeTransparency = 0.4
	count.TextXAlignment = Enum.TextXAlignment.Right
	count.TextYAlignment = Enum.TextYAlignment.Center
	count.Text = ""
	count.ZIndex = 3
	count.Parent = tile

	return tile
end

local function newGroup(parent: Instance, name: string, size: UDim2): Frame
	local frame = Instance.new("Frame")
	frame.Name = name
	frame.BackgroundTransparency = 1
	frame.BorderSizePixel = 0
	frame.Size = size
	frame.Parent = parent
	return frame
end

-- A row of tiles running across, Slot1 on the left.
local function newRow(parent: Instance, name: string, top: number, count: number): Frame
	local row = newGroup(parent, name, UDim2.fromOffset(count * PITCH - GAP, SLOT))
	row.Position = UDim2.fromOffset(0, top)
	for index = 1, count do
		newTile(row, "Slot" .. index, UDim2.fromOffset((index - 1) * PITCH, 0))
	end
	return row
end

-- The same running down, Slot1 at the top. These are the gear, on wood, so
-- their slots are the dark ones.
local function newColumn(parent: Instance, name: string, top: number, count: number): Frame
	local column = newGroup(parent, name, UDim2.fromOffset(SLOT, count * ROW_PITCH - ROW_GAP))
	column.AnchorPoint = Vector2.new(0.5, 0)
	column.Position = UDim2.new(0.5, 0, 0, top)
	for index = 1, count do
		newTile(column, "Slot" .. index, UDim2.fromOffset(0, (index - 1) * ROW_PITCH), "dark")
	end
	return column
end

-- A pixel panel hanging FRAME_PAD outside `group` on every side, behind its
-- tiles.
local function newBacking(group: Instance, sprite: string): ImageLabel
	local backing = PixelUI.image(group, sprite)
	backing.Name = "Panel"
	backing.Position = UDim2.fromOffset(-FRAME_PAD, -FRAME_PAD)
	backing.Size = UDim2.new(1, FRAME_PAD * 2, 1, FRAME_PAD * 2)
	backing.ZIndex = 0
	return backing
end

local function newTitle(parent: Instance, text: string, top: number): TextLabel
	local title = Instance.new("TextLabel")
	title.Name = "Title"
	title.BackgroundTransparency = 1
	-- Wider than the column and centred on it, so the word is never clipped by
	-- a slot-wide box.
	title.AnchorPoint = Vector2.new(0.5, 0)
	title.Position = UDim2.new(0.5, 0, 0, top)
	title.Size = UDim2.fromOffset(GEAR_WIDTH, TITLE_HEIGHT)
	title.FontFace = Theme.Fonts.Heading
	title.TextSize = Theme.TextSize.Small
	title.TextColor3 = Theme.PixelColor.OnWood
	title.TextStrokeTransparency = 1
	title.Text = text
	title.Parent = parent
	return title
end

-- ---------------------------------------------------------------------------
-- The hotbar's selection marker
-- ---------------------------------------------------------------------------

--[[
	The pixel kit's slot highlight AROUND the selected tile, tinted gold.

	It used to be a translucent yellow rectangle laid over the tile, which
	tinted the very item it was pointing at, and was placed from the tile's
	on-screen position - so a tile caught mid-hover or mid-pulse put it a few
	pixels out. This one lives in the hotbar row itself and is placed from the
	tiles' RESTING offsets, so it lines up exactly at any screen size and never
	covers what is in the slot: the art is a ring with nothing in the middle.
]]
local MARKER_OUTSET = 3
local MARKER_SLIDE = TweenInfo.new(0.14, Enum.EasingStyle.Quart, Enum.EasingDirection.Out)
local MARKER_POP = TweenInfo.new(0.22, Enum.EasingStyle.Back, Enum.EasingDirection.Out)

local function newSelectionMarker(row: Instance)
	local marker = PixelUI.image(nil, "slot_highlight")
	marker.Name = "Selection"
	marker.ImageColor3 = Theme.PixelColor.Selection
	marker.AnchorPoint = Vector2.new(0.5, 0.5)
	marker.Size = UDim2.fromOffset(SLOT + MARKER_OUTSET * 2, SLOT + MARKER_OUTSET * 2)
	-- Above the tiles, swollen ones included (they step up to ZIndex 2), so
	-- the ring is never hidden under a neighbour.
	marker.ZIndex = 5
	marker.Visible = false
	marker.Parent = row

	local pop = Instance.new("UIScale")
	pop.Parent = marker

	--[[
		With the bag open, the next row is only ROW_GAP below the hotbar, and a
		ring standing proud of the tile would spill over the top of its tiles.
		Tucked, the ring is drawn exactly over the tile's own border - still
		clear of the item, which is inset further.
	]]
	local function setTucked(tucked: boolean)
		local outset = if tucked then 0 else MARKER_OUTSET
		marker.Size = UDim2.fromOffset(SLOT + outset * 2, SLOT + outset * 2)
	end

	local current: number? = nil

	-- Where tile `index` rests, as the marker's centre.
	local function centreOf(index: number): UDim2
		return UDim2.fromOffset((index - 1) * PITCH + SLOT / 2, SLOT / 2)
	end

	local function selectSlot(index: number?)
		if index == current then
			return
		end

		if index == nil then
			current = nil
			marker.Visible = false
			return
		end

		local target = centreOf(index)

		if current == nil then
			-- Appearing from nothing: no slot to slide from, so it pops in place.
			marker.Position = target
			marker.Visible = true
			pop.Scale = 1.18
			TweenService:Create(pop, MARKER_POP, { Scale = 1 }):Play()
		else
			TweenService:Create(marker, MARKER_SLIDE, { Position = target }):Play()
		end

		current = index
	end

	return selectSlot, setTucked
end

-- ---------------------------------------------------------------------------
-- Shared with the windows drawn over the bag
-- ---------------------------------------------------------------------------

--[[
	The bag's measurements, for a window that draws the bag again in the same
	place (ChestClient): same tiles, same rows, same panel, so opening a chest
	looks like the inventory with the chest beside it.
]]
InventoryLayout.Metrics = table.freeze({
	slot = SLOT,
	pitch = PITCH,
	gap = GAP,
	rowGap = ROW_GAP,
	rowPitch = ROW_PITCH,
	columns = COLUMNS,
	bagRows = BAG_ROWS,
	bagTop = BAG_TOP,
	gridWidth = GRID_WIDTH,
	framePad = FRAME_PAD,
	icon = ICON,
	iconInset = ICON_INSET,
	countHeight = COUNT_HEIGHT,
	countInset = COUNT_INSET,
	titleHeight = TITLE_HEIGHT,
})

--[[
	Where the bag group goes and at what scale: its top-left corner under
	Roblox's top bar, the panel's FRAME_PAD clear of the edges. `fallback` is
	the scale to keep while the screen has no size yet.
]]
function InventoryLayout.placeBag(fallback: number): (number, UDim2)
	local scale = fallback
	local screenSize = Responsive.viewport()
	local top = Responsive.topbarBottom()
	local safe = Responsive.safe()
	if screenSize.X > 0 and screenSize.Y > 0 then
		-- The height the open bag has, as a scale.
		local room = screenSize.Y - safe.bottom - top - TOPBAR_CLEARANCE - Theme.Spacing.Edge
		local fitRoom = room / (BAG_HEIGHT + FRAME_PAD * 2)
		if Responsive.isTouch() and screenSize.X >= screenSize.Y then
			--[[
				Sideways, TouchControls' Bag/Craft/Menu row goes beside
				the hotbar, and the hotbar gives way to it: under it, the
				row would sit among the buttons round the jump button.
			]]
			local beside = screenSize.X - safe.left - safe.right - Theme.Spacing.Edge
				- Responsive.MenuRow.X - MENU_ROW_MARGIN * 2
			fitRoom = math.min(fitRoom, beside / (GRID_WIDTH + FRAME_PAD))
		end
		scale = scaleFor(screenSize, fitRoom)
	end
	local hang = FRAME_PAD * scale
	return scale, UDim2.fromOffset(safe.left + Theme.Spacing.Edge + hang, top + TOPBAR_CLEARANCE + hang)
end

-- ---------------------------------------------------------------------------
-- Build
-- ---------------------------------------------------------------------------

function InventoryLayout.build(playerGui: Instance)
	local gui = Instance.new("ScreenGui")
	gui.Name = "InventoryUI"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = CLOSED_DISPLAY_ORDER
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Parent = playerGui

	-- The hotbar, the bag and the bin: one group, so they scale together about
	-- the top-left corner they hang from.
	local bag = newGroup(gui, "Bag", UDim2.fromOffset(GRID_WIDTH, BAG_HEIGHT))
	local bagScale = Instance.new("UIScale")
	bagScale.Parent = bag

	-- Behind the hotbar, bag and bin, and only while the bag is open.
	local bagPanel = newBacking(bag, "frame_parchment")

	local hotbar = newRow(bag, "Row1", 0, HOTBAR_SLOTS)
	local selectHotbar, tuckSelection = newSelectionMarker(hotbar)

	local bagRows = {}
	for index = 1, BAG_ROWS do
		bagRows[index] = newRow(bag, "Row" .. (index + 1), BAG_TOP + (index - 1) * ROW_PITCH, COLUMNS)
	end

	local binRow = newRow(bag, "Row7", BIN_TOP, 1)
	drawBinIcon(binRow.Slot1)

	local itemLabel = Instance.new("TextLabel")
	itemLabel.Name = "ItemLabel"
	itemLabel.BackgroundTransparency = 1
	itemLabel.AnchorPoint = Vector2.new(0, 0.5)
	itemLabel.Position = UDim2.fromOffset(GRID_WIDTH + FRAME_PAD + Theme.Spacing.Section, SLOT / 2)
	itemLabel.Size = UDim2.fromOffset(ITEM_LABEL_WIDTH, ITEM_LABEL_HEIGHT)
	itemLabel.FontFace = Theme.Fonts.Heading
	itemLabel.TextSize = Theme.TextSize.Heading
	itemLabel.TextColor3 = Theme.Color.Text
	itemLabel.TextStrokeColor3 = Color3.fromRGB(43, 24, 16)
	itemLabel.TextStrokeTransparency = 0.2
	itemLabel.TextXAlignment = Enum.TextXAlignment.Left
	itemLabel.Text = ""
	itemLabel.Parent = bag

	-- Armor over accessories, scaled about the bottom-right corner it sits in.
	local armorCount = ARMOR.last - ARMOR.first + 1
	local accessoryCount = ACCESSORIES.last - ACCESSORIES.first + 1
	local accessoryTitleTop = TITLE_HEIGHT + armorCount * ROW_PITCH - ROW_GAP + Theme.Spacing.Section
	local gearHeight = accessoryTitleTop + TITLE_HEIGHT + accessoryCount * ROW_PITCH - ROW_GAP

	local gear = newGroup(gui, "Gear", UDim2.fromOffset(GEAR_WIDTH, gearHeight))
	gear.AnchorPoint = Vector2.new(1, 1)
	local gearScale = Instance.new("UIScale")
	gearScale.Parent = gear
	newBacking(gear, "frame_wood")

	newTitle(gear, "ARMOR", 0)
	local armorColumn = newColumn(gear, "Row6", TITLE_HEIGHT, armorCount)
	for _, tile in ipairs(armorColumn:GetChildren()) do
		drawGearHint(tile, ARMOR_HINT)
	end
	newTitle(gear, "ACCESSORIES", accessoryTitleTop)
	local accessoryColumn = newColumn(gear, "Row5", accessoryTitleTop + TITLE_HEIGHT, accessoryCount)
	for _, tile in ipairs(accessoryColumn:GetChildren()) do
		drawGearHint(tile, RING_HINT)
	end

	-- Slot indices, in the order the server numbers them.
	local slots = {}
	local function take(group: Instance, count: number)
		for index = 1, count do
			table.insert(slots, group:FindFirstChild("Slot" .. index))
		end
	end
	take(hotbar, HOTBAR_SLOTS)
	for _, row in ipairs(bagRows) do
		take(row, COLUMNS)
	end
	take(accessoryColumn, accessoryCount)
	take(armorColumn, armorCount)
	take(binRow, 1)

	assert(
		#slots == InventoryConstants.SlotCount and slots[BIN_SLOT] == binRow.Slot1,
		"[InventoryLayout] the layout no longer matches InventoryConstants' slot numbering"
	)

	-- Everything but the hotbar waits for the inventory to open.
	local openPanels = { bagPanel, binRow, gear }
	for _, row in ipairs(bagRows) do
		table.insert(openPanels, row)
	end
	for _, panel in ipairs(openPanels) do
		panel.Visible = false
	end

	--[[
		Under Roblox's top bar, which changes height between devices and when
		Roblox redraws it, and scaled to the screen.

		The groups are placed so the panels hanging outside them clear the top
		bar and the screen's edges. Those panels are inside the scaled groups,
		so how far they hang out is FRAME_PAD at the group's scale.
	]]
	local function fit()
		local scale, bagPosition = InventoryLayout.placeBag(bagScale.Scale)
		local gearFit = scale
		local screenSize = Responsive.viewport()
		local top = Responsive.topbarBottom()
		local safe = Responsive.safe()
		if screenSize.X > 0 and screenSize.Y > 0 then
			gearFit = math.min(scale, (screenSize.Y - safe.bottom - top - Theme.Spacing.Edge * 2) / (gearHeight + FRAME_PAD * 2))
			bagScale.Scale = scale
			gearScale.Scale = gearFit
		end

		local gearHang = FRAME_PAD * gearFit
		bag.Position = bagPosition
		gear.Position = UDim2.new(
			1, -(safe.right + Theme.Spacing.Edge + gearHang),
			1, -(safe.bottom + Theme.Spacing.Edge + gearHang)
		)

		--[[
			The held item's name goes under the hotbar on a touch screen: its
			place beside the hotbar is where the Bag, Craft and Menu buttons go
			(TouchControls). It hides while the bag is open over it.
		]]
		if Responsive.isTouch() then
			itemLabel.AnchorPoint = Vector2.new(0, 0)
			itemLabel.Position = UDim2.fromOffset(0, SLOT + 4)
		else
			itemLabel.AnchorPoint = Vector2.new(0, 0.5)
			itemLabel.Position = UDim2.fromOffset(GRID_WIDTH + FRAME_PAD + Theme.Spacing.Section, SLOT / 2)
		end
	end

	Responsive.bind(fit)

	local layout = {
		gui = gui,
		slots = slots,
		itemLabel = itemLabel,
		openPanels = openPanels,

		-- Puts the marker on hotbar slot 1-9, sliding from wherever it was, or
		-- hides it for nil.
		selectHotbar = selectHotbar,

		-- Told when the bag opens and closes, so the marker keeps off the row
		-- under the hotbar while it is there - and, on a touch screen, so the
		-- item's name under the hotbar gets out of the bag's way.
		setOpen = function(open: boolean)
			tuckSelection(open)
			-- Open, the bag is drawn over the HUD bars (ability, health, mana
			-- and coins share orders 5-6), which otherwise cover its lower rows
			-- on a short screen.
			gui.DisplayOrder = if open then OPEN_DISPLAY_ORDER else CLOSED_DISPLAY_ORDER
			itemLabel.Visible = not (open and Responsive.isTouch())
		end,
	}

	--[[
		Anything measured in screen pixels - drop hit boxes, the hotbar marker -
		is stale once the groups move or rescale, so whoever measured it is told.
		Tiles swelling on hover do not count; only the groups are watched.
	]]
	function layout.onMoved(callback: () -> ())
		for _, group in ipairs({ bag, gear }) do
			group:GetPropertyChangedSignal("AbsolutePosition"):Connect(callback)
			group:GetPropertyChangedSignal("AbsoluteSize"):Connect(callback)
		end
	end

	return layout
end

return InventoryLayout
