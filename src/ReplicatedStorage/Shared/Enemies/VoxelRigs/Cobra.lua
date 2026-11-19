--[[
	Cobra (rig/rigs/Cobra.pl): coiled on the ground with the neck rising in
	an S to the hood. Moving, a wave runs back down the coil; still, the
	neck sways in a slow figure while the head stays fixed on its prey.
	Poses (Creatures.Cobra sets them as Pose and CobraPose):
	  idle     swaying, watching
	  slither  the coil rippling, the neck held lower
	  rear     drawn back and up, the tell (0.5s)
	  strike   the neck thrown forward, the head driving at you (0.14s),
	           held, then recoiling
]]
local P = require(script.Parent.Player)
local G = require(script.Parent.Gait)
local clip, add = P.clip, P.add

local Cobra = { voxel = 0.085 }

function Cobra.setup(rig)
	G.rest(rig)
end

function Cobra.base(rig, ctx, out)
	local moving = G.spring(rig, "moving", math.clamp(ctx.speed / 4, 0, 1), 3, 1, ctx.dt)
	rig.moving = moving
	G.chain(rig, ctx, out, { "Tail1", "Tail2", "Tail3" }, 10 + 14 * moving, 0, 0, 1.1)
	local t = ctx.t
	local sway = math.sin(t * 2.4)
	local yaw, pitch = G.look(rig, ctx, "Head", 50, 25)
	add(out, "Neck1", { -10 * moving + math.sin(t * 1.6) * 2, sway * 14, sway * 4 })
	add(out, "Neck2", { 4 * moving, -sway * 10 + yaw * 0.4, -sway * 3 })
	-- The head undoes the sway, so it stays on its target.
	add(out, "Head", { pitch + 4 * moving, -sway * 4 + yaw * 0.6, 0 })
end

Cobra.moves = {
	rear = clip({
		keys = {
			{ 0, {} },
			{ 0.5, { Neck1 = { 18, 0, 0 }, Neck2 = { 20, 0, 0 }, Head = { -26, 0, 0 } }, "io" },
		},
		extra = function(out, t)
			add(out, "Head", { math.sin(t * 25) * 2 })
		end,
	}),
	strike = clip({
		blendIn = 0.03,
		keys = {
			{ 0, { Neck1 = { 18 }, Neck2 = { 20 }, Head = { -26 } } },
			{ 0.12, { Neck1 = { -40 }, Neck2 = { -30 }, Head = { 45 } }, "snap" },
			{ 0.34, { Neck1 = { -38 }, Neck2 = { -28 }, Head = { 42 } }, "lin" },
		},
	}),
	slither = clip({ keys = { { 0, {} } } }),
	idle = clip({ keys = { { 0, {} } } }),
}
return Cobra
