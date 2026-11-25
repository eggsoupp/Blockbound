--[[
	Temperaments

	How each ordinary creature BEHAVES, as data: how it gets about, how it
	notices you, how it fights for position and what it does with its time
	when nobody is around. What it can DO (its moves) stays in its trait;
	this is the mind that decides where it stands while it does it.
	CreatureBrain reads it, GroundNav reads the body numbers.

	  gait        "walk" (GroundNav), "hop" (the slime state machine), "fly",
	              "still" (never moves on its own). Derived when left out:
	              Fly -> fly, Hop with a trait -> walk, Hop without -> hop.

	  style       how it fights for position once it has a target:
	    brute       straight in and stays in. Big, slow, relentless.
	    duelist     closes, then circles you at blade's reach, stepping back
	                a little after each exchange.
	    skirmisher  darts in, strikes, breaks off to a ring outside your
	                reach, circles, and comes again.
	    stalker     comes round to your back before closing.
	    swarm       a pack that ignores turns: everyone piles in, weaving.
	    kiter       ranged: keeps a band of distance (its trait's numbers
	                when it calls CreatureKit.keepBand), strafing.

	  wander        studs from home it roams when idle (0 stays put)
	  wanderSpeed   share of its speed when roaming
	  pause         {min, max} seconds it idles between strolls
	  notice        seconds of the "!" beat between seeing you and coming
	  sight         needs a clear line to notice you (false: senses through
	                anything within aggro range)
	  hear          studs within which it notices you without seeing you
	  memory        seconds it keeps hunting after losing sight of you
	  climb         blocks it can jump up
	  drop          blocks it will step down off a ledge when calm
	  turn          radians a second it can turn
	  backoff       studs it breaks off to after landing a blow
	  recover       {min, max} seconds it stays broken off
	  strafe        share of its speed while circling
	  flee          { below = share of health, seconds } runs once it is hurt
	  shy           studs an unprovoked animal keeps from players
	  herd          roams toward others of its kind
	  curious       now and then trots over to look at a nearby player
	  alert         CreatureFX kind played over the "!" beat ("roar", "snort")
	  graze         pose played while it idles (only if its rig has it)
]]

local Temperaments = {}

Temperaments.Defaults = {
	style = "brute",
	wander = 16,
	wanderSpeed = 0.42,
	pause = { 2.5, 6.5 },
	notice = 0.45,
	sight = true,
	hear = 10,
	memory = 6,
	climb = 2,
	drop = 3,
	backoff = 0,
	recover = { 0.8, 1.6 },
	strafe = 0.5,
}

-- Per style, filled in under the creature's own numbers.
Temperaments.Styles = {
	brute = { strafe = 0.25 },
	duelist = { backoff = 2.5, recover = { 0.5, 1.1 }, strafe = 0.5 },
	skirmisher = { backoff = 7, recover = { 0.9, 1.8 }, strafe = 0.8 },
	stalker = { backoff = 3, recover = { 0.8, 1.5 }, strafe = 0.55 },
	swarm = { strafe = 0.7 },
	kiter = { strafe = 0.55 },
}

