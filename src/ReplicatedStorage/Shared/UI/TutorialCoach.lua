--[[
	TutorialCoach

	The tutorial's two mid-screen voices, both short-lived and never in the
	way of a click:

		local coach = TutorialCoach.new(playerGui)
		coach:say("Press [B] to craft", 3.5)     -- one big line, then gone
		coach:celebrate({ title = "TRAINING COMPLETE", reward = "+100 COINS", line = "..." })
		coach:clear()
		coach:destroy()

	say() is the hint ladder's first rung and the praise after a finished
	step: one line in the lower middle of the screen, above where the hands
	and the abilities sit, with [keys] in gold like the guide. A new line
	replaces the old one at once.

	celebrate() is the payoff for beating the training: a banner across the
	upper middle - title, reward, one line on what the reward is for - that
	pops in, holds and fades. It is proportional to the moment: a few seconds,
	no full-screen takeover, and the player keeps control throughout. With
	reduced motion (GuiService.ReducedMotionEnabled) it fades without the pop.

	Nothing here takes input: every element ignores the mouse, so mining and
	combat under it carry on.
]]

local TweenService = game:GetService("TweenService")
local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Theme = require(script.Parent:WaitForChild("Theme"))
local Sounds = require(
	ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Audio"):WaitForChild("Sounds")
)

local TutorialCoach = {}
TutorialCoach.__index = TutorialCoach

local DESIGN_HEIGHT = 1080
local MIN_SCALE = 0.6
local MAX_SCALE = 1.15

local SAY_SIZE = 34
local SAY_Y = 0.76
local SAY_WIDTH = 900

local BANNER_Y = 0.4
local TITLE_SIZE = 54
local REWARD_SIZE = 34
local LINE_SIZE = 22
local BANNER_HOLD = 4.2

local KEY_HEX = "#" .. Theme.PixelColor.Selection:ToHex()
local GOLD = Theme.PixelColor.Selection
local INK = Color3.fromRGB(16, 14, 12)

local FADE_IN = TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local FADE_OUT = TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
local POP = TweenInfo.new(0.45, Enum.EasingStyle.Back, Enum.EasingDirection.Out)

local CELEBRATE_SOUND = "craft.success"

local function tween(instance: Instance, info: TweenInfo, goal: {})
	local t = TweenService:Create(instance, info, goal)
	t:Play()
	return t
end

local function richKeys(text: string): string
	return (string.gsub(text, "%[([^%]]+)%]", '<font color="' .. KEY_HEX .. '">[%1]</font>'))
end

local function reducedMotion(): boolean
	local ok, value = pcall(function()
		return GuiService.ReducedMotionEnabled
	end)
	return ok and value == true
end

local function textLabel(parent: Instance, name: string, size: number, color: Color3): TextLabel
	local label = Instance.new("TextLabel")
	label.Name = name
	label.BackgroundTransparency = 1
	label.FontFace = Theme.Fonts.Heading
	label.TextSize = size
	label.TextColor3 = color
	label.TextStrokeColor3 = INK
	label.TextStrokeTransparency = 0.15
	label.TextWrapped = true
	label.RichText = true
	label.Active = false
	label.Text = ""
	label.TextTransparency = 1
	label.Parent = parent

	-- A pixel-feel dark edge that reads on sky, grass and snow alike.
	local stroke = Instance.new("UIStroke")
	stroke.Color = INK
	stroke.Thickness = 2.5
	stroke.Transparency = 1
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
	stroke.Parent = label
	return label
end

local function setAlpha(label: TextLabel, alpha: number)
	label.TextTransparency = alpha
	label.TextStrokeTransparency = 1
	local stroke = label:FindFirstChildOfClass("UIStroke")
	if stroke then
		stroke.Transparency = alpha
	end
end

