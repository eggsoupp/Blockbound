--[[
	PlaceholderArt

	Dresses the template of a prop block that has no art of its own yet
	(BlockConfig.Generated `art`, from LandmarkBlocks), the way voxel art is
	carried on a block: the Part is the invisible cell, its children the look,
	unanchored and welded so they follow it wherever the pool puts it.

	In order of preference, the look is
	  1. the authored model of the prop's base name, turned (a turning prop
	     needs only the one model);
	  2. an existing decor model (Shared.Building.DecorModels), flame and light
	     included;
	  3. the placeholder's boxes.

	Part of TerrainManager; see TerrainManager for the map of terrain modules.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local TerrainConfig = require(Shared:WaitForChild("Terrain"):WaitForChild("TerrainConfig"))
local DecorModels = require(Shared:WaitForChild("Building"):WaitForChild("DecorModels"))

local PlaceholderArt = {}

local STUD_SIZE = TerrainConfig.StudSize

-- `piece` carried by `part`, standing at `offset` from its middle.
local function carry(part, piece, offset)
	piece.Anchored = false
	piece.Massless = true
	piece.CanCollide = false
	piece.CanQuery = false
	piece.CanTouch = false
	piece.CastShadow = false
	piece.CFrame = part.CFrame * offset

	local weld = Instance.new("Weld")
	weld.Part0 = part
	weld.Part1 = piece
	weld.C0 = offset
	weld.Parent = piece
	piece.Parent = part
end

local function fromAuthored(part, art, turn, blocksFolder)
	local source = art.base and art.base ~= part.Name and blocksFolder:FindFirstChild(art.base)
	if not source or not source:IsA("BasePart") or source:GetAttribute("GeneratedPlaceholder") then
		return false
	end

	for _, child in ipairs(source:GetChildren()) do
		if child:IsA("BasePart") then
			local piece = child:Clone()
			for _, joint in ipairs(piece:GetChildren()) do
				if joint:IsA("JointInstance") or joint:IsA("WeldConstraint") then
					joint:Destroy()
				end
			end
			carry(part, piece, turn * source.CFrame:ToObjectSpace(child.CFrame))
		end
	end
	return true
end

local function fromDecor(part, art, turn)
	local model = art.decor and DecorModels.build(art.decor, true)
	if not model then
		return false
	end

	-- A decor model stands on the middle of its cell's floor, front +Z.
	local onFloor = CFrame.new(0, -STUD_SIZE / 2, 0) * turn
	for _, piece in ipairs(model:GetDescendants()) do
		if piece:IsA("BasePart") and not piece:IsA("Seat") and piece.Name ~= "Hinge" then
			for _, light in ipairs(piece:GetDescendants()) do
				if light:IsA("Light") then
					-- A site may hold a dozen of them.
					light.Shadows = false
				end
			end
			carry(part, piece, onFloor * piece.CFrame)
		end
	end
	model:Destroy()
	return true
end

local function fromBoxes(part, art, turn)
	local onFloor = CFrame.new(0, -STUD_SIZE / 2, 0) * turn
	for _, box in ipairs(art.boxes or {}) do
		local piece = Instance.new("Part")
		piece.Name = "Art"
		piece.Size = box[1]
		piece.Color = box[3]
		piece.Material = box[4] or Enum.Material.SmoothPlastic
		piece.TopSurface = Enum.SurfaceType.Smooth
		piece.BottomSurface = Enum.SurfaceType.Smooth
		carry(part, piece, onFloor * CFrame.new(box[2]))
	end
end

-- `part` is the template being built, already named and unparented.
function PlaceholderArt.dress(part, art, blocksFolder)
	part:SetAttribute("CellArt", true)
	local turn = CFrame.Angles(0, (art.turn or 0) * math.pi / 2, 0)

	if fromAuthored(part, art, turn, blocksFolder) or fromDecor(part, art, turn) then
		return
	end
	fromBoxes(part, art, turn)
end

return PlaceholderArt
