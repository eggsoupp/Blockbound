--[[
	Glacier Crab: scuttles on two tripods, claws held up and snapping now
	and then; the body bobs.

	  pinch  raises the right claw and snaps it down at `hit`
	  spray  lifts both claws and sprays frost between `start` and `stop`
	  slam   hoists both claws high and slams them down at `hit`, ice
	         spiking up round it
]]

local P = require(script.Parent.Player)
local Strides = require(script.Parent.Strides)
local add, clip = P.add, P.clip
local V = Vector3.new

local Crab = { voxel = 0.2 }

Crab.sockets = {
	mouth = { part = "Body", at = V(0, 10, -8), pivot = V(0, 9, 0) },
	rightClaw = { part = "RightPincer", at = V(12, 10, -16), pivot = V(11, 9, -8) },
}

function Crab.base(rig, ctx, out)
	local t = ctx.t
	local s, moving = P.gait(rig, ctx, 3, 7)
	Strides.tripod(out, s, moving, { swing = 20, lift = 22 })
	add(out, "Root", { 0, 0, math.sin(s * 2) * 3 * moving, 0, math.abs(math.sin(s * 2)) * 0.12 * moving + math.sin(t * 1.3) * 0.03, 0 })
	local snap = math.max(0, math.sin(t * 0.9)) ^ 10
	add(out, "RightArm", { 10 + math.sin(t * 1.1) * 4, 0, 0 })
	add(out, "LeftArm", { 10 + math.sin(t * 1.1 + 1) * 4, 0, 0 })
	add(out, "RightPincer", { 0, -snap * 20, 0 })
	add(out, "LeftPincer", { 0, snap * 20, 0 })
end

local REST = {}

Crab.moves = {
	pinch = clip({
		marks = { hit = 0.35 },
		keys = {
			{ 0, REST },
			{ 0.22, { RightArm = { 50, -10, 0 }, RightPincer = { 20, 30, 0 }, Root = { 0, 10, 0 } }, "out" },
			{ 0.35, { RightArm = { -10, -20, 0 }, RightPincer = { -10, -10, 0 }, Root = { -6, -10, 0, 0, 0, -0.3 } }, "snap" },
			{ 0.7, REST, "io" },
		},
	}),

	spray = clip({
		marks = { start = 0.45, stop = 1.5 },
		keys = {
			{ 0, REST },
			{ 0.4, { Root = { -10, 0, 0, 0, 0.2, 0 }, ["*Arm"] = { 30, -10, 0 }, ["*Pincer"] = { 10, 30, 0 } }, "io" },
			{ 1.5, { Root = { -10, 0, 0, 0, 0.2, 0 }, ["*Arm"] = { 30, -10, 0 }, ["*Pincer"] = { 10, 30, 0 } }, "lin" },
			{ 1.8, REST, "io" },
		},
		extra = function(out, t)
			if t > 0.45 and t < 1.5 then
				add(out, "Root", { 0, math.sin((t - 0.45) * 4) * 20, 0 })
			end
		end,
	}),

	slam = clip({
		marks = { hit = 0.75 },
		keys = {
			{ 0, REST },
			{ 0.5, { Root = { 14, 0, 0, 0, 0.4, 0.3 }, ["*Arm"] = { 75, 0, 10 }, ["*Pincer"] = { 20 } }, "io" },
			{ 0.75, { Root = { -10, 0, 0, 0, -0.3, -0.3 }, ["*Arm"] = { -25, 0, 0 }, ["*Pincer"] = { -10 } }, "in" },
			{ 1.2, REST, "io" },
		},
	}),
}

return Crab
