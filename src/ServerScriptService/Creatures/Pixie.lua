--[[
	Pixie - tiny Hallow fairies by day. Rig Shared.Enemies.VoxelRigs.Pixie;
	Temperaments "kiter".

	SPARKLE (6-26). Flicks a spark from its wand.
	DUST (within 8). Twirls, scattering dust: anyone near is dazzled.
]]

local VoxelMoves = require(script.Parent.VoxelMoves)
local Kit = VoxelMoves.Kit
local V = Vector3.new

local Tuning = {
	dustRadius = 7,
	dustDamage = 3,
	dazzleSeconds = 0.9,
}

return VoxelMoves.trait({
	rig = "Pixie",
	walkSpeed = 11,
	closeTo = 6,
	band = 10,
	gap = 0.6,
	moves = {
		VoxelMoves.shot({
			name = "sparkle", range = { 6, 26 }, cooldown = 2.6, weight = 2, track = 0.5, turnRate = 5,
			from = V(2.4, 18.8, -1.7), speed = 42, style = "pixieBolt", damage = 5, burst = "pixieDust",
		}),
		{
			name = "dust", range = { 0, 8 }, cooldown = 6, weight = 1, track = 0.2,
			events = {
				hit = function(entry)
					local feet = Kit.feet(entry)
					VoxelMoves.fx("burst", "pixieDust", feet + Vector3.yAxis * 3, 1.6)
					local caught = VoxelMoves.inCircle(feet, Tuning.dustRadius, 8)
					for _, player in ipairs(caught) do
						VoxelMoves.fxTo(player, "dazzle", Tuning.dazzleSeconds)
					end
					VoxelMoves.hit(entry, caught, Tuning.dustDamage)
				end,
			},
		},
	},
})
