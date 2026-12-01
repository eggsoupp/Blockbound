"""
armor.py - the worn armour suits, as voxels.

Plain Python 3 (no Blender needed). Run from the repository root:

    "C:/Program Files/Blender Foundation/Blender 5.3/5.3/python/bin/python.exe" assets/voxel-armor/source/armor.py

Writes, for every suit in SUITS:

    assets/voxel-armor/vox/<Suit>.vox          the suit on an invisible mannequin, one object per piece
    assets/voxel-armor/roblox/data/<Suit>.lua  greedy boxes per piece (build_meshes.py kind "armor")
    assets/voxel-armor/roblox/manifest.json    piece -> body part, offset, size (merged with mesh ids
                                               by make_lua.py into Shared/Armor/ArmorMeshes.lua)

FRAME. Voxels of 0.1 studs on the blocky R15 body (every player is forced to
it: ServerScriptService/AvatarStyle). Roblox axes: +X is the body's right, +Y
up, the body faces -Z. Each body region has its own grid, centred on the limb
axis so the 1-stud limbs are exactly cells -5..4:

    head   origin = head centre               Head
    torso  origin = UpperTorso centre         UpperTorso (y >= -8), LowerTorso (y <= -9)
    arm    origin = elbow joint (right arm)   RightUpperArm (y >= 0), RightLowerArm (-8..-1), RightHand (<= -9)
    leg    origin = knee joint (right leg)    RightUpperLeg (y >= 0), RightLowerLeg (-9..-1), RightFoot (<= -10)

The designs draw the shin ten rows (-10..-1) and the boot -13..-11; trim_legs
drops the plain row -5, so the built shin is nine rows and the sole sits on
the foot's sole.

Left pieces are the right ones mirrored (x -> -1 - x). Pieces are solid: the
body part is inside the voxels, so only the outside is meshed. Only the helmet
is a shell, so the face shows through its opening.

A piece's offset is its box centre minus its body part's centre, in studs, with
the body at rest; ArmorWear welds the MeshPart there.

FAMILIES. Four designs, every material is one of them with its own colours:
    soft     Leather, Cloth, Mage       cap or hood, jerkin, bracers, boots
    plate    Iron, Copper, Tin, Lead, Silver, Bronze
    ornate   Gold, Platinum, Emerald, Jade         crowned open helm, sunburst
    exotic   Mythril, Cobalt, Frost, Magma, Crimson, Corrupted, Hallowed, Void
             winged T-visor helm, chevron, spiked pauldrons

Every suit is checked for symmetry (each left piece is the mirror of its right
one by construction; the helmet, chest and belt are checked against their own
mirror) and every piece must cover its body part.
"""

import json
import os
import struct
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)  # assets/voxel-armor
VOX = 0.1

# Rest pose of the blocky R15 body, root-relative studs: the body a player
# spawns with when its appearance is not loaded (AvatarStyle), measured in
# Studio by chaining its rig attachments (2026-11-29).
PART_CENTRE = {
    "Head": (0.0, 1.586, 0.0),
    "UpperTorso": (0.0, 0.200, 0.0),
    "LowerTorso": (0.0, -0.800, 0.0),
    "RightUpperArm": (1.5, 0.369, 0.0),
    "RightLowerArm": (1.5, -0.224, 0.0),
    "RightHand": (1.5, -0.850, 0.0),
    "RightUpperLeg": (0.5, -1.421, 0.0),
    "RightLowerLeg": (0.5, -2.201, 0.0),
    "RightFoot": (0.5, -2.850, 0.0),
}
PART_SIZE = {
    "Head": (1.196, 1.203, 1.198),
    "UpperTorso": (2.0, 1.6, 1.0),
    "LowerTorso": (2.0, 0.4, 1.0),
    "RightUpperArm": (1.0, 1.169, 1.0),
    "RightLowerArm": (1.0, 1.052, 1.0),
    "RightHand": (1.0, 0.3, 1.0),
    "RightUpperLeg": (1.0, 1.217, 1.0),
    "RightLowerLeg": (1.0, 1.193, 1.0),
    "RightFoot": (1.0, 0.3, 1.0),
}
for _name in list(PART_CENTRE):
    if _name.startswith("Right"):
        _left = "Left" + _name[5:]
        _c = PART_CENTRE[_name]
        PART_CENTRE[_left] = (-_c[0], _c[1], _c[2])
        PART_SIZE[_left] = PART_SIZE[_name]

REGION_ORIGIN = {
    "head": (0.0, 1.586, 0.0),     # head centre
    "torso": (0.0, 0.200, 0.0),    # UpperTorso centre; waist at -0.8
    "arm": (1.5, 0.035, 0.0),      # elbow; wrist at -0.76
    "leg": (0.5, -1.822, 0.0),     # knee; ankle at -0.93, sole at -1.18
}


def split(region, y):
    """Body part (right side) that owns a cell at grid row y of a region."""
    if region == "head":
        return "Head"
    if region == "torso":
        return "UpperTorso" if y >= -8 else "LowerTorso"
    if region == "arm":
        return "RightUpperArm" if y >= 0 else ("RightLowerArm" if y >= -8 else "RightHand")
    if region == "leg":
        return "RightUpperLeg" if y >= 0 else ("RightLowerLeg" if y >= -9 else "RightFoot")
    raise ValueError(region)


# --------------------------------------------------------------------------
# Grid

class Grid:
    def __init__(self):
        self.cells = {}

    def box(self, x0, x1, y0, y1, z0, z1, c):
        for x in range(min(x0, x1), max(x0, x1) + 1):
            for y in range(min(y0, y1), max(y0, y1) + 1):
                for z in range(min(z0, z1), max(z0, z1) + 1):
                    self.cells[(x, y, z)] = c

    def clear(self, x0, x1, y0, y1, z0, z1):
        for x in range(min(x0, x1), max(x0, x1) + 1):
            for y in range(min(y0, y1), max(y0, y1) + 1):
                for z in range(min(z0, z1), max(z0, z1) + 1):
                    self.cells.pop((x, y, z), None)

    def set(self, x, y, z, c):
        self.cells[(x, y, z)] = c

    def paint(self, x0, x1, y0, y1, z0, z1, c):
        """Recolour cells that exist; never adds."""
        for x in range(min(x0, x1), max(x0, x1) + 1):
            for y in range(min(y0, y1), max(y0, y1) + 1):
                for z in range(min(z0, z1), max(z0, z1) + 1):
                    if (x, y, z) in self.cells:
                        self.cells[(x, y, z)] = c

    def has(self, x, y, z):
        return (x, y, z) in self.cells

    def mirror_both(self, fn):
        """Run fn(sx) for sx = +1 and -1 where sx flips x about the centre line
        (x -> -1 - x). For symmetric details on centred pieces."""
        fn(lambda x: x)
        fn(lambda x: -1 - x)


