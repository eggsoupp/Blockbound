--[[
	CombatService

	The one place damage to a player is worked out and applied.

	  CombatService.init()
	  CombatService.applyDamage(player, amount, source) -> dealt
	  CombatService.getDefense(player) -> number
	  CombatService.heal(player, amount) -> healed
	  CombatService.getStats()

	THE SPLIT, AND WHY IT IS THIS WAY ROUND

	Whatever hits you says only how hard it hit - a slime says 5, a fall would
	say however far. It does not know or care about armour. This module turns
	that into what you actually lose, using CombatConfig's curve and whatever
	you are wearing.

	That separation is the useful part: adding a trap, a projectile or a boss
	means calling applyDamage, never reimplementing mitigation, and rebalancing
	armour means editing CombatConfig and nothing else.

	IT HAS TO BE THE SERVER THAT DOES IT

	The natural way to describe this is "tell a script how much I was hit for
	and let it work out the rest", and that is exactly right - as long as the
	script is this one. A client cannot be trusted with the subtraction: a
	client that computes its own damage is a client that can compute zero, and
	the enemies become decorative. So the server sends the RESULT to the
	interface, never the question.

	WHERE DEFENSE COMES FROM

	Summed from `buffs.defense` on whatever sits in the player's gear slots -
	the armour and accessory slots defined by InventoryConstants - by
	GearService, which totals every stat gear can raise. Max health comes from
	the same place (`buffs.maxHealth`), so an amulet that adds health is an item
	entry rather than a code change.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CombatConfig = require(Shared:WaitForChild("Combat"):WaitForChild("CombatConfig"))
local Remotes = require(Shared:WaitForChild("Net"):WaitForChild("Remotes"))
local Profiler = require(Shared:WaitForChild("Debug"):WaitForChild("Profiler"))

local GearService = require(ServerScriptService:WaitForChild("GearService"))

local CombatStatsRE = Remotes.ensure("CombatStats", "RemoteEvent")

local CombatService = {}

local isInitialized = false

-- player -> os.clock() of their last hit, for the grace period.
local lastHitAt = setmetatable({}, { __mode = "k" })

-- player -> the defense last pushed to that client, so a 1Hz sweep can send
-- only what changed rather than a heartbeat of identical numbers.
local sentDefense = setmetatable({}, { __mode = "k" })

-- player -> true while applyDamage is mid-write and will send a better message
-- itself. See the comment where it is set.
local suppressPush = setmetatable({}, { __mode = "k" })

-- Players who take no damage at all. Set by /god; see setInvulnerable. Weak,
-- so leaving the server clears it whether or not anything remembered to.
local invulnerable = setmetatable({}, { __mode = "k" })

-- player -> os.clock() until which they take no damage: the wish reveal holds
-- the camera in the sky, so WishService shields its watcher for at most a few
-- seconds longer than the reveal can take, and lifts it when it closes.
local shieldedUntil = setmetatable({}, { __mode = "k" })

-- ---------------------------------------------------------------------------
-- Stats
-- ---------------------------------------------------------------------------

--[[
	Total defense from equipped gear.

	Computed on demand rather than cached. It is a walk of the gear slots -
	single figures of table lookups - and a cache would need invalidating from
	every path that can move an item, which is a much better way to end up
	showing somebody the armour they took off ten minutes ago.
]]
function CombatService.getDefense(player)
	-- Only gear slots count; GearService owns that walk, shared with every
	-- other stat gear can raise.
	return CombatConfig.BaseDefense + GearService.get(player).defense
end

-- Base health plus whatever the player is wearing (a Vitality Amulet, say).
function CombatService.getMaxHealth(player)
	return math.max(1, CombatConfig.BaseMaxHealth + GearService.get(player).maxHealth)
end

local function getHumanoid(player)
	local character = player and player.Character
	return character and character:FindFirstChildOfClass("Humanoid")
end

--[[
	Pushes the numbers the interface needs.

	The RESULT of the mitigation, never the inputs to it - the client is being
	told what is true, not asked to work it out.
]]
local function pushStats(player, defense)
	if suppressPush[player] then
		return
	end

	local humanoid = getHumanoid(player)
	if not humanoid then
		return
	end

	defense = defense or CombatService.getDefense(player)
	sentDefense[player] = defense
	-- For the biome scroll, which shows it beside the biome's recommendation.
	player:SetAttribute("Defense", defense)

	CombatStatsRE:FireClient(player, {
		health = humanoid.Health,
		maxHealth = humanoid.MaxHealth,
		defense = defense,
		reduction = CombatConfig.reductionFor(defense),
	})
end

-- ---------------------------------------------------------------------------
-- Damage
-- ---------------------------------------------------------------------------

-- Told about every hit; see CombatService.onDamaged.
local damageListeners = {}

-- guard(player, dealt, humanoid, source) -> what is left of the blow; see
-- CombatService.addGuard.
local guards = {}

--[[
	A guard sees every blow after armour and before it lands, and returns how
	much of it still lands (0 cancels it). Synchronous and called in order;
	keep it cheap.
]]
function CombatService.addGuard(guard)
	table.insert(guards, guard)
end

--[[
	Hurts a player, after armour.

	`amount` is RAW damage - what the source would do to somebody wearing
	nothing. `source` is a free-form label used for logging and for telling the
	client what hit it; it never affects the arithmetic.

	Returns how much was actually taken, so a caller can react to a hit that
	was fully absorbed or that killed.
]]
function CombatService.applyDamage(player, amount, source)
	local humanoid = getHumanoid(player)
	if not humanoid or humanoid.Health <= 0 then
		return 0
	end

	--[[
		Invulnerability, for testing.

		HERE and nowhere else, because this is the one funnel every point of
		damage in the game goes through - enemies, contact, the boss, fall
		damage, anything added later. A godmode implemented by topping the
		player's health back up would be a different thing wearing the same
		name: it would still flash the hit, still interrupt, and still lose a
		race with anything that read Health in between.

		Returning 0 also means nothing downstream believes it landed a hit, so
		the damage numbers, the screen flash and the combat stats all stay
		honest about it.
	]]
	if invulnerable[player] then
		return 0
	end

	local now = os.clock()
	-- A short shield while the player watches a wish reveal (see shield()).
	if (shieldedUntil[player] or 0) > now then
		return 0
	end
	if CombatConfig.InvulnerableSeconds > 0 then
		local last = lastHitAt[player]
		if last and now - last < CombatConfig.InvulnerableSeconds then
			return 0
		end
	end

	local defense = CombatService.getDefense(player)
	local dealt = CombatConfig.mitigate(amount, defense)
	if dealt <= 0 then
		return 0
	end

	-- Guards (Accessories.AccessoryService: a dodge, a ward, an ankh) may
	-- shrink or cancel the blow after armour, knowing what it would leave.
	for _, guard in ipairs(guards) do
		local ok, result = pcall(guard, player, dealt, humanoid, source)
		if ok and type(result) == "number" then
			dealt = math.max(0, result)
		elseif not ok then
			warn("[CombatService] guard errored:", result)
		end
	end
	if dealt <= 0 then
		return 0
	end

	lastHitAt[player] = now

	--[[
		TakeDamage fires HealthChanged synchronously, and that handler pushes the
		stats too - so without this every hit sent two near-identical packets,
		one plain and one carrying the hit. Suppressed across the write, because
		the richer message below is the one worth sending.
	]]
	suppressPush[player] = true
	humanoid:TakeDamage(dealt)
	suppressPush[player] = nil

	Profiler.count("Combat.hit")
	Profiler.sample("Combat.damageDealt", dealt, "hp")

	CombatStatsRE:FireClient(player, {
		health = humanoid.Health,
		maxHealth = humanoid.MaxHealth,
		defense = defense,
		reduction = CombatConfig.reductionFor(defense),
		-- Present only on a hit, which is what tells the interface to react
		-- rather than just redraw.
		hit = dealt,
		source = source,
	})
	sentDefense[player] = defense

	for _, listener in ipairs(damageListeners) do
		task.spawn(listener, player, dealt, source)
	end

	return dealt
end

--[[
	Called with (player, dealt, source) after every hit that landed - after
	armour, never for a fully absorbed one. For things a hit interrupts, such as
	IslandRecall's channel; health going down for other reasons (a gear change
	lowering the maximum) is not a hit.
]]
function CombatService.onDamaged(listener)
	table.insert(damageListeners, listener)
end

--[[
	Turns damage off for one player, and reports what it is now.

	Deliberately not persisted and not saved anywhere: it is cleared by leaving,
	and there is no way to switch it on that is not an admin typing a command.
]]
function CombatService.setInvulnerable(player, on: boolean): boolean
	invulnerable[player] = if on then true else nil
	-- Replicated UI hint; server gameplay still uses the private table above.
	player:SetAttribute("GodMode", on == true)
	return invulnerable[player] == true
end

-- Shields a player from damage for `seconds` (0 lifts it). Not /god: it
-- expires by itself and never shows the GodMode hint.
function CombatService.shield(player, seconds: number)
	shieldedUntil[player] = if seconds > 0 then os.clock() + seconds else nil
end

function CombatService.isInvulnerable(player): boolean
	return invulnerable[player] == true
end

function CombatService.heal(player, amount)
	local humanoid = getHumanoid(player)
	if not humanoid or humanoid.Health <= 0 then
		return 0
	end

	amount = math.max(0, tonumber(amount) or 0)
	local before = humanoid.Health
	humanoid.Health = math.min(humanoid.MaxHealth, before + amount)

	local healed = humanoid.Health - before
	if healed > 0 then
		pushStats(player)
	end

	return healed
end

function CombatService.getStats()
	local rows = {}

	for _, player in ipairs(Players:GetPlayers()) do
		local humanoid = getHumanoid(player)
		rows[player.Name] = {
			health = if humanoid then math.floor(humanoid.Health + 0.5) else 0,
			maxHealth = if humanoid then humanoid.MaxHealth else 0,
			defense = CombatService.getDefense(player),
		}
	end

	return rows
end

-- ---------------------------------------------------------------------------
-- Lifecycle
-- ---------------------------------------------------------------------------

local function onCharacterAdded(player, character)
	local humanoid = character:WaitForChild("Humanoid", 10)
	if not humanoid then
		return
	end

	-- The game's own number, not Roblox's default, and including whatever gear
	-- the player is wearing. Set before Health, or the new maximum would clamp
	-- a full bar down to the old one.
	local maxHealth = CombatService.getMaxHealth(player)
	humanoid.MaxHealth = maxHealth
	humanoid.Health = maxHealth

	humanoid.HealthChanged:Connect(function()
		pushStats(player)
	end)

	-- Deferred: the client's own scripts are still starting when the character
	-- appears, and a stats push that arrives before the interface is listening
	-- is a bar that stays empty until the first hit lands.
	task.delay(1, function()
		if player.Parent and player.Character == character then
			pushStats(player)
		end
	end)
end

function CombatService.init()
	if isInitialized then
		return
	end
	isInitialized = true

	local function bind(player)
		player.CharacterAdded:Connect(function(character)
			onCharacterAdded(player, character)
		end)

		if player.Character then
			onCharacterAdded(player, player.Character)
		end
	end

	Players.PlayerAdded:Connect(bind)
	for _, player in ipairs(Players:GetPlayers()) do
		bind(player)
	end

	--[[
		Gear that adds health takes effect the moment it is put on or taken off.

		The bar keeps its FRACTION across the change rather than gaining or
		losing the difference. Adding the difference to current health would let
		a player heal 25 by taking an amulet off and putting it back on, as often
		as they liked; scaling means a full bar stays full and a half-empty one
		stays half-empty, whatever they wear.
	]]
	GearService.onChanged(function(player)
		local humanoid = getHumanoid(player)
		if not humanoid or humanoid.Health <= 0 then
			return
		end

		local newMax = CombatService.getMaxHealth(player)
		local oldMax = humanoid.MaxHealth
		if newMax == oldMax then
			return
		end

		local fraction = if oldMax > 0 then humanoid.Health / oldMax else 1
		humanoid.MaxHealth = newMax
		humanoid.Health = math.clamp(newMax * fraction, 1, newMax)
		pushStats(player)
	end)

	--[[
		Defense changes when gear moves, and gear moves through the inventory,
		which already has its single change listener spoken for by the
		persistence layer. Rather than contend for it, this sweeps once a second
		and pushes only when the number actually differs - a cost of one gear
		walk per player per second, and no coupling to the inventory at all.
	]]
	task.spawn(function()
		while true do
			task.wait(1)

			for _, player in ipairs(Players:GetPlayers()) do
				local defense = CombatService.getDefense(player)
				if sentDefense[player] ~= defense then
					pushStats(player, defense)
				end
			end
		end
	end)
end

return CombatService
