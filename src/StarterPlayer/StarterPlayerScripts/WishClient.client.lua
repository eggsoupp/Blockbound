--[[
	WishClient

	The Starfall banner window - Wish Stars, the odds, one Make a Wish button
	(pressed with no star, it offers one for coins), and the Robux buttons when
	products are set. Also the merchant's wares window (VillageWindows
	"WishShop"): Wish Stars for coins only, no wishing there. It has no top-bar
	button: it opens at the Starfall Shrine in the spawn village, from the
	shrine's "Make a Wish" prompt (StarfallWish, built by SpawnHub), and
	closes when the player walks away. The merchant beside it sells the
	permanent aspects (ShopClient).

	A wish asks WishService (the server rolls and grants), then
	Shared.Wish.WishCinematic plays what came back. The window is still there
	afterwards, like returning to a banner screen.

	Restored from before the Aspect Shop replaced it (commit c222fdb), with
	the top-bar button taken out.
]]

local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local UI = Shared:WaitForChild("UI")
local Theme = require(UI:WaitForChild("Theme"))
local PixelUI = require(UI:WaitForChild("PixelUI"))
local Confirm = require(UI:WaitForChild("Confirm"))
local Remotes = require(Shared:WaitForChild("Net"):WaitForChild("Remotes"))
local WishConfig = require(Shared:WaitForChild("Wish"):WaitForChild("WishConfig"))
local Cinematic = require(Shared.Wish:WaitForChild("WishCinematic"))

local PullRemote = Remotes.wait("WishPull")
local StateRemote = Remotes.wait("WishState")
local BuyRemote = Remotes.wait("WishBuy")
local CoinBuyRemote = Remotes.wait("WishCoinBuy")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")
local P = Theme.PixelColor

local state = nil

-- How far from the shrine's prompt the window stays open.
local WALK_AWAY = 22

local screen = Instance.new("ScreenGui")
screen.Name = "WishBanner"
screen.ResetOnSpawn = false
screen.IgnoreGuiInset = true
screen.DisplayOrder = 20
screen.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
screen.Parent = playerGui


-- ---------------------------------------------------------------------------
-- The window
-- ---------------------------------------------------------------------------

local WIDTH, HEIGHT = 640, 268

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
	windowScale.Scale = math.clamp(math.min((view.X - 24) / WIDTH, (view.Y - 90) / HEIGHT, 1.15), 0.45, 1.15)
end
rescale()
workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(rescale)

local header = PixelUI.header(window, string.upper(WishConfig.BannerName))
header.Position = UDim2.new(0.5, 0, 0, 0)
header.ZIndex = 4
for _, child in ipairs(header:GetDescendants()) do
	if child:IsA("GuiObject") then
		child.ZIndex = 5
	end
end

local close = PixelUI.closeButton(window, function()
	window.Visible = false
end)
close.Position = UDim2.new(1, -10, 0, 10)
close.ZIndex = 6

local function text(parent, props)
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.FontFace = props.font or Theme.Fonts.BodyBold
	l.TextSize = props.size or Theme.TextSize.Body
	l.TextColor3 = props.color or P.Ink
	l.TextXAlignment = props.align or Enum.TextXAlignment.Left
	l.TextYAlignment = Enum.TextYAlignment.Center
	l.TextWrapped = props.wrap or false
	l.RichText = props.rich or false
	l.Position = props.at
	l.Size = props.box
	l.Text = props.text or ""
	l.ZIndex = 4
	l.Parent = parent
	return l
end

-- Left: the odds, on parchment.
local odds = PixelUI.image(window, "inset_parchment")
odds.Name = "Odds"
odds.Position = UDim2.fromOffset(26, 44)
odds.Size = UDim2.fromOffset(250, 200)
odds.ZIndex = 3

text(odds, { text = "THE ODDS", font = Theme.Fonts.Heading, size = Theme.TextSize.Subheading, color = P.Heading,
	at = UDim2.fromOffset(16, 10), box = UDim2.new(1, -32, 0, 24) })

