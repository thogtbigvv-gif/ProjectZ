"""What stands, lies and hangs on the upper floors of block 14. See prop_kit for the axes.

Most of it tells something about those who lived there. What can be opened or read is wired up in
tools/bake/prop_baker.gd; things without a footprint (`solids=[]`) lie on the floor and are in nobody's way.
"""
from __future__ import annotations

import numpy as np

from prop_kit import I, _front, hollow, inside, leaf, lettering, mat, n3, rusty, solid, wall_prop, with_open
from render import TILE, box, cylinder, ellipsoid, limb, moved, tile_part, union

FLIGHT = (1.24, 2.62)


def flat(parts, size, **meta):
    """Lies on the floor: one walks over it."""
    return dict(parts=parts, size=size, height=0.05, sight=False, solids=[], **meta)


def stairs_up():
    """The flight of props_homes.stair_block() after somebody has cleared it."""
    steps = [moved(box((1.18, 0.30, 0.19 * (i + 1))), (0, 1.15 - 0.29 * i, 0.095 * (i + 1))) for i in range(8)]
    rail = union(limb((0.58, 1.25, 0.95), (0.58, -0.95, 2.35), 0.03), *[limb((0.58, 1.15 - 0.58 * i, 0.38 * i + 0.2), (0.58, 1.15 - 0.58 * i, 0.38 * i + 1.0), 0.02) for i in range(4)])

    def worn(q, n):
        r, b = mat("concrete", 0.8, 3, bias=0.1)(q, n)
        b[(n[:, 2] > 0.5) & (np.abs(q[:, 0] - 0.05) < 0.28)] += 0.35             # where everybody walked
        return r, b
    return solid([tile_part(union(*steps), worn), tile_part(rail, mat("green", 0.5, 4, bias=0.2), outline=False)], FLIGHT, 2.3, sight=True) | {"slice": "y"}


def stairs_down():
    """The way down is a hole in the floor: the first steps, then darkness, and a railing around it."""
    def hole(q, n):
        y = q[:, 1]
        step = np.floor((1.25 - y) / 0.29)
        r, b = np.full(len(q), I["concrete"]), 0.6 - step * 0.62 + (n3(q, 5, 3) - 0.5) * 0.5
        b[((1.25 - y) % 0.29) < 0.05] -= 1.0
        wall = q[:, 0] < -0.56 + (1.25 - y) * 0.10
        r[wall], b[wall] = I["green"], (0.4 - step * 0.45)[wall]
        return r, b
    floor = moved(box((1.18, 2.50, 0.01)), (0, 0, 0.006))
    posts = [(0.58, 1.22), (0.58, 0.40), (0.58, -0.42), (0.58, -1.24), (-0.58, -1.24)]
    rail = union(limb((0.58, 1.22, 0.92), (0.58, -1.24, 0.92), 0.032), limb((0.58, -1.24, 0.92), (-0.58, -1.24, 0.92), 0.032), limb((0.58, 1.22, 0.45), (0.58, -1.24, 0.45), 0.016),
                 limb((0.58, -1.24, 0.45), (-0.58, -1.24, 0.45), 0.016), *[limb((x, y, 0), (x, y, 0.92), 0.022) for x, y in posts])
    return solid([tile_part(floor, hole, casts_shadow=False), tile_part(rail, mat("green", 0.5, 4, bias=0.2), outline=False)], FLIGHT, 0.95) | {"slice": "y"}


