--[[
	Longleg (rig/rigs/Longleg.pl): a gaunt thing on four very long legs, its
	head hanging low on a long neck, jaw slack. While any player watches it
	(Creatures.Longleg) it is frozen mid-step, exactly as it was.
	  stalk   a slow creep, neck low, head swaying
	  frozen  held, every joint as it was at the moment it was seen
	  shriek  neck thrown up, jaw wide, trembling (0.7s)
	  dash    a loping gallop, head low
	  strike  neck drawn back, then the head lunging out at 0.45s
]]
local P = require(script.Parent.Player)
local Quad = require(script.Parent.Quad)
local clip, add = P.clip, P.add

local L = 7.4
local spec = Quad.make({
	voxel = 0.075, length = L,
	legs = { LF = { "LeftFrontUpper", "LeftFrontLower" }, RF = { "RightFrontUpper", "RightFrontLower" },
		LB = { "LeftBackUpper", "LeftBackLower" }, RB = { "RightBackUpper", "RightBackLower" } },
	bend = { front = -1, back = -1 },
	cycle = 4.2, duty = 0.6, lift = 0.5, full = 5, gallop = 1.5,
	chest = "Chest", head = "Head", neck = { "Neck" }, tail = { "Tail" }, tailYaw = 10,
	sway = 3, twist = 4, nod = 3, look = { 50, 25 },
	extra = function(rig, ctx, out)
		add(out, "Jaw", { -6 - math.max(0, math.sin(ctx.t * 1.3)) * 6 })
	end,
})

-- Frozen: the base layer is run on a stopped clock, so it repeats the
-- very pose it had when the stare caught it.
local base = spec.base
spec.base = function(rig, ctx, out)
	if ctx.pose == "frozen" then
		rig.frozen = rig.frozen or { t = ctx.t }
		ctx = { t = rig.frozen.t, dt = 0, speed = 0, turn = 0, pose = "frozen", elapsed = ctx.elapsed }
	else
		rig.frozen = nil
	end
	base(rig, ctx, out)
end

spec.moves.stalk = clip({
	keys = { { 0, {} }, { 0.4, { Neck = { -12 }, Head = { 8 }, Chest = { -4 } }, "io" } },
	extra = function(out, t)
		add(out, "Neck", { 0, math.sin(t * 0.9) * 14, 0 })
	end,
})
spec.moves.frozen = clip({ keys = { { 0, {} } } })
spec.moves.shriek = clip({
	keys = {
		{ 0, {} },
		{ 0.2, { Neck = { 35 }, Head = { 25 }, Jaw = { -50 }, Chest = { 8 } }, "back" },
		{ 0.55, { Neck = { 35 }, Head = { 25 }, Jaw = { -50 }, Chest = { 8 } }, "lin" },
		{ 0.75, {}, "io" },
	},
	extra = function(out, t)
		if t > 0.2 and t < 0.55 then
			add(out, "Head", { math.sin(t * 50) * 3, math.sin(t * 37) * 4, 0 })
		end
	end,
})
spec.moves.dash = clip({ keys = { { 0, {} }, { 0.2, { Neck = { -15 }, Head = { 10 } }, "io" } } })
spec.moves.strike = clip({
	keys = {
		{ 0, {} },
		{ 0.45, { Neck = { 25, 0, 0, 0, 0.1 * L, 0.06 * L }, Head = { 10 }, Jaw = { -40 }, Chest = { 6 } }, "io" },
		{ 0.53, { Neck = { -30, 0, 0, 0, -0.05 * L, -0.12 * L }, Head = { -10 }, Jaw = { 0 }, Chest = { -8 } }, "snap" },
		{ 0.75, {}, "io" },
	},
})
return spec