local rows = {}
for _, tier in ipairs(WishConfig.Tiers) do
	table.insert(rows, { tier, WishConfig.rate(tier) })
end
for i, row in ipairs(rows) do
	local y = 38 + (i - 1) * 28
	local stars = WishConfig.Stars[row[1]]
	for s = 1, stars do
		local star = PixelUI.image(odds, "icon_star")
		star.Position = UDim2.fromOffset(16 + (s - 1) * 13, y + 6)
		star.Size = UDim2.fromOffset(12, 12)
		star.ImageColor3 = Theme.rarityColor(row[1])
		star.ZIndex = 4
	end
	text(odds, { text = row[1], size = Theme.TextSize.Small, color = Theme.rarityInk(row[1]), at = UDim2.fromOffset(84, y), box = UDim2.fromOffset(96, 24) })
	text(odds, { text = string.format("%.1f%%", row[2] * 100), size = Theme.TextSize.Small, align = Enum.TextXAlignment.Right,
		at = UDim2.fromOffset(170, y), box = UDim2.fromOffset(64, 24) })
end

-- Right: the stars, the pity, the buttons.
local right = Instance.new("Frame")
right.Name = "Wish"
right.BackgroundTransparency = 1
right.Position = UDim2.fromOffset(292, 44)
right.Size = UDim2.fromOffset(322, 200)
right.ZIndex = 3
right.Parent = window

local purse = PixelUI.image(right, "inset_wood")
purse.Position = UDim2.fromOffset(0, 0)
purse.Size = UDim2.new(1, 0, 0, 58)
purse.ZIndex = 3
local purseStar = PixelUI.image(purse, "icon_star")
purseStar.AnchorPoint = Vector2.new(0, 0.5)
purseStar.Position = UDim2.new(0, 16, 0.5, 0)
purseStar.Size = UDim2.fromOffset(30, 30)
purseStar.ImageColor3 = Color3.fromRGB(255, 214, 72)
purseStar.ZIndex = 4
local starsText = text(purse, { text = "-", font = Theme.Fonts.Number, size = 30, color = P.OnWood,
	at = UDim2.fromOffset(56, 0), box = UDim2.new(1, -70, 1, 0) })
starsText.TextStrokeColor3 = P.Outline
starsText.TextStrokeTransparency = 0
-- Shrinks for big counts rather than running off the panel.
starsText.TextScaled = true
local starsFit = Instance.new("UITextSizeConstraint")
starsFit.MaxTextSize = 30
starsFit.Parent = starsText

-- No pity and no batches: one line on what a wish is, then one big button.
local BAR_Y = 70
local note = text(right, { text = "Each wish grants one aspect.", font = Theme.Fonts.Body, size = Theme.TextSize.Small,
	color = P.OnWood, align = Enum.TextXAlignment.Center, at = UDim2.fromOffset(0, BAR_Y), box = UDim2.new(1, 0, 0, 22) })
note.TextStrokeColor3 = P.Outline
note.TextStrokeTransparency = 0.4

local status = text(right, { text = "", color = P.BadLight, size = Theme.TextSize.Small, align = Enum.TextXAlignment.Center,
	at = UDim2.fromOffset(0, BAR_Y + 24), box = UDim2.new(1, 0, 0, 20) })

local busy = false
local wishButtons = {}
local refresh -- below: redraws everything from `state`
local offerStar -- below: out of stars, buy one from here

local function doWish(count)
	if busy or Cinematic.isPlaying() then
		return
	end
	-- No Wish Star to spend: offer one for coins instead of refusing.
	if state and state.stars < count * WishConfig.Cost then
		offerStar()
		return
	end
	busy = true
	status.Text = ""
	for _, handle in pairs(wishButtons) do
		handle.setEnabled(false)
	end
	local ok, reply = pcall(PullRemote.InvokeServer, PullRemote, count)
	if ok and type(reply) == "table" and reply.ok then
		if reply.state then
			state = reply.state
		end
		Cinematic.play(reply.results)
		StateRemote:FireServer("done")
	else
		status.Text = if ok and type(reply) == "table" and reply.message then reply.message else "The banner is unavailable."
	end
	busy = false
	refresh()
