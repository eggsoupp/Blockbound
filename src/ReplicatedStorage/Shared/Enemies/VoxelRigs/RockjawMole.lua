--[[
	Rockjaw Mole: waddles, rolling side to side as the shovel hands paddle
	forward in turn; standing, the star nose twitches and the head sniffs.

	  burrow  digs furiously and sinks into the ground (`dive`), stays under
	          while the server tunnels it toward you, then bursts up at
	          `erupt` and drops back down
	  rake    rears and rakes both claws down through you at `hit`
	  toss    scoops the ground (`scoop`) and flings a rock at `throw`
]]

local P = require(script.Parent.Player)
local add, clip = P.add, P.clip
local V = Vector3.new

local Mole = { voxel = 0.2 }

Mole.sockets = {
	nose = { part = "Head", at = V(0, 12, -28), pivot = V(0, 15, -12) },
	rightClaw = { part = "RightClaw", at = V(12, 2, -23), pivot = V(11, 6, -15) },
	leftClaw = { part = "LeftClaw", at = V(-12, 2, -23), pivot = V(-11, 6, -15) },
}

function Mole.base(rig, ctx, out)
	local t = ctx.t
	local s, moving = P.gait(rig, ctx, 5, 6)
	local step = math.sin(s)
	add(out, "RightArm", { step * 30 * moving })
	add(out, "LeftArm", { -step * 30 * moving })
	add(out, "RightClaw", { math.max(0, step) * 30 * moving })
	add(out, "LeftClaw", { math.max(0, -step) * 30 * moving })
	add(out, "RightHindleg", { -step * 24 * moving })
	add(out, "LeftHindleg", { step * 24 * moving })
	add(out, "Root", { 0, step * 6 * moving, step * 8 * moving, 0, math.abs(step) * 0.3 * moving + math.sin(t * 1.5) * 0.04, 0 })
	local sniff = math.max(0, math.sin(t * 1.1)) ^ 4
	add(out, "Head", { sniff * 10 + math.sin(t * 13) * 2 * sniff, math.sin(t * 0.5) * 16 * (1 - moving), 0 })
	add(out, "Tail", { math.sin(t * 2) * 8, math.sin(t * 3 + s) * 14, 0 })
end

local REST = {}

Mole.moves = {
	burrow = clip({
		marks = { dive = 0.75, erupt = 2.35 },
		keys = {
			{ 0, REST },
			{ 0.4, { Root = { -30, 0, 0, 0, -0.6, -0.4 }, Head = { -30 }, ["*Arm"] = { 80 }, ["*Claw"] = { 50 } }, "io" },
			{ 0.9, { Root = { -34, 0, 0, 0, -7, -1 }, Head = { -30 }, ["*Arm"] = { 60 }, ["*Claw"] = { 40 } }, "in" },
			{ 2.25, { Root = { -34, 0, 0, 0, -7, -1 }, Head = { -30 }, ["*Arm"] = { 60 }, ["*Claw"] = { 40 } }, "lin" },
			{ 2.45, { Root = { 30, 0, 0, 0, 2.4, 0 }, Head = { 30 }, ["*Arm"] = { 150, 0, 30 }, ["*Claw"] = { 20 }, ["*Hindleg"] = { -30 } }, "snap" },
			{ 2.75, { Root = { -6, 0, 0, 0, -0.3, 0 }, Head = { -6 }, ["*Arm"] = { 20 } }, "in" },
			{ 3.1, REST, "io" },
		},
		-- Digging: the claws scrabble before it goes under.
		extra = function(out, t)
			if t < 0.9 then
				local d = math.sin(t * 28) * 30
				add(out, "RightArm", { d })
				add(out, "LeftArm", { -d })
			end
		end,
	}),

	rake = clip({
		marks = { hit = 0.45 },
		keys = {
			{ 0, REST },
			{ 0.3, { Root = { 22, 0, 0, 0, 0.5, 0.4 }, Head = { 20 }, ["*Arm"] = { 150, 0, 20 }, ["*Claw"] = { 30 } }, "io" },
			{ 0.45, { Root = { -18, 0, 0, 0, -0.3, -0.8 }, Head = { -14 }, ["*Arm"] = { 40, 0, -10 }, ["*Claw"] = { -30 } }, "snap" },
			{ 0.65, { Root = { -14, 0, 0, 0, -0.2, -0.6 }, ["*Arm"] = { 20, 0, -12 }, ["*Claw"] = { -20 } }, "out" },
			{ 1.0, REST, "io" },
		},
	}),

	toss = clip({
		marks = { scoop = 0.45, throw = 0.85 },
		keys = {
			{ 0, REST },
			{ 0.45, { Root = { -26, 0, 0, 0, -0.4, -0.3 }, Head = { -20 }, RightArm = { 40 }, RightClaw = { 60 }, LeftArm = { 20 } }, "io" },
			{ 0.7, { Root = { 14, 20, 0, 0, 0.2, 0.3 }, Head = { 10 }, RightArm = { 170, 0, 30 }, RightClaw = { 40 } }, "io" },
			{ 0.85, { Root = { -12, -24, 0, 0, 0, -0.4 }, Head = { -6 }, RightArm = { 60, 0, -20 }, RightClaw = { -20 } }, "snap" },
			{ 1.3, REST, "io" },
		},
	}),
}

return Mole
