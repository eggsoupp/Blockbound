--[[
	Dune Mummy: a slow shamble, one leg dragging, arms half raised in front
	of it, the wrapped head lolling.

	  lash    flings a bandage out from the right hand at `hit` and drags
	          back what it catches
	  breath  leans in and breathes a cursed sand cloud from `start` to `stop`
	  slam    brings both fists down overhead at `hit`
]]

local P = require(script.Parent.Player)
local Strides = require(script.Parent.Strides)
local add, clip = P.add, P.clip
local V = Vector3.new

local Mummy = { voxel = 0.2 }

Mummy.sockets = {
	mouth = { part = "Head", at = V(0, 35, -5), pivot = V(0, 33, -1) },
	rightHand = { part = "RightForearm", at = V(6, 15, -4.5), pivot = V(6, 23, -2) },
}

function Mummy.base(rig, ctx, out)
	local t = ctx.t
	local s, moving = P.gait(rig, ctx, 5, 5)
	Strides.walk(out, s, moving, { swing = 20, fold = 24, arm = false })
	add(out, "Root", { 0, math.sin(s) * 6 * moving, math.sin(s) * 6 * moving, 0, math.abs(math.sin(s)) * 0.2 * moving, 0 })
	add(out, "Torso", { 10 + math.sin(t * 0.9) * 2, math.sin(t * 0.5) * 6, 0 })
	add(out, "Head", { 6 + math.sin(t * 0.8) * 5, math.sin(t * 0.37) * 16, math.sin(t * 0.6) * 12 })
	add(out, "RightUpperArm", { 55 + math.sin(t * 1.1) * 6, 0, 0 })
	add(out, "LeftUpperArm", { 45 + math.sin(t * 1.1 + 1) * 6, 0, 0 })
	add(out, "RightForearm", { 10 + math.sin(t * 1.4) * 6 })
	add(out, "LeftForearm", { 14 + math.sin(t * 1.4 + 1) * 6 })
end

local REST = {}

Mummy.moves = {
	lash = clip({
		marks = { hit = 0.5 },
		keys = {
			{ 0, REST },
			{ 0.35, { Torso = { 0, 30, 0 }, RightUpperArm = { 130, 0, 30 }, RightForearm = { 40 } }, "io" },
			{ 0.5, { Torso = { -10, -20, 0 }, RightUpperArm = { 90, 0, -10 }, RightForearm = { -10 } }, "snap" },
			{ 0.85, { Torso = { 6, 10, 0 }, RightUpperArm = { 40, 0, 10 }, RightForearm = { 60 } }, "io" },
			{ 1.2, REST, "io" },
		},
	}),

	breath = clip({
		marks = { start = 0.45, stop = 1.5 },
		keys = {
			{ 0, REST },
			{ 0.4, { Torso = { 10, 0, 0 }, Head = { -20 }, ["*UpperArm"] = { 30, 0, 20 } }, "io" },
			{ 0.5, { Torso = { -20, 0, 0 }, Head = { 6 }, ["*UpperArm"] = { 20, 0, 30 } }, "snap" },
			{ 1.5, { Torso = { -22, 0, 0 }, Head = { 8 }, ["*UpperArm"] = { 20, 0, 30 } }, "lin" },
			{ 1.9, REST, "io" },
		},
	}),

	slam = clip({
		marks = { hit = 0.6 },
		keys = {
			{ 0, REST },
			{ 0.4, { Torso = { 12, 0, 0 }, Head = { 10 }, ["*UpperArm"] = { 170, 0, 10 }, ["*Forearm"] = { 20 } }, "io" },
			{ 0.6, { Torso = { -26, 0, 0, 0, -0.3, -0.3 }, Head = { -10 }, ["*UpperArm"] = { 50, 0, 0 }, ["*Forearm"] = { 0 } }, "in" },
			{ 1.1, REST, "io" },
		},
	}),
}

return Mummy
