# BlockBound first-time experience (FTUE v3)

What the tutorial does, why, what it measures and what to test next. The code
lives in `ServerScriptService/TutorialService.lua` (state, rewards, skip),
`ServerScriptService/TutorialTelemetry.lua` (dashboard events),
`StarterPlayerScripts/TutorialClient.client.lua` (what is on screen) and
`Shared/UI/Tutorial*.lua` (the drawing; every word is in `TutorialSteps`).
Evidence tags refer to the research packet: R = Roblox Creator Hub,
V = LihFolk vault notes (CC BY 4.0), P = research papers, T = Tizzy RBLX videos.

**On screen (round 2, 2026-11-30):** one objective bar (`TutorialBar`) in the
middle of Roblox's top bar row, tan like the hotbar and ISLANDS button: the
step's picture, STEP n OF 5 / NEXT UP, the title, a progress strip and a
count. A parchment card drops under it with the how-to, tick boxes and
buttons when something new arrives, on hover, or on click (a click pins it).
It folds after about 7 s and while crafting, and it steps right of the
hotbar (or below it) rather than covering it. The aspect choice
(`TutorialChoice`) is three aspect cards read from AspectConfig (name, tier,
line, abilities on their keys) with select-then-CLAIM (1/2/3 and Enter work)
and a centred reveal.

## 1. Diagnosis

- **Promise:** a blocky world where you chop, mine and craft, then fight with
  elemental powers and build your own island.
- **Core loop:** gather (chop or mine) -> craft a better tool or station ->
  use it to reach or beat something harder -> gather more.
- **Main verb:** harvesting with a tool. The first one is chopping a tree.
- **First payoff:** the tree falls and wood lands in the bag (about 1-2 min
  from join with an ~8 s walk). The bigger payoff is beating the training
  slime with a freshly claimed aspect: TRAINING COMPLETE and 100 coins.
- **Independent proof:** after the steps, make a Stone Pickaxe with no arrow,
  no path and no step card. Only the NEXT UP goal and help you have to ask for.
- **Return goal:** the NEXT UP chain (furnace, coal, copper, copper ingot),
  then the quest book.

Measured friction (Studio, 2026-11-30): the nearest choppable tree is
113-124 studs from spawn (the village is protected), and the player spawns
facing the shrine with the tree **behind** them.

## 2. Beat sheet

| Window | Beat | Player sees | Done when (server) |
| --- | --- | --- | --- |
| after loading | Ready | Card "CHOP A TREE", axe put in hand once, camera swings toward the path, glowing tiles lead to the nearest tree, marker over it | - |
| ~10-30 s | Chop | "Follow the lights to a tree, then click it with your axe [n]" | first chop: `FirstChop` diagnostic |
| ~20-60 s | Payoff 1 | tree falls, "+ WOOD!" | tree felled |
| next 30 s | Craft | "Press [B]... planks, then a crafting table", planks box ticks | CraftingTable crafted |
| next 20 s | Aspect | "Press [Tab]", three aspect cards (Ember, Tide, Gale) with their abilities on Z/X/V; select, then CLAIM | aspect claimed |
| next 30 s | Fight | training slime (0.4x damage) in front, path + marker, sword put in hand if hands are empty | any kill |
| finale | Payoff 2 | TRAINING COMPLETE / +100 COINS / what coins are for | reward paid once |
| choice | Island | GO TO MY ISLAND or LATER (the ISLANDS button stays in the top bar) | arrival, or LATER |
| 5-10 min | Independent repeat | NEXT UP: Mine 3 Stone, Craft 2 Sticks, Craft a Stone Pickaxe (counts tick from the bag) | quest `stone_age` |
| as needed | Tips, once each | village, nightfall, underground, first knock-out | tip shown |

**Hint ladder** (`TutorialSteps.Hints`), counted in active seconds (stops
while dead, in an unrelated menu, or walking toward the tree):

| Step | Rung 1: coach line | Rung 2: SHOW ME HOW |
| --- | --- | --- |
| tree | 20 s: "Follow the glowing path to a tree" (far) / "Click the tree with your axe [n]" (near) | 40 s |
| table | 10 s: "Press [B] to open crafting" / "Pick Wood Planks, then press CRAFT" (window open) | 30 s |
| ability | 8 s: "Press [Tab] to claim an aspect" | 25 s |
| fight | 15 s: "Cast Fireball [Z] at the slime" | 35 s |

All timings are starting hypotheses (R02 recommends timing hints by playtest).

## 3. State table

| State | Entry | Completion proof | Saved | Rejoin / death | Skip |
| --- | --- | --- | --- | --- | --- |
| tree | new save or /tutorial | server `TreeFelled` | `step` | resumes; path re-aims | -> done |
| table | tree done | server craft of CraftingTable (skipped if one is already carried) | `step` | resumes | -> done |
| ability | table done | server grants the aspect | `chosen`, `ability` | resumes | -> done, aspect owed |
| fight | aspect claimed | server kill credit | `step` | slime re-summoned on "ready"; despawned on death | -> done |
| island | slime beaten | arrival on the island place or LATER | `island` | card waits | not offered |
| done | any of the above | - | `tips`, `repeated` | tracker rebuilds from quests | - |

