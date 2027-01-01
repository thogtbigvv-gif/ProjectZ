"""What one only knows how to make after reading about it: the finest state of the family's house,
and the books' own place. Added with 0.8.1."""
import numpy as np

import noise
from prop_kit import I, _front, mat, n3, solid, wall_prop
from props_family import HOUSE, house_roof
from render import TILE, box, cut, cylinder, ellipsoid, limb, moved, tile_part, union
from tiles import WALL_H


def horns(x, z, size):
    """The ram's horn of Mongolian ornament, as a test: two curls back to back on a stem."""
    u, v = np.abs(x) / size, z / size
    curl = np.abs(np.hypot(u - 0.42, v - 0.10) - 0.30) < 0.13
    gap = (u > 0.42) & (v < 0.0) & (v > -0.26)
    return (curl & ~gap) | ((u < 0.12) & (v > -0.62) & (v < 0.45)) | ((np.abs(v + 0.55) < 0.11) & (u < 0.5))


def key(s, z, size):
    """An endless band of meander, as a test. `z` counts from the lower edge of the band."""
    a, b = (s / size) % 1, z / size
    return (b > 0) & (b < 1) & (((b > 0.82) & (a < 0.84)) | ((a < 0.16)) | ((a > 0.68) & (a < 0.84) & (b > 0.30)) | ((b > 0.30) & (b < 0.48) & (a > 0.34) & (a < 0.84)) | ((b < 0.16) & (a > 0.84)))


def door_steel(axis):
    """A door of ship's steel: ribs, two bolts as thick as an arm, a slot to look through."""
    c = TILE / 2
    leaf = moved(box((1.00, 0.035, 1.92), 0.01), (c, 0.02, 1.0))
    ribs = union(*[moved(box((1.00, 0.05, 0.07)), (c, 0.05, z)) for z in (0.10, 0.62, 1.34, 1.90)], *[moved(box((0.07, 0.05, 1.86)), (c + x, 0.05, 1.0)) for x in (-0.46, 0.46)])
    bolts = union(*[limb((c - 0.62, 0.11, z), (c + 0.62, 0.11, z), 0.038) for z in (0.50, 1.22)], *[moved(box((0.10, 0.12, 0.17)), (c + x, 0.07, z)) for x in (-0.52, 0.52) for z in (0.50, 1.22)])
    slot = union(moved(box((0.30, 0.03, 0.10)), (c, 0.05, 1.60)))

    def steel(q, n):
        r, b = np.full(len(q), I["metal"]), (n3(q, 5, 3) - 0.5) * 0.5 + 0.9
        gleam = np.abs((q[:, 0] + q[:, 2] * 0.45) % 0.9 - 0.35) < 0.07
        b[gleam] += 0.8
        horn = horns(q[:, 0] - c, q[:, 2] - 0.96, 0.17) & (n[:, 1] > 0.4)
        r[horn], b[horn] = I["ornament"], 1.9
        return r, b
    return wall_prop([(leaf, steel), (ribs, mat("metal", 0.3, 4, bias=1.9)), (bolts, mat("dark", 0.3, 5, bias=2.0)), (slot, mat("dark", 0.2, 6, bias=-0.3))], axis)


def stove_tiles():
    """Glazed tiles all over the stove and its flue, blue on white. Lies over the home stove."""
    lng, dep, h = 1.19, 0.66, 0.90
    block = cut(moved(box((lng, dep, h), 0.01), (0, 0, h / 2)), union(moved(box((0.42, 0.40, 0.44)), (-0.22, dep / 2, 0.40)), moved(box((lng - 0.10, dep - 0.10, 0.3)), (0, 0, h + 0.05))))
    stack = moved(box((0.50, 0.34, 1.70), 0.01), (0.24, -0.15, 0.86 + 0.87))
    crown = union(moved(box((0.62, 0.46, 0.09), 0.01), (0.24, -0.15, 2.48)), moved(box((0.58, 0.42, 0.07), 0.01), (0.24, -0.15, 0.96)))
    rail = union(limb((-lng / 2 + 0.06, dep / 2 + 0.07, 0.80), (lng / 2 - 0.06, dep / 2 + 0.07, 0.80), 0.018), *[limb((x, dep / 2, 0.80), (x, dep / 2 + 0.07, 0.80), 0.014) for x in (-0.45, 0.45)])

    def glaze(q, n):
        flat = np.abs(n[:, 1]) > 0.5
        s = np.where(flat, q[:, 0] + 0.02, q[:, 1]) + 5 * 0.30
        size = 0.30
        u, v = (s % size) / size - 0.5, (q[:, 2] % size) / size - 0.5
        odd = (np.floor(s / size) + np.floor(q[:, 2] / size)) % 2 > 0
        r, b = np.full(len(q), I["white"]), (n3(q, 4, 3) - 0.5) * 0.4 + 1.1
        star = np.abs(u) + np.abs(v) < 0.34
        r[star & ~odd], b[star & ~odd] = I["blue"], 0.9
        r[odd], b[odd] = I["ornament"], 0.3
        joint = np.maximum(np.abs(u), np.abs(v)) > 0.45
        b[joint] -= 0.6
        return r, b
    # What hangs and stands on it: a samovar, a big pot, a cloth, a ladle and a skimmer.
    samovar = union(moved(ellipsoid((0.13, 0.13, 0.17)), (-0.36, -0.06, h + 0.24)), moved(cylinder(0.07, 0.07, 0.01), (-0.36, -0.06, h + 0.07)), moved(cylinder(0.055, 0.10, 0.01), (-0.36, -0.06, h + 0.42)), limb((-0.36, 0.06, h + 0.16), (-0.36, 0.15, h + 0.14), 0.018),
                    *[limb((-0.36 + s * 0.11, -0.06, h + 0.30), (-0.36 + s * 0.19, -0.06, h + 0.22), 0.016) for s in (-1, 1)])
    pot = union(moved(cylinder(0.16, 0.17, 0.03), (-0.04, 0.14, h + 0.12)), limb((-0.22, 0.14, h + 0.16), (0.14, 0.14, h + 0.16), 0.016))
    hung = union(*[limb((x, dep / 2 + 0.09, 0.78), (x, dep / 2 + 0.09, 0.50), 0.012) for x in (0.18, 0.30)], *[moved(ellipsoid((0.050, 0.03, 0.050)), (x, dep / 2 + 0.09, 0.48)) for x in (0.18, 0.30)])
    cloth = moved(box((0.15, 0.03, 0.32), 0.01), (0.46, dep / 2 + 0.09, 0.66))
    door = union(*[moved(box(size), at) for size, at in (((0.50, 0.03, 0.05), (-0.22, dep / 2 + 0.01, 0.645)), ((0.50, 0.03, 0.05), (-0.22, dep / 2 + 0.01, 0.155)), ((0.05, 0.03, 0.50), (-0.455, dep / 2 + 0.01, 0.40)), ((0.05, 0.03, 0.50), (0.015, dep / 2 + 0.01, 0.40)))])
    return solid([tile_part(block, glaze), tile_part(stack, glaze), tile_part(crown, mat("blue", 0.3, 5, bias=1.2)), tile_part(union(rail, door), mat("sash", 0.2, 6, bias=1.3)), tile_part(samovar, mat("sash", 0.4, 7, bias=1.9)),
                  tile_part(pot, mat("metal", 0.4, 8, bias=1.4)), tile_part(hung, mat("metal", 0.2, 9, bias=2.0)), tile_part(cloth, mat("red", 0.4, 10, bias=1.2))], (lng, dep), 1.4, "x") | {"solids": [], "no_shadow": True}


