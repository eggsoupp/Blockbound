--[[
	PotionConfig

	What each potion restores, and the sickness drinking it leaves.

	Health is out of CombatConfig.BaseMaxHealth (100) plus gear, mana out of
	AbilityConfig.MaxMana (100) plus gear. The tiers roughly double: a Lesser
	potion is a top-up for the first days, a Super one fills most late-game
	pools. Mana tiers sit a little lower than health because mana also refills
	by itself (AbilityConfig.ManaRegenPerSecond).

	Drinking a healing potion gives Potion Sickness and a mana potion Mana
	Sickness (Shared.Status.StatusEffects): no other potion of that KIND until
	it wears off. The two do not block each other.

	The drink itself (ServerScriptService.PotionService) takes `DrinkSeconds`;
	the potion works `EffectAt` seconds in, when the bottle is at the lips.
]]

local PotionConfig = {}

PotionConfig.DrinkSeconds = 0.9
PotionConfig.EffectAt = 0.5

PotionConfig.Kinds = {
	health = { sickness = "PotionSickness", seconds = 60 },
	mana = { sickness = "ManaSickness", seconds = 30 },
}

-- item -> what it restores. Every one of these has a model in Models/
-- (assets/voxel-potions) and an ItemDefinitions entry.
PotionConfig.Potions = {
	LesserHealingPotion = { kind = "health", amount = 40 },
	HealthPotion = { kind = "health", amount = 80 },
	GreaterHealingPotion = { kind = "health", amount = 140 },
	SuperHealingPotion = { kind = "health", amount = 220 },

	LesserManaPotion = { kind = "mana", amount = 30 },
	ManaPotion = { kind = "mana", amount = 60 },
	GreaterManaPotion = { kind = "mana", amount = 100 },
	SuperManaPotion = { kind = "mana", amount = 160 },
}

function PotionConfig.get(itemName: string?)
	return itemName and PotionConfig.Potions[itemName] or nil
end

-- The tooltip line: "Restores 80 health. Potion Sickness: 1 min."
function PotionConfig.describe(itemName: string): string?
	local potion = PotionConfig.Potions[itemName]
	if not potion then
		return nil
	end
	local kind = PotionConfig.Kinds[potion.kind]
	local wait = if kind.seconds >= 60 then string.format("%d min", kind.seconds // 60) else string.format("%d s", kind.seconds)
	local sickness = if potion.kind == "health" then "Potion Sickness" else "Mana Sickness"
	return string.format("Restores %d %s. %s: %s.", potion.amount, potion.kind, sickness, wait)
end

return PotionConfig
