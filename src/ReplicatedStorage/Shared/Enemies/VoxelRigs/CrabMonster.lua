--[[
	Crab monster (rig/rigs/CrabMonster.pl): a crab-man on two legs, claws
	held forward, pincers clacking now and then. It steps the way it moves,
	so a sideways scuttle steps sideways.
	  scuttle  quick sideways steps, claws up
	  guard    both claws raised crossed in front of its face (it shells up)
	  pinch    claws thrown wide, pincers open, then snapped together in
	           front at 0.55s
	  hold     claws clamped together forward, shaking whoever is in them
]]
local P = require(script.Parent.Player)
local B = require(script.Parent.Biped)
local clip, add = P.clip, P.add

local H = 6
local cfg = {
	voxel = 0.07, height = H,
	legs = { L = { "LeftThigh", "LeftShin", "LeftFoot" }, R = { "RightThigh", "RightShin", "RightFoot" } },
	cycle = 2.8, duty = 0.55, lift = 0.3, full = 4, sway = 5, twist = 4,
	chest = "Chest", head = "Head", look = { 40, 15 },
	arms = { L = { "LeftArm", "LeftClaw" }, R = { "RightArm", "RightClaw" } },
	swing = 8, bend = 4, outward = 0,
	extra = function(rig, ctx, out)
		-- Clack: the pincers snap open and shut in little bursts.
		local burst = if math.sin(ctx.t * 0.8) > 0.7 then math.max(0, math.sin(ctx.t * 18)) else 0
		add(out, "LeftPincer", { 0, 25 * burst, 0 })
		add(out, "RightPincer", { 0, -25 * burst, 0 })
		add(out, "Tail", { 0, math.sin(ctx.t * 1.2) * 6, 0 })
	end,
}
local Crab = B.make(cfg)

local function claws(arm, claw, pincer, extra)
	local t = { LeftArm = { arm[1], -arm[2], -arm[3] }, RightArm = { arm[1], arm[2], arm[3] },
		LeftClaw = { claw[1], -claw[2], -claw[3] }, RightClaw = { claw[1], claw[2], claw[3] },
		LeftPincer = { 0, pincer, 0 }, RightPincer = { 0, -pincer, 0 } }
	for k, v in pairs(extra or {}) do t[k] = v end
	return t
end

Crab.moves = {
	scuttle = clip({
		keys = { { 0, {} }, { 0.2, claws({ 20, 0, 10 }, { 20, 0, 0 }, 0, { Root = { 0, 0, 0, 0, -0.04 * H, 0 } }), "io" } },
	}),
	guard = clip({
		keys = {
			{ 0, {} },
			{ 0.2, claws({ 70, -35, -10 }, { 60, -20, 0 }, 0, { Head = { -15 }, Chest = { -6 }, Root = { 0, 0, 0, 0, -0.05 * H, 0 } }), "back" },
		},
	}),
	pinch = clip({
		keys = {
			{ 0, {} },
			{ 0.45, claws({ 30, 50, 40 }, { 20, 30, 0 }, 40, { Chest = { 6 }, Head = { -4 } }), "io" },
			{ 0.55, claws({ 45, -25, -5 }, { 20, -25, 0 }, -5, { Chest = { -10 }, Root = { -5, 0, 0, 0, -0.03 * H, -0.08 * H } }), "snap" },
			{ 0.9, {}, "io" },
		},
	}),
	hold = clip({
		keys = { { 0, claws({ 45, -25, -5 }, { 20, -25, 0 }, -5, { Chest = { -8 } }) } },
		extra = function(out, t)
			local s = math.sin(t * 16)
			add(out, "LeftArm", { s * 8, 0, 0 })
			add(out, "RightArm", { s * 8, 0, 0 })
			add(out, "Chest", { 0, s * 6, 0 })
		end,
	}),
}
return Crab
