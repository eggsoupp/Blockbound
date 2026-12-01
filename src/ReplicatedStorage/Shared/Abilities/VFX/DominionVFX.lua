--[[
	Dread Dominion (Chaos; saved id RiftMaelstrom), drawn on every client near
	enough to see it. Built after the user's dome reference video:

	  open      the dome punches out of the caster past full size in a white
	            flash and settles; the first black bolt cracks inside it
	  dominion  the dome stands round the caster (and goes where they go): a
	            dark red shell with red lightning crawling over its skin and
	            a glowing rim, a dark floor with a red rim, red lightning
	            crackling inside, black flicks bristling off its skin, and
	            lashes - jagged bolts with a black core in a red halo, some
	            thick and long, some thin - cracking out of it in every
	            direction
	  ticks     each server tick sends a lash into everything it hurt
	  collapse  the shell swells, flashes white-hot and burns off, a ring
	            snaps across the ground and a fan of lashes flies out

	The dome is a hemisphere mesh made in Blender (VfxMeshes.DominionDome):
	a ForceField copy textured with the pack's lightning (ForceField draws a
	texture as a crawling pattern), a dark Neon haze inside it and a Neon
	flash copy. The lashes are chains of beams: an untextured black core
	inside a CrimsonParticles.Beams.Halo glow, re-used from a small pool.
	Everything else is particles.
]]
local Players = game:GetService("Players")
local Lighting = game:GetService("Lighting")
local RS = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Plan = require(script.Parent.Parent.DominionPlan)
local Kit = require(script.Parent.AbilityKit)
local ImpactFX = require(script.Parent.ImpactFX)
local CastPose = require(script.Parent.CastPose)
local Pack = require(script.Parent.PackAssembly)
local Particles = require(script.Parent.CrimsonParticles)
local Meshes = require(script.Parent.VfxMeshes)
local CombatCues = require(RS.Shared.Audio.CombatCues)
local Remotes = require(RS.Shared.Net.Remotes)

local VFX = {}
local T = Plan.Tuning
local L = Particles.Library
local B = Particles.Beams
local rot = CastPose.rot

local CRIMSON = Color3.fromRGB(255, 26, 20)
local HOT = Color3.fromRGB(255, 160, 140)
local SHELL = Color3.fromRGB(255, 40, 34)
local BLOOD = Color3.fromRGB(90, 0, 4)
local PALE = Color3.fromRGB(235, 228, 228)
local UP = Vector3.yAxis
local DOME = Meshes.Shape.DominionDome
local R = T.DomeRadius
-- How far from the caster the dome tints the screen.
local SCREEN_REACH = 110

local POSE = {
	-- Standing tall: chest out, chin up, arms held down and a little back.
	will = {
		Waist = rot(8, 0, 0), Neck = rot(12, 0, 0),
		RightShoulder = rot(-16, 0, 18), RightElbow = rot(12),
		LeftShoulder = rot(-16, 0, -18), LeftElbow = rot(12),
	},
	-- Arms flung wide as the dome bursts.
	burst = {
		Waist = rot(14, 0, 0), Neck = rot(18, 0, 0),
		RightShoulder = rot(18, 0, 78), RightElbow = rot(4),
		LeftShoulder = rot(18, 0, -78), LeftElbow = rot(4),
	},
}
local KEYS = {
	{ at = 0, w = 0, pose = POSE.will },
	{ at = 0.22, w = 1, pose = POSE.will },
	{ at = T.Collapse - 0.06, w = 1, pose = POSE.will },
	{ at = T.Collapse + 0.06, w = 1, pose = POSE.burst },
	{ at = T.Collapse + 0.5, w = 1, pose = POSE.burst },
	{ at = T.Collapse + 0.85, w = 0, pose = POSE.burst },
}

local live = 0
local preloaded = false
local listening = false
local receivers = {}

function VFX.preload()
	Meshes.preload("DominionDome")
	if not listening and RunService:IsRunning() and RunService:IsClient() then
		listening = true
		task.spawn(function()
			local remote = Remotes.wait("AbilityImpact")
			if not remote then
				return
			end
			remote.OnClientEvent:Connect(function(packet)
				if type(packet) == "table" and type(packet.id) == "string" then
					local receive = receivers[packet.id]
					if receive then
						receive(packet)
					end
				end
			end)
		end)
	end
	if preloaded then
		return
	end
	preloaded = true
	local textures = Kit.textures(L)
	for _, id in pairs(B) do
		table.insert(textures, id)
	end
	Kit.preload(textures, {})
