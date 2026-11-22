--[[
	Crystal Mite: a fast skitter on spindly legs, the crystal cluster on its
	back shimmering as it sways.

	  bite   darts its head in at `hit`
	  flare  crouches and its crystals flare, shards bursting round it at
	         `hit`
]]

local P = require(script.Parent.Player)
local Strides = require(script.Parent.Strides)
local add, clip = P.add, P.clip
local V = Vector3.new

local Mite = { voxel = 0.2 }

Mite.sockets = {
	crystals = { part = "Crystals", at = V(0, 10, 0), pivot = V(0, 4.6, 0) },
}

function Mite.base(rig, ctx, out)
	local t = ctx.t
	local s, moving = P.gait(rig, ctx, 1.8, 9)
	Strides.tripod(out, s, moving, { first = 0, swing = 26, lift = 24 })
	add(out, "Root", { 0, 0, math.sin(s * 2) * 3 * moving, 0, math.abs(math.sin(s * 2)) * 0.06 * moving, 0 })
	add(out, "Crystals", { math.sin(t * 1.7) * 2, math.sin(t * 0.9) * 6, 0 })
end

local REST = {}

Mite.moves = {
	bite = clip({
		marks = { hit = 0.25 },
		keys = {
			{ 0, REST },
			{ 0.15, { Root = { 10, 0, 0, 0, 0.05, 0.2 } }, "out" },
			{ 0.25, { Root = { -14, 0, 0, 0, -0.05, -0.4 } }, "snap" },
			{ 0.55, REST, "io" },
		},
	}),

	flare = clip({
		marks = { hit = 0.6 },
		keys = {
			{ 0, REST },
			{ 0.45, { Root = { 0, 0, 0, 0, -0.25, 0 }, Crystals = { 0, 30, 0, 0, -0.1, 0 } }, "io" },
			{ 0.6, { Root = { 0, 0, 0, 0, 0.2, 0 }, Crystals = { 0, -20, 0, 0, 0.35, 0 } }, "snap" },
			{ 1.0, REST, "io" },
		},
	}),
}

return Mite
