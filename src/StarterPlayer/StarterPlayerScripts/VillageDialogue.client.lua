--[[
	VillageDialogue

	The short talk before a spawn village window opens: the shrine, the
	Starfall Merchant, the notice board and the Shopkeeper each say a line
	(Shared.UI.VillageDialogue) and offer choices; a choice opens its window
	through Shared.UI.VillageWindows, moves to another line, or closes.

	Opens from the village prompts (SpawnHub); closes on a choice, the X, or
	walking away.
]]

local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local UI = Shared:WaitForChild("UI")
local Theme = require(UI:WaitForChild("Theme"))
local PixelUI = require(UI:WaitForChild("PixelUI"))
local Data = require(UI:WaitForChild("VillageDialogue"))
local VillageWindows = require(UI:WaitForChild("VillageWindows"))

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")
local P = Theme.PixelColor

local WALK_AWAY = 20
local CHARS_PER_SECOND = 55

local WIDTH, HEIGHT = 700, 206
local OPTION_W, OPTION_H, OPTION_GAP = 230, 38, 6
local TEXT_X, TEXT_Y = 20, 30

local screen = Instance.new("ScreenGui")
screen.Name = "VillageDialogue"
screen.ResetOnSpawn = false
screen.IgnoreGuiInset = true
screen.DisplayOrder = 19
screen.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
screen.Parent = playerGui

local window = PixelUI.image(screen, "frame_wood")
window.Name = "Window"
window.AnchorPoint = Vector2.new(0.5, 1)
window.Position = UDim2.new(0.5, 0, 1, -28)
window.Size = UDim2.fromOffset(WIDTH, HEIGHT)
window.Visible = false
window.ZIndex = 2

local scale = Instance.new("UIScale")
scale.Parent = window
local function rescale()
	local view = workspace.CurrentCamera.ViewportSize
	scale.Scale = math.clamp(math.min((view.X - 24) / WIDTH, (view.Y * 0.45) / HEIGHT, 1.1), 0.45, 1.1)
end
rescale()
workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(rescale)

local header, headerLabel = PixelUI.header(window, "")
header.AnchorPoint = Vector2.new(0, 0.5)
header.Position = UDim2.fromOffset(18, 0)
header.ZIndex = 4
for _, child in ipairs(header:GetDescendants()) do
	if child:IsA("GuiObject") then
		child.ZIndex = 5
	end
end

local close -- below
local closeButton = PixelUI.closeButton(window, function()
	close()
end)
closeButton.Position = UDim2.new(1, -10, 0, 10)
closeButton.ZIndex = 6

local textPanel = PixelUI.image(window, "inset_parchment")
textPanel.Name = "Speech"
textPanel.Position = UDim2.fromOffset(TEXT_X, TEXT_Y)
textPanel.Size = UDim2.new(1, -(TEXT_X * 2 + OPTION_W + 12), 1, -(TEXT_Y + 20))
textPanel.ZIndex = 3

local speech = Instance.new("TextButton")
speech.Name = "Line"
speech.AutoButtonColor = false
speech.BackgroundTransparency = 1
speech.Position = UDim2.fromOffset(14, 12)
speech.Size = UDim2.new(1, -28, 1, -24)
speech.FontFace = Theme.Fonts.BodyBold
speech.TextSize = 20
speech.TextColor3 = P.Ink
speech.TextWrapped = true
speech.TextXAlignment = Enum.TextXAlignment.Left
speech.TextYAlignment = Enum.TextYAlignment.Top
speech.Text = ""
speech.ZIndex = 4
speech.Parent = textPanel

local optionsFrame = Instance.new("Frame")
optionsFrame.Name = "Options"
optionsFrame.BackgroundTransparency = 1
optionsFrame.AnchorPoint = Vector2.new(1, 0)
optionsFrame.Position = UDim2.new(1, -TEXT_X, 0, TEXT_Y)
optionsFrame.Size = UDim2.new(0, OPTION_W, 1, -(TEXT_Y + 20))
optionsFrame.ZIndex = 3
optionsFrame.Parent = window

-- ---------------------------------------------------------------------------

local current = nil -- { data, host }
local typing = nil -- { text, started }
local optionButtons = {}

local function clearOptions()
	for _, handle in ipairs(optionButtons) do
		handle.button:Destroy()
	end
	table.clear(optionButtons)
end

function close()
	window.Visible = false
	current, typing = nil, nil
	clearOptions()
end

local showNode -- below

local function choose(option)
	local talk = current
	if not talk then
		return
	end
	if option.to then
		showNode(option.to)
		return
	end
	close()
	if option.open then
		VillageWindows.open(option.open, talk.host, option.tab)
	end
end

local function layoutOptions(options)
	clearOptions()
	-- Centred down the column, so two options do not hang at the top.
	local total = #options * OPTION_H + (#options - 1) * OPTION_GAP
	local column = optionsFrame.AbsoluteSize.Y / scale.Scale
	local top = math.max(0, (column - total) / 2)
	for i, option in ipairs(options) do
		local leave = option.open == nil and option.to == nil
		local handle = PixelUI.button(optionsFrame, {
			text = option.text,
			color = if option.open then "green" elseif leave then "tan" else "tan",
			size = UDim2.new(1, 0, 0, OPTION_H),
			textSize = Theme.TextSize.Body,
			onClick = function()
				choose(option)
			end,
		})
		handle.button.Position = UDim2.fromOffset(0, top + (i - 1) * (OPTION_H + OPTION_GAP))
		handle.button.ZIndex = 4
		handle.content.ZIndex = 4
		handle.label.ZIndex = 5
		table.insert(optionButtons, handle)
	end
end

function showNode(id)
	local talk = current
	local node = talk and talk.data.nodes[id]
	if not node then
		close()
		return
	end
	local lines = node.lines
	local line = lines[math.random(1, #lines)]
	speech.Text = line
	speech.MaxVisibleGraphemes = 0
	typing = { text = line, started = os.clock() }
	layoutOptions(node.options)
end

local function open(prompt)
	local data = Data.Prompts[prompt.Name]
	if not data then
		return
	end
	current = { data = data, host = prompt.Parent }
	headerLabel.Text = string.upper(data.speaker)
	window.Visible = true
	showNode(data.start)
end

-- A click on the line finishes it at once.
speech.MouseButton1Click:Connect(function()
	if typing then
		speech.MaxVisibleGraphemes = -1
		typing = nil
	end
end)

ProximityPromptService.PromptTriggered:Connect(function(prompt, triggeringPlayer)
	if triggeringPlayer ~= player or not Data.Prompts[prompt.Name] then
		return
	end
	local hub = workspace:FindFirstChild("StarfallHub")
	if not hub or not prompt:IsDescendantOf(hub) then
		return
	end
	open(prompt)
end)

RunService.Heartbeat:Connect(function()
	if not window.Visible or not current then
		return
	end
	if typing then
		local shown = math.floor((os.clock() - typing.started) * CHARS_PER_SECOND)
		if shown >= utf8.len(typing.text) then
			speech.MaxVisibleGraphemes = -1
			typing = nil
		else
			speech.MaxVisibleGraphemes = shown
		end
	end
	local host = current.host
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if not host or not host.Parent or (root and host:IsA("BasePart") and (root.Position - host.Position).Magnitude > WALK_AWAY) then
		close()
	end
end)

-- An open menu while it shows (no movement lock): see VillageWindows.track.
VillageWindows.track("Dialogue", window)
