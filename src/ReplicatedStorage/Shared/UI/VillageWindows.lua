--[[
	VillageWindows

	How the spawn village's dialogue (StarterPlayerScripts.VillageDialogue)
	opens a window owned by another client script. Client only: every
	LocalScript gets this same table.

	  VillageWindows.on("AspectShop", function(host, option) ... end)  -- the window's script
	  VillageWindows.open("AspectShop", host, option)                    -- the dialogue

	`host` is the prompt's part, for walking-away checks; `option` is
	whatever the dialogue option carries (a tab name).

	  AspectShop   ShopClient            permanent aspects (Robux)
	  Wish         WishClient            the Starfall banner (wishing)
	  WishShop     WishClient            the merchant's Wish Stars for coins
	  Notices      NoticeBoardClient     option = tab key
	  Shopkeeper   ShopkeeperClient      option = "Sell" | "Buy"
]]

local VillageWindows = {}

local handlers = {}

function VillageWindows.on(name: string, handler)
	handlers[name] = handler
end

--[[
	A village window counts as an open menu (MenuState) while it is visible,
	without locking movement, so walking away still closes it. That keeps a
	click in the world from re-using the landmark behind it (InteractClient's
	click-anywhere-in-the-ring) and abilities and hotbar keys off it.
]]
local MenuState = require(script.Parent:WaitForChild("MenuState"))

function VillageWindows.track(name: string, window: GuiObject)
	local menuName = "Village" .. name
	local function sync()
		MenuState.setOpen(menuName, window.Visible and window:IsDescendantOf(game), false)
	end
	window:GetPropertyChangedSignal("Visible"):Connect(sync)
	sync()
end

function VillageWindows.open(name: string, host: Instance?, option: any?): boolean
	local handler = handlers[name]
	if not handler then
		warn("[VillageWindows] nothing opens " .. tostring(name))
		return false
	end
	task.spawn(handler, host, option)
	return true
end

return VillageWindows