def fire_tools():
    """Poker, shovel and tongs on a stand, and a bucket for the ashes."""
    stand = union(moved(box((0.20, 0.16, 0.03)), (-0.10, 0, 0.02)), limb((-0.10, 0, 0.02), (-0.10, 0, 0.78), 0.016), limb((-0.19, 0, 0.70), (-0.01, 0, 0.70), 0.014))
    tools = union(*[limb((x, 0.03, 0.70), (x, 0.03, 0.12), 0.014) for x in (-0.18, -0.10, -0.02)], moved(box((0.09, 0.03, 0.13), 0.01), (-0.18, 0.03, 0.14)))
    bucket = cut(moved(cylinder(0.11, 0.20, 0.01), (0.15, 0.02, 0.11)), moved(cylinder(0.09, 0.14), (0.15, 0.02, 0.20)))
    return solid([tile_part(stand, mat("dark", 0.3, 3, bias=1.8)), tile_part(tools, mat("metal", 0.3, 4, bias=1.5)), tile_part(bucket, mat("metal", 0.5, 5, bias=0.9))], (0.46, 0.24), 0.8, "x") | {"solids": []}


def pan_rack():
    """A bar between the flue and the wall, and every pan of the house on it."""
    bar = union(limb((-0.62, 0, 1.78), (0.34, 0, 1.78), 0.020), limb((-0.62, 0, 0.0), (-0.62, 0, 1.78), 0.022))
    def pan(x, r, drop):
        return union(limb((x, 0.02, 1.78), (x, 0.03, 1.78 - drop), 0.013), lambda p: np.maximum(np.hypot(p[..., 0] - x, p[..., 2] - 1.78 + drop + r) - r, np.abs(p[..., 1] - 0.04) - 0.025))
    return solid([tile_part(bar, mat("dark", 0.3, 3, bias=1.6)), tile_part(union(pan(-0.46, 0.115, 0.16), pan(0.10, 0.085, 0.20)), mat("dark", 0.5, 4, bias=2.2)), tile_part(union(pan(-0.20, 0.10, 0.13), pan(0.26, 0.055, 0.28)), mat("orange", 0.4, 5, bias=1.5))],
                 (1.0, 0.16), 1.8, "x") | {"solids": []}


def boiler():
    """A copper boiler as tall as a man: bands of brass, a gauge, a tap, and pipes that go off to the rooms."""
    r0, h = 0.25, 1.42
    drum = union(moved(cylinder(r0, h, 0.02), (0, 0, 0.16 + h / 2)), moved(ellipsoid((r0, r0, 0.17)), (0, 0, 0.16 + h)))
    bands = union(*[moved(cylinder(r0 + 0.015, 0.05, 0.01), (0, 0, z)) for z in (0.24, 0.66, 1.08, 1.52)], moved(cylinder(0.06, 0.12, 0.01), (0, 0, h + 0.36)))
    gauge = lambda p: np.maximum(np.hypot(p[..., 0] - 0.02, p[..., 2] - 1.28) - 0.085, np.abs(p[..., 1] - r0 - 0.02) - 0.035)
    face = lambda p: np.maximum(np.hypot(p[..., 0] - 0.02, p[..., 2] - 1.28) - 0.060, np.abs(p[..., 1] - r0 - 0.035) - 0.035)
    tap = union(limb((0, r0, 0.46), (0, r0 + 0.12, 0.46), 0.022), limb((0, r0 + 0.12, 0.46), (0, r0 + 0.12, 0.38), 0.020), limb((-0.05, r0 + 0.07, 0.52), (0.05, r0 + 0.07, 0.52), 0.014))
    pipes = union(limb((0, 0, h + 0.40), (0, 0, 2.20), 0.040), limb((0, 0, 2.20), (-0.62, 0, 2.20), 0.040), limb((0.20, 0.0, 1.74), (0.33, 0.0, 1.74), 0.030), limb((0.33, 0.0, 1.74), (0.33, 0.0, 0.05), 0.030), limb((0.10, 0.0, h + 0.28), (0.20, 0.0, 1.74), 0.030))
    wheel = lambda p: np.maximum(np.abs(np.hypot(p[..., 0] - 0.33, p[..., 2] - 1.10) - 0.055) - 0.014, np.abs(p[..., 1] - 0.05) - 0.014)
    feet = union(*[limb((x, y, 0), (x * 0.9, y * 0.9, 0.18), 0.028) for x in (-0.17, 0.17) for y in (-0.15, 0.15)])

    def copper(q, n):
        around = np.arctan2(q[:, 1], q[:, 0])
        r, b = np.full(len(q), I["orange"]), (n3(q, 4, 3) - 0.5) * 0.5 + 0.5
        b[np.abs(around - 1.15) < 0.16] += 1.5
        rivet = (np.abs(np.abs(q[:, 2] - 0.87) % 0.42 - 0.09) < 0.02) & ((around * 5) % 1 < 0.35)
        b[rivet] -= 1.2
        return r, b
    return solid([tile_part(drum, copper), tile_part(bands, mat("sash", 0.2, 4, bias=1.3)), tile_part(gauge, mat("sash", 0.2, 5, bias=1.8)), tile_part(face, mat("white", 0.1, 6, bias=1.6)), tile_part(union(tap, wheel), mat("red", 0.2, 7, bias=1.3)),
                  tile_part(pipes, mat("orange", 0.4, 8, bias=1.1)), tile_part(feet, mat("dark", 0.3, 9, bias=1.2))], (0.62, 0.52), 1.9, "x") | {"solids": []}


