--[[
	Lumen Owl: hovers on steady wingbeats (the tips a beat behind the
	wings), the body bobbing with each stroke and the head swivelling round
	the way an owl's does.

	  volley  sweeps its wings forward, each stroke flinging a feather at
	          `f1` .. `f4`
	  dive    folds its wings and dives talons first between `go` and `stop`
	  flash   spreads its wings high and flashes at `flash`
]]

local P = require(script.Parent.Player)
local add, clip = P.add, P.clip
local V = Vector3.new

local Owl = { voxel = 0.2 }

Owl.sockets = {
	chest = { part = "Body", at = V(0, 21, -5), pivot = V(0, 22, 0) },
	eyes = { part = "Head", at = V(0, 30.5, -5), pivot = V(0, 27, -0.5) },
}

local function beat(out, t, rate, size)
	local w = math.sin(t * rate) * size
	local tip = math.sin(t * rate - 0.8) * size * 0.8
	add(out, "RightWing", { 0, 0, w })
	add(out, "LeftWing", { 0, 0, -w })
	add(out, "RightWingTip", { 0, 0, tip })
	add(out, "LeftWingTip", { 0, 0, -tip })
	return math.cos(t * rate)
end

function Owl.base(rig, ctx, out)
	local t = ctx.t
	local _, moving = P.gait(rig, ctx, 8, 10)
	local lift = beat(out, t, 7, 34)
	add(out, "Root", { -12 * moving, 0, math.sin(t * 0.7) * 3, 0, 0.6 + lift * 0.25, 0 })
	add(out, "Head", { math.sin(t * 0.6) * 5, math.sin(t * 0.37) * 70, math.sin(t * 0.9) * 10 })
	add(out, "RightTalon", { 10 * moving, 0, 0 })
	add(out, "LeftTalon", { 10 * moving, 0, 0 })
	add(out, "Tail", { 10 * moving + math.sin(t * 1.4) * 4 })
end

local REST = {}

Owl.moves = {
	volley = clip({
		marks = { f1 = 0.5, f2 = 0.62, f3 = 0.74, f4 = 0.86 },
		keys = {
			{ 0, REST },
			{ 0.4, { Root = { -14, 0, 0, 0, 0.6, 0.4 }, Head = { 6 }, ["*Wing"] = { 0, 30, 30 } }, "io" },
			{ 0.9, { Root = { 6, 0, 0, 0, 0.6, -0.2 }, Head = { -6 }, ["*Wing"] = { 0, -30, 0 } }, "lin" },
			{ 1.3, REST, "io" },
		},
		extra = function(out, t)
			if t > 0.45 and t < 0.95 then
				beat(out, t, 26, 30)
			end
		end,
	}),

	dive = clip({
		marks = { go = 0.5, stop = 1.4 },
		keys = {
			{ 0, REST },
			{ 0.4, { Root = { 20, 0, 0, 0, 1.4, 0 }, Head = { 20 }, ["*Wing"] = { 0, 0, 70 }, ["*WingTip"] = { 0, 0, 20 } }, "io" },
			{ 0.5, { Root = { -30, 0, 0, 0, -0.4, 0 }, Head = { -10 }, ["*Wing"] = { 0, -50, -10 }, ["*WingTip"] = { 0, -30, 0 }, ["*Talon"] = { -70 } }, "snap" },
			{ 1.4, { Root = { -30, 0, 0, 0, -0.4, 0 }, Head = { -10 }, ["*Wing"] = { 0, -50, -10 }, ["*WingTip"] = { 0, -30, 0 }, ["*Talon"] = { -70 } }, "lin" },
			{ 1.8, REST, "io" },
		},
	}),

	flash = clip({
		marks = { flash = 0.6 },
		keys = {
			{ 0, REST },
			{ 0.45, { Root = { -10, 0, 0, 0, 1.0, 0 }, Head = { 16 }, ["*Wing"] = { 0, 10, 75 }, ["*WingTip"] = { 0, 0, 25 } }, "io" },
			{ 0.6, { Root = { -14, 0, 0, 0, 1.2, 0 }, Head = { 22 }, ["*Wing"] = { 0, 14, 85 }, ["*WingTip"] = { 0, 0, 30 } }, "snap" },
			{ 1.1, REST, "io" },
		},
	}),
}

return Owl
