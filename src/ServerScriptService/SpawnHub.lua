--[[
	SpawnHub

	Builds the open world's spawn village on the level plateau the terrain
	generates round the origin (TerrainConfig.SpawnZones.VillageFlatBlocks,
	GeneratedColumns). Called once by SpawnServer with the plateau's surface
	height; islands have no village.

	  StarfallHub (Model, workspace)
	    Floor             tiles on the grass: flagstone plaza and market
	                      square, dirt roads that fray into the grass
	    StarfallShrine    the wishing star in the middle; its StarfallWish
	                      prompt opens the Starfall banner (WishClient), where
	                      wishes are made for aspects
	    MerchantStall     + StarfallMerchant, the rigged merchant, whose
	                      StarfallShop prompt opens the Aspect Shop of
	                      permanent aspects (ShopClient)
	    ShopkeeperStall   + Shopkeeper, by the west gate; his VillageShopkeeper
	                      prompt buys and sells for coins (ShopkeeperClient,
	                      ShopkeeperService)
	  Every prompt here opens a short talk first (VillageDialogue.client).
	    TradingStations   two trade booths in the market square east of the
	                      shrine; PositionA/PositionB mark the two pads
	                      (Trade/TradeStations: standing on both starts a trade)
	    Market, Buildings the market arch, gates, notice board
	    Dressing          placeable decor pieces (Shared.Building.DecorModels):
	                      the big well, lamps, a campfire, and a training yard
	                      whose dummies take hits like enemies
	                      (EnemyService.adopt)

	The village models are place assets: ServerStorage.VillageAssets, built
	from assets/voxel-village (see its README). A missing one is stood in for
	by a plain box so the layout and the prompts still work.

	Layout, in studs from the plateau centre. Blocks are 4 studs and the
	origin is a block corner, so a cell (bx, bz) is centred on (4bx+2, 4bz+2).
	A town about 200 studs across, with no houses: every path leads to
	something to use. Players spawn on the wide south street looking north
	(-Z) at the shrine in the middle of its plaza and the merchant's stall up
	the lane behind it. The market (trade booths, fountain) is east, the
	Shopkeeper by the west road, the training yard north-west; the well,
	campfire and a garden stand on the grass south-west. A lane off the south
	street leads to an empty paved plot kept for a FUTURE building. Three
	gates lead out. Landmark rings (shrine, merchant, Shopkeeper) are
	the prompts' range: inside one, a click anywhere uses it (InteractClient).
]]

