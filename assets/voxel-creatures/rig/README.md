# Creature rigs

The jointed enemies from the 55-pack, rebuilt from their `.vox` sources
(`../vox/`, CC0, see the pack's `links.txt`) as proper part rigs: knees,
elbows, spines, necks, jaws, ears, tails, capes and weapons each on their own
joint. 34 creatures; the slimes, eyes, ghosts, Lasereye, Snowman and the
bosses don't need rigs, and the Wasp, Shrike and Cannon keep their old ones.

## Pipeline

```bash
cd assets/voxel-creatures/rig
perl maps.pl Gorilla front side          # ASCII maps with coordinates
perl maps.pl Gorilla top 0-99 30-45 0-29 # a slice (x y z ranges)
perl -I. build.pl Gorilla                # one rig; no name = all (slow: run in the background)
```

- `rigs/<Name>.pl` is the rig: bones with parent, pivot, a capsule
  (`to`, `r`) and an optional `within` box, plus `paint` boxes (optionally
  one palette index, shown as `#n` in the map legend). It uses
  `RigKit.pm` (`mid`, `bone`, `sym` mirrors a Left bone to Right). Coordinates
  are the raw voxel ones the maps print; low X is the creature's left.
  `turn => 1` spins a source that faces +Z (the raptor).
- `build.pl` gives every voxel to the bone whose capsule is nearest, inside
  its box. Then:
  - Loose flecks join the bone they touch (`keep_pieces` keeps a weapon whole
    where a hand splits it).
  - The pack's black interior fill takes the surface colour, so bent joints
    look solid.
  - Every pivot is centred on the child's cross-section where it joins (it
    reports moves over 1.5 voxels).
- Output goes to `../rigged/`: `data/<Name>.lua` (for
  `../../voxel-enemies/roblox/BuildEnemyRigs.lua`), `previews/<Name>.png` and
  `<Name>_pose.png` (every joint bent: a bad pivot shows), `vox/`,
  `rigging.json`.

## Into Studio

1. Run `rojo build ../rigged/import.project.json -o <Studio>/content/<new name>.rbxm`.
2. In an Edit execute, load it with
   `require(pack.BuildEnemyRigs)(require(pack.Data.X), { parent = ... })`.
3. Rename `HumanoidRootPart` to `RootPart` and shrink it (0.2 studs), so it
   never changes the bounding box that EnemyService measures feet from.
4. Put the model in `ReplicatedStorage.EnemyAssets` (World and Island). The
   models are place assets, so save the places. The voxel size in each spec
   matches the old model, so the in-game sizes are unchanged.

## Animation

`src/ReplicatedStorage/Shared/Enemies/VoxelRigs/<Name>.lua`, played by
`VoxelRigs/Player` under CreatureFX:

- `Gait`: rest geometry from the joints, leg IK that keeps feet planted (side
  plane, plus 3D `reach` with an elbow pole), body height and rock from the
  planted feet, steps along the actual travel direction, springs, tail
  chains, arm swing, flop for ears and hats, and a head that watches the
  nearest player.
- `Quad` (four legs) and `Biped` (two legs and arms) build most creatures from
  joint names and a few numbers, with generators for common moves (bite, gore,
  kick, stomp, chop, slash, thrust, slam, cast, roar, crouch, leap, dizzy).
  Clip timings match each trait's Tuning windups, so blows land on the hit.
- Sign convention: +rx swings a hanging limb forward and tips the front of a
  body up (leans it back); +rz rolls a right-hand limb outward.
