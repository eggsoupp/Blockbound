--[[
	EnemyConfig

	Every enemy in the game, and how it behaves. EnemyService knows how to fly,
	how to hop and how to hurt somebody standing too close; this table decides
	which of those an enemy does and how hard, so adding one never touches the
	service.

	NOT HUMANOIDS. Nothing here pathfinds or takes cover, so a Humanoid's state
	machine, physics and rig requirements would buy nothing. The server owns
	their position outright: anchored parts moved with PivotTo on a fixed tick.
	That costs no physics, works with any model rigged or not, and makes "goes
	through blocks" a property of the movement kind rather than a fight with the
	collision system.

	  asset            Model inside ReplicatedStorage.EnemyAssets
	  displayName      what a player would call it
	  health           hit points
	  movement         "Fly" or "Hop" - the whole behaviour split
	  speed            studs/second toward the target
	  aggroRange       how far away it notices a player
	  giveUpRange      how far a player must get for it to stop chasing
	  despawnSeconds   with nobody in giveUpRange, how long before it vanishes
	  contactRange     how close counts as touching, in studs
	  contactDamage    damage per hit
	  contactInterval  seconds before it can hurt the SAME player again

	FLY: hoverHeight above the target's centre, bobAmplitude and bobPeriod for
	the drift while hovering.

	HOP: a state machine - sit, wind up, jump, land - where the JUMP is what
	moves it. On the ground it is genuinely still; airborne it is a projectile
	that cannot steer, which is what reads as a creature deciding to jump at you
	rather than a sprite sliding along with a bounce animation.

	  gravity          studs/s^2; Roblox's own is ~196, lower is more readable
	  jumpPower        takeoff speed, setting both height and airtime
	  maxHopDistance   how far it aims a normal hop
	  maxHopSpeed      ceiling on horizontal takeoff speed
	  groundedSeconds  how long it sits between hops
	  windupSeconds    the telegraph before launch
	  stepUpBlocks     how tall a ledge it can land on; taller is a wall
	  scanUpBlocks     how far above itself to look for ground
	  scanDownBlocks   how far below itself to look before giving up

	LUNGE: a committed, longer, faster jump with its own telegraph and damage,
	used when you are close enough to be worth it - lungeRange, lungeJumpPower,
	lungeMaxDistance, lungeMaxSpeed, lungeWindup, lungeDamage, lungeCooldown.

	BOUNCE: the squash and stretch that turns a hop into a body throwing
	itself, rather than a model translating along an arc.

	  bounce           true to give it a deformable body
	  bodyPart         optional name of the part to deform; defaults to the
	                   model's PrimaryPart, which every enemy has already

	EnemyService builds a ServerScriptService.SlimeBody for it and drives three
	shapes off the state machine it already had - squashed for the whole of the
	windup, stretched out of the launch, and a damped splat on landing sized to
	how hard it came down. It is the same layer the Slime Emperor uses, so
	retuning the crouch retunes it for the king and his subjects at once.

	Only for a body that is ONE BasePart. A multi-part model can only be scaled
	uniformly, so it will pulse rather than flatten - which still reads far
	better than not moving, and needs no special case.
]]

local EnemyConfig = {}

-- Folder under ReplicatedStorage holding the authored models.
EnemyConfig.AssetsFolder = "EnemyAssets"

-- Where spawned enemies live in the world.
EnemyConfig.WorldFolder = "Enemies"

-- 30Hz, not frame rate and not 10Hz. An anchored part replicates as discrete
-- updates rather than being smoothed, so a ballistic arc sampled ten times a
-- second arrives as a series of teleports. Tripling it costs less than it
-- looks: the terrain scan is state-dependent, and a grounded hopper never
-- scans at all.
EnemyConfig.TickInterval = 1 / 30

-- A hard ceiling, so a stuck spawn loop or an enthusiastic /spawn cannot take
-- the server down. Refused spawns say so rather than failing quietly. Sized
-- for spawn sites around several players at once (about 20 each at the
-- default view distance; see Spawning).
EnemyConfig.MaxAlive = 150

-- Anchored enemies with collision on would shove a player through the ground
-- when they move, since the server sets their position outright rather than
-- pushing them. Contact damage is measured by distance, so nothing needs the
-- collision anyway.
EnemyConfig.Collides = false

--[[
	Default size jitter as a fraction, rolled once per spawn, so a group of
	slimes is slightly different slimes rather than one model printed six times.
	A definition may override it with its own `sizeVariance`.

	Only appearance changes - a big slime is not a harder slime, which keeps
	what a player learns about an enemy true of every one of them. Past about
	0.25 it stops reading as variation and starts reading as two creatures.
]]
EnemyConfig.SizeVariance = 0.12

--[[
	How long a dropped item takes to fly from a corpse to the player who earned
	it.

	Read by BOTH sides and that is the entire point. StarterPlayerScripts.DropFlight
	spends this long on the curve; EnemyService waits exactly this long before
	putting the item in the bag. Neither tells the other anything - they agree
	because they are reading the same number - and that is what makes the item
	land in the inventory on the frame the projectile lands on the player.

	Long enough to see the arc and read its colour, short enough that nobody
	waits for their loot.
]]
EnemyConfig.DropFlightSeconds = 0.55

