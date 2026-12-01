--[[
	AvatarStyle

	Every player is the same default R15 character: the classic blocky body at
	normal scale with a plain block head. From their own avatar they keep the
	skin (the six body colours), the classic face, the shirt, pants and
	T-shirt, and the rigid accessories (hair, hats...). Layered 3D clothing,
	body parts, scales, animation packs and the animated head do not carry
	over. Hair and hats hide under a helmet (ArmorWear).

	Why: the worn armour (ArmorWear, assets/voxel-armor) is built for one body
	shape, and a blocky game reads better with matching people.

	HOW. The character spawns without its appearance
	(Player.CanLoadCharacterAppearance = false), which is the plain default
	body. The player's description is fetched once on joining
	(GetHumanoidDescriptionFromUserId), its body part ids, scales and
	animations zeroed and its layered and dynamic-head-only accessories
	removed, and applied to every new character. With the default body part
	ids nothing is ever swapped, so nothing welded to the body is disturbed.
	The default head is the animated one; see plainHead.
]]

local Players = game:GetService("Players")
local StarterPlayer = game:GetService("StarterPlayer")

local DEFAULT_FACE = "rbxasset://textures/face.png"
local FETCH_WAIT = 8

local BODY_PARTS = { "Head", "Torso", "LeftArm", "RightArm", "LeftLeg", "RightLeg" }
local ANIMATIONS = {
	"ClimbAnimation", "FallAnimation", "IdleAnimation", "JumpAnimation",
	"MoodAnimation", "RunAnimation", "SwimAnimation", "WalkAnimation",
}
local SCALES = {
	HeightScale = 1, WidthScale = 1, DepthScale = 1, HeadScale = 1,
	BodyTypeScale = 0, ProportionScale = 0,
}
local DYNAMIC_HEAD_ONLY = {
	[Enum.AccessoryType.Eyebrow] = true,
	[Enum.AccessoryType.Eyelash] = true,
}

pcall(function()
	StarterPlayer.LoadCharacterAppearance = false
end)

-- player -> the stripped description, false while fetching, nil if none
local outfits = {}

local function blocky(description)
	for _, name in ipairs(BODY_PARTS) do
		description[name] = 0
	end
	for _, name in ipairs(ANIMATIONS) do
		description[name] = 0
	end
	for name, value in pairs(SCALES) do
		description[name] = value
	end
	local kept = {}
	for _, accessory in ipairs(description:GetAccessories(true)) do
		if accessory.IsLayered ~= true and not DYNAMIC_HEAD_ONLY[accessory.AccessoryType] then
			table.insert(kept, accessory)
		end
	end
	description:SetAccessories(kept, true)
	return description
end

local function fetch(player)
	if player.UserId <= 0 then
		outfits[player] = nil -- Studio test players have no avatar
		return
	end
	outfits[player] = false
	local ok, description = pcall(function()
		return Players:GetHumanoidDescriptionFromUserId(player.UserId)
	end)
	if ok and description then
		local stripped
		ok, stripped = pcall(blocky, description)
		outfits[player] = ok and stripped or nil
	else
		outfits[player] = nil
		warn("[AvatarStyle] no avatar for", player.Name, description)
	end
end

-- The default head is the animated one: its shape carries a brow and eye
-- geometry that no texture removes, and a script cannot change a MeshId. So
-- it is hidden, and a classic round head (SpecialMesh "Head") welded in its
-- place carries the skin colour and the face. Accessories still attach to the
-- real Head, and ArmorWear never touches either.
local function plainHead(character)
	local head = character:FindFirstChild("Head")
	if not head then
		return
	end
	local classic = character:FindFirstChild("ClassicHead")
	if not classic then
		classic = Instance.new("Part")
		classic.Name = "ClassicHead"
		classic.Size = head.Size
		classic.CanCollide = false
		classic.CanQuery = false
		classic.CanTouch = false
		classic.Massless = true
		classic.TopSurface = Enum.SurfaceType.Smooth
		classic.BottomSurface = Enum.SurfaceType.Smooth
		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType = Enum.MeshType.Head
		mesh.Scale = Vector3.new(1, 1, 1)
		mesh.Parent = classic
		classic.CFrame = head.CFrame
		local weld = Instance.new("Weld")
		weld.Part0 = head
		weld.Part1 = classic
		weld.Parent = classic
		classic.Parent = character
	end
	classic.Color = head.Color
	head.Transparency = 1
	local controls = head:FindFirstChildOfClass("FaceControls")
	if controls then
		controls:Destroy()
	end
	-- the face (the avatar's classic face, else the default) moves onto it
	local face = head:FindFirstChildOfClass("Decal")
	if face then
		face.Parent = classic
	elseif not classic:FindFirstChildOfClass("Decal") then
		face = Instance.new("Decal")
		face.Name = "face"
		face.Texture = DEFAULT_FACE
		face.Face = Enum.NormalId.Front
		face.Parent = classic
	end
end

local function dress(player, character)
	local humanoid = character:WaitForChild("Humanoid", 10)
	if not humanoid then
		return
	end
	plainHead(character)
	local waited = 0
	while outfits[player] == false and waited < FETCH_WAIT do
		waited += task.wait(0.1)
	end
	local outfit = outfits[player]
	if outfit and character.Parent and player.Character == character then
		local ok, err = pcall(function()
			humanoid:ApplyDescription(outfit:Clone())
		end)
		if not ok then
			warn("[AvatarStyle] could not dress", player.Name, err)
		end
	end
	if character.Parent then
		plainHead(character)
	end
end

local function onPlayer(player)
	player.CanLoadCharacterAppearance = false
	task.spawn(fetch, player)
	player.CharacterAdded:Connect(function(character)
		dress(player, character)
	end)
	if player.Character then
		task.spawn(dress, player, player.Character)
	end
end

Players.PlayerAdded:Connect(onPlayer)
for _, player in ipairs(Players:GetPlayers()) do
	onPlayer(player)
end

Players.PlayerRemoving:Connect(function(player)
	outfits[player] = nil
end)