def shell(g, x0, x1, y0, y1, z0, z1, c, hollow=None):
    g.box(x0, x1, y0, y1, z0, z1, c)
    if hollow:
        g.clear(*hollow)


# --------------------------------------------------------------------------
# Shared pieces of every design. `p` is the palette dict of colour keys.

def helm_base(g, c, low=-6):
    """Helmet shell: cells -7..6 around a -6..5 cavity open at the neck, top
    corners rounded."""
    g.box(-7, 6, low, 6, -7, 6, c)
    g.clear(-6, 5, low - 1, 5, -6, 5)
    for x in (-7, 6):
        for z in (-7, 6):
            g.clear(x, x, 6, 6, z, z)


def torso_block(g, c):
    g.box(-10, 9, -8, 8, -6, 5, c)  # UpperTorso
    # rounded shoulders
    for x in (-10, 9):
        for z in (-6, 5):
            g.clear(x, x, 8, 8, z, z)


def belt_block(g, c):
    g.box(-10, 9, -13, -9, -6, 5, c)


def collar(g, c, high=9):
    """A ring round the neck on top of the chest."""
    for y in range(9, high + 1):
        for x in range(-7, 7):
            for z in (-6, 5):
                g.set(x, y, z, c)
        for z in range(-6, 6):
            for x in (-7, 6):
                g.set(x, y, z, c)


def line(g, a, b, z, c, thick=1):
    """A pixel line on the plane z from a=(x,y) to b=(x,y), drawn thick rows down."""
    (x0, y0), (x1, y1) = a, b
    n = max(abs(x1 - x0), abs(y1 - y0))
    for i in range(n + 1):
        t = i / n if n else 0
        x = round(x0 + (x1 - x0) * t)
        y = round(y0 + (y1 - y0) * t)
        for k in range(thick):
            g.set(x, y - k, z, c)


# --------------------------------------------------------------------------
# SOFT: leather jerkin over linen, cap or hood, laced bracers, boots.

def soft(p, hood=False):
    head, torso, arm, leg = Grid(), Grid(), Grid(), Grid()

    # Helmet: a cap (Leather / Cloth) or a deep hood (Mage).
    if hood:
        helm_base(head, p["base"], low=-6)
        # face opening: the whole front below the brow
        head.clear(-5, 4, -7, 2, -7, -7)
        head.clear(-6, 5, -7, -5, -7, -7)
        # hood drapes: sides and back to the bottom, front edge rolled
        head.paint(-6, 5, 3, 3, -7, -7, p["shade"])
        for y in range(-6, 3):
            head.paint(-7, -7, y, y, -7, -6, p["shade"])
            head.paint(6, 6, y, y, -7, -6, p["shade"])
        # the point of the hood falls back
        head.box(-3, 2, 7, 7, -4, 5, p["base"])
        head.box(-2, 1, 8, 8, -1, 6, p["base"])
        head.box(-1, 0, 7, 8, 7, 7, p["base"])
        head.box(-1, 0, 5, 6, 8, 8, p["shade"])
        # trim and a gem at the brow
        head.paint(-7, 6, 4, 4, -7, -7, p["strap"])
        head.box(-1, 0, 4, 4, -8, -8, p["gem"])
    else:
        helm_base(head, p["base"], low=-2)
        # front: only the forehead
        head.clear(-6, 5, -3, 1, -7, -7)
        # cheeks open towards the face
        head.clear(-7, -7, -3, 0, -7, -5)
        head.clear(6, 6, -3, 0, -7, -5)
        # back of the cap goes lower
        head.box(-7, 6, -5, -3, 6, 6, p["base"])
        head.box(-7, -7, -5, -3, 2, 5, p["base"])
        head.box(6, 6, -5, -3, 2, 5, p["base"])
        # ear flaps with ties
        head.box(-7, -7, -5, -3, -3, 0, p["shade"])
        head.box(6, 6, -5, -3, -3, 0, p["shade"])
        head.box(-7, -7, -6, -6, -2, -1, p["strap"])
        head.box(6, 6, -6, -6, -2, -1, p["strap"])
        # brow band all round with stitches
        for x in range(-7, 7):
            for z in range(-7, 7):
                if head.has(x, 2, z):
                    head.set(x, 2, z, p["shade"])
        for x in (-6, -4, -2, 1, 3, 5):
            head.paint(x, x, 2, 2, -7, -7, p["light"])
        # top seam
        head.paint(-1, 0, 6, 6, -6, 5, p["shade"])
        head.paint(-1, 0, 3, 6, -7, -7, p["shade"])
        head.paint(-1, 0, 3, 6, 6, 6, p["shade"])

    # Chest: jerkin, laced front, bandolier with a buckle.
    torso_block(torso, p["base"])
    torso.paint(-10, 9, -8, -8, -6, 5, p["shade"])  # hem
    for y in range(-7, 8):
        # laces: a cross bar every other row over the dark seam
        torso.set(-1, y, -6, p["strap"] if y % 2 == 0 else p["shade"])
        torso.set(0, y, -6, p["strap"] if y % 2 == 0 else p["shade"])
        if y % 2 == 0:
            torso.set(-2, y, -6, p["light"])
            torso.set(1, y, -6, p["light"])
    # side panels a touch lighter
    torso.paint(-10, -10, -7, 7, -5, 4, p["light"])
    torso.paint(9, 9, -7, 7, -5, 4, p["light"])
    # shoulder seams
    torso.paint(-10, -6, 8, 8, -6, 5, p["shade"])
    torso.paint(5, 9, 8, 8, -6, 5, p["shade"])
    collar(torso, p["shade"])
    # harness crossing the back, ring in the middle
    line(torso, (-9, 7), (8, -6), 6, p["strap"], thick=2)
    line(torso, (8, 7), (-9, -6), 6, p["strap"], thick=2)
    torso.box(-2, 1, 0, 1, 6, 6, p["metal"])
    torso.box(-1, 0, 0, 1, 6, 6, p["strapDark"])
    # belt on the lower torso
    belt_block(torso, p["cloth2"])
    torso.box(-10, 9, -10, -9, -7, 6, p["strap"])
    torso.box(-2, 1, -11, -8, -8, -7, p["metal"])
    torso.box(-1, 0, -10, -9, -8, -8, p["strapDark"])
    # pouches, both sides (keeps it symmetric)
    for x0, x1 in ((4, 7), (-8, -5)):
        torso.box(x0, x1, -13, -11, -7, -7, p["strapDark"])
        torso.box(x0, x1, -11, -11, -8, -8, p["strap"])

    # Arm: small shoulder pad over a linen sleeve, laced bracer, glove.
    arm.box(-6, 5, 0, 5, -6, 5, p["cloth"])                 # sleeve
    arm.box(-6, 6, 6, 9, -6, 5, p["base"])                  # pad
    arm.paint(-6, 6, 6, 6, -6, 5, p["shade"])
    arm.clear(6, 6, 9, 9, -6, 5)
    arm.box(-5, 5, 10, 10, -5, 4, p["base"])
    arm.box(-6, 5, -1, -1, -6, 5, p["cloth"])               # sleeve end
    arm.box(-6, 5, -8, -2, -6, 5, p["base"])                # bracer
    arm.paint(-6, 5, -2, -2, -6, 5, p["shade"])
    arm.paint(-6, 5, -8, -8, -6, 5, p["shade"])
    for y in range(-7, -2):                                 # lacing, outside
        arm.set(5, y, -1 if y % 2 else 0, p["strap"])
        arm.set(5, y, 0 if y % 2 else -1, p["light"])
    arm.box(-6, 5, -11, -9, -6, 5, p["strapDark"])          # glove
    arm.paint(-6, 5, -9, -9, -6, 5, p["strap"])

    # Leg: leggings, boots with folded cuffs.
    leg.box(-6, 5, 0, 9, -6, 5, p["cloth2"])
    leg.paint(-6, -6, 0, 9, -1, 0, p["shade"])  # side seam (inside)
    leg.paint(5, 5, 0, 9, -1, 0, p["shade"])
    leg.box(-3, 2, 1, 3, -7, -7, p["base"])     # knee patch
    leg.box(-6, 5, -1, -1, -6, 5, p["cloth2"])
    leg.box(-6, 5, -10, -4, -6, 5, p["base"])   # boot shaft
    leg.box(-7, 6, -3, -2, -7, 6, p["light"])   # cuff
    leg.box(-6, 5, -13, -11, -8, 5, p["base"])  # boot
    leg.paint(-6, 5, -13, -13, -8, 5, p["strapDark"])
    leg.clear(-6, 5, -11, -11, -8, -8)
    leg.paint(-6, 5, -11, -11, -7, -7, p["shade"])
    return head, torso, arm, leg


