"""What makes the siblings' house a place to get through a winter in, since 0.10.0: water, food, medicine,
tools in order, and felt before the doors. See prop_kit for the axes.
"""
from __future__ import annotations

import numpy as np

from prop_kit import I, _front, drawer, hollow, inside, leaf, mat, n3, solid, with_open
from render import TILE, box, cut, cylinder, ellipsoid, limb, moved, tile_part, union

DOOR_H = 2.12


def _jars(places, r=0.05, h=0.13):
    return union(*[moved(cylinder(r, h, 0.01), (x, y, z + h / 2)) for x, y, z in places])


def water_barrel():
    """Staves and hoops, a lid, and a ladle on a string."""
    h = 0.82

    def staves(p):
        r = np.hypot(p[..., 0], p[..., 1])
        belly = 0.255 + 0.045 * np.cos((p[..., 2] - h / 2) / h * 2.2)
        return np.maximum(r - belly, np.abs(p[..., 2] - h / 2) - h / 2) * 0.9

    def m(q, n):
        around = np.arctan2(q[:, 1], q[:, 0])
        r, b = np.full(len(q), I["wood"]), (n3(q, 5, 3) - 0.5) * 0.8 + 0.9
        b[((around / (2 * np.pi) * 16) % 1) < 0.14] -= 1.3
        hoop = np.min([np.abs(q[:, 2] - z) for z in (0.10, 0.28, 0.58, 0.74)], 0) < 0.026
        r[hoop], b[hoop] = I["metal"], 0.9
        top = n[:, 2] > 0.7
        b[top] = 1.3 - 1.2 * (((q[top, 0] + 1) % 0.15) < 0.02)
        return r, b
    lid = union(moved(cylinder(0.24, 0.03, 0.005), (0, 0, h + 0.01)), moved(box((0.20, 0.05, 0.04)), (0, 0, h + 0.05)))
    ladle = union(limb((0.24, 0.16, 0.56), (0.20, 0.13, h + 0.10), 0.012), moved(ellipsoid((0.055, 0.045, 0.045)), (0.255, 0.18, 0.52)))
    return solid([tile_part(staves, m), tile_part(lid, mat("pack", 0.5, 4, bias=0.9)), tile_part(ladle, mat("metal", 0.3, 5, bias=1.9))], (0.60, 0.60), 0.95)


def water_tank():
    """A tank of copper in a brick foot that the stove pipe warms, with a tap and a glass to see how much is left."""
    drum = union(moved(cylinder(0.27, 0.86, 0.04), (0, 0, 0.72)), moved(ellipsoid((0.27, 0.27, 0.10)), (0, 0, 1.15)))
    bands = union(*[moved(cylinder(0.283, 0.035), (0, 0, z)) for z in (0.36, 0.72, 1.08)])
    foot = moved(box((0.60, 0.56, 0.26), 0.01), (0, 0, 0.13))
    gauge = union(limb((0.17, 0.23, 0.45), (0.17, 0.23, 1.02), 0.016))
    tap = union(limb((-0.08, 0.26, 0.42), (-0.08, 0.37, 0.42), 0.020), limb((-0.08, 0.37, 0.42), (-0.08, 0.37, 0.35), 0.018), limb((-0.13, 0.33, 0.48), (-0.03, 0.33, 0.48), 0.013))
    pipe = union(limb((0, 0, 1.2), (0, 0, 1.40), 0.030), limb((0, 0, 1.40), (-0.30, 0, 1.40), 0.030), limb((-0.30, 0, 1.40), (-0.30, 0, 0.1), 0.026))
    pail = cut(moved(cylinder(0.11, 0.18, 0.01), (-0.10, 0.44, 0.09)), moved(cylinder(0.09, 0.18), (-0.10, 0.44, 0.13)))

    def copper(q, n):
        around = np.arctan2(q[:, 1], q[:, 0])
        r, b = np.full(len(q), I["orange"]), (n3(q, 4, 3) - 0.5) * 0.5 + 0.6
        b[np.abs(around - 1.9) < 0.14] += 1.4
        return r, b

    def bricks(q, n):
        row = np.floor(q[:, 2] / 0.085).astype(int)
        joint = (q[:, 2] % 0.085 < 0.014) | (((q[:, 0] + q[:, 1] + 0.09 * (row % 2) + 3) % 0.18) < 0.016)
        return np.full(len(q), I["brick"]), np.where(joint, -0.6, 0.8 + (n3(q, 8, 5) - 0.5))
    return solid([tile_part(drum, copper), tile_part(bands, mat("sash", 0.2, 4, bias=1.1)), tile_part(foot, bricks), tile_part(gauge, mat("ornament", 0.1, 5, bias=1.8)), tile_part(tap, mat("sash", 0.2, 6, bias=1.8)),
                  tile_part(pipe, mat("orange", 0.3, 7, bias=1.0)), tile_part(pail, mat("metal", 0.3, 8, bias=1.5))], (0.60, 0.60), 1.45)