def mailboxes(axis, is_open=False):
    """Ten sheet metal letter boxes on a painted board. Four have been forced open, one still has a paper in it."""
    lng, z0, z1 = 0.98, 0.72, 1.56
    board = moved(box((lng + 0.10, 0.05, 1.66)), (0, -0.09, 0.83))
    case = moved(box((lng, 0.20, z1 - z0), 0.005), (0, 0.02, (z0 + z1) / 2))
    columns, rows = 2, 5
    forced = {(c, r) for c in range(columns) for r in range(rows)} if is_open else {(0, 1), (1, 3), (1, 0), (0, 4)}
    paper = moved(box((0.22, 0.10, 0.03)), (0.20, 0.14, 1.03))
    flaps = union(*[moved(box((0.03, 0.15, 0.12)), ((c - 0.5) * lng / 2 - 0.20, 0.19, z0 + (z1 - z0) * (r + 0.5) / rows)) for c, r in forced])

    def boxes(q, n):
        r, b = np.full(len(q), I["blue"]), (n3(q, 6, 3) - 0.5) * 1.2 + 0.6
        front = n[:, 1] > 0.5
        c = np.floor((q[:, 0] + lng / 2) / lng * columns).astype(int)
        row = np.floor((q[:, 2] - z0) / (z1 - z0) * rows).astype(int)
        u, v = ((q[:, 0] + lng / 2) / lng * columns) % 1, ((q[:, 2] - z0) / (z1 - z0) * rows) % 1
        b[front & ((u < 0.05) | (u > 0.95) | (v < 0.10) | (v > 0.93))] -= 1.7
        slot = front & (np.abs(v - 0.74) < 0.07) & (np.abs(u - 0.5) < 0.30)
        b[slot] = -1.6
        rust = n3(q, 7, 9) > 0.70
        r[rust & front], b[rust & front] = I["rust"], 0.3
        for cc, rr in forced:
            hole = front & (c == cc) & (row == rr) & (u > 0.07) & (u < 0.93) & (v > 0.12) & (v < 0.90)
            r[hole], b[hole] = I["dark"], -0.6
        return r, b
    return solid([_front(axis, board, mat("green", 0.7, 5, bias=0.1)), _front(axis, case, boxes), _front(axis, flaps, mat("blue", 0.7, 6, bias=0.6)), _front(axis, paper, mat("white", 0.4, 7, bias=0.8))],
                 (lng + 0.10, 0.26), 1.7, axis)


def meter_box():
    """Electric meters of the whole floor behind a sheet metal door that nobody locked any more."""
    case = moved(box((0.86, 0.16, 0.92), 0.01), (0.70, 0.08, 1.42))
    door = moved(box((0.03, 0.62, 0.90)), (0.25, 0.40, 1.42))

    def inside(q, n):
        r, b = np.full(len(q), I["dark"]), (n3(q, 6, 3) - 0.5) * 0.6 + 0.5
        front = n[:, 1] > 0.5
        rim = front & ((np.abs(q[:, 0] - 0.70) > 0.39) | (np.abs(q[:, 2] - 1.42) > 0.42))
        r[rim | ~front], b[rim | ~front] = I["metal"], 0.7
        for x in (0.52, 0.86):
            for z in (1.24, 1.58):
                one = front & (np.abs(q[:, 0] - x) < 0.11) & (np.abs(q[:, 2] - z) < 0.11)
                r[one], b[one] = I["dark"], 2.2
                dial = one & (np.abs(q[:, 2] - z - 0.03) < 0.035) & (np.abs(q[:, 0] - x) < 0.08)
                r[dial], b[dial] = I["white"], 0.9
        return r, b
    wires = union(limb((0.52, 0.17, 2.6), (0.52, 0.17, 1.88), 0.014), limb((0.86, 0.17, 1.00), (0.98, 0.17, 0.55), 0.012), limb((0.98, 0.17, 0.55), (0.90, 0.20, 0.42), 0.012))
    return wall_prop([(case, inside), (door, rusty("metal", 6, 0.66)), (wires, "dark")], "n")


def suitcase():
    """Packed, unpacked, and left open: something in it was not worth carrying after all."""
    low = moved(box((0.78, 0.50, 0.17), 0.02), (0, 0.06, 0.09))
    lid = lambda q: box((0.78, 0.05, 0.50), 0.02)(np.stack([q[:, 0], (q[:, 1] + 0.25) * 0.94 + (q[:, 2] - 0.38) * 0.34, -(q[:, 1] + 0.25) * 0.34 + (q[:, 2] - 0.38) * 0.94], -1))
    clothes = union(moved(ellipsoid((0.30, 0.18, 0.11)), (-0.06, 0.06, 0.20)), moved(ellipsoid((0.15, 0.13, 0.09)), (0.22, 0.10, 0.21)))
    sleeve = union(limb((-0.20, 0.24, 0.20), (-0.30, 0.44, 0.05), 0.055), limb((-0.30, 0.44, 0.05), (-0.16, 0.60, 0.03), 0.045))
    return solid([tile_part(low, mat("rust", 0.6, 3, bias=0.6)), tile_part(lid, mat("wood", 0.6, 4, bias=0.5)), tile_part(clothes, mat("deel", 0.9, 5, bias=0.9)), tile_part(sleeve, mat("jeans", 0.7, 6, bias=0.9))],
                 (0.80, 0.56), 0.6)


