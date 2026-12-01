-- Crimson Rend (Chaos; saved id VioletTempest): a row of crimson crescents
-- torn up along the swing. Timings and placement live in CrimsonRendPlan;
-- this module only resolves hits.
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local SSS = game:GetService("ServerScriptService")
local Http = game:GetService("HttpService")
local Plan = require(RS.Shared.Abilities.CrimsonRendPlan)
local EnemyConfig = require(RS.Shared.Enemies.EnemyConfig)
local EnemyService = require(SSS.EnemyService)
local CombatService = require(SSS.CombatService)

local CrimsonRend = {}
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

function CrimsonRend.duration()
	return Plan.duration()
end

-- Is `at` standing in any crescent of the row?
local function inside(points, at)
	for _, point in ipairs(points) do
		local offset = at - point
		if Vector3.new(offset.X, 0, offset.Z).Magnitude <= T.HitRadius and offset.Y >= -3 and offset.Y <= T.HitHeight then
			return true
		end
	end
	return false
end

-- One hit on everything standing in the row, each victim once. The
-- eruption also throws them along the swing.
local function strike(context, points, forward, amount, throw)
	local seen = {}
	for _, point in ipairs(points) do
		EnemyService.forEachNear(point, T.HitRadius + 4, function(model, position)
			if seen[model] or not inside(points, position) then
				return
			end
			seen[model] = true
			context.damage(model, amount)
			if throw then
				EnemyService.knockback(model, forward, T.Push, T.Lift)
			end
		end)
	end
	for _, victim in ipairs(Players:GetPlayers()) do
		local character = victim ~= context.player and victim.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if root and humanoid and humanoid.Health > 0 and inside(points, root.Position) then
			CombatService.applyDamage(victim, amount, context.abilityName)
			if throw then
				root:ApplyImpulse((forward * T.Push + Vector3.new(0, T.Lift, 0)) * root.AssemblyMass)
			end
		end
	end
end

function CrimsonRend.cast(context)
	local forward = Plan.forward(context.origin, context.target)
	local points = Plan.points(context.origin.Position, forward, params(context.character))
	if #points == 0 then
		-- Facing straight into a wall: nothing to tear up, nothing charged
		-- beyond the cast itself.
		points = { context.origin.Position - Vector3.new(0, 3, 0) + forward * T.First }
	end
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
	scope:delay(T.WindUp, function()
		if not alive() then
			scope:destroy()
			return
		end
		strike(context, points, forward, T.EruptDamage, true)
		context.impact({ id = id, event = "strike", position = points[1], startedAt = workspace:GetServerTimeNow() })
	end)
	for _, after in ipairs(T.Crackles) do
		scope:delay(T.WindUp + after, function()
			strike(context, points, forward, T.CrackleDamage, false)
		end)
	end
	return true
end

return CrimsonRend
