--[[
	Snowman (assets/voxel-enemies/source/designs/Snowman.pl, rebuilt
	2026-11-24). It skates (Creatures.Snowman glides and tilts the whole
	model), so the life is all in the balls and the bits: the bottom ball
	waddles side to side, the body and head follow a beat late on springs
	and lean into turns, the hat flops, the scarf tails stream back with
	speed, the twig arms wave and trail. Standing, it bobs and looks about,
	and now and then twiddles its twig fingers.

	Poses (set by Creatures.Snowman):
	  volley  winds up (0-0.55s, the trait's volleyWindup), then throws with
	          the right twig at 0.55, the left at 0.69, the right at 0.83
	  spin    leans back (0-0.45s), arms flung out while the trait whirls it
]]

local P = require(script.Parent.Player)
local G = require(script.Parent.Gait)
local add, clip = P.add, P.clip

local Snow = { voxel = 0.2 }

function Snow.setup(rig)
	rig.springs = rig.springs or {}
	G.rest(rig)
end

function Snow.base(rig, ctx, out)
	local t, dt = ctx.t, ctx.dt
	local s, moving = P.gait(rig, ctx, 6, 8)
	local idle = 1 - moving
	local turn = ctx.turn or 0
	rig.moving = moving
	-- The waddle: the bottom ball rocks side to side as it pushes along.
	local rock = math.sin(s) * 7 * moving + math.sin(t * 1.3) * 2 * idle
	local lean = G.spring(rig, "lean", math.clamp(turn * 6, -14, 14), 2.5, 0.6, dt)
	add(out, "Root", { -8 * moving, 0, rock + lean * 0.5, 0, math.abs(math.sin(s)) * 0.06 * moving + math.sin(t * 2) * 0.03 * idle, 0 })
	-- Body and head follow a beat late, so the stack wobbles.
	local body = G.spring(rig, "body", -rock * 0.7 + lean * 0.4, 3, 0.35, dt)
	local head = G.spring(rig, "head", -body * 0.8 + lean * 0.3, 3.4, 0.3, dt)
	local nod = G.spring(rig, "nod", 6 * moving, 2.5, 0.5, dt)
	add(out, "Body", { nod * 0.5, 0, body })
	-- The head watches you, or looks about when nobody is near.
	local yaw, pitch = G.look(rig, ctx, "Head", 60, 20)
	local glance = if ctx.look then 0 else G.wander(t * 0.3, 21) * 40
	add(out, "Head", { pitch + nod * 0.5 + math.sin(t * 1.7) * 2 * idle, yaw + glance, head })
	-- The hat flops on the bobbing, a little behind.
	local hat = G.spring(rig, "hat", (-head * 0.6) + math.sin(s * 2) * 4 * moving, 2.2, 0.25, dt)
	add(out, "Hat", { -4 * moving + G.spring(rig, "hatNod", nod, 2, 0.3, dt) * 0.6, 0, hat })
	-- The scarf tails stream back with speed and flutter.
	local stream = G.spring(rig, "scarf", 50 * moving, 2, 0.6, dt)
	add(out, "ScarfTail", { stream + math.sin(t * 13) * 6 * moving + math.sin(t * 1.4) * 3 * idle, 0, math.sin(t * 7) * 5 * moving })
	-- Twig arms: held out, waving slowly; trailing back as it skates.
	local wave = math.sin(t * 1.2)
	local trail = G.spring(rig, "trail", -30 * moving, 2, 0.6, dt)
	add(out, "RightUpperArm", { 0, trail - wave * 6, 6 + wave * 8 + rock * 0.4 })
	add(out, "LeftUpperArm", { 0, -trail + wave * 6, -6 + wave * 8 + rock * 0.4 })
	-- Twiddling its twig fingers now and then.
	local fidget = math.max(0, math.sin(t * 0.6)) ^ 6
	add(out, "RightForearm", { 0, math.sin(t * 9) * 14 * fidget * idle, 8 })
	add(out, "LeftForearm", { 0, -math.sin(t * 9 + 1) * 14 * fidget * idle, -8 })
end

local REST = {}

-- One overhand flick with the right twig arm (side 1) or the left (-1).
local function cocked(side)
	local k = if side > 0 then "Right" else "Left"
	return {
		[k .. "UpperArm"] = { 0, -45 * side, 70 * side },
		[k .. "Forearm"] = { 0, -30 * side, 40 * side },
		Body = { 6, -18 * side, 0 },
		Head = { -6, 12 * side, 0 },
	}
end
local function flung(side)
	local k = if side > 0 then "Right" else "Left"
	return {
		[k .. "UpperArm"] = { 0, 70 * side, 20 * side },
		[k .. "Forearm"] = { 0, 30 * side, 0 },
		Body = { -10, 20 * side, 0 },
		Head = { 8, -10 * side, 0 },
	}
end
local function merge(...)
	local t = {}
	for _, part in ipairs({ ... }) do
		for k, v in pairs(part) do t[k] = v end
	end
	return t
end

Snow.moves = {
	volley = clip({
		keys = {
			{ 0, REST },
			{ 0.45, merge(cocked(1), { Root = { 14, 0, 0 }, Hat = { 10, 0, 0 } }), "io" },
			{ 0.55, merge(flung(1), { Root = { -8, 0, 0 } }), "snap" },
			{ 0.62, merge(cocked(-1), { Root = { 6, 0, 0 } }), "io" },
			{ 0.69, merge(flung(-1), { Root = { -8, 0, 0 } }), "snap" },
			{ 0.76, merge(cocked(1), { Root = { 6, 0, 0 } }), "io" },
			{ 0.83, merge(flung(1), { Root = { -10, 0, 0 } }), "snap" },
			{ 1.2, REST, "io" },
		},
	}),
	spin = clip({
		keys = {
			{ 0, REST },
			{ 0.45, { Root = { 18, 0, 0 }, Body = { 8, 0, 0 }, Head = { -10, 0, 0 },
				RightUpperArm = { 0, -20, 30 }, LeftUpperArm = { 0, 20, -30 }, Hat = { 12, 0, 0 } }, "io" },
			{ 0.55, { Root = { -4, 0, 0 }, Body = { -4, 0, 0 }, Head = { 4, 0, 0 },
				RightUpperArm = { 0, 0, 12 }, LeftUpperArm = { 0, 0, -12 },
				RightForearm = { 0, 0, 4 }, LeftForearm = { 0, 0, -4 }, Hat = { -6, 0, 30 }, ScarfTail = { 80, 0, 0 } }, "snap" },
			{ 1.05, { Root = { -4, 0, 0 }, Body = { -4, 0, 0 }, Head = { 4, 0, 0 },
				RightUpperArm = { 0, 0, 12 }, LeftUpperArm = { 0, 0, -12 }, Hat = { -6, 0, 30 }, ScarfTail = { 80, 0, 0 } }, "lin" },
			{ 1.4, REST, "io" },
		},
		extra = function(out, t)
			if t > 0.5 and t < 1.05 then
				add(out, "Body", { 0, 0, math.sin(t * 30) * 4 })
			end
		end,
	}),
}

return Snow
