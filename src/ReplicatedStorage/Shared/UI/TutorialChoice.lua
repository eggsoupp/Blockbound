--[[
	TutorialChoice

	The tutorial's aspect choice, drawn in the Tab menu. Two parts, never on
	screen together:

	  the picker    three aspect cards across the middle of the menu (Ember,
	                Tide, Gale). Each shows the aspect's picture on a turning
	                sigil, its name and tier, its line from AspectConfig, the
	                abilities it brings on their keys, and how it plays. Point
	                at a card and it lifts and comes alive; click it (or press
	                1, 2, 3) to select it, then CLAIM it (the button, Enter, or
	                the selected card again). The loadout list steps aside
	                meanwhile (AbilityPanel.setHeldBack).
	  the word      once claimed: the aspect's sigil, "EMBER IS YOURS", its
	                abilities on their keys, and TO BATTLE, low on the screen.

		local choice = TutorialChoice.new(playerGui, TutorialSteps.Choices)
		choice:showChoices(title, subtitle)
		choice:showChosen(aspectName, title, subtitle)
		choice:setMessage(text)         -- a refusal from the server, or nil
		choice:release()                -- let go of an unanswered claim
		choice:pendingName()            -- the aspect being claimed, if any
		choice:hide()

		choice.onChoose = function(aspectName) end
		choice.onContinue = function() end      -- TO BATTLE

	A choice entry is { aspect, ability, tags, color, light } (TutorialSteps).
	Names, tiers, blurbs and ability lists come from AspectConfig and
	AbilityConfig, so renaming an aspect there renames it here.

	It knows nothing about the tutorial's state. TutorialClient says when to
	show which, and sends the claim to the server.
]]

local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local GuiService = game:GetService("GuiService")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Theme = require(script.Parent:WaitForChild("Theme"))
local AbilityPanel = require(script.Parent:WaitForChild("AbilityPanel"))
local AbilityStorage = require(script.Parent:WaitForChild("AbilityStorage"))
local Abilities = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Abilities")
local AbilityConfig = require(Abilities:WaitForChild("AbilityConfig"))
local AspectConfig = require(Abilities:WaitForChild("AspectConfig"))
local Sounds = require(
	ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Audio"):WaitForChild("Sounds")
)

local TutorialChoice = {}
TutorialChoice.__index = TutorialChoice

-- ---------------------------------------------------------------------------
-- Look (1080p pixels, fitted with a UIScale)
-- ---------------------------------------------------------------------------

local P = {
	cardWidth = 290,
	cardHeight = 404,
	cardGap = 30,

	titleSize = 34,
	titleHeight = 40,
	subtitleTop = 44,
	subtitleHeight = 26,
	cardsTop = 92,
	claimGap = 22,
	claimWidth = 330,
	claimHeight = 46,

	-- Inside a card, from its top.
	sigilCentre = 82,
	sigilOuter = 118,
	sigilInner = 86,
	icon = 60,
	nameTop = 152,
	tierTop = 186,
	blurbTop = 210,
	dividerTop = 244,
	abilitiesTop = 256,
	abilityRow = 30,
	key = 22,
	tagsFromBottom = 30,
	pad = 20,
}
P.width = P.cardWidth * 3 + P.cardGap * 2
P.height = P.cardsTop + P.cardHeight + P.claimGap + P.claimHeight

local W = {
	width = 720,
	sigil = 92,
	titleTop = 104,
	titleSize = 32,
	chipsTop = 150,
	chipHeight = 30,
	subtitleTop = 192,
	buttonTop = 228,
	buttonWidth = 240,
	buttonHeight = 44,
	bottom = 64,
}
W.height = W.buttonTop + W.buttonHeight

-- Room round each group: cards grow on hover and a CanvasGroup cuts what
-- reaches past its edge.
local MARGIN = 24

local DESIGN_HEIGHT = 1080
local MIN_SCALE = 0.5
local MAX_SCALE = 1.1

local CARD_FILL = 0
local STROKE_REST = 0.55
local DIMMED = 0.55
local MOTES = 7

