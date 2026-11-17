--[[
	InteractClient

	What the player sees and clicks instead of Roblox's grey prompt, for every
	interactable: shop, shrine, notice board, crafting stations, chests, doors,
	lights, aspect scrolls. Looks are data in Shared.UI.InteractStyle; the ring
	is Shared.UI.InteractAura.

	THE PROMPT STAYS, ONLY ITS LOOK GOES

	Each interactable is still a ProximityPrompt, set to Style = Custom. Roblox
	keeps deciding which one is in range and "showing", the E key and gamepad
	X still work, a hold still has to be held, and every server handler still
	hears PromptTriggered (and still checks range itself). This script only
	draws, and turns a click or a tap into InputHoldBegin / InputHoldEnd on the
	prompt that is showing, which Roblox refuses for one out of range.

	  aura    every prompt near the player gets its ground ring (InteractStyle
	          `range`); the one showing glows brighter and sends out a wave
	  header  landmarks (a style with `header`) float an icon, a word and the
	          prompt's ObjectText over themselves
	  label   over the showing one: its ActionText and key; click or tap it,
	          or click the object itself with nothing in hand, to use it

	WHICH PROMPTS

	Prompts tagged "Interact" (SpawnHub, StationService, ScrollService,
	PrivateScroll tag theirs), plus any prompt already in the Workspace when
	this starts (one scan, for prompts authored into a place).
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local UI = Shared:WaitForChild("UI")
local Theme = require(UI:WaitForChild("Theme"))
local PixelUI = require(UI:WaitForChild("PixelUI"))
local MenuState = require(UI:WaitForChild("MenuState"))
local Pointer = require(UI:WaitForChild("Pointer"))
local InteractStyle = require(UI:WaitForChild("InteractStyle"))
local InteractAura = require(UI:WaitForChild("InteractAura"))
local DecorCatalog = require(Shared:WaitForChild("Building"):WaitForChild("DecorCatalog"))

local TAG = "Interact"

-- How often auras are switched on and off by distance.
local CULL_INTERVAL = 0.2
-- A prompt's model is the thing it belongs to if it is about furniture-sized
-- (TargetFeedback outlines the same one); else just the part it hangs on.
local MODEL_MAX_EXTENT = 24
-- At most this many rings round small pieces (stations, chests, lights,
-- doors) at once, the nearest; landmarks are not counted.
local MAX_SMALL_AURAS = 12
-- How far below a floating object the floor is looked for.
local FLOOR_SEARCH = 14
-- Gap between a model's top and its header.
local HEADER_LIFT = 1.2
local HEADER_SIZE = Vector2.new(7, 4.4) -- studs

local INK = Color3.fromRGB(30, 22, 18)
local WHITE = Color3.new(1, 1, 1)

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

local guiFolder = Instance.new("Folder")
guiFolder.Name = "InteractGuis"
guiFolder.Parent = playerGui

-- prompt -> entry { prompt, kind, style, adornee, aura, header, centre,
-- radius, height, connections }
local entries = {}

-- ---------------------------------------------------------------------------
-- What a prompt is
-- ---------------------------------------------------------------------------

local function kindOf(prompt: ProximityPrompt): string
	local kind = prompt:GetAttribute("InteractKind")
	if type(kind) == "string" and InteractStyle.Kinds[kind] then
		return kind
	end
	local decorId = prompt:GetAttribute("DecorId")
	if type(decorId) == "string" then
		local entry = DecorCatalog.get(decorId)
		local decorKind = entry and entry.kind
		if decorKind == "light" or decorKind == "door" then
			return decorKind
		end
		return "decor"
	end
	if prompt:GetAttribute("StorageId") then
		return "chest"
	end
	if prompt:GetAttribute("StationId") then
		return "station"
	end
	if string.find(prompt.ObjectText, "Aspect Scroll", 1, true) then
		return "scroll"
	end
	return "default"
end

local function adorneeFor(prompt: ProximityPrompt): Instance?
	local parent = prompt.Parent
	if parent and parent:IsA("Attachment") then
		parent = parent.Parent
	end
	if not parent or not parent:IsDescendantOf(Workspace) then
		return nil
	end
	local model = if parent:IsA("Model") then parent else parent:FindFirstAncestorOfClass("Model")
	if model and model ~= Workspace and model:GetExtentsSize().Magnitude <= MODEL_MAX_EXTENT then
		return model
	end
	return if parent:IsA("BasePart") then parent else nil
end

-- The floor under the object, the ring's radius and how tall it stands.
local function measure(entry)
	local adornee = entry.adornee
	local cf, size
	if adornee:IsA("Model") then
		cf, size = adornee:GetBoundingBox()
	else
		cf, size = adornee.CFrame, adornee.Size
	end
	-- The oriented box's world-aligned half extents.
	local r, u, l = cf.RightVector * (size.X / 2), cf.UpVector * (size.Y / 2), cf.LookVector * (size.Z / 2)
	local half = Vector3.new(
		math.abs(r.X) + math.abs(u.X) + math.abs(l.X),
		math.abs(r.Y) + math.abs(u.Y) + math.abs(l.Y),
		math.abs(r.Z) + math.abs(u.Z) + math.abs(l.Z)
	)
	local p = cf.Position
	local bottom, top = p.Y - half.Y, p.Y + half.Y

	local fixed = entry.prompt:GetAttribute("InteractRadius")
	local radius = if type(fixed) == "number" then fixed
		else entry.style.radius
			or math.clamp(math.max(half.X, half.Z) + InteractStyle.RadiusPad, InteractStyle.MinRadius, InteractStyle.MaxRadius)

	-- The ring lies on whatever is round the object: a scroll floats, a
	-- lantern sits on a table, the merchant stands a step below the path in
	-- front of his stall. Highest of the centre and four points on the ring,
	-- looked for from a little above the object's foot (so a counter or a
	-- canopy overhead is not the floor).
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { adornee, player.Character, guiFolder, Workspace:FindFirstChild("InteractAuras") }
	params.IgnoreWater = false
	local floor = nil
	local reach = radius * 0.8
	for _, offset in { Vector3.zero, Vector3.new(reach, 0, 0), Vector3.new(-reach, 0, 0), Vector3.new(0, 0, reach), Vector3.new(0, 0, -reach) } do
		local hit = Workspace:Raycast(Vector3.new(p.X, bottom + 1, p.Z) + offset, Vector3.new(0, -FLOOR_SEARCH, 0), params)
		if hit and (floor == nil or hit.Position.Y > floor) then
			floor = hit.Position.Y
		end
	end
	floor = floor or bottom

	entry.centre = Vector3.new(p.X, floor, p.Z)
	entry.radius = radius
	entry.height = top - floor
end

-- ---------------------------------------------------------------------------
-- Text helpers
-- ---------------------------------------------------------------------------

local function stroke(parent: Instance, thickness: number)
	local s = Instance.new("UIStroke")
	s.Color = INK
	s.Thickness = thickness
	s.LineJoinMode = Enum.LineJoinMode.Miter
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
	s.Parent = parent
	return s
end

local function text(parent: Instance, name: string, value: string, color: Color3)
	local t = Instance.new("TextLabel")
	t.Name = name
	t.BackgroundTransparency = 1
	t.FontFace = Theme.Fonts.Heading
	t.TextScaled = true
	t.TextColor3 = color
	t.Text = value
	t.Parent = parent
	return t
end

-- ---------------------------------------------------------------------------
-- Headers (landmarks)
-- ---------------------------------------------------------------------------

-- Header icons bob gently; few of them exist, so one loop does all.
local bobbing = {}

local function buildHeader(entry)
	local spec = entry.style.header
	local gui = Instance.new("BillboardGui")
	gui.Name = "Header"
	gui.Size = UDim2.fromScale(HEADER_SIZE.X, HEADER_SIZE.Y)
	gui.LightInfluence = 0
	gui.AlwaysOnTop = true
	gui.MaxDistance = entry.style.range
	gui.ResetOnSpawn = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Adornee = entry.aura.holder
	local lift = entry.prompt:GetAttribute("InteractHeaderLift")
	lift = if type(lift) == "number" then lift else HEADER_LIFT
	gui.StudsOffsetWorldSpace = Vector3.new(0, entry.height + lift + HEADER_SIZE.Y / 2, 0)

	local iconBox = Instance.new("Frame")
	iconBox.Name = "Icon"
	iconBox.BackgroundTransparency = 1
	iconBox.Size = UDim2.fromScale(1, 0.5)
	iconBox.Parent = gui

	local icon = spec.icon
	if string.sub(icon, 1, 7) == "sprite:" then
		local image = PixelUI.image(iconBox, string.sub(icon, 8))
		image.AnchorPoint = Vector2.new(0.5, 0.5)
		image.Position = UDim2.fromScale(0.5, 0.5)
		image.Size = UDim2.fromScale(1, 1)
		local aspect = Instance.new("UIAspectRatioConstraint")
		aspect.AspectRatio = 1
		aspect.Parent = image
	else
		local glyph = text(iconBox, "Glyph", icon, spec.color)
		glyph.Size = UDim2.fromScale(1, 1)
		stroke(glyph, 3)
	end

	local title = text(gui, "Title", spec.title, spec.color)
	title.Position = UDim2.fromScale(0, 0.5)
	title.Size = UDim2.fromScale(1, 0.28)
	stroke(title, 2.5)

	local name = text(gui, "Name", entry.prompt.ObjectText, Color3.fromRGB(240, 236, 226))
	name.Position = UDim2.fromScale(0, 0.79)
	name.Size = UDim2.fromScale(1, 0.18)
	stroke(name, 1.5)

	gui.Parent = guiFolder
	entry.header = gui
	bobbing[iconBox] = true
end

-- ---------------------------------------------------------------------------
-- The label over the prompt in range
-- ---------------------------------------------------------------------------

local label = Instance.new("BillboardGui")
label.Name = "InteractLabel"
label.Size = UDim2.fromOffset(320, 70)
label.LightInfluence = 0
label.AlwaysOnTop = true
label.Active = true
label.ResetOnSpawn = false
label.Enabled = false
label.ZIndexBehavior = Enum.ZIndexBehavior.Sibling

local labelScale = Instance.new("UIScale")
labelScale.Parent = label

local button = Instance.new("TextButton")
button.Name = "Use"
button.BackgroundTransparency = 1
button.Text = ""
button.AutoButtonColor = false
button.Size = UDim2.fromScale(1, 1)
button.Parent = label

local row = Instance.new("Frame")
row.Name = "Row"
row.BackgroundTransparency = 1
row.Size = UDim2.new(1, 0, 0, 48)
row.Parent = button

local rowLayout = Instance.new("UIListLayout")
rowLayout.FillDirection = Enum.FillDirection.Horizontal
rowLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
rowLayout.VerticalAlignment = Enum.VerticalAlignment.Center
rowLayout.Padding = UDim.new(0, 10)
rowLayout.SortOrder = Enum.SortOrder.LayoutOrder
rowLayout.Parent = row

local chip = Instance.new("Frame")
chip.Name = "Key"
chip.Size = UDim2.fromOffset(34, 34)
chip.BackgroundColor3 = Color3.fromRGB(28, 22, 20)
chip.BackgroundTransparency = 0.15
chip.LayoutOrder = 1
chip.Parent = row
do
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 6)
	corner.Parent = chip
	local edge = Instance.new("UIStroke")
	edge.Color = Color3.fromRGB(240, 232, 214)
	edge.Thickness = 2
	edge.Parent = chip
