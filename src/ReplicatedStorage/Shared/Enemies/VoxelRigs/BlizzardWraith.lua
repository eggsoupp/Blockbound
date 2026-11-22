--[[
	Blizzard Wraith: hovers and drifts, leaning into its travel; the snow
	tail streams behind in two parts and the arms float.

	  shards  raises its claws together and throws three ice spears at
	          `s1`, `s2`, `s3`
	  gust    spreads its arms and pushes a freezing blast out between
	          `start` and `stop`
	  blink   folds into itself and vanishes at `vanish`, reappears at
	          `appear` (the server moves it) and rakes at `hit`
]]

local P = require(script.Parent.Player)
local add, clip = P.add, P.clip
local V = Vector3.new

local Wraith = { voxel = 0.2 }

Wraith.sockets = {
	rightClaw = { part = "RightForearm", at = V(11, 17, -8), pivot = V(9, 30, -2) },
	leftClaw = { part = "LeftForearm", at = V(-11, 17, -8), pivot = V(-9, 30, -2) },
	eyes = { part = "Head", at = V(0, 45, -4), pivot = V(0, 41, 0) },
	core = { part = "Cloak", at = V(0, 32, -5), pivot = V(0, 30, 0) },
	tail = { part = "WispLower", at = V(0, 5, 11), pivot = V(0, 11, 5) },
}

function Wraith.base(rig, ctx, out)
	local t = ctx.t
	local _, moving = P.gait(rig, ctx, 8, 9)
	local bob = math.sin(t * 1.6)
	add(out, "Root", { -14 * moving + math.sin(t * 1.1) * 3, math.sin(t * 0.4) * 10, math.sin(t * 0.8) * 4, 0, 0.6 + bob * 0.45, 0 })
	add(out, "Head", { math.sin(t * 1.6 + 0.6) * 4, math.sin(t * 0.55) * 18, math.sin(t * 0.9) * 6 })
	add(out, "WispUpper", { 18 * moving + math.sin(t * 2.1) * 8, math.sin(t * 1.4) * 14, 0 })
	add(out, "WispLower", { 14 * moving + math.sin(t * 2.1 - 0.9) * 14, math.sin(t * 1.4 - 1) * 22, 0 })
	add(out, "RightUpperArm", { 10 + math.sin(t * 1.3) * 8 - 10 * moving, 0, 10 + math.sin(t * 1.7) * 6 })
	add(out, "LeftUpperArm", { 10 + math.sin(t * 1.3 + 1.2) * 8 - 10 * moving, 0, -10 - math.sin(t * 1.7 + 1) * 6 })
	add(out, "RightForearm", { 20 + math.sin(t * 1.3 - 0.6) * 10 })
	add(out, "LeftForearm", { 20 + math.sin(t * 1.3 + 0.6) * 10 })
end

local REST = {}

local RAISED = {
	Root = { 8, 0, 0, 0, 1.2, 0 },
	Head = { -6, 0, 0 },
	["*UpperArm"] = { 115, 0, -18 },
	["*Forearm"] = { 15 },
	WispUpper = { -10 },
}

Wraith.moves = {
	shards = clip({
		marks = { s1 = 0.75, s2 = 0.9, s3 = 1.05 },
		keys = {
			{ 0, REST },
			{ 0.6, RAISED, "io" },
			{ 0.75, { Root = { -8, 0, 0, 0, 1.0, -0.4 }, Head = { -10, 0, 0 }, RightUpperArm = { 80, 0, 6 }, RightForearm = { -10 }, LeftUpperArm = { 120, 0, -20 }, LeftForearm = { 20 } }, "snap" },
			{ 0.9, { Root = { -8, 0, 0, 0, 1.0, -0.4 }, Head = { -10, 0, 0 }, LeftUpperArm = { 80, 0, -6 }, LeftForearm = { -10 }, RightUpperArm = { 120, 0, 20 }, RightForearm = { 20 } }, "snap" },
			{ 1.05, { Root = { -12, 0, 0, 0, 0.9, -0.6 }, Head = { -12, 0, 0 }, ["*UpperArm"] = { 82, 0, 2 }, ["*Forearm"] = { -14 } }, "snap" },
			{ 1.5, REST, "io" },
		},
	}),

	gust = clip({
		marks = { start = 0.5, stop = 1.7 },
		keys = {
			{ 0, REST },
			{ 0.4, { Root = { 14, 0, 0, 0, 1.4, 0.6 }, Head = { 14, 0, 0 }, ["*UpperArm"] = { 40, 0, 80 }, ["*Forearm"] = { 30 }, WispUpper = { -20 }, WispLower = { -20 } }, "io" },
			{ 0.5, { Root = { -10, 0, 0, 0, 1.0, -0.4 }, Head = { -8, 0, 0 }, ["*UpperArm"] = { 90, 0, 12 }, ["*Forearm"] = { -8 }, WispUpper = { 30 }, WispLower = { 30 } }, "snap" },
			{ 1.7, { Root = { -12, 0, 0, 0, 1.0, -0.5 }, Head = { -8, 0, 0 }, ["*UpperArm"] = { 92, 0, 10 }, ["*Forearm"] = { -10 }, WispUpper = { 34 }, WispLower = { 38 } }, "lin" },
			{ 2.1, REST, "io" },
		},
		extra = function(out, t)
			if t > 0.5 and t < 1.7 then
				local q = math.sin(t * 50) * 3
				add(out, "RightForearm", { q })
				add(out, "LeftForearm", { -q })
			end
		end,
	}),

	blink = clip({
		marks = { vanish = 0.4, appear = 0.9, hit = 1.15 },
		keys = {
			{ 0, REST },
			{ 0.4, { Root = { -20, 0, 0, 0, -1.5, 0 }, Head = { 30, 0, 0 }, ["*UpperArm"] = { -10, 0, -30 }, ["*Forearm"] = { 80 }, WispUpper = { 60 }, WispLower = { 60 } }, "in" },
			{ 0.9, { Root = { 10, 0, 0, 0, 1.8, 0.4 }, Head = { -4, 0, 0 }, RightUpperArm = { 150, 0, 40 }, RightForearm = { 30 }, LeftUpperArm = { 40, 0, -40 } }, "snap" },
			{ 1.15, { Root = { -14, -20, 0, 0, 1.0, -0.8 }, Head = { -10, 0, 0 }, RightUpperArm = { 50, 0, -30 }, RightForearm = { -10 }, LeftUpperArm = { 30, 0, -30 } }, "snap" },
			{ 1.6, REST, "io" },
		},
	}),
}

return Wraith