--[[
	AMBIENT SPAWNING - what ServerScriptService.EnemySpawner does with all this.

	WHERE A CREATURE LIVES is its own `spawnBiomes`, a list of any of:

	  a surface biome      "Plains", "Desert", "Snow", "Hallow", "Corruption"...
	  a landform           "Lakeland": where the ground is that landform its
	                       creatures replace the biome's (the old Swamp's live
	                       in the Plains' lakes and nowhere else on the Plains)
	  "Beach"              the dry sand strip along any clean sea shore, in
	                       any biome; over the landform and biome there
	                       (BiomeMap.describe's place). Tiered as its biome.
	  a cave biome        "LushHollow", "MushroomGrotto", "GlacialRift",
	                       "MagmaDepths", "PrismaticGeode" (CaveBiomeConfig)
	  "Caves"              any cave outside a cave biome (and a cave biome that
	                       has no creatures of its own)

	Surface names are only read on the surface and cave names only
	underground, so a creature can live in both. `spawnWeight` (1 when unset)
	is its share of a site among the others there. An enemy with no
	`spawnBiomes` never spawns on its own.

	WHEN. On the surface the clock and the weather choose too:

	  spawnTime        "Day" or "Night": only then, wherever it lives (unset:
	                   any hour). Night is `nightStarts` to `dayStarts` below.
	  stormWeight      its weight is multiplied by this while a storm is on
	                   (ServerScriptService.WeatherService; 1 when unset)
	  Habitat = rule   a keyed entry in `spawnBiomes` gives that one place its
	                   own rule, over spawnTime: "Day", "Night", "Any", or
	                   "Storm" (only while a storm is on). A table sets the
	                   weight there too: Plains = { time = "Night", weight = 0.5 }

	    spawnBiomes = { "Corruption", Snow = "Night" }
	        Corruption at any hour, the Tundra only at night

	Underground there is no hour and no sky: time rules are ignored there,
	and nothing storm-only lives in a cave. When the hour or the weather
	turns, a site holding a creature whose time is over (or whose roll now
	names a creature of the new hour) is put away out of sight and filled
	again with the new pick; anything in a fight with a player stays.

	HOW HARD is the place, not the creature: a site's creatures are scaled
	by Shared.Combat.BiomeProgression.EnemyScale for where they live (a bat
	in the Magma Depths hits far harder than one in a shallow cave). A
	definition's numbers are what it does in the Plains.

	SITES, NOT A TIMER. The world has fixed spawn sites, laid out from the
	world seed like the terrain is:

	  surface  a chunk holds a site when its roll beats all eight of its
	           neighbours': about one chunk in nine, and never two sites in
	           neighbouring chunks. Evenly alive: no long empty stretches,
	           no three packs on one hill.
	  caves    `caveShare` of the chunks with a cave floor CaveMap planned
	           (CaveMap.getCandidatesInChunk) hold one site on that floor.

	A site's creature and pack size come from the same roll, so the same
	hill holds the same gorillas every time you pass it. A creature too big
	for the spot gives way to the next one that fits.

	FILLED OUT OF SIGHT. A site is filled when a player comes within
	`populateChunks` chunks of it (caves: `cavePopulateChunks`, and within
	`caveBand` studs up or down), either:

	  - while its chunk is new: within `freshSeconds` of the chunk being
	    drawn, so the creatures arrive with the ground they stand on
	    (measured: on the client, within 0.3s of their chunk). At the default
	    view distance this is how nearly every surface site fills. Not within
	    `freshNear` of a player, though: a teleport or a join builds the
	    chunk you land in too.
	  - or later, only when no player can see the spot: outside the camera's
	    cone (`hiddenAngle`), or past `hiddenWithin` with ground in the way.
	    Nearer than `nearAlways` counts as seen whichever way the camera
	    points. Underground, a spot must be out of everyone's line of sight
	    (up to `caveSightRange`) wherever they look.

	PUT AWAY OUT OF SIGHT. Once every player is beyond `releaseChunks` (caves:
	`caveReleaseChunks`), each creature goes when nobody can see it, or with
	its chunk. The site remembers how many went, for `rememberSeconds`, so a
	pack you thinned is still thinned when you come back. A site whose
	creatures were all killed stays empty for `respawnSeconds`, then fills out
	of sight again.

	  groupMin/Max     pack size for a definition without `packSize`
	  packSpread       how loosely a pack is scattered, in studs
	  spotTries        points tried inside a chunk for its site
	  edgeMargin       studs a site keeps from its chunk's edge
	  surfaceBand      studs up or down from a player that surface sites fill
	  perPlayerCap     enemies within `countRadius` of a player before sites
	                   near them wait
	  perPass          most site searches per pass, to spread the cost
	  flyerLift        studs above its hover height a waiting flyer floats
]]
EnemyConfig.Spawning = {
	populateChunks = 4,
	releaseChunks = 5,
	freshSeconds = 1,
	freshNear = 40,

	hiddenAngle = 65,
	hiddenWithin = 70,
	nearAlways = 28,

	respawnSeconds = 240,
	rememberSeconds = 600,

	groupMin = 2,
	groupMax = 4,
	packSpread = 9,
	spotTries = 8,
	edgeMargin = 8,
	surfaceBand = 100,
	perPlayerCap = 14,
	countRadius = 150,
	perPass = 3,
	flyerLift = 4,

	--[[
		STRUCTURE GUARDS (LandmarkGarrison). A site filled by a structure
		rather than by the land. Filled further out than the land's, with
		their chunk, so a mini boss is standing in its yard when the yard
		comes into sight instead of waiting for you to look away from it.
	]]
	guardChunks = 8,
	guardReleaseChunks = 9,
	guardPerPass = 4,
	guardBand = 150,

	-- Game hours (WorldClock). Night creatures come out as the light goes
	-- (WorldLighting's dusk runs 17:00-20:00) and are gone by dawn.
	nightStarts = 18.5,
	dayStarts = 5.5,

	--[[
		Blocks around the world spawn (the origin) that stay free of wild
		enemies, so the tutorial - and anybody's first minute - is not a slime
		landing on them mid-craft. Nothing is spawned inside it, and a wild
		enemy will not chase anybody standing in it. Enemies put there on
		purpose - the tutorial's training slime, /spawn, a boss - are not wild
		and ignore it.
	]]
	safeBlocks = 50,

	--[[
		UNDERGROUND. A spot (or a player) is underground when at least
		`caveDepth` blocks of generated ground lie above it. Wild flyers leave
		underground players alone (EnemyService), and cave sites sit deeper
		than this by `caveSiteDepth`, so a site is never in an entrance.
	]]
	caveDepth = 3,
	caveSiteDepth = 4,
	caveShare = 0.5,
	cavePopulateChunks = 2,
	caveReleaseChunks = 3,
	caveBand = 64,
	caveSightRange = 140,
}

--[[
	Which way EnemyAssets.DemonEye faces, shared by the two enemies drawn with
	it. The model is built looking along +Z, the opposite of Roblox's forward,
	so it flew at you backwards until this was 180.
]]
local DEMON_EYE_ROTATION = Vector3.new(0, 180, 0)

EnemyConfig.Definitions = {
	-- Passes through terrain, which falls out of the movement kind rather than
	-- being a special case: Fly moves straight at the target through anything,
	-- because nothing asks the collision system for permission.
	Ghost = {
		asset = "Ghost",
		displayName = "Ghost",
		health = 40,
		movement = "Fly",
		-- Hunts through rock. Other wild flyers leave players in caves alone.
		seesThroughWalls = true,

		-- Corruption's own at any hour, and the Tundra's at night. A biome that
		-- reaches for a thing that passes through walls is a biome you leave.
		spawnBiomes = { "Corruption", Snow = "Night" },

		-- Slower than a running player: it is a threat you can walk away from,
		-- but not one you can ignore while standing still and mining.
		speed = 10,
		aggroRange = 90,
		giveUpRange = 150,
		despawnSeconds = 30,

		contactRange = 5,
		contactDamage = 8,
		contactInterval = 1.0,

		hoverHeight = 2.5,
		bobAmplitude = 1.2,
		bobPeriod = 2.4,
	},

	--[[
		The Crimson's eye. Flies straight at you through anything, like the
		Ghost, but quicker and frailer: it keeps up with a walk, not a sprint.

		The model is EnemyAssets.DemonEye. The All Seeing Eye summons this same
		eye - see ServantEye below for the lighter version it sends.
	]]
	DemonEye = {
		asset = "DemonEye",
		displayName = "Demon Eye",
		health = 30,
		movement = "Fly",

		spawnBiomes = { "Crimson", Corruption = "Night", Plains = { time = "Night", weight = 0.8 } },

		speed = 13,
		aggroRange = 100,
		giveUpRange = 160,
		despawnSeconds = 30,

		contactRange = 4,
		contactDamage = 8,
		contactInterval = 1.0,

		hoverHeight = 1.5,
		bobAmplitude = 0.9,
		bobPeriod = 1.8,

		modelRotation = DEMON_EYE_ROTATION,
	},

	-- The arc IS the movement, not decoration on it: a slime is at ground level
	-- only for an instant between hops. Ground height comes from the terrain, so
	-- it follows hills and drops into anything the player has dug out.
	BlueSlime = {
		asset = "BlueSlime",
		displayName = "Blue Slime",
		health = 25,
		movement = "Hop",

		spawnBiomes = { "Plains", "Caves", "MushroomGrotto" },
		stormWeight = 3,

		speed = 9,
		aggroRange = 70,
		giveUpRange = 120,
		despawnSeconds = 30,

		contactRange = 5,
		contactDamage = 5,
		contactInterval = 1.0,

		-- Well under Roblox's ~196, so hops hang long enough to read as a
		-- decision and to be dodged.
		gravity = 115,
		jumpPower = 40,
		maxHopDistance = 13,
		maxHopSpeed = 15,

		-- The rhythm. Roughly two seconds a hop: sit, tell you it is coming,
		-- commit. Slow enough that you can walk away from one and have to
		-- respect three.
		groundedSeconds = 0.85,
		windupSeconds = 0.35,

		-- It is made of slime, so it moves like it. See BOUNCE above.
		bounce = true,

		-- One block up is a step; two is a wall. That is what makes a player's
		-- hastily-stacked pillar actually work as a defence.
		stepUpBlocks = 1,
		scanUpBlocks = 2,
		scanDownBlocks = 8,

		-- Close enough to be worth committing to. The longer windup is the
		-- whole point: it is the tell that lets a paying-attention player step
		-- aside, which is what makes the hit land as a mistake rather than as
		-- bad luck.
		lungeRange = 20,
		lungeJumpPower = 52,
		lungeMaxDistance = 26,
		lungeMaxSpeed = 32,
		lungeWindup = 0.6,
		lungeDamage = 12,
		lungeCooldown = 3.5,
	},

	--[[
		A blue slime in a different colour. Every number is BlueSlime's,
		deliberately - a player who has learned to read one has learned to read
		the other, which is the point of a palette swap.

		The model is the one thing not shared. EnemyAssets.GreenSlime has to
		exist or EnemyService refuses to spawn it rather than substituting;
		point `asset` at "BlueSlime" to borrow the blue model meanwhile.
	]]
	--[[
		THE FIRST BOSS.

		Almost nothing here is read. A definition with a `behaviour` gets the
		whole tick handed to it (see EnemyService), so `movement`, `speed`,
		`aggroRange` and the whole hop state machine are not consulted at all -
		ServerScriptService.Bosses.SlimeEmperor does its own moving, and the
		numbers that matter are its Tuning table.

		What IS read: `health`, because EnemyService owns the health pool and
		the bar; `displayName`; `boss`, which is what puts the bar up; and
		`asset`, the model in ReplicatedStorage.EnemyAssets.

		NO `spawnBiomes`, deliberately. It must never turn up in the ambient
		spawner - see EnemyConfig.Spawning. It is placed, or summoned, or
		nothing: a Gelatinous Crown used on an altar (ServerScriptService.
		AltarSummon), or `/spawn SlimeEmperor`.

		`sizeVariance = 0` because a boss is a landmark. Every other creature
		here is jittered so a group reads as individuals; there is only ever one
		of this, and "how big is it" should mean something.
	]]
	SlimeEmperor = {
		asset = "SlimeEmperor",
		displayName = "Slime Emperor",
		boss = true,
		behaviour = "SlimeEmperor",

		--[[
			About a minute against an iron or gold sword.

			Down from 2200. Ninety seconds was a correct number
			for a boss with nine attacks and turned out to be a long time to
			spend on six - the fight was showing the player everything it had
			twice before it ended.

			See the BALANCE note in the behaviour module for the calculation.
			Nothing else moved with it EXCEPT healPerAbsorb, which is a fraction
			of this and had to be halved too or letting him reabsorb would have
			gone from costing 4% of the fight to costing 8%.
		]]
		health = 1500,

		sizeVariance = 0,

		--[[
			WHICH WAY UP THE ASSET IS, corrected once, for every placement.

			Degrees, as (pitch, yaw, roll), applied by EnemyService.placeModel -
			so it fixes him standing still, oozing, leaping, flattening and
			every frame of every attack, because all of those go through that
			one function.

			ZERO IS "THE ARTIST BUILT HIM UPRIGHT AND FACING -Z", which is what
			Roblox treats as forward. If he stands up but faces sideways, put 90
			or -90 in the MIDDLE number. If he is lying on his side, put 90 or
			-90 in the THIRD. If he is face-down, the first. One number at a
			time, ninety at a time, and there are only six answers.

			IT IS 180 ON Y because this model is built facing the other way:
			he moved correctly and looked like he was travelling backwards the
			whole time. That is a fact about the file, not about the fight, and
			this is the only place it should ever be corrected.

			To check it yourself: stand still and let him hop to you. He should
			arrive looking AT you. If he arrives looking away, this number is
			wrong - change 180 to 0. If he arrives sideways, use 90 or -90.

			This is deliberately not solved in the fight code. An imported model
			is oriented however the artist left it; that is a fact about the
			file, and a boss module compensating for it would leave every other
			enemy to discover the same problem again.
		]]
		modelRotation = Vector3.new(0, 180, 0),

		--[[
			And nothing else.

			No movement, no speed, no aggro or contact numbers: EnemyService
			reads none of them for a creature with a behaviour, and validate()
			knows not to ask. Inventing values to fill the shape would put
			numbers in this file that look tuned and are never read, which is
			worse than their absence - the Tuning table in the behaviour module
			is where every number that matters actually lives.
		]]
	},

	--[[
		THE ALL SEEING EYE - a boss after Terraria's Eye of Cthulhu. Everything
		it does, and every number that tunes it, is in
		ServerScriptService.Bosses.AllSeeingEye.

		TWO MODELS, both in ReplicatedStorage.EnemyAssets:
		  AllSeeingEye        the floating eyeball (phase one)
		  AllSeeingEyeMouth   the eye with a mouth (phase two)
		The second is fitted to the first's size automatically.

		Like the Slime Emperor: no spawnBiomes, so it never appears on its own.
		/spawn AllSeeingEye. If it arrives at night it leaves at dawn.
	]]
	AllSeeingEye = {
		asset = "AllSeeingEye",
		displayName = "The All Seeing Eye",
		boss = true,
		behaviour = "AllSeeingEye",

		-- About a minute and a half against an iron or gold sword; see the
		-- BALANCE note in the behaviour module.
		health = 2200,

		sizeVariance = 0,

		--[[
			WHICH WAY THE MODELS FACE, as (pitch, yaw, roll) in degrees.

			Zero means the PUPIL points along -Z, the model's front - which is
			what "looking at you" is measured from. If it hovers over you
			looking somewhere else, find the number the way the Slime
			Emperor's notes describe: 90 at a time, one axis at a time. Try
			the middle number first (180, then 90, then -90); if the pupil
			points up or down instead, the first. /bbface AllSeeingEye <n>
			turns it live for the middle number.

			`mouthRotation` is the same, for the mouthed model, measured
			relative to the eye: zero if the two were built facing the same
			way, which they usually are.

			IT IS 180 ON Y because, like the Demon Eye, this model is built
			with its pupil along +Z: at 0 it hovered, chased and charged with
			the back of its head toward you. Only the model is turned - where
			it aims and moves is worked out from its own look direction, so
			nothing about the fight changes. The mouth is placed on the eye's
			turned pivot, so it gets the same correction and stays at zero.
		]]
		modelRotation = Vector3.new(0, 180, 0),
		mouthRotation = Vector3.new(0, 0, 0),
	},

	--[[
		What the All Seeing Eye summons: Demon Eyes, the same model and name as
		the Crimson's, but lighter and faster, because the boss sends them three
		or four at a time while it is fighting you. Only the boss makes these;
		its own Tuning caps how many are out at once.
	]]
	ServantEye = {
		asset = "DemonEye",
		displayName = "Demon Eye",
		health = 14,
		movement = "Fly",

		speed = 17,
		aggroRange = 160,
		giveUpRange = 220,
		despawnSeconds = 25,

		contactRange = 3.5,
		contactDamage = 6,
		contactInterval = 0.8,

		hoverHeight = 1,
		bobAmplitude = 0.6,
		bobPeriod = 1.4,

		sizeVariance = 0.12,

		modelRotation = DEMON_EYE_ROTATION,
	},

	--[[
		SIGNUS - the Hallowed Eclipse. A hooded lunar spellcaster that fights
		from range: crescents, a falling moon, ground that tears open, and in
		its second phase an eclipse nova that only cover stops. Everything it
		does, and every number that tunes it, is in
		ServerScriptService.Bosses.Signus.

		The model is ReplicatedStorage.EnemyAssets.Signus, the Motor6D rig
		built by assets/signus-hallow/roblox/CreateSignusRig.server.lua: an
		anchored RootPart and four jointed MeshParts, ArticulatedRig = true.
		Its RootPart's front is already -Z, so modelRotation is zero.

		No spawnBiomes: /spawn Signus, or nothing.

		`hitFlash = "Highlight"` because tinting a textured MeshPart's Color
		shows nothing; EnemyService flashes it with a Highlight instead.
		`burstColor` is the death burst, which would otherwise be whatever
		colour the importer left the largest mesh.
	]]
	Signus = {
		asset = "Signus",
		displayName = "Signus",
		boss = true,
		behaviour = "Signus",

		-- Second boss tier: above the Eye, below Blightborer. Pressure comes
		-- from shorter, predictive combinations rather than health alone.
		health = 2300,

		sizeVariance = 0,
		modelRotation = Vector3.new(0, 0, 0),

		hitFlash = "Highlight",
		hitFlashColor = Color3.fromRGB(255, 236, 246),
		burstColor = Color3.fromRGB(150, 70, 225),
	},

	--[[
		THE BLIGHTBORER - the Corruption's worm, after Terraria's Eater of
		Worlds. It swims through the ground, erupts under you, tears trenches,
		spits ichor that eats blocks, opens sinkholes, and splits into more
		worms as its segments break. Everything it does, and every number
		that tunes it, is in ServerScriptService.Bosses.Blightborer.

		THREE MODELS in ReplicatedStorage.EnemyAssets: `head` (the asset
		below), `body_segment` and `tail`. The behaviour builds the body out
		of the other two. If a piece faces the wrong way, it is corrected with
		a WormRotation attribute on that model, not with modelRotation here -
		see the module's notes.

		No spawnBiomes: the ambient spawner never makes it. For now it is
		/spawn Blightborer or nothing; how it comes up in the Corruption on
		its own is still to be decided.

		`hitFlash = "Highlight"` so a hit lights the whole body, textured or
		not, with one instance.
	]]
	Blightborer = {
		asset = "head",
		displayName = "The Blightborer",
		boss = true,
		behaviour = "Blightborer",

		-- A bit more than Signus: it is underground and out of reach for a
		-- good part of the fight. See the BALANCE note in the module.
		health = 2400,

		sizeVariance = 0,
		modelRotation = Vector3.new(0, 0, 0),

		hitFlash = "Highlight",
		hitFlashColor = Color3.fromRGB(214, 255, 150),
		burstColor = Color3.fromRGB(96, 70, 110),
	},

	GreenSlime = {
		asset = "GreenSlime",
		displayName = "Green Slime",
		health = 25,
		movement = "Hop",

		-- Plains has both slimes by day, so the open country has a little
		-- variety without either being the rare one you go looking for. The
		-- green ones keep to daylight; the blue ones stay out at night.
		spawnBiomes = { "Plains", "LushHollow", "Lakeland" },
		spawnTime = "Day",
		stormWeight = 2,

		speed = 9,
		aggroRange = 70,
		giveUpRange = 120,
		despawnSeconds = 30,

		contactRange = 5,
		contactDamage = 5,
		contactInterval = 1.0,

		gravity = 115,
		jumpPower = 40,
		maxHopDistance = 13,
		maxHopSpeed = 15,

		groundedSeconds = 0.85,
		windupSeconds = 0.35,

		bounce = true,

		stepUpBlocks = 1,
		scanUpBlocks = 2,
		scanDownBlocks = 8,

		lungeRange = 20,
		lungeJumpPower = 52,
		lungeMaxDistance = 26,
		lungeMaxSpeed = 32,
		lungeWindup = 0.6,
		lungeDamage = 12,
		lungeCooldown = 3.5,
	},

	--[[
		What the Blightborer spills when a segment bursts, hatches from its
		spit and retches up: small, quick flying things that come straight at
		you through anything, like the Corruption's Ghost but frailer. Only
		the boss makes these, and its own Tuning caps how many are out.

		The model is EnemyAssets.Blightling, which does not exist yet. Until
		it does the boss sends Ghosts in its place (and says so once in the
		output), so the fight works now and gets its own minion the moment
		the model is added - no change here needed.
	]]
	Blightling = {
		asset = "Blightling",
		displayName = "Blightling",
		health = 16,
		movement = "Fly",

		speed = 15,
		aggroRange = 150,
		giveUpRange = 220,
		despawnSeconds = 25,

		contactRange = 3.5,
		contactDamage = 6,
		contactInterval = 0.8,

		hoverHeight = 1.5,
		bobAmplitude = 0.7,
		bobPeriod = 1.3,

		sizeVariance = 0.15,
	},

	--[[
		THE VOXEL CREATURES - five rig-free creatures from the voxel creature
		pack (assets/voxel-creatures), each a single coloured union, so none
		of them needs a joint: they hop, float, slither and swoop as rigid
		bodies, and squash, sway and bank in code.

		Each moves with an ordinary Fly or Hop and carries a `trait`, a module
		in ServerScriptService.Creatures that adds its one signature move on
		top - see EnemyService.traitFor. The move's own numbers are in that
		module's Tuning table; the numbers here are the plain creature.
		Between them they give the Lakeland, Desert, Snow and Hallow their first
		creatures. (`spawnBiomes = { "Lakeland" }` names a landform of the
		Plains rather than a biome; see EnemySpawner. Those creatures lived in
		the Swamp until it was folded into the Plains.)
	]]

	--[[
		A heavy blob that lumbers in slow, high hops and fights with its eye:
		a raking sweep up close, a locked lance from range.

		The hop is HIGH rather than long - a jumpPower of 36 under 115 gravity
		peaks at about 5.6 studs, clear of one block (4) where the old 22
		peaked at 2.1 and walked it into every step.
	]]
	Lasereye = {
		asset = "Lasereye",
		displayName = "Lasereye",
		health = 70,
		movement = "Hop",
		trait = "Lasereye",

		spawnBiomes = { "Lakeland" },
		spawnTime = "Night",

		speed = 6,
		aggroRange = 55,
		giveUpRange = 90,
		despawnSeconds = 30,

		contactRange = 4.5,
		contactDamage = 8,
		contactInterval = 1.0,

		gravity = 115,
		jumpPower = 36,
		maxHopDistance = 8,
		maxHopSpeed = 9,
		groundedSeconds = 1.1,
		windupSeconds = 0.4,

		bounce = true,
		sizeVariance = 0.08,

		stepUpBlocks = 1,
		scanUpBlocks = 2,
		scanDownBlocks = 8,

		lungeRange = 0,
		lungeJumpPower = 36,
		lungeMaxDistance = 8,
		lungeMaxSpeed = 9,
		lungeWindup = 0.6,
		lungeDamage = 8,
		lungeCooldown = 99,

		hitFlash = "Highlight",
		burstColor = Color3.fromRGB(48, 112, 80),
	},

	--[[
		Skates rather than hops - see its trait. The Hop numbers below are only
		for climbing a step it cannot glide up; there is no bounce and no
		lunge, which is what made the old one read as a slime.
	]]
	Snowman = {
		asset = "Snowman",
		displayName = "Snowman",
		health = 45,
		movement = "Hop",
		trait = "Snowman",

		spawnBiomes = { "Snow" },
		stormWeight = 3,

		speed = 7,
		aggroRange = 60,
		giveUpRange = 100,
		despawnSeconds = 30,

		contactRange = 4.5,
		contactDamage = 6,
		contactInterval = 1.0,

		gravity = 130,
		jumpPower = 36,
		maxHopDistance = 6,
		maxHopSpeed = 9,
		groundedSeconds = 0.2,
		windupSeconds = 0.15,

		sizeVariance = 0.1,

		stepUpBlocks = 1,
		scanUpBlocks = 2,
		scanDownBlocks = 8,

		lungeRange = 0,
		lungeJumpPower = 36,
		lungeMaxDistance = 6,
		lungeMaxSpeed = 9,
		lungeWindup = 0.5,
		lungeDamage = 6,
		lungeCooldown = 99,

		hitFlash = "Highlight",
		burstColor = Color3.fromRGB(240, 245, 255),
	},

	-- Buzzes after you and darts in to sting.
	GreenWasp = {
		asset = "GreenWasp",
		displayName = "Green Wasp",
		health = 22,
		movement = "Fly",
		trait = "Wasp",

		spawnBiomes = { "Desert", Plains = { weight = 0.3 } },
		spawnWeight = 0.6,
		spawnTime = "Day",

		speed = 14,
		aggroRange = 80,
		giveUpRange = 130,
		despawnSeconds = 30,

		contactRange = 3.5,
		contactDamage = 6,
		contactInterval = 0.9,

		hoverHeight = 3,
		bobAmplitude = 0.8,
		bobPeriod = 1.1,

		hitFlash = "Highlight",
		burstColor = Color3.fromRGB(84, 180, 20),
	},

	-- Circles overhead and swoops.
	Shrike = {
		asset = "Shrike",
		displayName = "Yellow-billed Shrike",
		health = 35,
		movement = "Fly",
		trait = "Shrike",

		spawnBiomes = { "Hallow", "Snow" },
		stormWeight = 1.5,

		speed = 16,
		aggroRange = 85,
		giveUpRange = 140,
		despawnSeconds = 30,

		contactRange = 4.5,
		contactDamage = 14,
		contactInterval = 1.2,

		hoverHeight = 8,
		bobAmplitude = 1.2,
		bobPeriod = 2.6,

		sizeVariance = 0.1,

		hitFlash = "Highlight",
		burstColor = Color3.fromRGB(128, 104, 88),
	},

	-- Slithers after you and strikes.
	Cobra = {
		asset = "Cobra",
		displayName = "Cobra",
		health = 32,
		movement = "Hop",
		trait = "Cobra",

		spawnBiomes = { "Desert" },
		spawnTime = "Day",

		speed = 6.5,
		aggroRange = 50,
		giveUpRange = 90,
		despawnSeconds = 30,

		contactRange = 3.5,
		contactDamage = 5,
		contactInterval = 1.0,

		-- Only used to climb a step, drop off a ledge or take a knockback.
		gravity = 120,
		jumpPower = 30,
		maxHopDistance = 5,
		maxHopSpeed = 8,
		groundedSeconds = 0.15,
		windupSeconds = 0.1,

		stepUpBlocks = 1,
		scanUpBlocks = 2,
		scanDownBlocks = 8,

		lungeRange = 0,
		lungeJumpPower = 30,
		lungeMaxDistance = 5,
		lungeMaxSpeed = 8,
		lungeWindup = 0.5,
		lungeDamage = 5,
		lungeCooldown = 99,

		-- Built facing -Z already. The markings on the BACK of its hood read
		-- like a face, which is how 180 got in here once.
		modelRotation = Vector3.new(0, 0, 0),

		hitFlash = "Highlight",
		burstColor = Color3.fromRGB(252, 176, 28),
	},

	--[[
		A cave hunter on eight jointed legs: scuttles in bursts, spits a
		slowing web, rears and pounces. See its trait. The Hop numbers are for
		the pounce (the lunge, which the trait winds up itself - lungeRange 0
		keeps the plain hop from ever choosing one) and for climbing a step.
	]]
	GreenSpider = {
		asset = "GreenSpider",
		displayName = "Green Spider",
		health = 40,
		movement = "Hop",
		trait = "GreenSpider",

		spawnBiomes = { "Caves", "LushHollow", Plains = { time = "Night", weight = 0.5 } },

		speed = 11,
		aggroRange = 60,
		giveUpRange = 100,
		despawnSeconds = 30,

		contactRange = 4,
		contactDamage = 6,
		contactInterval = 0.9,

		gravity = 120,
		jumpPower = 34,
		maxHopDistance = 6,
		maxHopSpeed = 10,
		groundedSeconds = 0.15,
		windupSeconds = 0.12,

		sizeVariance = 0.1,

		stepUpBlocks = 1,
		scanUpBlocks = 2,
		scanDownBlocks = 8,

		lungeRange = 0,
		lungeJumpPower = 34,
		lungeMaxDistance = 14,
		lungeMaxSpeed = 30,
		lungeWindup = 0.55,
		lungeDamage = 14,
		lungeCooldown = 99,

		hitFlash = "Highlight",
		burstColor = Color3.fromRGB(56, 136, 4),
	},

	--[[
		The Crimson's vermin: packs of small, quick rats that dart in, bite and
		scurry off again (see its trait). Frail on purpose - a pack is the
		threat. The Hop numbers are only for climbing a step.
	]]
	EvilRat = {
		asset = "EvilRat",
		displayName = "Evil Rat",
		health = 18,
		movement = "Hop",
		trait = "EvilRat",

		spawnBiomes = { "Crimson" },
		packSize = NumberRange.new(3, 5),

		speed = 15,
		aggroRange = 60,
		giveUpRange = 100,
		despawnSeconds = 30,

		contactRange = 3,
		contactDamage = 5,
		contactInterval = 0.8,

		gravity = 120,
		jumpPower = 32,
		maxHopDistance = 6,
		maxHopSpeed = 12,
		groundedSeconds = 0.1,
		windupSeconds = 0.08,

		sizeVariance = 0.12,

		stepUpBlocks = 1,
		scanUpBlocks = 2,
		scanDownBlocks = 8,

		lungeRange = 0,
		lungeJumpPower = 32,
		lungeMaxDistance = 6,
		lungeMaxSpeed = 12,
		lungeWindup = 0.3,
		lungeDamage = 5,
		lungeCooldown = 99,

		hitFlash = "Highlight",
		burstColor = Color3.fromRGB(56, 56, 56),
	},

	--[[
		A plains brute: knuckle-walks, swipes up close, and from range pounds
		its chest and leaps into a ground slam (see its trait). Uncommon and
		alone. The lunge numbers ARE the leap - the trait winds it up itself,
		lungeRange 0 keeps the plain hop from choosing one - and the rest of
		the Hop numbers are for climbing.
	]]
	Gorilla = {
		asset = "Gorilla",
		displayName = "Gorilla",
		health = 140,
		movement = "Hop",
		trait = "Gorilla",

		spawnBiomes = { "Plains" },
		spawnWeight = 0.5,
		spawnTime = "Night",
		packSize = NumberRange.new(1, 1),

		speed = 8,
		aggroRange = 55,
		giveUpRange = 95,
		despawnSeconds = 40,

		contactRange = 4.5,
		contactDamage = 10,
		contactInterval = 1.2,

		gravity = 120,
		jumpPower = 36,
		maxHopDistance = 6,
		maxHopSpeed = 9,
		groundedSeconds = 0.2,
		windupSeconds = 0.15,

		sizeVariance = 0.06,

		stepUpBlocks = 1,
		scanUpBlocks = 2,
		scanDownBlocks = 8,

		lungeRange = 0,
		lungeJumpPower = 50,
		lungeMaxDistance = 22,
		lungeMaxSpeed = 30,
		lungeWindup = 1.1,
		lungeDamage = 10,
		lungeCooldown = 99,

		hitFlash = "Highlight",
		burstColor = Color3.fromRGB(56, 56, 56),
	},

	--[[
		A young horned dinosaur of the desert: paws the ground, then charges in
		a straight line it cannot steer, and stands stunned if it hits a wall
		(see its trait). The Hop numbers are only for climbing a step.
	]]
	Pentasaurus = {
		asset = "Pentasaurus",
		displayName = "Pentasaurus",
		health = 90,
		movement = "Hop",
		trait = "Pentasaurus",

		spawnBiomes = { "Desert" },
		spawnWeight = 0.6,
		packSize = NumberRange.new(1, 2),

		speed = 6,
		aggroRange = 60,
		giveUpRange = 100,
		despawnSeconds = 35,

		contactRange = 4,
		contactDamage = 8,
		contactInterval = 1.0,

		gravity = 120,
		jumpPower = 36,
		maxHopDistance = 6,
		maxHopSpeed = 9,
		groundedSeconds = 0.2,
		windupSeconds = 0.15,

		sizeVariance = 0.08,

		stepUpBlocks = 1,
		scanUpBlocks = 2,
		scanDownBlocks = 8,

		lungeRange = 0,
		lungeJumpPower = 36,
		lungeMaxDistance = 6,
		lungeMaxSpeed = 9,
		lungeWindup = 0.5,
		lungeDamage = 8,
		lungeCooldown = 99,

		hitFlash = "Highlight",
		burstColor = Color3.fromRGB(160, 40, 30),
	},

	--[[
		The Corruption's stalker on four long legs: walks slowly, spits a
		burning ichor, and rears to impale whatever is in front of it (see its
		trait). The Hop numbers are only for climbing a step.
	]]
	WormyHorror = {
		asset = "WormyHorror",
		displayName = "Wormy Horror",
		health = 110,
		movement = "Hop",
		trait = "WormyHorror",

		spawnBiomes = { "Corruption" },
		spawnWeight = 0.7,
		stormWeight = 2,
		packSize = NumberRange.new(1, 1),

		speed = 6.5,
		aggroRange = 60,
		giveUpRange = 100,
		despawnSeconds = 40,

		contactRange = 4,
		contactDamage = 8,
		contactInterval = 1.0,

		gravity = 120,
		jumpPower = 38,
		maxHopDistance = 7,
		maxHopSpeed = 10,
		groundedSeconds = 0.2,
		windupSeconds = 0.15,

		sizeVariance = 0.08,

		stepUpBlocks = 1,
		scanUpBlocks = 2,
		scanDownBlocks = 8,

		lungeRange = 0,
		lungeJumpPower = 38,
		lungeMaxDistance = 7,
		lungeMaxSpeed = 10,
		lungeWindup = 0.5,
		lungeDamage = 8,
		lungeCooldown = 99,

		hitFlash = "Highlight",
		hitFlashColor = Color3.fromRGB(210, 160, 255),
		burstColor = Color3.fromRGB(32, 40, 56),
	},


	--[[
		A small swamp fish on eight legs, in little schools: scurries in,
		snapping, and leaps the last few blocks jaws-first; a missed leap
		leaves it flopping (see its trait). The lunge numbers ARE the leap -
		the trait winds it up itself - and the hop is for climbing a step.
	]]
	FootedPiranha = {
		asset = "FootedPiranha",
		displayName = "Footed Piranha",
		health = 16,
		movement = "Hop",
		trait = "FootedPiranha",

		-- The shore's own: most beach sites are a school of these.
		spawnBiomes = { "Lakeland", Plains = "Storm", Beach = { weight = 4 } },
		stormWeight = 3,
		packSize = NumberRange.new(2, 4),

		speed = 13,
		aggroRange = 55,
		giveUpRange = 95,
		despawnSeconds = 30,

		contactRange = 2.6,
		contactDamage = 4,
		contactInterval = 0.8,

		gravity = 120,
		jumpPower = 32,
		maxHopDistance = 6,
		maxHopSpeed = 12,
		groundedSeconds = 0.1,
		windupSeconds = 0.08,

		sizeVariance = 0.15,

		stepUpBlocks = 1,
		scanUpBlocks = 2,
		scanDownBlocks = 8,

		lungeRange = 0,
		lungeJumpPower = 30,
		lungeMaxDistance = 11,
		lungeMaxSpeed = 22,
		lungeWindup = 0.3,
		lungeDamage = 8,
		lungeCooldown = 99,

		hitFlash = "Highlight",
		burstColor = Color3.fromRGB(40, 104, 208),
	},


	--[[
		PIT DEVIL - the Magma Depths' duelist: blinks to your side in a burst of
		fire and cleaves with its halberd, hurls spears of fire from range
		(ServerScriptService.Creatures.PitDevil; its rig is
		Shared.Enemies.VoxelRigs.PitDevil). Hop movement is only for steps
		its walk cannot take.
	]]
	PitDevil = {
		asset = "PitDevil",
		displayName = "Pit Devil",
		health = 85,
		movement = "Hop",
		trait = "PitDevil",

		spawnBiomes = { "MagmaDepths", Crimson = { weight = 0.1 } },
		spawnWeight = 0.6,
		packSize = NumberRange.new(1, 1),

		speed = 8,
		aggroRange = 60,
		giveUpRange = 100,
		despawnSeconds = 40,

		contactRange = 3.5,
		contactDamage = 5,
		contactInterval = 1.0,

		gravity = 120,
		jumpPower = 36,
		maxHopDistance = 6,
		maxHopSpeed = 10,
		groundedSeconds = 0.15,
		windupSeconds = 0.1,

		sizeVariance = 0.06,

		stepUpBlocks = 1,
		scanUpBlocks = 2,
		scanDownBlocks = 8,

		lungeRange = 0,
		lungeJumpPower = 36,
		lungeMaxDistance = 6,
		lungeMaxSpeed = 10,
		lungeWindup = 0.5,
		lungeDamage = 5,
		lungeCooldown = 99,

		hitFlash = "Highlight",
		burstColor = Color3.fromRGB(200, 50, 40),
	},

	--[[
		CRAB MONSTER - the Lakeland's wall: claws up in a guard that takes most of
		a blow from in front, scuttling sideways as it closes, and a pinch that
		holds you (ServerScriptService.Creatures.CrabMonster; its rig is
		Shared.Enemies.VoxelRigs.CrabMonster). Tough, slow, few: hit it from
		the side, or when it opens its claws.
	]]
	CrabMonster = {
		asset = "CrabMonster",
		displayName = "Crab Monster",
		health = 110,
		movement = "Hop",
		trait = "CrabMonster",

		spawnBiomes = { "Lakeland", "Beach" },
		spawnWeight = 0.5,
		stormWeight = 2,
		packSize = NumberRange.new(1, 1),

		speed = 5,
		aggroRange = 50,
		giveUpRange = 90,
		despawnSeconds = 40,

		contactRange = 3.5,
		contactDamage = 5,
		contactInterval = 1.0,

		gravity = 120,
		jumpPower = 34,
		maxHopDistance = 5,
		maxHopSpeed = 8,
		groundedSeconds = 0.2,
		windupSeconds = 0.15,

		sizeVariance = 0.06,

		stepUpBlocks = 1,
		scanUpBlocks = 2,
		scanDownBlocks = 8,

		lungeRange = 0,
		lungeJumpPower = 34,
		lungeMaxDistance = 5,
		lungeMaxSpeed = 8,
		lungeWindup = 0.5,
		lungeDamage = 5,
		lungeCooldown = 99,

		hitFlash = "Highlight",
		burstColor = Color3.fromRGB(150, 60, 110),
	},

	--[[
		LONGLEG - the Corruption's stalker: frozen while anyone faces it,
		loping fast the moment nobody does, and done waiting after a few
		seconds of being stared at - it shrieks and dashes in. Its long-necked
		strike reaches well past arm's length
		(ServerScriptService.Creatures.Longleg; its rig is
		Shared.Enemies.VoxelRigs.Longleg).
	]]
	Longleg = {
		asset = "Longleg",
		displayName = "Longleg",
		health = 70,
		movement = "Hop",
		trait = "Longleg",

		spawnBiomes = { "Corruption" },
		spawnWeight = 0.5,
		spawnTime = "Day",
		packSize = NumberRange.new(1, 1),

		speed = 10,
		aggroRange = 60,
		giveUpRange = 110,
		despawnSeconds = 40,

		contactRange = 3.5,
		contactDamage = 5,
		contactInterval = 1.0,

		gravity = 120,
		jumpPower = 38,
		maxHopDistance = 7,
		maxHopSpeed = 12,
		groundedSeconds = 0.1,
		windupSeconds = 0.1,

		sizeVariance = 0.08,

		stepUpBlocks = 2,
		scanUpBlocks = 3,
		scanDownBlocks = 8,

		lungeRange = 0,
		lungeJumpPower = 38,
		lungeMaxDistance = 7,
		lungeMaxSpeed = 12,
		lungeWindup = 0.5,
		lungeDamage = 5,
		lungeCooldown = 99,

		hitFlash = "Highlight",
		burstColor = Color3.fromRGB(70, 90, 130),
	},





	--[[
		ZOMBIE RAT - the Corruption's pack vermin that will not stay dead: a
		rotting bite that keeps hurting, and a first death that does not take
		- it collapses, then gets back up unless finished while it is down
		(ServerScriptService.Creatures.ZombieRat; its rig is
		Shared.Enemies.VoxelRigs.ZombieRat).
	]]
	ZombieRat = {
		asset = "ZombieRat",
		displayName = "Zombie Rat",
		health = 22,
		movement = "Hop",
		trait = "ZombieRat",

		spawnBiomes = { "Corruption", Plains = { time = "Night", weight = 0.6 } },
		spawnWeight = 0.8,
		stormWeight = 2,
		packSize = NumberRange.new(2, 4),

		speed = 6.5,
		aggroRange = 45,
		giveUpRange = 85,
		despawnSeconds = 40,

		contactRange = 2.5,
		contactDamage = 3,
		contactInterval = 1.0,

		gravity = 120,
		jumpPower = 34,
		maxHopDistance = 5,
		maxHopSpeed = 8,
		groundedSeconds = 0.2,
		windupSeconds = 0.1,

		sizeVariance = 0.1,

		stepUpBlocks = 1,
		scanUpBlocks = 2,
		scanDownBlocks = 8,

		lungeRange = 0,
		lungeJumpPower = 34,
		lungeMaxDistance = 5,
		lungeMaxSpeed = 8,
		lungeWindup = 0.5,
		lungeDamage = 3,
		lungeCooldown = 99,

		hitFlash = "Highlight",
		burstColor = Color3.fromRGB(90, 110, 60),
	},

	--[[
		LAVA GOLEM - the Magma Depths' walking hazard: slow and enormously tough,
		it leaves burning magma pools in its tracks and sends a line of
		eruptions across the ground at you
		(ServerScriptService.Creatures.LavaGolem; its rig is
		Shared.Enemies.VoxelRigs.LavaGolem).
	]]
	LavaGolem = {
		asset = "LavaGolem",
		displayName = "Lava Golem",
		health = 200,
		movement = "Hop",
		trait = "LavaGolem",

		spawnBiomes = { "MagmaDepths" },
		spawnWeight = 1,
		packSize = NumberRange.new(1, 1),

		speed = 4.5,
		aggroRange = 50,
		giveUpRange = 90,
		despawnSeconds = 40,

		contactRange = 3.8,
		contactDamage = 7,
		contactInterval = 1.0,

		gravity = 120,
		jumpPower = 32,
		maxHopDistance = 4,
		maxHopSpeed = 7,
		groundedSeconds = 0.3,
		windupSeconds = 0.2,

		sizeVariance = 0.05,

		stepUpBlocks = 1,
		scanUpBlocks = 2,
		scanDownBlocks = 8,

		lungeRange = 0,
		lungeJumpPower = 32,
		lungeMaxDistance = 4,
		lungeMaxSpeed = 7,
		lungeWindup = 0.5,
		lungeDamage = 7,
		lungeCooldown = 99,

		hitFlash = "Highlight",
		burstColor = Color3.fromRGB(255, 110, 30),
	},

	--[[
		BAT MUTANT - the caves' skirmisher: erratic bounds off to one side or
		the other, a screech in a cone that hurts and slows, and a bite
		(ServerScriptService.Creatures.BatMutant; its rig is
		Shared.Enemies.VoxelRigs.BatMutant).
	]]
	BatMutant = {
		asset = "BatMutant",
		displayName = "Bat Mutant",
		health = 45,
		movement = "Hop",
		trait = "BatMutant",

		spawnBiomes = { "Caves", "MushroomGrotto", "GlacialRift", "MagmaDepths", Desert = "Night", Crimson = "Night" },
		spawnWeight = 0.7,
		packSize = NumberRange.new(1, 2),

		speed = 7,
		aggroRange = 50,
		giveUpRange = 90,
		despawnSeconds = 40,

		contactRange = 2.8,
		contactDamage = 4,
		contactInterval = 1.0,

		gravity = 120,
		jumpPower = 38,
		maxHopDistance = 6,
		maxHopSpeed = 10,
		groundedSeconds = 0.1,
		windupSeconds = 0.1,

		sizeVariance = 0.08,

		stepUpBlocks = 1,
		scanUpBlocks = 2,
		scanDownBlocks = 8,

		lungeRange = 0,
		lungeJumpPower = 38,
		lungeMaxDistance = 6,
		lungeMaxSpeed = 10,
		lungeWindup = 0.5,
		lungeDamage = 4,
		lungeCooldown = 99,

		hitFlash = "Highlight",
		burstColor = Color3.fromRGB(150, 90, 60),
	},

	--[[
		ROOSTER - the Plains' rabble-rouser: its crow makes every creature
		nearby hit half again as hard for a while; on its own it pecks and
		flutters at you - once you have hit it: it is an animal, and
		passive until provoked (ServerScriptService.Creatures.Rooster; its rig is
		Shared.Enemies.VoxelRigs.Rooster). Fragile - kill it first.
	]]
	Rooster = {
		asset = "Rooster",
		displayName = "Rooster",
		health = 30,
		movement = "Hop",
		trait = "Rooster",
		-- An animal: it leaves you alone until you hit it.
		passive = true,

		spawnBiomes = { "Plains" },
		spawnWeight = 0.6,
		spawnTime = "Day",
		packSize = NumberRange.new(1, 1),

		speed = 9,
		aggroRange = 45,
		giveUpRange = 85,
		despawnSeconds = 40,

		contactRange = 2.4,
		contactDamage = 3,
		contactInterval = 1.0,

		gravity = 120,
		jumpPower = 40,
		maxHopDistance = 8,
		maxHopSpeed = 13,
		groundedSeconds = 0.1,
		windupSeconds = 0.1,

		sizeVariance = 0.08,

		stepUpBlocks = 1,
		scanUpBlocks = 2,
		scanDownBlocks = 8,

		lungeRange = 0,
		lungeJumpPower = 40,
		lungeMaxDistance = 10,
		lungeMaxSpeed = 15,
		lungeWindup = 0.3,
		lungeDamage = 5,
		lungeCooldown = 99,

		hitFlash = "Highlight",
		burstColor = Color3.fromRGB(140, 72, 28),
	},

	--[[
		AUROCH - a wild bull of the Plains, in herds. An animal, so passive
		until hurt; hurt one and the whole herd near it comes for you, pawing
		and charging like the Pentasaurus (ServerScriptService.Creatures.
		Auroch; its rig is the Pentasaurus's, Shared.Enemies.CreatureRigs).
	]]
	Auroch = {
		asset = "Auroch",
		displayName = "Auroch",
		health = 80,
		movement = "Hop",
		trait = "Auroch",
		-- An animal: it leaves you alone until you hit it.
		passive = true,

		spawnBiomes = { "Plains", "Snow" },
		spawnWeight = 0.7,
		packSize = NumberRange.new(2, 4),

		speed = 6,
		aggroRange = 50,
		giveUpRange = 90,
		despawnSeconds = 40,

		contactRange = 3.5,
		contactDamage = 6,
		contactInterval = 1.0,

		gravity = 120,
		jumpPower = 36,
		maxHopDistance = 6,
		maxHopSpeed = 9,
		groundedSeconds = 0.2,
		windupSeconds = 0.15,

		sizeVariance = 0.08,

		stepUpBlocks = 1,
		scanUpBlocks = 2,
		scanDownBlocks = 8,

		lungeRange = 0,
		lungeJumpPower = 36,
		lungeMaxDistance = 6,
		lungeMaxSpeed = 9,
		lungeWindup = 0.5,
		lungeDamage = 6,
		lungeCooldown = 99,

		hitFlash = "Highlight",
		burstColor = Color3.fromRGB(110, 70, 40),
	},

	--[[
		LIZARD WARRIOR - the Lakeland's duellist: a two-blade combo in front, a
		tail lash for anyone at its back or flank, and a leaping strike
		(ServerScriptService.Creatures.LizardWarrior; its rig is
		Shared.Enemies.VoxelRigs.LizardWarrior).
	]]
	LizardWarrior = {
		asset = "LizardWarrior",
		displayName = "Lizard Warrior",
		health = 85,
		movement = "Hop",
		trait = "LizardWarrior",

		spawnBiomes = { "Lakeland" },
		spawnWeight = 0.5,
		packSize = NumberRange.new(1, 2),

		speed = 7.5,
		aggroRange = 50,
		giveUpRange = 90,
		despawnSeconds = 40,

		contactRange = 3,
		contactDamage = 5,
		contactInterval = 1.0,

		gravity = 120,
		jumpPower = 38,
		maxHopDistance = 7,
		maxHopSpeed = 11,
		groundedSeconds = 0.12,
		windupSeconds = 0.1,

		sizeVariance = 0.06,

		stepUpBlocks = 1,
		scanUpBlocks = 2,
		scanDownBlocks = 8,

		lungeRange = 0,
		lungeJumpPower = 38,
		lungeMaxDistance = 10,
		lungeMaxSpeed = 15,
		lungeWindup = 0.35,
		lungeDamage = 9,
		lungeCooldown = 99,

		hitFlash = "Highlight",
		burstColor = Color3.fromRGB(96, 128, 72),
	},

	--[[
		VAMPIRE DUCK - the Crimson's leech: it latches on with its bill and
		drinks, healing itself and dragging at you, until a blow knocks it
		off; then it scuttles away and comes back
		(ServerScriptService.Creatures.VampireDuck; its rig is
		Shared.Enemies.VoxelRigs.VampireDuck). Not an animal you can leave
		alone: it hunts.
	]]
	VampireDuck = {
		asset = "VampireDuck",
		displayName = "Vampire Duck",
		health = 40,
		movement = "Hop",
		trait = "VampireDuck",

		spawnBiomes = { "Crimson", "Lakeland" },
		spawnWeight = 0.6,
		spawnTime = "Night",
		stormWeight = 3,
		packSize = NumberRange.new(1, 3),

		speed = 6.5,
		aggroRange = 45,
		giveUpRange = 85,
		despawnSeconds = 40,

		contactRange = 2.4,
		contactDamage = 3,
		contactInterval = 1.0,

		gravity = 120,
		jumpPower = 34,
		maxHopDistance = 5,
		maxHopSpeed = 8,
		groundedSeconds = 0.15,
		windupSeconds = 0.1,

		sizeVariance = 0.08,

		stepUpBlocks = 1,
		scanUpBlocks = 2,
		scanDownBlocks = 8,

		lungeRange = 0,
		lungeJumpPower = 34,
		lungeMaxDistance = 5,
		lungeMaxSpeed = 8,
		lungeWindup = 0.5,
		lungeDamage = 3,
		lungeCooldown = 99,

		hitFlash = "Highlight",
		burstColor = Color3.fromRGB(150, 20, 30),
	},

	--[[
		SPOTTED DEMON - the Corruption's ambusher: all but invisible while it
		stalks, it shows itself to pounce from range in a high leap that lands
		on you, and rakes up close (ServerScriptService.Creatures.SpottedDemon;
		its rig is Shared.Enemies.VoxelRigs.SpottedDemon).
	]]
	SpottedDemon = {
		asset = "SpottedDemon",
		displayName = "Spotted Demon",
		health = 90,
		movement = "Hop",
		trait = "SpottedDemon",

		spawnBiomes = { "Corruption", Crimson = "Day" },
		spawnWeight = 0.45,
		spawnTime = "Night",
		packSize = NumberRange.new(1, 1),

		speed = 7,
		aggroRange = 55,
		giveUpRange = 95,
		despawnSeconds = 40,

		contactRange = 3.2,
		contactDamage = 5,
		contactInterval = 1.0,

		gravity = 120,
		jumpPower = 38,
		maxHopDistance = 7,
		maxHopSpeed = 11,
		groundedSeconds = 0.15,
		windupSeconds = 0.1,

		sizeVariance = 0.06,

		stepUpBlocks = 1,
		scanUpBlocks = 2,
		scanDownBlocks = 8,

		lungeRange = 0,
		lungeJumpPower = 38,
		lungeMaxDistance = 7,
		lungeMaxSpeed = 11,
		lungeWindup = 0.5,
		lungeDamage = 5,
		lungeCooldown = 99,

		hitFlash = "Highlight",
		burstColor = Color3.fromRGB(110, 60, 70),
	},


	--[[
		BEAGLE - a hound of the Plains, in packs, and an animal: passive until hurt,
		then it barks the whole pack onto you and they bite (ServerScriptService.
		Creatures.Beagle, on Creatures.Beast; rig Shared.Enemies.VoxelRigs.Beagle).
	]]
	Beagle = {
		asset = "Beagle",
		displayName = "Beagle",
		health = 28,
		movement = "Hop",
		trait = "Beagle",
		-- An animal: it leaves you alone until you hit it.
		passive = true,

		spawnBiomes = { "Plains" },
		spawnWeight = 0.6,
		packSize = NumberRange.new(2, 3),

		speed = 9,
		aggroRange = 50,
		giveUpRange = 90,
		despawnSeconds = 40,

		contactRange = 3,
		contactDamage = 4,
		contactInterval = 1.0,

		gravity = 120,
		jumpPower = 36,
		maxHopDistance = 6,
		maxHopSpeed = 10,
		groundedSeconds = 0.15,
		windupSeconds = 0.1,

		sizeVariance = 0.06,

		stepUpBlocks = 1,
		scanUpBlocks = 2,
		scanDownBlocks = 8,

		lungeRange = 0,
		lungeJumpPower = 38,
		lungeMaxDistance = 10,
		lungeMaxSpeed = 15,
		lungeWindup = 0.35,
		lungeDamage = 5,
		lungeCooldown = 99,

		hitFlash = "Highlight",
		burstColor = Color3.fromRGB(160,100,40),
	},

	--[[
		BEISA ORYX - a long-horned antelope of the Desert, and an animal: passive
		until hurt, then the little herd gores from in front and kicks anyone who
		gets behind (ServerScriptService.Creatures.BeisaOryx, on Creatures.Beast;
		rig Shared.Enemies.VoxelRigs.BeisaOryx).
	]]
	BeisaOryx = {
		asset = "BeisaOryx",
		displayName = "Beisa Oryx",
		health = 45,
		movement = "Hop",
		trait = "BeisaOryx",
		-- An animal: it leaves you alone until you hit it.
		passive = true,

		spawnBiomes = { "Desert" },
		spawnWeight = 0.6,
		packSize = NumberRange.new(1, 3),

		speed = 9,
		aggroRange = 50,
		giveUpRange = 90,
		despawnSeconds = 40,

		contactRange = 3,
		contactDamage = 4,
		contactInterval = 1.0,

		gravity = 120,
		jumpPower = 36,
		maxHopDistance = 6,
		maxHopSpeed = 10,
		groundedSeconds = 0.15,
		windupSeconds = 0.1,

		sizeVariance = 0.06,

		stepUpBlocks = 1,
		scanUpBlocks = 2,
		scanDownBlocks = 8,

		lungeRange = 0,
		lungeJumpPower = 38,
		lungeMaxDistance = 10,
		lungeMaxSpeed = 15,
		lungeWindup = 0.35,
		lungeDamage = 6,
		lungeCooldown = 99,

		hitFlash = "Highlight",
		burstColor = Color3.fromRGB(190,140,90),
	},

	--[[
		BRONTO - the Lakeland's long-necked giant, and an animal: passive until hurt,
		then a stomping quake around it, a tail sweep behind it and a bite from
		the end of its neck (ServerScriptService.Creatures.Bronto, on
		Creatures.Beast; rig Shared.Enemies.VoxelRigs.Bronto). Very tough.
	]]
	Bronto = {
		asset = "Bronto",
		displayName = "Bronto",
		health = 340,
		movement = "Hop",
		trait = "Bronto",
		-- An animal: it leaves you alone until you hit it.
		passive = true,

		spawnBiomes = { "Lakeland" },
		spawnWeight = 0.3,
		packSize = NumberRange.new(1, 1),

		speed = 4.5,
		aggroRange = 50,
		giveUpRange = 90,
		despawnSeconds = 40,

		contactRange = 5,
		contactDamage = 4,
		contactInterval = 1.0,

		gravity = 120,
		jumpPower = 36,
		maxHopDistance = 6,
		maxHopSpeed = 10,
		groundedSeconds = 0.15,
		windupSeconds = 0.1,

		sizeVariance = 0.06,

		stepUpBlocks = 1,
		scanUpBlocks = 2,
		scanDownBlocks = 8,

		lungeRange = 0,
		lungeJumpPower = 38,
		lungeMaxDistance = 10,
		lungeMaxSpeed = 15,
		lungeWindup = 0.35,
		lungeDamage = 10,
		lungeCooldown = 99,

		hitFlash = "Highlight",
		burstColor = Color3.fromRGB(90,140,60),
	},

	--[[
		GREEN RAPTOR - the Desert's pack hunter: the pack circles you, hissing,
		and darts in to bite one at a time, each running back out before the next
		goes (ServerScriptService.Creatures.GreenRaptor; its rig is
		Shared.Enemies.VoxelRigs.GreenRaptor).
	]]
	GreenRaptor = {
		asset = "GreenRaptor",
		displayName = "Green Raptor",
		health = 32,
		movement = "Hop",
		trait = "GreenRaptor",

		spawnBiomes = { "Desert" },
		spawnWeight = 0.6,
		stormWeight = 2,
		packSize = NumberRange.new(2, 4),

		speed = 9,
		aggroRange = 50,
		giveUpRange = 90,
		despawnSeconds = 40,

		contactRange = 3,
		contactDamage = 4,
		contactInterval = 1.0,

		gravity = 120,
		jumpPower = 36,
		maxHopDistance = 6,
		maxHopSpeed = 10,
		groundedSeconds = 0.15,
		windupSeconds = 0.1,

		sizeVariance = 0.06,

		stepUpBlocks = 1,
		scanUpBlocks = 2,
		scanDownBlocks = 8,

		lungeRange = 0,
		lungeJumpPower = 38,
		lungeMaxDistance = 10,
		lungeMaxSpeed = 15,
		lungeWindup = 0.35,
		lungeDamage = 6,
		lungeCooldown = 99,

		hitFlash = "Highlight",
		burstColor = Color3.fromRGB(90,140,60),
	},


	--[[
		POSSESSED CANNON - an abandoned, possessed cannon on the Plains that still fires: it never
		moves, turns on its carriage to bear on you and lobs exploding balls on a
		high arc; inside its minimum range it cannot touch you
		(ServerScriptService.Creatures.Cannon; its rig is
		Shared.Enemies.CreatureRigs.Cannon).
	]]
	Cannon = {
		asset = "Cannon",
		displayName = "Possessed Cannon",
		health = 120,
		movement = "Hop",
		trait = "Cannon",

		spawnBiomes = { "Plains" },
		spawnWeight = 0.15,
		packSize = NumberRange.new(1, 1),

		speed = 1,
		aggroRange = 50,
		giveUpRange = 90,
		despawnSeconds = 40,

		contactRange = 3,
		contactDamage = 4,
		contactInterval = 1.0,

		gravity = 120,
		jumpPower = 36,
		maxHopDistance = 6,
		maxHopSpeed = 10,
		groundedSeconds = 0.15,
		windupSeconds = 0.1,

		sizeVariance = 0.06,

		stepUpBlocks = 1,
		scanUpBlocks = 2,
		scanDownBlocks = 8,

		lungeRange = 0,
		lungeJumpPower = 38,
		lungeMaxDistance = 10,
		lungeMaxSpeed = 15,
		lungeWindup = 0.35,
		lungeDamage = 4,
		lungeCooldown = 99,

		hitFlash = "Highlight",
		burstColor = Color3.fromRGB(60,60,60),
	},

	--[[
		PINKY DEMON - the Crimson's brute: a ground pound that sends shockwaves
		rolling out across the ground - jump them - and a heavy punch up close
		(ServerScriptService.Creatures.PinkyDemon; its rig is
		Shared.Enemies.VoxelRigs.PinkyDemon). Very tough.
	]]
	PinkyDemon = {
		asset = "PinkyDemon",
		displayName = "Pinky Demon",
		health = 260,
		movement = "Hop",
		trait = "PinkyDemon",

		spawnBiomes = { "Crimson" },
		spawnWeight = 0.35,
		packSize = NumberRange.new(1, 1),

		speed = 5,
		aggroRange = 50,
		giveUpRange = 90,
		despawnSeconds = 40,

		contactRange = 3,
		contactDamage = 4,
		contactInterval = 1.0,

		gravity = 120,
		jumpPower = 36,
		maxHopDistance = 6,
		maxHopSpeed = 10,
		groundedSeconds = 0.15,
		windupSeconds = 0.1,

		sizeVariance = 0.06,

		stepUpBlocks = 1,
		scanUpBlocks = 2,
		scanDownBlocks = 8,

		lungeRange = 0,
		lungeJumpPower = 38,
		lungeMaxDistance = 10,
		lungeMaxSpeed = 15,
		lungeWindup = 0.35,
		lungeDamage = 7,
		lungeCooldown = 99,

		hitFlash = "Highlight",
		burstColor = Color3.fromRGB(220,110,110),
	},

	--[[
		GULPMAW (id HandlessNorg) - the Corruption's maw: it breathes in and drags everyone
		in front of it toward its mouth - walk away to break free - then chomps
		(ServerScriptService.Creatures.HandlessNorg; its rig is
		Shared.Enemies.VoxelRigs.HandlessNorg).
	]]
	HandlessNorg = {
		asset = "HandlessNorg",
		displayName = "Gulpmaw",
		health = 90,
		movement = "Hop",
		trait = "HandlessNorg",

		spawnBiomes = { "Corruption" },
		spawnWeight = 0.45,
		spawnTime = "Day",
		packSize = NumberRange.new(1, 1),

		speed = 5.5,
		aggroRange = 50,
		giveUpRange = 90,
		despawnSeconds = 40,

		contactRange = 3,
		contactDamage = 4,
		contactInterval = 1.0,

		gravity = 120,
		jumpPower = 36,
		maxHopDistance = 6,
		maxHopSpeed = 10,
		groundedSeconds = 0.15,
		windupSeconds = 0.1,

		sizeVariance = 0.06,

		stepUpBlocks = 1,
		scanUpBlocks = 2,
		scanDownBlocks = 8,

		lungeRange = 0,
		lungeJumpPower = 38,
		lungeMaxDistance = 10,
		lungeMaxSpeed = 15,
		lungeWindup = 0.35,
		lungeDamage = 6,
		lungeCooldown = 99,

		hitFlash = "Highlight",
		burstColor = Color3.fromRGB(130,60,110),
	},


	--[[
		AXE GOLEM - the Desert's wooden whirlwind: it spins with both pole-axes
		laid out, whirling toward you, then stops dizzy - the opening - and up close
		brings both poles over and down in a double chop
		(ServerScriptService.Creatures.AxeGolem; its rig is
		Shared.Enemies.VoxelRigs.AxeGolem).
	]]
	AxeGolem = {
		asset = "AxeGolem",
		displayName = "Axe Golem",
		health = 140,
		movement = "Hop",
		trait = "AxeGolem",

		spawnBiomes = { "Desert" },
		spawnWeight = 0.4,
		spawnTime = "Night",
		packSize = NumberRange.new(1, 1),

		speed = 5.5,
		aggroRange = 50,
		giveUpRange = 90,
		despawnSeconds = 40,

		contactRange = 3,
		contactDamage = 4,
		contactInterval = 1.0,

		gravity = 120,
		jumpPower = 36,
		maxHopDistance = 6,
		maxHopSpeed = 10,
		groundedSeconds = 0.15,
		windupSeconds = 0.1,

		sizeVariance = 0.06,

		stepUpBlocks = 1,
		scanUpBlocks = 2,
		scanDownBlocks = 8,

		lungeRange = 0,
		lungeJumpPower = 38,
		lungeMaxDistance = 10,
		lungeMaxSpeed = 15,
		lungeWindup = 0.35,
		lungeDamage = 6,
		lungeCooldown = 99,

		hitFlash = "Highlight",
		burstColor = Color3.fromRGB(128,104,88),
	},


	--[[
		THE RAINBOW SLIME - the Hallow's rare giant. A slime in every way that
		moves, only far tougher and harder-hitting, and drawn in shifting
		rainbow colours by every client (its trait marks it; see
		ServerScriptService.Creatures.RainbowSlime).

		RARE: `spawnWeight` is its share of the Hallow's rolls against the
		Shrike's 1, so about one Hallow pack in forty is this, and `packSize`
		makes it always come alone. A biome with nothing else in it would roll
		it every time, which is why the weight is relative.

		The model is EnemyAssets.RainbowSlime, the blue slime's mesh scaled up.
		It is already the size it should be, so no size jitter.
	]]
	RainbowSlime = {
		asset = "RainbowSlime",
		displayName = "Rainbow Slime",
		health = 450,
		movement = "Hop",
		trait = "RainbowSlime",

		spawnBiomes = { "Hallow", "PrismaticGeode" },
		spawnWeight = 0.025,
		stormWeight = 8,
		packSize = NumberRange.new(1, 1),

		speed = 10,
		aggroRange = 80,
		giveUpRange = 140,
		despawnSeconds = 45,

		contactRange = 7.5,
		contactDamage = 18,
		contactInterval = 1.0,

		gravity = 110,
		jumpPower = 48,
		maxHopDistance = 18,
		maxHopSpeed = 18,
		groundedSeconds = 0.9,
		windupSeconds = 0.4,

		bounce = true,
		sizeVariance = 0,

		stepUpBlocks = 2,
		scanUpBlocks = 3,
		scanDownBlocks = 8,

		lungeRange = 26,
		lungeJumpPower = 62,
		lungeMaxDistance = 30,
		lungeMaxSpeed = 34,
		lungeWindup = 0.7,
		lungeDamage = 34,
		lungeCooldown = 3.5,

		hitFlash = "Highlight",
		hitFlashColor = Color3.fromRGB(255, 255, 255),
		burstColor = Color3.fromRGB(255, 150, 230),
	},

	--[[
		ASHEN LICH - a floating skeleton sorcerer-king: soul bolts from its staff, graves of soul fire opened under you, a soul nova that throws you back, and a raking claw. A big, rare voxel creature: rigged and animated by
		Shared.Enemies.VoxelRigs.AshenLich, fighting through ServerScriptService.Creatures.AshenLich
		(on Creatures.VoxelMoves).
	]]
	AshenLich = {
		asset = "AshenLich",
		displayName = "Ashen Lich",
		health = 320,
		movement = "Hop",
		trait = "AshenLich",

		spawnBiomes = { "Corruption" },
		spawnWeight = 0.12,
		stormWeight = 3,
		packSize = NumberRange.new(1, 1),

		speed = 6,
		aggroRange = 60,
		giveUpRange = 100,
		despawnSeconds = 45,

		contactRange = 4.5,
		contactDamage = 6,
		contactInterval = 1.2,

		gravity = 120,
		jumpPower = 42,
		maxHopDistance = 7,
		maxHopSpeed = 12,
		groundedSeconds = 0.12,
		windupSeconds = 0.1,

		sizeVariance = 0.05,

		stepUpBlocks = 1,
		scanUpBlocks = 3,
		scanDownBlocks = 8,

		lungeRange = 0,
		lungeJumpPower = 42,
		lungeMaxDistance = 8,
		lungeMaxSpeed = 12,
		lungeWindup = 0.35,
		lungeDamage = 6,
		lungeCooldown = 99,

		hitFlash = "Highlight",
		burstColor = Color3.fromRGB(150, 220, 235),
	},

	--[[
		BRASS SENTINEL - a clockwork colossus: a ground-shaking hammer fist, a rush behind its tower shield, and a furnace that roars fire from its chest. A big, rare voxel creature: rigged and animated by
		Shared.Enemies.VoxelRigs.BrassSentinel, fighting through ServerScriptService.Creatures.BrassSentinel
		(on Creatures.VoxelMoves).
	]]
	BrassSentinel = {
		asset = "BrassSentinel",
		displayName = "Brass Sentinel",
		health = 420,
		movement = "Hop",
		trait = "BrassSentinel",

		spawnBiomes = { "Desert" },
		spawnWeight = 0.12,
		packSize = NumberRange.new(1, 1),

		speed = 5.5,
		aggroRange = 60,
		giveUpRange = 100,
		despawnSeconds = 45,

		contactRange = 4.5,
		contactDamage = 6,
		contactInterval = 1.2,

		gravity = 120,
		jumpPower = 42,
		maxHopDistance = 7,
		maxHopSpeed = 12,
		groundedSeconds = 0.12,
		windupSeconds = 0.1,

		sizeVariance = 0.05,

		stepUpBlocks = 1,
		scanUpBlocks = 3,
		scanDownBlocks = 8,

		lungeRange = 0,
		lungeJumpPower = 42,
		lungeMaxDistance = 8,
		lungeMaxSpeed = 12,
		lungeWindup = 0.35,
		lungeDamage = 6,
		lungeCooldown = 99,

		hitFlash = "Highlight",
		burstColor = Color3.fromRGB(200, 150, 70),
	},

	--[[
		MANTIS REAVER - a jade mantis, fast and relentless: crossed scythes that leave you bleeding, a winged pounce, and a spinning whirl of blades. A big, rare voxel creature: rigged and animated by
		Shared.Enemies.VoxelRigs.MantisReaver, fighting through ServerScriptService.Creatures.MantisReaver
		(on Creatures.VoxelMoves).
	]]
	MantisReaver = {
		asset = "MantisReaver",
		displayName = "Mantis Reaver",
		health = 300,
		movement = "Hop",
		trait = "MantisReaver",

		spawnBiomes = { "Plains" },
		spawnWeight = 0.12,
		packSize = NumberRange.new(1, 1),

		speed = 9,
		aggroRange = 60,
		giveUpRange = 100,
		despawnSeconds = 45,

		contactRange = 4.5,
		contactDamage = 5,
		contactInterval = 1.2,

		gravity = 120,
		jumpPower = 42,
		maxHopDistance = 7,
		maxHopSpeed = 12,
		groundedSeconds = 0.12,
		windupSeconds = 0.1,

		sizeVariance = 0.05,

		stepUpBlocks = 1,
		scanUpBlocks = 3,
		scanDownBlocks = 8,

		lungeRange = 0,
		lungeJumpPower = 50,
		lungeMaxDistance = 22,
		lungeMaxSpeed = 28,
		lungeWindup = 0.4,
		lungeDamage = 14,
		lungeCooldown = 99,

		hitFlash = "Highlight",
		burstColor = Color3.fromRGB(90, 200, 110),
	},

	--[[
		MOONMOTH MATRIARCH - a moth queen who calls down moonbeams, beats a gale of glittering dust, and dazzles with her eyespots. A big, rare voxel creature: rigged and animated by
		Shared.Enemies.VoxelRigs.MoonmothMatriarch, fighting through ServerScriptService.Creatures.MoonmothMatriarch
		(on Creatures.VoxelMoves).
	]]
	MoonmothMatriarch = {
		asset = "MoonmothMatriarch",
		displayName = "Moonmoth Matriarch",
		health = 280,
		movement = "Hop",
		trait = "MoonmothMatriarch",

		spawnBiomes = { "Hallow" },
		spawnWeight = 0.2,
		spawnTime = "Night",
		packSize = NumberRange.new(1, 1),

		speed = 7,
		aggroRange = 60,
		giveUpRange = 100,
		despawnSeconds = 45,

		contactRange = 4.5,
		contactDamage = 5,
		contactInterval = 1.2,

		gravity = 120,
		jumpPower = 42,
		maxHopDistance = 7,
		maxHopSpeed = 12,
		groundedSeconds = 0.12,
		windupSeconds = 0.1,

		sizeVariance = 0.05,

		stepUpBlocks = 1,
		scanUpBlocks = 3,
		scanDownBlocks = 8,

		lungeRange = 0,
		lungeJumpPower = 42,
		lungeMaxDistance = 8,
		lungeMaxSpeed = 12,
		lungeWindup = 0.35,
		lungeDamage = 5,
		lungeCooldown = 99,

		hitFlash = "Highlight",
		burstColor = Color3.fromRGB(190, 180, 240),
	},

	--[[
		SPOREKING - a mushroom titan: a two-fisted smash, a choking spore cloud, and spore pods lobbed from afar. A big, rare voxel creature: rigged and animated by
		Shared.Enemies.VoxelRigs.Sporeking, fighting through ServerScriptService.Creatures.Sporeking
		(on Creatures.VoxelMoves).
	]]
	Sporeking = {
		asset = "Sporeking",
		displayName = "Sporeking",
		health = 380,
		movement = "Hop",
		trait = "Sporeking",

		spawnBiomes = { "MushroomGrotto" },
		spawnWeight = 0.12,
		packSize = NumberRange.new(1, 1),

		speed = 5,
		aggroRange = 60,
		giveUpRange = 100,
		despawnSeconds = 45,

		contactRange = 4.5,
		contactDamage = 6,
		contactInterval = 1.2,

		gravity = 120,
		jumpPower = 42,
		maxHopDistance = 7,
		maxHopSpeed = 12,
		groundedSeconds = 0.12,
		windupSeconds = 0.1,

		sizeVariance = 0.05,

		stepUpBlocks = 1,
		scanUpBlocks = 3,
		scanDownBlocks = 8,

		lungeRange = 0,
		lungeJumpPower = 42,
		lungeMaxDistance = 8,
		lungeMaxSpeed = 12,
		lungeWindup = 0.35,
		lungeDamage = 6,
		lungeCooldown = 99,

		hitFlash = "Highlight",
		burstColor = Color3.fromRGB(200, 60, 60),
	},

	--[[
		RIMEWYRM DRAKE - a frost wyvern: a heavy bite, a sweeping frost breath that chills, a tail sweep and a leaping wingbeat that rains ice. A big, rare voxel creature: rigged and animated by
		Shared.Enemies.VoxelRigs.RimewyrmDrake, fighting through ServerScriptService.Creatures.RimewyrmDrake
		(on Creatures.VoxelMoves).
	]]
	RimewyrmDrake = {
		asset = "RimewyrmDrake",
		displayName = "Rimewyrm Drake",
		health = 450,
		movement = "Hop",
		trait = "RimewyrmDrake",

		spawnBiomes = { "GlacialRift", Snow = "Storm" },
		spawnWeight = 0.12,
		stormWeight = 5,
		packSize = NumberRange.new(1, 1),

		speed = 7,
		aggroRange = 60,
		giveUpRange = 100,
		despawnSeconds = 45,

		contactRange = 4.5,
		contactDamage = 7,
		contactInterval = 1.2,

		gravity = 120,
		jumpPower = 42,
		maxHopDistance = 7,
		maxHopSpeed = 12,
		groundedSeconds = 0.12,
		windupSeconds = 0.1,

		sizeVariance = 0.05,

		stepUpBlocks = 1,
		scanUpBlocks = 3,
		scanDownBlocks = 8,

		lungeRange = 0,
		lungeJumpPower = 42,
		lungeMaxDistance = 8,
		lungeMaxSpeed = 12,
		lungeWindup = 0.35,
		lungeDamage = 7,
		lungeCooldown = 99,

		hitFlash = "Highlight",
		burstColor = Color3.fromRGB(120, 170, 220),
	},

	--[[
		ABYSSAL KRAKEN - a hovering deep-sea horror: tentacle slams, a grab that hauls you in to its beak, and a blinding ink burst. A big, rare voxel creature: rigged and animated by
		Shared.Enemies.VoxelRigs.AbyssalKraken, fighting through ServerScriptService.Creatures.AbyssalKraken
		(on Creatures.VoxelMoves).
	]]
	AbyssalKraken = {
		asset = "AbyssalKraken",
		displayName = "Abyssal Kraken",
		health = 400,
		movement = "Hop",
		trait = "AbyssalKraken",

		spawnBiomes = { "Lakeland" },
		spawnWeight = 0.12,
		stormWeight = 4,
		packSize = NumberRange.new(1, 1),

		speed = 5.5,
		aggroRange = 60,
		giveUpRange = 100,
		despawnSeconds = 45,

		contactRange = 4.5,
		contactDamage = 6,
		contactInterval = 1.2,

		gravity = 120,
		jumpPower = 42,
		maxHopDistance = 7,
		maxHopSpeed = 12,
		groundedSeconds = 0.12,
		windupSeconds = 0.1,

		sizeVariance = 0.05,

		stepUpBlocks = 1,
		scanUpBlocks = 3,
		scanDownBlocks = 8,

		lungeRange = 0,
		lungeJumpPower = 42,
		lungeMaxDistance = 8,
		lungeMaxSpeed = 12,
		lungeWindup = 0.35,
		lungeDamage = 6,
		lungeCooldown = 99,

		hitFlash = "Highlight",
		burstColor = Color3.fromRGB(120, 80, 180),
	},

	--[[
		SHARDSTINGER - a crystal-backed scorpion: crushing pincers, a venomous sting, and crystals that erupt from the ground toward you. A big, rare voxel creature: rigged and animated by
		Shared.Enemies.VoxelRigs.Shardstinger, fighting through ServerScriptService.Creatures.Shardstinger
		(on Creatures.VoxelMoves).
	]]
	Shardstinger = {
		asset = "Shardstinger",
		displayName = "Shardstinger",
		health = 340,
		movement = "Hop",
		trait = "Shardstinger",

		spawnBiomes = { "PrismaticGeode", "Snow" },
		spawnWeight = 0.12,
		packSize = NumberRange.new(1, 1),

		speed = 8,
		aggroRange = 60,
		giveUpRange = 100,
		despawnSeconds = 45,

		contactRange = 4.5,
		contactDamage = 6,
		contactInterval = 1.2,

		gravity = 120,
		jumpPower = 42,
		maxHopDistance = 7,
		maxHopSpeed = 12,
		groundedSeconds = 0.12,
		windupSeconds = 0.1,

		sizeVariance = 0.05,

		stepUpBlocks = 1,
		scanUpBlocks = 3,
		scanDownBlocks = 8,

		lungeRange = 0,
		lungeJumpPower = 42,
		lungeMaxDistance = 8,
		lungeMaxSpeed = 12,
		lungeWindup = 0.35,
		lungeDamage = 6,
		lungeCooldown = 99,

		hitFlash = "Highlight",
		burstColor = Color3.fromRGB(170, 110, 240),
	},

	--[[
		GLOOMRIDER - a death knight on a skeletal warhorse: a ghost-fire lance charge, a sweeping lance and a rearing stomp that leaves the ground burning. A big, rare voxel creature: rigged and animated by
		Shared.Enemies.VoxelRigs.Gloomrider, fighting through ServerScriptService.Creatures.Gloomrider
		(on Creatures.VoxelMoves).
	]]
	Gloomrider = {
		asset = "Gloomrider",
		displayName = "Gloomrider",
		health = 380,
		movement = "Hop",
		trait = "Gloomrider",

		spawnBiomes = { "Crimson", "Corruption" },
		spawnWeight = 0.12,
		stormWeight = 3,
		packSize = NumberRange.new(1, 1),

		speed = 9,
		aggroRange = 60,
		giveUpRange = 100,
		despawnSeconds = 45,

		contactRange = 4.5,
		contactDamage = 7,
		contactInterval = 1.2,

		gravity = 120,
		jumpPower = 42,
		maxHopDistance = 7,
		maxHopSpeed = 12,
		groundedSeconds = 0.12,
		windupSeconds = 0.1,

		sizeVariance = 0.05,

		stepUpBlocks = 1,
		scanUpBlocks = 3,
		scanDownBlocks = 8,

		lungeRange = 0,
		lungeJumpPower = 42,
		lungeMaxDistance = 8,
		lungeMaxSpeed = 12,
		lungeWindup = 0.35,
		lungeDamage = 7,
		lungeCooldown = 99,

		hitFlash = "Highlight",
		burstColor = Color3.fromRGB(120, 240, 170),
	},

	--[[
		TEMPEST DJINN - a four-armed storm spirit: a hurled storm orb, lightning called onto marks, a four-fisted flurry and a cyclone that drags you in. A big, rare voxel creature: rigged and animated by
		Shared.Enemies.VoxelRigs.TempestDjinn, fighting through ServerScriptService.Creatures.TempestDjinn
		(on Creatures.VoxelMoves).
	]]
	TempestDjinn = {
		asset = "TempestDjinn",
		displayName = "Tempest Djinn",
		health = 360,
		movement = "Hop",
		trait = "TempestDjinn",

		spawnBiomes = { Desert = "Storm" },
		spawnWeight = 0.6,
		packSize = NumberRange.new(1, 1),

		speed = 7,
		aggroRange = 60,
		giveUpRange = 100,
		despawnSeconds = 45,

		contactRange = 4.5,
		contactDamage = 6,
		contactInterval = 1.2,

		gravity = 120,
		jumpPower = 42,
		maxHopDistance = 7,
		maxHopSpeed = 12,
		groundedSeconds = 0.12,
		windupSeconds = 0.1,

		sizeVariance = 0.05,

		stepUpBlocks = 1,
		scanUpBlocks = 3,
		scanDownBlocks = 8,

		lungeRange = 0,
		lungeJumpPower = 42,
		lungeMaxDistance = 8,
		lungeMaxSpeed = 12,
		lungeWindup = 0.35,
		lungeDamage = 6,
		lungeCooldown = 99,

		hitFlash = "Highlight",
		burstColor = Color3.fromRGB(110, 170, 240),
	},
	--[[
		GOREHOUND - a skinless pack hound of the Crimson: a bleeding bite, a leaping pounce and a howl that makes the pack hit harder.
		A voxel creature (assets/voxel-enemies): rigged and animated by
		Shared.Enemies.VoxelRigs.Gorehound, fighting through
		ServerScriptService.Creatures.Gorehound (on Creatures.VoxelMoves).
	]]
	Gorehound = {
		asset = "Gorehound",
		displayName = "Gorehound",
		health = 60,
		movement = "Hop",
		trait = "Gorehound",

		spawnBiomes = { "Crimson" },
		spawnWeight = 0.8,
		stormWeight = 1.5,
		packSize = NumberRange.new(2, 3),

		speed = 13,
		aggroRange = 60,
		giveUpRange = 100,
		despawnSeconds = 45,

		contactRange = 4,
		contactDamage = 6,
		contactInterval = 1.2,

		gravity = 120,
		jumpPower = 42,
		maxHopDistance = 7,
		maxHopSpeed = 12,
		groundedSeconds = 0.12,
		windupSeconds = 0.1,

		sizeVariance = 0.06,

		stepUpBlocks = 1,
		scanUpBlocks = 3,
		scanDownBlocks = 8,

		lungeRange = 0,
		lungeJumpPower = 48,
		lungeMaxDistance = 16,
		lungeMaxSpeed = 28,
		lungeWindup = 0.35,
		lungeDamage = 10,
		lungeCooldown = 99,

		hitFlash = "Highlight",
		burstColor = Color3.fromRGB(255, 70, 70),
	},

	--[[
		CRIMSON THRALL - a hooded husk with whip tendrils for arms: a cracking lash, a hook that reels you in to be bitten, and a frenzy of cracks.
		A voxel creature (assets/voxel-enemies): rigged and animated by
		Shared.Enemies.VoxelRigs.CrimsonThrall, fighting through
		ServerScriptService.Creatures.CrimsonThrall (on Creatures.VoxelMoves).
	]]
	CrimsonThrall = {
		asset = "CrimsonThrall",
		displayName = "Crimson Thrall",
		health = 80,
		movement = "Hop",
		trait = "CrimsonThrall",

		spawnBiomes = { "Crimson" },
		spawnWeight = 0.6,
		packSize = NumberRange.new(1, 2),

		speed = 8,
		aggroRange = 60,
		giveUpRange = 100,
		despawnSeconds = 45,

		contactRange = 4,
		contactDamage = 7,
		contactInterval = 1.2,

		gravity = 120,
		jumpPower = 42,
		maxHopDistance = 7,
		maxHopSpeed = 12,
		groundedSeconds = 0.12,
		windupSeconds = 0.1,

		sizeVariance = 0.06,

		stepUpBlocks = 1,
		scanUpBlocks = 3,
		scanDownBlocks = 8,

		lungeRange = 0,
		lungeJumpPower = 42,
		lungeMaxDistance = 8,
		lungeMaxSpeed = 12,
		lungeWindup = 0.35,
		lungeDamage = 7,
		lungeCooldown = 99,

		hitFlash = "Highlight",
		burstColor = Color3.fromRGB(255, 80, 90),
	},

	--[[
		HEARTBEAST - a rare flesh golem with a burning heart in its open chest: an overhead fist slam, a backhand, and a heart pulse that heals the Crimson round it. Comes out more in blood rain.
		A voxel creature (assets/voxel-enemies): rigged and animated by
		Shared.Enemies.VoxelRigs.Heartbeast, fighting through
		ServerScriptService.Creatures.Heartbeast (on Creatures.VoxelMoves).
	]]
	Heartbeast = {
		asset = "Heartbeast",
		displayName = "Heartbeast",
		health = 300,
		movement = "Hop",
		trait = "Heartbeast",

		spawnBiomes = { "Crimson" },
		spawnWeight = 0.15,
		stormWeight = 3,
		packSize = NumberRange.new(1, 1),

		speed = 7,
		aggroRange = 60,
		giveUpRange = 100,
		despawnSeconds = 45,

		contactRange = 4,
		contactDamage = 9,
		contactInterval = 1.2,

		gravity = 120,
		jumpPower = 42,
		maxHopDistance = 7,
		maxHopSpeed = 12,
		groundedSeconds = 0.12,
		windupSeconds = 0.1,

		sizeVariance = 0.06,

		stepUpBlocks = 1,
		scanUpBlocks = 3,
		scanDownBlocks = 8,

		lungeRange = 0,
		lungeJumpPower = 42,
		lungeMaxDistance = 8,
		lungeMaxSpeed = 12,
		lungeWindup = 0.35,
		lungeDamage = 9,
		lungeCooldown = 99,

		hitFlash = "Highlight",
		burstColor = Color3.fromRGB(255, 60, 80),
	},

	--[[
		RIMEBACK YETI - a shaggy Tundra ape: it lobs snow boulders, pounds its chest and slams up a ring of ice spikes, and rakes up close.
		A voxel creature (assets/voxel-enemies): rigged and animated by
		Shared.Enemies.VoxelRigs.RimebackYeti, fighting through
		ServerScriptService.Creatures.RimebackYeti (on Creatures.VoxelMoves).
	]]
	RimebackYeti = {
		asset = "RimebackYeti",
		displayName = "Rimeback Yeti",
		health = 150,
		movement = "Hop",
		trait = "RimebackYeti",

		spawnBiomes = { "Snow", GlacialRift = { weight = 0.3 } },
		spawnWeight = 0.5,
		packSize = NumberRange.new(1, 1),

		speed = 9,
		aggroRange = 60,
		giveUpRange = 100,
		despawnSeconds = 45,

		contactRange = 4,
		contactDamage = 8,
		contactInterval = 1.2,

		gravity = 120,
		jumpPower = 42,
		maxHopDistance = 7,
		maxHopSpeed = 12,
		groundedSeconds = 0.12,
		windupSeconds = 0.1,

		sizeVariance = 0.06,

		stepUpBlocks = 1,
		scanUpBlocks = 3,
		scanDownBlocks = 8,

		lungeRange = 0,
		lungeJumpPower = 42,
		lungeMaxDistance = 8,
		lungeMaxSpeed = 12,
		lungeWindup = 0.35,
		lungeDamage = 8,
		lungeCooldown = 99,

		hitFlash = "Highlight",
		burstColor = Color3.fromRGB(200, 240, 255),
	},

	--[[
		BLIZZARD WRAITH - a hovering snow spirit that only walks in a Tundra blizzard: ice spears, a freezing gust, and a blink to your back.
		A voxel creature (assets/voxel-enemies): rigged and animated by
		Shared.Enemies.VoxelRigs.BlizzardWraith, fighting through
		ServerScriptService.Creatures.BlizzardWraith (on Creatures.VoxelMoves).
	]]
	BlizzardWraith = {
		asset = "BlizzardWraith",
		displayName = "Blizzard Wraith",
		health = 85,
		movement = "Hop",
		trait = "BlizzardWraith",

		spawnBiomes = { Snow = "Storm" },
		spawnWeight = 0.9,
		packSize = NumberRange.new(1, 2),

		speed = 9,
		aggroRange = 60,
		giveUpRange = 100,
		despawnSeconds = 45,

		contactRange = 4,
		contactDamage = 7,
		contactInterval = 1.2,

		gravity = 120,
		jumpPower = 42,
		maxHopDistance = 7,
		maxHopSpeed = 12,
		groundedSeconds = 0.12,
		windupSeconds = 0.1,

		sizeVariance = 0.06,

		stepUpBlocks = 1,
		scanUpBlocks = 3,
		scanDownBlocks = 8,

		lungeRange = 0,
		lungeJumpPower = 42,
		lungeMaxDistance = 8,
		lungeMaxSpeed = 12,
		lungeWindup = 0.35,
		lungeDamage = 7,
		lungeCooldown = 99,

		hitFlash = "Highlight",
		burstColor = Color3.fromRGB(170, 230, 255),
	},

	--[[
		BILE TOAD - a bloated Corruption toad: spit that leaves a burning pool, a tongue that reels you in, and a belly-flop. More of them in blight rain.
		A voxel creature (assets/voxel-enemies): rigged and animated by
		Shared.Enemies.VoxelRigs.BileToad, fighting through
		ServerScriptService.Creatures.BileToad (on Creatures.VoxelMoves).
	]]
	BileToad = {
		asset = "BileToad",
		displayName = "Bile Toad",
		health = 55,
		movement = "Hop",
		trait = "BileToad",

		spawnBiomes = { "Corruption" },
		spawnWeight = 0.7,
		stormWeight = 2,
		packSize = NumberRange.new(1, 3),

		speed = 7,
		aggroRange = 60,
		giveUpRange = 100,
		despawnSeconds = 45,

		contactRange = 4,
		contactDamage = 6,
		contactInterval = 1.2,

		gravity = 120,
		jumpPower = 42,
		maxHopDistance = 7,
		maxHopSpeed = 12,
		groundedSeconds = 0.12,
		windupSeconds = 0.1,

		sizeVariance = 0.06,

		stepUpBlocks = 1,
		scanUpBlocks = 3,
		scanDownBlocks = 8,

		lungeRange = 0,
		lungeJumpPower = 42,
		lungeMaxDistance = 8,
		lungeMaxSpeed = 12,
		lungeWindup = 0.35,
		lungeDamage = 6,
		lungeCooldown = 99,

		hitFlash = "Highlight",
		burstColor = Color3.fromRGB(170, 255, 70),
	},

	--[[
		BLIGHT CULTIST - a masked Corruption caster that keeps its distance: curse bolts, a marked eruption under your feet, and zombie rats raised at its side.
		A voxel creature (assets/voxel-enemies): rigged and animated by
		Shared.Enemies.VoxelRigs.BlightCultist, fighting through
		ServerScriptService.Creatures.BlightCultist (on Creatures.VoxelMoves).
	]]
	BlightCultist = {
		asset = "BlightCultist",
		displayName = "Blight Cultist",
		health = 70,
		movement = "Hop",
		trait = "BlightCultist",

		spawnBiomes = { "Corruption" },
		spawnWeight = 0.5,
		packSize = NumberRange.new(1, 2),

		speed = 8,
		aggroRange = 60,
		giveUpRange = 100,
		despawnSeconds = 45,

		contactRange = 4,
		contactDamage = 5,
		contactInterval = 1.2,

		gravity = 120,
		jumpPower = 42,
		maxHopDistance = 7,
		maxHopSpeed = 12,
		groundedSeconds = 0.12,
		windupSeconds = 0.1,

		sizeVariance = 0.06,

		stepUpBlocks = 1,
		scanUpBlocks = 3,
		scanDownBlocks = 8,

		lungeRange = 0,
		lungeJumpPower = 42,
		lungeMaxDistance = 8,
		lungeMaxSpeed = 12,
		lungeWindup = 0.35,
		lungeDamage = 5,
		lungeCooldown = 99,

		hitFlash = "Highlight",
		burstColor = Color3.fromRGB(200, 100, 255),
	},

	--[[
		STARHORN UNICORN - the Hallow's horse, out by day: a horn charge trailing rainbow, a rearing prism stomp, and stars thrown from the horn.
		A voxel creature (assets/voxel-enemies): rigged and animated by
		Shared.Enemies.VoxelRigs.StarhornUnicorn, fighting through
		ServerScriptService.Creatures.StarhornUnicorn (on Creatures.VoxelMoves).
	]]
	StarhornUnicorn = {
		asset = "StarhornUnicorn",
		displayName = "Starhorn Unicorn",
		health = 140,
		movement = "Hop",
		trait = "StarhornUnicorn",

		spawnBiomes = { "Hallow" },
		spawnWeight = 0.45,
		spawnTime = "Day",
		packSize = NumberRange.new(1, 2),

		speed = 11,
		aggroRange = 60,
		giveUpRange = 100,
		despawnSeconds = 45,

		contactRange = 4,
		contactDamage = 8,
		contactInterval = 1.2,

		gravity = 120,
		jumpPower = 42,
		maxHopDistance = 7,
		maxHopSpeed = 12,
		groundedSeconds = 0.12,
		windupSeconds = 0.1,

		sizeVariance = 0.06,

		stepUpBlocks = 1,
		scanUpBlocks = 3,
		scanDownBlocks = 8,

		lungeRange = 0,
		lungeJumpPower = 42,
		lungeMaxDistance = 8,
		lungeMaxSpeed = 12,
		lungeWindup = 0.35,
		lungeDamage = 8,
		lungeCooldown = 99,

		hitFlash = "Highlight",
		burstColor = Color3.fromRGB(255, 200, 245),
	},

	--[[
		VOLTAIL EEL - a storm eel that only crawls out of the lakes when it rains: a shocking bite, a ring of lightning, and the storm called down onto you.
		A voxel creature (assets/voxel-enemies): rigged and animated by
		Shared.Enemies.VoxelRigs.VoltailEel, fighting through
		ServerScriptService.Creatures.VoltailEel (on Creatures.VoxelMoves).
	]]
	VoltailEel = {
		asset = "VoltailEel",
		displayName = "Voltail Eel",
		health = 110,
		movement = "Hop",
		trait = "VoltailEel",

		spawnBiomes = { Lakeland = "Storm" },
		spawnWeight = 0.9,
		packSize = NumberRange.new(1, 1),

		speed = 10,
		aggroRange = 60,
		giveUpRange = 100,
		despawnSeconds = 45,

		contactRange = 4,
		contactDamage = 8,
		contactInterval = 1.2,

		gravity = 120,
		jumpPower = 42,
		maxHopDistance = 7,
		maxHopSpeed = 12,
		groundedSeconds = 0.12,
		windupSeconds = 0.1,

		sizeVariance = 0.06,

		stepUpBlocks = 1,
		scanUpBlocks = 3,
		scanDownBlocks = 8,

		lungeRange = 0,
		lungeJumpPower = 42,
		lungeMaxDistance = 8,
		lungeMaxSpeed = 12,
		lungeWindup = 0.35,
		lungeDamage = 8,
		lungeCooldown = 99,

		hitFlash = "Highlight",
		burstColor = Color3.fromRGB(255, 240, 90),
	},

	--[[
		ROCKJAW MOLE - a giant cave mole: it tunnels under you and erupts, rakes with its shovel claws, and flings rocks.
		A voxel creature (assets/voxel-enemies): rigged and animated by
		Shared.Enemies.VoxelRigs.RockjawMole, fighting through
		ServerScriptService.Creatures.RockjawMole (on Creatures.VoxelMoves).
	]]
	RockjawMole = {
		asset = "RockjawMole",
		displayName = "Rockjaw Mole",
		health = 130,
		movement = "Hop",
		trait = "RockjawMole",

		spawnBiomes = { "Caves", LushHollow = { weight = 0.4 } },
		spawnWeight = 0.5,
		packSize = NumberRange.new(1, 1),

		speed = 7,
		aggroRange = 60,
		giveUpRange = 100,
		despawnSeconds = 45,

		contactRange = 4,
		contactDamage = 7,
		contactInterval = 1.2,

		gravity = 120,
		jumpPower = 42,
		maxHopDistance = 7,
		maxHopSpeed = 12,
		groundedSeconds = 0.12,
		windupSeconds = 0.1,

		sizeVariance = 0.06,

		stepUpBlocks = 1,
		scanUpBlocks = 3,
		scanDownBlocks = 8,

		lungeRange = 0,
		lungeJumpPower = 42,
		lungeMaxDistance = 8,
		lungeMaxSpeed = 12,
		lungeWindup = 0.35,
		lungeDamage = 7,
		lungeCooldown = 99,

		hitFlash = "Highlight",
		burstColor = Color3.fromRGB(200, 170, 120),
	},

	--[[
		SHROOMLING - a walking glowcap of the Glowshroom Grotto: a cap headbutt and a puff of poison spores.
		A voxel creature (assets/voxel-enemies, second batch 2026-11-20):
		rigged and animated by Shared.Enemies.VoxelRigs.Shroomling, fighting through
		ServerScriptService.Creatures.Shroomling (on Creatures.VoxelMoves builders).
	]]
	Shroomling = {
		asset = "Shroomling",
		displayName = "Shroomling",
		health = 45,
		movement = "Hop",
		trait = "Shroomling",

		spawnBiomes = { "MushroomGrotto" },
		spawnWeight = 0.9,
		packSize = NumberRange.new(2, 3),

		speed = 7,
		aggroRange = 60,
		giveUpRange = 100,
		despawnSeconds = 45,

		contactRange = 4,
		contactDamage = 5,
		contactInterval = 1.2,

		gravity = 120,
		jumpPower = 42,
		maxHopDistance = 7,
		maxHopSpeed = 12,
		groundedSeconds = 0.12,
		windupSeconds = 0.1,

		sizeVariance = 0.06,

		stepUpBlocks = 1,
		scanUpBlocks = 3,
		scanDownBlocks = 8,

		lungeRange = 0,
		lungeJumpPower = 42,
		lungeMaxDistance = 8,
		lungeMaxSpeed = 12,
		lungeWindup = 0.35,
		lungeDamage = 5,
		lungeCooldown = 99,

		hitFlash = "Highlight",
		burstColor = Color3.fromRGB(120, 210, 255),
	},

	--[[
		MAGMA SALAMANDER - a lava lizard: fire breath, a tail whip, and spat magma that leaves a burning pool.
		A voxel creature (assets/voxel-enemies, second batch 2026-11-20):
		rigged and animated by Shared.Enemies.VoxelRigs.MagmaSalamander, fighting through
		ServerScriptService.Creatures.MagmaSalamander (on Creatures.VoxelMoves builders).
	]]
	MagmaSalamander = {
		asset = "MagmaSalamander",
		displayName = "Magma Salamander",
		health = 120,
		movement = "Hop",
		trait = "MagmaSalamander",

		spawnBiomes = { "MagmaDepths" },
		spawnWeight = 0.7,
		packSize = NumberRange.new(1, 1),

		speed = 8,
		aggroRange = 60,
		giveUpRange = 100,
		despawnSeconds = 45,

		contactRange = 4,
		contactDamage = 8,
		contactInterval = 1.2,

		gravity = 120,
		jumpPower = 42,
		maxHopDistance = 7,
		maxHopSpeed = 12,
		groundedSeconds = 0.12,
		windupSeconds = 0.1,

		sizeVariance = 0.06,

		stepUpBlocks = 1,
		scanUpBlocks = 3,
		scanDownBlocks = 8,

		lungeRange = 0,
		lungeJumpPower = 42,
		lungeMaxDistance = 8,
		lungeMaxSpeed = 12,
		lungeWindup = 0.35,
		lungeDamage = 8,
		lungeCooldown = 99,

		hitFlash = "Highlight",
		burstColor = Color3.fromRGB(255, 140, 40),
	},

	--[[
		EMBER IMP - a small winged imp that hangs back throwing fireballs and hops in to claw.
		A voxel creature (assets/voxel-enemies, second batch 2026-11-20):
		rigged and animated by Shared.Enemies.VoxelRigs.EmberImp, fighting through
		ServerScriptService.Creatures.EmberImp (on Creatures.VoxelMoves builders).
	]]
	EmberImp = {
		asset = "EmberImp",
		displayName = "Ember Imp",
		health = 45,
		movement = "Hop",
		trait = "EmberImp",

		spawnBiomes = { "MagmaDepths" },
		spawnWeight = 0.8,
		packSize = NumberRange.new(2, 3),

		speed = 10,
		aggroRange = 60,
		giveUpRange = 100,
		despawnSeconds = 45,

		contactRange = 4,
		contactDamage = 5,
		contactInterval = 1.2,

		gravity = 120,
		jumpPower = 42,
		maxHopDistance = 7,
		maxHopSpeed = 12,
		groundedSeconds = 0.12,
		windupSeconds = 0.1,

		sizeVariance = 0.06,

		stepUpBlocks = 1,
		scanUpBlocks = 3,
		scanDownBlocks = 8,

		lungeRange = 0,
		lungeJumpPower = 42,
		lungeMaxDistance = 8,
		lungeMaxSpeed = 12,
		lungeWindup = 0.35,
		lungeDamage = 5,
		lungeCooldown = 99,

		hitFlash = "Highlight",
		burstColor = Color3.fromRGB(255, 120, 50),
	},

	--[[
		GEODE GOLEM - a crystal-cored stone golem: a slam that erupts crystals, a thrown crystal shard, a punch.
		A voxel creature (assets/voxel-enemies, second batch 2026-11-20):
		rigged and animated by Shared.Enemies.VoxelRigs.GeodeGolem, fighting through
		ServerScriptService.Creatures.GeodeGolem (on Creatures.VoxelMoves builders).
	]]
	GeodeGolem = {
		asset = "GeodeGolem",
		displayName = "Geode Golem",
		health = 220,
		movement = "Hop",
		trait = "GeodeGolem",

		spawnBiomes = { "PrismaticGeode" },
		spawnWeight = 0.7,
		packSize = NumberRange.new(1, 1),

		speed = 7,
		aggroRange = 60,
		giveUpRange = 100,
		despawnSeconds = 45,

		contactRange = 4,
		contactDamage = 9,
		contactInterval = 1.2,

		gravity = 120,
		jumpPower = 42,
		maxHopDistance = 7,
		maxHopSpeed = 12,
		groundedSeconds = 0.12,
		windupSeconds = 0.1,

		sizeVariance = 0.06,

		stepUpBlocks = 1,
		scanUpBlocks = 3,
		scanDownBlocks = 8,

		lungeRange = 0,
		lungeJumpPower = 42,
		lungeMaxDistance = 8,
		lungeMaxSpeed = 12,
		lungeWindup = 0.35,
		lungeDamage = 9,
		lungeCooldown = 99,

		hitFlash = "Highlight",
		burstColor = Color3.fromRGB(200, 140, 255),
	},

	--[[
		PRISM BEETLE - a crystal-shelled beetle: a rolling charge, a horn toss and a shell flash.
		A voxel creature (assets/voxel-enemies, second batch 2026-11-20):
		rigged and animated by Shared.Enemies.VoxelRigs.PrismBeetle, fighting through
		ServerScriptService.Creatures.PrismBeetle (on Creatures.VoxelMoves builders).
	]]
	PrismBeetle = {
		asset = "PrismBeetle",
		displayName = "Prism Beetle",
		health = 70,
		movement = "Hop",
		trait = "PrismBeetle",

		spawnBiomes = { "PrismaticGeode" },
		spawnWeight = 0.8,
		packSize = NumberRange.new(1, 2),

		speed = 9,
		aggroRange = 60,
		giveUpRange = 100,
		despawnSeconds = 45,

		contactRange = 4,
		contactDamage = 6,
		contactInterval = 1.2,

		gravity = 120,
		jumpPower = 42,
		maxHopDistance = 7,
		maxHopSpeed = 12,
		groundedSeconds = 0.12,
		windupSeconds = 0.1,

		sizeVariance = 0.06,

		stepUpBlocks = 1,
		scanUpBlocks = 3,
		scanDownBlocks = 8,

		lungeRange = 0,
		lungeJumpPower = 42,
		lungeMaxDistance = 8,
		lungeMaxSpeed = 12,
		lungeWindup = 0.35,
		lungeDamage = 6,
		lungeCooldown = 99,

		hitFlash = "Highlight",
		burstColor = Color3.fromRGB(220, 180, 255),
	},

	--[[
		ASTRAL STALKER - a starry panther of Starfall Hollow: it blinks behind you, pounces, and bursts stars.
		A voxel creature (assets/voxel-enemies, second batch 2026-11-20):
		rigged and animated by Shared.Enemies.VoxelRigs.AstralStalker, fighting through
		ServerScriptService.Creatures.AstralStalker (on Creatures.VoxelMoves builders).
	]]
	AstralStalker = {
		asset = "AstralStalker",
		displayName = "Astral Stalker",
		health = 120,
		movement = "Hop",
		trait = "AstralStalker",

		spawnBiomes = { "StarfallHollow" },
		spawnWeight = 1,
		packSize = NumberRange.new(1, 1),

		speed = 12,
		aggroRange = 60,
		giveUpRange = 100,
		despawnSeconds = 45,

		contactRange = 4,
		contactDamage = 7,
		contactInterval = 1.2,

		gravity = 120,
		jumpPower = 42,
		maxHopDistance = 7,
		maxHopSpeed = 12,
		groundedSeconds = 0.12,
		windupSeconds = 0.1,

		sizeVariance = 0.06,

		stepUpBlocks = 1,
		scanUpBlocks = 3,
		scanDownBlocks = 8,

		lungeRange = 0,
		lungeJumpPower = 48,
		lungeMaxDistance = 16,
		lungeMaxSpeed = 28,
		lungeWindup = 0.35,
		lungeDamage = 10,
		lungeCooldown = 99,

		hitFlash = "Highlight",
		burstColor = Color3.fromRGB(150, 160, 255),
	},

	--[[
		STARSEER - the rare one-eyed watcher of Starfall Hollow: called meteors, an eye beam, and a gravity well.
		A voxel creature (assets/voxel-enemies, second batch 2026-11-20):
		rigged and animated by Shared.Enemies.VoxelRigs.Starseer, fighting through
		ServerScriptService.Creatures.Starseer (on Creatures.VoxelMoves builders).
	]]
	Starseer = {
		asset = "Starseer",
		displayName = "Starseer",
		health = 280,
		movement = "Hop",
		trait = "Starseer",

		spawnBiomes = { "StarfallHollow" },
		spawnWeight = 0.15,
		packSize = NumberRange.new(1, 1),

		speed = 7,
		aggroRange = 60,
		giveUpRange = 100,
		despawnSeconds = 45,

		contactRange = 4,
		contactDamage = 6,
		contactInterval = 1.2,

		gravity = 120,
		jumpPower = 42,
		maxHopDistance = 7,
		maxHopSpeed = 12,
		groundedSeconds = 0.12,
		windupSeconds = 0.1,

		sizeVariance = 0.06,

		stepUpBlocks = 1,
		scanUpBlocks = 3,
		scanDownBlocks = 8,

		lungeRange = 0,
		lungeJumpPower = 42,
		lungeMaxDistance = 8,
		lungeMaxSpeed = 12,
		lungeWindup = 0.35,
		lungeDamage = 6,
		lungeCooldown = 99,

		hitFlash = "Highlight",
		burstColor = Color3.fromRGB(255, 240, 180),
	},

	--[[
		VINE LURKER - a carnivorous flytrap on roots: a snapping trap, a thorned vine that reels you in, spat thorns.
		A voxel creature (assets/voxel-enemies, second batch 2026-11-20):
		rigged and animated by Shared.Enemies.VoxelRigs.VineLurker, fighting through
		ServerScriptService.Creatures.VineLurker (on Creatures.VoxelMoves builders).
	]]
	VineLurker = {
		asset = "VineLurker",
		displayName = "Vine Lurker",
		health = 90,
		movement = "Hop",
		trait = "VineLurker",

		spawnBiomes = { "LushHollow" },
		spawnWeight = 0.8,
		packSize = NumberRange.new(1, 1),

		speed = 3,
		aggroRange = 60,
		giveUpRange = 100,
		despawnSeconds = 45,

		contactRange = 4,
		contactDamage = 6,
		contactInterval = 1.2,

		gravity = 120,
		jumpPower = 42,
		maxHopDistance = 7,
		maxHopSpeed = 12,
		groundedSeconds = 0.12,
		windupSeconds = 0.1,

		sizeVariance = 0.06,

		stepUpBlocks = 1,
		scanUpBlocks = 3,
		scanDownBlocks = 8,

		lungeRange = 0,
		lungeJumpPower = 42,
		lungeMaxDistance = 8,
		lungeMaxSpeed = 12,
		lungeWindup = 0.35,
		lungeDamage = 6,
		lungeCooldown = 99,

		hitFlash = "Highlight",
		burstColor = Color3.fromRGB(120, 220, 100),
	},

	--[[
		MOSS TORTOISE - a huge slow tortoise: a shell spin (hard to hurt while spinning), a stomp, a bite.
		A voxel creature (assets/voxel-enemies, second batch 2026-11-20):
		rigged and animated by Shared.Enemies.VoxelRigs.MossTortoise, fighting through
		ServerScriptService.Creatures.MossTortoise (on Creatures.VoxelMoves builders).
	]]
	MossTortoise = {
		asset = "MossTortoise",
		displayName = "Moss Tortoise",
		health = 200,
		movement = "Hop",
		trait = "MossTortoise",

		spawnBiomes = { "LushHollow" },
		spawnWeight = 0.4,
		packSize = NumberRange.new(1, 1),

		speed = 4,
		aggroRange = 60,
		giveUpRange = 100,
		despawnSeconds = 45,

		contactRange = 4,
		contactDamage = 8,
		contactInterval = 1.2,

		gravity = 120,
		jumpPower = 42,
		maxHopDistance = 7,
		maxHopSpeed = 12,
		groundedSeconds = 0.12,
		windupSeconds = 0.1,

		sizeVariance = 0.06,

		stepUpBlocks = 1,
		scanUpBlocks = 3,
		scanDownBlocks = 8,

		lungeRange = 0,
		lungeJumpPower = 42,
		lungeMaxDistance = 8,
		lungeMaxSpeed = 12,
		lungeWindup = 0.35,
		lungeDamage = 8,
		lungeCooldown = 99,

		hitFlash = "Highlight",
		burstColor = Color3.fromRGB(140, 210, 110),
	},

	--[[
		GLACIER CRAB - an ice-shelled crab: a claw pinch, a freezing spray and an ice-spike slam.
		A voxel creature (assets/voxel-enemies, second batch 2026-11-20):
		rigged and animated by Shared.Enemies.VoxelRigs.GlacierCrab, fighting through
		ServerScriptService.Creatures.GlacierCrab (on Creatures.VoxelMoves builders).
	]]
	GlacierCrab = {
		asset = "GlacierCrab",
		displayName = "Glacier Crab",
		health = 100,
		movement = "Hop",
		trait = "GlacierCrab",

		spawnBiomes = { "GlacialRift" },
		spawnWeight = 0.8,
		packSize = NumberRange.new(1, 2),

		speed = 7,
		aggroRange = 60,
		giveUpRange = 100,
		despawnSeconds = 45,

		contactRange = 4,
		contactDamage = 7,
		contactInterval = 1.2,

		gravity = 120,
		jumpPower = 42,
		maxHopDistance = 7,
		maxHopSpeed = 12,
		groundedSeconds = 0.12,
		windupSeconds = 0.1,

		sizeVariance = 0.06,

		stepUpBlocks = 1,
		scanUpBlocks = 3,
		scanDownBlocks = 8,

		lungeRange = 0,
		lungeJumpPower = 42,
		lungeMaxDistance = 8,
		lungeMaxSpeed = 12,
		lungeWindup = 0.35,
		lungeDamage = 7,
		lungeCooldown = 99,

		hitFlash = "Highlight",
		burstColor = Color3.fromRGB(180, 230, 255),
	},

	--[[
		LANTERN ANGLER - a cave angler on stubby legs: a dazzling lure flash, a huge bite and a leaping lunge.
		A voxel creature (assets/voxel-enemies, second batch 2026-11-20):
		rigged and animated by Shared.Enemies.VoxelRigs.LanternAngler, fighting through
		ServerScriptService.Creatures.LanternAngler (on Creatures.VoxelMoves builders).
	]]
	LanternAngler = {
		asset = "LanternAngler",
		displayName = "Lantern Angler",
		health = 80,
		movement = "Hop",
		trait = "LanternAngler",

		spawnBiomes = { "Caves", MushroomGrotto = { weight = 0.3 } },
		spawnWeight = 0.6,
		packSize = NumberRange.new(1, 1),

		speed = 7,
		aggroRange = 60,
		giveUpRange = 100,
		despawnSeconds = 45,

		contactRange = 4,
		contactDamage = 7,
		contactInterval = 1.2,

		gravity = 120,
		jumpPower = 42,
		maxHopDistance = 7,
		maxHopSpeed = 12,
		groundedSeconds = 0.12,
		windupSeconds = 0.1,

		sizeVariance = 0.06,

		stepUpBlocks = 1,
		scanUpBlocks = 3,
		scanDownBlocks = 8,

		lungeRange = 0,
		lungeJumpPower = 48,
		lungeMaxDistance = 16,
		lungeMaxSpeed = 28,
		lungeWindup = 0.35,
		lungeDamage = 9,
		lungeCooldown = 99,

		hitFlash = "Highlight",
		burstColor = Color3.fromRGB(255, 240, 160),
	},

	--[[
		SCARECROW - walks the Plains at night: a reaping sickle, a flock of crows, a burning straw flare.
		A voxel creature (assets/voxel-enemies, second batch 2026-11-20):
		rigged and animated by Shared.Enemies.VoxelRigs.Scarecrow, fighting through
		ServerScriptService.Creatures.Scarecrow (on Creatures.VoxelMoves builders).
	]]
	Scarecrow = {
		asset = "Scarecrow",
		displayName = "Scarecrow",
		health = 90,
		movement = "Hop",
		trait = "Scarecrow",

		spawnBiomes = { Plains = "Night" },
		spawnWeight = 0.5,
		packSize = NumberRange.new(1, 1),

		speed = 7,
		aggroRange = 60,
		giveUpRange = 100,
		despawnSeconds = 45,

		contactRange = 4,
		contactDamage = 7,
		contactInterval = 1.2,

		gravity = 120,
		jumpPower = 42,
		maxHopDistance = 7,
		maxHopSpeed = 12,
		groundedSeconds = 0.12,
		windupSeconds = 0.1,

		sizeVariance = 0.06,

		stepUpBlocks = 1,
		scanUpBlocks = 3,
		scanDownBlocks = 8,

		lungeRange = 0,
		lungeJumpPower = 42,
		lungeMaxDistance = 8,
		lungeMaxSpeed = 12,
		lungeWindup = 0.35,
		lungeDamage = 7,
		lungeCooldown = 99,

		hitFlash = "Highlight",
		burstColor = Color3.fromRGB(255, 170, 60),
	},

	--[[
		GOBLIN - wiry Plains goblins that roam in packs by day, a Goblin Bomber and sometimes a Goblin Ogre with them, and guard goblin camps.
		A voxel creature (assets/voxel-enemies, overworld set 2026-11-24): a
		solid-mesh rig animated by Shared.Enemies.VoxelRigs (see its trait for
		which), fighting through ServerScriptService.Creatures.Goblin.
	]]
	Goblin = {
		asset = "Goblin",
		displayName = "Goblin",
		health = 40,
		movement = "Hop",
		trait = "Goblin",

		spawnBiomes = { Plains = "Day" },
		spawnWeight = 0.9,
		packSize = NumberRange.new(3, 5),
		escort = { { name = "GoblinBomber", chance = 0.6 }, { name = "GoblinOgre", chance = 0.3 } },

		speed = 10,
		aggroRange = 60,
		giveUpRange = 100,
		despawnSeconds = 45,

		contactRange = 3.5,
		contactDamage = 4,
		contactInterval = 1.2,

		gravity = 120,
		jumpPower = 40,
		maxHopDistance = 7,
		maxHopSpeed = 12,
		groundedSeconds = 0.12,
		windupSeconds = 0.1,

		sizeVariance = 0.08,

		stepUpBlocks = 1,
		scanUpBlocks = 3,
		scanDownBlocks = 8,

		lungeRange = 0,
		lungeJumpPower = 40,
		lungeMaxDistance = 8,
		lungeMaxSpeed = 12,
		lungeWindup = 0.35,
		lungeDamage = 5,
		lungeCooldown = 99,

		hitFlash = "Highlight",
		burstColor = Color3.fromRGB(200, 120, 60),
	},

	--[[
		GOBLIN BOMBER - the goblin pack's thrower, lobbing lit bombs from a distance. Comes with goblin packs and camps only.
		A voxel creature (assets/voxel-enemies, overworld set 2026-11-24): a
		solid-mesh rig animated by Shared.Enemies.VoxelRigs (see its trait for
		which), fighting through ServerScriptService.Creatures.GoblinBomber.
	]]
	GoblinBomber = {
		asset = "GoblinBomber",
		displayName = "Goblin Bomber",
		health = 32,
		movement = "Hop",
		trait = "GoblinBomber",

		-- Never alone: it comes with a pack (EnemyConfig `escort`) or guards a camp.
		packSize = NumberRange.new(1, 1),

		speed = 9,
		aggroRange = 60,
		giveUpRange = 100,
		despawnSeconds = 45,

		contactRange = 3.5,
		contactDamage = 3,
		contactInterval = 1.2,

		gravity = 120,
		jumpPower = 40,
		maxHopDistance = 7,
		maxHopSpeed = 12,
		groundedSeconds = 0.12,
		windupSeconds = 0.1,

		sizeVariance = 0.08,

		stepUpBlocks = 1,
		scanUpBlocks = 3,
		scanDownBlocks = 8,

		lungeRange = 0,
		lungeJumpPower = 40,
		lungeMaxDistance = 8,
		lungeMaxSpeed = 12,
		lungeWindup = 0.35,
		lungeDamage = 4,
		lungeCooldown = 99,

		hitFlash = "Highlight",
		burstColor = Color3.fromRGB(255, 150, 60),
	},

	--[[
		GOBLIN OGRE - the brute that lumbers along with a goblin pack, and the boss of a goblin camp: club smash, sweep and a slowing stomp.
		A voxel creature (assets/voxel-enemies, overworld set 2026-11-24): a
		solid-mesh rig animated by Shared.Enemies.VoxelRigs (see its trait for
		which), fighting through ServerScriptService.Creatures.GoblinOgre.
	]]
	GoblinOgre = {
		asset = "GoblinOgre",
		displayName = "Goblin Ogre",
		health = 320,
		movement = "Hop",
		trait = "GoblinOgre",

		-- Never alone: it comes with a pack (EnemyConfig `escort`) or guards a camp.
		packSize = NumberRange.new(1, 1),

		speed = 6,
		aggroRange = 60,
		giveUpRange = 100,
		despawnSeconds = 45,

		contactRange = 6,
		contactDamage = 7,
		contactInterval = 1.2,

		gravity = 120,
		jumpPower = 40,
		maxHopDistance = 7,
		maxHopSpeed = 12,
		groundedSeconds = 0.12,
		windupSeconds = 0.1,

		sizeVariance = 0.05,

		stepUpBlocks = 1,
		scanUpBlocks = 3,
		scanDownBlocks = 8,

		lungeRange = 0,
		lungeJumpPower = 40,
		lungeMaxDistance = 8,
		lungeMaxSpeed = 12,
		lungeWindup = 0.35,
		lungeDamage = 12,
		lungeCooldown = 99,

		hitFlash = "Highlight",
		burstColor = Color3.fromRGB(170, 160, 120),
	},

	--[[
		MUDMASK - stocky masked tribesmen of the Lakeland and Plains in bands, sometimes with a Mudmask Brute, guarding their villages: spear thrust and a leaping stab.
		A voxel creature (assets/voxel-enemies, overworld set 2026-11-24): a
		solid-mesh rig animated by Shared.Enemies.VoxelRigs (see its trait for
		which), fighting through ServerScriptService.Creatures.Mudmask.
	]]
	Mudmask = {
		asset = "Mudmask",
		displayName = "Mudmask",
		health = 45,
		movement = "Hop",
		trait = "Mudmask",

		spawnBiomes = { "Lakeland", Plains = { time = "Day", weight = 0.5 } },
		spawnWeight = 0.8,
		packSize = NumberRange.new(3, 4),
		escort = { { name = "MudmaskBrute", chance = 0.3 } },

		speed = 9,
		aggroRange = 60,
		giveUpRange = 100,
		despawnSeconds = 45,

		contactRange = 4.5,
		contactDamage = 4,
		contactInterval = 1.2,

		gravity = 120,
		jumpPower = 40,
		maxHopDistance = 7,
		maxHopSpeed = 12,
		groundedSeconds = 0.12,
		windupSeconds = 0.1,

		sizeVariance = 0.08,

		stepUpBlocks = 1,
		scanUpBlocks = 3,
		scanDownBlocks = 8,

		lungeRange = 0,
		lungeJumpPower = 40,
		lungeMaxDistance = 8,
		lungeMaxSpeed = 12,
		lungeWindup = 0.35,
		lungeDamage = 5,
		lungeCooldown = 99,

		hitFlash = "Highlight",
		burstColor = Color3.fromRGB(226, 120, 46),
	},

	--[[
		MUDMASK BRUTE - the big one that leads a Mudmask band and guards their villages: maul slam, swing and a shoulder charge.
		A voxel creature (assets/voxel-enemies, overworld set 2026-11-24): a
		solid-mesh rig animated by Shared.Enemies.VoxelRigs (see its trait for
		which), fighting through ServerScriptService.Creatures.MudmaskBrute.
	]]
	MudmaskBrute = {
		asset = "MudmaskBrute",
		displayName = "Mudmask Brute",
		health = 300,
		movement = "Hop",
		trait = "MudmaskBrute",

		-- Never alone: it comes with a pack (EnemyConfig `escort`) or guards a camp.
		packSize = NumberRange.new(1, 1),

		speed = 6.5,
		aggroRange = 60,
		giveUpRange = 100,
		despawnSeconds = 45,

		contactRange = 6,
		contactDamage = 7,
		contactInterval = 1.2,

		gravity = 120,
		jumpPower = 40,
		maxHopDistance = 7,
		maxHopSpeed = 12,
		groundedSeconds = 0.12,
		windupSeconds = 0.1,

		sizeVariance = 0.05,

		stepUpBlocks = 1,
		scanUpBlocks = 3,
		scanDownBlocks = 8,

		lungeRange = 0,
		lungeJumpPower = 40,
		lungeMaxDistance = 8,
		lungeMaxSpeed = 12,
		lungeWindup = 0.35,
		lungeDamage = 12,
		lungeCooldown = 99,

		hitFlash = "Highlight",
		burstColor = Color3.fromRGB(176, 120, 70),
	},

	--[[
		ZOMBIE - the restless dead of the Plains at night, shambling in twos and threes: a raking claw and a bite that bleeds.
		A voxel creature (assets/voxel-enemies, overworld set 2026-11-24): a
		solid-mesh rig animated by Shared.Enemies.VoxelRigs (see its trait for
		which), fighting through ServerScriptService.Creatures.Zombie.
	]]
	Zombie = {
		asset = "Zombie",
		displayName = "Zombie",
		health = 70,
		movement = "Hop",
		trait = "Zombie",

		spawnBiomes = { Plains = "Night", Lakeland = { time = "Night", weight = 0.5 } },
		spawnWeight = 1,
		packSize = NumberRange.new(2, 3),

		speed = 5.5,
		aggroRange = 60,
		giveUpRange = 100,
		despawnSeconds = 45,

		contactRange = 3.5,
		contactDamage = 6,
		contactInterval = 1.2,

		gravity = 120,
		jumpPower = 40,
		maxHopDistance = 7,
		maxHopSpeed = 12,
		groundedSeconds = 0.12,
		windupSeconds = 0.1,

		sizeVariance = 0.08,

		stepUpBlocks = 1,
		scanUpBlocks = 3,
		scanDownBlocks = 8,

		lungeRange = 0,
		lungeJumpPower = 40,
		lungeMaxDistance = 8,
		lungeMaxSpeed = 12,
		lungeWindup = 0.35,
		lungeDamage = 8,
		lungeCooldown = 99,

		hitFlash = "Highlight",
		burstColor = Color3.fromRGB(120, 150, 100),
	},

	--[[
		FROZEN ZOMBIE - the dead of the Snow at night: claws and a bite that chill and slow you.
		A voxel creature (assets/voxel-enemies, overworld set 2026-11-24): a
		solid-mesh rig animated by Shared.Enemies.VoxelRigs (see its trait for
		which), fighting through ServerScriptService.Creatures.FrozenZombie.
	]]
	FrozenZombie = {
		asset = "FrozenZombie",
		displayName = "Frozen Zombie",
		health = 80,
		movement = "Hop",
		trait = "FrozenZombie",

		spawnBiomes = { Snow = "Night" },
		spawnWeight = 1,
		packSize = NumberRange.new(2, 3),

		speed = 5.5,
		aggroRange = 60,
		giveUpRange = 100,
		despawnSeconds = 45,

		contactRange = 3.5,
		contactDamage = 6,
		contactInterval = 1.2,

		gravity = 120,
		jumpPower = 40,
		maxHopDistance = 7,
		maxHopSpeed = 12,
		groundedSeconds = 0.12,
		windupSeconds = 0.1,

		sizeVariance = 0.08,

		stepUpBlocks = 1,
		scanUpBlocks = 3,
		scanDownBlocks = 8,

		lungeRange = 0,
		lungeJumpPower = 40,
		lungeMaxDistance = 8,
		lungeMaxSpeed = 12,
		lungeWindup = 0.35,
		lungeDamage = 8,
		lungeCooldown = 99,

		hitFlash = "Highlight",
		burstColor = Color3.fromRGB(160, 200, 230),
	},

	--[[
		HUSK - the dead of the Desert at night, dried in the sun: claws and a festering bite.
		A voxel creature (assets/voxel-enemies, overworld set 2026-11-24): a
		solid-mesh rig animated by Shared.Enemies.VoxelRigs (see its trait for
		which), fighting through ServerScriptService.Creatures.Husk.
	]]
	Husk = {
		asset = "Husk",
		displayName = "Husk",
		health = 75,
		movement = "Hop",
		trait = "Husk",

		spawnBiomes = { Desert = "Night" },
		spawnWeight = 1,
		packSize = NumberRange.new(2, 3),

		speed = 6,
		aggroRange = 60,
		giveUpRange = 100,
		despawnSeconds = 45,

		contactRange = 3.5,
		contactDamage = 6,
		contactInterval = 1.2,

		gravity = 120,
		jumpPower = 40,
		maxHopDistance = 7,
		maxHopSpeed = 12,
		groundedSeconds = 0.12,
		windupSeconds = 0.1,

		sizeVariance = 0.08,

		stepUpBlocks = 1,
		scanUpBlocks = 3,
		scanDownBlocks = 8,

		lungeRange = 0,
		lungeJumpPower = 40,
		lungeMaxDistance = 8,
		lungeMaxSpeed = 12,
		lungeWindup = 0.35,
		lungeDamage = 8,
		lungeCooldown = 99,

		hitFlash = "Highlight",
		burstColor = Color3.fromRGB(200, 170, 120),
	},

	--[[
		SKELETON ARCHER - walks the Plains (and the Snow and Desert) at night, keeping its distance and loosing arrows.
		A voxel creature (assets/voxel-enemies, overworld set 2026-11-24): a
		solid-mesh rig animated by Shared.Enemies.VoxelRigs (see its trait for
		which), fighting through ServerScriptService.Creatures.SkeletonArcher.
	]]
	SkeletonArcher = {
		asset = "SkeletonArcher",
		displayName = "Skeleton Archer",
		health = 55,
		movement = "Hop",
		trait = "SkeletonArcher",

		spawnBiomes = { Plains = "Night", Snow = { time = "Night", weight = 0.4 }, Desert = { time = "Night", weight = 0.4 } },
		spawnWeight = 0.7,
		packSize = NumberRange.new(1, 2),

		speed = 7.5,
		aggroRange = 60,
		giveUpRange = 100,
		despawnSeconds = 45,

		contactRange = 3.5,
		contactDamage = 5,
		contactInterval = 1.2,

		gravity = 120,
		jumpPower = 40,
		maxHopDistance = 7,
		maxHopSpeed = 12,
		groundedSeconds = 0.12,
		windupSeconds = 0.1,

		sizeVariance = 0.06,

		stepUpBlocks = 1,
		scanUpBlocks = 3,
		scanDownBlocks = 8,

		lungeRange = 0,
		lungeJumpPower = 40,
		lungeMaxDistance = 8,
		lungeMaxSpeed = 12,
		lungeWindup = 0.35,
		lungeDamage = 6,
		lungeCooldown = 99,

		hitFlash = "Highlight",
		burstColor = Color3.fromRGB(230, 222, 198),
	},

	--[[
		SKELETON WARRIOR - a sword and a round shield on the Plains at night (blows from in front glance off the shield), often with an archer behind it.
		A voxel creature (assets/voxel-enemies, overworld set 2026-11-24): a
		solid-mesh rig animated by Shared.Enemies.VoxelRigs (see its trait for
		which), fighting through ServerScriptService.Creatures.SkeletonWarrior.
	]]
	SkeletonWarrior = {
		asset = "SkeletonWarrior",
		displayName = "Skeleton Warrior",
		health = 80,
		movement = "Hop",
		trait = "SkeletonWarrior",

		spawnBiomes = { Plains = "Night" },
		spawnWeight = 0.6,
		packSize = NumberRange.new(1, 2),
		escort = { { name = "SkeletonArcher", chance = 0.5 } },

		speed = 7.5,
		aggroRange = 60,
		giveUpRange = 100,
		despawnSeconds = 45,

		contactRange = 3.5,
		contactDamage = 7,
		contactInterval = 1.2,

		gravity = 120,
		jumpPower = 40,
		maxHopDistance = 7,
		maxHopSpeed = 12,
		groundedSeconds = 0.12,
		windupSeconds = 0.1,

		sizeVariance = 0.06,

		stepUpBlocks = 1,
		scanUpBlocks = 3,
		scanDownBlocks = 8,

		lungeRange = 0,
		lungeJumpPower = 40,
		lungeMaxDistance = 8,
		lungeMaxSpeed = 12,
		lungeWindup = 0.35,
		lungeDamage = 7,
		lungeCooldown = 99,

		hitFlash = "Highlight",
		burstColor = Color3.fromRGB(230, 222, 198),
	},

	--[[
		THORNBACK BOAR - a bristly Plains boar, harmless until hit: then a tusk charge and a toss.
		A voxel creature (assets/voxel-enemies, second batch 2026-11-20):
		rigged and animated by Shared.Enemies.VoxelRigs.ThornbackBoar, fighting through
		ServerScriptService.Creatures.ThornbackBoar (on Creatures.VoxelMoves builders).
	]]
	ThornbackBoar = {
		asset = "ThornbackBoar",
		displayName = "Thornback Boar",
		health = 90,
		movement = "Hop",
		trait = "ThornbackBoar",
		-- An animal: it leaves you alone until you hit it.
		passive = true,

		spawnBiomes = { "Plains" },
		spawnWeight = 0.5,
		packSize = NumberRange.new(1, 2),

		speed = 10,
		aggroRange = 60,
		giveUpRange = 100,
		despawnSeconds = 45,

		contactRange = 4,
		contactDamage = 6,
		contactInterval = 1.2,

		gravity = 120,
		jumpPower = 42,
		maxHopDistance = 7,
		maxHopSpeed = 12,
		groundedSeconds = 0.12,
		windupSeconds = 0.1,

		sizeVariance = 0.06,

		stepUpBlocks = 1,
		scanUpBlocks = 3,
		scanDownBlocks = 8,

		lungeRange = 0,
		lungeJumpPower = 42,
		lungeMaxDistance = 8,
		lungeMaxSpeed = 12,
		lungeWindup = 0.35,
		lungeDamage = 6,
		lungeCooldown = 99,

		hitFlash = "Highlight",
		burstColor = Color3.fromRGB(200, 150, 110),
	},

	--[[
		DUNE MUMMY - walks the Desert at night: a bandage that wraps and drags you, a cursed breath, a two-fist slam.
		A voxel creature (assets/voxel-enemies, second batch 2026-11-20):
		rigged and animated by Shared.Enemies.VoxelRigs.DuneMummy, fighting through
		ServerScriptService.Creatures.DuneMummy (on Creatures.VoxelMoves builders).
	]]
	DuneMummy = {
		asset = "DuneMummy",
		displayName = "Dune Mummy",
		health = 100,
		movement = "Hop",
		trait = "DuneMummy",

		spawnBiomes = { Desert = "Night" },
		spawnWeight = 0.7,
		packSize = NumberRange.new(1, 2),

		speed = 6,
		aggroRange = 60,
		giveUpRange = 100,
		despawnSeconds = 45,

		contactRange = 4,
		contactDamage = 7,
		contactInterval = 1.2,

		gravity = 120,
		jumpPower = 42,
		maxHopDistance = 7,
		maxHopSpeed = 12,
		groundedSeconds = 0.12,
		windupSeconds = 0.1,

		sizeVariance = 0.06,

		stepUpBlocks = 1,
		scanUpBlocks = 3,
		scanDownBlocks = 8,

		lungeRange = 0,
		lungeJumpPower = 42,
		lungeMaxDistance = 8,
		lungeMaxSpeed = 12,
		lungeWindup = 0.35,
		lungeDamage = 7,
		lungeCooldown = 99,

		hitFlash = "Highlight",
		burstColor = Color3.fromRGB(140, 255, 150),
	},

	--[[
		SCARAB BEETLE - golden desert scarabs in small swarms by day: a rolling charge and a pinch.
		A voxel creature (assets/voxel-enemies, second batch 2026-11-20):
		rigged and animated by Shared.Enemies.VoxelRigs.ScarabBeetle, fighting through
		ServerScriptService.Creatures.ScarabBeetle (on Creatures.VoxelMoves builders).
	]]
	ScarabBeetle = {
		asset = "ScarabBeetle",
		displayName = "Scarab Beetle",
		health = 40,
		movement = "Hop",
		trait = "ScarabBeetle",

		spawnBiomes = { Desert = "Day" },
		spawnWeight = 0.8,
		packSize = NumberRange.new(2, 3),

		speed = 9,
		aggroRange = 60,
		giveUpRange = 100,
		despawnSeconds = 45,

		contactRange = 4,
		contactDamage = 5,
		contactInterval = 1.2,

		gravity = 120,
		jumpPower = 42,
		maxHopDistance = 7,
		maxHopSpeed = 12,
		groundedSeconds = 0.12,
		windupSeconds = 0.1,

		sizeVariance = 0.06,

		stepUpBlocks = 1,
		scanUpBlocks = 3,
		scanDownBlocks = 8,

		lungeRange = 0,
		lungeJumpPower = 42,
		lungeMaxDistance = 8,
		lungeMaxSpeed = 12,
		lungeWindup = 0.35,
		lungeDamage = 5,
		lungeCooldown = 99,

		hitFlash = "Highlight",
		burstColor = Color3.fromRGB(255, 210, 90),
	},

	--[[
		SAND WYRM - a giant worm that only surfaces in a sandstorm: it burrows and erupts beneath you, strikes, and sprays sand.
		A voxel creature (assets/voxel-enemies, second batch 2026-11-20):
		rigged and animated by Shared.Enemies.VoxelRigs.SandWyrm, fighting through
		ServerScriptService.Creatures.SandWyrm (on Creatures.VoxelMoves builders).
	]]
	SandWyrm = {
		asset = "SandWyrm",
		displayName = "Sand Wyrm",
		health = 160,
		movement = "Hop",
		trait = "SandWyrm",

		spawnBiomes = { Desert = "Storm" },
		spawnWeight = 0.7,
		packSize = NumberRange.new(1, 1),

		speed = 7,
		aggroRange = 60,
		giveUpRange = 100,
		despawnSeconds = 45,

		contactRange = 4,
		contactDamage = 9,
		contactInterval = 1.2,

		gravity = 120,
		jumpPower = 42,
		maxHopDistance = 7,
		maxHopSpeed = 12,
		groundedSeconds = 0.12,
		windupSeconds = 0.1,

		sizeVariance = 0.06,

		stepUpBlocks = 1,
		scanUpBlocks = 3,
		scanDownBlocks = 8,

		lungeRange = 0,
		lungeJumpPower = 42,
		lungeMaxDistance = 8,
		lungeMaxSpeed = 12,
		lungeWindup = 0.35,
		lungeDamage = 9,
		lungeCooldown = 99,

		hitFlash = "Highlight",
		burstColor = Color3.fromRGB(230, 190, 120),
	},

	--[[
		FROSTFANG WOLF - pale Tundra wolves that hunt in packs at night: a chilling bite, a pounce, and a howl that calls the pack.
		A voxel creature (assets/voxel-enemies, second batch 2026-11-20):
		rigged and animated by Shared.Enemies.VoxelRigs.FrostfangWolf, fighting through
		ServerScriptService.Creatures.FrostfangWolf (on Creatures.VoxelMoves builders).
	]]
	FrostfangWolf = {
		asset = "FrostfangWolf",
		displayName = "Frostfang Wolf",
		health = 55,
		movement = "Hop",
		trait = "FrostfangWolf",

		spawnBiomes = { Snow = "Night" },
		spawnWeight = 0.8,
		packSize = NumberRange.new(2, 4),

		speed = 13,
		aggroRange = 60,
		giveUpRange = 100,
		despawnSeconds = 45,

		contactRange = 4,
		contactDamage = 6,
		contactInterval = 1.2,

		gravity = 120,
		jumpPower = 42,
		maxHopDistance = 7,
		maxHopSpeed = 12,
		groundedSeconds = 0.12,
		windupSeconds = 0.1,

		sizeVariance = 0.06,

		stepUpBlocks = 1,
		scanUpBlocks = 3,
		scanDownBlocks = 8,

		lungeRange = 0,
		lungeJumpPower = 48,
		lungeMaxDistance = 16,
		lungeMaxSpeed = 28,
		lungeWindup = 0.35,
		lungeDamage = 8,
		lungeCooldown = 99,

		hitFlash = "Highlight",
		burstColor = Color3.fromRGB(170, 230, 255),
	},

	--[[
		WOOLLY TUSKER - a young mammoth that grazes in herds and only fights back: a tusk charge and a stomp.
		A voxel creature (assets/voxel-enemies, second batch 2026-11-20):
		rigged and animated by Shared.Enemies.VoxelRigs.WoollyTusker, fighting through
		ServerScriptService.Creatures.WoollyTusker (on Creatures.VoxelMoves builders).
	]]
	WoollyTusker = {
		asset = "WoollyTusker",
		displayName = "Woolly Tusker",
		health = 160,
		movement = "Hop",
		trait = "WoollyTusker",
		-- An animal: it leaves you alone until you hit it.
		passive = true,

		spawnBiomes = { "Snow" },
		spawnWeight = 0.5,
		packSize = NumberRange.new(2, 3),

		speed = 8,
		aggroRange = 60,
		giveUpRange = 100,
		despawnSeconds = 45,

		contactRange = 4,
		contactDamage = 8,
		contactInterval = 1.2,

		gravity = 120,
		jumpPower = 42,
		maxHopDistance = 7,
		maxHopSpeed = 12,
		groundedSeconds = 0.12,
		windupSeconds = 0.1,

		sizeVariance = 0.06,

		stepUpBlocks = 1,
		scanUpBlocks = 3,
		scanDownBlocks = 8,

		lungeRange = 0,
		lungeJumpPower = 42,
		lungeMaxDistance = 8,
		lungeMaxSpeed = 12,
		lungeWindup = 0.35,
		lungeDamage = 8,
		lungeCooldown = 99,

		hitFlash = "Highlight",
		burstColor = Color3.fromRGB(170, 130, 90),
	},

	--[[
		LUMEN OWL - a glowing owl of the Hallow night: feather volleys, a talon dive and a dazzling flash.
		A voxel creature (assets/voxel-enemies, second batch 2026-11-20):
		rigged and animated by Shared.Enemies.VoxelRigs.LumenOwl, fighting through
		ServerScriptService.Creatures.LumenOwl (on Creatures.VoxelMoves builders).
	]]
	LumenOwl = {
		asset = "LumenOwl",
		displayName = "Lumen Owl",
		health = 70,
		movement = "Hop",
		trait = "LumenOwl",

		spawnBiomes = { Hallow = "Night" },
		spawnWeight = 0.6,
		packSize = NumberRange.new(1, 1),

		speed = 10,
		aggroRange = 60,
		giveUpRange = 100,
		despawnSeconds = 45,

		contactRange = 4,
		contactDamage = 6,
		contactInterval = 1.2,

		gravity = 120,
		jumpPower = 42,
		maxHopDistance = 7,
		maxHopSpeed = 12,
		groundedSeconds = 0.12,
		windupSeconds = 0.1,

		sizeVariance = 0.06,

		stepUpBlocks = 1,
		scanUpBlocks = 3,
		scanDownBlocks = 8,

		lungeRange = 0,
		lungeJumpPower = 42,
		lungeMaxDistance = 8,
		lungeMaxSpeed = 12,
		lungeWindup = 0.35,
		lungeDamage = 6,
		lungeCooldown = 99,

		hitFlash = "Highlight",
		burstColor = Color3.fromRGB(255, 230, 150),
	},

	--[[
		ROT CENTIPEDE - a long plated centipede of the Corruption: a poisoning bite, a body whip and spat bile.
		A voxel creature (assets/voxel-enemies, second batch 2026-11-20):
		rigged and animated by Shared.Enemies.VoxelRigs.RotCentipede, fighting through
		ServerScriptService.Creatures.RotCentipede (on Creatures.VoxelMoves builders).
	]]
	RotCentipede = {
		asset = "RotCentipede",
		displayName = "Rot Centipede",
		health = 90,
		movement = "Hop",
		trait = "RotCentipede",

		spawnBiomes = { "Corruption" },
		spawnWeight = 0.6,
		packSize = NumberRange.new(1, 1),

		speed = 10,
		aggroRange = 60,
		giveUpRange = 100,
		despawnSeconds = 45,

		contactRange = 4,
		contactDamage = 7,
		contactInterval = 1.2,

		gravity = 120,
		jumpPower = 42,
		maxHopDistance = 7,
		maxHopSpeed = 12,
		groundedSeconds = 0.12,
		windupSeconds = 0.1,

		sizeVariance = 0.06,

		stepUpBlocks = 1,
		scanUpBlocks = 3,
		scanDownBlocks = 8,

		lungeRange = 0,
		lungeJumpPower = 42,
		lungeMaxDistance = 8,
		lungeMaxSpeed = 12,
		lungeWindup = 0.35,
		lungeDamage = 7,
		lungeCooldown = 99,

		hitFlash = "Highlight",
		burstColor = Color3.fromRGB(180, 255, 90),
	},

	--[[
		ANCIENT TREANT - a rare walking oak of the Plains (now and then the Lush Hollow): roots that burst up along the ground, a branch sweep, lobbed acorns and a stomp.
		A big, rare voxel creature (assets/voxel-enemies, third batch 2026-11-20):
		rigged and animated by Shared.Enemies.VoxelRigs.AncientTreant, fighting through
		ServerScriptService.Creatures.AncientTreant (on Creatures.VoxelMoves builders).
	]]
	AncientTreant = {
		asset = "AncientTreant",
		displayName = "Ancient Treant",
		health = 500,
		movement = "Hop",
		trait = "AncientTreant",

		spawnBiomes = { "Plains", LushHollow = { weight = 0.1 } },
		spawnWeight = 0.08,
		packSize = NumberRange.new(1, 1),

		speed = 6,
		aggroRange = 60,
		giveUpRange = 100,
		despawnSeconds = 45,

		contactRange = 6,
		contactDamage = 10,
		contactInterval = 1.2,

		gravity = 120,
		jumpPower = 42,
		maxHopDistance = 7,
		maxHopSpeed = 12,
		groundedSeconds = 0.12,
		windupSeconds = 0.1,

		sizeVariance = 0.06,

		stepUpBlocks = 1,
		scanUpBlocks = 3,
		scanDownBlocks = 8,

		lungeRange = 0,
		lungeJumpPower = 42,
		lungeMaxDistance = 8,
		lungeMaxSpeed = 12,
		lungeWindup = 0.35,
		lungeDamage = 10,
		lungeCooldown = 99,

		hitFlash = "Highlight",
		burstColor = Color3.fromRGB(120, 220, 100),
	},


	--[[
		SAND SPHINX - a rare sandstone sphinx of the Desert: a paw rake, an eye beam that slows, a pounce and a roar that raises a sand vortex.
		A big, rare voxel creature (assets/voxel-enemies, third batch 2026-11-20):
		rigged and animated by Shared.Enemies.VoxelRigs.SandSphinx, fighting through
		ServerScriptService.Creatures.SandSphinx (on Creatures.VoxelMoves builders).
	]]
	SandSphinx = {
		asset = "SandSphinx",
		displayName = "Sand Sphinx",
		health = 420,
		movement = "Hop",
		trait = "SandSphinx",

		spawnBiomes = { "Desert" },
		spawnWeight = 0.08,
		packSize = NumberRange.new(1, 1),

		speed = 9,
		aggroRange = 60,
		giveUpRange = 100,
		despawnSeconds = 45,

		contactRange = 6,
		contactDamage = 9,
		contactInterval = 1.2,

		gravity = 120,
		jumpPower = 42,
		maxHopDistance = 7,
		maxHopSpeed = 12,
		groundedSeconds = 0.12,
		windupSeconds = 0.1,

		sizeVariance = 0.06,

		stepUpBlocks = 1,
		scanUpBlocks = 3,
		scanDownBlocks = 8,

		lungeRange = 0,
		lungeJumpPower = 42,
		lungeMaxDistance = 8,
		lungeMaxSpeed = 12,
		lungeWindup = 0.35,
		lungeDamage = 9,
		lungeCooldown = 99,

		hitFlash = "Highlight",
		burstColor = Color3.fromRGB(240, 210, 140),
	},


	--[[
		FROST TITAN - a rare giant of the Tundra, out more in a blizzard: a club smash that sends an ice wave, called icicle hail, a freezing breath and a stomp.
		A big, rare voxel creature (assets/voxel-enemies, third batch 2026-11-20):
		rigged and animated by Shared.Enemies.VoxelRigs.FrostTitan, fighting through
		ServerScriptService.Creatures.FrostTitan (on Creatures.VoxelMoves builders).
	]]
	FrostTitan = {
		asset = "FrostTitan",
		displayName = "Frost Titan",
		health = 450,
		movement = "Hop",
		trait = "FrostTitan",

		spawnBiomes = { "Snow" },
		spawnWeight = 0.07,
		stormWeight = 3,
		packSize = NumberRange.new(1, 1),

		speed = 6,
		aggroRange = 60,
		giveUpRange = 100,
		despawnSeconds = 45,

		contactRange = 6,
		contactDamage = 10,
		contactInterval = 1.2,

		gravity = 120,
		jumpPower = 42,
		maxHopDistance = 7,
		maxHopSpeed = 12,
		groundedSeconds = 0.12,
		windupSeconds = 0.1,

		sizeVariance = 0.06,

		stepUpBlocks = 1,
		scanUpBlocks = 3,
		scanDownBlocks = 8,

		lungeRange = 0,
		lungeJumpPower = 42,
		lungeMaxDistance = 8,
		lungeMaxSpeed = 12,
		lungeWindup = 0.35,
		lungeDamage = 10,
		lungeCooldown = 99,

		hitFlash = "Highlight",
		burstColor = Color3.fromRGB(170, 230, 255),
	},


	--[[
		SERAPH - a rare winged knight of the Hallow: a spear thrust, a thrown javelin of light, judgement pillars on everyone near and a wing gust.
		A big, rare voxel creature (assets/voxel-enemies, third batch 2026-11-20):
		rigged and animated by Shared.Enemies.VoxelRigs.Seraph, fighting through
		ServerScriptService.Creatures.Seraph (on Creatures.VoxelMoves builders).
	]]
	Seraph = {
		asset = "Seraph",
		displayName = "Seraph",
		health = 380,
		movement = "Hop",
		trait = "Seraph",

		spawnBiomes = { "Hallow" },
		spawnWeight = 0.08,
		packSize = NumberRange.new(1, 1),

		speed = 8,
		aggroRange = 60,
		giveUpRange = 100,
		despawnSeconds = 45,

		contactRange = 6,
		contactDamage = 8,
		contactInterval = 1.2,

		gravity = 120,
		jumpPower = 42,
		maxHopDistance = 7,
		maxHopSpeed = 12,
		groundedSeconds = 0.12,
		windupSeconds = 0.1,

		sizeVariance = 0.06,

		stepUpBlocks = 1,
		scanUpBlocks = 3,
		scanDownBlocks = 8,

		lungeRange = 0,
		lungeJumpPower = 42,
		lungeMaxDistance = 8,
		lungeMaxSpeed = 12,
		lungeWindup = 0.35,
		lungeDamage = 8,
		lungeCooldown = 99,

		hitFlash = "Highlight",
		burstColor = Color3.fromRGB(255, 240, 180),
	},


	--[[
		MIRE HYDRA - a rare three-headed hydra of the lakes, out more in the rain: three bites, venom spat and rained down in pools, a spinning tail sweep.
		A big, rare voxel creature (assets/voxel-enemies, third batch 2026-11-20):
		rigged and animated by Shared.Enemies.VoxelRigs.MireHydra, fighting through
		ServerScriptService.Creatures.MireHydra (on Creatures.VoxelMoves builders).
	]]
	MireHydra = {
		asset = "MireHydra",
		displayName = "Mire Hydra",
		health = 480,
		movement = "Hop",
		trait = "MireHydra",

		spawnBiomes = { "Lakeland" },
		spawnWeight = 0.08,
		stormWeight = 2,
		packSize = NumberRange.new(1, 1),

		speed = 6,
		aggroRange = 60,
		giveUpRange = 100,
		despawnSeconds = 45,

		contactRange = 6,
		contactDamage = 9,
		contactInterval = 1.2,

		gravity = 120,
		jumpPower = 42,
		maxHopDistance = 7,
		maxHopSpeed = 12,
		groundedSeconds = 0.12,
		windupSeconds = 0.1,

		sizeVariance = 0.06,

		stepUpBlocks = 1,
		scanUpBlocks = 3,
		scanDownBlocks = 8,

		lungeRange = 0,
		lungeJumpPower = 42,
		lungeMaxDistance = 8,
		lungeMaxSpeed = 12,
		lungeWindup = 0.35,
		lungeDamage = 9,
		lungeCooldown = 99,

		hitFlash = "Highlight",
		burstColor = Color3.fromRGB(120, 220, 140),
	},


	--[[
		CAVE TROLL - a rare hulking troll of the caves: a club smash, a thrown boulder, a ground pound that brings rubble down, a backhand.
		A big, rare voxel creature (assets/voxel-enemies, third batch 2026-11-20):
		rigged and animated by Shared.Enemies.VoxelRigs.CaveTroll, fighting through
		ServerScriptService.Creatures.CaveTroll (on Creatures.VoxelMoves builders).
	]]
	CaveTroll = {
		asset = "CaveTroll",
		displayName = "Cave Troll",
		health = 550,
		movement = "Hop",
		trait = "CaveTroll",

		spawnBiomes = { "Caves", MushroomGrotto = { weight = 0.08 } },
		spawnWeight = 0.09,
		packSize = NumberRange.new(1, 1),

		speed = 6,
		aggroRange = 60,
		giveUpRange = 100,
		despawnSeconds = 45,

		contactRange = 6,
		contactDamage = 11,
		contactInterval = 1.2,

		gravity = 120,
		jumpPower = 42,
		maxHopDistance = 7,
		maxHopSpeed = 12,
		groundedSeconds = 0.12,
		windupSeconds = 0.1,

		sizeVariance = 0.06,

		stepUpBlocks = 1,
		scanUpBlocks = 3,
		scanDownBlocks = 8,

		lungeRange = 0,
		lungeJumpPower = 42,
		lungeMaxDistance = 8,
		lungeMaxSpeed = 12,
		lungeWindup = 0.35,
		lungeDamage = 11,
		lungeCooldown = 99,

		hitFlash = "Highlight",
		burstColor = Color3.fromRGB(170, 180, 140),
	},


	--[[
		MEADOW HARE - a shy Plains hare that bolts from you; hit it and it boxes back.
		A small voxel creature (assets/voxel-enemies, third batch 2026-11-20):
		rigged and animated by Shared.Enemies.VoxelRigs.MeadowHare, fighting through
		ServerScriptService.Creatures.MeadowHare (on Creatures.VoxelMoves builders).
	]]
	MeadowHare = {
		asset = "MeadowHare",
		displayName = "Meadow Hare",
		health = 18,
		movement = "Hop",
		trait = "MeadowHare",
		-- An animal: it leaves you alone until you hit it.
		passive = true,

		spawnBiomes = { "Plains" },
		spawnWeight = 0.9,
		packSize = NumberRange.new(1, 3),

		speed = 12,
		aggroRange = 60,
		giveUpRange = 100,
		despawnSeconds = 45,

		contactRange = 3,
		contactDamage = 2,
		contactInterval = 1.2,

		gravity = 120,
		jumpPower = 42,
		maxHopDistance = 7,
		maxHopSpeed = 12,
		groundedSeconds = 0.12,
		windupSeconds = 0.1,

		sizeVariance = 0.06,

		stepUpBlocks = 1,
		scanUpBlocks = 3,
		scanDownBlocks = 8,

		lungeRange = 0,
		lungeJumpPower = 42,
		lungeMaxDistance = 8,
		lungeMaxSpeed = 12,
		lungeWindup = 0.35,
		lungeDamage = 2,
		lungeCooldown = 99,

		hitFlash = "Highlight",
		burstColor = Color3.fromRGB(200, 160, 120),
	},


	--[[
		BUMBLEBEE - fat bumblebees drifting over the Plains by day; leave them be, or they sting.
		A small voxel creature (assets/voxel-enemies, third batch 2026-11-20):
		rigged and animated by Shared.Enemies.VoxelRigs.Bumblebee, fighting through
		ServerScriptService.Creatures.Bumblebee (on Creatures.VoxelMoves builders).
	]]
	Bumblebee = {
		asset = "Bumblebee",
		displayName = "Bumblebee",
		health = 22,
		movement = "Hop",
		trait = "Bumblebee",
		-- An animal: it leaves you alone until you hit it.
		passive = true,

		spawnBiomes = { Plains = "Day" },
		spawnWeight = 0.8,
		packSize = NumberRange.new(2, 3),

		speed = 9,
		aggroRange = 60,
		giveUpRange = 100,
		despawnSeconds = 45,

		contactRange = 3,
		contactDamage = 3,
		contactInterval = 1.2,

		gravity = 120,
		jumpPower = 42,
		maxHopDistance = 7,
		maxHopSpeed = 12,
		groundedSeconds = 0.12,
		windupSeconds = 0.1,

		sizeVariance = 0.06,

		stepUpBlocks = 1,
		scanUpBlocks = 3,
		scanDownBlocks = 8,

		lungeRange = 0,
		lungeJumpPower = 42,
		lungeMaxDistance = 8,
		lungeMaxSpeed = 12,
		lungeWindup = 0.35,
		lungeDamage = 3,
		lungeCooldown = 99,

		hitFlash = "Highlight",
		burstColor = Color3.fromRGB(255, 210, 80),
	},


	--[[
		BOG FROG - squat lake frogs, out more in the rain: a tongue that reels you in and a leaping lunge.
		A small voxel creature (assets/voxel-enemies, third batch 2026-11-20):
		rigged and animated by Shared.Enemies.VoxelRigs.BogFrog, fighting through
		ServerScriptService.Creatures.BogFrog (on Creatures.VoxelMoves builders).
	]]
	BogFrog = {
		asset = "BogFrog",
		displayName = "Bog Frog",
		health = 28,
		movement = "Hop",
		trait = "BogFrog",

		spawnBiomes = { "Lakeland" },
		spawnWeight = 0.9,
		stormWeight = 2,
		packSize = NumberRange.new(2, 3),

		speed = 8,
		aggroRange = 60,
		giveUpRange = 100,
		despawnSeconds = 45,

		contactRange = 3,
		contactDamage = 3,
		contactInterval = 1.2,

		gravity = 120,
		jumpPower = 42,
		maxHopDistance = 7,
		maxHopSpeed = 12,
		groundedSeconds = 0.12,
		windupSeconds = 0.1,

		sizeVariance = 0.06,

		stepUpBlocks = 1,
		scanUpBlocks = 3,
		scanDownBlocks = 8,

		lungeRange = 0,
		lungeJumpPower = 46,
		lungeMaxDistance = 12,
		lungeMaxSpeed = 24,
		lungeWindup = 0.3,
		lungeDamage = 4,
		lungeCooldown = 99,

		hitFlash = "Highlight",
		burstColor = Color3.fromRGB(130, 190, 90),
	},


	--[[
		BLOOD MOSQUITO - crow-sized lake mosquitoes at night: they drink your blood and heal on it.
		A small voxel creature (assets/voxel-enemies, third batch 2026-11-20):
		rigged and animated by Shared.Enemies.VoxelRigs.Mosquito, fighting through
		ServerScriptService.Creatures.Mosquito (on Creatures.VoxelMoves builders).
	]]
	Mosquito = {
		asset = "Mosquito",
		displayName = "Blood Mosquito",
		health = 18,
		movement = "Hop",
		trait = "Mosquito",

		spawnBiomes = { Lakeland = "Night" },
		spawnWeight = 0.9,
		packSize = NumberRange.new(2, 3),

		speed = 11,
		aggroRange = 60,
		giveUpRange = 100,
		despawnSeconds = 45,

		contactRange = 3,
		contactDamage = 2,
		contactInterval = 1.2,

		gravity = 120,
		jumpPower = 42,
		maxHopDistance = 7,
		maxHopSpeed = 12,
		groundedSeconds = 0.12,
		windupSeconds = 0.1,

		sizeVariance = 0.06,

		stepUpBlocks = 1,
		scanUpBlocks = 3,
		scanDownBlocks = 8,

		lungeRange = 0,
		lungeJumpPower = 42,
		lungeMaxDistance = 8,
		lungeMaxSpeed = 12,
		lungeWindup = 0.35,
		lungeDamage = 2,
		lungeCooldown = 99,

		hitFlash = "Highlight",
		burstColor = Color3.fromRGB(220, 70, 70),
	},


	--[[
		SAND SCORPION - a desert scorpion: two pincer snaps and a poisoning sting.
		A small voxel creature (assets/voxel-enemies, third batch 2026-11-20):
		rigged and animated by Shared.Enemies.VoxelRigs.SandScorpion, fighting through
		ServerScriptService.Creatures.SandScorpion (on Creatures.VoxelMoves builders).
	]]
	SandScorpion = {
		asset = "SandScorpion",
		displayName = "Sand Scorpion",
		health = 35,
		movement = "Hop",
		trait = "SandScorpion",

		spawnBiomes = { "Desert" },
		spawnWeight = 0.9,
		packSize = NumberRange.new(1, 2),

		speed = 9,
		aggroRange = 60,
		giveUpRange = 100,
		despawnSeconds = 45,

		contactRange = 3,
		contactDamage = 4,
		contactInterval = 1.2,

		gravity = 120,
		jumpPower = 42,
		maxHopDistance = 7,
		maxHopSpeed = 12,
		groundedSeconds = 0.12,
		windupSeconds = 0.1,

		sizeVariance = 0.06,

		stepUpBlocks = 1,
		scanUpBlocks = 3,
		scanDownBlocks = 8,

		lungeRange = 0,
		lungeJumpPower = 42,
		lungeMaxDistance = 8,
		lungeMaxSpeed = 12,
		lungeWindup = 0.35,
		lungeDamage = 4,
		lungeCooldown = 99,

		hitFlash = "Highlight",
		burstColor = Color3.fromRGB(230, 190, 110),
	},


	--[[
		PENGUIN - waddling Tundra penguins in groups; hit one and it toboggans into you.
		A small voxel creature (assets/voxel-enemies, third batch 2026-11-20):
		rigged and animated by Shared.Enemies.VoxelRigs.Penguin, fighting through
		ServerScriptService.Creatures.Penguin (on Creatures.VoxelMoves builders).
	]]
	Penguin = {
		asset = "Penguin",
		displayName = "Penguin",
		health = 30,
		movement = "Hop",
		trait = "Penguin",
		-- An animal: it leaves you alone until you hit it.
		passive = true,

		spawnBiomes = { "Snow" },
		spawnWeight = 0.8,
		packSize = NumberRange.new(2, 4),

		speed = 6,
		aggroRange = 60,
		giveUpRange = 100,
		despawnSeconds = 45,

		contactRange = 3,
		contactDamage = 3,
		contactInterval = 1.2,

		gravity = 120,
		jumpPower = 42,
		maxHopDistance = 7,
		maxHopSpeed = 12,
		groundedSeconds = 0.12,
		windupSeconds = 0.1,

		sizeVariance = 0.06,

		stepUpBlocks = 1,
		scanUpBlocks = 3,
		scanDownBlocks = 8,

		lungeRange = 0,
		lungeJumpPower = 42,
		lungeMaxDistance = 8,
		lungeMaxSpeed = 12,
		lungeWindup = 0.35,
		lungeDamage = 3,
		lungeCooldown = 99,

		hitFlash = "Highlight",
		burstColor = Color3.fromRGB(240, 240, 250),
	},


	--[[
		PIXIE - tiny Hallow fairies by day: wand sparks and a twirl of dazzling dust.
		A small voxel creature (assets/voxel-enemies, third batch 2026-11-20):
		rigged and animated by Shared.Enemies.VoxelRigs.Pixie, fighting through
		ServerScriptService.Creatures.Pixie (on Creatures.VoxelMoves builders).
	]]
	Pixie = {
		asset = "Pixie",
		displayName = "Pixie",
		health = 25,
		movement = "Hop",
		trait = "Pixie",

		spawnBiomes = { Hallow = "Day" },
		spawnWeight = 0.9,
		packSize = NumberRange.new(2, 3),

		speed = 11,
		aggroRange = 60,
		giveUpRange = 100,
		despawnSeconds = 45,

		contactRange = 3,
		contactDamage = 3,
		contactInterval = 1.2,

		gravity = 120,
		jumpPower = 42,
		maxHopDistance = 7,
		maxHopSpeed = 12,
		groundedSeconds = 0.12,
		windupSeconds = 0.1,

		sizeVariance = 0.06,

		stepUpBlocks = 1,
		scanUpBlocks = 3,
		scanDownBlocks = 8,

		lungeRange = 0,
		lungeJumpPower = 42,
		lungeMaxDistance = 8,
		lungeMaxSpeed = 12,
		lungeWindup = 0.35,
		lungeDamage = 3,
		lungeCooldown = 99,

		hitFlash = "Highlight",
		burstColor = Color3.fromRGB(255, 170, 230),
	},


	--[[
		ROT GRUB - fat corruption maggots in clutches: a festering bite and a retch of bile.
		A small voxel creature (assets/voxel-enemies, third batch 2026-11-20):
		rigged and animated by Shared.Enemies.VoxelRigs.RotGrub, fighting through
		ServerScriptService.Creatures.RotGrub (on Creatures.VoxelMoves builders).
	]]
	RotGrub = {
		asset = "RotGrub",
		displayName = "Rot Grub",
		health = 30,
		movement = "Hop",
		trait = "RotGrub",

		spawnBiomes = { "Corruption" },
		spawnWeight = 0.9,
		packSize = NumberRange.new(3, 4),

		speed = 5,
		aggroRange = 60,
		giveUpRange = 100,
		despawnSeconds = 45,

		contactRange = 3,
		contactDamage = 3,
		contactInterval = 1.2,

		gravity = 120,
		jumpPower = 42,
		maxHopDistance = 7,
		maxHopSpeed = 12,
		groundedSeconds = 0.12,
		windupSeconds = 0.1,

		sizeVariance = 0.06,

		stepUpBlocks = 1,
		scanUpBlocks = 3,
		scanDownBlocks = 8,

		lungeRange = 0,
		lungeJumpPower = 42,
		lungeMaxDistance = 8,
		lungeMaxSpeed = 12,
		lungeWindup = 0.35,
		lungeDamage = 3,
		lungeCooldown = 99,

		hitFlash = "Highlight",
		burstColor = Color3.fromRGB(200, 140, 255),
	},


	--[[
		BLOOD TICK - Crimson ticks at night: they leap on you and drink, healing as you bleed.
		A small voxel creature (assets/voxel-enemies, third batch 2026-11-20):
		rigged and animated by Shared.Enemies.VoxelRigs.BloodTick, fighting through
		ServerScriptService.Creatures.BloodTick (on Creatures.VoxelMoves builders).
	]]
	BloodTick = {
		asset = "BloodTick",
		displayName = "Blood Tick",
		health = 30,
		movement = "Hop",
		trait = "BloodTick",

		spawnBiomes = { Crimson = "Night" },
		spawnWeight = 0.9,
		packSize = NumberRange.new(2, 3),

		speed = 10,
		aggroRange = 60,
		giveUpRange = 100,
		despawnSeconds = 45,

		contactRange = 3,
		contactDamage = 3,
		contactInterval = 1.2,

		gravity = 120,
		jumpPower = 42,
		maxHopDistance = 7,
		maxHopSpeed = 12,
		groundedSeconds = 0.12,
		windupSeconds = 0.1,

		sizeVariance = 0.06,

		stepUpBlocks = 1,
		scanUpBlocks = 3,
		scanDownBlocks = 8,

		lungeRange = 0,
		lungeJumpPower = 46,
		lungeMaxDistance = 12,
		lungeMaxSpeed = 24,
		lungeWindup = 0.3,
		lungeDamage = 4,
		lungeCooldown = 99,

		hitFlash = "Highlight",
		burstColor = Color3.fromRGB(255, 60, 70),
	},


	--[[
		PILL BUG - cave woodlice: they curl into a ball and roll into you, or nip.
		A small voxel creature (assets/voxel-enemies, third batch 2026-11-20):
		rigged and animated by Shared.Enemies.VoxelRigs.PillBug, fighting through
		ServerScriptService.Creatures.PillBug (on Creatures.VoxelMoves builders).
	]]
	PillBug = {
		asset = "PillBug",
		displayName = "Pill Bug",
		health = 35,
		movement = "Hop",
		trait = "PillBug",

		spawnBiomes = { "Caves", LushHollow = { weight = 0.5 } },
		spawnWeight = 0.9,
		packSize = NumberRange.new(2, 3),

		speed = 8,
		aggroRange = 60,
		giveUpRange = 100,
		despawnSeconds = 45,

		contactRange = 3,
		contactDamage = 3,
		contactInterval = 1.2,

		gravity = 120,
		jumpPower = 42,
		maxHopDistance = 7,
		maxHopSpeed = 12,
		groundedSeconds = 0.12,
		windupSeconds = 0.1,

		sizeVariance = 0.06,

		stepUpBlocks = 1,
		scanUpBlocks = 3,
		scanDownBlocks = 8,

		lungeRange = 0,
		lungeJumpPower = 42,
		lungeMaxDistance = 8,
		lungeMaxSpeed = 12,
		lungeWindup = 0.35,
		lungeDamage = 3,
		lungeCooldown = 99,

		hitFlash = "Highlight",
		burstColor = Color3.fromRGB(150, 160, 175),
	},


	--[[
		GLOW MOTH - grotto moths that shed glowing dust that slows and stings, and dart at you.
		A small voxel creature (assets/voxel-enemies, third batch 2026-11-20):
		rigged and animated by Shared.Enemies.VoxelRigs.GlowMoth, fighting through
		ServerScriptService.Creatures.GlowMoth (on Creatures.VoxelMoves builders).
	]]
	GlowMoth = {
		asset = "GlowMoth",
		displayName = "Glow Moth",
		health = 25,
		movement = "Hop",
		trait = "GlowMoth",

		spawnBiomes = { "MushroomGrotto", LushHollow = { weight = 0.4 } },
		spawnWeight = 0.9,
		packSize = NumberRange.new(2, 3),

		speed = 9,
		aggroRange = 60,
		giveUpRange = 100,
		despawnSeconds = 45,

		contactRange = 3,
		contactDamage = 2,
		contactInterval = 1.2,

		gravity = 120,
		jumpPower = 42,
		maxHopDistance = 7,
		maxHopSpeed = 12,
		groundedSeconds = 0.12,
		windupSeconds = 0.1,

		sizeVariance = 0.06,

		stepUpBlocks = 1,
		scanUpBlocks = 3,
		scanDownBlocks = 8,

		lungeRange = 0,
		lungeJumpPower = 42,
		lungeMaxDistance = 8,
		lungeMaxSpeed = 12,
		lungeWindup = 0.35,
		lungeDamage = 2,
		lungeCooldown = 99,

		hitFlash = "Highlight",
		burstColor = Color3.fromRGB(110, 240, 255),
	},


	--[[
		EMBER BEETLE - basalt bombardier beetles: they turn and spray burning spray, or butt.
		A small voxel creature (assets/voxel-enemies, third batch 2026-11-20):
		rigged and animated by Shared.Enemies.VoxelRigs.EmberBeetle, fighting through
		ServerScriptService.Creatures.EmberBeetle (on Creatures.VoxelMoves builders).
	]]
	EmberBeetle = {
		asset = "EmberBeetle",
		displayName = "Ember Beetle",
		health = 35,
		movement = "Hop",
		trait = "EmberBeetle",

		spawnBiomes = { "MagmaDepths" },
		spawnWeight = 0.9,
		packSize = NumberRange.new(2, 3),

		speed = 9,
		aggroRange = 60,
		giveUpRange = 100,
		despawnSeconds = 45,

		contactRange = 3,
		contactDamage = 4,
		contactInterval = 1.2,

		gravity = 120,
		jumpPower = 42,
		maxHopDistance = 7,
		maxHopSpeed = 12,
		groundedSeconds = 0.12,
		windupSeconds = 0.1,

		sizeVariance = 0.06,

		stepUpBlocks = 1,
		scanUpBlocks = 3,
		scanDownBlocks = 8,

		lungeRange = 0,
		lungeJumpPower = 42,
		lungeMaxDistance = 8,
		lungeMaxSpeed = 12,
		lungeWindup = 0.35,
		lungeDamage = 4,
		lungeCooldown = 99,

		hitFlash = "Highlight",
		burstColor = Color3.fromRGB(255, 140, 50),
	},


	--[[
		CRYSTAL MITE - swarming geode mites: a quick bite and a flare of crystal shards.
		A small voxel creature (assets/voxel-enemies, third batch 2026-11-20):
		rigged and animated by Shared.Enemies.VoxelRigs.CrystalMite, fighting through
		ServerScriptService.Creatures.CrystalMite (on Creatures.VoxelMoves builders).
	]]
	CrystalMite = {
		asset = "CrystalMite",
		displayName = "Crystal Mite",
		health = 20,
		movement = "Hop",
		trait = "CrystalMite",

		spawnBiomes = { "PrismaticGeode" },
		spawnWeight = 0.9,
		packSize = NumberRange.new(3, 4),

		speed = 11,
		aggroRange = 60,
		giveUpRange = 100,
		despawnSeconds = 45,

		contactRange = 3,
		contactDamage = 3,
		contactInterval = 1.2,

		gravity = 120,
		jumpPower = 42,
		maxHopDistance = 7,
		maxHopSpeed = 12,
		groundedSeconds = 0.12,
		windupSeconds = 0.1,

		sizeVariance = 0.06,

		stepUpBlocks = 1,
		scanUpBlocks = 3,
		scanDownBlocks = 8,

		lungeRange = 0,
		lungeJumpPower = 42,
		lungeMaxDistance = 8,
		lungeMaxSpeed = 12,
		lungeWindup = 0.35,
		lungeDamage = 3,
		lungeCooldown = 99,

		hitFlash = "Highlight",
		burstColor = Color3.fromRGB(210, 140, 255),
	},


	--[[
		STAR SPRITE - little living stars of Starfall Hollow: motes of starlight and a spinning nova.
		A small voxel creature (assets/voxel-enemies, third batch 2026-11-20):
		rigged and animated by Shared.Enemies.VoxelRigs.StarSprite, fighting through
		ServerScriptService.Creatures.StarSprite (on Creatures.VoxelMoves builders).
	]]
	StarSprite = {
		asset = "StarSprite",
		displayName = "Star Sprite",
		health = 25,
		movement = "Hop",
		trait = "StarSprite",

		spawnBiomes = { "StarfallHollow" },
		spawnWeight = 0.9,
		packSize = NumberRange.new(2, 3),

		speed = 9,
		aggroRange = 60,
		giveUpRange = 100,
		despawnSeconds = 45,

		contactRange = 3,
		contactDamage = 3,
		contactInterval = 1.2,

		gravity = 120,
		jumpPower = 42,
		maxHopDistance = 7,
		maxHopSpeed = 12,
		groundedSeconds = 0.12,
		windupSeconds = 0.1,

		sizeVariance = 0.06,

		stepUpBlocks = 1,
		scanUpBlocks = 3,
		scanDownBlocks = 8,

		lungeRange = 0,
		lungeJumpPower = 42,
		lungeMaxDistance = 8,
		lungeMaxSpeed = 12,
		lungeWindup = 0.35,
		lungeDamage = 3,
		lungeCooldown = 99,

		hitFlash = "Highlight",
		burstColor = Color3.fromRGB(255, 230, 140),
	},

}

--[[
	AUTHORED ANIMATIONS, for an enemy rigged with an AnimationController
	(ArticulatedRig = true; see EnemyService.prepareModel). Played on the
	server by ServerScriptService.EnemyAnimator.

	Each entry is a placeholder until its animation is published. Publish it
	from the Animation Editor UNDER THE GROUP THAT OWNS THE GAME - an animation
	owned by anyone else will not play here - and replace the placeholder with
	the number from its rbxassetid:// link. A placeholder is skipped with one
	warning, so the enemy still works, just without that move.

	  Hover   looped idle float         priority Idle
	  Lunge   the charge                priority Action
	  Cast    spell windup and release  priority Action
	  Hurt    flinch when hit           priority Action2
	  Death   collapse                  priority Action4

	None of them moves RootPart: animate CoreJoint for a bob or a lean, and
	leave where the boss actually is to its behaviour and PivotTo.
	assets/signus-hallow/roblox/README.md has the publishing steps.
]]
EnemyConfig.Animations = {
	Signus = {
		Hover = "PUBLISH_SIGNUS_HOVER_AND_PASTE_ID",
		Lunge = "PUBLISH_SIGNUS_LUNGE_AND_PASTE_ID",
		Cast = "PUBLISH_SIGNUS_CAST_AND_PASTE_ID",
		Hurt = "PUBLISH_SIGNUS_HURT_AND_PASTE_ID",
		Death = "PUBLISH_SIGNUS_DEATH_AND_PASTE_ID",
	},
}

--[[
	The Training Dummy: a placed decor piece (Shared.Building.DecorCatalog)
	that takes hits like an enemy. Never spawned: DecorServer hands each placed
	one, and SpawnHub its own, to EnemyService.adopt, which registers the model
	where it stands. Its behaviour (ServerScriptService.Bosses.TrainingDummy)
	keeps it rooted and fills its health back up instead of letting it die, so
	it shows a name plate, damage numbers and hit flashes, and drops nothing.
	`adopted` keeps it out of the cap on live enemies, the spawner (no
	spawnBiomes) and the bestiary (not in Order); `asset` is the decor id.
]]
EnemyConfig.Definitions.TrainingDummy = {
	asset = "TrainingDummy",
	displayName = "Training Dummy",
	adopted = true,
	behaviour = "TrainingDummy",
	health = 500,
}

-- Stable order for anything that lists enemies to a human. The boss last,
-- because /spawn prints this and it is the one you scroll to on purpose.
EnemyConfig.Order = {
	"Ghost", "DemonEye", "BlueSlime", "GreenSlime",
	"SlimeEmperor", "AllSeeingEye", "Signus", "Blightborer",
	"ServantEye", "Blightling",
	"Lasereye", "Snowman", "GreenWasp", "Shrike", "Cobra", "RainbowSlime", "GreenSpider", "EvilRat", "Gorilla", "Pentasaurus", "WormyHorror", "FootedPiranha", "PitDevil", "CrabMonster", "Longleg", "ZombieRat", "LavaGolem", "BatMutant", "Rooster", "Auroch", "LizardWarrior", "VampireDuck", "SpottedDemon", "Beagle", "BeisaOryx", "Bronto", "GreenRaptor", "Cannon", "PinkyDemon", "HandlessNorg", "AxeGolem",
	"AshenLich", "BrassSentinel", "MantisReaver", "MoonmothMatriarch", "Sporeking", "RimewyrmDrake", "AbyssalKraken", "Shardstinger", "Gloomrider", "TempestDjinn",
	"Gorehound", "CrimsonThrall", "Heartbeast", "RimebackYeti", "BlizzardWraith", "BileToad", "BlightCultist", "StarhornUnicorn", "VoltailEel", "RockjawMole",
	"Shroomling", "MagmaSalamander", "EmberImp", "GeodeGolem", "PrismBeetle", "AstralStalker", "Starseer", "VineLurker", "MossTortoise", "GlacierCrab", "LanternAngler", "Scarecrow", "ThornbackBoar", "DuneMummy", "ScarabBeetle", "SandWyrm", "FrostfangWolf", "WoollyTusker", "LumenOwl", "RotCentipede",
	"AncientTreant", "SandSphinx", "FrostTitan", "Seraph", "MireHydra", "CaveTroll", "MeadowHare", "Bumblebee", "BogFrog", "Mosquito", "SandScorpion", "Penguin", "Pixie", "RotGrub", "BloodTick", "PillBug", "GlowMoth", "EmberBeetle", "CrystalMite", "StarSprite",
	"Goblin", "GoblinBomber", "GoblinOgre", "Mudmask", "MudmaskBrute", "Zombie", "FrozenZombie", "Husk", "SkeletonArcher", "SkeletonWarrior",
}

--[[
	The model in `folder` for an `asset` name: the exact name, or failing that
	one that differs only in spaces and capitals - so "Demon Eye" in the
	Explorer still answers to "DemonEye" here.
]]
function EnemyConfig.findAsset(folder: Instance, asset: string): Instance?
	local exact = folder:FindFirstChild(asset)
	if exact then
		return exact
	end

	local wanted = string.lower((string.gsub(asset, "%s", "")))
	for _, child in ipairs(folder:GetChildren()) do
		if string.lower((string.gsub(child.Name, "%s", ""))) == wanted then
			return child
		end
	end
	return nil
end

-- Fails loudly at require time rather than leaving you to work out at runtime
-- why a spawned enemy is sitting still.
function EnemyConfig.validate()
	assert(
		type(EnemyConfig.SizeVariance) == "number"
			and EnemyConfig.SizeVariance >= 0 and EnemyConfig.SizeVariance < 1,
		"[EnemyConfig] SizeVariance must be a fraction between 0 and 1"
	)

	for _, name in ipairs(EnemyConfig.Order) do
		local def = EnemyConfig.Definitions[name]
		assert(def, string.format("[EnemyConfig] '%s' is in Order but has no definition", name))
	end

	for name, def in pairs(EnemyConfig.Definitions) do
		local label = string.format("[EnemyConfig] '%s'", name)

		assert(type(def.asset) == "string" and def.asset ~= "", label .. " needs an asset name")
		assert(type(def.health) == "number" and def.health > 0, label .. " needs positive health")

		--[[
			A creature with a behaviour module is checked no further.

			Everything below this is the built-in movement, and EnemyService
			consults none of it for one that drives itself. Demanding a hop
			speed and a contact interval off a boss that has neither would be
			this file insisting on answers to questions nobody asks - and the
			numbers invented to satisfy it would then look like real ones.
		]]
		if def.behaviour ~= nil then
			assert(
				type(def.behaviour) == "string" and def.behaviour ~= "",
				label .. " has a behaviour that is not a module name"
			)
			continue
		end

		assert(
			def.movement == "Fly" or def.movement == "Hop",
			label .. " has movement '" .. tostring(def.movement) .. "'; expected Fly or Hop"
		)
		assert(type(def.speed) == "number" and def.speed > 0, label .. " needs a positive speed")
		-- Checked before giveUpRange, which compares against it.
		assert(
			type(def.aggroRange) == "number" and def.aggroRange > 0,
			label .. " needs a positive aggroRange"
		)
		assert(
			type(def.contactRange) == "number" and def.contactRange > 0,
			label .. " needs a positive contactRange"
		)
		assert(
			type(def.contactInterval) == "number" and def.contactInterval > 0,
			label .. " needs a positive contactInterval, or it would hit every tick"
		)
		assert(
			def.giveUpRange == nil or def.giveUpRange >= def.aggroRange,
			label .. " gives up closer than it aggros, so it would flicker in and out of chasing"
		)
		-- Below -1 a scale would flip the model inside out; the sane range is
		-- far narrower than that, but this is the bound that matters.
		assert(
			def.sizeVariance == nil
				or (type(def.sizeVariance) == "number" and def.sizeVariance >= 0 and def.sizeVariance < 1),
			label .. " sizeVariance must be a fraction between 0 and 1"
		)

		--[[
			`bounce` on a FLYER is refused rather than ignored.

			The three shapes it drives are crouch, launch and land, and a thing
			that never touches the ground has none of them. Silently doing
			nothing would leave somebody adding the flag to a ghost and staring
			at it, waiting.
		]]
		if def.bounce ~= nil then
			assert(
				type(def.bounce) == "boolean",
				label .. " bounce must be true or false"
			)
			assert(
				not def.bounce or def.movement == "Hop" or def.behaviour ~= nil,
				label .. " has bounce but does not hop; the squash and stretch are a JUMP"
			)
		end

		assert(
			def.bodyPart == nil or type(def.bodyPart) == "string",
			label .. " bodyPart must be the name of a part in the model"
		)
		assert(
			def.trait == nil or (type(def.trait) == "string" and def.trait ~= ""),
			label .. " trait must name a module in ServerScriptService.Creatures"
		)

		if def.movement == "Hop" then
			assert(
				type(def.gravity) == "number" and def.gravity > 0,
				label .. " is a Hop enemy and needs positive gravity, or it never lands"
			)
			assert(
				type(def.jumpPower) == "number" and def.jumpPower > 0,
				label .. " needs a positive jumpPower; the jump is what moves it"
			)
			assert(
				type(def.groundedSeconds) == "number" and def.groundedSeconds >= 0,
				label .. " needs groundedSeconds"
			)
			assert(
				type(def.lungeDamage) == "number" and def.lungeDamage >= def.contactDamage,
				label .. " lunges for less than it does by touch, which makes the lunge a "
					.. "downgrade and the telegraph a lie"
			)
			assert(
				type(def.lungeWindup) == "number" and def.lungeWindup > def.windupSeconds,
				label .. " telegraphs its lunge no longer than an ordinary hop, so there is "
					.. "nothing to read and nothing to dodge"
			)
			assert(
				type(def.stepUpBlocks) == "number" and def.stepUpBlocks >= 0,
				label .. " needs stepUpBlocks, or it cannot decide what is a wall"
			)
			assert(
				type(def.scanUpBlocks) == "number" and def.scanUpBlocks >= def.stepUpBlocks,
				label .. " must scan at least as far up as it can step, or it would never "
					.. "see the ledge it is allowed to climb"
			)
			assert(
				type(def.scanDownBlocks) == "number" and def.scanDownBlocks > 0,
				label .. " needs scanDownBlocks, or it has no ground to find below itself"
			)
		end
	end
end

return EnemyConfig
