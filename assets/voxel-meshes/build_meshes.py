"""
build_meshes.py  (run inside Blender)

Turns the voxel box data the village and wing builders read
(assets/voxel-village/roblox/data/*.lua, assets/wing-accessories/roblox/data/*.lua)
into FBX meshes with vertex colours, one object per union the Roblox builder
makes, so the unions can be swapped for MeshParts (which PreloadAsync can
wait for; unions it cannot).

  <Model>.fbx
    <Piece>         every non-glowing box of a piece (village: a data part)
    <Piece>Glow     village only: the part's glowing boxes, as BuildVillage
                    splits them (a part with only glowing boxes keeps its name)

Surfaces are greedy-meshed: hidden faces between voxels are dropped and
same-coloured coplanar faces merge into rectangles. Geometry is in studs,
in Roblox axes, converted to Blender's (-x, z, y): with the FBX exporter's
forward -Z / up Y that arrives in Roblox the right way round (checked by
uploading an asymmetric tile next to its union). Roblox recentres every mesh on its own
bounding box and the swap gives each MeshPart its union's CFrame and Size,
so only the shape matters, not where the mesh sits.

Usage, from Blender (MCP execute or the text editor):
  exec(open(r".../build_meshes.py").read())
  build(kind, name, out_dir)   # kind "village" | "wings" | "decor" | "armor"; returns stats
"""

import os
import re

import bpy

ROOT = r"C:\Users\Elias\Documents\Blockbound\assets"
SOURCES = {
    "village": (os.path.join(ROOT, "voxel-village", "roblox", "data"), 0.25),
    "wings": (os.path.join(ROOT, "wing-accessories", "roblox", "data"), 0.05),
    "decor": (os.path.join(ROOT, "voxel-decor", "roblox", "data"), 0.25),
    "armor": (os.path.join(ROOT, "voxel-armor", "roblox", "data"), 0.1),
}

BOX = re.compile(r"(-?\d+),(-?\d+),(-?\d+),(\d+),(\d+),(\d+),(\d+)")


def _boxes(text):
    return [tuple(int(v) for v in m) for m in BOX.findall(text)]


def parse(kind, name):
    """-> list of (pieceName, [(x,y,z,w,h,d,colourIndex)...]), colours [(r,g,b)]"""
    folder, voxel = SOURCES[kind]
    text = open(os.path.join(folder, name + ".lua"), encoding="utf-8").read()
    pieces = []
    if kind == "wings":
        colours = [tuple(int(c) for c in t.split(",")) for t in re.search(r'colors="([^"]*)"', text).group(1).split(";")]
        for m in re.finditer(r'\{name="([^"]+)",parent=[^,]*,pivot=\{[^}]*\},voxels=\d+,boxes="([^"]*)"', text):
            pieces.append((m.group(1), _boxes(m.group(2))))
        return pieces, colours, voxel

    if kind == "armor":
        # armor.py: colors="r,g,b;..."; pieces = { {name=..,part=..,offset={..},size={..},boxes=".."}, ... }
        colours = [tuple(int(c) for c in t.split(",")) for t in re.search(r'colors="([^"]*)"', text).group(1).split(";")]
        for m in re.finditer(r'\{name="([^"]+)",part="[^"]*",offset=\{[^}]*\},size=\{[^}]*\},boxes="([^"]*)"', text):
            pieces.append((m.group(1), _boxes(m.group(2))))
        size = re.search(r"voxel = ([0-9.]+)", text)
        return pieces, colours, (float(size.group(1)) if size else voxel)

    # Village: colours = { { r, g, b, glow }, ... }; parts = { { name = ..., boxes = "..." }, ... }
    block = re.search(r"colors = \{(.*?)\n\t\},", text, re.S).group(1)
    colours, glows = [], []
    for m in re.finditer(r"\{ (\d+), (\d+), (\d+), (true|false) \}", block):
        colours.append((int(m.group(1)), int(m.group(2)), int(m.group(3))))
        glows.append(m.group(4) == "true")
    for m in re.finditer(r'\{ name = "([^"]+)",.*?boxes = "([^"]*)"', text, re.S):
        part, boxes = m.group(1), _boxes(m.group(2))
        plain = [b for b in boxes if not glows[b[6] - 1]]
        glowing = [b for b in boxes if glows[b[6] - 1]]
        if kind == "decor":
            # BuildDecor keeps "<Part>Glow" even when the part has no plain boxes.
            if plain:
                pieces.append((part, plain))
            if glowing:
                pieces.append((part + "Glow", glowing))
        elif plain:
            pieces.append((part, plain))
            if glowing:
                pieces.append((part + "Glow", glowing))
        elif glowing:
            pieces.append((part, glowing))
    return pieces, colours, voxel


