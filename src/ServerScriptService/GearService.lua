--[[
	GearService

	What a player's worn gear adds up to. One walk of the gear slots, read by
	everything a piece of gear can affect.

		GearService.get(player) -> bonuses
		GearService.weaponMultiplier(player) -> 1 + weapon damage bonus
		GearService.abilityMultiplier(player) -> 1 + ability damage bonus
		GearService.onChanged(function(player, bonuses) ... end)

	  bonuses.defense         flat, added to CombatConfig.BaseDefense
	  bonuses.maxHealth       flat, added to CombatConfig.BaseMaxHealth
	  bonuses.maxMana         flat, added to AbilityConfig.MaxMana
	  bonuses.abilityDamage   fraction: 0.15 is +15% ability damage
	  bonuses.weaponDamage    fraction: 0.15 is +15% weapon damage
	  bonuses.dash            dash charges, mirrored to the player's
	                          DashCharges attribute for WeaponClient
	  bonuses.flight          seconds of flight; above 0 lets the player fly.
	                          Mirrored to CanFly and FlightTime for FlightClient
	  bonuses.infiniteFlight  above 0: flight with no wings and no limit (Dev
	                          Flight), mirrored to InfiniteFlight; also sets CanFly
	  ...and the accessory stats (Shared.Accessories.AccessoryCatalog lists
	  them), capped by GearService.Caps. `dayBuffs` / `nightBuffs` count only
	  by day / by night. Movement, light and pickup reach are mirrored to
	  player attributes (GearSpeed, GearJump, ExtraJumps, SlowFall, GearLight,
	  PickupScale); the rest is read by Accessories.AccessoryService.

	WHERE THE NUMBERS COME FROM

	The `buffs` table on whatever sits in a gear slot - the accessory and armour
	slots InventoryConstants defines - using the same shape armour already used
	for defense. A new accessory is an ItemDefinitions entry, never a code change
	here. Items in ordinary slots count for nothing: a ring in your bag is not a
	ring on your finger.

	EVERY WORN SLOT COUNTS

	Each gear slot adds its own item's buffs, so two of the same accessory give
	twice the bonus - the same as two different accessories would. Accessories
	never merge (maxStack 1), so a slot is always exactly one item.

	WHO HEARS ABOUT CHANGES

	Gear moves through the inventory, whose single change listener belongs to
	the save system. So, like CombatService's defense push, this sweeps a few
	times a second and reports only players whose totals actually changed -
	which is what CombatService (max health) and ManaService (max mana) listen
	for. Damage bonuses need no listener: they are read at the moment of each hit.
]]

local Players = game:GetService("Players")
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local ItemDefinitions = require(ReplicatedStorage:WaitForChild("ItemDefinitions"))
local InventoryConstants = require(ReplicatedStorage:WaitForChild("InventoryConstants"))

local InventoryService = require(ServerScriptService:WaitForChild("InventoryService"))

local GearService = {}

-- The buffs this module adds up, and so the fields every bonuses table has.
local STATS = {
	"defense", "maxHealth", "maxMana", "abilityDamage", "weaponDamage", "dash", "flight", "infiniteFlight",
	-- Accessories (Shared.Accessories.AccessoryCatalog explains each one).
	"summonDamage", "critChance", "attackSpeed", "lifesteal", "thorns", "dodge",
	"moveSpeed", "jumpBoost", "extraJumps", "slowFall", "healthRegen", "manaRegen",
	"luck", "miningSpeed", "pickupRange", "light",
}

-- The most a stack of accessories may add up to. Past these a stat stops
-- being a bonus and starts breaking something (movement, the hit roll).
local CAPS = {
	moveSpeed = 0.6, jumpBoost = 0.8, extraJumps = 3, dodge = 0.4, critChance = 0.6,
	attackSpeed = 0.5, lifesteal = 0.15, luck = 1, light = 60, thorns = 1.5,
}
GearService.Caps = CAPS

-- Read-only, for ServerScriptService.ContentAudit: which buffs gear actually does
-- something with, so a buff nothing reads can be reported.
GearService.Stats = STATS

local SWEEP_INTERVAL = 0.5

local listeners = {}
local sweeping = false

-- player -> the bonuses last reported, to tell a change from a repeat.
local lastReported = setmetatable({}, { __mode = "k" })

