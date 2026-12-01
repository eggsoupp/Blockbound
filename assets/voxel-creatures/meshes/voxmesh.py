# Blender (background) voxel mesher for BlockBound creature rigs.
#   blender -b --factory-startup -P voxmesh.py -- <data.lua> <outdir> [cell=8]
# Reads a rig data file (assets/voxel-creatures/rigged/data or
# assets/voxel-enemies/roblox/data) and writes, in <outdir>:
#   <Name>.fbx           one mesh object per rig part, centred on itself, plus
#                        <Part>__glow<i> objects for glow colours (Neon)
#   <Name>_palette.png   one flat colour cell per palette entry
#   <Name>_mesh.json     per object: centre and size (studs, rig frame)
#   <Name>_layout.lua    what the Studio builder (../source/BuildMeshRig.lua)
#                        needs: parts, parents, pivots, centres, sizes, glows
# Only outward faces are kept, merged greedily per colour, so each part is a
# closed solid shell with no CSG. A child part also gets a hidden ball of the
# model's interior round its pivot (JOINT BALL): it stays inside the body at
# rest and fills the joint when the joint bends, so limbs never open a gap.
import bpy, bmesh, sys, re, json, os, math

argv = sys.argv[sys.argv.index("--") + 1:]
data_path, out_dir = argv[0], argv[1]
CELL = int(argv[2]) if len(argv) > 2 else 8
src = open(data_path, encoding="utf-8").read()

name = re.search(r'name = "([^"]+)"', src).group(1)
voxel = float(re.search(r'voxel = ([0-9.]+)', src).group(1))
colors, glow = [], []
for m in re.finditer(r'\{ "[^"]+", (\d+), (\d+), (\d+), (true|false) \}', src):
    colors.append((int(m.group(1)), int(m.group(2)), int(m.group(3))))
    glow.append(m.group(4) == "true")
parts = []
for m in re.finditer(r'\{ name = "([^"]+)", parent = (nil|"[^"]*"), pivot = \{ ([^}]*) \}, role = "([^"]*)",\s*boxes = "([^"]*)"', src):
    parent = None if m.group(2) == "nil" else m.group(2).strip('"')
    pivot = [float(v) for v in m.group(3).split(",")]
    parts.append({"name": m.group(1), "parent": parent, "pivot": pivot, "role": m.group(4), "boxes": m.group(5)})
assert parts, "no parts parsed"

GRID = 1
while GRID * GRID < len(colors):
    GRID *= 2
TEX = GRID * CELL

def uv_of(c):  # c is 1-based palette index
    i = c - 1
    cx, cy = i % GRID, i // GRID
    return ((cx + 0.5) / GRID, 1 - (cy + 0.5) / GRID)

# Palette image
img = bpy.data.images.new(name + "_palette", TEX, TEX, alpha=False)
px = [0.0] * (TEX * TEX * 4)
for i, (r, g, b) in enumerate(colors):
    cx, cy = i % GRID, i // GRID
    for yy in range(CELL):
        row = TEX - 1 - (cy * CELL + yy)
        for xx in range(CELL):
            k = (row * TEX + cx * CELL + xx) * 4
            px[k:k + 4] = [r / 255, g / 255, b / 255, 1.0]
img.pixels[:] = px
img.filepath_raw = os.path.join(out_dir, name + "_palette.png")
img.file_format = "PNG"
img.save()

for ob in list(bpy.data.objects):
    bpy.data.objects.remove(ob, do_unlink=True)
mat = bpy.data.materials.new(name + "_mat")

# Each merged face reaches EPS voxels past its edges, under its neighbours:
# greedy faces meet in T-junctions, which leave hairline cracks otherwise.
EPS = 0.03

# Roblox (x, y, z) -> Blender. Measured: the FBX export below (forward -Z,
# up Y) and the Roblox importer together turn Blender (x, y, z) into Roblox
# (-x, z, y), so this is its inverse.
def to_blender(x, y, z):
    return (-x, z, y)

DIRS = [(0, 1), (0, -1), (1, 1), (1, -1), (2, 1), (2, -1)]
NEIGH = [(1, 0, 0), (-1, 0, 0), (0, 1, 0), (0, -1, 0), (0, 0, 1), (0, 0, -1)]

