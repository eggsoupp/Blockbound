--[[
	Bearid wizard (rig/rigs/BearidWizard.pl): a bear in a green robe with an
	orb-topped staff in its right hand, plodding on stubby legs, rolling side
	to side.
	  channel  both arms raised, swaying, gathering the spell (0.7s)
	  slam     the staff driven down into the ground at 0.35s
	  bonk     the staff swung overhead and down at 0.35s
]]
local B = require(script.Parent.Biped)

local H = 5.9
local cfg = {
	voxel = 0.1, height = H,
	-- Stub legs on long flat feet: the legs swing, the feet stay level (post).
	legs = { L = { "LeftLeg" }, R = { "RightLeg" } },
	cycle = 1.8, duty = 0.6, lift = 0.25, full = 3, sway = 7, twist = 6, counter = 5,
	chest = "Chest", head = "Head", look = { 45, 20 },
	arms = { L = { "LeftUpperArm", "LeftForearm" }, R = { "RightUpperArm", "RightForearm" } },
	swing = 12, bend = 8, outward = 3,
}
local Bear = B.make(cfg)
local post = Bear.post
Bear.post = function(rig, ctx, out, active)
	post(rig, ctx, out, active)
	for _, s in ipairs({ "Left", "Right" }) do
		local leg = out[s .. "Leg"]
		out[s .. "Foot"] = { -(leg and leg[1] or 0), 0, 0, 0, 0, 0 }
	end
end
Bear.moves = {
	channel = B.cast(cfg, "B", 0.7, 0.3),
	slam = B.slam(cfg, 0.35, 0.8),
	bonk = B.chop(cfg, "R", 0.35, 0.6),
}
return Bear
