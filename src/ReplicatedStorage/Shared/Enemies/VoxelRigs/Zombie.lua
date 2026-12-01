--[[
	Zombie (designs/Zombie.pl, ZombieKit; also the rig of FrozenZombie and
	Husk, which only recolour it): an uneven shamble on planted feet, the
	left foot dragging, the right stepping; the body lurching toward the
	dragging side, the arms raised in front and swaying, the head lolling
	and the slack jaw working as it groans.

	  claw  both arms hauled up and back (0-0.35s), raked down at `hit`
	        (0.45s)
	  bite  lunges, arms grasping, jaw gaping, and bites at `hit` (0.55s)
]]

local P = require(script.Parent.Player)
local G = require(script.Parent.Gait)
local add, clip = P.add, P.clip
local V = Vector3.new

local H = 7.8

local walk = G.walker({
	cycle = 2.8, duty = 0.66, lift = 0.32, full = 3, comfort = 0.96,
	limbs = {
		-- The left foot drags (barely lifted); the right steps.
		L = { "LeftThigh", "LeftShin", nil, 1, phase = 0, lift = 0.2 },
		R = { "RightThigh", "RightShin", nil, 1, phase = 0.5, lift = 1.3 },
	},
	sway = 8, twist = 7, chest = "Torso", counter = 5,
	head = "Head", look = { 50, 20 }, nod = 0, breathe = 2,
})

local Zombie = { voxel = 0.2 }
Zombie.setup, Zombie.post = walk.setup, walk.post

function Zombie.base(rig, ctx, out)
	walk.base(rig, ctx, out)
	local t, dt = ctx.t, ctx.dt
	local moving = rig.moving or 0
	local idle = 1 - moving
	local w = rig.w or 0
	-- A lurch toward the dragging side, the shoulders slumped forward.
	add(out, "Root", { 0, 0, 5 + math.sin(w) * 4 * moving, -0.02 * H, 0, 0 })
	add(out, "Torso", { -10 - 4 * moving, 0, -4 })
	-- The head lolls: slow, heavy, one way and back, a jerk now and then.
	local loll = G.wander(t * 0.4, 11)
	local jerk = (math.floor(t / 2.7) % 3 == 0) and math.max(0, 1 - (t % 2.7) / 0.25) or 0
	add(out, "Head", { 10 + loll * 6, loll * 18, 14 + loll * 10 - jerk * 20 })
	-- The jaw hangs and works in a groan.
	local groan = math.max(0, math.sin(t * 0.9 + 1)) ^ 2
	add(out, "Jaw", { -6 - groan * 18 })
	-- Arms raised in front, out of step with each other.
	local sway = function(k) return math.sin(t * 1.1 + k) * 6 + math.sin(w + k) * 8 * moving end
	add(out, "RightUpperArm", { 75 + sway(0), 0, 6 })
	add(out, "LeftUpperArm", { 68 + sway(2), 0, -8 })
	add(out, "RightForearm", { 12 + math.sin(t * 1.7) * 6 })
	add(out, "LeftForearm", { 18 + math.sin(t * 1.7 + 1) * 6 })
	-- A slow tremor through the whole body.
	add(out, "Torso", { 0, G.spring(rig, "tremor", math.sin(t * 9) * 1.2, 3, 0.6, dt), 0 })
end

Zombie.sockets = {
	mouth = { part = "Head", at = V(0, 33.6, -4), pivot = V(0, 31.2, -0.4) },
	hands = { part = "Torso", at = V(0, 22, -8), pivot = V(0, 21, 0) },
}

local REST = {}

Zombie.moves = {
	claw = clip({
		marks = { hit = 0.45 },
		keys = {
			{ 0, REST },
			{ 0.35, { Root = { 8, 0, 0, 0, 0.02 * H, 0.04 * H }, Torso = { 10, 0, 0 }, Head = { -10, 0, 0 }, Jaw = { -30 },
				["*UpperArm"] = { 165, 0, 20 }, ["*Forearm"] = { 50 } }, "io" },
			{ 0.45, { Root = { -12, 0, 0, 0, -0.04 * H, -0.1 * H }, Torso = { -28, 0, 0 }, Head = { 20, 0, 0 }, Jaw = { -10 },
				["*UpperArm"] = { 40, 0, 10 }, ["*Forearm"] = { 10 } }, "snap" },
			{ 0.62, { Root = { -10, 0, 0, 0, -0.04 * H, -0.08 * H }, Torso = { -24, 0, 0 }, Head = { 16, 0, 0 }, Jaw = { -8 },
				["*UpperArm"] = { 30, 0, 10 }, ["*Forearm"] = { 20 } }, "out" },
			{ 1.0, REST, "io" },
		},
	}),
	bite = clip({
		marks = { hit = 0.55 },
		keys = {
			{ 0, REST },
			{ 0.3, { Root = { 6, 0, 0, 0, 0, 0.04 * H }, Torso = { 6, 0, 0 }, Head = { -18, 0, 0 }, Jaw = { -40 },
				["*UpperArm"] = { 100, 0, 30 }, ["*Forearm"] = { 10 } }, "io" },
			{ 0.5, { Root = { -14, 0, 0, 0, -0.03 * H, -0.16 * H }, Torso = { -24, 0, 0 }, Head = { 16, 0, 0 }, Jaw = { -46 },
				["*UpperArm"] = { 95, 0, 6 }, ["*Forearm"] = { 40 } }, "out" },
			{ 0.55, { Root = { -14, 0, 0, 0, -0.03 * H, -0.17 * H }, Torso = { -26, 0, 0 }, Head = { 22, 0, 0 }, Jaw = { 2 },
				["*UpperArm"] = { 90, 0, 2 }, ["*Forearm"] = { 60 } }, "snap" },
			{ 0.75, { Root = { -10, 0, 0, 0, -0.02 * H, -0.12 * H }, Torso = { -20, 0, 0 }, Head = { 14, 20, 20 }, Jaw = { -6 },
				["*UpperArm"] = { 80, 0, 6 }, ["*Forearm"] = { 50 } }, "out" },
			{ 1.1, REST, "io" },
		},
	}),
}

return Zombie
