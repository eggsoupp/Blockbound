--[[
	CameraFov

	The player's resting field of view: the "fovFirst" or "fovThird" setting
	(Shared.UI.PlayerSettings), whichever view they are in (the LocalPlayer's
	FirstPerson attribute, set by StarterPlayerScripts.FirstPerson).

		CameraFov.base()     -- the resting FOV for the current view
		CameraFov.sprint()   -- base + SprintBonus

	Everything that widens the view for a moment (sprint, flight, impact
	kicks) goes back to base() rather than a fixed number. When the setting
	or the view changes, the camera is moved to the new base here, unless
	flight is running, which eases toward its own target every frame anyway.
]]

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")

local PlayerSettings = require(script.Parent:WaitForChild("PlayerSettings"))

local CameraFov = {}

-- Added on top of the base while sprinting.
CameraFov.SprintBonus = 10

local player = Players.LocalPlayer

function CameraFov.base(): number
	local key = if player and player:GetAttribute("FirstPerson") == true then "fovFirst" else "fovThird"
	return PlayerSettings.get(key)
end

function CameraFov.sprint(): number
	return CameraFov.base() + CameraFov.SprintBonus
end

local tween: Tween? = nil

local function refresh()
	local camera = workspace.CurrentCamera
	local character = player and player.Character
	if not camera or (character and character:GetAttribute("Flying") == true) then
		return
	end
	local target = if character and character:GetAttribute("Sprinting") == true
		then CameraFov.sprint()
		else CameraFov.base()
	if tween then
		tween:Cancel()
	end
	tween = TweenService:Create(camera, TweenInfo.new(0.2, Enum.EasingStyle.Sine, Enum.EasingDirection.Out), {
		FieldOfView = target,
	})
	tween:Play()
end

if player then
	PlayerSettings.Changed.Event:Connect(function(key)
		if key == "fovFirst" or key == "fovThird" then
			refresh()
		end
	end)
	player:GetAttributeChangedSignal("FirstPerson"):Connect(refresh)
end

return CameraFov
