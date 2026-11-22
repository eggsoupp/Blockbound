--[[
	Star Sprite: bobs in the air, turning lazily, its stardust ring orbiting
	and the comet tail waving behind.

	  twinkle  pulls back and flicks a mote of starlight at `fire`
	  nova     spins up and bursts in a ring of starlight at `hit`
]]

local P = require(script.Parent.Player)
local add, clip = P.add, P.clip
local V = Vector3.new

local Sprite = { voxel = 0.2 }

Sprite.sockets = {
	core = { part = "Body", at = V(0, 16, -3), pivot = V(0, 16, 0) },
}

function Sprite.base(rig, ctx, out)
	local t = ctx.t
	local _, moving = P.gait(rig, ctx, 4, 8)
	add(out, "Root", { -12 * moving, math.sin(t * 0.5) * 20, math.sin(t * 1.2) * 10, 0, 0.3 + math.sin(t * 2) * 0.25, 0 })
	add(out, "Ring", { math.sin(t * 0.7) * 20, (t * 90) % 360, math.cos(t * 0.6) * 15 })
	add(out, "Tail", { math.sin(t * 2) * 10, math.sin(t * 1.4) * 15, 0 })
end

local REST = {}

Sprite.moves = {
	twinkle = clip({
		marks = { fire = 0.45 },
		keys = {
			{ 0, REST },
			{ 0.32, { Root = { 15, 0, 0, 0, 0.3, 0.4 } }, "io" },
			{ 0.45, { Root = { -15, 0, 0, 0, 0.1, -0.3 } }, "snap" },
			{ 0.8, REST, "io" },
		},
	}),

	nova = clip({
		marks = { hit = 0.8 },
		keys = {
			{ 0, REST },
			{ 0.7, { Root = { 0, 0, 0, 0, 0.6, 0 }, Ring = { 90, 0, 0 } }, "io" },
			{ 0.8, { Root = { 0, 0, 0, 0, 0.2, 0 }, Ring = { 0, 0, 0, 0, 0, 0 } }, "snap" },
			{ 1.2, REST, "io" },
		},
		extra = function(out, t)
			if t < 0.8 then
				add(out, "Root", { 0, 0, (t / 0.8) ^ 2 * 900 })
			end
		end,
	}),
}

return Sprite
