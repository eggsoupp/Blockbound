"""Writes the armour FBX bundles (run inside Blender, headless):

    blender -b --factory-startup --python assets/voxel-armor/source/bundle.py

Objects are named "<Suit>__<Piece>". Bundles go to assets/vfx-meshes/voxel
(the folder uploads are approved from). See ../README.md.
"""
import json
import os

ROOT = r"C:\Users\Elias\Documents\Blockbound\assets"
exec(open(os.path.join(ROOT, "voxel-meshes", "build_meshes.py"), encoding="utf-8").read())

BUNDLES = {
    "ArmorMeshesA": ["Leather", "Cloth", "Mage", "Iron", "Copper", "Tin", "Lead"],
    "ArmorMeshesB": ["Silver", "Bronze", "Gold", "Platinum", "Emerald", "Jade", "Mythril"],
    "ArmorMeshesC": ["Cobalt", "Frost", "Magma", "Crimson", "Corrupted", "Hallowed", "Void", "Cactus"],
}

report = {}
for bundle, suits in BUNDLES.items():
    stats = build_bundle("armor", suits, os.path.join(ROOT, "vfx-meshes", "voxel", bundle + ".fbx"))
    report[bundle] = {"meshes": len(stats), "tris": sum(v["tris"] for v in stats.values())}
    for suit in suits:
        report[suit] = sum(v["tris"] for k, v in stats.items() if k.startswith(suit + "__"))
print("ARMOR_BUNDLES " + json.dumps(report))
