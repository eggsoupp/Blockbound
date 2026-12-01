--[[
	Penguin: a side-to-side waddle, flippers held out a little, head turning
	about.

	  slide  flops onto its belly and toboggans into you between `go` and
	         `stop` (only when hit first: it is an animal)
]]

local P = require(script.Parent.Player)
local add, addBoth, clip = P.add, P.addBoth, P.clip
local V = Vector3.new

local Penguin = { voxel = 0.2 }

Penguin.sockets = {
	body = { part = "Body", at = V(0, 7, -2), pivot = V(0, 6, 0) },
}

function Penguin.base(rig, ctx, out)
	local t = ctx.t
	local s, moving = P.gait(rig, ctx, 1.6, 4)
	add(out, "Root", { 0, 0, math.sin(s) * 10 * moving, 0, math.abs(math.sin(s)) * 0.1 * moving, 0 })
	add(out, "RightFoot", { math.sin(s) * 25 * moving })
	add(out, "LeftFoot", { -math.sin(s) * 25 * moving })
	addBoth(out, "Flipper", { 0, 0, 10 + math.sin(t * 2) * 5 + 12 * moving })
	add(out, "Head", { math.sin(t * 0.6) * 5, math.sin(t * 0.4) * 20, 0 })
end

local REST = {}
local SLIDE = { Root = { -80, 0, 0, 0, -0.6, 0 }, Head = { 60 }, ["*Flipper"] = { 0, 0, 55 }, ["*Foot"] = { -60 } }

Penguin.moves = {
	slide = clip({
		marks = { go = 0.35, stop = 1.2 },
		keys = {
			{ 0, REST },
			{ 0.3, SLIDE, "out" },
			{ 1.2, SLIDE, "lin" },
			{ 1.55, REST, "io" },
		},
		extra = function(out, t)
			if t > 0.35 and t < 1.2 then
				addBoth(out, "Flipper", { 0, 0, math.sin(t * 20) * 8 })
			end
		end,
	}),
}

return Penguin
