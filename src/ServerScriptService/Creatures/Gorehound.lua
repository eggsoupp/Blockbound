--[[
	Gorehound - a skinless pack hound of the Crimson (rig
	Shared.Enemies.VoxelRigs.Gorehound, moves on VoxelMoves).

	BITE (within 6). Rears and snaps: a bleeding bite.
	POUNCE (7-16). Sinks onto its haunches and leaps at you; the hop
	lunge carries it and its landing hurts (EnemyConfig lunge numbers).
	HOWL (any range, once in a while). Sits back and howls: every Gorehound
	near it hits harder for a few seconds and the pack is called in.
]]

local ServerScriptService = game:GetService("ServerScriptService")

local VoxelMoves = require(script.Parent.VoxelMoves)
local Kit = VoxelMoves.Kit

local Tuning = {
	walkSpeed = 13,
	biteReach = 7,
	biteArc = 55,
	biteDamage = 9,
	bleed = { 3, 2, 0.8, "bleed" },
	howlRadius = 45,
	howlBoost = 1.35,
	howlSeconds = 6,
}

local function service()
	return require(ServerScriptService.EnemyService)
end

return VoxelMoves.trait({
	rig = "Gorehound",
	walkSpeed = Tuning.walkSpeed,
	closeTo = 4,
	gap = 0.35,
	moves = {
		{
			name = "bite", range = { 0, 6.5 }, cooldown = 1.3, weight = 3,
			track = 0.25, turnRate = 9,
			events = {
				hit = function(entry)
					local feet = Kit.feet(entry)
					local caught = VoxelMoves.inCone(feet, VoxelMoves.look(entry), Tuning.biteReach, Tuning.biteArc, 6)
					VoxelMoves.hit(entry, caught, Tuning.biteDamage, { dot = Tuning.bleed, hitFx = "bloodHit" })
				end,
			},
		},
		{ name = "pounce", range = { 7, 16 }, cooldown = 5.5, weight = 1.6, lunge = true },
		{
			name = "howl", range = { 0, 40 }, cooldown = 16, weight = 0.6, opener = 3,
			events = {
				howl = function(entry)
					local at = VoxelMoves.point(entry, Vector3.new(0, 30, -24))
					VoxelMoves.fx("burst", "bloodRoar", at, 1.2)
					VoxelMoves.fx("ring", "blood", Kit.feet(entry), 10)
					local Service = service()
					for _, model in ipairs(Service.allOf("Gorehound")) do
						if (model:GetPivot().Position - at).Magnitude <= Tuning.howlRadius and not model:GetAttribute("Howled") then
							model:SetAttribute("Howled", true)
							Service.setDamageScale(model, (Service.damageScaleOf(model) or 1) * Tuning.howlBoost)
							task.delay(Tuning.howlSeconds, function()
								if Service.isAlive(model) then
									Service.setDamageScale(model, (Service.damageScaleOf(model) or 1) / Tuning.howlBoost)
								end
								model:SetAttribute("Howled", nil)
							end)
						end
					end
				end,
			},
		},
	},
})