def tv_stand(is_open=False):
    """A television that was carried up five floors by four men, on a stand with a drawer."""
    stand = moved(box((0.92, 0.44, 0.50), 0.01), (0, 0, 0.27))
    case = moved(box((0.74, 0.42, 0.54), 0.02), (0, 0, 0.80))
    doily = moved(box((0.50, 0.44, 0.012)), (0, 0.02, 1.075))
    vase = moved(cylinder(0.05, 0.16, 0.01), (0.12, 0, 1.16))

    def screen(q, n):
        r, b = np.full(len(q), I["wood"]), (n3(q, 5, 3) - 0.5) * 0.8 + 0.2
        front = n[:, 1] > 0.5
        glass = front & (np.abs(q[:, 0] + 0.08) < 0.24) & (np.abs(q[:, 2] - 0.82) < 0.19)
        r[glass], b[glass] = I["glass"], 0.3 + (np.abs(q[glass, 0] + q[glass, 2] - 0.86) < 0.05) * 1.3
        side = front & (q[:, 0] > 0.20)
        r[side], b[side] = I["dark"], 0.9
        knob = side & ((np.hypot(q[:, 0] - 0.28, q[:, 2] - 0.94) < 0.045) | (np.hypot(q[:, 0] - 0.28, q[:, 2] - 0.82) < 0.045))
        r[knob], b[knob] = I["metal"], 1.4
        return r, b

    def drawer(q, n):
        r, b = np.full(len(q), I["wood"]), (n3(q, 5, 7) - 0.5) * 0.8 - 0.2
        b[(n[:, 1] > 0.5) & ((np.abs(q[:, 2] - 0.30) < 0.012) | (np.abs(np.abs(q[:, 0]) - 0.42) < 0.012))] -= 1.6
        return r, b
    out, front = [], drawer
    if is_open:
        holes = [(-0.39, 0.39, 0.06, 0.28)]
        out = [tile_part(union(leaf("x", 0.44, -0.42, 0.41, 0.04, 0.29), leaf("x", 0.44, 0.42, -0.41, 0.04, 0.29)), mat("wood", 0.6, 9, bias=0.4)),
               tile_part(union(moved(box((0.26, 0.24, 0.05)), (-0.18, 0.02, 0.09)), moved(box((0.22, 0.22, 0.05)), (-0.16, 0.02, 0.14))), mat("red", 0.6, 8, bias=-0.5))]
        stand, front = hollow(stand, 0.44, holes), inside(drawer, 0.44, holes)
    return solid(out + [tile_part(stand, front), tile_part(case, screen), tile_part(doily, mat("white", 0.5, 5, bias=0.8)), tile_part(vase, mat("ornament", 0.4, 6, bias=1.0))], (0.94, 0.46), 1.2, "x")


