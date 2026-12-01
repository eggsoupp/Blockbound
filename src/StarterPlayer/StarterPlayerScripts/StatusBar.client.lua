--[[
	StatusBar

	The row of little squares at the bottom middle of the screen: one per
	effect the player carries (Potion Sickness, Poisoned, Slowed...), each its
	icon with the time left under it. Hovering one with the mouse shows its
	name and what it means.

	The effects and their words are Shared.Status.StatusEffects. The server
	(ServerScriptService.StatusService) publishes each active effect as a
	Player attribute `Status_<id>` = the server time it ends at; this counts
	down from that locally, so nothing is sent while an effect runs.

	When the boss bar is up (it lives at the bottom middle too), the row sits
	on top of it.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local StatusEffects = require(Shared:WaitForChild("Status"):WaitForChild("StatusEffects"))
local Theme = require(Shared:WaitForChild("UI"):WaitForChild("Theme"))
local PixelUI = require(Shared.UI:WaitForChild("PixelUI"))
local ItemSprites = require(Shared.UI:WaitForChild("ItemSprites"))
local Responsive = require(Shared.UI:WaitForChild("Responsive"))

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")
local P = Theme.PixelColor

local L = {
	icon = 40, -- the square
	sprite = 32, -- the 16x16 art at 2x
	gap = 6,
	timeHeight = 14,
	bottom = 18,
	-- Above the boss bar when it shows: its frame, name and move pill.
	overBoss = 150,
	tipWidth = 230,
}

local DEBUFF_EDGE = Color3.fromRGB(214, 74, 58)
local BUFF_EDGE = Color3.fromRGB(96, 200, 110)

local screen = Instance.new("ScreenGui")
screen.Name = "StatusUI"
screen.ResetOnSpawn = false
screen.IgnoreGuiInset = true
screen.DisplayOrder = 6
screen.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
screen.Parent = playerGui

local canvas = Responsive.canvas(screen)

local row = Instance.new("Frame")
row.Name = "Effects"
row.AnchorPoint = Vector2.new(0.5, 1)
row.Position = UDim2.new(0.5, 0, 1, -L.bottom)
row.Size = UDim2.fromOffset(0, L.icon + L.timeHeight)
row.AutomaticSize = Enum.AutomaticSize.X
row.BackgroundTransparency = 1
row.Parent = canvas

local layout = Instance.new("UIListLayout")
layout.FillDirection = Enum.FillDirection.Horizontal
layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
layout.SortOrder = Enum.SortOrder.LayoutOrder
layout.Padding = UDim.new(0, L.gap)
layout.Parent = row

-- ---------------------------------------------------------------------------
-- The hover tooltip
-- ---------------------------------------------------------------------------

local tip = Instance.new("ImageLabel")
tip.Name = "Tooltip"
tip.BackgroundTransparency = 1
tip.AnchorPoint = Vector2.new(0.5, 1)
tip.Size = UDim2.fromOffset(L.tipWidth, 0)
tip.AutomaticSize = Enum.AutomaticSize.Y
tip.Visible = false
tip.ZIndex = 10
PixelUI.apply(tip, "tooltip")
PixelUI.padTo(tip, "tooltip", 6)
tip.Parent = canvas

local tipLayout = Instance.new("UIListLayout")
tipLayout.SortOrder = Enum.SortOrder.LayoutOrder
tipLayout.Padding = UDim.new(0, 2)
tipLayout.Parent = tip

local function tipLine(name: string, order: number, font: Font, size: number, color: Color3): TextLabel
	local label = Instance.new("TextLabel")
	label.Name = name
	label.LayoutOrder = order
	label.BackgroundTransparency = 1
	label.Size = UDim2.new(1, 0, 0, 0)
	label.AutomaticSize = Enum.AutomaticSize.Y
	label.FontFace = font
	label.TextSize = size
	label.TextColor3 = color
	label.TextWrapped = true
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.RichText = false
	label.ZIndex = 11
	label:SetAttribute("KeepFont", true)
	label.Parent = tip
	return label
end

local tipName = tipLine("Name", 1, Theme.Fonts.Heading, 18, P.OnWood)
local tipText = tipLine("Text", 2, Theme.Fonts.Body, 15, P.OnWoodDim)
local tipTime = tipLine("Time", 3, Theme.Fonts.Body, 14, P.BadLight)

local hovered: string? = nil

-- ---------------------------------------------------------------------------
-- Icons
-- ---------------------------------------------------------------------------

local icons = {} -- id -> { frame, time, endsAt }

local function formatTime(seconds: number): string
	seconds = math.max(0, math.ceil(seconds))
	if seconds >= 60 then
		return string.format("%d:%02d", seconds // 60, seconds % 60)
	end
	return tostring(seconds) .. "s"
end

local function orderOf(id: string): number
	for i, other in ipairs(StatusEffects.Order) do
		if other == id then
			return i
		end
	end
	return #StatusEffects.Order + 1
end

local function placeTip(entry)
	local frame = entry.frame
	local position = frame.AbsolutePosition - canvas.AbsolutePosition
	local scale = frame.AbsoluteSize.X / L.icon
	if scale <= 0 then
		scale = 1
	end
	tip.Position = UDim2.fromOffset((position.X + frame.AbsoluteSize.X / 2) / scale, position.Y / scale - 6)
end

local function showTip(id: string)
	local entry = icons[id]
	local effect = StatusEffects.Effects[id]
	if not entry or not effect then
		return
	end
	hovered = id
	tipName.Text = effect.name
	tipName.TextColor3 = if effect.debuff then P.BadLight else P.GoodLight
	tipText.Text = effect.text
	tipTime.TextColor3 = P.OnWoodDim
	tipTime.Text = "Wears off in " .. entry.time.Text
	placeTip(entry)
	tip.Visible = true
end

local function hideTip(id: string?)
	if id == nil or hovered == id then
		hovered = nil
		tip.Visible = false
	end
end

local function makeIcon(id: string)
	local effect = StatusEffects.Effects[id]
	local frame = Instance.new("Frame")
	frame.Name = id
	frame.LayoutOrder = orderOf(id)
	frame.BackgroundTransparency = 1
	frame.Size = UDim2.fromOffset(L.icon, L.icon + L.timeHeight)

	local tile = Instance.new("ImageLabel")
	tile.Name = "Tile"
	tile.BackgroundTransparency = 1
	tile.Size = UDim2.fromOffset(L.icon, L.icon)
	PixelUI.apply(tile, "slot_dark")
	tile.Parent = frame

	local edge = Instance.new("UIStroke")
	edge.Color = if effect.debuff then DEBUFF_EDGE else BUFF_EDGE
	edge.Thickness = 2
	edge.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	edge.Parent = tile

	local art = Instance.new("ImageLabel")
	art.Name = "Icon"
	art.BackgroundTransparency = 1
	art.AnchorPoint = Vector2.new(0.5, 0.5)
	art.Position = UDim2.fromScale(0.5, 0.5)
	art.Size = UDim2.fromOffset(L.sprite, L.sprite)
	art.ZIndex = 2
	local sprite = ItemSprites.Sprites[effect.sprite]
	if sprite then
		art.Image = Theme.ItemAtlas
		art.ImageRectOffset = sprite.offset
		art.ImageRectSize = sprite.size
		art.ResampleMode = Enum.ResamplerMode.Pixelated
	end
	art.Parent = tile

	local time = Instance.new("TextLabel")
	time.Name = "Time"
	time.BackgroundTransparency = 1
	time.Position = UDim2.fromOffset(0, L.icon)
	time.Size = UDim2.fromOffset(L.icon, L.timeHeight)
	time.FontFace = Theme.Fonts.Number
	time.TextSize = 14
	time.TextColor3 = Color3.new(1, 1, 1)
	time.TextStrokeTransparency = 0.3
	time.TextStrokeColor3 = Color3.new(0, 0, 0)
	time:SetAttribute("KeepFont", true)
	time.Parent = frame

	-- Hover, with the mouse. A touch screen has no hover; a tap shows it.
	tile.MouseEnter:Connect(function() showTip(id) end)
	tile.MouseLeave:Connect(function() hideTip(id) end)
	tile.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.Touch then
			if hovered == id then hideTip(id) else showTip(id) end
		end
	end)

	frame.Parent = row
	return { frame = frame, time = time }
end

local function refresh(id: string)
	local value = player:GetAttribute(StatusEffects.attribute(id))
	local entry = icons[id]
	if type(value) == "number" and value > workspace:GetServerTimeNow() then
		if not entry then
			entry = makeIcon(id)
			icons[id] = entry
		end
		entry.endsAt = value
	elseif entry then
		entry.frame:Destroy()
		icons[id] = nil
		hideTip(id)
	end
end

for id in pairs(StatusEffects.Effects) do
	player:GetAttributeChangedSignal(StatusEffects.attribute(id)):Connect(function()
		refresh(id)
	end)
	refresh(id)
end

-- The countdowns. Text is only written when the shown second changes.
RunService.Heartbeat:Connect(function()
	if next(icons) == nil then
		return
	end
	local now = workspace:GetServerTimeNow()
	for id, entry in pairs(icons) do
		local left = entry.endsAt - now
		if left <= 0 then
			-- The server clears the attribute too; this just doesn't wait for it.
			entry.frame:Destroy()
			icons[id] = nil
			hideTip(id)
		else
			local text = formatTime(left)
			if entry.time.Text ~= text then
				entry.time.Text = text
				if hovered == id then
					tipTime.Text = "Wears off in " .. text
				end
			end
		end
	end
	if hovered and icons[hovered] then
		placeTip(icons[hovered])
	end
end)

-- Clicking elsewhere on a touch screen puts a shown tip away.
UserInputService.InputBegan:Connect(function(input, processed)
	if hovered and input.UserInputType == Enum.UserInputType.Touch and not processed then
		hideTip(nil)
	end
end)

-- ---------------------------------------------------------------------------
-- Above the boss bar while it shows
-- ---------------------------------------------------------------------------

local function place()
	local boss = playerGui:FindFirstChild("BossUI")
	local raised = boss and boss:IsA("ScreenGui") and boss.Enabled
	row.Position = UDim2.new(0.5, 0, 1, -(if raised then L.overBoss else L.bottom))
end

local function watchBoss(gui)
	if gui.Name == "BossUI" and gui:IsA("ScreenGui") then
		gui:GetPropertyChangedSignal("Enabled"):Connect(place)
		place()
	end
end
playerGui.ChildAdded:Connect(watchBoss)
for _, gui in ipairs(playerGui:GetChildren()) do
	watchBoss(gui)
end
place()
