"""signature_data.py - the Signature suits (vox/Signature/*.vox) -> game data.

    "C:/Program Files/Blender Foundation/Blender 5.3/5.3/python/bin/python.exe" assets/voxel-armor/source/signature_data.py

Reads each suit's .vox (twelve objects named after the body part they cover,
placed by their stored transforms in one body frame) and writes, like
armor.py did for the first designs:

    roblox/data/<Suit>.lua      greedy boxes per piece, voxel 0.125 (build_meshes.py kind "armor")
    roblox/manifest.json        piece -> body part, offset, size

FRAME of the Signature scenes (signature_suits.py): one voxel = 0.125 studs,
MagicaVoxel x = the body's right, y = towards its front, z = up, z 0 = the
soles (Roblox y -2.875, see SOLE), x 0 = the centre seam. So
Roblox cell = (x, z, -1 - y) and stud = cell * 0.125, with y lifted by SOLE.
"""
import json
import os
import struct
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
sys.path.insert(0, HERE)
import armor  # noqa: E402  (PART_CENTRE, boxes_of)

VOX = 0.125
# The scenes' z 0 sits at Roblox y -2.875: then the hips (z 15 -> -1.0), the
# neck (z 31 -> 1.0) and the hands (z 15) meet the body's joints exactly.
SOLE = -2.875
SRC = os.path.join(ROOT, "vox", "Signature")

# Body part sizes (blocky R15, armor.PART_SIZE): a piece side lying on the
# body's own surface (within FLUSH) z-fights with the clothes under it, so
# that side moves out to CLEAR beyond the body. Sides the design keeps inside
# the body (the gap between the boots) or well outside it stay as drawn.
CLEAR = 0.03
FLUSH = 0.02
# The soles sit 0.125 below the scenes' z 0: the boots move down and the
# shins stretch down to meet them (MeshPart.Size scales the mesh).
DROP = {"Foot": (-0.125, 0.0), "LowerLeg": (-0.0625, 0.125)}  # (offset y, extra height)


def fit(part, offset, size):
    offset, size = list(offset), list(size)
    for kind, (dy, dh) in DROP.items():
        if part.endswith(kind):
            offset[1] += dy
            size[1] += dh
    body = armor.PART_SIZE[part]
    if part != "Head":
        for axis in (0, 2):
            lo, hi = offset[axis] - size[axis] / 2, offset[axis] + size[axis] / 2
            edge = body[axis] / 2
            if abs(hi - edge) <= FLUSH:
                hi = edge + CLEAR
            if abs(lo + edge) <= FLUSH:
                lo = -edge - CLEAR
            offset[axis], size[axis] = (lo + hi) / 2, hi - lo
    return tuple(round(v, 4) for v in offset), tuple(round(v, 4) for v in size)