# --------------------------------------------------------------------------
# PLATE: nasal helm, breastplate with ridge, layered pauldrons, poleyns.

def plate_pauldron(g, p, top=11):
    g.box(-6, 7, 4, top - 3, -7, 6, p["base"])
    g.box(-6, 7, top - 2, top - 2, -6, 5, p["base"])
    g.box(-5, 6, top - 1, top - 1, -6, 5, p["base"])
    g.box(-4, 5, top, top, -5, 4, p["base"])
    g.paint(-6, 7, 4, 4, -7, 6, p["light"])      # rim
    g.paint(-6, 7, 6, 6, -7, 6, p["shade"])      # lames
    g.paint(-6, 7, top - 3, top - 3, -7, 6, p["shade"])
    g.paint(7, 7, 5, 5, -1, 0, p["light"])        # rivets
    g.paint(7, 7, top - 2, top - 2, -4, -3, p["light"])
    g.paint(7, 7, top - 2, top - 2, 2, 3, p["light"])


def plate(p):
    head, torso, arm, leg = Grid(), Grid(), Grid(), Grid()

    # Helmet: rounded kettle with a nasal, cheek plates and a mail drape.
    helm_base(head, p["base"])
    head.box(-6, 5, 7, 7, -6, 5, p["base"])
    head.clear(-6, -6, 7, 7, -6, -6)
    head.clear(5, 5, 7, 7, -6, -6)
    head.clear(-6, -6, 7, 7, 5, 5)
    head.clear(5, 5, 7, 7, 5, 5)
    head.box(-4, 3, 8, 8, -4, 3, p["base"])
    head.box(-1, 0, 7, 9, -7, 6, p["light"])     # crest ridge
    head.clear(-1, 0, 9, 9, -7, -5)
    head.clear(-1, 0, 9, 9, 4, 6)
    head.clear(-4, 3, -6, 1, -7, -7)             # face
    head.box(-1, 0, -3, 1, -7, -7, p["light"])   # nasal
    head.box(-1, 0, -3, -3, -8, -8, p["light"])
    for x in range(-7, 7):                       # brow band with rivets
        for z in range(-7, 7):
            if head.has(x, 2, z):
                head.set(x, 2, z, p["shade"])
    head.box(-7, 6, 2, 2, -8, -8, p["shade"])
    head.clear(-1, 0, 2, 2, -8, -8)
    head.box(-1, 0, 2, 2, -8, -8, p["light"])
    for x in (-6, -3, 2, 5):
        head.paint(x, x, 2, 2, -8, -8, p["light"])
    head.box(-6, 5, -7, -7, 6, 6, p["mail"])      # aventail at the back
    head.box(-7, -7, -7, -7, 0, 6, p["mail"])
    head.box(6, 6, -7, -7, 0, 6, p["mail"])
    head.paint(-7, 6, -6, -6, -7, 6, p["shade"])  # bottom edge

    # Chest: plate with a front ridge, lames and a gorget.
    torso_block(torso, p["base"])
    torso.box(-7, 6, -6, 7, -7, -7, p["base"])    # breastplate swell
    torso.clear(-7, -7, 6, 7, -7, -7)
    torso.clear(6, 6, 6, 7, -7, -7)
    torso.box(-1, 0, -6, 7, -8, -8, p["light"])   # ridge
    torso.clear(-1, 0, 7, 7, -8, -8)
    torso.paint(-10, 9, -6, -6, -7, 5, p["shade"])  # lames
    torso.paint(-10, 9, -8, -8, -7, 5, p["shade"])
    torso.paint(-7, 6, 7, 7, -7, -7, p["light"])   # top edge of the swell
    torso.box(-1, 0, -6, 7, 6, 6, p["shade"])      # back spine plate
    for x in (-9, 8):                              # shoulder rivets
        torso.paint(x, x, 7, 7, -6, -6, p["light"])
        torso.paint(x, x, 7, 7, 5, 5, p["light"])
    collar(torso, p["light"], high=10)
    belt_block(torso, p["base"])                   # fauld
    torso.paint(-10, 9, -11, -11, -6, 5, p["shade"])
    torso.paint(-10, 9, -13, -13, -6, 5, p["light"])
    torso.box(-10, 9, -9, -9, -7, 6, p["strap"])
    torso.box(-2, 1, -10, -8, -8, -7, p["metal"])
    torso.box(-1, 0, -9, -9, -8, -8, p["strapDark"])

    # Arm: pauldron, rerebrace, couter, vambrace, gauntlet.
    plate_pauldron(arm, p)
    arm.box(-6, 5, 0, 3, -6, 5, p["base"])
    arm.paint(-6, 5, 2, 2, -6, 5, p["shade"])
    arm.box(-6, 5, -8, -1, -6, 5, p["base"])
    arm.box(-3, 2, -2, 0, 6, 6, p["light"])        # couter (elbow, back)
    arm.box(-2, 1, -1, -1, 7, 7, p["light"])
    arm.paint(5, 5, -7, -2, -1, 0, p["light"])      # ridge outside
    arm.paint(-6, 5, -8, -8, -6, 5, p["shade"])
    arm.box(-6, 5, -11, -9, -6, 5, p["base"])      # gauntlet
    arm.box(-7, 6, -9, -9, -7, 6, p["shade"])      # cuff flare
    for x in (-5, -3, -1, 1, 3):
        arm.paint(x, x, -11, -11, -6, -6, p["shade"])
    arm.paint(-6, 5, -10, -10, -6, -6, p["light"])  # knuckles

    # Leg: cuisse, poleyn, greave, sabaton.
    leg.box(-6, 5, 0, 9, -6, 5, p["base"])
    leg.paint(-6, 5, 6, 6, -6, 5, p["shade"])
    leg.paint(-6, 5, 9, 9, -6, 5, p["mail"])        # mail at the hip
    leg.box(-3, 2, 0, 2, -7, -7, p["light"])        # poleyn
    leg.box(-2, 1, 1, 1, -8, -8, p["light"])
    leg.box(-6, 5, -10, -1, -6, 5, p["base"])
    leg.box(-1, 0, -9, -2, -7, -7, p["light"])       # shin ridge
    leg.paint(-6, 5, -10, -10, -6, 5, p["shade"])
    leg.box(-6, 5, -13, -11, -8, 5, p["base"])
    leg.paint(-6, 5, -13, -13, -8, 5, p["dark"])
    leg.clear(-6, 5, -11, -11, -8, -8)
    leg.paint(-6, 5, -12, -12, -8, -8, p["shade"])
    leg.paint(-6, 5, -11, -11, -7, -7, p["shade"])
    return head, torso, arm, leg


