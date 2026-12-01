--[[
	CraftingClient

	The crafting window. Categories down the left (Shared.Crafting.
	RecipeCategories), a grid of what can be made in the middle, and the
	chosen recipe on the right: what it costs against what you carry, and a
	button that makes it once or as many times as you ask.

	ONE LIST, HOWEVER IT IS OPENED

	B (or the touch Craft button) and E at a placed station open the same
	window, and it always offers everything that can be made where you stand:
	the hand recipes, plus the recipes of every crafting station within its
	useRange. Walk up to a furnace with the window open and its recipes join
	the grid; walk away and they leave it. Nothing closes because you stepped
	back from a station - the hand recipes are still there. The header names
	what you are crafting with.

	Every row and count is built at run time from CraftingRecipes,
	StationConfig and RecipeCategories, so adding a recipe, a station or an
	item changes nothing here.

	WHAT THE CLIENT DECIDES, AND WHAT IT DOES NOT

	It reads the shared RecipeBook - the same module the server reads - so the
	grid can never offer a recipe the server has not heard of. Everything it
	shows about affordability and range is a courtesy: the server re-checks
	materials, station and range on every craft, and all this ever sends is a
	recipe id. Crafting several is several requests, one after another, each
	waiting for the last one's answer.

	Drawn from the pixel-art kit (Shared.UI.PixelUI) on Shared.UI.Theme's fonts
	and rarity colours, so it shares the inventory's slots and frames.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local ProximityPromptService = game:GetService("ProximityPromptService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared:WaitForChild("Net"):WaitForChild("Remotes"))
local RecipeBook = require(Shared:WaitForChild("Crafting"):WaitForChild("RecipeBook"))
local RecipeCategories = require(Shared.Crafting:WaitForChild("RecipeCategories"))
local StationConfig = require(Shared.Crafting:WaitForChild("StationConfig"))
local Theme = require(Shared:WaitForChild("UI"):WaitForChild("Theme"))
local Motion = require(Shared.UI:WaitForChild("Motion"))
local SlotArt = require(Shared.UI:WaitForChild("SlotArt"))
local PixelUI = require(Shared.UI:WaitForChild("PixelUI"))
local ItemPreview = require(Shared.UI:WaitForChild("ItemPreview"))
local InventoryMirror = require(Shared:WaitForChild("Inventory"):WaitForChild("InventoryMirror"))
local MenuState = require(Shared.UI:WaitForChild("MenuState"))
local Responsive = require(Shared.UI:WaitForChild("Responsive"))
local Sounds = require(Shared:WaitForChild("Audio"):WaitForChild("Sounds"))
local ItemDefinitions = require(ReplicatedStorage:WaitForChild("ItemDefinitions"))

-- The same resolver the inventory slots use, so an item is drawn the same way
-- on both screens. See Shared.UI.ItemThumbnails.
local ItemThumbnails = require(Shared.UI:WaitForChild("ItemThumbnails"))

--[[
	Set true to trace opening, closing and craft requests.

	The remotes below are created by CraftingServer, so if that script is stuck
	or erroring these waits never return and nothing here connects. An
	"Infinite yield possible on Remotes:WaitForChild" warning naming one of
	them means the problem is on the server.
]]
local DEBUG = false
local function log(...)
	if DEBUG then
		print("[CraftingClient]", ...)
	end
end

local RequestCraft = Remotes.wait("RequestCraft")
local CraftingResult = Remotes.wait("CraftingResult")
local RequestFullInventory = Remotes.wait("RequestFullInventory")

log("remotes ready")

local MENU_NAME = "Crafting"
local HAND = StationConfig.HandStation

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

-- ---------------------------------------------------------------------------
-- Layout, in pixels on a 1080p screen. A UIScale fits it to the real one.
-- ---------------------------------------------------------------------------

local L = {
	width = 726,
	height = 500,
	-- Clear of the window frame's border (24) with a little to spare.
	pad = 28,
	gutter = 10,

	-- The frame's top border and the "crafting with" row under the banner.
	headerHeight = 76,
	headerRowTop = 26,

	railWidth = 140,
	railRow = 38,
	railGap = 4,

	searchHeight = 36,
	filterWidth = 108,
	tile = 44,
	tileGap = 5,
	columns = 5,

	detailWidth = 220,
	-- Clear of an inset's border (12).
	detailPad = 14,
	heroHeight = 84,
	ingredientHeight = 36,
	stepperHeight = 30,
	buttonHeight = 44,
}

L.bodyTop = L.headerHeight + 4
L.railX = L.pad
L.gridX = L.pad + L.railWidth + L.gutter
L.detailX = L.width - L.pad - L.detailWidth
L.gridWidth = L.detailX - L.gutter - L.gridX

-- Never smaller than designed on an ordinary screen, bigger on a tall one, and
-- shrunk only when the window would not otherwise fit.
local DESIGN_HEIGHT = 1080
local MIN_SCALE = 0.5

-- On a touch screen too short for the whole window: the size it keeps, and the
-- shortest it gets.
local TOUCH_SCALE = 0.66
local TOUCH_MIN_HEIGHT = 420

-- Crafting several: the gap between requests (the server refuses anything
-- under 0.12s), how long to wait for an answer before giving up on a batch,
-- and the most one batch will make.
local CRAFT_GAP = 0.15
local CRAFT_TIMEOUT = 3
local MAX_BATCH = 99

-- How often, while the window is open, to look for stations in range and
-- check a batch is still hearing back.
local WATCH_INTERVAL = 0.5

-- A station already in the list stays in it until you are this many studs
-- past its useRange, so standing right at the edge does not flicker it.
local STATION_SLACK = 2

-- Margin kept between the window and the tutorial guide, when that is up.
local GUIDE_MARGIN = 16

-- How long a result message stays up.
local TOAST_SECONDS = 3

-- Text colours: dark ink on parchment, cream on wood.
local P = Theme.PixelColor

-- The search box is drawn a touch dim, and lights up while it is typed in.
local SEARCH_IDLE = Color3.fromRGB(238, 238, 238)
local SEARCH_FOCUSED = Color3.new(1, 1, 1)

-- ---------------------------------------------------------------------------
-- State
-- ---------------------------------------------------------------------------

local isOpen = false
local openedAtStation = false -- E shuts it only when E opened it
local closedAt = -math.huge -- when E last shut the window; see the prompt below

local sources = { [HAND] = true } -- what is being crafted with: hand + stations in range
local sourceKey = HAND

local category = RecipeCategories.All
local selectedRecipe = nil
local heldCounts = {} -- itemName -> count, from the last inventory snapshot
local searchQuery = "" -- lowercased search text; "" means no filter
local craftableOnly = false
local quantity = 1

local available = {} -- every recipe usable here, in book order
local tiles = {} -- recipeId -> tile parts, for the grid as drawn
local shown = {} -- the grid's recipes, in the order drawn
local railRows = {} -- category id -> rail row parts

-- The batch being crafted, if any: { recipe, total, done, sentAt }.
local batch = nil

-- ---------------------------------------------------------------------------
-- Small builders
-- ---------------------------------------------------------------------------

local function frame(parent, name, color, transparency)
	local f = Instance.new("Frame")
	f.Name = name
	f.BorderSizePixel = 0
	f.BackgroundColor3 = color or Color3.new()
	f.BackgroundTransparency = if color then (transparency or 0) else 1
	f.Parent = parent
	return f
end

local function text(parent, name, font, size, color)
	local label = Instance.new("TextLabel")
	label.Name = name
	label.BackgroundTransparency = 1
	label.FontFace = font
	label.TextSize = size
	label.TextColor3 = color
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.TextYAlignment = Enum.TextYAlignment.Center
	label.Text = ""
	label.Parent = parent
	return label
end

local function listLayout(parent, direction, padding)
	local layout = Instance.new("UIListLayout")
	layout.FillDirection = direction
	layout.VerticalAlignment = Enum.VerticalAlignment.Center
	layout.Padding = UDim.new(0, padding)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = parent
	return layout
end

local function iconLabel(parent, pixels)
	local icon = Instance.new("ImageLabel")
	icon.Name = "Icon"
	icon.BackgroundTransparency = 1
	icon.Size = UDim2.fromOffset(pixels, pixels)
	icon.Parent = parent
	return icon
end

--[[
	Draws an item into an icon: its pixel sprite where it has one, a live 3D
	view for the weapons and tools that do not (while there is room under
	ItemPreview's cap), a flat image otherwise - the inventory's order, so a
	pickaxe looks like the same pickaxe here.
]]
local function showItem(icon, itemName)
	if itemName and ItemPreview.fillSlot(icon, itemName) then
		ItemThumbnails.bind(icon, nil)
		return
	end

	ItemPreview.releaseSlot(icon)
	ItemThumbnails.bind(icon, itemName, function(image)
		if image == "" and itemName then
			ItemPreview.fillSlot(icon, itemName)
		end
	end)
end

-- Dims an item icon, live view included.
local function dimIcon(icon, dim)
	local transparency = if dim then 0.45 else 0
	icon.ImageTransparency = transparency
	local live = icon:FindFirstChild("LiveIcon")
	if live then
		live.ImageTransparency = transparency
	end
end

local function displayName(itemName)
	local def = ItemDefinitions[itemName]
	if def and type(def.displayName) == "string" and def.displayName ~= "" then
		return def.displayName
	end
	-- "CopperPickaxe" -> "Copper Pickaxe"
	return (string.gsub(tostring(itemName), "(%l)(%u)", "%1 %2"))
end

local function rarityOf(itemName)
	local def = ItemDefinitions[itemName]
	return (def and def.rarity) or "Common"
end

-- ---------------------------------------------------------------------------
-- Data
-- ---------------------------------------------------------------------------

local function held(itemName)
	return heldCounts[itemName] or 0
end

-- How many times over the player could make this right now.
local function craftableCount(recipe)
	if not recipe then
		return 0
	end

	local possible = math.huge
	for _, ingredient in ipairs(recipe.ingredients) do
		local need = ingredient.count or 1
		if need > 0 then
			possible = math.min(possible, math.floor(held(ingredient.item) / need))
		end
	end

	return if possible == math.huge then 0 else possible
end

local function canAfford(recipe)
	return craftableCount(recipe) > 0
end

local function matchesSearch(recipe)
	if searchQuery == "" then
		return true
	end
	local item = recipe.output.item
	return string.find(string.lower(item), searchQuery, 1, true) ~= nil
		or string.find(string.lower(displayName(item)), searchQuery, 1, true) ~= nil
end

local function inCategory(recipe, id)
	return id == RecipeCategories.All or RecipeCategories.of(recipe.output.item) == id
end

--[[
	The hand, plus every crafting station within its useRange - the same
	centre-to-root distance the server checks (StationService.isNear), with
	a little slack for one already in the list. Chests and furniture are in
	the same world folder but carry StorageId / DecorId, not StationId.
]]
local function findSources()
	local found = { [HAND] = true }

	local character = player.Character
	local hrp = character and character:FindFirstChild("HumanoidRootPart")
	local folder = workspace:FindFirstChild(StationConfig.WorldFolderName)
	if not (hrp and folder) then
		return found
	end

	for _, instance in ipairs(folder:GetChildren()) do
		local id = instance:GetAttribute("StationId")
		local def = id and StationConfig.get(id)
		if def and not def.storage and not def.decor and not found[id] then
			local centre = if instance:IsA("Model")
				then instance:GetBoundingBox().Position
				elseif instance:IsA("BasePart") then instance.Position
				else nil
			local reach = def.useRange + (if sources[id] then STATION_SLACK else 0)
			if centre and (centre - hrp.Position).Magnitude <= reach then
				found[id] = true
			end
		end
	end

	return found
end

-- The sources in display order: the hand first, then StationConfig's order.
local function orderedSources(set)
	local list = { HAND }
	for _, id in ipairs(StationConfig.Order) do
		if set[id] then
			table.insert(list, id)
		end
	end
	return list
end

-- ---------------------------------------------------------------------------
-- Window
-- ---------------------------------------------------------------------------

local screen = Instance.new("ScreenGui")
screen.Name = "CraftingUI"
screen.ResetOnSpawn = false
screen.IgnoreGuiInset = true
screen.DisplayOrder = 10
screen.Enabled = false
screen.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
screen.Parent = playerGui

-- Modal dim. Active so it sinks the click that closes the window instead of
-- letting it fall through to the world, where it would swing the pickaxe.
local backdrop = frame(screen, "Backdrop", Theme.Color.Backdrop, 1)
backdrop.Size = UDim2.fromScale(1, 1)
backdrop.Active = true

-- Holds the window and its shadow, and carries the screen-fit scale.
local root = frame(screen, "Root")
root.AnchorPoint = Vector2.new(0.5, 0.5)
root.Position = UDim2.fromScale(0.5, 0.5)
root.Size = UDim2.fromOffset(L.width, L.height)

local rootScale = Instance.new("UIScale")
rootScale.Parent = root

-- A soft shadow: dark layers, each a little wider and fainter.
local shadows = {}
for index, layer in ipairs({ { grow = 6, t = 0.78 }, { grow = 14, t = 0.87 }, { grow = 24, t = 0.93 } }) do
	local shade = frame(root, "Shadow" .. index, Color3.new(0, 0, 0), 1)
	shade.AnchorPoint = Vector2.new(0.5, 0.5)
	shade.Position = UDim2.new(0.5, 0, 0.5, 8)
	shade.Size = UDim2.new(1, layer.grow, 1, layer.grow)
	local round = Instance.new("UICorner")
	round.CornerRadius = UDim.new(0, 8 + layer.grow / 2)
	round.Parent = shade
	shadows[index] = { frame = shade, transparency = layer.t }
end

-- The wooden window. Its background stays transparent: the art is the panel.
local window = PixelUI.image(root, "frame_wood")
window.Name = "Window"
window.AnchorPoint = Vector2.new(0.5, 0.5)
window.Position = UDim2.fromScale(0.5, 0.5)
window.Size = UDim2.fromScale(1, 1)
window.ZIndex = 2

-- === Header =================================================================

local header = frame(window, "Header")
header.Size = UDim2.new(1, 0, 0, L.headerHeight)

local banner = PixelUI.header(window, "Crafting")
banner.Position = UDim2.new(0.5, 0, 0, 0)
banner.ZIndex = 3

local headerMid = L.headerRowTop + (L.headerHeight - L.headerRowTop) / 2

-- "Crafting with [Hand] [Crafting Table] [Furnace]" - what the grid is drawn from.
local sourceRow = frame(header, "Sources")
sourceRow.AnchorPoint = Vector2.new(0, 0.5)
sourceRow.Position = UDim2.fromOffset(L.pad, headerMid)
sourceRow.Size = UDim2.new(1, -(L.pad * 2 + 150), 0, 30)
sourceRow.ClipsDescendants = true
listLayout(sourceRow, Enum.FillDirection.Horizontal, 6)

local withCaption = text(sourceRow, "With", Theme.Fonts.BodyBold, Theme.TextSize.Small, P.OnWoodDim)
withCaption.Size = UDim2.fromOffset(0, 20)
withCaption.AutomaticSize = Enum.AutomaticSize.X
withCaption.LayoutOrder = 0
withCaption.Text = "Crafting with"

-- Close: the kit's cross over the frame's top-right corner, and the keys that
-- do the same beside it.
local closeButton = PixelUI.closeButton(window)
closeButton.Position = UDim2.new(1, -14, 0, 14)
closeButton.ZIndex = 3

local closeHint = text(header, "KeyHint", Theme.Fonts.Body, Theme.TextSize.Small, P.OnWoodDim)
closeHint.AnchorPoint = Vector2.new(1, 0.5)
closeHint.Position = UDim2.new(1, -L.pad, 0, headerMid)
closeHint.Size = UDim2.fromOffset(140, 18)
closeHint.TextXAlignment = Enum.TextXAlignment.Right

local CHIP_HEIGHT = PixelUI.get("badge").size.Y * PixelUI.Scale

-- One dark pill: an optional icon and a name.
local function newChip(parent, name, order, itemName)
	local chip = PixelUI.image(parent, "badge")
	chip.Name = name
	chip.Size = UDim2.fromOffset(0, CHIP_HEIGHT)
	chip.AutomaticSize = Enum.AutomaticSize.X
	chip.LayoutOrder = order

	local padding = Instance.new("UIPadding")
	padding.PaddingLeft = UDim.new(0, if itemName then 5 else 10)
	padding.PaddingRight = UDim.new(0, 10)
	padding.Parent = chip
	listLayout(chip, Enum.FillDirection.Horizontal, 4)

	if itemName then
		local icon = iconLabel(chip, 20)
		icon.LayoutOrder = 1
		ItemThumbnails.bind(icon, itemName)
	end

	local label = text(chip, "Label", Theme.Fonts.BodyBold, 13, P.OnWood)
	label.Size = UDim2.fromScale(0, 1)
	label.AutomaticSize = Enum.AutomaticSize.X
	label.LayoutOrder = 2
	return chip, label
end

-- === Category rail ==========================================================

local rail = frame(window, "Categories")
rail.Position = UDim2.fromOffset(L.railX, L.bodyTop)
rail.Size = UDim2.new(0, L.railWidth, 1, -(L.bodyTop + L.pad))
local railLayout = listLayout(rail, Enum.FillDirection.Vertical, L.railGap)
railLayout.VerticalAlignment = Enum.VerticalAlignment.Top

-- === Grid column ============================================================

local gridColumn = PixelUI.image(window, "inset_parchment")
gridColumn.Name = "Recipes"
gridColumn.Position = UDim2.fromOffset(L.gridX, L.bodyTop)
gridColumn.Size = UDim2.new(0, L.gridWidth, 1, -(L.bodyTop + L.pad))
PixelUI.padTo(gridColumn, "inset_parchment", 4)

local searchField = PixelUI.image(gridColumn, "input")
searchField.Name = "Search"
searchField.Size = UDim2.new(1, -(L.filterWidth + 6), 0, L.searchHeight)
searchField.ImageColor3 = SEARCH_IDLE

local lens = PixelUI.image(searchField, "icon_search", 2)
lens.Name = "Lens"
lens.AnchorPoint = Vector2.new(0, 0.5)
lens.Position = UDim2.new(0, 9, 0.5, 0)

local searchBox = Instance.new("TextBox")
searchBox.Name = "Box"
searchBox.BackgroundTransparency = 1
searchBox.Position = UDim2.fromOffset(34, 0)
searchBox.Size = UDim2.new(1, -34 - 26, 1, 0)
searchBox.FontFace = Theme.Fonts.Body
searchBox.TextSize = Theme.TextSize.Small
searchBox.TextColor3 = P.Ink
searchBox.PlaceholderText = "Search"
searchBox.PlaceholderColor3 = P.InkFaint
searchBox.TextXAlignment = Enum.TextXAlignment.Left
searchBox.ClearTextOnFocus = false
searchBox.Text = ""
searchBox.Parent = searchField

local clearSearch = Instance.new("TextButton")
clearSearch.Name = "Clear"
clearSearch.AutoButtonColor = false
clearSearch.BackgroundTransparency = 1
clearSearch.AnchorPoint = Vector2.new(1, 0.5)
clearSearch.Position = UDim2.new(1, -6, 0.5, 0)
clearSearch.Size = UDim2.fromOffset(20, 20)
clearSearch.FontFace = Theme.Fonts.Heading
clearSearch.TextSize = Theme.TextSize.Subheading
clearSearch.TextColor3 = P.InkSoft
clearSearch.Text = "\u{00D7}"
clearSearch.Visible = false
clearSearch.Parent = searchField

-- "Can craft": a checkbox that hides everything you cannot make right now.
local filterChip = Instance.new("TextButton")
filterChip.Name = "CraftableOnly"
filterChip.AutoButtonColor = false
filterChip.BackgroundTransparency = 1
filterChip.Text = ""
filterChip.AnchorPoint = Vector2.new(1, 0)
filterChip.Position = UDim2.new(1, 0, 0, 0)
filterChip.Size = UDim2.fromOffset(L.filterWidth, L.searchHeight)
filterChip.Parent = gridColumn

local filterBox = PixelUI.image(filterChip, "checkbox_off")
filterBox.Name = "Box"
filterBox.AnchorPoint = Vector2.new(0, 0.5)
filterBox.Position = UDim2.new(0, 2, 0.5, 0)

local filterLabel = text(filterChip, "Label", Theme.Fonts.BodyBold, Theme.TextSize.Small, P.InkSoft)
filterLabel.Position = UDim2.fromOffset(40, 0)
filterLabel.Size = UDim2.new(1, -40, 1, 0)
filterLabel.Text = "Can craft"

local grid = Instance.new("ScrollingFrame")
grid.Name = "Grid"
grid.BackgroundTransparency = 1
grid.BorderSizePixel = 0
grid.Position = UDim2.fromOffset(0, L.searchHeight + 8)
grid.Size = UDim2.new(1, 0, 1, -(L.searchHeight + 8))
grid.CanvasSize = UDim2.new()
grid.AutomaticCanvasSize = Enum.AutomaticSize.Y
grid.ScrollingDirection = Enum.ScrollingDirection.Y
-- The bar takes its own room rather than covering the last column.
grid.VerticalScrollBarInset = Enum.ScrollBarInset.ScrollBar
grid.Parent = gridColumn
PixelUI.styleScrollBar(grid)

local gridLayout = Instance.new("UIGridLayout")
gridLayout.CellSize = UDim2.fromOffset(L.tile, L.tile)
gridLayout.CellPadding = UDim2.fromOffset(L.tileGap, L.tileGap)
gridLayout.FillDirectionMaxCells = L.columns
gridLayout.SortOrder = Enum.SortOrder.LayoutOrder
gridLayout.Parent = grid

-- Room for the selection ring, and for the scroll bar.
local gridPadding = Instance.new("UIPadding")
gridPadding.PaddingTop = UDim.new(0, 3)
gridPadding.PaddingLeft = UDim.new(0, 3)
gridPadding.PaddingBottom = UDim.new(0, 3)
gridPadding.Parent = grid

-- The ring round the chosen tile, moved from tile to tile.
local selectionRing = PixelUI.image(nil, "slot_highlight")
selectionRing.Name = "Selection"
selectionRing.ImageColor3 = P.Selection
selectionRing.AnchorPoint = Vector2.new(0.5, 0.5)
selectionRing.Position = UDim2.fromScale(0.5, 0.5)
selectionRing.Size = UDim2.new(1, 6, 1, 6)
selectionRing.ZIndex = 5

-- The "nothing here" note, on the column so the grid does not lay it out.
local emptyNote = frame(gridColumn, "Empty")
emptyNote.AnchorPoint = Vector2.new(0.5, 0)
emptyNote.Position = UDim2.new(0.5, 0, 0, L.searchHeight + 54)
emptyNote.Size = UDim2.new(1, -24, 0, 90)
emptyNote.Visible = false

local emptyTitle = text(emptyNote, "Title", Theme.Fonts.BodyBold, Theme.TextSize.Body, P.InkSoft)
emptyTitle.Size = UDim2.new(1, 0, 0, 22)
emptyTitle.TextXAlignment = Enum.TextXAlignment.Center

local emptyHint = text(emptyNote, "Hint", Theme.Fonts.Body, Theme.TextSize.Small, P.InkFaint)
emptyHint.Position = UDim2.fromOffset(0, 26)
emptyHint.Size = UDim2.new(1, 0, 0, 60)
emptyHint.TextXAlignment = Enum.TextXAlignment.Center
emptyHint.TextYAlignment = Enum.TextYAlignment.Top
emptyHint.TextWrapped = true

-- The name of the tile under the cursor, on the kit's tooltip pill.
local tip = PixelUI.image(window, "tooltip")
tip.Name = "TileTip"
tip.AnchorPoint = Vector2.new(0.5, 1)
tip.Size = UDim2.fromOffset(0, 30)
tip.AutomaticSize = Enum.AutomaticSize.X
tip.ZIndex = 20
tip.Visible = false

local tipPadding = Instance.new("UIPadding")
tipPadding.PaddingLeft = UDim.new(0, 12)
tipPadding.PaddingRight = UDim.new(0, 12)
tipPadding.Parent = tip

local tipLabel = text(tip, "Label", Theme.Fonts.BodyBold, 14, P.OnWood)
tipLabel.Size = UDim2.fromScale(0, 1)
tipLabel.AutomaticSize = Enum.AutomaticSize.X
tipLabel.ZIndex = 21

-- === Detail =================================================================

local detail = PixelUI.image(window, "inset_parchment")
detail.Name = "Detail"
detail.Position = UDim2.fromOffset(L.detailX, L.bodyTop)
detail.Size = UDim2.new(0, L.detailWidth, 1, -(L.bodyTop + L.pad))

local detailBody = frame(detail, "Body")
detailBody.Position = UDim2.fromOffset(L.detailPad, L.detailPad)
detailBody.Size = UDim2.new(1, -L.detailPad * 2, 1, -L.detailPad * 2)

-- The hero: what the recipe makes, large, in a wooden well that glows in its
-- rarity's colour.
local hero = PixelUI.image(detailBody, "inset_wood")
hero.Name = "Hero"
hero.Size = UDim2.new(1, 0, 0, L.heroHeight)

local heroInset = (PixelUI.border("inset_wood"))
local heroGlow = frame(hero, "Glow", Theme.Color.TextDim, 0)
heroGlow.Position = UDim2.fromOffset(heroInset, heroInset)
heroGlow.Size = UDim2.new(1, -heroInset * 2, 1, -heroInset * 2)

local heroGlowFade = Instance.new("UIGradient")
heroGlowFade.Rotation = 90
heroGlowFade.Transparency = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 1),
	NumberSequenceKeypoint.new(0.55, 0.82),
	NumberSequenceKeypoint.new(1, 0.55),
})
heroGlowFade.Parent = heroGlow

