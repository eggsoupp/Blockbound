# Worn armour

The armour a player wears in the armour slot (inventory slot 42), drawn on
their body. The suits in game are the **Signature** set: 22 MagicaVoxel
scenes in `vox/Signature/` (every material, plus Cactus, which no item uses
yet), each with twelve objects named after the torso, arm, hand and leg segments they cover. Voxels are 0.125
studs. `vox/Signature/Collection.png` and `Collection-Rear.png` show them all.

`<Material>Armor` wears the chestplate, arm pieces and leggings. `<Material>Greaves` wears
the leggings alone. Helmet items have no worn visual (`Shared/Armor/ArmorLooks`). An
item can borrow another suit with `armorLook = "<Suit>"` in ItemDefinitions
(that is how Cactus would be used).

## Files

- `vox/Signature/<Suit>.vox`: the suits (drawn by `source/signature_suits.py`,
  previews by `source/render_signature.py`). Editing a .vox in MagicaVoxel is
  fine: the conversion reads the files, not the script.
- `source/signature_data.py`: .vox -> `roblox/data/<Suit>.lua` (greedy boxes
  per piece) and `roblox/manifest.json` (body part, offset, size). Read its
  header for the frame and the fitting rules below.
- `source/bundle.py`: the FBX bundles through `../voxel-meshes/build_meshes.py`
  (kind `armor`, voxel size read from each data file) into
  `../vfx-meshes/voxel/ArmorMeshes{A,B,C}.fbx`.
- `roblox/mesh_ids.txt`: the twelve uploaded mesh IDs per suit.
- `source/make_lua.py`: manifest + mesh ids -> `src/ReplicatedStorage/Shared/Armor/ArmorMeshes.lua`.
- `source/armor.py`: the first, generated designs (superseded). The
  Signature tools still use its body measurements (`PART_CENTRE`,
  `PART_SIZE`), its greedy merge and its .vox writer.

Runtime: `ServerScriptService/ArmorWear` makes each MeshPart from its mesh id
with `AssetService:CreateMeshPartAsync` (nothing is stored in the places, so
World and Island need no manual step) and welds it on. `AvatarStyle` gives
every player the blocky body the pieces are sized for.

## Fitting the Signature suits to the body

The pieces fit the classic blocky R15 body (UpperTorso 2 x 1.6 x 1, limbs
1 stud wide, soles at -3.0), the one a character spawns with when its
appearance is not loaded, measured by chaining its rig attachments.

- The scenes' z 0 is Roblox y -2.875: hips, neck and hands then meet the
  joints exactly. The boots move down 0.125 to the soles and the shins
  stretch down to meet them (`DROP`).
- A piece side lying exactly on the body's surface moves out 0.03 studs
  (`FLUSH`, `CLEAR`), or it z-fights with the clothes.
- The armour sits on top of the body: ArmorWear never hides body parts, so
  a suit that leaves gaps shows the skin or clothes under it on purpose.
  The neutral mannequin in the previews illustrates the coverage.

## Uploaded (group 275555347, Model assets, revision 6 = restored arm armor)

| Bundle | Asset id | Suits |
| --- | --- | --- |
| ArmorMeshesA | 103169491130150 | Leather, Cloth, Mage, Iron, Copper, Tin, Lead |
| ArmorMeshesB | 137083057805235 | Silver, Bronze, Gold, Platinum, Emerald, Jade, Mythril |
| ArmorMeshesC | 78570474654915 | Cobalt, Frost, Magma, Crimson, Corrupted, Hallowed, Void, Cactus |

## Rebuilding after a design change

```
"C:/Program Files/Blender Foundation/Blender 5.3/5.3/python/bin/python.exe" assets/voxel-armor/source/signature_data.py
"C:/Program Files/Blender Foundation/Blender 5.3/blender.exe" -b --factory-startup --python assets/voxel-armor/source/bundle.py
```

1. Upload each changed bundle as a new revision of its asset
   (`PATCH /assets/v1/assets/<id>` with the FBX).
2. Read the MeshIds into `roblox/mesh_ids.txt` from a fresh **Play server**
   with `InsertService:LoadAsset(<id>)`: an Edit session keeps returning the
   revision it loaded first. Identical meshes keep their id (content-hashed).
3. `python assets/voxel-armor/source/make_lua.py`, then sync ArmorMeshes.

A change to only offsets or sizes (the fitting rules) needs steps 0 and 3,
no upload.

To look at a suit in Studio without owning it, set a string attribute
`DebugArmor` = item name (`IronArmor`, `GoldHelmet`) on the player while playing.