local HOVER = TweenInfo.new(0.14, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local FADE = Theme.Tween.Fade
local POP = TweenInfo.new(0.45, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
local RISE = 18

local KEY_HEX = "#" .. Theme.Color.Accent:ToHex()

local NUMBER_KEYS = {
	[Enum.KeyCode.One] = 1, [Enum.KeyCode.Two] = 2, [Enum.KeyCode.Three] = 3,
	[Enum.KeyCode.KeypadOne] = 1, [Enum.KeyCode.KeypadTwo] = 2, [Enum.KeyCode.KeypadThree] = 3,
}

-- ---------------------------------------------------------------------------
-- Helpers
-- ---------------------------------------------------------------------------

local function tween(instance: Instance, info: TweenInfo, goal: {})
	local t = TweenService:Create(instance, info, goal)
	t:Play()
	return t
end

local function reducedMotion(): boolean
	local ok, value = pcall(function()
		return GuiService.ReducedMotionEnabled
	end)
	return ok and value == true
end

local function text(parent: Instance, y: number, height: number, font: Font, size: number, color: Color3): TextLabel
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Position = UDim2.fromOffset(0, y)
	label.Size = UDim2.new(1, 0, 0, height)
	label.FontFace = font
	label.TextSize = size
	label.TextColor3 = color
	label.TextWrapped = true
	label.RichText = true
	label.Text = ""
	label.Parent = parent
	return label
end

local function richKeys(value: string): string
	return (string.gsub(value, "%[([^%]]+)%]", '<font color="' .. KEY_HEX .. '"><b>[%1]</b></font>'))
end

local function corner(parent: Instance, radius: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, radius)
	c.Parent = parent
end

local function stroke(parent: Instance, color: Color3, transparency: number, thickness: number): UIStroke
	local s = Instance.new("UIStroke")
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Color = color
	s.Transparency = transparency
	s.Thickness = thickness
	s.Parent = parent
	return s
end

-- A diamond: a square turned 45 degrees, centred on `centre`.
local function diamond(parent: Instance, size: number, centre: UDim2, color: Color3, fill: number, edge: number): (Frame, UIStroke)
	local frame = Instance.new("Frame")
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.Position = centre
	frame.Size = UDim2.fromOffset(size, size)
	frame.Rotation = 45
	frame.BackgroundColor3 = color
	frame.BackgroundTransparency = fill
	frame.BorderSizePixel = 0
	frame.Parent = parent
	local line = stroke(frame, color, edge, 2)
	return frame, line
end

-- A keycap: the key's letter in a small square, like the HUD's.
local function keycap(parent: Instance, key: string, size: number, color: Color3): Frame
	local cap = Instance.new("Frame")
	cap.Size = UDim2.fromOffset(size, size)
	cap.BackgroundColor3 = Theme.Color.PanelRaised
	cap.BorderSizePixel = 0
	cap.Parent = parent
	corner(cap, 3)
	stroke(cap, color, 0.35, 1)
	local letter = text(cap, 0, size, Theme.Fonts.Heading, size - 7, Theme.Color.Text)
	letter.Text = key
	return cap
end

local function abilitiesFor(aspect: string): { { key: string, name: string } }
	local list = {}
	for index, ability in ipairs(AspectConfig.abilitiesOf(aspect)) do
		if index > AbilityConfig.SlotCount then
			break
		end
		local key = AbilityConfig.keyForSlot(index)
		local definition = AbilityConfig.get(ability)
		table.insert(list, {
			key = key and key.Name or tostring(index),
			name = definition and definition.displayName or ability,
		})
	end
	return list
end

-- A CanvasGroup holding one part, so the part fades on one property, with
-- the frame inside it that the part is laid out in.
local function group(screen: Instance, name: string, width: number, height: number, anchor: Vector2, position: UDim2)
	local root = Instance.new("CanvasGroup")
	root.Name = name
	root.AnchorPoint = anchor
	root.Position = position
	root.Size = UDim2.fromOffset(width + MARGIN * 2, height + MARGIN * 2)
	root.BackgroundTransparency = 1
	root.GroupTransparency = 1
	root.Visible = false
	root.Parent = screen

	local scale = Instance.new("UIScale")
	scale.Parent = root

	local inner = Instance.new("Frame")
	inner.Name = "Inner"
	inner.Position = UDim2.fromOffset(MARGIN, MARGIN)
	inner.Size = UDim2.fromOffset(width, height)
	inner.BackgroundTransparency = 1
	inner.Parent = root

	return { root = root, scale = scale, inner = inner, position = position, shown = false, width = width }
end

-- A filled button in the Tab menu's style, tinted per use.
local function menuButton(parent: Instance, label: string, onClick: () -> ()): (TextButton, UIStroke)
	local button = Instance.new("TextButton")
	button.AutoButtonColor = false
	button.BackgroundColor3 = Theme.Color.PanelRaised
	button.BackgroundTransparency = 0.05
	button.BorderSizePixel = 0
	button.FontFace = Theme.Fonts.Heading
	button.TextSize = Theme.TextSize.Subheading + 2
	button.TextColor3 = Theme.Color.Text
	button.Text = label
	button.Parent = parent
	corner(button, 5)
	local line = stroke(button, Theme.Color.MenuWire, 0.3, 2)

	local grow = Instance.new("UIScale")
	grow.Parent = button
	button.MouseEnter:Connect(function()
		tween(grow, HOVER, { Scale = 1.04 })
		Sounds.play("ui.hover")
	end)
	button.MouseLeave:Connect(function()
		tween(grow, HOVER, { Scale = 1 })
	end)
	button.Activated:Connect(function()
		onClick()
	end)
	return button, line
end

-- ---------------------------------------------------------------------------
-- Building
-- ---------------------------------------------------------------------------

function TutorialChoice.new(playerGui: Instance, choices)
	local self = setmetatable({}, TutorialChoice)

	local screen = Instance.new("ScreenGui")
	screen.Name = "TutorialChoice"
	screen.ResetOnSpawn = false
	screen.IgnoreGuiInset = true
	-- Over the Tab menu's backdrop (-1), under every real window.
	screen.DisplayOrder = 1
	screen.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	screen.Enabled = false
	screen.Parent = playerGui

	local picker = group(screen, "Picker", P.width, P.height, Vector2.new(0.5, 0.5), UDim2.new(0.5, 0, 0.5, 10))

	-- A soft dark band behind the heading, so the wireframe drifting behind
	-- it never cuts through the words.
	local shade = Instance.new("Frame")
	shade.Name = "Shade"
	shade.BorderSizePixel = 0
	shade.BackgroundColor3 = Theme.Color.Backdrop
	shade.BackgroundTransparency = 0.25
	shade.AnchorPoint = Vector2.new(0.5, 0)
	shade.Position = UDim2.new(0.5, 0, 0, -6)
	shade.Size = UDim2.new(0.8, 0, 0, P.subtitleTop + P.subtitleHeight + 10)
	shade.Parent = picker.inner
	local shadeGradient = Instance.new("UIGradient")
	shadeGradient.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.2, 0),
		NumberSequenceKeypoint.new(0.8, 0),
		NumberSequenceKeypoint.new(1, 1),
	})
	shadeGradient.Parent = shade

	local title = text(picker.inner, 0, P.titleHeight, Theme.Fonts.Heading, P.titleSize, Theme.Color.MenuWire)
	title.Name = "Title"
	local subtitle = text(picker.inner, P.subtitleTop, P.subtitleHeight, Theme.Fonts.Body, Theme.TextSize.Subheading, Theme.Color.TextDim)
	subtitle.Name = "Subtitle"

	local claim, claimStroke = menuButton(picker.inner, "PICK AN ASPECT", function()
		self:_claim()
	end)
	claim.Name = "Claim"
	claim.AnchorPoint = Vector2.new(0.5, 0)
	claim.Position = UDim2.new(0.5, 0, 0, P.cardsTop + P.cardHeight + P.claimGap)
	claim.Size = UDim2.fromOffset(P.claimWidth, P.claimHeight)

	local claimHint = text(picker.inner, P.cardsTop + P.cardHeight + P.claimGap + P.claimHeight + 4, 18,
		Theme.Fonts.Body, Theme.TextSize.Small, Theme.Color.TextDim)
	claimHint.Name = "ClaimHint"

	-- The word, anchored to the bottom.
	-- The word, centred where the cards were: the moment of claiming.
	local word = group(screen, "Word", W.width, W.height, Vector2.new(0.5, 0.5), UDim2.new(0.5, 0, 0.5, 10))

	local wordBack = Instance.new("Frame")
	wordBack.Name = "Back"
	wordBack.BorderSizePixel = 0
	wordBack.BackgroundColor3 = Theme.Color.Panel
	wordBack.BackgroundTransparency = 0.08
	wordBack.Position = UDim2.fromOffset(0, W.sigil / 2)
	wordBack.Size = UDim2.new(1, 0, 1, -W.sigil / 2 + 14)
	wordBack.Parent = word.inner
	corner(wordBack, 10)
	local wordBackLine = stroke(wordBack, Theme.Color.MenuWire, 0.5, 2)

	local wordSigilHolder = Instance.new("Frame")
	wordSigilHolder.Name = "Sigil"
	wordSigilHolder.BackgroundTransparency = 1
	wordSigilHolder.AnchorPoint = Vector2.new(0.5, 0)
	wordSigilHolder.Position = UDim2.new(0.5, 0, 0, 0)
	wordSigilHolder.Size = UDim2.fromOffset(W.sigil, W.sigil)
	wordSigilHolder.Parent = word.inner
	local wordSigilScale = Instance.new("UIScale")
	wordSigilScale.Parent = wordSigilHolder
	local wordOuter, wordOuterLine = diamond(wordSigilHolder, W.sigil * 0.8, UDim2.fromScale(0.5, 0.5), Theme.Color.MenuWire, 0.8, 0.2)
	local wordIcon = AbilityStorage.icon(wordSigilHolder, nil, 56)
	wordIcon.AnchorPoint = Vector2.new(0.5, 0.5)
	wordIcon.Position = UDim2.fromScale(0.5, 0.5)

	local wordTitle = text(word.inner, W.titleTop, 38, Theme.Fonts.Heading, W.titleSize, Theme.Color.MenuWire)
	wordTitle.Name = "Title"

	local chips = Instance.new("Frame")
	chips.Name = "Chips"
	chips.BackgroundTransparency = 1
	chips.Position = UDim2.fromOffset(0, W.chipsTop)
	chips.Size = UDim2.new(1, 0, 0, W.chipHeight)
	chips.Parent = word.inner
	local chipList = Instance.new("UIListLayout")
	chipList.FillDirection = Enum.FillDirection.Horizontal
	chipList.HorizontalAlignment = Enum.HorizontalAlignment.Center
	chipList.VerticalAlignment = Enum.VerticalAlignment.Center
	chipList.Padding = UDim.new(0, 18)
	chipList.Parent = chips

	local wordSubtitle = text(word.inner, W.subtitleTop, 26, Theme.Fonts.Body, Theme.TextSize.Subheading, Theme.Color.TextDim)
	wordSubtitle.Name = "Subtitle"

	local battle = menuButton(word.inner, "TO BATTLE", function()
		Sounds.play("ui.click")
		if self.onContinue then
			task.spawn(self.onContinue)
		end
	end)
	battle.Name = "Continue"
	battle.AnchorPoint = Vector2.new(0.5, 0)
	battle.Position = UDim2.new(0.5, 0, 0, W.buttonTop)
	battle.Size = UDim2.fromOffset(W.buttonWidth, W.buttonHeight)

	self.screen = screen
	self.picker = picker
	self.word = word
	self.title = title
	self.subtitle = subtitle
	self.claim = claim
	self.claimStroke = claimStroke
	self.claimHint = claimHint
	self.wordSigilScale = wordSigilScale
	self.wordBackLine = wordBackLine
	self.wordOuter = wordOuter
	self.wordOuterLine = wordOuterLine
	self.wordIcon = wordIcon
	self.wordTitle = wordTitle
	self.chips = chips
	self.wordSubtitle = wordSubtitle
	self.choices = choices

	self.mode = nil -- nil (hidden), "choices", "chosen"
	self.selected = nil
	self.pending = nil
	self.message = nil
	self.subtitleText = ""
	self.onChoose = nil
	self.onContinue = nil

	self.cards = {}
	for index, choice in ipairs(choices) do
		self.cards[index] = self:_buildCard(picker.inner, index, choice)
	end

	screen:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		self:_fit()
	end)
	self:_fit()

	-- 1 / 2 / 3 select, Enter or Space claims, while the picker is up.
	UserInputService.InputBegan:Connect(function(input)
		if self.mode ~= "choices" or self.pending then
			return
		end
		local index = NUMBER_KEYS[input.KeyCode]
		if index and self.cards[index] then
			self:_select(self.cards[index].aspect)
		elseif input.KeyCode == Enum.KeyCode.Return or input.KeyCode == Enum.KeyCode.KeypadEnter then
			self:_claim()
		end
	end)

	-- The sigils turn and the motes rise, only while the picker is up.
	RunService.RenderStepped:Connect(function(dt)
		if self.mode == "choices" and self.picker.shown then
			self:_animate(dt)
		elseif self.mode == "chosen" and self.word.shown and not reducedMotion() then
			self.wordOuter.Rotation += dt * 20
		end
	end)

	self:_paintClaim()
	return self
