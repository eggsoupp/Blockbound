--[[
	Ember Beetle: a quick tripod scuttle, the lava seams of its shell
	breathing heat.

	  spray  turns its back on you and sprays burning spray from its vent
	         between `start` and `stop` (a bombardier)
	  butt   lowers its horn and butts at `hit`
]]

local P = require(script.Parent.Player)
local Strides = require(script.Parent.Strides)
local add, clip = P.add, P.clip
local V = Vector3.new

local Beetle = { voxel = 0.2 }

Beetle.sockets = {
	vent = { part = "Body", at = V(0, 4, 7), pivot = V(0, 4, 0) },
	horn = { part = "Head", at = V(0, 7.4, -9), pivot = V(0, 4, -4.4) },
}

function Beetle.base(rig, ctx, out)
	local t = ctx.t
	local s, moving = P.gait(rig, ctx, 2.5, 8)
	Strides.tripod(out, s, moving, { first = 0, swing = 24, lift = 22 })
	add(out, "Root", { math.sin(t * 1.8) * 1.5, 0, math.sin(s * 2) * 3 * moving, 0, math.abs(math.sin(s * 2)) * 0.08 * moving, 0 })
	add(out, "Head", { math.sin(t * 1.2) * 5, math.sin(t * 0.7) * 12, 0 })
end

local REST = {}
local AIMED = { Root = { 14, 180, 0, 0, 0.3, 0 } }

Beetle.moves = {
	spray = clip({
		marks = { start = 0.45, stop = 1.5 },
		keys = {
			{ 0, REST },
			{ 0.35, { Root = { 0, 180, 0, 0, 0.1, 0 } }, "io" },
			{ 0.45, AIMED, "snap" },
			{ 1.5, AIMED, "lin" },
			{ 1.85, REST, "io" },
		},
		extra = function(out, t)
			if t > 0.45 and t < 1.5 then
				add(out, "Root", { math.sin(t * 40) * 2, 0, 0 })
			end
		end,
	}),

	butt = clip({
		marks = { hit = 0.3 },
		keys = {
			{ 0, REST },
			{ 0.18, { Root = { 8, 0, 0, 0, 0, 0.2 }, Head = { 20 } }, "out" },
			{ 0.3, { Root = { -10, 0, 0, 0, -0.1, -0.5 }, Head = { -18 } }, "snap" },
			{ 0.65, REST, "io" },
		},
	}),
}

return Beetle
