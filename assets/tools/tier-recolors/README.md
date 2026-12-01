# Tier recolours

Tools the cozy pack has no colour for, made from a tier it does have: the
pack texture with its colours swapped (`recolor.ps1`), worn on a clone of the
in-game Tool of that shape. Same mesh, same grip, only the TextureID differs.

| Item | Tool cloned | Source texture | Decal | Image (TextureID) |
| --- | --- | --- | --- | --- |
| StonePickaxe | WoodPickaxe | woodenPickaxe | 70427008075293 | 85943431421984 |
| MythrilPickaxe | WoodPickaxe | woodenPickaxe | 99413647846533 | 75220777477657 |
| VoidPickaxe | WoodPickaxe | woodenPickaxe | 79592500148475 | 74664272763534 |
| SkybreakerPick | WoodPickaxe | woodenPickaxe | 135166355685519 | 106736706968920 |
| StoneSword | WoodSword | woodenSword | 105207406744386 | 130125342074084 |
| MythrilSword | IronSword | steelSword | 74211573321764 | 87814484289740 |
| VoidReaver | DarkSword | darkSword | 140280593257424 | 84415402510278 |
| FlameHammer | SteelHammer | steelHammer | 99019830295611 | 91115997855075 |
| StoneAxe | WoodAxe | woodenAxe | 116531093394318 | 103807545416520 |

All uploaded 2026-11-23 to group 275555347 through Open Cloud.

The Tools live in the places (ReplicatedStorage.Tools in World and Island),
not in this repo. The voxel StonePickaxe and StoneSword they replace are kept
in ReplicatedStorage.UnusedAssets as `StonePickaxeVoxel` / `StoneSwordVoxel`.

To add a tier: a job row in `recolor.ps1`, run it, upload the png as a Decal,
read its image id (`InsertService:LoadAsset(decalId)` -> Decal.Texture), clone
the base Tool under the new item name and set every MeshPart's TextureID.
