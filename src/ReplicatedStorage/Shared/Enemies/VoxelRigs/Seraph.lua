--[[
	Seraph: hovers above the ground on slow wingbeats (the tips a beat
	behind), bobbing, its spear held upright in the right hand.

	  thrust    draws the spear back and drives it forward at `hit`
	  javelin   a javelin of light forms in the left hand; thrown at `fire`
	  judgement raises the spear to the sky; marks you at `call`, light
	            falls on the marks at `strike`
	  gust      sweeps both wings forward at `hit`, blowing you away

	The spear stands straight up in the hand at rest: its joint pitch has to
	cancel the arm's (shoulder + elbow) to keep it pointing where wanted;
	total -90 points it forward, 0 straight up.
]]

local P = require(script.Parent.Player)
local add, clip = P.add, P.clip
local V = Vector3.new

local Seraph = { voxel = 0.2 }

Seraph.sockets = {
	spearTip = { part = "Spear", at = V(12, 92, -6), pivot = V(12, 41, -6) },
	leftHand = { part = "LeftForearm", at = V(-12, 42, -5), pivot = V(-12, 52, -2) },
	chest = { part = "Body", at = V(0, 60, -11), pivot = V(0, 48, 0) },
	halo = { part = "Head", at = V(0, 82, 0), pivot = V(0, 68, -1) },
}

local function beat(out, t, rate, size)
	local w = math.sin(t * rate) * size
	local tip = math.sin(t * rate - 0.8) * size * 0.8
	add(out, "RightWing", { 0, 0, w })
	add(out, "LeftWing", { 0, 0, -w })
	add(out, "RightWingTip", { 0, 0, tip })
	add(out, "LeftWingTip", { 0, 0, -tip })
	return math.cos(t * rate)
end

function Seraph.base(rig, ctx, out)
	local t = ctx.t
	local _, moving = P.gait(rig, ctx, 10, 8)
	local lift = beat(out, t, 2.2, 12)
	add(out, "Root", { -8 * moving + math.sin(t * 0.9) * 2, 0, math.sin(t * 0.7) * 2, 0, 0.3 + lift * 0.2, 0 })
	add(out, "Head", { math.sin(t * 0.5) * 3, math.sin(t * 0.4) * 10, 0 })
	add(out, "RightUpperArm", { 10, 0, 4 })
	add(out, "RightForearm", { 20 })
	add(out, "Spear", { -30 })
	add(out, "LeftUpperArm", { 5, 0, -6 })
	add(out, "LeftForearm", { 15 })
end

local REST = {}

Seraph.moves = {
	thrust = clip({
		marks = { hit = 0.5 },
		keys = {
			{ 0, REST },
			{ 0.32, { Root = { 6, 25, 0, 0, 0.2, 0.4 }, RightUpperArm = { 20, 0, 15 }, RightForearm = { 70 }, Spear = { -180 }, ["*Wing"] = { 0, -20, 15 } }, "io" },
			{ 0.5, { Root = { -10, -15, 0, 0, 0, -0.8 }, RightUpperArm = { 85, 0, 0 }, RightForearm = { 5 }, Spear = { -180 }, ["*Wing"] = { 0, 10, -5 } }, "snap" },
			{ 0.7, { Root = { -8, -15, 0, 0, 0, -0.7 }, RightUpperArm = { 82, 0, 0 }, RightForearm = { 8 }, Spear = { -180 } }, "out" },
			{ 1.1, REST, "io" },
		},
	}),

	javelin = clip({
		marks = { fire = 0.85 },
		keys = {
			{ 0, REST },
			{ 0.55, { Root = { 6, -25, 0, 0, 0.3, 0.3 }, LeftUpperArm = { 170, 0, -10 }, LeftForearm = { 40 }, Head = { 8 }, ["*Wing"] = { 0, -15, 20 } }, "io" },
			{ 0.85, { Root = { -10, 20, 0, 0, 0, -0.5 }, LeftUpperArm = { 70, 0, -5 }, LeftForearm = { 0 }, Head = { -4 }, ["*Wing"] = { 0, 10, -10 } }, "snap" },
			{ 1.3, REST, "io" },
		},
	}),

	judgement = clip({
		marks = { call = 0.8, strike = 1.8 },
		keys = {
			{ 0, REST },
			{ 0.6, { Root = { 8, 0, 0, 0, 0.8, 0.2 }, RightUpperArm = { 165, 0, 4 }, RightForearm = { 10 }, Spear = { -175 }, LeftUpperArm = { 40, 0, -50 }, Head = { 18 }, ["*Wing"] = { 0, -10, 40 } }, "io" },
			{ 1.7, { Root = { 6, 0, 0, 0, 1.0, 0.2 }, RightUpperArm = { 170, 0, 2 }, RightForearm = { 6 }, Spear = { -176 }, LeftUpperArm = { 45, 0, -55 }, Head = { 22 }, ["*Wing"] = { 0, -10, 45 } }, "lin" },
			{ 1.85, { Root = { -8, 0, 0, 0, 0.6, -0.2 }, RightUpperArm = { 100, 0, 0 }, RightForearm = { 0 }, Spear = { -100 }, Head = { -6 }, ["*Wing"] = { 0, 10, 0 } }, "snap" },
			{ 2.3, REST, "io" },
		},
	}),

	gust = clip({
		marks = { hit = 0.65 },
		keys = {
			{ 0, REST },
			{ 0.45, { Root = { 10, 0, 0, 0, 0.6, 0.6 }, ["*Wing"] = { 0, -50, 25 }, ["*WingTip"] = { 0, -25, 10 }, Head = { 10 } }, "io" },
			{ 0.65, { Root = { -12, 0, 0, 0, 0.2, -0.4 }, ["*Wing"] = { 0, 65, -10 }, ["*WingTip"] = { 0, 35, 0 }, Head = { -6 } }, "snap" },
			{ 1.1, REST, "io" },
		},
	}),
}

return Seraph