local heroIcon = iconLabel(hero, 64)
heroIcon.AnchorPoint = Vector2.new(0.5, 0.5)
heroIcon.Position = UDim2.fromScale(0.5, 0.5)
heroIcon.ZIndex = 2

local heroCount = text(hero, "Count", Theme.Fonts.Number, Theme.TextSize.Body, Color3.new(1, 1, 1))
heroCount.AnchorPoint = Vector2.new(1, 1)
heroCount.Position = UDim2.new(1, -9, 1, -5)
heroCount.Size = UDim2.fromOffset(60, 20)
heroCount.TextXAlignment = Enum.TextXAlignment.Right
heroCount.TextStrokeTransparency = 0.4
heroCount.ZIndex = 3

local nameLabel = text(detailBody, "Name", Theme.Fonts.Heading, Theme.TextSize.Subheading, P.Ink)
nameLabel.Position = UDim2.fromOffset(0, L.heroHeight + 6)
nameLabel.Size = UDim2.new(1, 0, 0, 22)
nameLabel.TextTruncate = Enum.TextTruncate.AtEnd

-- Where it is made: "By hand" or the station, on the kit's dark pill.
local whereRow = frame(detailBody, "Where")
whereRow.Position = UDim2.fromOffset(0, L.heroHeight + 32)
whereRow.Size = UDim2.new(1, 0, 0, CHIP_HEIGHT)
listLayout(whereRow, Enum.FillDirection.Horizontal, 6)

