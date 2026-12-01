--[[
	Skeleton Warrior (designs/SkeletonWarrior.pl, SkeletonKit): the skeleton
	walk (SkeletonArcher.config) with the shield carried up in front and the
	sword held ready, point forward.

	  slash  sword raised high over the right shoulder (0-0.3s), cut down
	         across at `hit` (0.4s)
	  bash   shield shoved forward with a step at `hit` (0.3s)
]]

local P = require(script.Parent.Player)
local B = require(script.Parent.Biped)
local Archer = require(script.Parent.SkeletonArcher)
local add, clip = P.add, P.clip
local V = Vector3.new

local H = 7.8
local cfg = Archer.config()
local inner = cfg.extra
function cfg.extra(rig, ctx, out)
	inner(rig, ctx, out)
	local w = rig.w or 0
	local moving = rig.moving or 0
	-- Shield up before it, sword ready.
	add(out, "LeftUpperArm", { 45, 20, -6 })
	add(out, "LeftForearm", { 70 })
	add(out, "Shield", { 0, -30, 0 })
	add(out, "RightUpperArm", { 25 + math.sin(w) * 5 * moving, 0, 6 })
	add(out, "RightForearm", { 45 })
end

local Warrior = B.make(cfg)
Warrior.voxel = 0.2

Warrior.sockets = {
	blade = { part = "Sword", at = V(5.1, 16.6, -10), pivot = V(5.1, 16.6, -0.8) },
	shield = { part = "Shield", at = V(-6.8, 19.6, -0.4), pivot = V(-5, 19.6, -0.4) },
}

local REST = {}

Warrior.moves = {
	slash = clip({
		marks = { hit = 0.4 },
		keys = {
			{ 0, REST },
			{ 0.3, { Root = { 6, -16, 0, 0, 0.02 * H, 0.04 * H }, Torso = { 8, -28, 0 }, Head = { -4, 20, 0 },
				RightUpperArm = { 160, 0, 40 }, RightForearm = { 70 }, Sword = { -30 } }, "io" },
			{ 0.4, { Root = { -10, 14, 0, 0, -0.04 * H, -0.12 * H }, Torso = { -18, 26, 0 }, Head = { 10, -16, 0 },
				RightUpperArm = { 50, 40, -10 }, RightForearm = { 10 }, Sword = { 10 } }, "snap" },
			{ 0.55, { Root = { -8, 16, 0, 0, -0.04 * H, -0.1 * H }, Torso = { -16, 30, 0 }, Head = { 8, -16, 0 },
				RightUpperArm = { 40, 55, -10 }, RightForearm = { 16 }, Sword = { 10 } }, "out" },
			{ 0.9, REST, "io" },
		},
	}),
	bash = clip({
		marks = { hit = 0.3 },
		keys = {
			{ 0, REST },
			{ 0.2, { Root = { 4, 14, 0, 0, 0, 0.05 * H }, Torso = { 4, 22, 0 }, LeftUpperArm = { 40, 10, -10 }, LeftForearm = { 100 }, Shield = { 0, -20, 0 } }, "io" },
			{ 0.3, { Root = { -10, -10, 0, 0, -0.03 * H, -0.16 * H }, Torso = { -12, -18, 0 }, LeftUpperArm = { 85, 10, -6 }, LeftForearm = { 20 }, Shield = { 0, -60, 0 } }, "snap" },
			{ 0.45, { Root = { -8, -8, 0, 0, -0.03 * H, -0.14 * H }, Torso = { -10, -16, 0 }, LeftUpperArm = { 80, 10, -6 }, LeftForearm = { 24 }, Shield = { 0, -60, 0 } }, "out" },
			{ 0.8, REST, "io" },
		},
	}),
}

return Warrior