end

function TutorialChoice:_buildCard(parent: Instance, index: number, choice)
	local aspect = choice.aspect
	local definition = AspectConfig.get(aspect)
	local rarity = definition and definition.rarity or "Common"
	local tierColor = Theme.rarityColor(rarity)

	local button = Instance.new("TextButton")
	button.Name = aspect
	button.Text = ""
	button.AutoButtonColor = false
	button.AnchorPoint = Vector2.new(0.5, 0.5)
	button.Position = UDim2.fromOffset(
		(index - 1) * (P.cardWidth + P.cardGap) + P.cardWidth / 2,
		P.cardsTop + P.cardHeight / 2
	)
	button.Size = UDim2.fromOffset(P.cardWidth, P.cardHeight)
	button.BackgroundColor3 = Theme.Color.Panel
	button.BackgroundTransparency = CARD_FILL
	button.BorderSizePixel = 0
	button.ClipsDescendants = true
	button.Parent = parent
	corner(button, 8)
	local edge = stroke(button, choice.color, STROKE_REST, 2)

	-- The element's colour washing down from the top of the card.
	local wash = Instance.new("Frame")
	wash.Name = "Wash"
	wash.Size = UDim2.fromScale(1, 1)
	wash.BackgroundColor3 = choice.color
	wash.BorderSizePixel = 0
	wash.BackgroundTransparency = 0.3
	wash.Parent = button
	corner(wash, 8)
	local washGradient = Instance.new("UIGradient")
	washGradient.Rotation = 90
	washGradient.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.72),
		NumberSequenceKeypoint.new(0.45, 0.94),
		NumberSequenceKeypoint.new(1, 1),
	})
	washGradient.Parent = wash

	local grow = Instance.new("UIScale")
	grow.Parent = button

	-- The number to press for it.
	local number = keycap(button, tostring(index), 22, Theme.Color.TextDim)
	number.Position = UDim2.fromOffset(12, 12)

	-- The sigil: two diamonds round the aspect's picture.
	local centre = UDim2.new(0.5, 0, 0, P.sigilCentre)
	local outer, outerLine = diamond(button, P.sigilOuter * 0.72, centre, choice.color, 1, 0.55)
	local inner = diamond(button, P.sigilInner * 0.72, centre, choice.color, 0.82, 0.25)
	local icon = AbilityStorage.icon(button, aspect, P.icon)
	icon.AnchorPoint = Vector2.new(0.5, 0.5)
	icon.Position = centre
	icon.ZIndex = 2

	-- Motes rising past the sigil.
	local motes = {}
	for i = 1, MOTES do
		local mote = Instance.new("Frame")
		mote.Name = "Mote"
		mote.BorderSizePixel = 0
		mote.BackgroundColor3 = if i % 2 == 0 then choice.light else choice.color
		mote.Size = UDim2.fromOffset(4, 4)
		mote.BackgroundTransparency = 1
		mote.Parent = button
		motes[i] = { frame = mote, x = 0.2 + (i / MOTES) * 0.6, phase = (i * 0.37) % 1, speed = 0.35 + (i % 3) * 0.12 }
	end

	local name = text(button, P.nameTop, 34, Theme.Fonts.Heading, 30, Theme.Color.Text)
	name.Text = string.upper(definition and definition.displayName or aspect)

	local tier = text(button, P.tierTop, 18, Theme.Fonts.BodyBold, Theme.TextSize.Small, tierColor)
	tier.Text = string.upper(rarity) .. " ASPECT"

	local blurb = text(button, P.blurbTop, 30, Theme.Fonts.Body, Theme.TextSize.Body, Theme.Color.TextDim)
	blurb.Position = UDim2.fromOffset(P.pad, P.blurbTop)
	blurb.Size = UDim2.new(1, -P.pad * 2, 0, 30)
	blurb.Text = definition and definition.blurb or ""

	local divider = Instance.new("Frame")
	divider.BorderSizePixel = 0
	divider.BackgroundColor3 = choice.color
	divider.BackgroundTransparency = 0.6
	divider.Position = UDim2.fromOffset(P.pad, P.dividerTop)
	divider.Size = UDim2.new(1, -P.pad * 2, 0, 1)
	divider.Parent = button

	-- The abilities it brings, on their keys. The first is the one the
	-- training slime is fought with.
	for row, ability in ipairs(abilitiesFor(aspect)) do
		local y = P.abilitiesTop + (row - 1) * P.abilityRow
		local cap = keycap(button, ability.key, P.key, choice.color)
		cap.Position = UDim2.fromOffset(P.pad, y + (P.abilityRow - P.key) / 2)
		local line = text(button, y, P.abilityRow, Theme.Fonts.BodyBold, Theme.TextSize.Body, Theme.Color.Text)
		line.Position = UDim2.fromOffset(P.pad + P.key + 10, y)
		line.Size = UDim2.new(1, -(P.pad * 2 + P.key + 10), 0, P.abilityRow)
		line.TextXAlignment = Enum.TextXAlignment.Left
		line.Text = ability.name
	end

	local tags = text(button, P.cardHeight - P.tagsFromBottom, 18, Theme.Fonts.BodyBold, Theme.TextSize.Small, choice.light)
	tags.Text = choice.tags or ""

	-- Laid over the card to push it back while another one is selected.
	local dim = Instance.new("Frame")
	dim.Name = "Dim"
	dim.Size = UDim2.fromScale(1, 1)
	dim.BackgroundColor3 = Theme.Color.Backdrop
	dim.BackgroundTransparency = 1
	dim.BorderSizePixel = 0
	dim.ZIndex = 5
	dim.Parent = button

	local card = {
		aspect = aspect,
		choice = choice,
		button = button,
		edge = edge,
		wash = wash,
		washGradient = washGradient,
		grow = grow,
		outer = outer,
		outerLine = outerLine,
		inner = inner,
		icon = icon,
		motes = motes,
		dim = dim,
		hovered = false,
		spin = 0,
	}

	button.MouseEnter:Connect(function()
		card.hovered = true
		if self.mode == "choices" and not self.pending then
			Sounds.play("ui.hover")
		end
		self:_paintCard(card)
	end)
	button.MouseLeave:Connect(function()
		card.hovered = false
		self:_paintCard(card)
	end)
	button.Activated:Connect(function()
		if self.mode ~= "choices" or self.pending then
			return
		end
		if self.selected == aspect then
			self:_claim()
		else
			self:_select(aspect)
		end
	end)

	return card
