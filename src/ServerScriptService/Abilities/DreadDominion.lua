-- Dread Dominion (Chaos; saved id RiftMaelstrom): a red dome of will round
-- the caster whose lightning lashes whatever stands near, then bursts.
-- Timings live in DominionPlan; this module only resolves hits and tells
-- observers who each lash found.
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local SSS = game:GetService("ServerScriptService")
local Http = game:GetService("HttpService")
local Plan = require(RS.Shared.Abilities.DominionPlan)
local EnemyConfig = require(RS.Shared.Enemies.EnemyConfig)
local EnemyService = require(SSS.EnemyService)
local CombatService = require(SSS.CombatService)

local DreadDominion = {}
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

function DreadDominion.duration()
	return Plan.duration()
end

--[[
	Everything within `radius` of `centre` that the dome can see (no wall in
	between), nearest first: { {model = m} or {player = p, root = r},
	position, distance }.
]]
local function victims(context, centre, radius, p)
	local list = {}
	local eye = centre + Vector3.new(0, 2.5, 0)
	local function visible(at)
		return workspace:Raycast(eye, at - eye, p) == nil
	end
	EnemyService.forEachNear(centre, radius + 4, function(model, position)
		local offset = position - centre
		local distance = Vector3.new(offset.X, 0, offset.Z).Magnitude
		if distance <= radius and math.abs(offset.Y) <= 14 and visible(position) then
			table.insert(list, { model = model, position = position, distance = distance })
		end
	end)
	for _, victim in ipairs(Players:GetPlayers()) do
		local character = victim ~= context.player and victim.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if root and humanoid and humanoid.Health > 0 then
			local offset = root.Position - centre
			local distance = Vector3.new(offset.X, 0, offset.Z).Magnitude
			if distance <= radius and math.abs(offset.Y) <= 14 and visible(root.Position) then
				table.insert(list, { player = victim, root = root, position = root.Position, distance = distance })
			end
		end
	end
	table.sort(list, function(a, b)
		return a.distance < b.distance
	end)
	return list
end

local function hurt(context, victim, amount, centre, push, lift)
	local away = victim.position - centre
	away = Vector3.new(away.X, 0, away.Z)
	away = if away.Magnitude > 0.1 then away.Unit else Vector3.xAxis
	if victim.model then
		context.damage(victim.model, amount)
		if push then
			EnemyService.knockback(victim.model, away, push, lift)
		end
	else
		CombatService.applyDamage(victim.player, amount, context.abilityName)
		if push then
			victim.root:ApplyImpulse((away * push + Vector3.new(0, lift, 0)) * victim.root.AssemblyMass)
		end
	end
end

function DreadDominion.cast(context)
	local p = params(context.character)
	local id = Http:GenerateGUID(false)
	context.broadcast({
		id = id,
		origin = context.origin,
		centre = Plan.centre(context.root.Position, p),
		startedAt = workspace:GetServerTimeNow(),
		seed = context.seed,
	})

	local scope = context.scope
	local function centre()
		if context.humanoid.Health <= 0 or not context.root.Parent then
			scope:destroy()
			return nil
		end
		return Plan.centre(context.root.Position, p)
	end

	for _, at in ipairs(T.Ticks) do
		scope:delay(at, function()
			local here = centre()
			if not here then
				return
			end
			local targets = {}
			for i, victim in ipairs(victims(context, here, T.Radius, p)) do
				if i > T.TickTargets then
					break
				end
				hurt(context, victim, T.TickDamage, here)
				table.insert(targets, victim.position)
			end
			context.impact({ id = id, event = "pulse", position = here, targets = targets, startedAt = workspace:GetServerTimeNow() })
		end)
	end
	scope:delay(T.Collapse, function()
		local here = centre()
		if not here then
			return
		end
		local targets = {}
		for _, victim in ipairs(victims(context, here, T.FinalRadius, p)) do
			hurt(context, victim, T.FinalDamage, here, T.FinalPush, T.FinalLift)
			if #targets < 10 then
				table.insert(targets, victim.position)
			end
		end
		context.impact({ id = id, event = "collapse", position = here, targets = targets, startedAt = workspace:GetServerTimeNow() })
	end)
	return true
end

return DreadDominion