local ServerStorage = game:GetService("ServerStorage")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local CollectionService = game:GetService("CollectionService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local DecorModels = require(Shared:WaitForChild("Building"):WaitForChild("DecorModels"))
local Theme = require(Shared:WaitForChild("UI"):WaitForChild("Theme"))

local Hub = {}

local CELL = 4
local PLAZA_TOP = 0.5
local PATH_TOP = 0.25

-- Neon is for lamps only, as in the village's own models (BuildVillage): a
-- decor piece on this list keeps its Neon glow; any other's glowing parts
-- (crystals and the like) are built as ordinary colour.
local DECOR_LAMPS = {
	LampPost = true, Lantern = true, StandingTorch = true, StoneLantern = true,
	FairyLantern = true, CrystalLamp = true, MushroomLamp = true, Candle = true,
	SkullCandle = true, LavaLamp = true, Brazier = true, Campfire = true,
	StoneFireplace = true, JackOLantern = true,
}

Hub.SpawnPoint = Vector3.new(0, 0, 46)

-- Sizes for the stand-in boxes, studs (x, y, z), from the asset build.
local FALLBACK_SIZE = {
	Merchant = Vector3.new(4, 8, 3),
	PlazaTile = Vector3.new(4, 0.5, 4),
	PlazaTileMoss = Vector3.new(4, 0.5, 4),
	PathTile = Vector3.new(4, 0.25, 4),
	PathEdge = Vector3.new(4, 0.25, 4),
	PathCorner = Vector3.new(4, 0.25, 4),
	MerchantStall = Vector3.new(13, 3, 3),
	Shopkeeper = Vector3.new(4, 7, 3),
	ShopkeeperStall = Vector3.new(13, 3, 3),
	StarfallShrine = Vector3.new(11, 6, 11),
	TradeBoothTeal = Vector3.new(4, 3, 2),
	TradeBoothCrimson = Vector3.new(4, 3, 2),
	MarketArch = Vector3.new(1, 12, 1),
	NoticeBoard = Vector3.new(6, 8, 1),
	VillageGate = Vector3.new(1, 12, 1),
}

--[[
	A landmark's prompt. InteractClient draws it (ring, floating icon and
	title from InteractStyle's `kind`, the "Interact" label); the prompt itself
	is never shown. ObjectText is the name under the header.
]]
local function interactPrompt(host, name, action, object, range, kind)
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name, prompt.ActionText, prompt.ObjectText = name, action, object
	prompt.MaxActivationDistance, prompt.RequiresLineOfSight = range, false
	prompt.Style = Enum.ProximityPromptStyle.Custom
	prompt:SetAttribute("InteractKind", kind)
	prompt.Parent = host
	CollectionService:AddTag(prompt, "Interact")
	return prompt
end

local function invisible(parent, name, cf, size)
	local p = Instance.new("Part")
	p.Name, p.Size, p.CFrame = name, size or Vector3.new(1, 1, 1), cf
	p.Transparency, p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery = 1, true, false, false, false
	p.Parent = parent
	return p
end

local function standIn(name)
	local m = Instance.new("Model")
	m.Name = name
	m:SetAttribute("Placeholder", true)
	local size = FALLBACK_SIZE[name] or Vector3.new(4, 4, 4)
	local p = Instance.new("Part")
	p.Name = "Body"
	p.Size = size
	p.CFrame = CFrame.new(0, size.Y / 2, 0)
	p.Anchored = true
	p.Color = Color3.fromRGB(120, 110, 130)
	p.Material = Enum.Material.SmoothPlastic
	p.Parent = m
	m.WorldPivot = CFrame.identity
	return m
end

local function template(name)
	local library = ServerStorage:FindFirstChild("VillageAssets")
	local found = library and library:FindFirstChild(name)
	if found then
		return found:Clone()
	end
	warn("[SpawnHub] ServerStorage.VillageAssets." .. name .. " is missing; using a stand-in box")
	return standIn(name)
end

-- A floating name over a landmark, readable from across the plaza.
local function label(part, title, subtitle, height)
	local gui = Instance.new("BillboardGui")
	gui.Name = "Label"
	-- Sized in studs (a BillboardGui's Size scale is studs), so it shrinks
	-- with distance like a real sign instead of piling up on screen.
	gui.Size = UDim2.fromScale(12, 2.6)
	gui.StudsOffsetWorldSpace = Vector3.new(0, height, 0)
	gui.MaxDistance = 70
	gui.LightInfluence = 0
	-- Drawn over the village's own roofs and canopies (the merchant's stall
	-- and the trade booths hid theirs), instead of being raised above them.
	-- MaxDistance keeps it to the plaza.
	gui.AlwaysOnTop = true
	gui.Adornee = part
	local function line(text, y, h, color)
		local t = Instance.new("TextLabel")
		t.BackgroundTransparency = 1
		t.Size = UDim2.fromScale(1, h)
		t.Position = UDim2.fromScale(0, y)
		t.FontFace = Theme.Fonts.Heading
		t.TextScaled = true
		t.TextColor3 = color
		t.TextStrokeColor3 = Color3.fromRGB(30, 22, 18)
		t.TextStrokeTransparency = 0
		t.Text = text
		t.Parent = gui
	end
	line(title, 0, 0.58, Color3.fromRGB(255, 226, 150))
	if subtitle then
		line(subtitle, 0.6, 0.4, Color3.fromRGB(236, 232, 220))
	end
	gui.Parent = part
	return gui
end

-- The VFX pack's drifting sparkle (Radiant Treasure's "Sparkles", emitted
-- from a box volume), found once. Nil when the pack is not in this place.
local sparkleTemplate = nil
local function findSparkle()
	if sparkleTemplate == nil then
		sparkleTemplate = false
		local pack = ReplicatedStorage:FindFirstChild("assets(VFX for use)")
		for _, d in (if pack then pack:GetDescendants() else {}) do
			if d:IsA("ParticleEmitter") and d.Name == "Sparkles" and d.Parent and d.Parent.Name == "Area"
				and d.Parent.Parent and d.Parent.Parent.Name == "Day 14 - Radiant Treasure" then
				sparkleTemplate = d
				break
			end
		end
	end
	return sparkleTemplate or nil
end

