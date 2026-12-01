--[[
	ShopkeeperClient

	The village Shopkeeper's window, opened from his dialogue
	(VillageDialogue -> VillageWindows "Shopkeeper", tab "Sell" or "Buy").

	  SELL   everything in the bag and hotbar, worth most first. Pick a row
	         and he names his price for the amount chosen BEFORE anything is
	         sold; the SELL button then sells exactly that.
	  BUY    his few essentials (Shared.Economy.ItemPrices.Stock).

	The server (ShopkeeperService) holds the coins and checks every number;
	this only shows what it last said. Closes on the X or walking away.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local UI = Shared:WaitForChild("UI")
local Theme = require(UI:WaitForChild("Theme"))
local PixelUI = require(UI:WaitForChild("PixelUI"))
local ItemPreview = require(UI:WaitForChild("ItemPreview"))
local ItemThumbnails = require(UI:WaitForChild("ItemThumbnails"))
local Sounds = require(Shared:WaitForChild("Audio"):WaitForChild("Sounds"))
local Remotes = require(Shared:WaitForChild("Net"):WaitForChild("Remotes"))
local VillageWindows = require(UI:WaitForChild("VillageWindows"))
local ItemDefinitions = require(ReplicatedStorage:WaitForChild("ItemDefinitions"))

local Request = Remotes.wait("ShopkeeperRequest")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")
local P = Theme.PixelColor
local COIN = Color3.fromRGB(255, 206, 84)

local WALK_AWAY = 22

local WIDTH, HEIGHT = 540, 520
local LIST_X, LIST_Y = 22, 92
local LIST_W, LIST_H = WIDTH - 44, 262
local ROW_H, ROW_GAP, ICON = 52, 4, 40
local QUOTE_Y = LIST_Y + LIST_H + 10

local screen = Instance.new("ScreenGui")
screen.Name = "Shopkeeper"
screen.ResetOnSpawn = false
screen.IgnoreGuiInset = true
screen.DisplayOrder = 20
screen.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
screen.Parent = playerGui

local window = PixelUI.image(screen, "frame_wood")
window.Name = "Window"
window.AnchorPoint = Vector2.new(0.5, 0.5)
window.Position = UDim2.fromScale(0.5, 0.5)
window.Size = UDim2.fromOffset(WIDTH, HEIGHT)
window.Visible = false
window.ZIndex = 2

local windowScale = Instance.new("UIScale")
windowScale.Parent = window
local function rescale()
	local view = workspace.CurrentCamera.ViewportSize
	windowScale.Scale = math.clamp(math.min((view.X - 24) / WIDTH, (view.Y - 90) / HEIGHT, 1.1), 0.45, 1.1)
end
rescale()
workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(rescale)

local header = PixelUI.header(window, "SHOPKEEPER")
header.Position = UDim2.new(0.5, 0, 0, 0)
header.ZIndex = 4
for _, child in ipairs(header:GetDescendants()) do
	if child:IsA("GuiObject") then
		child.ZIndex = 5
	end
end

local openedAt = nil
local function hide()
	window.Visible = false
	openedAt = nil
end

local closeButton = PixelUI.closeButton(window, hide)
closeButton.Position = UDim2.new(1, -10, 0, 10)
closeButton.ZIndex = 6

local function text(parent, props)
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.FontFace = props.font or Theme.Fonts.BodyBold
	l.TextSize = props.size or Theme.TextSize.Body
	l.TextColor3 = props.color or P.Ink
	l.TextXAlignment = props.align or Enum.TextXAlignment.Left
	l.TextYAlignment = Enum.TextYAlignment.Center
	l.TextWrapped = props.wrap or false
	l.TextTruncate = if props.wrap then Enum.TextTruncate.None else Enum.TextTruncate.AtEnd
	l.Position = props.at or UDim2.new()
	l.Size = props.box or UDim2.fromScale(1, 1)
	l.Text = props.text or ""
	l.ZIndex = props.z or 4
	l.Parent = parent
	return l
end

-- A coin: a gold disc with a darker rim and a stamped centre.
local function coinIcon(parent, size)
	local disc = Instance.new("Frame")
	disc.Size = UDim2.fromOffset(size, size)
	disc.BackgroundColor3 = COIN
	disc.ZIndex = 5
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.5, 0)
	corner.Parent = disc
	local rim = Instance.new("UIStroke")
	rim.Color = Color3.fromRGB(150, 92, 16)
	rim.Thickness = 2
	rim.Parent = disc
	local mark = Instance.new("Frame")
	mark.AnchorPoint = Vector2.new(0.5, 0.5)
	mark.Position = UDim2.fromScale(0.5, 0.5)
	mark.Size = UDim2.fromScale(0.3, 0.3)
	mark.BackgroundColor3 = Color3.fromRGB(196, 132, 18)
	mark.BorderSizePixel = 0
	mark.ZIndex = 6
	mark.Parent = disc
	disc.Parent = parent
	return disc
end

-- Tabs and the purse ----------------------------------------------------------

local TAB_W = 130
local tab = "Sell"
local tabButtons = {}
local refresh -- below
for i, key in ipairs({ "Sell", "Buy" }) do
	local handle = PixelUI.button(window, {
		text = string.upper(key),
		size = UDim2.fromOffset(TAB_W, 40),
		onClick = function()
			if tab ~= key then
				tab = key
				refresh(true)
			end
		end,
	})
	handle.button.Position = UDim2.fromOffset(LIST_X + (i - 1) * (TAB_W + 8), 42)
	handle.button.ZIndex = 4
	tabButtons[key] = handle
end

local purse = Instance.new("Frame")
purse.BackgroundTransparency = 1
purse.AnchorPoint = Vector2.new(1, 0)
purse.Position = UDim2.new(1, -LIST_X, 0, 44)
purse.Size = UDim2.fromOffset(200, 36)
purse.ZIndex = 4
purse.Parent = window
local purseCoin = coinIcon(purse, 24)
purseCoin.AnchorPoint = Vector2.new(1, 0.5)
purseCoin.Position = UDim2.new(1, 0, 0.5, 0)
local coinsText = text(purse, { font = Theme.Fonts.Number, size = Theme.TextSize.Heading, color = COIN,
	align = Enum.TextXAlignment.Right, box = UDim2.new(1, -32, 1, 0), z = 5 })
coinsText.TextStrokeColor3 = P.Outline
coinsText.TextStrokeTransparency = 0

-- The list ---------------------------------------------------------------------

local listPanel = PixelUI.image(window, "inset_parchment")
listPanel.Position = UDim2.fromOffset(LIST_X, LIST_Y)
listPanel.Size = UDim2.fromOffset(LIST_W, LIST_H)
listPanel.ZIndex = 3

local list = Instance.new("ScrollingFrame")
list.BackgroundTransparency = 1
list.BorderSizePixel = 0
list.Position = UDim2.fromOffset(8, 8)
list.Size = UDim2.new(1, -16, 1, -16)
list.CanvasSize = UDim2.new()
list.AutomaticCanvasSize = Enum.AutomaticSize.Y
list.ScrollingDirection = Enum.ScrollingDirection.Y
list.VerticalScrollBarInset = Enum.ScrollBarInset.ScrollBar
list.ZIndex = 4
list.Parent = listPanel
PixelUI.styleScrollBar(list)
local layout = Instance.new("UIListLayout")
layout.Padding = UDim.new(0, ROW_GAP)
layout.SortOrder = Enum.SortOrder.LayoutOrder
layout.Parent = list
local pad = Instance.new("UIPadding")
pad.PaddingRight = UDim.new(0, 6)
pad.Parent = list

local empty = text(listPanel, { font = Theme.Fonts.Body, color = P.InkSoft, align = Enum.TextXAlignment.Center, wrap = true,
	at = UDim2.fromOffset(20, 0), box = UDim2.new(1, -40, 1, 0), z = 5 })

-- The quote: what he says about the chosen row, the amount, the button. -------

local quotePanel = PixelUI.image(window, "inset_parchment")
quotePanel.Position = UDim2.fromOffset(LIST_X, QUOTE_Y)
quotePanel.Size = UDim2.fromOffset(LIST_W, HEIGHT - QUOTE_Y - 22)
quotePanel.ZIndex = 3

local quote = text(quotePanel, { font = Theme.Fonts.BodyBold, size = 18, wrap = true,
	at = UDim2.fromOffset(14, 8), box = UDim2.new(1, -28, 0, 50), z = 5 })
quote.TextYAlignment = Enum.TextYAlignment.Top

local controls = Instance.new("Frame")
controls.BackgroundTransparency = 1
controls.Position = UDim2.new(0, 14, 1, -54)
controls.Size = UDim2.new(1, -28, 0, 44)
controls.ZIndex = 4
controls.Parent = quotePanel

local amount = 1
local selected = nil -- item name
local state = nil
local busy = false
-- His answer to the last sale or purchase, kept until the player picks again.
local notice = nil -- { text, ok }
local act -- below

local function small(label, x, w, onClick)
	local handle = PixelUI.button(controls, { text = label, size = UDim2.fromOffset(w, 40), textSize = Theme.TextSize.Body, onClick = onClick })
	handle.button.Position = UDim2.fromOffset(x, 2)
	handle.button.ZIndex = 5
	return handle
end

local function entryFor(item)
	if not state or not item then
		return nil
	end
	for _, entry in ipairs(if tab == "Sell" then state.sell else state.stock) do
		if entry.item == item then
			return entry
		end
	end
	return nil
end

local function maxAmount(entry)
	if tab == "Sell" then
		return entry.count
	end
	return math.clamp(math.floor((state.coins or 0) / entry.price), 1, 999)
end

local function setAmount(n)
	local entry = entryFor(selected)
	if not entry then
		return
	end
	notice = nil
	amount = math.clamp(n, 1, math.max(1, maxAmount(entry)))
	refresh(false)
end

small("-", 0, 44, function() setAmount(amount - 1) end)
local amountText = text(controls, { font = Theme.Fonts.Number, size = Theme.TextSize.Heading, align = Enum.TextXAlignment.Center,
	at = UDim2.fromOffset(48, 2), box = UDim2.fromOffset(60, 40), z = 5 })
small("+", 112, 44, function() setAmount(amount + 1) end)
small("x10", 162, 60, function() setAmount(amount + 10) end)
local allButton = small("ALL", 228, 64, function()
	local entry = entryFor(selected)
	if entry then
		setAmount(maxAmount(entry))
	end
end)

local actButton = PixelUI.button(controls, {
	text = "SELL",
	color = "green",
	size = UDim2.fromOffset(150, 40),
	onClick = function()
		act()
	end,
})
actButton.button.AnchorPoint = Vector2.new(1, 0)
actButton.button.Position = UDim2.new(1, 0, 0, 2)
actButton.button.ZIndex = 5

local function itemLabel(item)
	local def = ItemDefinitions[item]
	return def and def.displayName or item
end

-- Rows -----------------------------------------------------------------------

local rows = {}

local function rowFor(item)
	local row = rows[item]
	if row then
		return row
	end
	local def = ItemDefinitions[item] or {}
	local frame = PixelUI.image(list, "slot")
	frame.Name = item
	frame.Size = UDim2.new(1, 0, 0, ROW_H)
	frame.ZIndex = 4

	local icon = Instance.new("ImageLabel")
	icon.BackgroundTransparency = 1
	icon.AnchorPoint = Vector2.new(0, 0.5)
	icon.Position = UDim2.new(0, 8, 0.5, 0)
	icon.Size = UDim2.fromOffset(ICON, ICON)
	icon.ZIndex = 5
	icon.Parent = frame
	local wantsImage = type(def.thumbnail) == "string" and def.thumbnail ~= ""
	if wantsImage or not ItemPreview.fillSlot(icon, item) then
		ItemThumbnails.bind(icon, item)
	end

	local name = text(frame, { text = itemLabel(item), font = Theme.Fonts.Heading, size = Theme.TextSize.Body,
		color = Theme.rarityInk(def.rarity), at = UDim2.fromOffset(ICON + 18, 6), box = UDim2.new(1, -(ICON + 150), 0, 22), z = 5 })
	local detail = text(frame, { font = Theme.Fonts.Body, size = 14, color = P.InkSoft,
		at = UDim2.fromOffset(ICON + 18, 27), box = UDim2.new(1, -(ICON + 150), 0, 18), z = 5 })

	local price = text(frame, { font = Theme.Fonts.Number, size = Theme.TextSize.Subheading,
		align = Enum.TextXAlignment.Right, at = UDim2.new(1, -130, 0, 0), box = UDim2.new(0, 96, 1, 0), z = 5 })
	local coin = coinIcon(frame, 18)
	coin.AnchorPoint = Vector2.new(1, 0.5)
	coin.Position = UDim2.new(1, -12, 0.5, 0)

	local mark = PixelUI.image(frame, "slot_highlight")
	mark.Size = UDim2.fromScale(1, 1)
	mark.ImageColor3 = P.Selection
	mark.ZIndex = 6
	mark.Visible = false

	local hit = Instance.new("TextButton")
	hit.Text = ""
	hit.BackgroundTransparency = 1
	hit.Size = UDim2.fromScale(1, 1)
	hit.ZIndex = 7
	hit.Parent = frame
	hit.MouseButton1Click:Connect(function()
		Sounds.play("ui.click")
		notice = nil
		if selected ~= item then
			selected = item
			amount = if tab == "Sell" then (entryFor(item) or { count = 1 }).count else 1
		end
		refresh(false)
	end)
	hit.MouseEnter:Connect(function()
		Sounds.play("ui.hover")
	end)

	row = { frame = frame, icon = icon, detail = detail, price = price, coin = coin, mark = mark, name = name }
	rows[item] = row
	return row
end

local function dropRow(item)
	local row = rows[item]
	if row then
		ItemPreview.releaseSlot(row.icon)
		ItemThumbnails.bind(row.icon, nil)
		row.frame:Destroy()
		rows[item] = nil
	end
end

-- Drawing ----------------------------------------------------------------------

function refresh(tabChanged)
	for key, handle in pairs(tabButtons) do
		handle.setColor(if key == tab then "green" else "tan")
	end
	coinsText.Text = tostring(state and state.coins or 0)

	local entries = if state then (if tab == "Sell" then state.sell else state.stock) else {}
	if tabChanged then
		for item in pairs(rows) do
			dropRow(item)
		end
		selected, amount = nil, 1
		list.CanvasPosition = Vector2.zero
		notice = nil
	end
	local seen = {}
	for order, entry in ipairs(entries) do
		seen[entry.item] = true
		local row = rowFor(entry.item)
		row.frame.LayoutOrder = order
		if tab == "Sell" then
			row.detail.Text = string.format("You have %d", entry.count)
			row.price.Text = if entry.price > 0 then string.format("%d each", entry.price) else "worthless"
			row.price.TextColor3 = if entry.price > 0 then P.Ink else P.InkFaint
			row.coin.Visible = entry.price > 0
		else
			row.detail.Text = "Fresh stock"
			row.price.Text = string.format("%d each", entry.price)
			row.price.TextColor3 = P.Ink
			row.coin.Visible = true
		end
		row.mark.Visible = entry.item == selected
	end
	for item in pairs(rows) do
		if not seen[item] then
			dropRow(item)
		end
	end
	if not state then
		empty.Text = "..."
	elseif #entries == 0 then
		empty.Text = if tab == "Sell" then "\"Your bag's empty, friend. Come back when you've found something.\"" else "\"Sold out!\""
	else
		empty.Text = ""
	end

	local entry = entryFor(selected)
	if not entry then
		selected = nil
	end
	actButton.label.Text = if tab == "Sell" then "SELL" else "BUY"
	controls.Visible = entry ~= nil
	if not entry and not notice then
		quote.Text = if tab == "Sell"
			then "\"Pick something and I'll tell you what I'd pay for it.\""
			else "\"Essentials only. Pick something.\""
		quote.TextColor3 = P.InkSoft
		return
	end
	if not entry then
		quote.Text = "\"" .. notice.text .. "\""
		quote.TextColor3 = if notice.ok then P.Good else P.Bad
		return
	end
	amount = math.clamp(amount, 1, math.max(1, maxAmount(entry)))
	amountText.Text = tostring(amount)
	local total = amount * entry.price
	quote.TextColor3 = P.Ink
	if tab == "Sell" then
		if entry.price <= 0 then
			quote.Text = string.format("\"%s? Not worth a coin to me, friend.\"", itemLabel(entry.item))
			controls.Visible = false
		else
			quote.Text = string.format("\"%d %s? I'll give you %d coin%s for that.\"",
				amount, itemLabel(entry.item), total, if total == 1 then "" else "s")
		end
		actButton.setEnabled(not busy and entry.price > 0)
	else
		local afford = (state.coins or 0) >= total
		quote.Text = if afford
			then string.format("\"%d %s? That'll be %d coin%s.\"", amount, itemLabel(entry.item), total, if total == 1 then "" else "s")
			else string.format("\"%d %s costs %d. You're short, friend.\"", amount, itemLabel(entry.item), total)
		actButton.setEnabled(not busy and afford)
	end
	allButton.label.Text = if tab == "Sell" then "ALL" else "MAX"
	-- His answer to what just happened wins over the quote until the player
	-- picks something else or changes the amount.
	if notice then
		quote.Text = "\"" .. notice.text .. "\""
		quote.TextColor3 = if notice.ok then P.Good else P.Bad
	end
end

local function ask(...)
	local ok, reply = pcall(Request.InvokeServer, Request, ...)
	return if ok then reply else nil
end

function act()
	local entry = entryFor(selected)
	if busy or not entry then
		return
	end
	busy = true
	refresh(false)
	local reply = ask(if tab == "Sell" then "sell" else "buy", entry.item, amount)
	busy = false
	if type(reply) == "table" then
		if reply.state then
			state = reply.state
		end
		Sounds.play(if reply.ok then "ui.notify" else "ui.denied")
		notice = if reply.message then { text = reply.message, ok = reply.ok } else nil
		refresh(false)
	else
		refresh(false)
	end
end

VillageWindows.on("Shopkeeper", function(host, which)
	openedAt = host
	tab = if which == "Buy" then "Buy" else "Sell"
	window.Visible = true
	refresh(true)
	local reply = ask("state")
	if type(reply) == "table" then
		state = reply
		refresh(false)
	end
end)

player:GetAttributeChangedSignal("Coins"):Connect(function()
	if state then
		state.coins = player:GetAttribute("Coins") or state.coins
		if window.Visible then
			refresh(false)
		end
	end
end)

RunService.Heartbeat:Connect(function()
	if not window.Visible or not openedAt then
		return
	end
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if not openedAt.Parent or (root and (root.Position - openedAt.Position).Magnitude > WALK_AWAY) then
		hide()
	end
end)

-- An open menu while it shows (no movement lock): see VillageWindows.track.
VillageWindows.track("Shopkeeper", window)