# The six face directions: (axis, sign).
DIRS = [(0, 1), (0, -1), (1, 1), (1, -1), (2, 1), (2, -1)]


def greedy(boxes):
    """-> list of quads (corners[4] in voxel units, colourIndex). Corners wind
    counter-clockwise seen from outside."""
    grid = {}
    for x, y, z, w, h, d, c in boxes:
        for i in range(x, x + w):
            for j in range(y, y + h):
                for k in range(z, z + d):
                    grid[(i, j, k)] = c
    quads = []
    for axis, sign in DIRS:
        u, v = [a for a in (0, 1, 2) if a != axis]
        # slice -> {(a, b): colour} of exposed faces
        slices = {}
        for cell, c in grid.items():
            n = list(cell)
            n[axis] += sign
            if tuple(n) in grid:
                continue
            slices.setdefault(cell[axis], {})[(cell[u], cell[v])] = c
        for layer, mask in slices.items():
            done = set()
            for (a, b) in sorted(mask):
                if (a, b) in done:
                    continue
                c = mask[(a, b)]
                width = 1
                while (a + width, b) in mask and (a + width, b) not in done and mask[(a + width, b)] == c:
                    width += 1
                height = 1
                while True:
                    row = [(a + t, b + height) for t in range(width)]
                    if all(p in mask and p not in done and mask[p] == c for p in row):
                        height += 1
                    else:
                        break
                for t in range(width):
                    for s in range(height):
                        done.add((a + t, b + s))
                plane = layer + (1 if sign > 0 else 0)

                def corner(pa, pb):
                    p = [0, 0, 0]
                    p[axis], p[u], p[v] = plane, pa, pb
                    return tuple(p)

                ring = [corner(a, b), corner(a + width, b), corner(a + width, b + height), corner(a, b + height)]
                # (u, v, axis) is right-handed for axis 0 and 2 (y,z,x / x,y,z)
                # and left-handed for axis 1 (x,z,y): flip to keep normals out.
                right_handed = axis != 1
                if (sign > 0) != right_handed:
                    ring.reverse()
                quads.append((ring, c))
    return quads


def _srgb_to_linear(c):
    c = c / 255.0
    return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4


def make_object(name, quads, colours, voxel, collection):
    verts, index, faces, face_cols = [], {}, [], []
    for ring, c in quads:
        face = []
        for (x, y, z) in ring:
            key = (x, y, z)
            if key not in index:
                index[key] = len(verts)
                # Roblox (x, y, z) -> Blender (-x, z, y), in studs. Measured:
                # (x, -z, y) came into Roblox turned 180 degrees about Y.
                verts.append((-x * voxel, z * voxel, y * voxel))
            face.append(index[key])
        faces.append(face)
        face_cols.append(colours[c - 1])
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(verts, [], faces)
    mesh.validate()
    attr = mesh.color_attributes.new(name="Col", type="BYTE_COLOR", domain="CORNER")
    for poly, rgb in zip(mesh.polygons, face_cols):
        # BYTE_COLOR stores sRGB bytes; the API takes linear floats.
        lin = (_srgb_to_linear(rgb[0]), _srgb_to_linear(rgb[1]), _srgb_to_linear(rgb[2]), 1.0)
        for li in poly.loop_indices:
            attr.data[li].color = lin
    mesh.color_attributes.active_color = attr
    obj = bpy.data.objects.new(name, mesh)
    collection.objects.link(obj)
    return obj, len(faces) * 2


