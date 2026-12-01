--[[
	VoxelRigs.Biped: a kit for creatures that walk on two legs with arms.
	Biped.make(cfg) returns the spec's setup, base and post (walk, arms,
	tail, flopping bits); the creature module adds its moves, mostly built
	with the generators below.

	  legs      { L = { thigh, shin, foot? }, R = ... }; knee = 1 (forward)
	            or -1 (a digitigrade leg's hock, back)
	  arms      { L = { upper, lower? }, R = ... } (either may be missing)
	  chest, head, look, tail = { ... }, tailYaw, tailDroop
	  flop      { { joint, amount, rest }, ... } ears, hats, beards, capes
	  cycle, duty, lift, full, sway, twist, counter, swing, bend, outward
	  height    standing height in studs, for lunges and crouches

	Generators (each returns a clip for Player.moves), times in seconds,
	the blow landing at `windup` to match the server trait:
	  B.chop(cfg, side, windup)     weapon raised overhead, brought down
	  B.slash(cfg, side, windup)    drawn out wide, swept across the front
	  B.thrust(cfg, side, windup)   pulled back, stabbed forward
	  B.slam(cfg, windup)           both arms overhead, smashed down
	  B.cast(cfg, side, windup)     arm(s) lifted forward, held, released
	  B.roar(cfg, seconds)          head back, chest out, arms wide
	  B.crouch(cfg)                 coiled low, held (before a dash or pounce)
	  B.leap(cfg)                   airborne: legs drawn up, arms up
	  B.spin(cfg, windup, seconds)  arms out, whirling
	  B.dizzy(cfg)                  swaying on its feet, head lolling
]]

local P = require(script.Parent.Player)
local G = require(script.Parent.Gait)
local add, clip = P.add, P.clip

local Biped = {}

function Biped.make(cfg)
	local legs, knee = cfg.legs, cfg.knee or 1
	local walk = G.walker({
		cycle = cfg.cycle or 3, duty = cfg.duty or 0.58, lift = cfg.lift or 0.3, full = cfg.full or 4,
		limbs = {
			L = { legs.L[1], legs.L[2], legs.L[3], knee, phase = 0 },
			R = { legs.R[1], legs.R[2], legs.R[3], knee, phase = 0.5 },
		},
		sway = cfg.sway or 3, twist = cfg.twist or 5,
		chest = cfg.chest, counter = cfg.counter or 7,
		head = cfg.head, look = cfg.look or { 55, 25 }, nod = cfg.nod or 2, breathe = cfg.breathe or 2,
		toe = cfg.toe or 0,
	})
	local arms = {}
	for side, a in pairs(cfg.arms or {}) do
		table.insert(arms, { upper = a[1], lower = a[2], side = if side == "L" then -1 else 1 })
	end

	local spec = { voxel = cfg.voxel, setup = walk.setup, post = walk.post }
	function spec.base(rig, ctx, out)
		walk.base(rig, ctx, out)
		if #arms > 0 then
			G.arms(rig, ctx, out, arms, cfg.swing or 18, cfg.bend or 12, cfg.outward or 3)
		end
		if cfg.tail then
			G.chain(rig, ctx, out, cfg.tail, cfg.tailYaw or 10, 3, cfg.tailDroop or 0)
		end
		for _, f in ipairs(cfg.flop or {}) do
			G.flop(rig, ctx, out, f[1], f[2], f[3], f[4])
		end
		if cfg.extra then
			cfg.extra(rig, ctx, out)
		end
	end
	return spec
end

-- Mirrors a right-hand pose value for the left (ry and rz flip).
local function side(v, s)
	if s == "R" then return v end
	return { v[1], -(v[2] or 0), -(v[3] or 0), -(v[4] or 0), v[5] or 0, v[6] or 0 }
end

local function joint(cfg, s, i)
	local a = cfg.arms and cfg.arms[s]
	return a and a[i]
end

-- Builds a key's pose from a list of { jointName or nil, value } pairs.
local function key(list)
	local t = {}
	for _, e in ipairs(list) do
		if e[1] then t[e[1]] = e[2] end
	end
	return t
