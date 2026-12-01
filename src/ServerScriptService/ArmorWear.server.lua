--[[
	ArmorWear

	Puts the armour in a player's armour slot on their body: one voxel MeshPart
	per piece (Shared.Armor.ArmorLooks / ArmorMeshes, built from
	assets/voxel-armor), welded to the body part it covers, so animations move
	it with the limb. All of it is massless and collides with nothing, so it
	changes neither physics nor hit boxes. Built on the server, so everyone
	sees it.

	Every half second each living character's look is compared with its armour
	slot (the character's ArmorLook attribute holds what it wears). A change
	rebuilds the WornArmor model.

	The pieces are made at run time with AssetService:CreateMeshPartAsync from
	the mesh ids in ArmorMeshes, once per mesh, then cloned: nothing has to be
	saved in either place.

	The pieces are sized for the blocky body every player is given
	(AvatarStyle). Hats, hair and layered clothing on a covered body part are
	hidden while it is covered (the handle's Transparency, put back after),
	or they would poke through the helmet. The body itself always stays: the
	armour sits on top of it, so a suit that leaves gaps shows the skin (or
	shirt) underneath on purpose.

	The character's ArmorBack attribute is how far the chest piece stands out
	behind the torso, in studs: WingService moves the wings back by it.
]]

local AssetService = game:GetService("AssetService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")

local InventoryConstants = require(ReplicatedStorage:WaitForChild("InventoryConstants"))
local ArmorLooks = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Armor"):WaitForChild("ArmorLooks"))
local InventoryService = require(ServerScriptService:WaitForChild("InventoryService"))

local SWEEP_INTERVAL = 0.5
local MODEL_NAME = "WornArmor"
local ARMOR_SLOT = InventoryConstants.ArmorRange.first
local HIDDEN_ATTR = "ArmorHidTransparency"
-- Base clearance in studs, followed by a small expansion around the limb
-- centre. Less vertical expansion keeps elbow and knee openings distinct.
local MARGIN = Vector3.new(0.1, 0.1, 0.1)
local FIT_SCALE = Vector3.new(1.06, 1.025, 1.06)
-- Where the back of the bare UpperTorso is (its depth / 2).
local TORSO_BACK = 0.502

-- meshId -> MeshPart template, false while it is being made, nil if it failed
local templates = {}
local waiting = {}

local function templateFor(meshId)
	local template = templates[meshId]
	if template then
		return template
	end
	if template == false then
		-- someone else is making it
		local list = waiting[meshId] or {}
		waiting[meshId] = list
		table.insert(list, coroutine.running())
		return coroutine.yield()
	end
	templates[meshId] = false
	local ok, made = pcall(function()
		return AssetService:CreateMeshPartAsync(Content.fromUri(meshId), {
			CollisionFidelity = Enum.CollisionFidelity.Box,
			RenderFidelity = Enum.RenderFidelity.Automatic,
		})
	end)
	if ok and made then
		made.Anchored = false
		made.CanCollide = false
		made.CanQuery = false
		made.CanTouch = false
		made.Massless = true
		made.Material = Enum.Material.SmoothPlastic
		-- vertex colours are multiplied by Color, so it stays white
		made.Color = Color3.new(1, 1, 1)
		templates[meshId] = made
	else
		warn("[ArmorWear] could not make mesh", meshId, made)
		templates[meshId] = nil
		made = nil
	end
	local list = waiting[meshId]
	waiting[meshId] = nil
	for _, thread in ipairs(list or {}) do
		task.spawn(thread, made)
	end
	return made
end

-- The body parts a character's armour covers right now.
local covered = setmetatable({}, { __mode = "k" })
local building = setmetatable({}, { __mode = "k" })

local function attachedPart(accessory)
	local handle = accessory:FindFirstChild("Handle")
	if not handle then
		return nil, nil
	end
	for _, item in ipairs(handle:GetChildren()) do
		if item:IsA("JointInstance") or item:IsA("WeldConstraint") then
			-- AccessoryWeld (older rigs)
			local other = if item.Part0 == handle then item.Part1 else item.Part0
			if other then
				return handle, other
			end
		elseif item:IsA("RigidConstraint") then
			-- AccessoryRigidConstraint (joint-upgraded rigs)
			local a0, a1 = item.Attachment0, item.Attachment1
			local other = if a0 and a0.Parent ~= handle then a0.Parent else (a1 and a1.Parent)
			if other and other ~= handle and other:IsA("BasePart") then
				return handle, other
			end
		end
	end
	-- not attached yet: the body part with the attachment of the same name
	local attachment = handle:FindFirstChildOfClass("Attachment")
	local character = accessory.Parent
	if attachment and character then
		for _, part in ipairs(character:GetChildren()) do
			if part:IsA("BasePart") and part:FindFirstChild(attachment.Name) then
				return handle, part
			end
		end
	end
	return handle, nil
end

local function setHidden(part, hide)
	local saved = part:GetAttribute(HIDDEN_ATTR)
	if hide and saved == nil then
		part:SetAttribute(HIDDEN_ATTR, part.Transparency)
		part.Transparency = 1
	elseif not hide and saved ~= nil then
		part.Transparency = saved
		part:SetAttribute(HIDDEN_ATTR, nil)
	end
end

-- Hides accessories under the armour and shows the rest again.
local function hideCovered(character)
	local parts = covered[character]
	for _, accessory in ipairs(character:GetChildren()) do
		if accessory:IsA("Accessory") then
			local handle, part = attachedPart(accessory)
			if handle then
				setHidden(handle, parts ~= nil and part ~= nil and parts[part.Name] == true)
			end
		end
	end
end

local function remove(character)
	local worn = character:FindFirstChild(MODEL_NAME)
	if worn then
		worn:Destroy()
	end
	covered[character] = nil
	character:SetAttribute("ArmorLook", nil)
	character:SetAttribute("ArmorBack", 0)
	hideCovered(character)
end

local function build(character, itemName, pieces)
	local model = Instance.new("Model")
	model.Name = MODEL_NAME
	model:SetAttribute("ItemName", itemName)
	local parts = {}
	local back = 0
	for _, piece in ipairs(pieces) do
		local bodyPart = character:FindFirstChild(piece.part)
		local template = bodyPart and templateFor(piece.mesh)
		if template then
			local mesh = template:Clone()
			mesh.Name = piece.part
			mesh.Size = (piece.size + MARGIN) * FIT_SCALE
			mesh.CastShadow = true
			local offset = CFrame.new(piece.offset * FIT_SCALE)
			mesh.CFrame = bodyPart.CFrame * offset
			local weld = Instance.new("Weld")
			weld.Name = "ArmorWeld"
			weld.Part0 = bodyPart
			weld.Part1 = mesh
			weld.C0 = offset
			weld.Parent = mesh
			mesh.Parent = model
			parts[piece.part] = true
			if piece.part == "UpperTorso" then
				back = math.max(0, offset.Z + mesh.Size.Z / 2 - TORSO_BACK)
			end
		end
	end
	return model, parts, back
end

-- Makes every mesh a look needs at once (one by one, a new suit took ~9 s).
local function prefetch(pieces)
	local left = 0
	for _, piece in ipairs(pieces) do
		if not templates[piece.mesh] then
			left += 1
			task.spawn(function()
				templateFor(piece.mesh)
				left -= 1
			end)
		end
	end
	while left > 0 do
		task.wait()
	end
end

local function wear(character, itemName)
	building[character] = true
	local _, pieces = ArmorLooks.forItem(itemName)
	prefetch(pieces or {})
	local model, parts, back = build(character, itemName, pieces or {})
	building[character] = nil
	-- the slot may have changed or the character died while meshes loaded
	if not character.Parent then
		model:Destroy()
		return
	end
	local old = character:FindFirstChild(MODEL_NAME)
	if old then
		old:Destroy()
	end
	model.Parent = character
	covered[character] = parts
	character:SetAttribute("ArmorLook", itemName)
	character:SetAttribute("ArmorBack", back)
	hideCovered(character)
end

local function wantedFor(player)
	-- Studio only: a DebugArmor attribute on the player shows that item
	-- without wearing it, for looking at the models.
	if RunService:IsStudio() and type(player:GetAttribute("DebugArmor")) == "string" then
		return player:GetAttribute("DebugArmor")
	end
	local inventory = InventoryService.GetInventory(player)
	return inventory and (inventory:GetSlot(ARMOR_SLOT)) or nil
end

local function sweep()
	for _, player in ipairs(Players:GetPlayers()) do
		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if humanoid and humanoid.Health > 0 and not building[character] then
			local wanted = wantedFor(player)
			if not ArmorLooks.forItem(wanted) then
				wanted = nil
			end
			if wanted ~= character:GetAttribute("ArmorLook") then
				if wanted then
					task.spawn(wear, character, wanted)
				else
					remove(character)
				end
			elseif covered[character] then
				-- accessories arrive after spawn (AvatarStyle applies the outfit)
				hideCovered(character)
			end
		end
	end
end

task.spawn(function()
	while true do
		task.wait(SWEEP_INTERVAL)
		local ok, err = pcall(sweep)
		if not ok then
			warn("[ArmorWear] sweep failed:", err)
		end
	end
end)
