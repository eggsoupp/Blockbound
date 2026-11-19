--[[
	Ogre brute (rig/rigs/OgreBrute.pl): a great ogre with a double axe in
	each hand. Lumbering steps, the axes swinging. RightAxe is its own part
	so the trait can throw it.
	  chop    both axes raised overhead, brought down at 0.65s
	  windup  arms spreading, coiling for the whirl (0.7s)
	  spin    arms out, axes level; the server turns the body
	  dizzy   staggering after the whirl
	  throw   right arm hauled overhead, flung at 0.55s
	  catch   the right hand snatching the axe back
]]
local P = require(script.Parent.Player)
local B = require(script.Parent.Biped)
local clip = P.clip

local H = 7.5
local cfg = {
	voxel = 0.09, height = H,
	legs = { L = { "LeftThigh", "LeftShin", "LeftFoot" }, R = { "RightThigh", "RightShin", "RightFoot" } },
	cycle = 4, duty = 0.62, lift = 0.35, full = 3.5, sway = 5, twist = 7,
	chest = "Chest", head = "Head", look = { 45, 20 },
	arms = { L = { "LeftUpperArm", "LeftForearm" }, R = { "RightUpperArm", "RightForearm" } },
	swing = 10, bend = 4, outward = 0,
}
local Ogre = B.make(cfg)

-- Arms out wide, the axes held level: the whirl's pose.
local function spread(extra)
	local t = { LeftUpperArm = { 10, 0, -70 }, RightUpperArm = { 10, 0, 70 }, LeftForearm = { -20 }, RightForearm = { -20 } }
	for k, v in pairs(extra or {}) do t[k] = v end
	return t
end

Ogre.moves = {
	chop = B.slam(cfg, 0.65, 1.1),
	windup = clip({
		keys = {
			{ 0, {} },
			{ 0.7, spread({ Chest = { 4, 35, 0 }, Root = { 0, 20, 0, 0, -0.04 * H, 0 }, Head = { 0, -20, 0 } }), "io" },
		},
	}),
	spin = clip({ keys = { { 0, spread() } } }),
	dizzy = B.dizzy(cfg),
	throw = B.chop(cfg, "R", 0.55, 0.6),
	catch = clip({
		keys = {
			{ 0, { RightUpperArm = { 90, 0, 20 }, RightForearm = { 10 }, Chest = { 0, -15, 0 } } },
			{ 0.12, { RightUpperArm = { 40, 0, 10 }, RightForearm = { 40 }, Chest = { -4, 10, 0 }, Root = { -3, 0, 0, 0, 0, 0.03 * H } }, "snap" },
			{ 0.35, {}, "io" },
		},
	}),
}
return Ogre
