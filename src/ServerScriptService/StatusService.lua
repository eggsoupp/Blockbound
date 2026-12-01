--[[
	StatusService

	Timed effects on players: the potion sicknesses and the afflictions enemy
	hits leave (poison, bleeding, slowness...). The list and the words are
	Shared.Status.StatusEffects.

		StatusService.apply(player, id, seconds)   start, or extend to the later end
		StatusService.has(player, id)              -> true while it lasts
		StatusService.remaining(player, id)        -> seconds left, 0 when none
		StatusService.clear(player, id)

	This only keeps the timers and publishes them (one Player attribute per
	effect, its end in server time) for StarterPlayerScripts.StatusBar. What
	an effect DOES stays with whoever applies it: the damage ticks are
	VoxelMoves', the slowdown CreatureKit's, the potion lockout PotionService's.

	Effects that are not `persists` end when the character dies or respawns.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local StatusEffects = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Status"):WaitForChild("StatusEffects"))

local StatusService = {}

local function now(): number
	return workspace:GetServerTimeNow()
end

function StatusService.remaining(player: Player, id: string): number
	local endsAt = player:GetAttribute(StatusEffects.attribute(id))
	if type(endsAt) ~= "number" then
		return 0
	end
	return math.max(0, endsAt - now())
end

function StatusService.has(player: Player, id: string): boolean
	return StatusService.remaining(player, id) > 0
end

function StatusService.clear(player: Player, id: string)
	player:SetAttribute(StatusEffects.attribute(id), nil)
end

-- `exact`: end at now + seconds even if that is sooner than the current end
-- (a slow that replaces the last one, as CreatureKit.slow does).
function StatusService.apply(player: Player, id: string, seconds: number, exact: boolean?)
	if not StatusEffects.Effects[id] then
		warn("[StatusService] unknown effect " .. tostring(id))
		return
	end
	if not (seconds > 0) or not player.Parent then
		return
	end
	local attribute = StatusEffects.attribute(id)
	local endsAt = now() + seconds
	local current = player:GetAttribute(attribute)
	if not exact and type(current) == "number" and current >= endsAt then
		return
	end
	player:SetAttribute(attribute, endsAt)
	-- Tidied away once it runs out. A later apply moves the end, and this
	-- check then sees an end still ahead and leaves it for that apply's delay.
	task.delay(seconds + 0.05, function()
		local value = player:GetAttribute(attribute)
		if type(value) == "number" and value <= now() then
			player:SetAttribute(attribute, nil)
		end
	end)
end

-- An enemy's `dot` style ("poison", "bleed"...) as an effect.
function StatusService.afflict(player: Player, style: string?, seconds: number)
	local id = style and StatusEffects.ByStyle[style]
	if id then
		StatusService.apply(player, id, seconds)
	end
end

local function clearCharacterBound(player: Player)
	for id, effect in pairs(StatusEffects.Effects) do
		if not effect.persists then
			player:SetAttribute(StatusEffects.attribute(id), nil)
		end
	end
end

local function watch(player: Player)
	player.CharacterAdded:Connect(function(character)
		clearCharacterBound(player)
		local humanoid = character:WaitForChild("Humanoid", 10)
		if humanoid then
			humanoid.Died:Connect(function()
				clearCharacterBound(player)
			end)
		end
	end)
end

Players.PlayerAdded:Connect(watch)
for _, player in ipairs(Players:GetPlayers()) do
	watch(player)
end

return StatusService
