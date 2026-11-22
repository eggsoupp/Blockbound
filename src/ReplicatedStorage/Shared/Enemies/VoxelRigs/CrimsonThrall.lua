--[[
	Crimson Thrall: shambles, hunched, head hanging; the tendrils swing like
	ropes behind the arms that carry them (Tendril lags the shoulder, Whip
	lags the Tendril), so every blow cracks at the end.

	  lash    winds the right tendril back over the shoulder and cracks it
	          across at `hit`, the whip following through
	  hook    flings both tendrils out at `hook`, then hauls back at `yank`
	          and bites what it hooked at `bite`
	  frenzy  three alternating cracks at `a`, `b`, `c`
]]

local P = require(script.Parent.Player)
local add, both, clip = P.add, P.addBoth, P.clip
local V = Vector3.new

local Thrall = { voxel = 0.2 }

Thrall.sockets = {
	rightHook = { part = "RightWhip", at = V(8.5, 3, -8), pivot = V(9, 14, -7) },
	leftHook = { part = "LeftWhip", at = V(-8.5, 3, -8), pivot = V(-9, 14, -7) },
	rightHand = { part = "RightTendril", at = V(9, 16, -7), pivot = V(8, 24, -5) },
	maw = { part = "Head", at = V(0, 33, -12), pivot = V(0, 35, -6) },
}

function Thrall.base(rig, ctx, out)
	local t = ctx.t
	local s, moving = P.gait(rig, ctx, 6, 7)
	local lift = math.sin(s)
	add(out, "RightThigh", { lift * 26 * moving })
	add(out, "LeftThigh", { -lift * 26 * moving })
	add(out, "RightShin", { -math.max(0, math.cos(s)) * 40 * moving })
	add(out, "LeftShin", { -math.max(0, -math.cos(s)) * 40 * moving })

	-- A lurching, uneven gait: it drags one foot.
	add(out, "Root", { 0, math.sin(s) * 6 * moving, math.sin(s) * 5 * moving, 0, math.abs(math.sin(s)) * 0.25 * moving, 0 })
	add(out, "Torso", { -8 - 6 * moving + math.sin(t * 1.4) * 2, math.sin(t * 0.6) * 6, math.sin(t * 0.9) * 3 })
	add(out, "Head", { -6 + math.sin(t * 1.4 + 0.5) * 4, math.sin(t * 0.43) * 22, math.sin(t * 0.7) * 10 })

	-- Ropes: each segment trails the one above it.
	local function rope(side, phase)
		local swing = math.sin(s + phase) * 22 * moving + math.sin(t * 1.7 + phase) * 5
		local lag = math.sin(s + phase - 0.8) * 26 * moving + math.sin(t * 1.7 + phase - 0.9) * 8
		local lag2 = math.sin(s + phase - 1.5) * 30 * moving + math.sin(t * 1.7 + phase - 1.7) * 10
		add(out, side .. "UpperArm", { swing, 0, 0 })
		add(out, side .. "Tendril", { lag - swing * 0.5 })
		add(out, side .. "Whip", { lag2 - lag * 0.5 })
	end
	rope("Right", 0)
	rope("Left", math.pi)
end

local REST = {}

Thrall.moves = {
	lash = clip({
		marks = { hit = 0.55 },
		keys = {
			{ 0, REST },
			{ 0.4, {
				Torso = { -4, 30, 0 },
				Head = { 0, -20, 0 },
				RightUpperArm = { 120, 0, 30 },
				RightTendril = { 60 },
				RightWhip = { 40 },
				LeftUpperArm = { -10, 0, -10 },
			}, "io" },
			{ 0.55, {
				Torso = { -14, -28, 0 },
				Head = { -6, 10, 0 },
				RightUpperArm = { 70, 0, -20 },
				RightTendril = { 10 },
				RightWhip = { 50 },
				LeftUpperArm = { 10, 0, -10 },
			}, "snap" },
			{ 0.7, {
				Torso = { -16, -34, 0 },
				RightUpperArm = { 40, 0, -30 },
				RightTendril = { 30 },
				RightWhip = { 10 },
			}, "out" },
			{ 1.1, REST, "io" },
		},
	}),

	hook = clip({
		marks = { hook = 0.55, yank = 0.95, bite = 1.15 },
		keys = {
			{ 0, REST },
			{ 0.35, {
				Root = { 0, 0, 0, 0, -0.2, 0.4 },
				Torso = { 10, 0, 0 },
				["*UpperArm"] = { 140, 0, 20 },
				["*Tendril"] = { 50 },
				["*Whip"] = { 40 },
			}, "io" },
			{ 0.55, {
				Root = { 0, 0, 0, 0, 0, -0.3 },
				Torso = { -18, 0, 0 },
				["*UpperArm"] = { 95, 0, 8 },
				["*Tendril"] = { -6 },
				["*Whip"] = { -10 },
			}, "snap" },
			{ 0.95, {
				Torso = { -20, 0, 0 },
				["*UpperArm"] = { 90, 0, 6 },
				["*Tendril"] = { -4 },
				["*Whip"] = { -8 },
			}, "lin" },
			{ 1.05, {
				Root = { 0, 0, 0, 0, 0, 0.5 },
				Torso = { 10, 0, 0 },
				["*UpperArm"] = { 20, 0, 20 },
				["*Tendril"] = { 70 },
				["*Whip"] = { 60 },
			}, "snap" },
			{ 1.15, {
				Root = { 0, 0, 0, 0, 0, -0.6 },
				Torso = { -30, 0, 0 },
				Head = { -20, 0, 0 },
				["*UpperArm"] = { 30, 0, 30 },
				["*Tendril"] = { 40 },
			}, "snap" },
			{ 1.6, REST, "io" },
		},
	}),

	frenzy = clip({
		marks = { a = 0.3, b = 0.55, c = 0.8 },
		keys = {
			{ 0, REST },
			{ 0.18, { Torso = { -6, 26, 0 }, RightUpperArm = { 130, 0, 30 }, RightTendril = { 60 }, RightWhip = { 30 } }, "out" },
			{ 0.3, { Torso = { -14, -22, 0 }, RightUpperArm = { 60, 0, -20 }, RightTendril = { 20 }, RightWhip = { 60 }, LeftUpperArm = { 120, 0, -30 }, LeftTendril = { 50 } }, "snap" },
			{ 0.55, { Torso = { -14, 24, 0 }, LeftUpperArm = { 60, 0, 20 }, LeftTendril = { 20 }, LeftWhip = { 60 }, RightUpperArm = { 120, 0, 30 }, RightTendril = { 50 } }, "snap" },
			{ 0.8, { Torso = { -20, -10, 0 }, RightUpperArm = { 70, 0, -10 }, RightTendril = { 10 }, RightWhip = { 50 }, LeftUpperArm = { 40, 0, 10 }, LeftWhip = { 40 } }, "snap" },
			{ 1.2, REST, "io" },
		},
	}),
}

return Thrall