def kitchen_rail():
    """Over the table where the dough is rolled out: a rail with pans, ladles and a string of onions, a shelf with tins."""
    lng, y = 0.96, -0.25
    frame = union(*[limb((x, y, 0.74), (x, y, 1.62), 0.022) for x in (-lng / 2 + 0.04, lng / 2 - 0.04)], limb((-lng / 2 + 0.04, y, 1.36), (lng / 2 - 0.04, y, 1.36), 0.016))
    shelf = moved(box((lng, 0.20, 0.03)), (0, y, 1.62))
    tins = _jars([(x, y, 1.64) for x in (-0.40, -0.26, 0.14, 0.28, 0.42)], 0.055, 0.15)
    bread = moved(ellipsoid((0.11, 0.08, 0.07)), (-0.06, y, 1.69))
    pans = union(*[union(moved(lambda p, r=r: np.maximum(np.hypot(p[..., 0], p[..., 2]) - r, np.abs(p[..., 1]) - 0.022), (x, y + 0.03, 1.10)), limb((x, y + 0.03, 1.10 + r), (x, y + 0.03, 1.36), 0.012)) for x, r in ((-0.32, 0.105), (-0.10, 0.08))])
    spoons = union(*[union(limb((x, y + 0.03, 1.35), (x, y + 0.03, 1.08), 0.011), moved(ellipsoid((0.035, 0.02, 0.045)), (x, y + 0.03, 1.05))) for x in (0.06, 0.15)])
    string = union(*[moved(ellipsoid((0.042, 0.042, 0.040)), (0.31 + 0.022 * (-1) ** i, y + 0.03, 1.30 - 0.062 * i)) for i in range(6)])
    return solid([tile_part(frame, mat("wood", 0.5, 3, bias=0.7)), tile_part(shelf, mat("wood", 0.5, 4, bias=1.1)), tile_part(tins, mat("ornament", 0.5, 5, bias=0.9)), tile_part(bread, mat("pack", 0.3, 6, bias=1.1)),
                  tile_part(pans, mat("dark", 0.3, 7, bias=2.2)), tile_part(spoons, mat("sash", 0.2, 8, bias=1.3)), tile_part(string, mat("orange", 0.5, 9, bias=1.0))], (0.96, 0.58), 1.8, "x") | {"solids": [], "no_shadow": True}


