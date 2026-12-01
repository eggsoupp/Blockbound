--[[
	TutorialTrail

	A path of small glowing tiles on the ground from the player toward what
	the tutorial wants them to reach - the nearest tree outside the village,
	the training slime. Roblox's onboarding guidance calls this a trail to the
	destination; it carries direction without words, where the marker over
	the target only says "there".

		local trail = TutorialTrail.new()
		trail:point(modelOrPart)     -- nil clears it
		trail:destroy()

	Client only, and only this client sees it: the tiles live under the
	camera, anchored, with no collision, no queries and no shadow. Each tile is
	dropped onto whatever ground is under it by a ray, so the path follows
	hills and steps. A light runs along the path toward the target; with
	reduced motion the tiles simply glow.

	It draws only while the target is further than NEAR studs: once there, the
	marker over the target is enough, and the tiles would be underfoot.
]]

local RunService = game:GetService("RunService")
local Players = game:GetService("Players")
local GuiService = game:GetService("GuiService")
local CollectionService = game:GetService("CollectionService")
local Workspace = game:GetService("Workspace")

local Theme = require(script.Parent:WaitForChild("Theme"))

local TutorialTrail = {}
TutorialTrail.__index = TutorialTrail

local TILES = 14
local SPACING = 7
local START = 6
local NEAR = 18
local STOP_SHORT = 8
local REFRESH = 0.25
local RAY_UP = 14
local RAY_DOWN = 60
local LIFT = 0.15

local TILE_SIZE = Vector3.new(1.4, 0.2, 1.4)
local COLOR = Theme.PixelColor.Selection

-- The running light: how fast it travels (tiles a second) and how long its tail is.
local WAVE_SPEED = 9
local WAVE_TAIL = 4
local BASE_ALPHA = 0.55

local function reducedMotion(): boolean
	local ok, value = pcall(function()
		return GuiService.ReducedMotionEnabled
	end)
	return ok and value == true
end

local function positionOf(target: Instance?): Vector3?
	if not target or not target.Parent then
		return nil
	end
	if target:IsA("BasePart") then
		return target.Position
	end
	if target:IsA("Model") then
		local ok, pivot = pcall(target.GetPivot, target)
		return ok and pivot.Position or nil
	end
	return nil
end

function TutorialTrail.new()
	local self = setmetatable({}, TutorialTrail)

	local folder = Instance.new("Folder")
	folder.Name = "TutorialTrail"
	folder.Parent = Workspace.CurrentCamera

	self.folder = folder
	self.tiles = {}
	for index = 1, TILES do
		local tile = Instance.new("Part")
		tile.Name = "Tile" .. index
		tile.Anchored = true
		tile.CanCollide = false
		tile.CanQuery = false
		tile.CanTouch = false
		tile.CastShadow = false
		tile.Material = Enum.Material.Neon
		tile.Color = COLOR
		tile.Size = TILE_SIZE
		tile.Transparency = 1
		tile.Parent = folder
		self.tiles[index] = tile
	end

	self.params = RaycastParams.new()
	self.params.FilterType = Enum.RaycastFilterType.Exclude
	self.params.IgnoreWater = false

	self.target = nil
	self.shown = 0
	self.lastRefresh = 0
	self.destroyed = false

	self.connection = RunService.RenderStepped:Connect(function()
		self:_step()
	end)

	return self
end

-- Down from above `at` onto the first solid thing that is not a tree's
-- canopy, a character, or the trail itself.
function TutorialTrail:_ground(at: Vector3, fromY: number): Vector3?
	local exclude = { self.folder }
	local character = Players.LocalPlayer.Character
	if character then
		table.insert(exclude, character)
	end
	self.params.FilterDescendantsInstances = exclude

	local origin = Vector3.new(at.X, fromY + RAY_UP, at.Z)
	for _ = 1, 3 do
		local hit = Workspace:Raycast(origin, Vector3.new(0, -(RAY_UP + RAY_DOWN), 0), self.params)
		if not hit then
			return nil
		end
		-- Leaves and trunks are not ground: look again from under them.
		if CollectionService:HasTag(hit.Instance, "TreePart") or hit.Instance.Transparency >= 0.9 then
			self.params:AddToFilter(hit.Instance)
			origin = hit.Position - Vector3.new(0, 0.05, 0)
		else
			return hit.Position
		end
	end
	return nil
end

function TutorialTrail:_layout()
	local character = Players.LocalPlayer.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local goal = positionOf(self.target)
	if not root or not goal then
		self.shown = 0
		return
	end

	local from = root.Position
	local flat = Vector3.new(goal.X - from.X, 0, goal.Z - from.Z)
	local distance = flat.Magnitude
	if distance < NEAR then
		self.shown = 0
		return
	end

	local direction = flat.Unit
	local shown = 0
	for index, tile in ipairs(self.tiles) do
		local along = START + (index - 1) * SPACING
		if along > distance - STOP_SHORT then
			break
		end
		local spot = from + direction * along
		local ground = self:_ground(spot, math.max(from.Y, goal.Y))
		if ground then
			shown = index
			tile.CFrame = CFrame.lookAt(ground + Vector3.new(0, LIFT, 0), ground + Vector3.new(direction.X, LIFT, direction.Z))
		else
			break
		end
	end
	self.shown = shown
end

function TutorialTrail:_step()
	if self.destroyed then
		return
	end

	local now = os.clock()
	if self.target and now - self.lastRefresh >= REFRESH then
		self.lastRefresh = now
		self:_layout()
	end

	local still = reducedMotion()
	local head = (now * WAVE_SPEED) % (TILES + WAVE_TAIL)
	for index, tile in ipairs(self.tiles) do
		if self.target and index <= self.shown then
			if still then
				tile.Transparency = BASE_ALPHA
			else
				-- Brightest at the head of the light, fading back along its tail.
				local behind = head - index
				local glow = if behind >= 0 and behind < WAVE_TAIL then 1 - behind / WAVE_TAIL else 0
				tile.Transparency = BASE_ALPHA - glow * BASE_ALPHA * 0.9
			end
		elseif tile.Transparency ~= 1 then
			tile.Transparency = 1
		end
	end
end

function TutorialTrail:point(target: Instance?)
	if target == self.target then
		return
	end
	self.target = target
	self.lastRefresh = 0
	if not target then
		self.shown = 0
	end
end

function TutorialTrail:destroy()
	self.destroyed = true
	if self.connection then
		self.connection:Disconnect()
	end
	self.folder:Destroy()
end

return TutorialTrail
