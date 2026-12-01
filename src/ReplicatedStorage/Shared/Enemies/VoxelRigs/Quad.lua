--[[
	VoxelRigs.Quad: a kit for four-legged creatures. Quad.make(cfg) returns a
	whole spec (setup, base, post, moves) for the Player, so a creature
	module is just its joint names, its gait and which moves it has:

	  legs      { LF = { upper, lower? }, RF, LB, RB }: lower left out for a
	            stub leg in one piece
	  bend      { front = 1, back = 1 or -1 } (knee forward, or hock back)
	  cycle, duty, lift, full   the walk (see Gait.walker); `gallop` scales
	            them for the fast gait used by charge, flee and dart
	  chest, head, neck = { ... }, tail = { ... }   joints (neck may be empty)
	  tailYaw, tailDroop, length (body length in studs, for lunges)
	  moves     pose -> { windup = seconds } for any of bite, gore, kick,
	            stomp, sweep, bark, paw, charge, stunned, flee

	Walking is a four-beat walk (left hind, left fore, right hind, right
	fore); running is a gallop, the forefeet and the hindfeet each landing
	close together. Planted feet, the body riding on them, the head that
	watches and the swaying tail all come from Gait.
]]

local P = require(script.Parent.Player)
local G = require(script.Parent.Gait)
local add, clip = P.add, P.clip

local Quad = {}

local function pose(values)
	local out = {}
	for k, v in pairs(values) do
		if v then out[k] = v end
	end
	return out
end

