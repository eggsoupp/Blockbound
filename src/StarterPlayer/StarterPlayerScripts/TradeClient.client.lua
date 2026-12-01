--[[
	TradeClient

	The trade window (Shared.UI.TradeWindow), shown whenever the server says a
	trade is on.

	There is no button and no request: trades start only at the trade booths
	in the spawn village, when two players sit on the two cushions of one
	booth (ServerScriptService.Trade.TradeStations). Getting up from a cushion
	before the trade starts cancels being ready; inside a trade, the window's
	own Cancel ends it.

	Nothing here decides anything. Every button sends a request over the
	"Trade" remote and the server (ServerScriptService.Trade) answers with the
	trade as it now stands; that answer is all that is ever drawn. What the
	server has to say in words arrives as an ordinary CommandFeedback line.

	SITTING DOWN IS LENIENT. A Seat only takes a body that touches it, and a
	player standing on a cushion (or stopped by the booth's posts beside it)
	often does not. So this sits the local player on a free cushion they are
	standing on or next to (SIT_RADIUS). It runs here, not on the server: a
	client-owned character keeps a sit it made itself, and the seat's
	Occupant still reaches the server, where TradeStations reads it. After
	getting up, neither cushion of that booth sits the player again until
	they have stepped away from the one they left (LEAVE_RADIUS), so jumping
	off works and does not drop them on the other cushion.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local UI = Shared:WaitForChild("UI")
local TradeWindow = require(UI:WaitForChild("TradeWindow"))
local Remotes = require(Shared:WaitForChild("Net"):WaitForChild("Remotes"))

local Remote = Remotes.wait("Trade")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

local screen = Instance.new("ScreenGui")
screen.Name = "Trade"
screen.ResetOnSpawn = false
screen.IgnoreGuiInset = true
screen.DisplayOrder = 21
screen.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
screen.Parent = playerGui

local tradeWindow = TradeWindow.create(screen, {
	setOffer = function(kind, name, count)
		Remote:FireServer("offer", kind, name, count)
	end,
	confirm = function(rev)
		Remote:FireServer("confirm", rev)
	end,
	unconfirm = function()
		Remote:FireServer("unconfirm")
	end,
	cancel = function()
		Remote:FireServer("cancel")
	end,
})

Remote.OnClientEvent:Connect(function(action, a)
	if action == "state" and type(a) == "table" then
		tradeWindow.show(a)
	elseif action == "closed" then
		tradeWindow.hide()
	end
end)

-- ---------------------------------------------------------------------------
-- Sitting down on a trade cushion (see the header)
-- ---------------------------------------------------------------------------

local POLL = 0.2
-- Studs from the cushion's centre, across the floor, that count as on it:
-- the booth's posts and table stop a player walking in from the side about
-- 3 studs out.
local SIT_RADIUS = 3.5
-- The root part's height over the Seat: about 3 studs when standing on it.
local SIT_ABOVE = 5
local SIT_BELOW = 1.5
-- After getting up: not again at that booth until this far from the cushion
-- left. Less than the 6 studs between a booth's two cushions.
local LEAVE_RADIUS = 5
-- Sat for less than this and gone again is not getting up.
local MIN_SAT = 0.6

local leftFrom = nil -- { booth = Model, seat = Seat } last got up from
local seatedOn, seatedAt = nil, 0

local function flatAndUp(seat, position)
	local delta = position - seat.Position
	return Vector3.new(delta.X, 0, delta.Z).Magnitude, delta.Y
end

local function watchCharacter(character)
	local humanoid = character:WaitForChild("Humanoid", 10)
	if not humanoid then
		return
	end
	leftFrom, seatedOn = nil, nil
	humanoid.Seated:Connect(function(active, part)
		if active then
			seatedOn, seatedAt = part, os.clock()
		else
			local booth = seatedOn and seatedOn.Parent
			if booth and booth.Parent and booth.Parent.Name == "TradingStations" and os.clock() - seatedAt >= MIN_SAT then
				leftFrom = { booth = booth, seat = seatedOn }
			end
			seatedOn = nil
		end
	end)
end

if player.Character then
	task.spawn(watchCharacter, player.Character)
end
player.CharacterAdded:Connect(watchCharacter)

task.spawn(function()
	while true do
		task.wait(POLL)
		local hub = workspace:FindFirstChild("StarfallHub")
		local stations = hub and hub:FindFirstChild("TradingStations")
		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if stations and humanoid and root and humanoid.Health > 0 and not humanoid.Sit and not humanoid.SeatPart then
			local position = root.Position
			if leftFrom and (not leftFrom.seat.Parent or flatAndUp(leftFrom.seat, position) > LEAVE_RADIUS) then
				leftFrom = nil
			end
			-- The nearest free cushion in reach, at a booth not just left.
			local best, bestFlat = nil, math.huge
			for _, booth in ipairs(stations:GetChildren()) do
				if not (leftFrom and leftFrom.booth == booth) then
					for _, name in ipairs({ "PositionA", "PositionB" }) do
						local seat = booth:FindFirstChild(name)
						if seat and seat:IsA("Seat") and not seat.Occupant and not seat.Disabled then
							local flat, up = flatAndUp(seat, position)
							if flat <= SIT_RADIUS and up <= SIT_ABOVE and up >= -SIT_BELOW and flat < bestFlat then
								best, bestFlat = seat, flat
							end
						end
					end
				end
			end
			if best then
				best:Sit(humanoid)
			end
		end
	end
end)
