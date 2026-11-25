--[[
	Bumblebee: flies a couple of studs up (LIFT) on a blur of wings, drifting
	and bobbing in a lazy figure of eight, legs dangling and the furry
	abdomen pulsing.

	  sting  curls its abdomen under and dives in between `go` and `stop`
	         (only when hit first: it minds its own business)
]]

local P = require(script.Parent.Player)
local add, addBoth, clip = P.add, P.addBoth, P.clip
local V = Vector3.new

local Bee = { voxel = 0.2 }

-- How high the body flies over the ground it stands on (studs before scale).
-- The sting clip carries it too: a clip takes the Root joint over.
local LIFT = 2.6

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
	add(out, "Root", {
		-15 * moving + math.sin(t * 1.3) * 4, math.sin(t * 0.8) * 10, math.sin(t * 1.1) * 5 - math.cos(t * 0.6) * 6 * (1 - moving),
		math.sin(t * 0.6) * 0.35 * (1 - moving), LIFT + math.sin(t * 2.4) * 0.3 + math.sin(t * 1.2) * 0.25, 0,
	})
	add(out, "Abdomen", { math.sin(t * 3) * 5 })
	for k = 0, 2 do
		addBoth(out, "Leg" .. k, { 10 + math.sin(t * 3 + k) * 6 })
	end
end

local REST = { Root = { 0, 0, 0, 0, LIFT, 0 } }
local DIVE = { Root = { -35, 0, 0, 0, LIFT * 0.3, 0 }, Abdomen = { 75 }, Head = { 15 } }

Bee.moves = {
	sting = clip({
		marks = { go = 0.4, stop = 0.85 },
		keys = {
			{ 0, REST },
			{ 0.3, { Root = { 15, 0, 0, 0, LIFT + 0.6, 0.4 }, Abdomen = { 40 } }, "io" },
			{ 0.45, DIVE, "snap" },
			{ 0.85, DIVE, "lin" },
			{ 1.2, REST, "io" },
		},
	}),
}

return Bee
