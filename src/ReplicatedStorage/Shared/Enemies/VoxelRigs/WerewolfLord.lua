--[[
	Werewolf lord (rig/rigs/WerewolfLord.pl): a wolf knight on digitigrade
	legs, sword held point-forward, cloak swinging behind.
	  slash   sword drawn out wide and swept across at 0.4s
	  thrust  sword pulled back, driven forward at 0.45s
	  leap    in the air
	  howl    head thrown back to the sky (enrage)
]]
local P = require(script.Parent.Player)
local B = require(script.Parent.Biped)
local G = require(script.Parent.Gait)
local add = P.add

local H = 5.7
local cfg = {
	voxel = 0.075, height = H,
	legs = { L = { "LeftThigh", "LeftShin", "LeftFoot" }, R = { "RightThigh", "RightShin", "RightFoot" } },
	knee = -1, cycle = 3.6, duty = 0.58, lift = 0.4, full = 5, sway = 3, twist = 6,
	chest = "Chest", head = "Head", look = { 60, 25 },
	arms = { L = { "LeftUpperArm", "LeftForearm" }, R = { "RightUpperArm", "RightForearm" } },
	swing = 16, bend = 10, outward = 3,
	flop = { { "Cape1", 3, 4 }, { "Cape2", 4, 3 } },
	-- The cloak streams back as it moves.
	extra = function(rig, ctx, out)
		add(out, "Cape1", { G.spring(rig, "cape", rig.moving * 18, 1.8, 0.5, ctx.dt) })
	end,
}
local Wolf = B.make(cfg)
local howl = B.roar(cfg, 1.1)
-- A howl is the roar with the muzzle pointed at the sky.
local roarExtra = howl.extra
howl.extra = function(out, t, ctx, rig)
	roarExtra(out, t, ctx, rig)
	if t > 0.3 and t < 0.9 then add(out, "Head", { 25 }) end
end
Wolf.moves = {
	slash = B.slash(cfg, "R", 0.4, 0.8),
	thrust = B.thrust(cfg, "R", 0.45, 0.75),
	leap = B.leap(cfg),
	howl = howl,
}
return Wolf
