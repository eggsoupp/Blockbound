--[[
	EyeTendrils

	The trailing optic tendrils behind every flying eye: the Demon Eye, the
	All Seeing Eye's servants and the All Seeing Eye itself (in both forms,
	since the mouth form sits on the same pivot). The eye models are a bare
	ball; these hang off the back of it and swing behind it as it flies, so a
	charge reads as a charge.

	Local and cosmetic. Each tendril is a short chain of square blocks (the
	voxel look) simulated with verlet: the root rides the back of the eye, the
	rest follow, pulled gently toward a splayed rest pose with a slow wriggle.
	Parts live in their own client folder, never inside the enemy model, so
	nothing the server does to the model fights the simulation, and they do
	not collide, cast shadows or take queries.

	Which side is the back comes from the definition's `modelRotation`, the
	same correction EnemyService applies: the pivot is lookAt(facing) * orient,
	so the facing is the pivot with orient taken back off.

	Tune with the EYES table: tendrils per eye, blocks per tendril, length and
	thickness as fractions of the eye's radius.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local EnemyConfig = require(Shared:WaitForChild("Enemies"):WaitForChild("EnemyConfig"))

-- Model name (EnemyService names a model after its definition) -> look.
local SMALL = { tendrils = 5, blocks = 5, length = 2.3, rootWidth = 0.24, tipWidth = 0.09, spread = 0.55 }
local BOSS = { tendrils = 7, blocks = 7, length = 2.0, rootWidth = 0.27, tipWidth = 0.1, spread = 0.6 }
local EYES = {
	DemonEye = SMALL,
	ServantEye = SMALL,
	AllSeeingEye = BOSS,
}

-- Dark at the root like the back of the eye, redder toward the tip; every
-- other block a shade lighter so a tendril reads as segmented flesh.
local ROOT_COLOR = Color3.fromRGB(92, 16, 24)
local TIP_COLOR = Color3.fromRGB(176, 44, 52)
local STRIPE = 0.14

local GRAVITY = Vector3.new(0, -22, 0)
local DAMPING = 0.9
local STIFF_ROOT = 0.32 -- pull toward the rest pose at the root...
local STIFF_TIP = 0.08 -- ...and at the tip, so the ends swing most
local WRIGGLE = 0.28
local WRIGGLE_SPEED = 2.6
local SIM_DISTANCE = 420 -- studs from the camera; past this they are put away
local SNAP_RADII = 8 -- an eye that moved this many radii in a frame was teleported

local enemies = workspace:WaitForChild(EnemyConfig.WorldFolder)

local holder = Instance.new("Folder")
holder.Name = "EyeTendrils"
holder.Parent = workspace

local eyes = {} -- model -> state

-- The definition's orient, as EnemyService builds it.
local function orientOf(name: string): CFrame
	local def = EnemyConfig.Definitions[name]
	local rotation = def and def.modelRotation
	if typeof(rotation) == "Vector3" then
		return CFrame.Angles(math.rad(rotation.X), math.rad(rotation.Y), math.rad(rotation.Z))
	end
	return CFrame.identity
end

-- The eye ball itself: the largest part directly in the model (the mouth
-- form is a Model inside it, so it is never picked).
local function bodyOf(model: Model): BasePart?
	local best, bestSize = nil, 0
	for _, child in ipairs(model:GetChildren()) do
		if child:IsA("BasePart") then
			local size = child.Size.X + child.Size.Y + child.Size.Z
			if size > bestSize then
				best, bestSize = child, size
			end
		end
	end
	return best
end

local function newBlock(color: Color3): BasePart
	local part = Instance.new("Part")
	part.Name = "Tendril"
	part.Anchored = true
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.CastShadow = false
	part.Material = Enum.Material.SmoothPlastic
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Color = color
	return part
end

local function build(model: Model, look)
	local state = {
		model = model,
		look = look,
		orientInverse = orientOf(model.Name):Inverse(),
		body = nil,
		radius = 0,
		tendrils = {},
		parts = {}, -- every block, in the order cframes are written
		cframes = {},
		shown = false,
		lastRoot = nil,
	}

	local count = look.tendrils
	for t = 1, count do
		-- Round the back, starting at a fixed angle per eye so two eyes side
		-- by side do not look stamped; a little uneven so it looks grown.
		local angle = (t - 1) / count * math.pi * 2 + (t % 2) * 0.35
		local tendril = {
			angle = angle,
			spread = look.spread * (0.8 + 0.4 * ((t * 37) % 10) / 10),
			phase = math.random() * math.pi * 2,
			nodes = table.create(look.blocks + 1),
			prev = table.create(look.blocks + 1),
			first = #state.parts + 1,
		}
		for b = 1, look.blocks do
			local along = (b - 1) / math.max(1, look.blocks - 1)
			local color = ROOT_COLOR:Lerp(TIP_COLOR, along)
			if b % 2 == 0 then
				color = color:Lerp(Color3.new(1, 0.55, 0.55), STRIPE)
			end
			local part = newBlock(color)
			table.insert(state.parts, part)
			table.insert(state.cframes, CFrame.identity)
		end
		table.insert(state.tendrils, tendril)
	end

	return state
end

local function show(state, visible: boolean)
	if state.shown == visible then
		return
	end
	state.shown = visible
	local parent = if visible then holder else nil
	for _, part in ipairs(state.parts) do
		part.Parent = parent
	end
end

local function sizeParts(state, radius: number)
	state.radius = radius
	local look = state.look
	local segment = radius * look.length / look.blocks
	state.segment = segment
	for _, tendril in ipairs(state.tendrils) do
		for b = 1, look.blocks do
			local along = (b - 1) / math.max(1, look.blocks - 1)
			local width = radius * (look.rootWidth + (look.tipWidth - look.rootWidth) * along)
			state.parts[tendril.first + b - 1].Size = Vector3.new(width, width, segment * 1.08)
		end
	end
end

-- The eye's frame with the model's own correction taken off: LookVector is
-- where the pupil points, so the tendrils grow from the opposite side.
local function frameOf(state): CFrame
	return state.model:GetPivot() * state.orientInverse
end

local function restDirection(frame: CFrame, tendril, wobble: number): Vector3
	local back = -frame.LookVector
	local around = frame.RightVector * math.cos(tendril.angle) + frame.UpVector * math.sin(tendril.angle)
	local side = frame.RightVector * -math.sin(tendril.angle) + frame.UpVector * math.cos(tendril.angle)
	return (back + around * tendril.spread + side * wobble).Unit
end

local function rootOf(state, frame: CFrame, center: Vector3, tendril): Vector3
	local around = frame.RightVector * math.cos(tendril.angle) + frame.UpVector * math.sin(tendril.angle)
	return center - frame.LookVector * (state.radius * 0.78) + around * (state.radius * 0.42)
end

-- Every node laid out on its rest pose, at rest.
local function settle(state, frame: CFrame, center: Vector3)
	for _, tendril in ipairs(state.tendrils) do
		local root = rootOf(state, frame, center, tendril)
		local direction = restDirection(frame, tendril, 0)
		for n = 0, state.look.blocks do
			local point = root + direction * (state.segment * n)
			tendril.nodes[n + 1] = point
			tendril.prev[n + 1] = point
		end
	end
end

-- The nearer of the camera and the character: either one near is reason
-- enough to draw them.
local function viewerDistance(point: Vector3): number
	local best = math.huge
	local camera = workspace.CurrentCamera
	if camera then
		best = (camera.CFrame.Position - point).Magnitude
	end
	local character = Players.LocalPlayer.Character
	local root = character and character.PrimaryPart
	if root then
		best = math.min(best, (root.Position - point).Magnitude)
	end
	return best
end

local function step(state, dt: number, now: number)
	local body = state.body
	if not body or not body.Parent then
		body = bodyOf(state.model)
		state.body = body
		if not body then
			show(state, false)
			return
		end
	end

	local radius = math.max(body.Size.X, body.Size.Y, body.Size.Z) * 0.5
	if math.abs(radius - state.radius) > 0.01 then
		sizeParts(state, radius)
		state.lastRoot = nil
	end

	local frame = frameOf(state)
	local center = body.Position

	if viewerDistance(center) > SIM_DISTANCE then
		show(state, false)
		state.lastRoot = nil
		return
	end
	show(state, true)

	if not state.lastRoot or (center - state.lastRoot).Magnitude > radius * SNAP_RADII then
		settle(state, frame, center)
	end
	state.lastRoot = center

	local blocks = state.look.blocks
	local segment = state.segment
	local gravity = GRAVITY * (dt * dt)
	local parts, cframes = state.parts, state.cframes

	for _, tendril in ipairs(state.tendrils) do
		local nodes, prev = tendril.nodes, tendril.prev
		nodes[1] = rootOf(state, frame, center, tendril)
		prev[1] = nodes[1]

		-- Carry on moving, a little damped, and fall.
		for n = 2, blocks + 1 do
			local current = nodes[n]
			nodes[n] = current + (current - prev[n]) * DAMPING + gravity
			prev[n] = current
		end

		-- Each block keeps its length from the one before it, leaning toward
		-- the rest pose (stiff at the root, loose at the tip) with a wriggle
		-- that travels down the tendril.
		for n = 2, blocks + 1 do
			local along = (n - 2) / math.max(1, blocks - 1)
			local wobble = math.sin(now * WRIGGLE_SPEED + tendril.phase - along * 2.2) * WRIGGLE * along
			local rest = restDirection(frame, tendril, wobble)
			local offset = nodes[n] - nodes[n - 1]
			local direction = if offset.Magnitude > 1e-4 then offset.Unit else rest
			local stiffness = STIFF_ROOT + (STIFF_TIP - STIFF_ROOT) * along
			direction = direction:Lerp(rest, stiffness)
			if direction.Magnitude < 1e-4 then
				direction = rest
			end
			nodes[n] = nodes[n - 1] + direction.Unit * segment
		end

		for b = 1, blocks do
			local a, z = nodes[b], nodes[b + 1]
			cframes[tendril.first + b - 1] = CFrame.lookAt((a + z) * 0.5, z, frame.UpVector)
		end
	end

	workspace:BulkMoveTo(parts, cframes, Enum.BulkMoveMode.FireCFrameChanged)
end

local function remove(model: Model)
	local state = eyes[model]
	if not state then
		return
	end
	eyes[model] = nil
	for _, part in ipairs(state.parts) do
		part:Destroy()
	end
end

local function watch(model: Instance)
	if not model:IsA("Model") or eyes[model] then
		return
	end
	local look = EYES[model.Name]
	if not look then
		return
	end
	eyes[model] = build(model, look)
	model.Destroying:Connect(function()
		remove(model)
	end)
end

for _, model in ipairs(enemies:GetChildren()) do
	watch(model)
end
enemies.ChildAdded:Connect(watch)
enemies.ChildRemoved:Connect(remove)

RunService.RenderStepped:Connect(function(dt)
	dt = math.min(dt, 1 / 20)
	local now = os.clock()
	for model, state in pairs(eyes) do
		if model.Parent ~= enemies then
			remove(model)
		else
			step(state, dt, now)
		end
	end
end)
