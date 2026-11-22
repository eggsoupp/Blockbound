--[[
	Voltail Eel: slithers in a wave that runs down its body to the tail
	(each segment a beat behind the one before, bigger the faster it goes),
	the reared neck swaying like a cobra's and the head turning to watch.

	  strike     coils the neck back, then lunges and bites at `hit`
	  discharge  coils its body tight and crackles, then lets go a ring of
	             lightning at `zap`
	  callbolt   rears to the sky, mouth open, marking you at `mark`; the
	             storm's lightning lands at `strike`
]]

local P = require(script.Parent.Player)
local add, clip = P.add, P.clip
local V = Vector3.new

local Eel = { voxel = 0.2 }

Eel.sockets = {
	mouth = { part = "Head", at = V(0, 24, -23), pivot = V(0, 24, -12) },
	body = { part = "Body", at = V(0, 9, 6), pivot = V(0, 6, 6) },
	mid = { part = "Seg3", at = V(0, 8, 36), pivot = V(0, 4.6, 30) },
	tail = { part = "Tail", at = V(0, 6, 56), pivot = V(0, 4.2, 42) },
}

function Eel.base(rig, ctx, out)
	local t = ctx.t
	local s, moving = P.gait(rig, ctx, 10, 9)
	local amp = 10 + 22 * moving
	local phase = s * 1.0 + t * 1.2 * (1 - moving)
	add(out, "Root", { 0, math.sin(phase) * amp * 0.35, 0, 0, 0, 0 })
	add(out, "Seg2", { 0, math.sin(phase - 1.1) * amp, 0 })
	add(out, "Seg3", { 0, math.sin(phase - 2.2) * amp, 0 })
	add(out, "Tail", { 0, math.sin(phase - 3.3) * amp * 1.2, 0 })
	-- The reared neck sways; lower when it travels.
	add(out, "Neck", { 14 * moving + math.sin(t * 1.4) * 4, math.sin(t * 0.9) * 12 - math.sin(phase) * amp * 0.3, math.sin(t * 0.9) * 6 })
	add(out, "Head", { -10 * moving + math.sin(t * 1.4 + 0.6) * 4, math.sin(t * 0.47) * 22, 0 })
	add(out, "Jaw", { -(0.5 + 0.5 * math.sin(t * 2.6)) * 6 })
end

local REST = {}

Eel.moves = {
	strike = clip({
		marks = { hit = 0.42 },
		keys = {
			{ 0, REST },
			{ 0.28, { Root = { 0, 0, 0, 0, 0, 0.6 }, Neck = { 28 }, Head = { 20 }, Jaw = { -34 } }, "out" },
			{ 0.42, { Root = { 0, 0, 0, 0, 0, -1.4 }, Neck = { -46 }, Head = { -16 }, Jaw = { 2 } }, "snap" },
			{ 0.6, { Root = { 0, 0, 0, 0, 0, -1.0 }, Neck = { -36 }, Head = { -10 }, Jaw = { -6 } }, "out" },
			{ 1.0, REST, "io" },
		},
	}),

	discharge = clip({
		marks = { zap = 0.9 },
		keys = {
			{ 0, REST },
			{ 0.7, { Root = { 0, 30, 0 }, Seg2 = { 0, 50, 0 }, Seg3 = { 0, 50, 0 }, Tail = { 0, 50, 0 }, Neck = { 30, -40, 0 }, Head = { 20, 0, 0 }, Jaw = { -20 } }, "io" },
			{ 0.9, { Root = { 0, -14, 0 }, Seg2 = { 0, -24, 0 }, Seg3 = { 0, -24, 0 }, Tail = { 0, -30, 0 }, Neck = { 10, 20, 0 }, Head = { 30, 0, 0 }, Jaw = { -40 } }, "snap" },
			{ 1.4, REST, "io" },
		},
		extra = function(out, t)
			if t > 0.2 and t < 0.9 then
				local q = math.sin(t * 70) * 3
				add(out, "Seg2", { 0, q, 0 })
				add(out, "Seg3", { 0, -q, 0 })
				add(out, "Tail", { 0, q * 1.5, 0 })
				add(out, "Head", { q, 0, 0 })
			end
		end,
	}),

	callbolt = clip({
		marks = { mark = 0.35, strike = 1.15 },
		keys = {
			{ 0, REST },
			{ 0.35, { Neck = { 34 }, Head = { 50 }, Jaw = { -40 }, Tail = { 0, 0, 0, 0, 0.6, 0 } }, "io" },
			{ 1.1, { Neck = { 38 }, Head = { 56 }, Jaw = { -44 }, Tail = { 0, 0, 0, 0, 0.6, 0 } }, "lin" },
			{ 1.15, { Neck = { -10 }, Head = { -10 }, Jaw = { -10 } }, "snap" },
			{ 1.6, REST, "io" },
		},
		extra = function(out, t)
			if t > 0.35 and t < 1.1 then
				add(out, "Head", { 0, math.sin(t * 9) * 8, 0 })
			end
		end,
	}),
}

return Eel
