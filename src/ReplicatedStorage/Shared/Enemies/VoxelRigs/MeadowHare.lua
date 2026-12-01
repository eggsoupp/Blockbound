--[[
	Meadow Hare: bounds along, hind legs kicking, ears back when it runs;
	sitting, it twitches its nose and turns its ears.

	  kick  rears up and boxes with its forepaws at `hit` (only when hit
	        first: it is an animal)
]]

local P = require(script.Parent.Player)
local add, addBoth, clip = P.add, P.addBoth, P.clip
local V = Vector3.new

local Hare = { voxel = 0.2 }

Hare.sockets = {
	nose = { part = "Head", at = V(0, 8.5, -8), pivot = V(0, 8, -3) },
}

function Hare.base(rig, ctx, out)
	local t = ctx.t
	local s, moving = P.gait(rig, ctx, 3, 8)
	local hop = math.max(0, math.sin(s))
	add(out, "Root", { 10 * hop * moving - 6 * moving, 0, 0, 0, hop * 0.6 * moving, 0 })
	addBoth(out, "Hindleg", { -45 * hop * moving })
	addBoth(out, "Foreleg", { 35 * hop * moving - 10 * moving })
	addBoth(out, "Ear", { -25 * moving + math.sin(t * 1.3) * 6, 0, math.sin(t * 0.9) * 5 })
	add(out, "Head", { math.sin(t * 9) * 1.5 * (1 - moving), math.sin(t * 0.5) * 20 * (1 - moving), 0 })
end

local REST = {}

Hare.moves = {
	kick = clip({
		marks = { hit = 0.35 },
		keys = {
			{ 0, REST },
			{ 0.2, { Root = { 30, 0, 0, 0, 0.6, 0.3 }, ["*Foreleg"] = { 60 }, ["*Ear"] = { -20 } }, "out" },
			{ 0.35, { Root = { 20, 0, 0, 0, 0.5, -0.4 }, RightForeleg = { 110 }, LeftForeleg = { 40 }, ["*Ear"] = { -30 } }, "snap" },
			{ 0.45, { Root = { 20, 0, 0, 0, 0.5, -0.4 }, RightForeleg = { 40 }, LeftForeleg = { 110 } }, "snap" },
			{ 0.8, REST, "io" },
		},
	}),
}

return Hare