# --------------------------------------------------------------------------
# ORNATE: plate made grand. Crowned open helm, plume, sunburst, gems, trim.

def ornate(p):
    head, torso, arm, leg = plate(p)

    # Helmet: no nasal, a wide open face, crown, plume, trim band with gem.
    head.clear(-1, 0, -3, 1, -7, -8)
    head.clear(-4, 3, -6, 2, -7, -8)
    head.clear(-1, 0, 7, 9, -7, 6)                     # no crest
    head.box(-4, 3, 8, 8, -4, 3, p["base"])
    for x in range(-7, 7):                             # trim band
        for z in range(-8, 7):
            if head.has(x, 3, z):
                head.set(x, 3, z, p["trim"])
    head.paint(-7, 6, 2, 2, -8, 6, p["base"])
    head.clear(-7, 6, 2, 2, -8, -8)
    for x in range(-7, 7):                             # crown ring
        for z in (-7, 6):
            head.set(x, 7, z, p["trim"])
    for z in range(-7, 7):
        for x in (-7, 6):
            head.set(x, 7, z, p["trim"])
    for x, z in ((-7, -7), (6, -7), (-7, 6), (6, 6), (-7, -1), (6, -1), (-7, 0), (6, 0), (-1, 6), (0, 6)):
        head.set(x, 8, z, p["trim"])
    head.box(-2, 1, 8, 8, -7, -7, p["trim"])
    head.box(-1, 0, 9, 9, -7, -7, p["trim"])
    head.box(-1, 0, 8, 8, -8, -8, p["gem"])
    head.box(-1, 0, 4, 5, -8, -8, p["gem"])           # brow gem
    head.box(-2, 1, 4, 4, -8, -8, p["trim"])
    head.box(-1, 0, 4, 5, -8, -8, p["gem"])
    head.box(-1, 0, 9, 11, 0, 3, p["cloth"])           # plume
    head.box(-1, 0, 10, 12, 4, 5, p["cloth"])
    head.box(-1, 0, 9, 11, 6, 6, p["cloth"])
    head.box(-1, 0, 7, 9, 7, 7, p["cloth"])
    head.box(-1, 0, 12, 12, 1, 3, p["clothLight"])
    head.paint(-7, 6, -6, -6, -7, 6, p["trim"])        # lower edge trim
    head.paint(-6, 5, -7, -7, 6, 6, p["trim"])

    # Chest: trim borders and a sunburst round a gem.
    torso.paint(-1, 0, -6, 7, -8, -8, p["base"])
    torso.clear(-1, 0, -6, 7, -8, -8)
    torso.paint(-7, 6, -6, -6, -7, -7, p["trim"])
    torso.paint(-7, 6, 7, 7, -7, -7, p["trim"])
    torso.paint(-7, -7, -6, 7, -7, -7, p["trim"])
    torso.paint(6, 6, -6, 7, -7, -7, p["trim"])
    torso.box(-1, 0, 1, 2, -8, -8, p["gem"])
    torso.box(-2, 1, 0, 0, -8, -8, p["trim"])
    torso.box(-2, 1, 3, 3, -8, -8, p["trim"])
    torso.box(-2, -2, 1, 2, -8, -8, p["trim"])
    torso.box(1, 1, 1, 2, -8, -8, p["trim"])
    rays = [(x, y) for x in (-1, 0) for y in (5, 6, -2, -3)]
    rays += [(x, y) for x in (3, 4) for y in (1, 2)]
    rays += [(3, 4), (4, 5), (3, -1), (4, -2)]
    for (x, y) in rays:
        torso.paint(x, x, y, y, -7, -7, p["light"])
        torso.paint(-1 - x, -1 - x, y, y, -7, -7, p["light"])
    torso.paint(-10, 9, -8, -8, -7, 5, p["trim"])
    collar(torso, p["trim"], high=10)
    torso.paint(-10, 9, -9, -9, -7, 6, p["cloth"])     # sash belt
    torso.box(-2, 1, -10, -8, -8, -7, p["trim"])
    torso.box(-1, 0, -9, -9, -8, -8, p["gem"])
    torso.box(-3, 2, -14, -10, -7, -7, p["cloth"])     # short tabard
    torso.box(-3, 2, -14, -14, -7, -7, p["trim"])
    torso.box(-3, 2, -14, -10, 6, 6, p["cloth"])
    torso.box(-3, 2, -14, -14, 6, 6, p["trim"])

    # Arm: trimmed pauldron with a raised lip and gem, gilded cuffs.
    arm.paint(-6, 7, 4, 4, -7, 6, p["trim"])
    arm.box(6, 7, 11, 12, -6, 5, p["base"])
    arm.paint(6, 7, 12, 12, -6, 5, p["trim"])
    arm.box(8, 8, 6, 7, -1, 0, p["gem"])
    arm.box(8, 8, 5, 5, -1, 0, p["trim"])
    arm.box(8, 8, 8, 8, -1, 0, p["trim"])
    arm.paint(-7, 6, -9, -9, -7, 6, p["trim"])
    arm.paint(-6, 5, -8, -8, -6, 5, p["trim"])

    # Leg: gilded poleyn and sabaton tips.
    leg.paint(-3, 2, 0, 2, -7, -7, p["trim"])
    leg.box(-1, 0, 1, 1, -8, -8, p["gem"])
    leg.clear(-2, -2, 1, 1, -8, -8)
    leg.clear(1, 1, 1, 1, -8, -8)
    leg.paint(-6, 5, -12, -12, -8, -8, p["trim"])
    leg.paint(-6, 5, -10, -10, -6, 5, p["trim"])
    return head, torso, arm, leg


