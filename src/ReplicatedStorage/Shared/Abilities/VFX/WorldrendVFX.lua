--[[
	Worldrend (Celestial): the caster's half of Signus's second-form beam.

	The beam itself is NOT drawn here. The server's RiftBeam carrier (Phase 2)
	is drawn by SignusVisuals on every client, and the bursts arrive over
	BossEffect as Signus's own, so the player's beam is the boss's beam to the
	last layer. What this adds is the weight around it, on every client near
	enough to see it:

	  charge  the caster winds both hands back to the hip; a dark storm of
	          motes gathers on the hands, violet lightning crackles round them,
	          the world dims and desaturates and a rumble builds
	  fire    IMPACT FRAMES (a white flash, a black slam, white again), a
	          camera punch, a void burst and explosion at the hands, a
	          shockwave at the feet; the caster is thrown back a step
	  beam    the dim lifts to a violet grade and holds while it fires

	The caster's own client also turns the body with the beam and reports the
	mouse (WorldrendAim) a few times a second; the server turns the beam
	after it.
]]
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Lighting = game:GetService("Lighting")
local RS = game:GetService("ReplicatedStorage")

local Plan = require(script.Parent.Parent.WorldrendPlan)
local CastPose = require(script.Parent.CastPose)
local SignusVFX = require(script.Parent.SignusVFX)
local A = require(script.Parent.SignusAssemblies)
local Pack = require(script.Parent.PackAssembly)
local Remotes = require(RS.Shared.Net.Remotes)
local Pointer = require(RS.Shared.UI.Pointer)

local VFX = {}
local T = Plan.Tuning
local rot = CastPose.rot

-- How far from the caster the screen effects (dim, frames, punch) reach.
local SCREEN_REACH = 140
-- Second-form colours: Signus's dusk purple.
local DUSK = { deep = Color3.fromRGB(40, 6, 90), main = Color3.fromRGB(120, 40, 235), hot = Color3.fromRGB(230, 205, 255) }

-- See CastPose's header for the joint directions.
local POSE = {
	-- Wound up: both hands drawn back to the right hip, shoulders turned into
	-- it, leaning over them.
	gather = {
		Waist = rot(12, 34, 0), Neck = rot(-8, -28, 0),
		RightShoulder = rot(-10, 0, 26), RightElbow = rot(70),
		LeftShoulder = rot(48, -55, 0), LeftElbow = rot(95),
	},
	-- Both arms driven out at the beam, palms together, leaning into it.
	fire = {
		Waist = rot(-10, 0, 0), Neck = rot(6, 0, 0),
		RightShoulder = rot(88, 0, -14), RightElbow = rot(6),
		LeftShoulder = rot(88, 0, 14), LeftElbow = rot(6),
	},
}
local KEYS = {
	{ at = 0, w = 0, pose = POSE.gather },
	{ at = 0.3, w = 1, pose = POSE.gather },
	{ at = T.Charge - 0.08, w = 1, pose = POSE.gather },
	{ at = T.Charge + 0.04, w = 1, pose = POSE.fire },
	{ at = Plan.total(), w = 1, pose = POSE.fire },
	{ at = Plan.total() + 0.45, w = 0, pose = POSE.fire },
}

--[[
	Impact frames: { from, to, brightness, contrast, saturation, tint } in
	seconds after the beam fires. Held, not eased - an impact frame reads
	because it cuts.
]]
local FRAMES = {
	{ 0.00, 0.045, 0.22, 1.1, -1, Color3.fromRGB(255, 240, 255) },
	{ 0.045, 0.10, -0.5, 1.8, -1, Color3.fromRGB(200, 150, 255) },
	{ 0.10, 0.14, 0.16, 1.2, -1, Color3.fromRGB(255, 240, 255) },
	{ 0.14, 0.18, -0.35, 1.4, -1, Color3.fromRGB(200, 150, 255) },
}
local FRAMES_END = 0.18
-- The grade the world settles into while the beam fires.
local GRADE = { brightness = -0.06, contrast = 0.18, saturation = -0.25, tint = Color3.fromRGB(232, 220, 255) }

local preloaded = false
function VFX.preload()
	if preloaded then
		return
	end
	preloaded = true
	SignusVFX.preload()
	Pack.preload()
