--[[
	Mire Hydra: wades on four short legs, its three necks swaying out of step
	and the finned tail waving.

	  bite   the heads strike one after another at `b1`, `b2`, `b3`
	  spit   the heads rear and spit venom at `s1`, `s2`, `s3`
	  rain   all three heads point to the sky and spew venom high at `spew`;
	         it rains down round you
	  sweep  spins round once, the tail sweeping everything near at `hit`

	Necks point up and forward: a negative pitch drops a head forward to
	strike, a positive one draws it back.
]]

local P = require(script.Parent.Player)
local Strides = require(script.Parent.Strides)
local add, clip = P.add, P.clip
local V = Vector3.new

local Hydra = { voxel = 0.2 }

Hydra.sockets = {
	mouthL = { part = "HeadL", at = V(-14, 45, -30), pivot = V(-14, 46, -20) },
	mouthM = { part = "HeadM", at = V(0, 53, -36), pivot = V(0, 54, -26) },
	mouthR = { part = "HeadR", at = V(14, 45, -30), pivot = V(14, 46, -20) },
	tail = { part = "TailTip", at = V(0, 12, 40), pivot = V(0, 16, 28) },
}

function Hydra.base(rig, ctx, out)
	local t = ctx.t
	local s, moving = P.gait(rig, ctx, 7, 7)
	Strides.trot(out, s, moving, { fore = "Foreleg", hind = "Hindleg", forePaw = false, hindPaw = false, swingFore = 30, swingHind = 26 })
	add(out, "Root", { 0, 0, math.sin(s) * 3 * moving, 0, math.abs(math.sin(s)) * 0.15 * moving + math.sin(t * 0.7) * 0.05, 0 })
	add(out, "NeckL", { math.sin(t * 0.9) * 6, math.sin(t * 0.7) * 10, 0 })
	add(out, "NeckM", { math.sin(t * 0.9 + 2) * 6, math.sin(t * 0.6 + 1) * 8, 0 })
	add(out, "NeckR", { math.sin(t * 0.9 + 4) * 6, math.sin(t * 0.7 + 2) * 10, 0 })
	add(out, "HeadL", { math.sin(t * 1.3) * 6, math.sin(t * 0.8) * 12, 0 })
	add(out, "HeadM", { math.sin(t * 1.3 + 1) * 6, math.sin(t * 0.8 + 3) * 12, 0 })
	add(out, "HeadR", { math.sin(t * 1.3 + 2) * 6, math.sin(t * 0.8 + 5) * 12, 0 })
	Strides.wave(out, { "Tail", "TailTip" }, t * 1.4 + s, 12, 0.8)
end

local REST = {}

-- Three necks, each drawn back (1), striking (-1) or at rest (0).
local function necks(l, m, r, lift)
	local function neck(v) return if v > 0 then { 18 } elseif v < 0 then { -42 } else { 0 } end
	local function head(v) return if v > 0 then { 22 + (lift or 0) } elseif v < 0 then { -14 } else { 0 } end
	return { NeckL = neck(l), HeadL = head(l), NeckM = neck(m), HeadM = head(m), NeckR = neck(r), HeadR = head(r) }
end

local UP = { Root = { 8, 0, 0, 0, 0.3, 0.3 }, NeckL = { 30, 0, -10 }, HeadL = { 55 }, NeckM = { 34 }, HeadM = { 60 }, NeckR = { 30, 0, 10 }, HeadR = { 55 } }

Hydra.moves = {
	bite = clip({
		marks = { b1 = 0.4, b2 = 0.6, b3 = 0.8 },
		keys = {
			{ 0, REST },
			{ 0.25, necks(1, 1, 1), "io" },
			{ 0.4, necks(-1, 1, 1), "snap" },
			{ 0.6, necks(0, -1, 1), "snap" },
			{ 0.8, necks(0, 0, -1), "snap" },
			{ 1.2, REST, "io" },
		},
	}),

	spit = clip({
		marks = { s1 = 0.6, s2 = 0.75, s3 = 0.9 },
		keys = {
			{ 0, REST },
			{ 0.45, necks(1, 1, 1, 10), "io" },
			{ 0.6, necks(-1, 1, 1, 10), "snap" },
			{ 0.75, necks(0, -1, 1, 10), "snap" },
			{ 0.9, necks(0, 0, -1, 10), "snap" },
			{ 1.3, REST, "io" },
		},
	}),

	rain = clip({
		marks = { spew = 1.0 },
		keys = {
			{ 0, REST },
			{ 0.6, UP, "io" },
			{ 1.0, { Root = { 12, 0, 0, 0, 0.4, 0.4 }, NeckL = { 36, 0, -12 }, HeadL = { 70 }, NeckM = { 40 }, HeadM = { 75 }, NeckR = { 36, 0, 12 }, HeadR = { 70 } }, "snap" },
			{ 1.6, UP, "lin" },
			{ 2.0, REST, "io" },
		},
		extra = function(out, t)
			if t > 1.0 and t < 1.6 then
				local w = math.sin(t * 45) * 2
				add(out, "HeadL", { w })
				add(out, "HeadM", { -w })
				add(out, "HeadR", { w })
			end
		end,
	}),

	sweep = clip({
		marks = { hit = 0.7 },
		keys = {
			{ 0, REST },
			{ 0.35, { Root = { 0, 30, 0, 0, -0.3, 0 }, Tail = { 0, -30, 0 }, TailTip = { 0, -30, 0 } }, "io" },
			{ 1.0, { Root = { 0, 0, 0, 0, -0.2, 0 }, Tail = { 0, 30, 0 }, TailTip = { 0, 40, 0 } }, "lin" },
			{ 1.4, REST, "io" },
		},
		extra = function(out, t)
			if t > 0.35 and t < 1.0 then
				add(out, "Root", { 0, -((t - 0.35) / 0.65) * 360, 0 })
			end
		end,
	}),
}

return Hydra
