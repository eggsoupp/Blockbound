--[[
	Woolly Tusker: a slow, swaying plod, the trunk swinging and the head
	nodding; grazing, it lowers the trunk to the snow.

	  charge  rears and trumpets, trunk high, then lowers its tusks and
	          charges between `go` and `stop`
	  stomp   rears on its hind legs and crashes down at `hit`
]]

local P = require(script.Parent.Player)
local Strides = require(script.Parent.Strides)
local add, clip = P.add, P.clip
local V = Vector3.new

local Tusker = { voxel = 0.2 }

Tusker.sockets = {
	tusks = { part = "Head", at = V(0, 20, -32), pivot = V(0, 27, -13) },
	trunk = { part = "Trunk", at = V(0, 8, -22), pivot = V(0, 25, -22) },
	body = { part = "Body", at = V(0, 22, -12), pivot = V(0, 22, 0) },
}

function Tusker.base(rig, ctx, out)
	local t = ctx.t
	local s, moving = P.gait(rig, ctx, 8, 6)
	Strides.trot(out, s, moving, { forePaw = false, hindPaw = false, swingFore = 20, swingHind = 18 })
	add(out, "Root", { 0, math.sin(s) * 3 * moving, math.sin(s) * 3 * moving, 0, math.abs(math.sin(s)) * 0.25 * moving + math.sin(t * 0.7) * 0.05, 0 })
	local graze = (1 - moving) * math.max(0, math.sin(t * 0.4)) ^ 3
	add(out, "Head", { math.sin(s * 2) * 3 * moving - graze * 14 + math.sin(t * 0.6) * 2, math.sin(t * 0.3) * 10 * (1 - moving), 0 })
	add(out, "Trunk", { math.sin(t * 1.1) * 10 - graze * 10, math.sin(t * 0.8) * 16, 0 })
	add(out, "Tail", { 0, math.sin(t * 2) * 20, 0 })
end

local REST = {}

Tusker.moves = {
	charge = clip({
		marks = { go = 0.75, stop = 1.95 },
		keys = {
			{ 0, REST },
			{ 0.45, { Root = { 14, 0, 0, 0, 0.6, 0.6 }, Head = { 20 }, Trunk = { 80 }, ["*Foreleg"] = { 30 } }, "io" },
			{ 0.75, { Root = { -4, 0, 0, 0, 0, -0.2 }, Head = { -20 }, Trunk = { 10 } }, "snap" },
			{ 1.95, { Root = { -4, 0, 0 }, Head = { -22 }, Trunk = { 14 } }, "lin" },
			{ 2.3, REST, "io" },
		},
	}),

	stomp = clip({
		marks = { hit = 0.85 },
		keys = {
			{ 0, REST },
			{ 0.6, { Root = { 22, 0, 0, 0, 1.2, 1.4 }, Head = { 20 }, Trunk = { 60 }, ["*Foreleg"] = { 50 }, ["*Hindleg"] = { -20 } }, "io" },
			{ 0.85, { Root = { -6, 0, 0, 0, -0.4, -0.4 }, Head = { -14 }, Trunk = { -10 }, ["*Foreleg"] = { -10 }, ["*Hindleg"] = { 6 } }, "in" },
			{ 1.4, REST, "io" },
		},
	}),
}

return Tusker
