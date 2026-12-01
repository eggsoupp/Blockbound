--[[
	Pill Bug: a busy scuttle on many little legs, feelers waving.

	  roll  curls into an armoured ball and rolls at you between `go` and
	        `stop`
	  nip   rears its head plate and nips at `hit`
]]

local P = require(script.Parent.Player)
local Strides = require(script.Parent.Strides)
local add, addBoth, clip = P.add, P.addBoth, P.clip
local V = Vector3.new

local Bug = { voxel = 0.2 }

Bug.sockets = {
	body = { part = "Body", at = V(0, 4, 0), pivot = V(0, 4, 0) },
	head = { part = "Front", at = V(0, 3, -8), pivot = V(0, 3, -3) },
}

local CURLED = { Root = { 0, 0, 0, 0, 0.5, 0 }, Front = { -85 }, Back = { 85 } }
for k = 0, 2 do
	CURLED["*Leg" .. k] = { 0, 0, -40 }
end

function Bug.base(rig, ctx, out)
	local t = ctx.t
	local s, moving = P.gait(rig, ctx, 1.6, 6)
	Strides.tripod(out, s, moving, { first = 0, swing = 26, lift = 16 })
	add(out, "Front", { math.sin(t * 1.6) * 4, math.sin(t * 1.1) * 8, 0 })
	add(out, "Back", { math.sin(t * 1.6 + 1) * 3, -math.sin(t * 1.1) * 5, 0 })
	add(out, "Root", { 0, 0, math.sin(s * 2) * 2 * moving, 0, 0, 0 })
end

local REST = {}

Bug.moves = {
	roll = clip({
		marks = { go = 0.4, stop = 1.4 },
		keys = {
			{ 0, REST },
			{ 0.35, CURLED, "io" },
			{ 1.4, CURLED, "lin" },
			{ 1.7, REST, "io" },
		},
		extra = function(out, t)
			if t > 0.35 and t < 1.45 then
				add(out, "Root", { -(t - 0.35) * 1000, 0, 0 })
			end
		end,
	}),

	nip = clip({
		marks = { hit = 0.3 },
		keys = {
			{ 0, REST },
			{ 0.18, { Root = { 0, 0, 0, 0, 0.1, 0.2 }, Front = { 25 } }, "out" },
			{ 0.3, { Root = { 0, 0, 0, 0, 0, -0.4 }, Front = { -20 } }, "snap" },
			{ 0.6, REST, "io" },
		},
	}),
}

return Bug