local requiresCaption = text(detailBody, "RequiresCaption", Theme.Fonts.BodyBold, 13, P.Heading)
requiresCaption.Position = UDim2.fromOffset(0, L.heroHeight + 38 + CHIP_HEIGHT)
requiresCaption.Size = UDim2.new(1, 0, 0, 14)
requiresCaption.Text = "REQUIRES"

local footerHeight = L.stepperHeight + 8 + L.buttonHeight
local ingredientsTop = L.heroHeight + 56 + CHIP_HEIGHT

local ingredients = Instance.new("ScrollingFrame")
ingredients.Name = "Ingredients"
ingredients.BackgroundTransparency = 1
ingredients.BorderSizePixel = 0
ingredients.Position = UDim2.fromOffset(0, ingredientsTop)
ingredients.Size = UDim2.new(1, 0, 1, -(ingredientsTop + footerHeight + 8))
ingredients.CanvasSize = UDim2.new()
ingredients.AutomaticCanvasSize = Enum.AutomaticSize.Y
ingredients.ScrollingDirection = Enum.ScrollingDirection.Y
ingredients.Parent = detailBody
PixelUI.styleScrollBar(ingredients)
listLayout(ingredients, Enum.FillDirection.Vertical, 3).VerticalAlignment = Enum.VerticalAlignment.Top

