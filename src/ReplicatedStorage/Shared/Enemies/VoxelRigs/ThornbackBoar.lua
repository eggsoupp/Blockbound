--[[
	Thornback Boar: a quick, bouncing trot; standing, it roots at the ground
	with its snout and flicks its tail.

	  charge  paws the ground and snorts, then barrels forward head down
	          between `go` and `stop`
	  toss    dips its tusks and heaves them up at `hit`
]]

local P = require(script.Parent.Player)
local Strides = require(script.Parent.Strides)
local add, clip = P.add, P.clip
local V = Vector3.new

local Boar = { voxel = 0.2 }

Boar.sockets = {
	tusks = { part = "Head", at = V(0, 12, -23), pivot = V(0, 15, -11) },
	body = { part = "Body", at = V(0, 15, -8), pivot = V(0, 14, 0) },
}

function Boar.base(rig, ctx, out)
	local t = ctx.t
	local s, moving = P.gait(rig, ctx, 5, 9)
	Strides.trot(out, s, moving, { forePaw = false, hindPaw = false, swingFore = 32, swingHind = 28 })
	add(out, "Root", { math.sin(s * 2) * 3 * moving, 0, 0, 0, math.abs(math.sin(s)) * 0.4 * moving + math.sin(t * 1.4) * 0.04, 0 })
	local root = (1 - moving) * math.max(0, math.sin(t * 0.8)) ^ 4
	add(out, "Head", { -root * 24 + math.sin(t * 7) * 3 * root, math.sin(t * 0.5) * 12 * (1 - moving), 0 })
	add(out, "Tail", { 0, math.sin(t * 6) * 30, 0 })
end

local REST = {}

Boar.moves = {
	charge = clip({
		marks = { go = 0.65, stop = 1.8 },
		keys = {
			{ 0, REST },
			{ 0.55, { Root = { 6, 0, 0, 0, -0.2, 0.4 }, Head = { -24 } }, "io" },
			{ 1.8, { Root = { 6, 0, 0 }, Head = { -26 } }, "lin" },
			{ 2.1, REST, "io" },
		},
		extra = function(out, t)
			if t < 0.6 then
				local paw = math.sin(t * 22)
				add(out, "RightForeleg", { math.max(0, paw) * 40 })
				add(out, "Head", { math.sin(t * 30) * 3 })
			end
		end,
	}),

	toss = clip({
		marks = { hit = 0.35 },
		keys = {
			{ 0, REST },
			{ 0.22, { Root = { 6, 0, 0, 0, -0.2, 0.3 }, Head = { -30 } }, "out" },
			{ 0.35, { Root = { -10, 0, 0, 0, 0.2, -0.5 }, Head = { 36 }, ["*Foreleg"] = { 20 } }, "snap" },
			{ 0.75, REST, "io" },
		},
	}),
}

return Boar
