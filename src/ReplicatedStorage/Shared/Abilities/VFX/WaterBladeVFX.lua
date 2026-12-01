--[[
	Water Blade (Tide), drawn on every client near enough to see it. Built
	frame by frame after the user's water-slash reference (2026-11-16):

	  wind-up   the blade goes up overhead; water curls round the hand, drops
	            and small bubbles shed off it, a glint as it tops out
	  sweep     a fat crescent of water sweeps down through the swing, bright
	            on its leading edge, a dark slate ghost of it trailing behind,
	            spray flung off its rim
	  slam      it hits the ground a few studs ahead: a splash crown and a
	            geyser of water shards burst up, toon splashes and drops fly,
	            rings of ripple and foam run out, a puddle spreads, glints and
	            bubbles everywhere
	  surge     the shock runs on along the ground: smaller crowns and
	            geysers, one after another
	  drain     the puddle drains while bubbles keep rising off it

	The crescent is a mesh made in Blender (VfxMeshes TideCrescent), four
	copies in different materials: a Neon body, a fainter wider glow, a
	bright core and the slate ghost. The splashes (crown, geyser, puddle and
	their particles) are TideWater's, shared with Deluge and Tidecaller;
	the rest is TideFlipbooks.
]]
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")

local Plan = require(script.Parent.Parent.WaterBladePlan)
local Kit = require(script.Parent.AbilityKit)
local ImpactFX = require(script.Parent.ImpactFX)
local CastPose = require(script.Parent.CastPose)
local Pack = require(script.Parent.PackAssembly)
local Flipbooks = require(script.Parent.TideFlipbooks)
local Meshes = require(script.Parent.VfxMeshes)
local Water = require(script.Parent.TideWater)
local CombatCues = require(RS.Shared.Audio.CombatCues)

local VFX = {}
local T = Plan.Tuning
local L = Flipbooks.Library
local rot = CastPose.rot
local UP = Vector3.yAxis

local C = Water.Colors
local WATER, AQUA, FOAM = C.WATER, C.AQUA, C.FOAM
local SLATE = Color3.fromRGB(58, 92, 122)

local CRESCENT = Meshes.Shape.TideCrescent
-- The uploaded crescent is mirrored front to back against its Blender
-- source (checked in Studio): turn it round after placing its arc centre.
local TURN = CFrame.Angles(0, math.pi, 0)

-- The swing plane is rolled off the vertical so the crescent reads as a
-- shape, not a line, from the usual camera behind the caster.
local ROLL = math.rad(28)
-- The crescent spans 80 degrees below its middle (its lower tip) and 86
-- above; it starts this far further round than where it lands.
local LOWER_TIP = math.rad(80)
local SWEEP_ARC = math.rad(95)

