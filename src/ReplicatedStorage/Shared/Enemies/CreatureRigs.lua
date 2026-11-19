--[[
	CreatureRigs

	Animation for the jointed creatures, run every frame on each client by
	StarterPlayerScripts.CreatureFX for any model in workspace.Enemies with a
	Rig attribute naming an entry here. Each entry has:

	  setup(rig)        once: rig.joints is name -> Motor6D, rig.body the root
	  animate(rig, ctx) every frame; set each joint's Transform
	    ctx.t        seconds, offset per creature so a pack is not in step
	    ctx.dt       frame time
	    ctx.speed    horizontal studs/second it is actually moving
	    ctx.dir      which way it is moving, in its own frame
	    ctx.turn     how fast it is turning (radians/second, + to the left)
	    ctx.vy       vertical speed
	    ctx.look     the nearest player's head, if any is near
	    ctx.pose     the Pose attribute the server sets ("walk", "bite", ...)
	    ctx.blend    0..1 over the pose's first 0.18s: a WEIGHT, never a clock
	    ctx.elapsed  seconds since the pose began: the clock for a timed move

	Almost every creature is a module in Shared.Enemies.VoxelRigs (rigged in
	assets/voxel-creatures/rig and assets/voxel-enemies): a procedural walk
	with planted feet (VoxelRigs.Gait) under keyframed moves (VoxelRigs.Player).
	Only the cannon, a barrel on a carriage, is still written out here.
]]

local Rigs = {}

--[[
	CANNON. The barrel tips up to aim, and kicks back when it fires.
]]
Rigs.Cannon = {
	setup = function() end,

	animate = function(rig, ctx)
		local barrel = CFrame.identity
		if ctx.pose == "aim" then
			barrel = CFrame.Angles(0.3 * math.min(1, ctx.blend * 1.5), 0, 0)
		elseif ctx.pose == "fire" then
			local e = ctx.elapsed or 0
			local kick = if e < 0.06 then e / 0.06 else math.max(0, 1 - (e - 0.06) / 0.5)
			barrel = CFrame.Angles(0.3 + 0.08 * kick, 0, 0) * CFrame.new(0, 0, 0.8 * kick)
		end
		rig.joints.Barrel.Transform = barrel
	end,
}

-- Every VoxelRigs module with a base layer is a rig of the same name.
local voxelRigs = script.Parent:FindFirstChild("VoxelRigs")
if voxelRigs then
	local VoxelPlayer = require(voxelRigs.Player)
	for name, spec in pairs(VoxelPlayer.all()) do
		Rigs[name] = VoxelPlayer.rig(spec)
	end
end

return Rigs