-- Quantity: - [n] + MAX.
local stepper = frame(detailBody, "Quantity")
stepper.AnchorPoint = Vector2.new(0, 1)
stepper.Position = UDim2.new(0, 0, 1, -(L.buttonHeight + 8))
stepper.Size = UDim2.new(1, 0, 0, L.stepperHeight)

local function stepButton(name, label, x, width)
	local handle = PixelUI.button(stepper, {
		name = name,
		text = label,
		textSize = Theme.TextSize.Small,
		size = UDim2.fromOffset(width, L.stepperHeight),
	})
	handle.button.Position = UDim2.fromOffset(x, 0)
	return handle.button
end

local minusButton = stepButton("Less", "-", 0, 30)
local quantityLabel = text(stepper, "Value", Theme.Fonts.Number, Theme.TextSize.Body, P.Ink)
quantityLabel.Position = UDim2.fromOffset(30, 0)
quantityLabel.Size = UDim2.fromOffset(36, L.stepperHeight)
quantityLabel.TextXAlignment = Enum.TextXAlignment.Center
local plusButton = stepButton("More", "+", 66, 30)
local maxButton = stepButton("Max", "MAX", 100, 48)

-- How many could be made, across from REQUIRES.
local canMakeLabel = text(detailBody, "CanMake", Theme.Fonts.BodyBold, 13, P.Good)
canMakeLabel.AnchorPoint = Vector2.new(1, 0)
canMakeLabel.Position = UDim2.new(1, 0, 0, L.heroHeight + 38 + CHIP_HEIGHT)
canMakeLabel.Size = UDim2.fromOffset(110, 14)
canMakeLabel.TextXAlignment = Enum.TextXAlignment.Right