def ham_desk():
    """The desk of somebody who talked to the whole Union: a receiver, a transmitter, headphones, and a log."""
    top = moved(box((1.30, 0.58, 0.05), 0.01), (0, 0, 0.74))
    legs = union(*[moved(box((0.06, 0.06, 0.72)), (x, y, 0.36)) for x in (-0.60, 0.60) for y in (-0.24, 0.24)], moved(box((1.24, 0.03, 0.40)), (0, -0.25, 0.52)))
    receiver = moved(box((0.56, 0.30, 0.30), 0.01), (-0.30, -0.12, 0.92))
    sender = moved(box((0.40, 0.30, 0.42), 0.01), (0.32, -0.12, 0.98))

    def dials(q, n):
        r, b = np.full(len(q), I["green"]), (n3(q, 6, 3) - 0.5) * 0.7 + 0.5
        front = n[:, 1] > 0.5
        scale = front & (np.abs(q[:, 0] + 0.30) < 0.20) & (np.abs(q[:, 2] - 0.99) < 0.045)
        r[scale], b[scale] = I["sash"], 1.6 - ((q[scale, 0] * 30) % 1 < 0.25) * 1.6
        for x in (-0.48, -0.36, -0.12):
            k = front & (np.hypot(q[:, 0] - x, q[:, 2] - 0.86) < 0.04)
            r[k], b[k] = I["dark"], 1.6
        return r, b

    def meters(q, n):
        r, b = np.full(len(q), I["metal"]), (n3(q, 6, 5) - 0.5) * 0.7 + 0.2
        front = n[:, 1] > 0.5
        for x in (0.23, 0.41):
            k = front & (np.hypot(q[:, 0] - x, q[:, 2] - 1.08) < 0.065)
            r[k], b[k] = I["white"], 0.9
            hand = k & (np.abs(q[:, 0] - x - (q[:, 2] - 1.05) * 0.4) < 0.012)
            r[hand], b[hand] = I["dark"], 0.0
        k = front & (np.hypot(q[:, 0] - 0.32, q[:, 2] - 0.90) < 0.06)
        r[k], b[k] = I["dark"], 1.6
        return r, b
    phones = union(moved(ellipsoid((0.06, 0.05, 0.06)), (-0.06, 0.16, 0.82)), moved(ellipsoid((0.06, 0.05, 0.06)), (0.12, 0.17, 0.82)), limb((-0.06, 0.16, 0.87), (0.03, 0.14, 0.93), 0.016), limb((0.03, 0.14, 0.93), (0.12, 0.17, 0.87), 0.016))
    log = moved(box((0.28, 0.20, 0.025)), (-0.38, 0.17, 0.777))
    wire = union(limb((0.50, -0.24, 1.15), (0.58, -0.28, 1.9), 0.012), limb((0.58, -0.28, 1.9), (0.60, -0.28, 2.3), 0.012))
    return solid([_front("x", top, mat("wood", 0.7, 4, bias=0.4)), _front("x", legs, mat("wood", 0.5, 5, bias=-0.5)), _front("x", receiver, dials), _front("x", sender, meters),
                  _front("x", phones, mat("dark", 0.3, 6, bias=1.2)), _front("x", log, mat("white", 0.4, 7, bias=0.7)), _front("x", wire, "metal")], (1.30, 0.58), 1.3, "x")


def rope_end():
    """A cast iron radiator, and the knotted sheets that somebody tied to it and threw over the balcony."""
    ribs = union(*[moved(box((0.075, 0.13, 0.62), 0.03), (-0.44 + 0.098 * i, 0, 0.42)) for i in range(10)])
    pipe = union(limb((-0.50, 0, 0.18), (0.62, 0, 0.18), 0.03), limb((-0.50, 0, 0.66), (0.62, 0, 0.66), 0.03))
    knot = union(moved(ellipsoid((0.10, 0.09, 0.08)), (0.06, 0.02, 0.76)), limb((0.06, 0.05, 0.70), (0.10, 0.07, 0.30), 0.05), limb((0.10, 0.07, 0.30), (0.00, 0.07, 0.72), 0.05))
    away = union(limb((0.06, 0.02, 0.78), (0.10, 0.16, 1.00), 0.055), limb((0.10, 0.16, 1.00), (0.12, 0.42, 1.02), 0.055))

    def sheet(q, n):
        r, b = np.full(len(q), I["white"]), (n3(q, 6, 3) - 0.5) * 1.0 + 0.2
        flower = n3(q, 9, 8) > 0.72
        r[flower] = I["deel"]
        return r, b
    return solid([tile_part(union(ribs, pipe), mat("white", 0.6, 3, bias=-0.3)), tile_part(knot, sheet), tile_part(away, sheet)], (1.10, 0.20), 1.0)


def sheet_rope(axis):
    """The other end of it: down the front of the block, not quite to the ground."""
    drop = 2 * 2.6 + 0.9
    links, parts = 9, []
    rng = np.random.default_rng(3)
    x, z = TILE / 2 + 0.12, 1.30
    out = 0.90
    for i in range(links):
        nx, nz = TILE / 2 + 0.12 + rng.uniform(-0.05, 0.05), z - drop / links
        parts.append((limb((x, out, z), (nx, out, nz), 0.05, 0.062), ("white", "deel", "blue")[i % 3]))
        parts.append((moved(ellipsoid((0.085, 0.07, 0.07)), (nx, out, nz)), ("white", "deel", "blue")[i % 3]))
        x, z = nx, nz
    items = [(f, mat(r, 0.6, 3 + k, bias=0.6 if r == "white" else 0.9)) for k, (f, r) in enumerate(parts)]
    return wall_prop(items, axis, lift=drop) | {"canvas": (240, 520, 120, 400, 18.0, 150)}


