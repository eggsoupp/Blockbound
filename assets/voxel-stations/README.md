# Voxel stations and chests

The crafting stations and every chest, as MagicaVoxel `.vox` files, built on
the decor kit (`../voxel-decor`): voxels of 0.25 studs, one voxel per pixel of
the game's 16×16 block textures, the same recoloured materials.

| Model | In game | Folder |
| --- | --- | --- |
| CraftingTable, Furnace, Anvil, AlchemyBench, ArcaneForge, EnchantingTable | crafting stations (StationService) | `TerrainAssets.Stations` |
| BasicChest, RareChest, LegendaryChest + `<Id>Open` | island storage chests (ChestServer swaps the open one in) | `TerrainAssets.Stations` |
| Cache, Stash, Hoard | open-world loot chests (Landmarks/ChestModels), one per tier for every biome | `TerrainAssets.WorldChests` |

## Files

- `vox/<Id>.vox`: the model, one object per part (`Body`, `Lid`, `Glass`,
  `Accent`, `LidAccent`).
- `previews/<Id>.png`: front 3/4, back 3/4 and side. `previews/_sheet.png`
  shows everything.
- `roblox/data/<Id>.lua`: greedy-merged boxes, hinge and lights.
- `roblox/BuildStations.lua`: the Studio (Edit) builder.
- `source/build.pl`, `source/materials.pl`, `source/designs/*.pl`.

## Conventions

- One 4-stud cell: x and z -8..7, y 0..15, front +Z. The build refuses a model
  outside it.
- **Symmetry:** every model is checked voxel by voxel against its mirror image
  across the middle (x → -1-x): same shape, part and material. A design that is
  lopsided on purpose must say `main::asym('Id', 'why')`; nothing does now.
  Tools lie front to back on the middle line for this reason.
- **Chests:** `chest(...)` in `designs/2_chests.pl` builds all six. The lid is
  the part `Lid`; the hinge is the body's back top edge. `main::opens` also
  writes `<Id>Open`, the lid turned 90° up behind (storage chests);
  `main::hinged` only records the hinge (world chests swing theirs in game).
- **World chests' biome colour:** `Accent` (the lock gem) and `LidAccent` (the
  lid stripe) are built with `UsePartColor` and the attribute `BiomeAccent`;
  ChestModels paints them the biome's colour.
- **Glow:** only the furnace's embers, the alchemy flask, the forge crystal and
  the candle tips are Neon. Each lit station has a `Light` part with a
  PointLight.

## Rebuilding

```
perl source/build.pl            # everything, and the sheet
perl source/build.pl Furnace    # one model (a chest brings its Open model)
```

Then in Studio (Edit):

1. `rojo build roblox/import.project.json -o <Studio>/content/<new name>.rbxm`
   (a new name each time: Studio caches the file).
2. `local folder = game:GetObjects("rbxasset://<new name>.rbxm")[1]`
3. `require(folder.BuildStations)(require(folder.Data.<Id>), { parent = ReplicatedStorage.TerrainAssets.Stations })`
   (`.WorldChests` for Cache, Stash, Hoard).

Both folders are place assets: save the place. The island place needs
`Stations` too (the storage chests are island-only); `WorldChests` is open
world only.
