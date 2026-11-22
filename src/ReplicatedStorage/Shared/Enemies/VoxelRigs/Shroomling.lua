--[[
	Shroomling: waddles on stubby legs, rocking side to side, the cap
	bobbing a beat behind the stem.

	  headbutt  leans back, then throws the cap forward at `hit`
	  puff      squats, then pops up and bursts spores out at `puff`
]]

local P = require(script.Parent.Player)
local Strides = require(script.Parent.Strides)
local add, clip = P.add, P.clip
local V = Vector3.new

local Shroom = { voxel = 0.2 }

Shroom.sockets = {
	cap = { part = "Cap", at = V(0, 20, 0), pivot = V(0, 15, 0) },
	face = { part = "Body", at = V(0, 10, -5), pivot = V(0, 9, 0) },
}

function Shroom.base(rig, ctx, out)
	local t = ctx.t
	local s, moving = P.gait(rig, ctx, 3.5, 6)
	Strides.walk(out, s, moving, { thigh = "Leg", shin = false, arm = "Arm", swing = 30, armSwing = 24 })
	local rock = math.sin(s)
	add(out, "Root", { 0, 0, rock * 10 * moving + math.sin(t * 1.3) * 2, 0, math.abs(rock) * 0.25 * moving + math.sin(t * 2) * 0.04, 0 })
	add(out, "Cap", { math.sin(t * 2 - 0.6) * 3, 0, -math.sin(s - 0.6) * 8 * moving, 0, math.sin(t * 2 - 0.4) * 0.06, 0 })
end

local REST = {}

Shroom.moves = {
	headbutt = clip({
		marks = { hit = 0.4 },
		keys = {
			{ 0, REST },
			{ 0.28, { Root = { 16, 0, 0, 0, 0, 0.4 }, Cap = { -18 }, ["*Arm"] = { -30 } }, "out" },
			{ 0.4, { Root = { -26, 0, 0, 0, -0.1, -0.7 }, Cap = { 18 }, ["*Arm"] = { 40 } }, "snap" },
			{ 0.55, { Root = { -18, 0, 0, 0, 0, -0.5 }, Cap = { 10 } }, "out" },
			{ 0.85, REST, "io" },
		},
	}),

	puff = clip({
		marks = { puff = 0.6 },
		keys = {
			{ 0, REST },
			{ 0.45, { Root = { 0, 0, 0, 0, -0.5, 0 }, Cap = { 0, 0, 0, 0, -0.35, 0 }, ["*Leg"] = { 20 }, ["*Arm"] = { 0, 0, -20 } }, "io" },
			{ 0.6, { Root = { 0, 0, 0, 0, 0.6, 0 }, Cap = { 0, 0, 0, 0, 0.5, 0 }, ["*Arm"] = { 0, 0, 70 } }, "snap" },
			{ 0.8, { Root = { 0, 0, 0, 0, 0.1, 0 }, Cap = { 0, 0, 0, 0, 0.1, 0 }, ["*Arm"] = { 0, 0, 40 } }, "out" },
			{ 1.1, REST, "io" },
		},
		extra = function(out, t)
			if t > 0.6 and t < 0.9 then
				add(out, "Cap", { 0, (t - 0.6) * 600, 0 })
			end
		end,
	}),
}

return Shroom
