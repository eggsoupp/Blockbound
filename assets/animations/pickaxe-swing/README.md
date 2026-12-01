# Mining swing

`PickaxeSwing.rbxm` is `Shared.Tools.SwingAnimations.build("PickaxeSwing")`,
serialised in Studio (SerializationService) and uploaded through Open Cloud
as Animation **82219624110307** (group 275555347, 2026-11-23). ToolConfig.
SwingIds.PickaxeSwing points at it; the previous clip was 87021460185064.

A simple up-down chop: 0.6 s looped, right arm and a chest lean only (the
`weighted` list, so it plays over walking), a `Strike` marker at 0.2 s that
MiningClient chips the block on. MiningClient plays it at ToolConfig.
miningAnimationRate(miningSpeed), so faster pickaxes chop faster.

After changing the swing: build it in Studio, serialise it to this file and
upload it again (a new asset, or a new version of this one), then update
ToolConfig.SwingIds.PickaxeSwing.