# --------------------------------------------------------------------------
# EXOTIC: angular plate, winged T-visor helm, chevron and core, spikes.

def exotic(p):
    head, torso, arm, leg = Grid(), Grid(), Grid(), Grid()

    helm_base(head, p["base"])
    head.box(-6, 5, 7, 7, -5, 5, p["base"])
    head.clear(-4, 3, -2, 1, -7, -7)                   # T visor: eyes
    head.clear(-2, 1, -6, -3, -7, -7)                  # and mouth
    head.box(-1, 0, 7, 9, -7, 5, p["trim"])            # crest fin
    head.clear(-1, 0, 9, 9, -7, -4)
    head.box(-1, 0, 10, 10, -1, 4, p["trim"])
    head.box(-1, 0, 6, 6, -8, -8, p["glow"])           # brow gem
    head.box(-1, 0, 5, 5, -8, -8, p["trim"])
    head.paint(-7, 6, 2, 2, -7, -7, p["shade"])        # visor frame
    head.paint(-5, 4, -7, -7, -7, -7, p["shade"])
    head.paint(-7, 6, -6, -6, -7, 6, p["shade"])

    def wing(fx):
        # feathers sweep up and back from the temples
        for (x, y0, y1, z0, z1, c) in (
            (7, 0, 5, -3, 4, "trim"),
            (8, 2, 8, -1, 6, "trim"),
            (9, 5, 11, 2, 8, "light"),
            (10, 9, 13, 5, 9, "glow"),
        ):
            head.box(fx(x), fx(x), y0, y1, z0, z1, p[c])
        head.paint(fx(8), fx(8), 2, 3, -1, 6, p["shade"])
        head.paint(fx(9), fx(9), 5, 6, 2, 8, p["trim"])

    wing(lambda x: x)
    wing(lambda x: -1 - x)

    torso_block(torso, p["base"])
    torso.box(-7, 6, -7, 7, -7, -7, p["base"])
    torso.clear(-7, -7, 5, 7, -7, -7)
    torso.clear(6, 6, 5, 7, -7, -7)
    torso.clear(-7, -7, -7, -6, -7, -7)
    torso.clear(6, 6, -7, -6, -7, -7)
    for side in (lambda x: x, lambda x: -1 - x):       # chevron
        for i in range(7):
            torso.set(side(6 - i), 7 - i, -8, p["trim"])
            torso.set(side(6 - i), 6 - i, -8, p["trim"])
    torso.box(-1, 0, -1, 2, -8, -8, p["glow"])          # core
    torso.box(-1, 0, -2, -2, -8, -8, p["trim"])
    torso.paint(-7, 6, -4, -4, -7, -7, p["shade"])      # abdominal plates
    torso.paint(-7, 6, -6, -6, -7, -7, p["shade"])
    torso.paint(-10, 9, -8, -8, -7, 5, p["shade"])
    torso.box(-1, 0, -7, 8, 6, 6, p["trim"])            # spine ridge
    for y in (6, 2, -2):
        torso.box(-1, 0, y, y, 7, 7, p["glow"])
    collar(torso, p["trim"], high=10)
    belt_block(torso, p["base"])
    torso.paint(-10, 9, -9, -9, -6, 5, p["trim"])
    torso.paint(-10, 9, -12, -12, -6, 5, p["shade"])
    torso.box(-10, 9, -10, -10, -7, 6, p["shade"])
    torso.box(-2, 1, -11, -9, -8, -7, p["trim"])
    torso.box(-1, 0, -10, -10, -8, -8, p["glow"])

    # Arm: angled pauldron with two spikes.
    plate_pauldron(arm, p)
    arm.paint(-6, 7, 4, 4, -7, 6, p["trim"])
    arm.box(6, 7, 11, 12, -1, 0, p["trim"])             # main spike
    arm.box(7, 8, 13, 13, -1, 0, p["trim"])
    arm.box(8, 8, 14, 14, -1, 0, p["light"])
    arm.box(9, 9, 15, 15, -1, 0, p["glow"])
    arm.box(5, 6, 11, 12, 3, 4, p["trim"])              # back spike
    arm.box(6, 6, 13, 13, 4, 5, p["light"])
    arm.box(5, 6, 11, 12, -5, -4, p["trim"])            # front spike
    arm.box(6, 6, 13, 13, -6, -5, p["light"])
    arm.box(-6, 5, 0, 3, -6, 5, p["shade"])
    arm.box(-6, 5, -8, -1, -6, 5, p["base"])
    arm.box(6, 6, -6, -1, -1, 0, p["trim"])             # forearm blade
    arm.box(7, 7, -4, -1, -1, 0, p["glow"])
    arm.paint(-6, 5, -8, -8, -6, 5, p["trim"])
    arm.box(-6, 5, -11, -9, -6, 5, p["shade"])
    arm.box(-7, 6, -9, -9, -7, 6, p["trim"])
    arm.paint(-6, 5, -10, -10, -6, -6, p["glow"])

    # Leg: knee spike, shin glow line, pointed sabaton.
    leg.box(-6, 5, 0, 9, -6, 5, p["base"])
    leg.paint(-6, 5, 7, 7, -6, 5, p["shade"])
    leg.paint(-6, 5, 9, 9, -6, 5, p["trim"])
    leg.box(-2, 1, 0, 2, -7, -7, p["trim"])
    leg.box(-1, 0, 1, 3, -8, -8, p["trim"])
    leg.box(-1, 0, 3, 3, -9, -9, p["light"])
    leg.box(-6, 5, -10, -1, -6, 5, p["base"])
    leg.box(-1, 0, -9, -2, -7, -7, p["glow"])
    leg.paint(-6, 5, -10, -10, -6, 5, p["trim"])
    leg.box(-6, 5, -13, -11, -8, 5, p["base"])
    leg.box(-2, 1, -13, -12, -9, -9, p["trim"])
    leg.box(-1, 0, -13, -13, -10, -10, p["trim"])
    leg.paint(-6, 5, -13, -13, -8, 5, p["dark"])
    leg.clear(-6, 5, -11, -11, -8, -8)
    leg.paint(-6, 5, -11, -11, -7, -7, p["trim"])
    return head, torso, arm, leg