-- The copies of the crescent mesh: { name, material, colour, opacity,
-- size (on the mesh's proportions, X Y Z), lags (the trailing ghost) }.
local CRESCENT_LAYERS = {
	{ "Ghost", Enum.Material.SmoothPlastic, SLATE, 0.38, Vector3.new(1.02, 1.02, 0.85), true },
	{ "Shell", Enum.Material.Neon, AQUA, 0.28, Vector3.new(1.05, 1.04, 1.35) },
	{ "Body", Enum.Material.Neon, WATER, 0.55, Vector3.one },
	{ "Core", Enum.Material.Neon, FOAM, 0.8, Vector3.new(0.985, 0.97, 0.45) },
}

-- See CastPose's header for the joint directions.
local POSE = {
	-- Blade overhead in the right hand, leaning back into it.
	raise = {
		Waist = rot(10, 0, 0), Neck = rot(8, 0, 0),
		RightShoulder = rot(168, 0, 8), RightElbow = rot(25),
		LeftShoulder = rot(25, 0, -25), LeftElbow = rot(30),
	},
	-- Driven down and through, folded over the cut.
	cut = {
		Waist = rot(-24, 0, 0), Neck = rot(-6, 0, 0),
		RightShoulder = rot(38, 0, 4), RightElbow = rot(4),
		LeftShoulder = rot(-12, 0, -30), LeftElbow = rot(15),
		RightHip = rot(-14), RightKnee = rot(-10), LeftHip = rot(28), LeftKnee = rot(-26),
	},
}
local KEYS = {
	{ at = 0, w = 0, pose = POSE.raise },
	{ at = T.WindUp * 0.7, w = 1, pose = POSE.raise },
	{ at = T.WindUp - 0.02, w = 1, pose = POSE.raise },
	{ at = T.WindUp + T.Sweep, w = 1, pose = POSE.cut },
	{ at = T.WindUp + 0.7, w = 1, pose = POSE.cut },
	{ at = T.WindUp + 1.05, w = 0, pose = POSE.cut },
}

local live = 0

function VFX.preload()
	Water.preload()
end

function VFX.duration()
	return Plan.duration()
end

local emitter = Water.emitter
local scaled = Water.scaled
local easeOut = Water.easeOut
local meshes = Water.meshes
local hide = Water.hide

--[[
	The crescent of water. Returns a function of the cast's time that
	sweeps it down from overhead until its lower tip meets `slam`, holds,
	and lets it fall apart into the splash.
]]
local function crescent(folder, pivot, forward, slam)
	local side = forward:Cross(UP).Unit
	local up = (UP * math.cos(ROLL) + side * math.sin(ROLL)).Unit
	local reach = slam - pivot
	local landed = math.atan2(reach:Dot(up), reach:Dot(forward))
	local radius = math.clamp(reach.Magnitude * 1.03, 7, 14)
	local finalMid = landed + LOWER_TIP
	local layers = meshes(folder, "TideCrescent", CRESCENT_LAYERS)

	local function frame(angle)
		local dir = forward * math.cos(angle) + up * math.sin(angle)
		local normal = -forward * math.sin(angle) + up * math.cos(angle)
		return CFrame.fromMatrix(pivot, dir, normal), dir, normal
	end

	-- Spray off the rim through the sweep: three points on the outer edge.
	local host = Kit.host(folder, "CrescentSpray", CFrame.new(pivot))
	local rims = {}
	for i, offset in ipairs({ -55, -20, 25 }) do
		local a = Kit.attachment(host, CFrame.new(pivot))
		local drop = emitter("Drop", a, {
			Color = Kit.colors(FOAM, AQUA), EmissionDirection = Enum.NormalId.Front, Speed = NumberRange.new(8, 20),
			SpreadAngle = Vector2.new(35, 35), Size = scaled(L.Drop.Size, 0.8, 0.3),
		})
		local arc = emitter("WaterArc", a, {
			Color = Kit.colors(FOAM, AQUA), Size = scaled(L.WaterArc.Size, 0.55 + 0.1 * i, 0.2),
			Lifetime = NumberRange.new(0.25, 0.35),
		})
		rims[i] = { a = a, offset = math.rad(offset), drop = drop, arc = arc }
	end
	local spraying = false

	local from, to = T.WindUp, Plan.impactAt()
	local function midAt(t)
		local k = math.clamp((t - from) / (to - from), 0, 1)
		-- Slow off the top, fastest into the ground.
		local swing = k * k * (1.6 - 0.6 * k)
		local after = math.max(0, t - to)
		return finalMid + SWEEP_ARC * (1 - swing) - math.rad(6) * easeOut(after / 0.4), k
	end

	return function(t)
		if t < from then
			hide(layers)
			return
		end
		local mid, k = midAt(t)
		local after = math.max(0, t - to)
		local hold = 0.07
		local fade = Kit.smooth((after - hold) / 0.35)
		local grow = (0.78 + 0.22 * easeOut(k)) * (1 + 0.08 * fade)
		local appear = math.clamp((t - from) / (T.Sweep * 0.3), 0, 1)
		local sink = UP * (-1.5 * fade)
		for _, layer in ipairs(layers) do
			local spec, part = layer.spec, layer.part
			local angle = mid
			local opacity = spec[4] * appear * (1 - fade)
			local size = spec[5]
			if spec[6] then
				-- The ghost trails a few degrees behind and goes first.
				angle = midAt(t - 0.035)
				opacity = spec[4] * math.clamp((t - from - 0.03) / (T.Sweep * 0.4), 0, 1) * (1 - Kit.smooth((after - 0.02) / 0.2))
			end
			local scale = radius * grow
			local depth = Vector3.new(1, 1, 1 - 0.5 * fade)
			local base = frame(angle) + sink
			part.Size = CRESCENT.size * size * depth * scale
			part.CFrame = base * CFrame.new(CRESCENT.centre * size * scale) * TURN
			part.Transparency = 1 - math.clamp(opacity, 0, 1)
		end

		local sweeping = t >= from and after < 0.05
		if sweeping ~= spraying then
			spraying = sweeping
			for _, rim in ipairs(rims) do
				rim.drop.Rate = if sweeping then 70 else 0
				rim.drop.Enabled = sweeping
				rim.arc.Rate = if sweeping then 22 else 0
				rim.arc.Enabled = sweeping
			end
		end
		if sweeping then
			for _, rim in ipairs(rims) do
				local _, dir = frame(mid + rim.offset)
				local at = pivot + dir * radius * grow
				rim.a.WorldCFrame = CFrame.lookAt(at, at + dir)
			end
		end
	end
end

-- The caster's own client faces the swing and holds still through it.
local function face(scope, character, forward)
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local root = character:FindFirstChild("HumanoidRootPart")
	if not (humanoid and root) then
		return
	end
	root.CFrame = CFrame.lookAt(root.Position, root.Position + forward)
	local autoRotate = humanoid.AutoRotate
	humanoid.AutoRotate = false
	local restored = false
	local function restore()
		if not restored then
			restored = true
			if humanoid.Parent then
				humanoid.AutoRotate = autoRotate
			end
		end
	end
	scope:add(restore)
	scope:delay(Plan.impactAt() + 0.3, restore)
end

function VFX.play(payload, scope)
	if typeof(payload.origin) ~= "CFrame" or typeof(payload.forward) ~= "Vector3" or type(payload.points) ~= "table"
		or type(payload.startedAt) ~= "number" or typeof(payload.points[1]) ~= "Vector3" then
		return false
	end
	for _, point in ipairs(payload.points) do
		if typeof(point) ~= "Vector3" then
			return false
		end
	end
	local total = Plan.duration()
	if workspace:GetServerTimeNow() - payload.startedAt >= total or live >= 4 then
		return false
	end
	live += 1
	scope:add(function()
		live -= 1
	end)
	VFX.preload()

	local forward = Kit.flat(payload.forward)
	local folder = scope:add(Instance.new("Folder"))
	folder.Name = "WaterBlade"
	folder.Parent = workspace
	Pack.endWithCaster(scope, payload.caster)
	CombatCues.cast(payload, scope)

	local character = payload.caster and payload.caster.Character
	local function elapsed()
		return workspace:GetServerTimeNow() - payload.startedAt
	end
	if character then
		CastPose.play(scope, character, KEYS, elapsed)
		if payload.caster == Players.LocalPlayer and elapsed() < T.WindUp then
			face(scope, character, forward)
		end
	end

	local origin = payload.origin.Position
	local slam = payload.points[1]
	local pivot = origin + UP * 2.5 + forward * 3.5
	local sweep = crescent(folder, pivot, forward, slam)

	local poses = {}
	local slamPose, slamLand = Water.splash(folder, slam, {
		scale = 1, born = Plan.impactAt(), puddleLife = total - Plan.impactAt() - 0.05, seed = 17,
	})
	table.insert(poses, slamPose)
	local surges = {}
	for i = 2, #payload.points do
		local pose, land = Water.splash(folder, payload.points[i], { scale = 0.55, born = Plan.surgeAt(i - 1), seed = 17 + i * 13 })
		table.insert(poses, pose)
		surges[i - 1] = land
	end

	-- Water winding round the blade through the wind-up.
	local hand = character and (character:FindFirstChild("RightHand") or character:FindFirstChild("Right Arm"))
	local handAt = if hand then Instance.new("Attachment") else nil
	if handAt then
		handAt.Name = "WaterBladeHand"
		handAt.Parent = hand
		scope:add(handAt)
	else
		handAt = Kit.attachment(Kit.host(folder, "Hand", CFrame.new(pivot + UP * 3)))
	end
	local curl = emitter("WaterArc", handAt, {
		Color = Kit.colors(FOAM, AQUA), Size = scaled(L.WaterArc.Size, 0.45, 0.25), Lifetime = NumberRange.new(0.28, 0.36),
		LockedToPart = true,
	})
	local shed = emitter("Drop", handAt, {
		Color = Kit.colors(FOAM, AQUA), Size = scaled(L.Drop.Size, 0.5, 0.3), Speed = NumberRange.new(2, 6),
		SpreadAngle = Vector2.new(180, 180), Acceleration = Vector3.new(0, -30, 0),
	})
	local handBubbles = emitter("Bubble", handAt, {
		Color = Kit.colors(C.BUBBLE), Size = scaled(L.Bubble.Size, 0.6, 0.4), Speed = NumberRange.new(1, 3),
		SpreadAngle = Vector2.new(180, 180), Lifetime = NumberRange.new(0.9, 1.4),
	})
	local glint = emitter("Sparkle", handAt, { Color = Kit.colors(FOAM), Size = scaled(L.Sparkle.Size, 1.6), Speed = NumberRange.new(0) })

	-- The puddle keeps breathing bubbles while it drains.
	local drainHost = Kit.host(folder, "Drain", CFrame.new(slam + UP * 0.4), Vector3.new(11, 0.2, 11))
	local drainBubbles = emitter("Bubble", drainHost, {
		Color = Kit.colors(C.BUBBLE), EmissionDirection = Enum.NormalId.Top, Size = scaled(L.Bubble.Size, 1.8, 0.45),
		Speed = NumberRange.new(1.5, 4), SpreadAngle = Vector2.new(20, 20),
	})
	local drainGloss = emitter("Gloss", drainHost, {
		Color = Kit.colors(C.GLOSS), EmissionDirection = Enum.NormalId.Top, Size = scaled(L.Gloss.Size, 1.5, 0.4),
		Speed = NumberRange.new(1.5, 3.5), SpreadAngle = Vector2.new(25, 25),
	})

	local timeline = Kit.drive(scope, payload.startedAt, total, function(t)
		sweep(t)
		for _, pose in ipairs(poses) do
			pose(t)
		end
	end, { folder })

	timeline.at(0, function()
		curl.Rate, curl.Enabled = 22, true
		shed.Rate, shed.Enabled = 30, true
		handBubbles.Rate, handBubbles.Enabled = 8, true
	end)
	timeline.at(T.WindUp * 0.6, function()
		glint:Emit(2)
	end)
	timeline.at(T.WindUp, function()
		curl.Enabled, shed.Enabled, handBubbles.Enabled = false, false, false
	end)
	timeline.at(Plan.impactAt(), function()
		slamLand()
		ImpactFX.shake(slam, 0.85, 0.3, 90)
		CombatCues.packet({ ability = payload.ability, event = "strike", position = slam, startedAt = workspace:GetServerTimeNow() })
	end)
	timeline.at(Plan.impactAt() + 0.25, function()
		drainBubbles.Rate, drainBubbles.Enabled = 7, true
		drainGloss.Rate, drainGloss.Enabled = 3, true
	end)
	timeline.at(total - 0.9, function()
		drainBubbles.Enabled, drainGloss.Enabled = false, false
	end)
	for i, land in ipairs(surges) do
		timeline.at(Plan.surgeAt(i), function()
			land()
			CombatCues.packet({
				ability = payload.ability, event = "surge", position = payload.points[i + 1], startedAt = workspace:GetServerTimeNow(),
			})
		end)
	end
	return true
end

return VFX
