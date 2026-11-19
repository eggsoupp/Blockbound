--[[
	Green spider (rig/rigs/GreenSpider.pl): eight legs in two alternating
	sets of four (L1 R2 L3 R4 against R1 L2 R3 L4), each femur swinging
	forward raised while the other set pushes back on the ground, the tibia
	tucking as it lifts. The abdomen sways a beat behind the body. Standing,
	the legs shift and the abdomen pulses.
	  rear  front pair raised high and waving, the second pair half up
	        (the web and pounce tell)
	  leap  in the air: legs stretched fore and aft
]]
local G = require(script.Parent.Gait)

local Spider = { voxel = 0.075 }

local DEG = 180 / math.pi
local function value(cf)
	local x, y, z = cf:ToEulerAnglesYXZ()
	return { x * DEG, y * DEG, z * DEG, 0, 0, 0 }
end

function Spider.setup(rig)
	G.rest(rig)
	rig.legs = {}
	for _, s in ipairs({ "Left", "Right" }) do
		for i = 1, 4 do
			local femur, tibia = s .. "Femur" .. i, s .. "Tibia" .. i
			local hip, knee = rig.pivot[femur], rig.pivot[tibia]
			if hip and knee then
				local flat = Vector3.new(knee.X - hip.X, 0, knee.Z - hip.Z)
				local dir = if flat.Magnitude > 1e-3 then flat.Unit else Vector3.xAxis
				local inA = (s == "Left") == (i % 2 == 1)
				table.insert(rig.legs, { femur = femur, tibia = tibia, index = i, left = s == "Left",
					set = if inA then 0 else math.pi, across = dir:Cross(Vector3.yAxis) })
			end
		end
	end
end

function Spider.base(rig, ctx, out)
	local dt = ctx.dt
	rig.stride = (rig.stride or 0) + dt * (ctx.speed + math.abs(ctx.turn or 0) * 1.5) / 2.2 * math.pi * 2
	local moving = G.spring(rig, "moving", math.clamp(ctx.speed / 6, 0, 1), 4, 1, dt)
	local idle = 1 - moving
	local rear = G.spring(rig, "rear", if ctx.pose == "rear" then 1 else 0, 3, 0.8, dt)
	local leap = G.spring(rig, "leap", if ctx.pose == "leap" then 1 else 0, 5, 1, dt)
	for _, leg in ipairs(rig.legs) do
		local phase = rig.stride + leg.set
		local swing = math.sin(phase) * 0.36 * moving
		local lift = math.max(0, math.cos(phase)) * 0.45 * moving
		lift += math.sin(ctx.t * 2.3 + leg.index * 1.7 + leg.set) * 0.05 * idle
		if leg.index == 1 then
			lift += (1.0 + math.sin(ctx.t * 14 + (if leg.left then 0 else 1)) * 0.12 - lift) * rear
			swing += (0.25 - swing) * rear
		elseif leg.index == 2 then
			lift += (0.45 - lift) * rear
		else
			lift += (-0.08 - lift) * rear
		end
		lift += (0.25 - lift) * leap
		swing += ((if leg.index <= 2 then -0.35 else 0.35) - swing) * leap
		local mirrored = if leg.left then -swing else swing
		out[leg.femur] = value(CFrame.fromAxisAngle(leg.across, lift) * CFrame.Angles(0, mirrored, 0))
		out[leg.tibia] = value(CFrame.fromAxisAngle(leg.across, -lift * 0.7))
	end
	local w = rig.stride
	out.Root = { -8 * rear, 0, 0, 0, math.sin(w * 2) * 0.03 * moving + 0.12 * rear, 0 }
	out.Abdomen = { -12 * rear + math.sin(ctx.t * 1.8) * 2 * idle, math.sin(w - 0.8) * 6 * moving, 0, 0, 0, 0 }
end

return Spider
