--[[
	IconSheet (run in a Play CLIENT: an MCP Client execute or the command bar
	set to Client). Lays every item that has a model but no pixel sprite out
	as a grid of its slot views (Shared.UI.ItemPreview's pose and light) on a
	flat background, for capture.ps1 to photograph and pack.ps1 to cut.

	Needs one live slot view in the inventory to copy: a ViewportFrame made
	from this context draws nothing, a clone of one the game made does. So,
	in the Studio copy only, set ItemRenders.Atlas = "" before pressing Play,
	and have any weapon or tool in the bag.

		_G.iconPage(1)        -- 36 per page (12 x 3 cells of 96 px)
		_G.iconBgColor(true)  -- white background; false is black
		_G.iconNames          -- the order pack.ps1 must be given

	Layout numbers are pack.ps1's last line: change both together.
]]

local RS = game:GetService("ReplicatedStorage")
local ContentProvider = game:GetService("ContentProvider")
local Defs = require(RS.ItemDefinitions)
local ItemModels = require(RS.Shared.UI.ItemModels)
local ItemPreview = require(RS.Shared.UI.ItemPreview)

local names = {}
for name, def in Defs do
	if type(def) == "table" and type(def.sprite) ~= "string"
		and not (type(def.thumbnail) == "string" and def.thumbnail ~= "")
		and ItemModels.find(name)
	then
		table.insert(names, name)
	end
end
table.sort(names)
_G.iconNames = names

local CELL, COLS, ROWS, X0, Y0 = 96, 12, 3, 10, 70
local playerGui = game:GetService("Players").LocalPlayer.PlayerGui

local template
for _, d in playerGui:GetDescendants() do
	if d:IsA("ViewportFrame") and d.Name == "LiveIcon" then
		template = d:Clone()
		break
	end
end
assert(template, "no live slot view to copy: blank ItemRenders.Atlas and put a weapon in the bag")
for _, child in template:GetChildren() do
	child:Destroy()
end

local old = playerGui:FindFirstChild("IconSheet")
if old then
	old:Destroy()
end
local gui = Instance.new("ScreenGui")
gui.Name = "IconSheet"
gui.DisplayOrder = 100000
gui.IgnoreGuiInset = true
gui.ResetOnSpawn = false
local bg = Instance.new("Frame")
bg.Size = UDim2.fromScale(1, 1)
bg.BorderSizePixel = 0
bg.BackgroundColor3 = Color3.new(0, 0, 0)
bg.Parent = gui

-- pack.ps1 finds these two to map the grid onto the captured pixels.
local function marker(x, y)
	local m = Instance.new("Frame")
	m.Position = UDim2.fromOffset(x, y)
	m.Size = UDim2.fromOffset(4, 4)
	m.BorderSizePixel = 0
	m.BackgroundColor3 = Color3.fromRGB(255, 0, 255)
	m.ZIndex = 5
	m.Parent = bg
end
marker(X0 - 8, Y0 - 8)
marker(X0 + COLS * CELL + 4, Y0 + ROWS * CELL + 4)
gui.Parent = playerGui

local cells = {}

function _G.iconPage(page)
	for _, cell in cells do
		cell:Destroy()
	end
	table.clear(cells)
	local per = COLS * ROWS
	for i = 1, per do
		local name = names[(page - 1) * per + i]
		if not name then
			break
		end
		local r, c = (i - 1) // COLS, (i - 1) % COLS
		local icon = Instance.new("ImageLabel")
		icon.Name = name
		icon.Position = UDim2.fromOffset(X0 + c * CELL, Y0 + r * CELL)
		icon.Size = UDim2.fromOffset(CELL, CELL)
		icon.BorderSizePixel = 0
		icon.BackgroundTransparency = 1
		icon.Image = ""
		icon.ZIndex = 2
		icon.Parent = bg
		table.insert(cells, icon)
	end
	task.wait()
	for _, icon in cells do
		-- fillSlot poses and frames the model; its viewport is then swapped
		-- for a copy of the game's own, which does render.
		if ItemPreview.fillSlot(icon, icon.Name) then
			local made = icon:FindFirstChild("LiveIcon")
			local view = template:Clone()
			local camera
			for _, child in made:GetChildren() do
				child.Parent = view
				if child:IsA("Camera") then
					camera = child
				end
			end
			view.CurrentCamera = camera
			view.Ambient, view.LightColor, view.LightDirection = made.Ambient, made.LightColor, made.LightDirection
			view.Size = UDim2.fromScale(1, 1)
			view.ZIndex = made.ZIndex
			made:Destroy()
			view.Parent = icon
		end
	end
	-- Meshes and textures, then a resize so every view draws once with them.
	ContentProvider:PreloadAsync(cells)
	task.wait(1)
	for _, icon in cells do
		local view = icon:FindFirstChild("LiveIcon")
		if view then
			view.Size = UDim2.new(1, -1, 1, -1)
		end
	end
	task.wait(0.2)
	for _, icon in cells do
		local view = icon:FindFirstChild("LiveIcon")
		if view then
			view.Size = UDim2.fromScale(1, 1)
		end
	end
	task.wait(0.8)
	return #cells
end

function _G.iconBgColor(white)
	bg.BackgroundColor3 = if white then Color3.new(1, 1, 1) else Color3.new(0, 0, 0)
end

return #names .. " items, page 1: " .. _G.iconPage(1)