end

local function hgt(cfg)
	return cfg.height or 4
end

function Biped.chop(cfg, s, windup, follow)
	local u, l = joint(cfg, s, 1), joint(cfg, s, 2)
	local H = hgt(cfg)
	return clip({
		keys = {
			{ 0, {} },
			{ windup * 0.85, key({ { u, side({ 160, 0, 15 }, s) }, { l, { 45 } }, { cfg.chest, side({ 10, -12, 0 }, s) }, { cfg.head, { -8 } }, { "Root", { 4, 0, 0, 0, 0.02 * H, 0.03 * H } } }), "io" },
			{ windup, key({ { u, side({ 168, 0, 12 }, s) }, { l, { 55 } }, { cfg.chest, side({ 12, -14, 0 }, s) }, { cfg.head, { -10 } }, { "Root", { 5, 0, 0, 0, 0.02 * H, 0.03 * H } } }), "out" },
			{ windup + 0.1, key({ { u, side({ 30, 0, 4 }, s) }, { l, { 6 } }, { cfg.chest, side({ -16, 10, 0 }, s) }, { cfg.head, { 8 } }, { "Root", { -8, 0, 0, 0, -0.05 * H, -0.08 * H } } }), "snap" },
			{ windup + 0.3, key({ { u, side({ 24, 0, 4 }, s) }, { l, { 10 } }, { cfg.chest, side({ -13, 8, 0 }, s) }, { cfg.head, { 6 } }, { "Root", { -6, 0, 0, 0, -0.04 * H, -0.07 * H } } }), "out" },
			{ windup + (follow or 0.75), {}, "io" },
		},
	})
end

function Biped.slash(cfg, s, windup, follow)
	local u, l = joint(cfg, s, 1), joint(cfg, s, 2)
	local H = hgt(cfg)
	return clip({
		keys = {
			{ 0, {} },
			{ windup, key({ { u, side({ 85, 55, 70 }, s) }, { l, { 25 } }, { cfg.chest, side({ 0, 30, -4 }, s) }, { cfg.head, side({ 0, -14, 0 }, s) }, { "Root", side({ 0, 14, 0, 0.02 * H, 0, 0.02 * H }, s) } }), "io" },
			{ windup + 0.1, key({ { u, side({ 80, -70, -15 }, s) }, { l, { 10 } }, { cfg.chest, side({ 4, -35, 4 }, s) }, { cfg.head, side({ 0, 16, 0 }, s) }, { "Root", side({ -4, -18, 0, -0.03 * H, -0.03 * H, -0.06 * H }, s) } }), "snap" },
			{ windup + 0.28, key({ { u, side({ 70, -80, -20 }, s) }, { l, { 16 } }, { cfg.chest, side({ 3, -38, 4 }, s) }, { cfg.head, side({ 0, 14, 0 }, s) }, { "Root", side({ -3, -16, 0, -0.03 * H, -0.03 * H, -0.05 * H }, s) } }), "out" },
			{ windup + (follow or 0.65), {}, "io" },
		},
	})
end

function Biped.thrust(cfg, s, windup, follow)
	local u, l = joint(cfg, s, 1), joint(cfg, s, 2)
	local H = hgt(cfg)
	return clip({
		keys = {
			{ 0, {} },
			{ windup, key({ { u, side({ -25, 0, 12 }, s) }, { l, { 95 } }, { cfg.chest, side({ 4, 25, 0 }, s) }, { cfg.head, side({ 0, -12, 0 }, s) }, { "Root", side({ 3, 12, 0, 0, -0.02 * H, 0.04 * H }, s) } }), "io" },
			{ windup + 0.09, key({ { u, side({ 85, 0, 0 }, s) }, { l, { 2 } }, { cfg.chest, side({ -8, -22, 0 }, s) }, { cfg.head, side({ 0, 10, 0 }, s) }, { "Root", side({ -7, -10, 0, 0, -0.04 * H, -0.12 * H }, s) } }), "snap" },
			{ windup + 0.28, key({ { u, side({ 80, 0, 0 }, s) }, { l, { 6 } }, { cfg.chest, side({ -7, -20, 0 }, s) }, { cfg.head, side({ 0, 8, 0 }, s) }, { "Root", side({ -6, -9, 0, 0, -0.04 * H, -0.11 * H }, s) } }), "out" },
			{ windup + (follow or 0.6), {}, "io" },
		},
	})
