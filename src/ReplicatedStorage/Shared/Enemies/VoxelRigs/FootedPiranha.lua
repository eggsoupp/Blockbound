--[[
	Footed piranha (rig/rigs/FootedPiranha.pl): a fish on four pairs of
	stubby legs, pattering along in two alternating sets of four, the tail
	fin wagging, the jaw working.
	  chomp  the jaw snapping, fast
	  flop   tipped onto its side, flopping, legs kicking (0.9s)
	  leap   in the air, legs trailing, tail up
]]
local P = require(script.Parent.Player)
local G = require(script.Parent.Gait)
local clip, add = P.clip, P.add

local Fish = { voxel = 0.09 }

function Fish.setup(rig)
	G.rest(rig)
end

function Fish.base(rig, ctx, out)
	rig.stride = (rig.stride or 0) + ctx.dt * ctx.speed / 0.9 * math.pi * 2
	local moving = G.spring(rig, "moving", math.clamp(ctx.speed / 5, 0, 1), 4, 1, ctx.dt)
	for i = 1, 4 do
		for _, s in ipairs({ "Left", "Right" }) do
			local setA = (s == "Left") == (i % 2 == 1)
			local phase = rig.stride + (if setA then 0 else math.pi)
			out[s .. "Leg" .. i] = { math.sin(phase) * 30 * moving, 0, 0, 0, 0, 0 }
		end
	end
	out.Root = { 0, math.sin(rig.stride) * 4 * moving, 0, 0, math.abs(math.sin(rig.stride)) * 0.04 * moving, 0 }
	out.Tail = { 0, math.sin(ctx.t * (3 + 8 * moving)) * (12 + 10 * moving), 0, 0, 0, 0 }
	out.Jaw = { -math.max(0, math.sin(ctx.t * 2.1)) * 8, 0, 0, 0, 0, 0 }
end

Fish.moves = {
	chomp = clip({
		keys = { { 0, { Jaw = { 0 } } } },
		extra = function(out, t)
			out.Jaw = { -35 * math.max(0, math.sin(t * 18)), 0, 0, 0, 0, 0 }
			add(out, "Root", { -4 * math.max(0, math.sin(t * 18)) })
		end,
	}),
	flop = clip({
		keys = { { 0, {} }, { 0.15, { Root = { 0, 0, 80, 0, 0.3, 0 } }, "in" }, { 0.9, { Root = { 0, 0, 80, 0, 0.3, 0 } } } },
		extra = function(out, t)
			local s = math.sin(t * 20)
			add(out, "Tail", { 0, s * 35, 0 })
			add(out, "Root", { s * 6 })
			for i = 1, 4 do
				add(out, "LeftLeg" .. i, { math.sin(t * 25 + i) * 40 })
				add(out, "RightLeg" .. i, { math.sin(t * 25 + i + 2) * 40 })
			end
		end,
	}),
	leap = clip({
		blendIn = 0.12,
		keys = { { 0, { Root = { 12 }, Tail = { 20 }, LeftLeg1 = { -50 }, RightLeg1 = { -50 }, LeftLeg2 = { -50 }, RightLeg2 = { -50 },
			LeftLeg3 = { -50 }, RightLeg3 = { -50 }, LeftLeg4 = { -50 }, RightLeg4 = { -50 } } } },
	}),
}
return Fish
