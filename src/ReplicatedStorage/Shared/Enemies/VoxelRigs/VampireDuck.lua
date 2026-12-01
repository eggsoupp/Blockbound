--[[
	Vampire duck (rig/rigs/VampireDuck.pl): a fanged duck waddling - big
	side-to-side rolls on short legs and flat feet, tail wagging.
	  peck   the bill darted forward, snapping, at 0.25s
	  latch  clamped on and draining: bill shut, head shaking (2.2s)
	  flee   a fast panicky waddle, head up
]]
local P = require(script.Parent.Player)
local B = require(script.Parent.Biped)
local clip, add = P.clip, P.add

local H = 2.6
local cfg = {
	voxel = 0.09, height = H,
	-- Stub legs on flat feet: the legs swing, the feet stay level (post).
	legs = { L = { "LeftLeg" }, R = { "RightLeg" } },
	cycle = 1.1, duty = 0.6, lift = 0.15, full = 4, sway = 12, twist = 10, counter = 0,
	head = "Head", look = { 60, 25 }, nod = 4,
	extra = function(rig, ctx, out)
		add(out, "Tail", { 0, math.sin((rig.w or 0) * 2) * 18 * rig.moving + math.sin(ctx.t * 2) * 6, 0 })
		add(out, "Jaw", { -math.max(0, math.sin(ctx.t * 1.7)) * 6 })
	end,
}
local Duck = B.make(cfg)
local post = Duck.post
Duck.post = function(rig, ctx, out, active)
	post(rig, ctx, out, active)
	for _, s in ipairs({ "Left", "Right" }) do
		local leg = out[s .. "Leg"]
		out[s .. "Foot"] = { -(leg and leg[1] or 0), 0, 0, 0, 0, 0 }
	end
end

Duck.moves = {
	peck = clip({
		keys = {
			{ 0, {} },
			{ 0.25, { Head = { 15, 0, 0, 0, 0, 0.1 }, Jaw = { -25 }, Root = { 5 } }, "io" },
			{ 0.31, { Head = { -15, 0, 0, 0, -0.05, -0.3 }, Jaw = { 0 }, Root = { -8 } }, "snap" },
			{ 0.45, {}, "io" },
		},
	}),
	latch = clip({
		keys = { { 0, {} }, { 0.1, { Head = { -10, 0, 0, 0, 0, -0.25 }, Jaw = { 0 }, Root = { -10 } }, "snap" } },
		extra = function(out, t)
			add(out, "Head", { 0, math.sin(t * 22) * 14, 0 })
			add(out, "Root", { 0, math.sin(t * 22 + 1) * 5, math.sin(t * 11) * 4 })
		end,
	}),
	flee = clip({
		keys = { { 0, {} } },
		extra = function(out, t)
			add(out, "Head", { 15 })
			add(out, "Jaw", { -20 + math.sin(t * 20) * 8 })
		end,
	}),
}
return Duck