-- The craft button. Green when it will work; grey when it will not, saying why.
local craft = PixelUI.button(detailBody, {
	name = "Craft",
	color = "green",
	textSize = Theme.TextSize.Body,
	size = UDim2.new(1, 0, 0, L.buttonHeight),
})
local craftButton = craft.button
local craftLabel = craft.label
craftButton.Position = UDim2.new(0, 0, 1, -L.buttonHeight)
craftLabel.ZIndex = 2

-- Fills left to right while a batch is being made, under the label and inside
-- the outline.
local craftTrack = frame(craft.content, "Track")
craftTrack.Position = UDim2.fromOffset(PixelUI.Scale, PixelUI.Scale)
craftTrack.Size = UDim2.new(1, -PixelUI.Scale * 2, 1, -PixelUI.Scale * 2)
local craftProgress = frame(craftTrack, "Progress", Color3.new(1, 1, 1), 0.72)
craftProgress.Size = UDim2.fromScale(0, 1)

local noSelection = text(detail, "NoSelection", Theme.Fonts.Body, Theme.TextSize.Small, P.InkFaint)
noSelection.Size = UDim2.fromScale(1, 1)
noSelection.TextXAlignment = Enum.TextXAlignment.Center
noSelection.Text = "Pick a recipe"
noSelection.Visible = false

-- === Toast ==================================================================

-- Results appear as a pill just under the window, where they do not cover the
-- thing being crafted.
local toast = PixelUI.image(root, "tooltip")
toast.Name = "Toast"
toast.AnchorPoint = Vector2.new(0.5, 0)
toast.Position = UDim2.new(0.5, 0, 1, 14)
toast.Size = UDim2.fromOffset(0, 40)
toast.AutomaticSize = Enum.AutomaticSize.X
toast.ImageTransparency = 1

local toastPadding = Instance.new("UIPadding")
toastPadding.PaddingLeft = UDim.new(0, 20)
toastPadding.PaddingRight = UDim.new(0, 20)
toastPadding.Parent = toast

local toastLabel = text(toast, "Label", Theme.Fonts.BodyBold, Theme.TextSize.Body, P.OnWood)
toastLabel.Size = UDim2.fromScale(0, 1)
toastLabel.AutomaticSize = Enum.AutomaticSize.X
toastLabel.TextTransparency = 1

local toastToken = 0

local function showToast(message, tone)
	toastToken += 1
	local token = toastToken

	toastLabel.Text = message
	toastLabel.TextColor3 = if tone == "bad" then P.BadLight elseif tone == "good" then P.GoodLight else P.OnWood

	TweenService:Create(toast, Theme.Tween.Fade, { ImageTransparency = 0 }):Play()
	TweenService:Create(toastLabel, Theme.Tween.Fade, { TextTransparency = 0 }):Play()

	task.delay(TOAST_SECONDS, function()
		if token ~= toastToken then
			return
		end
		TweenService:Create(toast, Theme.Tween.Fade, { ImageTransparency = 1 }):Play()
		TweenService:Create(toastLabel, Theme.Tween.Fade, { TextTransparency = 1 }):Play()
	end)
end

local function hideToast()
	toastToken += 1
	toast.ImageTransparency = 1
	toastLabel.TextTransparency = 1
end

-- ---------------------------------------------------------------------------
-- Fitting to the screen
-- ---------------------------------------------------------------------------

local function fit()
	local size = Responsive.viewport()
	if size.X <= 0 or size.Y <= 0 then
		return
	end

	-- The tutorial's objective bar lives in the top bar row and folds up
	-- while this window is open, so the window has the whole screen.
	local right = size.X
	local room = right - GUIDE_MARGIN

	-- A phone held sideways keeps TOUCH_SCALE and gets shorter instead; the
	-- grid and the ingredients scroll. Responsive.fitWindow.
	if Responsive.isTouch() then
		local scale, height, centre = Responsive.fitWindow(L.width, L.height, TOUCH_MIN_HEIGHT, TOUCH_SCALE, right)
		root.Size = UDim2.fromOffset(L.width, height)
		rootScale.Scale = scale
		root.Position = UDim2.fromOffset(centre.X, centre.Y)
		return
	end
	root.Size = UDim2.fromOffset(L.width, L.height)

	local fits = math.min(size.Y * 0.88 / L.height, math.min(size.X * 0.94, room) / L.width)
	local scale = math.min(math.max(1, size.Y / DESIGN_HEIGHT), fits)
	scale = math.min(math.max(scale, MIN_SCALE), math.max(fits, 0.1))
	rootScale.Scale = scale

	local centre = math.min(size.X / 2, right - L.width * scale / 2)
	root.Position = UDim2.new(0, centre, 0.5, 0)
end

screen:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)

-- ---------------------------------------------------------------------------
-- Rendering
-- ---------------------------------------------------------------------------

local selectRecipe -- defined below; tiles call it

local function refreshFilterChip()
	PixelUI.apply(filterBox, if craftableOnly then "checkbox_on" else "checkbox_off")
	filterLabel.TextColor3 = if craftableOnly then P.Ink else P.InkSoft
end

-- What a tile looks like for its state: affordable or not.
local function paintTile(entry)
	local affordable = canAfford(entry.recipe)
	entry.tile.ImageColor3 = if affordable then Color3.new(1, 1, 1) else P.Disabled
	dimIcon(entry.icon, not affordable)
end

local function paintTiles()
	for _, entry in pairs(tiles) do
		paintTile(entry)
	end
end

local function showTip(entry)
	tipLabel.Text = displayName(entry.recipe.output.item)
	tipLabel.TextColor3 = if Theme.rarityRank(rarityOf(entry.recipe.output.item)) > 1
		then Theme.rarityColor(rarityOf(entry.recipe.output.item)):Lerp(Color3.new(1, 1, 1), 0.35)
		else P.OnWood
	-- In the window's own (unscaled) pixels: screen offset over the scale.
	local scale = math.max(rootScale.Scale, 0.01)
	local offset = (entry.tile.AbsolutePosition - window.AbsolutePosition) / scale
	local width = entry.tile.AbsoluteSize.X / scale
	tip.Position = UDim2.fromOffset(offset.X + width / 2, offset.Y - 4)
	tip.Visible = true
end

local function newTile(recipe, order)
	local entry = { recipe = recipe }

	local tile = Instance.new("ImageButton")
	tile.Name = recipe.id
	tile.AutoButtonColor = false
	tile.BackgroundTransparency = 1
	tile.BorderSizePixel = 0
	tile.LayoutOrder = order
	tile.Parent = grid
	SlotArt.apply(tile)
	entry.tile = tile

	-- 32 pixels: the 16-texel icons at a whole 2x.
	local icon = iconLabel(tile, 32)
	icon.AnchorPoint = Vector2.new(0.5, 0.5)
	icon.Position = UDim2.fromScale(0.5, 0.5)
	icon.ZIndex = tile.ZIndex + 1
	entry.icon = icon
	showItem(icon, recipe.output.item)

	if recipe.output.count > 1 then
		local count = text(tile, "Count", Theme.Fonts.Number, 14, Color3.new(1, 1, 1))
		count.Size = UDim2.fromScale(0.92, 0.36)
		count.Position = UDim2.fromScale(0, 0.62)
		count.TextXAlignment = Enum.TextXAlignment.Right
		count.TextStrokeTransparency = 0.4
		count.ZIndex = tile.ZIndex + 3
		count.Text = tostring(recipe.output.count)
	end

	tile.MouseEnter:Connect(function()
		showTip(entry)
		Sounds.play("ui.hover")
	end)
	tile.MouseLeave:Connect(function()
		tip.Visible = false
	end)
	tile.MouseButton1Click:Connect(function()
		if not (selectedRecipe and selectedRecipe.id == recipe.id) then
			Sounds.play("ui.click")
			selectRecipe(recipe)
		end
	end)

	paintTile(entry)
	tiles[recipe.id] = entry
	return entry
