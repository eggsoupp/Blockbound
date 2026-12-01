--[[
	Gorehound: trots in diagonal pairs and stretches out as it speeds up,
	head low and jaw panting, tail high. Standing, it sniffs and looks about.

	  bite    rears its head back with the jaw wide, then snaps forward at `hit`
	  pounce  sinks onto its haunches, then flies out stretched, forelegs
	          reaching (held through the leap the server's lunge carries)
	  howl    sits back, throws its head up and howls at `howl`
]]

local P = require(script.Parent.Player)
local add, clip = P.add, P.clip
local V = Vector3.new

local Hound = { voxel = 0.2 }

Hound.sockets = {
	mouth = { part = "Head", at = V(0, 25, -32), pivot = V(0, 26, -15) },
	chest = { part = "Body", at = V(0, 22, -16), pivot = V(0, 22, 0) },
}

function Hound.base(rig, ctx, out)
	local t = ctx.t
	local s, moving = P.gait(rig, ctx, 7, 12)
	local function leg(prefix, part, phase, swing, fold)
		add(out, prefix .. part .. "leg", { math.sin(phase) * swing * moving })
		add(out, prefix .. part .. "paw", { -math.max(0, math.cos(phase)) * fold * moving })
	end
	leg("Right", "Fore", s, 36, 55)
	leg("Left", "Hind", s, 30, 35)
	leg("Left", "Fore", s + math.pi, 36, 55)
	leg("Right", "Hind", s + math.pi, 30, 35)

	local bob = math.abs(math.sin(s)) * moving
	add(out, "Root", { math.sin(s * 2) * 3 * moving, 0, math.sin(s) * 2 * moving, 0, bob * 0.5 + math.sin(t * 1.3) * 0.05, 0 })
	-- Head low when running; standing, it sniffs the ground and looks about.
	local sniff = (1 - moving) * math.max(0, math.sin(t * 0.45)) ^ 6
	add(out, "Head", { -10 * moving - sniff * 22 + math.sin(t * 1.3) * 3, math.sin(t * 0.37) * 18 * (1 - moving), 0 })
	add(out, "Jaw", { -(0.5 + 0.5 * math.sin(t * 9)) * (4 + 4 * moving) })
	add(out, "Tail", { -14 - 10 * moving + math.sin(t * 2) * 4, math.sin(t * 5 + s) * 18, 0 })
end

local REST = {}

Hound.moves = {
	bite = clip({
		marks = { hit = 0.32 },
		keys = {
			{ 0, REST },
			{ 0.2, {
				Root = { 6, 0, 0, 0, -0.25, 0.4 },
				Head = { 22, 0, 0 },
				Jaw = { -32 },
				["*Foreleg"] = { -12 },
				["*Forepaw"] = { 10 },
				Tail = { -24 },
			}, "out" },
			{ 0.32, {
				Root = { -9, 0, 0, 0, -0.1, -1.4 },
				Head = { -20, 0, 0 },
				Jaw = { 2 },
				["*Foreleg"] = { 26 },
				["*Forepaw"] = { -10 },
				["*Hindleg"] = { -24 },
				Tail = { -8 },
			}, "snap" },
			{ 0.44, {
				Root = { -6, 0, 0, 0, 0, -1.1 },
				Head = { -14, 8, 0 },
				Jaw = { 0 },
				["*Foreleg"] = { 18 },
			}, "out" },
			{ 0.75, REST, "io" },
		},
		-- Shakes its head on the bite.
		extra = function(out, t)
			if t > 0.32 and t < 0.6 then
				add(out, "Head", { 0, math.sin((t - 0.32) * 55) * 12, math.sin((t - 0.32) * 55) * 8 })
			end
		end,
	}),

	pounce = clip({
		keys = {
			{ 0, REST },
			{ 0.3, {
				Root = { 10, 0, 0, 0, -0.7, 0.6 },
				Head = { -6, 0, 0 },
				Jaw = { -10 },
				["*Foreleg"] = { -10 },
				["*Forepaw"] = { 30 },
				["*Hindleg"] = { 28 },
				["*Hindpaw"] = { -30 },
				Tail = { 10 },
			}, "out" },
			{ 0.48, {
				Root = { -10, 0, 0, 0, 0.4, 0 },
				Head = { 10, 0, 0 },
				Jaw = { -38 },
				["*Foreleg"] = { 64 },
				["*Forepaw"] = { 20 },
				["*Hindleg"] = { -50 },
				["*Hindpaw"] = { -20 },
				Tail = { -20 },
			}, "snap" },
			{ 1.2, {
				Root = { -6, 0, 0, 0, 0.3, 0 },
				Head = { 4, 0, 0 },
				Jaw = { -34 },
				["*Foreleg"] = { 56 },
				["*Forepaw"] = { 10 },
				["*Hindleg"] = { -44 },
				Tail = { -16 },
			}, "lin" },
		},
	}),

	howl = clip({
		marks = { howl = 0.55 },
		keys = {
			{ 0, REST },
			{ 0.4, {
				Root = { 16, 0, 0, 0, -0.5, 0.6 },
				Head = { 40, 0, 0 },
				Jaw = { -8 },
				["*Hindleg"] = { 40 },
				["*Hindpaw"] = { -55 },
				["*Foreleg"] = { -16 },
				Tail = { 20 },
			}, "io" },
			{ 0.55, {
				Root = { 20, 0, 0, 0, -0.5, 0.6 },
				Head = { 58, 0, 0 },
				Jaw = { -34 },
				["*Hindleg"] = { 42 },
				["*Hindpaw"] = { -58 },
				["*Foreleg"] = { -18 },
				Tail = { 24 },
			}, "out" },
			{ 1.35, {
				Root = { 20, 0, 0, 0, -0.5, 0.6 },
				Head = { 62, 0, 0 },
				Jaw = { -30 },
				["*Hindleg"] = { 42 },
				["*Hindpaw"] = { -58 },
				["*Foreleg"] = { -18 },
				Tail = { 24 },
			}, "lin" },
			{ 1.75, REST, "io" },
		},
		-- The howl wavers.
		extra = function(out, t)
			if t > 0.55 and t < 1.35 then
				add(out, "Head", { math.sin(t * 16) * 3, math.sin(t * 5) * 6, 0 })
				add(out, "Jaw", { math.sin(t * 22) * 4 })
			end
		end,
	}),
}

return Hound