end

function VFX.duration()
	return Plan.duration()
end

local function smooth(t)
	t = math.clamp(t, 0, 1)
	return t * t * (3 - 2 * t)
end

local aimRemote
local function reportAim(point: Vector3)
	if aimRemote then
		aimRemote:FireServer(point)
	end
end

-- The caster's own client: turn the body with the beam, report the mouse,
-- and take the recoil when it fires.
local function steer(scope, payload, character, elapsed)
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local root = character:FindFirstChild("HumanoidRootPart")
	if not (humanoid and root) then
		return
	end
	if not aimRemote then
		task.spawn(function()
			aimRemote = Remotes.wait("WorldrendAim", 5)
		end)
	end
	local carrier = payload.carrier
	local autoRotate = humanoid.AutoRotate
	humanoid.AutoRotate = false
	local restored = false
	local function restore()
		if not restored then
			restored = true
			humanoid.AutoRotate = autoRotate
		end
	end
	scope:add(restore)
	local lastReport = -math.huge
	local connection
	connection = scope:add(RunService.PreSimulation:Connect(function()
		local t = elapsed()
		if t >= Plan.total() or not root.Parent then
			restore()
			connection:Disconnect()
			return
		end
		local now = os.clock()
		if now - lastReport >= T.AimEvery then
			lastReport = now
			reportAim(Pointer.aim())
		end
		-- The beam's own line once the carrier has arrived; the mouse until then.
		local toward
		if carrier and carrier.Parent then
			local target = carrier:GetAttribute("Target")
			toward = if typeof(target) == "Vector3" then target - carrier.Position else nil
		end
		toward = toward or (Pointer.aim() - root.Position)
		local look = Plan.flat(toward)
		root.CFrame = CFrame.lookAt(root.Position, root.Position + look)
		-- The recoil: shoved back for a moment as it fires. Held over a few
		-- frames, since a single impulse is eaten by the ground's friction.
		local shove = t - T.Charge
		if shove >= 0 and shove < T.RecoilTime then
			local speed = T.Recoil * (1 - shove / T.RecoilTime)
			local v = root.AssemblyLinearVelocity
			root.AssemblyLinearVelocity = Vector3.new(-look.X * speed, math.max(v.Y, 0), -look.Z * speed)
		end
	end))
end