-- Fills an invisible box with tinted sparkles.
local function sparkles(parent, cf, size, color, rate)
	local template = findSparkle()
	if not template then
		return
	end
	local host = invisible(parent, "Sparkles", cf, size)
	local emitter = template:Clone()
	emitter.Color = ColorSequence.new(color)
	emitter.Rate = rate
	emitter.Parent = host
end

-- Cell helpers ---------------------------------------------------------------

local function key(bx, bz)
	return bx .. "," .. bz
end

local function hash(bx, bz, salt)
	local h = bit32.bxor(bx * 73856093 % 4294967296, bz * 19349663 % 4294967296, salt * 83492791)
	h = bit32.bxor(h, bit32.rshift(h, 13)) * 1274126177 % 4294967296
	return bit32.band(bit32.bxor(h, bit32.rshift(h, 16)), 0xffff) / 65536
end

-- What the floor is, cell by cell: "plaza" | "path". Main roads are four
-- cells (16 studs) wide, as wide as the gates; lanes at least two. Every path
-- leads somewhere you can use (a gate, the shrine, a stall, the market, the
-- training yard, the notice board), but one: the lane to the FUTURE plot.
local function planFloor()
	local floor = {}
	local function set(bx, bz, kind)
		if floor[key(bx, bz)] ~= "plaza" then
			floor[key(bx, bz)] = kind
		end
	end
	local function rect(bx0, bz0, bx1, bz1, kind)
		for bx = math.min(bx0, bx1), math.max(bx0, bx1) do
			for bz = math.min(bz0, bz1), math.max(bz0, bz1) do
				set(bx, bz, kind)
			end
		end
	end
	-- The plaza round the shrine, the town's centre.
	for bx = -8, 7 do
		for bz = -8, 7 do
			local x, z = bx * CELL + 2, bz * CELL + 2
			if x * x + z * z <= 26.5 * 26.5 then
				set(bx, bz, "plaza")
			end
		end
	end
	-- The market square, east, with the east road running through it.
	rect(9, -7, 18, 6, "plaza")
	-- Main roads: south (spawn) and west out to their gates, east through
	-- the market to its gate, and the lane north to the merchant's yard.
	rect(-2, 6, 1, 23, "path")
	rect(7, -2, 23, 1, "path")
	rect(-23, -2, -7, 1, "path")
	rect(-2, -13, 1, -7, "path")
	rect(-4, -14, 3, -12, "path")
	-- The Shopkeeper's forecourt, off the west road.
	rect(-16, -4, -11, -3, "path")
	-- The training yard, north-west, and its lane down to the west road.
	rect(-14, -16, -7, -11, "path")
	rect(-9, -10, -8, -3, "path")
	-- By the notice board, beside the spawn.
	rect(-5, 8, -3, 11, "path")
	-- FUTURE: a lane off the south road to an empty paved plot, kept for the
	-- next building (nothing stands on it yet).
	rect(2, 16, 7, 17, "path")
	rect(8, 13, 13, 20, "plaza")
	return floor
end

local DIRS = {
	{ 1, 0 }, -- +X
	{ 0, -1 }, -- -Z
	{ -1, 0 }, -- -X
	{ 0, 1 }, -- +Z
}

-- Turns of 90 degrees about +Y that take local +X to DIRS[i]: CFrame.Angles(0,
-- turn * pi/2, 0) sends +X to (cos, 0, -sin), so turn i-1.
local function layFloor(parent, floor, origin)
	local folder = Instance.new("Folder")
	folder.Name = "Floor"
	folder.Parent = parent
	local count = 0
	for k, kind in floor do
		local bx, bz = string.match(k, "(-?%d+),(-?%d+)")
		bx, bz = tonumber(bx), tonumber(bz)
		local open = {}
		for i, d in DIRS do
			open[i] = floor[key(bx + d[1], bz + d[2])] == nil
		end
		local name, turn
		if kind == "plaza" then
			name = if hash(bx, bz, 1) < 0.35 then "PlazaTileMoss" else "PlazaTile"
			turn = math.floor(hash(bx, bz, 2) * 4)
		else
			-- A corner: grass on local +X and +Z, i.e. on DIRS[i] and DIRS[i-1].
			for i = 1, 4 do
				local prev = if i == 1 then 4 else i - 1
				if open[i] and open[prev] then
					name, turn = "PathCorner", i - 1
					break
				end
			end
			if not name then
				for i = 1, 4 do
					if open[i] then
						name, turn = "PathEdge", i - 1
						break
					end
				end
			end
			if not name then
				name, turn = "PathTile", math.floor(hash(bx, bz, 3) * 4)
			end
		end
		local tile = template(name)
		tile:PivotTo(origin * CFrame.new(bx * CELL + 2, 0, bz * CELL + 2) * CFrame.Angles(0, turn * math.pi / 2, 0))
		tile.Parent = folder
		count += 1
		if count % 40 == 0 then
			task.wait()
		end
	end
	return folder
