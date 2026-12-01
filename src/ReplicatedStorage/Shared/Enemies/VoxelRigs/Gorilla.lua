--[[
	Gorilla (assets/voxel-creatures/rig/rigs/Gorilla.pl): a knuckle-walker.

	Walking: a slow diagonal walk (left leg, right arm, right leg, left arm).
	Knuckles swing high and plant ahead, feet shuffle low behind; the
	shoulders roll over whichever arm is carrying the weight, the hips sway
	the other way, and the head stays level, watching the nearest player.
	Standing: deep breaths, the weight rocking back onto the haunches and
	forward again, the head turning to look about, now and then a huff (a
	shrug of the shoulders and a toss of the head).

	Moves (Pose, timed by Creatures.Gorilla):
	  pound  rears up onto its legs (0.3s) and beats its chest, fists
	         alternating, until the leap (the 1.1s warning)
	  leap   in the air: arms flung up, legs tucked
	  slam   landing: both fists driven into the ground, body dropped
	  swipe  right arm drawn back and out, swung across at 0.3s

	Rest model space (studs, the RootPart at the hips): shoulders at
	(+-1.1, 1.4, -3.5), the chest's underside (which faces forward once it
	rears) around y -0.5, z -2.4.
]]

local P = require(script.Parent.Player)
local G = require(script.Parent.Gait)
local add, clip = P.add, P.clip

local Gorilla = { voxel = 0.14 }

local walk = G.walker({
	cycle = 4.4, duty = 0.6, lift = 0.4, full = 4, comfort = 0.95,
	limbs = {
		LeftLeg = { "LeftThigh", "LeftShin", nil, 1, phase = 0, lift = 0.75 },
		RightArm = { "RightUpperArm", "RightForearm", "RightHand", -1, phase = 0.25, front = true, lift = 1.5 },
		RightLeg = { "RightThigh", "RightShin", nil, 1, phase = 0.5, lift = 0.75 },
		LeftArm = { "LeftUpperArm", "LeftForearm", "LeftHand", -1, phase = 0.75, front = true, lift = 1.5 },
	},
	sway = 4, twist = 5, chest = "Chest", counter = 9,
	head = "Head", look = { 60, 25 }, nod = 1.2, breathe = 2.4, toe = -8,
})
Gorilla.setup = walk.setup
Gorilla.post = walk.post

function Gorilla.base(rig, ctx, out)
	walk.base(rig, ctx, out)
	local t, dt = ctx.t, ctx.dt
	local moving = rig.moving or 0
	local idle = 1 - moving
	local w = rig.w or 0

	-- Walking: the shoulders hunch and roll over the planted arm (the
	-- right arm carries the weight a quarter cycle after the left leg),
	-- the head counters the roll so it stays level.
	local roll = math.sin(w - math.pi * 0.5)
	add(out, "Chest", { -5 * moving, 0, roll * 5 * moving })
	add(out, "Head", { 4 * moving, 0, -roll * 4 * moving })

	-- Standing: the weight rocks back onto the haunches and forward again.
	local settle = G.spring(rig, "settle", math.max(0, G.wander(t * 0.18, 7)) * idle, 0.8, 1, dt)
	add(out, "Root", { 7 * settle, 0, 0, 0, -0.12 * settle, 0.1 * settle })
	add(out, "Chest", { 3 * settle, 0, 0 })
	add(out, "Head", { -8 * settle, 0, 0 })

	-- Now and then a huff: shoulders shrug up, the head tosses.
	local beat = (t + (rig.seed or 0) * 3) % 7.5
	local huff = if beat < 0.6 then math.sin(beat / 0.6 * math.pi) else 0
	huff = G.spring(rig, "huff", huff * idle, 4, 0.6, dt)
	add(out, "Chest", { 4 * huff, 0, 0 })
	add(out, "Head", { 10 * huff, 0, 0 })
	add(out, "Root", { 0, 0, 0, 0, 0.06 * huff, 0 })
end

local REST = {}

-- A point and a direction on the chest at rest, wherever the chest is now.
local function onChest(rig, out, point, pole)
	local chest = G.frame(rig, out, "Chest")
	return chest * point, chest:VectorToWorldSpace(pole)
end

local REARED = {
	Root = { 40, 0, 0, 0, 0.25, 0.25 },
	Chest = { 16, 0, 0 },
	Head = { -40, 0, 0 },
}