function Quad.make(cfg)
	local L = cfg.length or 4
	local legs = cfg.legs
	local front, back = cfg.bend and cfg.bend.front or 1, cfg.bend and cfg.bend.back or 1
	local gallop = cfg.gallop or 1.7
	local walk = G.walker({
		cycle = cfg.cycle, duty = cfg.duty or 0.6, lift = cfg.lift, full = cfg.full or 4,
		limbs = {
			LB = { legs.LB[1], legs.LB[2], nil, back, phase = 0 },
			LF = { legs.LF[1], legs.LF[2], nil, front, phase = 0.25, front = true },
			RB = { legs.RB[1], legs.RB[2], nil, back, phase = 0.5 },
			RF = { legs.RF[1], legs.RF[2], nil, front, phase = 0.75, front = true },
		},
		fast = {
			speed = cfg.fastSpeed or (cfg.full or 4) * 1.6,
			poses = { charge = true, flee = true, dart = true },
			cycle = cfg.cycle * gallop, duty = 0.38, lift = cfg.lift * 1.6,
			phases = { LF = 0, RF = 0.1, LB = 0.5, RB = 0.6 },
		},
		sway = cfg.sway or 2.5, twist = cfg.twist or 3,
		chest = cfg.chest, counter = cfg.counter or 4,
		head = cfg.head, look = cfg.look or { 45, 20 }, nod = cfg.nod or 3, breathe = cfg.breathe or 1.5,
	})

	local spec = { voxel = cfg.voxel }
	spec.setup = walk.setup
	spec.post = walk.post

	function spec.base(rig, ctx, out)
		walk.base(rig, ctx, out)
		local neck = cfg.neck or {}
		local fastLift = if rig.fast then 10 else 0
		if #neck > 0 then
			-- The neck carries part of the glance and bobs with the stride.
			local yaw, pitch = G.look(rig, ctx, cfg.head, 30, 15, 0.6)
			for i, n in ipairs(neck) do
				add(out, n, { pitch * 0.4 + math.sin(rig.w * 2 - i) * 2 * rig.moving - fastLift * 0.3, yaw * 0.5, 0 })
			end
		end
		if cfg.tail and #cfg.tail > 0 then
			G.chain(rig, ctx, out, cfg.tail, cfg.tailYaw or 10, 3, (cfg.tailDroop or 0) + fastLift * 0.5)
		end
		if cfg.extra then
			cfg.extra(rig, ctx, out)
		end
	end

	local m = cfg.moves or {}
	local neck1 = cfg.neck and cfg.neck[1]
	local head, chest = cfg.head, cfg.chest
	local moves = {}

	if m.bite then
		local w = m.bite.windup or 0.2
		moves.bite = clip({
			keys = {
				{ 0, {} },
				{ w, pose({ [head] = { 18 }, [neck1 or "_"] = neck1 and { 10 }, [chest or "_"] = chest and { 4 }, Root = { 3, 0, 0, 0, 0, 0.04 * L } }), "io" },
				{ w + 0.08, pose({ [head] = { -30 }, [neck1 or "_"] = neck1 and { -16 }, [chest or "_"] = chest and { -5 }, Root = { -5, 0, 0, 0, -0.02 * L, -0.1 * L } }), "snap" },
				{ w + 0.2, pose({ [head] = { -24 }, [neck1 or "_"] = neck1 and { -12 }, [chest or "_"] = chest and { -4 }, Root = { -4, 0, 0, 0, -0.02 * L, -0.08 * L } }), "out" },
				{ w + 0.45, {}, "io" },
			},
		})
	end

	if m.gore then
		local w = m.gore.windup or 0.25
		moves.gore = clip({
			keys = {
				{ 0, {} },
				{ w, pose({ [head] = { -28 }, [chest or "_"] = chest and { -6 }, Root = { -6, 0, 0, 0, -0.04 * L, 0.05 * L } }), "io" },
				{ w + 0.1, pose({ [head] = { 30 }, [chest or "_"] = chest and { 8 }, Root = { 10, 0, 0, 0, 0.05 * L, -0.12 * L } }), "snap" },
				{ w + 0.25, pose({ [head] = { 24 }, [chest or "_"] = chest and { 6 }, Root = { 8, 0, 0, 0, 0.04 * L, -0.1 * L } }), "out" },
				{ w + 0.55, {}, "io" },
			},
		})
	end

	if m.kick then
		local w = m.kick.windup or 0.25
		local lb1, lb2, rb1, rb2 = legs.LB[1], legs.LB[2], legs.RB[1], legs.RB[2]
		local function hind(u, l)
			return pose({ [lb1] = { u }, [rb1] = { u }, [lb2 or "_"] = lb2 and { l }, [rb2 or "_"] = rb2 and { l } })
		end
		local function with(t, extra)
			for k, v in pairs(extra) do t[k] = v end
			return t
		end
		moves.kick = clip({
			keys = {
				{ 0, hind(0, 0) },
				{ w, with(hind(22, -35), { Root = { -6 }, [head] = { -10 } }), "io" },
				{ w + 0.1, with(hind(-60, 18), { Root = { -14, 0, 0, 0, 0.05 * L, 0 }, [head] = { -16 } }), "snap" },
				{ w + 0.25, with(hind(-50, 12), { Root = { -11, 0, 0, 0, 0.04 * L, 0 }, [head] = { -12 } }), "out" },
				{ w + 0.5, hind(0, 0), "io" },
			},
		})
	end

	if m.stomp then
		local w = m.stomp.windup or 0.8
		local lf1, lf2, rf1, rf2 = legs.LF[1], legs.LF[2], legs.RF[1], legs.RF[2]
		local function fore(u, l, rest)
			local t = pose({ [lf1] = { u }, [rf1] = { u * 0.85 }, [lf2 or "_"] = lf2 and { l }, [rf2 or "_"] = rf2 and { l } })
			for k, v in pairs(rest or {}) do t[k] = v end
			return t
		end
		moves.stomp = clip({
			keys = {
				{ 0, fore(0, 0) },
				{ w * 0.8, fore(45, -65, { Root = { 24, 0, 0, 0, 0.08 * L, 0.06 * L }, [chest or "_"] = chest and { 6 } or nil, [head] = { -14 } }), "io" },
				{ w, fore(50, -60, { Root = { 26, 0, 0, 0, 0.09 * L, 0.06 * L }, [chest or "_"] = chest and { 7 } or nil, [head] = { -16 } }), "out" },
				{ w + 0.12, fore(-4, 0, { Root = { -6, 0, 0, 0, -0.04 * L, 0 }, [chest or "_"] = chest and { -4 } or nil, [head] = { 10 } }), "snap" },
				{ w + 0.55, fore(0, 0), "io" },
			},
		})
	end

	if m.sweep and cfg.tail then
		local w = m.sweep.windup or 0.4
		local function tail(yaw, rest)
			local t = {}
			for i, n in ipairs(cfg.tail) do t[n] = { -4, yaw * (0.6 + i * 0.25), 0 } end
			for k, v in pairs(rest or {}) do t[k] = v end
			return t
		end
		moves.sweep = clip({
			keys = {
				{ 0, tail(0) },
				{ w, tail(-30, { Root = { 0, 10, -3 }, [head] = { 0, -15, 0 } }), "io" },
				{ w + 0.2, tail(40, { Root = { 0, -14, 4 }, [head] = { 0, 12, 0 } }), "snap" },
				{ w + 0.45, tail(25, { Root = { 0, -8, 2 } }), "out" },
				{ w + 0.8, tail(0), "io" },
			},
		})
	end

	if m.bark then
		moves.bark = clip({
			keys = { { 0, {} }, { 0.1, { [head] = { 20 } }, "out" } },
			extra = function(out, t)
				add(out, head, { math.max(0, math.sin(t * 16)) * 14 })
				add(out, "Root", { math.max(0, math.sin(t * 16)) * 2 })
			end,
		})
	end

	if m.paw then
		local u, l = legs.RF[1], legs.RF[2]
		moves.paw = clip({
			keys = {
				{ 0, pose({ [u] = { 0 }, [l or "_"] = l and { 0 } }) },
				{ 0.15, pose({ [u] = { 20 }, [l or "_"] = l and { -25 }, [head] = { -18 }, [chest or "_"] = chest and { -4 }, Root = { -5 } }), "io" },
			},
			extra = function(out, t)
				if t < 0.15 then return end
				local s = math.sin((t - 0.15) * 11)
				add(out, u, { 28 * s })
				if l then add(out, l, { -22 * math.max(0, s) }) end
				add(out, head, { -4 * s })
			end,
		})
	end

	if m.charge then
		moves.charge = clip({
			keys = { { 0, {} }, { 0.2, pose({ [head] = { -22 }, [chest or "_"] = chest and { -5 } }), "io" } },
		})
	end

	if m.stunned then
		moves.stunned = clip({
			keys = { { 0, {} }, { 0.15, { [head] = { -14 } }, "out" } },
			extra = function(out, t)
				add(out, head, { math.sin(t * 4) * 6, math.sin(t * 7) * 25, math.sin(t * 5) * 12 })
				add(out, "Root", { 0, 0, math.sin(t * 3) * 4 })
			end,
		})
	end

	if m.flee then
		moves.flee = clip({
			keys = { { 0, {} } },
			extra = function(out)
				if cfg.tail and cfg.tail[1] then add(out, cfg.tail[1], { 22 }) end
				add(out, head, { 8 })
			end,
		})
	end

	spec.moves = moves
	return spec
end

return Quad
