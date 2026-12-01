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

	  ring    landmarks (a kind with `ring`): the ground ring, drawn while the
	          player is within the kind's `range`; brighter and rippling while
	          the prompt is showing
	  header  landmarks (`header`): icon, word and the prompt's ObjectText
	  label   "Interact", over the prompt that is showing and only then; click
	          or tap it, or click the object itself with nothing in hand
	          (or, inside a landmark's ring, click or tap anywhere)

	Campfires, lanterns, doors, stations, chests and scrolls have no ring and
	no header: just the label when you are close enough to use them.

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
local MenuState = require(UI:WaitForChild("MenuState"))
local Pointer = require(UI:WaitForChild("Pointer"))
local InteractStyle = require(UI:WaitForChild("InteractStyle"))
local InteractAura = require(UI:WaitForChild("InteractAura"))
local DecorCatalog = require(Shared:WaitForChild("Building"):WaitForChild("DecorCatalog"))

local TAG = "Interact"
local FONTS = InteractStyle.Fonts

-- How often rings and headers are switched on and off by distance.
local CULL_INTERVAL = 0.2
-- A prompt's model is the thing it belongs to if it is about furniture-sized
-- (TargetFeedback outlines the same one); else just the part it hangs on.
local MODEL_MAX_EXTENT = 24
-- How far below a floating object the floor is looked for.
local FLOOR_SEARCH = 14
-- Gap between a model's top and its header.
local HEADER_LIFT = 1.2
local HEADER_SIZE = Vector2.new(7, 4.2) -- studs
-- The "Interact" label, in studs (it shrinks with distance like the
-- reference's), and the share of it the word takes.
local LABEL_SIZE = Vector2.new(6, 1.7)
local LABEL_TEXT = 0.8

local OUTLINE = Color3.fromRGB(28, 28, 32)
local WHITE = Color3.new(1, 1, 1)

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

local guiFolder = Instance.new("Folder")
guiFolder.Name = "InteractGuis"
guiFolder.Parent = playerGui

-- Invisible parts the label and headers hang on, one per interactable that
-- has been seen up close.
local anchorFolder = Instance.new("Folder")
anchorFolder.Name = "InteractAnchors"
anchorFolder.Parent = Workspace

-- prompt -> entry { prompt, kind, style, adornee, anchor, aura, header,
-- centre, radius, height, connections }
local entries = {}
-- Rings switched on, for the per-frame sheen.
local liveAuras = {}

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
		else math.clamp(math.max(half.X, half.Z) + InteractStyle.RadiusPad, InteractStyle.MinRadius, InteractStyle.MaxRadius)

	-- Where the ring goes: round the object, or where its creator says (the
	-- merchant's is in front of his counter, not behind it).
	local ringAt = entry.prompt:GetAttribute("InteractRingAt")
	if typeof(ringAt) ~= "Vector3" then
		ringAt = p
	end

	-- The ring lies on whatever is round there: a scroll floats, a lantern
	-- sits on a table, the path is a step above the grass. Highest of the
	-- centre and four points on the ring, looked for from a little above the
	-- object's foot (so a counter or a canopy overhead is not the floor).
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = {
		adornee, player.Character, anchorFolder, Workspace:FindFirstChild("InteractAuras"),
	}
	params.IgnoreWater = false
	local floor = nil
	local reach = radius * 0.8
	for _, offset in { Vector3.zero, Vector3.new(reach, 0, 0), Vector3.new(-reach, 0, 0), Vector3.new(0, 0, reach), Vector3.new(0, 0, -reach) } do
		local hit = Workspace:Raycast(Vector3.new(ringAt.X, bottom + 1, ringAt.Z) + offset, Vector3.new(0, -FLOOR_SEARCH, 0), params)
		if hit and (floor == nil or hit.Position.Y > floor) then
			floor = hit.Position.Y
		end
	end
	floor = floor or bottom

	-- The label and header hang over the object; the ring may be elsewhere.
	entry.centre = Vector3.new(p.X, floor, p.Z)
	entry.ringCentre = Vector3.new(ringAt.X, floor, ringAt.Z)
	entry.radius = radius
	entry.height = top - floor
end

-- ---------------------------------------------------------------------------
-- Text helpers
-- ---------------------------------------------------------------------------

-- A thin dark outline, as in the reference (never a heavy one).
local function outline(parent: Instance, thickness: number)
	local s = Instance.new("UIStroke")
	s.Color = OUTLINE
	s.Thickness = thickness
	s.Transparency = 0.25
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
	s.Parent = parent
	return s
end

local function text(parent: Instance, name: string, value: string, color: Color3, font: Font)
	local t = Instance.new("TextLabel")
	t.Name = name
	t.BackgroundTransparency = 1
	t.FontFace = font
	-- FontController would put the game's pixel font on it.
	t:SetAttribute("KeepFont", true)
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
	gui.Adornee = entry.anchor
	local lift = entry.prompt:GetAttribute("InteractHeaderLift")
	lift = if type(lift) == "number" then lift else HEADER_LIFT
	gui.StudsOffsetWorldSpace = Vector3.new(0, entry.height + lift + HEADER_SIZE.Y / 2, 0)

	local iconBox = Instance.new("Frame")
	iconBox.Name = "Icon"
	iconBox.BackgroundTransparency = 1
	iconBox.Size = UDim2.fromScale(1, 0.5)
	iconBox.Parent = gui

	local icon = spec.icon
	if string.sub(icon, 1, 6) == "image:" then
		local image = Instance.new("ImageLabel")
		image.Name = "Image"
		image.BackgroundTransparency = 1
		image.Image = InteractStyle.Textures[string.sub(icon, 7)]
		image.ImageColor3 = spec.color
		image.AnchorPoint = Vector2.new(0.5, 0.5)
		image.Position = UDim2.fromScale(0.5, 0.5)
		image.Size = UDim2.fromScale(1, 1)
		local aspect = Instance.new("UIAspectRatioConstraint")
		aspect.AspectRatio = 1
		aspect.Parent = image
		image.Parent = iconBox
	else
		local glyph = text(iconBox, "Glyph", icon, spec.color, FONTS.Glyph)
		glyph.Size = UDim2.fromScale(1, 1)
		outline(glyph, 2)
	end

	local title = text(gui, "Title", spec.title, spec.color, FONTS.Title)
	title.Position = UDim2.fromScale(0, 0.52)
	title.Size = UDim2.fromScale(1, 0.27)
	outline(title, 1.5)

	local name = text(gui, "Name", entry.prompt.ObjectText, Color3.fromRGB(242, 242, 242), FONTS.Name)
	name.Position = UDim2.fromScale(0, 0.81)
	name.Size = UDim2.fromScale(1, 0.15)
	outline(name, 1)

	gui.Parent = guiFolder
	entry.header = gui
	bobbing[iconBox] = true
end

-- ---------------------------------------------------------------------------
-- The "Interact" label over the prompt in range
-- ---------------------------------------------------------------------------

local label = Instance.new("BillboardGui")
label.Name = "InteractLabel"
label.Size = UDim2.fromScale(LABEL_SIZE.X, LABEL_SIZE.Y)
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

local word = text(button, "Word", "Interact", WHITE, FONTS.Label)
word.Size = UDim2.fromScale(1, LABEL_TEXT)
outline(word, 1.5)
-- The game's pixel font, like the rest of the interface (FontController
-- would put it there anyway); only the landmark headers keep their own.
word:SetAttribute("KeepFont", nil)

-- Hold progress, for the prompts that need holding (aspect scrolls).
local holdTrack = Instance.new("Frame")
holdTrack.Name = "Hold"
holdTrack.AnchorPoint = Vector2.new(0.5, 0)
holdTrack.Position = UDim2.fromScale(0.5, LABEL_TEXT + 0.04)
holdTrack.Size = UDim2.fromScale(0.5, 0.08)
holdTrack.BackgroundColor3 = OUTLINE
holdTrack.BackgroundTransparency = 0.35
holdTrack.BorderSizePixel = 0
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

-- Over a person or a landmark: at its chest. Over something short (a
-- lantern, a chest): just above it, clear of it.
local function labelHeight(entry): number
	if entry.height < 3 then
		return entry.height + 0.7
	end
	return math.clamp(entry.height * 0.55, 1.6, 5)
end

local function refreshLabel()
	local entry = shown and entries[shown]
	if not entry or not entry.anchor or MenuState.isAnyOpen() then
		label.Enabled = false
		return
	end
	label.Adornee = entry.anchor
	label.StudsOffsetWorldSpace = Vector3.new(0, labelHeight(entry), 0)
	label.Enabled = true
end

local function pop()
	labelScale.Scale = 0.8
	TweenService:Create(labelScale, TweenInfo.new(0.16, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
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
	if not entry or not entry.adornee then
		return false
	end
	local character = player.Character
	if character and character:FindFirstChildOfClass("Tool") then
		return false
	end
	clickParams.FilterDescendantsInstances = { character, anchorFolder, Workspace:FindFirstChild("InteractAuras") }
	local hit = Workspace:Raycast(ray.Origin, ray.Direction * 300, clickParams)
	return hit ~= nil and (hit.Instance == entry.adornee or hit.Instance:IsDescendantOf(entry.adornee))
end

-- A landmark's ring is its prompt's range (SpawnHub sizes them so): while
-- the player stands in one, a click anywhere in the world uses it.
local function inShownRing(): boolean
	local entry = shown and entries[shown]
	return entry ~= nil and entry.style.ring ~= nil
end

UserInputService.InputBegan:Connect(function(input, processed)
	if processed or MenuState.isAnyOpen() or not shown then
		return
	end
	if input.UserInputType == Enum.UserInputType.MouseButton1 and (inShownRing() or pointsAtShown(Pointer.ray())) then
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
	if inShownRing() or (camera and pointsAtShown(camera:ScreenPointToRay(screenPoint.X, screenPoint.Y))) then
		tapUse(shown)
	end
end)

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
		entry.aura:pulse()
	end
	if prompt == shown then
		pop()
	end
end)

-- ---------------------------------------------------------------------------
-- Registry
-- ---------------------------------------------------------------------------

local function setRing(entry, active: boolean)
	local aura = entry.aura
	if not aura then
		return
	end
	aura:setActive(active)
	liveAuras[aura] = if active then true else nil
end

-- Measures the object and builds what it shows, once, the first time it
-- matters (it comes into a landmark's range, or its prompt shows).
local function ensureVisuals(entry): boolean
	if entry.anchor then
		return true
	end
	if not entry.adornee or not entry.adornee.Parent then
		return false
	end
	measure(entry)
	local anchor = Instance.new("Part")
	anchor.Name = entry.kind
	anchor.Anchored = true
	anchor.CanCollide = false
	anchor.CanQuery = false
	anchor.CanTouch = false
	anchor.Transparency = 1
	anchor.Size = Vector3.new(0.2, 0.2, 0.2)
	anchor.CFrame = CFrame.new(entry.centre)
	anchor.Parent = anchorFolder
	entry.anchor = anchor

	if entry.style.ring then
		entry.aura = InteractAura.new(entry.style.ring, entry.ringCentre, entry.radius)
	end
	if entry.style.header then
		buildHeader(entry)
	end
	return true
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
		liveAuras[entry.aura] = nil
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
	if entry.anchor then
		entry.anchor:Destroy()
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
end

ProximityPromptService.PromptShown:Connect(function(prompt)
	if not entries[prompt] then
		add(prompt)
	end
	local entry = entries[prompt]
	if not entry or not ensureVisuals(entry) then
		return
	end
	if shown and shown ~= prompt and entries[shown] and entries[shown].aura then
		entries[shown].aura:setFocused(false)
	end
	shown = prompt
	if entry.aura then
		setRing(entry, true)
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

-- Distance culling: landmarks' rings and headers near the player only.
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

	for prompt, entry in pairs(entries) do
		local style = entry.style
		if style.ring or style.header then
			local anchor = entry.centre
			if not anchor and entry.adornee then
				anchor = if entry.adornee:IsA("Model") then entry.adornee:GetPivot().Position else entry.adornee.Position
			end
			local near = anchor ~= nil and prompt.Enabled and (anchor - from).Magnitude <= style.range
			if near then
				ensureVisuals(entry)
			end
			setRing(entry, near or prompt == shown)
			if entry.header then
				entry.header.Enabled = near
			end
		end
	end
end)

-- Header icons bob; rings' sheen turns.
RunService.RenderStepped:Connect(function()
	local now = os.clock()
	if next(bobbing) ~= nil then
		local y = math.sin(now * 2.2) * 0.04
		for icon in pairs(bobbing) do
			icon.Position = UDim2.fromScale(0, y)
		end
	end
	for aura in pairs(liveAuras) do
		aura:step(now)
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
