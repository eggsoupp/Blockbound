--[[
	Scarecrow: a stiff-legged lurch, arms still out to the sides as if it
	were on its post, the pumpkin head lolling on its neck.

	  slash  hoists the sickle high and reaps across at `hit`
	  crows  throws its arms up and head back, crows bursting from its coat
	         at `c1` .. `c4`
	  flare  hunches, then bursts its straw out in a burning flare at `hit`
]]

local P = require(script.Parent.Player)
local add, clip = P.add, P.clip
local V = Vector3.new

local Crow = { voxel = 0.2 }

Crow.sockets = {
	head = { part = "Head", at = V(0, 38, -5), pivot = V(0, 34, 0) },
	sickle = { part = "Sickle", at = V(13.5, 30, -8), pivot = V(13.5, 24.5, -1.5) },
	chest = { part = "Torso", at = V(0, 28, -5), pivot = V(0, 22, 0) },
}

function Crow.base(rig, ctx, out)
	local t = ctx.t
	local s, moving = P.gait(rig, ctx, 5, 6)
	local step = math.sin(s)
	-- Stiff legs: the whole leg swings from the hip, no knee.
	add(out, "RightLeg", { step * 26 * moving })
	add(out, "LeftLeg", { -step * 26 * moving })
	add(out, "Root", { 0, step * 10 * moving, step * 8 * moving + math.sin(t * 0.9) * 2, 0, math.abs(step) * 0.4 * moving, 0 })
	add(out, "Torso", { 6 + math.sin(t * 1.1) * 2, -step * 8 * moving, 0 })
	add(out, "Head", { 8 + math.sin(t * 0.7) * 6, math.sin(t * 0.43) * 20, 18 + math.sin(t * 0.6) * 10 })
	add(out, "RightArm", { math.sin(t * 1.3) * 5, 0, -10 + math.sin(t * 0.9) * 6 })
	add(out, "LeftArm", { math.sin(t * 1.3 + 1) * 5, 0, 10 - math.sin(t * 0.9 + 1) * 6 })
end

local REST = {}

Crow.moves = {
	slash = clip({
		marks = { hit = 0.5 },
		keys = {
			{ 0, REST },
			{ 0.35, { Torso = { 0, 40, 0 }, RightArm = { 0, -30, 70 }, Sickle = { 0, 0, -40 }, Head = { 0, -20, 20 } }, "io" },
			{ 0.5, { Torso = { -14, -40, 0 }, RightArm = { 0, 70, -20 }, Sickle = { 0, 0, 20 }, Head = { 0, 20, 10 } }, "snap" },
			{ 0.7, { Torso = { -12, -46, 0 }, RightArm = { 0, 80, -30 }, Sickle = { 0, 0, 20 } }, "out" },
			{ 1.1, REST, "io" },
		},
	}),

	crows = clip({
		marks = { c1 = 0.6, c2 = 0.75, c3 = 0.9, c4 = 1.05 },
		keys = {
			{ 0, REST },
			{ 0.5, { Torso = { -16, 0, 0 }, Head = { -40, 0, 0 }, RightArm = { 0, 0, 50 }, LeftArm = { 0, 0, -50 } }, "io" },
			{ 1.1, { Torso = { -20, 0, 0 }, Head = { -46, 0, 0 }, RightArm = { 0, 0, 56 }, LeftArm = { 0, 0, -56 } }, "lin" },
			{ 1.5, REST, "io" },
		},
		extra = function(out, t)
			if t > 0.55 and t < 1.15 then
				local q = math.sin(t * 45) * 4
				add(out, "Torso", { q, 0, q })
			end
		end,
	}),

	flare = clip({
		marks = { hit = 0.8 },
		keys = {
			{ 0, REST },
			{ 0.6, { Torso = { 26, 0, 0 }, Head = { 20, 0, 0 }, RightArm = { 30, 0, -40 }, LeftArm = { 30, 0, 40 }, Root = { 0, 0, 0, 0, -0.4, 0 } }, "io" },
			{ 0.8, { Torso = { -18, 0, 0 }, Head = { -24, 0, 0 }, RightArm = { 0, 0, 60 }, LeftArm = { 0, 0, -60 }, Root = { 0, 0, 0, 0, 0.3, 0 } }, "snap" },
			{ 1.3, REST, "io" },
		},
	}),
}

return Crow
