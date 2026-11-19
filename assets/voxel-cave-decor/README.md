# Voxel cave decorations

The 43 cave decorations of `Shared.Terrain.CaveDecorConfig`, as MagicaVoxel
`.vox` models: one model per height a type can grow to (Icicle, Icicle2,
Icicle3), 86 in all. A voxel is 0.25 studs, so a block is 16 voxels and every
model is 4 x 4n x 4 studs, or 12 x 4n x 12 for a big piece (`footprint` 1:
art over the 3 x 3 cells round its stem). Colours are the game's block
textures recoloured (see `../voxel-decor`), so they speckle like the rock
around them. Neon is kept to crystal tips, mushroom gills, berries, spores
and molten or starlit seams.

- `source/designs.pl`: the 21 surface-biome pieces (Plains to Crimson).
- `source/cavebiomes.pl`: the 22 cave-biome pieces, a set per biome: Lush
  Hollow (BigDripleaf, GlowBerryVine, AzaleaBush, LushFern), Glowshroom
  Grotto (GiantGlowshroom, TallGlowshroom, GlowshroomCluster, SporeVeil),
  Glacial Rift (IceSpire, GiantIcicle, GlacialCrystal, FrozenRemains), Magma
  Depths (BasaltColumn, MagmaVent, EmberCrystal, MagmaDrip), Prismatic Geode
  (GiantPrism, PrismCluster, PrismSpike), Starfall Hollow (FallenStar,
  StarShard, StardustDrip). A big piece keeps whatever touches the floor
  within about a cell of its stem, since the cells round it may sit a block
  higher or lower; its wide part (cap, leaf, leaning crystals) starts higher.
  Every piece there is pruned of specks under four voxels (`prune`), except
  StardustDrip, whose falling grains are meant to float.

Every model is mirror-symmetric: shapes are written in cell-centred
coordinates, and the build mirrors the result and reports any voxel that had
no mirror image. FossilBones and FrozenRemains are mirrored left/right only;
the glowing mushroom and BasaltColumn (hexagonal) across both axes;
everything else under all eight mirrors of the square. Thin strands and
leaves that lie on a mirror line report a few mirrored voxels: a one-voxel
line on the line between two voxels has to be two wide.

## Files

- `vox/<Model>.vox`: the whole piece. A see-through part is its own object
  (`Ice`, `Glass`).
- `previews/<Model>.png`, `previews/_sheet.png` (a row per biome).
- `roblox/data/<Block>.lua`: box data for ONE block of a model. A tall piece is
  cut into one-block segments, named `<Type><tall>_<segment>` from the bottom
  (`Icicle3_1` is the tip block of a three-block icicle); a one-block piece
  keeps the plain name. 167 blocks. `CaveDecor.segmentName` makes the same names.
- `roblox/BuildCaveDecor.lua`: the Studio (Edit) builder.
- `source/CaveKit.pm` (shapes, symmetry, specks, checks), `source/designs.pl` and
  `source/cavebiomes.pl` (the pieces), `source/build.pl`.

## Rebuilding

```
perl source/build.pl                       every model (about a minute)
perl source/build.pl GlacialRift FallenStar   only those biomes / blocks
INSPECT=<dir> perl source/build.pl ...     plus big front, side, from-below
                                           and top-down views in <dir>
```

A filtered build writes only the models it names, plus a sheet per biome
(`previews/_<Biome>.png`); `_sheet.png` is redrawn by a full build only. A
full build rewrites every `.vox`; the 42 surface-biome ones were written
before voxels were sorted, so their bytes change though their voxels do not
(`git checkout` them if nothing in designs.pl changed).

Then into Studio (Edit):

1. `rojo build roblox/import.project.json -o <Studio>/content/cavedecor.rbxm`
2. `local f = game:GetObjects("rbxasset://cavedecor.rbxm")[1]`
3. For each `f.Data` module:
   `require(f.BuildCaveDecor)(require(module), { parent = ReplicatedStorage.TerrainAssets.Blocks })`
   (destroy the old template of that name first).

`TerrainAssets.Blocks` is a place asset: save the place to keep the templates.

## In the game

A template is an invisible 4-stud Part named after the block, with attribute
`CellArt`, carrying the art as unions (`Body`, `BodyGlow`, `Ice`/`Glass`) that
are unanchored, Massless, without collision or ray, and Welded to it. The
terrain pools and moves the cell Part like any block and the art follows.

- `BlockParts` keeps a `CellArt` cell invisible.
- `ChunkBuilder.applyDecor` lists decoration cells in `data.seeThrough`;
  `ColumnVisibility` and `FaceCulling` then keep drawing (and texturing) the
  floor, ceiling and walls they touch, since the art does not fill its cell.
- `BlockEdits:BreakBlock` breaks a whole piece when any of its blocks is mined.
- Without the templates (a place that lost them) each block falls back to the
  plain placeholder Part described in `CaveDecorConfig`.