end
local chipText = text(chip, "Letter", "E", WHITE)
chipText.Size = UDim2.fromScale(1, 1)
chipText.TextScaled = false
chipText.TextSize = 22

local verb = text(row, "Verb", "Interact", WHITE)
verb.TextScaled = false
verb.TextSize = 36
verb.AutomaticSize = Enum.AutomaticSize.X
verb.Size = UDim2.fromOffset(0, 48)
verb.LayoutOrder = 2
stroke(verb, 3)

local holdTrack = Instance.new("Frame")
holdTrack.Name = "Hold"
holdTrack.AnchorPoint = Vector2.new(0.5, 0)
holdTrack.Position = UDim2.new(0.5, 0, 0, 54)
holdTrack.Size = UDim2.fromOffset(160, 7)
holdTrack.BackgroundColor3 = INK
holdTrack.BackgroundTransparency = 0.3
holdTrack.Visible = false
holdTrack.Parent = button
local holdFill = Instance.new("Frame")
holdFill.Name = "Fill"
holdFill.BackgroundColor3 = WHITE
holdFill.BorderSizePixel = 0
holdFill.Size = UDim2.fromScale(0, 1)
holdFill.Parent = holdTrack

label.Parent = guiFolder

local shown: ProximityPrompt? = nil
local holding: ProximityPrompt? = nil
local holdingByMouse = false