end

-- ---------------------------------------------------------------------------
-- Paint
-- ---------------------------------------------------------------------------

function TutorialChoice:_fit()
	local size = self.screen.AbsoluteSize
	if size.X <= 0 or size.Y <= 0 then
		return
	end
	for _, part in ipairs({ self.picker, self.word }) do
		local byHeight = math.clamp(size.Y * 0.92 / (part.root.Size.Y.Offset), MIN_SCALE, MAX_SCALE)
		local byWidth = (size.X - 32) / (part.width + MARGIN * 2)
		part.scale.Scale = math.min(byHeight, byWidth, math.clamp(size.Y / DESIGN_HEIGHT * 1.15, MIN_SCALE, MAX_SCALE))
	end
end

-- One card from its own state: hovered, selected, claimed, or pushed back.
function TutorialChoice:_paintCard(card)
	local selected = self.selected == card.aspect
	local claimed = self.pending == card.aspect
	local other = (self.selected ~= nil or self.pending ~= nil) and not selected and not claimed
	local live = self.mode == "choices" and not self.pending
	local lifted = selected or claimed or (card.hovered and live)

	tween(card.edge, HOVER, { Transparency = if lifted then 0 else STROKE_REST })
	card.edge.Thickness = if selected or claimed then 3 else 2
	tween(card.grow, HOVER, { Scale = if claimed then 1.07 elseif selected then 1.05 elseif lifted then 1.03 else 1 })
	tween(card.wash, HOVER, { BackgroundTransparency = if lifted then 0 else 0.3 })
	tween(card.outerLine, HOVER, { Transparency = if lifted then 0.05 else 0.55 })
	tween(card.dim, FADE, { BackgroundTransparency = if other and (card.hovered and live) then 0.75 elseif other then DIMMED else 1 })
