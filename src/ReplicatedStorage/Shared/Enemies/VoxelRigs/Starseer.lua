--[[
	Starseer: hovers and drifts, the robe swaying; the great eye roams and
	the hands turn slowly, each holding its star.

	  meteor   raises both hands to the sky (marking you at `mark`) and
	           brings them down as the star falls at `strike`
	  beam     fixes its eye on you and stares a beam out from `start`, the
	           blow landing at `hit`
	  gravity  opens its arms wide and clenches them, dragging everything in
	           at `pull`
]]

local P = require(script.Parent.Player)
local add, clip = P.add, P.clip
local V = Vector3.new

local Seer = { voxel = 0.2 }

Seer.sockets = {
	eye = { part = "Eye", at = V(0, 43, -4.5), pivot = V(0, 39, 0) },
	rightHand = { part = "RightForearm", at = V(12.3, 18, -7.5), pivot = V(10, 27, -2) },
	leftHand = { part = "LeftForearm", at = V(-12.3, 18, -7.5), pivot = V(-10, 27, -2) },
}

function Seer.base(rig, ctx, out)
	local t = ctx.t
	local _, moving = P.gait(rig, ctx, 8, 8)
	add(out, "Root", { -8 * moving + math.sin(t * 0.9) * 3, math.sin(t * 0.3) * 8, math.sin(t * 0.7) * 3, 0, 0.8 + math.sin(t * 1.3) * 0.4, 0 })
	add(out, "Eye", { math.sin(t * 0.7) * 10, math.sin(t * 0.41) * 30, math.sin(t * 0.5) * 8 })
	add(out, "RightUpperArm", { 20 + math.sin(t * 1.1) * 8, 0, 14 + math.sin(t * 0.9) * 6 })
	add(out, "LeftUpperArm", { 20 + math.sin(t * 1.1 + 1) * 8, 0, -14 - math.sin(t * 0.9 + 1) * 6 })
	add(out, "RightForearm", { 30 + math.sin(t * 1.3) * 10 })
	add(out, "LeftForearm", { 30 + math.sin(t * 1.3 + 1) * 10 })
end

local REST = {}

Seer.moves = {
	meteor = clip({
		marks = { mark = 0.4, strike = 1.3 },
		keys = {
			{ 0, REST },
			{ 0.4, { Root = { 10, 0, 0, 0, 1.6, 0 }, Eye = { 40 }, ["*UpperArm"] = { 165, 0, 20 }, ["*Forearm"] = { 10 } }, "io" },
			{ 1.15, { Root = { 12, 0, 0, 0, 1.8, 0 }, Eye = { 46 }, ["*UpperArm"] = { 172, 0, 26 }, ["*Forearm"] = { 6 } }, "lin" },
			{ 1.3, { Root = { -14, 0, 0, 0, 0.6, -0.4 }, Eye = { -14 }, ["*UpperArm"] = { 70, 0, 4 }, ["*Forearm"] = { 0 } }, "snap" },
			{ 1.8, REST, "io" },
		},
		extra = function(out, t)
			if t > 0.4 and t < 1.15 then
				add(out, "Eye", { 0, 0, (t - 0.4) * 400 })
			end
		end,
	}),

	beam = clip({
		marks = { start = 0.5, hit = 0.7 },
		keys = {
			{ 0, REST },
			{ 0.45, { Root = { 6, 0, 0, 0, 0.4, 0.4 }, Eye = { 10 }, ["*UpperArm"] = { 40, 0, 70 }, ["*Forearm"] = { 20 } }, "io" },
			{ 0.55, { Root = { -6, 0, 0, 0, 0.4, -0.3 }, Eye = { -8 }, ["*UpperArm"] = { 50, 0, 80 } }, "snap" },
			{ 1.0, { Root = { -6, 0, 0, 0, 0.4, -0.3 }, Eye = { -8 }, ["*UpperArm"] = { 50, 0, 80 } }, "lin" },
			{ 1.4, REST, "io" },
		},
		extra = function(out, t)
			if t > 0.5 and t < 1.0 then
				add(out, "Eye", { math.sin(t * 60) * 1.5, 0, 0 })
			end
		end,
	}),

	gravity = clip({
		marks = { pull = 0.9 },
		keys = {
			{ 0, REST },
			{ 0.65, { Root = { 8, 0, 0, 0, 1.2, 0 }, Eye = { 16 }, ["*UpperArm"] = { 60, 0, 95 }, ["*Forearm"] = { -10 } }, "io" },
			{ 0.9, { Root = { -8, 0, 0, 0, 0.4, 0 }, Eye = { -6 }, ["*UpperArm"] = { 80, 0, -20 }, ["*Forearm"] = { 70 } }, "snap" },
			{ 1.4, REST, "io" },
		},
	}),
}

return Seer
