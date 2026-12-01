--[[
	Starhorn Unicorn: trots in diagonal pairs and stretches into a gallop as
	the speed rises, mane and tail streaming; standing, it tosses its head
	and paws now and then.

	  charge  lowers the horn as it half-rears; at `go` the server drives it
	          forward, galloping off its real speed, until `stop`
	  rear    rears high, forehooves pawing, and crashes down at `hit`
	  stars   flicks its head up three times, each flick (`b1` `b2` `b3`)
	          throwing a star from the horn
]]

local P = require(script.Parent.Player)
local add, clip = P.add, P.clip
local V = Vector3.new

local Unicorn = { voxel = 0.2 }

Unicorn.sockets = {
	hornTip = { part = "Head", at = V(0, 64, -33), pivot = V(0, 50, -22) },
	chest = { part = "Body", at = V(0, 31, -17), pivot = V(0, 30, 0) },
}

function Unicorn.base(rig, ctx, out)
	local t = ctx.t
	local s, moving = P.gait(rig, ctx, 13, 11)
	local a, b = s, s + math.pi
	local function leg(name, phase, sign)
		add(out, sign .. name .. "leg", { math.sin(phase) * (if name == "Fore" then 32 else 26) * moving })
		add(out, sign .. name .. "hoof", { -math.max(0, math.cos(phase)) * (if name == "Fore" then 60 else 32) * moving })
	end
	leg("Fore", a, "Right")
	leg("Hind", a, "Left")
	leg("Fore", b, "Left")
	leg("Hind", b, "Right")

	local paw = (1 - moving) * math.max(0, math.sin(t * 0.6 + 1)) ^ 10
	add(out, "LeftForeleg", { paw * 40 })
	add(out, "LeftForehoof", { -paw * 60 })

	local bounce = math.abs(math.sin(s)) * moving
	add(out, "Root", { math.sin(s * 2) * 2 * moving - 2 * moving, 0, 0, 0, bounce * 0.7 + math.sin(t * 1.0) * 0.05, 0 })
	add(out, "Neck", { math.sin(s * 2 + 0.4) * 6 * moving + math.sin(t * 0.9) * 3 * (1 - moving), math.sin(t * 0.35) * 10 * (1 - moving), 0 })
	add(out, "Head", { -math.sin(s * 2 + 0.4) * 4 * moving + math.max(0, math.sin(t * 0.55)) ^ 8 * 22 })
	add(out, "Tail", { -26 * moving + math.sin(t * 1.3) * 5, math.sin(t * 2.0) * 14, 0 })
end

local REST = {}

Unicorn.moves = {
	charge = clip({
		marks = { go = 0.7, stop = 1.8 },
		keys = {
			{ 0, REST },
			{ 0.6, { Neck = { -26 }, Head = { -24 }, Tail = { -30 } }, "io" },
			{ 1.8, { Neck = { -30 }, Head = { -26 }, Tail = { -40 } }, "lin" },
			{ 2.2, REST, "io" },
		},
		extra = function(out, t)
			if t < 0.7 then
				local up = math.sin(math.clamp(t / 0.7, 0, 1) * math.pi)
				add(out, "Root", { 16 * up, 0, 0, 0, 1.3 * up, 0.8 * up })
				add(out, "RightForeleg", { 55 * up })
				add(out, "RightForehoof", { -75 * up })
				add(out, "LeftForeleg", { 40 * up })
				add(out, "LeftForehoof", { -65 * up })
			end
		end,
	}),

	rear = clip({
		marks = { hit = 0.85 },
		keys = {
			{ 0, REST },
			{ 0.6, {
				Root = { 24, 0, 0, 0, 2.6, 1.8 },
				Neck = { 26, 0, 0 },
				Head = { 14, 0, 0 },
				Tail = { 24 },
				["*Foreleg"] = { 66 },
				["*Forehoof"] = { -90 },
				["*Hindleg"] = { -18 },
				["*Hindhoof"] = { -10 },
			}, "io" },
			{ 0.85, {
				Root = { -6, 0, 0, 0, -0.5, -0.6 },
				Neck = { -24, 0, 0 },
				Head = { -16, 0, 0 },
				["*Foreleg"] = { -14 },
				["*Forehoof"] = { 0 },
				["*Hindleg"] = { 8 },
			}, "in" },
			{ 1.1, { Root = { -4, 0, 0, 0, -0.3, -0.4 }, Neck = { -16, 0, 0 }, ["*Foreleg"] = { -10 } }, "out" },
			{ 1.5, REST, "io" },
		},
		extra = function(out, t)
			if t > 0.35 and t < 0.75 then
				local paw = math.sin((t - 0.35) * 22)
				add(out, "RightForeleg", { paw * 16 })
				add(out, "LeftForeleg", { -paw * 16 })
			end
		end,
	}),

	stars = clip({
		marks = { b1 = 0.45, b2 = 0.7, b3 = 0.95 },
		keys = {
			{ 0, REST },
			{ 0.35, { Neck = { -18 }, Head = { -26 } }, "io" },
			{ 0.45, { Neck = { 16 }, Head = { 30 } }, "snap" },
			{ 0.6, { Neck = { -14 }, Head = { -22 } }, "io" },
			{ 0.7, { Neck = { 16 }, Head = { 30 } }, "snap" },
			{ 0.85, { Neck = { -14 }, Head = { -22 } }, "io" },
			{ 0.95, { Neck = { 18 }, Head = { 34 }, Tail = { 20 } }, "snap" },
			{ 1.4, REST, "io" },
		},
	}),
}

return Unicorn
