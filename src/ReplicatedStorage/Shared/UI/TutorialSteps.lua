--[[
	TutorialSteps

	What the tutorial says. The WORDS live here and nowhere else:
	Shared.UI.TutorialBar, TutorialChoice and TutorialCoach
	draw what they are handed, StarterPlayerScripts.TutorialClient decides
	which words are due, and ServerScriptService.TutorialService decides when a
	step is finished.

		TutorialSteps.Steps             the guide's steps, in order
		TutorialSteps.byId("tree")      one step, or nil
		TutorialSteps.Choices           the Tab menu's three cards
		TutorialSteps.Hints             the hint ladder, per step
		TutorialSteps.NextUp            the goals after the steps (quest trunk)
		TutorialSteps.Tips              just-in-time tips, once each

	A step is

		{
			id = "tree",                 -- the server's step name
			title = "CHOP A TREE",
			body = "Hold your axe [{axe}] and click a tree.",
			goals = { "Chop down a tree" },
			help = { "line", ... },      -- shown when the player asks for help
			action = "GO TO MY ISLAND",  -- optional button
			secondary = "LATER",         -- optional second button
		}

	Text in [square brackets] is drawn as a key. {braces} are filled in by
	TutorialClient from what the player is actually carrying: {axe}, {sword}
	and {pickaxe} are hotbar numbers, {key} is the chosen ability's key and
	{ability} its name, and {cast} is the chosen card's own `cast` line - a
	gust is not aimed the way a fireball is. Keep bodies to a line or two: the
	guide is read while playing. Name the action and its target; the key goes
	in brackets after it.

	Every line that names a key has a touch twin (touchBody, touchHelp,
	touch = ... on hints), because a phone has buttons where a computer has
	keys. Buttons are named the way TouchControls labels them.
]]

local TutorialSteps = {}

TutorialSteps.Speaker = "THE WORLDKEEPER"

TutorialSteps.Steps = {
	{
		id = "tree",
		item = "WoodAxe",
		title = "CHOP A TREE",
		body = "Welcome to Blockbound. Follow the lights to a tree, then click it with your axe [{axe}].",
		touchBody = "Welcome to Blockbound. Follow the lights to a tree, then tap it with your axe [{axe}].",
		goals = { "Chop down a tree" },
		help = {
			"Trees grow outside the village walls - the glowing path leads to the nearest one.",
			"Hold your axe [{axe}], face the trunk and click it until it falls.",
		},
		touchHelp = {
			"Trees grow outside the village walls - the glowing path leads to the nearest one.",
			"Tap your axe [{axe}] in the hotbar, then tap the trunk until it falls.",
		},
	},
	{
		id = "table",
		item = "CraftingTable",
		title = "CRAFT A TABLE",
		body = "Press [B] to craft. Turn your wood into planks, then build a crafting table.",
		touchBody = "Tap [Craft] to craft. Turn your wood into planks, then build a crafting table.",
		goals = { "Craft Wood Planks", "Craft a Crafting Table" },
		help = {
			"Press [B]. Pick Wood Planks and press CRAFT - one log makes four.",
			"Then pick Crafting Table and press CRAFT again.",
		},
		touchHelp = {
			"Tap [Craft]. Pick Wood Planks and tap CRAFT - one log makes four.",
			"Then pick Crafting Table and tap CRAFT again.",
		},
	},
	{
		id = "ability",
		cycle = { "Ember", "Tide", "Gale" },
		title = "CHOOSE YOUR ASPECT",
		body = "Something is coming. Press [Tab] to open your menu and claim an aspect - a set of powers that is yours to keep.",
		touchBody = "Something is coming. Tap [Menu] to open your menu and claim an aspect - a set of powers that is yours to keep.",
		goals = { "Claim an aspect" },
		help = {
			"Press [Tab]. Ember, Tide and Gale wait in the middle of the menu.",
			"Click one to look closer, then CLAIM it (or press 1, 2, 3 and Enter)."
		},
		touchHelp = {
			"Tap [Menu]. Ember, Tide and Gale wait in the middle of the menu.",
			"Tap one to look closer, then tap CLAIM."
		},
	},
	{
		id = "fight",
		item = "Gel",
		title = "DEFEAT THE SLIME",
		body = "{cast} Finish it with your sword [{sword}].",
		touchBody = "{cast} Finish it with your sword [{sword}] and the [ATTACK] button.",
		goals = { "Defeat the slime" },
		help = {
			"{cast}",
			"Hold your sword [{sword}] and click to swing when it's close. It can't hit hard.",
		},
		touchHelp = {
			"{cast}",
			"Tap your sword [{sword}], then [ATTACK] when it's close. It can't hit hard.",
		},
	},
	{
		id = "island",
		item = "Grass",
		title = "YOUR ISLAND AWAITS",
		body = "Well fought! Your island is yours to build on. Go now, or keep exploring - the island button, top right, takes you there any time.",
		goals = {},
		action = "GO TO MY ISLAND",
		secondary = "LATER",
	},
	{
		id = "done",
		item = "CraftingTable",
		title = "WELCOME HOME",
		body = "Place your crafting table and press [E] beside it for more recipes. [B] crafts by hand, [Tab] holds your aspect.",
		touchBody = "Place your crafting table and tap its prompt for more recipes. [Craft] crafts by hand, [Menu] holds your aspect.",
		goals = {},
	},
}