end

function TutorialChoice:_paintAll()
	for _, card in ipairs(self.cards) do
		self:_paintCard(card)
	end
	self:_paintClaim()
end

function TutorialChoice:_choiceFor(aspect: string?)
	for _, entry in ipairs(self.choices) do
		if entry.aspect == aspect then
			return entry
		end
	end
	return nil
end

function TutorialChoice:_paintClaim()
	local entry = self:_choiceFor(self.pending or self.selected)
	local name = entry and AspectConfig.displayName(entry.aspect)
	if self.pending then
		self.claim.Text = "CLAIMING..."
	elseif name then
		self.claim.Text = "CLAIM " .. string.upper(name)
	else
		self.claim.Text = "PICK AN ASPECT"
	end
	local color = if entry then entry.color else Theme.Color.MenuWire
	self.claimStroke.Color = color
	self.claimStroke.Transparency = if entry then 0 else 0.6
	self.claim.TextColor3 = if entry then Theme.Color.Text else Theme.Color.TextDim
	self.claim.BackgroundColor3 = if entry then entry.color:Lerp(Theme.Color.Panel, 0.72) else Theme.Color.PanelRaised
	self.claimHint.Text = if entry
		then "Press Enter, or click the card again"
		else "Click a card, or press 1, 2 or 3"
