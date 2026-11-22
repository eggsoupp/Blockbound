--[[
	Sand Scorpion: an eight-legged scuttle, pincers held out and twitching,
	the tail arched and swaying over its back.

	  pinch  snaps the right pincer at `p1`, the left at `p2`
	  sting  draws the tail back and strikes forward over its head at `hit`
]]

local P = require(script.Parent.Player)
local Strides = require(script.Parent.Strides)
local add, addBoth, clip = P.add, P.addBoth, P.clip
local V = Vector3.new

local Scorpion = { voxel = 0.2 }

Scorpion.sockets = {
	sting = { part = "Sting", at = V(0, 13, 1.4), pivot = V(0, 16, 5) },
}

function Scorpion.base(rig, ctx, out)
	local t = ctx.t
	local s, moving = P.gait(rig, ctx, 2.5, 7)
	Strides.tripod(out, s, moving, { first = 0, pairs = 4, swing = 20, lift = 20 })
	add(out, "Root", { 0, 0, math.sin(s * 2) * 2 * moving, 0, math.sin(t * 1.5) * 0.03, 0 })
	add(out, "Tail1", { math.sin(t * 1.1) * 4, math.sin(t * 0.8) * 8, 0 })
	add(out, "Tail2", { math.sin(t * 1.3) * 5, 0, 0 })
	addBoth(out, "Claw", { 0, math.sin(t * 2) * 8, 0 })
	addBoth(out, "Arm", { 0, math.sin(t * 0.7) * 6, 0 })
end

local REST = {}

Scorpion.moves = {
	pinch = clip({
		marks = { p1 = 0.3, p2 = 0.5 },
		keys = {
			{ 0, REST },
			{ 0.2, { Root = { 0, 0, 0, 0, 0, 0.2 }, ["*Arm"] = { 10, -20, 0 }, ["*Claw"] = { 0, -25, 0 } }, "io" },
			{ 0.3, { Root = { 0, 0, 0, 0, 0, -0.4 }, RightArm = { 0, 25, 0 }, RightClaw = { 0, 30, 0 }, LeftArm = { 10, 20, 0 }, LeftClaw = { 0, 25, 0 } }, "snap" },
			{ 0.5, { Root = { 0, 0, 0, 0, 0, -0.4 }, RightArm = { 10, -20, 0 }, RightClaw = { 0, -25, 0 }, LeftArm = { 0, -25, 0 }, LeftClaw = { 0, -30, 0 } }, "snap" },
			{ 0.85, REST, "io" },
		},
	}),

	sting = clip({
		marks = { hit = 0.45 },
		keys = {
			{ 0, REST },
			{ 0.3, { Root = { 6, 0, 0, 0, 0, 0.2 }, Tail1 = { 15 }, Tail2 = { 20 }, Sting = { 10 } }, "io" },
			{ 0.45, { Root = { -8, 0, 0, 0, 0, -0.3 }, Tail1 = { -45 }, Tail2 = { -50 }, Sting = { -30 } }, "snap" },
			{ 0.6, { Root = { -6, 0, 0, 0, 0, -0.3 }, Tail1 = { -40 }, Tail2 = { -45 }, Sting = { -25 } }, "out" },
			{ 1.0, REST, "io" },
		},
	}),
}

return Scorpion
