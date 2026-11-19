--[[
	Pinky demon (rig/rigs/PinkyDemon.pl): a hulking head-body on short legs
	with long, heavy arms. A lumbering, rolling walk, the jaw working.
	  pound  both fists raised high, the jaw roaring open, then hammered into
	         the ground at 0.9s
	  punch  the right fist drawn back and thrown at 0.5s
]]
local P = require(script.Parent.Player)
local B = require(script.Parent.Biped)
local add = P.add

local H = 6.2
local cfg = {
	voxel = 0.07, height = H,
	legs = { L = { "LeftThigh", "LeftShin" }, R = { "RightThigh", "RightShin" } },
	cycle = 2.6, duty = 0.62, lift = 0.3, full = 3.5, sway = 7, twist = 6, counter = 0,
	chest = "Body", look = { 40, 15 },
	arms = { L = { "LeftUpperArm", "LeftForearm" }, R = { "RightUpperArm", "RightForearm" } },
	swing = 20, bend = 12, outward = 4,
	-- The jaw hangs and chews.
	extra = function(rig, ctx, out)
		add(out, "Jaw", { -4 - math.max(0, math.sin(ctx.t * 2.3)) * 6 })
	end,
}
local Demon = B.make(cfg)

local pound = B.slam(cfg, 0.9, 1.4)
local punch = B.thrust(cfg, "R", 0.5, 0.8)
-- The jaw gapes as the blow gathers and snaps shut on it.
local function roaring(c, at)
	local e = c.extra
	c.joints.Jaw = true
	c.extra = function(out, t, ctx, rig)
		if e then e(out, t, ctx, rig) end
		local open = if t < at then t / at else math.max(0, 1 - (t - at) / 0.15)
		out.Jaw = { -30 * open, 0, 0, 0, 0, 0 }
	end
	return c
end
Demon.moves = {
	pound = roaring(pound, 0.9),
	punch = roaring(punch, 0.5),
}
return Demon
