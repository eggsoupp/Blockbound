--[[
	VoxelRigs.Strides

	Walk cycles shared by the voxel rigs (not a rig: it has no `base`, so
	Player.all skips it). Each adds into a rig's pose table `out` for a
	stride phase `s` and a 0..1 `moving` from Player.gait.

	  Strides.trot(out, s, moving, o)    four legs in diagonal pairs
	  Strides.walk(out, s, moving, o)    two legs, arms swinging against them
	  Strides.tripod(out, s, moving, o)  six legs (Leg1..Leg3 a side) in two
	                                     tripods, swinging fore-aft and lifting;
	                                     o.first = 0 for Leg0.., o.pairs = 4
	                                     for eight legs
	  Strides.wave(out, parts, phase, amp, lag)
	                                     a yaw wave down a chain of parts, each
	                                     a beat (`lag` radians) behind the last

	Names default to the rigs' usual ones (Foreleg/Forepaw, Hindleg/Hindpaw,
	Thigh/Shin, UpperArm) and can be overridden in `o`; a lower joint of false
	means the leg is one part.

	Every leg follows Strides.cycle: planted and sweeping back at a steady
	rate for `o.duty` of the stride (0.6), then carried forward quickly with
	the knee folded, so feet read as standing on the ground, not skating.
]]

local P = require(script.Parent.Player)
local add = P.add

local Strides = {}

local TAU = math.pi * 2

--[[
	One leg's cycle at stride phase `p` (radians): its swing (-1 back .. 1
	forward) and how far its knee folds (0..1). Planted for `duty` of the
	cycle, the leg sweeps back at a steady rate, as a foot on the ground
	must; then it is carried forward quickly, eased out and in, the knee
	folding most mid-swing. The forward swing is centred where a sine's
	would be (rising through 0 at p = 0), so a rig's own beats on `s`
	(a bob, a nod) stay in step with the feet.
]]
local function cycle(p: number, duty: number): (number, number)
	local swing = 1 - duty
	local u = ((p + math.pi * 0.5) / TAU) % 1
	local start = 0.25 - swing * 0.5
	local v = (u - start) % 1
	if v < swing then
		local k = v / swing
		return -1 + 2 * k * k * (3 - 2 * k), math.sin(math.pi * k)
	end
	return 1 - 2 * (v - swing) / duty, 0
end
Strides.cycle = cycle

function Strides.trot(out, s, moving, o)
	o = o or {}
	local duty = o.duty or 0.6
	local function leg(side, upper, lower, phase, swing, fold)
		local a, f = cycle(phase, duty)
		add(out, side .. upper, { a * swing * moving })
		if lower then
			add(out, side .. lower, { -f * fold * moving })
		end
	end
	local fu, fl = o.fore or "Foreleg", if o.forePaw == false then nil else (o.forePaw or "Forepaw")
	local hu, hl = o.hind or "Hindleg", if o.hindPaw == false then nil else (o.hindPaw or "Hindpaw")
	local sf, sh = o.swingFore or 34, o.swingHind or 28
	local ff, fh = o.foldFore or 50, o.foldHind or 32
	leg("Right", fu, fl, s, sf, ff)
	leg("Left", hu, hl, s, sh, fh)
	leg("Left", fu, fl, s + math.pi, sf, ff)
	leg("Right", hu, hl, s + math.pi, sh, fh)
end

function Strides.walk(out, s, moving, o)
	o = o or {}
	local thigh, shin = o.thigh or "Thigh", if o.shin == false then nil else (o.shin or "Shin")
	local swing, fold = o.swing or 24, o.fold or 36
	local duty = o.duty or 0.6
	local step = math.sin(s)
	local ra, rf = cycle(s, duty)
	local la, lf = cycle(s + math.pi, duty)
	add(out, "Right" .. thigh, { ra * swing * moving })
	add(out, "Left" .. thigh, { la * swing * moving })
	if shin then
		add(out, "Right" .. shin, { -rf * fold * moving })
		add(out, "Left" .. shin, { -lf * fold * moving })
	end
	if o.arm ~= false then
		local arm, armSwing = o.arm or "UpperArm", o.armSwing or 18
		add(out, "Right" .. arm, { -step * armSwing * moving })
		add(out, "Left" .. arm, { step * armSwing * moving })
	end
end

-- Legs stick out sideways, so fore-aft is a yaw and the lift is a roll
-- (negated on the left so a positive swing is forward on both sides).
function Strides.tripod(out, s, moving, o)
	o = o or {}
	local swing, lift = o.swing or 22, o.lift or 18
	local duty = o.duty or 0.6
	local from = o.first or 1
	for k = from, from + (o.pairs or 3) - 1 do
		for _, side in ipairs({ "Right", "Left" }) do
			local sign = if side == "Right" then 1 else -1
			local first = ((k - from) % 2 == 0) == (sign == 1)
			local phase = s + (if first then 0 else math.pi)
			local a, f = cycle(phase, duty)
			add(out, side .. "Leg" .. k, {
				0,
				a * swing * moving * sign,
				f * lift * moving * sign,
			})
		end
	end
end

function Strides.wave(out, parts, phase, amp, lag)
	for i, name in ipairs(parts) do
		add(out, name, { 0, math.sin(phase - i * (lag or 1)) * amp, 0 })
	end
end

return Strides