FAMILIES = {"soft": soft, "plate": plate, "ornate": ornate, "exotic": exotic}


# --------------------------------------------------------------------------
# Palettes. Keys every family may use; missing ones fall back below.

def rgb(h):
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16))


def pal(**kw):
    d = {k: rgb(v) for k, v in kw.items()}
    d.setdefault("strap", rgb("60402a"))
    d.setdefault("strapDark", rgb("42291a"))
    d.setdefault("metal", d.get("light", rgb("c8c8c0")))
    d.setdefault("mail", tuple(int(c * 0.55) for c in d["base"]))
    d.setdefault("dark", tuple(int(c * 0.35) for c in d["base"]))
    d.setdefault("trim", d["light"])
    d.setdefault("gem", d.get("glow", d["light"]))
    d.setdefault("glow", d["gem"])
    d.setdefault("cloth", d["light"])
    d.setdefault("cloth2", d["shade"])
    d.setdefault("clothLight", tuple(min(255, int(c * 1.3)) for c in d["cloth"]))
    return d


SUITS = {
    # soft
    "Leather": ("soft", pal(base="8b5a34", shade="653e23", light="b07c4c", strap="4a2f1e", strapDark="342116",
                            metal="c8c3b0", cloth="ddceaa", cloth2="6e4a30", gem="c8c3b0")),
    "Cloth": ("soft", pal(base="c9bc9c", shade="958a70", light="e6dec6", strap="7a5c3c", strapDark="5a442d",
                          metal="b4b4aa", cloth="6f84a8", cloth2="4c5d7c", gem="b4b4aa")),
    "Mage": ("soft", {"hood": True}, pal(base="4a3a8c", shade="322864", light="6e5cbe", strap="d2aa50",
                                         strapDark="8e6c2c", metal="e6c85a", cloth="c8bee6", cloth2="2c2456",
                                         gem="5adcff")),
    # plate
    "Iron": ("plate", pal(base="aaaeb4", shade="767a82", light="d7dade", strap="60402a", strapDark="42291a",
                          mail="5a5e64", dark="34363a", metal="c9cccf")),
    "Copper": ("plate", pal(base="c46e40", shade="8c4a2c", light="e8a06e", mail="6e4632", metal="e8a06e")),
    "Tin": ("plate", pal(base="bec0ba", shade="8c8e88", light="e1e2dc", mail="70726c")),
    "Lead": ("plate", pal(base="606476", shade="424656", light="8c92a6", mail="363946")),
    "Silver": ("plate", pal(base="cdd2dc", shade="969caa", light="f0f4fa", mail="7c808c")),
    "Bronze": ("plate", pal(base="b07c3e", shade="7c5428", light="dcaa64", mail="5e4428")),
    # ornate
    "Gold": ("ornate", pal(base="e8ba3c", shade="b2841e", light="ffe478", trim="fff2d0", gem="c81e32",
                           cloth="aa1e28", mail="8a6a20", metal="fff2d0")),
    "Platinum": ("ornate", pal(base="d2dee4", shade="96a6b0", light="f0f8fc", trim="5a8ad2", gem="5aaaff",
                               cloth="3c5aa0", mail="7a8890")),
    "Emerald": ("ornate", pal(base="28a05a", shade="186e3c", light="64dc96", trim="e6d278", gem="78ffaa",
                              cloth="f0f0e6", mail="1c5a34")),
    "Jade": ("ornate", pal(base="6ebe96", shade="468c69", light="aae6c3", trim="c83c32", gem="f0dc78",
                           cloth="c83c32", mail="3c7056")),
    # exotic
    "Mythril": ("exotic", pal(base="46aab4", shade="286e7d", light="96e1e6", trim="d2dce6", glow="78fff0",
                              dark="193c46")),
    "Cobalt": ("exotic", pal(base="325ac8", shade="1e388c", light="6e96f0", trim="bec8dc", glow="78c8ff")),
    "Frost": ("exotic", pal(base="aad7f0", shade="6ea0c8", light="e6f5ff", trim="ffffff", glow="8ce6ff")),
    "Magma": ("exotic", pal(base="3c2828", shade="231818", light="64463c", trim="ff781e", glow="ffbe3c")),
    "Crimson": ("exotic", pal(base="aa1e28", shade="6e0f19", light="dc4646", trim="3c1419", glow="ff5a50")),
    "Corrupted": ("exotic", pal(base="6e4696", shade="462864", light="a078c8", trim="3c8c28", glow="aaff5a")),
    "Hallowed": ("exotic", pal(base="f0ecdc", shade="beb4a0", light="fffffa", trim="e6be46", glow="ffaadc")),
    "Void": ("exotic", pal(base="281e3c", shade="161024", light="503c6e", trim="965adc", glow="c878ff")),
}


