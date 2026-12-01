--[[
	AccessoryText

	The effects part of an accessory's or armour piece's tooltip, written from
	its data so it can never disagree with what the item does: a line per stat
	and per effect, and nothing else (no flavour, no drop chances). The name,
	type, description and rarity around it are Shared.UI.ItemPreview's.

	  AccessoryText.describe(itemId, definition) -> rich text
]]

local AccessoryText = {}

local STAT_COLOR = "#8fe388"
local EFFECT_COLOR = "#ffd76a"

local function pct(value)
	return math.floor(value * 100 + 0.5)
end

local function num(value)
	return if value == math.floor(value) then tostring(value) else string.format("%.1f", value)
end

-- Stat -> line, in the order they are listed.
local STATS = {
	{ "defense", function(v) return "+" .. num(v) .. " defense" end },
	{ "maxHealth", function(v) return "+" .. num(v) .. " max health" end },
	{ "maxMana", function(v) return "+" .. num(v) .. " max mana" end },
	{ "weaponDamage", function(v) return "+" .. pct(v) .. "% weapon damage" end },
	{ "abilityDamage", function(v) return "+" .. pct(v) .. "% ability damage" end },
	{ "summonDamage", function(v) return "+" .. pct(v) .. "% damage from orbiters, auras, spirits, bees and stars" end },
	{ "critChance", function(v) return "+" .. pct(v) .. "% critical hit chance" end },
	{ "attackSpeed", function(v) return "+" .. pct(v) .. "% attack speed" end },
	{ "lifesteal", function(v) return pct(v) .. "% of weapon damage heals you" end },
	{ "thorns", function(v) return "Attackers nearby take " .. pct(v) .. "% of the damage you take" end },
	{ "dodge", function(v) return pct(v) .. "% chance to dodge a hit" end },
	{ "moveSpeed", function(v) return "+" .. pct(v) .. "% move speed" end },
	{ "jumpBoost", function(v) return "+" .. pct(v) .. "% jump" end },
	{ "extraJumps", function(v) return "+" .. num(v) .. " jump in mid-air" end },
	{ "slowFall", function() return "Hold jump while falling to glide" end },
	{ "dash", function(v) return "+" .. num(v) .. " dash charge (R)" end },
	{ "flight", function(v) return num(v) .. " seconds of flight" end },
	{ "healthRegen", function(v) return "+" .. num(v) .. " health per second" end },
	{ "manaRegen", function(v) return "+" .. num(v) .. " mana per second" end },
	{ "luck", function(v) return pct(v) .. "% chance enemies drop their loot twice" end },
	{ "miningSpeed", function(v) return "+" .. pct(v) .. "% mining speed" end },
	{ "pickupRange", function(v) return "+" .. pct(v) .. "% pickup range" end },
	{ "light", function() return "Lights up the dark around you" end },
}

local AFFLICT = {
	poison = "poison",
	burn = "set on fire",
	cursed = "set alight with cursed flame",
	bleed = "make bleed",
}

local EFFECTS = {
	afflict = function(e)
		return string.format("%d%% chance on hit to %s (%d%% of the hit per second, %ds)",
			pct(e.chance), AFFLICT[e.style] or e.style, pct(e.power), e.seconds)
	end,
	freeze = function(e)
		return string.format("%d%% chance on hit to freeze the enemy for %ss", pct(e.chance), num(e.seconds))
	end,
	chain = function(e)
		return string.format("%d%% chance on hit: %s strike %d more enemies",
			pct(e.chance), if e.style == "prism" then "crystal bolts" else "lightning bolts", e.targets)
	end,
	explode = function(e)
		return string.format("%d%% chance on hit to explode around the enemy", pct(e.chance))
	end,
	knock = function()
		return "Hits knock enemies back"
	end,
	nova = function(e)
		return string.format("When hit: %d%% chance to freeze every enemy around you", pct(e.chance))
	end,
	spikes = function(e)
		return string.format("When hit: %d%% chance of spikes around you (%d damage)", pct(e.chance), e.damage)
	end,
	bees = function(e)
		return string.format("When hit: %d%% chance to release %d bees (%d damage each)", pct(e.chance), e.count, e.damage)
	end,
	starfall = function(e)
		return string.format("When hit: %d%% chance stars fall on %d enemies (%d damage each)", pct(e.chance), e.count, e.damage)
	end,
	mend = function(e)
		return string.format("When hit: %d%% chance to heal %d", pct(e.chance), e.heal)
	end,
	soulMana = function(e)
		return string.format("Kills restore %d mana", e.amount)
	end,
	burst = function(e)
		return string.format("%d%% chance slain enemies burst for %d damage%s",
			pct(e.chance), e.damage, if e.freeze then ", freezing those nearby" else "")
	end,
	orbit = function(e)
		local what = if e.style:sub(1, 5) == "Blade" then "blades" else "orbs"
		return string.format("%d %s circle you (%d damage)", e.count, what, e.damage)
	end,
	aura = function(e)
		local what = if e.style == "spore" then "Spores choke" elseif e.style == "cursed" then "Cursed flame burns" else "Embers burn"
		return string.format("%s enemies within %d studs (%d per second)", what, e.radius, e.damage)
	end,
	spirit = function(e)
		if e.style == "dragon" then
			return string.format("A spirit dragon breathes fire on enemies (%d damage)", e.damage)
		end
		return string.format("A spirit fights beside you (%d damage)", e.damage)
	end,
	pulse = function(e)
		return string.format("Heals you and players near you %d every %ds", e.heal, e.every)
	end,
	cheatDeath = function(e)
		return string.format("Survive a killing blow, once every %d seconds", e.cooldown)
	end,
	ward = function(e)
		return string.format("Blocks one hit completely, recharging in %ds", e.cooldown)
	end,
}

local function statLines(out, buffs, prefix)
	if type(buffs) ~= "table" then
		return
	end
	for _, row in ipairs(STATS) do
		local value = buffs[row[1]]
		if type(value) == "number" and value ~= 0 then
			table.insert(out, string.format('<font color="%s">%s%s</font>', STAT_COLOR, prefix, row[2](value)))
		end
	end
end

-- Only what the accessory does: no flavour, no word on where it comes from.
function AccessoryText.describe(_itemId: string, definition): string
	local out = {}
	statLines(out, definition.buffs, "")
	statLines(out, definition.dayBuffs, "By day: ")
	statLines(out, definition.nightBuffs, "By night: ")
	for _, effect in ipairs(definition.effects or {}) do
		local write = EFFECTS[effect.kind]
		if write then
			table.insert(out, string.format('<font color="%s">%s</font>', EFFECT_COLOR, write(effect)))
		end
	end
	if definition.gearGroup == "Wings" then
		table.insert(out, "Only one pair of wings can be worn")
	end
	return table.concat(out, "\n")
end

return AccessoryText
