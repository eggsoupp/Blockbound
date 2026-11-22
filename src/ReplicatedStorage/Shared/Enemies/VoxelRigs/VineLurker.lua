--[[
	Vine Lurker: the bulb shuffles on its roots; the stalk sways the trap
	head about, which opens and shuts as if tasting the air; the vines drift.

	  snap   draws the stalk back with the trap wide, then strikes and snaps
	         it shut at `hit`
	  lash   whips the right vine out at `hit`, hauling in what it catches
	  spit   jerks the head forward three times, spitting thorns at `f1`,
	         `f2`, `f3`
]]

local P = require(script.Parent.Player)
local add, clip = P.add, P.clip
local V = Vector3.new

local Lurker = { voxel = 0.2 }

Lurker.sockets = {
	mouth = { part = "Head", at = V(0, 25, -15), pivot = V(0, 25, -3) },
	rightVine = { part = "RightVine", at = V(13, 6, -9), pivot = V(5, 9, -2) },
}

function Lurker.base(rig, ctx, out)
	local t = ctx.t
	local s, moving = P.gait(rig, ctx, 3, 4)
	add(out, "Root", { 0, math.sin(t * 0.4) * 10, math.sin(s) * 6 * moving, 0, math.abs(math.sin(s)) * 0.3 * moving, 0 })
	add(out, "Stalk", { math.sin(t * 0.9) * 8 - 6 * moving, math.sin(t * 0.6) * 14, math.sin(t * 0.75) * 6 })
	local open = (0.5 + 0.5 * math.sin(t * 1.6)) * 14
	add(out, "Head", { open * 0.6 })
	add(out, "Jaw", { -open })
	add(out, "RightVine", { math.sin(t * 1.2) * 12, math.sin(t * 0.8) * 14, 0 })
	add(out, "LeftVine", { math.sin(t * 1.2 + 1.5) * 12, -math.sin(t * 0.8 + 1) * 14, 0 })
end

local REST = {}

Lurker.moves = {
	snap = clip({
		marks = { hit = 0.42 },
		keys = {
			{ 0, REST },
			{ 0.3, { Stalk = { 26 }, Head = { 40 }, Jaw = { -40 } }, "out" },
			{ 0.42, { Stalk = { -46 }, Head = { -2 }, Jaw = { 2 } }, "snap" },
			{ 0.6, { Stalk = { -36 }, Head = { 0 }, Jaw = { 0 } }, "out" },
			{ 1.0, REST, "io" },
		},
		extra = function(out, t)
			if t > 0.42 and t < 0.7 then
				add(out, "Head", { 0, math.sin((t - 0.42) * 50) * 14, 0 })
			end
		end,
	}),

	lash = clip({
		marks = { hit = 0.45 },
		keys = {
			{ 0, REST },
			{ 0.3, { Stalk = { 0, 20, 0 }, RightVine = { 40, 60, 0 } }, "io" },
			{ 0.45, { Stalk = { -10, -10, 0 }, RightVine = { -10, -50, 0 } }, "snap" },
			{ 0.75, { RightVine = { 30, 20, 0 } }, "io" },
			{ 1.1, REST, "io" },
		},
	}),

	spit = clip({
		marks = { f1 = 0.45, f2 = 0.7, f3 = 0.95 },
		keys = {
			{ 0, REST },
			{ 0.35, { Stalk = { 14 }, Head = { 20 }, Jaw = { -16 } }, "io" },
			{ 0.45, { Stalk = { -14 }, Head = { 6 }, Jaw = { -24 } }, "snap" },
			{ 0.6, { Stalk = { 10 }, Head = { 18 }, Jaw = { -14 } }, "io" },
			{ 0.7, { Stalk = { -14 }, Head = { 6 }, Jaw = { -24 } }, "snap" },
			{ 0.85, { Stalk = { 10 }, Head = { 18 }, Jaw = { -14 } }, "io" },
			{ 0.95, { Stalk = { -16 }, Head = { 4 }, Jaw = { -26 } }, "snap" },
			{ 1.3, REST, "io" },
		},
	}),
}

return Lurker
