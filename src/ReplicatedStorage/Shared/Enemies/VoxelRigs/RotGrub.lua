--[[
	Rot Grub: inches along, the front and back segments heaving in turn;
	resting, its toothed front sways about blindly.

	  bite  rears its front and bites down at `hit`
	  spew  rears and retches bile between `start` and `stop`
]]

local P = require(script.Parent.Player)
local add, clip = P.add, P.clip
local V = Vector3.new

local Grub = { voxel = 0.2 }

Grub.sockets = {
	mouth = { part = "Front", at = V(0, 3, -9.4), pivot = V(0, 3, -2.5) },
}

function Grub.base(rig, ctx, out)
	local t = ctx.t
	local s, moving = P.gait(rig, ctx, 2, 4)
	add(out, "Front", { math.sin(s) * 10 * moving + math.sin(t * 1.5) * 3, math.sin(t * 0.8) * 12, 0 })
	add(out, "Back", { -math.sin(s) * 10 * moving, -math.sin(t * 0.8) * 8, 0 })
	add(out, "Root", { 0, 0, 0, 0, math.abs(math.sin(s)) * 0.1 * moving, 0 })
end

local REST = {}
local RETCH = { Front = { 18 }, Back = { -8 }, Root = { 0, 0, 0, 0, 0, 0.1 } }

Grub.moves = {
	bite = clip({
		marks = { hit = 0.4 },
		keys = {
			{ 0, REST },
			{ 0.28, { Front = { 40 }, Back = { -15 }, Root = { 0, 0, 0, 0, 0, 0.2 } }, "io" },
			{ 0.4, { Front = { -25 }, Back = { 5 }, Root = { 0, 0, 0, 0, 0, -0.3 } }, "snap" },
			{ 0.8, REST, "io" },
		},
	}),

	spew = clip({
		marks = { start = 0.5, stop = 1.5 },
		keys = {
			{ 0, REST },
			{ 0.4, { Front = { 30 }, Back = { -12 } }, "io" },
			{ 0.5, RETCH, "snap" },
			{ 1.5, RETCH, "lin" },
			{ 1.8, REST, "io" },
		},
		extra = function(out, t)
			if t > 0.5 and t < 1.5 then
				add(out, "Front", { math.sin(t * 30) * 3, math.sin(t * 4) * 12, 0 })
			end
		end,
	}),
}

return Grub