def radiator(axis):
    """Cast-iron ribs under the window, fed by the boiler."""
    c = TILE / 2
    ribs = union(*[moved(box((0.085, 0.10, 0.52), 0.03), (c - 0.45 + 0.112 * i, 0.10, 0.44)) for i in range(9)])
    pipes = union(limb((0.0, 0.05, 0.12), (TILE, 0.05, 0.12), 0.024), limb((c + 0.52, 0.05, 0.12), (c + 0.52, 0.08, 0.62), 0.022), limb((c + 0.52, 0.08, 0.62), (c + 0.42, 0.08, 0.62), 0.022))
    valve = moved(ellipsoid((0.04, 0.05, 0.04)), (c + 0.52, 0.12, 0.62))
    return wall_prop([(ribs, mat("white", 0.3, 4, bias=0.9)), (pipes, mat("orange", 0.3, 5, bias=0.9)), (valve, mat("red", 0.2, 6, bias=1.3))], axis)


def master_bench():
    """What father always wanted on his bench: a vise, a grindstone with a crank, and a lamp that reaches over the work."""
    top = 0.88
    vise = union(moved(box((0.18, 0.14, 0.10), 0.01), (-0.50, 0.14, top + 0.05)), moved(box((0.15, 0.06, 0.17), 0.01), (-0.50, 0.12, top + 0.15)), moved(box((0.15, 0.06, 0.17), 0.01), (-0.50, 0.27, top + 0.15)), limb((-0.50, 0.20, top + 0.10), (-0.50, 0.42, top + 0.10), 0.020), limb((-0.59, 0.42, top + 0.06), (-0.41, 0.42, top + 0.14), 0.012))
    stone = lambda p: np.maximum(np.hypot(p[..., 0] - 0.34, p[..., 2] - top - 0.19) - 0.15, np.abs(p[..., 1] - 0.10) - 0.045)
    frame = union(moved(box((0.20, 0.20, 0.04)), (0.34, 0.10, top + 0.02)), limb((0.34, -0.02, top), (0.34, -0.02, top + 0.19), 0.022), limb((0.34, 0.18, top), (0.34, 0.18, top + 0.19), 0.022), limb((0.34, 0.18, top + 0.19), (0.34, 0.28, top + 0.19), 0.014), limb((0.34, 0.28, top + 0.19), (0.44, 0.28, top + 0.12), 0.014))
    arm = union(limb((-0.05, -0.12, top), (-0.12, -0.10, top + 0.34), 0.016), limb((-0.12, -0.10, top + 0.34), (0.04, 0.04, top + 0.52), 0.016))
    shade = moved(ellipsoid((0.10, 0.10, 0.07)), (0.05, 0.05, top + 0.49))
    return solid([tile_part(vise, mat("blue", 0.3, 3, bias=1.1)), tile_part(stone, mat("concrete", 0.5, 4, bias=1.6)), tile_part(frame, mat("dark", 0.3, 5, bias=1.9)), tile_part(arm, mat("metal", 0.2, 6, bias=1.8)), tile_part(shade, mat("green", 0.3, 7, bias=1.6))],
                 (1.2, 0.5), 1.4, "x") | {"solids": [], "no_shadow": True}


def sandbags(axis):
    """A wall of sandbags to stand behind, chest-high, with a plank on top."""
    bags = union(*[moved(ellipsoid((0.20, 0.15, 0.10)), (x, 0.02 * (i % 2), 0.08 + 0.15 * row)) for row in range(5) for i, x in enumerate(np.arange(-0.62 + 0.15 * (row % 2), 0.64, 0.31))])
    return dict(parts=[_front(axis, bags, mat("straw", 0.9, 3, snow_top=0.35, bias=0.2))], size=(1.5, 0.34) if axis == "x" else (0.34, 1.5), slice=axis, height=0.8, sight=False)


def hedgehog():
    """Three beams of steel welded crosswise, with barbed wire around them. Nobody walks over that."""
    beams = union(*[limb(a, b, 0.045) for a, b in (((-0.42, -0.30, 0.0), (0.40, 0.28, 0.92)), ((0.42, -0.28, 0.0), (-0.40, 0.30, 0.92)), ((-0.04, 0.46, 0.05), (0.05, -0.46, 0.85)))])
    wire = union(*[limb((0.34 * np.cos(a) * (1 - 0.25 * (i % 2)), 0.34 * np.sin(a), 0.48 + 0.16 * (i % 3 - 1)), (0.34 * np.cos(a + 0.7), 0.34 * np.sin(a + 0.7) * (0.75 + 0.25 * (i % 2)), 0.48 + 0.16 * ((i + 1) % 3 - 1)), 0.010) for i, a in enumerate(np.arange(0, 6.3, 0.7))])
    return solid([tile_part(beams, mat("rust", 0.9, 3, snow_top=0.4, bias=0.5)), tile_part(wire, mat("metal", 0.2, 4, bias=1.6))], (0.8, 0.8), 0.95, "x")


