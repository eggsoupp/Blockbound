--[[
	Moss Tortoise: a slow, heavy plod, the shell rocking with each step and
	the head nodding forward.

	  spin   pulls in its head and legs and spins in its shell, sliding
	         forward between `go` and `stop`
	  stomp  rears its front up and crashes down at `hit`
	  bite   stretches its neck out and bites at `hit`
]]

local P = require(script.Parent.Player)
local Strides = require(script.Parent.Strides)
local add, clip = P.add, P.clip
local V = Vector3.new

local Tortoise = { voxel = 0.2 }

Tortoise.sockets = {
	head = { part = "Head", at = V(0, 12, -25), pivot = V(0, 11, -13) },
	shell = { part = "Shell", at = V(0, 18, 0), pivot = V(0, 14, 0) },
}

function Tortoise.base(rig, ctx, out)
	local t = ctx.t
	local s, moving = P.gait(rig, ctx, 6, 4)
	Strides.trot(out, s, moving, { forePaw = false, hindPaw = false, swingFore = 18, swingHind = 16 })
	add(out, "Root", { 0, math.sin(s) * 3 * moving, math.sin(s) * 4 * moving, 0, math.abs(math.sin(s)) * 0.2 * moving + math.sin(t * 0.8) * 0.04, 0 })
	add(out, "Head", { math.sin(s * 2) * 4 * moving + math.sin(t * 0.6) * 3, math.sin(t * 0.35) * 22 * (1 - moving), 0, 0, 0, -math.sin(s * 2) * 0.2 * moving })
	add(out, "Tail", { 0, math.sin(t * 1.5) * 15, 0 })
end

local REST = {}

local TUCKED = {
	Head = { 0, 0, 0, 0, 0, 1.6 },
	["*Foreleg"] = { 0, 0, 0, 0, 1.2, 0 },
	["*Hindleg"] = { 0, 0, 0, 0, 1.2, 0 },
	Root = { 0, 0, 0, 0, -0.8, 0 },
}

Tortoise.moves = {
	spin = clip({
		marks = { go = 0.6, stop = 1.9 },
		keys = {
			{ 0, REST },
			{ 0.5, TUCKED, "io" },
			{ 1.9, TUCKED, "lin" },
			{ 2.3, REST, "io" },
		},
		extra = function(out, t)
			if t > 0.5 and t < 1.95 then
				local spin = math.clamp((t - 0.5) / 0.3, 0, 1) * math.clamp((1.95 - t) / 0.2, 0, 1)
				add(out, "Root", { 0, (t - 0.5) * 900 * spin, 0 })
			end
		end,
	}),

	stomp = clip({
		marks = { hit = 0.9 },
		keys = {
			{ 0, REST },
			{ 0.6, { Root = { 18, 0, 0, 0, 0.6, 0.6 }, Head = { 20 }, ["*Foreleg"] = { 40 }, ["*Hindleg"] = { -10 } }, "io" },
			{ 0.9, { Root = { -6, 0, 0, 0, -0.3, -0.3 }, Head = { -8 }, ["*Foreleg"] = { -10 } }, "in" },
			{ 1.4, REST, "io" },
		},
	}),

	bite = clip({
		marks = { hit = 0.45 },
		keys = {
			{ 0, REST },
			{ 0.3, { Head = { 14, 0, 0, 0, 0, 0.4 } }, "io" },
			{ 0.45, { Root = { -4, 0, 0, 0, 0, -0.4 }, Head = { -10, 0, 0, 0, -0.3, -1.6 } }, "snap" },
			{ 0.85, REST, "io" },
		},
	}),
}

return Tortoise