function TutorialCoach.new(playerGui: Instance)
	local self = setmetatable({}, TutorialCoach)

	local screen = Instance.new("ScreenGui")
	screen.Name = "TutorialCoach"
	screen.ResetOnSpawn = false
	screen.IgnoreGuiInset = true
	-- Over the HUD and the guide, under the menus (which hide it anyway).
	screen.DisplayOrder = 12
	screen.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	screen.Parent = playerGui

	local root = Instance.new("Frame")
	root.Name = "Root"
	root.BackgroundTransparency = 1
	root.Size = UDim2.fromScale(1, 1)
	root.Active = false
	root.Parent = screen

	-- One UIScale per element carries both the fit to the screen and the pop
	-- (a UIScale on the full-screen root would shrink everything toward its
	-- top-left corner).
	local lineScale = Instance.new("UIScale")

	local line = textLabel(root, "Line", SAY_SIZE, Color3.new(1, 1, 1))
	line.AnchorPoint = Vector2.new(0.5, 0.5)
	line.Position = UDim2.fromScale(0.5, SAY_Y)
	line.Size = UDim2.fromOffset(SAY_WIDTH, SAY_SIZE * 2.4)
	lineScale.Parent = line

	local banner = Instance.new("Frame")
	banner.Name = "Banner"
	banner.AnchorPoint = Vector2.new(0.5, 0.5)
	banner.Position = UDim2.fromScale(0.5, BANNER_Y)
	banner.Size = UDim2.fromOffset(SAY_WIDTH, TITLE_SIZE + REWARD_SIZE + LINE_SIZE * 2 + 30)
	banner.BackgroundTransparency = 1
	banner.Active = false
	banner.Visible = false
	banner.Parent = root

	local bannerScale = Instance.new("UIScale")
	bannerScale.Parent = banner

	local list = Instance.new("UIListLayout")
	list.HorizontalAlignment = Enum.HorizontalAlignment.Center
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Padding = UDim.new(0, 6)
	list.Parent = banner

	local title = textLabel(banner, "Title", TITLE_SIZE, GOLD)
	title.Size = UDim2.new(1, 0, 0, TITLE_SIZE)
	title.LayoutOrder = 1
	local reward = textLabel(banner, "Reward", REWARD_SIZE, Theme.PixelColor.GoodLight)
	reward.Size = UDim2.new(1, 0, 0, REWARD_SIZE)
	reward.LayoutOrder = 2
	local sub = textLabel(banner, "Line", LINE_SIZE, Color3.new(1, 1, 1))
	sub.FontFace = Theme.Fonts.BodyBold
	sub.Size = UDim2.new(1, 0, 0, LINE_SIZE * 2)
	sub.LayoutOrder = 3

	self.screen = screen
	self.root = root
	self.fit = 1
	self.lineScale = lineScale
	self.line = line
	self.banner = banner
	self.bannerScale = bannerScale
	self.title = title
	self.reward = reward
	self.sub = sub
	self.lineFade = Instance.new("NumberValue")
	self.lineFade.Value = 1
	self.bannerFade = Instance.new("NumberValue")
	self.bannerFade.Value = 1
	self.lineToken = 0
	self.bannerToken = 0
	self.connections = {}

	table.insert(self.connections, self.lineFade.Changed:Connect(function(value)
		setAlpha(line, value)
	end))
	table.insert(self.connections, self.bannerFade.Changed:Connect(function(value)
		setAlpha(title, value)
		setAlpha(reward, value)
		setAlpha(sub, value)
	end))
	table.insert(self.connections, screen:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		self:_fit()
	end))
	self:_fit()

	return self
end

function TutorialCoach:_fit()
	local size = self.screen.AbsoluteSize
	if size.Y <= 0 then
		return
	end
	local byHeight = math.clamp(size.Y / DESIGN_HEIGHT, MIN_SCALE, MAX_SCALE)
	local byWidth = size.X * 0.92 / SAY_WIDTH
	self.fit = math.min(byHeight, byWidth)
	self.lineScale.Scale = self.fit
	self.bannerScale.Scale = self.fit
end

-- One line, held `seconds`, then faded. Replaces whatever line was up.
function TutorialCoach:say(text: string, seconds: number?)
	self.lineToken += 1
	local token = self.lineToken

	self.line.Text = richKeys(text)
	self.lineFade.Value = 1
	tween(self.lineFade, FADE_IN, { Value = 0 })

	if reducedMotion() then
		self.lineScale.Scale = self.fit
	else
		self.lineScale.Scale = self.fit * 0.85
		tween(self.lineScale, POP, { Scale = self.fit })
	end

	task.delay(seconds or 3.5, function()
		if self.lineToken == token and self.lineFade then
			tween(self.lineFade, FADE_OUT, { Value = 1 })
		end
	end)
end

-- The training payoff. See the header.
function TutorialCoach:celebrate(words)
	self.bannerToken += 1
	local token = self.bannerToken

	self.title.Text = words.title or ""
	self.reward.Text = words.reward or ""
	self.reward.Visible = words.reward ~= nil
	self.sub.Text = richKeys(words.line or "")
	self.banner.Visible = true
	self.bannerFade.Value = 1
	tween(self.bannerFade, FADE_IN, { Value = 0 })

	if reducedMotion() then
		self.bannerScale.Scale = self.fit
	else
		self.bannerScale.Scale = self.fit * 0.6
		tween(self.bannerScale, POP, { Scale = self.fit })
	end
	Sounds.play(CELEBRATE_SOUND, 0.7)

	task.delay(BANNER_HOLD, function()
		if self.bannerToken ~= token or not self.bannerFade then
			return
		end
		tween(self.bannerFade, FADE_OUT, { Value = 1 })
		task.delay(FADE_OUT.Time, function()
			if self.bannerToken == token then
				self.banner.Visible = false
			end
		end)
	end)
end

function TutorialCoach:clear()
	self.lineToken += 1
	self.bannerToken += 1
	self.lineFade.Value = 1
	self.bannerFade.Value = 1
	self.banner.Visible = false
end

-- Hidden under a menu, back after. Whatever was due to fade still fades.
function TutorialCoach:setSuppressed(suppressed: boolean)
	self.screen.Enabled = not suppressed
end

function TutorialCoach:destroy()
	for _, connection in ipairs(self.connections) do
		connection:Disconnect()
	end
	self.lineFade:Destroy()
	self.bannerFade:Destroy()
	self.lineFade = nil
	self.bannerFade = nil
	self.screen:Destroy()
end

return TutorialCoach
