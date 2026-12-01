--[[
	Frostfang Wolf - a pale Tundra wolf that hunts in packs at night (rig
	Shared.Enemies.VoxelRigs.FrostfangWolf, moves on VoxelMoves builders).

	BITE (within 6). A chilling bite.
	POUNCE (7-16). A leap at you (the hop lunge).
	HOWL (any range, now and then). Howls the cold up round it: everyone
	near is slowed, and the rest of the pack is called in.
]]

local ServerScriptService = game:GetService("ServerScriptService")

local VoxelMoves = require(script.Parent.VoxelMoves)
local Kit = VoxelMoves.Kit

local howl = VoxelMoves.slam({
	name = "howl", mark = "howl", range = { 0, 40 }, cooldown = 16, weight = 0.6, opener = 3,
	radius = 12, damage = 2, slow = { 0.55, 2.5 },
	burst = "snowGust", burstSize = 1.4, burstHeight = 3, ring = "frost",
})
local howled = howl.events.howl
howl.events.howl = function(entry, active)
	howled(entry, active)
	local target = active.target
	if typeof(target) == "Instance" and target:IsA("Player") then
		require(ServerScriptService.EnemyService).alertPack(entry, target, 50)
	end
end

return VoxelMoves.trait({
	rig = "FrostfangWolf",
	walkSpeed = 13,
	closeTo = 4,
	gap = 0.35,
	moves = {
		VoxelMoves.melee({
			name = "bite", range = { 0, 6 }, cooldown = 1.3, weight = 3, track = 0.25, turnRate = 9,
			reach = 6.5, arc = 50, damage = 8, slow = { 0.75, 1.2 }, hitFx = "frostBite",
		}),
		{ name = "pounce", range = { 7, 16 }, cooldown = 5.5, weight = 1.6, lunge = true },
		howl,
	},
})
