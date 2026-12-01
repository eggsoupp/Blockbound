--[[
	PreloadPlan

	What the loading screen preloads, and in which order: the jobs it hands to
	Shared.Loading.PreloadQueue. Client only.

		local plan = PreloadPlan.new(queue, "mobile")
		plan:essentials()            -- UI art, fonts, the player's own clips
		plan:inventory(snapshot)     -- the hotbar's tools, the bag's, wings, shots
		plan:abilities({ "Fireball" })
		plan:biome("Plains")         -- its ground, plants and creatures
		plan:firstPass()             -- extras the device has time for
		plan:nearby(position, 90)    -- what is around the spawn point
		plan:character(character)    -- the avatar, its accessories, wings
		plan:background()            -- everything else, after the screen

	THE ORDER
	  1 essential   Theme's pixel atlas and item atlas, the font, every
	                locomotion / weapon / tool / flight clip (small, and the
	                player's own body), the swing trail, the hotbar's tools,
	                the character as it stands (avatar, worn wings), the
	                meshes and textures around the spawn point, and the spawn
	                biome's ground blocks, trees and ground cover. The screen
	                waits for these, up to its deadline.
	  2 your own    The equipped abilities' effects, the worn wings' model,
	                the weapon shots of a legendary on the hotbar, the rest of
	                the bag's tools, the spawn biome's creatures. The screen
	                waits a while for these. Capped by the device's
	                ownWeight; what does not fit drops to 4.
	  3 extras      On a computer, the rest of the tools and the weapon shot
	                library: loaded while the screen is up, never waited for.
	                Capped by extraWeight.
	  4 background  Boss and enemy assets, every other ability's effects, the
	                terrain props, wings nobody is wearing. Loaded after the
	                screen has faded, with fewer workers.

	Village models and wings are unions. A union's geometry is not an asset
	PreloadAsync can fetch: it arrives with the part when streaming sends it.
	The loading screen waits for that itself (RequestStreamAroundAsync, the
	WornWings model on the character); this plan only fetches what such
	models point at (mesh ids, textures, decals).

	Animations here are the published ones. LocomotionAnimations and
	SwingAnimations build KeyframeSequences in code, so there is nothing of
	theirs to download.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")

local PreloadPlan = {}

--[[
	Per device: workers while the screen is up, workers once playing, and how
	much weight (roughly, assets) of the player's own effects (tier 2) and of
	extras (tier 3) the screen may take on. A phone gets fewer of each - a
	slower radio, and less to spare while it renders.

	Few workers on purpose. Measured in Studio (2026-11-07): 10 workers loaded
	no faster than 4 - the engine's own queue is the limit - but decoding that
	much at once halved the frame rate the screen animates at.
]]
PreloadPlan.Budgets = {
	desktop = { workers = 4, backgroundWorkers = 3, ownWeight = 900, extraWeight = 1200 },
	mobile = { workers = 4, backgroundWorkers = 2, ownWeight = 320, extraWeight = 0 },
}

--[[
	Ability VFX modules -> what they draw from. Modules not listed use their
	"<Name>Particles" twin when there is one (HeliosVFX -> HeliosParticles).
	The folders are the pack assemblies PackAssembly / LegendaryVFX clone.
]]
PreloadPlan.AbilitySources = {
	StarterVFX = { modules = { "StarterParticles", "CataclysmParticles" }, folders = { "AbilityVFXLibrary" } },
	CometVFX = { folders = { "AbilityVFXLibrary" } },
	EclipseVFX = { modules = { "EclipseParticles" }, folders = { "AbilityVFXLibrary" } },
	PenumbraVFX = { modules = { "EclipseParticles" }, folders = { "AbilityVFXLibrary" } },
	WorldrendVFX = { modules = { "SignusParticles" }, folders = { "SignusLibrary", "SignusEclipseLibrary", "AbilityVFXLibrary" } },
	AbyssVFX = { modules = { "AbyssParticles" }, folders = { "AbilityVFXLibrary" } },
	ThunderVFX = { folders = { "AbilityVFXLibrary" } },
	CrimsonRendVFX = { modules = { "CrimsonParticles" } },
	WaterBladeVFX = { modules = { "TideFlipbooks" } },
	DelugeVFX = { modules = { "DelugeParticles", "TideFlipbooks" } },
	TideVFX = { modules = { "TideParticles", "TideFlipbooks" } },
	DominionVFX = { modules = { "CrimsonParticles" } },
	LegendaryVFX = { folders = { "LegendaryAbilitySources", "LegendaryExplosionSources", "ReferenceAbilitySources" } },
	ReferenceVFX = { folders = { "ReferenceAbilitySources" } },
}

-- FlightClient's clips (FLIGHT.animations there) and WeaponClient's wind
-- trail texture, which FlightClient's wisps share. They live in client
-- scripts, which cannot be required; keep these in step with them.
PreloadPlan.ScriptClips = {
	"rbxassetid://616006778", -- flight hover
	"rbxassetid://616010382", -- flight cruise
}
PreloadPlan.ScriptTextures = {
	"rbxassetid://16892374733", -- swing trail / flight wisps
}

-- Background order, most likely to be seen first. Folders of
-- ReplicatedStorage, one job per child; modules are scanned for texture ids.
PreloadPlan.Background = {
	{ folder = "Tools", label = "tools" },
	{ folder = "WeaponShotLibrary", label = "effects" },
	{ folder = "AbilityVFXLibrary", label = "effects" },
	{ modules = { "StarterParticles", "CataclysmParticles" }, label = "effects" },
	{ folder = "RecallAura", label = "effects", whole = true },
	{ folder = "WingAssets", label = "wings" },
	{ folder = "LegendaryAbilitySources", label = "effects" },
	{ folder = "LegendaryExplosionSources", label = "effects" },
	{ folder = "ReferenceAbilitySources", label = "effects" },
	{ folder = "TerrainAssets", label = "world" },
	{ folder = "WorldBorderForceField", label = "world", whole = true },
	{ allParticles = true, label = "effects", except = { BlightborerParticles = true, SignusParticles = true } },
	{ modules = { "PixelFlipbooks" }, label = "effects" },
	{ enemyModules = { "CreatureParticles" }, label = "creatures" },
	{ folder = "EnemyAssets", label = "creatures" },
	{ modules = { "BlightborerParticles", "SignusParticles" }, label = "bosses" },
	{ folder = "SignusLibrary", label = "bosses" },
	{ folder = "SignusEclipseLibrary", label = "bosses" },
}

-- ---------------------------------------------------------------------------
-- The device
-- ---------------------------------------------------------------------------

-- "mobile" for a phone or tablet (or the test harness's EmulateTouch), else
-- "desktop". A touch screen small enough to be a phone counts even with a
-- keyboard attached.
function PreloadPlan.device(): string
	local ok, Responsive = pcall(require, Shared:WaitForChild("UI"):WaitForChild("Responsive"))
	if ok then
		if Responsive.isTouch() or (UserInputService.TouchEnabled and Responsive.isSmall()) then
			return "mobile"
		end
		return "desktop"
	end
	return if UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled then "mobile" else "desktop"
end

-- ---------------------------------------------------------------------------
-- Finding assets
-- ---------------------------------------------------------------------------

-- Classes that carry something to download. Plain Parts, Models and
-- Attachments do not, and would make a job look heavier than it is.
local CONTENT_CLASSES = {
	"MeshPart", "SpecialMesh", "UnionOperation", "Decal", "ParticleEmitter", "Beam", "Trail",
	"Sound", "Animation", "SurfaceAppearance", "ImageLabel", "ImageButton", "Sky", "Clothing",
}

local function weigh(instance: Instance): number
	local weight = 0
	local function count(item)
		for _, class in ipairs(CONTENT_CLASSES) do
			if item:IsA(class) then
				weight += 1
				return
			end
		end
	end
	count(instance)
	for _, item in ipairs(instance:GetDescendants()) do
		count(item)
	end
	return math.max(1, weight)
end

-- "rbxassetid://1", "http://www.roblox.com/asset/?id=1" -> "rbxassetid://1"
local function normalise(value: any): string?
	if type(value) ~= "string" then
		return nil
	end
	local id = string.match(value, "^rbxassetid://(%d+)$") or string.match(value, "[?&]id=(%d+)")
	return if id then "rbxassetid://" .. id else nil
end

-- Every asset id string anywhere in a module's data. Functions and Instances
-- are skipped; cycles are not followed.
local function scan(value: any, out: { string }, seen: { [any]: boolean }, depth: number)
	if type(value) == "string" then
		local id = normalise(value)
		if id then
			table.insert(out, id)
		end
	elseif type(value) == "table" and not seen[value] and depth < 8 then
		seen[value] = true
		for _, child in pairs(value) do
			scan(child, out, seen, depth + 1)
		end
	end
end

local function idsIn(data: any): { string }
	local out = {}
	scan(data, out, {}, 0)
	return out
end

-- A module's return value, or nil. Never errors.
local function load(moduleScript: Instance?)
	if not (moduleScript and moduleScript:IsA("ModuleScript")) then
		return nil
	end
	local ok, result = pcall(require, moduleScript)
	return if ok then result else nil
end

local VFX = Shared:WaitForChild("Abilities"):WaitForChild("VFX")

-- ---------------------------------------------------------------------------
-- The plan
-- ---------------------------------------------------------------------------

--[[
	BATCHES. Small things share a PreloadAsync call: at join every call takes a
	few hundred milliseconds to come back however small its asset, so one call
	per texture spends the screen's time waiting on calls. A batch stays small
	(a few entries, a little weight) so a slow asset in it holds up few others,
	and PreloadQueue writes off any job that runs long.
]]
local BATCH_ENTRIES = 6
local BATCH_WEIGHT = 16

local Plan = {}
Plan.__index = Plan

function PreloadPlan.new(queue, device: string)
	local self = setmetatable({}, Plan)
	self.queue = queue
	self.device = if PreloadPlan.Budgets[device] then device else "desktop"
	self.budget = PreloadPlan.Budgets[self.device]
	-- Weight taken on so far, per capped tier.
	self.weights = { [2] = 0, [3] = 0 }
	-- item (an Instance or an asset id) -> the job it was queued in
	self.owners = {}
	self.serial = 0
	return self
end

-- The job an Instance or asset id was queued in, if it was.
function Plan:owner(item)
	return self.owners[item]
end

--[[
	Queues one job, holding tiers 2 and 3 to the device's budget: once one is
	full, more of its work waits for the background instead.
]]
local CAPS = { [2] = "ownWeight", [3] = "extraWeight" }

function Plan:_add(job, tier: number)
	local existing = self.queue:get(job.key)
	if existing and existing.tier <= tier then
		return existing
	end

	local cap = CAPS[tier]
	if cap then
		local weight = job.weight or 1
		if self.weights[tier] + weight > (self.budget[cap] or 0) then
			tier = 4
		else
			self.weights[tier] += weight
		end
	end

	return self.queue:add(job, tier)
end

--[[
	Queues `entries` ({ key, weight, make }) in batches. `make` builds what
	PreloadAsync is given. An entry already queued is not queued again; if it
	is wanted sooner now, its whole job moves up (a hotbar tool found in the
	first pass's batch of tools becomes essential, batch and all).
]]
function Plan:_batch(entries, label: string, tier: number, hold: boolean?)
	local batch, weight, keys = {}, 0, {}

	local function flush()
		if #batch == 0 then
			return
		end
		local items = {}
		for _, entry in ipairs(batch) do
			table.insert(items, entry.make())
		end
		self.serial += 1
		local job = self:_add({ key = label .. "#" .. self.serial, label = label, items = items, weight = weight }, tier)
		if hold then
			job.holdScreen = true
		end
		for _, entry in ipairs(batch) do
			self.owners[entry.key] = job
		end
		batch, weight = {}, 0
	end

	for _, entry in ipairs(entries) do
		local owner = self.owners[entry.key]
		if owner then
			if tier < owner.tier then
				self.queue:add(owner, tier)
			end
			-- Already queued by another pass: that job is now held for too.
			if hold then
				owner.holdScreen = true
			end
		elseif not keys[entry.key] then
			keys[entry.key] = true
			if #batch > 0 and (#batch >= BATCH_ENTRIES or weight + entry.weight > BATCH_WEIGHT) then
				flush()
			end
			table.insert(batch, entry)
			weight += entry.weight
		end
	end
	flush()
end

function Plan:instances(list: { Instance }, label: string, tier: number)
	local entries = {}
	for _, instance in ipairs(list) do
		table.insert(entries, {
			key = instance,
			weight = weigh(instance),
			make = function()
				return instance
			end,
		})
	end
	self:_batch(entries, label, tier)
end

-- A folder's children, batched; `whole` keeps the folder as one item.
function Plan:folder(folder: Instance?, label: string, tier: number, whole: boolean?)
	if not folder then
		return
	end
	self:instances(if whole then { folder } else folder:GetChildren(), label, tier)
end

-- Images are fetched through unparented ImageLabels, the way PixelUI and
-- ItemThumbnails check theirs.
function Plan:images(ids: { string }, label: string, tier: number)
	local entries = {}
	for _, id in ipairs(ids) do
		table.insert(entries, {
			key = id,
			weight = 1,
			make = function()
				local probe = Instance.new("ImageLabel")
				probe.Image = id
				return probe
			end,
		})
	end
	self:_batch(entries, label, tier)
end

function Plan:clips(ids: { string }, tier: number)
	local entries = {}
	for _, id in ipairs(ids) do
		table.insert(entries, {
			key = id,
			weight = 1,
			make = function()
				local animation = Instance.new("Animation")
				animation.AnimationId = id
				return animation
			end,
		})
	end
	self:_batch(entries, "animations", tier)
end

function Plan:moduleTextures(moduleScript: Instance?, label: string, tier: number)
	local data = load(moduleScript)
	if data ~= nil then
		self:images(idsIn(data), label, tier)
	end
end

-- ---------------------------------------------------------------------------
-- 1. Essentials
-- ---------------------------------------------------------------------------

function Plan:essentials()
	local UI = Shared:WaitForChild("UI")
	local Theme = load(UI:WaitForChild("Theme"))

	-- The interface's art first: every window and the hotbar is drawn off
	-- these two images.
	if Theme then
		-- The pixel atlas alone, so the screen can re-skin the moment it is in.
		if Theme.Pixel and normalise(Theme.Pixel.Atlas) then
			self:images({ Theme.Pixel.Atlas }, "interface", 1)
		end
		local art = {}
		if normalise(Theme.ItemAtlas) then
			table.insert(art, Theme.ItemAtlas)
		end
		-- The weapons' and tools' slot pictures (Shared.UI.ItemRenders).
		local renders = UI:FindFirstChild("ItemRenders")
		local ItemRenders = renders and load(renders)
		if ItemRenders and normalise(ItemRenders.Atlas) then
			table.insert(art, ItemRenders.Atlas)
		end
		for _, id in pairs(Theme.Pixel and Theme.Pixel.Images or {}) do
			if normalise(id) then
				table.insert(art, id)
			end
		end
		self:images(art, "interface", 1)

		-- The font: a label in each of the game's faces.
		if type(Theme.Fonts) == "table" then
			local labels = {}
			for _, font in pairs(Theme.Fonts) do
				local label = Instance.new("TextLabel")
				label.FontFace = font
				label.Text = "Blockbound 0123456789"
				table.insert(labels, label)
			end
			self:_add({ key = "fonts", label = "interface", items = labels }, 1)
		end
	end

	self:images(PreloadPlan.ScriptTextures, "effects", 1)

	-- Every published clip the player's own character plays: walking and
	-- running per weapon class, the weapon combos and dashes, mining and
	-- chopping, flight. Each is a few kilobytes; all of them are cheaper than
	-- one wrong-looking first swing.
	local Combat = Shared:WaitForChild("Combat")
	local Tools = Shared:WaitForChild("Tools")
	local WeaponAnimations = load(Combat:WaitForChild("WeaponAnimations"))
	local LocomotionProfiles = load(Tools:WaitForChild("LocomotionProfiles"))
	local ToolConfig = load(Tools:WaitForChild("ToolConfig"))

	local clips = {}
	if LocomotionProfiles and type(LocomotionProfiles.forDefinition) == "function" then
		local definitions = { false, { classification = "Pickaxe" }, { classification = "Tool" } }
		for class in pairs(WeaponAnimations and WeaponAnimations.Classes or {}) do
			table.insert(definitions, { weaponClass = class })
		end
		for _, definition in ipairs(definitions) do
			local ok, profile = pcall(LocomotionProfiles.forDefinition, definition or nil)
			if ok then
				for _, id in ipairs(idsIn(profile)) do
					table.insert(clips, id)
				end
			end
		end
	end
	for _, id in ipairs(idsIn(WeaponAnimations)) do
		table.insert(clips, id)
	end
	for _, id in ipairs(idsIn(ToolConfig)) do
		table.insert(clips, id)
	end
	for _, id in ipairs(PreloadPlan.ScriptClips) do
		table.insert(clips, id)
	end
	self:clips(clips, 1)
end

-- ---------------------------------------------------------------------------
-- What the player carries
-- ---------------------------------------------------------------------------

--[[
	The hotbar's tools are essential: they are in the player's hand the moment
	the screen goes. Wings and the shots a legendary on the hotbar fires are
	the player's own effects, so they come in tier 2.

	Returns the name of the wings worn in the accessory column, if any: the
	screen waits for the server to put that pair on the character.
]]
function Plan:inventory(snapshot): string?
	if type(snapshot) ~= "table" then
		return nil
	end

	local hotbar = 9
	local accessories = { first = 37, last = 41 }
	local constants = load(ReplicatedStorage:FindFirstChild("InventoryConstants"))
	if constants and type(constants.HotbarSlots) == "number" then
		hotbar = constants.HotbarSlots
	end
	if constants and type(constants.AccessoryRange) == "table" then
		accessories = constants.AccessoryRange
	end
	local worn = nil

	local toolsFolder = ReplicatedStorage:FindFirstChild("Tools")
	local wingsFolder = ReplicatedStorage:FindFirstChild("WingAssets")
	local WeaponShots = load(Shared:WaitForChild("Combat"):FindFirstChild("WeaponShots"))

	local tools, bagTools, wings = {}, {}, {}
	local shotsOnHotbar = false
	for index, slot in pairs(snapshot) do
		local name = type(slot) == "table" and slot.name
		if type(name) == "string" and name ~= "" then
			-- The hotbar's are in hand the moment the screen goes; the rest of
			-- the bag is a key press away.
			local tool = toolsFolder and toolsFolder:FindFirstChild(name)
			if tool then
				table.insert(if index <= hotbar then tools else bagTools, tool)
			end
			if index <= hotbar and WeaponShots and type(WeaponShots.profileFor) == "function" and WeaponShots.profileFor(name) then
				shotsOnHotbar = true
			end
			local pair = wingsFolder and wingsFolder:FindFirstChild(name)
			if pair then
				if index >= accessories.first and index <= accessories.last then
					worn = name
					-- On the player's back the moment the screen goes.
					self:instances({ pair }, "your wings", 1)
				else
					table.insert(wings, pair)
				end
			end
		end
	end

	self:instances(tools, "your hotbar", 1)
	self:instances(bagTools, "your inventory", 2)
	self:instances(wings, "your wings", 2)
	if shotsOnHotbar then
		self:folder(ReplicatedStorage:FindFirstChild("WeaponShotLibrary"), "weapon effects", 2)
	end
	return worn
end

-- ---------------------------------------------------------------------------
-- What the player will see first
-- ---------------------------------------------------------------------------

-- What a part (or a child of one) makes the client download, as a key that
-- is the same for every copy: a hundred grass tufts are one fetch.
local function contentKey(item: Instance): string?
	local key = nil
	if item:IsA("MeshPart") then
		key = item.MeshId .. "|" .. item.TextureID
	elseif item:IsA("Decal") then -- Texture is a Decal
		key = item.Texture
	elseif item:IsA("SpecialMesh") then
		key = item.MeshId .. "|" .. item.TextureId
	elseif item:IsA("ParticleEmitter") or item:IsA("Beam") or item:IsA("Trail") then
		key = item.Texture
	elseif item:IsA("SurfaceAppearance") then
		-- Its maps cannot be read from a script; one per parent's mesh.
		local parent = item.Parent
		key = "sa|" .. (if parent and parent:IsA("MeshPart") then parent.MeshId else item.Name)
	end
	if key == nil or key == "" or key == "|" then
		return nil
	end
	return key
end

--[[
	Everything around `position` that downloads something - the spawn
	village's textures, ground cover meshes, block faces - once per distinct
	asset. Called by the screen when streaming has sent the area. Essential:
	this is the first thing on screen when it fades.
]]
function Plan:nearby(position: Vector3, radius: number, label: string?)
	local params = OverlapParams.new()
	local character = game:GetService("Players").LocalPlayer.Character
	if character then
		params.FilterType = Enum.RaycastFilterType.Exclude
		params.FilterDescendantsInstances = { character }
	end
	local parts = workspace:GetPartBoundsInRadius(position, radius, params)

	local entries, seen = {}, {}
	local function consider(item: Instance)
		local key = contentKey(item)
		if key and not seen[key] then
			seen[key] = true
			table.insert(entries, {
				key = key,
				weight = 1,
				make = function()
					return item
				end,
			})
		end
	end
	for _, part in ipairs(parts) do
		consider(part)
		for _, child in ipairs(part:GetChildren()) do
			consider(child)
		end
	end
	self:_batch(entries, label or "the world", 1)
	return #entries, #parts
end

--[[
	Every asset of a whole model, whatever its size: the spawn village
	(StarfallHub) with the wishing shrine, the merchant and the Shopkeeper.
	Unlike `nearby` its jobs are never written off as slow (holdScreen): the
	screen waits for them up to its deadline, because the village is the
	first thing a player looks at. They used to appear up to half a minute
	after joining a live server.
]]
function Plan:landmark(root: Instance, label: string?)
	local entries, seen = {}, {}
	for _, item in ipairs(root:GetDescendants()) do
		local key = contentKey(item)
		if key and not seen[key] then
			seen[key] = true
			table.insert(entries, {
				key = key,
				weight = 1,
				make = function()
					return item
				end,
			})
		end
	end
	self:_batch(entries, label or "the village", 1, true)
	return #entries
end

-- The character as it stands: avatar clothes and accessories, the worn
-- wings and whatever effects hang off them. One job per call; call again
-- once the appearance or the wings arrive.
function Plan:character(character: Instance, label: string?)
	local entries, seen = {}, {}
	for _, item in ipairs(character:GetDescendants()) do
		local key = contentKey(item)
		if not key and (item:IsA("Clothing") or item:IsA("ParticleEmitter") or item:IsA("Trail") or item:IsA("Beam")) then
			key = item:GetFullName() .. "#" .. item.ClassName
		end
		if key and not seen[key] then
			seen[key] = true
			table.insert(entries, {
				key = key,
				weight = 1,
				make = function()
					return item
				end,
			})
		end
	end
	self:_batch(entries, label or "your character", 1)
	return #entries
end

function Plan:abilities(names: { string })
	local AbilityConfig = load(Shared:WaitForChild("Abilities"):FindFirstChild("AbilityConfig"))
	if not AbilityConfig or type(AbilityConfig.get) ~= "function" then
		return
	end

	for _, name in ipairs(names) do
		local ok, definition = pcall(AbilityConfig.get, name)
		local vfx = ok and type(definition) == "table" and definition.vfx
		if type(vfx) == "string" then
			local sources = PreloadPlan.AbilitySources[vfx]
			local modules = sources and sources.modules or { (string.gsub(vfx, "VFX$", "Particles")) }
			for _, moduleName in ipairs(modules) do
				self:moduleTextures(VFX:FindFirstChild(moduleName), "your abilities", 2)
			end
			for _, folderName in ipairs(sources and sources.folders or {}) do
				self:folder(ReplicatedStorage:FindFirstChild(folderName), "your abilities", 2)
			end
		end
	end
end

-- ---------------------------------------------------------------------------
-- The biome the player starts in
-- ---------------------------------------------------------------------------

-- Blocks every biome shows somewhere near the surface: lake beds, cliffs.
local COMMON_BLOCKS = { "Stone", "Sand", "Gravel", "Dirt", "Grass" }

-- Every string under a key ending in "Block" (topBlock, underBlock,
-- stoneBlock, a landform's own...), however deep in the definition.
local function blockNames(value: any, out: { [string]: boolean }, depth: number)
	if type(value) ~= "table" or depth > 4 then
		return
	end
	for key, child in pairs(value) do
		if type(child) == "string" and type(key) == "string" and string.match(key, "Block$") then
			out[child] = true
		elseif type(child) == "table" then
			blockNames(child, out, depth + 1)
		end
	end
end

-- Does a creature's spawnBiomes ({ "Plains", Snow = "Night" ...}) name it?
local function livesIn(spawnBiomes: any, biome: string): boolean
	if type(spawnBiomes) ~= "table" then
		return false
	end
	if spawnBiomes[biome] ~= nil then
		return true
	end
	for _, name in ipairs(spawnBiomes) do
		if name == biome then
			return true
		end
	end
	return false
end

--[[
	What the player's first biome is made of, in the order it shows:

	  the ground    (tier 1) the block templates its surface uses: its own
	                top, under and stone blocks and the few every biome has
	  its plants    (tier 1) its trees (StructureConfig.TreeKeywords, plus
	                the shared pool) and its ground cover and props
	                (StructureConfig.GroundCover / Definitions `biomes`)
	  its creatures (tier 2) everything whose spawnBiomes names it

	`nearby` covers what has already streamed in round the spawn point; this
	covers the rest of the biome the player walks into next. Returns how
	many things it queued.
]]
function Plan:biome(biome: string): number
	local Terrain = Shared:FindFirstChild("Terrain")
	local assets = ReplicatedStorage:FindFirstChild("TerrainAssets")
	if not (Terrain and assets) then
		return 0
	end
	local queued = 0

	-- The ground.
	local blocksFolder = assets:FindFirstChild("Blocks")
	local BiomeConfig = load(Terrain:FindFirstChild("BiomeConfig"))
	if blocksFolder and BiomeConfig and type(BiomeConfig.Definitions) == "table" then
		local names = {}
		for _, name in ipairs(COMMON_BLOCKS) do
			names[name] = true
		end
		blockNames(BiomeConfig.Definitions[biome], names, 0)
		local blocks = {}
		for name in pairs(names) do
			local template = blocksFolder:FindFirstChild(name)
			if template then
				table.insert(blocks, template)
			end
		end
		self:instances(blocks, "the ground", 1)
		queued += #blocks
	end

	-- Its plants: trees by keyword, ground cover and props by `biomes`.
	local StructureConfig = load(Terrain:FindFirstChild("StructureConfig"))
	if StructureConfig then
		local plants = {}
		local trees = assets:FindFirstChild("Trees")
		if trees and type(StructureConfig.TreeKeywords) == "table" then
			for _, model in ipairs(trees:GetChildren()) do
				local lower = string.lower(model.Name)
				local home = nil
				for _, rule in ipairs(StructureConfig.TreeKeywords) do
					for _, word in ipairs(rule.match or {}) do
						if string.find(lower, word, 1, true) then
							home = rule.biome
							break
						end
					end
					if home then
						break
					end
				end
				-- Unmatched trees are every biome's shared pool.
				if home == nil or home == biome then
					table.insert(plants, model)
				end
			end
		end
		local seen = {}
		for _, list in ipairs({ StructureConfig.GroundCover or {}, StructureConfig.Definitions or {} }) do
			for _, definition in ipairs(list) do
				local source = definition.modelSource
				local wanted = type(definition.biomes) == "table" and (definition.biomes[biome] or 0) > 0
				if wanted and type(source) == "string" and not seen[source] then
					seen[source] = true
					local folder = assets:FindFirstChild(source)
					if folder then
						for _, model in ipairs(folder:GetChildren()) do
							table.insert(plants, model)
						end
					end
				end
			end
		end
		self:instances(plants, "its plants", 1)
		queued += #plants
	end

	-- Its creatures.
	local Enemies = Shared:FindFirstChild("Enemies")
	local EnemyConfig = load(Enemies and Enemies:FindFirstChild("EnemyConfig"))
	local enemyAssets = ReplicatedStorage:FindFirstChild("EnemyAssets")
	if EnemyConfig and enemyAssets and type(EnemyConfig.Definitions) == "table" then
		local creatures = {}
		for _, definition in pairs(EnemyConfig.Definitions) do
			if type(definition) == "table" and type(definition.asset) == "string" and livesIn(definition.spawnBiomes, biome) then
				local model = if type(EnemyConfig.findAsset) == "function"
					then EnemyConfig.findAsset(enemyAssets, definition.asset)
					else enemyAssets:FindFirstChild(definition.asset)
				if model then
					table.insert(creatures, model)
				end
			end
		end
		self:instances(creatures, "its creatures", 2)
		queued += #creatures
	end

	return queued
end

-- ---------------------------------------------------------------------------
-- 3. Extras
-- ---------------------------------------------------------------------------

-- What a computer has time for while the screen is up; the screen does not
-- wait for any of it. A phone keeps its radio for the player's own things.
function Plan:firstPass()
	if (self.budget.extraWeight or 0) <= 0 then
		return
	end
	self:folder(ReplicatedStorage:FindFirstChild("Tools"), "tools", 3)
	self:folder(ReplicatedStorage:FindFirstChild("WeaponShotLibrary"), "weapon effects", 3)
end

-- ---------------------------------------------------------------------------
-- 4. The background
-- ---------------------------------------------------------------------------

function Plan:background()
	for _, entry in ipairs(PreloadPlan.Background) do
		if entry.folder then
			self:folder(ReplicatedStorage:FindFirstChild(entry.folder), entry.label, 4, entry.whole)
		end
		for _, name in ipairs(entry.modules or {}) do
			self:moduleTextures(VFX:FindFirstChild(name), entry.label, 4)
		end
		for _, name in ipairs(entry.enemyModules or {}) do
			local enemies = Shared:FindFirstChild("Enemies")
			self:moduleTextures(enemies and enemies:FindFirstChild(name), entry.label, 4)
		end
		if entry.allParticles then
			for _, child in ipairs(VFX:GetChildren()) do
				if string.match(child.Name, "Particles$") and not entry.except[child.Name] then
					self:moduleTextures(child, entry.label, 4)
				end
			end
		end
	end
end

return PreloadPlan
