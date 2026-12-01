--[[
	CreatureBrain

	What an ordinary creature wants, tick by tick: who it is after, whether it
	has noticed them yet, where it stands while it fights, and what it does
	with its time when nobody is about. Its moves stay in its trait, its
	temperament is data (Creatures.Temperaments), and GroundNav does the
	walking. Bosses never come here; they own their whole tick.

	  Brain.target(entry, position, now) -> player?, root?
	      Who it is after right now, or nil. Noticing takes a beat (the "!"),
	      needs a line of sight unless you are close enough to be heard, and
	      a creature that loses sight of you goes to where it last saw you,
	      looks about (the "?"), and goes home.
	  Brain.idle(entry, position, dt, now) -> goal?
	      Everything it does without a target. Walkers are moved here; a
	      hopper or flyer gets back the point to make for (EnemyService moves
	      those with their own state machines).
	  Brain.engage(entry, targetPosition, dt, speed, reach) -> handled
	      Footwork in a melee fight, per style: closing on its own side,
	      waiting its turn (attack tokens), circling, breaking off after an
	      exchange, running when badly hurt, and giving up on a target it
	      cannot reach.
	  Brain.keepBand(entry, targetPosition, dt, speed, near, far) -> handled
	      The same for casters: stay between near and far, strafing, and find
	      a line of sight.
	  Brain.flyGoal(entry, position, targetPosition, dt, now) -> goal?, speedScale
	      Where a plain flyer heads in a chase (swoops and drifts).
	  Brain.hurt(entry, dealer), Brain.alert(entry, player), Brain.forget(entry)

	THE "AWARENESS" ATTRIBUTE on the model says what it is doing: calm,
	alert, engaged, hunt, search, return, flee. StarterPlayerScripts.
	CreatureAwareness pops the "!" and "?" from it.

	AN EXCHANGE is noticed without asking the trait anything: a trait only
	calls engage when it is not busy with a move, so a gap between two calls
	means it just attacked.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local EnemyConfig = require(Shared:WaitForChild("Enemies"):WaitForChild("EnemyConfig"))
local TerrainConfig = require(Shared:WaitForChild("Terrain"):WaitForChild("TerrainConfig"))

local CreatureKit = require(script.Parent.CreatureKit)
local GroundNav = require(script.Parent.GroundNav)
local Temperaments = require(script.Parent.Temperaments)

local SAFE_RADIUS = EnemyConfig.Spawning.safeBlocks * TerrainConfig.StudSize
local CAVE_DEPTH = EnemyConfig.Spawning.caveDepth

-- A character's root is about this far over its feet.
local ROOT_DROP = 3
-- Same-kind creatures within this many studs join a fight one of them starts.
local PACK_RADIUS = 26
-- Melee "turns" on one player at once: a big body takes two.
local TOKEN_CAPACITY = 3

local sqrt = math.sqrt
local random = math.random

local Brain = {}

-- ---------------------------------------------------------------------------
-- State
-- ---------------------------------------------------------------------------

local function mindOf(entry)
	local mind = entry.mind
	if not mind then
		mind = Temperaments.of(entry.name, entry.def)
		entry.mind = mind
	end
	return mind
end
Brain.mind = mindOf

local function brainOf(entry)
	local brain = entry.brain
	if brain then
		return brain
	end
	local now = os.clock()
	brain = {
		awareness = "calm",
		nextScanAt = now + random() * 0.3,
		lastSeenAt = 0,
		visibleAt = 0,
		visible = false,
		idleUntil = now + random() * 3,
		glanceAt = 0,
		hurtBy = setmetatable({}, { __mode = "k" }),
		ignore = setmetatable({}, { __mode = "k" }),
		strafeSide = if random() < 0.5 then -1 else 1,
		strafeFlipAt = 0,
		slotOffset = (random() - 0.5) * 1.3,
		weavePhase = random() * 10,
		recoverUntil = 0,
		tokenCooldown = 0,
		curiousAt = now + 6 + random() * 10,
	}
	entry.brain = brain
	return brain
end

local function setAwareness(entry, brain, state: string)
	if brain.awareness ~= state then
		brain.awareness = state
		entry.model:SetAttribute("Awareness", state)
	end
end

local function between(range): number
	return range[1] + random() * (range[2] - range[1])
end

local function flatDistance(a: Vector3, b: Vector3): number
	local dx, dz = a.X - b.X, a.Z - b.Z
	return sqrt(dx * dx + dz * dz)
end

local function flatUnit(v: Vector3): Vector3?
	local m = sqrt(v.X * v.X + v.Z * v.Z)
	if m < 1e-3 then
		return nil
	end
	return Vector3.new(v.X / m, 0, v.Z / m)
end

local function rotate(v: Vector3, angle: number): Vector3
	local c, s = math.cos(angle), math.sin(angle)
	return Vector3.new(v.X * c + v.Z * s, 0, -v.X * s + v.Z * c)
end

-- ---------------------------------------------------------------------------
-- Who
-- ---------------------------------------------------------------------------

local function rootOf(player: Player?)
	local character = player and player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if root and humanoid and humanoid.Health > 0 then
		return root
	end
	return nil
end

local function inSafeZone(p: Vector3): boolean
	return p.X * p.X + p.Z * p.Z < SAFE_RADIUS * SAFE_RADIUS
end

-- Wild flyers leave players in caves alone (see EnemyService history).
local function surfaceOnly(entry): boolean
	return entry.wild == true and entry.def.movement == "Fly" and not entry.def.seesThroughWalls
end

local function underground(player: Player): boolean
	local depth = player:GetAttribute("Depth")
	return type(depth) == "number" and depth >= CAVE_DEPTH
end

-- The root of a player this creature may go after at all, or nil.
local function eligible(entry, player: Player)
	local root = rootOf(player)
	if not root then
		return nil
	end
	if entry.wild and inSafeZone(root.Position) then
		return nil
	end
	if entry.def.passive and not (entry.provokedBy and entry.provokedBy[player]) then
		return nil
	end
	if surfaceOnly(entry) and underground(player) then
		return nil
	end
	return root
end

-- Its eye to your head, or failing that to your middle.
local function sees(entry, position: Vector3, root): boolean
	if entry.def.seesThroughWalls then
		return true
	end
	local eye = Vector3.new(position.X, position.Y - entry.feetOffset + entry.height * 0.8, position.Z)
	return GroundNav.canSee(eye, root.Position + Vector3.new(0, 1.5, 0))
		or GroundNav.canSee(eye, root.Position - Vector3.new(0, 0.5, 0))
end

local function nearestPlayer(position: Vector3, range: number)
	local best, bestRoot, bestDistance = nil, nil, range
	for _, player in ipairs(Players:GetPlayers()) do
		local root = rootOf(player)
		if root then
			local d = (root.Position - position).Magnitude
			if d < bestDistance then
				best, bestRoot, bestDistance = player, root, d
			end
		end
	end
	return best, bestRoot, bestDistance
end

-- ---------------------------------------------------------------------------
-- Turns (attack tokens)
-- ---------------------------------------------------------------------------

--[[
	At most TOKEN_CAPACITY "turns" of melee pressure on one player. A creature
	without one waits on a ring outside reach, circling, until one frees: a
	pack surrounds you and takes turns rather than stacking into one blob.
	Swarms and casters do not take turns.
]]
local tokens = setmetatable({}, { __mode = "k" })

local function tokenWeight(entry): number
	return if (entry.bodyRadius or 1) > 3 or entry.height > 9 then 2 else 1
end

local function releaseToken(entry, brain)
	local player = brain.token
	if player then
		local holders = tokens[player]
		if holders then
			holders[entry] = nil
		end
		brain.token = nil
	end
end

local function holdsToken(entry, brain, mind, player, now: number): boolean
	local style = mind.style
	if style == "swarm" or style == "kiter" or not player then
		return true
	end
	if brain.token == player then
		-- Held a long while without trading blows: someone else's go.
		if now - brain.tokenSince > 6 and (brain.lastExchangeAt or 0) < brain.tokenSince + 0.5 then
			releaseToken(entry, brain)
			brain.tokenCooldown = now + 1.5
			return false
		end
		return true
	end
	if brain.token then
		releaseToken(entry, brain)
	end
	if now < brain.tokenCooldown then
		return false
	end
	local holders = tokens[player]
	if not holders then
		holders = {}
		tokens[player] = holders
	end
	local used = 0
	for other, weight in pairs(holders) do
		if other.model.Parent == nil or other.chasing ~= player or (other.brain and other.brain.token ~= player) then
			holders[other] = nil
		else
			used += weight
		end
	end
	local weight = tokenWeight(entry)
	if used == 0 or used + weight <= TOKEN_CAPACITY then
		holders[entry] = weight
		brain.token = player
		brain.tokenSince = now
		return true
	end
	return false
end

-- ---------------------------------------------------------------------------
-- Target
-- ---------------------------------------------------------------------------

local function commit(entry, brain, player, root, now: number)
	entry.chasing = player
	brain.lastKnown = root.Position
	brain.lastSeenAt = now
	brain.visible = true
	brain.visibleAt = now + 0.3
	brain.unreachableSince = nil
	brain.noticed = nil
	setAwareness(entry, brain, "engaged")
	if not entry.def.passive then
		local Service = CreatureKit.service()
		if Service.alertPack then
			Service.alertPack(entry, player, PACK_RADIUS)
		end
	end
	return player, root
end

-- Lost them: go and look where they were last seen, then home.
local function drop(entry, brain, now: number)
	entry.chasing = nil
	releaseToken(entry, brain)
	brain.unreachableSince = nil
	brain.fleeUntil = nil
	if brain.lastKnown and mindOf(entry).gait ~= "still" then
		brain.searchArrived = false
		brain.searchUntil = nil
		brain.searchCap = now + 10
		setAwareness(entry, brain, "search")
	else
		setAwareness(entry, brain, "return")
	end
end

function Brain.target(entry, position: Vector3, now: number)
	local brain = brainOf(entry)
	local mind = mindOf(entry)
	local def = entry.def

	-- Already after someone.
	local chasing = entry.chasing
	if chasing then
		local root = eligible(entry, chasing)
		if root then
			local distance = (root.Position - position).Magnitude
			if distance <= def.giveUpRange then
				if now >= brain.visibleAt then
					brain.visibleAt = now + 0.3
					brain.visible = sees(entry, position, root)
				end
				-- Once it is after you, close by it knows where you are even
				-- with a ledge in the way: no losing you by stepping up onto
				-- a block over its head.
				if brain.visible or distance <= math.max(mind.hear * 1.6, 15) or not mind.sight then
					brain.lastKnown = root.Position
					brain.lastSeenAt = now
					if brain.awareness ~= "flee" then
						setAwareness(entry, brain, "engaged")
					end
					return chasing, root
				end
				if now - brain.lastSeenAt <= mind.memory then
					setAwareness(entry, brain, "hunt")
					return nil
				end
			end
		end
		drop(entry, brain, now)
	end

	-- Noticing someone: the beat before it comes.
	if brain.awareness == "alert" then
		local root = brain.noticed and eligible(entry, brain.noticed)
		if root and (root.Position - position).Magnitude <= def.giveUpRange then
			if now >= brain.noticeUntil then
				return commit(entry, brain, brain.noticed, root, now)
			end
			return nil
		end
		brain.noticed = nil
		setAwareness(entry, brain, "calm")
	end

	if now < brain.nextScanAt then
		return nil
	end
	brain.nextScanAt = now + 0.2 + random() * 0.1

	local best, bestRoot, bestDistance, bestUrgent = nil, nil, math.huge, false
	local provokedBy = entry.provokedBy
	for _, player in ipairs(Players:GetPlayers()) do
		local root = eligible(entry, player)
		if root then
			local distance = (root.Position - position).Magnitude
			local hurtAt = brain.hurtBy[player]
			local hurt = hurtAt ~= nil and now - hurtAt < 15
			-- A herd called onto someone needs no line of sight.
			local called = def.passive and provokedBy ~= nil and provokedBy[player] == true
			local range = if hurt then def.giveUpRange else def.aggroRange
			local ignored = not hurt and (brain.ignore[player] or 0) > now
			if distance < range and distance < bestDistance and not ignored then
				if hurt or called or distance <= mind.hear or not mind.sight or sees(entry, position, root) then
					best, bestRoot, bestDistance, bestUrgent = player, root, distance, hurt or called
				end
			end
		end
	end
	if not best then
		return nil
	end

	local delay = if bestUrgent then 0 else mind.notice
	if brain.awareness == "hunt" or brain.awareness == "search" then
		-- Already on edge.
		delay *= 0.3
	end
	if delay <= 0.05 then
		return commit(entry, brain, best, bestRoot, now)
	end
	brain.noticed = best
	brain.noticeUntil = now + delay * (0.8 + random() * 0.4)
	setAwareness(entry, brain, "alert")
	if mind.alert then
		CreatureKit.fx(mind.alert, entry.model, delay)
	end
	return nil
end

-- A packmate saw someone: come too, after a shorter beat of its own.
function Brain.alert(entry, player: Player)
	if entry.chasing or entry.behaviour then
		return
	end
	local brain = brainOf(entry)
	if brain.awareness == "alert" or not eligible(entry, player) or (brain.ignore[player] or 0) > os.clock() then
		return
	end
	brain.noticed = player
	brain.noticeUntil = os.clock() + 0.15 + random() * 0.35
	setAwareness(entry, brain, "alert")
end

-- Hit by a player: no beat, it turns on them (from further than it would
-- notice them, for a while).
function Brain.hurt(entry, dealer)
	if typeof(dealer) ~= "Instance" or not dealer:IsA("Player") then
		return
	end
	local brain = brainOf(entry)
	local now = os.clock()
	brain.hurtBy[dealer] = now
	brain.lastHurtAt = now
	brain.ignore[dealer] = nil
	if not entry.chasing then
		local root = eligible(entry, dealer)
		if root then
			commit(entry, brain, dealer, root, now)
		end
	end
end

function Brain.forget(entry)
	local brain = entry.brain
	if brain then
		releaseToken(entry, brain)
	end
end

-- ---------------------------------------------------------------------------
-- Idle
-- ---------------------------------------------------------------------------

local waterRay = RaycastParams.new()
waterRay.FilterType = Enum.RaycastFilterType.Include
waterRay.IgnoreWater = false

local isWaterAt = require(game:GetService("ServerScriptService"):WaitForChild("TerrainManager")).IsWaterAt
local STUD = TerrainConfig.StudSize

-- Water is Roblox Terrain; the blocks are Parts. Any terrain hit is water.
-- The chunk data first: the ray starts barely a block over the floor, inside
-- anything deeper, and a ray that starts in water never hits it - so the
-- shore's creatures used to wander out onto the sea bed.
local function wet(x: number, y: number, z: number): boolean
	if isWaterAt(math.floor(x / STUD), math.floor(y / STUD + 0.5), math.floor(z / STUD)) then
		return true
	end
	waterRay.FilterDescendantsInstances = { workspace.Terrain }
	return workspace:Raycast(Vector3.new(x, y + 5, z), Vector3.new(0, -4.5, 0), waterRay) ~= nil
end

-- Where the rest of its herd is, refreshed every few seconds.
local function herdCentre(entry, brain, position: Vector3, now: number): Vector3?
	if now < (brain.herdAt or 0) then
		return brain.herd
	end
	brain.herdAt = now + 3 + random()
	local sum, count = Vector3.zero, 0
	CreatureKit.service().forEachNear(position, 36, function(model, at)
		if model ~= entry.model and model.Name == entry.name then
			sum += at
			count += 1
		end
	end)
	brain.herd = if count > 0 then sum / count else nil
	return brain.herd
end

local function pickWander(entry, brain, mind, position: Vector3, now: number): Vector3?
	local home = entry.home
	local feet = position - Vector3.new(0, entry.feetOffset, 0)
	local herd = mind.herd and herdCentre(entry, brain, position, now)
	for _ = 1, 4 do
		local angle = random() * math.pi * 2
		local radius = mind.wander * (0.3 + 0.7 * sqrt(random()))
		local base = home
		if flatDistance(feet, home) < mind.wander * 0.5 then
			base = feet:Lerp(home, 0.5)
		end
		local x, z = base.X + math.cos(angle) * radius, base.Z + math.sin(angle) * radius
		if herd then
			x, z = x + (herd.X - x) * 0.45, z + (herd.Z - z) * 0.45
		end
		local y = GroundNav.floorAt(x, z, feet.Y, 2, mind.drop + 1)
		if y and not wet(x, y, z) then
			return Vector3.new(x, y, z)
		end
	end
	return nil
end

-- A flyer's patrol point: somewhere over its patch, at its own height.
local function pickHover(entry, mind, position: Vector3): Vector3
	local home = entry.home or position
	local angle = random() * math.pi * 2
	local radius = mind.wander * sqrt(random())
	local x, z = home.X + math.cos(angle) * radius, home.Z + math.sin(angle) * radius
	local ground = GroundNav.floorAt(x, z, home.Y, 8, 10) or home.Y
	local hover = (entry.def.hoverHeight or 2) + 1 + random() * 3
	return Vector3.new(x, ground + entry.feetOffset + hover, z)
end

local function goHome(entry, brain, mind, position: Vector3, dt: number, now: number, speed: number)
	local home = entry.home
	local gait = mind.gait
	if not home or flatDistance(position, home) <= math.max(4, mind.wander * 0.4) then
		brain.returnSince = nil
		brain.idleUntil = now + between(mind.pause)
		setAwareness(entry, brain, "calm")
		return nil
	end
	brain.returnSince = brain.returnSince or now
	if now - brain.returnSince > 14 then
		-- Cannot get back (fell into a pit, the way was dug out): this is home now.
		entry.home = position - Vector3.new(0, entry.feetOffset, 0)
		brain.returnSince = nil
		setAwareness(entry, brain, "calm")
		return nil
	end
	if gait == "walk" then
		GroundNav.seek(entry, home, speed * 0.7, dt, now, { arrive = 3, maxDrop = mind.drop + 2 })
		return nil
	elseif gait == "fly" then
		return home + Vector3.new(0, entry.feetOffset + (entry.def.hoverHeight or 2) + 2, 0)
	end
	return home
end

function Brain.idle(entry, position: Vector3, dt: number, now: number)
	local brain, mind = brainOf(entry), mindOf(entry)
	local gait = mind.gait
	if gait == "still" then
		return nil
	end
	local walker = gait == "walk"
	local def = entry.def
	local speed = def.speed or 6
	local awareness = brain.awareness

	-- The "!" beat: stop, and look at what it noticed.
	if awareness == "alert" then
		local root = rootOf(brain.noticed)
		if root and walker then
			GroundNav.hold(entry, flatUnit(root.Position - position), dt, now)
		end
		return if gait == "fly" then position else nil
	end

	-- After someone it lost: where they were last seen, then a look about.
	if awareness == "hunt" or awareness == "search" then
		local goal = brain.lastKnown
		if goal and not brain.searchArrived then
			local feetGoal = goal - Vector3.new(0, ROOT_DROP, 0)
			if walker then
				local status = GroundNav.seek(entry, feetGoal, speed * (if awareness == "hunt" then 1 else 0.75), dt, now, {
					arrive = 2.5, maxDrop = 6,
				})
				if status == "arrived" or status == "unreachable" or now > (brain.searchCap or math.huge) then
					brain.searchArrived = true
				end
				return nil
			elseif gait == "hop" then
				if flatDistance(position, goal) < 3 then
					brain.searchArrived = true
				else
					return feetGoal
				end
			else
				if (position - goal).Magnitude < 4 then
					brain.searchArrived = true
				else
					return goal + Vector3.new(0, def.hoverHeight or 2, 0)
				end
			end
		end
		if awareness == "search" then
			brain.searchUntil = brain.searchUntil or (now + 2.2 + random() * 1.6)
			if now >= brain.searchUntil then
				brain.searchUntil = nil
				setAwareness(entry, brain, "return")
				return nil
			end
		end
		-- Looking about.
		if walker then
			if now >= brain.glanceAt or not brain.glance then
				brain.glanceAt = now + 0.7 + random() * 0.6
				brain.glance = rotate(entry.facing or Vector3.new(0, 0, -1), (if random() < 0.5 then -1 else 1) * (0.8 + random() * 0.9))
			end
			GroundNav.hold(entry, brain.glance, dt, now)
		end
		return if gait == "fly" then position else nil
	end

	if awareness == "return" then
		return goHome(entry, brain, mind, position, dt, now, speed)
	end
	if awareness ~= "calm" then
		setAwareness(entry, brain, "calm")
	end

	-- Wandered (or was knocked) well off its patch: back.
	local home = entry.home
	if home and mind.wander > 0 and flatDistance(position, home) > mind.wander * 2 + 8 then
		setAwareness(entry, brain, "return")
		return nil
	end

	if walker then
		-- A shy animal keeps out of people's way.
		if mind.shy and def.passive then
			local _, root = nearestPlayer(position, mind.shy)
			if root then
				local away = flatUnit(position - root.Position) or rotate(Vector3.new(0, 0, -1), random() * 6.28)
				local feet = position - Vector3.new(0, entry.feetOffset, 0)
				-- It bolts rather than ambles.
				GroundNav.seek(entry, feet + away * (mind.shy + 6), speed * 1.15, dt, now, {
					arrive = 1, noPath = true, maxDrop = mind.drop,
				})
				brain.wanderGoal = nil
				brain.idleUntil = now + 0.8 + random()
				return nil
			end
		end

		-- A curious one trots over for a look at a passer-by.
		if mind.curious then
			if brain.curiousOf then
				local root = rootOf(brain.curiousOf)
				if root and now < brain.curiousUntil then
					local toward = flatUnit(root.Position - position)
					if toward and flatDistance(position, root.Position) > 6 then
						local spot = root.Position - toward * 4.5 - Vector3.new(0, ROOT_DROP, 0)
						GroundNav.seek(entry, spot, speed * 0.65, dt, now, { arrive = 1.5, noPath = true, maxDrop = mind.drop })
					else
						GroundNav.hold(entry, toward, dt, now)
					end
					return nil
				end
				brain.curiousOf = nil
				brain.idleUntil = now + 1
			elseif now >= brain.curiousAt then
				brain.curiousAt = now + 14 + random() * 18
				if random() < 0.55 then
					local player = nearestPlayer(position, 30)
					if player then
						brain.curiousOf = player
						brain.curiousUntil = now + 5 + random() * 4
						brain.wanderGoal = nil
					end
				end
			end
		end
	end

	if mind.wander <= 0 or not home then
		if walker then
			GroundNav.hold(entry, nil, dt, now)
		end
		return if gait == "fly" then (brain.hover or position) else nil
	end

	-- Idling between strolls: glancing about, grazing.
	if not brain.wanderGoal then
		if now < brain.idleUntil then
			if walker then
				if now >= brain.glanceAt then
					brain.glanceAt = now + 1.5 + random() * 3
					brain.glance = if random() < 0.6
						then rotate(entry.facing or Vector3.new(0, 0, -1), (random() - 0.5) * 2.6)
						else nil
				end
				GroundNav.hold(entry, brain.glance, dt, now)
				if mind.graze then
					CreatureKit.pose(entry, mind.graze)
				end
			end
			return if gait == "fly" then (brain.hover or position) else nil
		end
		if gait == "fly" then
			brain.wanderGoal = pickHover(entry, mind, position)
		else
			brain.wanderGoal = pickWander(entry, brain, mind, position, now)
		end
		brain.wanderGiveUp = now + 12
		if not brain.wanderGoal then
			brain.idleUntil = now + 1 + random()
			return nil
		end
		if walker and mind.graze then
			CreatureKit.pose(entry, "walk")
		end
	end

	local goal = brain.wanderGoal
	local arrived = false
	if walker then
		local status = GroundNav.seek(entry, goal, speed * mind.wanderSpeed, dt, now, {
			arrive = 1.2, noPath = true, maxDrop = mind.drop,
		})
		arrived = status == "arrived" or status == "blocked" or status == "unreachable" or status == "ledge"
	elseif gait == "hop" then
		arrived = flatDistance(position, goal) < 2.5
	else
		arrived = (position - goal).Magnitude < 2
	end
	if arrived or now > brain.wanderGiveUp then
		if gait == "fly" then
			brain.hover = goal
		end
		brain.wanderGoal = nil
		brain.idleUntil = now + between(mind.pause)
		return if gait == "fly" then goal else nil
	end
	return if walker then nil else goal
end

-- ---------------------------------------------------------------------------
-- Fighting for position
-- ---------------------------------------------------------------------------

local function noteExchange(entry, brain, mind, now: number)
	local last = brain.lastEngageAt
	brain.lastEngageAt = now
	-- A gap spent in the air (a jump, a fall, a knock) was not a blow.
	local air = GroundNav.airborneAt(entry)
	if last and now - last > 0.2 and now - last < 4 and not (air and air > last) then
		brain.lastExchangeAt = now
		if (mind.backoff or 0) > 0 then
			brain.recoverUntil = now + between(mind.recover)
		end
		if mind.style == "skirmisher" then
			releaseToken(entry, brain)
			brain.tokenCooldown = brain.recoverUntil + 0.3
		end
	end
end

-- Badly hurt: run for a few seconds, once a fight.
local function fleeing(entry, brain, mind, pivot: Vector3, toward: Vector3, speed: number, dt: number, now: number): boolean
	local flee = mind.flee
	if not flee then
		return false
	end
	if not brain.fleeUntil then
		if brain.fled or entry.health / (entry.maxHealth or entry.def.health) > flee.below then
			return false
		end
		brain.fled = true
		brain.fleeUntil = now + flee.seconds
		setAwareness(entry, brain, "flee")
	end
	if now >= brain.fleeUntil then
		brain.fleeUntil = nil
		setAwareness(entry, brain, "engaged")
		return false
	end
	if not brain.fleeGoal or now >= brain.fleeGoalAt then
		brain.fleeGoalAt = now + 0.7
		local away = rotate(-toward, (random() - 0.5) * 1.2)
		local feet = pivot - Vector3.new(0, entry.feetOffset, 0)
		brain.fleeGoal = feet + away * 16
	end
	GroundNav.seek(entry, brain.fleeGoal, speed * 1.2, dt, now, { arrive = 1, maxDrop = 4 })
	return true
end

local function slotPoint(entry, brain, mind, pivot: Vector3, targetPosition: Vector3, ring: number, distance: number, now: number): Vector3
	local ax, az = pivot.X - targetPosition.X, pivot.Z - targetPosition.Z
	local angle = math.atan2(az, ax) + brain.slotOffset * math.clamp(distance / 20, 0.2, 1)
	if mind.style == "stalker" then
		local root = rootOf(entry.chasing)
		if root then
			local back = -root.CFrame.LookVector
			local behind = math.atan2(back.Z, back.X)
			local diff = (behind - angle + math.pi) % (2 * math.pi) - math.pi
			angle += math.clamp(diff, -0.9, 0.9)
		end
	end
	local r = ring * 0.9
	local x = targetPosition.X + math.cos(angle) * r
	local z = targetPosition.Z + math.sin(angle) * r
	if (mind.style == "skirmisher" or mind.style == "swarm") and distance > ring + 4 then
		local len = sqrt(ax * ax + az * az)
		if len > 1e-3 then
			local w = math.sin(now * 2.4 + brain.weavePhase) * math.min(3, distance * 0.15)
			x += -az / len * w
			z += ax / len * w
		end
	end
	return Vector3.new(x, targetPosition.Y - ROOT_DROP, z)
end

local function circle(entry, brain, mind, toward: Vector3, distance: number, ring: number, speed: number, dt: number, now: number)
	if now >= brain.strafeFlipAt then
		brain.strafeFlipAt = now + 1.4 + random() * 2.2
		if random() < 0.55 then
			brain.strafeSide = -brain.strafeSide
		end
	end
	local side = Vector3.new(-toward.Z, 0, toward.X) * brain.strafeSide
	local radial = toward * math.clamp((distance - ring) / math.max(ring, 2), -1, 1) * 1.2
	local dir = side + radial
	local m = dir.Magnitude
	if m < 1e-3 then
		GroundNav.hold(entry, toward, dt, now)
		return
	end
	dir /= m
	local status = GroundNav.walk(entry, dir.X, dir.Z, speed * mind.strafe * dt, toward, {
		dt = dt, strafe = true, maxDrop = 1, jumps = false,
	})
	if status ~= "moved" then
		brain.strafeSide = -brain.strafeSide
	end
end

-- Cannot get to them: wait as near as it can, and in the end lose interest.
local function hopeless(entry, brain, now: number, distance: number, reach: number): boolean
	if distance <= reach + 1 then
		-- Got there after all.
		brain.unreachableSince = nil
	elseif GroundNav.unreachable(entry, now) then
		brain.unreachableSince = brain.unreachableSince or now
		if now - brain.unreachableSince > 8 and now - (brain.lastHurtAt or 0) > 5 and entry.chasing then
			brain.ignore[entry.chasing] = now + 10
			drop(entry, brain, now)
			setAwareness(entry, brain, "return")
			return true
		end
	end
	return false
end

function Brain.engage(entry, targetPosition: Vector3, dt: number, speed: number, reach: number): boolean
	if entry.state ~= "Grounded" then
		return false
	end
	local brain, mind = brainOf(entry), mindOf(entry)
	local now = os.clock()
	local pivot = entry.model:GetPivot().Position
	local ox, oz = targetPosition.X - pivot.X, targetPosition.Z - pivot.Z
	local distance = sqrt(ox * ox + oz * oz)
	local toward = if distance > 1e-3 then Vector3.new(ox / distance, 0, oz / distance) else (entry.facing or Vector3.new(0, 0, -1))

	noteExchange(entry, brain, mind, now)
	if fleeing(entry, brain, mind, pivot, toward, speed, dt, now) then
		return true
	end
	if hopeless(entry, brain, now, distance, reach) then
		return true
	end
	-- As near as it can get to someone it cannot reach (up on a pillar,
	-- over a gap): pacing about beneath them, watching, until the way opens
	-- (it keeps looking) or it gives up.
	if brain.unreachableSince and GroundNav.unreachable(entry, now) and distance <= reach + 10 then
		circle(entry, brain, mind, toward, distance, distance, speed * 0.7, dt, now)
		return true
	end

	local token = holdsToken(entry, brain, mind, entry.chasing, now)
	local recovering = now < brain.recoverUntil
	local ring = reach
	if recovering then
		ring = reach + mind.backoff
	elseif not token then
		ring = reach + 4 + (entry.bodyRadius or 1)
	end

	if distance > ring + 0.75 then
		local slot = slotPoint(entry, brain, mind, pivot, targetPosition, ring, distance, now)
		GroundNav.seek(entry, slot, speed, dt, now, {
			arrive = 0.6, maxDrop = math.max(mind.drop, 6),
			look = if distance < ring + 5 then toward else nil,
		})
		return true
	end

	if distance < ring - 1.5 then
		-- Closer than it wants to be: give ground, facing you.
		local side = Vector3.new(-toward.Z, 0, toward.X) * brain.strafeSide
		local back = pivot - toward * (ring - distance + 1) + side * 1.5
		local feetY = pivot.Y - entry.feetOffset
		local status = GroundNav.seek(entry, Vector3.new(back.X, feetY, back.Z), speed * 0.85, dt, now, {
			arrive = 0.5, look = toward, noPath = true, strafe = true, maxDrop = 1, jumps = false,
		})
		if status ~= "moving" then
			brain.strafeSide = -brain.strafeSide
			circle(entry, brain, mind, toward, distance, ring, speed, dt, now)
		end
		return true
	end

	if mind.style == "brute" and token and not recovering then
		GroundNav.hold(entry, toward, dt, now)
		return true
	end
	circle(entry, brain, mind, toward, distance, ring, speed, dt, now)
	return true
end

function Brain.keepBand(entry, targetPosition: Vector3, dt: number, speed: number, near: number, far: number): boolean
	if entry.state ~= "Grounded" then
		return false
	end
	local brain, mind = brainOf(entry), mindOf(entry)
	local now = os.clock()
	local pivot = entry.model:GetPivot().Position
	local ox, oz = targetPosition.X - pivot.X, targetPosition.Z - pivot.Z
	local distance = sqrt(ox * ox + oz * oz)
	local toward = if distance > 1e-3 then Vector3.new(ox / distance, 0, oz / distance) else (entry.facing or Vector3.new(0, 0, -1))
	local mid = (near + far) * 0.5

	brain.lastEngageAt = now
	if fleeing(entry, brain, mind, pivot, toward, speed, dt, now) then
		return true
	end
	if hopeless(entry, brain, now, distance, far) then
		return true
	end

	if distance > far or (not brain.visible and distance > near) then
		-- Closer, or round to where it can see you.
		local goal = Vector3.new(targetPosition.X - toward.X * (if brain.visible then mid else near), targetPosition.Y - ROOT_DROP,
			targetPosition.Z - toward.Z * (if brain.visible then mid else near))
		GroundNav.seek(entry, goal, speed, dt, now, {
			arrive = 1, maxDrop = math.max(mind.drop, 5), look = if distance < far + 6 then toward else nil,
		})
		return true
	end

	local side = Vector3.new(-toward.Z, 0, toward.X) * brain.strafeSide
	if distance < near then
		local feetY = pivot.Y - entry.feetOffset
		local back = pivot - toward * (mid - distance + 1) + side * 2
		local status = GroundNav.seek(entry, Vector3.new(back.X, feetY, back.Z), speed, dt, now, {
			arrive = 0.5, look = toward, noPath = true, strafe = true, maxDrop = 1, jumps = false,
		})
		if status ~= "moving" then
			-- Backed against something: sideways instead.
			brain.strafeSide = -brain.strafeSide
			circle(entry, brain, mind, toward, distance, mid, speed, dt, now)
		end
		return true
	end

	circle(entry, brain, mind, toward, distance, mid, speed, dt, now)
	return true
end

-- ---------------------------------------------------------------------------
-- Flyers
-- ---------------------------------------------------------------------------

--[[
	swoop   closes to an orbit, circles a moment, then dives straight through
	        you and out the other side, turns and does it again
	drift   weaves in on a slow sine, with a short lunge every few seconds
	other   nil: EnemyService's straight flight
]]
function Brain.flyGoal(entry, position: Vector3, targetPosition: Vector3, dt: number, now: number)
	local mind = mindOf(entry)
	local style = mind.style
	if style ~= "swoop" and style ~= "drift" then
		return nil, 1
	end
	local brain = brainOf(entry)
	local def = entry.def
	local hover = def.hoverHeight or 2
	local ax, az = position.X - targetPosition.X, position.Z - targetPosition.Z
	local d = sqrt(ax * ax + az * az)
	local fly = brain.fly
	if not fly then
		fly = { phase = "close", angle = math.atan2(az, ax), untilAt = 0, spin = if random() < 0.5 then -1 else 1, lungeAt = now + 2 + random() * 3 }
		brain.fly = fly
	end

	if style == "drift" then
		if fly.lungeUntil and now < fly.lungeUntil then
			return targetPosition + Vector3.new(0, hover * 0.3, 0), 2.1
		end
		if now >= fly.lungeAt and d < 16 then
			fly.lungeUntil = now + 0.55
			fly.lungeAt = now + 3.5 + random() * 3
		end
		local len = math.max(d, 1e-3)
		local weave = math.sin(now * 1.3 + brain.weavePhase) * math.min(6, d * 0.4)
		local goal = targetPosition + Vector3.new(-az / len * weave, hover + math.sin(now * 0.9 + brain.weavePhase) * 1.2, ax / len * weave)
		return goal, 1
	end

	local orbit = (def.contactRange or 4) * 1.6 + 5
	local centre = targetPosition + Vector3.new(0, hover + 1.5, 0)
	if fly.phase == "dash" then
		if now < fly.untilAt and (position - fly.to).Magnitude > 1.5 then
			return fly.to, 2.4
		end
		fly.phase = "close"
		fly.angle = math.atan2(az, ax)
	end
	if fly.phase == "close" then
		if d < orbit + 2.5 then
			fly.phase = "orbit"
			fly.untilAt = now + 0.9 + random() * 1.6
			fly.angle = math.atan2(az, ax)
		else
			return centre + Vector3.new(math.cos(fly.angle) * orbit, 0, math.sin(fly.angle) * orbit), 1
		end
	end
	fly.angle += fly.spin * ((def.speed or 10) / orbit) * 0.85 * dt
	if now >= fly.untilAt then
		fly.phase = "dash"
		fly.untilAt = now + 1.1
		local through = targetPosition + Vector3.new(0, hover * 0.4, 0)
		local dir = through - position
		fly.to = through + (if dir.Magnitude > 1e-3 then dir.Unit else Vector3.new(0, 0, 1)) * 8
		return fly.to, 2.4
	end
	return centre + Vector3.new(math.cos(fly.angle) * orbit, 0, math.sin(fly.angle) * orbit), 1.1
end

return Brain