def spike_row_iron():
    """Sharpened pipes in a frame of steel, with wire between them."""
    poles = union(*[limb((x, 0.0 + 0.06 * (i % 2), 0), (x + 0.03 * (i % 3 - 1), -0.42, 0.66 + 0.10 * (i % 2)), 0.036, 0.006) for i, x in enumerate(np.linspace(-0.66, 0.66, 9))])
    frame = union(limb((-0.78, -0.13, 0.22), (0.78, -0.13, 0.22), 0.040), limb((-0.78, 0.10, 0.04), (0.78, 0.10, 0.04), 0.040), *[limb((x, 0.10, 0.04), (x, -0.13, 0.22), 0.036) for x in (-0.76, 0.76)])
    wire = union(*[limb((x, -0.26, 0.40 + 0.07 * (i % 2)), (x + 0.165, -0.26, 0.40 + 0.07 * ((i + 1) % 2)), 0.010) for i, x in enumerate(np.linspace(-0.66, 0.50, 8))])
    return dict(parts=[tile_part(poles, mat("metal", 0.6, 3, bias=1.5)), tile_part(frame, mat("rust", 0.8, 4, snow_top=0.3, bias=0.4)), tile_part(wire, mat("metal", 0.2, 5, bias=2.0))], size=(1.6, 0.6), slice="x", height=0.75, sight=False, solids=[])


def live_wire(axis):
    """Two posts with porcelain knobs and bare wire between them, close above the snow: it hums."""
    lng = 1.5
    posts = union(*[limb((x, 0, 0), (x, 0, 0.74), 0.040) for x in (-lng / 2, lng / 2)])
    knobs = union(*[moved(ellipsoid((0.05, 0.05, 0.04)), (x, 0.05, z)) for x in (-lng / 2, lng / 2) for z in (0.18, 0.40, 0.62)])
    wires = union(*[limb((-lng / 2, 0.05, z), (lng / 2, 0.05, z), 0.010) for z in (0.18, 0.40, 0.62)])
    sign = moved(box((0.20, 0.02, 0.20)), (-lng / 2, 0.07, 0.86))

    def warning(q, n):
        r, b = np.full(len(q), I["sash"]), np.full(len(q), 1.4)
        x, z = q[:, 0] + lng / 2, q[:, 2] - 0.86
        bolt = (np.abs(x - z * 0.35 * np.sign(z)) < 0.022) & (np.abs(z) < 0.08)
        r[bolt], b[bolt] = I["dark"], -0.5
        return r, b
    return dict(parts=[_front(axis, posts, mat("dark", 0.5, 3, bias=1.4)), _front(axis, knobs, mat("white", 0.1, 4, bias=1.5)), _front(axis, wires, mat("orange", 0.2, 5, bias=1.9)), _front(axis, sign, warning)],
                size=(lng, 0.3) if axis == "x" else (0.3, lng), slice=axis, height=0.9, sight=False, solids=[])


def battery_bank():
    """Batteries side by side in a rack, with a meter and a big switch."""
    rack = union(*[moved(box((0.62, 0.30, 0.03)), (0, 0, z)) for z in (0.12, 0.52, 0.92)], *[moved(box((0.04, 0.04, 1.30)), (x, y, 0.65)) for x in (-0.30, 0.30) for y in (-0.13, 0.13)])
    cells = union(*[moved(box((0.15, 0.20, 0.22), 0.01), (x, 0.01, z + 0.13)) for x in (-0.19, 0.0, 0.19) for z in (0.12, 0.52)])
    caps = union(*[moved(box((0.15, 0.20, 0.03)), (x, 0.01, z + 0.245)) for x in (-0.19, 0.0, 0.19) for z in (0.12, 0.52)])
    board = moved(box((0.56, 0.05, 0.32)), (0, -0.08, 1.12))

    def dials(q, n):
        r, b = np.full(len(q), I["metal"]), np.full(len(q), 0.5)
        x, z = q[:, 0], q[:, 2] - 1.14
        for cx, ramp in ((-0.15, "white"), (0.04, "white"), (0.20, "red")):
            at = np.hypot(x - cx, z) < 0.07
            r[at], b[at] = I[ramp], 1.6
        return r, b
    return solid([tile_part(rack, mat("dark", 0.3, 3, bias=1.5)), tile_part(cells, mat("blue", 0.3, 4, bias=0.8)), tile_part(caps, mat("red", 0.3, 5, bias=1.4)), tile_part(board, dials)], (0.64, 0.32), 1.35, "x") | {"solids": []}


def weapon_rack():
    """Along the wall: spear, axe, club and crowbar on their pegs, and a shield made of a road sign."""
    frame = union(*[moved(box((1.24, 0.05, 0.08)), (0, -0.02, z)) for z in (0.42, 1.16)], *[moved(box((0.07, 0.07, 1.44)), (x, -0.02, 0.72)) for x in (-0.60, 0.60)], moved(box((1.24, 0.20, 0.05)), (0, 0.04, 0.08)))
    shafts = union(*[limb((x, 0.07, 0.10), (x + lean, 0.05, top), 0.022) for x, lean, top in ((-0.48, 0.02, 1.78), (-0.28, -0.01, 1.30), (0.50, 0.0, 1.34))])
    heads = union(limb((-0.46, 0.05, 1.76), (-0.455, 0.05, 2.02), 0.035, 0.006), moved(box((0.20, 0.04, 0.14), 0.01), (-0.22, 0.06, 1.25)), limb((0.34, 0.08, 0.10), (0.34, 0.06, 1.22), 0.020), limb((0.34, 0.06, 1.22), (0.41, 0.07, 1.30), 0.020), *[limb((0.50 - 0.07, 0.05, z), (0.50 + 0.07, 0.05, z), 0.010) for z in (1.12, 1.20, 1.28)])
    sign = lambda p: np.maximum(np.hypot(p[..., 0] - 0.05, p[..., 2] - 0.80) - 0.24, np.abs(p[..., 1] - 0.09) - 0.02)

    def road(q, n):
        d = np.hypot(q[:, 0] - 0.05, q[:, 2] - 0.80)
        r, b = np.where(d > 0.16, I["red"], I["white"]), np.where(d > 0.16, 1.1, 1.0)
        boss = d < 0.06
        r[boss], b[boss] = I["metal"], 1.8
        return r, b
    return dict(parts=[_front("y", frame, mat("wood", 0.6, 3, bias=0.2)), _front("y", shafts, mat("pack", 0.5, 4, bias=1.0)), _front("y", heads, mat("metal", 0.3, 5, bias=2.0)), _front("y", sign, road)],
                size=(0.24, 1.26), slice="y", height=2.0, sight=False, solids=[])


