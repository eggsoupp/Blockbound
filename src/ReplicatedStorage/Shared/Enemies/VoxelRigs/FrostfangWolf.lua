--[[
	Frostfang Wolf: a loping trot, head low and tail streaming; standing,
	it sniffs the snow and its ears turn.

	  bite    lunges and bites at `hit`, a shake of the head after
	  pounce  a leap with the jaws wide (the hop lunge carries it)
	  howl    sits back and howls the cold up round it at `howl`
]]

local P = require(script.Parent.Player)
local Strides = require(script.Parent.Strides)
local add, clip = P.add, P.clip
local V = Vector3.new

local Wolf = { voxel = 0.2 }

Wolf.sockets = {
	mouth = { part = "Head", at = V(0, 21, -27), pivot = V(0, 22, -13) },
	chest = { part = "Body", at = V(0, 20, -14), pivot = V(0, 19, 0) },
}

function Wolf.base(rig, ctx, out)
	local t = ctx.t
	local s, moving = P.gait(rig, ctx, 7.5, 12)
	Strides.trot(out, s, moving, { swingFore = 36, swingHind = 30, foldFore = 55, foldHind = 34 })
	add(out, "Root", { math.sin(s * 2) * 3 * moving, 0, math.sin(s) * 2 * moving, 0, math.abs(math.sin(s)) * 0.45 * moving + math.sin(t * 1.2) * 0.04, 0 })
	local sniff = (1 - moving) * math.max(0, math.sin(t * 0.5)) ^ 6
	add(out, "Head", { -12 * moving - sniff * 26, math.sin(t * 0.4) * 18 * (1 - moving), 0 })
	add(out, "Jaw", { -(0.5 + 0.5 * math.sin(t * 8)) * 6 * moving })
	add(out, "Tail", { -16 * moving + math.sin(t * 1.5) * 5, math.sin(t * 2.4 + s) * 14, 0 })
end

local REST = {}

Wolf.moves = {
	bite = clip({
		marks = { hit = 0.3 },
		keys = {
			{ 0, REST },
			{ 0.18, { Root = { 6, 0, 0, 0, -0.2, 0.4 }, Head = { 20 }, Jaw = { -34 }, ["*Foreleg"] = { -10 } }, "out" },
			{ 0.3, { Root = { -8, 0, 0, 0, -0.1, -1.3 }, Head = { -18 }, Jaw = { 2 }, ["*Foreleg"] = { 24 }, ["*Hindleg"] = { -20 } }, "snap" },
			{ 0.7, REST, "io" },
		},
		extra = function(out, t)
			if t > 0.3 and t < 0.55 then
				add(out, "Head", { 0, math.sin((t - 0.3) * 60) * 14, 0 })
			end
		end,
	}),

	pounce = clip({
		keys = {
			{ 0, REST },
			{ 0.3, { Root = { 10, 0, 0, 0, -0.7, 0.5 }, Head = { -6 }, Jaw = { -12 }, ["*Foreleg"] = { -10 }, ["*Forepaw"] = { 30 }, ["*Hindleg"] = { 28 }, ["*Hindpaw"] = { -30 } }, "out" },
			{ 0.48, { Root = { -10, 0, 0, 0, 0.4, 0 }, Head = { 10 }, Jaw = { -40 }, ["*Foreleg"] = { 66 }, ["*Forepaw"] = { 20 }, ["*Hindleg"] = { -50 }, ["*Hindpaw"] = { -20 }, Tail = { -20 } }, "snap" },
			{ 1.2, { Root = { -6, 0, 0, 0, 0.3, 0 }, Head = { 4 }, Jaw = { -36 }, ["*Foreleg"] = { 56 }, ["*Hindleg"] = { -44 } }, "lin" },
		},
	}),

	howl = clip({
		marks = { howl = 0.5 },
		keys = {
			{ 0, REST },
			{ 0.4, { Root = { 18, 0, 0, 0, -0.5, 0.6 }, Head = { 50 }, Jaw = { -10 }, ["*Hindleg"] = { 42 }, ["*Hindpaw"] = { -56 }, ["*Foreleg"] = { -16 }, Tail = { 20 } }, "io" },
			{ 0.5, { Root = { 20, 0, 0, 0, -0.5, 0.6 }, Head = { 62 }, Jaw = { -34 }, ["*Hindleg"] = { 42 }, ["*Hindpaw"] = { -58 }, ["*Foreleg"] = { -18 }, Tail = { 24 } }, "out" },
			{ 1.3, { Root = { 20, 0, 0, 0, -0.5, 0.6 }, Head = { 64 }, Jaw = { -30 }, ["*Hindleg"] = { 42 }, ["*Hindpaw"] = { -58 }, ["*Foreleg"] = { -18 }, Tail = { 24 } }, "lin" },
			{ 1.7, REST, "io" },
		},
		extra = function(out, t)
			if t > 0.5 and t < 1.3 then
				add(out, "Head", { math.sin(t * 14) * 3, math.sin(t * 4) * 6, 0 })
			end
		end,
	}),
}

return Wolf