end

function TutorialChoice:_paintSubtitle()
	if self.message then
		self.subtitle.Text = self.message
		self.subtitle.TextColor3 = Theme.Color.Bad
	else
		self.subtitle.Text = richKeys(self.subtitleText)
		self.subtitle.TextColor3 = Theme.Color.TextDim
	end
end

-- The sigils turn, faster on the card being looked at; motes rise on the
-- hovered or selected card.
function TutorialChoice:_animate(dt: number)
	local still = reducedMotion()
	for _, card in ipairs(self.cards) do
		local active = card.hovered or self.selected == card.aspect or self.pending == card.aspect
		if not still then
			card.spin += dt * (if active then 70 else 14)
			card.outer.Rotation = 45 + card.spin
			card.inner.Rotation = 45 - card.spin * 0.5
		end
		for _, mote in ipairs(card.motes) do
			if active and not still then
				mote.phase = (mote.phase + dt * mote.speed) % 1
				local y = P.sigilCentre + 56 - mote.phase * 120
				mote.frame.Position = UDim2.new(mote.x, 0, 0, y)
				mote.frame.BackgroundTransparency = 0.15 + mote.phase * 0.85
			elseif mote.frame.BackgroundTransparency ~= 1 then
				mote.frame.BackgroundTransparency = 1
			end
		end
	end