def solar_stand(is_stripped=False):
    """What stands beside a ger: a dark panel on a slanted frame that looks south, with a cable into the tent. Without the panel, the frame."""
    low, high, half = 0.34, 1.02, 0.50
    frame = union(*[limb(a, b, 0.026) for x in (-half, half) for a, b in (((x, 0.34, 0), (x, 0.34, low)), ((x, -0.30, 0), (x, -0.30, high)), ((x, 0.34, low), (x, -0.30, high)), ((x, 0.34, 0.10), (x, -0.30, 0.10)))], limb((-half, 0.34, low), (half, 0.34, low), 0.022), limb((-half, -0.30, high), (half, -0.30, high), 0.022))
    cable = union(limb((half, -0.30, 0.5), (half + 0.05, -0.34, 0.02), 0.016), limb((half + 0.05, -0.34, 0.02), (half - 0.25, -0.42, 0.02), 0.016))
    parts = [tile_part(frame, mat("metal", 0.4, 3, bias=0.4)), tile_part(cable, mat("dark", 0.2, 4))]
    if not is_stripped:
        run, rise = 0.64, high - low
        length = np.hypot(run, rise)

        def lie(p):
            d, z = p[..., 1] - 0.02, p[..., 2] - (low + high) / 2
            return p[..., 0], (d * run - z * rise) / length, (d * rise + z * run) / length

        def plate(p):
            a, d, up = lie(p)
            return np.maximum(np.maximum(np.abs(a) - 0.60, np.abs(d) - 0.50), np.abs(up - 0.05) - 0.022)

        def cells(q, n):
            a, d, up = lie(q)
            r, b = np.full(len(q), I["jeans"]), -1.0 + (np.abs((a + d * 0.7 + 4) % 1.2 - 0.5) < 0.10) * 1.6
            grid = ((a + 4) % 0.20 < 0.03) | ((d + 4) % 0.25 < 0.03)
            r[grid], b[grid] = I["metal"], 0.1
            rim = (np.abs(a) > 0.555) | (np.abs(d) > 0.455)
            r[rim], b[rim] = I["metal"], 1.9
            snow = (d > 0.34) & (n3(q, 4, 8) > 0.5)
            r[snow], b[snow] = I["snow"], 0.4
            return r, b
        parts.append(tile_part(plate, cells))
    return solid(parts, (1.1, 0.74), 1.15, "x")


def brick_pile(is_stripped=False):
    """Bricks for a wall that nobody built, frozen together under the snow. In the end only broken ones are left."""
    parts = []
    rows = [(0, 3, 2)] if is_stripped else [(0, 4, 3), (1, 4, 3), (2, 3, 2), (3, 2, 1)]
    rng = np.random.default_rng(5)
    stones = []
    for level, nx, ny in rows:
        for i in range(nx):
            for j in range(ny):
                if is_stripped and rng.random() < 0.4:
                    continue
                at = ((i - (nx - 1) / 2) * 0.27 + rng.uniform(-0.015, 0.015), (j - (ny - 1) / 2) * 0.22 + rng.uniform(-0.012, 0.012), 0.06 + level * 0.115)
                stones.append(moved(box((0.25, 0.20 if not is_stripped else rng.uniform(0.09, 0.19), 0.105), 0.008), at))
    return solid([tile_part(union(*stones), mat("brick", 0.9, 6, snow_top=0.45, bias=0.5))], (1.1, 0.68), 0.55, "x")


