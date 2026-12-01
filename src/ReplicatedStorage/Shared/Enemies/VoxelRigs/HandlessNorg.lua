--[[
	Handless norg (rig/rigs/HandlessNorg.pl): a great tusked mouth walking
	on two thin legs, tail dragging behind. The head (upper jaw, tusks) and
	the lower jaw part to gape.
	  chomp   gaping wide, snapped shut at 0.2s
	  inhale  mouth open as wide as it goes, the whole body heaving (1.8s)
]]
local P = require(script.Parent.Player)
local B = require(script.Parent.Biped)
local clip, add = P.clip, P.add

local H = 3.5
local cfg = {
	voxel = 0.08, height = H,
	legs = { L = { "LeftThigh", "LeftShin" }, R = { "RightThigh", "RightShin" } },
	cycle = 2.2, duty = 0.58, lift = 0.22, full = 4, sway = 6, twist = 7, counter = 0,
	head = "Head", look = { 30, 15 }, nod = 3,
	tail = { "Tail1", "Tail2" }, tailYaw = 10, tailDroop = -2,
	extra = function(rig, ctx, out)
		add(out, "Jaw", { -3 - math.max(0, math.sin(ctx.t * 1.9)) * 5 })
	end,
}
local Norg = B.make(cfg)

Norg.moves = {
	chomp = clip({
		keys = {
			{ 0, {} },
			{ 0.2, { Head = { 22 }, Jaw = { -35 }, Root = { 4, 0, 0, 0, 0, 0.04 * H } }, "io" },
			{ 0.26, { Head = { -6 }, Jaw = { 2 }, Root = { -6, 0, 0, 0, -0.03 * H, -0.12 * H } }, "snap" },
			{ 0.6, {}, "io" },
		},
	}),
	inhale = clip({
		keys = {
			{ 0, {} },
			{ 0.4, { Head = { 30 }, Jaw = { -45 }, Root = { 8, 0, 0, 0, 0.03 * H, 0 } }, "back" },
			{ 1.6, { Head = { 30 }, Jaw = { -45 }, Root = { 8, 0, 0, 0, 0.03 * H, 0 } }, "lin" },
			{ 1.8, {}, "io" },
		},
		extra = function(out, t)
			if t > 0.4 and t < 1.6 then
				local heave = math.sin(t * 6)
				add(out, "Root", { heave * 2, 0, math.sin(t * 13) * 1.5 })
				add(out, "Jaw", { heave * 4 })
			end
		end,
	}),
}
return Norg
