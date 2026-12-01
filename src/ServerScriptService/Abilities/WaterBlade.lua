-- Water Blade (Tide): an overhead water slash that slams the ground ahead
-- and sends a run of geysers on along the swing. Timings and placement live
-- in WaterBladePlan; this module only resolves hits.
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local SSS = game:GetService("ServerScriptService")
local Http = game:GetService("HttpService")
local Plan = require(RS.Shared.Abilities.WaterBladePlan)
local EnemyConfig = require(RS.Shared.Enemies.EnemyConfig)
local EnemyService = require(SSS.EnemyService)
local CombatService = require(SSS.CombatService)

local WaterBlade = {}
local T = Plan.Tuning

local function params(character)
	local p = RaycastParams.new()
	p.FilterType = Enum.RaycastFilterType.Exclude
	p.RespectCanCollide = true
	local exclude = { character }
	for _, player in ipairs(Players:GetPlayers()) do
		if player.Character then
			table.insert(exclude, player.Character)
		end
	end
	local enemies = workspace:FindFirstChild(EnemyConfig.WorldFolder)
	if enemies then
		table.insert(exclude, enemies)
	end
	p.FilterDescendantsInstances = exclude
	return p
end

function WaterBlade.duration()
	return Plan.duration()
end

local function inside(point, radius, at)
	local offset = at - point
	return Vector3.new(offset.X, 0, offset.Z).Magnitude <= radius and offset.Y >= -3 and offset.Y <= T.HitHeight
end

local function away(from, at, fallback)
	local flat = Vector3.new(at.X - from.X, 0, at.Z - from.Z)
	return if flat.Magnitude > 0.5 then flat.Unit else fallback
end

-- One hit on everything standing in the splash at `point`, each victim at
-- most once per `seen`. Thrown away from the splash, and along the swing.
local function splash(context, seen, point, radius, amount, push, lift, forward)
	EnemyService.forEachNear(point, radius + 4, function(model, position)
		if seen[model] or not inside(point, radius, position) then
			return
		end
		seen[model] = true
		context.damage(model, amount)
		EnemyService.knockback(model, (away(point, position, forward) + forward).Unit, push, lift)
	end)
	for _, victim in ipairs(Players:GetPlayers()) do
		local character = victim ~= context.player and victim.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if root and humanoid and humanoid.Health > 0 and not seen[character] and inside(point, radius, root.Position) then
			seen[character] = true
			CombatService.applyDamage(victim, amount, context.abilityName)
			local throw = (away(point, root.Position, forward) + forward).Unit
			root:ApplyImpulse((throw * push + Vector3.new(0, lift, 0)) * root.AssemblyMass)
		end
	end
end

function WaterBlade.cast(context)
	local forward = Plan.forward(context.origin, context.target)
	local points = Plan.points(context.origin.Position, forward, params(context.character))
	local id = Http:GenerateGUID(false)
	context.broadcast({
		id = id,
		origin = context.origin,
		forward = forward,
		points = points,
		startedAt = workspace:GetServerTimeNow(),
	})

	local scope = context.scope
	local function alive()
		return context.humanoid.Health > 0 and context.root.Parent ~= nil
	end
	scope:delay(Plan.impactAt(), function()
		if not alive() then
			scope:destroy()
			return
		end
		splash(context, {}, points[1], T.SlamRadius, T.SlamDamage, T.SlamPush, T.SlamLift, forward)
		context.impact({ id = id, event = "strike", position = points[1], startedAt = workspace:GetServerTimeNow() })
	end)
	-- The surge hits each victim once across all its geysers.
	local surged = {}
	for i = 2, #points do
		scope:delay(Plan.surgeAt(i - 1), function()
			splash(context, surged, points[i], T.SurgeRadius, T.SurgeDamage, T.SurgePush, T.SurgeLift, forward)
		end)
	end
	return true
end

return WaterBlade