end

local function floorTop(floor, x, z)
	local kind = floor[key(math.floor(x / CELL), math.floor(z / CELL))]
	return if kind == "plaza" then PLAZA_TOP elseif kind == "path" then PATH_TOP else 0
end

function Hub.build(surfaceY)
	local previous = workspace:FindFirstChild("StarfallHub")
	if previous then
		previous:Destroy()
	end
	local hub = Instance.new("Model")
	hub.Name = "StarfallHub"
	hub.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	local origin = CFrame.new(0, surfaceY, 0)
	local floor = planFloor()
	layFloor(hub, floor, origin)

	local function folder(name)
		local f = Instance.new("Folder")
		f.Name = name
		f.Parent = hub
		return f
	end
	local market = folder("Market")
	local buildings = folder("Buildings")
	local dressing = folder("Dressing")

	-- A village model, front (-Z) looking along `facing`.
	local function asset(name, x, z, facing, parent)
		local model = template(name)
		local at = Vector3.new(x, floorTop(floor, x, z), z)
		model:PivotTo(origin * CFrame.lookAt(at, at + facing))
		model.Parent = parent or hub
		return model
	end
	-- A placeable decor piece, centred on (x, z). Their front is +Z, so it
	-- looks along `facing` with its back turned the other way. A piece of
	-- several cells pivots on its first cell and runs to its right and back,
	-- so it is shifted to centre its whole footprint.
	local function decor(id, x, z, facing)
		local model = DecorModels.build(id, true)
		if not model then
			warn("[SpawnHub] no decor piece " .. id)
			return
		end
		local cells = DecorModels.cells(id) or { 1, 1, 1 }
		local centre = Vector3.new((cells[1] - 1) * CELL / 2, 0, -(cells[3] - 1) * CELL / 2)
		local at = Vector3.new(x, floorTop(floor, x, z), z)
		local turn = CFrame.lookAt(at, at - facing)
		model:PivotTo(origin * turn * CFrame.new(-centre))
		if not DECOR_LAMPS[id] then
			for _, part in model:GetDescendants() do
				if part:IsA("BasePart") and part:GetAttribute("Glow") then
					part.Material = Enum.Material.SmoothPlastic
				end
			end
		end
		model.Parent = dressing
		return model
	end
	local N, S, E, W = Vector3.new(0, 0, -1), Vector3.new(0, 0, 1), Vector3.new(1, 0, 0), Vector3.new(-1, 0, 0)

	-- Trees, shrubs and flowers from the world's own ground cover
	-- (ReplicatedStorage.TerrainAssets, place assets), stood on the floor.
	-- Nothing when the place has no such model.
	local greenery = folder("Greenery")
	local terrainAssets = ReplicatedStorage:FindFirstChild("TerrainAssets")
	local function nature(kind, name, x, z, turn, scale)
		local source = terrainAssets and terrainAssets:FindFirstChild(kind)
		source = source and source:FindFirstChild(name)
		if not source then
			return nil
		end
		local model = source:Clone()
		if not model:IsA("Model") then
			local wrap = Instance.new("Model")
			wrap.Name = name
			model.Parent = wrap
			model = wrap
		end
		if scale and scale ~= 1 then
			model:ScaleTo(model:GetScale() * scale)
		end
		for _, d in model:GetDescendants() do
			if d:IsA("BasePart") then
				d.Anchored = true
			elseif d:IsA("Script") or d:IsA("LocalScript") then
				d:Destroy()
			end
		end
		local cf, size = model:GetBoundingBox()
		local foot = cf.Position.Y - size.Y / 2
		local at = Vector3.new(x, floorTop(floor, x, z), z)
		local pivot = model:GetPivot()
		model:PivotTo(origin * CFrame.new(at) * CFrame.Angles(0, math.rad(turn or 0), 0)
			* CFrame.new(pivot.Position.X - cf.Position.X, pivot.Position.Y - foot, pivot.Position.Z - cf.Position.Z)
			* pivot.Rotation)
		model.Parent = greenery
		return model
	end
	local FLOWERS = {
		"rose_flower_red", "rose_flower_pink", "yellow_tulip_flower", "pink_tulip_flower", "lavender_flower",
		"white_daisie_flower", "purple_daisie_flower", "bluebells_flower", "orange_tulip_flower", "poppie_flower",
	}
	-- A bed of mixed flowers in a w x d stud box, the same every server.
	local function flowerBed(x, z, w, d, count, salt)
		for i = 1, count do
			local fx = x + (hash(i, salt, 11) - 0.5) * w
			local fz = z + (hash(i, salt, 12) - 0.5) * d
			local pick = FLOWERS[math.floor(hash(i, salt, 13) * #FLOWERS) + 1]
			nature("Flowers", pick, fx, fz, hash(i, salt, 14) * 360)
		end
	end

	-- The prompt for a stall's keeper: shown while the player is anywhere in
	-- a ring round the whole stall (centred on the keeper, who stands in the
	-- middle of it), so the ring IS the range.
	local STALL_RING = 12
	local function stallPrompt(root, stallModel, name, action, object, kind)
		local prompt = interactPrompt(root, name, action, object, STALL_RING + 0.5, kind)
		-- The header clears the stall's canopy and sign rather than sitting in them.
		prompt:SetAttribute("InteractHeaderLift", 4.5)
		local centre = root.Position
		prompt:SetAttribute("InteractRingAt", Vector3.new(centre.X, stallModel:GetPivot().Y, centre.Z))
		prompt:SetAttribute("InteractRadius", STALL_RING)
		return prompt
	end
	local function keeperIn(stallModel, assetName, spotName, name)
		local spot = stallModel:GetAttribute("Anchor_" .. spotName) or Vector3.new(0, 0, 0.5)
		local npc = template(assetName)
		npc.Name = name
		npc:PivotTo(stallModel:GetPivot() * CFrame.new(spot))
		npc.Parent = hub
		local npcRoot = npc:FindFirstChild("HumanoidRootPart") or npc.PrimaryPart
		if not npcRoot then
			npcRoot = invisible(npc, "HumanoidRootPart", npc:GetPivot() * CFrame.new(0, 3, 0))
			npc.PrimaryPart = npcRoot
		end
		return npcRoot
	end

	-- The shrine: the middle of the town ------------------------------------------
	local shrine = asset("StarfallShrine", 0, 0, S)
	-- The prompt hangs in the middle of the dais, so its range is a circle
	-- round the shrine that matches the ring.
	local SHRINE_RING = 14
	local wishHost = invisible(shrine, "WishPrompt", shrine:GetPivot() * CFrame.new(0, 3, 0), Vector3.new(2, 2, 2))
	interactPrompt(wishHost, "StarfallWish", "Make a Wish", "Starfall Shrine", SHRINE_RING + 0.5, "wish")
		:SetAttribute("InteractRadius", SHRINE_RING)
	-- Drifting sparkles from the VFX pack: gold round the floating star, violet
	-- rising from the star-well toward it.
	sparkles(shrine, shrine:GetPivot() * CFrame.new(0, 17.5, 0), Vector3.new(11, 9, 11), Color3.fromRGB(255, 214, 120), 8)
	sparkles(shrine, shrine:GetPivot() * CFrame.new(0, 9, 0), Vector3.new(7, 8, 7), Color3.fromRGB(170, 140, 255), 6)
	-- Benches round the plaza, outside the ring, turned to the star.
	for _, b in { { 16, 16 }, { -16, 16 }, { 16, -16 }, { -16, -16 } } do
		decor("WoodenBench", b[1], b[2], -Vector3.new(b[1], 0, b[2]).Unit)
	end
	for _, f in { { 22, 8 }, { 22, -8 }, { -22, 8 }, { -22, -8 }, { 8, -22 }, { -8, -22 } } do
		decor("FlowerPot", f[1], f[2], S)
	end

	-- The merchant, at the head of the north lane ---------------------------------
	local stall = asset("MerchantStall", 0, -58, S)
	local merchantRoot = keeperIn(stall, "Merchant", "MerchantSpot", "StarfallMerchant")
	stallPrompt(merchantRoot, stall, "StarfallShop", "Browse Aspects", "Starfall Merchant", "shop")
	decor("Barrel", -14, -62, S)
	decor("SupplyCrate", -14, -56, S)
	decor("Barrel", 14, -56, S)
	decor("CrystalCluster", 14, -62, S)

	-- The Shopkeeper, by the west road, where players come home from the
	-- wilds: he buys what they carry and sells a few essentials
	-- (ShopkeeperService, ShopkeeperClient).
	local shopStall = asset("ShopkeeperStall", -52, -24, S)
	local keeperRoot = keeperIn(shopStall, "Shopkeeper", "ShopkeeperSpot", "Shopkeeper")
	stallPrompt(keeperRoot, shopStall, "VillageShopkeeper", "Trade", "Shopkeeper", "trader")
	decor("HayBale", -68, -20, E)
	decor("SupplyCrate", -36, -28, W)

	-- The market square, east: two trade booths across the road ----------------
	-- No prompts on the pads: standing on one is being ready (TradeStations).
	asset("MarketArch", 32, 0, E, market)
	local stations = Instance.new("Folder")
	stations.Name = "TradingStations"
	stations.Parent = hub
	for i, spec in { { "TradeBoothTeal", -18 }, { "TradeBoothCrimson", 18 } } do
		-- Facing east, so the trade line (the booth's Z) runs east-west.
		local station = asset(spec[1], 56, spec[2], E, stations)
		station.Name = "Exchange" .. i
		-- A Seat on each cushion, facing the table (a Seat seats you looking
		-- along its -Z, so the -Z cushion's is turned round). Walking into
		-- one sits you down; TradeStations starts the trade when both are taken.
		for _, side in { "A", "B" } do
			local at = station:GetAttribute("Anchor_Pad" .. side) or Vector3.new(0, 1.25, if side == "A" then -3 else 3)
			local seat = Instance.new("Seat")
			seat.Name = "Position" .. side
			seat.Size = Vector3.new(2.2, 0.4, 2.2)
			seat.CFrame = station:GetPivot() * CFrame.new(at - Vector3.new(0, 0.2, 0))
				* (if side == "A" then CFrame.Angles(0, math.pi, 0) else CFrame.identity)
			seat.Transparency = 1
			seat.Anchored = true
			seat.CanCollide = false
			seat.Parent = station
		end
		if i == 1 then
			label(invisible(station, "LabelHost", station:GetPivot() * CFrame.new(0, 14, 0)), "Trading Post", "Sit on a cushion with your partner", 2)
		end
	end
	decor("Fountain", 56, 0, S)
	decor("SupplyCrate", 72, -28, W)
	decor("Barrel", 72, -24, W)
	decor("Barrel", 40, 28, E)
	decor("HayBale", 72, 28, W)
	decor("SupplyCrate", 40, -28, E)
	for _, l in { { 38, -30 }, { 74, -30 }, { 38, 30 }, { 74, 30 } } do
		decor("LampPost", l[1], l[2], if l[1] < 56 then E else W)
	end

	-- The notice board, beside the spawn and turned to face it: the first
	-- thing a player sees on the left. Its prompt opens the updates window
	-- (NoticeBoardClient, Shared.UI.Notices).
	local spawnAt = Vector3.new(Hub.SpawnPoint.X, 0, Hub.SpawnPoint.Z)
	local board = asset("NoticeBoard", -14, 38, (spawnAt - Vector3.new(-14, 0, 38)).Unit, buildings)
	local boardHost = invisible(board, "ReadPrompt", board:GetPivot() * CFrame.new(0, 4.5, -1.2), Vector3.new(4, 4, 1))
	interactPrompt(boardHost, "VillageNotices", "Read", "Notice Board", 6.5, "notice"):SetAttribute("InteractRadius", 6)

	-- Gates on the three roads out ------------------------------------------------
	for _, g in { { 0, 92, S }, { 92, 0, E }, { -92, 0, W } } do
		asset("VillageGate", g[1], g[2], g[3], buildings)
	end

	-- Training yard, north-west: dummies that take hits like enemies. ----------
	local EnemyService = require(ServerScriptService:WaitForChild("EnemyService"))
	for _, d in { { -44, -50 }, { -50, -58 }, { -38, -58 } } do
		local dummy = decor("TrainingDummy", d[1], d[2], E)
		if dummy then
			EnemyService.adopt("TrainingDummy", dummy)
		end
	end
	decor("WeaponRack", -54, -48, E)
	decor("ArcheryTarget", -54, -60, E)
	decor("HayBale", -32, -62, E)
	decor("ArmorStand", -32, -48, W)

	-- FUTURE plot, south-east: paved and empty, with a sign at its lane. -------
	decor("Signpost", 30, 62, W)

	-- Dressing on the grass (no paths: nothing here to use) -----------------------
	-- The well and a campfire ring, south-west of the spawn.
	decor("Well", -30, 58, E)
	decor("WaterTrough", -38, 52, E)
	decor("Campfire", -40, 78, S)
	decor("WoodenBench", -40, 72, S)
	decor("WoodenBench", -40, 84, N)
	decor("WoodenBench", -46, 78, E)
	decor("WoodenBench", -34, 78, W)
	decor("FirewoodPile", -50, 84, E)
	-- A fenced garden by the west road.
	for x = -76, -52, 4 do
		decor("WoodFence", x, 34, S)
		decor("WoodFence", x, 54, S)
	end
	for z = 38, 50, 4 do
		decor("WoodFence", -76, z, E)
		decor("WoodFence", -52, z, E)
	end
	decor("Scarecrow", -64, 44, S)
	decor("HayBale", -58, 40, E)
	decor("Beehive", -70, 40, E)
	decor("FlowerPot", -70, 50, E)
	decor("FlowerPot", -58, 50, E)

	-- Lamps along the roads, both sides, alternating ------------------------------
	for _, l in {
		{ 12, 28 }, { -12, 52 }, { 12, 52 }, { -12, 64 }, { 12, 76 }, { -12, 88 }, { 12, 88 },
		{ -30, 12 }, { -54, 12 }, { -78, 12 }, { -40, -12 }, { -78, -12 },
		{ 28, 12 }, { 28, -12 }, { 84, 12 }, { 84, -12 },
		{ 12, -30 }, { -12, -30 }, { 12, -46 }, { -12, -46 },
	} do
		decor("LampPost", l[1], l[2], if math.abs(l[1]) < 14 then (if l[1] > 0 then W else E) else (if l[2] > 0 then N else S))
	end
	decor("Signpost", 12, 40, S)

	-- Greenery ---------------------------------------------------------------------
	-- Shade trees in the gaps between the quarters, pines either side of each
	-- gate, shrubs along the roads, flower beds round the plaza.
	for i, t in {
		{ -24, -38, "maple_tree_summer" }, { 22, -36, "maple_tree_spring" },
		{ 24, 32, "OakTreeFitted1" }, { -28, 30, "maple_tree_summer" },
		{ 86, -42, "OakTreeFitted2" }, { 86, 40, "maple_tree_spring" },
		{ -84, -40, "OakTreeFitted1" }, { -88, 42, "maple_tree_summer" },
		{ -62, 80, "OakTreeFitted2" }, { 78, 68, "maple_tree_summer" },
		{ -74, -62, "maple_tree_spring" }, { 30, -70, "OakTreeFitted2" },
		{ 52, -54, "OakTreeFitted1" }, { -22, 86, "maple_tree_spring" },
	} do
		nature("Trees", t[3], t[1], t[2], (i * 73) % 360)
	end
	for _, p in { { -18, 94 }, { 18, 94 }, { 94, -18 }, { 94, 18 }, { -94, -18 }, { -94, 18 } } do
		nature("Trees", "PineTreeFitted1", p[1], p[2], (p[1] + p[2]) % 360)
	end
	for i, s in {
		{ -16, 58 }, { 16, 46 }, { -16, 80 }, { 16, 84 }, { -52, 28 }, { -76, 28 },
		{ 32, -58 }, { 72, -58 }, { -22, -66 }, { 22, -66 }, { 60, -40 }, { 40, -40 },
	} do
		nature("Shrubs", if i % 2 == 0 then "bush_medium" else "bush_medium_v2", s[1], s[2], i * 41)
	end
	for i, b in {
		{ 18, 24, 6, 4 }, { -18, 24, 6, 4 }, { 28, -18, 4, 6 }, { -24, -18, 4, 6 },
		{ -24, 44, 3, 6 }, { 28, 58, 4, 3 }, { -64, 50, 8, 3 },
	} do
		flowerBed(b[1], b[2], b[3], b[4], 9, i)
	end

	hub.WorldPivot = origin
	hub.Parent = workspace
	return hub
end

return Hub
