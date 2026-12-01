-- Starts the accessory effects (Accessories.AccessoryService).
local ServerScriptService = game:GetService("ServerScriptService")

require(ServerScriptService:WaitForChild("Accessories"):WaitForChild("AccessoryService")).init()
