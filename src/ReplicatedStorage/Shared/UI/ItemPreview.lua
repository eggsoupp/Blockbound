--[[
	ItemPreview

	The inventory's hover tooltip (name, type, description, effects, rarity;
	no 3D view), plus
	small live 3D views inside the slots themselves.

		ItemPreview.mount(inventoryGui)
		ItemPreview.show("GoldPickaxe", slotFrame)
		ItemPreview.hide()
		ItemPreview.fillSlot(icon, "GoldPickaxe")

	WHAT A VIEWPORTFRAME COSTS (measured 2026-11-26, Studio): the engine
	renders a ViewportFrame again only when something in it or its size
	changes, so a still slot view costs next to nothing and a hidden one
	nothing at all. Creating one, filling it and its first render cost about
	0.5 ms of render CPU each: 34 new views at once took a frame's render CPU
	from 5 ms to 22 ms. So slot views are made once per item and kept, hidden
	with their row, rather than rebuilt every time the bag opens; and the
	tooltip has no 3D view, because hovering along a row re-rendered it on
	every slot.

	Prepared models are cached because filling a row would otherwise re-clone
	and re-pose per slot.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ItemDefinitions = require(ReplicatedStorage:WaitForChild("ItemDefinitions"))

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Theme = require(Shared:WaitForChild("UI"):WaitForChild("Theme"))
local ItemModels = require(script.Parent:WaitForChild("ItemModels"))
local ItemRenders = require(script.Parent:WaitForChild("ItemRenders"))
local PixelUI = require(script.Parent:WaitForChild("PixelUI"))
local WeaponClasses = require(Shared:WaitForChild("Combat"):WaitForChild("WeaponClasses"))
local AccessoryText = require(Shared:WaitForChild("Accessories"):WaitForChild("AccessoryText"))

local ItemPreview = {}

-- No height: the description wraps to whatever it is and AutomaticSize grows
-- the panel. `estimate` is only used on the first frame of the first hover,
-- before there is a measured height to place against.
local PANEL = {
	width = 240,
	nameHeight = 20,
	gap = 10,
	edge = 10,
	estimate = 80,
}

-- Sized to a full bag of distinct items: a smaller cache would evict models
-- the same inventory open is about to clone again.
local CACHE_LIMIT = 48

-- Slack on the camera distance once the silhouette is measured. 1 puts the
-- item's edges exactly on the frame's.
local SLOT_MARGIN = 1.04

-- Used only before a viewport has been laid out and can report its own shape.
local SLOT_ASPECT = 1

local panel: Frame? = nil
local nameLabel: TextLabel? = nil
local typeLabel: TextLabel? = nil
local descriptionLabel: TextLabel? = nil
local effectsLabel: TextLabel? = nil
local rarityLabel: TextLabel? = nil

--[[
	THE TOOLTIP, top to bottom, the same for every item:

		Name            in its rarity's colour
		Type            "Weapon - Katana", "Armor - Helmet", "Accessory", "Block"...
		Description     what it is, in a line or two
		Effects         accessories and armour only: every buff and effect
		Rarity          "Legendary", in its colour

	A part with nothing to say (no description, no effects) is hidden, and the
	list layout closes the gap.
]]

-- Classification -> the word shown on the type line.
local TYPE_NAMES = {
	Weapon = "Weapon",
	Pickaxe = "Tool",
	Tool = "Tool",
	Armor = "Armor",
	Accessory = "Accessory",
	Material = "Material",
	Block = "Block",
	Food = "Food",
	Consumable = "Consumable",
	Tome = "Tome",
	Key = "Key",
	Ammo = "Ammo",
	Currency = "Currency",
	Collectible = "Collectible",
	Workbench = "Crafting Station",
}

-- <Material>Armor / Helmet / Greaves -> which piece of a suit it is.
local ARMOR_PIECES = {
	{ "Helmet$", "Helmet" },
	{ "Greaves$", "Greaves" },
	{ "Armor$", "Chestplate" },
}

local function typeLine(itemName: string, definition): string
	local classification = definition.classification
	local base = TYPE_NAMES[classification] or classification or "Item"

	if definition.decor == true then
		return "Furniture"
	end

	if classification == "Weapon" then
		local class = WeaponClasses.label(definition)
		if class then
			-- "Sword -> Katana" reads as the subclass alone once the line says Weapon.
			class = string.match(class, "-> (.+)$") or class
			return base .. " - " .. class
		end
		return base
	end

	if classification == "Pickaxe" then
		return base .. " - Pickaxe"
	end

	if classification == "Armor" then
		for _, row in ipairs(ARMOR_PIECES) do
			if string.find(itemName, row[1]) then
				return base .. " - " .. row[2]
			end
		end
		return base
	end

	if classification == "Accessory" and definition.gearGroup == "Wings" then
		return base .. " - Wings"
	end

	return base
end

-- The description's text, with the weapon class line it used to carry taken
-- off (the type line says it now).
local function descriptionOf(definition): string
	local text = definition.description
	return if type(text) == "string" then text else ""
end

-- itemName -> prepared Model, unparented while not shown.
local prepared: { [string]: Model } = {}
local order: { string } = {}

local shownItem: string? = nil

-- ---------------------------------------------------------------------------
-- Building the panel
-- ---------------------------------------------------------------------------

-- Safe to call more than once. Everything below quietly does nothing until it
-- has run, so a UI that never mounts a preview simply never gets one.
--[[
	The tooltip has a ScreenGui of its own, above every HUD and window: inside
	the inventory's (DisplayOrder 5) it drew under the ability and health bars,
	which share that order. `parent` is the inventory's ScreenGui; the
	tooltip's sits beside it and copies its inset, so a slot's AbsolutePosition
	means the same in both.
]]
local TOOLTIP_DISPLAY_ORDER = 30

local function textLine(frame: GuiObject, name: string, order: number, font: Font, size: number, color: Color3): TextLabel
	local label = Instance.new("TextLabel")
	label.Name = name
	label.LayoutOrder = order
	label.Size = UDim2.new(1, 0, 0, 0)
	label.AutomaticSize = Enum.AutomaticSize.Y
	label.BackgroundTransparency = 1
	label.FontFace = font
	label.TextSize = size
	label.TextColor3 = color
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.TextYAlignment = Enum.TextYAlignment.Top
	label.TextWrapped = true
	label.Text = ""
	label.ZIndex = frame.ZIndex + 1
	label.Parent = frame
	return label
end

-- Safe to call more than once. Everything below quietly does nothing until it
-- has run, so a UI that never mounts a preview simply never gets one.
function ItemPreview.mount(parent: Instance)
	if panel then
		return
	end

	local host: Instance = parent
	if parent:IsA("LayerCollector") and parent.Parent then
		local gui = Instance.new("ScreenGui")
		gui.Name = "ItemTooltip"
		gui.ResetOnSpawn = false
		gui.DisplayOrder = TOOLTIP_DISPLAY_ORDER
		gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
		gui.IgnoreGuiInset = if parent:IsA("ScreenGui") then parent.IgnoreGuiInset else true
		gui.Parent = parent.Parent
		host = gui
	end

	-- The pixel kit's dark tooltip: it sits over parchment, so it has to be the
	-- one dark thing on that screen to read as floating above it.
	local frame = PixelUI.image(nil, "tooltip")
	frame.Name = "ItemPreview"
	frame.Size = UDim2.fromOffset(PANEL.width, 0)
	frame.AutomaticSize = Enum.AutomaticSize.Y
	frame.Visible = false
	frame.ZIndex = 60
	frame.Parent = host

	PixelUI.padTo(frame, "tooltip", PANEL.edge - PixelUI.Scale * 2)

	-- Stacked, not positioned: each part's height is its text's, so
	-- everything under it moves when the text does.
	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Vertical
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Padding = UDim.new(0, 4)
	layout.Parent = frame

	nameLabel = textLine(frame, "Name", 1, Theme.Fonts.BodyBold, Theme.TextSize.Body, Theme.Color.Text)
	typeLabel = textLine(frame, "Type", 2, Theme.Fonts.Body, Theme.TextSize.Small, Theme.PixelColor.OnWoodDim)
	descriptionLabel = textLine(frame, "Description", 3, Theme.Fonts.Body, Theme.TextSize.Small, Theme.PixelColor.OnWood)

	-- Rich text: buff lines in green, effect lines in gold (AccessoryText).
	local effects = textLine(frame, "Effects", 4, Theme.Fonts.Body, Theme.TextSize.Small, Theme.PixelColor.OnWood)
	effects.RichText = true
	effectsLabel = effects

	rarityLabel = textLine(frame, "Rarity", 5, Theme.Fonts.BodyBold, Theme.TextSize.Small, Theme.Color.Text)

	panel = frame
end

-- ---------------------------------------------------------------------------
-- Preparing a model
-- ---------------------------------------------------------------------------

local function remember(itemName: string, model: Model)
	prepared[itemName] = model
	table.insert(order, itemName)

	-- Slot views hold their own copies, so nothing on screen depends on these.
	while #order > CACHE_LIMIT do
		local oldest = table.remove(order, 1)
		if oldest and oldest ~= itemName then
			local stale = prepared[oldest]
			prepared[oldest] = nil
			if stale then
				stale:Destroy()
			end
		end
	end
end

local function cornersOf(part: BasePart): { Vector3 }
	local half = part.Size * 0.5
	local cf = part.CFrame
	local corners = {}

	for x = -1, 1, 2 do
		for y = -1, 1, 2 do
			for z = -1, 1, 2 do
				table.insert(corners, cf * Vector3.new(half.X * x, half.Y * y, half.Z * z))
			end
		end
	end

	return corners
end

-- The world-aligned box around a set of parts. GetBoundingBox is oriented to
-- the pivot and GetExtentsSize gives no centre; framing needs both, in the
-- camera's axes.
local function worldBounds(parts: { BasePart }): (Vector3, Vector3)
	local min = Vector3.new(math.huge, math.huge, math.huge)
	local max = -min

	for _, part in ipairs(parts) do
		for _, corner in cornersOf(part) do
			min = min:Min(corner)
			max = max:Max(corner)
		end
	end

	return (min + max) * 0.5, max - min
end

--[[
	Presentation. Anything you put down - furniture, stations, blocks - is a
	"block": shown standing the way it stands in the world, its +Z front to
	the camera, turned BLOCK_YAW to show its left side and tipped BLOCK_PITCH
	to show its top. Every one the same, whatever its proportions: a door is
	tall and a sofa long, and laid on the tool diagonal they read as planks.

	Everything else is chosen by shape so nobody has to classify the catalogue
	by hand: an item whose longest side is under BLOCK_RATIO times its
	shortest is a "block", the rest are "tools" (laid along the diagonal, head
	up and left, broad side to camera - a blade seen edge-on is a line, and a
	line is not identifiable). Overridable per item with `iconPose`, and
	nudged with `iconAngle`.
]]
local BLOCK_RATIO = 1.5
local BLOCK_YAW = 35
local BLOCK_PITCH = 24

local function standsInWorld(definition): boolean
	return definition ~= nil
		and (definition.decor == true or definition.classification == "Workbench" or definition.classification == "Block")
end

-- Where a tool's long axis points on screen, and which way its broad side
-- faces. An exact 45 degrees, head to the top left, with no depth: every slot
-- reads as the same flat diagonal.
local TOOL_LONG = Vector3.new(-1, 1, 0)
local TOOL_FACE = Vector3.zAxis

-- Orthonormal frame from a primary axis and a hint for a second, with the hint
-- squared up rather than trusted. Returned as X, Y, Z for CFrame.fromMatrix,
-- where Z is the BACK vector.
local function basis(primary: Vector3, faceHint: Vector3): (Vector3, Vector3, Vector3)
	local up = primary.Unit

	local face = faceHint - up * up:Dot(faceHint)
	if face.Magnitude < 1e-3 then
		-- The hint was parallel to the primary and says nothing; any
		-- perpendicular will do.
		face = if math.abs(up.Y) < 0.9 then up:Cross(Vector3.yAxis) else up:Cross(Vector3.xAxis)
	end

	face = face.Unit
	return up:Cross(face), up, face
end

-- Baked into the model rather than applied as a camera angle, so every slot
-- view of an item shows the same pose.
local function poseModel(model: Model, parts: { BasePart }, itemName: string, handle: BasePart?, facingYaw: number)
	local centre, size = worldBounds(parts)

	local definition = ItemDefinitions[itemName]
	local axes = { { Vector3.xAxis, size.X }, { Vector3.yAxis, size.Y }, { Vector3.zAxis, size.Z } }
	table.sort(axes, function(a, b)
		return a[2] > b[2]
	end)

	local longest, shortest = axes[1], axes[3]
	local ratio = if shortest[2] > 1e-3 then longest[2] / shortest[2] else math.huge

	local kind = definition and definition.iconPose
	if kind ~= "tool" and kind ~= "block" then
		kind = if standsInWorld(definition) or ratio < BLOCK_RATIO then "block" else "tool"
	end

	local rotation

	if kind == "block" then
		-- FacingYaw first: a station model built facing some other way carries
		-- the turn that puts its front on +Z, as StationService reads it.
		rotation = CFrame.Angles(math.rad(BLOCK_PITCH), math.rad(BLOCK_YAW), 0)
			* CFrame.Angles(0, math.rad(facingYaw), 0)
	else
		local along = longest[1]
		local face = shortest[1]

		-- The handle is the end you hold, so the shaft is whichever of its own
		-- axes the model reaches furthest along, pointing away from it - that
		-- puts the business end up and to the left. The world bounding box is
		-- no use for this: a pickaxe head is nearly as wide as the shaft is long.
		-- The thinnest of the other two faces the camera. Without a handle, the
		-- model's own +axis is the guess `iconAngle` exists to correct.
		if handle then
			local reach = {}
			for _, axis in { handle.CFrame.XVector, handle.CFrame.YVector, handle.CFrame.ZVector } do
				local low, high = math.huge, -math.huge
				for _, part in parts do
					for _, corner in cornersOf(part) do
						local d = (corner - handle.Position):Dot(axis)
						low = math.min(low, d)
						high = math.max(high, d)
					end
				end
				table.insert(reach, { if high >= -low then axis else -axis, math.max(high, -low), high - low })
			end
			table.sort(reach, function(a, b)
				return a[2] > b[2]
			end)
			along = reach[1][1]
			face = if reach[2][3] < reach[3][3] then reach[2][1] else reach[3][1]
		end

		local modelX, modelY, modelZ = basis(along, face)
		local targetX, targetY, targetZ = basis(TOOL_LONG, TOOL_FACE)

		local from = CFrame.fromMatrix(Vector3.zero, modelX, modelY, modelZ)
		local to = CFrame.fromMatrix(Vector3.zero, targetX, targetY, targetZ)

		rotation = to * from:Inverse()
	end

	-- Per-item correction in degrees, applied after the rule so it reads as a
	-- nudge rather than a replacement.
	local nudge = definition and definition.iconAngle
	if typeof(nudge) == "Vector3" then
		rotation = rotation * CFrame.Angles(math.rad(nudge.X), math.rad(nudge.Y), math.rad(nudge.Z))
	end

	-- Turn in the plane of the screen, counter-clockwise, for a mesh whose
	-- shaft was modelled on a slant to its own axes.
	local roll = definition and definition.iconRoll
	if type(roll) == "number" then
		rotation = CFrame.Angles(0, 0, math.rad(roll)) * rotation
	end

	model:PivotTo(CFrame.new(centre) * rotation)
end

--[[
	A display copy of an item's model: shape and colour only, anchored, posed.
	Scripts would run inside the viewport and sounds would play from a menu, so
	those go.

	nil for the items with no model at all - most of the catalogue.
]]
local function prepare(itemName: string): Model?
	local cached = prepared[itemName]
	if cached then
		return cached
	end

	local source = ItemModels.find(itemName)
	if not source then
		return nil
	end

	local clone = source:Clone()

	for _, descendant in ipairs(clone:GetDescendants()) do
		if
			descendant:IsA("BaseScript")
			or descendant:IsA("ModuleScript")
			or descendant:IsA("Sound")
			or descendant:IsA("ParticleEmitter")
			or descendant:IsA("Trail")
			or descendant:IsA("Beam")
		then
			descendant:Destroy()
		end
	end

	-- Rebuilt as a plain Model of anchored parts: the source may be a Tool, a
	-- Model or a bare BasePart, and the caller should not have to care.
	local model = Instance.new("Model")
	model.Name = itemName

	local parts: { BasePart } = {}
	local handle: BasePart? = nil

	if clone:IsA("BasePart") then
		parts[1] = clone
	else
		for _, descendant in ipairs(clone:GetDescendants()) do
			if descendant:IsA("BasePart") then
				table.insert(parts, descendant)

				-- Decides which way up a tool is presented. Named by convention
				-- here and by requirement in ToolFactory.
				if descendant.Name == "Handle" then
					handle = descendant
				end
			end
		end
	end

	if #parts == 0 then
		model:Destroy()
		clone:Destroy()
		return nil
	end

	for _, part in ipairs(parts) do
		part.Anchored = true
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
		part.Massless = true
		part.Parent = model
	end

	-- An invisible anchor at the centre, made the pivot, so PivotTo is a clean
	-- rotation in place rather than a swing around whichever part came first.
	local centre = worldBounds(parts)

	local anchor = Instance.new("Part")
	anchor.Name = "Pivot"
	anchor.Size = Vector3.new(0.05, 0.05, 0.05)
	anchor.CFrame = CFrame.new(centre)
	anchor.Anchored = true
	anchor.CanCollide = false
	anchor.CanQuery = false
	anchor.CanTouch = false
	anchor.Transparency = 1
	anchor.Parent = model

	model.PrimaryPart = anchor

	-- A bare BasePart source IS parts[1] and has just been reparented into the
	-- model; destroying it here would destroy the preview.
	if clone ~= parts[1] then
		clone:Destroy()
	end

	poseModel(model, parts, itemName, handle, tonumber(source:GetAttribute("FacingYaw")) or 0)

	remember(itemName, model)
	return model
end

-- ---------------------------------------------------------------------------
-- Showing it
-- ---------------------------------------------------------------------------

--[[
	Framed to the item's actual silhouette rather than a bounding sphere - the
	model is already turned to face the camera, so the box's width and height
	are what will be on screen. FieldOfView is the VERTICAL angle, so the
	horizontal one is derived through the aspect ratio or a wide viewport crops
	a long item.
]]
local function frameCamera(cam: Camera, model: Model, aspect: number, margin: number)
	local parts = {}
	for _, descendant in ipairs(model:GetDescendants()) do
		if descendant:IsA("BasePart") and descendant.Name ~= "Pivot" then
			table.insert(parts, descendant)
		end
	end

	if #parts == 0 then
		return
	end

	local centre, size = worldBounds(parts)

	local vertical = math.rad(cam.FieldOfView) * 0.5
	local horizontal = math.atan(math.tan(vertical) * math.max(aspect, 0.01))

	local distance = math.max(
		(size.Y * 0.5) / math.tan(vertical),
		(size.X * 0.5) / math.tan(horizontal)
	) * margin

	-- Half the depth on top, or a thick model pokes through the near plane.
	distance += size.Z * 0.5

	cam.CFrame = CFrame.lookAt(centre + Vector3.zAxis * distance, centre)
end

-- Under the slot by preference - the eye is already there and reads downward -
-- flipping above when there is no room, since the hotbar is at the bottom.
local function positionNear(slot: GuiObject)
	local frame = panel
	local host = frame and frame.Parent

	if not (frame and host and host:IsA("GuiBase2d")) then
		return
	end

	local hostPosition = host.AbsolutePosition
	local hostSize = host.AbsoluteSize

	local slotPosition = slot.AbsolutePosition - hostPosition
	local slotSize = slot.AbsoluteSize

	local height = frame.AbsoluteSize.Y
	if height <= 0 then
		height = PANEL.estimate
	end

	local x = slotPosition.X + slotSize.X * 0.5 - PANEL.width * 0.5
	local below = slotPosition.Y + slotSize.Y + PANEL.gap

	local y = below
	if below + height > hostSize.Y - PANEL.gap then
		y = slotPosition.Y - height - PANEL.gap
	end

	x = math.clamp(x, PANEL.gap, math.max(PANEL.gap, hostSize.X - PANEL.width - PANEL.gap))
	y = math.clamp(y, PANEL.gap, math.max(PANEL.gap, hostSize.Y - height - PANEL.gap))

	frame.Position = UDim2.fromOffset(x, y)
end

-- Returns false only for a name that is neither a defined item nor a model.
function ItemPreview.show(itemName: string?, slot: GuiObject?): boolean
	if not (panel and nameLabel and typeLabel and descriptionLabel and effectsLabel and rarityLabel) then
		return false
	end

	if type(itemName) ~= "string" or not slot then
		return false
	end

	if shownItem ~= itemName then
		local definition = ItemDefinitions[itemName]
		if not definition and not ItemModels.find(itemName) then
			ItemPreview.hide()
			return false
		end
		definition = definition or {}

		local rarity = definition.rarity or "Common"
		-- Lifted a little: the darker rarities (Epic's purple) are hard to read
		-- on the dark tooltip at their own value.
		local rarityColor = Theme.rarityColor(rarity):Lerp(Color3.new(1, 1, 1), 0.22)

		nameLabel.Text = definition.displayName or itemName
		nameLabel.TextColor3 = rarityColor

		typeLabel.Text = typeLine(itemName, definition)

		descriptionLabel.Text = descriptionOf(definition)
		descriptionLabel.Visible = descriptionLabel.Text ~= ""

		-- Accessories and armour list every buff and effect they give.
		local gear = definition.classification == "Accessory" or definition.classification == "Armor"
		effectsLabel.Text = if gear then AccessoryText.describe(itemName, definition) else ""
		effectsLabel.Visible = effectsLabel.Text ~= ""

		rarityLabel.Text = rarity
		rarityLabel.TextColor3 = rarityColor

		shownItem = itemName
	end

	positionNear(slot)
	panel.Visible = true

	-- Placed again after the layout resolves: the first call used the previous
	-- item's height, and only doing the second would make the panel jump.
	local target = itemName
	task.defer(function()
		if shownItem == target and panel and panel.Visible and slot.Parent then
			positionNear(slot)
		end
	end)

	return true
end

function ItemPreview.hide()
	if not panel then
		return
	end

	panel.Visible = false
	shownItem = nil
end

function ItemPreview.canShow(itemName: string?): boolean
	return ItemModels.find(itemName) ~= nil
end

-- ---------------------------------------------------------------------------
-- Live slots
-- ---------------------------------------------------------------------------

--[[
	The inventory's first choice for a slot holding an item with a model: a
	small ViewportFrame of the posed model. It is first because
	it is the only render whose camera this project controls - Roblox will
	render a published model's thumbnail for free, but at an angle that cannot
	be edited and that leaves these tools unidentifiable. ItemThumbnails is the
	fallback for items with no model at all.

	What it costs is making it and its first render (see the header); a view
	left alone afterwards is close to free, and a hidden one is free. So the
	inventory keeps its slots' views across opening and closing, and this cap
	is only a guard against a runaway caller: the inventory's 42 slots plus a
	chest, the crafting window and a trade open together fit well inside it.
	0 turns live views off everywhere (flat images instead).
]]
ItemPreview.LiveSlotLimit = 128

-- icon (ImageLabel) -> { view = ViewportFrame, item = string, dying = RBXScriptConnection }
local liveSlots: { [Instance]: any } = {}
local liveCount = 0

local function releaseSlotInternal(icon: Instance)
	local entry = liveSlots[icon]
	if not entry then
		return
	end

	liveSlots[icon] = nil
	liveCount -= 1

	entry.dying:Disconnect()

	-- A slot's model is its own copy, so the viewport takes it with it.
	entry.view:Destroy()
end

--[[
	Puts a live view of `itemName` inside `icon`, if there is room. False means
	the caller should fall back to a flat image - no model, or the cap is full.

	Re-calling for the same icon and item leaves the existing view alone, so a
	redraw of an unchanged slot costs nothing.
]]
function ItemPreview.fillSlot(icon: Instance?, itemName: string?): boolean
	if typeof(icon) ~= "Instance" or not icon:IsA("GuiObject") then
		return false
	end

	local existing = liveSlots[icon]
	if existing and existing.item == itemName then
		return true
	end

	releaseSlotInternal(icon)

	if type(itemName) ~= "string" or itemName == "" then
		return false
	end

	if liveCount >= ItemPreview.LiveSlotLimit then
		return false
	end

	-- A pixel icon on the item atlas is the item's chosen look in a slot, the
	-- way `thumbnail` is; ItemThumbnails draws it. So is a render of this very
	-- view (Shared.UI.ItemRenders): the same picture with no render pass.
	local definition = ItemDefinitions[itemName]
	if definition and type(definition.sprite) == "string" then
		return false
	end
	if ItemRenders.Items[itemName] and ItemRenders.Atlas ~= "" then
		return false
	end

	local model = prepare(itemName)
	if not model then
		return false
	end

	local view = Instance.new("ViewportFrame")
	view.Name = "LiveIcon"
	view.Size = UDim2.fromScale(1, 1)
	view.BackgroundTransparency = 1
	view.BorderSizePixel = 0
	view.ZIndex = icon.ZIndex + 1
	view.Ambient = Color3.fromRGB(150, 150, 150)
	view.LightColor = Color3.fromRGB(255, 255, 255)
	view.LightDirection = Vector3.new(-0.6, -1, -0.4)

	local cam = Instance.new("Camera")
	-- Narrow, so perspective does not bend the diagonal: the near end of a
	-- long blade would otherwise draw visibly bigger than the far end.
	cam.FieldOfView = 15
	cam.Parent = view
	view.CurrentCamera = cam

	-- Its own copy: the shared prepared model can only be parented once.
	local copy = model:Clone()
	copy.Parent = view

	-- The icon has been laid out by now, so its aspect is real rather than
	-- assumed, which matters for tiles that are not square.
	local shape = icon.AbsoluteSize
	local aspect = if shape.Y > 0 then shape.X / shape.Y else SLOT_ASPECT

	frameCamera(cam, copy, aspect, SLOT_MARGIN)

	view.Parent = icon

	-- A slot destroyed without a release would otherwise hold its share of the
	-- cap for the rest of the session.
	local dying
	dying = icon.Destroying:Connect(function()
		releaseSlotInternal(icon)
	end)

	liveSlots[icon] = { view = view, item = itemName, dying = dying }
	liveCount += 1
	return true
end

-- Safe on a slot that never had one, which is nearly all of them.
function ItemPreview.releaseSlot(icon: Instance?)
	if typeof(icon) == "Instance" then
		releaseSlotInternal(icon)
	end
end

return ItemPreview