# Voxels per part, and the whole model.
owned = {}
for p in parts:
    vox = {}
    for b in p["boxes"].split(";"):
        if not b:
            continue
        x, y, z, w, h, d, c = map(int, b.split(","))
        for i in range(x, x + w):
            for j in range(y, y + h):
                for k in range(z, z + d):
                    vox[(i, j, k)] = c
    owned[p["name"]] = vox
model = {}
for p in parts:
    model.update(owned[p["name"]])

def interior(v):
    return all((v[0] + d[0], v[1] + d[1], v[2] + d[2]) in model for d in NEIGH)

# Joint balls.
balls = {}
for p in parts:
    if not p["parent"]:
        continue
    px_, py_, pz_ = p["pivot"]
    nearest = 99.0
    reach = 14
    for i in range(int(math.floor(px_ - reach)), int(math.ceil(px_ + reach)) + 1):
        for j in range(int(math.floor(py_ - reach)), int(math.ceil(py_ + reach)) + 1):
            for k in range(int(math.floor(pz_ - reach)), int(math.ceil(pz_ + reach)) + 1):
                if (i, j, k) not in model:
                    dd = math.sqrt((i - px_) ** 2 + (j - py_) ** 2 + (k - pz_) ** 2)
                    if dd < nearest:
                        nearest = dd
    radius = nearest - 1.2
    added = 0
    if radius >= 0.9:
        vox = owned[p["name"]]
        r = int(math.ceil(radius))
        for i in range(int(round(px_)) - r, int(round(px_)) + r + 1):
            for j in range(int(round(py_)) - r, int(round(py_)) + r + 1):
                for k in range(int(round(pz_)) - r, int(round(pz_)) + r + 1):
                    v = (i, j, k)
                    if v in model and v not in vox and (i - px_) ** 2 + (j - py_) ** 2 + (k - pz_) ** 2 <= radius * radius and interior(v):
                        vox[v] = model[v]
                        added += 1
    balls[p["name"]] = {"radius": round(radius, 2), "voxels": added}

def greedy(vox, pick):
    """Outward faces of `vox` whose voxel colour passes `pick`, merged per
    colour: [(corners, axis, sign, colour)]."""
    quads = []
    for axis, sign in DIRS:
        ua, va = [a for a in range(3) if a != axis]
        slices = {}
        for p, c in vox.items():
            if not pick(c):
                continue
            q = list(p)
            q[axis] += sign
            if tuple(q) in vox:
                continue
            slices.setdefault(p[axis], {})[(p[ua], p[va])] = c
        for k, cells in slices.items():
            done = set()
            for (u, v) in sorted(cells):
                if (u, v) in done:
                    continue
                c = cells[(u, v)]
                u1 = u
                while (u1 + 1, v) in cells and (u1 + 1, v) not in done and cells[(u1 + 1, v)] == c:
                    u1 += 1
                v1 = v
                while True:
                    nv = v1 + 1
                    if all((uu, nv) in cells and (uu, nv) not in done and cells[(uu, nv)] == c for uu in range(u, u1 + 1)):
                        v1 = nv
                    else:
                        break
                for uu in range(u, u1 + 1):
                    for vv in range(v, v1 + 1):
                        done.add((uu, vv))
                plane = k + 0.5 * sign
                corners = []
                for (cu, cv) in ((u - 0.5 - EPS, v - 0.5 - EPS), (u1 + 0.5 + EPS, v - 0.5 - EPS), (u1 + 0.5 + EPS, v1 + 0.5 + EPS), (u - 0.5 - EPS, v1 + 0.5 + EPS)):
                    pt = [0, 0, 0]
                    pt[axis], pt[ua], pt[va] = plane, cu, cv
                    corners.append(pt)
                quads.append((corners, axis, sign, c))
    return quads

