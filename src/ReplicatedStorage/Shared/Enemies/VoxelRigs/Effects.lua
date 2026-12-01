--[[
	VoxelRigs.Effects

	Every visible (and audible) effect of the ten voxel creatures' moves,
	drawn on each client from the server's VoxelRigFX messages
	(ServerScriptService.Creatures.VoxelMoves). Built from complete pack
	assemblies - AbilityVFXLibrary, WeaponShotLibrary, WishVFXLibrary and
	the Signus libraries - through PackAssembly, recoloured per creature;
	ground telegraphs are the pack's magic-circle emitters (SignusFX). No
	visible parts: hosts are invisible.

	Effects[kind](style, ...) - see the handlers at the bottom for each kind's
	arguments. A style picks the assemblies, colours and sounds.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Lighting = game:GetService("Lighting")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Scope = require(Shared.Abilities.AbilityScope)
local Pack = require(Shared.Abilities.VFX.PackAssembly)
local SignusFX = require(Shared.Abilities.VFX.SignusFX)
local CombatAudio = require(Shared.Audio.CombatAudio)
local VfxMeshes = require(Shared.Abilities.VFX.VfxMeshes)
local Player = require(script.Parent.Player)

local Effects = {}

local rgb = Color3.fromRGB
local function tint(deep, main, hot)
	return { deep = deep, main = main, hot = hot }
end

local T = {
	soul = tint(rgb(10, 70, 140), rgb(80, 220, 255), rgb(220, 255, 255)),
	fire = tint(rgb(150, 30, 0), rgb(255, 120, 20), rgb(255, 225, 140)),
	jade = tint(rgb(10, 90, 40), rgb(90, 235, 120), rgb(225, 255, 225)),
	moon = tint(rgb(80, 70, 180), rgb(175, 190, 255), rgb(255, 255, 255)),
	spore = tint(rgb(60, 80, 10), rgb(170, 215, 60), rgb(240, 255, 170)),
	frost = tint(rgb(40, 120, 210), rgb(150, 225, 255), rgb(245, 255, 255)),
	abyss = tint(rgb(30, 10, 80), rgb(120, 70, 220), rgb(110, 255, 230)),
	tide = tint(rgb(10, 60, 120), rgb(60, 170, 230), rgb(220, 250, 255)),
	crystal = tint(rgb(70, 20, 150), rgb(190, 120, 255), rgb(250, 225, 255)),
	ghost = tint(rgb(10, 90, 60), rgb(110, 255, 170), rgb(230, 255, 240)),
	storm = tint(rgb(30, 100, 255), rgb(140, 215, 255), rgb(255, 255, 255)),
	dust = tint(rgb(70, 55, 40), rgb(150, 128, 100), rgb(220, 205, 180)),
	snow = tint(rgb(150, 175, 205), rgb(225, 238, 250), rgb(255, 255, 255)),
	ink = tint(rgb(5, 0, 15), rgb(40, 15, 70), rgb(90, 60, 140)),
	blood = tint(rgb(90, 0, 10), rgb(200, 10, 30), rgb(255, 80, 90)),
	mud = tint(rgb(40, 50, 20), rgb(110, 120, 60), rgb(190, 200, 140)),
	blight = tint(rgb(40, 10, 62), rgb(152, 62, 214), rgb(226, 176, 255)),
	bile = tint(rgb(44, 72, 10), rgb(156, 226, 44), rgb(234, 255, 164)),
	prism = tint(rgb(130, 70, 210), rgb(255, 156, 232), rgb(255, 250, 255)),
	heart = tint(rgb(120, 0, 20), rgb(255, 40, 70), rgb(255, 196, 186)),
	astral = tint(rgb(20, 16, 70), rgb(130, 140, 255), rgb(240, 244, 255)),
	sand = tint(rgb(120, 90, 40), rgb(222, 182, 112), rgb(255, 240, 200)),
	gold = tint(rgb(130, 90, 10), rgb(240, 192, 64), rgb(255, 246, 192)),
	wood = tint(rgb(60, 40, 20), rgb(130, 96, 56), rgb(210, 180, 120)),
}
Effects.Tints = T

local LIBS = {
	A = "AbilityVFXLibrary", W = "WeaponShotLibrary", S = "SignusLibrary",
	E = "SignusEclipseLibrary", G = "WishVFXLibrary",
}

local function template(lib, name)
	local folder = ReplicatedStorage:FindFirstChild(LIBS[lib] or lib)
	return folder and folder:FindFirstChild(name)
end

local stage = workspace:FindFirstChild("VoxelRigFX")
local function folder()
	if not stage or not stage.Parent then
		stage = Instance.new("Folder")
		stage.Name = "VoxelRigFX"
		stage.Parent = workspace
	end
	return stage
end

-- ---------------------------------------------------------------------------
-- Building blocks
-- ---------------------------------------------------------------------------

-- One layer: { lib, name, scale, tint, options }.
local function mount(scope, layer, cframe, size)
	local options = {}
	for k, v in pairs(layer[5] or {}) do options[k] = v end
	options.template = template(layer[1], layer[2])
	options.scale = (layer[3] or 1) * (size or 1)
	options.tint = layer[4]
	options.cframe = cframe
	options.brightness = options.brightness or 2.5
	if not options.template then
		return nil
	end
	local ok, handle = pcall(Pack.mount, scope, folder(), layer[2], options)
	if not ok then
		return nil
	end
	-- Black "core" layers read as holes cut in daylight: dropped where asked.
	if options.noDark then
		for i = #handle.emitters, 1, -1 do
			local e = handle.emitters[i].v
			local c = e.Color.Keypoints[1].Value
			if math.max(c.R, c.G, c.B) < 0.1 then
				e:Destroy()
				table.remove(handle.emitters, i)
			end
		end
	end
	return handle
end

-- Runs every layer of an assembly, whether the pack left it on or not.
local function run(handle, on)
	if not handle then return end
	for _, e in ipairs(handle.emitters) do
		if e.v.Enabled ~= on then e.v.Enabled = on end
	end
	handle:beamsOn(on)
end

local function longest(handle)
	local life = 0
	for _, e in ipairs(handle and handle.emitters or {}) do
		life = math.max(life, e.v.Lifetime.Max / math.max(e.v.TimeScale, 0.05))
	end
	return life
end

-- A scope that cleans itself up `seconds` after it is made.
local function timed(seconds)
	local scope = Scope.new()
	task.delay(seconds, function() scope:destroy() end)
	return scope
end

local function sound(entry, at)
	if entry then
		CombatAudio.play(entry[1], at, entry[2] or 0.6, entry[3] or 1)
	end
end

-- Bursts a list of layers once at `cframe`.
local function burstLayers(layers, cframe, size, strength)
	local scope = Scope.new()
	local life = 0.5
	local pending = {}
	for _, layer in ipairs(layers) do
		local handle = mount(scope, layer, cframe, size)
		if handle then
			table.insert(pending, { handle = handle, layer = layer })
			life = math.max(life, longest(handle) + (layer[7] or 0.25))
		end
	end
	-- One frame after parenting: an Emit on an emitter parented this same
	-- frame can be dropped.
	scope:add(RunService.Heartbeat:Once(function()
		for _, p in ipairs(pending) do
			local handle, layer = p.handle, p.layer
			if layer[6] == "stream" then
				run(handle, true)
				scope:delay(layer[7] or 0.25, function() run(handle, false) end)
			else
				handle:burst((strength or 1) * (layer[6] or 1))
				handle:beamsOn(true)
				scope:delay(0.15, function() handle:beamsOn(false) end)
			end
		end
	end))
	task.delay(life + 0.3, function() scope:destroy() end)
end

-- Where a named socket of a rig is right now, and the part's facing.
local function socketOf(model, rigName, socketName)
	local ok, spec = pcall(require, script.Parent:FindFirstChild(rigName))
	local socket = ok and spec.sockets and spec.sockets[socketName]
	if not socket then
		return model:GetPivot().Position, model:GetPivot().LookVector
	end
	local part = model:FindFirstChild(socket.part)
	local look = if part then part.CFrame.LookVector else model:GetPivot().LookVector
	return Player.socket(model, socket, spec.voxel), look
end

-- Keeps a handle on a socket for `seconds`, streaming.
local function follow(scope, handle, model, rigName, socketName, offset)
	scope:add(RunService.Heartbeat:Connect(function()
		if not model.Parent then
			run(handle, false)
			return
		end
		local at, look = socketOf(model, rigName, socketName)
		handle:place(CFrame.lookAt(at, at + look) * (offset or CFrame.identity))
	end))
end

-- ---------------------------------------------------------------------------
-- Styles
-- ---------------------------------------------------------------------------

local BURSTS = {
	soulHit = { { "E", "ImpactViolet", 0.3, T.soul }, sound = { "magic_warp", 0.45, 1.25 } },
	soulCast = { { "G", "Flash", 0.25, T.soul, { billboard = true } }, sound = { "plasma_cast", 0.55, 0.9 } },
	soulSlam = { { "A", "Rocks", 0.2, T.dust }, { "E", "VoidBurst", 0.25, T.soul }, sound = { "ground_slam", 0.6, 1.1 } },
	quake = { { "A", "Rocks", 0.35, T.dust }, { "A", "SmokePuff", 1.0, T.dust, nil, 4 }, { "A", "Impact1", 0.3, T.fire, { brightness = 1.4 } }, sound = { "ground_slam", 0.9, 0.8 } },
	clang = { { "A", "Impact9", 0.6, T.fire }, sound = { "metal_crash", 0.7, 1 } },
	jadeHit = { { "A", "SlashImpact1", 0.9, T.jade }, sound = { "sword_hit", 0.55, 0.9 } },
	eyespot = { { "G", "Flash", 0.8, T.moon, { billboard = true } }, { "G", "GoldStar", 0.3, T.moon }, { "G", "Twinkles", 0.5, T.moon }, sound = { "sparkle", 0.8, 0.8 } },
	mudQuake = { { "A", "Rocks", 0.35, T.mud }, { "A", "SmokePuff", 1.2, T.mud, nil, 4 }, { "A", "Droplets69", 1.0, T.spore }, sound = { "ground_slam", 0.9, 0.75 } },
	sporePuff = { { "A", "SmokePuff", 1.2, T.spore, nil, 3 }, { "A", "Droplets69", 0.8, T.spore }, sound = { "poof_air", 0.6, 0.8 } },
	frostBite = { { "A", "IceSplash", 0.5 }, { "A", "Impact12", 0.6, T.frost }, sound = { "ice_chunk", 0.7, 1 } },
	snowGust = { { "A", "SmokePuff", 1.6, T.snow, nil, 4 }, { "G", "Twinkles", 0.5, T.frost }, sound = { "heavy_whoosh", 0.8, 0.7 } },
	abyssBite = { { "A", "Impact20", 0.7, T.abyss }, { "A", "Droplets69", 0.8, T.tide }, sound = { "punch_heavy1", 0.7, 0.8 } },
	inkBurst = { { "A", "SmokePuff", 2.0, T.ink, nil, 4 }, { "E", "VoidBurst", 0.35, T.abyss }, sound = { "bass_drop", 0.8, 1 } },
	crystalSnap = { { "A", "SlashImpact3", 0.9, T.crystal }, sound = { "glass_crisp", 0.7, 0.9 } },
	venom = { { "W", "VoidImpact", 0.25, T.crystal }, { "A", "Impact36", 0.6, T.crystal }, sound = { "glass_break1", 0.6, 1.1 } },
	ghostImpact = { { "W", "LanceImpact", 0.45, T.ghost }, sound = { "cine_hit", 0.7, 1 } },
	ghostStomp = { { "A", "Rocks", 0.3, T.dust }, { "A", "SmokePuff", 1.0, T.dust, nil, 4 }, { "E", "ImpactViolet", 0.35, T.ghost }, sound = { "ground_slam", 0.9, 0.85 } },
	thunderclap = { { "W", "ThunderFlash", 0.4, T.storm, { billboard = true } }, { "A", "Impact41", 0.9, T.storm }, sound = { "lightning_close", 0.8, 1 } },
	stormPunch = { { "A", "Impact44", 0.8, T.storm }, sound = { "punch_heavy2", 0.6, 1.1 } },
	-- Crimson (Gorehound, Crimson Thrall, Heartbeast).
	bloodHit = { { "A", "SlashImpact1", 0.8, T.blood }, { "A", "Droplets69", 0.9, T.blood }, sound = { "punch_heavy1", 0.6, 1.1 } },
	bloodRoar = { { "G", "RingBurst", 1.3, T.blood, { billboard = true } }, { "A", "SmokePuff", 1.0, T.blood, nil, 3 }, sound = { "monster_roar", 0.8, 0.9 } },
	fleshSlam = { { "A", "Rocks", 0.35, T.dust }, { "A", "SmokePuff", 1.0, T.blood, nil, 4 }, { "A", "Impact1", 0.35, T.heart, { brightness = 1.4 } }, { "A", "Droplets69", 1.1, T.blood }, sound = { "ground_slam", 0.9, 0.8 } },
	heartPulse = { { "E", "VoidBurst", 0.5, T.heart, { noDark = true } },{ "G", "RingBurst", 2.4, T.heart, { billboard = true }, 1.5 }, { "A", "Droplets69", 1.3, T.blood }, sound = { "bass_drop", 0.9, 0.9 } },
	-- Tundra (Rimeback Yeti, Blizzard Wraith).
	snowBoulder = { { "A", "IceSplash", 0.8 }, { "A", "Rocks", 0.3, T.snow }, { "A", "SmokePuff", 1.3, T.snow, nil, 4 }, sound = { "ice_chunk", 0.9, 0.8 } },
	chestPound = { { "G", "RingBurst", 0.9, T.snow, { billboard = true } }, { "A", "SmokePuff", 0.8, T.snow, nil, 2 }, sound = { "punch_heavy2", 0.8, 0.7 } },
	iceShatter = { { "A", "IceSplash", 0.5 }, { "G", "Twinkles", 0.3, T.frost }, { "A", "Impact12", 0.5, T.frost }, sound = { "glass_break2", 0.6, 1.1 } },
	-- Corruption (Bile Toad, Blight Cultist).
	bileSplash = { { "A", "Droplets69", 1.3, T.bile }, { "A", "SmokePuff", 0.9, T.bile, nil, 3 }, sound = { "slime_pop", 0.8, 0.7 } },
	bileSlam = { { "A", "Droplets69", 1.0, T.bile }, { "A", "SmokePuff", 1.3, T.bile, nil, 4 }, { "A", "Rocks", 0.25, T.mud }, sound = { "ground_slam", 0.8, 1 } },
	curseHit = { { "E", "ImpactViolet", 0.3, T.blight }, { "A", "Droplets69", 0.6, T.blight }, sound = { "magic_warp", 0.55, 0.85 } },
	blightCast = { { "G", "Flash", 0.3, T.blight, { billboard = true } }, { "E", "VoidBurst", 0.2, T.blight }, sound = { "plasma_cast", 0.55, 0.8 } },
	-- Hallow (Starhorn Unicorn).
	prismHit = { { "G", "Flash", 0.45, T.prism, { billboard = true } }, { "G", "Twinkles", 0.4, T.prism }, sound = { "sparkle", 0.7, 1.1 } },
	prismStomp = { { "G", "RingBurst", 1.7, T.prism, { billboard = true }, 1.5 }, { "G", "GoldStar", 0.35, T.prism }, { "G", "Twinkles", 0.6, T.prism }, { "A", "Rocks", 0.2, T.dust }, sound = { "star_impact", 0.8, 1 } },
	-- Lakes in a storm (Voltail Eel).
	voltBite = { { "A", "Impact44", 0.7, T.storm }, { "A", "Droplets69", 0.7, T.tide }, sound = { "zap_quick", 0.7, 0.8 } },
	discharge = { { "W", "ThunderFlash", 0.5, T.storm, { billboard = true } }, { "G", "RingBurst", 1.9, T.storm, { billboard = true }, 1.5 }, { "A", "Impact41", 0.9, T.storm }, sound = { "electric_shock", 0.9, 0.9 } },
	-- Caves (Rockjaw Mole).
	rockHit = { { "A", "Rocks", 0.28, T.dust }, { "A", "Impact9", 0.4, T.dust, { brightness = 1 } }, sound = { "earth_crumble", 0.7, 1 } },
	moleErupt = { { "A", "Rocks", 0.5, T.dust }, { "A", "SmokePuff", 1.5, T.dust, nil, 5 }, { "A", "Impact1", 0.3, T.fire, { brightness = 1.2 } }, sound = { "ground_slam", 1, 0.85 } },
	dirtSpray = { { "A", "Rocks", 0.18, T.dust }, { "A", "SmokePuff", 0.6, T.dust, nil, 2 }, sound = { "earth_crumble", 0.45, 1.2 } },
	-- Second batch of voxel creatures (2026-11-20).
	emberBurst = { { "A", "Impact1", 0.35, T.fire, { brightness = 1.4 } }, { "A", "FireVFX9", 0.4, T.fire }, sound = { "flame_blast1", 0.6, 1.1 } },
	magmaSplash = { { "A", "Droplets69", 1.0, T.fire }, { "A", "FireVFX9", 0.6, T.fire }, { "A", "Rocks", 0.2, T.dust }, sound = { "flame_blast2", 0.7, 0.9 } },
	starBurst = { { "G", "Flash", 0.4, T.astral, { billboard = true } }, { "G", "Twinkles", 0.5, T.astral }, sound = { "magic_warp", 0.6, 1.1 } },
	starNova = { { "G", "RingBurst", 2.0, T.astral, { billboard = true }, 1.5 }, { "G", "GoldStar", 0.35, T.astral }, { "G", "Twinkles", 0.7, T.astral }, sound = { "star_impact", 0.8, 0.9 } },
	lureFlash = { { "G", "Flash", 0.9, T.gold, { billboard = true } }, { "G", "Twinkles", 0.4, T.gold }, sound = { "sparkle", 0.8, 0.7 } },
	strawFlare = { { "A", "FireVFX9", 0.7, T.fire }, { "A", "Rocks", 0.25, T.sand }, { "A", "SmokePuff", 0.9, T.dust, nil, 3 }, sound = { "flame_blast3", 0.8, 0.9 } },
	sandErupt = { { "A", "Rocks", 0.45, T.sand }, { "A", "SmokePuff", 1.6, T.sand, nil, 5 }, sound = { "ground_slam", 1, 0.8 } },
	featherHit = { { "G", "Twinkles", 0.3, T.gold }, { "A", "Impact9", 0.3, T.sand, { brightness = 1 } }, sound = { "swish_rise", 0.5, 1.3 } },
	-- Third batch (2026-11-20): six giants and fourteen small ones.
	rootErupt = { { "A", "Rocks", 0.4, T.wood }, { "A", "SmokePuff", 1.1, T.dust, nil, 4 }, { "G", "Twinkles", 0.35, T.jade }, sound = { "earth_crumble", 0.9, 0.8 } },
	leafBurst = { { "A", "SmokePuff", 1.0, T.jade, nil, 3 }, { "G", "Twinkles", 0.5, T.jade }, { "A", "Rocks", 0.2, T.wood }, sound = { "heavy_whoosh", 0.7, 0.9 } },
	acornBurst = { { "A", "Rocks", 0.3, T.wood }, { "A", "Impact9", 0.45, T.wood, { brightness = 1 } }, { "A", "SmokePuff", 0.9, T.dust, nil, 3 }, sound = { "hit_grenade", 0.6, 1 } },
	holyHit = { { "G", "Flash", 0.5, T.gold, { billboard = true } }, { "W", "LanceImpact", 0.4, T.gold }, sound = { "cine_hit", 0.7, 1.15 } },
	holyGust = { { "G", "RingBurst", 2.2, T.gold, { billboard = true }, 1.5 }, { "A", "SmokePuff", 1.4, T.snow, nil, 4 }, { "G", "Twinkles", 0.6, T.gold }, sound = { "heavy_whoosh", 1, 0.6 } },
	sandRoar = { { "G", "RingBurst", 2.4, T.sand, { billboard = true }, 1.5 }, { "A", "SmokePuff", 1.8, T.sand, nil, 5 }, { "A", "Rocks", 0.35, T.sand }, sound = { "monster_roar", 1, 0.7 } },
	venomBite = { { "A", "SlashImpact1", 0.8, T.bile }, { "A", "Droplets69", 0.8, T.bile }, sound = { "punch_heavy1", 0.6, 1.2 } },
	venomSplash = { { "A", "Droplets69", 1.2, T.bile }, { "A", "SmokePuff", 1.0, T.bile, nil, 3 }, sound = { "slime_pop", 0.8, 0.8 } },
	tailSweep = { { "A", "Droplets69", 1.2, T.tide }, { "A", "SmokePuff", 1.2, T.mud, nil, 4 }, { "A", "Rocks", 0.25, T.mud }, sound = { "heavy_whoosh", 0.9, 0.7 } },
	stingHit = { { "A", "Impact9", 0.3, T.gold, { brightness = 1 } }, { "A", "Droplets69", 0.4, T.bile }, sound = { "knife_hit", 0.5, 1.3 } },
	smallBite = { { "A", "SlashImpact1", 0.45, T.dust }, sound = { "punch_b", 0.45, 1.4 } },
	pixieDust = { { "G", "Flash", 0.5, T.prism, { billboard = true } }, { "G", "Twinkles", 0.6, T.prism }, sound = { "sparkle", 0.7, 1.4 } },
	mothDust = { { "G", "Twinkles", 0.6, T.soul }, { "A", "SmokePuff", 1.0, T.moon, nil, 3 }, sound = { "poof_air", 0.6, 1.1 } },
	snowSlide = { { "A", "SmokePuff", 0.8, T.snow, nil, 3 }, { "G", "Twinkles", 0.25, T.frost }, sound = { "ice_chunk", 0.5, 1.4 } },
}

local CASTS = {
	soul = { layer = { "S", "Orb", 2.5, T.soul, { locked = true, budget = 120 } }, sound = { "magic_cast", 0.5, 1 } },
	soulNova = { layer = { "E", "AuraViolet", 1.4, T.soul, { budget = 300 } }, sound = { "power_up", 0.6, 1 } },
	ember = { layer = { "A", "FlameCore", 0.15, T.fire, { locked = true, budget = 120 } }, sound = { "charge_short", 0.45, 0.8 } },
	brassShield = { layer = { "A", "FireVFX6", 0.6, T.fire, { budget = 80 } }, sound = { "magic_lock", 0.5, 0.7 } },
	furnace = { layer = { "A", "FlameCore", 0.22, T.fire, { locked = true, budget = 200 } }, sound = { "flame_blast1", 0.6, 0.7 } },
	jade = { layer = { "W", "LanceStar", 0.2, T.jade, { locked = true, budget = 80 } }, sound = { "alien_chirp", 0.6, 0.8 } },
	moon = { layer = { "G", "GoldStar", 0.25, T.moon, { budget = 200 } }, sound = { "sparkle", 0.6, 0.7 } },
	spore = { layer = { "A", "Droplets69", 0.8, T.spore, { budget = 60 } }, sound = { "bubbles", 0.6, 0.8 } },
	frost = { layer = { "S", "Orb", 2.0, T.frost, { locked = true, budget = 120 } }, sound = { "charge_short", 0.5, 1.2 } },
	abyss = { layer = { "E", "AuraViolet", 1.8, T.abyss, { budget = 300 } }, sound = { "bubbles", 0.7, 0.6 } },
	crystal = { layer = { "W", "LanceStar", 0.22, T.crystal, { locked = true, budget = 80 } }, sound = { "glass_crisp", 0.5, 1.2 } },
	ghost = { layer = { "A", "FireVFX6", 0.45, T.ghost, { budget = 80 } }, sound = { "monster_roar", 0.6, 0.8 } },
	storm = { layer = { "A", "LightningSurge", 0.2, T.storm, { locked = true, budget = 40 } }, sound = { "electric_hum", 0.6, 1 } },
	stormCall = { layer = { "A", "LightningSurge", 0.3, T.storm, { budget = 60 } }, sound = { "electric_shock", 0.7, 0.8 } },
	blood = { layer = { "E", "AuraViolet", 1.0, T.blood, { budget = 200 } }, sound = { "monster_roar", 0.7, 0.9 } },
	heart = { layer = { "A", "FlameCore", 0.2, T.heart, { locked = true, budget = 150 } }, sound = { "bass_drop", 0.5, 1.2 } },
	blight = { layer = { "S", "Orb", 2.2, T.blight, { locked = true, budget = 120 } }, sound = { "magic_cast", 0.5, 0.85 } },
	bile = { layer = { "A", "Droplets69", 0.7, T.bile, { budget = 60 } }, sound = { "bubbles", 0.7, 0.7 } },
	prism = { layer = { "W", "LanceStar", 0.22, T.prism, { locked = true, budget = 80 } }, sound = { "sparkle", 0.6, 0.9 } },
	snowGrip = { layer = { "A", "SmokeDense", 0.35, T.snow, { budget = 40 } }, sound = { "ice_chunk", 0.5, 0.7 } },
	astral = { layer = { "S", "Orb", 2.2, T.astral, { locked = true, budget = 120 } }, sound = { "magic_cast", 0.5, 1.2 } },
	ember = { layer = { "A", "FlameCore", 0.14, T.fire, { locked = true, budget = 100 } }, sound = { "charge_short", 0.45, 0.9 } },
	lure = { layer = { "G", "GoldStar", 0.2, T.gold, { budget = 120 } }, sound = { "sparkle", 0.6, 0.6 } },
	holy = { layer = { "G", "GoldStar", 0.3, T.gold, { budget = 200 } }, sound = { "orb_chime", 0.6, 0.9 } },
	gaze = { layer = { "S", "Orb", 1.8, T.gold, { locked = true, budget = 120 } }, sound = { "plasma_charged", 0.5, 0.9 } },
	leaf = { layer = { "W", "LanceStar", 0.25, T.jade, { locked = true, budget = 80 } }, sound = { "power_on", 0.5, 0.8 } },
}

local SHOTS = {
	soulBolt = { layer = { "W", "VoidOrb", 0.4, T.soul, { locked = true, budget = 70 } }, sound = { "laser_shot", 0.4, 0.8 } },
	sporePod = { layer = { "A", "BZ1Fireball", 0.3, T.spore, { visible = true, meshTint = T.spore, budget = 120 } }, sound = { "slime_pop", 0.6, 0.7 } },
	stormOrb = { layer = { "A", "LightningSurge", 0.18, T.storm, { locked = true, budget = 40 } }, sound = { "zap_quick", 0.6, 0.8 } },
	bileGlob = { layer = { "A", "BZ1Fireball", 0.28, T.bile, { visible = true, meshTint = T.bile, budget = 120 } }, sound = { "slime_pop", 0.7, 0.6 } },
	curseBolt = { layer = { "W", "VoidOrb", 0.35, T.blight, { locked = true, budget = 70 } }, sound = { "laser_shot", 0.4, 0.7 } },
	starBolt = { layer = { "G", "Comet", 0.22, T.prism, { budget = 80 } }, sound = { "sparkle", 0.6, 1.2 } },
	voltBall = { layer = { "A", "LightningSurge", 0.16, T.storm, { locked = true, budget = 40 } }, sound = { "zap_quick", 0.7, 0.7 } },
	magmaGlob = { layer = { "A", "BZ1Fireball", 0.26, T.fire, { visible = true, meshTint = T.fire, budget = 120 } }, sound = { "flame_blast1", 0.6, 0.7 } },
	emberBolt = { layer = { "A", "FlameCore", 0.12, T.fire, { locked = true, budget = 80 } }, sound = { "flame_blast2", 0.5, 1.2 } },
	-- Blender meshes (VfxMeshes): the thing thrown, with a pack trail.
	crystalShard = {
		mesh = { name = "EnemyIceSpear", length = 2.6, color = rgb(196, 140, 255), material = Enum.Material.Glass, transparency = 0.1 },
		layer = { "G", "Twinkles", 0.18, T.crystal, { budget = 40 } },
		sound = { "glass_crisp", 0.5, 1.1 },
	},
	thornShot = {
		mesh = { name = "EnemyThorn", length = 1.6, color = rgb(120, 170, 70), material = Enum.Material.SmoothPlastic },
		sound = { "swish_rise", 0.4, 1.4 },
	},
	crow = {
		mesh = { name = "EnemyFeather", length = 2.2, color = rgb(26, 24, 30), material = Enum.Material.SmoothPlastic },
		layer = { "A", "SmokeDense", 0.12, T.ink, { budget = 30 } },
		sound = { "heavy_whoosh", 0.4, 1.4 },
	},
	featherShot = {
		mesh = { name = "EnemyFeather", length = 2.2, color = rgb(250, 244, 220), material = Enum.Material.Neon },
		layer = { "G", "Twinkles", 0.15, T.gold, { budget = 30 } },
		sound = { "swish_rise", 0.4, 1.2 },
	},
	iceSpear = {
		mesh = { name = "EnemyIceSpear", length = 2.6, color = rgb(170, 225, 255), material = Enum.Material.Ice, transparency = 0.05 },
		layer = { "G", "Twinkles", 0.18, T.frost, { budget = 40 } },
		sound = { "ice_chunk", 0.5, 1.4 },
	},
	snowBoulder = {
		mesh = { name = "EnemyRockChunk", length = 3.4, color = rgb(232, 240, 250), material = Enum.Material.Snow, spin = 6 },
		layer = { "A", "SmokeDense", 0.3, T.snow, { budget = 40 } },
		sound = { "heavy_whoosh", 0.7, 0.7 },
	},
	rockChunk = {
		mesh = { name = "EnemyRockChunk", length = 2.2, color = rgb(118, 108, 98), material = Enum.Material.Slate, spin = 9 },
		layer = { "A", "SmokeDense", 0.2, T.dust, { budget = 30 } },
		sound = { "heavy_whoosh", 0.6, 0.9 },
	},
	boulder = {
		mesh = { name = "EnemyRockChunk", length = 4.6, color = rgb(100, 96, 92), material = Enum.Material.Slate, spin = 5 },
		layer = { "A", "SmokeDense", 0.35, T.dust, { budget = 40 } },
		sound = { "heavy_whoosh", 0.9, 0.6 },
	},
	javelin = {
		mesh = { name = "EnemyJavelin", length = 5, color = rgb(255, 226, 140), material = Enum.Material.Neon },
		layer = { "G", "Twinkles", 0.22, T.gold, { budget = 50 } },
		sound = { "rail_fire", 0.5, 1.1 },
	},
	acorn = {
		mesh = { name = "EnemyAcorn", length = 1.7, color = rgb(150, 104, 58), material = Enum.Material.Wood, spin = 8 },
		layer = { "A", "SmokeDense", 0.12, T.wood, { budget = 20 } },
		sound = { "swing_air", 0.5, 0.9 },
	},
	pixieBolt = { layer = { "G", "Comet", 0.16, T.prism, { budget = 60 } }, sound = { "sparkle", 0.5, 1.5 } },
	starMote = { layer = { "G", "Comet", 0.18, T.astral, { budget = 60 } }, sound = { "orb_chime", 0.4, 1.4 } },
}

local CIRCLE = {
	soul = T.soul, moon = T.moon, frost = T.frost, storm = T.storm, spore = T.spore,
	ghost = T.ghost, jade = T.jade, crystal = T.crystal, abyss = T.abyss,
	blood = T.blood, heart = T.heart, blight = T.blight, bile = T.bile, prism = T.prism,
	astral = T.astral, sand = T.sand, gold = T.gold, fire = T.fire, wood = T.wood,
}

-- ---------------------------------------------------------------------------
-- Handlers
-- ---------------------------------------------------------------------------

-- One-shot impact: burst(style, position, size)
function Effects.burst(style, position, size)
	local spec = BURSTS[style]
	if not spec then return end
	burstLayers(spec, CFrame.new(position), size or 1)
	sound(spec.sound, position)
end

-- Charge-up glow riding a socket: cast(style, model, rigName, socket, seconds)
function Effects.cast(style, model, rigName, socketName, seconds)
	local spec = CASTS[style]
	if not spec or not model then return end
	local scope = timed(seconds + 1.5)
	local handle = mount(scope, spec.layer, model:GetPivot())
	if not handle then return end
	follow(scope, handle, model, rigName, socketName)
	run(handle, true)
	scope:delay(seconds, function() run(handle, false) end)
	local at = socketOf(model, rigName, socketName)
	sound(spec.sound, at)
end

-- A ground telegraph that holds, then fades: mark(style, position, radius, seconds)
function Effects.mark(style, position, radius, seconds)
	local color = CIRCLE[style] or T.soul
	local scope = timed(seconds + 1.4)
	local host = SignusFX.host(scope, position + Vector3.new(0, 0.25, 0), "VoxelRigMark")
	host.Parent = folder()
	local a = SignusFX.attachment(host)
	local up = { EmissionDirection = Enum.NormalId.Top, Brightness = 1.6, Rate = 2.4, Lifetime = NumberRange.new(0.9) }
	local outer = SignusFX.circle(a, "SigilOrnate", radius * 2.25, color.main, up)
	outer.RotSpeed = NumberRange.new(-30)
	local inner = SignusFX.circle(a, "SigilStar", radius * 1.6, color.hot, up)
	inner.RotSpeed = NumberRange.new(55)
	outer:Emit(1)
	inner:Emit(1)
	scope:delay(seconds, function()
		outer.Enabled = false
		inner.Enabled = false
	end)
	CombatAudio.play("magic_lock", position, 0.35, 1.3)
end

-- A column falling or bursting from the ground: pillar(style, position, radius)
function Effects.pillar(style, position, radius)
	if style == "moon" or style == "holy" then
		local color = if style == "holy" then T.gold else T.moon
		burstLayers({
			{ "G", "Pillar", radius / 2.2, color, { budget = 400 }, "stream", 0.45 },
			{ "G", "RingBurst", radius / 2.5, color, { billboard = true } },
			{ "G", "Twinkles", 0.4, color },
		}, CFrame.new(position), 1)
		CombatAudio.play("star_impact", position, 0.8, 0.9)
	else
		-- Column29 is authored lying along its X axis: stood up here.
		local up, side = Vector3.yAxis, Vector3.xAxis
		local color = T[style] or T.soul
		burstLayers({
			{ "A", "Column29", radius / 8, color, { faceCamera = true, brightness = 2 }, "stream", 0.45 },
		}, CFrame.fromMatrix(position + up * 5, up, side, up:Cross(side)), 1)
		burstLayers({
			{ "E", "VoidBurst", 0.3, color },
			{ "E", "ImpactViolet", 0.35, color },
			{ "A", "Rocks", 0.2, T.dust },
		}, CFrame.new(position), 1)
		CombatAudio.play("blast_short", position, 0.7, 0.9)
	end
end

-- An expanding ring on the ground: ring(style, position, radius)
function Effects.ring(style, position, radius)
	local color = CIRCLE[style] or (if style == "dust" then T.dust else T.soul)
	local layers = {
		{ "G", "RadialBurst", radius / 30, color, { noDark = true }, 1.5 },
		{ "G", "RingBurst", radius / 2.5, color, { billboard = true }, 1.5 },
	}
	if style == "dust" or style == "spore" or style == "ghost" or style == "frost" then
		table.insert(layers, { "A", "SmokePuff", radius / 7, if style == "frost" then T.snow elseif style == "spore" then T.mud else T.dust, nil, 4 })
	end
	burstLayers(layers, CFrame.new(position + Vector3.new(0, 0.5, 0)), 1)
end

-- A crescent cut riding a socket: slash(style, model, rigName, socket, seconds)
function Effects.slash(style, model, rigName, socketName, seconds)
	if not model then return end
	local color = if style == "jadeCross" then T.jade else (T[style] or T.soul)
	local scope = timed(seconds + 0.8)
	local at, look = socketOf(model, rigName, socketName)
	local side = if string.find(socketName, "left") then -1 else 1
	local frame = CFrame.lookAt(at, at + model:GetPivot().LookVector) * CFrame.Angles(0, 0, math.rad(55 * side))
	local handle = mount(scope, { "A", "CrescentSlash", 0.8, color, { visible = true, locked = true, budget = 60 } }, frame)
	if handle then
		run(handle, true)
		local started = os.clock()
		scope:add(RunService.Heartbeat:Connect(function()
			local t = (os.clock() - started) / seconds
			handle:fade(math.clamp(1 - t, 0, 1))
			handle:place(frame * CFrame.new(0, 0, -t * 4))
		end))
		scope:delay(seconds, function() run(handle, false) end)
	end
	CombatAudio.play("sword_swing", at, 0.6, if style == "jadeCross" then 1.2 else 0.8)
end

-- A streaming trail on a socket: trail(style, model, rigName, socket, seconds)
local TRAILS = {
	dust = { { "A", "SmokeDense", 0.5, T.dust, { budget = 60 } } },
	jadeWhirl = { { "W", "LanceStar", 0.16, T.jade, { budget = 120 } } },
	frostTail = { { "A", "SmokeDense", 0.5, T.snow, { budget = 80 } }, { "G", "Twinkles", 0.2, T.frost } },
	ghostCharge = { { "A", "FlameCore", 0.2, T.ghost, { budget = 220 } }, { "A", "FireVFX6", 0.8, T.ghost, { budget = 120 } } },
	prismCharge = { { "G", "Twinkles", 0.35, T.prism, { budget = 120 } }, { "W", "LanceStar", 0.18, T.prism, { budget = 120 } } },
	bloodRush = { { "A", "SmokeDense", 0.35, T.blood, { budget = 60 } }, { "A", "Droplets69", 0.5, T.blood, { budget = 40 } } },
	voltCrackle = { { "A", "LightningSurge", 0.18, T.storm, { budget = 40 } } },
	frostVeil = { { "A", "SmokeDense", 0.45, T.snow, { budget = 60 } }, { "G", "Twinkles", 0.2, T.frost } },
}
function Effects.trail(style, model, rigName, socketName, seconds)
	local layers = TRAILS[style]
	if not layers or not model then return end
	local scope = timed(seconds + 2)
	for _, layer in ipairs(layers) do
		local handle = mount(scope, layer, model:GetPivot())
		if handle then
			follow(scope, handle, model, rigName, socketName)
			run(handle, true)
			scope:delay(seconds, function() run(handle, false) end)
		end
	end
	local at = socketOf(model, rigName, socketName)
	CombatAudio.play(if style == "ghostCharge" then "explosive_whoosh" else "heavy_whoosh", at, 0.7, 0.8)
end

--[[
	A stream poured out of a socket along the model's facing: puffs of the
	style's assembly launched one after another, each flying out to `range`.
	cone(style, model, rigName, socket, range, halfAngle, seconds)
]]
local CONES = {
	fire = { layers = { { "A", "FlameCore", 0.12, T.fire, { budget = 90 } }, { "A", "FireVFX9", 0.5, T.fire, { budget = 60 } } }, every = 0.045, speed = 1, sound = { "flame_blast2", 0.8, 0.8 } },
	gale = { layers = { { "A", "SmokeDense", 0.35, T.moon, { budget = 40 } }, { "G", "Twinkles", 0.15, T.moon } }, every = 0.06, speed = 1.6, sound = { "heavy_whoosh", 0.9, 0.6 } },
	frost = { layers = { { "A", "SmokeDense", 0.6, T.snow, { budget = 50 } }, { "G", "Twinkles", 0.2, T.frost }, { "A", "IceSplash", 0.25 } }, every = 0.05, speed = 1.2, sound = { "air_suction", 0.8, 1.2 } },
	sand = { layers = { { "A", "SmokeDense", 0.55, T.sand, { budget = 50 } }, { "A", "Rocks", 0.12, T.sand } }, every = 0.05, speed = 1.3, sound = { "heavy_whoosh", 0.8, 0.8 } },
	gaze = { layers = { { "W", "LanceStar", 0.16, T.gold, { budget = 60 } }, { "G", "Twinkles", 0.18, T.gold } }, every = 0.035, speed = 2.2, sound = { "plasma_trail", 0.5, 1.1 } },
	bile = { layers = { { "A", "SmokeDense", 0.35, T.bile, { budget = 40 } }, { "A", "Droplets69", 0.35, T.bile } }, every = 0.06, speed = 1.3, sound = { "bubbles", 0.7, 0.8 } },
	ember = { layers = { { "A", "FireVFX9", 0.3, T.fire, { budget = 40 } }, { "A", "SmokeDense", 0.25, T.dust, { budget = 30 } } }, every = 0.06, speed = 1.4, sound = { "flame_blast4", 0.6, 1.2 } },
}
local function pour(style, model, rigName, socketName, range, halfAngle, seconds, useHead)
	local spec = CONES[style]
	if not spec or not model then return end
	local scope = timed(seconds + 2.5)
	local started = os.clock()
	local nextAt = 0
	local flight = 0.55 / spec.speed
	scope:add(RunService.Heartbeat:Connect(function()
		local t = os.clock() - started
		if t > seconds or not model.Parent then return end
		if t < nextAt then return end
		nextAt = t + spec.every
		local at, look = socketOf(model, rigName, socketName)
		local dir = if useHead then (look - Vector3.new(0, 0.3, 0)).Unit else model:GetPivot().LookVector
		local spread = CFrame.Angles(math.rad((math.random() - 0.5) * halfAngle * 0.6), math.rad((math.random() - 0.5) * halfAngle * 1.6), 0)
		dir = (CFrame.lookAt(Vector3.zero, dir) * spread).LookVector
		for i, layer in ipairs(spec.layers) do
			local handle = mount(scope, layer, CFrame.new(at))
			if handle then
				run(handle, true)
				local born = os.clock()
				local link
				link = scope:add(RunService.Heartbeat:Connect(function()
					local a = (os.clock() - born) / flight
					if a >= 1 then
						run(handle, false)
						link:Disconnect()
						return
					end
					local eased = 1 - (1 - a) ^ 2
					handle:place(CFrame.new(at + dir * range * eased) * CFrame.new(0, i * 0.2, 0))
					handle:rescale((layer[3] or 1) * (0.6 + a * 1.4))
				end))
			end
		end
	end))
	local at = socketOf(model, rigName, socketName)
	sound(spec.sound, at)
end

function Effects.cone(style, model, rigName, socketName, range, halfAngle, seconds)
	pour(style, model, rigName, socketName, range, halfAngle, seconds, false)
end

-- Breath follows the head as it sweeps: breath(style, model, rigName, socket, range, seconds)
function Effects.breath(style, model, rigName, socketName, range, seconds)
	pour(style, model, rigName, socketName, range, 22, seconds, true)
end

-- A lingering area: zone(style, center, radius, seconds)
local ZONES = {
	sporeCloud = { { "A", "SmokeDense", 0.25, T.spore, { budget = 40 } }, { "A", "Droplets69", 0.5, T.spore, { budget = 30 } } },
	inkCloud = { { "A", "SmokeDense", 0.25, T.ink, { budget = 40 } }, { "G", "Twinkles", 0.2, T.abyss } },
	ghostFire = { { "A", "FireVFX6", 1.3, T.ghost, { budget = 80 } } },
	cyclone = { { "A", "SmokeDense", 0.25, T.snow, { budget = 40 } }, { "G", "Twinkles", 0.2, T.storm } },
	bilePool = { { "A", "SmokeDense", 0.22, T.bile, { budget = 40 } }, { "A", "Droplets69", 0.45, T.bile, { budget = 30 } } },
	lavaPool = { { "A", "FireVFX9", 0.45, T.fire, { budget = 50 } }, { "A", "SmokeDense", 0.2, T.dust, { budget = 30 } } },
	blightField = { { "A", "SmokeDense", 0.22, T.blight, { budget = 40 } }, { "G", "Twinkles", 0.2, T.blight } },
	frostField = { { "A", "SmokeDense", 0.25, T.snow, { budget = 40 } }, { "G", "Twinkles", 0.25, T.frost, { budget = 30 } } },
	sandVortex = { { "A", "SmokeDense", 0.3, T.sand, { budget = 40 } }, { "A", "Rocks", 0.1, T.sand, { budget = 20 } } },
	glowDust = { { "G", "Twinkles", 0.3, T.soul, { budget = 30 } }, { "A", "SmokeDense", 0.2, T.moon, { budget = 30 } } },
}
-- The rim each zone draws on the ground.
local ZONE_RIM = {
	sporeCloud = T.spore, inkCloud = T.abyss, ghostFire = T.ghost, bilePool = T.bile, lavaPool = T.fire,
	blightField = T.blight, frostField = T.frost, sandVortex = T.sand, glowDust = T.soul,
}
function Effects.zone(style, center, radius, seconds)
	local layers = ZONES[style]
	if not layers then return end
	local scope = timed(seconds + 3)
	-- A ring of hosts round the edge and one in the middle, so a wide area
	-- is filled without one huge emitter.
	local points = { center }
	local count = math.clamp(math.floor(radius / 2.5), 4, 10)
	for i = 1, count do
		local a = i / count * math.pi * 2
		table.insert(points, center + Vector3.new(math.cos(a), 0, math.sin(a)) * radius * 0.75)
	end
	for _, p in ipairs(points) do
		for _, layer in ipairs(layers) do
			local handle = mount(scope, layer, CFrame.new(p + Vector3.new(0, 1, 0)), 1)
			if handle then
				run(handle, true)
				scope:delay(seconds, function() run(handle, false) end)
			end
		end
	end
	local color = ZONE_RIM[style] or T.storm
	local host = SignusFX.host(scope, center + Vector3.new(0, 0.25, 0), "VoxelRigZone")
	host.Parent = folder()
	local ring = SignusFX.circle(SignusFX.attachment(host), "CoronaRing", radius * 2.2, color.main, {
		EmissionDirection = Enum.NormalId.Top, Orientation = Enum.ParticleOrientation.VelocityPerpendicular,
		Brightness = 1.2, Rate = 2, Lifetime = NumberRange.new(0.9),
	})
	ring:Emit(1)
	scope:delay(seconds, function() ring.Enabled = false end)
	CombatAudio.play(if style == "ghostFire" then "flame_blast3" elseif style == "cyclone" then "air_suction" else "bubbles", center, 0.6, 0.8)
end

-- Projectiles: shot(style, id, origin, velocity, gravity), shotEnd(style, id, at)
local shots = {}
function Effects.shot(style, id, origin, velocity, gravity)
	local spec = SHOTS[style]
	if not spec then return end
	local scope = timed(6)
	local handle = spec.layer and mount(scope, spec.layer, CFrame.new(origin))
	-- A thrown object (a Blender mesh from VfxMeshes): the one visible part,
	-- sized by its longest side and tinted whole.
	local body = nil
	if spec.mesh then
		local m = spec.mesh
		body = VfxMeshes.get(m.name, m.material)
		if body then
			local shape = VfxMeshes.Shape[m.name].size
			body.Size = shape * (m.length / math.max(shape.X, shape.Y, shape.Z))
			body.Color = m.color
			body.Transparency = m.transparency or 0
			body.CastShadow = true
			body.Parent = folder()
			scope:add(body)
		end
	end
	if not handle and not body then return end
	if handle then run(handle, true) end
	local started = os.clock()
	local spinAxis = Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5).Unit
	shots[id] = { scope = scope, handle = handle, body = body }
	scope:add(RunService.Heartbeat:Connect(function()
		local t = os.clock() - started
		local point = origin + velocity * t + Vector3.new(0, -0.5 * gravity * t * t, 0)
		local vel = velocity + Vector3.new(0, -gravity * t, 0)
		local frame = CFrame.lookAt(point, point + vel)
		if handle then handle:place(frame) end
		if body and body.Parent then
			local spin = spec.mesh.spin
			body.CFrame = if spin then frame * CFrame.fromAxisAngle(spinAxis, t * spin) else frame
		end
	end))
	sound(spec.sound, origin)
end
function Effects.shotEnd(style, id, at)
	local shot = shots[id]
	shots[id] = nil
	if shot then
		if shot.handle then
			run(shot.handle, false)
			shot.handle:fade(0)
		end
		if shot.body then
			shot.body:Destroy()
		end
		task.delay(1.5, function() shot.scope:destroy() end)
	end
end

-- Builds the Blender projectile meshes ahead of the first throw.
VfxMeshes.preload("EnemyIceSpear", "EnemyRockChunk", "EnemyFeather", "EnemyThorn", "EnemyJavelin", "EnemyAcorn")

-- Ice falling on a spot: fall(style, position)
function Effects.fall(style, position)
	local scope = timed(3)
	local from = position + Vector3.new(math.random() * 4 - 2, 28, math.random() * 4 - 2)
	local color = T[style] or T.frost
	local handle = mount(scope, { "G", "Comet", 0.35, color, { budget = 80 } }, CFrame.new(from))
	if handle then
		run(handle, true)
		local started = os.clock()
		local link
		link = scope:add(RunService.Heartbeat:Connect(function()
			local a = math.clamp((os.clock() - started) / 0.32, 0, 1)
			local p = from:Lerp(position, a * a)
			handle:place(CFrame.lookAt(p, position))
			if a >= 1 then
				link:Disconnect()
				run(handle, false)
				if color == T.frost then
					burstLayers({ { "A", "IceSplash", 0.6 }, { "A", "Rocks", 0.15, T.frost }, { "G", "Twinkles", 0.2, T.frost } }, CFrame.new(position), 1)
				else
					burstLayers({ { "G", "RingBurst", 1.2, color, { billboard = true } }, { "A", "Rocks", 0.2, T.dust }, { "G", "Twinkles", 0.4, color } }, CFrame.new(position), 1)
				end
				CombatAudio.play("glass_break2", position, 0.6, 0.9)
			end
		end))
	end
end

-- A crushing wave along a line: wave(style, a, b)
function Effects.wave(style, a, b)
	local steps = 5
	for i = 0, steps do
		task.delay(i * 0.04, function()
			local p = a:Lerp(b, i / steps)
			burstLayers({ { "A", "Droplets69", 1.0, T.tide }, { "A", "Impact20", 0.6, T.abyss } }, CFrame.new(p), 1)
		end)
	end
	burstLayers({ { "G", "RingBurst", 1.6, T.tide, { billboard = true }, 1.5 } }, CFrame.new(b), 1)
	CombatAudio.play("ground_slam", b, 0.8, 1.2)
	CombatAudio.play("water_walk", b, 0.8, 0.7)
end

-- A tentacle lash: a beam streaking from `from` to `to`: lash(style, from, to)
function Effects.lash(style, from, to)
	local scope = timed(1.5)
	local color = T[style] or T.abyss
	local handle = mount(scope, { "A", "KiBlast2", 0.3, color, { faceCamera = true } }, CFrame.new(to))
	if handle then
		handle:stretch(to, from)
		handle:taper(0.4)
		run(handle, true)
		scope:delay(0.22, function() run(handle, false) end)
	end
	local drops = if color == T.abyss then T.tide else color
	for i = 1, 4 do
		task.delay(i * 0.03, function()
			burstLayers({ { "A", "Droplets69", 0.7, drops } }, CFrame.new(from:Lerp(to, i / 4)), 1)
		end)
	end
	CombatAudio.play("swish_rise", from, 0.8, 0.8)
end

-- Crystals erupting from the ground: spike(style, position, radius)
function Effects.spike(style, position, radius)
	local color = T[style] or T.crystal
	burstLayers({
		{ "G", "Spikes", radius / 14, color },
		{ "A", "Rocks", 0.2, color },
		{ "W", "VoidImpact", 0.15, color, { brightness = 1.2 } },
	}, CFrame.new(position), 1)
	CombatAudio.play("glass_break1", position, 0.6, 0.8 + math.random() * 0.2)
	CombatAudio.play("earth_crumble", position, 0.4, 1.1)
end

-- A broad flat cut in front of a point: arc(style, position, look, reach)
function Effects.arc(style, position, look, reach)
	local scope = timed(1.6)
	local frame = CFrame.lookAt(position, position + look) * CFrame.Angles(0, 0, math.rad(90))
	local handle = mount(scope, { "A", "CrescentSlash", reach / 14, T[style] or T.ghost, { visible = true, budget = 80 } }, frame * CFrame.new(0, 0, -reach * 0.35))
	if handle then
		run(handle, true)
		local started = os.clock()
		scope:add(RunService.Heartbeat:Connect(function()
			local t = math.clamp((os.clock() - started) / 0.35, 0, 1)
			handle:fade(1 - t)
			handle:place(frame * CFrame.new(0, 0, -reach * (0.35 + t * 0.3)))
		end))
		scope:delay(0.3, function() run(handle, false) end)
	end
	CombatAudio.play("sword_swing", position, 0.8, 0.7)
end

-- Lightning on a spot: bolt(style, position)
function Effects.bolt(style, position)
	local scope = timed(2)
	pcall(Pack.bolt, scope, folder(), position, { scale = 0.6, tint = T.storm, height = 14, width = 3, duration = 0.3 })
	burstLayers({ { "W", "ThunderFlash", 0.35, T.storm, { billboard = true } }, { "A", "Rocks", 0.15, T.dust } }, CFrame.new(position), 1)
	CombatAudio.play("lightning_close", position, 0.8, 0.9 + math.random() * 0.2)
end

-- Something working on a player: afflict(character, style, seconds)
local AFFLICT = {
	bleed = { "A", "Droplets69", 0.3, T.blood, { budget = 20 } },
	poison = { "A", "Droplets69", 0.3, T.spore, { budget = 20 } },
	bile = { "A", "Droplets69", 0.3, T.bile, { budget = 20 } },
	curse = { "A", "Droplets69", 0.3, T.blight, { budget = 20 } },
	chill = { "G", "Twinkles", 0.15, T.frost, { budget = 20 } },
	burn = { "A", "FireVFX9", 0.2, T.fire, { budget = 20 } },
	venom = { "A", "Droplets69", 0.3, T.crystal, { budget = 20 } },
}
function Effects.afflict(character, style, seconds)
	local layer = AFFLICT[style]
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not layer or not root then return end
	local scope = timed(seconds + 1.5)
	local handle = mount(scope, layer, root.CFrame)
	if handle then
		run(handle, true)
		scope:add(RunService.Heartbeat:Connect(function()
			if root.Parent then handle:place(root.CFrame) end
		end))
		scope:delay(seconds, function() run(handle, false) end)
	end
end

-- ---------------------------------------------------------------------------
-- Things done to the local player and their view
-- ---------------------------------------------------------------------------

local function localRoot()
	local character = Players.LocalPlayer.Character
	return character and character:FindFirstChild("HumanoidRootPart"), character and character:FindFirstChildOfClass("Humanoid")
end

-- Pushed: knock(velocity)
function Effects.knock(velocity)
	local root, humanoid = localRoot()
	if not root or not humanoid or humanoid.Health <= 0 then return end
	if velocity.Y > 5 then
		humanoid:ChangeState(Enum.HumanoidStateType.Jumping)
	end
	root.AssemblyLinearVelocity = velocity
	task.defer(function()
		if root.Parent then root.AssemblyLinearVelocity = velocity end
	end)
end

-- The camera shakes for anyone near: shake(position, strength, radius)
local shaking = 0
function Effects.shake(position, strength, radius)
	local root, humanoid = localRoot()
	if not root or not humanoid then return end
	local near = 1 - (root.Position - position).Magnitude / radius
	if near <= 0 then return end
	local amount = strength * near
	local token = os.clock()
	shaking = token
	local started = os.clock()
	local link
	link = RunService.RenderStepped:Connect(function()
		local t = os.clock() - started
		if t > 0.4 or shaking ~= token then
			link:Disconnect()
			if shaking == token then humanoid.CameraOffset = Vector3.zero end
			return
		end
		local decay = (1 - t / 0.4) * amount
		humanoid.CameraOffset = Vector3.new(math.sin(t * 73) * decay, math.sin(t * 97) * decay * 0.7, 0)
	end)
end

local function grade(name, props, seconds)
	local effect = Lighting:FindFirstChild(name)
	if not effect then
		effect = Instance.new("ColorCorrectionEffect")
		effect.Name = name
		effect.Parent = Lighting
	end
	for k, v in pairs(props) do effect[k] = v end
	TweenService:Create(effect, TweenInfo.new(seconds, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
		Brightness = 0, Contrast = 0, Saturation = 0, TintColor = Color3.new(1, 1, 1),
	}):Play()
end

-- Dazzled by the eyespots: dazzle(seconds)
function Effects.dazzle(seconds)
	grade("VoxelRigDazzle", { Brightness = 0.7, Contrast = -0.4, Saturation = -0.3, TintColor = rgb(255, 245, 220) }, seconds)
end

-- Inked: ink(seconds)
function Effects.ink(seconds)
	grade("VoxelRigInk", { Brightness = -0.45, Contrast = 0.2, Saturation = -0.6, TintColor = rgb(150, 120, 200) }, seconds)
end

-- For tuning live from a client execute.
Effects.Styles = { bursts = BURSTS, casts = CASTS, shots = SHOTS, trails = TRAILS, cones = CONES, zones = ZONES, afflict = AFFLICT }

return Effects