def cook_block():
    """A block of bricks where the table was: a stone top, an oven for bread in front, a large pot."""
    lng, dep, h = 1.04, 0.66, 0.82
    body = moved(box((lng, dep, h - 0.05), 0.01), (0, 0, (h - 0.05) / 2))
    top = moved(box((lng + 0.06, dep + 0.06, 0.06), 0.01), (0, 0, h - 0.02))

    def bricks(q, n):
        along = np.where(np.abs(n[:, 0]) > 0.5, q[:, 1], q[:, 0])
        row = np.floor(q[:, 2] / 0.095).astype(int)
        joint = (q[:, 2] % 0.095 < 0.016) | (((along + 0.11 * (row % 2) + 3) % 0.22) < 0.018)
        r, b = np.full(len(q), I["brick"]), np.where(joint, -0.7, 0.7 + (n3(q, 8, 5) - 0.5) * 1.2)
        front = n[:, 1] > 0.5
        x, z = q[:, 0] + 0.16, q[:, 2] - 0.36
        mouth = front & (np.abs(x) < 0.20) & (z > -0.16) & (z < 0.06 + 0.12 * np.sqrt(np.clip(1 - (x / 0.20) ** 2, 0, 1)))
        r[mouth], b[mouth] = I["dark"], 0.3
        glow = mouth & (z < -0.06 + 0.03 * np.sin(x * 60))
        r[glow], b[glow] = I["orange"], 1.6
        return r, b
    iron = union(moved(box((0.48, 0.03, 0.03)), (-0.16, dep / 2 + 0.01, 0.18)), *[moved(box((0.03, 0.03, 0.34)), (x, dep / 2 + 0.01, 0.34)) for x in (-0.39, 0.07)])
    logs = union(*[limb((0.20, y, z), (0.44, y, z), 0.042) for y, z in ((dep / 2 + 0.04, 0.05), (dep / 2 + 0.13, 0.05), (dep / 2 + 0.085, 0.125))])
    pot = union(moved(cylinder(0.155, 0.18, 0.03), (0.26, -0.02, h + 0.10)), moved(cylinder(0.165, 0.02), (0.26, -0.02, h + 0.19)), limb((0.09, -0.02, h + 0.15), (0.06, -0.02, h + 0.15), 0.02), limb((0.43, -0.02, h + 0.15), (0.46, -0.02, h + 0.15), 0.02))
    lid = union(moved(ellipsoid((0.15, 0.15, 0.045)), (0.26, -0.02, h + 0.20)), moved(ellipsoid((0.025, 0.025, 0.025)), (0.26, -0.02, h + 0.255)))
    board = moved(box((0.40, 0.30, 0.03), 0.01), (-0.24, 0.04, h + 0.025))
    loaves = union(*[moved(ellipsoid((0.085, 0.065, 0.05)), (x, y, h + 0.07)) for x, y in ((-0.34, 0.0), (-0.18, 0.10), (-0.16, -0.03))])
    return solid([tile_part(body, bricks), tile_part(top, mat("concrete", 0.6, 4, bias=1.1)), tile_part(iron, mat("dark", 0.2, 5, bias=2.0)), tile_part(logs, mat("pack", 0.6, 6, bias=0.9)), tile_part(pot, mat("dark", 0.3, 7, bias=1.9)),
                  tile_part(lid, mat("metal", 0.2, 8, bias=1.6)), tile_part(board, mat("straw", 0.4, 9, bias=0.9)), tile_part(loaves, mat("pack", 0.4, 10, bias=1.3))], (lng, dep), 1.1, "x") | {"solids": [], "no_shadow": True}


def jar_rack(is_open=False):
    """Open shelves with everything that keeps in a jar, and above it strips of meat and herbs out of the reach of mice."""
    lng, dep, h = 0.66, 0.30, 1.62
    boards = union(*[moved(box((lng, dep, 0.035)), (0, 0, z)) for z in (0.16, 0.52, 0.88, 1.24)], *[moved(box((0.04, dep, h)), (x, 0, h / 2)) for x in (-lng / 2, lng / 2)], limb((-lng / 2, 0, h - 0.02), (lng / 2, 0, h - 0.02), 0.016))
    rng = np.random.default_rng(6)
    by_ramp = {"blood": [], "ochre": [], "green": [], "sash": []}
    for row, z in enumerate((0.18, 0.54, 0.90)):
        for i, x in enumerate((-0.23, -0.08, 0.07, 0.22)):
            if is_open and (row, i) in ((0, 1), (1, 3), (2, 2)):
                continue
            by_ramp[list(by_ramp)[int(rng.integers(0, 4))]].append((x, 0.05, z))
    lids = [(x, y, z + 0.15) for places in by_ramp.values() for x, y, z in places]
    meat = union(*[moved(box((0.05, 0.02, 0.18 + 0.04 * (i % 2)), 0.01), (-0.24 + 0.08 * i, 0, h - 0.13 - 0.02 * (i % 2))) for i in range(5)])
    herbs = union(*[limb((0.20 + 0.03 * i, 0, h - 0.03), (0.17 + 0.05 * i, 0.03, h - 0.26), 0.018) for i in range(3)])
    parts = [_front("y", boards, mat("wood", 0.6, 3, bias=0.7))]
    parts += [_front("y", _jars(places, 0.058, 0.15), mat(ramp, 0.5, 4 + i, bias=1.0)) for i, (ramp, places) in enumerate(by_ramp.items()) if places]
    parts += [_front("y", _jars(lids, 0.061, 0.03), mat("white", 0.2, 8, bias=0.8)), _front("y", meat, mat("blood", 0.5, 9, bias=0.9)), _front("y", herbs, mat("pine", 0.5, 10, bias=1.3))]
    return solid(parts, (lng, dep), h, "y")


