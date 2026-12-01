--[[
	CoinCounter

	The player's coins (ShopkeeperService's `Coins` attribute), in Roblox's
	top bar right after its own buttons (the menu / microphone pill): a dark
	pill like theirs with a gold coin and the amount. GuiService.TopbarInset
	is the free strip of the top bar, so it follows Roblox's buttons wherever
	they end. A change counts up or down and pops a "+12" / "-5" under it.
]]

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Theme = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("UI"):WaitForChild("Theme"))

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

local GOLD = Color3.fromRGB(255, 206, 84)
local RIM = Color3.fromRGB(150, 92, 16)
local GAP = 8 -- from Roblox's last button
local FALLBACK_LEFT = 180 -- when there is no top bar inset to read

local screen = Instance.new("ScreenGui")
screen.Name = "CoinCounter"
screen.ResetOnSpawn = false
screen.IgnoreGuiInset = true
screen.DisplayOrder = 6
screen.ScreenInsets = Enum.ScreenInsets.None
screen.Parent = playerGui

local pill = Instance.new("Frame")
pill.Name = "Coins"
pill.BackgroundColor3 = Color3.fromRGB(18, 18, 21)
pill.BackgroundTransparency = 0.3
pill.AutomaticSize = Enum.AutomaticSize.X
pill.Visible = false
pill.Parent = screen
local corner = Instance.new("UICorner")
corner.CornerRadius = UDim.new(1, 0)
corner.Parent = pill
local pad = Instance.new("UIPadding")
pad.PaddingLeft = UDim.new(0, 8)
pad.PaddingRight = UDim.new(0, 14)
pad.Parent = pill
local row = Instance.new("UIListLayout")
row.FillDirection = Enum.FillDirection.Horizontal
row.VerticalAlignment = Enum.VerticalAlignment.Center
row.Padding = UDim.new(0, 8)
row.SortOrder = Enum.SortOrder.LayoutOrder
row.Parent = pill

-- A gold coin: rimmed disc, stamped centre, a glint.
local coin = Instance.new("Frame")
coin.Name = "Coin"
coin.BackgroundColor3 = GOLD
coin.LayoutOrder = 1
coin.Parent = pill
Instance.new("UICorner", coin).CornerRadius = UDim.new(1, 0)
local rim = Instance.new("UIStroke")
rim.Color = RIM
rim.Thickness = 2
rim.Parent = coin
local stamp = Instance.new("Frame")
stamp.AnchorPoint = Vector2.new(0.5, 0.5)
stamp.Position = UDim2.fromScale(0.5, 0.5)
stamp.Size = UDim2.fromScale(0.42, 0.42)
stamp.BackgroundColor3 = Color3.fromRGB(214, 150, 30)
stamp.BorderSizePixel = 0
stamp.Rotation = 45
stamp.Parent = coin
local glint = Instance.new("Frame")
glint.Position = UDim2.fromScale(0.2, 0.16)
glint.Size = UDim2.fromScale(0.2, 0.2)
glint.BackgroundColor3 = Color3.fromRGB(255, 244, 200)
glint.BorderSizePixel = 0
glint.Parent = coin
Instance.new("UICorner", glint).CornerRadius = UDim.new(1, 0)

local amount = Instance.new("TextLabel")
amount.Name = "Amount"
amount.BackgroundTransparency = 1
amount.AutomaticSize = Enum.AutomaticSize.X
amount.FontFace = Theme.Fonts.Number
amount.TextColor3 = Color3.new(1, 1, 1)
amount.TextXAlignment = Enum.TextXAlignment.Left
amount.LayoutOrder = 2
amount.Text = "0"
amount.Parent = pill

local popup = Instance.new("TextLabel")
popup.Name = "Change"
popup.BackgroundTransparency = 1
popup.FontFace = Theme.Fonts.Number
popup.TextStrokeTransparency = 0.3
popup.TextXAlignment = Enum.TextXAlignment.Left
popup.TextTransparency = 1
popup.TextStrokeTransparency = 1
popup.Parent = screen

-- Sized and placed from the top bar's free strip, kept up with it.
local function layout()
	local inset = GuiService.TopbarInset
	local height, left, top
	if inset.Height > 0 then
		height = math.clamp(inset.Height - 14, 30, 44)
		left = inset.Min.X + GAP
		top = inset.Min.Y + (inset.Height - height) / 2
	else
		height, left, top = 36, FALLBACK_LEFT, 6
	end
	pill.Position = UDim2.fromOffset(left, top)
	pill.Size = UDim2.fromOffset(0, height)
	local c = math.floor(height * 0.58)
	coin.Size = UDim2.fromOffset(c, c)
	amount.Size = UDim2.fromOffset(0, height)
	amount.TextSize = math.floor(height * 0.5)
	popup.Size = UDim2.fromOffset(120, math.floor(height * 0.5))
	popup.TextSize = math.floor(height * 0.45)
	popup.Position = UDim2.fromOffset(left + 6, top + height + 4)
end
layout()
GuiService:GetPropertyChangedSignal("TopbarInset"):Connect(layout)

local function format(n: number): string
	-- 12,345
	local out = tostring(math.floor(n)):reverse():gsub("(%d%d%d)", "%1,"):reverse()
	if string.sub(out, 1, 1) == "," then
		out = string.sub(out, 2)
	end
	return out
end

local shown = nil -- the number on screen, counting toward the attribute
local target = 0
local popTween

local function onCoins()
	local value = player:GetAttribute("Coins")
	if type(value) ~= "number" then
		return
	end
	pill.Visible = true
	if shown == nil then
		shown, target = value, value
		amount.Text = format(value)
		return
	end
	local change = value - target
	target = value
	if change ~= 0 then
		popup.Text = string.format("%s%s", if change > 0 then "+" else "-", format(math.abs(change)))
		popup.TextColor3 = if change > 0 then Color3.fromRGB(150, 236, 120) else Color3.fromRGB(255, 140, 120)
		popup.TextTransparency, popup.TextStrokeTransparency = 0, 0.3
		if popTween then
			popTween:Cancel()
		end
		popTween = TweenService:Create(popup, TweenInfo.new(1.6, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
			{ TextTransparency = 1, TextStrokeTransparency = 1 })
		popTween:Play()
		-- A little bounce on the coin.
		coin.Size = UDim2.fromOffset(coin.Size.X.Offset + 6, coin.Size.Y.Offset + 6)
		task.delay(0.12, layout)
	end
end
player:GetAttributeChangedSignal("Coins"):Connect(onCoins)
onCoins()

-- Count toward the new amount over about half a second.
RunService.RenderStepped:Connect(function(dt)
	if shown == nil or shown == target then
		return
	end
	local step = math.max(1, math.abs(target - shown) * math.min(1, dt * 8))
	if shown < target then
		shown = math.min(target, shown + step)
	else
		shown = math.max(target, shown - step)
	end
	amount.Text = format(shown)
end)