def wall_carpet(axis, ramp="deel", trim="sash"):
    """The carpet hangs on the wall behind the bed: it keeps the cold of the concrete away."""
    cloth = moved(box((1.16, 0.03, 0.98)), (TILE / 2, 0.02, 1.42))

    def woven(q, n):
        x, z = (q[:, 0] - TILE / 2) / 0.58, (q[:, 2] - 1.42) / 0.49
        r, b = np.full(len(q), I[ramp]), (n3(q, 9, 3) - 0.5) * 0.6 + 0.6
        edge = (np.abs(x) > 0.86) | (np.abs(z) > 0.84)
        r[edge], b[edge] = I[trim], 0.1
        line = (np.abs(np.abs(x) - 0.76) < 0.03) | (np.abs(np.abs(z) - 0.72) < 0.03)
        r[line], b[line] = I["dark"], 1.0
        d = np.abs(x) * 1.1 + np.abs(z)
        for lo, hi, colour, tone in ((0.0, 0.16, trim, 0.9), (0.28, 0.40, "ornament", 0.9), (0.52, 0.58, trim, 0.3)):
            ring = (d >= lo) & (d < hi) & ~edge & ~line
            r[ring], b[ring] = I[colour], tone
        return r, b
    return wall_prop([(cloth, woven), (moved(cylinder(0.02, 0.02), (TILE / 2, 0.02, 1.92)), "dark")], axis)


def photo_wall(axis):
    """Four generations in small frames. One has been taken along: the wallpaper is paler there."""
    frames = [(0.34, 1.70, 0.13, 0.16), (0.70, 1.78, 0.17, 0.12), (1.06, 1.68, 0.12, 0.15), (0.44, 1.34, 0.10, 0.12), (1.00, 1.32, 0.16, 0.12)]
    shapes = union(*[moved(box((w * 2, 0.035, h * 2), 0.005), (x, 0.02, z)) for x, z, w, h in frames])
    gap = moved(box((0.26, 0.008, 0.26)), (0.72, 0.004, 1.40))

    def m(q, n):
        r, b = np.full(len(q), I["wood"]), np.full(len(q), 0.9)
        for i, (x, z, w, h) in enumerate(frames):
            inner = (np.abs(q[:, 0] - x) < w - 0.03) & (np.abs(q[:, 2] - z) < h - 0.03) & (n[:, 1] > 0.5)
            r[inner], b[inner] = I["straw"], 0.4
            for k in range(2 + i % 2):
                cx = x + (k - 0.5 - 0.5 * (i % 2)) * w * 0.62
                body = inner & (((q[:, 0] - cx) / (w * 0.28)) ** 2 + ((q[:, 2] - z + h * 0.55) / (h * 0.75)) ** 2 < 1)
                r[body], b[body] = I[("jeans", "deel", "wood")[(i + k) % 3]], 0.8
                head = inner & (np.hypot(q[:, 0] - cx, q[:, 2] - z - h * 0.32) < h * 0.27)
                r[head], b[head] = I["skin"], 0.9
        return r, b
    return wall_prop([(shapes, m), (gap, mat("plaster", 0.3, 4, bias=0.9))], axis)


def calendar(axis):
    """The year in one sheet. The days are crossed out in red until the twenty-sixth of November."""
    sheet = moved(box((0.46, 0.012, 0.62)), (TILE / 2, 0.008, 1.52))

    def m(q, n):
        r, b = np.full(len(q), I["white"]), np.full(len(q), 0.6)
        x, z = q[:, 0] - TILE / 2, q[:, 2] - 1.52
        picture = z > 0.08
        r[picture], b[picture] = I["blue"], 1.2
        hill = picture & (z < 0.13 + 0.05 * np.sin(x * 14))
        r[hill], b[hill] = I["green"], 1.0
        cell = ~picture & (np.abs(x) < 0.20) & (z > -0.27) & (((x + 0.2) * 17 % 1) < 0.6) & (((z + 0.3) * 17 % 1) < 0.6)
        crossed = cell & (z > -0.21)
        r[cell], b[cell] = I["concrete"], 0.8
        r[crossed], b[crossed] = I["red"], 1.4
        return r, b
    return wall_prop([(sheet, m)], axis)