end

for _, count in ipairs(WishConfig.Batches) do
	local handle = PixelUI.button(right, {
		text = "Make a Wish",
		color = "green",
		size = UDim2.new(1, 0, 0, 72),
		onClick = function()
			doWish(count)
		end,
	})
	handle.button.Position = UDim2.fromOffset(0, BAR_Y + 50)
	handle.button.ZIndex = 4
	handle.label.TextSize = Theme.TextSize.Heading
	handle.label.Size = UDim2.new(1, 0, 0.62, 0)
	local cost = text(handle.content, {
		text = string.format("%d %s", count * WishConfig.Cost, if count * WishConfig.Cost == 1 then "Wish Star" else WishConfig.CurrencyName),
		font = Theme.Fonts.Body, size = Theme.TextSize.Small, align = Enum.TextXAlignment.Center,
		at = UDim2.new(0, 0, 0.55, 0), box = UDim2.new(1, 0, 0.4, 0),
	})
	handle.onPaint(function(set)
		cost.TextColor3 = set.text
	end)
	wishButtons[count] = handle
end

-- ---------------------------------------------------------------------------
-- The merchant's wares: Wish Stars for coins, and nothing else. The
-- merchant's "Buy wishes" opens this, never the banner: wishes are made at
-- the shrine. Each star costs more than the last, up to a cap
-- (WishConfig.CoinPrice); the server says the current prices in the state.
-- ---------------------------------------------------------------------------

local WARES_W, WARES_H = 380, 236

local wares = PixelUI.image(screen, "frame_wood")
wares.Name = "Wares"
wares.AnchorPoint = Vector2.new(0.5, 0.5)
wares.Position = UDim2.fromScale(0.5, 0.5)
wares.Size = UDim2.fromOffset(WARES_W, WARES_H)
wares.Visible = false
wares.ZIndex = 2
local waresScale = Instance.new("UIScale")
waresScale.Parent = wares
local function rescaleWares()
	local view = workspace.CurrentCamera.ViewportSize
	waresScale.Scale = math.clamp(math.min((view.X - 24) / WARES_W, (view.Y - 90) / WARES_H, 1.15), 0.45, 1.15)
end
rescaleWares()
workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(rescaleWares)

local waresHeader = PixelUI.header(wares, "WISH STARS")
waresHeader.Position = UDim2.new(0.5, 0, 0, 0)
waresHeader.ZIndex = 4
for _, child in ipairs(waresHeader:GetDescendants()) do
	if child:IsA("GuiObject") then
		child.ZIndex = 5
	end
end
local waresClose = PixelUI.closeButton(wares, function()
	wares.Visible = false
end)
waresClose.Position = UDim2.new(1, -10, 0, 10)
waresClose.ZIndex = 6

local waresPurse = PixelUI.image(wares, "inset_wood")
waresPurse.Position = UDim2.fromOffset(24, 46)
waresPurse.Size = UDim2.new(1, -48, 0, 48)
waresPurse.ZIndex = 3
local waresStars = text(waresPurse, { text = "", font = Theme.Fonts.Number, size = 22, color = P.OnWood,
	align = Enum.TextXAlignment.Center, at = UDim2.fromOffset(12, 5), box = UDim2.new(1, -24, 1, -10) })
waresStars.TextStrokeColor3 = P.Outline
waresStars.TextStrokeTransparency = 0
-- Shrinks for big counts rather than running off the panel.
waresStars.TextScaled = true
local waresFit = Instance.new("UITextSizeConstraint")
waresFit.MaxTextSize = 22
waresFit.Parent = waresStars