local function keyText(prompt: ProximityPrompt): string?
	local last = UserInputService:GetLastInputType()
	if last == Enum.UserInputType.Touch then
		return nil
	end
	if string.sub(last.Name, 1, 7) == "Gamepad" then
		return (string.gsub(prompt.GamepadKeyCode.Name, "^Button", ""))
	end
	local key = prompt.KeyboardKeyCode
	return if key == Enum.KeyCode.Unknown then nil else key.Name
end

local function refreshLabel()
	local entry = shown and entries[shown]
	if not entry or not entry.aura or MenuState.isAnyOpen() then
		label.Enabled = false
		return
	end
	local prompt = entry.prompt
	verb.Text = if prompt.ActionText ~= "" then prompt.ActionText else "Interact"
	verb.TextColor3 = entry.style.color:Lerp(WHITE, 0.6)
	local key = keyText(prompt)
	chip.Visible = key ~= nil
	chipText.Text = key or ""
	label.Adornee = entry.aura.holder
	label.StudsOffsetWorldSpace = Vector3.new(0, math.clamp(entry.height * 0.55, 2.2, 6), 0)
	label.Enabled = true
end

local function pop()
	labelScale.Scale = 0.75
	TweenService:Create(labelScale, TweenInfo.new(0.18, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
end

local function beginHold(prompt: ProximityPrompt)
	if holding then
		return
	end
	holding = prompt
	prompt:InputHoldBegin()
end

local function endHold()
	local prompt = holding
	holding = nil
	holdingByMouse = false
	if prompt then
		prompt:InputHoldEnd()
	end
end

-- A tap has no release worth waiting for: hold it for as long as the prompt
-- asks, then let go.
local function tapUse(prompt: ProximityPrompt)
	beginHold(prompt)
	task.delay(prompt.HoldDuration + 0.05, function()
		if holding == prompt then
			endHold()
		end
	end)
end

button.InputBegan:Connect(function(input)
	local t = input.UserInputType
	if shown and (t == Enum.UserInputType.MouseButton1 or t == Enum.UserInputType.Touch) then
		beginHold(shown)
	end
end)
button.InputEnded:Connect(function(input)
	local t = input.UserInputType
	if t == Enum.UserInputType.MouseButton1 or t == Enum.UserInputType.Touch then
		endHold()
	end
end)
button.MouseLeave:Connect(function()
	if holding and not holdingByMouse then
		endHold()
	end
end)

-- Is the pointer on the showing prompt's object? Things in hand (a pickaxe,
-- a sword) keep their own click.
local clickParams = RaycastParams.new()
clickParams.FilterType = Enum.RaycastFilterType.Exclude
local function pointsAtShown(ray: Ray): boolean
	local entry = shown and entries[shown]
	if not entry then
		return false
	end
	local character = player.Character
	if character and character:FindFirstChildOfClass("Tool") then
		return false
	end
	clickParams.FilterDescendantsInstances = { character, guiFolder, Workspace:FindFirstChild("InteractAuras") }
	local hit = Workspace:Raycast(ray.Origin, ray.Direction * 300, clickParams)
	return hit ~= nil and (hit.Instance == entry.adornee or hit.Instance:IsDescendantOf(entry.adornee))
end

UserInputService.InputBegan:Connect(function(input, processed)
	if processed or MenuState.isAnyOpen() or not shown then
		return
	end
	if input.UserInputType == Enum.UserInputType.MouseButton1 and pointsAtShown(Pointer.ray()) then
		beginHold(shown)
		holdingByMouse = true
	end
end)
UserInputService.InputEnded:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1 and holdingByMouse then
		endHold()
	end
end)

