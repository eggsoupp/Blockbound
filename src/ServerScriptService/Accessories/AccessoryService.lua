--[[
	AccessoryService

	What worn accessories DO, beyond the numbers GearService adds up. Every
	behaviour is data on the item (`effects`, see
	Shared.Accessories.AccessoryCatalog); this module runs them.

	  AccessoryService.init()
	  AccessoryService.rollCrit(player) -> boolean        WeaponServer, per swing
	  AccessoryService.weaponHit(player, model, dealt, alive)   after each blow
	  AccessoryService.attackSpeed(player) -> multiplier  WeaponServer, per press

	WHERE IT HOOKS IN
	  weapon hits   WeaponServer calls weaponHit: lifesteal, afflict, freeze,
	                chain, explode, knock
	  being hit     a CombatService guard (dodge, ward, cheatDeath) and
	                CombatService.onDamaged (thorns, nova, spikes, bees,
	                starfall, mend)
	  kills         EnemyService.onKilled (luck, soulMana, burst)
	  always        a 10 Hz loop (orbit), a 1 Hz loop (health regen, aura),
	                and per-effect timers (spirit, pulse)

	Only weapon blows set things off. Ability hits, afflictions, chains and
	the rest never do, so nothing here can feed itself.

	WHAT CLIENTS SEE
	  One RemoteEvent, AccessoryFX, to every client: (kind, ...) for a moment
	  (a proc, a burst). Lasting things are character attributes the client
	  draws for itself: AccOrbit, AccAura, AccSpirit, AccWard. Orbiters turn on
	  the shared server clock, so the blades a client draws are where the
	  server hurts things.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ItemDefinitions = require(ReplicatedStorage:WaitForChild("ItemDefinitions"))
local InventoryConstants = require(ReplicatedStorage:WaitForChild("InventoryConstants"))
local EnemyDrops = require(ReplicatedStorage:WaitForChild("EnemyDrops"))
local Remotes = require(Shared:WaitForChild("Net"):WaitForChild("Remotes"))
local AccessoryOrbit = require(Shared:WaitForChild("Accessories"):WaitForChild("AccessoryOrbit"))

local InventoryService = require(ServerScriptService:WaitForChild("InventoryService"))
local GearService = require(ServerScriptService:WaitForChild("GearService"))
local CombatService = require(ServerScriptService:WaitForChild("CombatService"))
local EnemyService = require(ServerScriptService:WaitForChild("EnemyService"))
local ManaService = require(ServerScriptService:WaitForChild("ManaService"))
local GroundDrops = require(ServerScriptService:WaitForChild("GroundDrops"))

local AccessoryService = {}

local FX = Remotes.ensure("AccessoryFX", "RemoteEvent")
local AccessoryJump = Remotes.ensure("AccessoryJump", "RemoteEvent")

local random = Random.new()

local THORNS_RADIUS = 10
local ORBIT_HIT_RADIUS = 3.2
local ORBIT_REHIT = 0.6 -- seconds before one orbiter may hit the same enemy again
local AFFLICT_TICK = 0.5
local SPIRIT_TRAVEL = 0.3

-- ---------------------------------------------------------------------------
-- What each player is wearing, sorted by when it acts
-- ---------------------------------------------------------------------------

-- player -> { signature, hit, hurt, kill, orbit, aura, spirit, pulse, cheatDeath, ward, knock }
local worn = {}
-- player -> per-player timers and cooldowns
local state = {}

local TRIGGER = {
	afflict = "hit", freeze = "hit", chain = "hit", explode = "hit",
	nova = "hurt", spikes = "hurt", bees = "hurt", starfall = "hurt", mend = "hurt",
	soulMana = "kill", burst = "kill",
	orbit = "orbit", aura = "aura", spirit = "spirit", pulse = "pulse",
}

local function emptyWorn()
	return { signature = "", hit = {}, hurt = {}, kill = {}, orbit = {}, aura = {}, spirit = {}, pulse = {} }
end

local function collect(player)
	local inventory = InventoryService.GetInventory(player)
	local names = {}
	if inventory then
		local slots = inventory:GetAll()
		for index = 1, #slots do
			if InventoryConstants.getSlotRestriction(index) ~= nil then
				local slot = slots[index]
				if slot and slot.name then
					table.insert(names, slot.name)
				end
			end
		end
	end
	local signature = table.concat(names, ",")
	local current = worn[player]
	if current and current.signature == signature then
		return current, false
	end

	local out = emptyWorn()
	out.signature = signature
	for _, name in ipairs(names) do
		local definition = ItemDefinitions[name]
		for _, effect in ipairs(definition and definition.effects or {}) do
			local bucket = TRIGGER[effect.kind]
			if bucket then
				table.insert(out[bucket], effect)
			elseif effect.kind == "cheatDeath" then
				out.cheatDeath = out.cheatDeath or effect
			elseif effect.kind == "ward" then
				-- Two wards recharge faster rather than stacking charges.
				out.ward = if out.ward then { cooldown = out.ward.cooldown * 0.6 } else effect
			elseif effect.kind == "knock" then
				out.knock = math.max(out.knock or 0, effect.speed or 0)
			end
		end
	end
	worn[player] = out
	return out, true
end

local function rootOf(player)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if humanoid and root and humanoid.Health > 0 then
		return root, humanoid, character
	end
	return nil
end

local function stateOf(player)
	local s = state[player]
	if not s then
		s = { wardReadyAt = 0, cheatReadyAt = 0, spiritAt = {}, pulseAt = {}, orbitHits = setmetatable({}, { __mode = "k" }) }
		state[player] = s
	end
	return s
end

local function summonScale(player)
	return 1 + GearService.get(player).summonDamage
end

-- Draws the lasting effects: attributes on the character the client reads.
local function publish(player, effects)
	local character = player.Character
	if not character then
		return
	end
	local orbit = {}
	for _, effect in ipairs(effects.orbit) do
		table.insert(orbit, string.format("%s:%d:%g", effect.style, effect.count, effect.radius))
	end
	local aura = {}
	for _, effect in ipairs(effects.aura) do
		table.insert(aura, string.format("%s:%g", effect.style, effect.radius))
	end
	local spirit = {}
	for _, effect in ipairs(effects.spirit) do
		table.insert(spirit, effect.style)
	end
	character:SetAttribute("AccOrbit", if #orbit > 0 then table.concat(orbit, ";") else nil)
	character:SetAttribute("AccAura", if #aura > 0 then table.concat(aura, ";") else nil)
	character:SetAttribute("AccSpirit", if #spirit > 0 then table.concat(spirit, ";") else nil)
	local s = stateOf(player)
	character:SetAttribute("AccWard", if effects.ward then os.clock() >= s.wardReadyAt else nil)
end

-- ---------------------------------------------------------------------------
-- Afflictions: damage over time on enemies
-- ---------------------------------------------------------------------------

-- model -> { style, dps, untilAt, dealer, nextAt }
local afflicted = {}

local function afflict(model, dealer, style, dps, seconds)
	local now = os.clock()
	local current = afflicted[model]
	if current and current.untilAt > now and current.dps > dps and current.style == style then
		current.untilAt = math.max(current.untilAt, now + seconds)
		return
	end
	afflicted[model] = { style = style, dps = dps, untilAt = now + seconds, dealer = dealer, nextAt = now + AFFLICT_TICK }
	FX:FireAllClients("afflict", model, style, seconds)
end

local function tickAfflictions(now)
	for model, entry in pairs(afflicted) do
		if now >= entry.untilAt or not EnemyService.isAlive(model) then
			afflicted[model] = nil
		elseif now >= entry.nextAt then
			entry.nextAt = now + AFFLICT_TICK
			local dealer = if entry.dealer and entry.dealer.Parent then entry.dealer else nil
			EnemyService.damage(model, math.max(1, math.floor(entry.dps * AFFLICT_TICK + 0.5)), dealer)
		end
	end
end

-- ---------------------------------------------------------------------------
-- Freezing: the enemy is held still (EnemyService.hold refuses bosses)
-- ---------------------------------------------------------------------------

local FREEZER = "AccessoryFreeze"
local frozen = {}

local function freeze(model, seconds)
	if frozen[model] then
		return
	end
	local grip = EnemyService.hold(model, FREEZER)
	if not grip then
		return
	end
	frozen[model] = grip
	FX:FireAllClients("freeze", model, seconds)
	task.delay(seconds, function()
		frozen[model] = nil
		grip:release()
	end)
end

-- Every live enemy within `radius` of `center`, but `except`.
local function enemiesNear(center, radius, except)
	local found = {}
	EnemyService.forEachNear(center, radius, function(model, position)
		if model ~= except then
			table.insert(found, { model = model, position = position, distance = (position - center).Magnitude })
		end
	end)
	table.sort(found, function(a, b)
		return a.distance < b.distance
	end)
	return found
end

local function hurtAround(center, radius, damage, dealer, except)
	local hit = 0
	for _, found in ipairs(enemiesNear(center, radius, except)) do
		EnemyService.damage(found.model, damage, dealer)
		hit += 1
	end
	return hit
end

-- ---------------------------------------------------------------------------
-- Weapon hits
-- ---------------------------------------------------------------------------

function AccessoryService.rollCrit(player): boolean
	local chance = GearService.get(player).critChance
	return chance > 0 and random:NextNumber() < chance
end

function AccessoryService.attackSpeed(player): number
	return 1 + GearService.get(player).attackSpeed
end

function AccessoryService.weaponHit(player, model, dealt, alive, critical)
	local effects = collect(player)
	local bonuses = GearService.get(player)
	local position = model:GetPivot().Position

	if critical then
		FX:FireAllClients("crit", position)
	end

	if bonuses.lifesteal > 0 and dealt > 0 then
		CombatService.heal(player, dealt * bonuses.lifesteal)
	end

	if alive and effects.knock then
		local root = rootOf(player)
		if root then
			EnemyService.knockback(model, position - root.Position, effects.knock, 18)
		end
	end

	for _, effect in ipairs(effects.hit) do
		if random:NextNumber() < (effect.chance or 1) then
			local kind = effect.kind
			if kind == "afflict" and alive then
				afflict(model, player, effect.style, math.max(1, dealt * effect.power), effect.seconds)
			elseif kind == "freeze" and alive then
				freeze(model, effect.seconds)
			elseif kind == "chain" then
				local points = { position }
				for _, found in ipairs(enemiesNear(position, effect.range, model)) do
					if #points > effect.targets then
						break
					end
					EnemyService.damage(found.model, math.max(1, math.floor(dealt * effect.power + 0.5)), player)
					table.insert(points, found.position)
				end
				if #points > 1 then
					FX:FireAllClients("chain", effect.style, points)
				end
			elseif kind == "explode" then
				FX:FireAllClients("explode", effect.style, position, effect.radius)
				hurtAround(position, effect.radius, math.max(1, math.floor(dealt * effect.power + 0.5)), player, model)
			end
		end
	end
end

-- ---------------------------------------------------------------------------
-- Being hit
-- ---------------------------------------------------------------------------

local function guard(player, dealt, humanoid)
	local effects = collect(player)
	local s = stateOf(player)
	local now = os.clock()
	local character = player.Character

	local dodge = GearService.get(player).dodge
	if dodge > 0 and random:NextNumber() < dodge then
		FX:FireAllClients("dodge", character)
		return 0
	end

	if effects.ward and now >= s.wardReadyAt then
		s.wardReadyAt = now + effects.ward.cooldown
		FX:FireAllClients("ward", character)
		if character then
			character:SetAttribute("AccWard", false)
			task.delay(effects.ward.cooldown, function()
				if character.Parent and worn[player] and worn[player].ward then
					character:SetAttribute("AccWard", true)
				end
			end)
		end
		return 0
	end

	if effects.cheatDeath and dealt >= humanoid.Health and now >= s.cheatReadyAt then
		s.cheatReadyAt = now + effects.cheatDeath.cooldown
		FX:FireAllClients("cheat", character)
		task.defer(function()
			CombatService.heal(player, humanoid.MaxHealth * effects.cheatDeath.heal)
		end)
		return math.max(0, humanoid.Health - 1)
	end

	return dealt
end

local function hurt(player, dealt)
	local effects = collect(player)
	local root, humanoid, character = rootOf(player)
	if not root then
		return
	end
	local center = root.Position

	local thorns = GearService.get(player).thorns
	if thorns > 0 then
		local damage = math.max(2, math.floor(dealt * thorns + 0.5))
		if hurtAround(center, THORNS_RADIUS, damage, player) > 0 then
			FX:FireAllClients("thorns", center, THORNS_RADIUS)
		end
	end

	local scale = nil
	for _, effect in ipairs(effects.hurt) do
		if random:NextNumber() < (effect.chance or 1) then
			scale = scale or summonScale(player)
			local kind = effect.kind
			if kind == "nova" then
				FX:FireAllClients("nova", center, effect.radius)
				for _, found in ipairs(enemiesNear(center, effect.radius)) do
					freeze(found.model, effect.seconds)
				end
			elseif kind == "spikes" then
				FX:FireAllClients("spikes", center, effect.radius)
				hurtAround(center, effect.radius, math.floor(effect.damage * scale + 0.5), player)
			elseif kind == "bees" then
				local targets = {}
				for _, found in ipairs(enemiesNear(center, 24)) do
					table.insert(targets, found.model)
					if #targets >= effect.count then
						break
					end
				end
				FX:FireAllClients("bees", center, targets, effect.count)
				local damage = math.floor(effect.damage * scale + 0.5)
				task.delay(0.7, function()
					for _, model in ipairs(targets) do
						if EnemyService.isAlive(model) then
							EnemyService.damage(model, damage, player)
						end
					end
				end)
			elseif kind == "starfall" then
				local points, targets = {}, {}
				for _, found in ipairs(enemiesNear(center, effect.radius)) do
					table.insert(points, found.position)
					table.insert(targets, found.model)
					if #targets >= effect.count then
						break
					end
				end
				if #targets > 0 then
					FX:FireAllClients("starfall", points)
					local damage = math.floor(effect.damage * scale + 0.5)
					task.delay(0.55, function()
						for _, model in ipairs(targets) do
							if EnemyService.isAlive(model) then
								EnemyService.damage(model, damage, player)
							end
						end
					end)
				end
			elseif kind == "mend" then
				CombatService.heal(player, effect.heal)
				FX:FireAllClients("mend", character)
			end
		end
	end
end

-- ---------------------------------------------------------------------------
-- Kills
-- ---------------------------------------------------------------------------

local function killed(player, enemyName, position, isBoss)
	if typeof(player) ~= "Instance" or not player:IsA("Player") or not player.Parent then
		return
	end
	local effects = collect(player)
	local bonuses = GearService.get(player)

	-- Luck: the whole loot table again. Never for bosses, whose trophies
	-- would otherwise come out of luck.
	if not isBoss and bonuses.luck > 0 and random:NextNumber() < bonuses.luck then
		for _, drop in ipairs(EnemyDrops.roll(enemyName, random)) do
			GroundDrops.spawn(drop.item, drop.amount, position, player, true)
		end
		FX:FireAllClients("luck", position)
	end

	local scale = nil
	for _, effect in ipairs(effects.kill) do
		if effect.kind == "soulMana" then
			ManaService.restore(player, effect.amount)
		elseif effect.kind == "burst" and random:NextNumber() < (effect.chance or 1) then
			scale = scale or summonScale(player)
			FX:FireAllClients("burst", effect.style, position, effect.radius)
			hurtAround(position, effect.radius, math.floor(effect.damage * scale + 0.5), player)
			if effect.freeze then
				for _, found in ipairs(enemiesNear(position, effect.radius)) do
					freeze(found.model, effect.freeze)
				end
			end
		end
	end
end

-- ---------------------------------------------------------------------------
-- The loops
-- ---------------------------------------------------------------------------

local function tickOrbits(now, serverTime)
	for player, effects in pairs(worn) do
		if #effects.orbit > 0 then
			local root = rootOf(player)
			if root then
				local s = stateOf(player)
				local scale = summonScale(player)
				local center = root.Position
				for ring, effect in ipairs(effects.orbit) do
					local damage = math.floor(effect.damage * scale + 0.5)
					for blade = 1, effect.count do
						local point = center + AccessoryOrbit.offset(serverTime, ring, blade, effect.count, effect.radius)
						EnemyService.forEachNear(point, ORBIT_HIT_RADIUS, function(model)
							local key = s.orbitHits[model]
							if not key or now - key >= ORBIT_REHIT then
								s.orbitHits[model] = now
								EnemyService.damage(model, damage, player)
							end
						end)
					end
				end
			end
		end
	end
end

local function tickSeconds()
	for _, player in ipairs(Players:GetPlayers()) do
		local root, humanoid = rootOf(player)
		if root then
			local effects = collect(player)
			local bonuses = GearService.get(player)
			if bonuses.healthRegen > 0 and humanoid.Health < humanoid.MaxHealth then
				CombatService.heal(player, bonuses.healthRegen)
			end
			if #effects.aura > 0 then
				local scale = summonScale(player)
				for _, effect in ipairs(effects.aura) do
					local damage = math.max(1, math.floor(effect.damage * scale + 0.5))
					local hit = {}
					for _, found in ipairs(enemiesNear(root.Position, effect.radius)) do
						EnemyService.damage(found.model, damage, player)
						table.insert(hit, found.model)
					end
					-- So everyone sees what the aura is burning.
					if #hit > 0 then
						FX:FireAllClients("auraHit", effect.style, hit)
					end
				end
			end
		end
	end
end

local function tickTimers(now)
	for player, effects in pairs(worn) do
		if #effects.spirit > 0 or #effects.pulse > 0 then
			local root = rootOf(player)
			if root then
				local s = stateOf(player)
				for index, effect in ipairs(effects.spirit) do
					if now >= (s.spiritAt[index] or 0) then
						local target = enemiesNear(root.Position, effect.range)[1]
						if target then
							s.spiritAt[index] = now + effect.every
							local model = target.model
							FX:FireAllClients("spirit", player, index, effect.style, model)
							local damage = math.floor(effect.damage * summonScale(player) + 0.5)
							task.delay(SPIRIT_TRAVEL, function()
								if EnemyService.isAlive(model) then
									EnemyService.damage(model, damage, player)
									if effect.style == "dragon" and EnemyService.isAlive(model) then
										afflict(model, player, "burn", damage * 0.25, 3)
									end
								end
							end)
						end
					end
				end
				for index, effect in ipairs(effects.pulse) do
					if now >= (s.pulseAt[index] or 0) then
						s.pulseAt[index] = now + effect.every
						FX:FireAllClients("pulse", root.Position, effect.radius)
						for _, other in ipairs(Players:GetPlayers()) do
							local otherRoot = rootOf(other)
							if otherRoot and (otherRoot.Position - root.Position).Magnitude <= effect.radius then
								CombatService.heal(other, effect.heal)
							end
						end
					end
				end
			end
		end
	end
end

local function sweepWorn()
	for _, player in ipairs(Players:GetPlayers()) do
		local effects, changed = collect(player)
		local character = player.Character
		if character and (changed or character:GetAttribute("AccSignature") ~= effects.signature) then
			character:SetAttribute("AccSignature", effects.signature)
			publish(player, effects)
		end
	end
end

local started = false

-- One loop step, so an error in one cannot stop the others running.
local function guarded(name, step, ...)
	local ok, err = pcall(step, ...)
	if not ok then
		warn("[AccessoryService] " .. name .. " failed:", err)
	end
end

function AccessoryService.init()
	if started then
		return
	end
	started = true

	CombatService.addGuard(guard)
	CombatService.onDamaged(hurt)
	EnemyService.onKilled(killed)

	-- A mid-air jump: everyone sees the puff under the jumper's feet.
	local lastJump = setmetatable({}, { __mode = "k" })
	AccessoryJump.OnServerEvent:Connect(function(player)
		local now = os.clock()
		if now - (lastJump[player] or 0) < 0.15 then
			return
		end
		lastJump[player] = now
		local root = rootOf(player)
		if root and GearService.get(player).extraJumps > 0 then
			FX:FireAllClients("airJump", root.Position)
		end
	end)

	Players.PlayerRemoving:Connect(function(player)
		worn[player] = nil
		state[player] = nil
	end)

	local orbitClock, secondClock, sweepClock = 0, 0, 0
	RunService.Heartbeat:Connect(function(dt)
		local now = os.clock()
		orbitClock += dt
		secondClock += dt
		sweepClock += dt
		if sweepClock >= 0.5 then
			sweepClock = 0
			guarded("sweep", sweepWorn)
		end
		if orbitClock >= 0.1 then
			orbitClock = 0
			guarded("orbit", tickOrbits, now, workspace:GetServerTimeNow())
			guarded("afflict", tickAfflictions, now)
			guarded("timers", tickTimers, now)
		end
		if secondClock >= 1 then
			secondClock = 0
			guarded("seconds", tickSeconds)
		end
	end)
end

return AccessoryService