end

local function clearGrid()
	selectionRing.Parent = nil
	tip.Visible = false
	for _, entry in pairs(tiles) do
		-- Destroying releases each tile's live view back to ItemPreview's cap.
		entry.tile:Destroy()
	end
	table.clear(tiles)
end

-- The rail's counts: how many of each tab's recipes can be made right now.
local function refreshRail()
	local total, ready = {}, {}
	for _, recipe in ipairs(available) do
		local id = RecipeCategories.of(recipe.output.item)
		total[id] = (total[id] or 0) + 1
		total.All = (total.All or 0) + 1
		if canAfford(recipe) then
			ready[id] = (ready[id] or 0) + 1
			ready.All = (ready.All or 0) + 1
		end
	end

	for id, row in pairs(railRows) do
		local selected = id == category
		PixelUI.apply(row.button, if selected then "row_selected" elseif row.hovered then "row_hover" else "row")
		local any = (total[id] or 0) > 0
		row.label.TextColor3 = if selected then P.Ink elseif any then P.InkSoft else P.InkFaint
		dimIcon(row.icon, not any)
		local n = ready[id] or 0
		row.count.Text = if n > 0 then tostring(math.min(n, 99)) else ""
	end
end

--[[
	Rebuilds the grid for the sources, the tab, the search and the filter.

	Recipes you can make right now come first, in book order, then the rest.
	Sorted here only, never on an inventory change: a grid that reshuffles
	itself while you craft from it moves the tile out from under the cursor.
]]
local function buildGrid()
	clearGrid()

	local ready, rest = {}, {}
	for _, recipe in ipairs(available) do
		if inCategory(recipe, category) and matchesSearch(recipe) then
			if canAfford(recipe) then
				table.insert(ready, recipe)
			elseif not craftableOnly then
				table.insert(rest, recipe)
			end
		end
	end

	table.clear(shown)
	for _, recipe in ipairs(ready) do
		table.insert(shown, recipe)
	end
	for _, recipe in ipairs(rest) do
		table.insert(shown, recipe)
	end
	for order, recipe in ipairs(shown) do
		newTile(recipe, order)
	end

	grid.CanvasPosition = Vector2.zero
	refreshRail()

	local empty = #shown == 0
	emptyNote.Visible = empty
	if empty then
		if searchQuery ~= "" then
			emptyTitle.Text = "No matches"
			emptyHint.Text = string.format("Nothing you can make here is called \"%s\".", searchBox.Text)
		elseif craftableOnly then
			emptyTitle.Text = "Nothing you can make yet"
			emptyHint.Text = "Untick Can craft to see every recipe here and what each one needs."
		else
			emptyTitle.Text = "Nothing to make here"
			emptyHint.Text = "Stand beside a crafting station to add its recipes."
		end
		selectRecipe(nil)
		return
	end

	-- Keep the current choice if it is still on show, so typing or walking
	-- does not yank the detail panel away mid-read.
	local keep = selectedRecipe and tiles[selectedRecipe.id] and selectedRecipe
	selectRecipe(keep or shown[1])
end

-- Scrolls the grid so a tile's row is in view, from its place in the layout.
local function scrollTo(entry)
	if not entry then
		return
	end
	local row = math.floor((entry.tile.LayoutOrder - 1) / L.columns)
	local top = row * (L.tile + L.tileGap)
	local visible = grid.AbsoluteWindowSize.Y / math.max(rootScale.Scale, 0.01)
	if top + L.tile > grid.CanvasPosition.Y + visible or top < grid.CanvasPosition.Y then
		grid.CanvasPosition = Vector2.new(0, math.max(0, top - (visible - L.tile) / 2))
	end
end

local function newIngredientRow(ingredient, order)
	local row = PixelUI.image(ingredients, "row")
	row.Name = ingredient.item
	row.Size = UDim2.new(1, -4, 0, L.ingredientHeight)
	row.LayoutOrder = order

	-- The ingredient's icon at a whole 2x, straight on the row.
	local icon = iconLabel(row, 32)
	icon.Position = UDim2.fromOffset(3, (L.ingredientHeight - 32) / 2)
	icon.ZIndex = row.ZIndex + 1
	ItemThumbnails.bind(icon, ingredient.item, function(image)
		if image == "" then
			ItemPreview.fillSlot(icon, ingredient.item)
		end
	end)

	local have = held(ingredient.item)
	local enough = have >= ingredient.count

	local name = text(row, "Name", Theme.Fonts.Body, 13, if enough then P.Ink else P.InkSoft)
	name.Position = UDim2.fromOffset(38, 0)
	name.Size = UDim2.new(1, -38 - 46, 1, 0)
	name.TextTruncate = Enum.TextTruncate.AtEnd
	name.Text = displayName(ingredient.item)

	local tally = text(row, "Tally", Theme.Fonts.Number, 13, if enough then P.Good else P.Bad)
	tally.AnchorPoint = Vector2.new(1, 0)
	tally.Position = UDim2.new(1, -8, 0, 0)
	tally.Size = UDim2.fromOffset(44, L.ingredientHeight)
	tally.TextXAlignment = Enum.TextXAlignment.Right
	tally.Text = string.format("%d/%d", math.min(have, 999), ingredient.count)
end

local function refreshIngredients(recipe)
	for _, child in ipairs(ingredients:GetChildren()) do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end
	if recipe then
		for order, ingredient in ipairs(recipe.ingredients) do
			newIngredientRow(ingredient, order)
		end
	end
end

-- The most the stepper will go to: what can be afforded, within one batch.
local function quantityLimit()
	return math.clamp(craftableCount(selectedRecipe), 1, MAX_BATCH)
end

local function refreshCraftButton()
	local recipe = selectedRecipe
	if not recipe then
		return
	end

	local affordable = canAfford(recipe)
	quantity = math.clamp(quantity, 1, quantityLimit())
	quantityLabel.Text = tostring(quantity)

	local possible = craftableCount(recipe)
	canMakeLabel.Text = if possible > 0 then string.format("Can make %d", math.min(possible, 999)) else ""

	if batch then
		craftLabel.Text = string.format("CRAFTING %d / %d", batch.done, batch.total)
	elseif not affordable then
		craftLabel.Text = "NEED MATERIALS"
	elseif quantity > 1 then
		craftLabel.Text = string.format("CRAFT \u{00D7}%d", quantity)
	else
		craftLabel.Text = "CRAFT"
	end

	craft.setStyle(if (affordable and batch == nil) or batch then "green" else "disabled")
	craftProgress.Size = UDim2.fromScale(if batch then batch.done / batch.total else 0, 1)

	minusButton.Visible = affordable
	plusButton.Visible = affordable
	maxButton.Visible = affordable
	quantityLabel.Visible = affordable
	canMakeLabel.Visible = affordable
end

local whereChip = nil

local function refreshDetail()
	local recipe = selectedRecipe

	detailBody.Visible = recipe ~= nil
	noSelection.Visible = recipe == nil

	-- The ring follows the selection.
	local entry = recipe and tiles[recipe.id]
	selectionRing.Parent = if entry then entry.tile else nil

	if not recipe then
		ItemPreview.releaseSlot(heroIcon)
		ItemThumbnails.bind(heroIcon, nil)
		refreshIngredients(nil)
		return
	end

	local item = recipe.output.item
	local rarity = rarityOf(item)
	local rarityColor = Theme.rarityColor(rarity)

	showItem(heroIcon, item)
	heroGlow.BackgroundColor3 = rarityColor
	heroCount.Text = if recipe.output.count > 1 then "\u{00D7}" .. tostring(recipe.output.count) else ""

	nameLabel.Text = displayName(item)
	nameLabel.TextColor3 = if Theme.rarityRank(rarity) > 1 then Theme.rarityInk(rarity) else P.Ink

	if whereChip then
		whereChip:Destroy()
	end
	local chip, label = newChip(whereRow, "Station", 1, recipe.station)
	label.Text = if recipe.station then StationConfig.getDisplayName(recipe.station) else "By hand"
	whereChip = chip

	refreshIngredients(recipe)
	refreshCraftButton()
