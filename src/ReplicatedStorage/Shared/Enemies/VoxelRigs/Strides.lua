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
]]

local P = require(script.Parent.Player)
local add = P.add

local Strides = {}

function Strides.trot(out, s, moving, o)
	o = o or {}
	local function leg(side, upper, lower, phase, swing, fold)
		add(out, side .. upper, { math.sin(phase) * swing * moving })
		if lower then
			add(out, side .. lower, { -math.max(0, math.cos(phase)) * fold * moving })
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
	local step = math.sin(s)
	add(out, "Right" .. thigh, { step * swing * moving })
	add(out, "Left" .. thigh, { -step * swing * moving })
	if shin then
		add(out, "Right" .. shin, { -math.max(0, math.cos(s)) * fold * moving })
		add(out, "Left" .. shin, { -math.max(0, -math.cos(s)) * fold * moving })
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
	local from = o.first or 1
	for k = from, from + (o.pairs or 3) - 1 do
		for _, side in ipairs({ "Right", "Left" }) do
			local sign = if side == "Right" then 1 else -1
			local first = ((k - from) % 2 == 0) == (sign == 1)
			local phase = s + (if first then 0 else math.pi)
			add(out, side .. "Leg" .. k, {
				0,
				math.sin(phase) * swing * moving * sign,
				math.max(0, math.cos(phase)) * lift * moving * sign,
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