end

function Biped.slam(cfg, windup, follow)
	local lu, ll, ru, rl = joint(cfg, "L", 1), joint(cfg, "L", 2), joint(cfg, "R", 1), joint(cfg, "R", 2)
	local H = hgt(cfg)
	local function arms(rx, bend, rest)
		local t = { { lu, { rx, 0, -10 } }, { ru, { rx, 0, 10 } }, { ll, { bend } }, { rl, { bend } } }
		for _, e in ipairs(rest) do table.insert(t, e) end
		return key(t)
	end
	return clip({
		keys = {
			{ 0, {} },
			{ windup * 0.85, arms(165, 40, { { cfg.chest, { 14 } }, { cfg.head, { -12 } }, { "Root", { 6, 0, 0, 0, 0.03 * H, 0.03 * H } } }), "io" },
			{ windup, arms(172, 48, { { cfg.chest, { 16 } }, { cfg.head, { -14 } }, { "Root", { 7, 0, 0, 0, 0.03 * H, 0.03 * H } } }), "out" },
			{ windup + 0.1, arms(35, 5, { { cfg.chest, { -22 } }, { cfg.head, { 14 } }, { "Root", { -10, 0, 0, 0, -0.1 * H, -0.06 * H } } }), "snap" },
			{ windup + 0.35, arms(30, 8, { { cfg.chest, { -18 } }, { cfg.head, { 10 } }, { "Root", { -8, 0, 0, 0, -0.08 * H, -0.05 * H } } }), "out" },
			{ windup + (follow or 0.85), {}, "io" },
		},
	})
end

-- One arm (or both, s = "B") lifted forward and held while the spell
-- gathers, then thrust out on release at `windup`.
function Biped.cast(cfg, s, windup, hold)
	local list = if s == "B" then { "L", "R" } else { s }
	local function pose(rx, bend, chest, head, root)
		local t = {}
		for _, x in ipairs(list) do
			table.insert(t, { joint(cfg, x, 1), side({ rx, 0, 18 }, x) })
			table.insert(t, { joint(cfg, x, 2), { bend } })
		end
		table.insert(t, { cfg.chest, { chest } })
		table.insert(t, { cfg.head, { head } })
		table.insert(t, { "Root", root })
		return key(t)
	end
	local H = hgt(cfg)
	return clip({
		keys = {
			{ 0, {} },
			{ windup * 0.7, pose(70, 60, 8, -6, { 3, 0, 0, 0, 0, 0.02 * H }), "io" },
			{ windup, pose(78, 70, 10, -8, { 4, 0, 0, 0, 0, 0.03 * H }), "lin" },
			{ windup + 0.1, pose(95, 5, -8, 4, { -4, 0, 0, 0, 0, -0.04 * H }), "snap" },
			{ windup + (hold or 0.35), pose(88, 10, -6, 2, { -3, 0, 0, 0, 0, -0.03 * H }), "out" },
			{ windup + (hold or 0.35) + 0.4, {}, "io" },
		},
		extra = function(out, t)
			if t < windup then
				-- Trembling with the gathering power.
				local k = t / windup
				for _, x in ipairs(list) do
					local u = joint(cfg, x, 1)
					if u then add(out, u, { math.sin(t * 40) * 3 * k }) end
				end
			end
		end,
	})
end

