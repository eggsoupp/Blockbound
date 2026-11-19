--[[
	CreatureAwareness

	The "!" that pops over a creature the moment it notices you, and the "?"
	over one that has lost you and is looking about. Read from the Awareness
	attribute ServerScriptService.Creatures.CreatureBrain sets on each
	ordinary creature (calm, alert, engaged, hunt, search, return, flee).
	Local and cosmetic; nothing is sent back.

	  alert                     yellow "!"   it has seen you; it comes next
	  engaged from calm/search  red "!"      straight in (you hit it, or its
	                                         pack called it)
	  search                    white "?"    lost you; looking where you were
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local EnemyConfig = require(Shared:WaitForChild("Enemies"):WaitForChild("EnemyConfig"))
local Theme = require(Shared:WaitForChild("UI"):WaitForChild("Theme"))

local MAX_DISTANCE = 110
local HOLD_SECONDS = 0.85

local MARKS = {
	alert = { text = "!", color = Color3.fromRGB(255, 212, 60) },
	angry = { text = "!", color = Color3.fromRGB(255, 82, 64) },
	search = { text = "?", color = Color3.fromRGB(236, 236, 236) },
}

local POP_IN = TweenInfo.new(0.14, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
local SETTLE = TweenInfo.new(0.1, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local FADE = TweenInfo.new(0.25, Enum.EasingStyle.Quad, Enum.EasingDirection.In)

local folder = workspace:WaitForChild(EnemyConfig.WorldFolder)
local watched = {}

local function anchorOf(model: Model): BasePart?
	return model.PrimaryPart or model:FindFirstChildWhichIsA("BasePart", true)
end

local function pop(model: Model, mark)
	local anchor = anchorOf(model)
	local camera = workspace.CurrentCamera
	if not anchor or not camera then
		return
	end
	if (camera.CFrame.Position - anchor.Position).Magnitude > MAX_DISTANCE then
		return
	end

	local old = anchor:FindFirstChild("AwarenessMark")
	if old then
		old:Destroy()
	end

	-- At the name plate's height (EnemyFeedback: 2.2 studs over the top of
	-- the model), drawn in pixels like the plate and lifted clear above it.
	local boundsCFrame, size = model:GetBoundingBox()
	local top = boundsCFrame.Position.Y + size.Y * 0.5
	local rise = top - anchor.Position.Y + 2.2

	local gui = Instance.new("BillboardGui")
	gui.Name = "AwarenessMark"
	gui.Size = UDim2.fromOffset(60, 60)
	gui.SizeOffset = Vector2.new(0, 0.8)
	gui.StudsOffsetWorldSpace = Vector3.new(0, rise, 0)
	gui.LightInfluence = 0
	gui.MaxDistance = MAX_DISTANCE
	gui.AlwaysOnTop = false
	gui.ResetOnSpawn = false
	gui.Adornee = anchor

	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.Text = mark.text
	label.TextScaled = true
	label.FontFace = Theme.Fonts.Heading
	label.TextColor3 = mark.color
	label.TextStrokeColor3 = Color3.new(0, 0, 0)
	label.TextStrokeTransparency = 0
	label.Parent = gui

	local scale = Instance.new("UIScale")
	scale.Scale = 0.15
	scale.Parent = label

	gui.Parent = anchor

	local grow = TweenService:Create(scale, POP_IN, { Scale = 1.2 })
	grow.Completed:Once(function()
		if gui.Parent then
			TweenService:Create(scale, SETTLE, { Scale = 1 }):Play()
		end
	end)
	grow:Play()

	task.delay(HOLD_SECONDS, function()
		if not gui.Parent then
			return
		end
		TweenService:Create(label, FADE, { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
		TweenService:Create(gui, FADE, { StudsOffsetWorldSpace = Vector3.new(0, rise + 0.8, 0) }):Play()
		task.delay(FADE.Time + 0.05, function()
			gui:Destroy()
		end)
	end)
end

local function watch(model: Instance)
	if not model:IsA("Model") or watched[model] then
		return
	end
	local last = model:GetAttribute("Awareness")
	watched[model] = model:GetAttributeChangedSignal("Awareness"):Connect(function()
		local state = model:GetAttribute("Awareness")
		local previous = last
		last = state
		if state == "alert" then
			pop(model, MARKS.alert)
		elseif state == "search" then
			pop(model, MARKS.search)
		elseif state == "engaged" and (previous == nil or previous == "calm" or previous == "search" or previous == "return") then
			pop(model, MARKS.angry)
		end
	end)
end

folder.ChildAdded:Connect(watch)
folder.ChildRemoved:Connect(function(model)
	local connection = watched[model]
	if connection then
		connection:Disconnect()
		watched[model] = nil
	end
end)
for _, model in ipairs(folder:GetChildren()) do
	watch(model)
end
