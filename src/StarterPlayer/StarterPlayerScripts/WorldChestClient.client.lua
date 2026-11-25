--[[
	WorldChestClient

	How a world chest looks to THIS player: shut and glinting until they have
	opened it, open and dull afterwards. The server's model is always shut;
	what is open is per player, so each client swings its own copy's lid.

	Drawing only. ServerScriptService.WorldChests decides what is open and
	what comes out; GroundDropClient throws the items.
]]

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared:WaitForChild("Net"):WaitForChild("Remotes"))
local DropConfig = require(Shared:WaitForChild("Inventory"):WaitForChild("DropConfig"))
local Sounds = require(Shared:WaitForChild("Audio"):WaitForChild("Sounds"))
local PlaceConfig = require(Shared:WaitForChild("PlaceConfig"))
local Feedback = require(Shared:WaitForChild("UI"):WaitForChild("Feedback"))

if PlaceConfig.isIsland() then
	return
end

local TAG = "WorldChest"
local OPEN_ANGLE = math.rad(-105)
local BURST = 28
local RECHECK_SECONDS = 0.25

local ChestEvent = Remotes.wait("WorldChests")
Sounds.preload({ "chest.open" })

local openedIds = {}
local views = {} -- model -> { id, hinge, lids, at, alpha, changedAt, swinging }

--[[
	The lid's parts as they sit when shut. Read once, while they still are:
	a lid this client has swung no longer says where shut was.
]]
local function readLid(view, model)
	local hinge = model:FindFirstChild("Hinge", true)
	if not hinge or not hinge:IsA("BasePart") then
		return false
	end
	local lids = {}
	for _, part in ipairs(model:GetDescendants()) do
		if part:IsA("BasePart") and string.sub(part.Name, 1, 3) == "Lid" then
			table.insert(lids, { part = part, offset = hinge.CFrame:ToObjectSpace(part.CFrame) })
		end
	end
	view.hinge, view.lids, view.at = hinge, lids, hinge.CFrame
	return true
end

local function pose(view)
	local hinge = view.hinge
	if not hinge then
		return
	end
	local frame = hinge.CFrame * CFrame.Angles(OPEN_ANGLE * view.alpha, 0, 0)
	for _, lid in ipairs(view.lids) do
		lid.part.CFrame = frame * lid.offset
	end
end

local function setShine(model, on)
	local shine = model:FindFirstChild("Shine")
	if not shine then
		return
	end
	for _, child in ipairs(shine:GetChildren()) do
		if child:IsA("ParticleEmitter") or child:IsA("Light") then
			child.Enabled = on
		end
	end
end

local function swing(view)
	view.swinging = true
	local elapsed = 0
	local connection
	connection = RunService.RenderStepped:Connect(function(dt)
		elapsed += dt
		local t = math.min(1, elapsed / DropConfig.Chest.LidSeconds)
		view.alpha = TweenService:GetValue(t, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
		pose(view)
		if t >= 1 then
			view.swinging = false
			connection:Disconnect()
		end
	end)
end

local function show(model, view, isOpen, celebrate)
	setShine(model, not isOpen)
	if isOpen and celebrate then
		local shine = model:FindFirstChild("Shine")
		local emitter = shine and shine:FindFirstChildOfClass("ParticleEmitter")
		if emitter then
			emitter:Emit(BURST)
		end
		Sounds.playAt("chest.open", model:GetPivot().Position)
		swing(view)
	elseif not view.swinging then
		view.alpha = if isOpen then 1 else 0
		pose(view)
	end
end

local function track(model)
	if not model:IsDescendantOf(workspace) or views[model] then
		return
	end
	local id = model:GetAttribute("ChestId")
	if type(id) ~= "string" then
		return
	end
	local view = { id = id, alpha = 0 }
	readLid(view, model)
	views[model] = view
	show(model, view, openedIds[id] == true, false)
end

CollectionService:GetInstanceAddedSignal(TAG):Connect(function(model)
	task.defer(track, model)
end)
CollectionService:GetInstanceRemovedSignal(TAG):Connect(function(model)
	views[model] = nil
end)
for _, model in ipairs(CollectionService:GetTagged(TAG)) do
	task.spawn(track, model)
end

ChestEvent.OnClientEvent:Connect(function(action, value)
	if action == "opened" and type(value) == "string" then
		openedIds[value] = true
		for model, view in pairs(views) do
			if view.id == value then
				show(model, view, true, true)
			end
		end
	elseif action == "locked" then
		-- Standing at a chest whose guards are still alive (WorldChests).
		Feedback.show("Defeat the enemies around this chest to open it", "bad")
	elseif action == "snapshot" and type(value) == "table" then
		table.clear(openedIds)
		for _, id in ipairs(value) do
			openedIds[id] = true
		end
		for model, view in pairs(views) do
			show(model, view, openedIds[view.id] == true, false)
		end
	end
end)

-- Listening first, then asking, as GroundDropClient does.
ChestEvent:FireServer("sync")

--[[
	A chest falls when the ground under it is dug, and arrives shut wherever
	it lands: the server's CFrames overwrite the swung lid. Put it back open.
	The offsets still hold, being relative to the hinge.
]]
task.spawn(function()
	while true do
		task.wait(RECHECK_SECONDS)
		for model, view in pairs(views) do
			if not view.hinge then
				if readLid(view, model) then
					pose(view)
				end
			elseif view.hinge.CFrame ~= view.at then
				view.at = view.hinge.CFrame
				pose(view)
			end
		end
	end
end)
