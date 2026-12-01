--[[
	Worldrend (Celestial): Signus's beam in a player's hands. Timing and reach
	are WorldrendPlan's.

	It LOOKS exactly like the boss's, because it is drawn by the same code: the
	server keeps one invisible carrier tagged SignusVisual with SignusKind
	"RiftBeam", which SignusVisuals renders on every client (gates, layered
	beam, lightning helix, hum), and the beam's bursts and sounds go out over
	BossEffect as Signus's own kinds (beamCharge, beamFire, beamImpact). The
	caster's pose, facing and aim reports are WorldrendVFX's.

	The server owns:
	  - the line: from in front of the caster's chest toward the aim their
	    client reports (WorldrendAim), turning after it at Tuning.Track degrees
	    a second while charging and Tuning.Turn once it fires, and ending at the
	    first block it meets
	  - the hits: every Tick, everyone within Radius of the line - enemies
	    through context.damage, other players capped at PlayerCap per beam
	  - the ground: natural ground the beam meets burns out and is flung aside
	    (SignusMoves.displace), at most Bore cells a cast and never more than
	    Depth cells below where it first met it. TerrainExcavation refuses the
	    spawn and anything placed or built; islands are left alone entirely.
]]
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local CollectionService = game:GetService("CollectionService")
local RS = game:GetService("ReplicatedStorage")
local SSS = game:GetService("ServerScriptService")

local Plan = require(RS.Shared.Abilities.WorldrendPlan)
local AbilityConfig = require(RS.Shared.Abilities.AbilityConfig)
local Remotes = require(RS.Shared.Net.Remotes)
local PlaceConfig = require(RS.Shared.PlaceConfig)
local EnemyService = require(SSS.EnemyService)
local CombatService = require(SSS.CombatService)
local TerrainManager = require(SSS.TerrainManager)
local SignusMoves = require(SSS.Bosses.SignusMoves)

local Worldrend = {}

local T = Plan.Tuning
local CELL = 4
local ISLAND = PlaceConfig.isIsland()
local flat = Plan.flat
local displace = SignusMoves.displace

local BossEffect = Remotes.ensure("BossEffect", "RemoteEvent")
local AimRemote = Remotes.ensure("WorldrendAim", "RemoteEvent")

-- player -> the aim their client last reported, only while their beam lives.
local aims: { [Player]: Vector3 } = {}

local function finite(v: Vector3): boolean
	return v.X == v.X and v.Y == v.Y and v.Z == v.Z and v.Magnitude < 1e6
end

AimRemote.OnServerEvent:Connect(function(player, point)
	if aims[player] and typeof(point) == "Vector3" and finite(point) then
		aims[player] = point
	end
end)
Players.PlayerRemoving:Connect(function(player)
	aims[player] = nil
end)

-- Blocks stop it, as they stop Signus's: the generated terrain only (player
-- placements are part of it), never bodies.
local sightParams = RaycastParams.new()
sightParams.FilterType = Enum.RaycastFilterType.Include
local function sightBlock(from: Vector3, to: Vector3): RaycastResult?
	local folder = workspace:FindFirstChild("GeneratedTerrain")
	if not folder then
		return nil
	end
	sightParams.FilterDescendantsInstances = { folder }
	return workspace:Raycast(from, to - from, sightParams)
end

local function groundUnder(position: Vector3): Vector3
	return Vector3.new(position.X, EnemyService.groundAt(position.X, position.Z, position.Y), position.Z)
end

-- Turns a direction toward another by at most `maxRadians`.
local function turn(from: Vector3, to: Vector3, maxRadians: number): Vector3
	local angle = math.acos(math.clamp(from:Dot(to), -1, 1))
	if angle <= maxRadians then
		return to
	end
	local axis = from:Cross(to)
	if axis.Magnitude < 1e-4 then
		return from
	end
	return (CFrame.fromAxisAngle(axis.Unit, maxRadians) * from).Unit
end

-- Signus's bursts and sounds, drawn by SignusVFX on everyone near enough.
local function fx(kind: string, position: Vector3, extra: { [string]: any }?)
	local payload = { boss = "Signus", kind = kind, position = position, startedAt = workspace:GetServerTimeNow(), phase = 2 }
	for key, value in pairs(extra or {}) do
		payload[key] = value
	end
	for _, player in ipairs(Players:GetPlayers()) do
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		if root and (root.Position - position).Magnitude <= AbilityConfig.BroadcastRadius then
			BossEffect:FireClient(player, payload)
		end
	end