Pointer.onTap(function(screenPoint: Vector2)
	if not shown or MenuState.isAnyOpen() then
		return
	end
	local camera = Workspace.CurrentCamera
	if camera and pointsAtShown(camera:ScreenPointToRay(screenPoint.X, screenPoint.Y)) then
		tapUse(shown)
	end
end)

UserInputService.LastInputTypeChanged:Connect(function()
	if label.Enabled then
		refreshLabel()
	end
end)

-- Hold progress, for prompts that need one (aspect scrolls).
local holdTween: Tween? = nil
ProximityPromptService.PromptButtonHoldBegan:Connect(function(prompt)
	if prompt ~= shown or prompt.HoldDuration <= 0 then
		return
	end
	holdTrack.Visible = true
	holdFill.Size = UDim2.fromScale(0, 1)
	holdTween = TweenService:Create(holdFill, TweenInfo.new(prompt.HoldDuration, Enum.EasingStyle.Linear), { Size = UDim2.fromScale(1, 1) })
	holdTween:Play()
end)
ProximityPromptService.PromptButtonHoldEnded:Connect(function()
	if holdTween then
		holdTween:Cancel()
		holdTween = nil
	end
	holdTrack.Visible = false
end)

ProximityPromptService.PromptTriggered:Connect(function(prompt, by)
	local entry = entries[prompt]
	if by ~= player or not entry then
		return
	end
	if entry.aura then
		entry.aura.wave:Emit(1)
	end
	if prompt == shown then
		pop()
		-- The verb may have changed (Light <-> Douse, Open <-> Close).
		task.delay(0.1, refreshLabel)
	end
end)

