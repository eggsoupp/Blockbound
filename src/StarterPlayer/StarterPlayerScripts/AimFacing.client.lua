--[[
	AimFacing

	While the mouse is captured - shift-lock's crosshair, first person, or the
	right button held to turn the camera - the character faces where the
	camera looks, so a swing or a cast goes at the crosshair.

	Done the way shift-lock itself does it: UserGameSettings.RotationType =
	CameraRelative, which the Humanoid turns to on its own. That keeps
	Humanoid.AutoRotate in charge, so an ability or a swing that turns
	AutoRotate off to face its own way still wins, and nothing here fights
	the physics step.

	Right-drag is the one the stock camera leaves MovementRelative; this
	switches it, and switches back when the button is let go. Runs after the
	camera so it reads the camera's MouseBehavior for this frame.
]]

local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local settings = UserSettings():GetService("UserGameSettings")

local CAMERA_RELATIVE = Enum.RotationType.CameraRelative
local MOVEMENT_RELATIVE = Enum.RotationType.MovementRelative
local DEFAULT = Enum.MouseBehavior.Default

local ours = false

RunService:BindToRenderStep("BlockboundAimFacing", Enum.RenderPriority.Camera.Value + 1, function()
	local captured = UserInputService.MouseBehavior ~= DEFAULT
	if captured then
		if settings.RotationType ~= CAMERA_RELATIVE then
			settings.RotationType = CAMERA_RELATIVE
		end
		ours = true
	elseif ours then
		ours = false
		-- The camera sets CameraRelative itself for shift-lock and first
		-- person, and those capture the mouse, so this is right-drag ending.
		settings.RotationType = MOVEMENT_RELATIVE
	end
end)