Saved as the `tutorial` section (v3) of the inventory record. The training
reward is paid once per save ever (`rewarded`), and v2 saves are not paid
backwards. A skipped player who had not claimed an aspect is offered the three
cards the next time the Tab menu opens (`TutorialPowerOwed`).

## 4. Telemetry dictionary

Onboarding funnel (`LogOnboardingFunnelStepEvent`), server-confirmed, only
for the cohort `v3` (a save with no tutorial record **and** an empty bag),
never after a skip (Roblox fills in earlier steps when a later one is logged):

| # | Step | Proof |
| --- | --- | --- |
| 1 | Joined | first load into the tutorial |
| 2 | TreeFelled | HarvestServer felled a tree on the tree step |
| 3 | PlanksCrafted | CraftingServer crafted planks (or the table) on the table step |
| 4 | TableCrafted | CraftingServer crafted the table on the table step |
| 5 | PowerChosen | AbilityLoadout granted the aspect |
| 6 | TrainingDone | EnemyService credited a kill on the fight step |
| 7 | StoneTool | QuestService completed `stone_age` after the steps were finished for real |

Diagnostics (`LogCustomEvent`, CustomField01 = "v3"): `FTUE_FirstChop`,
`FTUE_ControlReady` (value = seconds to control), `FTUE_Hint` (step, level),
`FTUE_Help` (step), `FTUE_Skipped` (step), `FTUE_Resumed` (step),
`FTUE_Island` (later / arrived), `FTUE_Tip` (tip), `FTUE_Died` (step).
Economy: one `Source` of 100 Coins, type `Onboarding`, sku `TutorialReward`.

In Studio nothing reaches the dashboard; `/tutorial log` prints what would
have been sent this server. Verify step counts and branches in a published
build before trusting the charts (R05).

**Baseline to read per cohort:** cumulative and step-to-step conversion with
numerators and denominators, `ControlReady` median and slow tail, hint rate
per step, skip rate and the step skipped from, first-session curve at 30 s,
60 s, 90 s, 5 min, 10 min, D1/D7 only for matured cohorts, split by first
device.

## 5. Cold playtest script

Fresh save (change `KeyPrefix` in the Studio copy only, as in the test
route), a real phone plus a computer. Say only what the game page says. Note
every intervention with its time.

Debrief: What did you think you could do when you arrived? What made the
tree fall? Where would you go next? How would you make a stone pickaxe
without the card? When, if ever, would you have left, and why?

## 6. First experiment (when traffic allows)

- **Hypothesis:** new players leave or stall between control and the first
  chop because the tree is ~120 studs away and behind them.
- **Change already shipped as a usability fix:** path + camera swing.
- **Experiment X1:** camera swing on vs off (`faceTarget` in TutorialClient).
  Primary = TreeFelled per eligible join. Guardrails = TrainingDone per join,
  ControlReady time, D1.
- **Next candidates:** hint timing (X3), a choppable "practice tree" just
  inside the south gate if the walk still costs players.
- **Rollback:** a ConfigService flag or a revert of TutorialClient; the server
  state is backwards compatible with v2 saves.

## 7. Verified in Studio (2026-11-30)

New save (throwaway key): every step advanced on the real remotes, the axe
was put in hand, the camera turned to face the tree (character still facing
the shrine), coach lines and SHOW ME HOW fired on stall, the celebration and
reward paid once, LATER finished the steps, NEXT UP showed and moved on to the
furnace when a Stone Pickaxe arrived, funnel steps 1-7 fired in order, skip
paid the reward and the owed aspect appeared in the Tab menu, and a rejoin on
the table step resumed there with `FTUE_Resumed`.

Not verified here: the island arrival (teleports do not run in Studio), a
real phone, gamepad (the game has no gamepad bindings to name yet), and the
published dashboard.

## 8. Evidence trail

- Path, camera swing, auto-equip, starter tools: R01, R02, V01 (spawn facing
  the target, visual trails), T01 (skip needless hotbar operations).
- Hint ladder in active time, one goal on screen: R02, V01, P01.
- Celebration proportional to the act, reward that is not a pop-up: V01,
  R01, R04; TrainingDone before the island choice keeps the trip optional.
- NEXT UP chain and the faded independent repeat: V01 case study version E,
  P07 (fading worked steps), R04.
- Tips at the moment of need, once each, spaced: R02, V04.
- Skip that pays the finale reward and keeps the aspect owed: V01 section 8.
- Funnel only for a clean cohort, skips as diagnostics: R05, R06.