# --------------------------------------------------------------------------
# Build

def mirror_cells(cells):
    return {(-1 - x, y, z): c for (x, y, z), c in cells.items()}


def check_symmetric(name, piece, cells):
    m = mirror_cells(cells)
    if m != cells:
        diff = sorted(set(m.items()) ^ set(cells.items()))[:6]
        raise SystemExit("%s %s is not symmetric: %s" % (name, piece, diff))


def boxes_of(cells):
    """Greedy 3D merge into boxes (x, y, z, w, h, d, colourKey)."""
    left = dict(cells)
    out = []
    for key in sorted(cells, key=lambda k: (k[1], k[2], k[0])):
        if key not in left:
            continue
        c = left[key]
        x, y, z = key
        w = 1
        while left.get((x + w, y, z)) == c:
            w += 1
        d = 1
        while all(left.get((x + i, y, z + d)) == c for i in range(w)):
            d += 1
        h = 1
        while all(left.get((x + i, y + h, z + k)) == c for i in range(w) for k in range(d)):
            h += 1
        for i in range(w):
            for j in range(h):
                for k in range(d):
                    del left[(x + i, y + j, z + k)]
        out.append((x, y, z, w, h, d, c))
    return out


def trim_legs(g, p):
    """The two legs touch at the middle line, so a leg piece stops at its
    body's inner side (x -5) instead of overlapping the other leg, and the
    front and back of that inner column are shaded: a seam between the legs."""
    for key in [k for k in g.cells if k[0] <= -6]:
        del g.cells[key]
    # the shin is 0.93 studs on this body: drop the plain row -5, close the gap
    g.cells = {(x, y + 1 if y < -5 else y, z): c for (x, y, z), c in g.cells.items() if y != -5}
    rows = {}
    for (x, y, z) in g.cells:
        if x == -5:
            lo, hi = rows.get(y, (z, z))
            rows[y] = (min(lo, z), max(hi, z))
    for y, (lo, hi) in rows.items():
        g.cells[(-5, y, lo)] = p["shade"]
        g.cells[(-5, y, hi)] = p["shade"]


def build_suit(name):
    spec = SUITS[name]
    family, opts, palette = spec[0], (spec[1] if len(spec) == 3 else {}), spec[-1]
    regions = dict(zip(("head", "torso", "arm", "leg"), FAMILIES[family](palette, **opts)))
    trim_legs(regions["leg"], palette)

    # region grid -> pieces (cells in the region frame, by body part)
    pieces = {}
    for region, grid in regions.items():
        for (x, y, z), c in grid.cells.items():
            part = split(region, y)
            pieces.setdefault((part, region), {})[(x, y, z)] = c
    for (part, region), cells in list(pieces.items()):
        if part.startswith("Right"):
            pieces[("Left" + part[5:], region)] = mirror_cells(cells)

    colours = []
    index = {}
    out = []
    for (part, region), cells in sorted(pieces.items()):
        if part in ("Head", "UpperTorso", "LowerTorso"):
            check_symmetric(name, part, cells)
        origin = REGION_ORIGIN[region]
        if part.startswith("Left"):
            origin = (-origin[0], origin[1], origin[2])
        xs = [k[0] for k in cells]
        ys = [k[1] for k in cells]
        zs = [k[2] for k in cells]
        lo = (min(xs), min(ys), min(zs))
        hi = (max(xs) + 1, max(ys) + 1, max(zs) + 1)
        centre = tuple(origin[i] + (lo[i] + hi[i]) / 2 * VOX for i in range(3))
        pc, ps = PART_CENTRE[part], PART_SIZE[part]
        offset = tuple(round(centre[i] - pc[i], 4) for i in range(3))
        size = tuple(round((hi[i] - lo[i]) * VOX, 4) for i in range(3))
        # the piece must cover its body part sideways (x, z) unless it is a
        # partial piece by design (the leather cap, the shoulder pad)
        boxes = []
        for (x, y, z, w, h, d, c) in boxes_of(cells):
            if c not in index:
                index[c] = len(colours) + 1
                colours.append(c)
            boxes.append((x - lo[0], y - lo[1], z - lo[2], w, h, d, index[c]))
        out.append({
            "name": part, "part": part, "offset": offset, "size": size,
            "region": region, "origin": origin, "lo": lo, "cells": cells, "boxes": boxes,
        })
    if len(colours) > 255:
        raise SystemExit(name + ": too many colours")
    return out, colours


