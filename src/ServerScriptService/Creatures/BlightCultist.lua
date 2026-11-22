--[[
	Blight Cultist - a masked caster of the Corruption (rig
	Shared.Enemies.VoxelRigs.BlightCultist, moves on VoxelMoves). Keeps its
	distance (Temperaments style "kiter").

	CURSE (6-34). A bolt from the staff's eye: it curses, hurting over time.
	ERUPTION (6-30). Marks the ground under you, then the blight erupts
	there a moment later: step out of the circle.
	SUMMON (any range, rarely). Raises two zombie rats out of the ground,
	never more than three of its own about at once.
]]

local ServerScriptService = game:GetService("ServerScriptService")

local VoxelMoves = require(script.Parent.VoxelMoves)
local Kit = VoxelMoves.Kit
local V = Vector3.new

local Tuning = {
	walkSpeed = 8,
	boltSpeed = 46,
	boltDamage = 7,
	curse = { 4, 2, 0.8, "curse" },
	eruptRadius = 5,
	eruptDamage = 15,
	fieldSeconds = 3,
	fieldDamage = 2,
	summonCount = 2,
	summonCap = 3,
}

local function service()
	return require(ServerScriptService.EnemyService)
end

return VoxelMoves.trait({
	rig = "BlightCultist",
	walkSpeed = Tuning.walkSpeed,
	closeTo = 10,
	band = 12,
	gap = 0.8,
	moves = {
		{
			name = "curse", range = { 6, 34 }, cooldown = 2.6, weight = 2.2,
			track = 0.6, turnRate = 5,
			start = function(entry)
				VoxelMoves.fx("cast", "blight", entry.model, "BlightCultist", "staffTip", 0.6)
			end,
			events = {
				fire = function(entry, move)
					local from = VoxelMoves.point(entry, V(7.5, 43, -12))
					local goal = VoxelMoves.aimOf(entry, move) + Vector3.new(0, 1.2, 0)
					VoxelMoves.fx("burst", "blightCast", from, 0.8)
					VoxelMoves.projectile({
						origin = from, velocity = (goal - from).Unit * Tuning.boltSpeed, gravity = 0,
						radius = 2.2, maxLife = 1.4, style = "curseBolt",
						onHit = function(at, players)
							VoxelMoves.fx("burst", "curseHit", at, 1)
							VoxelMoves.hit(entry, players, Tuning.boltDamage, { dot = Tuning.curse })
						end,
					})
				end,
			},
		},
		{
			name = "eruption", range = { 6, 30 }, cooldown = 7, weight = 1.3,
			start = function(entry)
				VoxelMoves.fx("cast", "blight", entry.model, "BlightCultist", "staffTip", 1.3)
			end,
			events = {
				mark = function(entry, move)
					move.spot = VoxelMoves.ground(VoxelMoves.aimOf(entry, move))
					VoxelMoves.fx("mark", "blight", move.spot, Tuning.eruptRadius, 1.0)
				end,
				burst = function(entry, move)
					local at = move.spot or VoxelMoves.ground(VoxelMoves.aimOf(entry, move))
					VoxelMoves.fx("pillar", "blight", at, Tuning.eruptRadius)
					VoxelMoves.fx("spike", "blight", at, Tuning.eruptRadius)
					VoxelMoves.fx("shake", at, 0.5, 30)
					VoxelMoves.hit(entry, VoxelMoves.inCircle(at, Tuning.eruptRadius, 7), Tuning.eruptDamage, {
						knock = { from = at, speed = 10, lift = 55 },
					})
					VoxelMoves.zone(entry, at, Tuning.eruptRadius, Tuning.fieldSeconds, 0.5, Tuning.fieldDamage, "blightField")
				end,
			},
		},
		{
			name = "summon", range = { 0, 40 }, cooldown = 18, weight = 0.7, opener = 6,
			when = function(entry)
				local alive = 0
				for model in pairs(entry.summons or {}) do
					if service().isAlive(model) then
						alive += 1
					else
						entry.summons[model] = nil
					end
				end
				return alive < Tuning.summonCap
			end,
			start = function(entry)
				VoxelMoves.fx("cast", "blight", entry.model, "BlightCultist", "mask", 0.9)
			end,
			events = {
				call = function(entry)
					local Service = service()
					entry.summons = entry.summons or {}
					local feet = Kit.feet(entry)
					for i = 1, Tuning.summonCount do
						local a = math.random() * math.pi * 2
						local at = VoxelMoves.ground(feet + Vector3.new(math.cos(a), 0, math.sin(a)) * 5)
						VoxelMoves.fx("burst", "moleErupt", at, 0.6)
						VoxelMoves.fx("burst", "blightCast", at, 1)
						local model = Service.spawn("ZombieRat", at)
						if model then
							entry.summons[model] = true
							-- As hard as the place its caller lives in.
							Service.setTier(model, entry.tier)
						end
					end
				end,
			},
		},
	},
})
