--[[
	Frost Titan - a giant of rock and glacier ice, rare in the Tundra and
	out more in a blizzard. Rig Shared.Enemies.VoxelRigs.FrostTitan, moves
	on VoxelMoves.

	SMASH (within 12). The glacier club comes down in front of it; an ice
	wave then runs out along the ground, spikes bursting up one after
	another, throwing and chilling.
	HAIL (10-40). Raises the club to the sky: a ring marks where you stand
	(and spots round you), icicles fall on the marks a moment later.
	ROAR (within 18). A freezing breath that follows you: steady damage and
	a heavy slow.
	STOMP (within 8). Stamps: a shockwave with ice spikes round it.
]]

local VoxelMoves = require(script.Parent.VoxelMoves)
local Kit = VoxelMoves.Kit

local Tuning = {
	waveFrom = 9,
	waveTo = 27,
	waveStep = 3,
	waveRadius = 3,
	waveDamage = 10,
	hailRange = 40,
	hailExtra = 4,
	hailRadius = 3,
	hailDamage = 9,
	hailWarning = 0.55,
}

local function iceWave(entry)
	local feet = Kit.feet(entry)
	local dir = VoxelMoves.look(entry)
	local struck = {}
	local i = 0
	for d = Tuning.waveFrom, Tuning.waveTo, Tuning.waveStep do
		i += 1
		task.delay(i * 0.06, function()
			if not entry.model.Parent then
				return
			end
			local p = VoxelMoves.ground(feet + dir * d)
			VoxelMoves.fx("spike", "frost", p, 4)
			local caught = {}
			for _, player in ipairs(VoxelMoves.inCircle(p, Tuning.waveRadius, 7)) do
				if not struck[player] then
					struck[player] = true
					table.insert(caught, player)
				end
			end
			VoxelMoves.hit(entry, caught, Tuning.waveDamage, { knock = { from = p, speed = 8, lift = 45 }, slow = { 0.6, 1.5 } })
		end)
	end
end

local function hail(entry, active)
	local center = VoxelMoves.ground(VoxelMoves.aimOf(entry, active))
	local spots = {}
	for _, player in ipairs(VoxelMoves.inCircle(Kit.feet(entry), Tuning.hailRange, 20)) do
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		if root then
			table.insert(spots, VoxelMoves.ground(root.Position))
		end
	end
	for _ = 1, Tuning.hailExtra do
		local a = math.random() * math.pi * 2
		local r = 3 + math.random() * 7
		table.insert(spots, VoxelMoves.ground(center + Vector3.new(math.cos(a) * r, 0, math.sin(a) * r)))
	end
	for i, p in ipairs(spots) do
		VoxelMoves.fx("mark", "frost", p, Tuning.hailRadius, Tuning.hailWarning + 0.2)
		task.delay(Tuning.hailWarning + i * 0.08, function()
			if not entry.model.Parent then
				return
			end
			VoxelMoves.fx("fall", "frost", p)
			task.delay(0.32, function()
				VoxelMoves.hit(entry, VoxelMoves.inCircle(p, Tuning.hailRadius, 7), Tuning.hailDamage, { slow = { 0.7, 1 } })
			end)
		end)
	end
end

local smash = VoxelMoves.slam({
	name = "smash", range = { 0, 12 }, cooldown = 5, weight = 2, track = 0.65, turnRate = 2.5,
	ahead = 9, radius = 6, damage = 16, knock = { 20, 50 }, shake = 1.2,
	burst = "snowBoulder", burstSize = 1.5, ring = "frost",
})
smash.events.wave = iceWave

return VoxelMoves.trait({
	rig = "FrostTitan",
	walkSpeed = 6,
	closeTo = 9,
	gap = 0.9,
	moves = {
		smash,
		{
			name = "hail", range = { 10, 40 }, cooldown = 9, weight = 1.2, opener = 4, track = 0.6,
			start = function(entry)
				VoxelMoves.fx("cast", "frost", entry.model, "FrostTitan", "clubTip", 1.4)
			end,
			events = { call = hail },
		},
		VoxelMoves.stream({
			name = "roar", range = { 0, 18 }, cooldown = 7, weight = 1.2, track = 2.2, turnRate = 1.4,
			reach = 18, arc = 32, damage = 3, every = 0.3, slow = { 0.5, 1.5 },
			fx = { "frost", "mouth" },
		}),
		VoxelMoves.slam({
			name = "stomp", range = { 0, 8 }, cooldown = 5, weight = 1.3, track = 0.3,
			ahead = 0, radius = 9, damage = 13, knock = { 30, 45 }, shake = 1.0,
			burst = "snowBoulder", burstSize = 1.4, ring = "frost", spikes = { "frost", 8, 4 },
		}),
	},
})