Gorilla.moves = {
	-- Rears up over 0.3s, then beats the chest left-right until the leap:
	-- each fist driven in onto the chest (its underside at rest, which
	-- faces forward once reared), elbows out, and drawn back out.
	pound = clip({
		keys = {
			{ 0, REST },
			{ 0.3, REARED, "back" },
			{ 1.2, {
				Root = { 42, 0, 0, 0, 0.27, 0.25 },
				Chest = { 18, 0, 0 },
				Head = { -42, 0, 0 },
			} },
		},
		extra = function(out, t, _ctx, rig)
			local raise = math.clamp(t / 0.3, 0, 1)
			raise = raise * raise * (3 - 2 * raise)
			local beat = (t * 5) % 1
			local hit = if beat < 0.3 then beat / 0.3 else 1 - (beat - 0.3) / 0.7
			hit = math.sqrt(math.max(0, hit))
			local leftBeats = math.floor(t * 5) % 2 == 0
			for _, side in ipairs({ -1, 1 }) do
				local mine = if (side < 0) == leftBeats then hit * raise else 0
				-- Drawn back: out to the side and away; struck: on the chest.
				local away = Vector3.new(side * 1.35, -0.9, -3.3)
				local struck = Vector3.new(side * 0.45, -0.55, -2.55)
				local at = away:Lerp(struck, mine)
				local target, pole = onChest(rig, out, at, Vector3.new(side, -0.6, 0.3))
				local name = if side < 0 then "LeftArm" else "RightArm"
				local hang = G.foot(rig.limbs[name], 0, 0)
				rig.reach[name] = { hang:Lerp(target, raise), pole, raise > 0.5 }
			end
			-- Each blow shakes the chest and the head.
			add(out, "Chest", { -3 * hit * raise, 0, 0 })
			add(out, "Head", { 4 * hit * raise + math.sin(t * 9) * 2 * raise })
		end,
	}),

	-- Airborne: arms flung up and back, legs drawn under.
	leap = clip({
		blendIn = 0.12,
		keys = {
			{ 0, {
				Root = { 10, 0, 0 },
				Chest = { 18, 0, 0 },
				Head = { -14, 0, 0 },
				["*UpperArm"] = { 165, 0, 14 },
				["*Forearm"] = { 20 },
				["*Hand"] = { 0 },
				["*Thigh"] = { 55 },
				["*Shin"] = { -80 },
			} },
		},
	}),

	-- Fists hammered down on landing: the body drops over them, then
	-- heaves back up by the end of the recovery (0.45s).
	slam = clip({
		blendIn = 0.03,
		keys = {
			{ 0, {
				Root = { -10, 0, 0, 0, -0.45, 0 },
				Chest = { -12, 0, 0 },
				Head = { 16, 0, 0 },
			} },
			{ 0.12, {
				Root = { -13, 0, 0, 0, -0.6, 0 },
				Chest = { -15, 0, 0 },
				Head = { 22, 0, 0 },
			}, "out" },
			{ 0.45, REST, "io" },
		},
		-- Both fists planted on the ground a little ahead, elbows bowed out
		-- under the dropped weight.
		extra = function(_out, t, _ctx, rig)
			local press = 1 - math.clamp((t - 0.15) / 0.3, 0, 1)
			for _, side in ipairs({ -1, 1 }) do
				local name = if side < 0 then "LeftArm" else "RightArm"
				rig.reach[name] = { G.foot(rig.limbs[name], 0.6 * press, 0, side * 0.25 * press), Vector3.new(side, 0, 1) }
			end
		end,
	}),

	-- Right arm reared back and out (wind-up 0.3s), swung across in 0.1s,
	-- carried through, then back to all fours.
	swipe = clip({
		keys = {
			{ 0, REST },
			{ 0.3, {
				Root = { 8, -12, -6, 0.1, 0.1, 0 },
				Chest = { 10, -26, -6 },
				Head = { -4, 18, 0 },
				RightUpperArm = { 95, -30, 70 },
				RightForearm = { 50, 0, 0 },
				RightHand = { 10 },
			}, "io" },
			{ 0.4, {
				Root = { 2, 16, 4, -0.1, 0, -0.1 },
				Chest = { -4, 34, 6 },
				Head = { 4, -14, 0 },
				RightUpperArm = { 80, 70, -10 },
				RightForearm = { 20, 0, 0 },
				RightHand = { -10 },
			}, "snap" },
			{ 0.52, {
				Root = { 0, 20, 4, -0.1, 0, -0.1 },
				Chest = { -6, 40, 6 },
				Head = { 4, -16, 0 },
				RightUpperArm = { 70, 80, -16 },
				RightForearm = { 24, 0, 0 },
				RightHand = { -10 },
			}, "out" },
			{ 0.8, REST, "io" },
		},
	}),
}

return Gorilla