-- ---------------------------------------------------------------------------
-- Registry
-- ---------------------------------------------------------------------------

local function ensureVisuals(entry)
	if entry.aura or not entry.adornee or not entry.adornee.Parent then
		return
	end
	measure(entry)
	entry.aura = InteractAura.new(entry.style, entry.centre, entry.radius)
	if entry.style.header then
		buildHeader(entry)
	end
end

local function remove(prompt: ProximityPrompt)
	local entry = entries[prompt]
	if not entry then
		return
	end
	entries[prompt] = nil
	for _, c in entry.connections do
		c:Disconnect()
	end
	if entry.aura then
		entry.aura:destroy()
	end
	if entry.header then
		for icon in pairs(bobbing) do
			if icon:IsDescendantOf(entry.header) then
				bobbing[icon] = nil
			end
		end
		entry.header:Destroy()
	end
	if shown == prompt then
		shown = nil
		refreshLabel()
	end
	if holding == prompt then
		endHold()
	end
end

local function add(prompt: Instance)
	if not prompt:IsA("ProximityPrompt") or entries[prompt] or not prompt:IsDescendantOf(Workspace) then
		return
	end
	-- Ours to draw: Roblox's own prompt never appears.
	prompt.Style = Enum.ProximityPromptStyle.Custom

	local kind = kindOf(prompt)
	local entry = {
		prompt = prompt,
		kind = kind,
		style = InteractStyle.get(kind),
		adornee = adorneeFor(prompt),
		connections = {},
	}
	entries[prompt] = entry

	table.insert(entry.connections, prompt.AncestryChanged:Connect(function()
		if not prompt:IsDescendantOf(Workspace) then
			remove(prompt)
		end
	end))
	table.insert(entry.connections, prompt:GetPropertyChangedSignal("ActionText"):Connect(function()
		if shown == prompt then
			refreshLabel()
		end
	end))
