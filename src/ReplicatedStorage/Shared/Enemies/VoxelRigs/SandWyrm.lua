--[[
	Sand Wyrm: sways out of the ground, the body segments a beat apart, the
	three petals of its maw breathing open and shut.

	  burrow  dives back under (`dive`), tunnels toward you, and bursts up
	          beneath you at `erupt`
	  strike  rears back with the maw wide and lunges down at `hit`
	  spray   opens the maw and blasts sand from `start` to `stop`
]]

local P = require(script.Parent.Player)
local add, clip = P.add, P.clip
local V = Vector3.new

local Wyrm = { voxel = 0.2 }

Wyrm.sockets = {
	maw = { part = "Head", at = V(0, 33, -16), pivot = V(0, 32, -10) },
	base = { part = "Base", at = V(0, 2, 0), pivot = V(0, 4, 0) },
}

-- Each petal opens outward along its own direction round the maw.
local PETAL = {
	Petal1 = { 0, 1 },
	Petal2 = { -0.866, -0.5 },
	Petal3 = { 0.866, -0.5 },
}
local function open(out, amount)
	for name, d in pairs(PETAL) do
		add(out, name, { 0, 0, 0, d[1] * amount, d[2] * amount, -amount * 0.3 })
	end
end

function Wyrm.base(rig, ctx, out)
	local t = ctx.t
	local _, moving = P.gait(rig, ctx, 6, 8)
	add(out, "Seg1", { -6 * moving + math.sin(t * 0.9) * 5, math.sin(t * 0.6) * 10, math.sin(t * 0.8) * 6 })
	add(out, "Seg2", { math.sin(t * 0.9 - 0.8) * 8, math.sin(t * 0.6 - 0.8) * 14, 0 })
	add(out, "Head", { math.sin(t * 0.9 - 1.5) * 6, math.sin(t * 0.47) * 16, 0 })
	open(out, (0.5 + 0.5 * math.sin(t * 1.5)) * 0.18)
end

local REST = {}

Wyrm.moves = {
	burrow = clip({
		marks = { dive = 0.65, erupt = 2.3 },
		keys = {
			{ 0, REST },
			{ 0.3, { Seg1 = { -20 }, Seg2 = { -30 }, Head = { -30 } }, "io" },
			{ 0.8, { Root = { 0, 0, 0, 0, -9, 0 }, Seg1 = { -10 }, Seg2 = { -10 } }, "in" },
			{ 2.2, { Root = { 0, 0, 0, 0, -9, 0 } }, "lin" },
			{ 2.4, { Root = { 0, 0, 0, 0, 1.5, 0 }, Seg1 = { 10 }, Seg2 = { 20 }, Head = { 30 } }, "snap" },
			{ 2.8, REST, "io" },
		},
		extra = function(out, t)
			if t > 2.3 and t < 2.7 then
				open(out, 0.6)
			end
		end,
	}),

	strike = clip({
		marks = { hit = 0.45 },
		keys = {
			{ 0, REST },
			{ 0.3, { Seg1 = { 16 }, Seg2 = { 28 }, Head = { 20 } }, "out" },
			{ 0.45, { Seg1 = { -26 }, Seg2 = { -40 }, Head = { -24 } }, "snap" },
			{ 0.85, REST, "io" },
		},
		extra = function(out, t)
			if t > 0.15 and t < 0.6 then
				open(out, 0.55)
			end
		end,
	}),

	spray = clip({
		marks = { start = 0.5, stop = 1.6 },
		keys = {
			{ 0, REST },
			{ 0.45, { Seg1 = { -8 }, Seg2 = { -16 }, Head = { -10 } }, "io" },
			{ 1.6, { Seg1 = { -8 }, Seg2 = { -16 }, Head = { -10 } }, "lin" },
			{ 1.9, REST, "io" },
		},
		extra = function(out, t)
			if t > 0.4 and t < 1.7 then
				open(out, 0.5)
				add(out, "Seg2", { 0, math.sin((t - 0.5) * 4) * 18, 0 })
			end
		end,
	}),
}

return Wyrm
