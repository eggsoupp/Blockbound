--[[
	PotionService

	Drinking potions. A potion is used like the Scroll Chest: select it in the
	hotbar and click (InventoryClient sends the slot). Everything is checked
	here again: what is in that slot, that the drinker is alive, and that the
	right sickness is not on them.

	A drink takes PotionConfig.DrinkSeconds. The bottle is used up and the
	sickness starts the moment it is raised (so two clicks cannot drink two),
	and the potion works PotionConfig.EffectAt seconds in, at the lips. Every
	client draws the drink (StarterPlayerScripts.PotionClient: the bottle in
	the right hand, the arm raised, the head tipped back).

	A potion is refused, and kept, when it would do nothing: health or mana
	already full.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared:WaitForChild("Net"):WaitForChild("Remotes"))
local PotionConfig = require(Shared:WaitForChild("Potions"):WaitForChild("PotionConfig"))
local StatusEffects = require(Shared:WaitForChild("Status"):WaitForChild("StatusEffects"))

local Inventory = require(ServerScriptService:WaitForChild("InventoryService"))
local Store = require(ServerScriptService:WaitForChild("InventoryStore"))
local Feedback = require(ServerScriptService:WaitForChild("CommandFeedback"))
local CombatService = require(ServerScriptService:WaitForChild("CombatService"))
local ManaService = require(ServerScriptService:WaitForChild("ManaService"))
local StatusService = require(ServerScriptService:WaitForChild("StatusService"))

local Request = Remotes.ensure("PotionRequest", "RemoteEvent")
local Drink = Remotes.ensure("PotionDrink", "RemoteEvent")

local drinkingUntil = {}

local function sicknessName(id: string): string
	local effect = StatusEffects.Effects[id]
	return effect and effect.name or id
end

local function full(player: Player, kind: string): boolean
	if kind == "health" then
		local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
		return humanoid ~= nil and humanoid.Health >= humanoid.MaxHealth - 0.5
	end
	local current, max = ManaService.get(player)
	return current >= max - 0.5
end

local function drink(player: Player, slot: any)
	if type(slot) ~= "number" or slot % 1 ~= 0 or slot < 1 or slot > 9 then
		return
	end
	if Inventory.IsLoading(player) or not Inventory.GetInventory(player) or Store.isReadOnly(player) then
		return
	end
	local now = os.clock()
	if (drinkingUntil[player] or 0) > now then
		return
	end
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.Health <= 0 then
		return
	end

	local itemName, count = Inventory.GetSlot(player, slot)
	local potion = PotionConfig.get(itemName)
	if not potion or count < 1 then
		return
	end
	local kind = PotionConfig.Kinds[potion.kind]

	local left = StatusService.remaining(player, kind.sickness)
	if left > 0 then
		Feedback.tell(player, string.format("%s: you can drink another in %ds.", sicknessName(kind.sickness), math.ceil(left)), "bad")
		return
	end
	if full(player, potion.kind) then
		Feedback.tell(player, if potion.kind == "health" then "Your health is already full." else "Your mana is already full.", "bad")
		return
	end

	if not Inventory.RemoveItemByName(player, itemName, 1) then
		return
	end
	drinkingUntil[player] = now + PotionConfig.DrinkSeconds
	StatusService.apply(player, kind.sickness, kind.seconds)
	Drink:FireAllClients(player, itemName, PotionConfig.DrinkSeconds)

	task.delay(PotionConfig.EffectAt, function()
		if not player.Parent or player.Character ~= character or humanoid.Health <= 0 then
			return
		end
		if potion.kind == "health" then
			CombatService.heal(player, potion.amount)
		else
			ManaService.restore(player, potion.amount)
		end
	end)
end

Request.OnServerEvent:Connect(function(player, slot)
	local ok, err = pcall(drink, player, slot)
	if not ok then
		warn("[PotionService] " .. tostring(err))
	end
end)

Players.PlayerRemoving:Connect(function(player)
	drinkingUntil[player] = nil
end)