end

ProximityPromptService.PromptShown:Connect(function(prompt)
	if not entries[prompt] then
		add(prompt)
	end
	local entry = entries[prompt]
	if not entry then
		return
	end
	ensureVisuals(entry)
	if shown and shown ~= prompt and entries[shown] and entries[shown].aura then
		entries[shown].aura:setFocused(false)
	end
	shown = prompt
	if entry.aura then
		entry.aura:setActive(true)
		entry.aura:setFocused(true)
	end
	refreshLabel()
	pop()
end)

ProximityPromptService.PromptHidden:Connect(function(prompt)
	local entry = entries[prompt]
	if entry and entry.aura then
		entry.aura:setFocused(false)
	end
	if prompt == shown then
		shown = nil
		if holding == prompt then
			endHold()
		end
		refreshLabel()
	end
end)

MenuState.Changed:Connect(function()
	if MenuState.isAnyOpen() then
		endHold()
	end
	refreshLabel()
end)

-- Distance culling: rings near the player only.
local nearSmall = {}
local function byDistance(a, b)
	return a.distance < b.distance
end
local accumulator = 0
RunService.Heartbeat:Connect(function(dt)
	accumulator += dt
	if accumulator < CULL_INTERVAL then
		return
	end
	accumulator = 0

	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local camera = Workspace.CurrentCamera
	local from = if root then root.Position elseif camera then camera.Focus.Position else nil
	if not from then
		return
	end

	table.clear(nearSmall)
	for prompt, entry in pairs(entries) do
		local anchor = entry.centre
		if not anchor and entry.adornee then
			anchor = if entry.adornee:IsA("Model") then entry.adornee:GetPivot().Position else entry.adornee.Position
		end
		local distance = if anchor then (anchor - from).Magnitude else math.huge
		local near = prompt.Enabled and distance <= entry.style.range
		entry.distance = distance
		local queued = false
		if near then
			ensureVisuals(entry)
			if not entry.style.header and prompt ~= shown then
				-- Decided below, nearest first.
				table.insert(nearSmall, entry)
				queued = true
			end
		end
		if entry.aura and not queued then
			entry.aura:setActive(near or prompt == shown)
		end
		if entry.header then
			entry.header.Enabled = near
		end
	end

	-- A row of lanterns along a path would be a row of overlapping rings:
	-- only the nearest few small pieces show theirs.
	if #nearSmall > MAX_SMALL_AURAS then
		table.sort(nearSmall, byDistance)
	end
	for i, entry in ipairs(nearSmall) do
		if entry.aura then
			entry.aura:setActive(i <= MAX_SMALL_AURAS)
		end
	end
end)

-- Header icons bob.
RunService.RenderStepped:Connect(function()
	if next(bobbing) == nil then
		return
	end
	local y = math.sin(os.clock() * 2.2) * 0.04
	for icon in pairs(bobbing) do
		icon.Position = UDim2.fromScale(0, y)
	end
end)

CollectionService:GetInstanceAddedSignal(TAG):Connect(add)
CollectionService:GetInstanceRemovedSignal(TAG):Connect(function(prompt)
	if prompt:IsA("ProximityPrompt") and not prompt:IsDescendantOf(Workspace) then
		remove(prompt)
	end
end)
for _, prompt in CollectionService:GetTagged(TAG) do
	add(prompt)
end
-- Prompts authored into the place itself, untagged.
for _, d in Workspace:GetDescendants() do
	if d:IsA("ProximityPrompt") then
		add(d)
	end
end
