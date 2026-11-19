--[[
	DebugShowcase (dev only)

	On seed 1 (`/seed 1`, or the Studio WorldSeed attribute) a platform is
	built high above the world showing, in rows, every block template, every
	asset (TerrainAssets, Tools, WingAssets) and every enemy model, each with
	its name above it. Rigged enemies cycle through their moves (Pose), and
	walk back and forth during "walk". Players are put on the platform. Any
	other seed takes it away. No polish, on purpose.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
if require(Shared:WaitForChild("PlaceConfig")).isIsland() then
	return
end

local TerrainManager = require(ServerScriptService:WaitForChild("TerrainManager"))
local VoxelPlayer = require(Shared:WaitForChild("Enemies"):WaitForChild("VoxelRigs"):WaitForChild("Player"))

local SHOW_SEED = 1
local ORIGIN = Vector3.new(0, 1200, 0)
local POSE_SECONDS = 2.5

local gallery = nil
local animated = {} -- { model, base, moves }
local animConnection = nil

local function label(parent: Instance, at: Vector3, text: string, big: boolean?)
	local anchor = Instance.new("Part")
	anchor.Anchored = true
	anchor.CanCollide = false
	anchor.CanQuery = false
	anchor.Transparency = 1
	anchor.Size = Vector3.new(0.2, 0.2, 0.2)
	anchor.Position = at
	anchor.Parent = parent

	local gui = Instance.new("BillboardGui")
	gui.Size = if big then UDim2.fromOffset(600, 60) else UDim2.fromOffset(220, 26)
	gui.AlwaysOnTop = true
	gui.MaxDistance = if big then 2000 else 90
	gui.Parent = anchor

	local text_ = Instance.new("TextLabel")
	text_.Size = UDim2.fromScale(1, 1)
	text_.BackgroundTransparency = 0.4
	text_.BackgroundColor3 = Color3.new(0, 0, 0)
	text_.TextColor3 = Color3.new(1, 1, 1)
	text_.TextScaled = true
	text_.Font = Enum.Font.Code
	text_.Text = text
	text_.Parent = gui
end

-- Anything placeable as one Model (a Tool's parts are moved into one).
local function asModel(source: Instance): Model?
	local copy = source:Clone()
	if copy:IsA("Model") then
		return copy
	end
	local model = Instance.new("Model")
	model.Name = source.Name
	if copy:IsA("BasePart") then
		copy.Parent = model
	else
		for _, child in ipairs(copy:GetChildren()) do
			child.Parent = model
		end
		copy:Destroy()
	end
	if not model:FindFirstChildWhichIsA("BasePart", true) then
		model:Destroy()
		return nil
	end
	return model
end

local function freeze(model: Model, articulated: boolean)
	local root = model.PrimaryPart or model:FindFirstChild("RootPart") or model:FindFirstChildWhichIsA("BasePart", true)
	for _, part in ipairs(model:GetDescendants()) do
		if part:IsA("BasePart") then
			part.Anchored = not articulated or part == root
			part.CanCollide = false
			part.CanTouch = false
		elseif part:IsA("Script") or part:IsA("LocalScript") then
			part:Destroy()
		end
	end
	if root and not model.PrimaryPart and root:IsA("BasePart") then
		model.PrimaryPart = root
	end
end

--[[
	Lays `items` ({ name, source }) out in a grid starting at `z`, each standing
	on the platform at its own size. Returns the z after the section.
]]
local function section(title: string, items, z: number, columns: number, place)
	label(gallery, ORIGIN + Vector3.new(0, 30, z - 10), title, true)
	local x, rowDepth = 0, 0
	local column = 0
	for _, item in ipairs(items) do
		local model = asModel(item.source)
		if model then
			local _, size = model:GetBoundingBox()
			local cell = math.max(6, math.max(size.X, size.Z) + 4)
			local spot = ORIGIN + Vector3.new(x + cell / 2, 0, z + cell / 2)
			place(model, spot, size, item)
			label(gallery, spot + Vector3.new(0, size.Y + 2, 0), item.name)
			x += cell
			rowDepth = math.max(rowDepth, cell)
			column += 1
			if column >= columns then
				column, x = 0, 0
				z += rowDepth
				rowDepth = 0
			end
		end
	end
	return z + rowDepth + 30
end

-- Stands a model on the platform at `spot` (feet on the floor).
local function stand(model: Model, spot: Vector3, size: Vector3)
	local cf, _ = model:GetBoundingBox()
	local bottom = cf.Position.Y - size.Y / 2
	local pivot = model:GetPivot()
	model:PivotTo(CFrame.new(spot.X, spot.Y + (pivot.Position.Y - bottom), spot.Z))
end

local function build()
	gallery = Instance.new("Folder")
	gallery.Name = "Seed1Showcase"
	gallery.Parent = workspace

	local terrainAssets = ReplicatedStorage:FindFirstChild("TerrainAssets")

	-- Blocks.
	local blocks = {}
	local blockFolder = terrainAssets and terrainAssets:FindFirstChild("Blocks")
	for _, block in ipairs(blockFolder and blockFolder:GetChildren() or {}) do
		table.insert(blocks, { name = block.Name, source = block })
	end
	table.sort(blocks, function(a, b) return a.name < b.name end)

	-- Assets: every TerrainAssets folder but Blocks, Tools, WingAssets.
	local assets = {}
	local function addFolder(folder: Instance?, prefix: string)
		if not folder then
			return
		end
		for _, child in ipairs(folder:GetChildren()) do
			if child:IsA("Folder") then
				addFolder(child, prefix .. child.Name .. "/")
			else
				table.insert(assets, { name = prefix .. child.Name, source = child })
			end
		end
	end
	for _, folder in ipairs(terrainAssets and terrainAssets:GetChildren() or {}) do
		if folder.Name ~= "Blocks" then
			addFolder(folder, folder.Name .. "/")
		end
	end
	addFolder(ReplicatedStorage:FindFirstChild("Tools"), "Tools/")
	addFolder(ReplicatedStorage:FindFirstChild("WingAssets"), "Wings/")

	-- Enemies.
	local enemies = {}
	local enemyFolder = ReplicatedStorage:FindFirstChild("EnemyAssets")
	for _, enemy in ipairs(enemyFolder and enemyFolder:GetChildren() or {}) do
		table.insert(enemies, { name = enemy.Name, source = enemy })
	end
	table.sort(enemies, function(a, b) return a.name < b.name end)

	local specs = VoxelPlayer.all()
	local worldEnemies = workspace:FindFirstChild("Enemies") or Instance.new("Folder")
	worldEnemies.Name = "Enemies"
	worldEnemies.Parent = workspace

	local z = 0
	z = section("BLOCKS (" .. #blocks .. ")", blocks, z, 20, function(model, spot, size)
		freeze(model, false)
		stand(model, spot, size)
		model.Parent = gallery
	end)
	z = section("ASSETS (" .. #assets .. ")", assets, z, 12, function(model, spot, size)
		freeze(model, false)
		stand(model, spot, size)
		model.Parent = gallery
	end)
	z = section("ENEMIES (" .. #enemies .. ")", enemies, z, 8, function(model, spot, size, item)
		local spec = specs[item.name]
		freeze(model, model:GetAttribute("ArticulatedRig") == true or spec ~= nil)
		stand(model, spot, size)
		model.Name = "Showcase_" .. item.name
		if spec then
			model:SetAttribute("Rig", item.name)
			model:SetAttribute("Pose", "walk")
			local moves = { "walk" }
			for move in pairs(spec.moves or {}) do
				if move ~= "walk" then
					table.insert(moves, move)
				end
			end
			table.sort(moves, function(a, b) return a == "walk" or (b ~= "walk" and a < b) end)
			table.insert(animated, { model = model, base = model:GetPivot(), moves = moves })
		end
		model.Parent = worldEnemies
	end)

	-- The floor under all of it.
	local floor = Instance.new("Part")
	floor.Name = "Floor"
	floor.Anchored = true
	floor.Size = Vector3.new(400, 2, z + 40)
	floor.Position = ORIGIN + Vector3.new(180, -1, z / 2 - 20)
	floor.Color = Color3.fromRGB(70, 70, 76)
	floor.Material = Enum.Material.SmoothPlastic
	floor.Parent = gallery

	-- Cycle poses; walk back and forth while the pose is "walk".
	local startedAt = os.clock()
	animConnection = RunService.Heartbeat:Connect(function()
		local t = os.clock() - startedAt
		for _, entry in ipairs(animated) do
			local model = entry.model
			if model.Parent then
				local index = math.floor(t / POSE_SECONDS) % #entry.moves + 1
				local pose = entry.moves[index]
				if model:GetAttribute("Pose") ~= pose then
					model:SetAttribute("Pose", pose)
					model:SetAttribute("ShowPose", pose)
				end
				if pose == "walk" then
					model:PivotTo(entry.base * CFrame.new(0, 0, math.sin(t * 1.6) * 4))
				elseif model:GetPivot() ~= entry.base then
					model:PivotTo(entry.base)
				end
			end
		end
	end)
	print(string.format("[DebugShowcase] %d blocks, %d assets, %d enemies (%d animated)", #blocks, #assets, #enemies, #animated))
end

local function teardown()
	if animConnection then
		animConnection:Disconnect()
		animConnection = nil
	end
	for _, entry in ipairs(animated) do
		entry.model:Destroy()
	end
	table.clear(animated)
	if gallery then
		gallery:Destroy()
		gallery = nil
	end
end

local function putOnPlatform(player: Player)
	local character = player.Character
	if gallery and character then
		character:PivotTo(CFrame.new(ORIGIN + Vector3.new(-8, 5, -8), ORIGIN + Vector3.new(40, 5, 40)))
	end
end

local function watch(player: Player)
	player.CharacterAdded:Connect(function()
		task.wait(1)
		putOnPlatform(player)
	end)
end
Players.PlayerAdded:Connect(watch)
for _, player in ipairs(Players:GetPlayers()) do
	watch(player)
end

task.spawn(function()
	local shown = false
	while true do
		task.wait(1)
		local seed = TerrainManager:GetSeed()
		if seed == SHOW_SEED and not shown then
			shown = true
			local ok, err = pcall(build)
			if not ok then
				warn("[DebugShowcase] " .. tostring(err))
			end
			for _, player in ipairs(Players:GetPlayers()) do
				putOnPlatform(player)
			end
		elseif seed ~= SHOW_SEED and shown then
			shown = false
			teardown()
		end
	end
end)
