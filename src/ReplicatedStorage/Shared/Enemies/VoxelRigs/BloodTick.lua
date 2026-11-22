--[[
	Blood Tick: an eight-legged skitter, the bloated abdomen swaying behind
	and pulsing.

	  bite  lunges and sinks its barbed jaws in at `hit`, drinking
	  leap  springs at you (the hop's own lunge carries it)
]]

local P = require(script.Parent.Player)
local Strides = require(script.Parent.Strides)
local add, addBoth, clip = P.add, P.addBoth, P.clip
local V = Vector3.new

local Tick = { voxel = 0.2 }

Tick.sockets = {
	jaws = { part = "Head", at = V(0, 4, -8.6), pivot = V(0, 5, -4) },
	belly = { part = "Body", at = V(0, 7, 3), pivot = V(0, 5, 0) },
}

function Tick.base(rig, ctx, out)
	local t = ctx.t
	local s, moving = P.gait(rig, ctx, 2.5, 8)
	Strides.tripod(out, s, moving, { first = 0, pairs = 4, swing = 22, lift = 22 })
	add(out, "Root", { math.sin(t * 2.2) * 2, 0, math.sin(s * 2) * 3 * moving, 0, math.sin(t * 2.2) * 0.04, 0 })
	add(out, "Head", { math.sin(t * 1.4) * 5, math.sin(t * 0.9) * 10, 0 })
end

local REST = {}
local SPRUNG = { Root = { -15, 0, 0, 0, 0.3, 0 }, Head = { 15 } }
for k = 0, 3 do
	SPRUNG["*Leg" .. k] = { 0, 0, -30 }
end

Tick.moves = {
	bite = clip({
		marks = { hit = 0.35 },
		keys = {
			{ 0, REST },
			{ 0.22, { Root = { 10, 0, 0, 0, 0.1, 0.3 }, Head = { 20 } }, "io" },
			{ 0.35, { Root = { -15, 0, 0, 0, -0.2, -0.6 }, Head = { -20 } }, "snap" },
			{ 0.8, { Root = { -12, 0, 0, 0, -0.2, -0.5 }, Head = { -18 } }, "lin" },
			{ 1.1, REST, "io" },
		},
		extra = function(out, t)
			if t > 0.35 and t < 0.8 then
				add(out, "Head", { math.sin(t * 35) * 4 })
			end
		end,
	}),

	leap = clip({
		keys = {
			{ 0, REST },
			{ 0.3, { Root = { 6, 0, 0, 0, -0.3, 0 } }, "io" },
			{ 0.45, SPRUNG, "snap" },
			{ 1.2, SPRUNG, "lin" },
		},
	}),
}

return Tick
