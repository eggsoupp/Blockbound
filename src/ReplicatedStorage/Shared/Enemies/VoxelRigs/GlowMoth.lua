--[[
	Glow Moth: flutters on broad slow beats (the hind wings a beat behind),
	bobbing with each stroke, feathery antennae drifting.

	  dust  claps its wings high and sheds glowing dust round itself at `hit`
	  dart  dives straight at you between `go` and `stop`
]]

local P = require(script.Parent.Player)
local add, clip = P.add, P.clip
local V = Vector3.new

local Moth = { voxel = 0.2 }

Moth.sockets = {
	body = { part = "Body", at = V(0, 14, 0), pivot = V(0, 14, 0) },
	head = { part = "Head", at = V(0, 14.4, -5), pivot = V(0, 14, -3) },
}

local function beat(out, t, rate, size)
	local w = math.sin(t * rate) * size
	local hind = math.sin(t * rate - 0.7) * size * 0.4
	add(out, "RightWing", { 0, 0, w })
	add(out, "LeftWing", { 0, 0, -w })
	add(out, "RightHindwing", { 0, 0, hind })
	add(out, "LeftHindwing", { 0, 0, -hind })
	return math.cos(t * rate)
end

function Moth.base(rig, ctx, out)
	local t = ctx.t
	local _, moving = P.gait(rig, ctx, 4, 8)
	local lift = beat(out, t, 8, 35)
	add(out, "Root", { -10 * moving + math.sin(t * 0.9) * 4, math.sin(t * 0.5) * 15, math.sin(t * 0.7) * 6, 0, 0.3 + lift * 0.12 + math.sin(t * 0.8) * 0.2, 0 })
	add(out, "Head", { math.sin(t * 1.1) * 5, math.sin(t * 0.7) * 10, 0 })
end

local REST = {}
local DIVE = { Root = { -30, 0, 0, 0, -0.3, 0 }, ["*Wing"] = { 0, -20, 20 }, ["*Hindwing"] = { 0, -10, 10 } }

Moth.moves = {
	dust = clip({
		marks = { hit = 0.6 },
		keys = {
			{ 0, REST },
			{ 0.4, { Root = { 6, 0, 0, 0, 0.5, 0 }, ["*Wing"] = { 0, 0, 75 }, ["*Hindwing"] = { 0, 0, 30 } }, "io" },
			{ 0.6, { Root = { -4, 0, 0, 0, 0.2, 0 }, ["*Wing"] = { 0, 0, -35 }, ["*Hindwing"] = { 0, 0, -15 } }, "snap" },
			{ 1.0, REST, "io" },
		},
	}),

	dart = clip({
		marks = { go = 0.3, stop = 0.8 },
		keys = {
			{ 0, REST },
			{ 0.25, { Root = { 12, 0, 0, 0, 0.4, 0.3 }, ["*Wing"] = { 0, 0, 60 } }, "io" },
			{ 0.35, DIVE, "snap" },
			{ 0.8, DIVE, "lin" },
			{ 1.1, REST, "io" },
		},
	}),
}

return Moth