-- Said instead of a step's body while something is in the way of it.
TutorialSteps.Waits = {
	-- The table was made inside the crafting window, which has to close
	-- before the Tab menu can open.
	closeCrafting = "Nice work. Close the crafting window [B], then press [Tab] to claim an aspect.",
}

-- On the island step's button while the trip is starting, in place of its
-- label - the card keeps its words, so it does not jump under the cursor.
TutorialSteps.Travelling = "OPENING THE WAY..."

-- The card's small corner button, and the confirm it asks.
TutorialSteps.Skip = {
	label = "SKIP",
	title = "Skip the tutorial?",
	body = "You keep your tools and still get the 100 coin training reward. If you haven't claimed an aspect yet, the Tab menu will still offer one.",
	accept = "Skip",
}

-- The help button the hint ladder brings up, and its label once open.
TutorialSteps.HelpLabel = "SHOW ME HOW"

-- {cast} for a pick with no `cast` line of its own.
TutorialSteps.DefaultCast = "Press [{key}] to cast {ability} at it."

--[[
	THE HINT LADDER

	A player who is making progress sees only the card and the marker. One
	who stalls gets more, a rung at a time, counted in ACTIVE seconds on the
	step - the clock stops while the character is dead, while a menu that is
	not part of the step is open, and before the tutorial has started.

		1  a big, short coach line in the middle of the screen
		2  the SHOW ME HOW button on the card, which opens the step's help

	`coach` is the line; `coachOpen` replaces it while the crafting window is
	open (the table step is done inside it); `coachFar` while the tree is
	still a walk away; `touch` / `touchOpen` are the phone's. The rung's `at` is in active seconds since the step began, and a
	rung's coach line comes back every `repeatEvery` seconds while still stuck.
]]
TutorialSteps.Hints = {
	tree = {
		{ level = 1, at = 20, repeatEvery = 25,
			coach = "Click the tree with your axe [{axe}]",
			touch = "Tap the tree with your axe [{axe}]",
			coachFar = "Follow the glowing path to a tree" },
		{ level = 2, at = 40 },
	},
	table = {
		{ level = 1, at = 10, repeatEvery = 20,
			coach = "Press [B] to open crafting",
			coachOpen = "Pick Wood Planks, then press CRAFT",
			touch = "Tap [Craft] to open crafting",
			touchOpen = "Pick Wood Planks, then tap CRAFT" },
		{ level = 2, at = 30 },
	},
	ability = {
		{ level = 1, at = 8, repeatEvery = 15,
			coach = "Press [Tab] to claim an aspect",
			coachOpen = "Close crafting [B], then press [Tab]",
			touch = "Tap [Menu] to claim an aspect",
			touchOpen = "Close crafting, then tap [Menu]" },
		{ level = 2, at = 25 },
	},
	fight = {
		{ level = 1, at = 15, repeatEvery = 20,
			coach = "Cast {ability} [{key}] at the slime",
			touch = "Tap [{ability}] to cast at the slime" },
		{ level = 2, at = 35 },
	},
}

