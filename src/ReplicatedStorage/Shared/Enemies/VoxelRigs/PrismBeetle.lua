--[[
	Prism Beetle: scuttles on two tripods of legs, the body bobbing and the
	horned head sweeping about.

	  roll   tucks its legs and rolls, spinning, between `go` and `stop`
	  gore   dips the horn and tosses it up at `hit`
	  flash  lifts its crystal shell and flashes at `flash`
]]

local P = require(script.Parent.Player)
local Strides = require(script.Parent.Strides)
local add, clip = P.add, P.clip
local V = Vector3.new

local Beetle = { voxel = 0.2 }

Beetle.sockets = {
	horn = { part = "Head", at = V(0, 17, -17), pivot = V(0, 8, -7) },
	body = { part = "Body", at = V(0, 10, 0), pivot = V(0, 8, 0) },
}

local TUCK = {}
for k = 1, 3 do
	TUCK["*Leg" .. k] = { 0, 0, 55 }
end

function Beetle.base(rig, ctx, out)
	local t = ctx.t
	local s, moving = P.gait(rig, ctx, 3, 8)
	Strides.tripod(out, s, moving, { swing = 24, lift = 22 })
	add(out, "Root", { math.sin(s * 2) * 2 * moving, 0, math.sin(s * 2) * 3 * moving, 0, math.abs(math.sin(s * 2)) * 0.15 * moving + math.sin(t * 1.5) * 0.03, 0 })
	add(out, "Head", { math.sin(t * 0.9) * 5, math.sin(t * 0.5) * 16, 0 })
	add(out, "Shell", { math.max(0, math.sin(t * 0.37)) ^ 12 * 10 })
end

local REST = {}

local function rollPose(extra)
	local pose = { Root = { 0, 0, 0, 0, 0.6, 0 }, Head = { 20 } }
	for k, v in pairs(TUCK) do pose[k] = v end
	for k, v in pairs(extra or {}) do pose[k] = v end
	return pose
end

Beetle.moves = {
	roll = clip({
		marks = { go = 0.4, stop = 1.5 },
		keys = {
			{ 0, REST },
			{ 0.4, rollPose(), "io" },
			{ 1.5, rollPose(), "lin" },
			{ 1.8, REST, "io" },
		},
		extra = function(out, t)
			if t > 0.4 and t < 1.5 then
				add(out, "Root", { -(t - 0.4) * 900, 0, 0 })
			end
		end,
	}),

	gore = clip({
		marks = { hit = 0.35 },
		keys = {
			{ 0, REST },
			{ 0.22, { Root = { 8, 0, 0, 0, -0.1, 0.3 }, Head = { -22 } }, "out" },
			{ 0.35, { Root = { -12, 0, 0, 0, 0.2, -0.6 }, Head = { 32 } }, "snap" },
			{ 0.7, REST, "io" },
		},
	}),

	flash = clip({
		marks = { flash = 0.6 },
		keys = {
			{ 0, REST },
			{ 0.45, { Root = { -8, 0, 0 }, Shell = { 34 }, Head = { 14 } }, "io" },
			{ 0.6, { Root = { -10, 0, 0, 0, 0.2, 0 }, Shell = { 46 }, Head = { 20 } }, "snap" },
			{ 1.1, REST, "io" },
		},
	}),
}

return Beetle