-- Everything around the beam, on every client that can see it.
local function weight(scope, payload, character, elapsed)
	local root = character:FindFirstChild("HumanoidRootPart")
	if not root then
		return
	end
	local carrier = payload.carrier
	local function hands(): CFrame
		local at = if carrier and carrier.Parent then carrier.Position else Plan.origin(root.Position, root.CFrame.LookVector)
		local look = Plan.flat(at - root.Position)
		return CFrame.lookAt(at, at + look)
	end
	local reduced = Players.LocalPlayer:GetAttribute("ReducedMotion") == true

	local grade = scope:add(Instance.new("ColorCorrectionEffect"))
	grade.Name = "WorldrendGrade"
	grade.Parent = Lighting

	local storm = A.mount(scope, "Storm", hands(), 0.42, nil, A.Dusk)
	local crackle = Pack.mount(scope, workspace, "LightningSurge", { cframe = hands(), scale = 1.6, tint = DUSK, brightness = 2.5, budget = 60 })
	-- A dark vortex winding up round the caster's feet, torn away when it fires.
	local function feet(): Vector3
		return root.Position - Vector3.yAxis * 2.9
	end
	local vortex = A.mount(scope, "Swirl", CFrame.new(feet()), 0.13, 2.4, A.Dusk)

	local camera = workspace.CurrentCamera
	local punchBase, punchApplied
	scope:add(function()
		if camera and punchApplied and camera.FieldOfView == punchApplied then
			camera.FieldOfView = punchBase
		end
	end)

	local fired, lastRumble = false, -math.huge
	local connection
	connection = scope:add(RunService.RenderStepped:Connect(function()
		local t = elapsed()
		if t >= Plan.total() + 0.6 or not root.Parent then
			grade.Enabled = false
			connection:Disconnect()
			return
		end
		local cam = workspace.CurrentCamera
		local near = if cam then math.clamp(1 - (cam.CFrame.Position - root.Position).Magnitude / SCREEN_REACH, 0, 1) else 0
		local frame = hands()
		local c = smooth(t / T.Charge)

		-- CHARGE: the storm gathers on the hands and the world holds its breath.
		if t < T.Charge then
			storm:set(frame, 0.35 + 0.65 * c, true)
			crackle:place(frame)
			crackle:stream(t > T.Charge * 0.2)
			-- Spinning faster and rising as the charge builds.
			vortex:set(CFrame.new(feet() + Vector3.yAxis * (0.4 + c * 1.2)) * CFrame.Angles(0, -t * (3 + 9 * c), 0), 0.15 + 0.7 * c, false)
			grade.Brightness = -0.22 * c * near
			grade.Contrast = 0.18 * c * near
			grade.Saturation = -0.6 * c * near
			grade.TintColor = Color3.new(1, 1, 1):Lerp(Color3.fromRGB(205, 180, 255), c * near)
			if os.clock() - lastRumble > 0.15 then
				lastRumble = os.clock()
				SignusVFX.rumble(frame.Position, 0.03 + 0.16 * c * c, 0.2)
			end
			return
		end

		-- FIRE: the cut.
		if not fired then
			fired = true
			storm:set(nil, 0, false)
			crackle:stream(false)
			vortex:set(nil, 0, false)
			-- No ImpactViolet here: its rune rings would add circles back.
			A.emit(scope, "VoidBurst", frame, 0.9, 1.2)
			A.explode(scope, frame, 0.9, 1.1, false)
			local feet = CFrame.lookAt(root.Position - Vector3.yAxis * 2.8, root.Position + Vector3.yAxis * 10)
			Pack.mount(scope, workspace, "Impact36", { cframe = feet, scale = 3.2, tint = DUSK, brightness = 2.5 }):burst(1)
			Pack.mount(scope, workspace, "Impact12", { cframe = frame, scale = 2.2, tint = DUSK, brightness = 2.5 }):burst(1)
			SignusVFX.rumble(frame.Position, 0.45, 0.3)
			if cam and near > 0 and not reduced then
				camera = cam
				punchBase = cam.FieldOfView
			end
		end
		local after = t - T.Charge

		-- The camera punches out and settles back.
		if punchBase and camera then
			local kick = if after < 0.05 then after / 0.05 else math.exp(-(after - 0.05) * 9)
			punchApplied = punchBase + T.Punch * kick * near
			camera.FieldOfView = punchApplied
			if after > 0.6 then
				camera.FieldOfView = punchBase
				punchBase, punchApplied = nil, nil
			end
		end

		-- Impact frames, then the grade the beam holds.
		local held
		if after < FRAMES_END and not reduced then
			for _, f in ipairs(FRAMES) do
				if after >= f[1] and after < f[2] then
					held = f
					break
				end
			end
		end
		if held then
			grade.Brightness = held[3] * near
			grade.Contrast = held[4] * near
			grade.Saturation = held[5] * near
			grade.TintColor = Color3.new(1, 1, 1):Lerp(held[6], near)
		else
			local fade = 1 - smooth((t - Plan.total() + 0.1) / 0.5)
			local settle = smooth((after - FRAMES_END) / 0.25)
			local w = near * fade
			grade.Brightness = (-0.22 + (GRADE.brightness + 0.22) * settle) * w
			grade.Contrast = (0.18 + (GRADE.contrast - 0.18) * settle) * w
			grade.Saturation = (-0.6 + (GRADE.saturation + 0.6) * settle) * w
			grade.TintColor = Color3.new(1, 1, 1):Lerp(GRADE.tint, w)
		end
	end))
end

function VFX.play(payload, scope)
	if type(payload.startedAt) ~= "number" or typeof(payload.caster) ~= "Instance" then
		return false
	end
	local function elapsed()
		return workspace:GetServerTimeNow() - payload.startedAt
	end
	if elapsed() >= Plan.duration() then
		return false
	end
	VFX.preload()
	local character = payload.caster.Character
	if not character then
		return false
	end
	CastPose.play(scope, character, KEYS, elapsed)
	weight(scope, payload, character, elapsed)
	if payload.caster == Players.LocalPlayer then
		steer(scope, payload, character, elapsed)
	end
	return true
end

return VFX
