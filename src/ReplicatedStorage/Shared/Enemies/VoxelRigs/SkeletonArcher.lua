--[[
	Skeleton Archer (designs/SkeletonArcher.pl, SkeletonKit): a stiff,
	rattling walk on planted feet, every bone a beat behind the last; the
	jaw chatters, the skull cocks to one side and snaps back; the bow hangs
	from the left hand.

	  shoot  bow raised level, the string drawn back to the cheek (0.35-
	         0.8s, trembling at full draw), loosed at `fire` (0.85s)
	  bash   the bow swung across in the left hand at `hit` (0.32s)

	SkeletonWarrior shares the body through SkeletonArcher.config.
]]

local P = require(script.Parent.Player)
local B = require(script.Parent.Biped)
local G = require(script.Parent.Gait)
local add, clip = P.add, P.clip
local V = Vector3.new

local H = 7.8

local Archer = {}

function Archer.config()
	local cfg = {
		voxel = 0.2, height = H,
		legs = { L = { "LeftThigh", "LeftShin" }, R = { "RightThigh", "RightShin" } },
		cycle = 2.8, duty = 0.6, lift = 0.32, full = 5, sway = 3, twist = 7, counter = 9, nod = 2,
		chest = "Torso", head = "Head", look = { 70, 25 },
		arms = { L = { "LeftUpperArm", "LeftForearm" }, R = { "RightUpperArm", "RightForearm" } },
		swing = 20, bend = 14, outward = 4,
	}
	function cfg.extra(rig, ctx, out)
		local t, dt = ctx.t, ctx.dt
		local moving = rig.moving or 0
		local idle = 1 - moving
		-- Rattle: a fast small shake through the bones while it moves.
		local rattle = math.sin(t * 31) * moving
		add(out, "Torso", { -3, 0, rattle * 1.5 })
		add(out, "Head", { 0, 0, rattle * 2 })
		-- The jaw chatters in bursts.
		local burst = math.max(0, math.sin(t * 0.7)) ^ 4
		add(out, "Jaw", { -4 - math.abs(math.sin(t * 24)) * 14 * burst })
		-- The skull cocks to one side now and then and snaps back.
		local beat = math.floor(t / 3.1 + (rig.seed or 0))
		local cock = ((beat * 4099) % 7 == 0) and 1 or 0
		add(out, "Head", { 0, 0, G.spring(rig, "cock", cock * 26 * idle, 5, 0.5, dt) })
	end
	return cfg
end

local spec = B.make(Archer.config())
Archer.setup, Archer.base, Archer.post, Archer.voxel = spec.setup, spec.base, spec.post, 0.2

Archer.sockets = {
	bow = { part = "Bow", at = V(-5.1, 16.6, -2.6), pivot = V(-5.1, 16.6, -0.8) },
	skull = { part = "Head", at = V(0, 35.4, -3), pivot = V(0, 31.8, 0.6) },
}

local REST = {}

-- Aiming: turned side-on, the left arm level toward the target with the
-- bow upright, the right hand at the string.
local function aim(draw)
	return {
		Root = { 0, -18, 0 }, Torso = { 0, -26, 0 }, Head = { 0, 40, 0 },
		LeftUpperArm = { 88, 44, 0 }, LeftForearm = { 0 }, Bow = { -88 },
		RightUpperArm = { 90, 50 - draw * 25, 0 }, RightForearm = { 95 + draw * 40 },
	}
end

Archer.moves = {
	shoot = clip({
		marks = { fire = 0.85 },
		keys = {
			{ 0, REST },
			{ 0.35, aim(0), "io" },
			{ 0.8, aim(1), "io" },
			{ 0.85, { Root = { 4, -18, 0, 0, 0, 0.03 * H }, Torso = { 4, -26, 0 }, Head = { -4, 40, 0 },
				LeftUpperArm = { 92, 44, 0 }, LeftForearm = { 0 }, Bow = { -88 },
				RightUpperArm = { 80, 10, 30 }, RightForearm = { 50 } }, "snap" },
			{ 1.05, aim(0.2), "out" },
			{ 1.4, REST, "io" },
		},
		extra = function(out, t)
			if t > 0.5 and t < 0.84 then
				-- Bone trembling at full draw.
				add(out, "RightForearm", { math.sin(t * 60) * 2 })
				add(out, "LeftUpperArm", { math.sin(t * 47) * 1.2 })
			end
		end,
	}),
	bash = clip({
		marks = { hit = 0.32 },
		keys = {
			{ 0, REST },
			{ 0.22, { Root = { 0, -14, 0 }, Torso = { 4, -30, 0 }, Head = { 0, 20, 0 },
				LeftUpperArm = { 95, -60, 0 }, LeftForearm = { 30 }, Bow = { -40 } }, "io" },
			{ 0.32, { Root = { -6, 16, 0, 0, -0.02 * H, -0.08 * H }, Torso = { -10, 30, 0 }, Head = { 6, -20, 0 },
				LeftUpperArm = { 90, 60, 0 }, LeftForearm = { 10 }, Bow = { -60 } }, "snap" },
			{ 0.45, { Root = { -5, 18, 0, 0, -0.02 * H, -0.07 * H }, Torso = { -10, 34, 0 },
				LeftUpperArm = { 85, 70, 0 }, LeftForearm = { 14 }, Bow = { -60 } }, "out" },
			{ 0.8, REST, "io" },
		},
	}),
}

return Archer