def lookout(is_fort):
    """A platform on four legs that looks over the fence, with a ladder and a bell. Later with iron, sandbags and a roof."""
    h, half = 2.55, 0.58
    legs = union(*[limb((x * 1.18, y * 1.18, 0), (x, y, h), 0.055) for x in (-half, half) for y in (-half, half)])
    braces = union(*[limb(a, b, 0.030) for s in (-1, 1) for a, b in (((-half * 1.15, s * half * 1.12, 0.35), (half * 1.05, s * half * 1.05, 1.9)), ((s * half * 1.12, -half * 1.15, 0.35), (s * half * 1.05, half * 1.05, 1.9)))])
    floor = moved(box((1.42, 1.42, 0.09)), (0, 0, h))
    ladder = union(*[limb((-0.16 + 0.32 * i, half * 1.75, 0), (-0.16 + 0.32 * i, half * 1.14, h + 0.5), 0.026) for i in (0, 1)], *[limb((-0.16, half * (1.75 - 0.61 * k / 9), (h + 0.5) * k / 9), (0.16, half * (1.75 - 0.61 * k / 9), (h + 0.5) * k / 9), 0.020) for k in range(1, 9)])
    up = 2.95 if is_fort else 0.95
    posts = union(*[limb((x, y, h), (x, y, h + up), 0.042) for x in (-0.64, 0.64) for y in (-0.64, 0.64)])
    rails = union(*[moved(box(size), at) for z in (0.48, 0.92) for size, at in (((1.34, 0.05, 0.08), (0, -0.64, h + z)), ((0.05, 1.34, 0.08), (-0.64, 0, h + z)), ((0.05, 1.34, 0.08), (0.64, 0, h + z)), ((0.40, 0.05, 0.08), (-0.45, 0.64, h + z)), ((0.40, 0.05, 0.08), (0.45, 0.64, h + z)))])
    wood, old = mat("wood", 0.7, 3, snow_top=0.3, bias=0.3), mat("greywood", 0.7, 4, bias=0.3)
    parts = [tile_part(union(legs, floor, posts), wood), tile_part(union(braces, rails), old), tile_part(ladder, mat("wood", 0.5, 6, bias=1.0))]
    bell_at = (0.44, 0.64, h + (1.62 if is_fort else 1.16))
    bell = union(moved(ellipsoid((0.10, 0.10, 0.13)), bell_at), moved(cylinder(0.13, 0.03), (bell_at[0], bell_at[1], bell_at[2] - 0.10)))
    if not is_fort:
        parts.append(tile_part(union(limb((0.64, 0.64, h + 0.9), (0.64, 0.64, h + 1.40), 0.035), limb((0.64, 0.64, h + 1.38), (0.38, 0.64, h + 1.38), 0.030)), old))
    parts.append(tile_part(bell, mat("sash", 0.3, 7, bias=1.3)))
    if is_fort:
        plates = union(moved(box((0.03, 1.36, 0.86)), (0.69, 0, h + 0.47)), moved(box((0.46, 0.03, 0.86)), (-0.46, 0.69, h + 0.47)), moved(box((0.46, 0.03, 0.86)), (0.46, 0.69, h + 0.47)))

        def iron(q, n):
            r, b = np.full(len(q), I["metal"]), (n3(q, 4, 5) - 0.5) * 1.1 + 0.5
            along = np.where(np.abs(q[:, 0]) > 0.68, q[:, 1], q[:, 0])
            b[(np.abs(q[:, 2] - h - 0.08) < 0.03) | (np.abs(q[:, 2] - h - 0.84) < 0.03)] += ((along * 8) % 1 < 0.4)[(np.abs(q[:, 2] - h - 0.08) < 0.03) | (np.abs(q[:, 2] - h - 0.84) < 0.03)] * 1.6
            slot = (np.abs(q[:, 2] - h - 0.64) < 0.045) & (np.abs(along) < 0.34) & (np.abs(q[:, 0]) > 0.68)
            r[slot], b[slot] = I["dark"], -1.4
            rust = n3(q, 5, 9) > 0.70
            r[rust], b[rust] = I["rust"], 0.4
            return r, b
        bags = union(*[moved(ellipsoid((0.11, 0.17, 0.08)), (0.66, y, h + 0.98 + 0.12 * row)) for row in (0, 1) for y in np.arange(-0.5 + 0.1 * row, 0.56, 0.29)], *[moved(ellipsoid((0.17, 0.11, 0.08)), (x, 0.66, h + 0.98)) for x in (-0.50, 0.50)])
        def roof_sdf(p):
            slope = p[..., 2] - h - 3.08 + 0.30 * np.abs(p[..., 0])
            return np.maximum(np.maximum(np.abs(slope) - 0.035, np.abs(p[..., 0]) - 0.80), np.abs(p[..., 1]) - 0.78)

        def sheets(q, n):
            r, b = np.full(len(q), I["blue"]), 0.5 + np.sin(q[:, 1] * 34) * 0.5
            s = n3(q, 3, 8) > 0.55
            r[s], b[s] = I["snow"], 0.3
            return r, b
        flag = moved(box((0.02, 0.34, 0.20)), (0, 0.19, h + 3.66))
        parts += [tile_part(plates, iron), tile_part(bags, mat("straw", 0.9, 9, snow_top=0.3, bias=0.3)), tile_part(roof_sdf, sheets), tile_part(limb((0, 0, h + 3.0), (0, 0, h + 3.80), 0.020), mat("metal", 0.2, 3, bias=1.5)), tile_part(flag, mat("red", 0.3, 4, bias=1.4))]
    return solid(parts, (1.45, 1.45), 5.4 if is_fort else 3.9, "x") | {"solids": [[x * 0.66, y * 0.66, 0.16, 0.16] for x in (-1, 1) for y in (-1, 1)]}


def bed_fine(axis, size, heights):
    """Carved and painted ends for a bed, orange with horns in blue, and a wolf's fur over the blankets."""
    lng, wid = size
    head, foot = heights
    ends = []
    for x, h, lean in ((-lng / 2 - 0.05, head, 1), (lng / 2 + 0.05, foot, -1)):
        ends.append(union(moved(box((0.07, wid + 0.06, h), 0.01), (x, 0, h / 2)), moved(ellipsoid((0.06, wid * 0.36, 0.15)), (x, 0, h)), *[moved(ellipsoid((0.065, 0.065, 0.075)), (x, y, h + 0.05)) for y in (-wid / 2, wid / 2)]))
    fur = moved(box((lng * 0.50, wid + 0.06, 0.10), 0.05), (lng * 0.16, 0, 0.60))
    side = moved(box((lng - 0.02, 0.05, 0.20)), (0, wid / 2 + 0.03, 0.27))

    def paint(q, n):
        r, b = np.full(len(q), I["orange"]), (n3(q, 5, 3) - 0.5) * 0.4 + 0.9
        wide = np.abs(n[:, 0]) > 0.5
        rim = wide & ((np.abs(q[:, 1]) > wid / 2 - 0.06) | (q[:, 2] < 0.16))
        r[rim], b[rim] = I["blue"], 0.9
        horn = wide & horns(q[:, 1], q[:, 2] - foot * 0.72, 0.20)
        r[horn], b[horn] = I["sash"], 1.5
        long = np.abs(n[:, 1]) > 0.5
        band = long & key(q[:, 0] + 3, q[:, 2] - 0.19, 0.16)
        r[band], b[band] = I["sash"], 1.4
        return r, b

    def hair(q, n):
        r, b = np.full(len(q), I["fur"]), (noise.value(q[:, 0] * 5 + 9, q[:, 1] * 2 + 5, 9, 64, 5) - 0.5) * 3.4 + 0.2
        ridge = np.abs(q[:, 1]) < 0.09
        b[ridge] -= 1.1
        return r, b
    parts = [_front(axis, union(*ends, side), paint), _front(axis, fur, hair)]
    return dict(parts=parts, size=(lng, wid) if axis == "x" else (wid, lng), slice=axis, height=0.9, sight=False, solids=[], no_shadow=True)


