--[[
	Ancient Treant: a slow, heavy walk, the trunk rocking with each step and
	the crown swaying a beat behind; the branch arms hang and creak.

	  roots   raises both arms high and drives them into the ground at
	          `plunge`; roots burst up along the ground toward you from `erupt`
	  sweep   a wide sweep of the right branch at `hit`
	  acorns  shakes its crown, flinging acorns at `a1` .. `a3`
	  stomp   lifts a root leg and stamps at `hit`

	A negative Root pitch leans the whole tree forward.
]]

local P = require(script.Parent.Player)
local Strides = require(script.Parent.Strides)
local add, addBoth, clip = P.add, P.addBoth, P.clip
local V = Vector3.new

local Treant = { voxel = 0.2 }

Treant.sockets = {
	face = { part = "Trunk", at = V(0, 58, -11), pivot = V(0, 40, 0) },
	crown = { part = "Crown", at = V(0, 92, -6), pivot = V(0, 72, 0) },
	rightHand = { part = "RightForearm", at = V(24, 24, -8), pivot = V(22, 48, -3) },
	leftHand = { part = "LeftForearm", at = V(-24, 24, -8), pivot = V(-22, 48, -3) },
}

function Treant.base(rig, ctx, out)
	local t = ctx.t
	local s, moving = P.gait(rig, ctx, 11, 6)
	Strides.walk(out, s, moving, { swing = 16, fold = 24, armSwing = 10 })
	local step = math.sin(s)
	add(out, "Root", { -3 * moving, step * 3 * moving, step * 4 * moving, 0, math.abs(step) * 0.25 * moving + math.sin(t * 0.6) * 0.05, 0 })
	add(out, "Crown", { math.sin(t * 0.7 - 0.6) * 3, 0, math.sin(t * 0.5) * 4 - step * 3 * moving })
	addBoth(out, "Forearm", { 12 + math.sin(t * 0.9) * 3 })
	addBoth(out, "UpperArm", { 0, 0, 4 + math.sin(t * 0.8) * 2 })
end

local REST = {}

-- Bent low, both arms driven forward into the ground in front of it.
local PLUNGED = {
	Root = { -30, 0, 0, 0, -1.8, -1.4 }, Crown = { -6 },
	["*UpperArm"] = { 35, 0, 6 }, ["*Forearm"] = { 25 },
	["*Thigh"] = { 60 }, ["*Shin"] = { -70 },
}

Treant.moves = {
	roots = clip({
		marks = { plunge = 0.8, erupt = 0.95 },
		keys = {
			{ 0, REST },
			{ 0.55, { Root = { 8, 0, 0, 0, 0.3, 0.3 }, Crown = { 6 }, ["*UpperArm"] = { 165, 0, 10 }, ["*Forearm"] = { 15 } }, "io" },
			{ 0.8, PLUNGED, "in" },
			{ 1.7, PLUNGED, "lin" },
			{ 2.2, REST, "io" },
		},
		extra = function(out, t)
			if t > 0.85 and t < 1.7 then
				add(out, "Crown", { math.sin(t * 40) * 2, 0, math.sin(t * 33) * 2 })
				add(out, "Root", { 0, 0, math.sin(t * 47) * 0.8 })
			end
		end,
	}),

	sweep = clip({
		marks = { hit = 0.6 },
		keys = {
			{ 0, REST },
			{ 0.4, { Root = { 0, 35, 0, 0, -0.2, 0 }, RightUpperArm = { 0, -40, 82 }, RightForearm = { 8 }, LeftUpperArm = { 10, 0, -10 }, Crown = { 0, 0, 6 } }, "io" },
			{ 0.6, { Root = { -6, -40, 0, 0, -0.3, -0.3 }, RightUpperArm = { 0, 70, 80 }, RightForearm = { 0 }, LeftUpperArm = { -10, 0, -12 }, Crown = { 0, 0, -8 } }, "snap" },
			{ 0.8, { Root = { -4, -50, 0, 0, -0.2, -0.2 }, RightUpperArm = { 0, 88, 72 }, RightForearm = { 6 }, Crown = { 0, 0, -4 } }, "out" },
			{ 1.3, REST, "io" },
		},
	}),

	acorns = clip({
		marks = { a1 = 0.55, a2 = 0.72, a3 = 0.89 },
		keys = {
			{ 0, REST },
			{ 0.3, { Root = { 6, 0, 0, 0, -0.3, 0 }, Crown = { 14 }, ["*UpperArm"] = { 20, 0, 30 }, ["*Forearm"] = { 30 } }, "io" },
			{ 0.5, { Root = { -8, 0, 0, 0, 0.1, -0.2 }, Crown = { -18 }, ["*UpperArm"] = { 40, 0, 40 }, ["*Forearm"] = { 40 } }, "snap" },
			{ 0.66, { Root = { 4, 0, 0, 0, -0.1, 0 }, Crown = { 12, 0, 8 }, ["*UpperArm"] = { 30, 0, 36 } }, "snap" },
			{ 0.83, { Root = { -6, 0, 0, 0, 0.1, -0.1 }, Crown = { -14, 0, -8 }, ["*UpperArm"] = { 40, 0, 40 } }, "snap" },
			{ 1.0, { Root = { 0, 0, 0, 0, 0, 0 }, Crown = { 6 }, ["*UpperArm"] = { 20, 0, 24 } }, "io" },
			{ 1.4, REST, "io" },
		},
	}),

	stomp = clip({
		marks = { hit = 0.8 },
		keys = {
			{ 0, REST },
			{ 0.5, { Root = { 6, 0, -6, 0, 0.4, 0.2 }, RightThigh = { 85 }, RightShin = { -75 }, ["*UpperArm"] = { 10, 0, 35 }, Crown = { 8, 0, 5 } }, "io" },
			{ 0.8, { Root = { -6, 0, 4, 0, -0.6, -0.2 }, RightThigh = { 8 }, RightShin = { -4 }, LeftThigh = { 14 }, LeftShin = { -18 }, ["*UpperArm"] = { 20, 0, 30 }, Crown = { -10, 0, -6 } }, "in" },
			{ 1.3, REST, "io" },
		},
	}),
}

return Treant
