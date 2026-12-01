--[[
	Evil rat (rig/rigs/EvilRat.pl): stub legs scurrying in a quick trot, the
	spine flexing, nose twitching at rest, a four-joint tail that whips.
	  bite  head up, then snapped down and forward (Creatures.EvilRat)
	  flee  tail held high, faster scurry
]]
local Quad = require(script.Parent.Quad)
local G = require(script.Parent.Gait)

return Quad.make({
	voxel = 0.07, length = 5,
	legs = { LF = { "LeftFrontLeg" }, RF = { "RightFrontLeg" }, LB = { "LeftBackLeg" }, RB = { "RightBackLeg" } },
	cycle = 0.8, duty = 0.5, lift = 0.1, full = 6, gallop = 1.4,
	chest = "Chest", head = "Head", tail = { "Tail1", "Tail2", "Tail3", "Tail4" },
	tailYaw = 12, tailDroop = 2, nod = 4, counter = 7, sway = 3,
	look = { 50, 20 },
	moves = { bite = { windup = 0.06 }, flee = {} },
	-- Sniffing: quick nose lifts now and then while standing.
	extra = function(rig, ctx, out)
		local idle = 1 - rig.moving
		local sniff = math.max(0, math.sin(ctx.t * 11)) * (if math.sin(ctx.t * 0.7) > 0.3 then 1 else 0)
		G.add(out, "Head", { sniff * 6 * idle })
	end,
})
