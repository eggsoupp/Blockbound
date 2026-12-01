--[[
	Axe golem (rig/rigs/AxeGolem.pl): a jointed wooden golem, an axe head
	for a head, holding a tall double axe upright in each outstretched hand.
	Stiff, wooden steps.
	  chop     both axes raised and brought down at 0.55s
	  cyclone  axes laid out level and whirled (the server turns the body)
	  dizzy    swaying to a stop
]]
local P = require(script.Parent.Player)
local B = require(script.Parent.Biped)
local clip = P.clip

local H = 5.9
local cfg = {
	voxel = 0.07, height = H,
	legs = { L = { "LeftThigh", "LeftShin", "LeftFoot" }, R = { "RightThigh", "RightShin", "RightFoot" } },
	cycle = 3, duty = 0.6, lift = 0.3, full = 4, sway = 2, twist = 3, counter = 3,
	chest = "Chest", head = "Head", look = { 30, 10 }, nod = 1,
	arms = { L = { "LeftUpperArm", "LeftForearm" }, R = { "RightUpperArm", "RightForearm" } },
	swing = 8, bend = 0, outward = 0,
}
local Golem = B.make(cfg)
Golem.moves = {
	chop = B.slam(cfg, 0.55, 1.1),
	-- The forearms drop forward so the axes lie level, out at full reach.
	cyclone = clip({
		keys = {
			{ 0, {} },
			{ 0.6, { LeftForearm = { 85 }, RightForearm = { 85 }, Chest = { 0, 30, 0 }, Root = { 0, 0, 0, 0, -0.03 * H, 0 } }, "io" },
			{ 0.75, { LeftForearm = { 85 }, RightForearm = { 85 }, Chest = { 0, 0, 0 }, Root = { 0, 0, 0, 0, -0.03 * H, 0 } }, "out" },
		},
	}),
	dizzy = B.dizzy(cfg),
}
return Golem
