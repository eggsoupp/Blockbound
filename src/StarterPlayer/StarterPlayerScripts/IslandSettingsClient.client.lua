--[[
	IslandSettingsClient

	The wide button in the top bar beside the travel tile, and the one window
	it opens: ISLAND SETTINGS. Everything about islands that a player decides
	is in here.

	  MY ISLANDS             which island is on my plot, and their names
	  WHO CAN VISIT          everyone in the server, friends, or only builders
	  BUILDERS               who may build and open chests on my island
	  ISLANDS IN THIS SERVER the other islands of this lobby, and a way over
	  VISIT A PLAYER         to a friend's island in another server

	In the open world only the last of those means anything, so that is all
	the window holds there.

	The server owns all of it. This draws from what the server publishes -
	ReplicatedStorage.IslandPlots.Plot<n> (IslandLobby) and the player's own
	IslandCount / ActiveIsland / IslandName<n> (IslandSlots) - and asks over
	two remotes: IslandMenu ("select", "rename": IslandSlots) and
	IslandSettings (everything else: IslandService). Answers come back as the
	attributes changing and as a line in the message feed.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local PlaceConfig = require(Shared:WaitForChild("PlaceConfig"))
local UI = Shared:WaitForChild("UI")
local Theme = require(UI:WaitForChild("Theme"))
local PixelUI = require(UI:WaitForChild("PixelUI"))
local Responsive = require(UI:WaitForChild("Responsive"))
local TopbarButtons = require(UI:WaitForChild("TopbarButtons"))
local Sounds = require(Shared:WaitForChild("Audio"):WaitForChild("Sounds"))
local IslandConfig = require(Shared:WaitForChild("IslandSlots"))
local Remotes = require(Shared:WaitForChild("Net"):WaitForChild("Remotes"))

local IS_ISLAND = PlaceConfig.isIsland()

local Menu = Remotes.wait("IslandMenu")
local Settings = Remotes.wait("IslandSettings")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

local P = Theme.PixelColor
local SCALE = PixelUI.Scale

-- The top bar button's width in multiples of the bar's buttons.
local WIDTH_SCALE = 3.4
local RING_OUTSET = 3

local WINDOW_WIDTH = 500
local WINDOW_HEIGHT = if IS_ISLAND then 640 else 250
local MIN_HEIGHT = if IS_ISLAND then 360 else 250
local ROW_HEIGHT = 42
local BUTTON_HEIGHT = 12 * SCALE
local NAME_LENGTH = 20

local VISIT_MODES = {
	{ id = "everyone", text = "EVERYONE" },
	{ id = "friends", text = "FRIENDS" },
	{ id = "builders", text = "BUILDERS" },
}
local VISIT_HINT = {
	everyone = "Anyone in this server can walk onto your island. They can't change anything.",
	friends = "Only your Roblox friends and your builders can come onto your island.",
	builders = "Only the builders listed below can come onto your island.",
}
local STATE_TEXT = {
	loading = "Loading your island...",
	waiting = "Waiting for your island's last save to finish. Building is paused.",
	failed = "Your island couldn't be loaded. Trying again...",
	closing = "Saving...",
}

-- ---------------------------------------------------------------------------
-- What the server has published
-- ---------------------------------------------------------------------------

local plotsFolder = if IS_ISLAND then ReplicatedStorage:WaitForChild("IslandPlots", 60) else nil

local function plots()
	local list = {}
	if plotsFolder then
		for _, plot in ipairs(plotsFolder:GetChildren()) do
			table.insert(list, plot)
		end
		table.sort(list, function(a, b)
			return (a:GetAttribute("Index") or 0) < (b:GetAttribute("Index") or 0)
		end)
	end
	return list
end

local function myPlot()
	for _, plot in ipairs(plots()) do
		if plot:GetAttribute("OwnerId") == player.UserId then
			return plot
		end
	end
	return nil
end

-- "id:name|id:name" -> { { id, name }, ... }
local function buildersOf(plot)
	local list = {}
	for id, name in string.gmatch(plot:GetAttribute("Builders") or "", "(%d+):([^|]*)") do
		table.insert(list, { tonumber(id), name })
	end
	return list
end

local function islandName(slot: number): string
	return player:GetAttribute("IslandName" .. slot) or ("Island " .. slot)
end

local function activeSlot(): number
	return player:GetAttribute("ActiveIsland") or 1
end

-- ---------------------------------------------------------------------------
-- The top bar button
-- ---------------------------------------------------------------------------

local screen = Instance.new("ScreenGui")
screen.Name = "IslandSettings"
screen.ResetOnSpawn = false
screen.IgnoreGuiInset = true
screen.DisplayOrder = 20
screen.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
screen.Parent = playerGui

local button = Instance.new("ImageButton")
button.Name = "Open"
button.AutoButtonColor = false
button.BackgroundTransparency = 1
button.Parent = screen

local face = Instance.new("Frame")
face.Name = "Content"
face.BackgroundTransparency = 1
face.Size = UDim2.fromScale(1, 1)
face.Parent = button

PixelUI.bindButton(button, { idle = "slot", hover = "slot", pressed = "slot_dark", text = P.Ink }, face)

local ring = PixelUI.image(button, "slot_highlight")
ring.Name = "Selection"
ring.AnchorPoint = Vector2.new(0.5, 0.5)
ring.Position = UDim2.fromScale(0.5, 0.5)
ring.Size = UDim2.new(1, RING_OUTSET * 2, 1, RING_OUTSET * 2)
ring.ImageColor3 = P.Selection
ring.ZIndex = 5
ring.Visible = false

local current = Instance.new("TextLabel")
current.Name = "Name"
current.BackgroundTransparency = 1
current.AnchorPoint = Vector2.new(0.5, 0.5)
current.Position = UDim2.fromScale(0.5, 0.5)
current.Size = UDim2.new(1, -16, 0.6, 0)
current.FontFace = Theme.Fonts.Heading
current.TextScaled = true
current.TextColor3 = P.Ink
current.TextTruncate = Enum.TextTruncate.AtEnd
current.Parent = face

local fit = Instance.new("UITextSizeConstraint")
fit.MaxTextSize = Theme.TextSize.Body
fit.Parent = current

local tip = TopbarButtons.add(button, 3, function()
	return if IS_ISLAND
		then "Island settings - visitors, builders, your islands"
		else "Islands - visit a friend's island"
end, WIDTH_SCALE)

-- ---------------------------------------------------------------------------
-- The window
-- ---------------------------------------------------------------------------

local window = PixelUI.image(screen, "frame_wood")
window.Name = "Window"
window.AnchorPoint = Vector2.new(0.5, 0.5)
window.Position = UDim2.fromScale(0.5, 0.5)
window.Size = UDim2.fromOffset(WINDOW_WIDTH, WINDOW_HEIGHT)
window.Visible = false
window.Active = true
window.ZIndex = 30

local windowScale = Instance.new("UIScale")
windowScale.Parent = window

local header = PixelUI.header(window, "ISLAND SETTINGS")
header.Position = UDim2.new(0.5, 0, 0, 0)
header.ZIndex = 33
for _, child in ipairs(header:GetDescendants()) do
	if child:IsA("GuiObject") then
		child.ZIndex = 34
	end
end

local page = PixelUI.image(window, "frame_parchment")
page.Name = "Page"
page.Position = UDim2.fromOffset(14, 30)
page.Size = UDim2.new(1, -28, 1, -44)
page.ZIndex = 31

local scroller = Instance.new("ScrollingFrame")
scroller.Name = "Sections"
scroller.BackgroundTransparency = 1
scroller.BorderSizePixel = 0
scroller.Position = UDim2.fromOffset(14, 14)
scroller.Size = UDim2.new(1, -24, 1, -28)
scroller.CanvasSize = UDim2.new()
scroller.AutomaticCanvasSize = Enum.AutomaticSize.Y
scroller.ScrollingDirection = Enum.ScrollingDirection.Y
scroller.ZIndex = 32
scroller.Parent = page
PixelUI.styleScrollBar(scroller)

local sectionLayout = Instance.new("UIListLayout")
sectionLayout.Padding = UDim.new(0, 6)
sectionLayout.SortOrder = Enum.SortOrder.LayoutOrder
sectionLayout.Parent = scroller

local scrollPad = Instance.new("UIPadding")
scrollPad.PaddingLeft = UDim.new(0, 4)
scrollPad.PaddingTop = UDim.new(0, 8)
scrollPad.PaddingRight = UDim.new(0, 14)
scrollPad.PaddingBottom = UDim.new(0, 6)
scrollPad.Parent = scroller

local nextOrder = 0
local function order(): number
	nextOrder += 1
	return nextOrder
end

local function label(parent: Instance, text: string, font, size: number, color: Color3): TextLabel
	local item = Instance.new("TextLabel")
	item.BackgroundTransparency = 1
	item.FontFace = font
	item.TextSize = size
	item.TextColor3 = color
	item.TextXAlignment = Enum.TextXAlignment.Left
	item.TextTruncate = Enum.TextTruncate.AtEnd
	item.Text = text
	item.ZIndex = 34
	item.Parent = parent
	return item
end

local function heading(text: string): TextLabel
	local item = label(scroller, text, Theme.Fonts.Heading, Theme.TextSize.Subheading, P.Heading)
	item.Name = "Heading"
	item.LayoutOrder = order()
	item.Size = UDim2.new(1, 0, 0, 30)
	item.TextYAlignment = Enum.TextYAlignment.Bottom
	return item
end

-- A line of smaller text under a heading, as tall as it needs to be.
local function note(text: string): TextLabel
	local item = label(scroller, text, Theme.Fonts.Body, Theme.TextSize.Small, P.InkSoft)
	item.Name = "Note"
	item.LayoutOrder = order()
	item.Size = UDim2.new(1, 0, 0, 0)
	item.AutomaticSize = Enum.AutomaticSize.Y
	item.TextWrapped = true
	item.TextTruncate = Enum.TextTruncate.None
	return item
end

-- A holder whose rows are rebuilt whenever what they show changes.
local function list(): Frame
	local holder = Instance.new("Frame")
	holder.Name = "List"
	holder.BackgroundTransparency = 1
	holder.LayoutOrder = order()
	holder.Size = UDim2.new(1, 0, 0, 0)
	holder.AutomaticSize = Enum.AutomaticSize.Y
	holder.ZIndex = 32
	holder.Parent = scroller

	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, 4)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = holder
	return holder
end

local function clear(holder: Frame)
	for _, child in ipairs(holder:GetChildren()) do
		if not child:IsA("UIListLayout") then
			child:Destroy()
		end
	end
end

local function row(holder: Instance, index: number, selected: boolean?): ImageLabel
	local item = PixelUI.image(holder, if selected then "row_selected" else "row")
	item.Name = "Row"
	item.LayoutOrder = index
	item.Size = UDim2.new(1, 0, 0, ROW_HEIGHT)
	item.ZIndex = 33
	return item
end

local function rowText(parent: Instance, text: string, rightInset: number, color: Color3?): TextLabel
	local item = label(parent, text, Theme.Fonts.BodyBold, Theme.TextSize.Body, color or P.Ink)
	item.Name = "Text"
	item.Position = UDim2.fromOffset(12, 0)
	item.Size = UDim2.new(1, -(12 + rightInset), 1, 0)
	return item
end

-- A small button at the right of a row, `fromRight` pixels in.
local function rowButton(parent: Instance, text: string, color: string, width: number, fromRight: number, onClick)
	local handle = PixelUI.button(parent, {
		color = color,
		text = text,
		textSize = Theme.TextSize.Small,
		size = UDim2.fromOffset(width, BUTTON_HEIGHT),
		onClick = onClick,
	})
	handle.button.AnchorPoint = Vector2.new(1, 0.5)
	handle.button.Position = UDim2.new(1, -fromRight, 0.5, 0)
	handle.button.ZIndex = 35
	handle.content.ZIndex = 36
	handle.label.ZIndex = 37
	return handle
end

-- A text box in the kit's input frame, with one button beside it.
local function inputRow(placeholder: string, buttonText: string, onSubmit: (string) -> ())
	local holder = Instance.new("Frame")
	holder.Name = "Input"
	holder.BackgroundTransparency = 1
	holder.LayoutOrder = order()
	holder.Size = UDim2.new(1, 0, 0, ROW_HEIGHT)
	holder.ZIndex = 32
	holder.Parent = scroller

	local field = PixelUI.image(holder, "input")
	field.Position = UDim2.fromOffset(0, (ROW_HEIGHT - BUTTON_HEIGHT) / 2)
	field.Size = UDim2.new(1, -116, 0, BUTTON_HEIGHT)
	field.ZIndex = 33

	local box = Instance.new("TextBox")
	box.Name = "Box"
	box.BackgroundTransparency = 1
	box.ClearTextOnFocus = false
	box.Position = UDim2.fromOffset(10, 0)
	box.Size = UDim2.new(1, -20, 1, 0)
	box.FontFace = Theme.Fonts.Body
	box.TextSize = Theme.TextSize.Body
	box.TextColor3 = P.Ink
	box.PlaceholderText = placeholder
	box.PlaceholderColor3 = P.InkFaint
	box.TextXAlignment = Enum.TextXAlignment.Left
	box.Text = ""
	box.ZIndex = 34
	box.Parent = field

	local function submit()
		local text = string.gsub(box.Text, "^%s*(.-)%s*$", "%1")
		if text ~= "" then
			box.Text = ""
			onSubmit(text)
		end
	end

	rowButton(holder, buttonText, "green", 108, 0, submit)
	box.FocusLost:Connect(function(enterPressed)
		if enterPressed then
			submit()
		end
	end)
	return holder
end

-- ---------------------------------------------------------------------------
-- Sections
-- ---------------------------------------------------------------------------

local status, islandRows, visitNote, builderRows, guestRows, lobbyRows
local visitButtons = {}
local renaming = nil -- the slot whose name is being typed, so a redraw leaves it alone

if IS_ISLAND then
	status = note("")

	heading("MY ISLANDS")
	islandRows = list()

	heading("WHO CAN VISIT")
	local modes = Instance.new("Frame")
	modes.Name = "Modes"
	modes.BackgroundTransparency = 1
	modes.LayoutOrder = order()
	modes.Size = UDim2.new(1, 0, 0, BUTTON_HEIGHT + 4)
	modes.ZIndex = 32
	modes.Parent = scroller
	for index, mode in ipairs(VISIT_MODES) do
		local handle = PixelUI.button(modes, {
			color = "tan",
			text = mode.text,
			textSize = Theme.TextSize.Small,
			size = UDim2.new(1 / #VISIT_MODES, -4, 0, BUTTON_HEIGHT),
			onClick = function()
				Settings:FireServer("visit", mode.id)
			end,
		})
		handle.button.Position = UDim2.new((index - 1) / #VISIT_MODES, 2, 0, 0)
		handle.button.ZIndex = 35
		handle.content.ZIndex = 36
		handle.label.ZIndex = 37
		visitButtons[mode.id] = handle
	end
	visitNote = note("")

	heading("BUILDERS")
	note("Builders can place and mine blocks, move stations and open chests on your island.")
	builderRows = list()
	guestRows = list()
	inputRow("Roblox username", "ALLOW", function(name)
		Settings:FireServer("addBuilder", name)
	end)

	heading("ISLANDS IN THIS SERVER")
	lobbyRows = list()
end

heading("VISIT A PLAYER")
note(if IS_ISLAND
	then "Go to a player's island in another server. They have to be on it, and their server needs room."
	else "Go to a player's island. They have to be on it, and their server needs room.")
inputRow("Roblox username", "VISIT", function(name)
	Settings:FireServer("travel", name)
end)

-- ---------------------------------------------------------------------------
-- Drawing
-- ---------------------------------------------------------------------------

local function drawIslands()
	if renaming then
		return
	end
	clear(islandRows)

	local count = player:GetAttribute("IslandCount") or 1
	local active = activeSlot()

	for slot = 1, IslandConfig.MaxIslands do
		local owned = slot <= count
		local item = row(islandRows, slot, slot == active)
		local name = rowText(item, islandName(slot), 210, if owned then P.Ink else P.InkSoft)

		if not owned then
			rowButton(item, "UNLOCK", "green", 100, 8, function()
				Menu:FireServer("select", slot)
			end)
			continue
		end

		if slot == active then
			local tag = label(item, "ON YOUR PLOT", Theme.Fonts.BodyBold, Theme.TextSize.Small, P.Good)
			tag.AnchorPoint = Vector2.new(1, 0)
			tag.Position = UDim2.new(1, -100, 0, 0)
			tag.Size = UDim2.new(0, 110, 1, 0)
			tag.TextXAlignment = Enum.TextXAlignment.Right
		else
			rowButton(item, "SWITCH", "green", 100, 96, function()
				Menu:FireServer("select", slot)
			end)
		end

		rowButton(item, "RENAME", "tan", 84, 8, function()
			renaming = slot
			name.Visible = false

			local field = PixelUI.image(item, "input")
			field.Position = UDim2.fromOffset(8, (ROW_HEIGHT - BUTTON_HEIGHT) / 2)
			field.Size = UDim2.new(1, -(8 + 200), 0, BUTTON_HEIGHT)
			field.ZIndex = 36

			local box = Instance.new("TextBox")
			box.BackgroundTransparency = 1
			box.ClearTextOnFocus = false
			box.Position = UDim2.fromOffset(10, 0)
			box.Size = UDim2.new(1, -20, 1, 0)
			box.FontFace = Theme.Fonts.Body
			box.TextSize = Theme.TextSize.Body
			box.TextColor3 = P.Ink
			box.TextXAlignment = Enum.TextXAlignment.Left
			box.Text = islandName(slot)
			box.ZIndex = 37
			box.Parent = field

			box:GetPropertyChangedSignal("Text"):Connect(function()
				if #box.Text > NAME_LENGTH then
					box.Text = string.sub(box.Text, 1, NAME_LENGTH)
				end
			end)
			box.FocusLost:Connect(function(enterPressed)
				if enterPressed and box.Text ~= islandName(slot) then
					Menu:FireServer("rename", slot, box.Text)
				end
				renaming = nil
				drawIslands()
			end)
			box:CaptureFocus()
		end)
	end
end

local function drawAccess()
	local plot = myPlot()
	local state = plot and plot:GetAttribute("State") or "loading"
	local ready = state == "ready"

	status.Text = if ready
		then (if plot:GetAttribute("Saving")
			then "Your island is saving normally."
			else "Your island is NOT being saved in this server.")
		else (STATE_TEXT[state] or "Loading your island...")
	status.TextColor3 = if ready and plot:GetAttribute("Saving") then P.Good else P.Bad

	local visit = plot and plot:GetAttribute("Visit") or "everyone"
	for id, handle in pairs(visitButtons) do
		handle.setColor(if id == visit then "green" else "tan")
		handle.setEnabled(ready)
	end
	visitNote.Text = VISIT_HINT[visit] or ""

	clear(builderRows)
	clear(guestRows)

	local isBuilder = {}
	local builders = if plot then buildersOf(plot) else {}
	for index, builder in ipairs(builders) do
		isBuilder[builder[1]] = true
		local item = row(builderRows, index)
		rowText(item, builder[2], 110)
		rowButton(item, "REMOVE", "red", 92, 8, function()
			Settings:FireServer("removeBuilder", builder[1])
		end)
	end
	if #builders == 0 then
		local item = row(builderRows, 1)
		rowText(item, "Nobody else can build here yet.", 8, P.InkSoft)
	end

	-- Everyone else in the server, one press away from being a builder.
	local index = 0
	for _, other in ipairs(Players:GetPlayers()) do
		if other ~= player and not isBuilder[other.UserId] then
			index += 1
			local item = row(guestRows, index)
			rowText(item, other.Name, 110, P.InkSoft)
			local allow = rowButton(item, "ALLOW", "green", 92, 8, function()
				Settings:FireServer("addBuilder", other.UserId)
			end)
			allow.setEnabled(ready)
		end
	end
end

local function drawLobby()
	clear(lobbyRows)

	local shown = 0
	for _, plot in ipairs(plots()) do
		local ownerId = plot:GetAttribute("OwnerId") or 0
		if ownerId ~= 0 then
			shown += 1
			local mine = ownerId == player.UserId
			local index = plot:GetAttribute("Index")
			local item = row(lobbyRows, index, mine)

			local title = if mine
				then string.format("%s (yours)", plot:GetAttribute("IslandName") or "Your island")
				else string.format("%s - %s", plot:GetAttribute("OwnerName") or "?", plot:GetAttribute("IslandName") or "")
			rowText(item, title, 170)

			if mine then
				rowButton(item, "GO HOME", "tan", 100, 8, function()
					Settings:FireServer("home")
				end)
				continue
			end

			-- Whether the owner has named this player a builder is on the plot;
			-- whether they are friends is for the server to say.
			local builder = false
			for _, entry in ipairs(buildersOf(plot)) do
				if entry[1] == player.UserId then
					builder = true
					break
				end
			end

			if builder then
				local tag = label(item, "YOU CAN BUILD", Theme.Fonts.BodyBold, Theme.TextSize.Small, P.Good)
				tag.AnchorPoint = Vector2.new(1, 0)
				tag.Position = UDim2.new(1, -112, 0, 0)
				tag.Size = UDim2.new(0, 110, 1, 0)
				tag.TextXAlignment = Enum.TextXAlignment.Right
			end

			local closed = plot:GetAttribute("Visit") == "builders" and not builder
			local visit = rowButton(item, if closed then "PRIVATE" else "VISIT", "green", 100, 8, function()
				Settings:FireServer("goTo", index)
			end)
			visit.setEnabled(not closed)
		end
	end

	if shown == 0 then
		local item = row(lobbyRows, 1)
		rowText(item, "No islands here yet.", 8, P.InkSoft)
	end
end

local function drawButton()
	current.Text = if IS_ISLAND then islandName(activeSlot()) else "ISLANDS"
end

-- Everything, once, however many attributes changed this frame.
local queued = false
local function redraw()
	if queued then
		return
	end
	queued = true
	task.defer(function()
		queued = false
		drawButton()
		if IS_ISLAND and window.Visible then
			drawIslands()
			drawAccess()
			drawLobby()
		end
	end)
end

-- ---------------------------------------------------------------------------
-- Opening, closing, fitting
-- ---------------------------------------------------------------------------

local function fitWindow()
	local scale, height, centre = 1, WINDOW_HEIGHT, nil
	if Responsive.isTouch() or Responsive.isSmall() then
		scale, height, centre = Responsive.fitWindow(WINDOW_WIDTH, WINDOW_HEIGHT, MIN_HEIGHT, 0.6)
	else
		local room = Responsive.viewport().Y - Responsive.topbarBottom() - 24
		height = math.clamp(room, MIN_HEIGHT, WINDOW_HEIGHT)
	end
	windowScale.Scale = scale
	window.Size = UDim2.fromOffset(WINDOW_WIDTH, height)
	if centre then
		window.Position = UDim2.fromOffset(centre.X, centre.Y)
	else
		window.Position = UDim2.new(0.5, 0, 0.5, Responsive.topbarBottom() / 2)
	end
end

local function setOpen(open: boolean)
	if window.Visible == open then
		return
	end
	Sounds.play(if open then "ui.open" else "ui.close")
	renaming = nil
	window.Visible = open
	ring.Visible = open
	tip.Visible = false
	if open then
		fitWindow()
		redraw()
	end
end

local close = PixelUI.closeButton(window, function()
	setOpen(false)
end)
close.Position = UDim2.new(1, -12, 0, 12)
close.ZIndex = 40

button.MouseButton1Click:Connect(function()
	setOpen(not window.Visible)
end)
button.MouseEnter:Connect(function()
	ring.Visible = true
	Sounds.play("ui.hover")
end)
button.MouseLeave:Connect(function()
	ring.Visible = window.Visible
end)

UserInputService.InputBegan:Connect(function(input, processed)
	if input.KeyCode == Enum.KeyCode.Escape and window.Visible and not processed then
		setOpen(false)
	end
end)

Responsive.bind(function()
	if window.Visible then
		fitWindow()
	end
end)

-- ---------------------------------------------------------------------------
-- Keeping up with the server
-- ---------------------------------------------------------------------------

local function watchPlot(plot: Instance)
	plot.AttributeChanged:Connect(redraw)
end

if plotsFolder then
	for _, plot in ipairs(plotsFolder:GetChildren()) do
		watchPlot(plot)
	end
	plotsFolder.ChildAdded:Connect(function(plot)
		watchPlot(plot)
		redraw()
	end)
end

for _, attribute in ipairs({ "IslandCount", "ActiveIsland", "IslandName1", "IslandName2" }) do
	player:GetAttributeChangedSignal(attribute):Connect(redraw)
end
Players.PlayerAdded:Connect(redraw)
Players.PlayerRemoving:Connect(redraw)

redraw()