end

function VFX.duration()
	return Plan.duration()
end

local function smooth(t)
	t = math.clamp(t, 0, 1)
	return t * t * (3 - 2 * t)
end

-- 0 to 1 with a springy overshoot past 1 before it settles.
local function elastic(t)
	if t <= 0 then
		return 0
	elseif t >= 1 then
		return 1
	end
	return 1 - math.exp(-6 * t) * math.cos(t * 9.5)
end

local function emitter(kind, parent, props)
	return Kit.emitter(L, kind, parent, props)
end

--[[
	A pool of lashes. Each is a chain of up to MAX_LINKS beam pairs; `fire`
	lays one along a jagged path and it fades out on its own.
]]
local MAX_LINKS = 10
local function lashes(folder, count)
	local host = Kit.host(folder, "Lashes", CFrame.new())
	local pool = {}
	for i = 1, count do
		local lash = { points = {}, cores = {}, halos = {}, born = -1, life = 0, links = 0 }
		for k = 0, MAX_LINKS do
			lash.points[k] = Kit.attachment(host)
		end
		for k = 1, MAX_LINKS do
			local a0, a1 = lash.points[k - 1], lash.points[k]
			lash.halos[k] = Kit.beam(host, a0, a1, {
				Texture = B.Halo, TextureMode = Enum.TextureMode.Stretch, TextureLength = 1,
				Segments = 1, FaceCamera = true, LightEmission = 1, Brightness = 2.6,
				Color = Kit.colors(Color3.fromRGB(255, 16, 12)), Transparency = Kit.ns(1), Enabled = false,
			})
			lash.cores[k] = Kit.beam(host, a0, a1, {
				Texture = "", Segments = 1, FaceCamera = true, LightEmission = 0, Brightness = 1,
				Color = Kit.colors(Color3.new(0, 0, 0)), Transparency = Kit.ns(1), Enabled = false, ZOffset = 0.2,
			})
		end
		pool[i] = lash
	end
	local nextIndex = 1
	local self = {}

	-- Lays a lash from `from` to `to`; `thick` 0 (a hair) to 1 (a cable).
	function self.fire(rng, from, to, thick, life)
		local lash = pool[nextIndex]
		nextIndex = nextIndex % #pool + 1
		local span = to - from
		local length = span.Magnitude
		if length < 0.5 then
			return
		end
		local dir = span / length
		local side = dir:Cross(UP)
		side = if side.Magnitude > 0.05 then side.Unit else Vector3.xAxis
		local lift = side:Cross(dir).Unit
		local links = math.clamp(math.floor(length / 6), 4, MAX_LINKS)
		local jag = math.min(length * 0.08, 4.5)
		lash.points[0].WorldPosition = from
		for k = 1, links do
			local along = from + span * (k / links)
			if k < links then
				along += side * rng:NextNumber(-jag, jag) + lift * rng:NextNumber(-jag, jag) * 0.7
			end
			lash.points[k].WorldPosition = along
		end
		local core = 0.18 + 1.25 * thick
		for k = 1, MAX_LINKS do
			local on = k <= links
			local halo, beam = lash.halos[k], lash.cores[k]
			if on then
				local u0, u1 = (k - 1) / links, k / links
				local w0, w1 = core * (1 - 0.65 * u0), core * (1 - 0.65 * u1)
				beam.Width0, beam.Width1 = w0, w1
				halo.Width0, halo.Width1 = w0 * 3.4 + 0.6, w1 * 3.4 + 0.6
				beam.Color = if thick > 0.35 then Kit.colors(Color3.new(0, 0, 0)) else Kit.colors(BLOOD)
			end
		end
		lash.links, lash.born, lash.life = links, os.clock(), life
	end

	-- Fades every live lash by its age.
	function self.step()
		local now = os.clock()
		for _, lash in ipairs(pool) do
			if lash.links > 0 then
				local age = (now - lash.born) / lash.life
				local alpha = if age >= 1 then 0 else 1 - math.max(0, (age - 0.55) / 0.45)
				for k = 1, lash.links do
					Kit.opacity(lash.cores[k], alpha)
					Kit.opacity(lash.halos[k], alpha * 0.9)
				end
				if alpha <= 0 then
					lash.links = 0
				end
			end
		end
	end

	return self