-- The coach line when a step is finished, a beat before the next card.
TutorialSteps.Praise = {
	tree = "+ WOOD!",
	table = "TABLE CRAFTED!",
	ability = "ASPECT CLAIMED!",
}

-- The training payoff, mid-screen. %d is the coins paid.
TutorialSteps.Celebrate = {
	title = "TRAINING COMPLETE",
	reward = "+%d COINS",
	line = "Spend coins at the village Shopkeeper and the Starfall Merchant.",
}

TutorialSteps.SkippedLine = "Tutorial skipped. Your NEXT UP goal is in the bar at the top."

--[[
	NEXT UP

	After the steps, one goal at a time from the quest trunk, in the objective bar: the
	loop the tutorial taught, done again with less help (no arrow, no trail)
	and a small twist. Each is a QuestBook id; it is finished when QuestService
	says that quest is done. `parts` tick from the bag (any of `items`,
	`count` of them together). `help` opens under the [?] button.

	When the last one is done the tracker retires, pointing at the quest book.
]]
TutorialSteps.NextUp = {
	{
		quest = "stone_age",
		title = "MAKE A STONE PICKAXE",
		parts = {
			{ text = "Mine 3 Stone", items = { "Stone", "Cobblestone" }, count = 3 },
			{ text = "Craft 2 Sticks", items = { "Stick" }, count = 2 },
			{ text = "Craft a Stone Pickaxe", items = { "StonePickaxe" }, count = 1 },
		},
		help = {
			"Mine grey stone with your pickaxe [{pickaxe}].",
			"Sticks are a hand recipe [B]: two planks make four.",
			"Place your crafting table, press [E] beside it, make Cobblestone from the stone, then the pickaxe.",
		},
		touchHelp = {
			"Mine grey stone with your pickaxe [{pickaxe}].",
			"Sticks are a hand recipe [Craft]: two planks make four.",
			"Place your crafting table, tap its prompt, make Cobblestone from the stone, then the pickaxe.",
		},
	},
	{
		quest = "heat",
		title = "BUILD A FURNACE",
		parts = {
			{ text = "Mine 8 Stone", items = { "Stone", "Cobblestone" }, count = 8 },
			{ text = "Craft a Furnace", items = { "Furnace" }, count = 1 },
		},
		help = {
			"A furnace is 8 Cobblestone at a crafting table.",
			"Place it like the table - you'll smelt ore in it.",
		},
	},
	{
		quest = "embers",
		title = "FIND COAL",
		parts = {
			{ text = "Mine Coal", items = { "Coal" }, count = 1 },
		},
		help = {
			"Coal is dark rock a few blocks underground - dig down or look in a cave wall.",
		},
	},
	{
		quest = "copper_vein",
		title = "FIND COPPER",
		parts = {
			{ text = "Mine Copper Ore", items = { "CopperOre" }, count = 1 },
		},
		help = {
			"Copper is orange rock deeper down than coal, at least 8 blocks under the surface.",
			"Caves are the quickest way to reach it.",
		},
	},
	{
		quest = "smelter",
		title = "SMELT COPPER",
		parts = {
			{ text = "Mine 2 Copper Ore", items = { "CopperOre", "CopperIngot" }, count = 2 },
			{ text = "Smelt a Copper Ingot", items = { "CopperIngot" }, count = 1 },
		},
		help = {
			"At your furnace, 2 Copper Ore and 1 Coal make an ingot.",
			"Three ingots make a copper pickaxe that digs faster.",
		},
	},
}

TutorialSteps.NextUpHeading = "NEXT UP"
TutorialSteps.NextUpRetired = "You know the way now. Your quest book [Tab] has the rest."
TutorialSteps.TouchNextUpRetired = "You know the way now. Your quest book [Menu] has the rest."

