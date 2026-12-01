--[[
	Blight Cultist: glides with a swaying robe, staff planted as it walks,
	the free hand making slow signs; the masked head tilts and turns.

	  curse     levels the staff and fires a curse bolt from the orb at `fire`
	  eruption  raises the staff (marking the ground under you at `mark`) and
	            drives it down at `burst`, when the blight erupts there
	  summon    lifts both arms and raises zombie rats at `call`
]]

local P = require(script.Parent.Player)
local add, clip = P.add, P.clip
local V = Vector3.new

local Cultist = { voxel = 0.2 }

Cultist.sockets = {
	staffTip = { part = "Staff", at = V(7.5, 43, -5.5), pivot = V(7.5, 18.5, -5.5) },
	leftHand = { part = "LeftForearm", at = V(-7.5, 18.5, -5.5), pivot = V(-7.5, 23, -2) },
	mask = { part = "Head", at = V(0, 36, -4), pivot = V(0, 33, -1) },
}

function Cultist.base(rig, ctx, out)
	local t = ctx.t
	local s, moving = P.gait(rig, ctx, 6, 7)
	add(out, "Root", { -4 * moving, math.sin(t * 0.5) * 4, math.sin(s) * 3 * moving + math.sin(t * 0.9) * 1.5, 0, math.abs(math.sin(s)) * 0.12 * moving + math.sin(t * 1.3) * 0.05, 0 })
	add(out, "Torso", { 4 + math.sin(t * 1.3) * 2, -math.sin(t * 0.5) * 4, 0 })
	add(out, "Head", { -4 + math.sin(t * 0.8) * 4, math.sin(t * 0.37) * 20, math.sin(t * 0.6) * 8 })
	-- Staff planted ahead, swinging with the stride.
	add(out, "RightUpperArm", { 18 + math.sin(s) * 10 * moving, 0, 0 })
	add(out, "RightForearm", { 10 })
	add(out, "Staff", { -24 - math.sin(s) * 10 * moving, 0, 0 })
	-- The free hand signs.
	local sign = math.max(0, math.sin(t * 0.7)) ^ 2
	add(out, "LeftUpperArm", { 20 + sign * 50, 0, -8 })
	add(out, "LeftForearm", { 20 + sign * 50 + math.sin(t * 4) * 6 * sign })
end

-- The staff hangs off the right forearm, so the arm carries it round: its
-- direction is the sum of the shoulder, elbow and staff angles (all rx).
-- Each key sets the staff to cancel the arm and point the orb where wanted.
local REST = {}

Cultist.moves = {
	curse = clip({
		marks = { fire = 0.6 },
		keys = {
			{ 0, REST },
			{ 0.45, { Torso = { -6, 20, 0 }, Head = { 6, -14, 0 }, RightUpperArm = { 90, 0, 20 }, RightForearm = { 30 }, Staff = { -150 }, LeftUpperArm = { 60, 0, -30 }, LeftForearm = { 60 } }, "io" },
			{ 0.6, { Root = { 0, 0, 0, 0, 0, -0.3 }, Torso = { -12, -14, 0 }, Head = { -4, 10, 0 }, RightUpperArm = { 95, 0, -6 }, RightForearm = { 6 }, Staff = { -180 }, LeftUpperArm = { 10, 0, -20 } }, "snap" },
			{ 0.8, { Torso = { -8, -10, 0 }, RightUpperArm = { 85, 0, -4 }, RightForearm = { 6 }, Staff = { -158 } }, "out" },
			{ 1.15, REST, "io" },
		},
	}),

	eruption = clip({
		marks = { mark = 0.3, burst = 1.3 },
		keys = {
			{ 0, REST },
			{ 0.3, { Torso = { 8, 0, 0 }, Head = { 20, 0, 0 }, RightUpperArm = { 160, 0, -10 }, RightForearm = { 20 }, Staff = { -185 }, LeftUpperArm = { 150, 0, -20 }, LeftForearm = { 30 } }, "io" },
			{ 1.0, { Root = { 0, 0, 0, 0, 0.3, 0 }, Torso = { 10, 0, 0 }, Head = { 24, 0, 0 }, RightUpperArm = { 170, 0, -10 }, RightForearm = { 24 }, Staff = { -192 }, LeftUpperArm = { 160, 0, -20 }, LeftForearm = { 30 } }, "lin" },
			{ 1.3, { Root = { -10, 0, 0, 0, -0.4, -0.3 }, Torso = { -24, 0, 0 }, Head = { -10, 0, 0 }, RightUpperArm = { 40, 0, -10 }, RightForearm = { 10 }, Staff = { -62 }, LeftUpperArm = { 30, 0, -20 } }, "snap" },
			{ 1.8, REST, "io" },
		},
		extra = function(out, t)
			if t > 0.3 and t < 1.0 then
				add(out, "Staff", { math.sin(t * 30) * 3, 0, math.sin(t * 23) * 3 })
			end
		end,
	}),

	summon = clip({
		marks = { call = 0.9 },
		keys = {
			{ 0, REST },
			{ 0.6, { Root = { 0, 0, 0, 0, 0.4, 0 }, Torso = { -14, 0, 0 }, Head = { 30, 0, 0 }, ["*UpperArm"] = { 150, 0, 30 }, ["*Forearm"] = { 20 }, Staff = { -172 } }, "io" },
			{ 0.9, { Root = { 0, 0, 0, 0, 0.6, 0 }, Torso = { -18, 0, 0 }, Head = { 36, 0, 0 }, ["*UpperArm"] = { 165, 0, 40 }, ["*Forearm"] = { 10 }, Staff = { -176 } }, "snap" },
			{ 1.4, { Torso = { -6, 0, 0 }, Head = { 10, 0, 0 }, ["*UpperArm"] = { 90, 0, 40 }, Staff = { -95 } }, "io" },
			{ 1.8, REST, "io" },
		},
	}),
}

return Cultist