def read(path):
    data = open(path, "rb").read()
    assert data[:4] == b"VOX "
    p = 20
    models, names, moves, palette = [], [], [], None
    size = None
    while p < len(data):
        tag = data[p:p + 4]
        n, _ = struct.unpack_from("<ii", data, p + 4)
        body = data[p + 12:p + 12 + n]
        p += 12 + n
        if tag == b"SIZE":
            size = struct.unpack("<iii", body)
        elif tag == b"XYZI":
            count = struct.unpack_from("<i", body)[0]
            cells = [tuple(body[4 + 4 * i:8 + 4 * i]) for i in range(count)]
            models.append((size, cells))
        elif tag == b"nTRN" and b"_name" in body:
            # node id, attribute dict {_name}, child, reserved, layer, frames, frame dict {_t}
            q = 4
            def read_dict(q):
                out = {}
                (k,) = struct.unpack_from("<i", body, q); q += 4
                for _ in range(k):
                    (a,) = struct.unpack_from("<i", body, q); q += 4
                    key = body[q:q + a].decode(); q += a
                    (b,) = struct.unpack_from("<i", body, q); q += 4
                    val = body[q:q + b].decode(); q += b
                    out[key] = val
                return out, q
            attrs, q = read_dict(q)
            q += 16
            frame, q = read_dict(q)
            names.append(attrs["_name"])
            moves.append(tuple(int(v) for v in frame["_t"].split()))
        elif tag == b"RGBA":
            palette = [tuple(body[4 * i:4 * i + 3]) for i in range(256)]
    assert len(models) == len(names) == 12, (path, len(models), len(names))
    pieces = {}
    for name, (size, cells), t in zip(names, models, moves):
        lo = [t[i] - size[i] // 2 for i in range(3)]
        pieces[name] = {(x + lo[0], y + lo[1], z + lo[2]): c for (x, y, z, c) in cells}
    return pieces, palette


def convert(name):
    pieces, palette = read(os.path.join(SRC, name + ".vox"))
    colours, index, out = [], {}, []
    for part in sorted(pieces):
        cells = {(x, z, -1 - y): palette[c - 1] for (x, y, z), c in pieces[part].items()}
        xs = [k[0] for k in cells]; ys = [k[1] for k in cells]; zs = [k[2] for k in cells]
        lo = (min(xs), min(ys), min(zs))
        hi = (max(xs) + 1, max(ys) + 1, max(zs) + 1)
        centre = ((lo[0] + hi[0]) / 2 * VOX, (lo[1] + hi[1]) / 2 * VOX + SOLE, (lo[2] + hi[2]) / 2 * VOX)
        pc = armor.PART_CENTRE[part]
        offset = tuple(round(centre[i] - pc[i], 4) for i in range(3))
        size = tuple(round((hi[i] - lo[i]) * VOX, 4) for i in range(3))
        # boxes stay as drawn; only where the mesh is put and how big it is change
        offset, size = fit(part, offset, size)
        boxes = []
        for (x, y, z, w, h, d, c) in armor.boxes_of(cells):
            if c not in index:
                index[c] = len(colours) + 1
                colours.append(c)
            boxes.append((x - lo[0], y - lo[1], z - lo[2], w, h, d, index[c]))
        out.append({"name": part, "part": part, "offset": offset, "size": size, "boxes": boxes,
                    "voxels": len(cells)})
    path = os.path.join(ROOT, "roblox", "data", name + ".lua")
    lines = [
        "-- Generated by assets/voxel-armor/source/signature_data.py from vox/Signature/%s.vox." % name,
        "-- Voxels of 0.125 studs, Roblox axes (+X right, +Y up, front -Z), box = x,y,z (min voxel",
        "-- from the piece's corner), w,h,d, colour index. offset = piece centre minus body part",
        "-- centre, studs, body at rest.",
        "return {",
        '\tname = "%s",' % name,
        "\tvoxel = %s," % VOX,
        '\tcolors="%s",' % ";".join("%d,%d,%d" % c for c in colours),
        "\tpieces = {",
    ]
    for p in out:
        lines.append('\t\t{name="%s",part="%s",offset={%s},size={%s},boxes="%s"},' % (
            p["name"], p["part"], ",".join("%g" % v for v in p["offset"]), ",".join("%g" % v for v in p["size"]),
            ";".join(",".join(str(v) for v in b) for b in p["boxes"])))
    lines += ["\t},", "}", ""]
    open(path, "w", encoding="utf-8", newline="\n").write("\n".join(lines))
    return {"family": "signature", "pieces": {p["name"]: {"part": p["part"], "offset": p["offset"],
            "size": p["size"], "voxels": p["voxels"], "boxes": len(p["boxes"])} for p in out}}


def main(names):
    manifest = {}
    for name in names:
        manifest[name] = convert(name)
        print("%-10s %5d voxels %4d boxes" % (name, sum(v["voxels"] for v in manifest[name]["pieces"].values()),
                                               sum(v["boxes"] for v in manifest[name]["pieces"].values())))
    with open(os.path.join(ROOT, "roblox", "manifest.json"), "w", encoding="utf-8", newline="\n") as f:
        json.dump(manifest, f, indent=1, sort_keys=True)


if __name__ == "__main__":
    main(sys.argv[1:] or sorted(n[:-4] for n in os.listdir(SRC) if n.endswith(".vox")))
