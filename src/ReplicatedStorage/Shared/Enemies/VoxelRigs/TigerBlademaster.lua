--[[
	Tiger blademaster (rig/rigs/TigerBlademaster.pl): a caped tiger with its
	arms crossed and a sabre point-down in each hand. It stalks upright, the
	cape swinging behind.
	  stance  the crossed blades lifted level - an X held out across its
	          chest, utterly still but for its breath (the counter stance)
	  crouch  low, blades drawn back, before a dash
	  dash    leaning in, blades swept back
	  slash   the X thrown open: both blades cut outward at 0.25s
]]
local P = require(script.Parent.Player)
local B = require(script.Parent.Biped)
local G = require(script.Parent.Gait)
local clip, add = P.clip, P.add

local H = 5.6
local cfg = {
	voxel = 0.065, height = H,
	legs = { L = { "LeftThigh", "LeftShin", "LeftFoot" }, R = { "RightThigh", "RightShin", "RightFoot" } },
	cycle = 3, duty = 0.58, lift = 0.3, full = 5, sway = 2, twist = 5,
	chest = "Chest", head = "Head", look = { 60, 25 },
	flop = { { "Cape2", 4, 2 } },
	-- Arms stay crossed; the cape streams back as it moves.
	extra = function(rig, ctx, out)
		add(out, "Cape1", { G.spring(rig, "cape", rig.moving * 20, 1.8, 0.5, ctx.dt) })
	end,
}
local Tiger = B.make(cfg)

-- Forearms turned about their own length lift the hanging blades level.
local LEVEL = { LeftForearm = { 80 }, RightForearm = { 80 }, LeftUpperArm = { 25 }, RightUpperArm = { 25 } }
local function merge(a, b)
	local t = {}
	for k, v in pairs(a) do t[k] = v end
	for k, v in pairs(b or {}) do t[k] = v end
	return t
end

Tiger.moves = {
	stance = clip({
		keys = {
			{ 0, {} },
			{ 0.25, merge(LEVEL, { Root = { -4, 0, 0, 0, -0.04 * H, 0 }, Chest = { -3 }, Head = { 6 } }), "back" },
		},
		extra = function(out, t)
			add(out, "Chest", { math.sin(t * 2) * 1.2 })
		end,
	}),
	crouch = clip({
		keys = {
			{ 0, {} },
			{ 0.3, { Root = { -14, 0, 0, 0, -0.1 * H, 0.04 * H }, Chest = { -8 }, Head = { 14 },
				LeftForearm = { -40 }, RightForearm = { -40 }, LeftUpperArm = { -15 }, RightUpperArm = { -15 } }, "out" },
		},
	}),
	dash = clip({
		keys = {
			{ 0, { Root = { -22, 0, 0, 0, -0.06 * H, 0 }, Chest = { -6 }, Head = { 20 },
				LeftForearm = { -55 }, RightForearm = { -55 }, LeftUpperArm = { -30 }, RightUpperArm = { -30 } } },
		},
	}),
	slash = clip({
		keys = {
			{ 0, merge(LEVEL) },
			{ 0.2, merge(LEVEL, { LeftUpperArm = { 40, 0, 10 }, RightUpperArm = { 40, 0, -10 }, Chest = { 6 }, Root = { 4, 0, 0, 0, -0.02 * H, 0.03 * H } }), "io" },
			{ 0.28, { LeftUpperArm = { 60, 0, -75 }, RightUpperArm = { 60, 0, 75 }, LeftForearm = { 70, 60, 0 }, RightForearm = { 70, -60, 0 },
				Chest = { -10 }, Head = { 6 }, Root = { -8, 0, 0, 0, -0.05 * H, -0.08 * H } }, "snap" },
			{ 0.5, { LeftUpperArm = { 55, 0, -80 }, RightUpperArm = { 55, 0, 80 }, LeftForearm = { 60, 70, 0 }, RightForearm = { 60, -70, 0 },
				Chest = { -8 }, Head = { 5 }, Root = { -6, 0, 0, 0, -0.04 * H, -0.07 * H } }, "out" },
			{ 0.9, {}, "io" },
		},
	}),
}
return Tiger
