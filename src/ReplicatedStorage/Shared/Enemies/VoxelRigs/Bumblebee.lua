--[[
	Bumblebee: hovers on a blur of wings, drifting and bobbing, legs
	dangling and the furry abdomen pulsing.

	  sting  curls its abdomen under and dives in between `go` and `stop`
	         (only when hit first: it minds its own business)
]]

local P = require(script.Parent.Player)
local add, addBoth, clip = P.add, P.addBoth, P.clip
local V = Vector3.new

local Bee = { voxel = 0.2 }

Bee.sockets = {
	sting = { part = "Abdomen", at = V(0, 11, 12.5), pivot = V(0, 14, 2) },
	body = { part = "Body", at = V(0, 14, -1), pivot = V(0, 14, 0) },
}

function Bee.base(rig, ctx, out)
	local t = ctx.t
	local _, moving = P.gait(rig, ctx, 4, 8)
	local buzz = math.sin(t * 70) * 28
	add(out, "RightWing", { 0, 0, buzz })
	add(out, "LeftWing", { 0, 0, -buzz })
	add(out, "Root", { -15 * moving + math.sin(t * 1.3) * 4, math.sin(t * 0.8) * 10, math.sin(t * 1.1) * 5, 0, math.sin(t * 2.4) * 0.15, 0 })
	add(out, "Abdomen", { math.sin(t * 3) * 5 })
	for k = 0, 2 do
		addBoth(out, "Leg" .. k, { 10 + math.sin(t * 3 + k) * 6 })
	end
end

local REST = {}
local DIVE = { Root = { -35, 0, 0, 0, -0.4, 0 }, Abdomen = { 75 }, Head = { 15 } }

Bee.moves = {
	sting = clip({
		marks = { go = 0.4, stop = 0.85 },
		keys = {
			{ 0, REST },
			{ 0.3, { Root = { 15, 0, 0, 0, 0.5, 0.4 }, Abdomen = { 40 } }, "io" },
			{ 0.45, DIVE, "snap" },
			{ 0.85, DIVE, "lin" },
			{ 1.2, REST, "io" },
		},
	}),
}

return Bee