end

--[[
	How high the ground was, per 8-stud patch, the first time this beam met
	it: it may dig only Depth cells below that, so it ploughs a trench rather
	than drilling a shaft (SignusMoves.groundReference, per cast).
]]
local function groundReference(surface, cell: Vector3): number
	local px, pz = math.floor(cell.X / 8), math.floor(cell.Z / 8)
	local key = px .. ":" .. pz
	if not surface[key] then
		local y = cell.Y
		for dx = -1, 1 do
			for dz = -1, 1 do
				local known = surface[(px + dx) .. ":" .. (pz + dz)]
				if known and known > y then
					y = known
				end
			end
		end
		surface[key] = y
	end
	return surface[key]
end

-- The invisible carrier SignusVisuals draws the beam on. Attributes go on
-- before it is parented, so no client mounts it half-described.
local function newCarrier(origin: Vector3, target: Vector3, startedAt: number): Part
	local part = Instance.new("Part")
	part.Name = "Worldrend"
	part.Size = Vector3.one
	part.Transparency = 1
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.CFrame = CFrame.new(origin)
	part:SetAttribute("SignusKind", "RiftBeam")
	-- Signus's second-form beam: wider, with the black core.
	part:SetAttribute("Phase", 2)
	part:SetAttribute("Gates", T.Gates)
	part:SetAttribute("Target", target)
	part:SetAttribute("StartedAt", startedAt)
	part:SetAttribute("Duration", Plan.carrierDuration())
	part:SetAttribute("Radius", T.Radius)
	part:SetAttribute("Charge", T.Charge)
	part:SetAttribute("Hit", false)
	part:SetAttribute("Normal", Vector3.yAxis)
	CollectionService:AddTag(part, "SignusVisual")
	return part
end

function Worldrend.duration()
	return Plan.duration()
end