end

function VFX.play(payload, scope)
	if typeof(payload.origin) ~= "CFrame" or typeof(payload.centre) ~= "Vector3" or type(payload.startedAt) ~= "number"
		or type(payload.id) ~= "string" then
		return false
	end
	local total = Plan.duration()
	if workspace:GetServerTimeNow() - payload.startedAt >= total or live >= 3 then
		return false
	end
	live += 1
	scope:add(function()
		live -= 1
		receivers[payload.id] = nil
	end)
	VFX.preload()

	local folder = scope:add(Instance.new("Folder"))
	folder.Name = "DreadDominion"
	folder.Parent = workspace
	Pack.endWithCaster(scope, payload.caster)
	CombatCues.cast(payload, scope)

	local character = payload.caster and payload.caster.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local function elapsed()
		return workspace:GetServerTimeNow() - payload.startedAt
	end
	if character then
		CastPose.play(scope, character, KEYS, elapsed)
	end
	local rng = Random.new(tonumber(payload.seed) or 1)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { folder, character }
	params.RespectCanCollide = true

	local centre = payload.centre
	local function follow()
		if root and root.Parent then
			local hit = workspace:Raycast(root.Position, Vector3.new(0, -14, 0), params)
			local ground = if hit then hit.Position else root.Position - UP * 3
			-- Eased, so a hop or a step down does not jerk the dome.
			centre = centre:Lerp(ground, 0.35)
		end
		return centre
	end

	-- The dome ----------------------------------------------------------------
	local host = Kit.host(folder, "Dome", CFrame.new(centre))
	-- Copies of the Blender dome mesh (VfxMeshes.DominionDome), outside in:
	-- { name, material, texture, colour, radius scale }.
	local SHELLS = {
		-- Red lightning crawling over the skin: ForceField draws its texture
		-- as a moving pattern, brightest at the rim.
		{ "Cracks", Enum.Material.ForceField, Particles.Library.Lightning.Texture, SHELL, 1 },
		-- The dark red air inside.
		{ "Haze", Enum.Material.Neon, "", Color3.fromRGB(90, 0, 4), 0.9 },
		-- The white flash as it swells out and as it bursts.
		{ "Flash", Enum.Material.Neon, "", Color3.fromRGB(255, 210, 200), 1.02 },
	}
	local shells = {}
	for _, spec in ipairs(SHELLS) do
		local part = Meshes.get("DominionDome", spec[2])
		if part then
			part.Name = spec[1]
			part.TextureID = spec[3]
			part.Color = spec[4]
			part.Parent = folder
			shells[spec[1]] = { part = part, scale = spec[5] }
		end
	end
	local function shell(name, at, radius, transparency, color)
		local entry = shells[name]
		if not entry then
			return
		end
		local r = radius * entry.scale
		entry.part.Size = DOME.size * r
		entry.part.CFrame = CFrame.new(at + UP * DOME.ground * r)
		entry.part.Transparency = math.clamp(transparency, 0, 1)
		if color then
			entry.part.Color = color
		end
	end

	local core = Kit.attachment(host, CFrame.new(centre + UP * R * 0.3))
	local fill = emitter("Glow", core, {
		Color = Kit.colors(CRIMSON), Size = Kit.ns(R * 0.55), LockedToPart = true, Brightness = 2,
		Transparency = Kit.curve({ 0, 1 }, { 0.2, 0.6 }, { 0.8, 0.6 }, { 1, 1 }), Lifetime = NumberRange.new(0.8),
	})
	local floor = Kit.attachment(host, CFrame.new(centre + UP * 0.15))
	local dark = emitter("Scorch", floor, {
		LockedToPart = true, Size = Kit.ns(R * 1.1), Lifetime = NumberRange.new(0.9),
		Transparency = Kit.curve({ 0, 1 }, { 0.15, 0.55 }, { 0.85, 0.55 }, { 1, 1 }), Rotation = NumberRange.new(0),
	})
	-- The glowing seam where the dome meets the ground, held while it stands.
	local seam = emitter("Ring", floor, {
		LockedToPart = true, Color = Kit.colors(Color3.fromRGB(255, 50, 36)), LightEmission = 1, Brightness = 3,
		Size = Kit.ns(R * 1.02), Lifetime = NumberRange.new(0.5),
		Transparency = Kit.curve({ 0, 1 }, { 0.2, 0.15 }, { 0.8, 0.15 }, { 1, 1 }),
	})
	local ringPale = emitter("Ring", floor, { Color = Kit.colors(PALE), Size = Kit.curve({ 0, R * 0.4 }, { 1, R * 1.8 }), Lifetime = NumberRange.new(0.45) })
	local ringRed = emitter("Ring", floor, {
		Color = Kit.colors(CRIMSON), LightEmission = 1, Size = Kit.curve({ 0, R * 0.35 }, { 1, R * 1.5 }), Lifetime = NumberRange.new(0.38),
	})

	-- Lightning inside the dome, flicks off its skin.
	local inside = Kit.host(folder, "Inside", CFrame.new(centre + UP * R * 0.32), Vector3.new(R * 1.3, R * 0.6, R * 1.3))
	local crackle = emitter("Lightning", inside, { Color = Kit.colors(Color3.fromRGB(255, 190, 180), CRIMSON), Brightness = 1.6, Size = Kit.curve({ 0, 5 }, { 1, 7 }) })
	local surge = emitter("Surge", inside, { Color = Kit.colors(Color3.fromRGB(255, 190, 180), CRIMSON), Brightness = 1.6, Size = Kit.curve({ 0, 4.5 }, { 1, 6 }) })
	local skin = Kit.host(folder, "Skin", CFrame.new(centre), Vector3.one * R * 2)
	local flicks = emitter("Shard", skin, {
		Shape = Enum.ParticleEmitterShape.Sphere, ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface,
		ShapeInOut = Enum.ParticleEmitterShapeInOut.Outward, Speed = NumberRange.new(5, 12),
		Size = Kit.curve({ 0, 2.4 }, { 1, 0.5 }), Lifetime = NumberRange.new(0.18, 0.32),
	})
	local streams = { { crackle, 70 }, { surge, 45 }, { flicks, 40 } }
	local function stream(on)
		for _, pair in ipairs(streams) do
			pair[1].Rate = if on then pair[2] else 0
			pair[1].Enabled = on
		end
	end

	local bolts = lashes(folder, 20)
	local grade = scope:add(Instance.new("ColorCorrectionEffect"))
	grade.Name = "DreadDominionGrade"
	grade.Parent = Lighting

	-- A lash from somewhere inside the dome out to `to`, or out at random.
	local function lash(to, thick)
		local from = centre + UP * rng:NextNumber(1.5, R * 0.55)
			+ Vector3.new(rng:NextNumber(-1, 1), 0, rng:NextNumber(-1, 1)) * R * 0.25
		if not to then
			local turn = rng:NextNumber(0, math.pi * 2)
			local rise = rng:NextNumber(-0.2, 0.6)
			local reach = if thick > 0.5 then rng:NextNumber(28, 62) else rng:NextNumber(14, 36)
			to = from + Vector3.new(math.cos(turn) * math.cos(rise), math.sin(rise), math.sin(turn) * math.cos(rise)) * reach
		end
		bolts.fire(rng, from, to, thick, rng:NextNumber(0.12, 0.24))
	end

	local function strike(targets, extra, thick)
		for _, at in ipairs(targets or {}) do
			if typeof(at) == "Vector3" then
				lash(at + UP * rng:NextNumber(-0.5, 1.5), thick)
				local spot = Kit.host(folder, "Hit", CFrame.new(at))
				emitter("Lightning", spot, { Color = Kit.colors(HOT, CRIMSON), Size = Kit.ns(5.5) }):Emit(3)
				emitter("Ink", spot, { Size = Kit.ns(5) }):Emit(2)
				scope:delay(0.5, function()
					spot:Destroy()
				end)
			end
		end
		for _ = 1, extra do
			lash(nil, rng:NextNumber(0.4, 1))
		end
	end

	receivers[payload.id] = function(packet)
		CombatCues.packet(packet)
		if packet.event == "pulse" then
			strike(packet.targets, 2, 0.75)
			ImpactFX.shake(centre, 0.35, 0.2, 80)
		elseif packet.event == "collapse" then
			strike(packet.targets, 0, 1)
		end
	end

	local lashDebt = 0
	local last = 0
	local near = Players.LocalPlayer and Players.LocalPlayer.Character
		and Players.LocalPlayer.Character:FindFirstChild("HumanoidRootPart")
	local timeline = Kit.drive(scope, payload.startedAt, total, function(t)
		local dt = math.clamp(t - last, 0, 0.1)
		last = t
		local here = follow()
		host.CFrame = CFrame.new(here)
		inside.CFrame = CFrame.new(here + UP * R * 0.32)

		-- The dome: punches out past full size over Open and settles,
		-- breathes while it stands, swells and burns off at Collapse.
		local open = elastic(t / T.Open)
		local burst = math.clamp((t - T.Collapse) / 0.3, 0, 1)
		local breathe = 1 + 0.015 * math.sin(t * 7)
		local radius = R * math.max(0.05, open) * breathe * (1 + 0.4 * smooth(burst))
		skin.CFrame = CFrame.new(here)
		skin.Size = Vector3.one * radius * 2
		local gone = smooth(burst * 1.4)
		shell("Cracks", here, radius, if t <= 0 then 1 else gone, SHELL:Lerp(HOT, 0.7 * burst))
		shell("Haze", here, radius, 1 - 0.16 * smooth(t / T.Open) * (1 - gone))
		-- A white flash fills the dome as it opens, and again as it bursts.
		local flashOpen = 1 - math.clamp(t / (T.Open * 0.9), 0, 1)
		local flashBurst = if burst > 0 then 1 - burst else 0
		shell("Flash", here, radius, 1 - 0.55 * math.max(flashOpen * flashOpen, flashBurst * flashBurst))

		-- Ambient lashes while the dome stands.
		if t > T.Open * 0.3 and t < T.Collapse then
			lashDebt += dt * T.LashRate
			while lashDebt >= 1 do
				lashDebt -= 1
				lash(nil, if rng:NextNumber() < 0.45 then rng:NextNumber(0.55, 1) else rng:NextNumber(0, 0.3))
			end
		end
		bolts.step()

		-- A faint red cast on the world for those close enough.
		local presence = smooth(t / T.Open) * (1 - smooth((t - T.Collapse) / 0.5))
		local reach = if near and near.Parent then 1 - math.clamp(((near.Position - here).Magnitude - 30) / SCREEN_REACH, 0, 1) else 0
		local amount = presence * reach
		grade.TintColor = Color3.new(1, 1, 1):Lerp(Color3.fromRGB(255, 222, 222), amount)
		grade.Saturation = -0.22 * amount
		grade.Contrast = 0.1 * amount
		grade.Brightness = -0.03 * amount + 0.12 * burst * (1 - burst) * 4 * reach
	end, { folder })

	timeline.at(0, function()
		lash(nil, 1)
	end)
	timeline.at(T.Open * 0.4, function()
		fill.Rate = 3
		fill.Enabled = true
		fill:Emit(1)
		dark.Rate = 2.4
		dark.Enabled = true
		dark:Emit(1)
		seam.Rate = 4
		seam.Enabled = true
		seam:Emit(1)
		stream(true)
	end)
	timeline.at(T.Open, function()
		ringRed:Emit(1)
		ImpactFX.shake(centre, 0.7, 0.35, 90)
		for _ = 1, 4 do
			lash(nil, 1)
		end
	end)
	timeline.at(T.Collapse, function()
		stream(false)
		fill.Enabled, dark.Enabled, seam.Enabled = false, false, false
		ringPale:Emit(1)
		ringRed:Emit(1)
		crackle:Emit(10)
		surge:Emit(8)
		flicks:Emit(40)
		for _ = 1, 14 do
			lash(nil, rng:NextNumber(0.6, 1))
		end
		ImpactFX.shake(centre, 1.3, 0.45, 100)
		ImpactFX.punch(centre, 5, 0.3, 90)
	end)
	timeline.at(T.Collapse + 0.12, function()
		for _ = 1, 6 do
			lash(nil, rng:NextNumber(0.2, 0.8))
		end
	end)
	return true
end

return VFX