local waresNote = text(wares, { text = "Wishes are made at the Starfall Shrine.", font = Theme.Fonts.Body,
	size = Theme.TextSize.Small, color = P.OnWood, align = Enum.TextXAlignment.Center,
	at = UDim2.fromOffset(24, 100), box = UDim2.new(1, -48, 0, 20) })
waresNote.TextStrokeColor3 = P.Outline
waresNote.TextStrokeTransparency = 0.4
local waresStatus = text(wares, { text = "", color = P.BadLight, size = Theme.TextSize.Small, align = Enum.TextXAlignment.Center,
	at = UDim2.fromOffset(24, WARES_H - 40), box = UDim2.new(1, -48, 0, 20) })

local coinButtons = {}
local function coinWord(n)
	return if n == 1 then "coin" else "coins"
end
local function formatCoins(n)
	local out = tostring(math.floor(n)):reverse():gsub("(%d%d%d)", "%1,"):reverse()
	return if string.sub(out, 1, 1) == "," then string.sub(out, 2) else out
end

-- Buys `count` stars; true when bought. Shared by the wares and the shrine's
-- offer when a player has none.
local function buyStars(count, onStatus)
	if busy then
		return false
	end
	busy = true
	onStatus("")
	refresh()
	local ok, reply = pcall(CoinBuyRemote.InvokeServer, CoinBuyRemote, count)
	busy = false
	local bought = false
	if ok and type(reply) == "table" then
		if reply.state then
			state = reply.state
		end
		bought = reply.ok == true
		if not bought and reply.message then
			onStatus(reply.message)
		end
	else
		onStatus("The merchant is busy. Please try again.")
	end
	refresh()
	return bought
end

for i, count in ipairs({ 1, 10 }) do
	local handle = PixelUI.button(wares, {
		text = "",
		color = "green",
		size = UDim2.fromOffset((WARES_W - 60) / 2, 60),
		onClick = function()
			buyStars(count, function(message)
				waresStatus.Text = message
			end)
		end,
	})
	handle.button.Position = UDim2.fromOffset(24 + (i - 1) * ((WARES_W - 60) / 2 + 12), 128)
	handle.button.ZIndex = 4
	handle.label.TextSize = Theme.TextSize.Subheading
	handle.label.Size = UDim2.new(1, 0, 0.6, 0)
	local cost = text(handle.content, {
		text = "", font = Theme.Fonts.Body, size = Theme.TextSize.Small, align = Enum.TextXAlignment.Center,
		at = UDim2.new(0, 0, 0.52, 0), box = UDim2.new(1, 0, 0.42, 0),
	})
	handle.onPaint(function(set)
		cost.TextColor3 = set.text
	end)
	coinButtons[count] = { handle = handle, cost = cost }
end

-- At the shrine with no Wish Star: offer one for coins, then wish with it.
function offerStar()
	local price = state and state.coinPrice
	local coins = player:GetAttribute("Coins") or 0
	if not price then
		return
	end
	if coins < price then
		status.Text = string.format("No Wish Stars. One costs %s coins at the Starfall Merchant.", formatCoins(price))
		return
	end
	Confirm.ask({
		title = "Buy a Wish Star?",
		-- Two lines at most: the dialog does not grow to fit.
		body = string.format("You have none. One costs %s %s; you have %s.", formatCoins(price), coinWord(price), formatCoins(coins)),
		accept = "Buy & Wish",
	}, function(accepted)
		if accepted and buyStars(1, function(message)
			status.Text = message
		end) then
			doWish(1)
		end
	end)
end

-- The Robux buttons, one per product the server says is on sale.
local shop = Instance.new("Frame")
shop.BackgroundTransparency = 1
shop.Position = UDim2.fromOffset(0, BAR_Y + 132)
shop.Size = UDim2.new(1, 0, 0, 36)
shop.ZIndex = 4
shop.Parent = right

