--[[
	TutorialClient

	Runs the tutorial on screen. The server (ServerScriptService.TutorialService)
	owns progress and says where the player is through the "TutorialStep"
	attribute; this file never moves a step itself. It reads that, the bag,
	which menus are open and where the character is, and draws:

		tree      a glowing path to the nearest tree outside the village, the
		          axe put in hand once, the marker over the trunk
		table     craft planks, then a crafting table                [B]
		ability   Tab opens the menu on three common attacks          [Tab]
		fight     a training slime, cast at it and finish it
		          -> TRAINING COMPLETE, the reward, mid-screen
		island    GO TO MY ISLAND, or LATER
		done      NEXT UP: the quest trunk's next goals, no arrows

	THE HINT LADDER

	Each step's clock counts ACTIVE seconds: not while dead, not while a menu
	that has nothing to do with the step is up, not while walking toward the
	tree. When it passes a rung in TutorialSteps.Hints, the rung shows - first
	a big coach line mid-screen, then a SHOW ME HOW button on the card that
	opens the step's own how-to. A player who never stalls never sees either.
	Each rung shown is reported to the server once (FTUE_Hint), so the
	dashboard can say where people get stuck.

	SKIP AND HELP

	The card's SKIP asks first (Confirm) and the server pays the reward and
	ends the steps. A power not yet picked stays owed: the Tab menu offers the
	three cards the next time it opens.

	AFTER THE STEPS

	The objective bar (Shared.UI.TutorialBar) turns into the NEXT UP tracker,
	which follows TutorialSteps.NextUp through the quest trunk until it runs
	out, and to one-time tips at the moment they matter (TutorialSteps.Tips),
	each reported to the server so it is never shown twice.

	THE MENUS

	The Tab menu, the settings window, a chest and a confirm hide the guide,
	the coach and the tracker. The crafting window does not: the table is made
	inside it, and the guide is what says which recipe comes next.

	/tutorial (an admin command, DebugConsole) resets the server's state and
	bumps "TutorialRun"; that starts this from the top as well.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")
local Lighting = game:GetService("Lighting")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local UI = Shared:WaitForChild("UI")
local MenuState = require(UI:WaitForChild("MenuState"))
local TutorialSteps = require(UI:WaitForChild("TutorialSteps"))
local Responsive = require(UI:WaitForChild("Responsive"))
local TutorialBar = require(UI:WaitForChild("TutorialBar"))
local TutorialChoice = require(UI:WaitForChild("TutorialChoice"))
local TutorialMarker = require(UI:WaitForChild("TutorialMarker"))
local TutorialCoach = require(UI:WaitForChild("TutorialCoach"))
local TutorialTrail = require(UI:WaitForChild("TutorialTrail"))
local QuestState = require(UI:WaitForChild("QuestState"))
local Confirm = require(UI:WaitForChild("Confirm"))
local InventoryMirror = require(Shared:WaitForChild("Inventory"):WaitForChild("InventoryMirror"))
local HotbarRequest = require(Shared.Inventory:WaitForChild("HotbarRequest"))
local QuestBook = require(Shared:WaitForChild("Quests"):WaitForChild("QuestBook"))
local AbilityConfig = require(Shared:WaitForChild("Abilities"):WaitForChild("AbilityConfig"))
local AspectConfig = require(Shared.Abilities:WaitForChild("AspectConfig"))
local Remotes = require(Shared:WaitForChild("Net"):WaitForChild("Remotes"))
local WorldZones = require(Shared:WaitForChild("Terrain"):WaitForChild("WorldZones"))
local PlaceConfig = require(Shared:WaitForChild("PlaceConfig"))

local Action = Remotes.wait("TutorialAction")
local Travel = Remotes.wait("TutorialTravel")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

-- After the loading screen and the character, before the first word. Long
-- enough for the HUD to settle, short enough that nobody has wandered off.
local WELCOME_DELAY = 1.2
-- The loading screen is waited for at most this long.
local LOADING_WAIT = 45

-- Between a step ticking its boxes and the next one arriving.
local STEP_PAUSE = 0.9

-- The island button stays pressed this long, whatever the teleport does.
local TRAVEL_HOLD = 5

-- How long the last card stays after arriving home.
local FAREWELL = 9

-- /tutorial: the old guide leaves, and the welcome arrives this long after.
local RESTART_HOLD = 0.6

-- Where the hotbar ends in the bag.
local HOTBAR = 9

-- The tag HarvestServer chops by; see StructureConfig.
local TREE_TAG = "TreePart"
local TREE_RANGE = 260
local TREE_REAIM = 0.5

-- The hint clock: how often it ticks, how long a coach line stays, and the
-- tree step's "still walking there" test (further than this, and moving).
local HINT_TICK = 0.25
local COACH_SECONDS = 3.8
local WALKING_RANGE = 25
local WALKING_SPEED = 3

-- Tips: checked this often; the village tip waits this long after the steps.
local TIP_TICK = 1
local VILLAGE_TIP_AFTER = 20
-- No tip at all this soon after the steps end: the finale has the screen.
local TIPS_AFTER = 12
local UNDERGROUND_DEPTH = 4
local NIGHT_STARTS, DAY_STARTS = 18.5, 5.5

-- Menus that hide the guide. Crafting is missing on purpose; see the header.
local HIDES_GUIDE = { "PauseMenu", "Settings", "Chest", "Confirm" }

-- One bar in the top row does both jobs: the steps ("panel") and, after
-- them, the NEXT UP goals and tips ("tracker").
local panel = TutorialBar.new(playerGui)
local choice = TutorialChoice.new(playerGui, TutorialSteps.Choices)
local marker = TutorialMarker.new(playerGui)
local coach = TutorialCoach.new(playerGui)
local trail = TutorialTrail.new()
local tracker = panel

local started = false

-- What this run has done, cleared by /tutorial.
local run = {}

local function newRun()
	run = {
		-- The step the guide is showing, and one it is on its way to.
		shown = nil,
		pending = nil,
		token = 0,
		-- The pick was made in the Tab menu that is still open.
		choseInMenu = false,
		travelAt = nil,
		farewell = false,
		lastReadyAt = -math.huge,
		holdUntil = 0,
		-- The hint ladder, for `clockStep`.
		clockStep = nil,
		clock = 0,
		rung = 0,
		lastCoachAt = -math.huge,
		helpOffered = false,
		helpOpen = false,
		-- Tools put in hand once per run.
		equipped = {},
		-- The camera has been turned toward the first tree.
		faced = false,
		-- After the steps.
		doneAt = nil,
		trackerReady = false,
		goalShown = false,
		lastTipAt = -math.huge,
		tipsShown = {},
		defeatedPending = false,
	}
end
newRun()

local refresh

-- ---------------------------------------------------------------------------
-- What the player is carrying
-- ---------------------------------------------------------------------------

local function isAxe(name: string): boolean
	return string.match(name, "Axe$") ~= nil and string.match(name, "Pickaxe$") == nil
end

local function isSword(name: string): boolean
	return string.match(name, "Sword$") ~= nil
end

local function isPickaxe(name: string): boolean
	return string.match(name, "Pickaxe$") ~= nil
end

-- The hotbar number of the first thing that passes `test`, or nil.
local function hotbarSlot(test: (string) -> boolean): number?
	local bag = InventoryMirror.get()
	for index = 1, HOTBAR do
		local slot = bag[index]
		if slot and type(slot.name) == "string" and (slot.count or 0) > 0 and test(slot.name) then
			return index
		end
	end
	return nil
end

local function countOf(itemName: string): number
	local total = 0
	for _, slot in pairs(InventoryMirror.get()) do
		if slot.name == itemName then
			total += slot.count or 0
		end
	end
	return total
end

local function displayName(abilityName: string?): string?
	local definition = AbilityConfig.get(abilityName)
	return definition and (definition.displayName or abilityName) or abilityName
end

local function rootPart(): BasePart?
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	return root :: BasePart?
end

local function isAlive(): boolean
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	return humanoid ~= nil and humanoid.Health > 0
end

-- The fight step's line for using what was picked.
local function castLine(abilityName: string?): string
	for _, card in ipairs(TutorialSteps.Choices) do
		if card.ability == abilityName and card.cast then
			return if Responsive.isTouch() and card.touchCast then card.touchCast else card.cast
		end
	end
	return if Responsive.isTouch() then TutorialSteps.Touch.DefaultCast else TutorialSteps.DefaultCast
end

-- ---------------------------------------------------------------------------
-- The words
-- ---------------------------------------------------------------------------

--[[
	Fills a line's {braces}. A key that is not known - no axe on the hotbar,
	say - takes its brackets and the space before them with it, so the line
	reads "Hold your axe and click a tree" rather than "your axe [] and".
]]
local function fill(template: string, values): string
	-- {cast} first: the cast line has braces of its own.
	local text = string.gsub(template, "{cast}", function()
		return castLine(player:GetAttribute("TutorialChosen"))
	end)
	text = string.gsub(text, " %[{(%w+)}%]", function(key)
		local value = values[key]
		return if value then " [" .. tostring(value) .. "]" else ""
	end)
	text = string.gsub(text, "{(%w+)}", function(key)
		local value = values[key]
		return if value then tostring(value) else ""
	end)
	return text
end

local function values()
	local chosen = player:GetAttribute("TutorialChosen")
	return {
		axe = hotbarSlot(isAxe),
		sword = hotbarSlot(isSword),
		pickaxe = hotbarSlot(isPickaxe),
		key = player:GetAttribute("TutorialKey") or "Z",
		ability = displayName(chosen) or "your power",
	}
end

local function fillAll(lines: { string }?): { string }?
	if not lines then
		return nil
	end
	local filled = {}
	local known = values()
	for index, line in ipairs(lines) do
		filled[index] = fill(line, known)
	end
	return filled
end

local function isTravelling(): boolean
	return run.travelAt ~= nil and os.clock() - run.travelAt < TRAVEL_HOLD
end

local function canSkip(stepId: string): boolean
	return stepId ~= "island" and stepId ~= "done"
end

local function viewFor(stepId: string)
	local step = TutorialSteps.byId(stepId)
	if not step then
		return nil
	end

	-- A touch screen has buttons where a computer has keys; see TutorialSteps.Touch.
	local touch = Responsive.isTouch()
	local body = if touch and step.touchBody then step.touchBody else step.body
	if stepId == "ability" and MenuState.isOpen("Crafting") then
		body = if touch then TutorialSteps.Touch.closeCrafting else TutorialSteps.Waits.closeCrafting
	end

	local goals = {}
	for index, text in ipairs(step.goals) do
		goals[index] = { text = text, done = false }
	end
	if stepId == "table" and goals[1] then
		goals[1].done = countOf("WoodPlank") > 0
	end

	local help = if touch and step.touchHelp then step.touchHelp else step.help

	-- The bar's badge: the step's item, the claimed aspect once there is one.
	local chosenAspect = AspectConfig.aspectOf(player:GetAttribute("TutorialChosen"))

	return {
		id = stepId,
		item = step.item,
		aspect = if stepId == "fight" and chosenAspect then chosenAspect else nil,
		cycle = step.cycle,
		index = step.index,
		count = TutorialSteps.Count,
		speaker = TutorialSteps.Speaker,
		title = step.title,
		body = fill(body, values()),
		goals = goals,
		message = player:GetAttribute("TutorialMessage"),
		action = if step.action and isTravelling() then TutorialSteps.Travelling else step.action,
		secondary = if isTravelling() then nil else step.secondary,
		actionEnabled = not isTravelling(),
		helpLabel = if run.helpOffered and help and run.clockStep == stepId then TutorialSteps.HelpLabel else nil,
		helpLines = if run.helpOpen and run.clockStep == stepId then fillAll(help) else nil,
		skipLabel = if canSkip(stepId) then TutorialSteps.Skip.label else nil,
	}
end

-- ---------------------------------------------------------------------------
-- The guide
-- ---------------------------------------------------------------------------

local function indexOf(stepId: string?): number
	local step = TutorialSteps.byId(stepId)
	return step and step.index or 0
end

--[[
	Shows a step. Moving on, the old one ticks its boxes first and the new one
	follows a moment later; anything else - the same step changing, or going
	back to the start - is shown at once.
]]
local function showStep(stepId: string)
	local view = viewFor(stepId)
	if not view then
		return
	end

	if run.pending then
		if run.pending == stepId then
			return
		end
		if indexOf(stepId) < indexOf(run.pending) then
			run.pending = nil
			run.token += 1
		end
	end

	local from = run.pending or run.shown
	if from and from ~= stepId and indexOf(stepId) > indexOf(from) and panel:isShown() then
		run.pending = stepId
		run.token += 1
		local token = run.token

		panel:complete()
		task.delay(STEP_PAUSE, function()
			if run.token ~= token then
				return
			end
			run.pending = nil
			run.shown = stepId
			local latest = viewFor(stepId)
			if latest then
				panel:show(latest)
			end
			refresh()
		end)
		return
	end

	run.shown = stepId
	panel:show(view)
end

local function guideHidden(): boolean
	for _, name in ipairs(HIDES_GUIDE) do
		if MenuState.isOpen(name) then
			return true
		end
	end
	return false
end

-- ---------------------------------------------------------------------------
-- The choice in the Tab menu
-- ---------------------------------------------------------------------------

local function updateChoice(stepId: string)
	local tabOpen = MenuState.isOpen("PauseMenu")

	if stepId == "ability" and tabOpen then
		choice:showChoices(TutorialSteps.ChoiceTitle, TutorialSteps.ChoiceSubtitle)
		choice:setMessage(player:GetAttribute("TutorialMessage"))
	elseif stepId == "done" and tabOpen and player:GetAttribute("TutorialPowerOwed") then
		-- Skipped before choosing: the aspect is still theirs to claim.
		choice:showChoices(TutorialSteps.ChoiceTitle, TutorialSteps.OwedSubtitle)
		choice:setMessage(player:GetAttribute("TutorialMessage"))
	elseif (stepId == "fight" or stepId == "done") and tabOpen and run.choseInMenu then
		local aspect = AspectConfig.aspectOf(player:GetAttribute("TutorialChosen"))
		local name = AspectConfig.displayName(aspect)
		local subtitle = if stepId == "done" then TutorialSteps.OwedChosenSubtitle
			elseif Responsive.isTouch() then TutorialSteps.Touch.ChosenSubtitle
			else TutorialSteps.ChosenSubtitle
		choice:showChosen(
			aspect,
			string.format(TutorialSteps.ChosenTitle, string.upper(name)),
			string.format(subtitle, player:GetAttribute("TutorialKey") or "Z")
		)
	else
		choice:hide()
	end
end

choice.onChoose = function(aspectName: string)
	Action:FireServer("choose", aspectName)

	-- A claim the server never answers - refused for a reason it did not
	-- say - must not leave the cards dead.
	task.delay(3, function()
		local stepId = player:GetAttribute("TutorialStep")
		if choice:pendingName() == aspectName and (stepId == "ability" or player:GetAttribute("TutorialPowerOwed")) then
			choice:release()
		end
	end)
end

choice.onContinue = function()
	MenuState.requestClose("PauseMenu")
end

-- ---------------------------------------------------------------------------
-- The fight
-- ---------------------------------------------------------------------------

local function trainingTarget(): Instance?
	local value = player:FindFirstChild("TutorialTarget")
	return if value and value:IsA("ObjectValue") then value.Value else nil
end

-- Tells the server the player can see and move: the slime comes now.
local function readyToFight(stepId: string)
	if stepId ~= "fight" or MenuState.isOpen("PauseMenu") or trainingTarget() then
		return
	end
	local now = os.clock()
	if now - run.lastReadyAt < 2 then
		return
	end
	run.lastReadyAt = now
	Action:FireServer("ready")
end

-- ---------------------------------------------------------------------------
-- The arrow and the path
-- ---------------------------------------------------------------------------

-- Tree models by any one of their tagged parts, kept as trees stream in and out.
local treeModels: { [Model]: BasePart } = {}
local partModel: { [Instance]: Model } = {}

local function trackTree(part: Instance)
	if not part:IsA("BasePart") then
		return
	end
	local model = part:FindFirstAncestorOfClass("Model")
	if model then
		partModel[part] = model
		if not treeModels[model] then
			treeModels[model] = part :: BasePart
		end
	end
end

for _, part in ipairs(CollectionService:GetTagged(TREE_TAG)) do
	trackTree(part)
end
CollectionService:GetInstanceAddedSignal(TREE_TAG):Connect(trackTree)
CollectionService:GetInstanceRemovedSignal(TREE_TAG):Connect(function(part)
	local model = partModel[part]
	partModel[part] = nil
	if model and treeModels[model] == part then
		treeModels[model] = nil
	end
end)

local nearestTreeModel: Model? = nil

local function nearestTree(): Model?
	local root = rootPart()
	if not root then
		return nil
	end

	local here = root.Position
	local best, bestDistance = nil, TREE_RANGE
	for model, part in pairs(treeModels) do
		-- Not a tree inside the protected spawn: it cannot be chopped.
		if model.Parent and part.Parent and not model:GetAttribute("Felled")
			and not WorldZones.isProtectedPosition(part.Position)
		then
			local distance = (part.Position - here).Magnitude
			if distance < bestDistance then
				best, bestDistance = model, distance
			end
		end
	end
	return best
end

local function updatePointers(stepId: string)
	if stepId == "tree" then
		nearestTreeModel = nearestTree()
		marker:point(nearestTreeModel, "TREE")
		trail:point(nearestTreeModel)
	elseif stepId == "fight" then
		local target = trainingTarget()
		marker:point(target, "SLIME")
		trail:point(target)
	else
		nearestTreeModel = nil
		marker:point(nil)
		trail:point(nil)
	end
end

-- Re-picks the nearest tree as the player walks.
task.spawn(function()
	while true do
		task.wait(TREE_REAIM)
		if started and player:GetAttribute("TutorialStep") == "tree" and not guideHidden() then
			updatePointers("tree")
		end
	end
end)

--[[
	The village spawn faces the shrine, and the nearest tree is usually
	behind the player. Once per run, when the tree step first shows, the
	camera swings round to face the path - a turn the player would have to
	make anyway, made for them. Only the yaw changes, about the camera's own
	focus, so the camera module simply carries on from the new heading. Not
	at all if the tree is already roughly ahead; instantly with reduced motion.
]]
local TURN_TIME = 0.8
local TURN_AHEAD = 0.5 -- cosine: already within about 60 degrees of ahead

local function faceTarget(target: Instance?)
	local camera = workspace.CurrentCamera
	local goal = target and target:IsA("Model") and target:GetPivot().Position
	if not camera or not goal then
		return
	end
	local look = camera.CFrame.LookVector
	local toward = Vector3.new(goal.X - camera.Focus.Position.X, 0, goal.Z - camera.Focus.Position.Z)
	local flatLook = Vector3.new(look.X, 0, look.Z)
	if toward.Magnitude < 1 or flatLook.Magnitude < 0.01 then
		return
	end
	toward, flatLook = toward.Unit, flatLook.Unit
	if flatLook:Dot(toward) > TURN_AHEAD then
		return
	end

	-- Signed yaw from where the camera looks to where the tree is.
	local total = math.atan2(flatLook:Cross(toward).Y, flatLook:Dot(toward))
	local function rotate(angle: number)
		local focus = camera.Focus.Position
		camera.CFrame = CFrame.new(focus) * CFrame.Angles(0, angle, 0) * CFrame.new(-focus) * camera.CFrame
	end

	local GuiService = game:GetService("GuiService")
	local ok, reduced = pcall(function()
		return GuiService.ReducedMotionEnabled
	end)
	if ok and reduced then
		rotate(total)
		return
	end

	local name = "TutorialFaceTarget"
	local started, done = os.clock(), 0
	RunService:BindToRenderStep(name, Enum.RenderPriority.Camera.Value + 1, function()
		local t = math.clamp((os.clock() - started) / TURN_TIME, 0, 1)
		local eased = 1 - (1 - t) ^ 3
		rotate(total * (eased - done))
		done = eased
		if t >= 1 then
			RunService:UnbindFromRenderStep(name)
		end
	end)
end

-- ---------------------------------------------------------------------------
-- Putting the right tool in hand, once
-- ---------------------------------------------------------------------------

--[[
	Picking a hotbar slot is not what the tree step teaches; chopping is. So
	the first time a step needs a tool and the hands are empty, the tool is
	put in hand, the same as pressing its number. Never over something the
	player chose to hold, and only once per step per run: put it away and it
	stays away.
]]
local function equipFor(stepId: string)
	if run.equipped[stepId] or player:GetAttribute("EquippedSlot") ~= nil then
		return
	end
	local slot = if stepId == "tree" then hotbarSlot(isAxe)
		elseif stepId == "fight" then hotbarSlot(isSword)
		else nil
	if slot then
		run.equipped[stepId] = true
		HotbarRequest.select(slot)
	end
end

-- ---------------------------------------------------------------------------
-- The hint ladder
-- ---------------------------------------------------------------------------

-- How far the marked tree is, or nil when there is none.
local function treeDistance(): number?
	local root = rootPart()
	local tree = nearestTreeModel
	if not root or not tree or not tree.Parent then
		return nil
	end
	return (tree:GetPivot().Position - root.Position).Magnitude
end

local function coachLine(rung): string?
	local touch = Responsive.isTouch()
	local open = MenuState.isOpen("Crafting")
	local far = rung.coachFar and (treeDistance() or 0) > WALKING_RANGE
	local line = if far then rung.coachFar
		elseif open and touch and rung.touchOpen then rung.touchOpen
		elseif open and rung.coachOpen then rung.coachOpen
		elseif touch and rung.touch then rung.touch
		else rung.coach
	return line and fill(line, values()) or nil
end

local function resetClock(stepId: string?)
	run.clockStep = stepId
	run.clock = 0
	run.rung = 0
	run.lastCoachAt = -math.huge
	run.helpOffered = false
	run.helpOpen = false
end

-- Whether the step's clock should run now: the player is able to act, and
-- is not already doing the thing (walking to the tree is doing it).
local function clockRuns(stepId: string): boolean
	if not started or not isAlive() or guideHidden() or isTravelling() then
		return false
	end
	if stepId == "tree" then
		local root = rootPart()
		local distance = treeDistance()
		if root and distance and distance > WALKING_RANGE
			and root.AssemblyLinearVelocity.Magnitude > WALKING_SPEED
		then
			return false
		end
	end
	return true
end

local function showRung(stepId: string, index: number, rung)
	run.rung = index
	Action:FireServer("hint", rung.level)

	local line = coachLine(rung)
	if line then
		run.lastCoachAt = run.clock
		coach:say(line, COACH_SECONDS)
	end
	if rung.level >= 2 then
		run.helpOffered = true
		refresh()
		panel:nudge()
	end
end

local function tickHints(dt: number)
	local stepId = player:GetAttribute("TutorialStep")
	if stepId ~= run.clockStep then
		resetClock(stepId)
	end
	local rungs = TutorialSteps.Hints[stepId]
	if not rungs or not clockRuns(stepId) or run.pending then
		return
	end

	run.clock += dt

	local nextRung = rungs[run.rung + 1]
	if nextRung and run.clock >= nextRung.at then
		showRung(stepId, run.rung + 1, nextRung)
		return
	end

	-- Still stuck: the highest coach line reached comes back now and then.
	for index = run.rung, 1, -1 do
		local rung = rungs[index]
		if rung.repeatEvery and (rung.coach or rung.touch) then
			if run.clock - run.lastCoachAt >= rung.repeatEvery then
				local line = coachLine(rung)
				if line then
					run.lastCoachAt = run.clock
					coach:say(line, COACH_SECONDS)
				end
			end
			break
		end
	end
end

-- ---------------------------------------------------------------------------
-- Card buttons: help, skip, island
-- ---------------------------------------------------------------------------

-- SHOW ME HOW on a step, or HOW? on a NEXT UP goal (the bar opens that one
-- itself). Either way the server hears that help was wanted.
panel.onHelp = function()
	Action:FireServer("help")
	if player:GetAttribute("TutorialStep") ~= "done" then
		run.helpOpen = true
		refresh()
	end
end

panel.onSkip = function()
	local words = TutorialSteps.Skip
	Confirm.ask({ title = words.title, body = words.body, accept = words.accept }, function(accepted)
		if accepted and canSkip(player:GetAttribute("TutorialStep") or "done") then
			Action:FireServer("skip")
		end
	end)
end

panel.onAction = function()
	if player:GetAttribute("TutorialStep") ~= "island" or isTravelling() then
		return
	end
	run.travelAt = os.clock()
	Travel:FireServer()
	refresh()

	local current = run
	task.delay(TRAVEL_HOLD + 0.1, function()
		if run == current then
			refresh()
		end
	end)
end

panel.onSecondary = function()
	if player:GetAttribute("TutorialStep") == "island" and not isTravelling() then
		Action:FireServer("later")
	end
end

-- ---------------------------------------------------------------------------
-- After the steps: NEXT UP
-- ---------------------------------------------------------------------------

local function nextGoal()
	for _, goal in ipairs(TutorialSteps.NextUp) do
		local quest = QuestBook.byId[goal.quest]
		if quest and QuestState.status(quest) ~= "done" then
			return goal
		end
	end
	return nil
end

local function goalView(goal)
	local parts = {}
	for index, part in ipairs(goal.parts) do
		local have = 0
		for _, item in ipairs(part.items) do
			have += countOf(item)
		end
		parts[index] = { text = part.text, have = have, need = part.count }
	end
	local help = if Responsive.isTouch() and goal.touchHelp then goal.touchHelp else goal.help
	local quest = QuestBook.byId[goal.quest]
	return { title = goal.title, parts = parts, help = fillAll(help), quest = goal.quest, item = quest and quest.icon }
end

local function updateTracker()
	local stepId = player:GetAttribute("TutorialStep")

	if stepId ~= "done" or not run.trackerReady then
		if tracker:hasGoal() then
			tracker:setGoal(nil)
		end
		return
	end

	local goal = nextGoal()
	local current = tracker.current
	if current and current.finishing then
		return
	end

	-- The goal on the card was just finished: tick it off, then the next.
	if current and current.quest and (not goal or goal.quest ~= current.quest) then
		tracker:finish(function()
			local following = nextGoal()
			if following then
				tracker:setGoal(goalView(following), TutorialSteps.NextUpHeading)
			else
				tracker:retire(if Responsive.isTouch() then TutorialSteps.TouchNextUpRetired else TutorialSteps.NextUpRetired)
			end
		end)
		return
	end

	if goal and (not current or current.quest == goal.quest) then
		run.goalShown = true
		tracker:setGoal(goalView(goal), TutorialSteps.NextUpHeading)
	end
end

QuestState.Changed:Connect(function()
	if started then
		updateTracker()
	end
end)

-- The steps are over: the tracker takes the corner once the guide has left it.
local function beginAfterSteps(delay: number)
	if run.doneAt then
		return
	end
	run.doneAt = os.clock()
	local current = run
	task.delay(delay, function()
		if run == current and player:GetAttribute("TutorialStep") == "done" then
			run.trackerReady = true
			updateTracker()
		end
	end)
end

-- ---------------------------------------------------------------------------
-- After the steps: tips
-- ---------------------------------------------------------------------------

local function tipSeen(id: string): boolean
	if run.tipsShown[id] then
		return true
	end
	local list = player:GetAttribute("TutorialTips")
	if type(list) ~= "string" then
		return false
	end
	for seen in string.gmatch(list, "[^,]+") do
		if seen == id then
			return true
		end
	end
	return false
end

local function isNight(): boolean
	local hour = Lighting.ClockTime
	return hour >= NIGHT_STARTS or hour < DAY_STARTS
end

-- Which tip is due now, if any. The order is the priority.
local function dueTip(): string?
	local root = rootPart()
	if not root or not isAlive() then
		return nil
	end
	local island = PlaceConfig.isIsland()

	if run.defeatedPending and not tipSeen("defeated") then
		return "defeated"
	end
	if not island and not tipSeen("underground") and (player:GetAttribute("Depth") or 0) >= UNDERGROUND_DEPTH then
		return "underground"
	end
	if not island and not tipSeen("night") and isNight() then
		return "night"
	end
	if not island and not tipSeen("village") and run.doneAt and os.clock() - run.doneAt >= VILLAGE_TIP_AFTER
		and WorldZones.isProtectedPosition(root.Position)
	then
		return "village"
	end
	return nil
end

local function tickTips()
	if not started or player:GetAttribute("TutorialStep") ~= "done" or not run.trackerReady then
		return
	end
	if guideHidden() or os.clock() - run.lastTipAt < TutorialSteps.TipGap then
		return
	end
	if not run.doneAt or os.clock() - run.doneAt < TIPS_AFTER then
		return
	end

	local id = dueTip()
	local words = id and TutorialSteps.Tips[id]
	if not words then
		return
	end

	run.lastTipAt = os.clock()
	run.tipsShown[id] = true
	if id == "defeated" then
		run.defeatedPending = false
	end
	tracker:tip(words.title, fill(words.body, values()), TutorialSteps.TipSeconds)
	Action:FireServer("tip", id)
end

-- ---------------------------------------------------------------------------
-- Everything, from the attributes
-- ---------------------------------------------------------------------------

function refresh()
	if not started or not player:GetAttribute("TutorialReady") then
		return
	end

	-- Restarting: the guide is on its way out, and comes back once it has gone.
	if os.clock() < run.holdUntil then
		return
	end

	local stepId = player:GetAttribute("TutorialStep")
	if type(stepId) ~= "string" or not TutorialSteps.byId(stepId) then
		return
	end

	local hidden = guideHidden()
	-- The crafting window takes the room under the bar: the card folds up,
	-- and on a phone (where the window may rise into the top row) the bar goes.
	local crafting = MenuState.isOpen("Crafting")
	panel:setSuppressed(hidden or (crafting and Responsive.isTouch()))
	panel:setFolded(crafting)
	coach:setSuppressed(hidden)

	if stepId == "done" then
		marker:point(nil)
		trail:point(nil)
		updateChoice(stepId)

		-- The last card is for arriving home. Done anywhere else, there is
		-- nothing left to say: the tracker takes over.
		if not player:GetAttribute("TutorialArrived") then
			run.token += 1
			run.pending = nil
			panel:hide()
			beginAfterSteps(STEP_PAUSE)
			updateTracker()
			return
		end

		if not run.farewell then
			run.farewell = true
			local current = run
			task.delay(STEP_PAUSE + FAREWELL, function()
				if run == current and player:GetAttribute("TutorialStep") == "done" then
					panel:hide()
				end
			end)
			beginAfterSteps(STEP_PAUSE + FAREWELL + 0.4)
			showStep(stepId)
		end
		updateTracker()
		return
	end

	showStep(stepId)
	updateChoice(stepId)
	updatePointers(stepId)
	equipFor(stepId)
	if stepId == "tree" and not run.faced and nearestTreeModel and not hidden then
		run.faced = true
		faceTarget(nearestTreeModel)
	end
	readyToFight(stepId)
	updateTracker()
end

local lastStep = nil

player:GetAttributeChangedSignal("TutorialStep"):Connect(function()
	local stepId = player:GetAttribute("TutorialStep")

	-- Picked in the Tab menu that is still up: it says so before it closes.
	if lastStep == "ability" and stepId == "fight" and MenuState.isOpen("PauseMenu") then
		run.choseInMenu = true
	end

	-- A step finished: a word of praise, a beat before the next card.
	if started and lastStep and indexOf(stepId) > indexOf(lastStep) then
		if player:GetAttribute("TutorialSkipped") and stepId == "done" then
			coach:say(TutorialSteps.SkippedLine, 4)
		elseif TutorialSteps.Praise[lastStep] then
			coach:say(TutorialSteps.Praise[lastStep], 1.8)
		end
	end
	lastStep = stepId

	refresh()
end)

-- An owed aspect claimed in the Tab menu that is still up: it says so too.
player:GetAttributeChangedSignal("TutorialPowerOwed"):Connect(function()
	if not player:GetAttribute("TutorialPowerOwed") and player:GetAttribute("TutorialChosen")
		and MenuState.isOpen("PauseMenu")
	then
		run.choseInMenu = true
	end
end)

for _, attribute in ipairs({
	"TutorialReady", "TutorialMessage", "TutorialChosen", "TutorialKey", "TutorialArrived", "TutorialPowerOwed",
}) do
	player:GetAttributeChangedSignal(attribute):Connect(function()
		refresh()
	end)
end

-- The training payoff, the moment the server credits the kill.
player:GetAttributeChangedSignal("TutorialCelebrate"):Connect(function()
	if not started then
		return
	end
	local words = TutorialSteps.Celebrate
	local coins = player:GetAttribute("TutorialRewarded")
	coach:celebrate({
		title = words.title,
		reward = if type(coins) == "number" then string.format(words.reward, coins) else nil,
		line = words.line,
	})
end)

-- /tutorial: from the top, with the whole entrance.
player:GetAttributeChangedSignal("TutorialRun"):Connect(function()
	newRun()
	run.holdUntil = os.clock() + RESTART_HOLD
	marker:point(nil)
	trail:point(nil)
	choice:hide()
	panel:hide()
	coach:clear()
	tracker:setGoal(nil)

	local current = run
	task.delay(RESTART_HOLD + 0.05, function()
		if run == current then
			lastStep = player:GetAttribute("TutorialStep")
			refresh()
		end
	end)
end)

-- The slime's arrow follows the server's pointer to it.
local function watchTarget(value: Instance)
	if value.Name == "TutorialTarget" and value:IsA("ObjectValue") then
		value.Changed:Connect(function()
			refresh()
		end)
		refresh()
	end
end
for _, child in ipairs(player:GetChildren()) do
	watchTarget(child)
end
player.ChildAdded:Connect(watchTarget)

MenuState.Changed:Connect(function(name, open)
	-- Closing the Tab menu after choosing is the cue for the fight.
	if name == "PauseMenu" and not open then
		run.choseInMenu = false
	end
	refresh()
end)

-- Hotbar numbers, the planks tick and the NEXT UP counts follow the bag.
InventoryMirror.onChanged(function()
	if started then
		refresh()
	end
end)

local function watchCharacter(character: Model)
	local humanoid = character:WaitForChild("Humanoid", 10)
	if humanoid then
		humanoid.Died:Connect(function()
			if player:GetAttribute("TutorialStep") == "done" then
				run.defeatedPending = true
			end
		end)
	end
end
player.CharacterAdded:Connect(function(character)
	task.spawn(watchCharacter, character)
	task.delay(1, refresh)
end)

-- The hint clock and the tips.
task.spawn(function()
	local tipClock = 0
	while true do
		local dt = task.wait(HINT_TICK)
		if started then
			tickHints(dt)
			tipClock += dt
			if tipClock >= TIP_TICK then
				tipClock = 0
				tickTips()
			end
		end
	end
end)

task.spawn(function()
	local character = player.Character or player.CharacterAdded:Wait()
	task.spawn(watchCharacter, character)
	character:WaitForChild("HumanoidRootPart")

	-- Not under the loading screen: words that vanish before the player can
	-- act are words nobody read.
	local waited = 0
	while (not player:GetAttribute("LoadingScreenDone") or not player:GetAttribute("TutorialReady"))
		and waited < LOADING_WAIT
	do
		waited += task.wait(0.25)
	end

	-- When the player could first act, for the dashboard (FTUE_ControlReady).
	Action:FireServer("control", time())

	task.wait(WELCOME_DELAY)

	lastStep = player:GetAttribute("TutorialStep")
	started = true
	refresh()
end)