def parts_cabinet(is_open=False):
    """Drawers for screws, wire, needles and blades, each with a label, and oil and whetstones on top."""
    lng, dep, h = 0.50, 0.34, 1.10
    case = moved(box((lng, dep, h), 0.01), (0, 0, h / 2))

    def m(q, n):
        r, b = np.full(len(q), I["jacket"]), (n3(q, 5, 3) - 0.5) * 0.5 + 1.3
        front = n[:, 1] > 0.5
        col, row = (q[:, 0] + lng / 2) / (lng / 2), (q[:, 2] - 0.06) / 0.17
        gap = front & ((np.abs(col % 1 - 0.5) > 0.45) | (row % 1 < 0.10)) & (q[:, 2] > 0.05)
        b[gap] = -0.6
        label = front & (np.abs(col % 1 - 0.5) < 0.20) & (np.abs(row % 1 - 0.68) < 0.13) & (row < 6) & (q[:, 2] > 0.06)
        r[label], b[label] = I["white"], 1.2
        knob = front & (np.abs(col % 1 - 0.5) < 0.09) & (np.abs(row % 1 - 0.34) < 0.10) & (row < 6) & (q[:, 2] > 0.06)
        r[knob], b[knob] = I["sash"], 1.6
        return r, b
    oil = union(moved(cylinder(0.045, 0.12, 0.01), (-0.16, 0, h + 0.06)), limb((-0.16, 0, h + 0.12), (-0.08, 0.02, h + 0.20), 0.010))
    stones = union(moved(box((0.18, 0.07, 0.04)), (0.08, 0.04, h + 0.02)), moved(box((0.14, 0.06, 0.04)), (0.10, -0.07, h + 0.02)))
    file = limb((-0.06, 0.11, h + 0.015), (0.20, 0.13, h + 0.015), 0.014)
    parts = [_front("y", case, m), _front("y", oil, mat("red", 0.3, 4, bias=1.3)), _front("y", stones, mat("concrete", 0.4, 5, bias=1.6)), _front("y", file, mat("metal", 0.2, 6, bias=1.9))]
    if is_open:
        parts.append(_front("y", drawer(dep, -lng / 2 + 0.01, -0.01, 0.58, 0.73, 0.18), mat("jacket", 0.4, 7, bias=1.6)))
        parts.append(_front("y", drawer(dep, 0.01, lng / 2 - 0.01, 0.24, 0.39, 0.12), mat("jacket", 0.4, 7, bias=1.6)))
    return solid(parts, (lng, dep), 1.3, "y")


