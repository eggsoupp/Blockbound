--[[
	FirstPerson

	Q switches between first and third person. The mouse wheel no longer
	zooms (InventoryClient uses it for the hotbar), so each view is one fixed
	distance: the zoom limits are pinned to it and the stock camera's own
	zoom spring glides between the two.

	In first person the stock camera fades the whole body. What the player
	sees instead is a viewmodel: copies of the right arm, the armour worn on
	it and the held item, parented to the camera (so only this client draws
	them, with no physics). Each frame every copy is put where its original
	is RELATIVE TO THE UPPER TORSO, around a stand-in torso fixed to the
	camera. So every clip already playing on the real body - hold poses,
	weapon combos, mining, casts, dashes - plays in view, and the arm follows
	the camera's pitch because the stand-in torso does. Showing the real
	arms instead put two-handed hold poses right across the screen.

	On top of that, procedural feel: the arm trails a turn of the camera
	(sway), walking bobs it and the view, a landing dips both, strafing rolls
	the view, and a new item is raised into view. The real held item is faded
	on this client while the copy shows. A small crosshair replaces the arrow
	while the mouse is captured.

	The camera's own CFrame is nudged after the camera has run, and the nudge
	taken off again before it runs next frame, so the stock camera (which
	reads its look direction back from CurrentCamera.CFrame) never drifts.

	Publishes the LocalPlayer attribute `FirstPerson` (true / nil).
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local MenuState = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("UI"):WaitForChild("MenuState"))

local player = Players.LocalPlayer

local CONFIG = {
	key = Enum.KeyCode.Q,
	thirdDistance = 12.5,
	firstDistance = 0.5,
	-- Where the stand-in upper torso sits in camera space, and how it is
	-- turned: ahead and turned left, so the right arm comes in from the lower
	-- right at a size that leaves the view clear (tuned on the sword and axe).
	torso = CFrame.new(0.55, -1.5, -1.8) * CFrame.Angles(math.rad(6), math.rad(28), 0),
	swayYaw = 0.03, -- radians of arm lag per radian/second of turning
	swayPitch = 0.03,
	swayMax = math.rad(8),
	swaySmooth = 10,
	bobFrequency = 0.55, -- steps per stud walked (both feet)
	armBob = Vector2.new(0.09, 0.07), -- studs, sideways and down
	viewBob = Vector2.new(0.035, 0.05),
	rollPerSpeed = math.rad(1.2) / 16, -- strafing roll per stud/second
	landDip = 0.3, -- studs at a hard landing
	raiseTime = 0.22, -- a new held item comes up from below
	raiseDrop = 1.1,
}

-- The parts copied into view: the right arm, by name, and the armour worn
-- on it (ArmorWear names each piece after the body part it covers).
local ARM = { RightUpperArm = true, RightLowerArm = true, RightHand = true }

local firstPerson = false

-- ---------------------------------------------------------------------------
-- Zoom
-- ---------------------------------------------------------------------------

local function applyZoom()
	local distance = if firstPerson then CONFIG.firstDistance else CONFIG.thirdDistance
	-- Max first when growing, min first when shrinking, so the pair never
	-- crosses and gets clamped.
	if distance >= player.CameraMaxZoomDistance then
		player.CameraMaxZoomDistance = distance
		player.CameraMinZoomDistance = distance
	else
		player.CameraMinZoomDistance = distance
		player.CameraMaxZoomDistance = distance
	end
end

-- ---------------------------------------------------------------------------
-- The viewmodel
-- ---------------------------------------------------------------------------

local character: Model? = nil
local humanoid: Humanoid? = nil
local torsoPart: BasePart? = nil

local viewmodel = Instance.new("Model")
viewmodel.Name = "FirstPersonViewmodel"

local sources: { BasePart } = {}
local copies: { BasePart } = {}
local targets: { CFrame } = {}
local toolParts: { BasePart } = {} -- the real held item's parts, faded here
local dirty = true
local heldTool: Tool? = nil
local raisedAt = -math.huge

-- Only looks: no joints, scripts, sounds, prompts or effects ride along.
local KEEP = { Decal = true, Texture = true, SurfaceAppearance = true, SpecialMesh = true,
	Attachment = true, BlockMesh = true, CylinderMesh = true }

local function copyOf(source: BasePart): BasePart
	local copy = source:Clone()
	for _, child in ipairs(copy:GetDescendants()) do
		if not KEEP[child.ClassName] then
			child:Destroy()
		end
	end
	copy.Anchored = true
	copy.CanCollide = false
	copy.CanQuery = false
	copy.CanTouch = false
	copy.CastShadow = false
	copy.Massless = true
	copy.LocalTransparencyModifier = 0
	return copy
end

local function isShown(part: Instance): boolean
	if not part:IsA("BasePart") or not character then return false end
	if ARM[part.Name] and (part.Parent == character
		or (part.Parent and part.Parent.Name == "WornArmor" and part.Parent.Parent == character)) then
		return true
	end
	return part:FindFirstAncestorOfClass("Tool") ~= nil and part:IsDescendantOf(character)
end

local function rebuild()
	dirty = false
	viewmodel:ClearAllChildren()
	table.clear(sources)
	table.clear(copies)
	table.clear(toolParts)
	if not character then return end
	local tool = character:FindFirstChildOfClass("Tool")
	if tool ~= heldTool then
		heldTool = tool
		raisedAt = os.clock()
	end
	for _, part in ipairs(character:GetDescendants()) do
		if isShown(part) then
			local copy = copyOf(part :: BasePart)
			copy.Parent = viewmodel
			table.insert(sources, part :: BasePart)
			table.insert(copies, copy)
			if part:FindFirstAncestorOfClass("Tool") then
				table.insert(toolParts, part :: BasePart)
			end
		end
	end
	table.clear(targets)
	for index = 1, #copies do
		targets[index] = CFrame.identity
	end
end

local function fadeTool(amount: number)
	for _, part in ipairs(toolParts) do
		if part.Parent then part.LocalTransparencyModifier = amount end
	end
end

local function watch(body: Model)
	character = body
	heldTool = nil
	dirty = true
	humanoid = body:WaitForChild("Humanoid", 10) :: Humanoid?
	torsoPart = body:WaitForChild("UpperTorso", 10) :: BasePart?
	if character ~= body then return end
	body.DescendantAdded:Connect(function(part)
		if character == body and (part:IsA("Tool") or isShown(part)) then dirty = true end
	end)
	body.DescendantRemoving:Connect(function(part)
		if character == body and (part:IsA("Tool") or table.find(sources, part)) then dirty = true end
	end)
	if humanoid then
		humanoid.CameraOffset = Vector3.zero
	end
end

player.CharacterAdded:Connect(watch)
if player.Character then task.spawn(watch, player.Character) end

-- ---------------------------------------------------------------------------
-- Crosshair
-- ---------------------------------------------------------------------------

local crosshair = Instance.new("ScreenGui")
crosshair.Name = "FirstPersonCrosshair"
crosshair.ResetOnSpawn = false
crosshair.IgnoreGuiInset = true
crosshair.DisplayOrder = 5
crosshair.Enabled = false
for _, size in ipairs({ Vector2.new(14, 2), Vector2.new(2, 14) }) do
	local bar = Instance.new("Frame")
	bar.AnchorPoint = Vector2.new(0.5, 0.5)
	bar.Position = UDim2.fromScale(0.5, 0.5)
	bar.Size = UDim2.fromOffset(size.X, size.Y)
	bar.BackgroundColor3 = Color3.new(1, 1, 1)
	bar.BackgroundTransparency = 0.15
	bar.BorderSizePixel = 0
	local outline = Instance.new("UIStroke")
	outline.Color = Color3.new(0, 0, 0)
	outline.Transparency = 0.45
	outline.Thickness = 1
	outline.Parent = bar
	bar.Parent = crosshair
end
crosshair.Parent = player:WaitForChild("PlayerGui")

local iconHidden = false
local function updateCrosshair()
	local want = firstPerson and UserInputService.MouseBehavior == Enum.MouseBehavior.LockCenter
		and workspace.CurrentCamera.CameraType == Enum.CameraType.Custom
	crosshair.Enabled = want
	if want then
		UserInputService.MouseIconEnabled = false
		iconHidden = true
	elseif iconHidden then
		iconHidden = false
		UserInputService.MouseIconEnabled = true
	end
end

-- ---------------------------------------------------------------------------
-- Each frame
-- ---------------------------------------------------------------------------

local applied = CFrame.identity -- the nudge on the camera this frame
local lastLook: Vector3? = nil
local swayX, swayY = 0, 0
local bobPhase, bobWeight = 0, 0
local roll = 0
local dip, dipSpeed = 0, 0
local wasAir = false
local showing = false

local function hide()
	if showing then
		showing = false
		viewmodel.Parent = nil
		fadeTool(0)
	end
	lastLook, swayX, swayY, bobWeight, roll, dip, dipSpeed = nil, 0, 0, 0, 0, 0, 0
end

local function angleBetween(a: number, b: number): number
	return (a - b + math.pi) % (2 * math.pi) - math.pi
end

-- Before the camera: take last frame's nudge back off.
RunService:BindToRenderStep("FirstPersonUndo", Enum.RenderPriority.Camera.Value - 1, function()
	if applied ~= CFrame.identity then
		local camera = workspace.CurrentCamera
		camera.CFrame = camera.CFrame * applied:Inverse()
		applied = CFrame.identity
	end
end)

-- After the camera (and its transparency pass).
RunService:BindToRenderStep("FirstPersonFeel", Enum.RenderPriority.Camera.Value + 2, function(dt)
	updateCrosshair()
	local camera = workspace.CurrentCamera
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local torso = torsoPart
	local active = firstPerson and root ~= nil and torso ~= nil and torso.Parent ~= nil
		and humanoid ~= nil and humanoid.Health > 0
		and camera.CameraType == Enum.CameraType.Custom
		and (camera.CFrame.Position - camera.Focus.Position).Magnitude < 1.5
	if not active then
		hide()
		return
	end
	if dirty then rebuild() end
	if not showing then
		showing = true
		viewmodel.Parent = camera
	end
	fadeTool(1)

	local view = camera.CFrame
	local look = view.LookVector

	-- Sway: the arm trails a turn of the camera, both ways.
	local turnX, turnY = 0, 0
	if lastLook and dt > 0 then
		turnX = angleBetween(math.atan2(-look.X, -look.Z), math.atan2(-lastLook.X, -lastLook.Z)) / dt
		turnY = (math.asin(math.clamp(look.Y, -1, 1)) - math.asin(math.clamp(lastLook.Y, -1, 1))) / dt
	end
	lastLook = look
	local blend = math.min(1, dt * CONFIG.swaySmooth)
	swayX += (math.clamp(-turnX * CONFIG.swayYaw, -CONFIG.swayMax, CONFIG.swayMax) - swayX) * blend
	swayY += (math.clamp(-turnY * CONFIG.swayPitch, -CONFIG.swayMax, CONFIG.swayMax) - swayY) * blend

	-- Bob: by distance walked on the ground, faded in and out.
	local h = humanoid :: Humanoid
	local velocity = (root :: BasePart).AssemblyLinearVelocity
	local flat = Vector3.new(velocity.X, 0, velocity.Z)
	local speed = flat.Magnitude
	local air = h.FloorMaterial == Enum.Material.Air
	local walking = not air and speed > 1 and h.MoveDirection.Magnitude > 0.05
	bobWeight += ((if walking then math.min(speed / 16, 1.5) else 0) - bobWeight) * math.min(1, dt * 8)
	if walking then
		bobPhase = (bobPhase + speed * dt * CONFIG.bobFrequency * math.pi) % (2 * math.pi)
	end
	local wave, step = math.sin(bobPhase), -math.abs(math.cos(bobPhase))

	-- Landing: touching down from a fall dips everything; it springs back.
	if wasAir and not air then
		dipSpeed -= math.clamp(-velocity.Y / 60, 0, 1) * CONFIG.landDip * 18
	end
	wasAir = air
	dipSpeed += (-dip * 160 - dipSpeed * 16) * dt
	dip += dipSpeed * dt

	-- Roll: leaning into a strafe.
	local side = flat:Dot(view.RightVector)
	roll += ((-side * CONFIG.rollPerSpeed) - roll) * math.min(1, dt * 6)

	-- A new item comes up from below.
	local raise = math.clamp((os.clock() - raisedAt) / CONFIG.raiseTime, 0, 1)
	local lowered = (1 - raise) * (1 - raise) * CONFIG.raiseDrop

	local nudge = CFrame.new(wave * CONFIG.viewBob.X * bobWeight, step * CONFIG.viewBob.Y * bobWeight + dip * 0.5, 0)
		* CFrame.Angles(0, 0, roll)
	applied = nudge
	view = view * nudge
	camera.CFrame = view

	local stand = view
		* CFrame.new(wave * CONFIG.armBob.X * bobWeight, step * CONFIG.armBob.Y * bobWeight + dip - lowered, 0)
		* CFrame.Angles(swayY, swayX, 0)
		* CONFIG.torso
	local torsoInverse = (torso :: BasePart).CFrame:Inverse()
	for index, source in ipairs(sources) do
		local copy = copies[index]
		targets[index] = stand * (torsoInverse * source.CFrame)
		if copy.Transparency ~= source.Transparency then
			copy.Transparency = source.Transparency
		end
	end
	workspace:BulkMoveTo(copies, targets, Enum.BulkMoveMode.FireCFrameChanged)
end)

-- ---------------------------------------------------------------------------
-- Q
-- ---------------------------------------------------------------------------

local function setFirstPerson(on: boolean)
	firstPerson = on
	player:SetAttribute("FirstPerson", if on then true else nil)
	applyZoom()
	if on then
		raisedAt = os.clock()
	end
end

UserInputService.InputBegan:Connect(function(input, processed)
	if processed or input.KeyCode ~= CONFIG.key then return end
	if MenuState.isAnyOpen() or UserInputService:GetFocusedTextBox() then return end
	setFirstPerson(not firstPerson)
end)

setFirstPerson(false)
