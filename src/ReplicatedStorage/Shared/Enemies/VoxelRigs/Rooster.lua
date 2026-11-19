--[[
	Rooster (rig/rigs/Rooster.pl): struts on thin legs with the bird's head
	bob - the head holds still in the air while the body walks under it,
	then snaps forward - tail plume swaying, wings twitching.
	  crow     chest out, head thrown back, then crowing forward, wings
	           beating (0.5s windup, 1.2s)
	  peck     the head darted down and forward
	  flutter  a flapping leap
]]
local P = require(script.Parent.Player)
local G = require(script.Parent.Gait)
local B = require(script.Parent.Biped)
local clip, add = P.clip, P.add

local H = 4
local cfg = {
	voxel = 0.09, height = H,
	legs = { L = { "LeftThigh", "LeftShin" }, R = { "RightThigh", "RightShin" } },
	knee = -1, cycle = 1.4, duty = 0.55, lift = 0.2, full = 4, sway = 4, twist = 6, counter = 0,
	head = "Head", look = { 70, 30 }, nod = 0,
	extra = function(rig, ctx, out)
		local m = rig.moving or 0
		-- Head bob: twice a stride the head lags back (holding still in the
		-- world) for most of the step, then thrusts forward.
		local f = ((rig.stride or 0) * 2) % 1
		local back = if f < 0.7 then f / 0.7 else 1 - (f - 0.7) / 0.3
		add(out, "Neck", { -4 * m, 0, 0, 0, 0, back * 0.35 * m })
		add(out, "Tail", { 4, G.wander(ctx.t * 1.5, 3) * 6, 0 })
		local twitch = math.max(0, math.sin(ctx.t * 7)) * (if math.sin(ctx.t * 0.9) > 0.6 then 1 else 0)
		add(out, "LeftWing", { 0, 0, -8 * twitch })
		add(out, "RightWing", { 0, 0, 8 * twitch })
	end,
}
local Rooster = B.make(cfg)

-- Wings beating: out and back in, fast.
local function flap(out, t, rate, amount)
	local s = math.sin(t * rate)
	add(out, "LeftWing", { 0, 0, -amount * (0.5 + 0.5 * s) })
	add(out, "RightWing", { 0, 0, amount * (0.5 + 0.5 * s) })
end

Rooster.moves = {
	crow = clip({
		keys = {
			{ 0, {} },
			{ 0.5, { Root = { 14 }, Neck = { 20 }, Head = { 25 }, Tail = { 10 } }, "io" },
			{ 0.65, { Root = { 4 }, Neck = { -10 }, Head = { 15 }, Tail = { 14 } }, "snap" },
			{ 1.05, { Root = { 4 }, Neck = { -10 }, Head = { 15 }, Tail = { 14 } }, "lin" },
			{ 1.3, {}, "io" },
		},
		extra = function(out, t)
			if t > 0.5 and t < 1.1 then
				flap(out, t, 30, 70)
				add(out, "Head", { math.sin(t * 40) * 3 })
			end
		end,
	}),
	peck = clip({
		keys = {
			{ 0, {} },
			{ 0.15, { Neck = { 10, 0, 0, 0, 0, 0.1 } }, "io" },
			{ 0.22, { Neck = { -35, 0, 0, 0, -0.1, -0.25 }, Head = { -25 }, Root = { -8 } }, "snap" },
			{ 0.45, {}, "io" },
		},
	}),
	flutter = clip({
		keys = { { 0, {} }, { 0.1, { Root = { 10 }, Neck = { 8 }, LeftThigh = { 30 }, RightThigh = { 30 }, LeftShin = { -40 }, RightShin = { -40 } }, "out" } },
		extra = function(out, t)
			flap(out, t, 26, 85)
		end,
	}),
}
return Rooster
