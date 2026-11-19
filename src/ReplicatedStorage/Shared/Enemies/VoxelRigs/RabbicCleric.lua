--[[
	Rabbic cleric (rig/rigs/RabbicCleric.pl): a round rabbit priest who gets
	about in hops (Creatures.RabbicCleric), both feet together, the great
	ears bouncing after every one. A crook in the right hand, a saw-blade in
	the left.
	  cast  the left arm thrust out, casting at 0.55s
	  heal  both arms lifted high, held (0.8s)
]]
local P = require(script.Parent.Player)
local G = require(script.Parent.Gait)
local B = require(script.Parent.Biped)
local add = P.add

local H = 5.5
local cfg = {
	voxel = 0.08, height = H,
	legs = { L = { "LeftThigh", "LeftShin", "LeftFoot" }, R = { "RightThigh", "RightShin", "RightFoot" } },
	cycle = 2.2, duty = 0.55, lift = 0.4, full = 4, sway = 1, twist = 2,
	chest = "Chest", head = "Head", look = { 50, 20 },
	arms = { L = { "LeftUpperArm", "LeftForearm" }, R = { "RightUpperArm", "RightForearm" } },
	swing = 4, bend = 8, outward = 6,
	-- Ears out to the sides: they flop up and down (about Z) with each hop.
	flop = { { "LeftEar", -8, 0, 3 }, { "RightEar", 8, 0, 3 } },
	extra = function(rig, ctx, out)
		-- A hop: both legs together, so the body rises and falls each stride.
		local w = rig.w or 0
		local hop = math.max(0, math.sin(w)) * rig.moving
		add(out, "Root", { -hop * 6, 0, 0, 0, hop * 0.12 * H, 0 })
		add(out, "LeftEar", { 0, 0, -G.spring(rig, "earL", hop * 25, 3, 0.4, ctx.dt) })
		add(out, "RightEar", { 0, 0, G.spring(rig, "earR", hop * 25, 3, 0.4, ctx.dt) })
	end,
}
-- Both feet land together: the right leg's phase matches the left's.
local Rabbit = B.make(cfg)
local setup = Rabbit.setup
Rabbit.setup = function(rig)
	setup(rig)
	rig.limbs.R.phase = rig.limbs.L.phase
end

Rabbit.moves = {
	cast = B.cast(cfg, "L", 0.55, 0.3),
	heal = B.cast(cfg, "B", 0.4, 0.4),
}
return Rabbit
