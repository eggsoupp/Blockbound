--[[
	Scarab Beetle: a quick tripod scuttle with the body bobbing.

	  roll   tucks in and rolls at you, spinning, between `go` and `stop`
	  pinch  rears its toothed head and snaps down at `hit`
]]

local P = require(script.Parent.Player)
local Strides = require(script.Parent.Strides)
local add, clip = P.add, P.clip
local V = Vector3.new

local Scarab = { voxel = 0.2 }

Scarab.sockets = {
	body = { part = "Body", at = V(0, 8, 0), pivot = V(0, 7, 0) },
	head = { part = "Head", at = V(0, 8, -13), pivot = V(0, 7, -7) },
}

local ROLLED = { Root = { 0, 0, 0, 0, 0.6, 0 }, Head = { 30 } }
for k = 1, 3 do
	ROLLED["*Leg" .. k] = { 0, 0, 55 }
end

function Scarab.base(rig, ctx, out)
	local t = ctx.t
	local s, moving = P.gait(rig, ctx, 2.5, 8)
	Strides.tripod(out, s, moving, { swing = 26, lift = 24 })
	add(out, "Root", { 0, 0, math.sin(s * 2) * 3 * moving, 0, math.abs(math.sin(s * 2)) * 0.1 * moving + math.sin(t * 2) * 0.02, 0 })
	add(out, "Head", { math.sin(t * 1.2) * 6, math.sin(t * 0.6) * 14, 0 })
end

local REST = {}

Scarab.moves = {
	roll = clip({
		marks = { go = 0.4, stop = 1.4 },
		keys = {
			{ 0, REST },
			{ 0.35, ROLLED, "io" },
			{ 1.4, ROLLED, "lin" },
			{ 1.7, REST, "io" },
		},
		extra = function(out, t)
			if t > 0.35 and t < 1.45 then
				add(out, "Root", { -(t - 0.35) * 1000, 0, 0 })
			end
		end,
	}),

	pinch = clip({
		marks = { hit = 0.3 },
		keys = {
			{ 0, REST },
			{ 0.18, { Root = { -10, 0, 0, 0, 0.1, 0.2 }, Head = { 30 } }, "out" },
			{ 0.3, { Root = { 8, 0, 0, 0, 0, -0.4 }, Head = { -20 } }, "snap" },
			{ 0.6, REST, "io" },
		},
	}),
}

return Scarab
