--[[
	Pinky Demon (assets/voxel-enemies/source/designs/PinkyDemon.pl, rebuilt
	2026-11-24): a knuckle-walker. The great head-body rolls over its arms,
	which plant on the knuckles ahead; the short legs push from behind. The
	jaw hangs and chews; standing, it heaves, and every so often the maw
	gapes in a silent snarl and the body shudders.

	Moves (Pose, timed by Creatures.PinkyDemon: poundWindup 0.9, punchWindup
	0.5):
	  pound  rears up, both fists raised high and the jaw roaring open,
	         hammered into the ground at 0.9s
	  punch  the right fist drawn back and thrown at 0.5s
]]

local P = require(script.Parent.Player)
local G = require(script.Parent.Gait)
local add, clip = P.add, P.clip

local Demon = { voxel = 0.2 }

local walk = G.walker({
	cycle = 4.8, duty = 0.6, lift = 0.5, full = 4, comfort = 0.95,
	limbs = {
		LeftLeg = { "LeftThigh", "LeftShin", nil, 1, phase = 0, lift = 0.8 },
		RightArm = { "RightUpperArm", "RightForearm", nil, -1, phase = 0.25, front = true, lift = 1.4 },
		RightLeg = { "RightThigh", "RightShin", nil, 1, phase = 0.5, lift = 0.8 },
		LeftArm = { "LeftUpperArm", "LeftForearm", nil, -1, phase = 0.75, front = true, lift = 1.4 },
	},
	sway = 5, twist = 6, chest = "Body", counter = 8, breathe = 2.6,
})
Demon.setup, Demon.post = walk.setup, walk.post

function Demon.base(rig, ctx, out)
	walk.base(rig, ctx, out)
	local t, dt = ctx.t, ctx.dt
	local moving = rig.moving or 0
	local idle = 1 - moving
	local w = rig.w or 0
	-- The body rolls over whichever arm carries it.
	local roll = math.sin(w - math.pi * 0.5)
	add(out, "Body", { -4 * moving, 0, roll * 6 * moving })
	-- Turning the whole head-body toward the nearest player a little.
	local yaw, pitch = G.look(rig, ctx, "Body", 25, 10, 0.6)
	add(out, "Body", { pitch * 0.5, yaw, 0 })
	-- The jaw hangs and chews; now and then a silent snarl and a shudder.
	local chew = math.max(0, math.sin(t * 2.1)) * 6
	local beat = (t + (rig.seed or 0) * 4) % 6.5
	local snarl = if beat < 0.9 then math.sin(beat / 0.9 * math.pi) else 0
	snarl = G.spring(rig, "snarl", snarl * idle, 4, 0.6, dt)
	add(out, "Jaw", { -5 - chew - snarl * 26 })
	add(out, "Body", { snarl * 6 + math.sin(t * 40) * snarl * 1.2, 0, 0 })
end

local REST = {}

Demon.moves = {
	pound = clip({
		keys = {
			{ 0, REST },
			{ 0.55, {
				Root = { 26, 0, 0, 0, 0.6, 0.6 }, Body = { 14, 0, 0 }, Jaw = { -36 },
				["*UpperArm"] = { 165, 0, 18 }, ["*Forearm"] = { 40 },
			}, "io" },
			{ 0.78, {
				Root = { 30, 0, 0, 0, 0.7, 0.7 }, Body = { 16, 0, 0 }, Jaw = { -40 },
				["*UpperArm"] = { 175, 0, 12 }, ["*Forearm"] = { 55 },
			}, "lin" },
			{ 0.9, {
				Root = { -14, 0, 0, 0, -0.5, -0.4 }, Body = { -14, 0, 0 }, Jaw = { -6 },
				["*UpperArm"] = { 60, 0, 14 }, ["*Forearm"] = { 0 },
			}, "in" },
			{ 1.2, {
				Root = { -12, 0, 0, 0, -0.45, -0.35 }, Body = { -12, 0, 0 }, Jaw = { -10 },
				["*UpperArm"] = { 55, 0, 14 }, ["*Forearm"] = { 4 },
			}, "lin" },
			{ 1.6, REST, "io" },
		},
		extra = function(out, t)
			if t > 0.55 and t < 0.85 then
				add(out, "Body", { math.sin(t * 50) * 2 })
			end
		end,
	}),
	punch = clip({
		keys = {
			{ 0, REST },
			{ 0.4, { Root = { 6, -14, 0, 0.2, 0, 0.3 }, Body = { 6, -26, 0 }, Jaw = { -20 },
				RightUpperArm = { -20, 0, 30 }, RightForearm = { 70 } }, "io" },
			{ 0.5, { Root = { -10, 16, 0, -0.2, -0.2, -0.6 }, Body = { -10, 26, 0 }, Jaw = { -4 },
				RightUpperArm = { 85, 20, 4 }, RightForearm = { 4 } }, "snap" },
			{ 0.65, { Root = { -8, 14, 0, -0.2, -0.2, -0.5 }, Body = { -8, 24, 0 }, Jaw = { -8 },
				RightUpperArm = { 80, 24, 4 }, RightForearm = { 8 } }, "out" },
			{ 0.9, REST, "io" },
		},
	}),
}

return Demon
