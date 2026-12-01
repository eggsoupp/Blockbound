--[[
	AccessoryFX

	Everything accessories show, for every player's accessories. The server
	(Accessories.AccessoryService) decides; this only draws.

	LASTING, from attributes:
	  player    GearLight   a light carried at the chest (radius in studs)
	  character AccOrbit    "Style:count:radius;..." blades or orbs circling,
	                        placed by Shared.Accessories.AccessoryOrbit on the
	                        shared clock, so they are where the server hits
	            AccAura     "style:radius;..." spores, cursed flame or embers
	            AccSpirit   "spirit;dragon" companions beside you
	            AccWard     true while a ward is charged: a forcefield orb

	MOMENTS, from the AccessoryFX remote: (kind, ...).

	WHAT IT IS DRAWN WITH
	Complete SoulShroud pieces from ReplicatedStorage.AccessoryVFXLibrary
	(assets/vfx-library; its .sources.json says which pack piece each one
	is), mounted through Shared.Abilities.VFX.PackAssembly like the ability
	effects. Voxel art is built here or borrowed from the game: the orbiting
	swords are pixel-art blocks (SWORD), the spirit dragon is the pack's head
	leading a voxel body, the Bottled Spirit is the Ghost enemy, and bees
	are the Bumblebee, all shrunk.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Debris = game:GetService("Debris")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared:WaitForChild("Net"):WaitForChild("Remotes"))
local AccessoryOrbit = require(Shared:WaitForChild("Accessories"):WaitForChild("AccessoryOrbit"))
local Scope = require(Shared:WaitForChild("Abilities"):WaitForChild("AbilityScope"))
local Pack = require(Shared.Abilities:WaitForChild("VFX"):WaitForChild("PackAssembly"))

local library = ReplicatedStorage:WaitForChild("AccessoryVFXLibrary", 20)
local FX = Remotes.wait("AccessoryFX")

local folder = Instance.new("Folder")
folder.Name = "AccessoryFX"
folder.Parent = workspace

local camera = workspace.CurrentCamera
local DRAW_RANGE = 260 -- studs from the camera past which moments are skipped

local function near(position: Vector3): boolean
	return (camera.CFrame.Position - position).Magnitude < DRAW_RANGE
end

local function tint(main, deep, hot)
	return { main = main, deep = deep or main:Lerp(Color3.new(), 0.6), hot = hot or main:Lerp(Color3.new(1, 1, 1), 0.7) }
end

local TINT = {
	poison = tint(Color3.fromRGB(110, 230, 70)),
	spore = tint(Color3.fromRGB(110, 220, 180)),
	gold = tint(Color3.fromRGB(255, 205, 70)),
	blood = tint(Color3.fromRGB(200, 20, 35)),
	frost = tint(Color3.fromRGB(120, 210, 255)),
	prism = tint(Color3.fromRGB(235, 130, 255)),
	thorn = tint(Color3.fromRGB(120, 190, 70), Color3.fromRGB(50, 70, 20)),
	mint = tint(Color3.fromRGB(130, 255, 220)),
	heal = tint(Color3.fromRGB(150, 255, 120)),
	cursed = tint(Color3.fromRGB(120, 255, 50), Color3.fromRGB(20, 70, 10), Color3.fromRGB(225, 255, 190)),
	ember = tint(Color3.fromRGB(255, 120, 30), Color3.fromRGB(90, 25, 5), Color3.fromRGB(255, 230, 150)),
}

-- ---------------------------------------------------------------------------
-- Mounting pack pieces
-- ---------------------------------------------------------------------------

--[[
	A piece in a scope of its own. `scale` is relative to the piece as
	authored; options pass straight to PackAssembly.mount (tint, visible,
	budget...). With `life`, the scope ends itself after that many seconds.
]]
local function mount(name, cframe, scale, options, life)
	local scope = Scope.new()
	options = table.clone(options or {})
	options.template = library and library:FindFirstChild(name)
	options.cframe = cframe
	options.scale = scale or 1
	local handle = Pack.mount(scope, folder, name, options)
	if life then
		task.delay(life, function()
			scope:destroy()
		end)
	end
	return handle, scope
end

-- One shot of a piece at a point.
local function burst(name, position, scale, options, strength, life)
	local handle = mount(name, CFrame.new(position), scale, options, life or 2.5)
	handle:burst(strength or 1)
	return handle
end

-- A piece run for `seconds` then left to finish: for pieces authored as
-- streams (lightning strikes, flashes) a single burst reads as nothing.
local function flare(name, cframe, scale, options, seconds, life)
	local handle, scope = mount(name, cframe, scale, options, life or (seconds + 2))
	handle:stream(true)
	handle:beamsOn(true)
	scope:delay(seconds, function()
		handle:stream(false)
		handle:beamsOn(false)
	end)
	return handle
end

-- The pack's ice meshes are matte blue and read as rock at night; drawn
-- here as clear, pale ice.
local function iceLook(handle)
	for _, mesh in ipairs(handle.meshes) do
		mesh.v.Material = Enum.Material.Glass
		mesh.v.Color = Color3.fromRGB(170, 225, 255)
		mesh.alpha = 0.35
		mesh.v.Transparency = 0.35
	end
end

-- A mesh piece (ice, orb) that appears, holds, and fades.
local function solid(name, cframe, scale, options, hold, fadeTime)
	options = table.clone(options or {})
	options.visible = true
	local handle, scope = mount(name, cframe, scale, options, hold + fadeTime + 0.5)
	if name:sub(1, 3) == "Ice" then
		iceLook(handle)
	end
	handle:stream(true)
	scope:delay(hold, function()
		handle:stream(false)
		local started = os.clock()
		scope:add(RunService.Heartbeat:Connect(function()
			handle:fade(1 - math.clamp((os.clock() - started) / fadeTime, 0, 1))
		end))
	end)
	return handle
end

-- A word that floats up off a spot.
local function word(position, text, color)
	local anchor = Instance.new("Part")
	anchor.Anchored, anchor.CanCollide, anchor.CanQuery, anchor.CanTouch = true, false, false, false
	anchor.Transparency = 1
	anchor.Size = Vector3.one * 0.2
	anchor.CFrame = CFrame.new(position + Vector3.new(0, 3, 0))
	anchor.Parent = folder
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromOffset(150, 30)
	gui.LightInfluence = 0
	gui.Parent = anchor
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.Arcade
	label.TextScaled = true
	label.Text = text
	label.TextColor3 = color
	label.TextStrokeTransparency = 0.2
	label.Parent = gui
	TweenService:Create(anchor, TweenInfo.new(0.9, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		CFrame = anchor.CFrame + Vector3.new(0, 3, 0),
	}):Play()
	TweenService:Create(label, TweenInfo.new(0.9, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
		TextTransparency = 1,
		TextStrokeTransparency = 1,
	}):Play()
	Debris:AddItem(anchor, 1)
end

local function rootOf(model)
	if typeof(model) ~= "Instance" or not model.Parent then
		return nil
	end
	return model:FindFirstChild("HumanoidRootPart") or model.PrimaryPart or model:FindFirstChildWhichIsA("BasePart", true)
end

local function centreOf(model)
	if typeof(model) ~= "Instance" or not model.Parent then
		return nil
	end
	local ok, cframe, size = pcall(model.GetBoundingBox, model)
	if ok then
		return cframe.Position, size
	end
	return nil
end

-- A pack piece carried from one point to another, then `arrive()`.
local function fly(name, from, to, seconds, scale, options, arrive)
	local handle, scope = mount(name, CFrame.lookAt(from, to), scale, options, seconds + 2)
	handle:stream(true)
	handle:beamsOn(true)
	local started = os.clock()
	local connection
	connection = scope:add(RunService.Heartbeat:Connect(function()
		local t = math.clamp((os.clock() - started) / seconds, 0, 1)
		local at = from:Lerp(to, t * t)
		handle:place(CFrame.lookAt(at, to + (to - from).Unit * 0.01))
		if t >= 1 then
			connection:Disconnect()
			handle:stream(false)
			handle:beamsOn(false)
			if arrive then
				arrive()
			end
		end
	end))
end

-- ---------------------------------------------------------------------------
-- Afflictions and freezing: a tint over the enemy and a piece that rides it
-- ---------------------------------------------------------------------------

local AFFLICT = {
	poison = { fill = Color3.fromRGB(110, 230, 70), piece = "HealAura", tint = TINT.poison, scale = 0.7 },
	burn = { fill = Color3.fromRGB(255, 130, 40), piece = "FireOrange", tint = TINT.ember, scale = 0.5 },
	cursed = { fill = Color3.fromRGB(130, 255, 60), piece = "FireGreen", tint = TINT.cursed, scale = 0.5 },
	bleed = { fill = Color3.fromRGB(200, 20, 30), piece = "Spikes", tint = TINT.blood, scale = 0.35, pulse = true },
}

local marks = {} -- model -> the live mark (one at a time per enemy)

local function mark(model, fill, look, seconds)
	local centre, size = centreOf(model)
	if not centre or not near(centre) then
		return
	end
	local current = marks[model]
	if current then
		current:destroy()
	end
	local scope = Scope.new()
	local highlight = scope:add(Instance.new("Highlight"))
	highlight.FillColor = fill
	highlight.FillTransparency = 0.55
	highlight.OutlineTransparency = 1
	highlight.DepthMode = Enum.HighlightDepthMode.Occluded
	highlight.Adornee = model
	highlight.Parent = model
	if look then
		local scale = look.scale * math.clamp(size.Magnitude / 6, 0.6, 2)
		local handle = Pack.mount(scope, folder, look.piece, {
			template = library and library:FindFirstChild(look.piece),
			scale = scale, tint = look.tint, budget = 40, cframe = CFrame.new(centre),
		})
		if look.pulse then
			scope:spawn(function()
				while not scope:isDead() do
					handle:burst(0.5)
					task.wait(0.5)
				end
			end)
		else
			handle:stream(true)
		end
		scope:add(RunService.Heartbeat:Connect(function()
			local now = centreOf(model)
			if now then
				handle:place(CFrame.new(now))
			end
		end))
	end
	marks[model] = scope
	task.delay(seconds, function()
		if marks[model] == scope then
			marks[model] = nil
		end
		scope:destroy()
	end)
	scope:add(model.Destroying:Connect(function()
		scope:destroy()
	end))
end

-- ---------------------------------------------------------------------------
-- Moments
-- ---------------------------------------------------------------------------

local Moments = {}

function Moments.afflict(model, style, seconds)
	local look = AFFLICT[style] or AFFLICT.poison
	mark(model, look.fill, look, seconds)
end

function Moments.freeze(model, seconds)
	local centre, size = centreOf(model)
	if not centre or not near(centre) then
		return
	end
	mark(model, Color3.fromRGB(150, 220, 255), nil, seconds)
	-- Encased: the crystal cluster sized to the creature.
	local scale = math.clamp(size.Magnitude * 1.15 / 40, 0.08, 0.5)
	solid("IceCrystal", CFrame.new(centre - Vector3.new(0, size.Y * 0.35, 0)) * CFrame.Angles(0, math.random() * 6.28, 0), scale, nil, seconds, 0.35)
	burst("GoldSparks", centre, 0.6, { tint = TINT.frost }, 0.8)
end

function Moments.chain(style, points)
	if not near(points[1]) then
		return
	end
	for i = 1, #points - 1 do
		local from, to = points[i], points[i + 1]
		if style == "prism" then
			fly("CometBlue", from, to, 0.15, 0.5, { tint = TINT.prism }, function()
				burst("PrismBurst", to, 0.45, nil, 0.8)
			end)
		else
			fly("CometBlue", from, to, 0.12, 0.45, nil, function()
				flare("Strike", CFrame.new(to + Vector3.new(0, 2, 0)), 0.6, nil, 0.15)
				burst("Crackle", to, 0.5, nil, 0.8)
			end)
		end
	end
end

function Moments.explode(style, position, radius)
	if not near(position) then
		return
	end
	if style == "blood" then
		burst("Spikes", position, radius / 9, { tint = TINT.blood }, 1.2)
	else
		flare("Explosion", CFrame.new(position), radius / 12, nil, 0.12, 2)
	end
end

function Moments.crit(position)
	if near(position) then
		word(position, "CRIT!", Color3.fromRGB(255, 220, 60))
		burst("Crit", position, 0.35, nil, 0.7)
	end
end

function Moments.nova(position, radius)
	if not near(position) then
		return
	end
	local ground = position - Vector3.new(0, 2.8, 0)
	solid("IceRing", CFrame.new(ground), radius * 2 / 60, nil, 0.9, 0.4)
	burst("GoldSparks", position, 0.9, { tint = TINT.frost }, 1.2)
end

function Moments.thorns(position, radius)
	if near(position) then
		burst("ThornBurst", position, radius / 14, { tint = TINT.thorn }, 0.9)
	end
end

function Moments.spikes(position, radius)
	if near(position) then
		burst("ThornBurst", position, radius / 12, nil, 1)
	end
end

local beeTemplate = nil
local function newBee()
	if not beeTemplate then
		local enemies = ReplicatedStorage:FindFirstChild("EnemyAssets")
		local source = enemies and enemies:FindFirstChild("Bumblebee")
		if source then
			beeTemplate = source:Clone()
			beeTemplate:ScaleTo(beeTemplate:GetScale() * 0.32)
			for _, d in ipairs(beeTemplate:GetDescendants()) do
				if d:IsA("BasePart") then
					d.Anchored, d.CanCollide, d.CanQuery, d.CanTouch, d.CastShadow = true, false, false, false, false
				elseif d:IsA("Script") or d:IsA("LocalScript") or d:IsA("Humanoid") or d:IsA("AnimationController") then
					d:Destroy()
				end
			end
		end
	end
	return beeTemplate and beeTemplate:Clone()
end

function Moments.bees(origin, targets, count)
	if not near(origin) then
		return
	end
	for i = 1, count do
		local target = targets[(i - 1) % math.max(#targets, 1) + 1]
		local to = target and centreOf(target) or origin + Vector3.new(math.random(-8, 8), math.random(2, 6), math.random(-8, 8))
		local bee = newBee()
		if bee then
			bee.Parent = folder
			local started = os.clock()
			local wobble = math.random() * 6
			local connection
			connection = RunService.RenderStepped:Connect(function()
				local t = math.clamp((os.clock() - started) / 0.7, 0, 1)
				local base = origin:Lerp(to, t)
				local side = Vector3.new(math.sin(wobble + t * 14), math.sin(wobble * 2 + t * 9) * 0.6, math.cos(wobble + t * 14)) * (1 - t) * 1.6
				local at = base + side + Vector3.new(0, 1.5 * (1 - t), 0)
				bee:PivotTo(CFrame.lookAt(at, to))
				if t >= 1 then
					connection:Disconnect()
					bee:Destroy()
					burst("GoldSparks", to, 0.4, nil, 0.5)
				end
			end)
		end
	end
end

function Moments.starfall(points)
	for _, point in ipairs(points) do
		if near(point) then
			local from = point + Vector3.new(math.random(-14, 14), 70, math.random(-14, 14))
			fly("Comet", from, point, 0.55, 0.22, { tint = TINT.gold }, function()
				flare("GoldFlash", CFrame.new(point), 0.6, nil, 0.1)
				burst("StarBurst", point, 0.7, nil, 1)
			end)
		end
	end
end

function Moments.mend(character)
	local root = rootOf(character)
	if root and near(root.Position) then
		flare("HealAura", CFrame.new(root.Position), 0.9, { tint = TINT.heal }, 0.5)
	end
end

function Moments.pulse(position, radius)
	if near(position) then
		flare("Pillar", CFrame.new(position - Vector3.new(0, 3, 0)), 0.35, { tint = TINT.gold }, 0.35)
		flare("HealAura", CFrame.new(position), math.min(1.1, radius / 20), { tint = TINT.gold, budget = 60 }, 0.4)
	end
end

function Moments.dodge(character)
	local root = rootOf(character)
	if root and near(root.Position) then
		word(root.Position, "DODGE", Color3.fromRGB(235, 245, 255))
		burst("WindSwirls", root.Position, 0.6, nil, 1)
	end
end

function Moments.ward(character)
	local root = rootOf(character)
	if root and near(root.Position) then
		word(root.Position, "BLOCKED", Color3.fromRGB(120, 200, 255))
		burst("PrismBurst", root.Position, 0.6, { tint = TINT.frost }, 1)
	end
end

function Moments.cheat(character)
	local root = rootOf(character)
	if root and near(root.Position) then
		word(root.Position, "DEATH DEFIED", Color3.fromRGB(255, 215, 90))
		flare("Pillar", CFrame.new(root.Position - Vector3.new(0, 3, 0)), 0.45, { tint = TINT.gold }, 0.5)
		flare("GoldFlash", CFrame.new(root.Position), 1, nil, 0.15)
		burst("StarBurst", root.Position, 1, nil, 1.2)
	end
end

function Moments.burst(style, position, radius)
	if not near(position) then
		return
	end
	if style == "frost" then
		solid("IceSplash", CFrame.new(position - Vector3.new(0, 2, 0)), radius * 2 / 56, nil, 0.5, 0.35)
		burst("GoldSparks", position, 0.8, { tint = TINT.frost }, 1)
	else
		burst("Spikes", position, radius / 9, { tint = TINT.blood }, 1.2)
	end
end

function Moments.luck(position)
	if near(position) then
		word(position, "LUCKY!", Color3.fromRGB(120, 255, 120))
		burst("GoldSparkle", position, 0.8, nil, 1)
	end
end

function Moments.airJump(position)
	if near(position) then
		burst("WindSwirls", position - Vector3.new(0, 2.6, 0), 0.5, nil, 1)
	end
end

-- Companions keep their drawn spot here so a shot leaves from them.
local companions = {} -- character -> { [index] = spot }

function Moments.spirit(player, index, style, target)
	local character = player and player.Character
	local spot = companions[character] and companions[character][index]
	local from = spot and spot.position
	if not from then
		local root = rootOf(character)
		from = root and root.Position + Vector3.new(0, 3, 0)
	end
	local to = centreOf(target)
	if not (from and to) or not near(from) then
		return
	end
	if spot then
		spot.breathUntil = os.clock() + 0.4
		spot.breathAt = to
	end
	if style == "dragon" then
		fly("CometBlue", from, to, 0.3, 0.8, nil, function()
			flare("FireOrange", CFrame.new(to), 1, { tint = TINT.frost }, 0.35)
			burst("Crackle", to, 0.7, nil, 1)
		end)
	else
		fly("CometBlue", from, to, 0.3, 0.35, { tint = TINT.mint }, function()
			burst("PrismBurst", to, 0.35, { tint = TINT.mint }, 0.8)
		end)
	end
end

-- An aura's tick, on every enemy it hurt: what the aura does, shown on what
-- it does it to.
function Moments.auraHit(style, models)
	for _, model in ipairs(models) do
		local centre, size = centreOf(model)
		if centre and near(centre) then
			local scale = math.clamp(size.Magnitude / 8, 0.4, 1.4)
			if style == "spore" then
				burst("HealAura", centre, scale, { tint = TINT.spore, budget = 80 }, 1.4)
			elseif style == "cursed" then
				flare("FireGreen", CFrame.new(centre - Vector3.new(0, size.Y * 0.3, 0)), scale * 0.6, { tint = TINT.cursed }, 0.35, 1.5)
			else
				flare("FireOrange", CFrame.new(centre - Vector3.new(0, size.Y * 0.3, 0)), scale * 0.5, { tint = TINT.ember }, 0.3, 1.5)
			end
		end
	end
end

FX.OnClientEvent:Connect(function(kind, ...)
	local moment = Moments[kind]
	if moment then
		local ok, err = pcall(moment, ...)
		if not ok then
			warn("[AccessoryFX] " .. tostring(kind) .. ": " .. tostring(err))
		end
	end
end)

-- ---------------------------------------------------------------------------
-- Lasting effects, one set per character
-- ---------------------------------------------------------------------------

--[[
	VOXEL BLADES

	Pixel-art swords drawn in blocks, like the item icons: each row of SWORD
	is a slice from tip to pommel, each character a block. Runs of the same
	block in a column are merged into one part, so a sword is about eight
	parts. The tip points away from the wearer.
]]
local SWORD = {
	"...e...",
	"..ece..",
	"..ece..",
	"..ece..",
	"..ece..",
	"..ece..",
	"..ece..",
	"..ece..",
	"..ece..",
	"..ece..",
	"ggggggg",
	".g.h.g.",
	"...h...",
	"...h...",
	"..ppp..",
}
local CELL = 0.34

local BLADE_STYLE = {
	BladeCyan = { e = Color3.fromRGB(205, 240, 255), c = Color3.fromRGB(40, 165, 255), g = Color3.fromRGB(225, 235, 255), h = Color3.fromRGB(40, 50, 90), p = Color3.fromRGB(120, 230, 255) },
	BladePink = { e = Color3.fromRGB(250, 215, 250), c = Color3.fromRGB(215, 60, 210), g = Color3.fromRGB(235, 215, 255), h = Color3.fromRGB(70, 30, 80), p = Color3.fromRGB(255, 130, 240) },
	BladeRed = { e = Color3.fromRGB(250, 200, 195), c = Color3.fromRGB(210, 30, 35), g = Color3.fromRGB(230, 220, 220), h = Color3.fromRGB(60, 20, 20), p = Color3.fromRGB(255, 80, 70) },
}
local GLOWS = { c = true, p = true }

-- Builds one sword, grip at the model's pivot, blade along +Y.
local function voxelSword(style)
	local colors = BLADE_STYLE[style] or BLADE_STYLE.BladeCyan
	local model = Instance.new("Model")
	local rows, width = #SWORD, #SWORD[1]
	local gripRow = 12 -- the row the hand would hold, set at the pivot
	for column = 1, width do
		local row = 1
		while row <= rows do
			local char = SWORD[row]:sub(column, column)
			if char ~= "." then
				local last = row
				while last < rows and SWORD[last + 1]:sub(column, column) == char do
					last += 1
				end
				local part = Instance.new("Part")
				part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = true, false, false, false, false
				part.Size = Vector3.new(CELL, CELL * (last - row + 1), if char == "e" or char == "c" then CELL * 0.6 else CELL)
				part.Color = colors[char] or colors.c
				part.Material = if GLOWS[char] then Enum.Material.Neon else Enum.Material.SmoothPlastic
				local x = (column - (width + 1) / 2) * CELL
				local y = (gripRow - (row + last) / 2) * CELL
				part.CFrame = CFrame.new(x, y, 0)
				part.Parent = model
				row = last + 1
			else
				row += 1
			end
		end
	end
	-- A pivot at the grip, so placing the model places the hilt.
	local pivot = Instance.new("Part")
	pivot.Name = "Pivot"
	pivot.Anchored, pivot.CanCollide, pivot.CanQuery, pivot.CanTouch = true, false, false, false
	pivot.Transparency = 1
	pivot.Size = Vector3.one * 0.1
	pivot.CFrame = CFrame.new()
	pivot.Parent = model
	model.PrimaryPart = pivot
	-- A streak off the tip as it sweeps round.
	local tipY = (gripRow - 1) * CELL
	local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
	a0.Position, a1.Position = Vector3.new(0, tipY, 0), Vector3.new(0, tipY - 2.4, 0)
	a0.Parent, a1.Parent = pivot, pivot
	local trail = Instance.new("Trail")
	trail.Attachment0, trail.Attachment1 = a0, a1
	trail.Color = ColorSequence.new(colors.e, colors.c)
	trail.Transparency = NumberSequence.new(0.35, 1)
	trail.Lifetime = 0.22
	trail.LightEmission = 1
	trail.LightInfluence = 0
	trail.Parent = pivot
	return model
end

--[[
	THE SPIRIT DRAGON: the pack's dragon head leading a body of voxel
	segments that follow the path the head has flown, a fixed distance
	apart whatever the frame rate. Spines along the back, a pair of claws
	every few segments, a fin at the tail.
]]
local DRAGON = {
	segments = 22,
	spacing = 0.62,
	core = Color3.fromRGB(20, 80, 185),
	belly = Color3.fromRGB(170, 225, 245),
	spine = Color3.fromRGB(170, 245, 255),
	headScale = 0.3,
	headGap = 2.6, -- studs from the head's pivot back to the first segment
}

local function block(model, size, color, cframe, neon)
	local part = Instance.new("Part")
	part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = true, false, false, false, false
	part.Size = size
	part.Color = color
	part.Material = if neon then Enum.Material.Neon else Enum.Material.SmoothPlastic
	part:SetAttribute("Offset", cframe)
	part.Parent = model
	return part
end

-- One body segment: parts with their offset from the segment's own frame
-- (looking along the body, +Y up).
local function dragonSegment(index, total)
	local t = (index - 1) / (total - 1)
	local girth = 1.5 * (1 - t * 0.72)
	local seg = { parts = {} }
	local folderModel = Instance.new("Model")
	table.insert(seg.parts, block(folderModel, Vector3.new(girth, girth, DRAGON.spacing * 1.35), DRAGON.core, CFrame.new(), true))
	table.insert(seg.parts, block(folderModel, Vector3.new(girth * 0.7, girth * 0.3, DRAGON.spacing * 1.2), DRAGON.belly, CFrame.new(0, -girth * 0.42, 0), false))
	if index % 2 == 1 and index < total - 1 then
		table.insert(seg.parts, block(folderModel, Vector3.new(0.18, girth * 0.7, girth * 0.45), DRAGON.spine, CFrame.new(0, girth * 0.75, 0) * CFrame.Angles(math.rad(-25), 0, 0), true))
	end
	if index == 4 or index == 11 then
		for _, side in ipairs({ -1, 1 }) do
			table.insert(seg.parts, block(folderModel, Vector3.new(0.35, girth * 0.9, 0.35), DRAGON.core, CFrame.new(side * girth * 0.6, -girth * 0.55, 0) * CFrame.Angles(math.rad(30), 0, side * math.rad(25)), true))
			table.insert(seg.parts, block(folderModel, Vector3.new(0.5, 0.18, 0.5), DRAGON.spine, CFrame.new(side * girth * 0.85, -girth * 1.0, -0.15), true))
		end
	end
	if index == total then
		table.insert(seg.parts, block(folderModel, Vector3.new(0.14, 1.6, 1.1), DRAGON.spine, CFrame.new(0, 0.3, 0.5) * CFrame.Angles(math.rad(-20), 0, 0), true))
		table.insert(seg.parts, block(folderModel, Vector3.new(1.4, 0.14, 0.9), DRAGON.spine, CFrame.new(0, 0, 0.45), true))
	end
	seg.model = folderModel
	return seg
end

-- The ghost companion (the Bottled Spirit is the Ghost's drop): the Ghost
-- enemy's own model, small, pale and see-through, with ectoplasm trailing.
local ghostTemplate = nil
local function newGhost()
	if not ghostTemplate then
		local enemies = ReplicatedStorage:FindFirstChild("EnemyAssets")
		local source = enemies and enemies:FindFirstChild("Ghost")
		if not source then
			return nil
		end
		ghostTemplate = source:Clone()
		ghostTemplate:ScaleTo(ghostTemplate:GetScale() * 0.42)
		for _, d in ipairs(ghostTemplate:GetDescendants()) do
			if d:IsA("BasePart") then
				d.Anchored, d.CanCollide, d.CanQuery, d.CanTouch, d.CastShadow = true, false, false, false, false
				d.Transparency = 0.4
			elseif d:IsA("Script") or d:IsA("LocalScript") or d:IsA("Humanoid") or d:IsA("AnimationController") then
				d:Destroy()
			end
		end
	end
	local ghost = ghostTemplate:Clone()
	-- A shimmering shell a little larger than the body: the forcefield
	-- material's moving glow is what makes it read as a spirit.
	for _, part in ipairs(ghost:GetDescendants()) do
		if part:IsA("MeshPart") then
			part.Color = Color3.fromRGB(190, 255, 235)
			local shell = part:Clone()
			shell:ClearAllChildren()
			shell.Name = "Shell"
			shell.TextureID = ""
			shell.Material = Enum.Material.ForceField
			shell.Color = Color3.fromRGB(120, 255, 210)
			shell.Transparency = 0
			shell.Size = part.Size * 1.12
			shell.CFrame = part.CFrame
			shell.Parent = ghost
		end
	end
	return ghost
end

--[[
	AURAS: a magic circle on the ground the size of what the aura reaches
	(the pack's ornate sigil, turning), and what the aura is:
	  spore   clouds of spores drifting inside the circle
	  cursed  a ring of green flames standing on the circle's edge
	  ember   sparks at the feet, and smouldering footprints where you walk
	Every enemy it hurts shows it too (Moments.auraHit).
]]
local SIGIL = "rbxassetid://102969444626271"
local AURA = {
	spore = { color = Color3.fromRGB(120, 230, 170) },
	cursed = { color = Color3.fromRGB(130, 255, 70) },
	ember = { color = Color3.fromRGB(255, 130, 40) },
}

local function sigil(parent, radius, color)
	local attachment = Instance.new("Attachment")
	attachment.Parent = parent
	local e = Instance.new("ParticleEmitter")
	e.Texture = SIGIL
	e.Orientation = Enum.ParticleOrientation.VelocityPerpendicular
	e.EmissionDirection = Enum.NormalId.Top
	e.Speed = NumberRange.new(0.01)
	e.SpreadAngle = Vector2.zero
	e.LockedToPart = true
	e.Rate = 1.6
	e.Lifetime = NumberRange.new(1.3)
	e.Size = NumberSequence.new(radius * 2)
	e.Color = ColorSequence.new(color)
	e.LightEmission = 1
	e.LightInfluence = 0
	e.Brightness = 1.6
	e.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.25, 0.45),
		NumberSequenceKeypoint.new(0.75, 0.45), NumberSequenceKeypoint.new(1, 1),
	})
	e.Rotation = NumberRange.new(-180, 180)
	e.RotSpeed = NumberRange.new(20)
	e.Parent = attachment
	return e
end

local function split(text, separator)
	local out = {}
	for piece in string.gmatch(text or "", "[^" .. separator .. "]+") do
		table.insert(out, piece)
	end
	return out
end

-- character -> { scope, orbit, auras, spirits, ward }
local worn = {}

local function clearWorn(character)
	local entry = worn[character]
	if entry then
		entry.scope:destroy()
		worn[character] = nil
	end
	companions[character] = nil
end

local function holderPart(scope)
	local part = Instance.new("Part")
	part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = true, false, false, false, false
	part.Transparency = 1
	part.Size = Vector3.one * 0.2
	part.Parent = folder
	return scope:add(part)
end

local function build(character, player)
	clearWorn(character)
	local root = character:FindFirstChild("HumanoidRootPart")
	if not root then
		return
	end
	local scope = Scope.new()
	local entry = { scope = scope, orbit = {}, auras = {}, spirits = {} }
	worn[character] = entry

	for ringIndex, spec in ipairs(split(character:GetAttribute("AccOrbit"), ";")) do
		local parts = split(spec, ":")
		local style, count, radius = parts[1], tonumber(parts[2]) or 0, tonumber(parts[3]) or 6
		for index = 1, count do
			local item = { ring = ringIndex, index = index, count = count, radius = radius }
			if style == "OrbRed" then
				item.handle = Pack.mount(scope, folder, "OrbBlood", {
					template = library and library:FindFirstChild("OrbBlood"), scale = 0.42, visible = true, budget = 40,
				})
				item.handle:stream(true)
			else
				item.sword = scope:add(voxelSword(style))
				item.sword.Parent = folder
			end
			table.insert(entry.orbit, item)
		end
	end

	for _, spec in ipairs(split(character:GetAttribute("AccAura"), ";")) do
		local parts = split(spec, ":")
		local style, radius = parts[1], tonumber(parts[2]) or 8
		local look = AURA[style]
		if look then
			local aura = { style = style, radius = radius, ground = holderPart(scope), pieces = {}, lastStep = root.Position }
			sigil(aura.ground, radius, look.color)
			if style == "spore" then
				for i = 1, 3 do
					local h = Pack.mount(scope, folder, "HealAura", {
						template = library and library:FindFirstChild("HealAura"), scale = 0.8, tint = TINT.spore, budget = 12,
					})
					h:stream(true)
					table.insert(aura.pieces, h)
				end
			elseif style == "cursed" then
				for i = 1, 8 do
					local h = Pack.mount(scope, folder, "FireGreen", {
						template = library and library:FindFirstChild("FireGreen"), scale = 0.65, tint = TINT.cursed, budget = 22,
					})
					h:stream(true)
					table.insert(aura.pieces, h)
				end
			else
				for i = 1, 2 do
					local h = Pack.mount(scope, folder, "FireOrange", {
						template = library and library:FindFirstChild("FireOrange"), scale = 0.3, tint = TINT.ember, budget = 12,
					})
					h:stream(true)
					table.insert(aura.pieces, h)
				end
			end
			table.insert(entry.auras, aura)
		end
	end

	companions[character] = {}
	for index, style in ipairs(split(character:GetAttribute("AccSpirit"), ";")) do
		local spot = { style = style, position = root.Position + Vector3.new(0, 5, 0), history = {} }
		if style == "dragon" then
			spot.head = Pack.mount(scope, folder, "Dragon", {
				template = library and library:FindFirstChild("Dragon"), scale = DRAGON.headScale, visible = true, budget = 50,
			})
			spot.head:stream(true)
			spot.segments = {}
			for s = 1, DRAGON.segments do
				local seg = dragonSegment(s, DRAGON.segments)
				seg.model.Parent = folder
				scope:add(seg.model)
				table.insert(spot.segments, seg)
			end
		else
			spot.ghost = newGhost()
			if spot.ghost then
				spot.ghost.Parent = folder
				scope:add(spot.ghost)
			end
			spot.wisp = Pack.mount(scope, folder, "HealAura", {
				template = library and library:FindFirstChild("HealAura"), scale = 0.45, tint = TINT.mint, budget = 18,
			})
			spot.wisp:stream(true)
		end
		companions[character][index] = spot
		table.insert(entry.spirits, spot)
	end

	if character:GetAttribute("AccWard") ~= nil then
		entry.ward = Pack.mount(scope, folder, "ForceOrb", {
			template = library and library:FindFirstChild("ForceOrb"), scale = 0.16, visible = true, tint = TINT.frost,
		})
	end

	local lightRadius = player and player:GetAttribute("GearLight") or 0
	if lightRadius > 0 then
		local light = scope:add(Instance.new("PointLight"))
		light.Range = lightRadius
		light.Brightness = 1.6
		light.Color = Color3.fromRGB(255, 226, 170)
		light.Shadows = false
		light.Parent = root
	end
end

-- Lays the dragon's body along the path its head has flown.
local function layDragon(spot, headPosition)
	local history = spot.history
	if not history[1] or (history[1] - headPosition).Magnitude > 0.12 then
		table.insert(history, 1, headPosition)
		if #history > 400 then
			table.remove(history)
		end
	end
	local walked, h = 0, 1
	local points = {}
	for s = 1, #spot.segments + 1 do
		local want = DRAGON.headGap + (s - 1) * DRAGON.spacing
		while h < #history and walked + (history[h + 1] - history[h]).Magnitude < want do
			walked += (history[h + 1] - history[h]).Magnitude
			h += 1
		end
		local at = history[h]
		if h < #history then
			local step = (history[h + 1] - history[h]).Magnitude
			at = history[h]:Lerp(history[h + 1], if step > 0 then math.clamp((want - walked) / step, 0, 1) else 0)
		end
		points[s] = at
	end
	for s, seg in ipairs(spot.segments) do
		local here, behind = points[s], points[s + 1]
		local forward = here - behind
		local frame = if forward.Magnitude > 1e-3 then CFrame.lookAt(here, here + forward) else CFrame.new(here)
		for _, part in ipairs(seg.parts) do
			part.CFrame = frame * part:GetAttribute("Offset")
		end
	end
end

RunService.RenderStepped:Connect(function(dt)
	local serverTime = workspace:GetServerTimeNow()
	for character, entry in pairs(worn) do
		local root = character.Parent and character:FindFirstChild("HumanoidRootPart")
		if not root then
			clearWorn(character)
		else
			local centre = root.Position
			local feet = centre - Vector3.new(0, 2.9, 0)

			for _, item in ipairs(entry.orbit) do
				local offset = AccessoryOrbit.offset(serverTime, item.ring, item.index, item.count, item.radius)
				local point = centre + offset
				if item.handle then
					item.handle:place(CFrame.new(point))
				else
					-- Hilt at the orbit, tip pointing straight out, flat side up.
					local outward = Vector3.new(offset.X, 0, offset.Z).Unit
					local tangent = Vector3.yAxis:Cross(outward)
					local hilt = point - outward * 1.6
					local up = (outward + Vector3.new(0, 0.12, 0)).Unit
					item.sword:PivotTo(CFrame.fromMatrix(hilt, tangent, up))
				end
			end

			for _, aura in ipairs(entry.auras) do
				aura.ground.CFrame = CFrame.new(feet + Vector3.new(0, 0.15, 0))
				local n = #aura.pieces
				for i, piece in ipairs(aura.pieces) do
					local angle = serverTime * 0.5 + i * (2 * math.pi / n)
					local reach = if aura.style == "cursed" then aura.radius * 0.95 elseif aura.style == "spore" then aura.radius * 0.5 else 0.8
					piece:place(CFrame.new(feet + Vector3.new(math.cos(angle) * reach, 0.4, math.sin(angle) * reach)))
				end
				-- Magma Treads leave smouldering footprints.
				if aura.style == "ember" and (feet - aura.lastStep).Magnitude > 2.2 then
					aura.lastStep = feet
					flare("FireOrange", CFrame.new(feet + Vector3.new(0, 0.3, 0)), 0.22, { tint = TINT.ember, budget = 10 }, 0.9, 2)
				end
			end

			for index, spot in ipairs(entry.spirits) do
				local breathing = spot.breathUntil and os.clock() < spot.breathUntil and spot.breathAt
				if spot.style == "dragon" then
					-- Loops round the wearer, rising and dipping like a kite.
					local angle = serverTime * 0.75 + index * 2
					local target = centre + Vector3.new(math.cos(angle) * 8, 6.5 + math.sin(serverTime * 1.6) * 2, math.sin(angle) * 8)
					spot.position = spot.position:Lerp(target, math.min(1, dt * 4))
					local forward = Vector3.new(-math.sin(angle), math.cos(serverTime * 1.6) * 0.25, math.cos(angle))
					local look = if breathing then spot.breathAt else spot.position + forward
					spot.head:place(CFrame.lookAt(spot.position, look))
					layDragon(spot, spot.position)
				else
					-- Bobs beside the shoulder, turning to whatever it shoots.
					local side = root.CFrame.RightVector * (if index % 2 == 1 then -1 else 1)
					local target = centre + side * 3.2 + root.CFrame.LookVector * 0.8 + Vector3.new(0, 2.6 + math.sin(serverTime * 2.2 + index) * 0.45, 0)
					spot.position = spot.position:Lerp(target, math.min(1, dt * 5))
					local look = if breathing then spot.breathAt else spot.position + root.CFrame.LookVector
					local sway = CFrame.Angles(0, 0, math.sin(serverTime * 1.7) * 0.12)
					if spot.ghost then
						-- The model faces its own +Z: turned round to face what it looks at.
						spot.ghost:PivotTo(CFrame.lookAt(spot.position, Vector3.new(look.X, spot.position.Y, look.Z)) * CFrame.Angles(0, math.pi, 0) * sway)
					end
					spot.wisp:place(CFrame.new(spot.position - Vector3.new(0, 1.1, 0)))
				end
			end

			if entry.ward then
				local charged = character:GetAttribute("AccWard") == true
				entry.ward:place(root.CFrame)
				entry.ward:fade(if charged then 0.55 else 0)
			end
		end
	end
end)

-- ---------------------------------------------------------------------------
-- Watching every character
-- ---------------------------------------------------------------------------

local WATCHED = { "AccOrbit", "AccAura", "AccSpirit", "AccSignature" }

local function watchCharacter(player, character)
	local function rebuild()
		task.defer(function()
			if character.Parent then
				build(character, player)
			end
		end)
	end
	for _, name in ipairs(WATCHED) do
		character:GetAttributeChangedSignal(name):Connect(rebuild)
	end
	character:GetAttributeChangedSignal("AccWard"):Connect(function()
		local entry = worn[character]
		if (character:GetAttribute("AccWard") ~= nil) ~= (entry and entry.ward ~= nil) then
			rebuild()
		end
	end)
	character.Destroying:Once(function()
		clearWorn(character)
	end)
	character:WaitForChild("HumanoidRootPart", 10)
	rebuild()
end

local function watchPlayer(player)
	player.CharacterAdded:Connect(function(character)
		watchCharacter(player, character)
	end)
	player:GetAttributeChangedSignal("GearLight"):Connect(function()
		local character = player.Character
		if character then
			build(character, player)
		end
	end)
	if player.Character then
		task.spawn(watchCharacter, player, player.Character)
	end
end

Players.PlayerAdded:Connect(watchPlayer)
for _, player in ipairs(Players:GetPlayers()) do
	watchPlayer(player)
end