def build_bundle(kind, names, path):
    """Every piece of every model in `names`, in one FBX, objects named
    "<Model>__<Piece>" (one upload gives every mesh an id). Returns
    { "<Model>__<Piece>": { tris, size } }."""
    scene = bpy.context.scene
    coll = bpy.data.collections.new("_vox_bundle")
    scene.collection.children.link(coll)
    stats, objects = {}, []
    try:
        for name in names:
            pieces, colours, voxel = parse(kind, name)
            for piece, boxes in pieces:
                key = name + "__" + piece
                obj, tris = make_object(key, greedy(boxes), colours, voxel, coll)
                objects.append(obj)
                xs = [b[0] for b in boxes] + [b[0] + b[3] for b in boxes]
                ys = [b[1] for b in boxes] + [b[1] + b[4] for b in boxes]
                zs = [b[2] for b in boxes] + [b[2] + b[5] for b in boxes]
                stats[key] = {
                    "tris": tris,
                    "size": [(max(xs) - min(xs)) * voxel, (max(ys) - min(ys)) * voxel, (max(zs) - min(zs)) * voxel],
                }
        bpy.ops.object.select_all(action="DESELECT")
        for obj in objects:
            obj.select_set(True)
        os.makedirs(os.path.dirname(path), exist_ok=True)
        bpy.ops.export_scene.fbx(
            filepath=path,
            use_selection=True,
            object_types={"MESH"},
            axis_forward="-Z",
            axis_up="Y",
            apply_unit_scale=True,
            mesh_smooth_type="FACE",
            colors_type="SRGB",
            prioritize_active_color=True,
            add_leaf_bones=False,
            bake_anim=False,
        )
    finally:
        for obj in objects:
            mesh = obj.data
            bpy.data.objects.remove(obj)
            bpy.data.meshes.remove(mesh)
        bpy.data.collections.remove(coll)
    return stats


def build(kind, name, out_dir):
    pieces, colours, voxel = parse(kind, name)
    scene = bpy.context.scene
    coll = bpy.data.collections.new("_vox_" + name)
    scene.collection.children.link(coll)
    stats = {}
    objects = []
    try:
        for piece, boxes in pieces:
            quads = greedy(boxes)
            obj, tris = make_object(piece, quads, colours, voxel, coll)
            objects.append(obj)
            # Size of the piece's box hull in studs, Roblox axes, to check
            # against the union it replaces.
            xs = [b[0] for b in boxes] + [b[0] + b[3] for b in boxes]
            ys = [b[1] for b in boxes] + [b[1] + b[4] for b in boxes]
            zs = [b[2] for b in boxes] + [b[2] + b[5] for b in boxes]
            stats[piece] = {
                "tris": tris,
                "size": [(max(xs) - min(xs)) * voxel, (max(ys) - min(ys)) * voxel, (max(zs) - min(zs)) * voxel],
            }
        bpy.ops.object.select_all(action="DESELECT")
        for obj in objects:
            obj.select_set(True)
        os.makedirs(out_dir, exist_ok=True)
        path = os.path.join(out_dir, name + ".fbx")
        bpy.ops.export_scene.fbx(
            filepath=path,
            use_selection=True,
            object_types={"MESH"},
            axis_forward="-Z",
            axis_up="Y",
            apply_unit_scale=True,
            mesh_smooth_type="FACE",
            colors_type="SRGB",
            prioritize_active_color=True,
            add_leaf_bones=False,
            bake_anim=False,
        )
    finally:
        for obj in objects:
            mesh = obj.data
            bpy.data.objects.remove(obj)
            bpy.data.meshes.remove(mesh)
        bpy.data.collections.remove(coll)
    return {"path": path, "pieces": stats}
