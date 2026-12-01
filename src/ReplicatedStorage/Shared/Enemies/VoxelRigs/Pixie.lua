--[[
	Pixie: flits about on fluttering wings, darting and bobbing, the wand
	held out.

	  sparkle  points the wand and flicks a spark at `fire`
	  dust     twirls round at `hit`, scattering dazzling dust
]]

local P = require(script.Parent.Player)
local add, addBoth, clip = P.add, P.addBoth, P.clip
local V = Vector3.new

local Pixie = { voxel = 0.2 }

Pixie.sockets = {
	wand = { part = "Wand", at = V(2.4, 18.8, -1.7), pivot = V(2.4, 15, -0.6) },
	body = { part = "Body", at = V(0, 16, 0), pivot = V(0, 16, 0) },
}

function Pixie.base(rig, ctx, out)
	local t = ctx.t
	local _, moving = P.gait(rig, ctx, 4, 8)
	addBoth(out, "Wing", { 0, -math.abs(math.sin(t * 16)) * 55, 0 })
	add(out, "Root", { -14 * moving + math.sin(t * 1.2) * 6, math.sin(t * 0.7) * 20, math.sin(t * 1.5) * 8, 0, 0.3 + math.sin(t * 2.2) * 0.25, 0 })
	add(out, "Head", { math.sin(t * 0.9) * 6, math.sin(t * 0.6) * 18, 0 })
	add(out, "RightArm", { 30 + math.sin(t * 1.4) * 8 })
	add(out, "LeftArm", { 5, 0, -10 + math.sin(t * 1.1) * 6 })
end

local REST = {}

Pixie.moves = {
	sparkle = clip({
		marks = { fire = 0.5 },
		keys = {
			{ 0, REST },
			{ 0.35, { Root = { 6, 10, 0, 0, 0.2, 0.2 }, RightArm = { 140, 0, 10 } }, "io" },
			{ 0.5, { Root = { -8, -5, 0, 0, 0, -0.2 }, RightArm = { 85, 0, 0 } }, "snap" },
			{ 0.85, REST, "io" },
		},
	}),

	dust = clip({
		marks = { hit = 0.6 },
		keys = {
			{ 0, REST },
			{ 0.3, { Root = { 0, 0, 0, 0, 0.5, 0 }, ["*Arm"] = { 0, 0, 70 } }, "io" },
			{ 0.8, { Root = { 0, 0, 0, 0, 0.4, 0 }, ["*Arm"] = { 0, 0, 80 } }, "lin" },
			{ 1.1, REST, "io" },
		},
		extra = function(out, t)
			if t > 0.3 and t < 0.8 then
				add(out, "Root", { 0, ((t - 0.3) / 0.5) * 720, 0 })
			end
		end,
	}),
}

return Pixie
