--[[
	Bog Frog: hops in short squat bounds; sitting, its throat sac puffs and
	it glances about.

	  tongue  rears its head and lashes its tongue out at `hit`, reeling you in
	  hop     a crouched leap at you (the hop's own lunge carries it)
]]

local P = require(script.Parent.Player)
local add, addBoth, clip = P.add, P.addBoth, P.clip
local V = Vector3.new

local Frog = { voxel = 0.2 }

Frog.sockets = {
	mouth = { part = "Head", at = V(0, 5.6, -8), pivot = V(0, 6, -3) },
}

function Frog.base(rig, ctx, out)
	local t = ctx.t
	local s, moving = P.gait(rig, ctx, 3, 7)
	local hop = math.max(0, math.sin(s))
	add(out, "Root", { -15 * hop * moving, 0, 0, 0, hop * 0.8 * moving, 0 })
	addBoth(out, "Hindleg", { -50 * hop * moving })
	addBoth(out, "Foreleg", { 20 * hop * moving })
	local puff = math.abs(math.sin(t * 2))
	add(out, "Throat", { 0, 0, 0, 0, -puff * 0.08, -puff * 0.1 })
	add(out, "Head", { math.sin(t * 0.7) * 4, math.sin(t * 0.4) * 12, 0 })
end

local REST = {}
local AIRBORNE = { Root = { -20, 0, 0, 0, 0.4, 0 }, ["*Hindleg"] = { -70 }, ["*Foreleg"] = { 50 }, Head = { 10 } }

Frog.moves = {
	tongue = clip({
		marks = { hit = 0.35 },
		keys = {
			{ 0, REST },
			{ 0.25, { Root = { 8, 0, 0, 0, 0.1, 0.1 }, Head = { 25 }, Throat = { 0, 0, 0, 0, -0.15, -0.15 } }, "io" },
			{ 0.35, { Root = { -6, 0, 0, 0, 0, -0.2 }, Head = { -10 } }, "snap" },
			{ 0.7, REST, "io" },
		},
	}),

	hop = clip({
		keys = {
			{ 0, REST },
			{ 0.3, { Root = { -10, 0, 0, 0, -0.3, 0 }, ["*Hindleg"] = { 20 }, ["*Foreleg"] = { -10 } }, "io" },
			{ 0.5, AIRBORNE, "snap" },
			{ 1.2, AIRBORNE, "lin" },
		},
	}),
}

return Frog