function Worldrend.cast(context)
	local player, root, scope = context.player, context.root, context.scope
	local startedAt = workspace:GetServerTimeNow()
	local origin = Plan.origin(root.Position, context.target - root.Position)
	local direction = context.target - origin
	direction = if direction.Magnitude > 0.1 then direction.Unit else flat(root.CFrame.LookVector)

	local carrier = newCarrier(origin, origin + direction * T.Range, startedAt)
	carrier.Parent = workspace
	scope:add(carrier)

	aims[player] = context.target
	scope:add(function()
		aims[player] = nil
	end)

	context.broadcast({ startedAt = startedAt, carrier = carrier })
	fx("beamCharge", origin, { audioOnly = true })

	local total = Plan.total()
	local began = os.clock()
	local last = began
	local fired, tick, lastEnd = false, -1, nil
	local bored, lastBore = 0, -math.huge
	local rend, groups, surface = {}, {}, {}
	-- One ledger per beam: player -> damage dealt, so PlayerCap holds.
	local dealt: { [Player]: number } = {}

	local function carry(age: number)
		for _, g in ipairs(groups) do
			if not g.done then
				local a = math.clamp((age - g.at) / 1.1, 0, 1)
				g.moved:update(a)
				if a >= 1 then
					g.moved:finish()
					g.done = true
				end
			end
		end
	end

	local function hitLine(from: Vector3, to: Vector3, block: RaycastResult?)
		local delta = to - from
		local lengthSquared = math.max(delta:Dot(delta), 0.01)
		local function near(position: Vector3, slack: number): boolean
			local f = math.clamp((position - from):Dot(delta) / lengthSquared, 0, 1)
			if (position - from:Lerp(to, f)).Magnitude > T.Radius + slack then
				return false
			end
			-- Past the end of a blocked beam only the open side of the block burns.
			return not (block and f >= 0.98 and sightBlock(to + block.Normal * 1.5, position))
		end
		local seen = {}
		for d = 0, delta.Magnitude + 6, 10 do
			EnemyService.forEachNear(from + direction * d, T.Radius + 10, function(model, position)
				if not seen[model] and near(position, 2) then
					seen[model] = true
					context.damage(model, T.Damage)
				end
			end)
		end
		for _, victim in ipairs(Players:GetPlayers()) do
			local victimRoot = victim ~= player and victim.Character and victim.Character:FindFirstChild("HumanoidRootPart")
			if victimRoot and near(victimRoot.Position, 0) then
				local allowed = math.min(T.Damage, T.PlayerCap - (dealt[victim] or 0))
				if allowed > 0 then
					dealt[victim] = (dealt[victim] or 0) + allowed
					CombatService.applyDamage(victim, allowed, context.abilityName)
				end
			end
		end
	end

	-- The ground the beam meets burns out and is flung aside, as Signus's does.
	local function bore(block: RaycastResult)
		if ISLAND or bored >= T.Bore then
			return
		end
		local cell = block.Position - block.Normal * (CELL * 0.5)
		if cell.Y < groundReference(surface, cell) - T.Depth * CELL - 0.1 then
			return
		end
		local plan = TerrainManager:PlanExcavation({ { x = cell.X, z = cell.Z, y = cell.Y, depth = 2 } }, { maxCells = math.min(3, T.Bore - bored) })
		if #plan > 0 then
			local moved = displace(scope, plan, block.Position, 4, "throw")
			bored += moved.count
			table.insert(groups, { moved = moved, at = os.clock() - began })
		end
	end

	local connection
	connection = scope:add(RunService.Heartbeat:Connect(function()
		local now = os.clock()
		local dt = math.min(now - last, 0.1)
		last = now
		local age = now - began
		if age >= total + T.Aftermath or not root.Parent then
			for _, g in ipairs(groups) do
				if not g.done then
					g.moved:finish()
					g.done = true
				end
			end
			connection:Disconnect()
			return
		end
		carry(age)
		if age >= total then
			return
		end

		-- The aim, turned toward at the phase's rate. A point right at the
		-- hands (the mouse on the caster's own body, or on water just in front)
		-- says nothing about a direction, so it is ignored.
		local want = aims[player]
		origin = Plan.origin(root.Position, direction)
		if want and (want - origin).Magnitude > T.MinAim then
			local rate = if age < T.Charge then T.Track else T.Turn
			direction = turn(direction, (want - origin).Unit, math.rad(rate) * dt)
		end
		carrier.CFrame = CFrame.new(origin)

		-- The first block on the line, if any: that is where it ends.
		local block = sightBlock(origin, origin + direction * T.Range)
		local finish = if block then block.Position else origin + direction * T.Range
		if not lastEnd or (finish - lastEnd).Magnitude > 0.15 then
			carrier:SetAttribute("Target", finish)
			lastEnd = finish
		end
		carrier:SetAttribute("Hit", block ~= nil)
		if block then
			carrier:SetAttribute("Normal", block.Normal)
		end

		if age < T.Charge then
			return
		end
		if not fired then
			fired = true
			fx("beamFire", origin, { direction = direction })
			-- Where it first lands goes up in the full SS3 explosion.
			if block then
				fx("impact", block.Position, { radius = T.LandingRadius })
			end
			-- Ground close under the line tears up, from the hands outward.
			if not ISLAND then
				local delta = finish - origin
				for d = 8, delta.Magnitude, 7 do
					if #rend >= T.Rend then
						break
					end
					local point = origin + direction * d
					local ground = groundUnder(point)
					if point.Y - ground.Y < 7 then
						table.insert(rend, { at = age + d / delta.Magnitude * 0.6, point = ground })
					end
				end
			end
		end
		for _, r in ipairs(rend) do
			if not r.taken and age >= r.at then
				r.taken = true
				local plan = TerrainManager:PlanExcavation({ { x = r.point.X, z = r.point.Z, y = r.point.Y, depth = 1 } }, { maxCells = 1 })
				if #plan > 0 then
					table.insert(groups, { moved = displace(scope, plan, r.point, 5, "throw"), at = age })
				end
			end
		end
		if block and age - lastBore >= T.BoreEvery then
			lastBore = age
			bore(block)
			fx("beamImpact", block.Position, { normal = block.Normal })
		end
		local nowTick = math.floor((age - T.Charge) / T.Tick)
		if nowTick ~= tick then
			tick = nowTick
			hitLine(origin, finish, block)
		end
	end))
	return true
end

return Worldrend
