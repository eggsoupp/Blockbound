--[[
	Cat monk (rig/rigs/CatMonk.pl): a robed cat with a bo staff level in its
	left hand, light-footed, cloak swaying.
	  flurry  a rapid string of jabs, fists alternating (0.85s)
	  sweep   dropping low, the staff swept round at the ankles at 0.3s
	  dodge   a quick sideways lean out of the way
]]
local P = require(script.Parent.Player)
local B = require(script.Parent.Biped)
local G = require(script.Parent.Gait)
local clip, add = P.clip, P.add

local H = 4.9
local cfg = {
	voxel = 0.065, height = H,
	legs = { L = { "LeftThigh", "LeftShin", "LeftFoot" }, R = { "RightThigh", "RightShin", "RightFoot" } },
	cycle = 2.8, duty = 0.55, lift = 0.28, full = 5, sway = 2, twist = 6,
	chest = "Chest", head = "Head", look = { 65, 25 },
	arms = { L = { "LeftUpperArm", "LeftForearm" }, R = { "RightUpperArm", "RightForearm" } },
	swing = 10, bend = 14, outward = 2,
	flop = { { "Cape2", 4, 2 } },
	extra = function(rig, ctx, out)
		add(out, "Cape1", { G.spring(rig, "cape", rig.moving * 16, 1.8, 0.5, ctx.dt) })
	end,
}
local Monk = B.make(cfg)

Monk.moves = {
	flurry = clip({
		keys = {
			{ 0, {} },
			{ 0.1, { Root = { -6, 0, 0, 0, -0.04 * H, 0 }, Chest = { -4 }, RightUpperArm = { 40 }, RightForearm = { 70 } }, "io" },
			{ 0.85, { Root = { -6, 0, 0, 0, -0.04 * H, 0 }, Chest = { -4 }, RightUpperArm = { 40 }, RightForearm = { 70 } }, "lin" },
			{ 1.05, {}, "io" },
		},
		-- The right fist jabs at ~9 a second, the body twisting into each one.
		extra = function(out, t)
			if t < 0.1 or t > 0.85 then return end
			local beat = (t * 9) % 1
			local hit = if beat < 0.35 then beat / 0.35 else 1 - (beat - 0.35) / 0.65
			add(out, "RightUpperArm", { 45 * hit })
			add(out, "RightForearm", { -65 * hit })
			add(out, "Chest", { 0, -18 * hit, 0 })
			add(out, "Root", { 0, 0, 0, 0, 0, -0.04 * H * hit })
		end,
	}),
	sweep = clip({
		keys = {
			{ 0, {} },
			{ 0.3, { Root = { -12, 30, 0, 0, -0.18 * H, 0 }, Chest = { -6, 25, 0 }, Head = { 12, -20, 0 }, LeftUpperArm = { 20, 0, -60 }, LeftForearm = { 10 } }, "io" },
			{ 0.45, { Root = { -12, -40, 0, 0, -0.2 * H, 0 }, Chest = { -6, -35, 0 }, Head = { 12, 25, 0 }, LeftUpperArm = { 60, 0, 20 }, LeftForearm = { 10 } }, "snap" },
			{ 0.7, { Root = { -10, -45, 0, 0, -0.18 * H, 0 }, Chest = { -5, -38, 0 }, Head = { 10, 25, 0 }, LeftUpperArm = { 55, 0, 25 }, LeftForearm = { 12 } }, "out" },
			{ 0.95, {}, "io" },
		},
	}),
	dodge = clip({
		keys = {
			{ 0, {} },
			{ 0.12, { Root = { 0, 15, 18, 0.12 * H, -0.06 * H, 0 }, Chest = { 0, 0, 8 }, Head = { 0, -10, -12 } }, "snap" },
			{ 0.45, {}, "io" },
		},
	}),
}
return Monk
