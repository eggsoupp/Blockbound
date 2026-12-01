--[[
	AccessoryMovement

	The movement accessories give, on the client that owns the character's
	physics. GearService mirrors the worn totals onto the player:

	  GearJump     multiplies the character's own jump (Iron Horseshoe...)
	  ExtraJumps   jumps you may take in mid-air (Cloud in a Bottle...)
	  SlowFall     hold jump while falling to glide down (Crow Feather...)

	Walk speed (GearSpeed) is spring-crouch-walk's, the one place WalkSpeed is
	written. Nothing here runs while FlightClient has the character flying.
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Remotes = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Net"):WaitForChild("Remotes"))

local player = Players.LocalPlayer

-- Tells the server a mid-air jump happened, so everyone sees the puff.
local AccessoryJump = Remotes.wait("AccessoryJump")

local GLIDE_FALL_SPEED = 9 -- studs per second, the most a glide falls
local AIR_JUMP_DELAY = 0.18 -- seconds off the ground before an air jump counts

local function jumpHeld(humanoid)
	if humanoid.Jump then
		return true
	end
	return UserInputService:GetFocusedTextBox() == nil and UserInputService:IsKeyDown(Enum.KeyCode.Space)
end

local function onCharacter(character)
	local humanoid = character:WaitForChild("Humanoid", 10)
	local root = character:WaitForChild("HumanoidRootPart", 10)
	if not humanoid or not root then
		return
	end

	local baseJumpPower, baseJumpHeight = humanoid.JumpPower, humanoid.JumpHeight
	local function applyJump()
		local scale = player:GetAttribute("GearJump") or 1
		humanoid.JumpPower = baseJumpPower * scale
		-- Height grows with the square of launch speed; scale the speed.
		humanoid.JumpHeight = baseJumpHeight * scale * scale
	end
	applyJump()

	local connections = {}
	table.insert(connections, player:GetAttributeChangedSignal("GearJump"):Connect(applyJump))

	local airJumpsUsed = 0
	local leftGroundAt = math.huge
	local lastAirJump = 0
	local jumpWasHeld = false

	table.insert(connections, humanoid.StateChanged:Connect(function(_, new)
		if new == Enum.HumanoidStateType.Landed or new == Enum.HumanoidStateType.Running then
			airJumpsUsed = 0
			leftGroundAt = math.huge
		elseif new == Enum.HumanoidStateType.Freefall or new == Enum.HumanoidStateType.Jumping then
			if leftGroundAt == math.huge then
				leftGroundAt = os.clock()
			end
		end
	end))

	table.insert(connections, RunService.Heartbeat:Connect(function()
		if humanoid.Health <= 0 or character:GetAttribute("Flying") then
			jumpWasHeld = false
			return
		end
		local held = jumpHeld(humanoid)
		local pressed = held and not jumpWasHeld
		jumpWasHeld = held

		local airborne = humanoid.FloorMaterial == Enum.Material.Air
		if not airborne then
			return
		end
		local velocity = root.AssemblyLinearVelocity

		-- A fresh press, well clear of the ground: spend an air jump.
		local extra = player:GetAttribute("ExtraJumps") or 0
		local now = os.clock()
		if pressed and airJumpsUsed < extra and now - leftGroundAt >= AIR_JUMP_DELAY and now - lastAirJump > 0.2 then
			airJumpsUsed += 1
			lastAirJump = now
			local launch = if humanoid.UseJumpPower then humanoid.JumpPower else math.sqrt(2 * workspace.Gravity * humanoid.JumpHeight)
			root.AssemblyLinearVelocity = Vector3.new(velocity.X, launch, velocity.Z)
			AccessoryJump:FireServer()
			return
		end

		-- Holding jump on the way down: glide.
		if held and player:GetAttribute("SlowFall") and velocity.Y < -GLIDE_FALL_SPEED then
			root.AssemblyLinearVelocity = Vector3.new(velocity.X, -GLIDE_FALL_SPEED, velocity.Z)
		end
	end))

	humanoid.Died:Once(function()
		for _, connection in ipairs(connections) do
			connection:Disconnect()
		end
	end)
	character.Destroying:Once(function()
		for _, connection in ipairs(connections) do
			connection:Disconnect()
		end
	end)
end

player.CharacterAdded:Connect(onCharacter)
if player.Character then
	task.spawn(onCharacter, player.Character)
end
