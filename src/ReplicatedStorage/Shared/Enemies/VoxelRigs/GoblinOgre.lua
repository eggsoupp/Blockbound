--[[
	Goblin Ogre (designs/GoblinOgre.pl): the brute that walks with a goblin
	pack. A slow, heavy, rolling gait on planted feet, the great belly
	swaying, the small head thrust forward; the club hangs low in the right
	fist and drags; standing, it heaves deep breaths and shifts its weight.

	  smash  club hauled overhead in both hands (0-0.75s), brought down at
	         `hit` (0.95s), held in the dirt, hauled back up
	  sweep  wound out to the right (0-0.4s), swept across at `hit` (0.55s)
	  stomp  rears back on its left leg, the right knee high (0-0.6s),
	         stamps at `hit` (0.78s)
]]

local P = require(script.Parent.Player)
local B = require(script.Parent.Biped)
local G = require(script.Parent.Gait)
local add, clip = P.add, P.clip
local V = Vector3.new

local H = 11.3
local cfg = {
	voxel = 0.2, height = H,
	legs = { L = { "LeftThigh", "LeftShin" }, R = { "RightThigh", "RightShin" } },
	cycle = 5.2, duty = 0.64, lift = 0.6, full = 4, sway = 7, twist = 6, counter = 8, nod = 2,
	chest = "Torso", head = "Head", look = { 45, 20 },
	arms = { L = { "LeftUpperArm", "LeftForearm" }, R = { "RightUpperArm", "RightForearm" } },
	swing = 14, bend = 10, outward = 5,
}
function cfg.extra(rig, ctx, out)
	local moving = rig.moving or 0
	local idle = 1 - moving
	local t, dt = ctx.t, ctx.dt
	local w = rig.w or 0
	-- Heavy breaths, the weight shifting foot to foot when it stands.
	local breath = math.sin(t * 1.1)
	local shift = G.wander(t * 0.25, 5)
	add(out, "Torso", { -6 + breath * 3 * idle, shift * 4 * idle, shift * 3 * idle })
	add(out, "Head", { 8 - breath * 2 * idle, 0, 0 })
	add(out, "Root", { 0, 0, shift * 2 * idle, shift * 0.04 * H * idle, breath * 0.006 * H * idle, 0 })
	-- The belly rolls a beat behind each step.
	add(out, "Torso", { 0, 0, G.spring(rig, "belly", math.sin(w) * 5 * moving, 2, 0.4, dt) })
	-- The club arm hangs heavy, swinging less, the club dragging back.
	add(out, "RightUpperArm", { -6 * moving, 0, 4 })
	add(out, "Club", { -8 * moving + math.sin(w * 2) * 3 * moving })
end

local Ogre = B.make(cfg)
Ogre.voxel = 0.2

Ogre.sockets = {
	club = { part = "Club", at = V(16.2, 9.6, -24), pivot = V(16.2, 16.6, -2.6) },
	mouth = { part = "Head", at = V(0, 45.6, -12), pivot = V(0, 44, -3.4) },
}

local REST = {}

local RAISED = {
	Root = { 12, 0, 0, 0, 0.03 * H, 0.04 * H }, Torso = { 16, 0, 0 }, Head = { -10, 0, 0 },
	RightUpperArm = { 170, -10, 10 }, RightForearm = { 50 }, Club = { -20 },
	LeftUpperArm = { 165, 30, -10 }, LeftForearm = { 60 },
}
local SMASHED = {
	Root = { -14, 0, 0, 0, -0.08 * H, -0.1 * H }, Torso = { -30, 0, 0 }, Head = { 20, 0, 0 },
	RightUpperArm = { 40, -10, 0 }, RightForearm = { 0 }, Club = { 30 },
	LeftUpperArm = { 40, 20, 0 }, LeftForearm = { 10 },
}

Ogre.moves = {
	smash = clip({
		marks = { hit = 0.95 },
		keys = {
			{ 0, REST },
			{ 0.7, RAISED, "io" },
			{ 0.82, RAISED, "lin" },
			{ 0.95, SMASHED, "in" },
			{ 1.35, SMASHED, "lin" },
			{ 1.9, REST, "io" },
		},
		extra = function(out, t)
			-- A strain at the top of the swing.
			if t > 0.6 and t < 0.85 then
				add(out, "Torso", { math.sin(t * 50) * 1.5 })
			end
		end,
	}),

	sweep = clip({
		marks = { hit = 0.55 },
		keys = {
			{ 0, REST },
			{ 0.4, { Root = { 0, -20, 0 }, Torso = { 4, -40, 0 }, Head = { 0, 24, 0 },
				RightUpperArm = { 85, -70, 0 }, RightForearm = { 20 }, Club = { -10 },
				LeftUpperArm = { 20, 0, -30 } }, "io" },
			{ 0.55, { Root = { -4, 24, 0, 0, -0.02 * H, -0.05 * H }, Torso = { -8, 40, 0 }, Head = { 6, -20, 0 },
				RightUpperArm = { 80, 50, 0 }, RightForearm = { 6 }, Club = { 0 },
				LeftUpperArm = { 10, 0, -40 } }, "snap" },
			{ 0.75, { Root = { -4, 30, 0, 0, -0.02 * H, -0.05 * H }, Torso = { -8, 46, 0 }, Head = { 6, -22, 0 },
				RightUpperArm = { 72, 72, 0 }, RightForearm = { 14 }, Club = { 4 },
				LeftUpperArm = { 10, 0, -40 } }, "out" },
			{ 1.2, REST, "io" },
		},
	}),

	stomp = clip({
		marks = { hit = 0.78 },
		keys = {
			{ 0, REST },
			{ 0.6, { Root = { 8, 0, -8, -0.05 * H, 0.03 * H, 0 }, Torso = { 6, 0, -6 }, Head = { -6, 0, 0 },
				RightThigh = { 85 }, RightShin = { -70 },
				["*UpperArm"] = { 30, 0, 50 }, ["*Forearm"] = { 30 } }, "io" },
			{ 0.78, { Root = { -8, 0, 4, 0, -0.07 * H, -0.03 * H }, Torso = { -18, 0, 4 }, Head = { 14, 0, 0 },
				RightThigh = { 10 }, RightShin = { -20 },
				["*UpperArm"] = { 10, 0, 40 }, ["*Forearm"] = { 20 } }, "snap" },
			{ 1.0, { Root = { -6, 0, 2, 0, -0.06 * H, -0.02 * H }, Torso = { -14, 0, 2 }, Head = { 10, 0, 0 },
				RightThigh = { 10 }, RightShin = { -20 } }, "out" },
			{ 1.4, REST, "io" },
		},
	}),
}

return Ogre
