--[[
	Sand Sphinx: a heavy lion's prowl, head held high and turning slowly,
	the tufted tail swaying.

	  swipe   rears a little and rakes down with the right forepaw at `hit`
	  gaze    lowers its head; its eyes beam between `start` and `stop`
	  pounce  crouches, leaps between `go` and `stop`, lands on you
	  roar    rears up and roars at `hit`, a ring of sand bursting out

	A positive Root pitch rears the front up (leans back).
]]

local P = require(script.Parent.Player)
local Strides = require(script.Parent.Strides)
local add, clip = P.add, P.clip
local V = Vector3.new

local Sphinx = { voxel = 0.2 }

Sphinx.sockets = {
	eyes = { part = "Head", at = V(0, 56, -37), pivot = V(0, 44, -20) },
	mouth = { part = "Head", at = V(0, 50, -37), pivot = V(0, 44, -20) },
	chest = { part = "Body", at = V(0, 36, -24), pivot = V(0, 30, 0) },
	rightPaw = { part = "RightForepaw", at = V(9, 2, -30), pivot = V(9, 10, -22) },
}

function Sphinx.base(rig, ctx, out)
	local t = ctx.t
	local s, moving = P.gait(rig, ctx, 10, 9)
	Strides.trot(out, s, moving, { swingFore = 28, swingHind = 24, foldFore = 40, foldHind = 30 })
	add(out, "Root", { 0, 0, math.sin(s) * 2 * moving, 0, math.abs(math.sin(s)) * 0.2 * moving + math.sin(t * 0.8) * 0.04, 0 })
	add(out, "Head", { math.sin(t * 0.5) * 3, math.sin(t * 0.3) * 10, 0 })
	add(out, "Tail", { math.sin(t * 1.1) * 8, math.sin(t * 0.8) * 18, 0 })
end

local REST = {}

Sphinx.moves = {
	swipe = clip({
		marks = { hit = 0.45 },
		keys = {
			{ 0, REST },
			{ 0.3, { Root = { 8, 0, -6, 0, 0.4, 0.3 }, Head = { 8, -15 }, RightForeleg = { 95, 0, 25 }, RightForepaw = { -30 }, ["*Hindleg"] = { -8 } }, "io" },
			{ 0.45, { Root = { -10, 0, 8, 0, -0.2, -0.5 }, Head = { -6, 10 }, RightForeleg = { 20, 0, -20 }, RightForepaw = { 10 } }, "snap" },
			{ 0.6, { Root = { -8, 0, 6, 0, -0.2, -0.4 }, Head = { -4, 8 }, RightForeleg = { 12, 0, -25 }, RightForepaw = { 6 } }, "out" },
			{ 1.0, REST, "io" },
		},
	}),

	gaze = clip({
		marks = { start = 0.7, stop = 2.1 },
		keys = {
			{ 0, REST },
			{ 0.5, { Root = { 6, 0, 0, 0, 0.2, 0.2 }, Head = { 16 } }, "io" },
			{ 0.7, { Root = { -4, 0, 0, 0, -0.2, 0 }, Head = { -8 } }, "snap" },
			{ 2.1, { Root = { -4, 0, 0, 0, -0.2, 0 }, Head = { -8 } }, "lin" },
			{ 2.5, REST, "io" },
		},
		extra = function(out, t)
			if t > 0.7 and t < 2.1 then
				add(out, "Head", { math.sin(t * 50) * 1.2, 0, 0 })
			end
		end,
	}),

	pounce = clip({
		marks = { go = 0.5, stop = 1.0 },
		keys = {
			{ 0, REST },
			{ 0.42, { Root = { -6, 0, 0, 0, -1.0, 0.8 }, ["*Foreleg"] = { -10 }, ["*Forepaw"] = { 20 }, ["*Hindleg"] = { -30 }, ["*Hindpaw"] = { 40 }, Head = { -8 }, Tail = { -20 } }, "io" },
			{ 0.62, { Root = { 12, 0, 0, 0, 2.0, -0.6 }, ["*Foreleg"] = { 75 }, ["*Forepaw"] = { -40 }, ["*Hindleg"] = { -55 }, ["*Hindpaw"] = { -10 }, Head = { 10 }, Tail = { 25 } }, "out" },
			{ 0.95, { Root = { -10, 0, 0, 0, -0.6, 0 }, ["*Foreleg"] = { 25 }, ["*Forepaw"] = { -10 }, ["*Hindleg"] = { -15 }, Head = { -6 } }, "in" },
			{ 1.4, REST, "io" },
		},
	}),

	roar = clip({
		marks = { hit = 0.95 },
		keys = {
			{ 0, REST },
			{ 0.65, { Root = { 22, 0, 0, 0, 1.0, 1.0 }, Head = { 22 }, ["*Foreleg"] = { 55 }, ["*Forepaw"] = { -35 }, ["*Hindleg"] = { -18 }, ["*Hindpaw"] = { 10 }, Tail = { 30 } }, "io" },
			{ 0.95, { Root = { -8, 0, 0, 0, -0.3, -0.4 }, Head = { -14 }, ["*Foreleg"] = { 15 }, ["*Forepaw"] = { -5 } }, "snap" },
			{ 1.7, { Root = { -6, 0, 0, 0, -0.2, -0.3 }, Head = { -10 }, ["*Foreleg"] = { 10 } }, "lin" },
			{ 2.1, REST, "io" },
		},
		extra = function(out, t)
			if t > 0.95 and t < 1.7 then
				add(out, "Head", { 0, math.sin(t * 30) * 6, math.sin(t * 25) * 4 })
			end
		end,
	}),
}

return Sphinx
