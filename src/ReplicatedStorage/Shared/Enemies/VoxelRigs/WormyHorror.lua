--[[
	Wormy horror (rig/rigs/WormyHorror.pl): a long worm-body slung between
	four high-kneed legs, two each side. It walks them in diagonal pairs,
	each leg swinging forward with the knee lifting, the body swaying and
	bobbing between them, the jaw working.
	  rear  the front reared up, forelegs raised (0.7s)
	  spit  the mouth gaping, then a spit at 0.5s
	  stab  a foreleg raised and stabbed down at 0.3s
]]
local P = require(script.Parent.Player)
local G = require(script.Parent.Gait)
local clip, add = P.clip, P.add

local Worm = { voxel = 0.07 }
local H = 5
local LEGS = {
	{ "Left", "Front", 0, -1 }, { "Right", "Back", 0, 1 }, { "Right", "Front", 0.5, 1 }, { "Left", "Back", 0.5, -1 },
}

function Worm.setup(rig)
	G.rest(rig)
end

function Worm.base(rig, ctx, out)
	rig.stride = (rig.stride or 0) + ctx.dt * (ctx.speed + math.abs(ctx.turn or 0) * 2) / 3.6
	local moving = G.spring(rig, "moving", math.clamp(ctx.speed / 4, 0, 1), 3, 1, ctx.dt)
	local idle = 1 - moving
	for _, l in ipairs(LEGS) do
		local side, which, phase, s = l[1], l[2], l[3], l[4]
		local w = (rig.stride + phase) * math.pi * 2
		local swing = math.sin(w) * moving
		local lift = math.max(0, math.cos(w)) * moving
		-- +ry turns a right leg's tip forward, a left leg's back; +rz lifts a
		-- right leg, lowers a left one.
		add(out, side .. which .. "Upper", { 0, swing * 18 * s, lift * 14 * s + math.sin(ctx.t * 1.3 + phase * 6) * 2 * idle })
		add(out, side .. which .. "Mid", { 0, 0, -lift * 10 * s })
		add(out, side .. which .. "Lower", { 0, 0, lift * 6 * s })
	end
	local w = rig.stride * math.pi * 4
	add(out, "Root", { math.sin(ctx.t * 1.1) * 2 * idle, math.sin(rig.stride * math.pi * 2) * 5 * moving, 0, 0,
		math.sin(w) * 0.05 * H * moving + math.sin(ctx.t * 1.1) * 0.02 * H, 0 })
	add(out, "Jaw", { -4 - math.max(0, math.sin(ctx.t * 1.6)) * 8 })
end

local function legs(which, swing, lift, s)
	return { 0, swing * s, lift * s }
end

Worm.moves = {
	rear = clip({
		keys = {
			{ 0, {} },
			{ 0.35, { Root = { 28, 0, 0, 0, 0.12 * H, 0.05 * H }, LeftFrontUpper = legs("F", -20, 30, -1), RightFrontUpper = legs("F", -20, 30, 1),
				LeftFrontMid = { 0, 0, 20 }, RightFrontMid = { 0, 0, -20 }, Jaw = { -30 } }, "back" },
			{ 0.7, { Root = { 26, 0, 0, 0, 0.11 * H, 0.05 * H }, LeftFrontUpper = legs("F", -20, 28, -1), RightFrontUpper = legs("F", -20, 28, 1),
				LeftFrontMid = { 0, 0, 20 }, RightFrontMid = { 0, 0, -20 }, Jaw = { -30 } }, "lin" },
		},
		extra = function(out, t)
			add(out, "LeftFrontMid", { 0, 0, math.sin(t * 12) * 8 })
			add(out, "RightFrontMid", { 0, 0, math.sin(t * 12 + 1) * 8 })
		end,
	}),
	spit = clip({
		keys = {
			{ 0, {} },
			{ 0.5, { Root = { 12, 0, 0, 0, 0.04 * H, 0.04 * H }, Jaw = { -45 } }, "io" },
			{ 0.58, { Root = { -8, 0, 0, 0, -0.02 * H, -0.06 * H }, Jaw = { -20 } }, "snap" },
			{ 0.9, {}, "io" },
		},
	}),
	stab = clip({
		keys = {
			{ 0, {} },
			{ 0.25, { RightFrontUpper = { 0, -15, 45 }, RightFrontMid = { 0, 0, -25 }, Root = { 4, 0, -6 } }, "io" },
			{ 0.32, { RightFrontUpper = { 0, 10, -10 }, RightFrontMid = { 0, 0, 10 }, Root = { -6, 0, 4, 0, -0.03 * H, -0.04 * H } }, "snap" },
			{ 0.6, {}, "io" },
		},
	}),
}
return Worm