def medicine_chest(is_open=False):
    """Tall, white and out of a child's reach above: the drawers for bandages, the cupboard for the rest."""
    lng, dep, h = 0.52, 0.32, 1.50
    hole = [(-lng / 2 + 0.04, lng / 2 - 0.04, 0.84, 1.44)]

    def m(q, n):
        r, b = np.full(len(q), I["white"]), (n3(q, 5, 3) - 0.5) * 0.5 + 0.7
        front = n[:, 1] > 0.5
        x, z = q[:, 0], q[:, 2]
        gap = front & ((np.abs(np.abs(x) - lng / 2 + 0.03) < 0.008) | (np.min([np.abs(z - at) for at in (0.06, 0.30, 0.54, 0.80, 1.46)], 0) < 0.009))
        b[gap] = -1.2
        cross = front & (((np.abs(x) < 0.045) & (np.abs(z - 1.14) < 0.13)) | ((np.abs(x) < 0.13) & (np.abs(z - 1.14) < 0.045)))
        r[cross], b[cross] = I["red"], 1.3
        knob = front & (np.abs(x) < 0.05) & (np.min([np.abs(z - at) for at in (0.20, 0.44, 0.68)], 0) < 0.018)
        r[knob], b[knob] = I["sash"], 1.3
        return r, b
    case = moved(box((lng, dep, h), 0.01), (0, 0, h / 2))
    roll = union(*[lambda p, x=x: np.maximum(np.hypot(p[..., 0] - x, p[..., 2] - h - 0.05) - 0.05, np.abs(p[..., 1]) - 0.06) for x in (-0.14, -0.03)])
    bottle = union(moved(cylinder(0.035, 0.13, 0.01), (0.14, 0, h + 0.065)), moved(cylinder(0.018, 0.05), (0.14, 0, h + 0.15)))
    parts = []
    if is_open:
        parts += [tile_part(hollow(case, dep, hole), inside(m, dep, hole, "white", -1.4)), tile_part(leaf("x", dep, hole[0][0], lng - 0.08, 0.84, 1.44), mat("white", 0.3, 9, bias=0.7)),
                  tile_part(_jars([(-0.12, 0, 0.86), (0.0, 0, 0.86), (0.13, 0, 0.86), (-0.06, 0, 1.14), (0.10, 0, 1.14)], 0.035, 0.12), mat("green", 0.4, 8, bias=1.2))]
    else:
        parts.append(tile_part(case, m))
    parts += [tile_part(roll, mat("felt", 0.3, 4, bias=1.1)), tile_part(bottle, mat("pack", 0.3, 5, bias=1.0))]
    return solid(parts, (lng, dep), h, "x")


def care_stand():
    """Where a sick child is looked after: a basin with a cloth, a kettle, a lamp, and a stool to sit on all night."""
    top = 0.62
    table = union(moved(box((0.50, 0.36, 0.04), 0.01), (0, 0, top)), moved(box((0.44, 0.30, 0.03)), (0, 0, 0.24)), *[limb((x, y, 0), (x, y, top), 0.022) for x in (-0.21, 0.21) for y in (-0.14, 0.14)])
    basin = cut(moved(cylinder(0.13, 0.09, 0.02), (-0.09, 0.02, top + 0.06)), moved(cylinder(0.105, 0.09), (-0.09, 0.02, top + 0.09)))
    water = moved(cylinder(0.105, 0.01), (-0.09, 0.02, top + 0.075))
    cloth = union(moved(box((0.09, 0.16, 0.02), 0.01), (-0.17, 0.11, top + 0.10)), moved(box((0.09, 0.02, 0.14), 0.01), (-0.17, 0.19, top + 0.03)))
    kettle = union(moved(ellipsoid((0.085, 0.085, 0.075)), (0.15, -0.03, top + 0.085)), limb((0.19, 0.03, top + 0.08), (0.24, 0.09, top + 0.15), 0.014), limb((0.09, -0.03, top + 0.14), (0.15, -0.03, top + 0.22), 0.010), limb((0.15, -0.03, top + 0.22), (0.21, -0.03, top + 0.14), 0.010))
    linen = union(*[moved(box((0.34, 0.24, 0.05), 0.02), (0, 0, 0.28 + 0.055 * i)) for i in range(3)])
    return solid([tile_part(table, mat("wood", 0.5, 3, bias=0.9)), tile_part(basin, mat("white", 0.2, 4, bias=1.1)), tile_part(water, mat("ornament", 0.2, 5, bias=1.3)), tile_part(cloth, mat("red", 0.3, 6, bias=1.1)),
                  tile_part(kettle, mat("blue", 0.3, 7, bias=1.2)), tile_part(linen, mat("felt", 0.5, 8, bias=0.9))], (0.50, 0.36), 0.9, "x")