def khuur_stand():
    """Grandfather's horse-head fiddle on its stand, a blue khadag around its neck."""
    chest = union(moved(box((0.62, 0.34, 0.34), 0.01), (0, 0, 0.19)), moved(box((0.68, 0.40, 0.04), 0.01), (0, 0, 0.38)))
    body = moved(box((0.30, 0.09, 0.34), 0.01), (-0.06, -0.02, 0.60))
    neck = limb((-0.06, -0.05, 0.74), (-0.02, -0.10, 1.34), 0.026)
    head = union(moved(ellipsoid((0.045, 0.06, 0.085)), (-0.02, -0.08, 1.40)), limb((-0.02, -0.08, 1.45), (0.05, -0.02, 1.38), 0.030), limb((-0.10, -0.09, 1.24), (0.08, -0.09, 1.24), 0.014))
    bow = limb((0.20, 0.02, 0.42), (0.14, -0.10, 1.16), 0.013)
    scarf = union(limb((-0.05, -0.02, 1.16), (-0.12, 0.02, 0.84), 0.030), limb((-0.03, -0.02, 1.16), (0.06, 0.03, 0.78), 0.028), limb((-0.09, -0.05, 1.17), (0.05, -0.05, 1.17), 0.034))

    def wood(q, n):
        r, b = np.full(len(q), I["orange"]), (n3(q, 5, 3) - 0.5) * 0.5 + 0.7
        front = np.abs(n[:, 1]) > 0.5
        band = front & key(q[:, 0] + 3, q[:, 2] - 0.10, 0.17)
        r[band], b[band] = I["blue"], 1.2
        return r, b

    def skin(q, n):
        r, b = np.full(len(q), I["green"]), np.full(len(q), 1.4)
        rim = (np.abs(q[:, 0] + 0.06) > 0.115) | (np.abs(q[:, 2] - 0.60) > 0.135)
        r[rim], b[rim] = I["pack"], 0.9
        cord = ~rim & (np.abs(np.abs(q[:, 0] + 0.06) - 0.03) < 0.012)
        r[cord], b[cord] = I["white"], 1.6
        return r, b
    return solid([tile_part(chest, wood), tile_part(body, skin), tile_part(neck, mat("pack", 0.4, 5, bias=0.8)), tile_part(head, mat("pack", 0.3, 6, bias=1.5)), tile_part(bow, mat("sash", 0.2, 7, bias=1.0)), tile_part(scarf, mat("blue", 0.3, 8, bias=2.2))],
                 (0.66, 0.38), 1.5, "x") | {"solids": []}


def flower_stand():
    """Geraniums that came through the winter, on three steps by the window."""
    steps = union(*[moved(box((0.66, 0.16, 0.03)), (0, y, z)) for y, z in ((0.12, 0.20), (-0.03, 0.44), (-0.18, 0.68))], *[limb((x, 0.18, 0.0), (x, -0.22, 0.70), 0.020) for x in (-0.31, 0.31)], *[limb((x, -0.22, 0.0), (x, -0.22, 0.70), 0.020) for x in (-0.31, 0.31)])
    at = [(-0.20, 0.12, 0.21), (0.05, 0.12, 0.21), (0.24, 0.12, 0.21), (-0.10, -0.03, 0.45), (0.18, -0.03, 0.45), (-0.20, -0.18, 0.69), (0.08, -0.18, 0.69)]
    pots = union(*[moved(cylinder(0.060, 0.10, 0.01), (x, y, z + 0.05)) for x, y, z in at])
    leaves = union(*[moved(ellipsoid((0.085, 0.075, 0.075)), (x, y, z + 0.16)) for x, y, z in at])
    blooms = union(*[moved(ellipsoid((0.032, 0.032, 0.030)), (x + dx, y + 0.05, z + 0.21 + dz)) for i, (x, y, z) in enumerate(at) for dx, dz in (((-0.03, 0.01), (0.04, 0.03)) if i % 2 else ((0.01, 0.03),))])
    return solid([tile_part(steps, mat("wood", 0.5, 3, bias=0.9)), tile_part(pots, mat("brick", 0.4, 4, bias=1.1)), tile_part(leaves, mat("green", 0.8, 5, bias=1.3)), tile_part(blooms, mat("blood", 0.3, 6, bias=2.6))], (0.68, 0.46), 0.95, "x") | {"solids": []}


def floor_lamp():
    """A lamp with a cloth shade, and the car battery that feeds it."""
    foot = union(moved(cylinder(0.14, 0.03, 0.01), (0.12, -0.06, 0.02)), limb((0.12, -0.06, 0.02), (0.12, -0.06, 1.30), 0.018))

    def shade(p):
        z = p[..., 2] - 1.38
        return np.maximum(np.abs(np.hypot(p[..., 0] - 0.12, p[..., 1] + 0.06)) - (0.20 - z * 0.42), np.abs(z) - 0.15) * 0.8

    def cloth(q, n):
        r, b = np.full(len(q), I["sash"]), np.sin(np.arctan2(q[:, 1] + 0.06, q[:, 0] - 0.12) * 14) * 0.3 + 1.7
        fringe = q[:, 2] < 1.27
        r[fringe], b[fringe] = I["blood"], 1.4
        return r, b
    battery = moved(box((0.30, 0.20, 0.20), 0.01), (-0.20, 0.06, 0.11))
    poles = union(*[moved(cylinder(0.022, 0.04), (-0.20 + x, 0.06, 0.22)) for x in (-0.09, 0.09)], limb((-0.11, 0.06, 0.25), (0.0, 0.05, 0.03), 0.010), limb((0.0, 0.05, 0.03), (0.10, -0.04, 0.05), 0.010))
    return solid([tile_part(foot, mat("sash", 0.2, 3, bias=0.5)), tile_part(shade, cloth), tile_part(battery, mat("dark", 0.3, 4, bias=1.6)), tile_part(poles, mat("red", 0.3, 5, bias=1.3))], (0.66, 0.40), 1.55, "x") | {"solids": []}


