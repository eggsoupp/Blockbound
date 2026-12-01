--[[
	TutorialBar

	The tutorial's one piece of standing UI: an objective bar in the middle
	of Roblox's top bar row, between the coins and the game's buttons, in the
	same tan wood as the hotbar and the ISLANDS button. It says the one thing
	to do now, with a progress strip, and drops a parchment card down under
	itself with the details: how, the tick boxes, the buttons.

		local bar = TutorialBar.new(playerGui)

		-- During the steps (TutorialClient's "panel"):
		bar:show(view)          -- a step; a new id turns the page and opens the card
		bar:complete()          -- the step is done: tick, fill, burst
		bar:nudge()             -- the hint ladder's poke: shake and open the card
		bar:hide()              -- the step view goes (a goal, if any, stays)

		-- After them (TutorialClient's "tracker"):
		bar:setGoal(view, "NEXT UP")   -- one goal from the quest trunk, or nil
		bar:finish(after)              -- that goal is done; after() a beat later
		bar:retire(text)               -- no goals left: one closing line
		bar:tip(title, body, seconds)  -- a one-time tip, dropped down for a while

		bar:setSuppressed(true)        -- a menu is up: out of the way
		bar.onAction, bar.onSecondary, bar.onHelp, bar.onSkip

	A step view is TutorialClient's viewFor(); a goal view is { title, parts =
	{ { text, have, need } }, help = { lines } }.

	HOW IT BEHAVES

	The card drops down by itself when there is something new to read - a new
	step, a nudge, a tip - and folds back up after a few seconds so the world
	stays in view. Hovering the bar opens it; clicking (or tapping) the bar
	pins it open or folds it. While the crafting window is open the card stays
	folded: the bar is all that is needed above the window.

	Nothing here decides anything; TutorialClient says what to show.
]]

local TweenService = game:GetService("TweenService")
local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Theme = require(script.Parent:WaitForChild("Theme"))
local PixelUI = require(script.Parent:WaitForChild("PixelUI"))
local Motion = require(script.Parent:WaitForChild("Motion"))
local Responsive = require(script.Parent:WaitForChild("Responsive"))
local ItemThumbnails = require(script.Parent:WaitForChild("ItemThumbnails"))
local AbilityStorage = require(script.Parent:WaitForChild("AbilityStorage"))
local Sounds = require(
	ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Audio"):WaitForChild("Sounds")
)

local TutorialBar = {}
TutorialBar.__index = TutorialBar

-- ---------------------------------------------------------------------------
-- Look
-- ---------------------------------------------------------------------------

local SCALE = Theme.Pixel.Scale

local BAR_WIDTH = 460
local BAR_HEIGHT = 46
local BADGE = 34
local BADGE_ICON = 24
local STRIP_HEIGHT = 4
local CARD_GAP = 6
local CARD_WIDTH = 400
-- Clear of the hotbar by this much when the card has to dodge it.
local HOTBAR_CLEAR = 8
local CARD_PAD = 12
local BUTTON_HEIGHT = 13 * SCALE

local LABEL_SIZE = 12
local TITLE_SIZE = 19
local BODY_SIZE = 17
local HELP_SIZE = 15

-- Room kept either side of the bar in the top row.
local ROW_MARGIN = 10

local INK = Theme.PixelColor.Ink
local INK_SOFT = Theme.PixelColor.InkSoft
local INK_FAINT = Theme.PixelColor.InkFaint
local GOOD = Theme.PixelColor.Good
local KEY_HEX = "#" .. Theme.PixelColor.Heading:ToHex()

-- How long the card stays open on its own, after something new arrives.
local AUTO_OPEN = 7
-- After the pointer leaves the bar, before a peek folds back.
local PEEK_LINGER = 0.6

local OPEN = TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local CLOSE = TweenInfo.new(0.16, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
local FILL = TweenInfo.new(0.45, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
local POP = TweenInfo.new(0.4, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
local SLIDE = 10

local BURST_PIECES = 10
local BURST_COLORS = { Theme.PixelColor.Selection, Theme.PixelColor.GoodLight, Color3.fromRGB(255, 255, 255) }

-- ---------------------------------------------------------------------------
-- Helpers
-- ---------------------------------------------------------------------------

local function tween(instance: Instance, info: TweenInfo, goal: {})
	local t = TweenService:Create(instance, info, goal)
	t:Play()
	return t
end

-- [B] becomes a bold teal key. Our own words only, so nothing needs escaping.
local function richKeys(text: string): string
	return (string.gsub(text, "%[([^%]]+)%]", '<font color="' .. KEY_HEX .. '"><b>[%1]</b></font>'))
end

local function label(parent: Instance, name: string, font: Font, size: number, color: Color3): TextLabel
	local text = Instance.new("TextLabel")
	text.Name = name
	text.BackgroundTransparency = 1
	text.FontFace = font
	text.TextSize = size
	text.TextColor3 = color
	text.TextXAlignment = Enum.TextXAlignment.Left
	text.TextYAlignment = Enum.TextYAlignment.Center
	text.RichText = true
	text.Text = ""
	text.Parent = parent
	return text
end

local function flowLabel(parent: Instance, name: string, font: Font, size: number, color: Color3, order: number): TextLabel
	local text = label(parent, name, font, size, color)
	text.Size = UDim2.new(1, 0, 0, 0)
	text.AutomaticSize = Enum.AutomaticSize.Y
	text.TextWrapped = true
	text.TextYAlignment = Enum.TextYAlignment.Top
	text.LineHeight = 1.08
	text.LayoutOrder = order
	return text
end

local function reducedMotion(): boolean
	local ok, value = pcall(function()
		return GuiService.ReducedMotionEnabled
	end)
	return ok and value == true
end

-- ---------------------------------------------------------------------------
-- Building
-- ---------------------------------------------------------------------------

function TutorialBar.new(playerGui: Instance)
	local self = setmetatable({}, TutorialBar)

	local screen = Instance.new("ScreenGui")
	screen.Name = "TutorialBar"
	screen.ResetOnSpawn = false
	screen.IgnoreGuiInset = true
	-- Over the HUD; every menu but crafting suppresses it.
	screen.DisplayOrder = 11
	screen.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	screen.Enabled = false
	screen.Parent = playerGui

	-- Everything hangs off this, anchored at the top middle so the fit scale
	-- shrinks it toward the bar rather than toward a corner.
	local root = Instance.new("Frame")
	root.Name = "Root"
	root.AnchorPoint = Vector2.new(0.5, 0)
	root.Size = UDim2.fromOffset(BAR_WIDTH, BAR_HEIGHT)
	root.BackgroundTransparency = 1
	root.Parent = screen

	local fit = Instance.new("UIScale")
	fit.Parent = root

	-- The bar.
	local bar = Instance.new("ImageButton")
	bar.Name = "Bar"
	bar.AutoButtonColor = false
	bar.BackgroundTransparency = 1
	bar.Size = UDim2.fromOffset(BAR_WIDTH, BAR_HEIGHT)
	bar.ZIndex = 2
	bar.Parent = root

	local content = Instance.new("Frame")
	content.Name = "Content"
	content.BackgroundTransparency = 1
	content.Size = UDim2.new(1, 0, 1, -2 * SCALE)
	content.Parent = bar
	PixelUI.bindButton(bar, "tan", content)

	local barScale = Instance.new("UIScale")
	barScale.Name = "MotionPulse"
	barScale.Parent = bar

	-- The badge: a dark slot with the step's picture, or a tick.
	local badge = PixelUI.image(content, "slot_dark")
	badge.Name = "Badge"
	PixelUI.apply(badge, "slot_dark")
	badge.Size = UDim2.fromOffset(BADGE, BADGE)
	badge.AnchorPoint = Vector2.new(0, 0.5)
	badge.Position = UDim2.new(0, 10, 0.5, 0)
	local badgeScale = Instance.new("UIScale")
	badgeScale.Name = "MotionPulse"
	badgeScale.Parent = badge

	local icon = Instance.new("ImageLabel")
	icon.Name = "Icon"
	icon.BackgroundTransparency = 1
	icon.AnchorPoint = Vector2.new(0.5, 0.5)
	icon.Position = UDim2.fromScale(0.5, 0.5)
	icon.Size = UDim2.fromOffset(BADGE_ICON, BADGE_ICON)
	icon.ScaleType = Enum.ScaleType.Fit
	icon.ResampleMode = Enum.ResamplerMode.Pixelated
	icon.Parent = badge

	local check = PixelUI.image(badge, "icon_check", 2)
	check.Name = "Check"
	check.AnchorPoint = Vector2.new(0.5, 0.5)
	check.Position = UDim2.fromScale(0.5, 0.5)
	check.Visible = false

	local textLeft = 10 + BADGE + 10
	local rightRoom = 64

	local kicker = label(content, "Kicker", Theme.Fonts.BodyBold, LABEL_SIZE, INK_FAINT)
	kicker.Position = UDim2.fromOffset(textLeft, 5)
	kicker.Size = UDim2.new(1, -(textLeft + rightRoom), 0, 13)

	local title = label(content, "Title", Theme.Fonts.Heading, TITLE_SIZE, INK)
	title.Position = UDim2.fromOffset(textLeft, 17)
	title.Size = UDim2.new(1, -(textLeft + rightRoom), 0, 20)
	title.TextTruncate = Enum.TextTruncate.AtEnd

	-- The progress strip along the bottom of the words.
	local track = Instance.new("Frame")
	track.Name = "Track"
	track.BackgroundColor3 = INK_FAINT
	track.BackgroundTransparency = 0.55
	track.BorderSizePixel = 0
	track.Position = UDim2.new(0, textLeft, 1, -(STRIP_HEIGHT + 4))
	track.Size = UDim2.new(1, -(textLeft + 14), 0, STRIP_HEIGHT)
	track.Parent = content
	local fill = Instance.new("Frame")
	fill.Name = "Fill"
	fill.BackgroundColor3 = GOOD
	fill.BorderSizePixel = 0
	fill.Size = UDim2.fromScale(0, 1)
	fill.Parent = track

	local count = label(content, "Count", Theme.Fonts.Heading, 15, INK_SOFT)
	count.AnchorPoint = Vector2.new(1, 0)
	count.Position = UDim2.new(1, -34, 0, 10)
	count.Size = UDim2.fromOffset(40, 22)
	count.TextXAlignment = Enum.TextXAlignment.Right

	local chevron = PixelUI.image(content, "icon_arrow_right", 2)
	chevron.Name = "Chevron"
	chevron.AnchorPoint = Vector2.new(0.5, 0.5)
	chevron.Position = UDim2.new(1, -20, 0, 21)
	chevron.Rotation = 90

	-- The card under the bar. A CanvasGroup so it fades as one.
	local card = Instance.new("CanvasGroup")
	card.Name = "Card"
	card.BackgroundTransparency = 1
	card.Position = UDim2.fromOffset(0, BAR_HEIGHT + CARD_GAP)
	card.Size = UDim2.fromOffset(CARD_WIDTH, 0)
	card.AutomaticSize = Enum.AutomaticSize.Y
	card.GroupTransparency = 1
	card.Visible = false
	card.Parent = root

	local sheet = Instance.new("ImageButton")
	sheet.Name = "Sheet"
	sheet.AutoButtonColor = false
	sheet.BackgroundTransparency = 1
	sheet.Size = UDim2.new(1, 0, 0, 0)
	sheet.AutomaticSize = Enum.AutomaticSize.Y
	sheet.Parent = card
	PixelUI.apply(sheet, "frame_parchment")
	PixelUI.padTo(sheet, "frame_parchment", CARD_PAD - 6)

	local list = Instance.new("UIListLayout")
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Padding = UDim.new(0, 8)
	list.Parent = sheet

	local tipHead = flowLabel(sheet, "TipHead", Theme.Fonts.Heading, 15, Theme.PixelColor.Heading, 1)
	local body = flowLabel(sheet, "Body", Theme.Fonts.Body, BODY_SIZE, INK, 2)

	local goals = Instance.new("Frame")
	goals.Name = "Goals"
	goals.BackgroundTransparency = 1
	goals.Size = UDim2.new(1, 0, 0, 0)
	goals.AutomaticSize = Enum.AutomaticSize.Y
	goals.LayoutOrder = 3
	goals.Parent = sheet
	local goalList = Instance.new("UIListLayout")
	goalList.SortOrder = Enum.SortOrder.LayoutOrder
	goalList.Padding = UDim.new(0, 4)
	goalList.Parent = goals

	local help = flowLabel(sheet, "Help", Theme.Fonts.Body, HELP_SIZE, INK_SOFT, 4)
	local message = flowLabel(sheet, "Message", Theme.Fonts.BodyBold, Theme.TextSize.Small, Theme.PixelColor.Bad, 5)

	local function sheetButton(name: string, color: string, order: number, callback: () -> ())
		local handle = PixelUI.button(sheet, {
			name = name,
			color = color,
			size = UDim2.new(1, 0, 0, BUTTON_HEIGHT),
			onClick = function()
				task.spawn(callback)
			end,
		})
		handle.button.LayoutOrder = order
		handle.button.Visible = false
		return handle
	end

	local action = sheetButton("Action", "green", 6, function()
		if self.onAction then
			self.onAction()
		end
	end)
	local secondary = sheetButton("Secondary", "tan", 7, function()
		if self.onSecondary then
			self.onSecondary()
		end
	end)

	-- SHOW ME HOW (or HOW?) on the left, SKIP on the right.
	local footer = Instance.new("Frame")
	footer.Name = "Footer"
	footer.BackgroundTransparency = 1
	footer.Size = UDim2.new(1, 0, 0, 11 * SCALE)
	footer.LayoutOrder = 8
	footer.Parent = sheet

	local helpButton = PixelUI.button(footer, {
		name = "HelpButton",
		color = "tan",
		size = UDim2.new(0.55, 0, 1, 0),
		textSize = Theme.TextSize.Small,
		onClick = function()
			self:_helpPressed()
		end,
	})

	local skipButton = Instance.new("TextButton")
	skipButton.Name = "Skip"
	skipButton.AutoButtonColor = false
	skipButton.BackgroundTransparency = 1
	skipButton.AnchorPoint = Vector2.new(1, 0.5)
	skipButton.Position = UDim2.new(1, -2, 0.5, 0)
	skipButton.Size = UDim2.new(0.4, 0, 1, 0)
	skipButton.FontFace = Theme.Fonts.BodyBold
	skipButton.TextSize = Theme.TextSize.Small
	skipButton.TextColor3 = INK_FAINT
	skipButton.TextXAlignment = Enum.TextXAlignment.Right
	skipButton.Text = ""
	skipButton.Parent = footer
	skipButton.MouseEnter:Connect(function()
		skipButton.TextColor3 = INK
	end)
	skipButton.MouseLeave:Connect(function()
		skipButton.TextColor3 = INK_FAINT
	end)
	skipButton.Activated:Connect(function()
		Sounds.play("ui.click")
		if self.onSkip then
			task.spawn(self.onSkip)
		end
	end)

	self.screen = screen
	self.root = root
	self.fit = fit
	self.bar = bar
	self.barScale = barScale
	self.badge = badge
	self.badgeScale = badgeScale
	self.icon = icon
	self.check = check
	self.kicker = kicker
	self.title = title
	self.fill = fill
	self.count = count
	self.chevron = chevron
	self.card = card
	self.sheet = sheet
	self.tipHead = tipHead
	self.body = body
	self.goals = goals
	self.help = help
	self.message = message
	self.action = action
	self.secondary = secondary
	self.footer = footer
	self.helpButton = helpButton
	self.skipButton = skipButton

	self.rows = {}
	-- "step", "goal", "retired" or nil: what the bar is showing.
	self.mode = nil
	self.view = nil
	self.current = nil
	self.headingText = "NEXT UP"
	self.goalHelpOpen = false
	self.tipView = nil
	self.suppressed = false
	self.folded = false
	-- Why the card is open: pinned by a click, peeked by the pointer, or
	-- opened by the bar itself until `autoUntil`.
	self.pinned = false
	self.peeking = false
	self.autoUntil = 0
	self.cardShown = false
	self.cardPos = UDim2.fromOffset(0, BAR_HEIGHT + CARD_GAP)
	self.token = 0
	self.tipToken = 0
	self.goalToken = 0

	self.onAction = nil
	self.onSecondary = nil
	self.onHelp = nil
	self.onSkip = nil

	bar.Activated:Connect(function()
		Sounds.play("ui.click")
		if self.cardShown and (self.pinned or os.clock() < self.autoUntil or self.peeking) then
			self.pinned = false
			self.autoUntil = 0
			self.peeking = false
		else
			self.pinned = true
		end
		self:_paintCard()
	end)
	bar.MouseEnter:Connect(function()
		if Responsive.isTouch() then
			return
		end
		self.peeking = true
		self:_paintCard()
	end)
	bar.MouseLeave:Connect(function()
		self.leftAt = os.clock()
		task.delay(PEEK_LINGER, function()
			if self.leftAt and os.clock() - self.leftAt >= PEEK_LINGER - 0.02 and not self.overCard then
				self.peeking = false
				self:_paintCard()
			end
		end)
	end)
	-- The pointer on the card keeps a peek open.
	sheet.MouseEnter:Connect(function()
		self.overCard = true
	end)
	sheet.MouseLeave:Connect(function()
		self.overCard = false
		self.leftAt = os.clock()
		task.delay(PEEK_LINGER, function()
			if not self.overCard and self.leftAt and os.clock() - self.leftAt >= PEEK_LINGER - 0.02 then
				self.peeking = false
				self:_paintCard()
			end
		end)
	end)

	Responsive.bind(function()
		self:_place()
	end)
	GuiService:GetPropertyChangedSignal("TopbarInset"):Connect(function()
		self:_place()
	end)

	-- Folds the card when an automatic opening runs out.
	task.spawn(function()
		while self.screen.Parent do
			task.wait(0.25)
			if self.cardShown and not self.pinned and not self.peeking and os.clock() >= self.autoUntil then
				self:_paintCard()
			end
		end
	end)

	return self
end

-- ---------------------------------------------------------------------------
-- Placing
-- ---------------------------------------------------------------------------

-- In the top row, centred, as big as the room between the coins and the
-- game's buttons allows.
function TutorialBar:_place()
	local size = Responsive.viewport()
	if size.X <= 0 then
		return
	end
	local inset = GuiService.TopbarInset
	local rowHeight = math.max(inset.Height, 44)

	local left = math.max(inset.Min.X, 0)
	local coins = self.screen.Parent and self.screen.Parent:FindFirstChild("CoinCounter")
	local pill = coins and coins:FindFirstChild("Coins", true)
	if pill and pill:IsA("GuiObject") and pill.AbsoluteSize.X > 0 then
		left = math.max(left, pill.AbsolutePosition.X + pill.AbsoluteSize.X)
	end
	local ok, right = pcall(Responsive.topbarRightUsed)
	right = if ok and type(right) == "number" and right > 0 then right else size.X

	local centre = size.X / 2
	local half = math.min(centre - left, right - centre) - ROW_MARGIN
	local scale = math.clamp(math.min(half * 2 / BAR_WIDTH, (rowHeight - 6) / BAR_HEIGHT), 0.55, 1)

	self.fit.Scale = scale
	self.root.Position = UDim2.fromOffset(centre, inset.Min.Y + (rowHeight - BAR_HEIGHT * scale) / 2)
	self:_placeCard()
end

--[[
	Where the card hangs. Centred under the bar unless that would cover the
	hotbar (top left, under the row): then nudged right, just clear of the
	hotbar and still under the bar; and only if the screen has no room for
	that, under the hotbar instead. Worked out in screen pixels (the space
	Responsive measures in, inset included), written in the root's own
	(scaled) pixels.
]]
function TutorialBar:_placeCard()
	local scale = self.fit.Scale
	-- AbsolutePosition starts under the top bar even here: take the gui's own
	-- off, as Responsive.hotbarRect does, so both are in one space.
	local rootAt = self.root.AbsolutePosition - self.screen.AbsolutePosition
	local barLeft = rootAt.X
	local barRight = rootAt.X + BAR_WIDTH * scale
	local width = CARD_WIDTH * scale
	local screenRight = Responsive.viewport().X - Responsive.safe().right - ROW_MARGIN

	local left = (barLeft + barRight) / 2 - width / 2
	local top = rootAt.Y + (BAR_HEIGHT + CARD_GAP) * scale

	local ok, hotbar = pcall(Responsive.hotbarRect)
	if ok and hotbar and top < hotbar.Max.Y and left < hotbar.Max.X + HOTBAR_CLEAR then
		local nudged = hotbar.Max.X + HOTBAR_CLEAR
		if nudged + width <= screenRight and nudged < barRight then
			left = nudged
		else
			top = hotbar.Max.Y + HOTBAR_CLEAR
		end
	end

	self.cardPos = UDim2.fromOffset((left - rootAt.X) / scale, (top - rootAt.Y) / scale)
	if self.cardShown then
		self.card.Position = self.cardPos
	end
end

-- ---------------------------------------------------------------------------
-- The card
-- ---------------------------------------------------------------------------

function TutorialBar:_wantsCard(): boolean
	if self.suppressed or self.folded or self.mode == nil and not self.tipView then
		return false
	end
	return self.pinned or self.peeking or os.clock() < self.autoUntil
end

-- Opens or folds the card to match why it should be open.
function TutorialBar:_paintCard()
	local want = self:_wantsCard()
	if want then
		self.root.Size = UDim2.fromOffset(BAR_WIDTH, BAR_HEIGHT)
	end
	self.chevron.Rotation = if want then -90 else 90
	if want == self.cardShown then
		return
	end
	self.cardShown = want

	local card = self.card
	if want then
		card.Visible = true
		self:_placeCard()
		card.Position = self.cardPos - UDim2.fromOffset(0, SLIDE)
		tween(card, OPEN, { GroupTransparency = 0, Position = self.cardPos })
		Sounds.play("ui.hover")
	else
		local t = tween(card, CLOSE, { GroupTransparency = 1, Position = self.cardPos - UDim2.fromOffset(0, SLIDE) })
		t.Completed:Connect(function()
			if not self.cardShown then
				card.Visible = false
			end
		end)
	end
end

-- Opens the card by itself for a while (a new step, a nudge, a tip).
function TutorialBar:_autoOpen(seconds: number?)
	self.autoUntil = math.max(self.autoUntil, os.clock() + (seconds or AUTO_OPEN))
	self:_paintCard()
end

-- ---------------------------------------------------------------------------
-- Painting
-- ---------------------------------------------------------------------------

function TutorialBar:_setIcon(view)
	local icon = self.icon
	self.check.Visible = false
	icon.Visible = true
	self.cycleToken = (self.cycleToken or 0) + 1

	-- Several aspects on offer: the badge turns through them.
	if view.cycle and #view.cycle > 0 then
		local token = self.cycleToken
		icon.Image = Theme.ItemAtlas
		task.spawn(function()
			local index = 0
			while self.cycleToken == token and self.screen.Parent do
				index = index % #view.cycle + 1
				AbilityStorage.setIcon(icon, view.cycle[index])
				icon.Visible = true
				if not reducedMotion() then
					self.badgeScale.Scale = 0.85
					tween(self.badgeScale, POP, { Scale = 1 })
				end
				task.wait(1.4)
			end
		end)
		return
	end

	if view.aspect then
		icon.Image = Theme.ItemAtlas
		AbilityStorage.setIcon(icon, view.aspect)
	elseif view.item then
		icon.ImageRectOffset = Vector2.zero
		icon.ImageRectSize = Vector2.zero
		ItemThumbnails.bind(icon, view.item)
	else
		icon.Visible = false
	end
end

function TutorialBar:_setProgress(done: number, total: number)
	local share = if total > 0 then math.clamp(done / total, 0, 1) else 0
	tween(self.fill, FILL, { Size = UDim2.fromScale(share, 1) })
	self.count.Text = if total > 1 then string.format("%d/%d", math.min(done, total), total) else ""
end

function TutorialBar:_buildRows(list)
	for _, row in ipairs(self.rows) do
		row.frame:Destroy()
	end
	table.clear(self.rows)

	for index, part in ipairs(list) do
		local frame = Instance.new("Frame")
		frame.Name = "Row" .. index
		frame.BackgroundTransparency = 1
		frame.Size = UDim2.new(1, 0, 0, 24)
		frame.LayoutOrder = index
		frame.Parent = self.goals

		local box = PixelUI.image(frame, "checkbox_off", 2)
		box.AnchorPoint = Vector2.new(0, 0.5)
		box.Position = UDim2.new(0, 0, 0.5, 0)
		local boxSize = PixelUI.get("checkbox_off").size.X * 2

		local text = label(frame, "Text", Theme.Fonts.BodyBold, Theme.TextSize.Body, INK)
		text.Position = UDim2.fromOffset(boxSize + 8, 0)
		text.Size = UDim2.new(1, -(boxSize + 8 + 50), 1, 0)
		text.TextTruncate = Enum.TextTruncate.AtEnd

		local amount = label(frame, "Amount", Theme.Fonts.BodyBold, Theme.TextSize.Small, INK_SOFT)
		amount.AnchorPoint = Vector2.new(1, 0)
		amount.Position = UDim2.new(1, 0, 0, 0)
		amount.Size = UDim2.new(0, 50, 1, 0)
		amount.TextXAlignment = Enum.TextXAlignment.Right

		self.rows[index] = { frame = frame, box = box, text = text, amount = amount, done = nil }
	end
	self.goals.Visible = #list > 0
end

-- Rows from { text, done } (a step) or { text, have, need } (a goal).
function TutorialBar:_paintRows(list)
	if #list ~= #self.rows then
		self:_buildRows(list)
	end
	local doneCount = 0
	for index, entry in ipairs(list) do
		local row = self.rows[index]
		local done = if entry.need then entry.have >= entry.need else entry.done == true
		if done then
			doneCount += 1
		end
		row.text.Text = entry.text
		row.amount.Text = if entry.need and entry.need > 1
			then string.format("%d/%d", math.min(entry.have, entry.need), entry.need)
			else ""
		if row.done ~= done then
			PixelUI.apply(row.box, if done then "checkbox_on" else "checkbox_off", 2)
			row.text.TextColor3 = if done then GOOD else INK
			if done and row.done == false then
				Motion.pulse(row.box, 1.4)
				Sounds.play("ui.click")
			end
			row.done = done
		end
	end
	return doneCount
end

local function setButton(handle, text: string?, enabled: boolean?)
	local has = type(text) == "string" and text ~= ""
	handle.button.Visible = has
	if has then
		handle.label.Text = text
		handle.setEnabled(enabled ~= false)
	end
end

-- The card's words and buttons for what is showing now. A tip, while one is
-- up, takes the card over; the bar keeps saying the objective.
function TutorialBar:_paintSheet()
	local tip = self.tipView
	self.tipHead.Visible = tip ~= nil
	if tip then
		self.tipHead.Text = "TIP  ·  " .. tip.title
		self.body.Text = richKeys(tip.body)
		self.body.Visible = true
		self.goals.Visible = false
		self.help.Visible = false
		self.message.Visible = false
		setButton(self.action, nil)
		setButton(self.secondary, nil)
		self.footer.Visible = false
		return
	end

	if self.mode == "step" and self.view then
		local view = self.view
		self.body.Text = richKeys(view.body or "")
		self.body.Visible = view.body ~= nil and view.body ~= ""
		self.goals.Visible = #self.rows > 0
		local lines = view.helpLines
		self.help.Visible = type(lines) == "table" and #lines > 0
		self.help.Text = if self.help.Visible then richKeys("• " .. table.concat(lines, "\n• ")) else ""
		self.message.Visible = type(view.message) == "string" and view.message ~= ""
		self.message.Text = view.message or ""
		setButton(self.action, view.action, view.actionEnabled)
		setButton(self.secondary, view.secondary, view.actionEnabled)

		local offerHelp = type(view.helpLabel) == "string" and not self.help.Visible
		self.helpButton.button.Visible = offerHelp
		self.helpButton.label.Text = view.helpLabel or ""
		self.skipButton.Visible = type(view.skipLabel) == "string"
		self.skipButton.Text = view.skipLabel or ""
		self.footer.Visible = offerHelp or self.skipButton.Visible
		return
	end

	if self.mode == "goal" and self.current then
		local goal = self.current
		self.body.Visible = false
		self.goals.Visible = #self.rows > 0
		local lines = goal.help
		local hasHelp = type(lines) == "table" and #lines > 0
		self.help.Visible = hasHelp and self.goalHelpOpen
		self.help.Text = if self.help.Visible then richKeys("• " .. table.concat(lines, "\n• ")) else ""
		self.message.Visible = false
		setButton(self.action, nil)
		setButton(self.secondary, nil)
		self.helpButton.button.Visible = hasHelp
		self.helpButton.label.Text = if self.goalHelpOpen then "HIDE HOW" else "HOW?"
		self.skipButton.Visible = false
		self.footer.Visible = hasHelp
		return
	end

	if self.mode == "retired" then
		self.body.Visible = true
		self.goals.Visible = false
		self.help.Visible = false
		self.message.Visible = false
		setButton(self.action, nil)
		setButton(self.secondary, nil)
		self.footer.Visible = false
	end
end

function TutorialBar:_helpPressed()
	if self.mode == "goal" then
		self.goalHelpOpen = not self.goalHelpOpen
		if self.goalHelpOpen and self.onHelp then
			task.spawn(self.onHelp)
		end
		self.pinned = true
		self:_paintSheet()
		self:_paintCard()
		return
	end
	if self.onHelp then
		task.spawn(self.onHelp)
	end
	self.pinned = true
	self:_paintCard()
end

-- The bar appears (fades and drops in) if it was not up.
function TutorialBar:_enter()
	if self.screen.Enabled or self.suppressed then
		self.screen.Enabled = not self.suppressed
		return
	end
	self.screen.Enabled = true
	self:_place()
	if reducedMotion() then
		return
	end
	self.barScale.Scale = 0.7
	tween(self.barScale, POP, { Scale = 1 })
end

-- New words on the bar: the title slides in, the badge pops.
function TutorialBar:_turn(kicker: string, title: string)
	self.kicker.Text = kicker
	self.title.Text = title
	if reducedMotion() then
		return
	end
	self.title.Position = UDim2.fromOffset(self.title.Position.X.Offset + 14, 17)
	self.title.TextTransparency = 1
	tween(self.title, OPEN, { Position = UDim2.fromOffset(self.title.Position.X.Offset - 14, 17), TextTransparency = 0 })
	self.badgeScale.Scale = 0.6
	tween(self.badgeScale, POP, { Scale = 1 })
end

-- Little squares thrown out of the badge: a step or a goal is done.
function TutorialBar:_burst()
	if reducedMotion() then
		return
	end
	local centre = self.badge.Position + UDim2.fromOffset(BADGE / 2, 0)
	for index = 1, BURST_PIECES do
		local piece = Instance.new("Frame")
		piece.BorderSizePixel = 0
		piece.BackgroundColor3 = BURST_COLORS[(index % #BURST_COLORS) + 1]
		piece.Size = UDim2.fromOffset(SCALE * 2, SCALE * 2)
		piece.AnchorPoint = Vector2.new(0.5, 0.5)
		piece.Position = centre
		piece.ZIndex = 5
		piece.Parent = self.bar
		local angle = (index / BURST_PIECES) * math.pi * 2 + math.random() * 0.4
		local reach = 26 + math.random() * 22
		local t = tween(piece, TweenInfo.new(0.55, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Position = centre + UDim2.fromOffset(math.cos(angle) * reach, math.sin(angle) * reach),
			BackgroundTransparency = 1,
		})
		t.Completed:Connect(function()
			piece:Destroy()
		end)
	end
end

-- ---------------------------------------------------------------------------
-- Steps
-- ---------------------------------------------------------------------------

function TutorialBar:show(view)
	assert(type(view) == "table" and view.id, "[TutorialBar] show wants a view with an id")
	local previous = self.view
	local fresh = self.mode ~= "step" or not previous or previous.id ~= view.id
	self.mode = "step"
	self.view = view
	self.current = nil

	local goals = {}
	for index, goal in ipairs(view.goals or {}) do
		goals[index] = { text = goal.text, done = goal.done }
	end
	if fresh then
		self:_buildRows(goals)
	end
	local doneCount = self:_paintRows(goals)
	local total = #goals
	self:_setProgress(doneCount, math.max(total, 1))
	self.count.Text = if total > 1 then string.format("%d/%d", doneCount, total) else ""

	local kicker = if view.index and view.count and view.id ~= "done"
		then string.format("STEP %d OF %d", view.index, view.count)
		else "THE WORLDKEEPER"
	if fresh then
		self:_setIcon(view)
		self:_turn(kicker, view.title or "")
	else
		self.kicker.Text = kicker
		self.title.Text = view.title or ""
	end
	self:_paintSheet()
	self:_enter()
	if fresh then
		self:_autoOpen()
	else
		self:_paintCard()
	end
end

function TutorialBar:complete()
	if self.mode ~= "step" then
		return
	end
	for _, row in ipairs(self.rows) do
		if not row.done then
			PixelUI.apply(row.box, "checkbox_on", 2)
			row.text.TextColor3 = GOOD
			row.done = true
		end
	end
	self:_setProgress(1, 1)
	self.count.Text = ""
	self.icon.Visible = false
	self.cycleToken = (self.cycleToken or 0) + 1
	self.check.Visible = true
	Motion.pulse(self.badge, 1.35)
	Motion.pulse(self.bar, 1.06)
	self:_burst()
	setButton(self.action, nil)
	setButton(self.secondary, nil)
	self.footer.Visible = false
	if not self.suppressed then
		Sounds.play("craft.success", 0.5)
	end
end

function TutorialBar:nudge()
	if self.suppressed or not self.screen.Enabled then
		return
	end
	Motion.shake(self.bar, 7)
	Motion.pulse(self.badge, 1.3)
	self:_autoOpen(10)
	if self.helpButton.button.Visible then
		Motion.pulse(self.helpButton.button, 1.15)
	end
end

-- The step view goes. A goal or a tip is left alone.
function TutorialBar:hide()
	if self.mode ~= "step" then
		return
	end
	self.mode = nil
	self.view = nil
	self.pinned = false
	self.autoUntil = 0
	self:_paintCard()
	if not self.tipView then
		self.screen.Enabled = false
	end
end

function TutorialBar:isShown(): boolean
	return self.mode == "step"
end

-- Folded while something else needs the room under the bar (crafting).
function TutorialBar:setFolded(folded: boolean)
	if self.folded == folded then
		return
	end
	self.folded = folded
	self:_paintCard()
end

function TutorialBar:setSuppressed(suppressed: boolean)
	suppressed = suppressed == true
	if self.suppressed == suppressed then
		return
	end
	self.suppressed = suppressed
	self.screen.Enabled = not suppressed and (self.mode ~= nil or self.tipView ~= nil)
	if not suppressed then
		self:_place()
	end
	self:_paintCard()
end

-- ---------------------------------------------------------------------------
-- Goals
-- ---------------------------------------------------------------------------

function TutorialBar:setGoal(view, headingText: string?)
	self.headingText = headingText or self.headingText
	if not view then
		if self.mode == "goal" or self.mode == "retired" then
			self.mode = nil
			self.current = nil
			self:_paintCard()
			if not self.tipView then
				self.screen.Enabled = false
			end
		end
		return
	end
	if self.mode == "step" then
		return
	end

	local fresh = self.mode ~= "goal" or not self.current or self.current.title ~= view.title
	self.mode = "goal"
	self.current = view

	local parts = view.parts or {}
	if fresh then
		self.goalHelpOpen = false
		self:_buildRows(parts)
	end
	self:_paintRows(parts)

	local have, need = 0, 0
	for _, part in ipairs(parts) do
		have += math.min(part.have, part.need)
		need += part.need
	end
	self:_setProgress(have, math.max(need, 1))
	local doneParts = 0
	for _, part in ipairs(parts) do
		if part.have >= part.need then
			doneParts += 1
		end
	end
	self.count.Text = if #parts > 1 then string.format("%d/%d", doneParts, #parts) else ""

	if fresh then
		self:_setIcon(view)
		self:_turn(self.headingText, view.title or "")
	end
	self:_paintSheet()
	self:_enter()
	if fresh then
		self:_autoOpen()
	else
		self:_paintCard()
	end
end

function TutorialBar:finish(after: (() -> ())?)
	if self.mode ~= "goal" or not self.current then
		if after then
			after()
		end
		return
	end
	self.current.finishing = true
	for _, row in ipairs(self.rows) do
		PixelUI.apply(row.box, "checkbox_on", 2)
		row.text.TextColor3 = GOOD
		row.done = true
	end
	self:_setProgress(1, 1)
	self.icon.Visible = false
	self.cycleToken = (self.cycleToken or 0) + 1
	self.check.Visible = true
	Motion.pulse(self.badge, 1.35)
	Motion.pulse(self.bar, 1.06)
	self:_burst()
	Sounds.play("craft.success", 0.5)

	self.goalToken += 1
	local token = self.goalToken
	task.delay(2.2, function()
		if self.goalToken ~= token then
			return
		end
		self.current = nil
		if after then
			after()
		end
	end)
end

function TutorialBar:retire(text: string, seconds: number?)
	self.mode = "retired"
	self.current = { title = "" }
	self:_buildRows({})
	self.icon.Visible = false
	self.cycleToken = (self.cycleToken or 0) + 1
	self.check.Visible = true
	self:_turn(self.headingText, "ALL CAUGHT UP")
	self.body.Text = richKeys(text)
	self:_setProgress(1, 1)
	self.count.Text = ""
	self:_paintSheet()
	self:_enter()
	self:_autoOpen(seconds or 9)

	self.goalToken += 1
	local token = self.goalToken
	task.delay(seconds or 9, function()
		if self.goalToken == token then
			self:setGoal(nil)
		end
	end)
end

function TutorialBar:hasGoal(): boolean
	return self.mode == "goal" and self.current ~= nil
end

-- ---------------------------------------------------------------------------
-- Tips
-- ---------------------------------------------------------------------------

function TutorialBar:tip(title: string, body: string, seconds: number?)
	self.tipToken += 1
	local token = self.tipToken
	self.tipView = { title = title, body = body }
	-- With nothing else on the bar, the tip names itself there.
	if self.mode == nil then
		self.icon.Visible = false
		self.check.Visible = false
		self:_turn("TIP", title)
		self:_setProgress(0, 1)
		self.count.Text = ""
	end
	self:_paintSheet()
	self:_enter()
	self:_autoOpen(seconds or 10)
	Motion.pulse(self.badge, 1.3)
	Sounds.play("ui.open", 0.4)

	task.delay(seconds or 10, function()
		if self.tipToken ~= token then
			return
		end
		self.tipView = nil
		self:_paintSheet()
		if self.mode == nil then
			self.screen.Enabled = false
			self.cardShown = false
			self.card.Visible = false
		end
	end)
end

function TutorialBar:destroy()
	self.screen:Destroy()
end

return TutorialBar
