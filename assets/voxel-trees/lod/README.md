# Tree LODs (far copies)

The nature-pack trees in `TerrainAssets.Trees` are voxel meshes. An oak is
11,126 triangles and a maple 12,842. Roblox's automatic LOD never lowered
them at any distance, re-uploaded or not, so around spawn the trees were
about 87% of all triangles drawn (3.2 of 3.6 million, 2026-11-26).

The meshes cannot shrink without loss. They are already merged as far as
their shape allows: a fresh greedy merge gave 5,578 quads against their
5,557. Only about 1% of faces face sealed pockets.

Each heavy tree template therefore gets a **far copy**: a `FarLOD` MeshPart
beside the tree's own mesh, tagged `TreeFarLOD`, with attribute `NearPart`.
`StarterPlayerScripts/TreeLOD` shows it past 220 studs from the camera
(120 on Low detail) and the original nearer. Up close nothing changes.

At 220 studs the two cannot be told apart on 1080p; checked side by side
and on the spawn view, far copies on vs all full. Spawn view: 2.36M -> 1.13M
scene triangles.

| Tree | Original | Far |
| --- | --- | --- |
| Oak (3 meshes, + Crimson/Corrupt/Hallow) | 11,126 | ~3,300 |
| Maple (3 meshes, + Crimson/Corrupt/Hallow) | 12,842 | ~4,100 |
| Pine (3 meshes) | 4,434 | ~1,600 |
| Palm | 6,300 | 2,020 |

The leafless trees are left alone. They are mostly 1-voxel branches, which
half resolution would visibly thicken, and they are cheap already.

## How a far copy is made

This was done in Studio (Edit, Luau, EditableMesh / EditableImage) on
2026-11-26.

1. Rebuild the voxel grid from the mesh. Every triangle is axis-aligned
   (checked); faces are rasterised onto voxel cells, and solids are
   recovered from the X-facing faces by parity.
2. Halve the resolution: a 2x2x2 block with any voxel is solid. Any, not
   most, so 1-voxel branches survive.
3. Colour each far face with the average of the original faces it stands
   for: 4x4 samples per voxel face, per texture. The original textures
   darken each voxel's edges, so a single texel reads lighter than the
   tree does from afar.
4. Group the averages into colour classes (6 bits a channel). Write one
   small palette image per texture: the base, each recolour, and the
   Hallow TintMask ColorMap. Merge same-class faces greedily.
5. Upload the far mesh and the palettes to group 275555347
   (`AssetService:CreateAssetAsync`).

`AddTreeLODs.lua` holds the resulting ids and adds the `FarLOD` parts. Run
it in **each place**, then save: the World and the Island places keep their
own `TerrainAssets` (place-only).

A new tree, or a changed one, needs the same treatment, or it simply draws
full detail at every distance.