end

function selectRecipe(recipe)
	if not (selectedRecipe and recipe and selectedRecipe.id == recipe.id) then
		quantity = 1
	end
	selectedRecipe = recipe
	refreshDetail()
end

local function setCategory(id)
	if id == category then
		return
	end
	category = id
	buildGrid()
end

-- One rail row per tab: its item drawn small, its name, and how many of its
-- recipes can be made right now.
for order, def in ipairs(RecipeCategories.List) do
	local row = { hovered = false }

	local button = Instance.new("ImageButton")
	button.Name = def.id
	button.AutoButtonColor = false
	button.BackgroundTransparency = 1
	button.BorderSizePixel = 0
	button.Size = UDim2.new(1, 0, 0, L.railRow)
	button.LayoutOrder = order
	button.Parent = rail
	PixelUI.apply(button, "row")
	row.button = button

	local icon
	if def.icon then
		icon = iconLabel(button, 32)
		icon.Position = UDim2.fromOffset(4, (L.railRow - 32) / 2)
		icon.ZIndex = button.ZIndex + 1
		-- Drawn once the window opens: a live view (the tools) holds a share
		-- of ItemPreview's cap, which a closed window should not.
		row.item = def.icon
	else
		icon = PixelUI.image(button, "icon_star", 1.5)
		icon.AnchorPoint = Vector2.new(0.5, 0.5)
		icon.Position = UDim2.fromOffset(20, L.railRow / 2)
	end
	row.icon = icon

	local label = text(button, "Label", Theme.Fonts.BodyBold, 13, P.InkSoft)
	label.Position = UDim2.fromOffset(42, 0)
	label.Size = UDim2.new(1, -46, 1, 0)
	label.TextTruncate = Enum.TextTruncate.AtEnd
	label.Text = def.label
	row.label = label

	-- How many can be made now, on the icon's corner like a stack count.
	local count = text(button, "Count", Theme.Fonts.Number, 13, P.GoodLight)
	count.AnchorPoint = Vector2.new(1, 1)
	count.Position = UDim2.new(0, 40, 1, 0)
	count.Size = UDim2.fromOffset(30, 16)
	count.TextXAlignment = Enum.TextXAlignment.Right
	count.TextStrokeColor3 = Color3.fromRGB(43, 24, 16)
	count.TextStrokeTransparency = 0
	count.ZIndex = button.ZIndex + 3
	row.count = count

	button.MouseEnter:Connect(function()
		row.hovered = true
		refreshRail()
		Sounds.play("ui.hover")
	end)
	button.MouseLeave:Connect(function()
		row.hovered = false
		refreshRail()
	end)
	button.MouseButton1Click:Connect(function()
		if category ~= def.id then
			Sounds.play("ui.tab")
			setCategory(def.id)
		end
	end)

	railRows[def.id] = row
end

local function drawRailIcons(on)
	for _, row in pairs(railRows) do
		if row.item then
			if on then
				showItem(row.icon, row.item)
			else
				ItemPreview.releaseSlot(row.icon)
			end
		end
	end
end

-- ---------------------------------------------------------------------------
-- Sources
-- ---------------------------------------------------------------------------

local function refreshHeader()
	for _, child in ipairs(sourceRow:GetChildren()) do
		if child:IsA("GuiObject") and child ~= withCaption then
			child:Destroy()
		end
	end

	for order, id in ipairs(orderedSources(sources)) do
		local _, label = newChip(sourceRow, id, order, if id == HAND then nil else id)
		label.Text = StationConfig.getDisplayName(id)
	end

	local list = orderedSources(sources)
	if #list == 1 then
		local hint = text(sourceRow, "Hint", Theme.Fonts.Body, 13, P.OnWoodDim)
		hint.Size = UDim2.fromOffset(0, 20)
		hint.AutomaticSize = Enum.AutomaticSize.X
		hint.LayoutOrder = 99
		hint.Text = "- stand by a station for more"
	end

	-- A touch screen has no keys to name: the window's X closes it there.
	closeHint.Text = if Responsive.isTouch() then "Tap X to close"
		elseif openedAtStation then "E or Esc to close"
		else "B or Esc to close"
end

-- Looks again for stations in range; rebuilds the grid only if that changed.
local function refreshSources(force)
	local found = findSources()
	local key = table.concat(orderedSources(found), ",")
	if key == sourceKey and not force then
		return
	end

	log("sources", key)
	sources = found
	sourceKey = key
	available = RecipeBook.getForStations(sources)
	refreshHeader()
	buildGrid()
end

-- ---------------------------------------------------------------------------
-- Crafting
-- ---------------------------------------------------------------------------

local function finishBatch(message, tone)
	batch = nil
	if message then
		showToast(message, tone)
	end
	refreshCraftButton()
end

local function sendNext()
	if not batch then
		return
	end
	batch.sentAt = os.clock()
	log("craft request", batch.recipe.id, batch.done + 1, "/", batch.total)
	RequestCraft:FireServer(batch.recipe.id)
end

-- One place that starts a craft, so the button and the Enter key cannot
-- drift into behaving differently.
local function requestCraft()
	local recipe = selectedRecipe
	if not recipe or batch then
		return
	end

	if not canAfford(recipe) then
		Sounds.play("ui.denied")
		Motion.shake(detail, 6)
		showToast("Not enough materials", "bad")
		return
	end

	batch = {
		recipe = recipe,
		total = math.clamp(quantity, 1, quantityLimit()),
		done = 0,
		sentAt = os.clock(),
	}
	refreshCraftButton()
	sendNext()
end

CraftingResult.OnClientEvent:Connect(function(ok, recipeId, message)
	log("craft result", ok, recipeId, message)

	-- A result for something other than the running batch - a stale reply
	-- after a cancel - only gets reported.
	if not batch or recipeId ~= batch.recipe.id then
		if not ok and message then
			showToast(message, "bad")
		end
		return
	end

	if not ok then
		Sounds.play("craft.fail")
		Motion.shake(detail, 6)
		local made = batch.done
		finishBatch(
			if made > 0 then string.format("Made %d, then: %s", made, tostring(message)) else tostring(message),
			"bad"
		)
		return
	end

	batch.done += 1
	Sounds.play("craft.success")
	Motion.pulse(hero, 1.06)
	refreshCraftButton()

	if batch.done >= batch.total then
		local recipe = batch.recipe
		local made = batch.done * recipe.output.count
		finishBatch(
			if made > 1
				then string.format("Crafted %d \u{00D7} %s", made, displayName(recipe.output.item))
				else string.format("Crafted %s", displayName(recipe.output.item)),
			"good"
		)
		return
	end

	task.delay(CRAFT_GAP, sendNext)
end)

-- ---------------------------------------------------------------------------
-- Open / close
-- ---------------------------------------------------------------------------

local function fadeShadows(visible, info)
	for _, layer in ipairs(shadows) do
		TweenService:Create(layer.frame, info, {
			BackgroundTransparency = if visible then layer.transparency else 1,
		}):Play()
	end
end