def roof_panels(places):
    """Sheets of dark glass on rails, flat on the slope of the house that looks south, swept clean of snow. The origin is that of house_roof(). `places` are [along the house, down the slope] in tiles."""
    dep = HOUSE[1] * TILE
    slope, half = 1.55 / (dep / 2), (0.84 * TILE, 0.56 * TILE)
    tilt = np.sqrt(1 + slope * slope)

    def lie(p, x, y):
        """Along the house, down the slope, off the slope: metres from the middle of a panel."""
        a, d = p[..., 0] - x * TILE, p[..., 1] - dep / 2
        z = p[..., 2] - (WALL_H + 1.55)
        return a, (d - z * slope) / tilt - y * TILE, (z + d * slope) / tilt

    def plate(x, y, wide, low, high):
        def shape(p):
            a, d, up = lie(p, x, y)
            return np.maximum(np.maximum(np.abs(a) - half[0] - wide, np.abs(d) - half[1] - wide), np.abs(up - (low + high) / 2) - (high - low) / 2)
        return shape

    def cells(x, y):
        def paint(q, n):
            a, d, up = lie(q, x, y)
            r, b = np.full(len(q), I["jeans"]), -1.1 + (np.abs((a + d * 0.7 + 4) % 1.5 - 0.5) < 0.13) * 1.7
            grid = ((a + 4) % 0.30 < 0.035) | ((d + 4) % 0.32 < 0.035)
            r[grid], b[grid] = I["metal"], 0.2
            rim = (np.abs(a) > half[0] - 0.055) | (np.abs(d) > half[1] - 0.055)
            r[rim], b[rim] = I["metal"], 2.0
            return r, b
        return paint
    parts = []
    for x, y in places:
        parts += [tile_part(plate(x, y, 0.05, 0.05, 0.08), mat("dark", 0.2, 3)), tile_part(plate(x, y, 0.0, 0.10, 0.16), cells(x, y))]
    return dict(parts=parts, size=(1, 1), height=4.2, sight=False, no_shadow=True, wall="roof", canvas=(520, 400, 220, 150, 18.0, 160))


def bulbs(axis):
    """Small bulbs on a wire along the wall."""
    def height(s):
        return 2.30 - 0.15 * np.sin(np.pi * s / TILE)
    at = np.linspace(0, TILE, 9)
    wire = union(*[limb((a, 0.06, height(a)), (c, 0.06, height(c)), 0.010) for a, c in zip(at, at[1:])])
    lights = union(*[moved(ellipsoid((0.042, 0.042, 0.058)), (TILE * (i + 0.5) / 5, 0.07, height(TILE * (i + 0.5) / 5) - 0.07)) for i in range(5)])
    return wall_prop([(wire, mat("dark", 0.2, 4, bias=1.0)), (lights, mat("sash", 0.1, 5, bias=3.2))], axis)


def book_pile():
    """Somebody has carried books together, and put the best on top."""
    books = [(0.00, 0.00, 0.46, 0.34, 0.08, "blue", 0.0), (0.02, 0.01, 0.42, 0.30, 0.07, "red", 0.2), (-0.03, 0.0, 0.40, 0.30, 0.09, "green", -0.2), (0.02, -0.01, 0.36, 0.27, 0.06, "sash", 0.35)]
    parts, z = [], 0.0
    for i, (x, y, w, d, h, ramp, turn) in enumerate(books):
        c, s = np.cos(turn), np.sin(turn)

        def book(p, x=x - 0.10, y=y, z=z, w=w, d=d, h=h, c=c, s=s):
            u, v = p[..., 0] - x, p[..., 1] - y
            return box((w, d, h), 0.005)(np.stack([u * c + v * s, v * c - u * s, p[..., 2] - z - h / 2], -1))

        def cover(q, n, z=z, h=h, ramp=ramp, i=i):
            r, b = mat(ramp, 0.5, 3 + i, bias=1.0)(q, n)
            pages = (np.abs(n[:, 2]) < 0.5) & (q[:, 2] > z + 0.015) & (q[:, 2] < z + h - 0.015) & (n[:, 0] > 0.3)
            r[pages], b[pages] = I["straw"], 1.0
            return r, b
        parts.append(tile_part(book, cover))
        z += h
    leaning = lambda p: box((0.07, 0.30, 0.38), 0.005)(np.stack([(p[..., 0] - 0.26) * 0.94 + (p[..., 2] - 0.19) * 0.34, p[..., 1], -(p[..., 0] - 0.26) * 0.34 + (p[..., 2] - 0.19) * 0.94], -1))
    return solid(parts + [tile_part(leaning, mat("deel", 0.5, 9, bias=1.2))], (0.62, 0.40), 0.45)


CATALOGUE = {
    "door_n_steel": lambda: door_steel("n"), "door_w_steel": lambda: door_steel("w"), "stove_tiles": stove_tiles, "house_roof_fine": lambda: house_roof(True, True),
    "bed_fine_x": lambda: bed_fine("x", (2.0, 0.95), (0.98, 0.66)), "bed_fine_y": lambda: bed_fine("y", (2.0, 0.95), (0.98, 0.66)), "child_bed_fine": lambda: bed_fine("x", (1.62, 0.82), (0.86, 0.60)),
    "sandbags_x": lambda: sandbags("x"), "hedgehog": hedgehog, "spike_row_iron": spike_row_iron, "live_wire_x": lambda: live_wire("x"), "live_wire_y": lambda: live_wire("y"), "battery_bank": battery_bank, "weapon_rack": weapon_rack,
    "brick_pile": brick_pile, "brick_pile_stripped": lambda: brick_pile(True) | {"no_shadow": True}, "solar_stand": solar_stand, "solar_stand_stripped": lambda: solar_stand(True) | {"no_shadow": True}, "lookout": lambda: lookout(False), "lookout_fort": lambda: lookout(True), "fire_tools": fire_tools, "pan_rack": pan_rack, "boiler": boiler, "radiator_n": lambda: radiator("n"), "radiator_w": lambda: radiator("w"), "master_bench": master_bench, "khuur_stand": khuur_stand, "flower_stand": flower_stand, "floor_lamp": floor_lamp, "roof_panels": lambda: roof_panels([(4.55, 1.0), (6.45, 1.0)]), "roof_panels_more": lambda: roof_panels([(4.55, 2.3), (6.45, 2.3)]), "bulbs_n": lambda: bulbs("n"), "bulbs_w": lambda: bulbs("w"), "book_pile": book_pile,
}