def roof_ladder():
    """Iron rungs up to the hatch in the ceiling. A chain holds the hatch."""
    rails = union(limb((0.45, 0.10, 0.25), (0.45, 0.10, 2.62), 0.025), limb((0.85, 0.10, 0.25), (0.85, 0.10, 2.62), 0.025))
    rungs = union(*[limb((0.45, 0.10, 0.42 + 0.30 * i), (0.85, 0.10, 0.42 + 0.30 * i), 0.02) for i in range(8)])
    chain = union(*[moved(ellipsoid((0.035, 0.03, 0.045)), (0.85 + 0.03 * (i % 2), 0.13, 2.45 - 0.075 * i)) for i in range(7)], moved(box((0.10, 0.05, 0.11), 0.01), (0.87, 0.14, 1.90)))
    return wall_prop([(union(rails, rungs), rusty("metal", 4, 0.60)), (chain, mat("metal", 0.4, 5, bias=1.2))], "n")


def toys_floor():
    """A wooden horse, bricks, and a lorry with three wheels."""
    horse = union(moved(ellipsoid((0.13, 0.05, 0.06)), (-0.20, 0.10, 0.17)), limb((-0.10, 0.10, 0.19), (-0.04, 0.10, 0.31), 0.03), moved(ellipsoid((0.055, 0.03, 0.03)), (-0.01, 0.10, 0.32)),
                  *[limb((-0.20 + dx, 0.10 + dy, 0.15), (-0.20 + dx * 1.2, 0.10 + dy, 0.02), 0.016) for dx in (-0.09, 0.09) for dy in (-0.03, 0.03)])
    bricks = union(*[moved(box((0.09, 0.09, 0.09)), (x, y, z)) for x, y, z in ((0.16, -0.20, 0.045), (0.27, -0.16, 0.045), (0.20, -0.18, 0.135), (0.02, -0.28, 0.045), (0.38, 0.02, 0.045))])
    lorry = union(moved(box((0.26, 0.14, 0.08)), (0.20, 0.24, 0.10)), moved(box((0.09, 0.14, 0.15)), (0.30, 0.24, 0.14)))
    return flat([tile_part(horse, mat("pack", 0.5, 3, bias=0.8)), tile_part(bricks, mat("blue", 0.6, 4, bias=1.2)), tile_part(lorry, mat("red", 0.6, 5, bias=1.0))], (0.9, 0.7))


def tins_floor():
    """Everything there was to eat, emptied and licked clean."""
    rng = np.random.default_rng(8)
    stand = [moved(cylinder(0.055, 0.11, 0.005), (x, y, 0.055)) for x, y in ((-0.22, -0.12), (-0.08, -0.16), (0.10, -0.10), (-0.16, 0.02))]
    lying = [limb((x, y, 0.05), (x + 0.10 * np.cos(a), y + 0.10 * np.sin(a), 0.05), 0.05) for x, y, a in ((0.20, 0.12, 0.6), (-0.02, 0.20, 2.0), (0.32, -0.10, 1.2))]
    bottle = limb((-0.32, 0.18, 0.045), (-0.08, 0.30, 0.045), 0.045, 0.02)

    def tin(q, n):
        r, b = np.full(len(q), I["metal"]), (n3(q, 7, 3) - 0.5) * 1.0 + 0.9
        label = (np.abs(n[:, 2]) < 0.5) & (np.abs(q[:, 2] - 0.055) < 0.035)
        r[label] = I["red"]
        inside = (n[:, 2] > 0.5) & (q[:, 2] > 0.10)
        r[inside], b[inside] = I["dark"], 0.6
        return r, b
    crumbs = union(*[moved(box((0.05, 0.03, 0.01)), (rng.uniform(-0.4, 0.4), rng.uniform(-0.3, 0.3), 0.008)) for _ in range(9)])
    return flat([tile_part(union(*stand), tin), tile_part(union(*lying), mat("metal", 0.7, 5, bias=0.7)), tile_part(bottle, mat("pine", 0.4, 6, bias=1.4)), tile_part(crumbs, mat("felt", 0.8, 7, bias=-0.6))], (0.9, 0.7))


