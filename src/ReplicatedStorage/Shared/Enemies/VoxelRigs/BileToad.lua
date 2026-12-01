--[[
	Bile Toad: sits and breathes, its throat sac swelling; it gets about in
	short squat hops (the hind feet push, the body bounces) and blinks its
	head about.

	  spit    rears, the sac swells, and it lurches forward and spits at `spit`
	  tongue  gapes and shoots the tongue out at `out`; reels it in at `back`
	  slam    crouches, leaps high (`up`) and belly-flops at `land`
]]

local P = require(script.Parent.Player)
local add, clip = P.add, P.clip
local V = Vector3.new

local Toad = { voxel = 0.2 }

Toad.sockets = {
	mouth = { part = "Head", at = V(0, 13, -20), pivot = V(0, 15, -8) },
	sac = { part = "Jaw", at = V(0, 7, -15), pivot = V(0, 12, -8) },
	body = { part = "Body", at = V(0, 8, 0), pivot = V(0, 12, 0) },
}

function Toad.base(rig, ctx, out)
	local t = ctx.t
	local s, moving = P.gait(rig, ctx, 4, 6)
	local hop = math.max(0, math.sin(s))
	add(out, "Root", { -hop * 10 * moving, math.sin(t * 0.5) * 6 * (1 - moving), 0, 0, hop * 1.4 * moving, 0 })
	add(out, "RightThigh", { -hop * 30 * moving })
	add(out, "LeftThigh", { -hop * 30 * moving })
	add(out, "RightFoot", { hop * 50 * moving })
	add(out, "LeftFoot", { hop * 50 * moving })
	add(out, "RightForeleg", { hop * 24 * moving })
	add(out, "LeftForeleg", { hop * 24 * moving })

	local breathe = math.sin(t * 2.2)
	add(out, "Jaw", { 0, 0, 0, 0, -0.15 - breathe * 0.15, 0 })
	add(out, "Head", { math.sin(t * 0.7) * 3 + hop * 8 * moving, math.sin(t * 0.31) * 14, 0 })
end

local REST = {}

Toad.moves = {
	spit = clip({
		marks = { spit = 0.55 },
		keys = {
			{ 0, REST },
			{ 0.4, { Root = { 14, 0, 0, 0, 0.2, 0.4 }, Head = { 22, 0, 0 }, Jaw = { 0, 0, 0, 0, -0.6, 0 }, ["*Foreleg"] = { -14 } }, "io" },
			{ 0.55, { Root = { -14, 0, 0, 0, -0.1, -0.6 }, Head = { -16, 0, 0 }, Jaw = { -28, 0, 0, 0, -0.2, 0 }, ["*Foreleg"] = { 20 } }, "snap" },
			{ 0.75, { Root = { -10, 0, 0, 0, 0, -0.4 }, Head = { -10, 0, 0 }, Jaw = { -18 } }, "out" },
			{ 1.1, REST, "io" },
		},
	}),

	tongue = clip({
		marks = { out = 0.35, back = 0.7 },
		keys = {
			{ 0, REST },
			{ 0.25, { Root = { 6, 0, 0, 0, 0, 0.3 }, Head = { 10, 0, 0 }, Jaw = { -30 } }, "io" },
			{ 0.35, { Root = { -8, 0, 0, 0, 0, -0.4 }, Head = { -6, 0, 0 }, Jaw = { -36 }, Tongue = { 0, 0, 0, 0, 0, -2.4 } }, "snap" },
			{ 0.62, { Root = { -8, 0, 0, 0, 0, -0.4 }, Head = { -6, 0, 0 }, Jaw = { -36 }, Tongue = { 0, 0, 0, 0, 0, -2.4 } }, "lin" },
			{ 0.7, { Root = { 4, 0, 0, 0, 0, 0.2 }, Head = { 4, 0, 0 }, Jaw = { -20 }, Tongue = { 0, 0, 0, 0, 0, 0 } }, "snap" },
			{ 0.82, { Jaw = { 0 } }, "snap" },
			{ 1.1, REST, "io" },
		},
	}),

	slam = clip({
		marks = { up = 0.45, land = 0.95 },
		keys = {
			{ 0, REST },
			{ 0.35, { Root = { 8, 0, 0, 0, -0.6, 0 }, ["*Thigh"] = { 20 }, ["*Foot"] = { -20 }, ["*Foreleg"] = { -10 } }, "io" },
			{ 0.7, { Root = { -16, 0, 0, 0, 4.2, 0 }, Head = { 14, 0, 0 }, Jaw = { -16 }, ["*Thigh"] = { -40 }, ["*Foot"] = { 70 }, ["*Foreleg"] = { 50 } }, "out" },
			{ 0.95, { Root = { 6, 0, 0, 0, -0.5, 0 }, Head = { -6, 0, 0 }, Jaw = { 0 }, ["*Thigh"] = { 30 }, ["*Foot"] = { -30 }, ["*Foreleg"] = { -30 } }, "in" },
			{ 1.15, { Root = { 2, 0, 0, 0, -0.3, 0 }, ["*Thigh"] = { 20 }, ["*Foreleg"] = { -20 } }, "out" },
			{ 1.5, REST, "io" },
		},
	}),
}

return Toad
