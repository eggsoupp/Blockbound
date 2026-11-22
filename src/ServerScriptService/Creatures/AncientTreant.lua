--[[
	Ancient Treant - a walking oak, a rare giant of the Plains (and now and
	then the Lush Hollow). Rig Shared.Enemies.VoxelRigs.AncientTreant, moves
	on VoxelMoves.

	ROOTS (6-30). Drives its arms into the ground: roots burst up one after
	another in a line toward you and throw you into the air.
	SWEEP (within 12). A wide sweep of a branch arm.
	ACORNS (10-36). Shakes its crown: three acorns (a Blender mesh,
	VfxMeshes EnemyAcorn) lobbed onto you, bursting where they land.
	STOMP (within 9). Stamps a root foot: a shockwave, roots round it.
]]

local VoxelMoves = require(script.Parent.VoxelMoves)
local Kit = VoxelMoves.Kit
local V = Vector3.new

local Tuning = {
	rootFrom = 4,
	rootStep = 3.2,
	rootReach = 30,
	rootRadius = 3,
	rootDamage = 14,
	rootDelay = 0.07,
	rootLift = 55,
}

-- Roots burst up along the ground from in front of it toward where you
-- stood, one after another; each player is thrown once.
local function rootLine(entry, active)
	local feet = Kit.feet(entry)
	local aim = VoxelMoves.aimOf(entry, active)
	local flat = Vector3.new(aim.X - feet.X, 0, aim.Z - feet.Z)
	local dir = if flat.Magnitude > 0.5 then flat.Unit else VoxelMoves.look(entry)
	local reach = math.clamp(flat.Magnitude + 4, 10, Tuning.rootReach)
	local struck = {}
	local i = 0
	for d = Tuning.rootFrom, reach, Tuning.rootStep do
		i += 1
		task.delay(i * Tuning.rootDelay, function()
			if not entry.model.Parent then
				return
			end
			local p = VoxelMoves.ground(feet + dir * d)
			VoxelMoves.fx("spike", "wood", p, 4.5)
			VoxelMoves.fx("burst", "rootErupt", p, 0.45)
			local caught = {}
			for _, player in ipairs(VoxelMoves.inCircle(p, Tuning.rootRadius, 7)) do
				if not struck[player] then
					struck[player] = true
					table.insert(caught, player)
				end
			end
			VoxelMoves.hit(entry, caught, Tuning.rootDamage, { knock = { from = p, speed = 10, lift = Tuning.rootLift } })
		end)
	end
end

return VoxelMoves.trait({
	rig = "AncientTreant",
	walkSpeed = 6,
	closeTo = 9,
	gap = 0.9,
	moves = {
		{
			name = "roots", range = { 6, 30 }, cooldown = 7, weight = 1.5, track = 0.7, turnRate = 2,
			start = function(entry)
				VoxelMoves.fx("cast", "leaf", entry.model, "AncientTreant", "face", 0.8)
			end,
			events = {
				plunge = function(entry)
					VoxelMoves.fx("burst", "rootErupt", VoxelMoves.ahead(entry, 7), 1.4)
					VoxelMoves.fx("shake", Kit.feet(entry), 0.7, 40)
				end,
				erupt = rootLine,
			},
		},
		VoxelMoves.melee({
			name = "sweep", range = { 0, 12 }, cooldown = 3.5, weight = 2, track = 0.35, turnRate = 3,
			reach = 12, arc = 100, damage = 16, knock = { 55, 25 },
			arcFx = "jade", arcHeight = 5, burst = "leafBurst", burstSize = 1.3,
		}),
		VoxelMoves.shot({
			name = "acorns", marks = { "a1", "a2", "a3" }, range = { 10, 36 }, cooldown = 5.5, weight = 1.4,
			track = 0.6, turnRate = 3, from = V(0, 90, -6), flight = 1.1, gravity = 60, spread = 5,
			style = "acorn", radius = 4, damage = 9, knock = { 20, 20 },
			burst = "acornBurst", burstSize = 1.2, ring = "wood",
		}),
		VoxelMoves.slam({
			name = "stomp", range = { 0, 9 }, cooldown = 6, weight = 1.2, track = 0.4, turnRate = 3,
			ahead = 0, radius = 9, damage = 15, knock = { 30, 45 }, shake = 1.0,
			burst = "rootErupt", burstSize = 1.6, ring = "jade", spikes = { "wood", 7, 4 },
		}),
	},
})