function Biped.roar(cfg, seconds)
	local lu, ru = joint(cfg, "L", 1), joint(cfg, "R", 1)
	local H = hgt(cfg)
	local wide = key({ { lu, { 40, 0, -55 } }, { ru, { 40, 0, 55 } }, { cfg.chest, { 16 } }, { cfg.head, { 30 } }, { "Root", { 6, 0, 0, 0, 0.02 * H, 0 } } })
	return clip({
		keys = {
			{ 0, {} },
			{ 0.25, key({ { lu, { 10, 0, -10 } }, { ru, { 10, 0, 10 } }, { cfg.chest, { -12 } }, { cfg.head, { 12 } }, { "Root", { -5, 0, 0, 0, -0.04 * H, 0 } } }), "io" },
			{ 0.4, wide, "back" },
			{ math.max(0.6, seconds - 0.25), wide, "lin" },
			{ seconds, {}, "io" },
		},
		extra = function(out, t)
			if t > 0.35 and t < seconds - 0.25 then
				add(out, cfg.head, { math.sin(t * 30) * 2, math.sin(t * 7) * 6, 0 })
			end
		end,
	})
end

function Biped.crouch(cfg)
	local H = hgt(cfg)
	local lu, ru, ll, rl = joint(cfg, "L", 1), joint(cfg, "R", 1), joint(cfg, "L", 2), joint(cfg, "R", 2)
	return clip({
		keys = {
			{ 0, {} },
			{ 0.25, key({ { "Root", { -14, 0, 0, 0, -0.12 * H, 0.04 * H } }, { cfg.chest, { -10 } }, { cfg.head, { 16 } },
				{ lu, { -20, 0, -15 } }, { ru, { -20, 0, 15 } }, { ll, { 30 } }, { rl, { 30 } } }), "out" },
		},
		extra = function(out, t)
			add(out, "Root", { 0, 0, 0, 0, math.sin(t * 9) * 0.006 * H, 0 })
		end,
	})
end

function Biped.leap(cfg)
	local legs = cfg.legs
	local lu, ru, ll, rl = joint(cfg, "L", 1), joint(cfg, "R", 1), joint(cfg, "L", 2), joint(cfg, "R", 2)
	return clip({
		blendIn = 0.12,
		keys = {
			{ 0, key({ { "Root", { -12 } }, { cfg.chest, { -8 } }, { cfg.head, { 10 } },
				{ lu, { 120, 0, -25 } }, { ru, { 120, 0, 25 } }, { ll, { 20 } }, { rl, { 20 } },
				{ legs.L[1], { 50 * (cfg.knee or 1) } }, { legs.R[1], { 35 * (cfg.knee or 1) } },
				{ legs.L[2], { -70 * (cfg.knee or 1) } }, { legs.R[2], { -55 * (cfg.knee or 1) } } }) },
		},
	})
end

function Biped.spin(cfg, windup, seconds)
	local lu, ru = joint(cfg, "L", 1), joint(cfg, "R", 1)
	return clip({
		keys = {
			{ 0, {} },
			{ windup, key({ { lu, { 85, 0, -60 } }, { ru, { 85, 0, 60 } }, { cfg.chest, { 0, 40, 0 } }, { "Root", { 0, 30, 0 } } }), "io" },
			{ windup + seconds, key({ { lu, { 85, 0, -60 } }, { ru, { 85, 0, 60 } }, { cfg.chest, { 0, 0, 0 } } }), "lin" },
			{ windup + seconds + 0.3, {}, "io" },
		},
		extra = function(out, t)
			if t > windup and t < windup + seconds then
				-- Whirling: the body turns round and round on its root.
				local turns = (t - windup) * 540
				add(out, "Root", { 0, -turns, 0 })
			end
		end,
	})
end

function Biped.dizzy(cfg)
	return clip({
		keys = { { 0, {} }, { 0.2, key({ { cfg.head, { -10 } }, { cfg.chest, { 6 } } }), "out" } },
		extra = function(out, t)
			add(out, "Root", { math.sin(t * 3.1) * 4, math.sin(t * 2.3) * 8, math.sin(t * 2.7) * 9 })
			if cfg.head then add(out, cfg.head, { math.sin(t * 4) * 8, math.sin(t * 3) * 20, math.sin(t * 5) * 14 }) end
			for _, x in ipairs({ "L", "R" }) do
				local u = joint(cfg, x, 1)
				if u then add(out, u, { 10 + math.sin(t * 3 + (if x == "L" then 0 else 2)) * 12 }) end
			end
		end,
	})
end

return Biped