def snow_drift():
    """What a broken window lets in over a month."""
    heap = union(moved(ellipsoid((0.62, 0.42, 0.13)), (0, -0.05, 0.0)), moved(ellipsoid((0.34, 0.30, 0.17)), (-0.22, -0.18, 0.0)), moved(ellipsoid((0.30, 0.36, 0.09)), (0.38, 0.10, 0.0)), k=0.08)
    return flat([tile_part(heap, mat("snow", 0.6, 3, bias=0.5), casts_shadow=False)], (1.3, 0.9))


def bedding():
    """Mattresses pushed together in the warmest corner: more people slept here than live in one flat."""
    pads = union(moved(box((0.80, 1.60, 0.13), 0.04), (-0.44, 0, 0.07)), moved(box((0.76, 1.56, 0.12), 0.04), (0.40, 0.06, 0.07)))
    quilts = union(moved(ellipsoid((0.38, 0.56, 0.11)), (-0.42, 0.18, 0.16)), moved(ellipsoid((0.34, 0.44, 0.10)), (0.42, 0.26, 0.15)))
    pillows = union(*[moved(ellipsoid((0.18, 0.13, 0.07)), (x, y, 0.17)) for x, y in ((-0.60, -0.62), (-0.24, -0.60), (0.22, -0.56), (0.58, -0.58))])

    def patch(q, n):
        c = (np.floor(q[:, 0] * 6) + np.floor(q[:, 1] * 6)) % 3
        return np.choose(c.astype(int), [I["deel"], I["blue"], I["straw"]]), (n3(q, 5, 3) - 0.5) * 0.8 + 0.5
    return solid([tile_part(pads, mat("felt", 0.7, 4, bias=-0.7)), tile_part(quilts, patch), tile_part(pillows, mat("white", 0.6, 5, bias=0.1))], (1.70, 1.66), 0.3)


def window_sign(axis):
    """A sheet on the inside of the window: painted letters, meant for somebody outside."""
    cloth = moved(box((1.06, 0.015, 0.46)), (TILE / 2, 0.05, 1.18))
    text = lettering("АМЬД", 8, TILE / 2, 1.17)

    def m(q, n):
        r, b = np.full(len(q), I["white"]), (n3(q, 6, 3) - 0.5) * 0.8 + 0.4
        ink = text(q, n)
        r[ink], b[ink] = I["red"], 0.8
        return r, b
    return wall_prop([(cloth, m)], axis)


def sled():
    """A child's sled with a rope, leaning nowhere: it was too small for four."""
    runners = union(*[limb((-0.36, y, 0.03), (0.30, y, 0.03), 0.022) for y in (-0.16, 0.16)], *[limb((0.30, y, 0.03), (0.46, y, 0.20), 0.022) for y in (-0.16, 0.16)])
    slats = union(*[moved(box((0.74, 0.07, 0.025)), (-0.02, y, 0.17)) for y in (-0.15, -0.05, 0.05, 0.15)])
    posts = union(*[limb((x, y, 0.03), (x, y, 0.17), 0.016) for x in (-0.28, 0.20) for y in (-0.16, 0.16)])
    rope = union(limb((0.46, -0.16, 0.20), (0.62, 0.04, 0.03), 0.012), limb((0.62, 0.04, 0.03), (0.46, 0.16, 0.20), 0.012))
    return solid([tile_part(union(runners, posts), rusty("metal", 4, 0.62), outline=False), tile_part(slats, mat("red", 0.8, 5, bias=0.9)), tile_part(rope, "pack")], (0.90, 0.40), 0.25)


CATALOGUE = {
    "stairs_up": stairs_up, "stairs_down": stairs_down, **with_open("mailboxes_y", lambda o: mailboxes("y", o)), "meter_box_n": meter_box, "suitcase": suitcase, **with_open("tv_stand", tv_stand), "ham_desk": ham_desk,
    "rope_end": rope_end, "sheet_rope_n": lambda: sheet_rope("n"),
    "wall_carpet_n": lambda: wall_carpet("n"), "wall_carpet_w": lambda: wall_carpet("w", "blue", "straw"), "photo_wall_n": lambda: photo_wall("n"), "photo_wall_w": lambda: photo_wall("w"),
    "calendar_n": lambda: calendar("n"), "calendar_w": lambda: calendar("w"), "roof_ladder_n": roof_ladder, "window_sign_n": lambda: window_sign("n"),
    "toys_floor": toys_floor, "tins_floor": tins_floor, "snow_drift": snow_drift, "bedding": bedding, "sled": sled,
}
