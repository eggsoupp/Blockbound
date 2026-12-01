# Solid voxel meshes for creature rigs

Rigs whose CSG unions render with holes (many small voxels: the Pinky Demon
at 0.07) are swapped to MeshParts built here. `voxmesh.py` runs in Blender
(background) on a rig data file from `../rig` (`../rigged/data/<Name>.lua`)
and writes one FBX object per rig part, outward faces only, merged greedily
per colour, plus a palette PNG every face samples one flat cell of.

```bash
blender -b --factory-startup -P assets/voxel-creatures/meshes/voxmesh.py -- \
  assets/voxel-creatures/rigged/data/PinkyDemon.lua assets/voxel-creatures/meshes
```

Then upload `<Name>.fbx` (Model) and `<Name>_palette.png` (Decal) to the
group and run `../source/SwapToMeshes.lua` on the EnemyAssets model (World
and Island). Axis note: the FBX export plus the Roblox importer turn Blender
(x, y, z) into Roblox (-x, z, y); `to_blender` is the inverse. Faces overlap
their neighbours by `EPS` voxels to hide T-junction cracks.

| Creature | Model asset | Palette image |
| --- | --- | --- |
| PinkyDemon | 98306723266376 | 107148125015960 (decal 81831725110325) |
| Goblin | 95957439276759 | decal 108178988413431 |
| GoblinBomber | 110006931451923 | decal 82751399812307 |
| GoblinOgre | 133959556530306 | decal 110868977807673 |
| Mudmask | 97317905567635 | decal 115495695004704 |
| MudmaskBrute | 72023601037404 | decal 112283533833779 |
| Zombie (and FrozenZombie, Husk) | 116767695250335 | decals 77283562825142 / 97742446347090 / 123988480573758 |
| SkeletonArcher | 135695319799630 | decal 130233830961920 |
| SkeletonWarrior | 104731760173623 | decal 125933149076269 |
| PinkyDemon (VoxLib remodel) | 134854939710620 | image 106560663748467 (decal 89196899276482; the first decal 122309922623527 never fetched) |
| Snowman (VoxLib remodel) | 91882193646473 | decal 101204791512843 |

The 2026-11-24 set is built whole by `../source/BuildMeshRig.lua` from
`<Name>_layout.lua` (no unions at all) at scale 0.68.
