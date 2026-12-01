--[[
	Mosquito: an erratic hover on whining wings, long legs trailing, the
	blood-swollen belly hanging heavy.

	  drain  dips its needle into you at `stab`, drinking while it holds on
]]

local P = require(script.Parent.Player)
local add, addBoth, clip = P.add, P.addBoth, P.clip
local V = Vector3.new

local Mosquito = { voxel = 0.2 }

Mosquito.sockets = {
	needle = { part = "Head", at = V(0, 13, -11), pivot = V(0, 16, -3) },
	belly = { part = "Abdomen", at = V(0, 14, 7), pivot = V(0, 16, 1) },
}

function Mosquito.base(rig, ctx, out)
	local t = ctx.t
	local _, moving = P.gait(rig, ctx, 4, 8)
	local buzz = math.sin(t * 80) * 22
	add(out, "RightWing", { 0, 0, buzz })
	add(out, "LeftWing", { 0, 0, -buzz })
	add(out, "Root", { -10 * moving + math.sin(t * 2.3) * 4, math.sin(t * 1.1) * 14, math.sin(t * 1.7) * 6, math.sin(t * 2.9) * 0.15, math.sin(t * 3.1) * 0.2, 0 })
	add(out, "Abdomen", { 6 + math.sin(t * 1.5) * 4 })
	for k = 0, 2 do
		addBoth(out, "Leg" .. k, { math.sin(t * 2 + k) * 8, 0, math.sin(t * 1.4 + k) * 5 })
	end
end

local REST = {}
local DRINK = { Root = { -22, 0, 0, 0, -0.6, -0.5 }, Head = { -25 }, Abdomen = { 0 } }

Mosquito.moves = {
	drain = clip({
		marks = { stab = 0.4 },
		keys = {
			{ 0, REST },
			{ 0.3, { Root = { 10, 0, 0, 0, 0.3, 0.3 }, Head = { 10 } }, "io" },
			{ 0.4, DRINK, "snap" },
			{ 1.1, DRINK, "lin" },
			{ 1.4, REST, "io" },
		},
		extra = function(out, t)
			if t > 0.4 and t < 1.1 then
				add(out, "Abdomen", { math.sin(t * 18) * 8 })
			end
		end,
	}),
}

return Mosquito
