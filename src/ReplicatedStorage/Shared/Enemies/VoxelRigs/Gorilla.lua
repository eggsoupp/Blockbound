--[[
	Gorilla (assets/voxel-creatures/rig/rigs/Gorilla.pl): a knuckle-walker.
	Four limbs in a diagonal walk (left leg, right arm, right leg, left arm),
	hands and feet planted while the body rolls over them: the hips sway
	toward the standing side, the chest twists against them, the head stays
	level and keeps an eye on the nearest player. Standing, it breathes,
	shifts its weight and glances about.

	Moves (Pose, timed by Creatures.Gorilla):
	  pound  rears onto its legs and beats its chest (the leap's 1.1s warning)
	  leap   in the air: arms flung up, legs tucked
	  slam   landing: both fists driven into the ground, body dropped
	  swipe  right arm drawn back and out, swung across at 0.3s
]]

local P = require(script.Parent.Player)
local G = require(script.Parent.Gait)
local add, clip = P.add, P.clip

local Gorilla = { voxel = 0.14 }

local walk = G.walker({
	cycle = 4.2, duty = 0.56, lift = 0.45, full = 4,
	-- A diagonal walk: left leg, right arm, right leg, left arm.
	limbs = {
		LeftLeg = { "LeftThigh", "LeftShin", nil, 1, phase = 0 },
		RightArm = { "RightUpperArm", "RightForearm", "RightHand", -1, phase = 0.25, front = true },
		RightLeg = { "RightThigh", "RightShin", nil, 1, phase = 0.5 },
		LeftArm = { "LeftUpperArm", "LeftForearm", "LeftHand", -1, phase = 0.75, front = true },
	},
	sway = 3, twist = 4, chest = "Chest", counter = 6,
	head = "Head", look = { 55, 25 }, nod = 2, breathe = 1.8, toe = -10,
})
Gorilla.setup, Gorilla.base, Gorilla.post = walk.setup, walk.base, walk.post

local REST = {}

-- A point and a direction on the chest at rest, wherever the chest is now.
local function onChest(rig, out, point, pole)
	local chest = G.frame(rig, out, "Chest")
	return chest * point, chest:VectorToWorldSpace(pole)
end

Gorilla.moves = {
	-- Rears up over 0.35s, then beats the chest left-right until the leap:
	-- each fist punched in to the chest, elbows out, and drawn back out.
	pound = clip({
		keys = {
			{ 0, REST },
			{ 0.35, {
				Root = { 32, 0, 0, 0, 0.2, 0 },
				Chest = { 12, 0, 0 },
				Head = { -28, 0, 0 },
			}, "back" },
			{ 1.2, {
				Root = { 34, 0, 0, 0, 0.22, 0 },
				Chest = { 14, 0, 0 },
				Head = { -32, 0, 0 },
			} },
		},
		extra = function(out, t, _ctx, rig)
			local raise = math.clamp(t / 0.3, 0, 1)
			raise = raise * raise * (3 - 2 * raise)
			local beat = (t * 4.5) % 1
			local hit = if beat < 0.25 then beat / 0.25 else 1 - (beat - 0.25) / 0.75
			hit = math.sqrt(math.max(0, hit))
			local leftBeats = math.floor(t * 4.5) % 2 == 0
			for _, side in ipairs({ -1, 1 }) do
				local mine = if (side < 0) == leftBeats then hit * raise else 0
				-- Drawn back: out to the side, high; struck: on the chest.
				local away = Vector3.new(side * 1.35, 1.0, -4.4)
				local struck = Vector3.new(side * 0.35, 0.6, -4.45)
				local at = away:Lerp(struck, mine)
				local target, pole = onChest(rig, out, at, Vector3.new(side, -0.4, 0.4))
				local hang = G.foot(rig.limbs[if side < 0 then "LeftArm" else "RightArm"], 0, 0)
				rig.reach[if side < 0 then "LeftArm" else "RightArm"] = { hang:Lerp(target, raise), pole, raise > 0.5 }
			end
			add(out, "Chest", { -2.5 * hit * raise, 0, 0 })
			add(out, "Head", { 5 * math.sin(t * 9) * raise })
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
