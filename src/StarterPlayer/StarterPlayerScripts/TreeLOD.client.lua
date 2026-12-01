--[[
	TreeLOD

	Distance detail for the voxel trees. Each heavy tree template carries a
	far copy beside its own mesh (a MeshPart "FarLOD", tag "TreeFarLOD",
	assets/voxel-trees/lod): the same voxels at half resolution, coloured to
	the average the tree reads as from afar. Past SWITCH studs from the
	camera the far copy is drawn and the tree's own mesh is not; nearer, the
	reverse. Up close nothing changes.

	Why: an oak is 11,126 triangles and Roblox's automatic LOD never lowered
	it, so the trees were ~87% of everything drawn (3.2 of 3.6 million
	triangles at spawn, 2026-11-26). A far oak is ~3,300.

	Both are switched locally, nothing replicates: the far copy is invisible
	as the server made it (Transparency 1), and shown with a local
	Transparency write; the tree's own part is hidden with
	LocalTransparencyModifier. A client without this script draws the trees
	as before, never both.

	A sweep of SLICE trees per frame, so a full sweep of a thousand trees
	takes a few frames: plenty for something a camera crosses slowly. The
	switch has a band (HYSTERESIS) so a tree on the line does not flicker.
	The Detail setting (Low) brings the switch closer.
]]

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local PlayerSettings = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("UI"):WaitForChild("PlayerSettings"))

local TAG = "TreeFarLOD"

-- Studs from the camera. At 220 the far copy cannot be told from the tree
-- on a 1080p screen (checked side by side); Low detail trades some of that
-- for frames.
local SWITCH = { High = 220, Low = 120 }
local HYSTERESIS = 10
local SLICE = 160

local farIn, nearIn = 0, 0 -- squared: beyond farIn -> far, within nearIn -> near

local function setSwitch()
	local distance = SWITCH[PlayerSettings.get("detailLevel")] or SWITCH.High
	farIn = (distance + HYSTERESIS) ^ 2
	nearIn = (distance - HYSTERESIS) ^ 2
end
setSwitch()

-- Parallel arrays, swap-removed: far part, its tree part, whether far shows.
local fars: { BasePart } = {}
local nears: { BasePart } = {}
local showingFar: { boolean } = {}
local indexOf: { [BasePart]: number } = {}
local cursor = 1

local function show(i: number, far: boolean)
	showingFar[i] = far
	fars[i].Transparency = if far then 0 else 1
	nears[i].LocalTransparencyModifier = if far then 1 else 0
end

local function cameraPosition(): Vector3?
	local camera = workspace.CurrentCamera
	return camera and camera.CFrame.Position
end

local function register(far: Instance)
	if indexOf[far] or not far:IsA("BasePart") then
		return
	end
	local parent = far.Parent
	local near = parent and parent:FindFirstChild(far:GetAttribute("NearPart") or "")
	if not (near and near:IsA("BasePart")) then
		return
	end
	local i = #fars + 1
	fars[i], nears[i], showingFar[i] = far, near, false
	indexOf[far] = i
	-- Decided now, not on the next sweep: a streamed-in tree past the line
	-- should not draw its full mesh for a few frames first. Both sides are
	-- written, since a regrown tree comes back with whatever it had.
	local at = cameraPosition()
	local offset = at and far.Position - at
	show(i, offset ~= nil and offset:Dot(offset) > farIn)
end

local function unregister(far: Instance)
	local i = indexOf[far]
	if not i then
		return
	end
	local last = #fars
	if i ~= last then
		fars[i], nears[i], showingFar[i] = fars[last], nears[last], showingFar[last]
		indexOf[fars[i]] = i
	end
	fars[last], nears[last], showingFar[last] = nil, nil, nil
	indexOf[far] = nil
end

for _, far in ipairs(CollectionService:GetTagged(TAG)) do
	register(far)
end
CollectionService:GetInstanceAddedSignal(TAG):Connect(register)
CollectionService:GetInstanceRemovedSignal(TAG):Connect(unregister)

PlayerSettings.Changed.Event:Connect(function(key)
	if key == "detailLevel" then
		setSwitch()
	end
end)

RunService.Heartbeat:Connect(function()
	local count = #fars
	if count == 0 then
		return
	end
	local at = cameraPosition()
	if not at then
		return
	end
	for _ = 1, math.min(SLICE, count) do
		if cursor > count then
			cursor = 1
		end
		local far = fars[cursor]
		local offset = far.Position - at
		local d2 = offset:Dot(offset)
		local isFar = showingFar[cursor]
		if not isFar and d2 > farIn then
			show(cursor, true)
		elseif isFar and d2 < nearIn then
			show(cursor, false)
		end
		cursor += 1
	end
end)