--[[
	TIPS

	Taught at the moment they matter, once per save (TutorialService keeps
	which were shown). Only after the steps are over, one at a time, never
	inside a menu, and never within `TipGap` seconds of another.

		village       back inside the village after the steps
		night         the first nightfall
		underground   the first time several blocks under the surface
		defeated      the first knock-out after the steps
]]
TutorialSteps.TipGap = 45
TutorialSteps.TipSeconds = 11

TutorialSteps.Tips = {
	village = {
		title = "THE VILLAGE",
		body = "Wish for new aspects at the Starfall Shrine, buy and sell with the Shopkeeper, and trade with friends at the market booths.",
	},
	night = {
		title = "NIGHT FALLS",
		body = "Other creatures come out after dark. Stay near the village, or head home if your gear is thin.",
	},
	underground = {
		title = "UNDERGROUND",
		body = "Ore shows in the rock: coal near the top, copper deeper. Mine it with your pickaxe [{pickaxe}].",
	},
	defeated = {
		title = "KNOCKED OUT",
		body = "Armour raises your Defense. Leather Armor is 6 Leather at a crafting table.",
	},
}

--[[
	The Tab menu's three aspect cards, in the order they are laid out.
	`aspect` is the AspectConfig key - its name, tier, line and abilities are
	read from there - and `ability` is the one the slime is fought with (the
	aspect's first, on [Z]). `color` / `light` are the element's, for the
	card's wash, sigil and motes. `cast` is how the fight step says to use it.
]]
TutorialSteps.Choices = {
	{
		aspect = "Ember",
		ability = "Fireball",
		cast = "Aim at it and press [{key}] to throw {ability}.",
		touchCast = "Face it and tap [{ability}] to throw it.",
		tags = "RANGED  ·  SPLASH",
		color = Color3.fromRGB(255, 122, 46),
		light = Color3.fromRGB(255, 214, 120),
	},
	{
		aspect = "Tide",
		ability = "WaterBlade",
		cast = "Face it and press [{key}] to slam {ability} down on it.",
		touchCast = "Face it and tap [{ability}] to slam it down.",
		tags = "CLOSE  ·  AREA",
		color = Color3.fromRGB(64, 152, 255),
		light = Color3.fromRGB(176, 222, 255),
	},
	{
		aspect = "Gale",
		ability = "WindBurst",
		cast = "Let it get close, then press [{key}] to blow it back with {ability}.",
		touchCast = "Let it get close, then tap [{ability}] to blow it back.",
		tags = "CLOSE  ·  KNOCKBACK",
		color = Color3.fromRGB(120, 220, 186),
		light = Color3.fromRGB(226, 255, 244),
	},
}

TutorialSteps.ChoiceTitle = "CHOOSE YOUR ASPECT"
TutorialSteps.ChoiceSubtitle = "A slime is on its way. Claim an aspect to face it with - its powers are yours to keep."
-- After a skip: the same cards, no slime.
TutorialSteps.OwedSubtitle = "You skipped ahead, but this is still yours: claim an aspect to keep."
TutorialSteps.ChosenTitle = "%s IS YOURS"
TutorialSteps.ChosenSubtitle = "Start with [%s]. The slime is waiting."
TutorialSteps.OwedChosenSubtitle = "Its powers are on your keys. Swap aspects any time from [Tab]."

TutorialSteps.Touch = {
	closeCrafting = "Nice work. Close the crafting window [Craft], then tap [Menu] to claim an aspect.",
	DefaultCast = "Face it and tap [{ability}] to cast it.",
	ChosenSubtitle = "Its powers are on the buttons, bottom right. The slime is waiting.",
}

local byId = {}
for index, step in ipairs(TutorialSteps.Steps) do
	assert(type(step.id) == "string" and step.id ~= "", "[TutorialSteps] step " .. index .. " has no id")
	assert(byId[step.id] == nil, "[TutorialSteps] two steps share the id " .. step.id)
	step.index = index
	byId[step.id] = step
end

-- The steps the pips count: everything before "done".
TutorialSteps.Count = #TutorialSteps.Steps - 1

function TutorialSteps.byId(id: string?)
	return id and byId[id]
end

return TutorialSteps
