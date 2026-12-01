--[[
	TutorialService

	The first minutes in Blockbound, on the server: which step each player is
	on, what finishes it, the training slime, the training reward, the skip,
	and which just-in-time tips a player has already seen. The words and the
	drawing are the client's - Shared.UI.TutorialSteps and the Tutorial* UI
	modules, run by StarterPlayerScripts.TutorialClient. This file only decides.
	What reaches the Creator Dashboard is TutorialTelemetry's.

		TutorialService.Start(player)                 bag loaded: tools, resume, publish
		TutorialService.TreeChopped(player)           HarvestServer, on any chop that lands
		TutorialService.TreeFelled(player)            HarvestServer, on a felled tree
		TutorialService.Crafted(player, item)         CraftingServer, on any craft
		TutorialService.EnemyDefeated(player)         EnemyService, on any kill
		TutorialService.QuestsCompleted(player, ids)  QuestService, newly completed quests
		TutorialService.Reset(player)                 /tutorial: back to the first step

	THE STEPS

		tree      fell one tree with the axe handed out here
		table     craft planks, then a crafting table
		ability   pressing Tab opens a choice of the three common attacks
		fight     a slime is summoned in front of the player; any kill counts.
		          Winning is the payoff: the training reward is paid, once
		island    travel home through the guide's button, or "later"
		done

	After "done" the tutorial is over but not gone: the client shows a NEXT UP
	goal from the quest trunk (a Stone Pickaxe next), with no arrow - the
	independent repeat of the loop the steps taught - and tips at the moment
	they matter (TutorialSteps.Tips). Their ids are kept here so each shows once.

	The step is published as the player's "TutorialStep" attribute, and that
	is all the client reads to know where it is. A step only ever moves on
	from the one the player is actually on, so an event that arrives late or
	twice changes nothing. Every step can be re-entered from a fresh join: the
	slime is summoned again on "ready", the island card waits, the tools are
	re-checked.

	SKIPPING

	"skip" (behind a confirm on the client) ends the steps wherever they are
	and pays the training reward, so a skipper is never worse off. Their
	starter tools stay. If they skipped before choosing a power, the choice is
	owed rather than lost: the Tab menu offers it the next time it opens
	(TutorialPowerOwed). A skip is a diagnostic, never a funnel step.

	SAVED WITH THE INVENTORY

	A section of the inventory's record, like the ability loadout: one key and
	one session lock. A player with no record - new, or a session that could
	not read theirs - starts from the beginning. Step ids are saved, never
	indices, and RENAMED maps any retired id to the nearest current one.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared:WaitForChild("Net"):WaitForChild("Remotes"))
local PlaceConfig = require(Shared:WaitForChild("PlaceConfig"))
local AbilityConfig = require(Shared:WaitForChild("Abilities"):WaitForChild("AbilityConfig"))
local AspectConfig = require(Shared.Abilities:WaitForChild("AspectConfig"))

local InventoryStore = require(ServerScriptService:WaitForChild("InventoryStore"))
local InventoryService = require(ServerScriptService:WaitForChild("InventoryService"))
local AbilityLoadout = require(ServerScriptService:WaitForChild("AbilityLoadout"))
local CoinService = require(ServerScriptService:WaitForChild("CoinService"))
local Telemetry = require(ServerScriptService:WaitForChild("TutorialTelemetry"))

local Action = Remotes.ensure("TutorialAction", "RemoteEvent")

local TutorialService = {}

TutorialService.Steps = { "tree", "table", "ability", "fight", "island", "done" }

-- Retired step ids -> the nearest current one. Empty while nothing is retired;
-- a step renamed later goes here so a save made mid-tutorial still loads.
local RENAMED = {}

-- The starter abilities of the three aspects the Tab menu offers (Ember, Tide,
-- Gale); a claim may name the aspect or the ability. Echo Step and Block Wall
-- are common too, but neither is something you kill a slime with.
TutorialService.Choices = { "Fireball", "WindBurst", "WaterBlade" }

-- Handed out once per save, and only if the bag does not already hold one.
-- The axe is what step one needs, the sword finishes the slime, and the
-- pickaxe is the rest of the game.
local STARTER_TOOLS = { "WoodAxe", "WoodSword", "WoodPickaxe" }

-- Paid once per save, on beating the training slime or on skipping. About one
-- Wish Star's worth at the Starfall Merchant (WishConfig.CoinPrice.Base).
TutorialService.RewardCoins = 100

-- The tips the client may show, once each (TutorialSteps.Tips has the words).
local TIPS = { village = true, night = true, underground = true, defeated = true }

-- The quest whose completion, after the steps, is the independent repeat.
local REPEAT_QUEST = "stone_age"

-- The training slime: what is summoned, how far in front of the player, and
-- how long after it goes missing (wandered off and despawned) a new one is.
local SLIME_KINDS = { "BlueSlime", "GreenSlime" }
local SLIME_DISTANCE = 16
local SLIME_RESPAWN = 4

-- How hard it hits, against a wild one. A wild slime takes a new player who
-- stands still from full to nothing in about twenty seconds; this is the
-- first fight anyone has, with a power they have had for ten seconds.
local SLIME_DAMAGE_SCALE = 0.4

-- Between two requests of the same kind from one client.
local MIN_INTERVAL = 0.4

-- Hint levels the client may report (TutorialSteps.Hints).
local MAX_HINT_LEVEL = 3

local stepIndex = {}
for index, id in ipairs(TutorialService.Steps) do
	stepIndex[id] = index
end

local choiceSet = {}
for _, name in ipairs(TutorialService.Choices) do
	choiceSet[name] = true
end

--[[
	player -> state

		step        the step id
		chosen      what was picked in the Tab menu
		ability     the one the tutorial ADDED (what /tutorial takes back); nil
		            when the pick was something they already carried
		granted     { [tool] = true } starter tools handed out
		cohort      Telemetry.Version when this save started the tutorial new
		            under it: only these players feed the funnel
		skipped     the rest was skipped
		completed   training beaten, or skipped: the steps are behind them
		rewarded    the training reward has been paid (once per save, ever)
		island      "later" or "arrived", once chosen
		tips        { [id] = true } tips already shown
		repeated    the independent repeat has been counted

	Weak-keyed, like AbilityLoadout's loadouts: the entry has to outlive the
	player until the leave-save has read it.
]]
local states = setmetatable({}, { __mode = "k" })
local encounters = {}
local lastRequestAt = {}
-- player -> { [key] = true }: hints already reported this session.
local hintsSent = {}

local function newState()
	return {
		step = "tree", chosen = nil, ability = nil, granted = {},
		cohort = nil, skipped = false, completed = false, rewarded = false,
		island = nil, tips = {}, repeated = false,
		-- Not saved: set while loading.
		fresh = true, resumed = false,
	}
end

local function stateFor(player)
	local state = states[player]
	if not state then
		state = newState()
		states[player] = state
	end
	return state
end

local function enemyService()
	-- Late: EnemyService reaches back into this module on every kill.
	return require(ServerScriptService:WaitForChild("EnemyService"))
end

local function isPlayer(value): boolean
	return typeof(value) == "Instance" and value:IsA("Player")
end

local function slotOf(player, abilityName): number?
	for slot, name in ipairs(AbilityLoadout.get(player)) do
		if name == abilityName then
			return slot
		end
	end
	return nil
end

-- The funnel is only for this cohort, and never after a skip.
local function funnel(player, name)
	local state = states[player]
	if state and state.cohort == Telemetry.Version and not state.skipped then
		Telemetry.step(player, name)
	end
end

-- A power was skipped past and never chosen: the Tab menu still offers it.
local function powerOwed(player, state): boolean
	return state.skipped and state.chosen == nil and AbilityLoadout.aspect(player) == nil
end

local function tipList(state): string
	local ids = {}
	for id in pairs(state.tips) do
		table.insert(ids, id)
	end
	table.sort(ids)
	return table.concat(ids, ",")
end

--[[
	The attributes the client reads. The step goes last, so that by the time
	the client hears the step change, the pick and its key are already there.
]]
local function publish(player)
	local state = stateFor(player)

	local slot = state.chosen and slotOf(player, state.chosen)
	local key = slot and AbilityConfig.keyForSlot(slot)

	player:SetAttribute("TutorialChosen", state.chosen)
	player:SetAttribute("TutorialKey", key and key.Name)
	player:SetAttribute("TutorialAbility", state.ability)
	player:SetAttribute("TutorialSkipped", state.skipped or nil)
	player:SetAttribute("TutorialCompleted", state.completed or nil)
	player:SetAttribute("TutorialPowerOwed", powerOwed(player, state) or nil)
	player:SetAttribute("TutorialTips", tipList(state))
	player:SetAttribute("TutorialStep", state.step)
end

local function say(player, message)
	player:SetAttribute("TutorialMessage", message)
end

-- ---------------------------------------------------------------------------
-- Saving
-- ---------------------------------------------------------------------------

InventoryStore.registerSection("tutorial", function(player)
	local state = states[player]
	if not state then
		return nil
	end

	local granted = {}
	for name, given in pairs(state.granted) do
		if given then
			granted[name] = true
		end
	end

	local tips = {}
	for id in pairs(state.tips) do
		table.insert(tips, id)
	end

	return {
		v = 3,
		step = state.step,
		chosen = state.chosen,
		ability = state.ability,
		granted = granted,
		cohort = state.cohort,
		skipped = state.skipped or nil,
		completed = state.completed or nil,
		rewarded = state.rewarded or nil,
		island = state.island,
		tips = tips,
		repeated = state.repeated or nil,
	}
end, function(player, value)
	local hasRecord = type(value) == "table" and value.step ~= nil
	value = if type(value) == "table" then value else {}

	local state = newState()
	states[player] = state

	local function choice(name)
		return if type(name) == "string" and choiceSet[name] then name else nil
	end

	local step = RENAMED[value.step] or value.step
	state.step = if stepIndex[step] then step else "tree"
	state.chosen = choice(value.chosen)
	state.ability = choice(value.ability)
	state.fresh = not hasRecord

	for _, name in ipairs(STARTER_TOOLS) do
		state.granted[name] = type(value.granted) == "table" and value.granted[name] == true
	end

	state.cohort = if type(value.cohort) == "string" then value.cohort else nil
	state.skipped = value.skipped == true
	-- v2 saves have no `completed`: anyone past the fight had beaten it.
	state.completed = value.completed == true or stepIndex[state.step] >= stepIndex.island
	-- A save from before the reward existed (v2) is not paid it backwards.
	state.rewarded = value.rewarded == true or (hasRecord and value.v ~= 3)
	state.island = if value.island == "later" or value.island == "arrived" then value.island else nil
	state.repeated = value.repeated == true

	if type(value.tips) == "table" then
		for _, id in ipairs(value.tips) do
			if TIPS[id] then
				state.tips[id] = true
			end
		end
	end

	-- Loaded part way through: worth knowing how often that happens.
	state.resumed = hasRecord and state.step ~= "tree" and state.step ~= "done"

	publish(player)
end)

-- ---------------------------------------------------------------------------
-- Steps
-- ---------------------------------------------------------------------------

local function ownsItem(player, itemName): boolean
	local inventory = InventoryService.GetInventory(player)
	return inventory ~= nil and inventory:Count(itemName) > 0
end

local despawnEncounter

-- The training reward, once per save. Retried on a later join if the coins
-- could not be paid (coins not loaded yet).
local function payReward(player, state): boolean
	if state.rewarded then
		return false
	end
	if not CoinService.add(player, TutorialService.RewardCoins) then
		return false
	end
	state.rewarded = true
	InventoryStore.markDirty(player)
	Telemetry.reward(player, TutorialService.RewardCoins, CoinService.get(player) or 0)
	return true
end

local function setStep(player, step)
	local state = stateFor(player)
	if state.step == step then
		return
	end

	state.step = step
	say(player, nil)

	-- A table already in the bag is a table already made: a player who works
	-- ahead, or replays the tutorial, is not asked to make another.
	if step == "table" and ownsItem(player, "CraftingTable") then
		state.step = "ability"
	end

	-- Already home. Only a replay gets here, since the first trip is the step.
	if state.step == "island" and PlaceConfig.isIsland() then
		state.step = "done"
		player:SetAttribute("TutorialArrived", true)
	end

	if state.step ~= "fight" then
		despawnEncounter(player)
	end

	publish(player)
	InventoryStore.markDirty(player)
end

-- Moves on only from `from`: the event has to be the one the step is waiting for.
local function advance(player, from, to): boolean
	if states[player] and states[player].step == from then
		setStep(player, to)
		return true
	end
	return false
end

local function grantTools(player)
	local inventory = InventoryService.GetInventory(player)
	if not inventory then
		return
	end

	local state = stateFor(player)
	local changed = false

	-- One flag per tool, so a bag with room for only some of them gets the
	-- rest on a later join rather than never.
	for _, name in ipairs(STARTER_TOOLS) do
		if not state.granted[name] then
			if inventory:Count(name) > 0 or InventoryService.AddItemByName(player, name, 1) then
				state.granted[name] = true
				changed = true
			end
		end
	end

	if changed then
		InventoryStore.markDirty(player)
		InventoryService.SaveAndSync(player)
	end
end

local function bagIsEmpty(player): boolean
	local inventory = InventoryService.GetInventory(player)
	if not inventory then
		return false
	end
	for _, slot in pairs(inventory.data or {}) do
		if type(slot) == "table" and (slot.count or 0) > 0 then
			return false
		end
	end
	return true
end

function TutorialService.Start(player)
	if not InventoryService.GetInventory(player) then
		return
	end

	local state = stateFor(player)

	--[[
		The funnel's cohort: a save with no tutorial record and an empty bag
		is a new player. Someone who played before the tutorial existed has a
		bag, plays the steps all the same, and stays out of the numbers.
	]]
	if state.fresh and state.cohort == nil and bagIsEmpty(player) then
		state.cohort = Telemetry.Version
		InventoryStore.markDirty(player)
	end
	state.fresh = false

	grantTools(player)

	funnel(player, "Joined")
	if state.resumed then
		state.resumed = false
		Telemetry.event(player, "Resumed", nil, state.step)
	end

	-- The trip home is what finishes the island step, and arriving is the trip.
	if PlaceConfig.isIsland() and state.step == "island" then
		state.step = "done"
		state.island = "arrived"
		player:SetAttribute("TutorialArrived", true)
		InventoryStore.markDirty(player)
		Telemetry.event(player, "Island", nil, "arrived")
	end

	-- Earned and not paid (coins were not loaded in time): paid now.
	if state.completed and not state.rewarded then
		task.defer(payReward, player, state)
	end

	publish(player)
	player:SetAttribute("TutorialReady", true)
end

function TutorialService.TreeChopped(player)
	local state = states[player]
	if state and state.step == "tree" and state.cohort == Telemetry.Version then
		Telemetry.event(player, "FirstChop", nil, nil, nil, true)
	end
end

function TutorialService.TreeFelled(player)
	if advance(player, "tree", "table") then
		funnel(player, "TreeFelled")
	end
end

function TutorialService.Crafted(player, item)
	local state = states[player]
	if not state then
		return
	end
	if item == "WoodPlank" and state.step == "table" then
		funnel(player, "PlanksCrafted")
	elseif item == "CraftingTable" and state.step == "table" then
		funnel(player, "PlanksCrafted")
		advance(player, "table", "ability")
		funnel(player, "TableCrafted")
	end
end

-- The training slime is beaten: the payoff. Celebrated on the client (the
-- TutorialCelebrate counter), paid here.
local function finishTraining(player)
	local state = stateFor(player)
	state.completed = true
	local paid = payReward(player, state)
	player:SetAttribute("TutorialRewarded", if paid then TutorialService.RewardCoins else nil)
	player:SetAttribute("TutorialCelebrate", (player:GetAttribute("TutorialCelebrate") or 0) + 1)
	funnel(player, "TrainingDone")
	setStep(player, "island")
end

function TutorialService.EnemyDefeated(player)
	if isPlayer(player) and states[player] and states[player].step == "fight" then
		finishTraining(player)
	end
end

--[[
	Quests newly completed (QuestService). The repeat counts only after the
	steps were finished for real - not skipped, and not made during them.
]]
function TutorialService.QuestsCompleted(player, ids)
	local state = states[player]
	if not state or state.repeated or state.skipped or state.step ~= "done" then
		return
	end
	for _, id in ipairs(ids) do
		if id == REPEAT_QUEST then
			state.repeated = true
			InventoryStore.markDirty(player)
			funnel(player, "StoneTool")
			return
		end
	end
end

--[[
	Back to the first step, for /tutorial.

	Takes back the ability the tutorial gave, if it is still carried, so the
	Tab menu's choice is a real choice again; and forgets which tools were
	handed out, so an axe that has since been lost is handed out again. Tools
	still in the bag are not doubled - grantTools checks. The reward is not
	paid twice: `rewarded` survives. Tips are forgotten, so they can be seen
	again.
]]
function TutorialService.Reset(player)
	local state = stateFor(player)

	-- The tutorial granted the chosen ability's aspect; take that back.
	if state.ability and AbilityLoadout.aspect(player) == AspectConfig.aspectOf(state.ability) then
		AbilityLoadout.clearAspect(player)
	end

	state.chosen = nil
	state.ability = nil
	table.clear(state.granted)
	table.clear(state.tips)
	state.step = "tree"
	state.skipped = false
	state.completed = false
	state.island = nil
	state.repeated = false
	hintsSent[player] = nil

	despawnEncounter(player)
	say(player, nil)
	player:SetAttribute("TutorialArrived", nil)
	player:SetAttribute("TutorialRewarded", nil)

	-- Bumped so the client restarts from the welcome even if the step it saw
	-- last was already "tree". Before the step is published, so the client
	-- hears "start again" first rather than turning the page backwards.
	player:SetAttribute("TutorialRun", (player:GetAttribute("TutorialRun") or 0) + 1)

	grantTools(player)
	publish(player)
	InventoryStore.markDirty(player)
end

-- ---------------------------------------------------------------------------
-- The choice
-- ---------------------------------------------------------------------------

local function choose(player, abilityName)
	-- The cards claim an aspect by name (Ember); the step keeps the ability
	-- the slime is fought with (Fireball), the aspect's first.
	local aspect = AspectConfig.get(abilityName)
	if aspect and aspect.abilities and choiceSet[aspect.abilities[1]] then
		abilityName = aspect.abilities[1]
	end
	local state = stateFor(player)
	local owed = powerOwed(player, state)
	if (state.step ~= "ability" and not owed) or not choiceSet[abilityName] then
		return
	end

	--[[
		The choice is an ability, and what it grants is that ability's aspect
		(Fireball -> Ember), which becomes the active one. A player who already
		uses an aspect keeps it - the tutorial never replaces one, since a
		replaced aspect is gone - and fights with what they have.
	]]
	if AbilityLoadout.aspect(player) == nil then
		local where, why = AbilityLoadout.grantAspect(player, AspectConfig.aspectOf(abilityName), "tutorial")
		if not where then
			say(player, why)
			return
		end
		state.ability = abilityName
	end

	state.chosen = abilityName

	if owed then
		-- Claimed after a skip: no fight to go to.
		publish(player)
		InventoryStore.markDirty(player)
		return
	end

	funnel(player, "PowerChosen")
	setStep(player, "fight")
end

-- ---------------------------------------------------------------------------
-- Skip, later, tips and diagnostics
-- ---------------------------------------------------------------------------

local function skip(player)
	local state = stateFor(player)
	if state.step == "done" then
		return
	end

	Telemetry.event(player, "Skipped", nil, state.step)
	state.skipped = true
	state.completed = true
	local paid = payReward(player, state)
	player:SetAttribute("TutorialRewarded", if paid then TutorialService.RewardCoins else nil)
	setStep(player, "done")
end

local function later(player)
	local state = stateFor(player)
	if state.step ~= "island" then
		return
	end
	state.island = "later"
	Telemetry.event(player, "Island", nil, "later")
	setStep(player, "done")
end

local function tipShown(player, id)
	local state = stateFor(player)
	if not TIPS[id] or state.tips[id] then
		return
	end
	state.tips[id] = true
	InventoryStore.markDirty(player)
	player:SetAttribute("TutorialTips", tipList(state))
	Telemetry.event(player, "Tip", nil, id)
end

-- A hint the client actually showed. Once per step and level per session.
local function hintShown(player, level)
	local state = stateFor(player)
	if type(level) ~= "number" or level ~= math.floor(level) or level < 1 or level > MAX_HINT_LEVEL then
		return
	end
	local sent = hintsSent[player]
	if not sent then
		sent = {}
		hintsSent[player] = sent
	end
	local key = state.step .. ":" .. level
	if sent[key] then
		return
	end
	sent[key] = true
	Telemetry.event(player, "Hint", level, state.step, tostring(level))
end

-- ---------------------------------------------------------------------------
-- The training slime
-- ---------------------------------------------------------------------------

local function targetValue(player): ObjectValue
	local value = player:FindFirstChild("TutorialTarget")
	if not value then
		value = Instance.new("ObjectValue")
		value.Name = "TutorialTarget"
		value.Parent = player
	end
	return value :: ObjectValue
end

function despawnEncounter(player)
	local model = encounters[player]
	encounters[player] = nil

	local value = player:FindFirstChild("TutorialTarget")
	if value then
		value.Value = nil
	end

	if model then
		task.defer(function()
			enemyService().despawn(model, "tutorial over")
		end)
	end
end

local function summon(player)
	local state = states[player]
	if not state or state.step ~= "fight" then
		return
	end

	local enemies = enemyService()
	local current = encounters[player]
	if current and enemies.isAlive(current) then
		return
	end

	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not root or not humanoid or humanoid.Health <= 0 then
		return
	end

	-- In front of where they are facing, so it walks into view rather than
	-- arriving behind them.
	local look = root.CFrame.LookVector
	local flat = Vector3.new(look.X, 0, look.Z)
	flat = if flat.Magnitude > 0.01 then flat.Unit else Vector3.new(0, 0, -1)

	local spot = root.Position + flat * SLIME_DISTANCE
	local ground = Vector3.new(spot.X, enemies.groundAt(spot.X, spot.Z, root.Position.Y), spot.Z)

	local model, reason
	for _, kind in ipairs(SLIME_KINDS) do
		model, reason = enemies.spawn(kind, ground)
		if model then
			break
		end
	end

	if not model then
		warn("[TutorialService] could not summon a slime: " .. tostring(reason))
		say(player, "No slime would come. Defeat any enemy to carry on.")
		return
	end

	encounters[player] = model
	targetValue(player).Value = model
	enemies.setDamageScale(model, SLIME_DAMAGE_SCALE)
	say(player, nil)

	-- Watched until it dies or wanders off. Gone with the step still waiting
	-- means it despawned rather than died; another comes a moment later.
	task.spawn(function()
		while encounters[player] == model and enemies.isAlive(model) do
			task.wait(0.5)
		end

		if encounters[player] ~= model then
			return
		end
		encounters[player] = nil
		targetValue(player).Value = nil

		task.wait(SLIME_RESPAWN)
		if player.Parent and states[player] and states[player].step == "fight" then
			summon(player)
		end
	end)
end

-- ---------------------------------------------------------------------------
-- Requests
-- ---------------------------------------------------------------------------

Action.OnServerEvent:Connect(function(player, action, argument)
	if not player:GetAttribute("TutorialReady") or type(action) ~= "string" then
		return
	end

	-- Throttled per kind, so a hint report never eats a choice.
	local now = os.clock()
	local times = lastRequestAt[player]
	if not times then
		times = {}
		lastRequestAt[player] = times
	end
	if now - (times[action] or -math.huge) < MIN_INTERVAL then
		return
	end
	times[action] = now

	if action == "choose" and type(argument) == "string" then
		choose(player, argument)
	elseif action == "ready" then
		-- Sent when the Tab menu closes on the fight step: the slime comes
		-- once the player can see it and move.
		summon(player)
	elseif action == "skip" then
		skip(player)
	elseif action == "later" then
		later(player)
	elseif action == "tip" and type(argument) == "string" then
		tipShown(player, argument)
	elseif action == "hint" then
		hintShown(player, argument)
	elseif action == "help" then
		Telemetry.event(player, "Help", nil, stateFor(player).step)
	elseif action == "control" and type(argument) == "number" and argument == argument then
		-- Seconds from the client starting to it being able to act.
		Telemetry.event(player, "ControlReady", math.clamp(argument, 0, 600), nil, nil, true)
	end
end)

--[[
	Beaten by the slime: it goes with them. Otherwise it waits at the spawn
	and is on them again before they can see. The client says "ready" once
	the new character is up, and a fresh one comes in front of them.
]]
local function watchCharacter(player, character)
	local humanoid = character:WaitForChild("Humanoid", 10)
	if humanoid then
		humanoid.Died:Connect(function()
			local state = states[player]
			if not state then
				return
			end
			if state.step ~= "done" then
				Telemetry.event(player, "Died", nil, state.step)
			end
			if state.step == "fight" then
				despawnEncounter(player)
			end
		end)
	end
end

local function watchPlayer(player)
	player.CharacterAdded:Connect(function(character)
		watchCharacter(player, character)
	end)
	if player.Character then
		task.spawn(watchCharacter, player, player.Character)
	end
end

Players.PlayerAdded:Connect(watchPlayer)
for _, player in ipairs(Players:GetPlayers()) do
	watchPlayer(player)
end

Players.PlayerRemoving:Connect(function(player)
	despawnEncounter(player)
	lastRequestAt[player] = nil
	hintsSent[player] = nil
	Telemetry.forget(player)
end)

return TutorialService