end

function TutorialChoice:_select(aspect: string)
	if self.selected == aspect then
		return
	end
	self.selected = aspect
	Sounds.play("ui.click")
	for _, card in ipairs(self.cards) do
		if card.aspect == aspect then
			card.grow.Scale = 1.1
		end
	end
	self:_paintAll()
end

function TutorialChoice:_claim()
	if self.mode ~= "choices" or self.pending or not self.selected then
		if not self.selected then
			Sounds.play("ui.denied")
		end
		return
	end
	self.pending = self.selected
	Sounds.play("craft.success", 0.6)
	self:_paintAll()
	if self.onChoose then
		task.spawn(self.onChoose, self.pending)
	end
end

-- Fades a part in, rising a little; `after` runs once it has started.
function TutorialChoice:_reveal(part, after: (() -> ())?)
	self.screen.Enabled = true
	if part.shown then
		return
	end
	part.shown = true

	local root = part.root
	root.Visible = true
	root.GroupTransparency = 1
	root.Position = part.position + UDim2.fromOffset(0, RISE)
	tween(root, FADE, { GroupTransparency = 0, Position = part.position })

	if after then
		after()
	end
end

function TutorialChoice:_conceal(part)
	if not part.shown then
		return
	end
	part.shown = false

	local fade = tween(part.root, FADE, { GroupTransparency = 1 })
	fade.Completed:Connect(function()
		if not part.shown then
			part.root.Visible = false
			if not self.picker.shown and not self.word.shown then
				self.screen.Enabled = false
			end
		end
	end)
end

