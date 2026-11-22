--[[
	Lantern Angler: waddles on its stubby legs; the lure bobs and sways in
	front of its face and the underbite works open and shut.

	  flash  swings the lure down in front of its face and flashes at `flash`
	  bite   gapes wide and lunges, snapping at `hit`
	  lunge  a leap with the jaw wide (the hop lunge carries it)
]]

local P = require(script.Parent.Player)
local Strides = require(script.Parent.Strides)
local add, clip = P.add, P.clip
local V = Vector3.new

local Angler = { voxel = 0.2 }

Angler.sockets = {
	lure = { part = "Lure", at = V(0, 21, -13), pivot = V(0, 19, -3) },
	mouth = { part = "Jaw", at = V(0, 10, -12), pivot = V(0, 9, -4) },
}

function Angler.base(rig, ctx, out)
	local t = ctx.t
	local s, moving = P.gait(rig, ctx, 3.5, 6)
	Strides.walk(out, s, moving, { thigh = "Leg", shin = false, arm = false, swing = 34 })
	add(out, "Root", { 0, math.sin(s) * 8 * moving, math.sin(s) * 10 * moving + math.sin(t * 1.1) * 2, 0, math.abs(math.sin(s)) * 0.3 * moving, 0 })
	add(out, "Lure", { math.sin(t * 1.8) * 10, math.sin(t * 1.2) * 18, 0 })
	add(out, "Jaw", { -(0.5 + 0.5 * math.sin(t * 1.4)) * 10 })
end

local REST = {}

Angler.moves = {
	flash = clip({
		marks = { flash = 0.55 },
		keys = {
			{ 0, REST },
			{ 0.4, { Root = { 10, 0, 0 }, Lure = { -40 }, Jaw = { -6 } }, "io" },
			{ 0.55, { Root = { -6, 0, 0 }, Lure = { -60 }, Jaw = { -14 } }, "snap" },
			{ 1.0, REST, "io" },
		},
		extra = function(out, t)
			if t > 0.3 and t < 0.55 then
				add(out, "Lure", { 0, math.sin(t * 50) * 10, 0 })
			end
		end,
	}),

	bite = clip({
		marks = { hit = 0.4 },
		keys = {
			{ 0, REST },
			{ 0.28, { Root = { 14, 0, 0, 0, 0.2, 0.4 }, Jaw = { -50 }, Lure = { 30 } }, "out" },
			{ 0.4, { Root = { -16, 0, 0, 0, 0, -1.0 }, Jaw = { 4 }, Lure = { -20 } }, "snap" },
			{ 0.8, REST, "io" },
		},
	}),

	lunge = clip({
		keys = {
			{ 0, REST },
			{ 0.3, { Root = { 10, 0, 0, 0, -0.5, 0 }, Jaw = { -20 }, ["*Leg"] = { 30 } }, "out" },
			{ 0.48, { Root = { -14, 0, 0, 0, 0.3, 0 }, Jaw = { -55 }, Lure = { 30 }, ["*Leg"] = { -40 } }, "snap" },
			{ 1.2, { Root = { -10, 0, 0, 0, 0.3, 0 }, Jaw = { -50 }, ["*Leg"] = { -30 } }, "lin" },
		},
	}),
}

return Angler
