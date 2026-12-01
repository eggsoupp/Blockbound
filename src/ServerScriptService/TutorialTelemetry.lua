--[[
	TutorialTelemetry

	What the tutorial tells the Creator Dashboard. Server only: AnalyticsService
	does nothing on a client, and every milestone here is one the server has
	already confirmed (a tree felled, a craft paid for, a kill credited), never
	one a client claimed.

		TutorialTelemetry.step(player, "TreeFelled")         the onboarding funnel
		TutorialTelemetry.event(player, "Hint", value, a, b)  a diagnostic
		TutorialTelemetry.recent()                            Studio: what was logged
		TutorialTelemetry.forget(player)                      on leaving

	THE FUNNEL

	Roblox keeps one onboarding funnel per experience and counts each step once
	per player, ever. It also fills in every earlier step when a later one is
	logged, so a skip must never log a later step: a skipped player would show
	up as having done everything they skipped. TutorialService only calls
	step() for players in the current cohort who have not skipped.

	The numbers are stable. If the tutorial changes shape, add steps at the end
	or start a new cohort; never give an old number a new meaning, because the
	dashboard keeps history per number.

		1  Joined           a new player's first load into this tutorial
		2  TreeFelled       the core verb, confirmed: their first tree is down
		3  PlanksCrafted    first craft
		4  TableCrafted     the first station
		5  PowerChosen      an aspect picked in the Tab menu
		6  TrainingDone     the training slime beaten: the payoff, and the reward
		7  StoneTool        the independent repeat: a Stone Pickaxe made after the
		                    tutorial, with no arrow and no step card, only the
		                    NEXT UP goal

	THE DIAGNOSTICS

	Custom events, one name each, prefixed FTUE_. Small fixed fields only
	(step id, hint level, tip id, version) - never a user id or free text.

		FTUE_FirstChop      first chop landed on a tree (attempt, not success)
		FTUE_ControlReady   value = seconds from join to the client being able to act
		FTUE_Hint           a hint level actually became visible     (step, level)
		FTUE_Help           the player asked for help                (step)
		FTUE_Skipped        the player skipped the rest              (step)
		FTUE_Resumed        a save loaded part way through           (step)
		FTUE_Island         the island choice                        ("go" / "later")
		FTUE_Tip            a just-in-time tip was shown             (tip)
		FTUE_Died           died while a step was running            (step)

	Telemetry must never break play: every call is pcall'd, and a failure is
	warned once and forgotten.
]]

local AnalyticsService = game:GetService("AnalyticsService")
local RunService = game:GetService("RunService")

local TutorialTelemetry = {}

-- Bumped when the steps change meaning. Sent as CustomField01 everywhere so
-- dashboards can be split by version.
TutorialTelemetry.Version = "v3"

TutorialTelemetry.Steps = {
	"Joined",
	"TreeFelled",
	"PlanksCrafted",
	"TableCrafted",
	"PowerChosen",
	"TrainingDone",
	"StoneTool",
}

local stepNumber = {}
for index, name in ipairs(TutorialTelemetry.Steps) do
	stepNumber[name] = index
end

local KNOWN_EVENTS = {
	FirstChop = true, ControlReady = true, Hint = true, Help = true, Skipped = true,
	Resumed = true, Island = true, Tip = true, Died = true,
}

local FIELD_KEYS = {
	Enum.AnalyticsCustomFieldKeys.CustomField01.Name,
	Enum.AnalyticsCustomFieldKeys.CustomField02.Name,
	Enum.AnalyticsCustomFieldKeys.CustomField03.Name,
}

-- In Studio nothing reaches the dashboard, so the last calls are kept here for
-- a test to read (/tutorial stats, or TutorialTelemetry.recent()).
local IS_STUDIO = RunService:IsStudio()
local RECENT_LIMIT = 60
local recent = {}

-- player -> { [key] = true }: a step or one-time event already sent this
-- session. The funnel ignores repeats anyway; this keeps them off the rate limit.
local sent = setmetatable({}, { __mode = "k" })

local warned = false

local function remember(line: string)
	if not IS_STUDIO then
		return
	end
	table.insert(recent, line)
	if #recent > RECENT_LIMIT then
		table.remove(recent, 1)
	end
end

-- The version always takes the first field; the caller's two go after it.
local function fields(a: string?, b: string?)
	local result = { [FIELD_KEYS[1]] = TutorialTelemetry.Version }
	if a then
		result[FIELD_KEYS[2]] = tostring(a)
	end
	if b then
		result[FIELD_KEYS[3]] = tostring(b)
	end
	return result
end

local function safely(what: string, fn: () -> ())
	local ok, err = pcall(fn)
	if not ok and not warned then
		warned = true
		warn("[TutorialTelemetry] " .. what .. " failed (further failures are silent): " .. tostring(err))
	end
end

local function once(player: Player, key: string): boolean
	local record = sent[player]
	if not record then
		record = {}
		sent[player] = record
	end
	if record[key] then
		return false
	end
	record[key] = true
	return true
end

-- One step of the onboarding funnel, once per player per session.
function TutorialTelemetry.step(player: Player, name: string)
	local number = stepNumber[name]
	if not number then
		warn("[TutorialTelemetry] unknown funnel step " .. tostring(name))
		return
	end
	if not once(player, "step:" .. name) then
		return
	end

	remember(string.format("%s step %d %s", player.Name, number, name))
	safely("funnel step", function()
		AnalyticsService:LogOnboardingFunnelStepEvent(player, number, name, fields())
	end)
end

--[[
	A diagnostic. `value` is a number or nil (a counter). `oncePerSession`
	keeps one-off events (FirstChop, ControlReady) from repeating.
]]
function TutorialTelemetry.event(player: Player, name: string, value: number?, a: string?, b: string?, oncePerSession: boolean?)
	if not KNOWN_EVENTS[name] then
		warn("[TutorialTelemetry] unknown event " .. tostring(name))
		return
	end
	if oncePerSession and not once(player, "event:" .. name) then
		return
	end

	local eventName = "FTUE_" .. name
	remember(string.format("%s %s %s %s %s", player.Name, eventName, tostring(value or 1), tostring(a or ""), tostring(b or "")))
	safely("custom event", function()
		AnalyticsService:LogCustomEvent(player, eventName, value or 1, fields(a, b))
	end)
end

-- The training reward, as an economy source of type Onboarding.
function TutorialTelemetry.reward(player: Player, coins: number, balance: number)
	remember(string.format("%s reward %d coins (balance %d)", player.Name, coins, balance))
	safely("economy event", function()
		AnalyticsService:LogEconomyEvent(
			player,
			Enum.AnalyticsEconomyFlowType.Source,
			"Coins",
			coins,
			balance,
			Enum.AnalyticsEconomyTransactionType.Onboarding.Name,
			"TutorialReward"
		)
	end)
end

function TutorialTelemetry.recent(): { string }
	return table.clone(recent)
end

function TutorialTelemetry.forget(player: Player)
	sent[player] = nil
end

return TutorialTelemetry
