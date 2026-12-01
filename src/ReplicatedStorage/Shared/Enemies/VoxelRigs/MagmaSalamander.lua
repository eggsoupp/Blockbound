--[[
	Magma Salamander: a sprawled lizard walk. Diagonal legs swing fore and
	aft and lift, while a wave runs the body, the tail and the molten tip
	side to side.

	  breath    rears its head, jaw wide, pours fire between `start` and `stop`
	  tailwhip  coils one way, then whips the tail round at `hit`
	  spit      throws its head back and spits a glob of magma at `spit`
]]

local P = require(script.Parent.Player)
local add, clip = P.add, P.clip
local V = Vector3.new

local Sal = { voxel = 0.2 }

Sal.sockets = {
	mouth = { part = "Head", at = V(0, 9, -27), pivot = V(0, 9, -15) },
	tail = { part = "TailTip", at = V(0, 6, 36), pivot = V(0, 7, 25) },
}

function Sal.base(rig, ctx, out)
	local t = ctx.t
	local s, moving = P.gait(rig, ctx, 6, 7)
	local function leg(side, kind, phase)
		local sign = if side == "Right" then 1 else -1
		add(out, side .. kind .. "leg", { 0, math.sin(phase) * 30 * moving * sign, math.max(0, math.cos(phase)) * 22 * moving * sign })
		add(out, side .. kind .. "foot", { 0, 0, -math.max(0, math.cos(phase)) * 18 * moving * sign })
	end
	leg("Right", "Fore", s)
	leg("Left", "Hind", s)
	leg("Left", "Fore", s + math.pi)
	leg("Right", "Hind", s + math.pi)
	local wave = s + t * 0.8 * (1 - moving)
	add(out, "Root", { 0, math.sin(wave) * 10 * (0.3 + moving), 0, 0, math.sin(t * 1.4) * 0.04, 0 })
	add(out, "Head", { math.sin(t * 1.1) * 4, -math.sin(wave) * 12 * (0.3 + moving) + math.sin(t * 0.4) * 14 * (1 - moving), 0 })
	add(out, "Jaw", { -(0.5 + 0.5 * math.sin(t * 1.7)) * 5 })
	add(out, "Tail", { 0, math.sin(wave - 1.2) * 18 * (0.4 + moving), 0 })
	add(out, "TailTip", { math.sin(t * 2) * 4, math.sin(wave - 2.2) * 26 * (0.4 + moving), 0 })
end

local REST = {}

Sal.moves = {
	breath = clip({
		marks = { start = 0.5, stop = 1.7 },
		keys = {
			{ 0, REST },
			{ 0.4, { Root = { 10, 0, 0, 0, 0.2, 0.3 }, Head = { 26 }, Jaw = { -20 }, ["*Foreleg"] = { -10 } }, "io" },
			{ 0.5, { Root = { -4, 0, 0, 0, 0, -0.3 }, Head = { -6 }, Jaw = { -40 } }, "snap" },
			{ 1.7, { Root = { -4, 0, 0, 0, 0, -0.3 }, Head = { -4 }, Jaw = { -42 } }, "lin" },
			{ 2.1, REST, "io" },
		},
		extra = function(out, t)
			if t > 0.5 and t < 1.7 then
				add(out, "Head", { 0, math.sin((t - 0.5) * 3) * 18, 0 })
			end
		end,
	}),

	tailwhip = clip({
		marks = { hit = 0.45 },
		keys = {
			{ 0, REST },
			{ 0.3, { Root = { 0, -30, 0 }, Head = { 0, 20, 0 }, Tail = { 0, -40, 0 }, TailTip = { 0, -40, 0 } }, "io" },
			{ 0.45, { Root = { 0, 45, 0 }, Head = { 0, -20, 0 }, Tail = { 0, 70, 0 }, TailTip = { 0, 30, 0 } }, "snap" },
			{ 0.6, { Root = { 0, 55, 0 }, Tail = { 0, 60, 0 }, TailTip = { 0, 80, 0 } }, "out" },
			{ 1.0, REST, "io" },
		},
	}),

	spit = clip({
		marks = { spit = 0.5 },
		keys = {
			{ 0, REST },
			{ 0.38, { Root = { 12, 0, 0, 0, 0.2, 0.3 }, Head = { 32 }, Jaw = { -10 } }, "io" },
			{ 0.5, { Root = { -6, 0, 0, 0, 0, -0.3 }, Head = { -10 }, Jaw = { -36 } }, "snap" },
			{ 0.9, REST, "io" },
		},
	}),
}

return Sal