def drape(axis, is_padded):
    """A rod across a doorway and a curtain of felt drawn aside. Later two layers, quilted, with a border and a valance."""
    lng = TILE * 0.92
    y = 0.10
    rod = union(limb((-lng / 2, y, DOOR_H), (lng / 2, y, DOOR_H), 0.020), *[limb((x, y, 0), (x, y, DOOR_H), 0.026) for x in (-lng / 2, lng / 2)], *[moved(ellipsoid((0.035, 0.035, 0.035)), (x, y, DOOR_H)) for x in (-lng / 2, lng / 2)])

    def fall(x0, wide, thick):
        def f(p):
            z = np.clip(p[..., 2] / DOOR_H, 0, 1)
            tied = 1 - 0.42 * np.exp(-((z - 0.42) / 0.14) ** 2)                  # held by a cord at the height of a hand
            fold = 0.020 * np.sin((p[..., 0] - x0) * 46)
            return np.maximum(np.maximum(np.abs(p[..., 0] - x0) - wide * tied, np.abs(p[..., 1] - y - fold) - thick), np.abs(p[..., 2] - DOOR_H / 2 - 0.01) - DOOR_H / 2 + 0.04) * 0.6
        return f

    def felt(q, n):
        r, b = np.full(len(q), I["felt" if not is_padded else "deel"]), (n3(q, 6, 3) - 0.5) * 0.7 + (0.5 if not is_padded else 1.0) + 0.5 * np.sin(q[:, 0] * 46)
        cord = np.abs(q[:, 2] - DOOR_H * 0.42) < 0.03
        r[cord], b[cord] = I["sash"], 1.2
        if is_padded:
            edge = (q[:, 2] < 0.20) & (q[:, 2] > 0.10)
            r[edge], b[edge] = I["sash"], 0.9
            quilt = np.abs(((q[:, 2] * 4.2 + q[:, 0] * 3.0) % 1) - 0.5) > 0.44
            b[quilt & ~edge & ~cord] -= 0.9
        else:
            stripe = np.abs(q[:, 2] - 0.16) < 0.025
            r[stripe], b[stripe] = I["blood"], 0.9
        return r, b
    sides = [(-lng / 2 + 0.13, 0.13, 0.040)] if not is_padded else [(-lng / 2 + 0.15, 0.15, 0.060), (lng / 2 - 0.11, 0.10, 0.060)]
    parts = [_front(axis, rod, mat("wood", 0.4, 3, bias=0.9)), _front(axis, union(*[fall(*side) for side in sides]), felt)]
    if is_padded:
        valance = moved(box((lng, 0.07, 0.20), 0.01), (0, y, DOOR_H - 0.09))

        def border(q, n):
            r, b = np.full(len(q), I["deel"]), np.full(len(q), 0.9)
            x = (q[:, 0] + 3) % 0.22 - 0.11
            z = q[:, 2] - DOOR_H + 0.09
            horn = (np.abs(np.hypot(np.abs(x) - 0.045, z) - 0.035) < 0.013) | (np.abs(z + 0.085) < 0.014)
            r[horn], b[horn] = I["sash"], 1.3
            return r, b
        parts.append(_front(axis, valance, border))
    size = (lng, 0.2) if axis == "x" else (0.2, lng)
    return dict(parts=parts, size=size, slice=axis, height=DOOR_H, sight=False, solids=[], no_shadow=True)


CATALOGUE = {
    "water_barrel": water_barrel, "water_tank": water_tank, "kitchen_rail": kitchen_rail, "cook_block": cook_block,
    **with_open("jar_rack", jar_rack), **with_open("parts_cabinet", parts_cabinet), **with_open("medicine_chest", medicine_chest), "care_stand": care_stand,
    "felt_drape_x": lambda: drape("x", False), "felt_drape_y": lambda: drape("y", False), "quilt_drape_x": lambda: drape("x", True), "quilt_drape_y": lambda: drape("y", True),
}