local function emptyBonuses()
	local bonuses = {}
	for _, stat in ipairs(STATS) do
		bonuses[stat] = 0
	end
	return bonuses
end

local function addBuffs(bonuses, buffs)
	if type(buffs) ~= "table" then
		return
	end
	for _, stat in ipairs(STATS) do
		local value = tonumber(buffs[stat])
		if value then
			bonuses[stat] += value
		end
	end
end

function GearService.get(player)
	local bonuses = emptyBonuses()

	local inventory = InventoryService.GetInventory(player)
	if not inventory then
		return bonuses
	end

	local slots = inventory:GetAll()
	-- A charm's `dayBuffs` count from 06:00 to 18:00, its `nightBuffs` the rest.
	local clock = Lighting.ClockTime
	local timed = if clock >= 6 and clock < 18 then "dayBuffs" else "nightBuffs"

	for index = 1, #slots do
		if InventoryConstants.getSlotRestriction(index) ~= nil then
			local slot = slots[index]
			local name = slot and slot.name
			local definition = name and ItemDefinitions[name]
			if definition then
				addBuffs(bonuses, definition.buffs)
				addBuffs(bonuses, definition[timed])
			end
		end
	end

	for stat, cap in pairs(CAPS) do
		bonuses[stat] = math.min(bonuses[stat], cap)
	end

	return bonuses
end

-- The item worn in the accessory column with this `gearGroup` (only one may
-- be: InventoryConstants.gearGroupClash), or nil. WingService asks for "Wings".
function GearService.wornInGroup(player, group)
	local inventory = InventoryService.GetInventory(player)
	if not inventory then
		return nil
	end
	local range = InventoryConstants.AccessoryRange
	for index = range.first, range.last do
		local name = inventory:GetSlot(index)
		local definition = name and ItemDefinitions[name]
		if definition and definition.gearGroup == group then
			return name
		end
	end
	return nil
end

function GearService.weaponMultiplier(player)
	return math.max(0, 1 + GearService.get(player).weaponDamage)
end

function GearService.abilityMultiplier(player)
	return math.max(0, 1 + GearService.get(player).abilityDamage)
end

local function sameBonuses(a, b)
	if not a or not b then
		return false
	end
	for _, stat in ipairs(STATS) do
		if a[stat] ~= b[stat] then
			return false
		end
	end
	return true
end

local function sweep()
	for _, player in ipairs(Players:GetPlayers()) do
		local bonuses = GearService.get(player)
		if not sameBonuses(bonuses, lastReported[player]) then
			lastReported[player] = bonuses
			player:SetAttribute("DashCharges", bonuses.dash)
			player:SetAttribute("CanFly", bonuses.flight > 0 or bonuses.infiniteFlight > 0)
			player:SetAttribute("InfiniteFlight", bonuses.infiniteFlight > 0)
			player:SetAttribute("FlightTime", bonuses.flight)
			-- Movement and light are the client's to draw (spring-crouch-walk,
			-- AccessoryMovement, AccessoryFX); pickup reach is GroundDrops'.
			player:SetAttribute("GearSpeed", 1 + bonuses.moveSpeed)
			player:SetAttribute("GearJump", 1 + bonuses.jumpBoost)
			player:SetAttribute("ExtraJumps", bonuses.extraJumps)
			player:SetAttribute("SlowFall", bonuses.slowFall > 0)
			player:SetAttribute("GearLight", bonuses.light)
			player:SetAttribute("PickupScale", 1 + bonuses.pickupRange)
			for _, listener in ipairs(listeners) do
				task.spawn(listener, player, bonuses)
			end
		end
	end
end

--[[
	Calls `listener(player, bonuses)` whenever a player's totals change,
	including the first time they are seen. Started by the first subscriber, so
	a place that needs none pays nothing.
]]
function GearService.onChanged(listener)
	table.insert(listeners, listener)

	if sweeping then
		return
	end
	sweeping = true

	task.spawn(function()
		while true do
			task.wait(SWEEP_INTERVAL)
			local ok, err = pcall(sweep)
			if not ok then
				warn("[GearService] sweep failed:", err)
			end
		end
	end)
end

Players.PlayerRemoving:Connect(function(player)
	lastReported[player] = nil
end)

return GearService