def emit(obname, quads):
    """Mesh object from quads, centred on its own bounds. Returns centre and
    size in studs (rig frame), or None for no quads."""
    if not quads:
        return None
    lo = [1e9, 1e9, 1e9]
    hi = [-1e9, -1e9, -1e9]
    for corners, _, _, _ in quads:
        for pt in corners:
            for a in range(3):
                lo[a] = min(lo[a], pt[a])
                hi[a] = max(hi[a], pt[a])
    ctr = [(lo[a] + hi[a]) / 2 for a in range(3)]
    me = bpy.data.meshes.new(obname)
    bm = bmesh.new()
    uvl = bm.loops.layers.uv.new("UVMap")
    for corners, axis, sign, c in quads:
        bl = [to_blender((pt[0] - ctr[0]) * voxel, (pt[1] - ctr[1]) * voxel, (pt[2] - ctr[2]) * voxel) for pt in corners]
        want = [0, 0, 0]
        want[axis] = sign
        wb = to_blender(*want)
        e1 = [bl[1][i] - bl[0][i] for i in range(3)]
        e2 = [bl[2][i] - bl[0][i] for i in range(3)]
        n = (e1[1] * e2[2] - e1[2] * e2[1], e1[2] * e2[0] - e1[0] * e2[2], e1[0] * e2[1] - e1[1] * e2[0])
        if n[0] * wb[0] + n[1] * wb[1] + n[2] * wb[2] < 0:
            bl.reverse()
        f = bm.faces.new([bm.verts.new(v) for v in bl])
        f.smooth = False
        uv = uv_of(c)
        for loop in f.loops:
            loop[uvl].uv = uv
    bm.to_mesh(me)
    bm.free()
    me.materials.append(mat)
    ob = bpy.data.objects.new(obname, me)
    bpy.context.scene.collection.objects.link(ob)
    return {"centre": [ctr[a] * voxel for a in range(3)], "size": [(hi[a] - lo[a]) * voxel for a in range(3)], "tris": len(quads) * 2}

stats = {}
layout = []
for p in parts:
    vox = owned[p["name"]]
    main = emit(p["name"], greedy(vox, lambda c: not glow[c - 1]))
    glows = []
    for ci in sorted(set(c for c in vox.values() if glow[c - 1])):
        g = emit("%s__glow%d" % (p["name"], ci), greedy(vox, lambda c, ci=ci: c == ci))
        if g:
            g["colour"] = colors[ci - 1]
            g["name"] = "%s__glow%d" % (p["name"], ci)
            glows.append(g)
    stats[p["name"]] = {"main": main, "glows": glows, "ball": balls.get(p["name"])}
    layout.append((p, main, glows))

fbx_path = os.path.join(out_dir, name + ".fbx")
bpy.ops.export_scene.fbx(filepath=fbx_path, use_selection=False, axis_forward="-Z", axis_up="Y",
    mesh_smooth_type="FACE", add_leaf_bones=False, bake_anim=False, path_mode="STRIP")
json.dump({"name": name, "voxel": voxel, "palette": TEX, "grid": GRID, "parts": stats},
    open(os.path.join(out_dir, name + "_mesh.json"), "w"), indent=1)

def v3(v):
    return "Vector3.new(%.4f, %.4f, %.4f)" % tuple(v)
lines = ["-- Generated by voxmesh.py from %s. Studs at design scale (rig frame:" % os.path.basename(data_path),
         "-- +X right, +Y up, front -Z, floor at y = -voxel/2). For BuildMeshRig.lua.",
         "return {", '\tname = "%s",' % name, "\tvoxel = %s," % voxel, "\tparts = {"]
for p, main, glows in layout:
    piv = [c * voxel for c in p["pivot"]]
    par = 'nil' if not p["parent"] else '"%s"' % p["parent"]
    g = ", ".join('{ name = "%s", colour = Color3.fromRGB(%d, %d, %d), centre = %s, size = %s }' % (x["name"], *x["colour"], v3(x["centre"]), v3(x["size"])) for x in glows)
    if main:
        lines.append('\t\t{ name = "%s", parent = %s, pivot = %s, role = "%s", centre = %s, size = %s, glows = { %s } },'
            % (p["name"], par, v3(piv), p["role"].replace('"', "'"), v3(main["centre"]), v3(main["size"]), g))
    else:
        lines.append('\t\t{ name = "%s", parent = %s, pivot = %s, role = "%s", glows = { %s } },'
            % (p["name"], par, v3(piv), p["role"].replace('"', "'"), g))
lines += ["\t},", "}", ""]
open(os.path.join(out_dir, name + "_layout.lua"), "w").write("\n".join(lines))
total = sum((s["main"]["tris"] if s["main"] else 0) + sum(g["tris"] for g in s["glows"]) for s in stats.values())
print("VOXMESH", name, "tris", total, "max", max((s["main"]["tris"] if s["main"] else 0) for s in stats.values()),
      "balls", json.dumps({k: v["ball"] for k, v in stats.items() if v["ball"]}))
