--[[
	HotbarRequest

	Lets another client script ask for a hotbar slot to be selected, the same
	as pressing its number key. InventoryClient owns selection (and the
	server owns the held tool); this only carries the ask.

		HotbarRequest.select(3)               -- like pressing 3
		HotbarRequest.onSelect(function(slot) end)   -- InventoryClient listens

	Used by the tutorial to put the axe in the player's hand once, the first
	time it is needed: picking a hotbar slot is not the skill being taught,
	chopping is. The player can put it away or swap it like any other.
]]

local HotbarRequest = {}

local event = Instance.new("BindableEvent")

function HotbarRequest.select(slot: number)
	if type(slot) == "number" then
		event:Fire(slot)
	end
end

function HotbarRequest.onSelect(callback: (number) -> ()): RBXScriptConnection
	return event.Event:Connect(callback)
end

return HotbarRequest
