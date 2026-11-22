--[[
	Heartbeast: a heavy, rolling walk with the fists swinging near the
	ground, and the heart beating in its chest the whole time (Heart thumps
	forward twice a second, harder when it fights).

	  slam   rears up with both fists overhead and brings them down at `hit`
	  swipe  winds the right fist out wide and backhands across at `hit`
	  pulse  throws its arms wide and its chest out; the heart swells and
	         bursts out a shockwave at `pulse`
]]

local P = require(script.Parent.Player)
local add, clip = P.add, P.clip
local V = Vector3.new

local Beast = { voxel = 0.2 }

Beast.sockets = {
	heart = { part = "Heart", at = V(0, 45, -11), pivot = V(0, 45, -8) },
	rightFist = { part = "RightForearm", at = V(17, 15, -6), pivot = V(17, 38, -4) },
	leftFist = { part = "LeftForearm", at = V(-17, 15, -6), pivot = V(-17, 38, -4) },
	head = { part = "Head", at = V(0, 57, -16), pivot = V(0, 55, -10) },
}

local function beat(t, rate)
	local a = (t * rate) % 1
	-- lub-dub: two thumps, then rest.
	return math.max(0, math.sin(a * math.pi * 6)) ^ 3 * (if a < 0.34 then 1 else 0)
end

function Beast.base(rig, ctx, out)
	local t = ctx.t
	local s, moving = P.gait(rig, ctx, 9, 7)
	local step = math.sin(s)
	add(out, "RightThigh", { step * 22 * moving })
	add(out, "LeftThigh", { -step * 22 * moving })
	add(out, "RightShin", { -math.max(0, math.cos(s)) * 30 * moving })
	add(out, "LeftShin", { -math.max(0, -math.cos(s)) * 30 * moving })
	add(out, "RightUpperArm", { -step * 18 * moving + math.sin(t * 1.1) * 2, 0, 4 })
	add(out, "LeftUpperArm", { step * 18 * moving + math.sin(t * 1.1 + 1) * 2, 0, -4 })
	add(out, "RightForearm", { 10 + math.max(0, -step) * 14 * moving })
	add(out, "LeftForearm", { 10 + math.max(0, step) * 14 * moving })

	-- Rolls side to side as the weight goes over each leg.
	add(out, "Root", { -6 * moving, step * 6 * moving, step * 4 * moving + math.sin(t * 0.8) * 1, 0, math.abs(step) * 0.35 * moving + math.sin(t * 1.6) * 0.06, 0 })
	add(out, "Head", { math.sin(t * 0.9) * 3, math.sin(t * 0.4) * 14, 0 })
	add(out, "Heart", { 0, 0, 0, 0, 0, -beat(t, 1.1) * 0.35 })
end

local REST = {}

Beast.moves = {
	slam = clip({
		marks = { hit = 1.0 },
		keys = {
			{ 0, REST },
			{ 0.7, {
				Root = { 14, 0, 0, 0, 0.6, 0.6 },
				Head = { 16, 0, 0 },
				["*UpperArm"] = { 165, 0, -12 },
				["*Forearm"] = { 35 },
				["*Thigh"] = { -8 },
			}, "io" },
			{ 1.0, {
				Root = { -22, 0, 0, 0, -0.9, -1.2 },
				Head = { -12, 0, 0 },
				["*UpperArm"] = { 48, 0, -10 },
				["*Forearm"] = { -12 },
				["*Thigh"] = { 30 },
				["*Shin"] = { -40 },
			}, "in" },
			{ 1.35, {
				Root = { -20, 0, 0, 0, -0.8, -1.1 },
				["*UpperArm"] = { 46, 0, -10 },
				["*Forearm"] = { -10 },
				["*Thigh"] = { 28 },
				["*Shin"] = { -38 },
			}, "lin" },
			{ 1.9, REST, "io" },
		},
		extra = function(out, t)
			if t > 1.0 and t < 1.25 then
				local k = math.sin((t - 1.0) * 60) * (1.25 - t) * 4
				add(out, "Root", { k, 0, k })
			end
		end,
	}),

	swipe = clip({
		marks = { hit = 0.48 },
		keys = {
			{ 0, REST },
			{ 0.32, {
				Root = { 0, 34, 0 },
				RightUpperArm = { 60, 0, 70 },
				RightForearm = { 30 },
				LeftUpperArm = { 20, 0, -20 },
				Head = { 0, -20, 0 },
			}, "io" },
			{ 0.48, {
				Root = { -6, -38, 0 },
				RightUpperArm = { 85, 0, -30 },
				RightForearm = { 10 },
				LeftUpperArm = { -10, 0, -30 },
				Head = { 0, 16, 0 },
			}, "snap" },
			{ 0.68, {
				Root = { -6, -44, 0 },
				RightUpperArm = { 70, 0, -40 },
				RightForearm = { 20 },
			}, "out" },
			{ 1.1, REST, "io" },
		},
	}),

	pulse = clip({
		marks = { pulse = 0.9 },
		keys = {
			{ 0, REST },
			{ 0.75, {
				Root = { -18, 0, 0, 0, 0.2, 0.3 },
				Head = { 30, 0, 0 },
				["*UpperArm"] = { 20, 0, 75 },
				["*Forearm"] = { 20 },
			}, "io" },
			{ 0.9, {
				Root = { -24, 0, 0, 0, 0.3, 0.2 },
				Head = { 36, 0, 0 },
				["*UpperArm"] = { 10, 0, 90 },
				["*Forearm"] = { 10 },
			}, "snap" },
			{ 1.3, {
				Root = { -10, 0, 0 },
				["*UpperArm"] = { 20, 0, 50 },
			}, "out" },
			{ 1.7, REST, "io" },
		},
		-- The heart pounds faster and faster, then bursts.
		extra = function(out, t)
			local rate = if t < 0.9 then 1.5 + t * 4 else 1
			local swell = if t < 0.9 then t / 0.9 else math.max(0, 1 - (t - 0.9) * 3)
			add(out, "Heart", { 0, 0, 0, 0, 0, -(beat(t, rate) * 0.6 + swell * 0.5) })
			add(out, "Root", { 0, 0, math.sin(t * 40) * swell * 1.5 })
		end,
	}),
}

return Beast