-- `stationId` is the station whose prompt opened it, or nil for B.
local function open(stationId)
	log("open", stationId or "Hand")

	local wasOpen = isOpen
	isOpen = true
	openedAtStation = stationId ~= nil
	screen.Enabled = true
	fit()
	hideToast()

	if not wasOpen then
		drawRailIcons(true)
	end

	-- Opened at a station: show everything, starting with what it makes.
	if stationId then
		category = RecipeCategories.All
	end
	refreshSources(true)
	if stationId then
		-- The first of its recipes as drawn, so one you can make if any.
		for _, recipe in ipairs(shown) do
			if recipe.station == stationId then
				selectRecipe(recipe)
				scrollTo(tiles[recipe.id])
				break
			end
		end
	end

	if not wasOpen then
		Sounds.play("ui.open")
		Motion.openPanel(window, 1)
		fadeShadows(true, Theme.Tween.Open)
		TweenService:Create(backdrop, Theme.Tween.Open, {
			BackgroundTransparency = Theme.Transparency.Backdrop,
		}):Play()
		MenuState.setOpen(MENU_NAME, true)
	end
end

local function close()
	if not isOpen then
		return
	end

	log("close")
	isOpen = false
	openedAtStation = false

	-- Reopening on a search typed a session ago reads as half the recipes
	-- having disappeared.
	if searchBox.Text ~= "" then
		searchBox.Text = ""
	end
	searchBox:ReleaseFocus()

	Sounds.play("ui.close")
	TweenService:Create(backdrop, Theme.Tween.Close, { BackgroundTransparency = 1 }):Play()
	fadeShadows(false, Theme.Tween.Close)
	hideToast()

	Motion.closePanel(window, function()
		if not isOpen then
			screen.Enabled = false
			-- Hand back the live views; the inventory wants them more.
			clearGrid()
			drawRailIcons(false)
			ItemPreview.releaseSlot(heroIcon)
		end
	end)

	MenuState.setOpen(MENU_NAME, false)
end

-- ---------------------------------------------------------------------------
-- Wiring
-- ---------------------------------------------------------------------------

craftButton.MouseButton1Click:Connect(function()
	if not (selectedRecipe ~= nil and canAfford(selectedRecipe) and batch == nil) then
		Sounds.play("ui.denied")
		if not batch then
			Motion.shake(detail, 6)
			showToast("Not enough materials", "bad")
		end
		return
	end
	Sounds.play("ui.click")
	requestCraft()
end)

closeButton.MouseButton1Click:Connect(function()
	Sounds.play("ui.click")
	close()
end)

local function stepQuantity(delta)
	local nextValue = math.clamp(quantity + delta, 1, quantityLimit())
	if nextValue == quantity then
		Sounds.play("ui.denied")
		return
	end
	quantity = nextValue
	refreshCraftButton()
end

minusButton.MouseButton1Click:Connect(function()
	Sounds.play("ui.click")
	stepQuantity(-1)
end)
plusButton.MouseButton1Click:Connect(function()
	Sounds.play("ui.click")
	stepQuantity(1)
end)
maxButton.MouseButton1Click:Connect(function()
	Sounds.play("ui.click")
	quantity = quantityLimit()
	refreshCraftButton()
end)

filterChip.MouseButton1Click:Connect(function()
	craftableOnly = not craftableOnly
	Sounds.play("ui.tab")
	refreshFilterChip()
	buildGrid()
end)

clearSearch.MouseButton1Click:Connect(function()
	Sounds.play("ui.click")
	searchBox.Text = ""
end)

searchBox.Focused:Connect(function()
	searchField.ImageColor3 = SEARCH_FOCUSED
end)

-- Enter in the search box crafts the selection, so a player can type a name
-- and make it without reaching for the mouse.
searchBox.FocusLost:Connect(function(enterPressed)
	searchField.ImageColor3 = SEARCH_IDLE
	if enterPressed and selectedRecipe then
		requestCraft()
	end
end)

-- A search looks through every tab: typing jumps to All.
searchBox:GetPropertyChangedSignal("Text"):Connect(function()
	clearSearch.Visible = searchBox.Text ~= ""

	local query = string.lower(searchBox.Text)
	if query == searchQuery then
		return
	end
	searchQuery = query
	if query ~= "" then
		category = RecipeCategories.All
	end
	if isOpen then
		buildGrid()
	end
end)

-- Clicking the dimmed area outside the window closes it. The window is drawn
-- over the backdrop, so clicks on the panel never reach here.
backdrop.InputBegan:Connect(function(input)
	if isOpen and (input.UserInputType == Enum.UserInputType.MouseButton1
		or input.UserInputType == Enum.UserInputType.Touch) then
		close()
	end
end)

-- TouchControls' Craft button, as B.
MenuState.OpenRequested:Connect(function(name)
	if name == MENU_NAME and not isOpen then
		open(nil)
	end
end)

MenuState.CloseRequested:Connect(function(name)
	if name == MENU_NAME then
		close()
	end
end)

-- Through the mirror rather than the remote: the wire carries only the slots
-- that moved, and the mirror reassembles the whole bag these totals need.
InventoryMirror.onChanged(function(snapshot)
	table.clear(heldCounts)
	for _, slot in pairs(snapshot or {}) do
		if type(slot) == "table" and slot.name then
			heldCounts[slot.name] = (heldCounts[slot.name] or 0) + (slot.count or 0)
		end
	end

	if isOpen then
		paintTiles()
		refreshRail()
		refreshDetail()
	end
end)

UserInputService.InputBegan:Connect(function(input, processed)
	if processed then
		return
	end

	local key = input.KeyCode
	if key == Enum.KeyCode.B then
		if isOpen then
			close()
		else
			open(nil)
		end
	elseif not isOpen then
		return
	elseif key == Enum.KeyCode.Escape then
		close()
	elseif key == Enum.KeyCode.E and openedAtStation then
		-- E opened it, so E shuts it. The station's prompt hears this same
		-- press, in no fixed order; `closedAt` keeps it from reopening.
		closedAt = os.clock()
		close()
	elseif key == Enum.KeyCode.Return or key == Enum.KeyCode.KeypadEnter then
		-- Only reached when the search box does not have focus; typing sets
		-- `processed` and the box handles its own Enter.
		requestCraft()
	end
end)

--[[
	E beside a placed station - its prompt - opens the window, and E again
	shuts it. The prompt carries the station id as an attribute, which keeps
	this generic: a new station type needs no case here. Storage stations are
	ChestClient's.
]]
ProximityPromptService.PromptTriggered:Connect(function(prompt, triggeringPlayer)
	if triggeringPlayer ~= player then
		return
	end

	local stationId = prompt:GetAttribute("StationId")
	log("prompt triggered, station =", tostring(stationId))

	local def = type(stationId) == "string" and StationConfig.get(stationId)
	if not def or def.storage then
		return
	end

	-- The same E press already shut this window through InputBegan.
	if os.clock() - closedAt < 0.3 then
		return
	end

	if isOpen then
		close()
	else
		open(stationId)
	end
end)

-- Two full-screen menus at once is never what anyone wants; the pause menu
-- wins because it is the one with the escape hatch.
MenuState.Changed:Connect(function(name, opened)
	if name == "PauseMenu" and opened and isOpen then
		close()
	end
end)


-- While open: stations coming into or going out of range, and a batch that
-- stopped hearing back from the server.
task.spawn(function()
	while true do
		task.wait(WATCH_INTERVAL)

		if isOpen then
			refreshSources(false)
			if batch and os.clock() - batch.sentAt > CRAFT_TIMEOUT then
				finishBatch("Crafting stopped - no answer from the server", "bad")
			end
		end
	end
end)

-- The grid itself is built when the window opens, not here: tiles take live
-- item views from ItemPreview's shared cap, and a closed window holding them
-- would starve the inventory.
refreshFilterChip()
RequestFullInventory:FireServer()
