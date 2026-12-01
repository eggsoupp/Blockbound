--[[
	WeatherService

	Whether a storm is on, the same in every server at once (the world and
	every island). Nothing is sent between servers: the storm is a roll on
	the part of the day WorldClock's shared timeline is in (see
	Shared.Weather.WeatherConfig), so every server that asks gets the same
	answer, and /time moves storms along with the clock.

		WeatherService.isStorm()        a storm is on in this server now
		WeatherService.setOverride(v)   true / false forces it here (/weather),
		                                nil goes back to the roll

	Published for clients as Workspace attributes: `Weather` = "Storm" while
	one is on (nil otherwise) and `WeatherWind` = degrees the wind blows
	toward. Requiring this module starts it (Day/Night Cycle does).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local WeatherConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Weather"):WaitForChild("WeatherConfig"))
local WorldClock = require(ServerScriptService:WaitForChild("WorldClock"))

local WeatherService = {}

local CHECK_SECONDS = 1

local override: boolean? = nil
local storming = false

local function partLength(): number
	return WorldClock.CycleSeconds / WeatherConfig.RollsPerDay
end

-- The fixed rolls of one part of the day: storm or not, and its wind.
local function rollFor(part: number): (boolean, number)
	-- Kept well inside a double's exact integers, so every server mixes the
	-- same seed.
	local random = Random.new((part * 7919 + WeatherConfig.Salt) % 2147483647)
	local stormy = random:NextNumber() < WeatherConfig.Chance
	return stormy, math.floor(random:NextNumber() * 360)
end

local function currentPart(): number
	return math.floor(WorldClock.seconds() / partLength())
end

function WeatherService.isStorm(): boolean
	return storming
end

function WeatherService.setOverride(value: boolean?)
	override = value
	WeatherService.refresh()
end

-- Seconds until the current part of the day ends, and the next roll.
function WeatherService.secondsLeft(): number
	local length = partLength()
	return length - (WorldClock.seconds() % length)
end

function WeatherService.refresh()
	local part = currentPart()
	local rolled, wind = rollFor(part)
	if override ~= nil then
		rolled = override
	end
	storming = rolled

	local want = if rolled then "Storm" else nil
	if workspace:GetAttribute("Weather") ~= want then
		workspace:SetAttribute("Weather", want)
	end
	if workspace:GetAttribute("WeatherWind") ~= wind then
		workspace:SetAttribute("WeatherWind", wind)
	end
end

task.spawn(function()
	while true do
		local ok, err = pcall(WeatherService.refresh)
		if not ok then
			warn("[WeatherService] " .. tostring(err))
		end
		task.wait(CHECK_SECONDS)
	end
end)

return WeatherService
