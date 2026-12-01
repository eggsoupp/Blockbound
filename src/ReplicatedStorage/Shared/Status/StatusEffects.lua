--[[
	StatusEffects

	Every timed effect a player can carry, as data. The server applies them
	(ServerScriptService.StatusService) and the client draws them in the row
	of little squares at the bottom middle of the screen
	(StarterPlayerScripts.StatusBar), with this name and text on hover.

	  id        the key StatusService and the attributes use
	  name      what the hover says
	  text      one line on what it means for the player
	  sprite    an icon on the item atlas (Shared.UI.ItemSprites)
	  debuff    true: drawn with the red frame; false: a buff (green)
	  persists  kept through death (the potion sicknesses: dying must not be a
	            way round them); anything else ends with the character

	Afflictions from enemy hits come in by STYLE (the `dot` tables in
	ServerScriptService.Creatures: "poison", "bleed"...). `ByStyle` maps a
	style to its effect, so a new creature with an existing style needs
	nothing here.

	REPLICATION

	An active effect is one Player attribute, `Status_<id>`, holding the
	workspace:GetServerTimeNow() it ends at. The client counts down from that,
	so there is one message when an effect starts or is extended and none
	while it runs.
]]

local StatusEffects = {}

StatusEffects.AttributePrefix = "Status_"

StatusEffects.Effects = {
	PotionSickness = {
		name = "Potion Sickness",
		text = "You can't drink another healing potion until this wears off.",
		sprite = "status_potion_sickness",
		debuff = true,
		persists = true,
	},
	ManaSickness = {
		name = "Mana Sickness",
		text = "You can't drink another mana potion until this wears off.",
		sprite = "status_mana_sickness",
		debuff = true,
		persists = true,
	},
	Poisoned = {
		name = "Poisoned",
		text = "Venom in the blood: you take damage every moment it lasts.",
		sprite = "status_poisoned",
		debuff = true,
	},
	Bleeding = {
		name = "Bleeding",
		text = "An open wound: you lose health until it closes.",
		sprite = "status_bleeding",
		debuff = true,
	},
	Bile = {
		name = "Bile-soaked",
		text = "Caustic bile eats at you: damage over time.",
		sprite = "status_bile",
		debuff = true,
	},
	Cursed = {
		name = "Cursed",
		text = "Dark magic gnaws at your life: damage over time.",
		sprite = "status_cursed",
		debuff = true,
	},
	Burning = {
		name = "Burning",
		text = "You're on fire: damage over time until the flames die down.",
		sprite = "status_burning",
		debuff = true,
	},
	Chilled = {
		name = "Chilled",
		text = "Frostbite: the cold hurts you over time.",
		sprite = "status_chilled",
		debuff = true,
	},
	Envenomed = {
		name = "Envenomed",
		text = "Crystal venom: damage over time.",
		sprite = "status_envenomed",
		debuff = true,
	},
	Slowed = {
		name = "Slowed",
		text = "You move slower than usual.",
		sprite = "status_slowed",
		debuff = true,
	},
}

-- A creature `dot` style -> the effect it shows as.
StatusEffects.ByStyle = {
	poison = "Poisoned",
	bleed = "Bleeding",
	bile = "Bile",
	curse = "Cursed",
	burn = "Burning",
	chill = "Chilled",
	venom = "Envenomed",
}

-- The order the bar shows them in: the potion sicknesses first, as they are
-- the ones a player checks on purpose.
StatusEffects.Order = {
	"PotionSickness", "ManaSickness", "Poisoned", "Bleeding", "Bile", "Cursed",
	"Burning", "Chilled", "Envenomed", "Slowed",
}

function StatusEffects.attribute(id: string): string
	return StatusEffects.AttributePrefix .. id
end

return StatusEffects
