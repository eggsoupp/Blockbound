--[[
	PotionClient

	Draws a potion being drunk, on everybody's screen: the bottle (its voxel
	model, Shared.Potions.PotionModels) appears in the right hand, the arm
	brings it up, the head tips back while it is drained, and the arm comes
	down empty. About PotionConfig.DrinkSeconds long.

	PotionService decides everything and tells every client "this player is
	drinking this potion"; nothing here changes health or mana.

	The pose is laid over the Animator's with Shared.Abilities.VFX.CastPose
	(its header lists which way each joint turns), so walking keeps the legs
	moving while the arm drinks.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared:WaitForChild("Net"):WaitForChild("Remotes"))
local PotionModels = require(Shared:WaitForChild("Potions"):WaitForChild("PotionModels"))
local CastPose = require(Shared:WaitForChild("Abilities"):WaitForChild("VFX"):WaitForChild("CastPose"))
local CombatAudio = require(Shared:WaitForChild("Audio"):WaitForChild("CombatAudio"))

local Drink = Remotes.wait("PotionDrink", 30)

local rot, swing = CastPose.rot, CastPose.swing

-- Bottle up in front of the mouth, then tipped bottom-up with the head back.
-- Solved against the blocky R15 body (AvatarStyle) by forward kinematics so
-- the neck of the bottle meets the mouth: a bent elbow cannot reach it on
-- these proportions, so the arm stays nearly straight and comes across.
local RAISE = {
	RightShoulder = swing(70, 50),
	RightElbow = rot(10),
	RightWrist = rot(-60, 0, 15),
}
local DRAIN = {
	RightShoulder = swing(130, 60),
	RightElbow = rot(10),
	RightWrist = rot(0, 0, 60),
	Neck = rot(20),
	Waist = rot(5),
}

-- At a 0.9 s drink: up by 0.22, drained 0.40-0.62, down by the end.
local function keysFor(duration: number)
	local s = duration / 0.9
	return {
		{ at = 0, w = 0, pose = RAISE },
		{ at = 0.22 * s, w = 1, pose = RAISE },
		{ at = 0.4 * s, w = 1, pose = DRAIN },
		{ at = 0.62 * s, w = 1, pose = DRAIN },
		{ at = 0.9 * s, w = 0, pose = RAISE },
	}
end

-- Where the bottle sits in the fist, from the hand's grip attachment: held
-- by its lower half, neck out past the thumb (the fist would hide it otherwise).
local GRIP = CFrame.Angles(math.rad(90), 0, 0) * CFrame.new(0, 0.4, 0)

local drinking = {} -- character -> token

local function play(player: Player, itemName: string, duration: number)
	local character = player.Character
	local hand = character and character:FindFirstChild("RightHand")
	if not hand then
		return
	end
	local token = {}
	drinking[character] = token

	-- The bottle, welded into the fist.
	local bottle = PotionModels.clone(itemName)
	if bottle then
		local attachment = hand:FindFirstChild("RightGripAttachment")
		local grip = (if attachment then attachment.CFrame else CFrame.new(0, -hand.Size.Y / 2, 0)) * GRIP
		bottle.Name = "DrinkingPotion"
		bottle:PivotTo(hand.CFrame * grip)
		local weld = Instance.new("Weld")
		weld.Part0 = hand
		weld.Part1 = bottle.PrimaryPart
		weld.C0 = grip
		weld.Parent = bottle.PrimaryPart
		bottle.Parent = character
	end

	-- A short bubbling gulp as it is drained.
	task.delay(0.3 * duration, function()
		if drinking[character] == token then
			pcall(CombatAudio.play, "bubbles", hand, 0.35, 1.5)
		end
	end)

	local keys = keysFor(duration)
	local found = CastPose.joints(character)
	local started = os.clock()
	local connection
	connection = RunService.PreSimulation:Connect(function()
		local t = os.clock() - started
		if drinking[character] ~= token or not character.Parent or t > keys[#keys].at then
			connection:Disconnect()
			if bottle then
				bottle:Destroy()
			end
			if drinking[character] == token then
				drinking[character] = nil
			end
			return
		end
		local mix, weight = CastPose.sample(keys, t)
		CastPose.apply(found, mix, weight)
		-- The empty bottle goes as the arm comes down.
		if bottle and bottle.Parent and t > keys[#keys - 1].at + 0.12 * duration then
			bottle:Destroy()
		end
	end)
end

Drink.OnClientEvent:Connect(function(player, itemName, duration)
	if typeof(player) ~= "Instance" or not player:IsA("Player") or type(itemName) ~= "string" then
		return
	end
	play(player, itemName, tonumber(duration) or 0.9)
end)
