--[[
	EnemyService

	Spawns enemies, moves them, and hurts anyone they touch.

	  EnemyService.init()
	  EnemyService.spawn(name, position) -> model, reason
	  EnemyService.spawnNear(player, name, count) -> spawned, reason
	  EnemyService.despawnAll() -> count
	  EnemyService.damage(model, amount) -> alive
	  EnemyService.getStats()

	It owns the plumbing. What each enemy IS lives in
	ReplicatedStorage.Shared.Enemies.EnemyConfig, and what each one LOOKS like
	lives in ReplicatedStorage.EnemyAssets - so adding a third enemy is a config
	entry and a model, never a change here.

	NOT HUMANOIDS. Every part is anchored (in an articulated rig, only the
	root; see prepareModel) and the server sets the model's position outright
	on a fixed tick. Both enemies exist to close the distance and touch you;
	neither opens a door or takes cover, so this costs no physics simulation,
	imposes nothing on the art (rigged, loose or a single mesh all work), and
	makes "walks through walls" a property of the movement kind rather than an
	argument with the collision system.

	  Fly   straight at the target through anything, bobbing
	  Hop   arcs along the terrain surface, reading ground height from
	        TerrainManager so it climbs hills and drops into dug holes

	Positions, damage and death happen here, and the hit feedback (name plate,
	flash, damage number, death burst) is drawn by EnemyFeedback. Clients are
	told nothing and asked nothing - an enemy is a replicated model that moves,
	flashes when it is hit, and bursts when it dies.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local EnemyConfig = require(Shared:WaitForChild("Enemies"):WaitForChild("EnemyConfig"))
local BiomeProgression = require(Shared:WaitForChild("Combat"):WaitForChild("BiomeProgression"))
local TerrainConfig = require(Shared:WaitForChild("Terrain"):WaitForChild("TerrainConfig"))
local Profiler = require(Shared:WaitForChild("Debug"):WaitForChild("Profiler"))

local EnemyDrops = require(ReplicatedStorage:WaitForChild("EnemyDrops"))
local Remotes = require(Shared:WaitForChild("Net"):WaitForChild("Remotes"))

local TerrainManager = require(ServerScriptService:WaitForChild("TerrainManager"))
local CombatService = require(ServerScriptService:WaitForChild("CombatService"))
local BossService = require(ServerScriptService:WaitForChild("BossService"))
local GroundDrops = require(ServerScriptService:WaitForChild("GroundDrops"))
local EnemyFeedback = require(ServerScriptService:WaitForChild("EnemyFeedback"))

-- The minds and legs of ordinary creatures (who they are after, idling,
-- walking the block grid). Neither requires this module at load.
local Creatures = ServerScriptService:WaitForChild("Creatures")
local Brain = require(Creatures:WaitForChild("CreatureBrain"))
local GroundNav = require(Creatures:WaitForChild("GroundNav"))

local buildNamePlate = EnemyFeedback.buildNamePlate
local refreshNamePlate = EnemyFeedback.refreshNamePlate
local flashHit = EnemyFeedback.flashHit
local damageNumber = EnemyFeedback.damageNumber
local burst = EnemyFeedback.burst
local dominantColor = EnemyFeedback.dominantColor

--[[
	"Your blow landed", sent only to the player who dealt it, AFTER the damage
	has been applied here. The attacker's client uses it to emphasise the hit
	(TargetFeedback); it is a receipt, never a request, and nothing on the
	client can make one arrive.

		CombatFeedback(kind, model, position, enemyName, height)   kind: "hit" | "kill"

	WeaponServer sends "miss" and "refused" down the same remote.
]]
local CombatFeedback = Remotes.ensure("CombatFeedback", "RemoteEvent")

-- Its own source, so the drop rolls cannot be shifted by anything else pulling
-- numbers out of a shared generator - the spawner, the size jitter.
local dropRandom = Random.new()

-- Told about every credited kill; see EnemyService.onKilled.
local killListeners = {}

local STUD_SIZE = TerrainConfig.StudSize

local EnemyService = {}

-- ---------------------------------------------------------------------------
-- State
-- ---------------------------------------------------------------------------

local isInitialized = false

local assetsFolder = nil
local worldFolder = nil

--[[
	model -> entry.

	Deliberately a strong table. Weak keys would look tidier, but aliveCount
	is what enforces MaxAlive and what the tick skips on, and an entry collected
	out from under it would leave that number permanently too high - a cap that
	silently tightens over a session is a worse bug than a leak. Every exit is
	explicit instead: removeEntry, or the parent check at the top of the tick.
]]
local entries = {}
local aliveCount = 0

--[[
	model -> holder, for a creature something else is driving.

	A boss that commands or consumes its own children needs the child's
	ordinary brain switched off while it does: a slime being reeled in or sent
	down a lane must not also be hopping at a player on its own tick. The
	holder is an opaque token; two commanders cannot hold one creature at once,
	which is how "Royal Decree and Reabsorb never take the same slime" is
	enforced here rather than remembered over there. See EnemyService.hold.
]]
local held = {}

local tickAccumulator = 0

-- ---------------------------------------------------------------------------
-- Helpers
-- ---------------------------------------------------------------------------

local function findAssets()
	if assetsFolder and assetsFolder.Parent then
		return assetsFolder
	end

	assetsFolder = ReplicatedStorage:FindFirstChild(EnemyConfig.AssetsFolder)
	return assetsFolder
end

local function ensureWorldFolder()
	if worldFolder and worldFolder.Parent then
		return worldFolder
	end

	worldFolder = workspace:FindFirstChild(EnemyConfig.WorldFolder)
	if not worldFolder then
		worldFolder = Instance.new("Folder")
		worldFolder.Name = EnemyConfig.WorldFolder
		worldFolder.Parent = workspace
	end

	return worldFolder
end

--[[
	Prepares a freshly cloned model to be driven by the server.

	Anchoring everything is what makes PivotTo the single source of truth for
	where an enemy is. A stray unanchored part would fall away from the rest of
	the model on the first tick, and it is the kind of thing that looks like a
	physics bug rather than a missing property.

	AN ARTICULATED RIG IS THE EXCEPTION. A model with the attribute
	ArticulatedRig = true is posed by Motor6Ds hanging off its root, and an
	anchored part cannot be posed - so only the root is anchored. PivotTo still
	moves the root and the joints carry the rest with it. The root is the
	PrimaryPart, or a part called RootPart; with neither it is treated like any
	other model, since a rig with nothing anchored would fall. The Signus rig
	(assets/signus-hallow/roblox/CreateSignusRig.server.lua) is one.
]]
local function prepareModel(model)
	local root = model.PrimaryPart

	local articulated = model:GetAttribute("ArticulatedRig") == true
	if articulated and not root then
		local named = model:FindFirstChild("RootPart")
		root = if named and named:IsA("BasePart") then named else nil
	end
	articulated = articulated and root ~= nil

	for _, descendant in ipairs(model:GetDescendants()) do
		if descendant:IsA("BasePart") then
			descendant.Anchored = not articulated or descendant == root
			descendant.CanCollide = EnemyConfig.Collides
			descendant.CanTouch = false

			if not root then
				root = descendant
			end
		end
	end

	if root and not model.PrimaryPart then
		model.PrimaryPart = root
	end

	-- A Humanoid is not needed and is not used for movement, but if the artist
	-- rigged one it stays: it gives the model a name tag and a health bar, and
	-- it is where a future player attack would land.
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.WalkSpeed = 0
		humanoid.AutoRotate = false

		-- Its built-in name tag and health bar are switched off: this service
		-- draws its own, from displayName rather than the asset name, and two
		-- stacked bars saying the same thing is worse than either alone.
		humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	end

	return root, humanoid
end

--[[
	The behaviour module an enemy is driven by, or nil for one that is not.

	`behaviour` on a definition names a ModuleScript in ServerScriptService.Bosses,
	the same way an ability's `server` field names one in .Abilities. A creature
	with one is handed the whole tick and does its own moving and attacking;
	everything else goes down the Fly/Hop path in the heartbeat below.

	LOADED ON DEMAND, AND THAT IS LOAD-BEARING. A behaviour module needs to call
	back into this one - to find the ground, to spawn its adds - and a require
	at the top of this file would be a cycle. Deferring it to the first spawn
	means this module has long since finished loading and `require` hands the
	behaviour a finished table.
]]
local behaviours = {}

--[[
	ServerScriptService.SlimeBody, loaded the first time something asks for a
	bounce and never again.

	Lazy for exactly the reason behaviourFor is: SlimeBody requires THIS module
	back - it calls `remeasure` every time it changes shape - so a require at
	the top of this file would be a cycle. `false` is the cached "it is not
	there", so a missing module warns once rather than once per spawn.
]]
local slimeBodyModule = nil

local function slimeBodyClass()
	if slimeBodyModule ~= nil then
		return slimeBodyModule or nil
	end

	local moduleScript = ServerScriptService:FindFirstChild("SlimeBody")

	if not (moduleScript and moduleScript:IsA("ModuleScript")) then
		warn("[EnemyService] no ServerScriptService.SlimeBody; `bounce` enemies will not deform.")
		slimeBodyModule = false
		return nil
	end

	local ok, result = pcall(require, moduleScript)
	if not ok or type(result) ~= "table" or type(result.new) ~= "function" then
		warn(string.format(
			"[EnemyService] SlimeBody did not load: %s - the real error is the line above this.",
			tostring(result)
		))
		slimeBodyModule = false
		return nil
	end

	slimeBodyModule = result
	return result
end

--[[
	The squash and stretch that turns a hop into a body throwing itself.

	Every call is guarded here rather than at the three transitions that use it,
	because most enemies have no body and the state machine should not have to
	keep saying so. A ghost flies; nothing about that is a slime.
]]
local function bounceCrouch(entry, seconds)
	if entry.body then
		entry.body:crouch(seconds)
	end
end

local function bounceStretch(entry, seconds)
	if entry.body then
		entry.body:stretch(seconds)
	end
end

local function bounceLand(entry, seconds, amplitude)
	if entry.body then
		entry.body:wobble(seconds, amplitude)
	end
end

local function behaviourFor(def)
	local name = def.behaviour
	if type(name) ~= "string" then
		return nil
	end

	local cached = behaviours[name]
	if cached ~= nil then
		return cached or nil
	end

	local folder = ServerScriptService:FindFirstChild("Bosses")
	local moduleScript = folder and folder:FindFirstChild(name)

	if not (moduleScript and moduleScript:IsA("ModuleScript")) then
		warn(string.format(
			"[EnemyService] no behaviour module '%s' in ServerScriptService.Bosses; '%s' will "
				.. "stand still.",
			name, tostring(def.displayName or name)
		))
		behaviours[name] = false
		return nil
	end

	local ok, result = pcall(require, moduleScript)
	if not ok or type(result) ~= "table" or type(result.step) ~= "function" then
		-- pcall only ever reports "experienced an error while loading"; Roblox
		-- prints the real message on its own line just above this one.
		warn(string.format(
			"[EnemyService] '%s' did not load as a behaviour module (needs a `step` function): "
				.. "%s - the real error is the line above this one.",
			name, tostring(result)
		))
		behaviours[name] = false
		return nil
	end

	behaviours[name] = result
	return result
end

--[[
	The trait module an ordinary creature carries, or nil.

	`trait` on a definition names a ModuleScript in ServerScriptService.Creatures.
	Unlike a behaviour it does not take the creature over: the Fly/Hop movement,
	crowding, knockback and give-up timer all stay, and the trait is offered
	each tick first. It returns true for a tick it handled itself - a laser
	charging, a snowball wound up, a dive - and false to let the ordinary movement
	run. Lazy for the same reason as behaviourFor: traits require this module.

	  step(entry, target, targetPosition, position, dt, now) -> handled
	  pose(entry, now)       optional, after a placement: cosmetic tilt only
	  start(entry), finish(entry, reason)   optional
	  guard(entry, amount, dealer) -> share   optional, the share (0-1) of a
	                         blow it actually takes
]]
local traits = {}

local function traitFor(def)
	local name = def.trait
	if type(name) ~= "string" then
		return nil
	end

	local cached = traits[name]
	if cached ~= nil then
		return cached or nil
	end

	local folder = ServerScriptService:FindFirstChild("Creatures")
	local moduleScript = folder and folder:FindFirstChild(name)
	local ok, result = false, nil
	if moduleScript and moduleScript:IsA("ModuleScript") then
		ok, result = pcall(require, moduleScript)
	end

	if not ok or type(result) ~= "table" or type(result.step) ~= "function" then
		warn(string.format(
			"[EnemyService] trait '%s' did not load from ServerScriptService.Creatures (%s); "
				.. "'%s' will only use its plain movement.",
			name, tostring(result), tostring(def.displayName or name)
		))
		traits[name] = false
		return nil
	end

	traits[name] = result
	return result
end

-- Calls an optional trait hook, so a mistake in one creature costs that hook.
local function traitCall(entry, hook, ...)
	local trait = entry.trait
	local fn = trait and trait[hook]
	if not fn then
		return nil
	end

	local ok, result = pcall(fn, entry, ...)
	if not ok then
		warn(string.format("[EnemyService] %s trait %s errored: %s", tostring(entry.name), hook, tostring(result)))
		return nil
	end
	return result
end

--[[
	Drops whatever the thing was carrying where it died, for the killer only.

	PRIVATE LOOT. The drops are GroundDrops' private kind: only the killer's
	client is told they exist, and only the killer can pick them up - by
	walking over, at which point they fly in along DropFlight's curve. Another
	player standing on the corpse sees nothing and gets nothing. See
	ServerScriptService.GroundDrops for how that is enforced.

	A kill by something with no dealer drops nothing; there is nobody for it to
	belong to.
]]
local function awardDrops(entry, position)
	local dealer = entry.dealer
	if not dealer or not dealer.Parent then
		return
	end

	local rolled = EnemyDrops.roll(entry.name, dropRandom)

	for _, drop in ipairs(rolled) do
		GroundDrops.spawn(drop.item, drop.amount, position, dealer, true)
	end
end

--[[
	The player an enemy should be going after: the closest one that is alive and
	inside its aggro range.
]]
local SAFE_RADIUS = EnemyConfig.Spawning.safeBlocks * TerrainConfig.StudSize

--[[
	Whether a point is in the clearing around the world spawn that wild enemies
	stay out of. Flat distance from the origin, where the spawn sits.
]]
local function inSafeZone(position: Vector3): boolean
	return position.X * position.X + position.Z * position.Z < SAFE_RADIUS * SAFE_RADIUS
end

EnemyService.inSafeZone = inSafeZone

--[[
	WHO A CREATURE IS AFTER is Creatures.CreatureBrain's call (Brain.target):
	the rules that used to live here - the spawn clearing, `passive` animals
	going only after whoever hurt them (entry.provokedBy), wild flyers leaving
	players in caves alone - are kept there, along with noticing (a beat, and
	a line of sight unless you are close enough to be heard), hunting where a
	lost target was last seen, and the walk home.
]]

-- ---------------------------------------------------------------------------
-- Crowds
-- ---------------------------------------------------------------------------

--[[
	A pack is several of the same creature running the same code at the same
	target, and left alone that converges: every one of them heads for the same
	point at the same speed, and a few seconds into a fight four slimes are one
	slime drawn four times. Three things keep them apart.

	  OWN SIDE    each enemy approaches a point beside the target rather than
	              the target itself, on a side of its own that slowly drifts
	              round. It is wide while far away, so a pack comes in on
	              different lines, and narrows to well inside contact range up
	              close, so none of them is any less able to hurt you.
	  OWN PACE    each one's speed, and each hop's sit, is a little different,
	              so they fall out of step instead of moving as one.
	  ELBOW ROOM  bodies that overlap push apart. A flyer is nudged every tick;
	              a hopper is genuinely still on the ground, so it is not
	              shoved - it aims its next hop away from where the others are
	              standing, and from where any in the air are about to land.

	Bosses are not part of this: they drive themselves, and they are not in
	anyone's way.
]]
local CROWD = {
	flankShare = 0.3, -- how far to the side, as a share of the distance left
	flankMax = 10, -- the widest that gets, in studs
	flankClose = 0.4, -- the narrowest, as a share of contactRange
	flankDrift = 0.35, -- radians a second a flyer's side slides round
	speedJitter = 0.12, -- each enemy's speed is its definition's, give or take this
	sitJitter = 0.2, -- each hop's sit is groundedSeconds, give or take this
	gap = 0.6, -- studs kept between two bodies
	push = 0.9, -- how fast a flyer is pushed clear, as a share of its speed
}

-- Rolled once per enemy at spawn: its side, which way that drifts, and its pace.
local function rollCrowdTraits(entry, boundsSize: Vector3)
	entry.flankAngle = math.random() * math.pi * 2
	entry.flankSpin = (if math.random() < 0.5 then -1 else 1) * CROWD.flankDrift * (0.5 + math.random() * 0.5)
	entry.flankScale = 0.5 + math.random() * 0.5
	entry.speedScale = 1 + (math.random() * 2 - 1) * CROWD.speedJitter
	entry.bodyRadius = math.max(boundsSize.X, boundsSize.Z) * 0.5
end

-- A random multiplier of 1 give or take `share`.
local function jitter(share: number): number
	return 1 + (math.random() * 2 - 1) * share
end

--[[
	The point beside the target this enemy is heading for. Its side is its own
	(see rollCrowdTraits); how far out depends on how far away it still is.
]]
local function flankPoint(entry, from: Vector3, targetPosition: Vector3, widest: number?): Vector3
	local flat = Vector3.new(targetPosition.X - from.X, 0, targetPosition.Z - from.Z)
	local closest = entry.def.contactRange * CROWD.flankClose
	local width = math.max(closest, math.min(flat.Magnitude * CROWD.flankShare, CROWD.flankMax) * entry.flankScale)
	if widest then
		width = math.min(width, widest)
	end

	return targetPosition + Vector3.new(math.cos(entry.flankAngle), 0, math.sin(entry.flankAngle)) * width
end

--[[
	Which way, and how hard, to move to get clear of the rest of the crowd at
	`position`: a sum of pushes away from every body overlapping this one, each
	stronger the deeper the overlap, capped at 1. Zero in open space.

	`flat` measures across the ground only, for hoppers.
]]
local function crowdPush(entry, position: Vector3, crowd, flat: boolean): Vector3
	local push = Vector3.zero

	for _, other in ipairs(crowd) do
		if other.entry ~= entry then
			local offset = position - other.position
			if flat then
				offset = Vector3.new(offset.X, 0, offset.Z)
			end

			local reach = entry.bodyRadius + other.entry.bodyRadius + CROWD.gap
			local squared = offset.X * offset.X + offset.Y * offset.Y + offset.Z * offset.Z
			if squared < reach * reach then
				local distance = math.sqrt(squared)
				local away
				if distance > 1e-3 then
					away = offset / distance
				else
					-- Exactly on top of each other: any way out will do.
					local angle = math.random() * math.pi * 2
					away = Vector3.new(math.cos(angle), 0, math.sin(angle))
				end
				push += away * ((reach - distance) / reach)
			end
		end
	end

	if push.Magnitude > 1 then
		push = push.Unit
	end
	return push
end

-- ---------------------------------------------------------------------------
-- Movement
-- ---------------------------------------------------------------------------

--[[
	Straight at the target, through whatever is in the way - or rather at its
	own point beside the target, at its own pace, kept clear of the others.
	See CROWDS above.

	The bob is what stops it reading as a sliding decal: a constant-height chase
	looks like a bug even when it is working perfectly.
]]
local function stepFly(entry, position, targetPosition, dt, crowd)
	entry.phase += dt
	entry.flankAngle += entry.flankSpin * dt

	-- The bob is folded into the point being chased rather than added to the
	-- result. Adding it afterwards would feed last tick's bob back in as this
	-- tick's starting height, and the oscillation would fight the chase instead
	-- of riding on top of it.
	local bob = math.sin(entry.phase * (2 * math.pi) / entry.def.bobPeriod)
		* entry.def.bobAmplitude

	local speed = entry.def.speed * entry.speedScale
	local desired
	-- A swooping or drifting flyer picks its own line (CreatureBrain).
	local goal, speedScale = Brain.flyGoal(entry, position, targetPosition, dt, os.clock())
	if goal then
		desired = goal + Vector3.new(0, bob * 0.6, 0)
		speed *= speedScale
	else
		desired = flankPoint(entry, position, targetPosition)
			+ Vector3.new(0, entry.def.hoverHeight + bob, 0)
	end
	local delta = desired - position
	local distance = delta.Magnitude

	local moved = position
	if distance > 0.05 then
		moved = position + delta.Unit * math.min(speed * dt, distance)
	end

	return moved + crowdPush(entry, moved, crowd, false) * (speed * CROWD.push * dt)
end

--[[
	A flyer with nobody to chase: toward `goal` (a pivot position: the patrol
	point CreatureBrain picked over its patch) at a third of its speed,
	bobbing. Returns the new pivot and facing (nil to keep it).
]]
local IDLE_FLY_SHARE = 0.35

local function stepIdleFly(entry, position, dt, goal: Vector3?)
	entry.phase += dt
	local def = entry.def
	local bob = math.sin(entry.phase * (2 * math.pi) / (def.bobPeriod or 2.4)) * (def.bobAmplitude or 0.8)
	local base = goal or (entry.home + Vector3.new(0, entry.feetOffset, 0))
	local delta = base + Vector3.new(0, bob, 0) - position
	local distance = delta.Magnitude
	if distance < 0.02 then
		return nil, nil
	end

	local moved = position + delta.Unit * math.min(def.speed * IDLE_FLY_SHARE * dt, distance)
	local flat = Vector3.new(delta.X, 0, delta.Z)
	return moved, if flat.Magnitude > 2 then flat.Unit else nil
end

--[[
	Where the ground is under a point, counting EVERY solid block.

	GetSupportY asks the same "is this cell solid" test that mining and placement
	use, so a slime stands on player-placed blocks, structure blocks and
	generated terrain alike, and drops into anything that has been mined out.
	GetSurfaceY - the terrain column height - would only see the last of those,
	which is what previously let slimes hop straight through walls.

	Asked from the FEET (GetStandY), not from the pivot plus a climb: that
	start could be inside a low cave's ceiling, and the hopper then landed on
	top of the rock over its head. `referenceY` is the pivot, as before.

	Feet buried deeper than the climb (a block placed on it, a bad spawn)
	fall back to the old scan, which lifts it out instead of letting it sink.
]]
local function supportAt(entry, x, z, referenceY)
	local def = entry.def
	local feetY = referenceY - entry.feetOffset
	local stand = TerrainManager:GetStandY(x, z, feetY, def.scanUpBlocks, def.scanDownBlocks)
	if stand then
		return stand
	end
	if TerrainManager:IsObstacleAt(
		math.floor(x / STUD_SIZE),
		math.floor(feetY / STUD_SIZE + 0.001),
		math.floor(z / STUD_SIZE)
	) then
		return TerrainManager:GetSupportY(x, z, referenceY, def.scanUpBlocks, def.scanDownBlocks)
	end
	return nil
end

--[[
	Studs of open air above a hopper's head in its own column, up to `limit`
	studs (more counts as `limit`). A jump is never higher than this, so a
	slime in a low tunnel makes low hops instead of rising into the rock.
]]
local function headroomAt(entry, x, z, headY, limit)
	local blockX = math.floor(x / STUD_SIZE)
	local blockZ = math.floor(z / STUD_SIZE)
	local first = math.floor(headY / STUD_SIZE)
	local last = math.floor((headY + limit) / STUD_SIZE)
	for by = first, last do
		if TerrainManager:IsObstacleAt(blockX, by, blockZ) then
			return math.max(0, by * STUD_SIZE - headY)
		end
	end
	return limit
end

--[[
	Is there a solid block at this exact point? One lookup, no scan.

	Used for the mid-air collision test, which has to be a point question rather
	than a column one: a hopper passing OVER a wall is fine and expected, and a
	column scan could not tell that apart from running into it.
]]
local function blockedAt(x, y, z)
	return TerrainManager:IsObstacleAt(
		math.floor(x / STUD_SIZE),
		math.floor(y / STUD_SIZE),
		math.floor(z / STUD_SIZE)
	)
end

-- How much of a body's radius the wall test reaches out to. A little short
-- of all of it, so a slime can still squeeze through a gap its own width.
local EDGE_SHARE = 0.8

--[[
	Does a body moving its edge from (ox, oz) to (px, pz) push into rock, at
	the feet, the head, or (a body taller than two blocks) halfway up? Only
	where the point it is leaving was open; see stepHop.
]]
local function bodyEnters(px, pz, ox, oz, feetY, feetNow, headY, headNow)
	if blockedAt(px, feetY, pz) and not blockedAt(ox, feetNow, oz) then
		return true
	end
	if blockedAt(px, headY, pz) and not blockedAt(ox, headNow, oz) then
		return true
	end
	if headY - feetY > STUD_SIZE * 2 then
		local midY, midNow = (feetY + headY) * 0.5, (feetNow + headNow) * 0.5
		if blockedAt(px, midY, pz) and not blockedAt(ox, midNow, oz) then
			return true
		end
	end
	return false
end

-- A jelly body (SlimeBody) stretches tall as it takes off; the ceiling tests
-- count it this much taller than it measured at spawn.
local BODY_STRETCH = 1.4

local function collisionHeight(entry)
	return if entry.body then entry.height * BODY_STRETCH else entry.height
end

--[[
	On landing, slides the body out of any wall its edge came down into: the
	in-air test only watches the LEADING edge, so dropping off a step left the
	trailing half of a slime inside the step. Each axis is pushed to the
	block boundary, and only when the centre is not in rock (or a gap
	narrower than the body would push it into the other wall).
]]
local function pushClear(px, pz, level, reach)
	if blockedAt(px + reach, level, pz) and not blockedAt(px - reach, level, pz) then
		px = math.floor((px + reach) / STUD_SIZE) * STUD_SIZE - reach - 0.05
	elseif blockedAt(px - reach, level, pz) and not blockedAt(px + reach, level, pz) then
		px = (math.floor((px - reach) / STUD_SIZE) + 1) * STUD_SIZE + reach + 0.05
	end
	if blockedAt(px, level, pz + reach) and not blockedAt(px, level, pz - reach) then
		pz = math.floor((pz + reach) / STUD_SIZE) * STUD_SIZE - reach - 0.05
	elseif blockedAt(px, level, pz - reach) and not blockedAt(px, level, pz + reach) then
		pz = (math.floor((pz - reach) / STUD_SIZE) + 1) * STUD_SIZE + reach + 0.05
	end
	return px, pz
end

local function settleClear(x, z, feetY, headY, reach)
	if reach <= 0 then
		return x, z
	end
	local px, pz = pushClear(x, z, feetY, reach)
	px, pz = pushClear(px, pz, headY, reach)
	if blockedAt(px, feetY, pz) or blockedAt(px, headY, pz) then
		return x, z
	end
	return px, pz
end

--[[
	A hopper's state machine.

	  Grounded  sitting still on the ground. Genuinely still - it does not creep
	            toward you. It turns to face you and waits.
	  Windup    the telegraph. Facing you, committed to jumping, not yet moving.
	            A lunge gets a longer one, which is the only warning you get and
	            the only reason a lunge is dodgeable.
	  Airborne  a projectile. Takeoff set a velocity; gravity does the rest and
	            it cannot steer. Landing returns it to Grounded.
]]
local HOP_GROUNDED = "Grounded"
local HOP_WINDUP = "Windup"
local HOP_AIRBORNE = "Airborne"

--[[
	How the landing splat is sized.

	The amplitude is the DOWNWARD speed measured against the enemy's own
	`jumpPower`, so an ordinary hop - which lands at roughly the speed it left
	at - rings at BOUNCE_LAND_SCALE, a lunge off a bigger jumpPower rings
	harder, and a half-height drop off a ledge barely ripples.

	Scaling it off the enemy's own number rather than a global one is what lets
	a bigger, heavier hopper be added later without any of this being retuned:
	its landing is loud relative to ITS jump, which is what a landing is.
]]
local BOUNCE_LAND_SECONDS = 0.45
local BOUNCE_LAND_SCALE = 0.3
local BOUNCE_LAND_MIN = 0.12
local BOUNCE_LAND_MAX = 0.45

--[[
	Commits to a jump, aiming it at where the target is standing.

	The horizontal speed is SOLVED for rather than picked: airtime falls out of
	the takeoff speed and gravity, so dividing the distance we want to cover by
	that airtime gives the speed that lands us there. Capped, so a distant
	target means a hop in the right direction rather than a rocket.

	That is what makes hops look aimed. A fixed speed would overshoot anything
	close and fall short of anything far.
]]
local function beginJump(entry, position, targetPosition, isLunge)
	local def = entry.def

	local power = if isLunge then def.lungeJumpPower else def.jumpPower
	local maxDistance = if isLunge then def.lungeMaxDistance else def.maxHopDistance
	local maxSpeed = if isLunge then def.lungeMaxSpeed else def.maxHopSpeed

	local flat = Vector3.new(targetPosition.X - position.X, 0, targetPosition.Z - position.Z)
	local distance = flat.Magnitude
	local direction = if distance > 0.01 then flat.Unit else entry.facing
	local reach = math.min(distance, maxDistance)

	--[[
		Not into a wall it cannot clear, and high enough to clear the one it
		can (GroundNav.hopPlan): a slime used to hop at a two-block step with
		the same jump as on flat ground and bounce off it forever. A lunge
		keeps its line; it is the attack, aimed where you stand.
	]]
	if not isLunge then
		local dx, dz
		dx, dz, reach, power = GroundNav.hopPlan(entry, position, direction.X, direction.Z, reach, power)
		direction = Vector3.new(dx, 0, dz)
	end

	-- Under a ceiling the arc is flattened to fit: the peak (power^2 / 2g)
	-- stays half a stud below the rock. Open sky costs a few lookups and
	-- changes nothing.
	local apex = power * power / (2 * def.gravity)
	local headY = position.Y - entry.feetOffset + collisionHeight(entry)
	local room = headroomAt(entry, position.X, position.Z, headY, apex + 1) - 0.5
	if room < apex then
		power = math.sqrt(2 * def.gravity * math.max(room, 0.75))
	end

	local airTime = (2 * power) / def.gravity
	local speed = math.min(reach / math.max(airTime, 0.01), maxSpeed)

	entry.velocity = Vector3.new(direction.X * speed, power, direction.Z * speed)
	entry.facing = direction
	entry.state = HOP_AIRBORNE
	entry.lunging = isLunge

	--[[
		And it stretches as it leaves.

		Over the first third of the flight, not the whole of it: the shape says
		"I have just been thrown", and a body still elongating at the top of its
		arc reads as being pulled rather than as having jumped. Airtime is the
		one already solved for above.
	]]
	bounceStretch(entry, (2 * power) / def.gravity * 0.35)

	-- Where it is coming down, so the rest of the pack can aim elsewhere.
	entry.landingAt = position + direction * (speed * airTime)

	Profiler.count(if isLunge then "Enemy.lunge" else "Enemy.hop")
end

--[[
	Where a hopper aims its next jump: its own side of the target (see CROWDS),
	moved clear of where the others are sitting or about to land.

	A lunge keeps to within half its contact range of you. It is the attack,
	and its aim being off to one side must not make it any easier to dodge
	than it was.
]]
local function hopAim(entry, position: Vector3, targetPosition: Vector3, isLunge: boolean, crowd): Vector3
	-- A new side now and then rather than drifting every tick: it only
	-- matters at the moment of a jump.
	entry.flankAngle += (math.random() - 0.5) * 1.2

	local aim = flankPoint(
		entry, position, targetPosition,
		if isLunge then entry.def.contactRange * 0.5 else nil
	)

	if crowd then
		local push = crowdPush(entry, aim, crowd, true)
		aim += push * (entry.bodyRadius * 2 + CROWD.gap)
	end

	return aim
end

--[[
	One step of the hopper.

	Returns the new position and, when it should change, a facing direction. In
	flight it returns no facing: a thing in mid-air cannot turn, and letting it
	track the player through the arc is exactly what would make the lunge feel
	unfair rather than committed.
]]
-- `idle`: a stroll round its patch (CreatureBrain.idle), not a chase: no
-- lunges, no flanking, and longer sits between hops.
local function stepHop(entry, position, targetPosition, dt, now, crowd, idle: boolean?)
	local def = entry.def

	if entry.state == HOP_AIRBORNE then
		local velocity = entry.velocity
		velocity = Vector3.new(velocity.X, velocity.Y - def.gravity * dt, velocity.Z)

		local x = position.X + velocity.X * dt
		local z = position.Z + velocity.Z * dt
		local y = position.Y + velocity.Y * dt

		--[[
			Ran into something side on. Horizontal motion stops and it drops,
			which is what hitting a wall mid-jump should do. Tested at the feet,
			so clearing the top of a wall still counts as clearing it.

			The second test is what makes this safe. A single "is the destination
			solid?" question cannot tell a wall ahead from the enemy already
			being inside geometry - and if the probe ever reads solid where the
			enemy currently IS, it fires every tick, cancels every hop, and the
			enemy bounces on the spot forever. That is not hypothetical: a
			mismeasured pivot, a spawn inside a block, or a player placing a
			block onto it all produce it.

			So a wall only counts as a wall if the cell being entered is solid
			AND the cell being left is not. When both read solid the question is
			meaningless, and doing nothing lets the enemy hop back out instead of
			trapping it.

			Tested at the body's LEADING EDGE, one axis at a time, at the feet
			and the head (and the middle of a tall body): testing only the
			centre let a slime come to rest half inside a cave wall or a
			stalagmite, and let a tall one walk its head into an overhang. One
			axis at a time, so a hop along a wall slides along it.
		]]
		local feetNow = position.Y - entry.feetOffset + 0.1
		local feetY = y - entry.feetOffset + 0.1
		local tall = collisionHeight(entry)
		local headNow = feetNow + tall - 0.2
		local headY = feetY + tall - 0.2
		local reach = (entry.bodyRadius or 0) * EDGE_SHARE

		--[[
			Rising, it keeps its forward speed against the face and goes over
			once its feet clear the top - a jump onto a ledge, not a bounce
			off it. Only on the way down does a wall take the speed away.
		]]
		local rising = velocity.Y > 0
		if velocity.X ~= 0 then
			local side = if velocity.X > 0 then reach else -reach
			if bodyEnters(
				x + side, position.Z, position.X + side, position.Z,
				feetY, feetNow, headY, headNow
			) then
				x = position.X
				if not rising then
					velocity = Vector3.new(0, velocity.Y, velocity.Z)
				end
			end
		end
		if velocity.Z ~= 0 then
			local side = if velocity.Z > 0 then reach else -reach
			if bodyEnters(
				x, z + side, x, position.Z + side,
				feetY, feetNow, headY, headNow
			) then
				z = position.Z
				if not rising then
					velocity = Vector3.new(velocity.X, velocity.Y, 0)
				end
			end
		end

		-- Rising into a cave's ceiling or an overhang stops the rise; it
		-- drops from there. Same guard as the walls.
		if velocity.Y > 0 and blockedAt(x, headY, z) and not blockedAt(x, headNow, z) then
			y = position.Y
			velocity = Vector3.new(velocity.X, 0, velocity.Z)
		end

		-- Only look for ground on the way down. Half the arc costs no scan at
		-- all, which is what pays for running this at 30Hz.
		if velocity.Y <= 0 then
			local support = supportAt(entry, x, z, y)
			if support and y - entry.feetOffset <= support then
				--[[
					The splat, and how hard it was.

					Amplitude off the DOWNWARD speed rather than a constant, so
					a short shuffle barely ripples and a lunge from height lands
					with a proper wallop. That is the whole difference between a
					deformation that is playing and one that is reacting.
				]]
				bounceLand(
					entry,
					BOUNCE_LAND_SECONDS,
					math.clamp(
						-velocity.Y / def.jumpPower * BOUNCE_LAND_SCALE,
						BOUNCE_LAND_MIN,
						BOUNCE_LAND_MAX
					)
				)

				entry.velocity = Vector3.zero
				entry.state = HOP_GROUNDED
				-- Its own sit each time, so a pack that landed together does not
				-- take off together. See CROWDS. Strolling, it sits longer.
				entry.stateUntil = now + def.groundedSeconds * jitter(CROWD.sitJitter) * (if idle then 2.5 else 1)
				GroundNav.landed(entry)
				entry.lunging = false
				entry.landingAt = nil
				-- Out of any wall its trailing edge came down into, as long
				-- as that leaves it on the same floor.
				local pivotY = support + entry.feetOffset
				local sx, sz = settleClear(
					x, z, support + 0.1, support + collisionHeight(entry) - 0.2,
					(entry.bodyRadius or 0) * EDGE_SHARE
				)
				if (sx ~= x or sz ~= z) and supportAt(entry, sx, sz, pivotY) == support then
					x, z = sx, sz
				end

				entry.groundY = support
				entry.nextGroundCheck = now + 0.25
				return Vector3.new(x, pivotY, z), nil
			end
		end

		entry.velocity = velocity
		return Vector3.new(x, y, z), nil
	end

	-- On the ground: still, but not asleep. Face the target and decide.
	local flat = Vector3.new(targetPosition.X - position.X, 0, targetPosition.Z - position.Z)
	local distance = flat.Magnitude
	local facing = if distance > 0.05 then flat.Unit else nil

	--[[
		The ground can be mined out from under it. Checked on a slow timer
		rather than every tick: nothing is moving, so the only thing that can
		change the answer is somebody digging, and four times a second is far
		faster than anyone can dig.
	]]
	if now >= (entry.nextGroundCheck or 0) then
		entry.nextGroundCheck = now + 0.25

		local support = supportAt(entry, position.X, position.Z, position.Y)
		if not support or position.Y - entry.feetOffset > support + 0.5 then
			-- Nothing underneath any more. Fall.
			entry.velocity = Vector3.zero
			entry.state = HOP_AIRBORNE
			entry.lunging = false
			return position, facing
		end

		entry.groundY = support
	end

	if entry.state == HOP_WINDUP then
		if now >= entry.stateUntil then
			local isLunge = entry.pendingLunge == true
			local aim = if idle and not isLunge
				then targetPosition
				else hopAim(entry, position, targetPosition, isLunge, crowd)
			beginJump(entry, position, aim, isLunge)
		end
		return position, facing
	end

	if now >= entry.stateUntil then
		-- Close enough, and off cooldown, means commit to the big one.
		local canLunge = not idle and distance <= def.lungeRange and now >= (entry.nextLungeAt or 0)

		entry.pendingLunge = canLunge
		entry.state = HOP_WINDUP

		local windup = if canLunge then def.lungeWindup else def.windupSeconds
		entry.stateUntil = now + windup

		-- Gathering itself, over exactly the telegraph. The squash IS the tell:
		-- a slime that is about to jump is visibly compressed for as long as
		-- the player has to react to it, which is more honest than a windup you
		-- can only see by counting.
		bounceCrouch(entry, windup)

		if canLunge then
			entry.nextLungeAt = now + def.lungeCooldown * jitter(CROWD.sitJitter)
		end
	end

	return position, facing
end

-- ---------------------------------------------------------------------------
-- Contact damage
-- ---------------------------------------------------------------------------

--[[
	Hurts every player standing in the enemy, at most once per contactInterval
	each.

	The cooldown is per PLAYER, not per enemy: two slimes on the same person
	should hurt twice as fast, and one slime should not hurt twice as fast just
	because the tick rate went up.
]]
local function applyContactDamage(entry, position, now, damage)
	local def = entry.def
	local rangeSquared = def.contactRange * def.contactRange
	damage = (damage or def.contactDamage) * (entry.damageScale or 1)

	for _, player in ipairs(Players:GetPlayers()) do
		local character = player.Character
		local hrp = character and character:FindFirstChild("HumanoidRootPart")
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")

		if hrp and humanoid and humanoid.Health > 0 then
			local offset = hrp.Position - position
			if offset.X * offset.X + offset.Y * offset.Y + offset.Z * offset.Z <= rangeSquared then
				local last = entry.lastHitAt[player]
				if not last or now - last >= def.contactInterval then
					entry.lastHitAt[player] = now

					-- Raw damage. What it costs after armour is CombatService's
					-- business, not the slime's - the enemy only knows how hard
					-- it hit, never how much that hurt.
					CombatService.applyDamage(player, damage, entry.name)
					Profiler.count("Enemy.contactHit")
				end
			end
		end
	end
end

-- ---------------------------------------------------------------------------
-- Lifecycle
-- ---------------------------------------------------------------------------

local function removeEntry(model, reason)
	local entry = entries[model]
	if not entry then
		return
	end

	entries[model] = nil
	held[model] = nil
	if not entry.adopted then
		aliveCount -= 1
	end

	traitCall(entry, "finish", reason)
	Brain.forget(entry)

	-- Before the model goes, so a behaviour still has something to tidy up
	-- against - a telegraph on the ground, a projectile in the air.
	if entry.behaviour and entry.behaviour.finish then
		local ok, err = pcall(entry.behaviour.finish, entry, reason)
		if not ok then
			warn(string.format(
				"[EnemyService] %s behaviour finish errored: %s", tostring(entry.name), tostring(err)
			))
		end
	end

	if entry.def.boss then
		BossService.ended(entry)
	end

	if entry.adopted then
		-- Not ours to destroy (a placed training dummy): only what this
		-- service added to it goes.
		local plate = model:FindFirstChild("NamePlate", true)
		if plate then
			plate:Destroy()
		end
	elseif model.Parent then
		model:Destroy()
	end

	Profiler.count("Enemy.despawned")
	if reason == "died" then
		Profiler.count("Enemy.died")
	end
end

--[[
	Puts one enemy in the world.

	Returns the model, or nil plus a reason - callers are commands and future
	spawners, both of which want to say why rather than fail silently.

	`wild` marks it as EnemySpawner's: kept out of the spawn clearing, facing
	any way, and put away by the spawner rather than by the give-up timer.
	Every enemy remembers `home`, where it was put; an idle flyer drifts back
	to it.
]]
function EnemyService.spawn(name, position, wild: boolean?, scale: number?)
	local def = EnemyConfig.Definitions[name]
	if not def then
		return nil, string.format("no enemy called '%s'", tostring(name))
	end

	if aliveCount >= EnemyConfig.MaxAlive then
		return nil, string.format("already at the cap of %d enemies", EnemyConfig.MaxAlive)
	end

	local folder = findAssets()
	if not folder then
		return nil, string.format(
			"ReplicatedStorage.%s does not exist", EnemyConfig.AssetsFolder
		)
	end

	local template = EnemyConfig.findAsset(folder, def.asset)
	if not template then
		return nil, string.format(
			"no model called '%s' in ReplicatedStorage.%s", def.asset, EnemyConfig.AssetsFolder
		)
	end
	local model
	if template:IsA("Model") then
		model = template:Clone()
	elseif template:IsA("BasePart") then
		-- A one-piece mesh export. Wrapped rather than refused: PivotTo and
		-- GetExtentsSize both want a Model, and asking somebody to go and make
		-- one by hand is a round trip for something worth ten lines.
		model = Instance.new("Model")
		local part = template:Clone()
		part.Parent = model
		model.PrimaryPart = part
	else
		return nil, string.format(
			"'%s' is a %s; enemy assets must be a Model or a single part",
			def.asset, template.ClassName
		)
	end

	local root, humanoid = prepareModel(model)

	if not root then
		model:Destroy()
		return nil, string.format("'%s' has no BasePart in it", def.asset)
	end

	-- The place streams, and a jointed creature that arrived body first and
	-- legs a moment later was animated with joints missing (CreatureFX).
	-- Atomic sends the whole model in one piece.
	model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic

	--[[
		A little variation in size, so a group does not read as one model
		duplicated.

		Rolled freshly per spawn rather than hashed from position: unlike a tree,
		an enemy is not regenerated from the world seed, so there is nothing to
		stay consistent with.

		Scaled BEFORE the bounding box is measured below, because feetOffset -
		and therefore where this thing stands, lands and tests for walls - comes
		out of that measurement.
	]]
	local sizeVariance = def.sizeVariance or EnemyConfig.SizeVariance or 0
	if sizeVariance > 0 then
		-- Multiplied by the scale the model ALREADY has, not set outright.
		-- ScaleTo is absolute: an asset scaled up after importing reports that
		-- factor from GetScale, and setting the scale to ~1 here would throw
		-- the artist's sizing away and shrink every enemy back to its import
		-- size. The authored size is what the variation happens around.
		model:ScaleTo(model:GetScale() * (1 + (math.random() * 2 - 1) * sizeVariance))
	end
	-- A promoted creature's bigger body (EnemyService.promote), before its
	-- feet are measured just below.
	if scale and scale ~= 1 then
		model:ScaleTo(model:GetScale() * scale)
	end

	--[[
		How far the model's feet are BELOW the point movement steers by.

		Everything here - spawn placement, landing height, the ground check and
		the mid-air wall probe - works in terms of "where are its feet". That is
		only half the model's height if the pivot happens to sit at the centre of
		the bounding box, which is true of a plain cube and false of most rigged
		or hand-built models: a slime with eyes on top, or a mesh whose origin is
		at its base, puts the pivot somewhere else entirely.

		Measured against the pivot, exactly the way StructureRegistry seats trees
		on the ground, so it is right for any model.
	]]
	local boundsCFrame, boundsSize = model:GetBoundingBox()
	local height = boundsSize.Y
	local feetOffset = model:GetPivot().Position.Y - (boundsCFrame.Position.Y - height * 0.5)

	local entry = {
		name = name,
		def = def,
		model = model,
		root = root,
		humanoid = humanoid,
		height = height,
		feetOffset = feetOffset,
		health = def.health,
		-- def.health until setTier scales it for where the creature lives.
		maxHealth = def.health,
		phase = math.random() * 100, -- so a batch does not bob in lockstep

		-- Hopper state. Started grounded with a staggered first wait, so a
		-- batch spawned together does not jump as one block of slimes.
		state = "Grounded",
		stateUntil = os.clock() + math.random() * (def.groundedSeconds or 1),
		velocity = Vector3.zero,
		-- A wild pack faces every which way, as a pack that was there would.
		facing = if wild
			then CFrame.Angles(0, math.random() * math.pi * 2, 0).LookVector
			else Vector3.new(0, 0, 1),
		lunging = false,
		nextGroundCheck = 0,
		lastSeenPlayerAt = os.clock(),
		wild = wild == true,
		home = position,
		-- Weak, so a player leaving cannot keep their own record alive.
		lastHitAt = setmetatable({}, { __mode = "k" }),
	}

	if humanoid then
		humanoid.MaxHealth = def.health
		humanoid.Health = def.health
	end

	-- Its own side, pace and body size, so a pack does not move as one.
	rollCrowdTraits(entry, boundsSize)

	entry.behaviour = behaviourFor(def)
	entry.trait = if def.behaviour then nil else traitFor(def)
	-- How it behaves (Creatures.Temperaments), for CreatureBrain and GroundNav.
	if not def.behaviour then
		entry.mind = Brain.mind(entry)
		model:SetAttribute("Awareness", "calm")
	end

	--[[
		The asset's own idea of which way is up, corrected once, here.

		`modelRotation` is degrees (pitch, yaw, roll) baked into every placement
		this service makes. It exists because an imported model is oriented
		however the artist left it, and a slime exported lying on its side is
		not a bug in the fight - it is a fact about the file, and the fight is
		the worst possible place to compensate for it. Every PivotTo below goes
		through placeModel, so setting this once fixes standing, walking,
		leaping and everything a behaviour module does.
	]]
	local rotation = def.modelRotation
	entry.orient = if typeof(rotation) == "Vector3"
		then CFrame.Angles(
			math.rad(rotation.X), math.rad(rotation.Y), math.rad(rotation.Z)
		)
		else CFrame.identity

	if def.boss then
		BossService.engaged(entry)
	end

	model.Name = name

	-- Through the same door everything else uses, so a model with a rotation
	-- correction is already standing up on the frame it appears.
	EnemyService.placeModel(entry, position, entry.facing)

	model.Parent = ensureWorldFolder()

	-- Told after it is in the world, because the state machine only exists once
	-- it is. Physics state is how you say "I am driving this, stop trying to
	-- stand it up" to a Humanoid whose root is anchored.
	if humanoid then
		humanoid:ChangeState(Enum.HumanoidStateType.Physics)
	end

	--[[
		A deformable body, for anything that says it wants one.

		AFTER placement and parenting, and after the size variance above, for
		the same reason the boss builds his in `start`: SlimeBody records the
		resting shape from the part in front of it, and recording it any earlier
		would capture the import size - every squash would then snap the enemy
		back to a size the artist did not choose.

		Not for a behaviour-driven enemy. A boss owns its whole tick, builds its
		own body and would end up with two of them fighting over one part.
	]]
	if def.bounce and not def.behaviour then
		local SlimeBody = slimeBodyClass()

		if SlimeBody then
			local ok, body = pcall(SlimeBody.new, entry, def.bodyPart, nil)

			if ok then
				entry.body = body
			else
				warn(string.format(
					"[EnemyService] could not give %s a body: %s", tostring(name), tostring(body)
				))
			end
		end
	end

	local _, healthFill = buildNamePlate(model, def, height)
	entry.healthFill = healthFill

	entries[model] = entry
	aliveCount += 1
	-- After it is in the world and has a state machine, because a behaviour's
	-- first act is very often to move or to put something on the ground.
	if entry.behaviour and entry.behaviour.start then
		local ok, err = pcall(entry.behaviour.start, entry)
		if not ok then
			warn(string.format(
				"[EnemyService] %s behaviour start errored: %s", tostring(name), tostring(err)
			))
		end
	end
	traitCall(entry, "start")

	Profiler.count("Enemy.spawned")

	return model
end

--[[
	Registers a model that is ALREADY in the world as an enemy of definition
	`name`, where it stands: nothing is cloned, moved, re-anchored or made
	non-colliding. For things that are hit like enemies but belong to someone
	else - a placed training dummy (EnemyConfig.Definitions.TrainingDummy).

	The definition should name a behaviour, which owns the tick (so nothing
	here moves it) and decides what a fatal blow does. An adopted entry does
	not count towards MaxAlive, and when it ends - its model removed, a
	/despawn - the model is left alone and only its name plate goes.

	Returns the model, or nil if the name or the model will not do.
]]
function EnemyService.adopt(name, model)
	local def = EnemyConfig.Definitions[name]
	if not def or typeof(model) ~= "Instance" or not model:IsA("Model") or entries[model] then
		return nil
	end
	local root = model.PrimaryPart or model:FindFirstChildWhichIsA("BasePart", true)
	if not root then
		return nil
	end
	local boundsCFrame, boundsSize = model:GetBoundingBox()
	local pivot = model:GetPivot()
	local entry = {
		name = name,
		def = def,
		model = model,
		root = root,
		height = boundsSize.Y,
		feetOffset = pivot.Position.Y - (boundsCFrame.Position.Y - boundsSize.Y * 0.5),
		health = def.health,
		maxHealth = def.health,
		phase = 0,
		state = "Grounded",
		stateUntil = 0,
		velocity = Vector3.zero,
		facing = pivot.LookVector,
		lunging = false,
		nextGroundCheck = 0,
		lastSeenPlayerAt = os.clock(),
		lastHitAt = setmetatable({}, { __mode = "k" }),
		orient = CFrame.identity,
		adopted = true,
	}
	rollCrowdTraits(entry, boundsSize)
	entry.behaviour = behaviourFor(def)
	local _, healthFill = buildNamePlate(model, def, entry.height)
	entry.healthFill = healthFill
	entries[model] = entry
	if entry.behaviour and entry.behaviour.start then
		local ok, err = pcall(entry.behaviour.start, entry)
		if not ok then
			warn(string.format("[EnemyService] %s behaviour start errored: %s", name, tostring(err)))
		end
	end
	return model
end

--[[
	The height something dropped at (x, z) would come to rest at.

	Support, not terrain height, so anything spawned near a player standing on
	something they BUILT lands on it rather than inside the ground beneath it.
	`referenceY` is the height to search around and the answer when there is no
	ground at all - off the edge of a generated area, mostly.
]]
local function groundAt(x, z, referenceY)
	local groundY = TerrainManager:GetSupportY(x, z, referenceY, 4, 12)
		or TerrainManager:GetSurfaceY(x, z)

	return if groundY then groundY else referenceY
end

--[[
	The same thing, for behaviour modules.

	Public because a boss has to put its own feet, its own shockwaves and its
	own adds on the ground, and reimplementing this over there would be a second
	answer to "what is the height here" that drifts from the first.
]]
function EnemyService.groundAt(x: number, z: number, referenceY: number): number
	return groundAt(x, z, referenceY)
end

--[[
	Somewhere a WILD enemy can be put down at (x, z): the height its feet go
	at, or nil when there is nowhere good in that column.

	groundAt is the wrong question for the ambient spawner. It scans down from
	just above `referenceY`, which is the PLAYER's height, and stops at the
	first solid block - so a point 100 studs away up a hill started its scan
	inside the hill and put the enemy there, and a player in a cave got
	enemies set into the rock around them. That was most of "enemies spawn
	stuck".

	This looks for a real floor instead: a solid block with STANDING_ROOM empty
	blocks over it, the nearest such floor to `nearY` within `band` blocks
	either way. Then it checks the spot is not under water and that nothing
	drawn - a cliff face, a tree trunk, a boulder - is inside the space the
	enemy needs. A column with no such floor is simply refused; the caller
	tries somewhere else.
]]
local STANDING_ROOM = 3 -- empty blocks above the floor
local SPOT_CLEARANCE = Vector3.new(6, 8, 6) -- studs an enemy needs around it

local spotOverlap = OverlapParams.new()
spotOverlap.FilterType = Enum.RaycastFilterType.Include
spotOverlap.RespectCanCollide = true

local spotWaterRay = RaycastParams.new()
spotWaterRay.FilterType = Enum.RaycastFilterType.Include
spotWaterRay.IgnoreWater = false

-- `clearance` (studs, optional) is the room a big creature needs instead of
-- SPOT_CLEARANCE; it also sets how many open blocks must be over the floor.
function EnemyService.findStandingSpot(x: number, z: number, nearY: number, band: number?, clearance: Vector3?): number?
	local studs = TerrainConfig.StudSize
	local blockX = math.floor(x / studs)
	local blockZ = math.floor(z / studs)
	local nearBlock = math.floor(nearY / studs + 0.5)
	band = band or 12
	local box = clearance or SPOT_CLEARANCE
	local room = math.max(STANDING_ROOM, math.ceil(box.Y / studs))

	local function solid(by)
		return TerrainManager:IsObstacleAt(blockX, by, blockZ)
	end

	-- Nearest to nearY first: 0, +1, -1, +2, -2, ...
	local floorBlock = nil
	for step = 0, band * 2 do
		local offset = if step % 2 == 0 then -(step // 2) else (step + 1) // 2
		local by = nearBlock + offset
		if solid(by - 1) then
			local open = true
			for above = 0, room - 1 do
				if solid(by + above) then
					open = false
					break
				end
			end
			if open then
				floorBlock = by
				break
			end
		end
	end

	if not floorBlock then
		return nil
	end

	local groundY = floorBlock * studs
	local terrainRoot = workspace:FindFirstChild("GeneratedTerrain")

	-- Not under water: a lake bed is solid ground with open "air" above it as
	-- far as the blocks are concerned, but the water is Roblox Terrain. The
	-- chunk data answers for loaded chunks: the ray below starts only
	-- STANDING_ROOM blocks up, inside any deeper water, and a ray that starts
	-- in water never hits it (that was every sea bed spawning mobs).
	if TerrainManager.IsWaterAt(blockX, floorBlock, blockZ) then
		return nil
	end
	spotWaterRay.FilterDescendantsInstances = { workspace.Terrain }
	local wet = workspace:Raycast(
		Vector3.new(x, groundY + STANDING_ROOM * studs, z),
		Vector3.new(0, -STANDING_ROOM * studs + 0.5, 0),
		spotWaterRay
	)
	if wet then
		return nil
	end

	-- Room to stand: nothing solid that is drawn - a cliff beside the column,
	-- a tree, a boulder - inside the space above the floor.
	if terrainRoot then
		spotOverlap.FilterDescendantsInstances = { terrainRoot }
		local inside = workspace:GetPartBoundsInBox(
			CFrame.new(x, groundY + 0.5 + box.Y * 0.5, z),
			box,
			spotOverlap
		)
		if #inside > 0 then
			return nil
		end
	end

	return groundY
end

--[[
	Stands an enemy on the ground at a point, facing a direction.

	THE ONE PLACE A MODEL IS PUT ANYWHERE, and the reason it is public: a boss
	that leaps, flattens and bounces needs to place itself dozens of times a
	second, and three things have to be right every single time.

	  - the FEET go where you asked, not the pivot. feetOffset is measured from
	    the model's own bounding box at spawn, so this is correct for a pivot
	    sitting anywhere in the mesh.
	  - both arguments to lookAt come from the SAME point. Mixing the raised eye
	    with a ground-level target puts a drop of feetOffset into the look
	    direction, which on a large model points it nearly straight down, makes
	    lookAt degenerate against its default up vector, and rolls the thing
	    onto its side.
	  - the asset's own orientation correction is applied last. See modelRotation.

	`facing` may be nil, which keeps whatever rotation it already had - what a
	hopper wants in mid-air, and what anything deforming in place wants.
]]
function EnemyService.placeModel(entry, ground: Vector3, facing: Vector3?)
	local eye = ground + Vector3.new(0, entry.feetOffset, 0)
	local orient = entry.orient or CFrame.identity

	if facing and facing.Magnitude > 0.001 then
		entry.facing = facing.Unit
	end

	local look = entry.facing

	if look and look.Magnitude > 0.001 then
		entry.model:PivotTo(CFrame.lookAt(eye, eye + look.Unit) * orient)
	else
		entry.model:PivotTo(CFrame.new(eye) * orient)
	end
end

--[[
	Re-measures the feet after a model changes shape.

	A boss made of slime resizes its own body, and every number above is
	measured from a bounding box that has just changed. Called by whatever did
	the resizing; nothing here can know when that happened.
]]
function EnemyService.remeasure(entry, bottomY: number?)
	local boundsCFrame, boundsSize = entry.model:GetBoundingBox()

	entry.height = boundsSize.Y

	--[[
		`bottomY` overrides where the feet are.

		A boss made of slime carries a crown, and the crown is INSIDE the
		model's bounding box. Flatten him and the crown ends up level with or
		below the body's underside, at which point the box's bottom is the hat -
		so the feet move, so the placement moves, so the box moves. That loop
		runs once a frame while he breathes and comes out as a vertical twitch.

		The caller knows which part is actually his feet. When it says so, that
		wins over the box.
	]]
	local bottom = bottomY
		or (boundsCFrame.Position.Y - boundsSize.Y * 0.5)

	entry.feetOffset = entry.model:GetPivot().Position.Y - bottom
end

--[[
	Scales how hard one live enemy hits, contact and lunge alike: 0.5 is half.
	For an enemy that is a lesson rather than a threat - the tutorial's slime.
]]
function EnemyService.setDamageScale(model, scale: number)
	local entry = entries[model]
	if entry then
		entry.damageScale = scale
	end
end

--[[
	Makes a freshly spawned creature as hard as the place it lives in:
	`where` is a habitat as EnemyConfig's `spawnBiomes` names it, and
	BiomeProgression.EnemyScale says how much harder its hits land and how
	much more health it has. A boss keeps its own numbers. Called once, by
	whoever spawned it (EnemySpawner, and /spawn through spawnNear).
]]
function EnemyService.setTier(model, where: string?)
	local entry = entries[model]
	if not entry or entry.def.boss or not where or entry.tier then
		return
	end
	local damage, health = BiomeProgression.enemyScale(where)
	entry.tier = where
	entry.damageScale = (entry.damageScale or 1) * damage

	local fraction = entry.health / math.max(1, entry.maxHealth)
	entry.maxHealth = math.max(1, math.floor(entry.def.health * health + 0.5))
	entry.health = entry.maxHealth * fraction
	if entry.humanoid then
		entry.humanoid.MaxHealth = entry.maxHealth
		entry.humanoid.Health = entry.health
	end
	model:SetAttribute("Tier", where)
	refreshNamePlate(entry)
end

--[[
	Makes a freshly spawned creature a mini boss or a champion: `rank` is a
	LandmarkConfig.Ranks entry (health and damage on top of its tier, so call
	this after setTier) and `title` the format its name goes into. Its size
	is spawn's `scale`, which has to come before it is measured.
]]
function EnemyService.promote(model, rank, title: string)
	local entry = entries[model]
	if not entry or entry.rank or entry.def.boss then
		return
	end
	entry.rank = rank
	entry.damageScale = (entry.damageScale or 1) * rank.damage
	entry.maxHealth = math.max(1, math.floor(entry.maxHealth * rank.health + 0.5))
	entry.health = entry.maxHealth
	if entry.humanoid then
		entry.humanoid.MaxHealth = entry.maxHealth
		entry.humanoid.Health = entry.health
	end
	local text = string.format(title, entry.def.displayName or entry.name)
	model:SetAttribute("Rank", (string.gsub(text, "\n", ", ")))
	EnemyFeedback.setRank(entry, text, rank.color)
	refreshNamePlate(entry)
end

--[[
	Where a player stands, as a habitat name for setTier: their cave biome or
	"Caves" underground, else their surface biome (PlayerBiome's attributes).
	A landform is not published, so a lake reads as its biome.
]]
function EnemyService.placeOf(player: Player): string?
	local depth = player:GetAttribute("Depth")
	if type(depth) == "number" and depth >= EnemyConfig.Spawning.caveDepth then
		local zone = player:GetAttribute("CaveBiome")
		return if type(zone) == "string" and zone ~= "" then zone else "Caves"
	end
	local biome = player:GetAttribute("Biome")
	return if type(biome) == "string" and biome ~= "" then biome else nil
end

-- Sets a passive creature on a player as if that player had hurt it: a herd
-- answering for one of its own.
function EnemyService.provoke(model, player: Player)
	local entry = entries[model]
	if entry and typeof(player) == "Instance" and player:IsA("Player") then
		entry.provokedBy = entry.provokedBy or {}
		entry.provokedBy[player] = true
	end
end

-- The scale a live enemy's damage is under now (1 when nothing has set one),
-- so a temporary change can be made on top of it and taken back off.
function EnemyService.damageScaleOf(model): number?
	local entry = entries[model]
	return entry and (entry.damageScale or 1)
end

--[[
	Contact damage from a trait that moved the creature itself this tick: the
	same per-player cooldown and damage scale as an ordinary bump, at `damage`
	(or the definition's contactDamage) and the definition's contactRange.
]]
function EnemyService.touch(entry, position: Vector3, damage: number?)
	if entries[entry.model] == entry then
		applyContactDamage(entry, position, os.clock(), damage)
	end
end

--[[
	Spawns a group AT A PLACE, scattered around it.

	This is what the ambient spawner uses. It takes a point rather than a player
	because where a group belongs is a property of the world - a hollow, a patch
	of Corruption - and not of who happens to be nearby; the spawner picks the
	place and this fills it.

	`spread` is how loosely they are scattered. Randomly, not on a ring: a ring
	of four slimes reads as an arrangement, and the point of a pack is that
	nobody arranged it.
]]
--[[
	`wild` marks the pack as the world's own - EnemySpawner's - which is what
	keeps it out of the spawn clearing (EnemyConfig.Spawning.safeBlocks).
]]
-- `accept(position) -> boolean`, optional and wild packs only: a further
-- test each scattered member's spot must pass (the spawner's "not in the
-- player's sight" for caves). The first member's spot was already tested.
function EnemyService.spawnPack(name, center, count, spread, wild: boolean?, accept: ((Vector3) -> boolean)?)
	if typeof(center) ~= "Vector3" then
		return 0, "no position to spawn at"
	end

	count = math.clamp(math.floor(tonumber(count) or 1), 1, 25)
	spread = tonumber(spread) or 8

	local spawned, lastReason = 0, nil

	for index = 1, count do
		local x, y, z

		if wild and index == 1 then
			-- The spawner already found this spot good to stand on.
			x, y, z = center.X, center.Y, center.Z
		elseif wild then
			--[[
				The rest scatter around it, each checked on its own. One whose
				scatter lands in a wall, a tree or a pond tries a few other
				offsets and is otherwise left out: a pack of three is better
				than a slime in a cliff.
			]]
			for _ = 1, 4 do
				local tryX = center.X + (math.random() - 0.5) * 2 * spread
				local tryZ = center.Z + (math.random() - 0.5) * 2 * spread
				local ground = EnemyService.findStandingSpot(tryX, tryZ, center.Y, 3)
				if ground and accept and not accept(Vector3.new(tryX, ground, tryZ)) then
					ground = nil
				end
				if ground then
					x, y, z = tryX, ground, tryZ
					break
				end
			end
			if not x then
				lastReason = "no room to stand beside the pack"
				continue
			end
		else
			x = center.X + (math.random() - 0.5) * 2 * spread
			z = center.Z + (math.random() - 0.5) * 2 * spread
			y = groundAt(x, z, center.Y)
		end

		local model, reason = EnemyService.spawn(name, Vector3.new(x, y, z), wild)
		if model then
			spawned += 1
		else
			lastReason = reason
		end
	end

	return spawned, lastReason
end

--[[
	Spawns a batch in a ring around a player, on the ground where there is
	ground.

	A ring rather than a point so a count of five is five visible enemies
	instead of one enemy with four inside it. That is what a COMMAND wants -
	/spawn 5 should show you five things - and is why this is still separate
	from spawnPack, which deliberately does the opposite.
]]
function EnemyService.spawnNear(player, name, count, radius)
	local character = player and player.Character
	local hrp = character and character:FindFirstChild("HumanoidRootPart")
	if not hrp then
		return 0, "no character to spawn near"
	end

	count = math.clamp(math.floor(tonumber(count) or 1), 1, 25)
	radius = tonumber(radius) or 14

	local origin = hrp.Position
	local spawned, lastReason = 0, nil
	local where = EnemyService.placeOf(player)

	for index = 1, count do
		local angle = (index / count) * math.pi * 2
		local x = origin.X + math.cos(angle) * radius
		local z = origin.Z + math.sin(angle) * radius
		local y = groundAt(x, z, origin.Y)

		local model, reason = EnemyService.spawn(name, Vector3.new(x, y, z))
		if model then
			EnemyService.setTier(model, where)
			spawned += 1
		else
			lastReason = reason
		end
	end

	return spawned, lastReason
end

--[[
	Applies damage from outside - today, WeaponServer. Returns whether it is
	still alive, so a caller can react to a kill.

	The flash and the death burst are made HERE rather than by the swinging
	client, so everyone standing nearby sees the same hit land on the same
	enemy. Both are ordinary replicated parts; neither needs a remote.
]]
--[[
	`dealer` is the player who gets the credit, and may be nil.

	Remembered rather than used immediately, because the hit that kills is very
	often not the hit that matters: Sacred Rain lands fifteen times and the
	fifteenth is the one that happens to finish it. Keeping the LAST player to
	do damage is the simplest rule that gets the drops to the right person in
	every case anybody has complained about, and it costs one field.

	A kill by something with no dealer - a future trap, one enemy hurting
	another - drops nothing, which is correct rather than a gap: there is nobody
	for it to drop TO.
]]
--[[
	Calls `listener(dealer, name, position, isBoss)` after every kill that
	has someone to credit (Accessories.AccessoryService: luck, on-kill
	effects). Spawned, so a listener can never hold up a death.
]]
function EnemyService.onKilled(listener)
	table.insert(killListeners, listener)
end

function EnemyService.damage(model, amount, dealer)
	local entry = entries[model]
	if not entry then
		return false
	end

	local dealt = math.max(0, tonumber(amount) or 0)
	-- A trait may take some of the blow: a raised guard, a shell.
	local share = if dealt > 0 then traitCall(entry, "guard", dealt, dealer) else nil
	if type(share) == "number" then
		dealt *= math.clamp(share, 0, 1)
	end
	entry.health -= dealt
	refreshNamePlate(entry)

	if dealt > 0 and dealer then
		entry.dealer = dealer
	end
	-- Even a parried or shrugged-off blow provokes an animal, and turns any
	-- ordinary creature on whoever dealt it (CreatureBrain.hurt).
	if typeof(dealer) == "Instance" and dealer:IsA("Player") then
		entry.provokedBy = entry.provokedBy or {}
		entry.provokedBy[dealer] = true
		if not entry.behaviour and entry.health > 0 then
			Brain.hurt(entry, dealer)
		end
	end

	if entry.def.boss and dealt > 0 then
		BossService.update(entry)
	end

	-- Before the death check, so the blow that kills something still says what
	-- it hit for. A killing hit that shows nothing is the one hit a player most
	-- wants the number from.
	if dealt > 0 then
		--[[
			Where the blow landed. The pivot, unless the behaviour knows
			better: the Blightborer is a worm whose pivot is its head, and a
			number drawn on the head for a hit on the tail eighty studs away
			is a number nobody reads. pcall'd, like nearestPoint below.
		]]
		local landed = model:GetPivot().Position
		local behaviour = entry.behaviour
		if behaviour and behaviour.impactPoint then
			local ok, point = pcall(behaviour.impactPoint, entry, dealer)
			if ok and typeof(point) == "Vector3" then
				landed = point
			end
		end

		damageNumber(landed, dealt, entry.height, entry.health <= 0)

		-- Before removeEntry destroys the model: the position travels with the
		-- message so a kill can still be drawn where it happened.
		if typeof(dealer) == "Instance" and dealer:IsA("Player") then
			CombatFeedback:FireClient(
				dealer,
				if entry.health <= 0 then "kill" else "hit",
				model,
				landed,
				entry.name,
				entry.height
			)
		end
	end

	if entry.humanoid then
		entry.humanoid.Health = math.max(0, entry.health)
	end

	--[[
		A behaviour that wants to flinch is told, before the death check so a
		killing blow still reaches it with the model intact. Optional, and a
		behaviour that errors here costs this message and nothing else.
	]]
	if dealt > 0 and entry.behaviour and entry.behaviour.damaged then
		local ok, err = pcall(entry.behaviour.damaged, entry, dealt, dealer)
		if not ok then
			warn(string.format(
				"[EnemyService] %s behaviour damaged errored: %s", tostring(entry.name), tostring(err)
			))
		end
	end

	if entry.health <= 0 then
		local where = model:GetPivot().Position

		-- A definition may name its own burst colour: the largest part of a
		-- textured mesh is whatever colour the importer left it, which is not
		-- what the creature looks like.
		burst(where, entry.def.burstColor or dominantColor(model), entry.height)

		-- Before removeEntry, which is what forgets whose kill it was.
		awardDrops(entry, where)
		if entry.dealer then
			require(game:GetService("ServerScriptService").TutorialService).EnemyDefeated(entry.dealer)
			require(game:GetService("ServerScriptService").Bestiary).killed(entry.dealer, entry.name)
			for _, listener in ipairs(killListeners) do
				task.spawn(listener, entry.dealer, entry.name, where, entry.def.boss == true)
			end
		end

		removeEntry(model, "died")
		return false
	end

	flashHit(entry)
	return true
end

--[[
	Calls `visit(model, position)` for every live enemy within `range` studs of
	a point.

	A direct walk of the live set rather than a workspace query. There are never
	more than EnemyConfig.MaxAlive of them, so this is a few dozen distance
	checks - cheaper than a spatial query, and it cannot be fooled by an
	enemy's parts having the wrong CanQuery or by something else being in the
	way. Position comes from the pivot, which is what the movement code writes.

	Allocation free: the caller is handed each enemy as it is found rather than a
	list, because a swing usually keeps one of them and throws the rest away.
]]
function EnemyService.forEachNear(position, range, visit)
	local rangeSquared = range * range

	for model, entry in pairs(entries) do
		if model.Parent then
			local enemyPosition = model:GetPivot().Position

			--[[
				A body much bigger than its pivot answers for itself. The
				Blightborer's pivot is its head, and it is the better part of
				a hundred studs long; asked here, it gives the point on
				whichever segment is nearest, so a sword swung at its tail
				hits its tail. pcall'd: this runs inside every swing and every
				ability, and a mistake in one boss must not switch them off.
			]]
			local behaviour = entry.behaviour
			if behaviour and behaviour.nearestPoint then
				local ok, point = pcall(behaviour.nearestPoint, entry, position)
				if ok and typeof(point) == "Vector3" then
					enemyPosition = point
				end
			end

			local offset = enemyPosition - position

			if offset:Dot(offset) <= rangeSquared then
				visit(model, enemyPosition)
			end
		end
	end
end

--[[
	The registered enemy an instance belongs to, or nil.

	Walks up from a part, because a hit almost never lands on the model itself -
	it lands on some part inside it, which may be nested under other parts or
	folders depending on how the asset was built. Bounded by the world folder so
	a stray instance cannot send this walking to the DataModel root.
]]
function EnemyService.modelFor(instance)
	if typeof(instance) ~= "Instance" then
		return nil
	end

	local current = instance
	while current and current ~= worldFolder do
		if entries[current] then
			return current
		end
		current = current.Parent
	end

	return nil
end

--[[
	What kind of enemy a model is, and how much life it has left, or nil if it is
	not a live enemy. Lets a caller report a hit without holding onto the entry.
]]
function EnemyService.describe(model)
	local entry = entries[model]
	if not entry then
		return nil
	end

	return entry.name, entry.health, entry.maxHealth
end

-- Custom movers are anchored; physics impulses cannot push them. Feed the
-- existing airborne movement state so terrain collision and landing still apply.
function EnemyService.knockback(model, direction, speed, lift)
	local entry = entries[model]
	if not entry or entry.behaviour or held[model] or entry.health <= 0 then return false end
	-- The arc below is a hop; a flyer has no gravity to finish it with.
	if entry.def.movement ~= "Hop" then return false end
	local flat = Vector3.new(direction.X,0,direction.Z)
	if flat.Magnitude < .01 then return false end
	flat = flat.Unit
	speed, lift = math.clamp(speed,0,55), math.clamp(lift,0,35)
	entry.velocity = flat*speed + Vector3.new(0,lift,0)
	entry.state, entry.lunging = HOP_AIRBORNE, false
	entry.facing = -flat
	entry.landingAt = model:GetPivot().Position + flat*speed*(2*lift/entry.def.gravity)
	GroundNav.reset(entry)
	bounceStretch(entry,.18)
	return true
end

--[[
	A creature that just went for `player` calls the rest of its kind within
	`radius` to come too (CreatureBrain.alert): a pack wakes as a pack.
]]
function EnemyService.alertPack(source, player: Player, radius: number)
	local origin = source.model:GetPivot().Position
	local rangeSquared = radius * radius
	for model, entry in pairs(entries) do
		if entry ~= source and entry.name == source.name and not entry.behaviour
			and not entry.chasing and not held[model] and model.Parent
		then
			local offset = model:GetPivot().Position - origin
			if offset:Dot(offset) <= rangeSquared then
				Brain.alert(entry, player)
			end
		end
	end
end

--[[
	Removes one enemy, without it counting as a kill.

	`despawnAll` already did this for the whole world; a boss that eats its own
	children needed it for one. The reason it is not just `removeEntry` made
	public is the REASON string: "absorbed" is not "died", so nothing downstream
	rolls a drop table or counts it toward a kill statistic. A slime the boss
	reabsorbed did not die, and the player who has to fight it again should not
	have been paid for it.
]]
function EnemyService.despawn(model, reason: string?)
	if not entries[model] then
		return false
	end

	removeEntry(model, reason or "absorbed")
	return true
end

--[[
	Takes a creature out of its own hands and into a commander's.

	Returns a HANDLE, or nil if the model is not a live enemy, is already held
	by somebody else, or drives itself (a boss cannot be held). The handle is
	the only way to move a held creature, and it goes dead the moment the
	creature dies, despawns, or is released - so a commander that keeps
	driving after a player kills its subject moves nothing.

		local grip = EnemyService.hold(model, me)
		grip:place(ground, facing)     -- stand it at a point, like placeModel
		grip:feet()                    -- where its feet are now
		grip.body                      -- its SlimeBody, if it has one
		grip:alive()                   -- still mine and still in the world?
		grip:release()                 -- hand it back; it lands and resumes

	Why a handle and not the entry: the entry is this service's own record,
	and lending it out is how a second file ends up depending on fields that
	were only ever meant to be read here. The handle lends exactly the four
	things a commander needs.
]]
function EnemyService.hold(model, holder)
	local entry = entries[model]
	if not entry or holder == nil or entry.behaviour then
		return nil
	end
	if held[model] ~= nil then
		return nil
	end

	held[model] = holder

	local grip = {}
	grip.model = model
	grip.body = entry.body
	grip.height = entry.height

	function grip:alive(): boolean
		return entries[model] == entry and model.Parent ~= nil and held[model] == holder
	end

	function grip:feet(): Vector3
		return model:GetPivot().Position - Vector3.new(0, entry.feetOffset, 0)
	end

	function grip:place(ground: Vector3, facing: Vector3?)
		if self:alive() then
			EnemyService.placeModel(entry, ground, facing)
		end
	end

	function grip:release()
		if held[model] ~= holder then
			return
		end
		held[model] = nil

		if entries[model] ~= entry or not model.Parent then
			return
		end

		--[[
			Put down, grounded, with a short sit before it decides anything.

			Its hop state is whatever it was when it was grabbed - possibly
			mid-air, with a velocity aimed somewhere it no longer is - and
			finishing that arc from where the commander left it would throw
			it in a random direction. A fresh grounded wait is the same seam
			the boss uses between an attack and its next hop.
		]]
		entry.state = HOP_GROUNDED
		entry.stateUntil = os.clock() + 0.4
		entry.velocity = Vector3.zero
		entry.lunging = false
		entry.lastSeenPlayerAt = os.clock()
		GroundNav.reset(entry)
	end

	return grip
end

-- Who, if anyone, is driving this creature. nil for a free one.
function EnemyService.heldBy(model)
	return held[model]
end

-- Is this still a live, registered enemy? For a commander checking on a
-- creature it chose a moment ago.
function EnemyService.isAlive(model): boolean
	local entry = entries[model]
	return entry ~= nil and model.Parent ~= nil
end

--[[
	Gives health back.

	Clamped to the definition's maximum, so nothing can inflate an enemy past
	the bar that is drawn for it, and it refreshes the plate and the boss bar
	the same way damage does - a boss that healed silently would be a boss whose
	health bar lies.
]]
function EnemyService.heal(model, amount: number)
	local entry = entries[model]
	if not entry then
		return 0
	end

	local before = entry.health
	entry.health = math.min(entry.maxHealth, entry.health + math.max(0, amount))

	local given = entry.health - before
	if given <= 0 then
		return 0
	end

	refreshNamePlate(entry)

	if entry.humanoid then
		entry.humanoid.Health = entry.health
	end

	if entry.def.boss then
		BossService.update(entry)
	end

	return given
end

--[[
	Every live model of one kind. For commands that want to act on a species
	rather than on one creature.
]]
function EnemyService.allOf(name: string): { Model }
	local found = {}

	for model, entry in pairs(entries) do
		if entry.name == name then
			table.insert(found, model)
		end
	end

	return found
end

--[[
	Changes an enemy's model orientation correction, live.

	Only useful behind /bbface. The correction is normally read once at spawn
	from the definition, because it is a property of the ASSET and does not
	change - this exists so that finding the right value does not require a
	rebuild per guess.
]]
function EnemyService.reorient(model, rotation: Vector3)
	local entry = entries[model]
	if not entry or typeof(rotation) ~= "Vector3" then
		return false
	end

	entry.orient = CFrame.Angles(
		math.rad(rotation.X), math.rad(rotation.Y), math.rad(rotation.Z)
	)

	-- Applied immediately, so the answer is visible before the next hop.
	EnemyService.placeModel(
		entry, model:GetPivot().Position - Vector3.new(0, entry.feetOffset, 0), nil
	)

	return true
end

function EnemyService.despawnAll()
	local removed = 0

	for model in pairs(entries) do
		removeEntry(model, "cleared")
		removed += 1
	end

	return removed
end

function EnemyService.getStats()
	local perType = {}
	for _, entry in pairs(entries) do
		perType[entry.name] = (perType[entry.name] or 0) + 1
	end

	return {
		alive = aliveCount,
		cap = EnemyConfig.MaxAlive,
		perType = perType,
	}
end

-- ---------------------------------------------------------------------------
-- The tick
-- ---------------------------------------------------------------------------

--[[
	Where every ordinary enemy is at the start of this tick, for CROWDS: a
	hopper in the air counts as being where it will land. Bosses are left out.
]]
local function crowdSnapshot()
	local crowd = {}

	for model, entry in pairs(entries) do
		if not entry.behaviour and model.Parent then
			local at = if entry.state == HOP_AIRBORNE and entry.landingAt
				then entry.landingAt
				else model:GetPivot().Position
			table.insert(crowd, { entry = entry, position = at })
		end
	end

	return crowd
end

--[[
	Where every player is this tick, for "is anybody near enough to see
	this creature idle" (farFromEveryone). Flat distance; reused table.
]]
local FAR_IDLE = 110
local FAR_IDLE_STEP = 0.1
local playerSpots = {}

local function refreshPlayerSpots()
	table.clear(playerSpots)
	for _, player in ipairs(Players:GetPlayers()) do
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		if root then
			table.insert(playerSpots, root.Position)
		end
	end
end

local function farFromEveryone(position: Vector3): boolean
	for _, spot in ipairs(playerSpots) do
		local dx, dz = spot.X - position.X, spot.Z - position.Z
		if dx * dx + dz * dz < FAR_IDLE * FAR_IDLE then
			return false
		end
	end
	return true
end

local function stepAll(dt)
	local now = os.clock()
	local crowd = crowdSnapshot()
	-- Walkers keep their elbow room through GroundNav.
	GroundNav.setCrowd(crowd)
	refreshPlayerSpots()

	for model, entry in pairs(entries) do
		if not model.Parent or not entry.root.Parent then
			-- Something else destroyed it. Drop the record rather than moving a
			-- part that is no longer in the world - through removeEntry, so a
			-- boss still gets its `finish` and its bar is taken down. Dropping
			-- it by hand left the boss bar and the Eye's red sky up for good.
			removeEntry(model, "destroyed")
			continue
		end

		--[[
			The jelly, BEFORE anything reads where it is.

			Changing shape moves the model - SlimeBody lifts the pivot by
			however far the underside travelled, so the feet stay planted - and
			it rewrites `feetOffset` while it is there. Stepping it after the
			position had been read would place the enemy from a measurement
			taken of a different shape, once per tick, forever.

			It costs nothing when nothing is animating, which for a hopper is
			the middle of a hop and the wait between them.

			Not for a behaviour-driven one. A boss builds its own body and steps
			it itself, and stepping it here as well would do every shape change
			twice a tick - two bounding box measurements and two PivotTos for
			one frame of animation.
		]]
		if entry.body and not entry.behaviour then
			entry.body:step()
		end

		--[[
			HELD: somebody else is moving it this frame.

			Its jelly was stepped above so it still deforms; nothing else of
			its own runs - no aggro, no hop, no contact damage (the holder's
			attack decides what it hurts) and no give-up timer, because a
			creature in a boss's grip has not lost interest in anyone.
		]]
		if held[model] then
			entry.lastSeenPlayerAt = now
			continue
		end

		-- The PIVOT, not the root part. PivotTo writes the pivot, feetOffset is
		-- measured from the pivot, and a model whose pivot is not its root would
		-- otherwise be read in one frame of reference and written in another -
		-- which drifts a little further every tick.
		local position = model:GetPivot().Position

		-- A wild enemy that ends up in the spawn clearing anyway - knocked in,
		-- or there before the rule - leaves it.
		if entry.wild and inSafeZone(position) then
			removeEntry(model, "safe zone")
			continue
		end

		--[[
			A creature with a behaviour module owns its whole tick.

			Everything below - the aggro/give-up dance, Fly, Hop, contact damage,
			the despawn timer - is the default creature, and a boss is not one:
			it does not lose interest, it does not wander off, and what it does
			when a player is in range is the entire point of it. Handing it the
			tick outright is cheaper to reason about than a movement kind with
			six flags on it, and it cannot be broken by a later change to how
			slimes decide to jump.
		]]
		if entry.behaviour then
			local ok, err = pcall(entry.behaviour.step, entry, dt, now)
			if not ok then
				warn(string.format(
					"[EnemyService] %s behaviour errored: %s", tostring(entry.name), tostring(err)
				))
			end
			continue
		end

		--[[
			Who it is after, from its brain: nil while it is still noticing
			somebody (the "!" beat) or hunting one it lost sight of - both of
			which Brain.idle below acts out. A chase still runs past aggro
			range up to giveUpRange.
		]]
		Profiler.enter("Enemy.brain")
		local target, targetRoot = Brain.target(entry, position, now)
		Profiler.leave("Enemy.brain")
		if target or entry.chasing then
			entry.lastSeenPlayerAt = now
		end

		-- A passive animal that nobody has provoked is not "abandoned" while
		-- somebody is about: it is just minding its own business.
		if not target and entry.def.passive then
			for _, player in ipairs(Players:GetPlayers()) do
				local hrp = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
				if hrp and (hrp.Position - position).Magnitude <= entry.def.aggroRange then
					entry.lastSeenPlayerAt = now
					break
				end
			end
		end

		-- A trait gets first refusal on the tick, target or not: a move it
		-- has committed to finishes after the player it was aimed at runs off.
		if entry.trait then
			Profiler.enter("Enemy.trait")
			local handled = traitCall(
				entry, "step", target, targetRoot and targetRoot.Position, position, dt, now
			)
			Profiler.leave("Enemy.trait")
			if handled then
				continue
			end
		end

		local gait = entry.mind and entry.mind.gait

		if target then
			local hrp = targetRoot
			if hrp and gait == "walk" and entry.state == HOP_GROUNDED then
				-- A walker whose trait let the tick go: plain footwork at it.
				-- (Its airborne arcs - jumps, lunges, falls - are the hop's.)
				Brain.engage(entry, hrp.Position, dt, entry.def.speed, entry.def.contactRange * 0.8)
				applyContactDamage(entry, model:GetPivot().Position, now)
			elseif hrp then
				local targetPosition = hrp.Position
				local moved

				local facing

				if entry.def.movement == "Fly" then
					moved = stepFly(entry, position, targetPosition, dt, crowd)

					local flat = Vector3.new(
						targetPosition.X - moved.X, 0, targetPosition.Z - moved.Z
					)
					facing = if flat.Magnitude > 0.05 then flat.Unit else nil
				else
					moved, facing = stepHop(entry, position, targetPosition, dt, now, crowd)
				end

				--[[
					A nil facing means "hold the one you have", which is what a
					hopper returns in mid-air: it committed to a direction at
					takeoff and cannot turn until it lands. placeModel takes
					that reading of nil directly.

					`moved` is a PIVOT position and placeModel wants FEET, so
					the offset comes back off before handing it over - the two
					have to be in the same frame of reference or an enemy sinks
					by its own height the moment it moves.
				]]
				EnemyService.placeModel(
					entry, moved - Vector3.new(0, entry.feetOffset, 0), facing
				)
				traitCall(entry, "pose", now)

				-- A lunge hits harder than a bump. The enemy still only reports
				-- raw damage; which number it reports is the whole difference
				-- between a slime brushing past you and one landing on you.
				local damage = if entry.lunging and entry.def.lungeDamage
					then entry.def.lungeDamage
					else entry.def.contactDamage

				applyContactDamage(entry, moved, now, damage)
			end
		elseif entry.state == HOP_AIRBORNE then
			--[[
				Losing sight of a player mid-jump must not stop the jump. Only
				the target is gone; gravity is not, and freezing a hopper in the
				air the instant somebody steps out of range is exactly the kind
				of thing that makes a creature look like a puppet.

				Stepped against its own position, so it finishes the arc it
				committed to and then sits down, rather than aiming a new one.
			]]
			local moved = stepHop(entry, position, position, dt, now)

			-- No facing: it is finishing an arc it already committed to, and
			-- turning it now would be steering a jump nobody is aiming.
			EnemyService.placeModel(
				entry, moved - Vector3.new(0, entry.feetOffset, 0), nil
			)
			traitCall(entry, "pose", now)
		else
			--[[
				Nobody to chase: its brain decides - the "!" beat, hunting a
				lost target, a look about, the walk home, strolling, grazing,
				herding, patrolling. A walker is moved there and then; a
				hopper or a flyer gets a point back, made for with its own
				state machine (a flyer bobs, a slime hops and sits).
			]]
			-- Far from everyone, a calm creature is stepped a few times a
			-- second instead of every tick, in bigger steps: nobody is near
			-- enough to see the difference, and most idle cost is placement.
			local idleDt = dt
			local skip = false
			if entry.state == HOP_GROUNDED and farFromEveryone(position) then
				entry.idleAcc = (entry.idleAcc or 0) + dt
				if entry.idleAcc < FAR_IDLE_STEP then
					skip = true
				else
					idleDt = entry.idleAcc
					entry.idleAcc = 0
				end
			end
			Profiler.enter("Enemy.idle")
			local wish = if skip then nil else Brain.idle(entry, position, idleDt, now)
			Profiler.leave("Enemy.idle")
			if wish and entry.def.movement == "Fly" then
				local moved, facing = stepIdleFly(entry, position, idleDt, wish)
				if moved then
					EnemyService.placeModel(entry, moved - Vector3.new(0, entry.feetOffset, 0), facing)
					traitCall(entry, "pose", now)
				end
			elseif wish and gait == "hop" then
				local moved, facing = stepHop(entry, position, wish, idleDt, now, crowd, true)
				EnemyService.placeModel(entry, moved - Vector3.new(0, entry.feetOffset, 0), facing)
				traitCall(entry, "pose", now)
			end

			-- A wild one is EnemySpawner's to put away, out of sight; a timer
			-- here took packs away in front of the people watching them.
			if not entry.wild and now - entry.lastSeenPlayerAt >= entry.def.despawnSeconds then
				removeEntry(model, "abandoned")
				continue
			end
		end
	end

	Profiler.sample("Enemy.alive", aliveCount, "enemies")
end

local function onHeartbeat(dt)
	tickAccumulator += dt
	if tickAccumulator < EnemyConfig.TickInterval then
		return
	end

	local step = tickAccumulator
	tickAccumulator = 0

	-- Not aliveCount: adopted entries (training dummies) are not counted in
	-- it but still need their tick.
	if next(entries) == nil then
		return
	end

	Profiler.enter("Enemy.tick")
	stepAll(step)
	Profiler.leave("Enemy.tick")
end

function EnemyService.init()
	if isInitialized then
		return
	end
	isInitialized = true

	EnemyConfig.validate()
	ensureWorldFolder()

	-- The creature traits' kit owns the CreatureFX remote; loaded now so the
	-- remote exists before any client waits on it, not at the first spawn.
	local creatures = ServerScriptService:FindFirstChild("Creatures")
	local creatureKit = creatures and creatures:FindFirstChild("CreatureKit")
	if creatureKit then
		local ok, err = pcall(require, creatureKit)
		if not ok then
			warn("[EnemyService] CreatureKit did not load: " .. tostring(err))
		end
	end

	if not findAssets() then
		warn(string.format(
			"[EnemyService] ReplicatedStorage.%s does not exist yet. Enemies cannot spawn "
				.. "until it does, holding a Model for each asset named in EnemyConfig.",
			EnemyConfig.AssetsFolder
		))
	end

	Players.PlayerRemoving:Connect(function(player)
		-- The per-player damage cooldowns are weak-keyed, so they clear
		-- themselves; anything still CHASING the player is released here so it
		-- picks a new target on its next tick instead of holding a dead one.
		for _, entry in pairs(entries) do
			if entry.chasing == player then
				entry.chasing = nil
			end
		end
	end)

	RunService.Heartbeat:Connect(onHeartbeat)
end

return EnemyService
