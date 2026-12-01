--[[
	Ember Imp: bounces along on its toes, wings beating, tail swishing,
	never still.

	  throw  winds the right arm back with a fireball in it and hurls it at
	         `fire`
	  claw   hops in and rakes both claws down at `hit`
]]

local P = require(script.Parent.Player)
local Strides = require(script.Parent.Strides)
local add, clip = P.add, P.clip
local V = Vector3.new

local Imp = { voxel = 0.2 }

Imp.sockets = {
	hand = { part = "RightArm", at = V(6.6, 10.5, -1.8), pivot = V(4.5, 16, 0) },
	face = { part = "Head", at = V(0, 21, -4), pivot = V(0, 18, -0.5) },
}

function Imp.base(rig, ctx, out)
	local t = ctx.t
	local s, moving = P.gait(rig, ctx, 3, 7)
	Strides.walk(out, s, moving, { thigh = "Leg", shin = false, arm = "Arm", swing = 30, armSwing = 26 })
	local bounce = math.abs(math.sin(s * 1)) * moving + math.max(0, math.sin(t * 5)) * 0.4 * (1 - moving)
	add(out, "Root", { -8 * moving, 0, math.sin(t * 2.3) * 4, 0, bounce * 0.5, 0 })
	add(out, "Head", { math.sin(t * 3) * 5, math.sin(t * 0.9) * 18, math.sin(t * 1.6) * 8 })
	local flap = math.sin(t * 9) * 35
	add(out, "RightWing", { 0, -10, flap })
	add(out, "LeftWing", { 0, 10, -flap })
	add(out, "Tail", { math.sin(t * 2.6) * 10, math.sin(t * 3.4) * 25, 0 })
end

local REST = {}

Imp.moves = {
	throw = clip({
		marks = { fire = 0.45 },
		keys = {
			{ 0, REST },
			{ 0.3, { Root = { 10, 30, 0, 0, 0.4, 0 }, RightArm = { -60, 0, 30 }, LeftArm = { 40, 0, -20 }, Head = { 0, -20, 0 } }, "io" },
			{ 0.45, { Root = { -12, -24, 0, 0, 0.2, -0.3 }, RightArm = { 150, 0, -10 }, LeftArm = { -20, 0, -20 }, Head = { -6, 16, 0 } }, "snap" },
			{ 0.6, { Root = { -10, -26, 0, 0, 0, -0.2 }, RightArm = { 110, 0, -10 } }, "out" },
			{ 0.9, REST, "io" },
		},
	}),

	claw = clip({
		marks = { hit = 0.35 },
		keys = {
			{ 0, REST },
			{ 0.2, { Root = { 12, 0, 0, 0, 1.0, 0.3 }, ["*Arm"] = { 170, 0, 20 }, ["*Leg"] = { -30 } }, "out" },
			{ 0.35, { Root = { -20, 0, 0, 0, -0.1, -0.8 }, ["*Arm"] = { 40, 0, -10 }, ["*Leg"] = { 30 } }, "snap" },
			{ 0.7, REST, "io" },
		},
	}),
}

return Imp
