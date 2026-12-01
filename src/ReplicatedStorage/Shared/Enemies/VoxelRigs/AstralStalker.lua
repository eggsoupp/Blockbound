--[[
	Astral Stalker: a low, prowling trot, shoulders rolling; standing, it
	crouches and its tail curls and flicks.

	  blink   sinks low and fades at `vanish`, reappears mid-leap at
	          `appear` and swipes at `hit`
	  pounce  crouches and springs, forelegs reaching (the hop lunge carries it)
	  nova    arches, head thrown up, and slams down bursting stars at `hit`
]]

local P = require(script.Parent.Player)
local Strides = require(script.Parent.Strides)
local add, clip = P.add, P.clip
local V = Vector3.new

local Cat = { voxel = 0.2 }

Cat.sockets = {
	chest = { part = "Body", at = V(0, 19, -14), pivot = V(0, 18, 0) },
	mouth = { part = "Head", at = V(0, 21, -25), pivot = V(0, 21, -13) },
	tail = { part = "Tail", at = V(0, 25.5, 35), pivot = V(0, 20, 16) },
}

function Cat.base(rig, ctx, out)
	local t = ctx.t
	local s, moving = P.gait(rig, ctx, 7, 11)
	Strides.trot(out, s, moving, { swingFore = 30, swingHind = 26, foldFore = 48, foldHind = 30 })
	local prowl = 1 - moving
	add(out, "Root", { math.sin(s * 2) * 2 * moving + 3 * prowl, math.sin(s) * 4 * moving, 0, 0, -0.35 * prowl + math.abs(math.sin(s)) * 0.3 * moving + math.sin(t * 1.4) * 0.04, 0 })
	add(out, "Head", { -8 * moving - 6 * prowl + math.sin(t * 1.4) * 2, math.sin(t * 0.45) * 20 * prowl, 0 })
	add(out, "Jaw", { -(math.max(0, math.sin(t * 0.6)) ^ 8) * 14 })
	add(out, "Tail", { -10 + math.sin(t * 1.3) * 8, math.sin(t * 2.4) * 22, 0 })
end

local REST = {}

Cat.moves = {
	blink = clip({
		marks = { vanish = 0.35, appear = 0.75, hit = 0.95 },
		keys = {
			{ 0, REST },
			{ 0.35, { Root = { -6, 0, 0, 0, -1.4, 0.4 }, Head = { -10 }, ["*Foreleg"] = { -20 }, ["*Forepaw"] = { 40 }, ["*Hindleg"] = { 30 }, ["*Hindpaw"] = { -40 } }, "in" },
			{ 0.75, { Root = { 14, 0, 0, 0, 1.2, 0 }, Head = { 14 }, Jaw = { -30 }, RightForeleg = { 120 }, RightForepaw = { 20 }, LeftForeleg = { 50 }, ["*Hindleg"] = { -40 } }, "snap" },
			{ 0.95, { Root = { -14, 0, 0, 0, -0.2, -0.6 }, Head = { -10 }, Jaw = { -10 }, RightForeleg = { -10 }, RightForepaw = { -20 }, LeftForeleg = { 20 } }, "snap" },
			{ 1.4, REST, "io" },
		},
	}),

	pounce = clip({
		keys = {
			{ 0, REST },
			{ 0.3, { Root = { 10, 0, 0, 0, -0.8, 0.6 }, Head = { -8 }, ["*Foreleg"] = { -10 }, ["*Forepaw"] = { 30 }, ["*Hindleg"] = { 30 }, ["*Hindpaw"] = { -34 }, Tail = { 14 } }, "out" },
			{ 0.48, { Root = { -10, 0, 0, 0, 0.4, 0 }, Head = { 10 }, Jaw = { -34 }, ["*Foreleg"] = { 70 }, ["*Forepaw"] = { 20 }, ["*Hindleg"] = { -50 }, ["*Hindpaw"] = { -20 }, Tail = { -24 } }, "snap" },
			{ 1.2, { Root = { -6, 0, 0, 0, 0.3, 0 }, Head = { 4 }, Jaw = { -30 }, ["*Foreleg"] = { 60 }, ["*Hindleg"] = { -44 } }, "lin" },
		},
	}),

	nova = clip({
		marks = { hit = 0.8 },
		keys = {
			{ 0, REST },
			{ 0.55, { Root = { 16, 0, 0, 0, 0.6, 0.6 }, Head = { 36 }, Jaw = { -30 }, ["*Foreleg"] = { 60 }, ["*Forepaw"] = { -40 }, ["*Hindleg"] = { -10 }, Tail = { -30 } }, "io" },
			{ 0.8, { Root = { -12, 0, 0, 0, -0.6, -0.4 }, Head = { -14 }, Jaw = { -6 }, ["*Foreleg"] = { -16 }, ["*Hindleg"] = { 20 }, Tail = { 10 } }, "in" },
			{ 1.3, REST, "io" },
		},
	}),
}

return Cat