Temperaments.Creatures = {
	-- Slimes: they bounce about their patch and pile in.
	GreenSlime = { gait = "hop", style = "swarm", wander = 14, pause = { 1.5, 4 }, notice = 0.3 },
	BlueSlime = { gait = "hop", style = "swarm", wander = 14, pause = { 1.5, 4 }, notice = 0.3 },
	RainbowSlime = { gait = "hop", style = "brute", wander = 18, pause = { 1.5, 3.5 }, notice = 0.4 },
	Lasereye = { gait = "hop", style = "kiter", wander = 12, notice = 0.6 },

	-- Flyers. The ghost drifts and lunges, the eye swoops through you.
	Ghost = { gait = "fly", style = "drift", wander = 18, sight = false, hear = 30 },
	DemonEye = { gait = "fly", style = "swoop", wander = 22, sight = false, hear = 30 },
	Blightling = { gait = "fly", style = "swoop", wander = 18, sight = false, hear = 30 },
	ServantEye = { gait = "fly", style = "swoop", wander = 0, sight = false },
	GreenWasp = { gait = "fly", style = "direct", wander = 20, sight = false, hear = 25 },
	Shrike = { gait = "fly", style = "direct", wander = 24, sight = false, hear = 25 },

	-- Plains and forest.
	Gorilla = { style = "brute", climb = 3, notice = 0.7, alert = "roar", wander = 18 },
	EvilRat = { style = "swarm", climb = 2, hear = 12, notice = 0.25, turn = 12, wander = 12 },
	GreenSpider = { style = "stalker", climb = 4, drop = 6, hear = 14, notice = 0.3, turn = 12 },
	FootedPiranha = { style = "swarm", climb = 2, notice = 0.2, turn = 12, wander = 10 },
	-- The raptors take turns by their own rule (one darts at a time, the
	-- rest circle hissing), so no tokens of ours on top.
	GreenRaptor = { style = "swarm", climb = 3, drop = 4, hear = 16, notice = 0.35, turn = 10 },
	Cobra = { style = "stalker", climb = 1, hear = 8, notice = 0.6, wander = 8, pause = { 4, 9 } },
	Snowman = { style = "brute", climb = 1, wander = 10, notice = 0.5 },

	-- Fighters with blades and claws.
	LizardWarrior = { style = "duelist", climb = 3, notice = 0.4 },
	PitDevil = { style = "duelist", climb = 2, notice = 0.4 },
	PinkyDemon = { style = "brute", climb = 2, alert = "roar" },
	SpottedDemon = { style = "stalker", climb = 3, hear = 6, memory = 9, notice = 0.2 },
	MantisReaver = { style = "duelist", climb = 3, notice = 0.35, strafe = 0.7, backoff = 4 },
	Gloomrider = { style = "skirmisher", climb = 2, notice = 0.5, backoff = 10, strafe = 0.9 },
	Shardstinger = { style = "skirmisher", climb = 3, notice = 0.35, backoff = 7 },
	Gorehound = { style = "skirmisher", climb = 3, drop = 4, hear = 16, notice = 0.3, alert = "roar", backoff = 5, strafe = 0.8 },
	StarhornUnicorn = { style = "skirmisher", climb = 2, notice = 0.4, backoff = 10, strafe = 0.9 },

	-- Heavies: in, and they stay in.
	Pentasaurus = { style = "brute", climb = 1, notice = 0.6, alert = "snort", turn = 4 },
	AxeGolem = { style = "brute", climb = 1, drop = 2, notice = 0.8, turn = 3.5, hear = 7 },
	LavaGolem = { style = "brute", climb = 1, drop = 2, notice = 0.9, turn = 3, hear = 7, wander = 10 },
	BrassSentinel = { style = "brute", climb = 1, drop = 2, notice = 0.8, turn = 3, hear = 8 },
	Sporeking = { style = "brute", climb = 1, notice = 0.9, turn = 3, wander = 10 },
	RimewyrmDrake = { style = "brute", climb = 2, notice = 0.6, alert = "roar", turn = 4 },
	AbyssalKraken = { style = "brute", climb = 2, notice = 0.6, turn = 4 },
	HandlessNorg = { style = "brute", climb = 2, notice = 0.6, turn = 5 },
	WormyHorror = { style = "stalker", climb = 1, hear = 7, notice = 0.6, turn = 5, wander = 8 },
	CrabMonster = { style = "brute", climb = 1, notice = 0.5, wander = 10 },
	CrimsonThrall = { style = "brute", climb = 2, notice = 0.5, turn = 4 },
	Heartbeast = { style = "brute", climb = 1, drop = 2, notice = 0.8, turn = 3, hear = 8, alert = "roar" },
	RimebackYeti = { style = "brute", climb = 3, notice = 0.6, alert = "roar", turn = 4 },
	RockjawMole = { style = "brute", climb = 2, notice = 0.6, sight = false, hear = 12, wander = 10 },
	VoltailEel = { style = "stalker", climb = 1, notice = 0.5, hear = 10 },
	BlizzardWraith = { style = "kiter", climb = 4, drop = 6, notice = 0.4, hear = 14 },
	BileToad = { style = "kiter", climb = 2, notice = 0.5 },
	BlightCultist = { style = "kiter", climb = 2, notice = 0.5 },
	-- Second batch of voxel creatures (2026-11-20).
	Shroomling = { style = "swarm", climb = 2, notice = 0.5 },
	MagmaSalamander = { style = "brute", climb = 2, notice = 0.6, turn = 4 },
	EmberImp = { style = "kiter", climb = 3, notice = 0.3 },
	GeodeGolem = { style = "brute", climb = 1, drop = 2, notice = 0.8, turn = 3, hear = 8 },
	PrismBeetle = { style = "skirmisher", climb = 2, notice = 0.4, backoff = 6 },
	AstralStalker = { style = "stalker", climb = 3, notice = 0.3, hear = 8, memory = 9 },
	Starseer = { style = "kiter", climb = 4, drop = 6, notice = 0.5, sight = false, hear = 14 },
	VineLurker = { style = "brute", climb = 1, notice = 0.4, wander = 2 },
	MossTortoise = { style = "brute", climb = 1, drop = 2, notice = 0.9, turn = 2.5, wander = 8 },
	GlacierCrab = { style = "duelist", climb = 2, notice = 0.4 },
	LanternAngler = { style = "stalker", climb = 2, notice = 0.5, hear = 10 },
	Scarecrow = { style = "brute", climb = 2, notice = 0.6 },
	Goblin = { style = "skirmisher", climb = 3, drop = 5, notice = 0.35, hear = 16, backoff = 3, strafe = 0.6 },
	GoblinBomber = { style = "kiter", climb = 3, drop = 5, notice = 0.4, hear = 16 },
	GoblinOgre = { style = "brute", climb = 2, notice = 0.8, alert = "roar", turn = 3 },
	Mudmask = { style = "skirmisher", climb = 3, drop = 5, notice = 0.4, hear = 14, backoff = 3 },
	MudmaskBrute = { style = "brute", climb = 2, notice = 0.7, alert = "roar", turn = 3 },
	Zombie = { style = "brute", climb = 1, notice = 0.9, hear = 10, turn = 3 },
	FrozenZombie = { style = "brute", climb = 1, notice = 0.9, hear = 10, turn = 3 },
	Husk = { style = "brute", climb = 1, notice = 0.8, hear = 10, turn = 3 },
	SkeletonArcher = { style = "kiter", climb = 2, notice = 0.5 },
	SkeletonWarrior = { style = "duelist", climb = 2, notice = 0.5, strafe = 0.5, backoff = 3 },
	ThornbackBoar = { style = "skirmisher", climb = 2, notice = 0.3, backoff = 8, herd = true },
	DuneMummy = { style = "brute", climb = 2, notice = 0.7, turn = 3.5 },
	ScarabBeetle = { style = "swarm", climb = 2, notice = 0.4 },
	SandWyrm = { style = "brute", climb = 1, notice = 0.5, sight = false, hear = 14 },
	FrostfangWolf = { style = "skirmisher", climb = 3, drop = 4, hear = 18, notice = 0.3, backoff = 5, strafe = 0.85 },
	WoollyTusker = { style = "brute", climb = 1, notice = 0.6, herd = true, turn = 3 },
	LumenOwl = { style = "kiter", climb = 4, drop = 6, notice = 0.4, hear = 16 },
	RotCentipede = { style = "stalker", climb = 1, notice = 0.5, hear = 8 },
	-- Third batch (2026-11-20): six rare giants and fourteen small ones.
	AncientTreant = { style = "brute", climb = 1, drop = 2, notice = 0.9, turn = 2.5, hear = 8, wander = 10 },
	SandSphinx = { style = "brute", climb = 2, notice = 0.6, alert = "roar", turn = 3.5 },
	FrostTitan = { style = "brute", climb = 1, drop = 2, notice = 0.8, turn = 2.5, hear = 8, alert = "roar" },
	Seraph = { style = "duelist", climb = 4, drop = 6, notice = 0.5, hear = 14 },
	MireHydra = { style = "brute", climb = 1, notice = 0.6, turn = 3, hear = 10 },
	CaveTroll = { style = "brute", climb = 1, drop = 2, notice = 0.8, turn = 3, hear = 9, alert = "roar" },
	BogFrog = { style = "skirmisher", climb = 2, notice = 0.4, backoff = 4 },
	Mosquito = { style = "skirmisher", climb = 4, drop = 6, notice = 0.3, hear = 12, backoff = 4 },
	SandScorpion = { style = "duelist", climb = 2, notice = 0.4 },
	Pixie = { style = "kiter", climb = 4, drop = 6, notice = 0.3 },
	RotGrub = { style = "swarm", climb = 1, notice = 0.6, sight = false, hear = 8 },
	BloodTick = { style = "swarm", climb = 2, notice = 0.4, hear = 10 },
	PillBug = { style = "skirmisher", climb = 1, notice = 0.5, backoff = 5 },
	GlowMoth = { style = "skirmisher", climb = 4, drop = 6, notice = 0.4, backoff = 4 },
	EmberBeetle = { style = "duelist", climb = 2, notice = 0.4 },
	CrystalMite = { style = "swarm", climb = 2, notice = 0.3 },
	StarSprite = { style = "kiter", climb = 4, drop = 6, notice = 0.4 },
	ZombieRat = { style = "swarm", climb = 1, hear = 7, notice = 0.9, memory = 10, wanderSpeed = 0.3, turn = 5 },
	BatMutant = { style = "skirmisher", climb = 3, drop = 6, hear = 16, notice = 0.3 },
	VampireDuck = { style = "skirmisher", climb = 1, notice = 0.4, backoff = 5 },
	Longleg = { style = "stalker", climb = 3, drop = 5, notice = 0.2, memory = 10, wanderSpeed = 0.3 },

	-- Casters keep their distance (their traits give the band).
	AshenLich = { style = "kiter", climb = 2, notice = 0.6, sight = true, hear = 14 },
	TempestDjinn = { style = "kiter", climb = 3, notice = 0.5 },
	MoonmothMatriarch = { style = "kiter", climb = 3, notice = 0.5 },

	-- Turrets.
	Cannon = { gait = "still", wander = 0, notice = 0.5 },

	-- Animals: passive until hurt (EnemyConfig `passive`), alive while not.
	Rooster = {
		style = "skirmisher", climb = 2, wander = 12, wanderSpeed = 0.5, pause = { 1, 3.5 },
		shy = 7, notice = 0, flee = { below = 0.4, seconds = 3 }, backoff = 4,
	},
	Beagle = {
		style = "skirmisher", climb = 2, wander = 18, wanderSpeed = 0.5, pause = { 2, 5 },
		herd = true, curious = true, notice = 0, backoff = 5, turn = 10,
	},
	BeisaOryx = {
		style = "skirmisher", climb = 2, wander = 20, wanderSpeed = 0.4, pause = { 3, 7 },
		herd = true, shy = 11, notice = 0, flee = { below = 0.5, seconds = 3.5 }, backoff = 6,
	},
	Auroch = {
		style = "brute", climb = 1, wander = 16, wanderSpeed = 0.32, pause = { 4, 9 },
		herd = true, notice = 0, turn = 4,
	},
	Bronto = {
		style = "brute", climb = 1, drop = 2, wander = 20, wanderSpeed = 0.35, pause = { 5, 10 },
		herd = true, notice = 0, turn = 2.5,
	},
	MeadowHare = {
		style = "skirmisher", climb = 2, wander = 14, wanderSpeed = 0.5, pause = { 1, 4 },
		shy = 10, notice = 0, flee = { below = 0.6, seconds = 4 }, backoff = 5, turn = 10,
	},
	Bumblebee = {
		style = "skirmisher", climb = 4, drop = 6, wander = 14, wanderSpeed = 0.4, pause = { 2, 5 },
		notice = 0, backoff = 4,
	},
	Penguin = {
		style = "brute", climb = 1, wander = 12, wanderSpeed = 0.35, pause = { 2, 6 },
		herd = true, curious = true, notice = 0, turn = 4,
	},
}

local resolved = {}

local function derivedGait(def): string
	if def.movement == "Fly" then
		return "fly"
	end
	if def.trait then
		return "walk"
	end
	return "hop"
end

--[[
	The full temperament of a definition: Defaults, then its style's numbers,
	then its own. Cached per name; the result is shared, so never write to it.
]]
function Temperaments.of(name: string, def): { [string]: any }
	local cached = resolved[name]
	if cached then
		return cached
	end

	local own = Temperaments.Creatures[name] or {}
	local style = own.style or (if def.movement == "Fly" then "direct" else Temperaments.Defaults.style)
	local mind = {}
	for key, value in pairs(Temperaments.Defaults) do
		mind[key] = value
	end
	for key, value in pairs(Temperaments.Styles[style] or {}) do
		mind[key] = value
	end
	for key, value in pairs(own) do
		mind[key] = value
	end
	mind.style = style
	mind.gait = own.gait or derivedGait(def)
	if mind.gait == "fly" and own.sight == nil then
		mind.sight = false
	end

	resolved[name] = mind
	return mind
end

return Temperaments