def write_lua(name, pieces, colours):
    path = os.path.join(ROOT, "roblox", "data", name + ".lua")
    os.makedirs(os.path.dirname(path), exist_ok=True)
    lines = [
        "-- Generated by assets/voxel-armor/source/armor.py. Voxels of 0.1 studs, Roblox axes",
        "-- (+X right, +Y up, front -Z), box = x,y,z (min voxel from the piece's corner), w,h,d,",
        "-- colour index. offset = piece centre minus body part centre, studs, body at rest.",
        "return {",
        '\tname = "%s",' % name,
        "\tvoxel = %s," % VOX,
        '\tcolors="%s",' % ";".join("%d,%d,%d" % c for c in colours),
        "\tpieces = {",
    ]
    for p in pieces:
        lines.append('\t\t{name="%s",part="%s",offset={%s},size={%s},boxes="%s"},' % (
            p["name"], p["part"],
            ",".join("%g" % v for v in p["offset"]),
            ",".join("%g" % v for v in p["size"]),
            ";".join(",".join(str(v) for v in b) for b in p["boxes"])))
    lines += ["\t},", "}", ""]
    with open(path, "w", encoding="utf-8", newline="\n") as f:
        f.write("\n".join(lines))


# ---- MagicaVoxel ---------------------------------------------------------

def _chunk(cid, content=b"", children=b""):
    return cid + struct.pack("<ii", len(content), len(children)) + content + children


def _dict(d):
    out = struct.pack("<i", len(d))
    for k, v in d.items():
        k, v = k.encode(), v.encode()
        out += struct.pack("<i", len(k)) + k + struct.pack("<i", len(v)) + v
    return out


def write_vox(name, pieces, colours):
    """The suit on its mannequin: each piece where it sits on a body at rest.
    Roblox (x, y, z) -> MagicaVoxel (x, -z, y), so the body faces +Y in MV."""
    models, placements = [], []
    for p in pieces:
        # absolute voxel positions (root frame), each piece as its own model
        ox, oy, oz = (round(p["origin"][i] / VOX) for i in range(3))
        cells = {}
        for (x, y, z), c in p["cells"].items():
            ax, ay, az = x + ox, y + oy, z + oz
            cells[(ax, -az - 1, ay)] = colours.index(c) + 1
        xs = [k[0] for k in cells]; ys = [k[1] for k in cells]; zs = [k[2] for k in cells]
        lo = (min(xs), min(ys), min(zs))
        size = (max(xs) - lo[0] + 1, max(ys) - lo[1] + 1, max(zs) - lo[2] + 1)
        xyzi = struct.pack("<i", len(cells))
        for (x, y, z), ci in sorted(cells.items()):
            xyzi += struct.pack("<BBBB", x - lo[0], y - lo[1], z - lo[2], ci)
        models.append(_chunk(b"SIZE", struct.pack("<iii", *size)) + _chunk(b"XYZI", xyzi))
        # MV places a model by its centre (floor(size / 2)); lift the feet to z 0
        t = (lo[0] + size[0] // 2, lo[1] + size[1] // 2, lo[2] + size[2] // 2 + 33)
        placements.append((p["name"], t))

    nodes = b""
    child_ids = [2 + 2 * i for i in range(len(models))]
    nodes += _chunk(b"nTRN", struct.pack("<i", 0) + _dict({}) + struct.pack("<iiii", 1, -1, -1, 1) + _dict({}))
    nodes += _chunk(b"nGRP", struct.pack("<i", 1) + _dict({}) + struct.pack("<i", len(models))
                    + b"".join(struct.pack("<i", c) for c in child_ids))
    for i, (pname, t) in enumerate(placements):
        nodes += _chunk(b"nTRN", struct.pack("<i", 2 + 2 * i) + _dict({"_name": pname})
                        + struct.pack("<iiii", 3 + 2 * i, -1, 0, 1) + _dict({"_t": "%d %d %d" % t}))
        nodes += _chunk(b"nSHP", struct.pack("<i", 3 + 2 * i) + _dict({}) + struct.pack("<i", 1)
                        + struct.pack("<i", i) + _dict({}))
    rgba = b""
    for i in range(256):
        c = colours[i] if i < len(colours) else (0, 0, 0)
        rgba += struct.pack("<BBBB", c[0], c[1], c[2], 255)
    body = b"".join(models) + nodes + _chunk(b"RGBA", rgba)
    data = b"VOX " + struct.pack("<i", 150) + _chunk(b"MAIN", b"", body)
    path = os.path.join(ROOT, "vox", name + ".vox")
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "wb") as f:
        f.write(data)


def main(names):
    manifest = {}
    for name in names:
        pieces, colours = build_suit(name)
        write_lua(name, pieces, colours)
        write_vox(name, pieces, colours)
        manifest[name] = {
            "family": SUITS[name][0],
            "pieces": {p["name"]: {"part": p["part"], "offset": p["offset"], "size": p["size"],
                                   "voxels": len(p["cells"]), "boxes": len(p["boxes"])} for p in pieces},
        }
        print("%-10s %2d pieces %5d voxels %4d boxes %2d colours" % (
            name, len(pieces), sum(len(p["cells"]) for p in pieces), sum(len(p["boxes"]) for p in pieces),
            len(colours)))
    path = os.path.join(ROOT, "roblox", "manifest.json")
    old = {}
    if os.path.exists(path) and set(names) != set(SUITS):
        old = json.load(open(path, encoding="utf-8"))
    old.update(manifest)
    with open(path, "w", encoding="utf-8", newline="\n") as f:
        json.dump(old, f, indent=1, sort_keys=True)


if __name__ == "__main__":
    main(sys.argv[1:] or list(SUITS))
