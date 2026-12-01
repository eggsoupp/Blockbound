--[[
	Wingless bat mutant (rig/rigs/BatMutant.pl): a pot-bellied bat brute on
	crouched legs, clawed arms swinging, the huge ears twitching and turning.
	  bite     head darted forward at 0.2s
	  bound    a great leap (0.5s in the air)
	  crouch   coiled low before it
	  screech  ears flared, mouth up, arms wide (0.5s windup)
]]
local P = require(script.Parent.Player)
local B = require(script.Parent.Biped)
local G = require(script.Parent.Gait)
local clip, add = P.clip, P.add

local H = 4.3
local cfg = {
	voxel = 0.06, height = H,
	legs = { L = { "LeftThigh", "LeftShin", "LeftFoot" }, R = { "RightThigh", "RightShin", "RightFoot" } },
	knee = -1, cycle = 2.2, duty = 0.55, lift = 0.25, full = 5, sway = 5, twist = 5,
	chest = "Chest", head = "Head", look = { 60, 25 },
	arms = { L = { "LeftUpperArm", "LeftForearm" }, R = { "RightUpperArm", "RightForearm" } },
	swing = 22, bend = 18, outward = 6,
	-- The ears turn about on their own, listening.
	extra = function(rig, ctx, out)
		add(out, "LeftEar", { G.wander(ctx.t * 1.3, 6) * 10, G.wander(ctx.t * 0.9, 7) * 15, 0 })
		add(out, "RightEar", { G.wander(ctx.t * 1.2, 8) * 10, G.wander(ctx.t * 0.8, 9) * 15, 0 })
	end,
}
local Bat = B.make(cfg)

local screech = B.roar(cfg, 0.9)
screech.joints.LeftEar, screech.joints.RightEar = true, true
local roarExtra = screech.extra
screech.extra = function(out, t, ctx, rig)
	roarExtra(out, t, ctx, rig)
	local flare = math.clamp((t - 0.3) / 0.2, 0, 1) * math.clamp((0.9 - t) / 0.2, 0, 1)
	out.LeftEar = { 0, 0, -30 * flare, 0, 0, 0 }
	out.RightEar = { 0, 0, 30 * flare, 0, 0, 0 }
end

Bat.moves = {
	bite = clip({
		keys = {
			{ 0, {} },
			{ 0.2, { Chest = { 8 }, Head = { 15 }, Root = { 5, 0, 0, 0, 0, 0.04 * H } }, "io" },
			{ 0.27, { Chest = { -14 }, Head = { -20 }, Root = { -10, 0, 0, 0, -0.04 * H, -0.12 * H }, LeftUpperArm = { 60 }, RightUpperArm = { 60 } }, "snap" },
			{ 0.5, {}, "io" },
		},
	}),
	bound = B.leap(cfg),
	crouch = B.crouch(cfg),
	screech = screech,
}
return Bat
