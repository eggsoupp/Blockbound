--[[
	Goblin (assets/voxel-enemies/source/designs/Goblin.pl, GoblinKit): a quick,
	hunched scurry on planted feet, the big head held up and twitching from
	one glance to the next, the ears flopping with every step, the cleaver
	carried ready in the right fist.

	  slash   cleaver hoisted over the shoulder (0-0.22s), hopped in and
	          chopped down at `hit` (0.32s)
	  pounce  crouches, leaps in between `go` and `stop`, lands in a squat

	GoblinBomber shares this body (and these helpers through Goblin.body).
]]

local P = require(script.Parent.Player)
local B = require(script.Parent.Biped)
local G = require(script.Parent.Gait)
local add, clip = P.add, P.clip
local V = Vector3.new

local H = 5.1

local Goblin = {}

-- The shared goblin body: walk config and its idle personality.
function Goblin.config(weaponReady: boolean)
	local cfg = {
		voxel = 0.2, height = H,
		legs = { L = { "LeftThigh", "LeftShin" }, R = { "RightThigh", "RightShin" } },
		cycle = 2.0, duty = 0.55, lift = 0.45, full = 6, sway = 5, twist = 10, counter = 12, nod = 4,
		chest = "Torso", head = "Head", look = { 70, 30 },
		arms = { L = { "LeftUpperArm", "LeftForearm" }, R = { "RightUpperArm", "RightForearm" } },
		swing = 30, bend = 22, outward = 7,
	}
	function cfg.extra(rig, ctx, out)
		local moving = rig.moving or 0
		local idle = 1 - moving
		local t, dt = ctx.t, ctx.dt
		-- Hunched, the head kept up to see over its nose; lower when running.
		add(out, "Torso", { -12 - 8 * moving, 0, 0 })
		add(out, "Head", { 12 + 6 * moving, 0, 0 })
		add(out, "Root", { 0, 0, 0, 0, -0.05 * H * moving, 0 })
		-- Twitchy: the head snaps to a new glance every 1.3s or so.
		local beat = math.floor(t / 1.3 + (rig.seed or 0))
		local pick = ((beat * 7919) % 17) / 17 - 0.5
		add(out, "Head", { 0, G.spring(rig, "glance", pick * 80 * idle, 6, 0.7, dt), G.spring(rig, "tilt", pick * 18 * idle, 4, 0.6, dt) })
		-- Ears: droop a little, bounce with the steps and the body's rise and fall.
		local bob = G.spring(rig, "ears", (rig.height or 0) * 30 + math.sin((rig.w or 0) * 2) * moving + math.sin(t * 1.9) * 0.15 * idle, 2.4, 0.3, dt)
		add(out, "RightEar", { 0, -6 * moving, -8 + bob * 16 })
		add(out, "LeftEar", { 0, 6 * moving, 8 - bob * 16 })
		if weaponReady then
			-- The cleaver carried high and ready, bobbing with the stride.
			add(out, "RightUpperArm", { 22 + math.sin((rig.w or 0)) * 6 * moving, 0, 4 })
			add(out, "RightForearm", { 34 })
		end
	end
	return cfg
end

local cfg = Goblin.config(true)
local spec = B.make(cfg)
Goblin.setup, Goblin.base, Goblin.post, Goblin.voxel = spec.setup, spec.base, spec.post, spec.voxel

Goblin.sockets = {
	blade = { part = "Cleaver", at = V(5.6, 8, -8), pivot = V(5.6, 8.4, -1.4) },
	head = { part = "Head", at = V(0, 22, -5), pivot = V(0, 18.8, -0.4) },
}

local REST = {}

-- A crouch, a leap and a landing, for any goblin (`arms` = pose while airborne).
function Goblin.pounce(arms)
	local air = {
		Root = { -18, 0, 0, 0, 0.12 * H, 0 }, Torso = { -10, 0, 0 }, Head = { 20, 0, 0 },
		["*Thigh"] = { 60 }, ["*Shin"] = { -90 },
	}
	for k, v in pairs(arms) do air[k] = v end
	return clip({
		marks = { go = 0.3, stop = 0.62 },
		keys = {
			{ 0, REST },
			{ 0.28, { Root = { -14, 0, 0, 0, -0.14 * H, 0.04 * H }, Torso = { -18, 0, 0 }, Head = { 24, 0, 0 },
				["*UpperArm"] = { -30, 0, 20 }, ["*Forearm"] = { 40 } }, "io" },
			{ 0.38, air, "snap" },
			{ 0.6, air, "lin" },
			{ 0.68, { Root = { -10, 0, 0, 0, -0.16 * H, -0.04 * H }, Torso = { -16, 0, 0 }, Head = { 18, 0, 0 },
				["*UpperArm"] = { 40, 0, 30 }, ["*Forearm"] = { 30 } }, "in" },
			{ 1.0, REST, "io" },
		},
	})
end

Goblin.moves = {
	slash = clip({
		marks = { hit = 0.32 },
		keys = {
			{ 0, REST },
			{ 0.22, {
				Root = { 6, -14, 0, 0.02 * H, 0.04 * H, 0.05 * H },
				Torso = { 6, -22, -4 }, Head = { 4, 16, 0 },
				RightUpperArm = { 150, 0, 30 }, RightForearm = { 70 }, Cleaver = { -30 },
				LeftUpperArm = { 30, 0, -20 }, LeftForearm = { 30 },
			}, "io" },
			{ 0.32, {
				Root = { -12, 12, 0, -0.02 * H, -0.06 * H, -0.14 * H },
				Torso = { -24, 18, 4 }, Head = { 18, -10, 0 },
				RightUpperArm = { 40, 0, 8 }, RightForearm = { 6 }, Cleaver = { 10 },
				LeftUpperArm = { -20, 0, -30 }, LeftForearm = { 20 },
			}, "snap" },
			{ 0.46, {
				Root = { -10, 10, 0, -0.02 * H, -0.05 * H, -0.12 * H },
				Torso = { -20, 16, 4 }, Head = { 16, -8, 0 },
				RightUpperArm = { 34, 0, 8 }, RightForearm = { 10 }, Cleaver = { 6 },
				LeftUpperArm = { -16, 0, -26 }, LeftForearm = { 20 },
			}, "out" },
			{ 0.75, REST, "io" },
		},
	}),
	pounce = Goblin.pounce({ RightUpperArm = { 160, 0, 20 }, RightForearm = { 50 }, LeftUpperArm = { 120, 0, -40 }, LeftForearm = { 20 } }),
}

return Goblin
