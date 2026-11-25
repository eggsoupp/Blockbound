--[[
	Skeleton Warrior - walks the Plains at night behind a round shield with a
	notched sword (rig Shared.Enemies.VoxelRigs.SkeletonWarrior).

	SLASH (within 6). The sword raised over the shoulder and cut down across.
	BASH (within 5). The shield shoved into you: a hard knock back.
	Blows from in front glance off the shield: it takes a third less.
]]

local VoxelMoves = require(script.Parent.VoxelMoves)
local CreatureKit = require(script.Parent.CreatureKit)

return VoxelMoves.trait({
	rig = "SkeletonWarrior",
	walkSpeed = 7.5,
	closeTo = 4,
	gap = 0.6,
	moves = {
		VoxelMoves.melee({
			name = "slash", range = { 0, 6 }, cooldown = 1.8, weight = 2.2, track = 0.3, turnRate = 6,
			reach = 6.5, arc = 60, damage = 10, arcFx = "dust", burst = "clang",
		}),
		VoxelMoves.melee({
			name = "bash", range = { 0, 5 }, cooldown = 4, weight = 1, track = 0.3, turnRate = 6,
			reach = 5.5, arc = 45, damage = 7, knock = { 50, 16 }, burst = "clang",
		}),
	},
	-- The shield: anything dealt from in front of it is cut by a third.
	guard = function(entry, amount, dealer)
		local character = typeof(dealer) == "Instance" and dealer:IsA("Player") and dealer.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if not root then
			return 1
		end
		local toward = CreatureKit.flat(root.Position - CreatureKit.feet(entry))
		if toward:Dot(CreatureKit.flat(entry.facing or Vector3.new(0, 0, -1))) > 0.5 then
			return 0.67
		end
		return 1
	end,
})
