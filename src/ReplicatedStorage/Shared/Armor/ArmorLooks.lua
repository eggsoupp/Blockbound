--[[
	ArmorLooks

	Which voxel pieces an armour item puts on its wearer. The pieces themselves
	(mesh, body part, offset, size) are ArmorMeshes, generated from
	assets/voxel-armor (armor.py -> bundle.py -> make_lua.py); one suit per
	material, two chest pieces, six arm and hand pieces, and four leg pieces.

		ArmorLooks.forItem(itemName) -> suit, pieces   (nil if it has no look)

	`pieces` is a list of ArmorMeshes piece rows. An item names its material by
	its own name: <Material>Armor covers the chest, arms and legs,
	<Material>Greaves the legs. An ItemDefinitions entry may
	say `armorLook = "<Suit>"` to borrow another material's look.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ItemDefinitions = require(ReplicatedStorage:WaitForChild("ItemDefinitions"))
local ArmorMeshes = require(script.Parent:WaitForChild("ArmorMeshes"))

local ArmorLooks = {}

local LEGS = {
	LeftUpperLeg = true, RightUpperLeg = true,
	LeftLowerLeg = true, RightLowerLeg = true,
}
local BODY = table.clone(LEGS)
BODY.UpperTorso = true
BODY.LowerTorso = true
for _, part in ipairs({"RightUpperArm", "RightLowerArm", "RightHand", "LeftUpperArm", "LeftLowerArm", "LeftHand"}) do
	BODY[part] = true
end

-- Suffix -> the body parts it covers.
local KINDS = {
	{ suffix = "Armor", parts = BODY },
	{ suffix = "Greaves", parts = LEGS },
}

local cache = {}

function ArmorLooks.forItem(itemName)
	if type(itemName) ~= "string" then
		return nil
	end
	local hit = cache[itemName]
	if hit ~= nil then
		return hit and hit.suit or nil, hit and hit.pieces or nil
	end

	local definition = ItemDefinitions[itemName]
	local suit, parts
	if definition and definition.classification == "Armor" then
		for _, kind in ipairs(KINDS) do
			local material = string.match(itemName, "^(%u%a-)" .. kind.suffix .. "$")
			if material then
				suit, parts = material, kind.parts
				break
			end
		end
		if type(definition.armorLook) == "string" and not string.match(itemName, "Helmet$") then
			suit = definition.armorLook
			parts = parts or BODY
		end
	end

	local rows = suit and ArmorMeshes.Suits[suit]
	if not rows then
		cache[itemName] = false
		return nil
	end
	local pieces = {}
	for _, row in ipairs(rows) do
		if not parts or parts[row.part] then
			table.insert(pieces, row)
		end
	end
	cache[itemName] = { suit = suit, pieces = pieces }
	return suit, pieces
end

return ArmorLooks
