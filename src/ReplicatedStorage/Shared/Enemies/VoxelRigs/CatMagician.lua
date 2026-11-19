--[[
	Cat magician (rig/rigs/CatMagician.pl): a black cat in a coat and top
	hat, a star-tipped wand in its right hand, tail curling. The hat bobs a
	beat behind its head.
	  cast   wand raised and levelled, the bolt released at 0.45s
	  trick  a flourish: the wand twirled high, a bow, the hat tipped (0.5s)
]]
local P = require(script.Parent.Player)
local B = require(script.Parent.Biped)
local clip, add = P.clip, P.add

local H = 4.7
local cfg = {
	voxel = 0.06, height = H,
	legs = { L = { "LeftThigh", "LeftShin", "LeftFoot" }, R = { "RightThigh", "RightShin", "RightFoot" } },
	cycle = 2.4, duty = 0.56, lift = 0.25, full = 4, sway = 3, twist = 5,
	chest = "Chest", head = "Head", look = { 60, 25 },
	arms = { L = { "LeftUpperArm", "LeftForearm" }, R = { "RightUpperArm", "RightForearm" } },
	swing = 14, bend = 12, outward = 2,
	tail = { "Tail1", "Tail2" }, tailYaw = 14, tailDroop = 4,
	flop = { { "Hat", 5, 0 } },
}
local Cat = B.make(cfg)

Cat.moves = {
	cast = B.cast(cfg, "R", 0.45, 0.35),
	trick = clip({
		keys = {
			{ 0, {} },
			{ 0.3, { RightUpperArm = { 160, 0, 20 }, RightForearm = { 30 }, Chest = { 6 }, Head = { 10 } }, "io" },
			{ 0.5, { RightUpperArm = { 150, 0, 25 }, RightForearm = { 25 }, Chest = { -20 }, Head = { -25 }, Hat = { -20 },
				Root = { -6, 0, 0, 0, -0.03 * H, 0 }, LeftUpperArm = { 40, 0, -30 } }, "back" },
			{ 0.9, {}, "io" },
		},
		extra = function(out, t)
			if t < 0.5 then
				-- The wand spins in a quick circle over its head.
				add(out, "RightForearm", { math.sin(t * 30) * 20, math.cos(t * 30) * 20, 0 })
			end
		end,
	}),
}
return Cat