-- ---------------------------------------------------------------------------
-- Public
-- ---------------------------------------------------------------------------

function TutorialChoice:showChoices(title: string, subtitle: string)
	local arriving = self.mode ~= "choices"
	if arriving then
		self.pending = nil
		self.selected = nil
	end
	self.mode = "choices"
	self.title.Text = title
	self.subtitleText = subtitle
	self:_paintSubtitle()

	AbilityPanel.setHeldBack(true)
	self:_conceal(self.word)
	self:_reveal(self.picker, if arriving then function()
		-- The cards are dealt one after another rather than as a block.
		for index, card in ipairs(self.cards) do
			card.grow.Scale = 0.8
			card.button.Rotation = (index - 2) * 4
			task.delay(0.07 * index, function()
				tween(card.grow, POP, { Scale = 1 })
				tween(card.button, POP, { Rotation = 0 })
			end)
		end
	end else nil)
	self:_paintAll()
end

function TutorialChoice:showChosen(aspect: string, title: string, subtitle: string)
	self.mode = "chosen"
	self.pending = nil
	self.selected = nil
	self.message = nil

	local entry = self:_choiceFor(aspect)
	local color = if entry then entry.color else Theme.Color.MenuWire

	AbilityStorage.setIcon(self.wordIcon, aspect)
	self.wordOuter.BackgroundColor3 = color
	self.wordOuterLine.Color = color
	self.wordBackLine.Color = color
	self.wordTitle.Text = title
	self.wordTitle.TextColor3 = if entry then entry.light else Theme.Color.MenuWire
	self.wordSubtitle.Text = richKeys(subtitle)

	for _, child in ipairs(self.chips:GetChildren()) do
		if child:IsA("Frame") then
			child:Destroy()
		end
	end
	for index, ability in ipairs(abilitiesFor(aspect)) do
		local chip = Instance.new("Frame")
		chip.Name = "Chip" .. index
		chip.BackgroundTransparency = 1
		chip.Size = UDim2.fromOffset(0, W.chipHeight)
		chip.AutomaticSize = Enum.AutomaticSize.X
		chip.LayoutOrder = index
		chip.Parent = self.chips
		local cap = keycap(chip, ability.key, 26, color)
		cap.Position = UDim2.fromOffset(0, 2)
		local name = Instance.new("TextLabel")
		name.BackgroundTransparency = 1
		name.Position = UDim2.fromOffset(34, 0)
		name.Size = UDim2.fromOffset(0, W.chipHeight)
		name.AutomaticSize = Enum.AutomaticSize.X
		name.FontFace = Theme.Fonts.BodyBold
		name.TextSize = Theme.TextSize.Subheading
		name.TextColor3 = Theme.Color.Text
		name.Text = ability.name
		name.Parent = chip
	end

	-- The loadout stays aside while this is up; it comes back, with the new
	-- aspect in it, when the menu closes (hide).
	AbilityPanel.setHeldBack(true)
	self:_conceal(self.picker)
	local first = not self.word.shown
	self:_reveal(self.word)
	if first and not reducedMotion() then
		self.wordSigilScale.Scale = 0.4
		tween(self.wordSigilScale, POP, { Scale = 1 })
		self.wordOuter.Size = UDim2.fromOffset(W.sigil * 1.6, W.sigil * 1.6)
		tween(self.wordOuter, TweenInfo.new(0.6, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {
			Size = UDim2.fromOffset(W.sigil * 0.8, W.sigil * 0.8),
		})
	end
end

-- A refusal from the server: shown in place of the subtitle, and the claim
-- is released so another can be tried.
function TutorialChoice:setMessage(message: string?)
	self.message = if type(message) == "string" and message ~= "" then message else nil
	if self.message then
		self.pending = nil
		self:_paintAll()
	end
	self:_paintSubtitle()
end

function TutorialChoice:release()
	if self.pending then
		self.pending = nil
		self:_paintAll()
	end
end

function TutorialChoice:pendingName(): string?
	return self.pending
end

function TutorialChoice:hide()
	if not self.mode then
		return
	end
	self.mode = nil
	self.pending = nil
	self.selected = nil

	AbilityPanel.setHeldBack(false)
	self:_conceal(self.picker)
	self:_conceal(self.word)
end

function TutorialChoice:isShowing(): boolean
	return self.mode ~= nil
end

return TutorialChoice
