--[[
	Lizard warrior (rig/rigs/LizardWarrior.pl): arms held wide with a sickle
	in each hand, swaying low, the long tail balancing it. The jaw drops in a
	hiss when it attacks.
	  combo  right sickle across at 0.35s, then the left at 0.6s
	  sweep  the tail lashed round at 0.25s
	  leap   in the air
]]
local P = require(script.Parent.Player)
local B = require(script.Parent.Biped)
local clip, add = P.clip, P.add

local H = 4.75
local cfg = {
	voxel = 0.065, height = H,
	legs = { L = { "LeftThigh", "LeftShin", "LeftFoot" }, R = { "RightThigh", "RightShin", "RightFoot" } },
	cycle = 3, duty = 0.58, lift = 0.3, full = 5, sway = 5, twist = 8,
	chest = "Chest", head = "Head", look = { 50, 20 },
	arms = { L = { "LeftUpperArm", "LeftForearm" }, R = { "RightUpperArm", "RightForearm" } },
	swing = 6, bend = 6, outward = 0,
	tail = { "Tail1", "Tail2", "Tail3" }, tailYaw = 14, tailDroop = 2,
}
local Lizard = B.make(cfg)

local right = B.slash(cfg, "R", 0.35, 0.3)
local left = B.slash(cfg, "L", 0.25, 0.4)
local combo = clip({ keys = { { 0, {} }, { 0.95, {}, "io" } } })
-- Two slashes back to back: the right, then the left 0.25s later.
combo.joints = {}
for name in pairs(right.joints) do combo.joints[name] = true end
for name in pairs(left.joints) do combo.joints[name] = true end
combo.joints.Jaw = true
combo.extra = function(out, t)
	local s = if t < 0.6 then P.sample(right, t) else P.sample(left, t - 0.35)
	for name, v in pairs(s) do out[name] = v end
	out.Jaw = { -18 * math.min(1, t / 0.2) * math.min(1, (0.95 - t) / 0.2), 0, 0, 0, 0, 0 }
end

Lizard.moves = {
	combo = combo,
	sweep = clip({
		keys = {
			{ 0, {} },
			{ 0.25, { Tail1 = { -4, -35, 0 }, Tail2 = { 0, -30, 0 }, Tail3 = { 0, -25, 0 }, Root = { 0, 25, 0 }, Chest = { 0, 10, 0 } }, "io" },
			{ 0.4, { Tail1 = { -4, 45, 0 }, Tail2 = { 0, 40, 0 }, Tail3 = { 0, 35, 0 }, Root = { 0, -30, 0 }, Chest = { 0, -10, 0 } }, "snap" },
			{ 0.6, { Tail1 = { -4, 25, 0 }, Tail2 = { 0, 20, 0 }, Tail3 = { 0, 15, 0 }, Root = { 0, -15, 0 } }, "out" },
			{ 0.9, {}, "io" },
		},
	}),
	leap = B.leap(cfg),
}
local _ = add
return Lizard