local shopFor = nil
local function buildShop(products)
	local key = ""
	for _, product in ipairs(products) do
		key ..= product.id .. ","
	end
	if key == shopFor then
		return
	end
	shopFor = key
	shop:ClearAllChildren()
	-- Room for the Robux row only when there is one.
	local extra = if #products > 0 then 46 else 0
	window.Size = UDim2.fromOffset(WIDTH, HEIGHT + extra)
	odds.Size = UDim2.fromOffset(250, 200 + extra)
	for i, product in ipairs(products) do
		local handle = PixelUI.button(shop, {
			text = string.format("Buy %s", product.label),
			color = "tan",
			size = UDim2.new(1 / #products, -6, 1, 0),
			onClick = function()
				BuyRemote:FireServer(product.id)
			end,
		})
		handle.button.Position = UDim2.new((i - 1) / #products, (i - 1) * 6 / #products, 0, 0)
		handle.button.ZIndex = 4
		local star = PixelUI.image(handle.content, "icon_star")
		star.AnchorPoint = Vector2.new(0, 0.5)
		star.Position = UDim2.new(0.5, 26, 0.5, 0)
		star.Size = UDim2.fromOffset(16, 16)
		star.ImageColor3 = Color3.fromRGB(255, 214, 72)
		star.ZIndex = 5
	end
end

function refresh()
	local stars = state and state.stars or 0
	starsText.Text = string.format("%d %s", stars, if stars == 1 then "Wish Star" else WishConfig.CurrencyName)
	if state then
		buildShop(state.products or {})
	end
	-- Enabled with no stars too: pressing it then offers one for coins.
	for _, handle in pairs(wishButtons) do
		handle.setEnabled(not busy and state ~= nil)
	end
	local coins = player:GetAttribute("Coins") or 0
	waresStars.Text = string.format("%d %s  ·  %s %s", stars, if stars == 1 then "Wish Star" else WishConfig.CurrencyName,
		formatCoins(coins), coinWord(coins))
	for count, entry in pairs(coinButtons) do
		local price = state and (if count == 1 then state.coinPrice else state.coinPrice10)
		entry.cost.Text = if price then string.format("%s %s", formatCoins(price), coinWord(price)) else "..."
		entry.handle.label.Text = string.format("Buy %d", count)
		entry.handle.setEnabled(not busy and price ~= nil and coins >= price)
	end
end
player:GetAttributeChangedSignal("Coins"):Connect(function()
	refresh()
end)

refresh()

StateRemote.OnClientEvent:Connect(function(newState)
	state = newState
	refresh()
end)
StateRemote:FireServer()

-- ---------------------------------------------------------------------------
-- Opening at the shrine
-- ---------------------------------------------------------------------------

local openedAt = nil -- the prompt's part while the window is open from it

local VillageWindows = require(UI:WaitForChild("VillageWindows"))

-- The banner, opened from the shrine's dialogue
-- (StarterPlayerScripts.VillageDialogue); `host` is the prompt's part.
VillageWindows.on("Wish", function(host)
	openedAt = host
	window.Visible = true
	status.Text = ""
	Cinematic.preload()
	StateRemote:FireServer()
end)

RunService.Heartbeat:Connect(function()
	if not window.Visible or not openedAt then
		return
	end
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if not openedAt.Parent or (root and (root.Position - openedAt.Position).Magnitude > WALK_AWAY) then
		window.Visible = false
		openedAt = nil
	end
end)

-- The merchant's wares, opened from his dialogue ("Buy wishes"); closes when
-- the player walks away from him.
local waresAt = nil
VillageWindows.on("WishShop", function(host)
	waresAt = host
	waresStatus.Text = ""
	wares.Visible = true
	StateRemote:FireServer()
end)
RunService.Heartbeat:Connect(function()
	if not wares.Visible or not waresAt then
		return
	end
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if not waresAt.Parent or (root and (root.Position - waresAt.Position).Magnitude > WALK_AWAY) then
		wares.Visible = false
		waresAt = nil
	end
end)

-- Open menus while they show (no movement lock): see VillageWindows.track.
VillageWindows.track("Wish", window)
VillageWindows.track("WishShop", wares)
