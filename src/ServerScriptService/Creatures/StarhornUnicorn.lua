--[[
	Starhorn Unicorn - the Hallow's horse (rig
	Shared.Enemies.VoxelRigs.StarhornUnicorn, moves on VoxelMoves).

	CHARGE (10-38). Horn down, it gallops straight through, leaving a
	rainbow trail and flinging anyone it runs into.
	REAR (within 9). Rears and crashes down: a prism shockwave.
	STARS (8-34). Three flicks of the head, each throwing a star from the
	horn.
]]

local VoxelMoves = require(script.Parent.VoxelMoves)
local Kit = VoxelMoves.Kit
local V = Vector3.new

local Tuning = {
	walkSpeed = 11,
	chargeSpeed = 36,
	chargeDamage = 14,
	rearRadius = 8,
	rearDamage = 13,
	starSpeed = 50,
	starDamage = 7,
}

local function star(entry, move, spread)
	local from = VoxelMoves.point(entry, V(0, 64, -33))
	local goal = VoxelMoves.aimOf(entry, move) + Vector3.new(spread, 1.5, 0)
	VoxelMoves.projectile({
		origin = from, velocity = (goal - from).Unit * Tuning.starSpeed, gravity = 0,
		radius = 2.2, maxLife = 1.3, style = "starBolt",
		onHit = function(at, players)
			VoxelMoves.fx("burst", "prismHit", at, 1)
			VoxelMoves.hit(entry, players, Tuning.starDamage)
		end,
	})
end

return VoxelMoves.trait({
	rig = "StarhornUnicorn",
	walkSpeed = Tuning.walkSpeed,
	closeTo = 7,
	gap = 0.6,
	moves = {
		{
			name = "charge", range = { 10, 38 }, cooldown = 7, weight = 1.6,
			track = 0.65, turnRate = 3,
			start = function(entry)
				VoxelMoves.fx("cast", "prism", entry.model, "StarhornUnicorn", "hornTip", 0.7)
			end,
			events = {
				go = function(entry)
					VoxelMoves.fx("trail", "prismCharge", entry.model, "StarhornUnicorn", "chest", 1.1)
				end,
			},
			tick = function(entry, move, t, dt)
				local marks = move.clip.marks
				if t >= marks.go and t < marks.stop and not move.stopped then
					if not VoxelMoves.rush(entry, Tuning.chargeSpeed, dt) then
						move.stopped = true
						VoxelMoves.fx("burst", "prismStomp", VoxelMoves.point(entry, V(0, 30, -24)), 1)
					end
					local front = VoxelMoves.point(entry, V(0, 30, -26))
					for _, player in ipairs(VoxelMoves.inCircle(front, 6, 9)) do
						if not move.hitSet[player] then
							move.hitSet[player] = true
							VoxelMoves.fx("burst", "prismHit", front, 1.2)
							VoxelMoves.hit(entry, { player }, Tuning.chargeDamage, {
								knock = { from = Kit.feet(entry), speed = 70, lift = 45 },
							})
						end
					end
				end
			end,
		},
		{
			name = "rear", range = { 0, 9 }, cooldown = 6, weight = 1.4,
			events = {
				hit = function(entry)
					local at = VoxelMoves.ground(VoxelMoves.ahead(entry, 4))
					VoxelMoves.fx("burst", "prismStomp", at, 1.3)
					VoxelMoves.fx("ring", "prism", at, Tuning.rearRadius)
					VoxelMoves.fx("shake", at, 0.7, 40)
					VoxelMoves.hit(entry, VoxelMoves.inCircle(at, Tuning.rearRadius, 6), Tuning.rearDamage, {
						knock = { from = at, speed = 40, lift = 40 },
					})
				end,
			},
		},
		{
			name = "stars", range = { 8, 34 }, cooldown = 5, weight = 1.6,
			track = 1.0, turnRate = 4,
			start = function(entry)
				VoxelMoves.fx("cast", "prism", entry.model, "StarhornUnicorn", "hornTip", 1)
			end,
			events = {
				b1 = function(entry, move) star(entry, move, -3) end,
				b2 = function(entry, move) star(entry, move, 3) end,
				b3 = function(entry, move) star(entry, move, 0) end,
			},
		},
	},
})
