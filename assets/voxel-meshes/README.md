# Voxel meshes

The spawn village (`ServerStorage.VillageAssets`), the wings
(`ReplicatedStorage.WingAssets`) and the decor (`ReplicatedStorage.TerrainAssets.Decor`)
are MeshParts, not unions. Roblox streams a union's geometry in with
nothing a script can wait on: `PreloadAsync` ignores unions. So the
loading screen faded onto an empty plaza and bare backs. A MeshPart's
`MeshId` is an asset that `PreloadAsync` fetches and waits for.

The meshes are built from the same box data the union builders read. They
are greedy-meshed, with vertex colours, and have fewer triangles than the
unions they replaced:

| Set | Pieces swapped | Union triangles | Mesh triangles |
| --- | --- | --- | --- |
| Village | 63 | 88,950 | about 70,000 |
| Wings | 101 | 176,588 | 94,728 |
| Decor | 101 | 87,542 | about 70,000 |

## Files

- `build_meshes.py`: runs inside Blender.
  - `build_bundle(kind, names, path)` writes one FBX per set, with objects named `<Model>__<Piece>`.
  - Kinds: `village`, `wings`, `decor`.
  - The axis mapping and the colour handling were checked against the unions in Studio.
- `SwapUnions.lua`: a Studio (Edit) module. It swaps each union for a MeshPart and keeps:
  - the name, CFrame, size and collision;
  - attributes, tags and children;
  - every joint, weld and PrimaryPart.

  It refuses to swap anything if a mesh is missing or a size differs. It backs the folder up to `ServerStorage.UnionBackup` first.
- `../vfx-meshes/voxel/*.fbx`: the uploaded bundles. Uploads only work from `assets/vfx-meshes`, the folder approved for MCP.

## Uploaded assets (group 275555347, Model assets)

| Bundle | Asset id |
| --- | --- |
| VillageMeshes | 121020308770861 |
| WingMeshes | 107425431430490 |
| DecorMeshes | 100933337975383 |
| AltarMeshes (the five biome altars, added later to `TerrainAssets.Decor`) | 99990541120564 |
| SpawnKeepMeshes (`VillageAssets` Shopkeeper, ShopkeeperStall, StarfallShrine; 2026-11-26) | 116073743497965 |

The 2026-11-26 swap was made because those three had been rebuilt as unions
and took up to half a minute to appear on live servers. Their union copies
are in `ServerStorage.UnionBackup` as `<Name>_union`. A rebuilt village piece
must be swapped again: write a bundle of just the changed models with
`build_bundle("village", {...}, ...)`, upload it, then run `SwapUnions.run`.

## Rebuilding after a design change

1. Rebuild the box data as before (`perl source/build.pl`, `export_wings.ps1`), then the unions with `BuildVillage`, `BuildWings` or `BuildDecor`.
2. Write the FBX bundles with headless Blender:

   ```
   "C:\Program Files\Blender Foundation\Blender 5.3\blender.exe" -b --factory-startup --python <script>
   ```

   where `<script>` does `exec(open(".../build_meshes.py").read())` and then calls `build_bundle(...)`.
3. Upload the FBX through Open Cloud:
   - `POST /assets/v1/assets`
   - `assetType` "Model"
   - `creationContext.creator.groupId` "275555347"
4. In Studio (Edit), load `SwapUnions.lua` and run:
   - `SwapUnions.run(folder, assetId, { dryRun = true })` first;
   - then `SwapUnions.run(folder, assetId)`.
5. Save the place. These are place assets.

The island place keeps its own copies of `WingAssets` and `TerrainAssets.Decor`. Run the same swap there with the same asset ids.

A MeshPart's `Color` must stay white, because Roblox multiplies it with the vertex colours.
