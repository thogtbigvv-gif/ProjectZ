"""The siblings' house: its roof, what the family owned, and what one can add to it later.
See prop_kit for the axes.
"""
from __future__ import annotations

import numpy as np

import noise
from prop_kit import I, _front, mat, n3, solid, wall_prop, with_open
from render import TILE, box, cut, cylinder, ellipsoid, limb, moved, tile_part, union
from tiles import THICK, WALL_H

# In tiles. Must be the size of Blueprints.family_house().
HOUSE = (8, 6)
CHIMNEY = (3.0, 3.36)                 # above the stove


def house_roof(is_mended=False, is_fine=False):
    """Corrugated sheets, once red, over a gable of painted boards. The origin is the far corner of the house.
    Mended: the rust is gone, some sheets are new, and the chimney has got a hood. Must keep the size.
    Fine: painted deep blue, with a white ridge and horns on the gable."""
    lng, dep = HOUSE[0] * TILE, HOUSE[1] * TILE
    ridge, slope, eave = WALL_H + 1.55, 1.55 / (dep / 2), 0.32
    tilt = np.sqrt(1 + slope * slope)

    def local(p):
        return p[..., 0] - lng / 2, np.abs(p[..., 1] - dep / 2), p[..., 2]

    def p_side(p):
        return p[..., 1] - dep / 2

    def sheets(p):
        x, y, z = local(p)
        return np.maximum(np.maximum(np.abs((z - (ridge - y * slope)) / tilt) - 0.05, np.abs(x) - lng / 2 - eave), y - dep / 2 - eave) * 0.9

    def gable(p):
        x, y, z = local(p)
        return np.maximum(np.maximum((z - (ridge - y * slope)) / tilt, WALL_H - 0.02 - z), np.maximum(np.abs(x) - lng / 2, y - dep / 2)) * 0.9

    def tin(q, n):
        x, y, z = local(q)
        r = np.full(len(q), I["red"])
        b = np.sin(q[:, 0] * 2 * np.pi * 4.2) * 0.55 + (noise.fbm(q[:, 0] / 6 + 3, q[:, 1] / 6 + 3, 4, 32, 4, 3) - 0.5) * 1.5 + 0.2
        if is_mended:
            b = np.sin(q[:, 0] * 2 * np.pi * 4.2) * 0.55 + (noise.fbm(q[:, 0] / 6 + 3, q[:, 1] / 6 + 3, 4, 32, 4, 3) - 0.5) * 0.7 + 0.55
            row, col = np.floor(y / tilt / 1.45), np.floor((q[:, 0] + 0.7 * (np.floor(y / tilt / 1.45) % 2)) / 1.9)
            new = noise.cells(col / 16 + 0.01, (row + 4 * (p_side(q) > 0)) / 16 + 0.01, 16, 64, 5) > 0.74
            r[new], b[new] = I["metal"], b[new] + 0.7
            b[np.abs(((q[:, 0] + 0.7 * (row % 2)) % 1.9) - 0.02) < 0.03] -= 0.9
            if is_fine:
                r[:], b = I["blue"], np.sin(q[:, 0] * 2 * np.pi * 4.2) * 0.55 + 0.05
                trim = (y < 0.16) | (y > dep / 2 + eave - 0.16)
                r[trim], b[trim] = I["white"], 0.9
        else:
            rust = noise.fbm(q[:, 0] / 4 + 3, q[:, 1] / 4 + 3, 4, 32, 8, 3) > 0.57
            r[rust] = I["rust"]
        b[(np.abs(((y / tilt) % 1.45) - 0.03) < 0.035)] -= 1.0
        up = n[:, 2] > 0.4
        cover = noise.fbm(q[:, 0] / 5 + 9, q[:, 1] / 5 + 9, 3, 32, 15, 3) + 0.05 * (y > dep / 2 - 0.9) > (0.60 if is_fine else 0.56 if is_mended else 0.47)
        r[up & cover], b[up & cover] = I["snow"], (0.25 + (noise.fbm(q[:, 0] / 4 + 3, q[:, 1] / 4 + 3, 6, 32, 5, 2) - 0.5) * 1.2)[up & cover]
        rim = up & ~cover & (noise.fbm(q[:, 0] / 5 + 9, q[:, 1] / 5 + 9, 3, 32, 15, 3) + 0.05 * (y > dep / 2 - 0.9) > (0.585 if is_fine else 0.545 if is_mended else 0.455))
        r[rim], b[rim] = I["snow"], -1.7
        return r, b

    def boards(q, n):
        r = np.full(len(q), I["blue"])
        b = (noise.cells(np.floor(q[:, 1] * 5) / 41 + 0.01, q[:, 1] * 0 + 0.5, 41, 64, 6) - 0.5) * 1.2 - ((q[:, 1] * 5) % 1 < 0.14) * 1.3 + 0.2
        y, z = q[:, 1] - dep / 2, q[:, 2] - WALL_H - 0.62
        hatch = (np.abs(y) < 0.34) & (np.abs(z) < 0.34)
        r[hatch], b[hatch] = I["white"], 0.0
        pane = (np.abs(y) < 0.27) & (np.abs(z) < 0.27) & (np.abs(y) > 0.03)
        r[pane], b[pane] = I["glass"], -0.6
        if is_fine:
            r[~hatch] = I["ornament"]
            for side in (-1, 1):
                curl = ~hatch & (np.abs(np.hypot(np.abs(y) - 0.86, z + 0.30 + 0.12 * (side > 0)) - 0.17 - 0.16 * (side > 0)) < 0.045) & (np.abs(y) < 1.3)
                r[curl], b[curl] = I["white"], 1.0
            hem = z < -0.48
            r[hem], b[hem] = I["white"], 0.7
        return r, b
    cx, cy = CHIMNEY[0] * TILE, CHIMNEY[1] * TILE
    stack = moved(box((0.52, 0.46, 1.9)), (cx, cy, ridge - 0.35))
    cap = moved(box((0.62, 0.56, 0.10)), (cx, cy, ridge + 0.62))

    def bricks(q, n):
        k = np.where(np.abs(n[:, 1]) > 0.5, q[:, 0], q[:, 1])
        row = np.floor(q[:, 2] * 8)
        joint = ((q[:, 2] * 8) % 1 < 0.22) | ((k * 4.4 + (row % 2) * 0.5) % 1 < 0.14)
        r, b = np.full(len(q), I["brick"]), (n3(q, 5, 3) - 0.5) * 1.2 + 0.3
        r[joint], b[joint] = I["concrete"], -0.5
        b[q[:, 2] > ridge + 0.42] -= 1.4
        return r, b
    top = [tile_part(cap, mat("concrete", 0.6, 4, snow_top=0.8))]
    if is_mended:
        hood = union(*[limb((cx + x, cy + y, ridge + 0.64), (cx + x, cy + y, ridge + 0.90), 0.025) for x in (-0.20, 0.20) for y in (-0.16, 0.16)])
        lid = union(moved(box((0.62, 0.56, 0.05)), (cx, cy, ridge + 0.92)), moved(box((0.34, 0.30, 0.08)), (cx, cy, ridge + 0.98)))
        top += [tile_part(hood, mat("metal", 0.3, 5)), tile_part(lid, mat("metal", 0.4, 6, bias=1.0))]
    return dict(parts=[tile_part(sheets, tin), tile_part(gable, boards), tile_part(stack, bricks)] + top,
                size=(1, 1), height=4.2, sight=False, no_shadow=True, wall="roof", canvas=(520, 400, 220, 150, 18.0, 160))


def home_stove():
    """Whitewashed brick stove that heats the wall behind it. A pot and a kettle stand on it."""
    lng, dep, h = 1.15, 0.62, 0.86
    block = cut(moved(box((lng, dep, h), 0.02), (0, 0, h / 2)), moved(box((0.36, 0.30, 0.30)), (-0.22, dep / 2, 0.40)))
    plate = moved(box((lng - 0.12, dep - 0.08, 0.035)), (0, 0.01, h + 0.01))
    stack = moved(box((0.46, 0.30, 1.75)), (0.24, -0.15, h + 0.85))
    pot = union(moved(cylinder(0.20, 0.16, 0.03), (-0.24, 0.04, h + 0.11)), moved(ellipsoid((0.20, 0.20, 0.06)), (-0.24, 0.04, h + 0.19)), limb((-0.24, 0.04, h + 0.24), (-0.24, 0.04, h + 0.28), 0.03))
    kettle = union(moved(ellipsoid((0.13, 0.12, 0.11)), (0.26, 0.14, h + 0.12)), limb((0.36, 0.17, h + 0.12), (0.45, 0.20, h + 0.22), 0.022))

    def lime(q, n):
        r, b = np.full(len(q), I["white"]), (n3(q, 4, 3) - 0.5) * 1.3 - 0.1
        x, z = q[:, 0], q[:, 2]
        front = n[:, 1] > 0.5
        soot = front & (np.hypot(x + 0.22, (z - 0.58) * 0.8) < 0.18 + 0.10 * n3(q, 7, 4)) & (z > 0.5)
        b[soot] -= 1.9
        base = z < 0.12
        r[base], b[base] = I["ornament"], -0.2
        band = front & (np.abs(z - 0.76) < 0.035)
        r[band], b[band] = I["ornament"], 0.4
        inside = (np.abs(x + 0.22) < 0.185) & (z > 0.24) & (z < 0.56) & (q[:, 1] < dep / 2 - 0.02) & (q[:, 1] > 0)
        r[inside], b[inside] = I["dark"], -0.6
        chip = n3(q, 9, 9) > 0.80
        r[chip & ~inside], b[chip & ~inside] = I["brick"], 0.0
        return r, b
    hatch = union(moved(box((0.44, 0.03, 0.05)), (-0.22, dep / 2 + 0.01, 0.58)), moved(box((0.44, 0.03, 0.05)), (-0.22, dep / 2 + 0.01, 0.23)), moved(box((0.10, 0.03, 0.34)), (-0.42, dep / 2 + 0.05, 0.40)))
    return solid([tile_part(block, lime), tile_part(plate, mat("dark", 0.5, 4, bias=0.9)), tile_part(stack, lime), tile_part(pot, mat("metal", 0.4, 6, bias=0.6)),
                  tile_part(kettle, mat("ornament", 0.4, 7, bias=0.8)), tile_part(hatch, mat("dark", 0.5, 8, bias=1.4))], (lng, dep), 1.4, "x")


def child_bed():
    """Her bed, painted sky blue. The rabbit has one ear left."""
    lng, wid = 1.62, 0.82
    frame = union(moved(box((lng, wid, 0.14)), (0, 0, 0.26)), *[moved(box((0.06, wid, h), 0.02), (x, 0, h / 2)) for x, h in ((-lng / 2, 0.74), (lng / 2, 0.52))])
    mattress = moved(box((lng - 0.1, wid - 0.06, 0.15), 0.05), (0, 0, 0.40))
    pillow = moved(ellipsoid((0.18, 0.28, 0.08)), (-lng / 2 + 0.28, 0, 0.50))
    quilt = moved(box((0.62, wid + 0.02, 0.17), 0.05), (0.42, 0, 0.425))

    def patches(q, n):
        c = (np.floor(q[:, 0] * 5.5) + 2 * np.floor(q[:, 1] * 5.5)) % 3
        return np.choose(c.astype(int), [I["red"], I["ornament"], I["straw"]]), (n3(q, 5, 3) - 0.5) * 0.8 + 0.7
    rabbit = union(moved(ellipsoid((0.07, 0.08, 0.10)), (-0.28, 0.26, 0.56)), moved(ellipsoid((0.055, 0.06, 0.055)), (-0.28, 0.26, 0.68)), limb((-0.28, 0.24, 0.70), (-0.30, 0.22, 0.82), 0.02))
    return solid([tile_part(frame, mat("ornament", 0.8, 2, bias=0.7)), tile_part(mattress, mat("white", 0.5, 3, bias=-0.1)), tile_part(pillow, mat("white", 0.3, 4, bias=0.4)),
                  tile_part(quilt, patches), tile_part(rabbit, mat("felt", 0.3, 5, bias=0.6))], (lng, wid), 0.74, "x")


def bookshelf(axis):
    """School books below, fairy tales within a child's reach, a globe on top."""
    lng, dep, h = 0.92, 0.32, 1.42
    case = cut(moved(box((lng, dep, h), 0.01), (0, 0, h / 2)), union(*[moved(box((lng - 0.10, dep, 0.30)), (0, 0.05, z)) for z in (0.26, 0.61, 0.96, 1.23)]))

    def spines(q, n):
        i = np.floor(q[:, 0] * 17 + 40)
        level = np.floor(q[:, 2] / 0.35)
        c = noise.cells(i / 64 + 0.001, level / 64 + 0.001, 64, 64, 12)
        r = np.array([I["red"], I["blue"], I["straw"], I["green"], I["white"], I["deel"]])[np.clip((c * 6).astype(int), 0, 5)]
        return r, 0.5 - ((q[:, 0] * 17 % 1) < 0.18) * 1.6
    rows = union(*[moved(box((w, 0.20, bh)), (x, -0.03, z)) for x, w, z, bh in ((-0.06, 0.66, 0.225, 0.22), (0.05, 0.68, 0.575, 0.22), (-0.10, 0.56, 0.925, 0.21), (0.08, 0.60, 1.20, 0.18))])
    globe = union(moved(ellipsoid((0.12, 0.12, 0.13)), (-0.24, 0, h + 0.17)), moved(cylinder(0.07, 0.03), (-0.24, 0, h + 0.02)))

    def world(q, n):
        land = n3(q, 9, 4) > 0.52
        return np.where(land, I["green"], I["ornament"]), np.full(len(q), 0.9)
    return solid([_front(axis, case, mat("wood", 0.8, 3, bias=0.4)), _front(axis, rows, spines), _front(axis, globe, world)], (lng, dep), 1.6, axis)


def _figure(x, z, size, ramp):
    """A person of a few pixels, for photographs and drawings: tests (body, face)."""
    body = lambda q: (np.abs(q[:, 0] - x) < 0.055 * size) & (np.abs(q[:, 2] - z) < 0.085 * size)
    head = lambda q: np.hypot(q[:, 0] - x, q[:, 2] - z - 0.13 * size) < 0.045 * size
    return body, head, ramp


def family_photos(axis):
    """The four of them last summer, the grandparents, and a blue khadag over it all."""
    frames = [(0.62, 1.52, 0.27, 0.21), (0.27, 1.66, 0.09, 0.12), (1.03, 1.62, 0.10, 0.13)]
    shapes = union(*[moved(box((w * 2, 0.04, h * 2), 0.005), (x, 0.02, z)) for x, z, w, h in frames])
    people = [_figure(0.46, 1.45, 1.35, "blue"), _figure(0.60, 1.43, 1.25, "deel"), _figure(0.73, 1.41, 1.05, "jacket"), _figure(0.83, 1.37, 0.75, "sash"),
              _figure(0.27, 1.62, 0.9, "deel"), _figure(1.00, 1.58, 0.8, "wood"), _figure(1.07, 1.58, 0.8, "ornament")]

    def m(q, n):
        r, b = np.full(len(q), I["pack"]), np.full(len(q), 0.4)
        for x, z, w, h in frames:
            inner = (np.abs(q[:, 0] - x) < w - 0.035) & (np.abs(q[:, 2] - z) < h - 0.035) & (n[:, 1] > 0.5)
            r[inner], b[inner] = I["straw"], 0.9
            ground = inner & (q[:, 2] < z - h * 0.35)
            r[ground], b[ground] = I["green"], 0.6
        for body, head, ramp in people:
            one = body(q) & (n[:, 1] > 0.5)
            r[one], b[one] = I[ramp], 0.5
            two = head(q) & (n[:, 1] > 0.5)
            r[two], b[two] = I["skin"], 1.4
        return r, b
    scarf = union(*[limb((x0, 0.05, z0), (x1, 0.05, z1), 0.032) for x0, z0, x1, z1 in ((0.33, 1.78, 0.62, 1.70), (0.62, 1.70, 0.92, 1.79), (0.33, 1.78, 0.31, 1.34), (0.92, 1.79, 0.94, 1.30))])
    return wall_prop([(shapes, m), (scarf, mat("ornament", 0.4, 5, bias=1.3))], axis)


def drawings(axis, stage):
    """What she draws hangs on the wall: a few more sheets with every stage."""
    sheets = [(0.34, 1.12, 0.15, 0.11, "house"), (0.72, 1.24, 0.12, 0.15, "four"), (1.06, 1.08, 0.13, 0.10, "horse"), (0.40, 1.46, 0.13, 0.10, "sun"), (1.05, 1.42, 0.12, 0.14, "two"), (0.73, 0.88, 0.14, 0.10, "sun")][:stage * 2]
    shapes = union(*[moved(box((w * 2, 0.012, h * 2)), (x, 0.01, z)) for x, z, w, h, _ in sheets])

    def m(q, n):
        r, b = np.full(len(q), I["white"]), np.full(len(q), 1.0)

        def put(test, ramp, level=0.6):
            t = test & (n[:, 1] > 0.5)
            r[t], b[t] = I[ramp], level
        for x, z, w, h, what in sheets:
            dx, dz = q[:, 0] - x, q[:, 2] - z
            near = (np.abs(dx) < w) & (np.abs(dz) < h)
            put(near & (dz < -h * 0.6), "green")
            if what == "house":
                put(near & (np.abs(dx) < 0.06) & (np.abs(dz + 0.02) < 0.045), "red")
                put(near & (np.abs(dx) + np.abs(dz - 0.03) * 1.2 < 0.07) & (dz > 0.02), "blue")
            elif what in ("four", "two"):
                for i, (px, size) in enumerate(((-0.07, 1.0), (-0.02, 0.95), (0.035, 0.8), (0.08, 0.55)) if what == "four" else ((-0.03, 0.9), (0.04, 0.6))):
                    body, head, _ = _figure(x + px, z - 0.02, size * 0.8, "")
                    put(body(q), ["blue", "deel", "jacket", "sash"][i if what == "four" else i + 2])
                    put(head(q), "orange", 1.4)
            elif what == "horse":
                put(near & (np.abs(dx) < 0.06) & (np.abs(dz) < 0.022), "pack")
                put(near & (np.abs(np.abs(dx) - 0.045) < 0.012) & (dz < 0) & (dz > -0.06), "pack")
                put(near & (np.abs(dx - 0.07) < 0.018) & (np.abs(dz - 0.03) < 0.025), "pack")
            else:
                put(near & (np.hypot(dx - 0.05, dz - 0.03) < 0.035), "orange", 1.4)
        return r, b
    return wall_prop([(shapes, m)], axis)


def play_corner():
    """A felt rug with her toys: a wooden horse, blocks, a ball."""
    rug = moved(cylinder(0.74, 0.03, 0.01), (0, 0, 0.012))

    def felt(q, n):
        d, a = np.hypot(q[:, 0], q[:, 1]), np.arctan2(q[:, 1], q[:, 0])
        r, b = np.full(len(q), I["felt"]), (n3(q, 6, 3) - 0.5) * 0.7 - 0.3
        ring = (np.abs(d - 0.62) < 0.045) | (np.abs(d - 0.30 - 0.07 * np.sin(a * 6)) < 0.04)
        r[ring], b[ring] = I["red"], 0.4
        return r, b
    blocks = union(*[moved(box((0.11, 0.11, 0.11), 0.01), at) for at in ((-0.40, -0.28, 0.07), (-0.27, -0.32, 0.07), (-0.34, -0.30, 0.18), (0.46, 0.12, 0.07))])

    def paint_(q, n):
        c = (np.floor(q[:, 0] * 7.7 + 40) + np.floor(q[:, 2] * 8)) % 3
        return np.choose(c.astype(int), [I["blue"], I["red"], I["sash"]]), np.full(len(q), 0.8)
    horse = union(limb((0.12, -0.42, 0.20), (0.34, -0.42, 0.20), 0.055), limb((0.34, -0.42, 0.21), (0.41, -0.42, 0.33), 0.04), limb((0.41, -0.42, 0.33), (0.48, -0.42, 0.31), 0.032), *[limb((x, y, 0.18), (x, y, 0.03), 0.022) for x in (0.13, 0.33) for y in (-0.46, -0.38)])
    ball = moved(ellipsoid((0.10, 0.10, 0.10)), (-0.10, 0.44, 0.11))
    return dict(parts=[tile_part(rug, felt), tile_part(blocks, paint_), tile_part(horse, mat("pack", 0.4, 4, bias=0.8)), tile_part(ball, mat("red", 0.3, 5, bias=0.9))],
                size=(1.5, 1.5), height=0.3, sight=False, solids=[])


def _stand(lng, dep, h, ramp="wood"):
    top = moved(box((lng, dep, 0.05), 0.01), (0, 0, h - 0.025))
    legs = union(*[moved(box((0.05, 0.05, h - 0.05)), (x * (lng / 2 - 0.04), y * (dep / 2 - 0.04), (h - 0.05) / 2)) for x in (-1, 1) for y in (-1, 1)], moved(box((lng - 0.08, dep - 0.08, 0.03)), (0, 0, h * 0.35)))
    return [(top, mat(ramp, 0.7, 3, bias=0.7)), (legs, mat(ramp, 0.5, 4, bias=-0.3))]


def radio_table(axis):
    """Father's old receiver, on a lace cloth."""
    h = 0.66
    cloth = moved(box((0.60, 0.42, 0.015)), (0, 0, h + 0.005))
    body = moved(box((0.52, 0.24, 0.30), 0.03), (0, -0.02, h + 0.165))

    def set_(q, n):
        r, b = np.full(len(q), I["wood"]), (n3(q, 6, 5) - 0.5) * 0.6 + 0.9
        x, z = q[:, 0], q[:, 2] - h - 0.165
        f = n[:, 1] > 0.5
        cloth_ = f & (np.abs(x + 0.09) < 0.13) & (np.abs(z) < 0.10)
        r[cloth_], b[cloth_] = I["straw"], 0.2 - ((x * 40)[cloth_] % 1 < 0.4) * 0.9
        dial = f & (np.abs(x - 0.15) < 0.075) & (np.abs(z - 0.055) < 0.035)
        r[dial], b[dial] = I["sash"], 1.4
        knobs = f & (np.hypot(np.abs(x - 0.15) - 0.045, z + 0.055) < 0.026)
        r[knobs], b[knobs] = I["dark"], 0.8
        return r, b
    aerial = limb((0.20, -0.08, h + 0.31), (0.36, -0.10, h + 0.86), 0.010)
    return solid([_front(axis, f, m) for f, m in _stand(0.70, 0.46, h)] + [_front(axis, cloth, mat("white", 0.3, 6, bias=0.6)), _front(axis, body, set_), _front(axis, aerial, "metal")],
                 (0.70, 0.46), 1.0, axis)


def telephone():
    h = 0.60
    body = union(moved(box((0.24, 0.20, 0.08), 0.02), (0, 0.02, h + 0.04)), moved(box((0.16, 0.12, 0.06), 0.02), (0, -0.01, h + 0.10)))
    receiver = union(limb((-0.15, -0.01, h + 0.17), (0.15, -0.01, h + 0.17), 0.026), moved(ellipsoid((0.05, 0.045, 0.035)), (-0.15, -0.01, h + 0.15)), moved(ellipsoid((0.05, 0.045, 0.035)), (0.15, -0.01, h + 0.15)))
    pad = moved(box((0.12, 0.16, 0.015)), (0.18, 0.06, h + 0.008))
    return solid([tile_part(f, m) for f, m in _stand(0.52, 0.40, h, "pack")] + [tile_part(body, mat("red", 0.3, 4, bias=0.8)), tile_part(receiver, mat("red", 0.3, 5, bias=1.2)), tile_part(pad, mat("white", 0.2, 6, bias=0.8))],
                 (0.52, 0.40), 0.85)


def coat_rack():
    """Mother's winter deel and scarf, father's work jacket. Nobody has moved them."""
    pole = union(moved(cylinder(0.03, 1.72), (0, 0, 0.86)), moved(cylinder(0.24, 0.05, 0.02), (0, 0, 0.03)), limb((-0.20, 0, 1.58), (0.20, 0, 1.58), 0.02))
    deel = union(moved(ellipsoid((0.16, 0.13, 0.36)), (-0.16, 0.05, 1.18)), moved(ellipsoid((0.20, 0.14, 0.30)), (-0.16, 0.05, 0.86)), k=0.1)
    jacket = moved(ellipsoid((0.15, 0.13, 0.30)), (0.17, 0.06, 1.22))
    scarf = union(limb((-0.10, 0.16, 1.48), (-0.06, 0.20, 0.98), 0.045), limb((-0.22, 0.14, 1.46), (-0.10, 0.16, 1.50), 0.045))

    def silk(q, n):
        r, b = np.full(len(q), I["deel"]), (n3(q, 6, 4) - 0.5) * 0.9 + 0.7
        trim = np.abs(q[:, 0] + 0.10 + (q[:, 2] - 1.2) * 0.3) < 0.02
        r[trim], b[trim] = I["sash"], 0.9
        return r, b
    return solid([tile_part(pole, mat("wood", 0.5, 3, bias=0.4)), tile_part(deel, silk), tile_part(jacket, mat("green", 0.7, 5, bias=0.5)), tile_part(scarf, mat("orange", 0.4, 6, bias=0.9))], (0.50, 0.40), 1.7)


def wood_box():
    """Everything the fire will need tonight."""
    lng, dep, h = 0.86, 0.46, 0.42
    crate = cut(moved(box((lng, dep, h)), (0, 0, h / 2)), moved(box((lng - 0.08, dep - 0.08, h)), (0, 0, h / 2 + 0.06)))
    logs = union(*[limb((-0.36, y, z), (0.36, y + 0.02, z), 0.062) for y, z in ((-0.13, 0.36), (0.0, 0.38), (0.13, 0.36), (-0.06, 0.47), (0.07, 0.48))])

    def bark(q, n):
        end = np.abs(n[:, 0]) > 0.6
        return np.where(end, I["pack"], I["greywood"]), np.where(end, 1.1, (n3(q, 8, 5) - 0.5) * 1.6 + 0.4)
    return solid([tile_part(crate, mat("wood", 0.9, 3, bias=0.5)), tile_part(logs, bark)], (lng, dep), 0.55)


def pantry_shelf():
    """Jars of last summer's berries, a sack of flour, an empty hook where the meat used to hang."""
    lng, dep, h = 1.10, 0.40, 1.50
    frame = union(*[moved(box((lng, dep, 0.035)), (0, 0, z)) for z in (0.14, 0.62, 1.06, 1.46)], *[moved(box((0.05, 0.05, h)), (x * (lng / 2 - 0.025), y * (dep / 2 - 0.025), h / 2)) for x in (-1, 1) for y in (-1, 1)])
    jars = union(*[moved(cylinder(0.065, 0.17, 0.02), (x, 0.03, z)) for x, z in ((-0.40, 1.17), (-0.24, 1.17), (-0.08, 1.17), (0.40, 0.73), (0.24, 0.73))])
    lids = union(*[moved(cylinder(0.06, 0.03), (x, 0.03, z)) for x, z in ((-0.40, 1.27), (-0.24, 1.27), (-0.08, 1.27), (0.40, 0.83), (0.24, 0.83))])
    sack = union(moved(ellipsoid((0.20, 0.16, 0.22)), (-0.26, 0.0, 0.36)), moved(ellipsoid((0.07, 0.06, 0.06)), (-0.26, 0, 0.58)))
    tins = union(*[moved(cylinder(0.055, 0.12, 0.01), (x, 0.04, 0.70)) for x in (-0.40, -0.26)], moved(box((0.30, 0.24, 0.20), 0.01), (0.28, 0, 0.27)))
    return solid([tile_part(frame, mat("wood", 0.8, 3, bias=0.4)), tile_part(jars, mat("deel", 0.4, 4, bias=1.0)), tile_part(lids, mat("sash", 0.3, 5, bias=1.0)),
                  tile_part(sack, mat("felt", 0.5, 6, bias=0.0)), tile_part(tins, mat("metal", 0.4, 7, bias=0.8))], (lng, dep), 1.5, "x")


def chair(axis):
    seat = moved(box((0.42, 0.40, 0.045), 0.01), (0, 0, 0.44))
    legs = union(*[moved(box((0.045, 0.045, 0.43)), (x * 0.17, y * 0.16, 0.215)) for x in (-1, 1) for y in (-1, 1)])
    back = union(*[moved(box((0.045, 0.045, 0.50)), (x * 0.17, -0.17, 0.68)) for x in (-1, 1)], *[moved(box((0.36, 0.03, 0.07)), (0, -0.17, z)) for z in (0.68, 0.86)])
    return solid([_front(axis, seat, mat("ornament", 0.6, 3, bias=0.5)), _front(axis, legs, mat("wood", 0.5, 4, bias=0.0)), _front(axis, back, mat("wood", 0.5, 5, bias=0.6))], (0.42, 0.40), 0.9)


def toolbox():
    """Father's tools. He said: whoever can use them may."""
    body = moved(box((0.56, 0.26, 0.24), 0.01), (0, 0, 0.13))
    handle = union(limb((-0.24, 0, 0.26), (-0.24, 0, 0.42), 0.018), limb((0.24, 0, 0.26), (0.24, 0, 0.42), 0.018), limb((-0.26, 0, 0.42), (0.26, 0, 0.42), 0.022))
    tools = union(limb((-0.16, 0.02, 0.24), (-0.10, 0.03, 0.42), 0.018), moved(box((0.05, 0.13, 0.05)), (-0.10, 0.03, 0.44)), moved(box((0.30, 0.02, 0.09)), (0.08, -0.05, 0.29)))
    return solid([tile_part(body, mat("green", 0.8, 3, bias=0.6)), tile_part(handle, mat("wood", 0.4, 4, bias=0.6)), tile_part(tools, mat("metal", 0.3, 5, bias=1.1))], (0.56, 0.28), 0.45)


def letter():
    """An envelope on the table, too high for the floor: put it where a table stands."""
    def paper(q, n):
        r, b = np.full(len(q), I["white"]), np.full(len(q), 1.1)
        flap = np.abs(np.abs(q[:, 0]) * 0.8 + q[:, 1] - 0.02) < 0.014
        b[flap] = -0.8
        stamp = (np.abs(q[:, 0] - 0.09) < 0.022) & (np.abs(q[:, 1] + 0.05) < 0.02)
        r[stamp], b[stamp] = I["red"], 0.8
        return r, b
    return dict(parts=[tile_part(moved(box((0.28, 0.19, 0.012)), (0, 0, 0.757)), paper)], size=(0.28, 0.19), height=0.78, sight=False, solids=[], no_shadow=True)


def oil_lamp():
    """Stands on the table; it was grandfather's."""
    h = 0.757
    foot = union(moved(cylinder(0.065, 0.02, 0.005), (0, 0, h + 0.01)), moved(ellipsoid((0.06, 0.06, 0.045)), (0, 0, h + 0.06)))
    chimney = moved(ellipsoid((0.040, 0.040, 0.085)), (0, 0, h + 0.17))
    return dict(parts=[tile_part(foot, mat("sash", 0.3, 4, bias=0.4)), tile_part(chimney, mat("glass", 0.2, 5, bias=1.6))], size=(0.2, 0.2), height=1.0, sight=False, solids=[], no_shadow=True)


# --- what one can add -----------------------------------------------------------------------
def big_chest(is_open=False):
    lng, dep, h = 1.30, 0.62, 0.74
    body = moved(box((lng, dep, h), 0.02), (0, 0, h / 2))

    def m(q, n):
        r, b = np.full(len(q), I["wood"]), (n3(q, 5, 3) - 0.5) * 1.0 + 0.7
        b[((q[:, 2] * 5.4) % 1) < 0.14] -= 1.3
        iron = (np.abs(np.abs(q[:, 0]) - 0.42) < 0.04) | (np.abs(q[:, 2] - 0.56) < 0.018)
        r[iron], b[iron] = I["metal"], 0.4
        lock = (n[:, 1] > 0.5) & (np.abs(q[:, 0]) < 0.06) & (np.abs(q[:, 2] - 0.50) < 0.07)
        r[lock], b[lock] = I["sash"], 0.8
        return r, b
    if not is_open:
        return solid([tile_part(body, m)], (lng, dep), 0.75, "x")
    body = cut(moved(box((lng, dep, 0.58)), (0, 0, 0.29)), moved(box((lng - 0.10, dep - 0.10, 0.60)), (0, 0, 0.40)))
    lid = lambda q: box((lng, 0.14, dep), 0.02)(np.stack([q[:, 0], (q[:, 1] + 0.42) * 0.97 + (q[:, 2] - 0.88) * 0.24, -(q[:, 1] + 0.42) * 0.24 + (q[:, 2] - 0.88) * 0.97], -1))
    linen = union(moved(box((0.50, 0.40, 0.16), 0.03), (-0.28, 0, 0.44)), moved(box((0.44, 0.38, 0.12), 0.03), (0.30, 0.02, 0.42)))
    return solid([tile_part(body, m), tile_part(lid, mat("wood", 0.8, 6, bias=0.5)), tile_part(linen, mat("felt", 0.7, 7, bias=0.2))], (lng, dep), 0.75, "x")


def _bed_cover(axis, size, at, z, lng):
    """Thick white felt over the foot of a bed. Must have the size of that bed: both are cut into the same slices."""
    wid = size[1]
    cover = moved(box((lng, wid + 0.07, 0.24), 0.05), (at, 0, z))

    def m(q, n):
        r, b = np.full(len(q), I["felt"]), (n3(q, 5, 3) - 0.5) * 0.7 + 0.9
        edge = np.abs(np.abs(q[:, 0] - at) - lng / 2 + 0.09) < 0.035
        r[edge], b[edge] = I["blood"], 0.6
        d = np.abs(((q[:, 0] - at + 0.17) % 0.34) - 0.17) + np.abs(((q[:, 1] + 0.17) % 0.34) - 0.17)
        knot = (np.abs(d - 0.12) < 0.03) & (np.abs(q[:, 0] - at) < lng / 2 - 0.16)
        r[knot], b[knot] = I["ornament"], 0.5
        return r, b
    return dict(parts=[_front(axis, cover, m)], size=size if axis == "x" else (size[1], size[0]), slice=axis, height=0.8, sight=False, solids=[], no_shadow=True)


def stove_box():
    """Sheet iron filled with stones: the smoke goes through it before it leaves the house."""
    lng, dep, h = 0.40, 0.34, 0.92
    case = moved(box((lng, dep, h), 0.015), (0, 0, h / 2 + 0.06))
    feet = union(*[moved(box((0.05, 0.05, 0.08)), (x, y, 0.04)) for x in (-0.15, 0.15) for y in (-0.12, 0.12)])
    pipe = union(limb((0, -0.02, h + 0.04), (0, -0.02, h + 0.44), 0.065), limb((0, -0.02, h + 0.44), (-0.34, -0.06, h + 0.44), 0.065))

    def sheet(q, n):
        r, b = np.full(len(q), I["metal"]), (n3(q, 5, 3) - 0.5) * 0.8 + 0.5
        seam = np.abs(((q[:, 2] - 0.06) % 0.31) - 0.0) < 0.02
        b[seam] -= 1.2
        rust = n3(q, 7, 5) > 0.74
        r[rust], b[rust] = I["brick"], 0.1
        return r, b
    return solid([tile_part(case, sheet), tile_part(feet, mat("dark", 0.4, 4)), tile_part(pipe, mat("metal", 0.6, 5, bias=0.2))], (lng, dep), 1.4) | {"solids": []}


def wall_felt(axis):
    """Felt nailed to the wall, a patterned rug in front of it."""
    hang = moved(box((TILE - 0.02, 0.05, 1.62)), (TILE / 2, 0.03, 1.42))

    def m(q, n):
        s, z = q[:, 0] - TILE / 2, q[:, 2] - 1.42
        r, b = np.full(len(q), I["blood"]), (n3(q, 8, 3) - 0.5) * 0.8 + 0.7
        edge = np.maximum(np.abs(s) / 0.70, np.abs(z) / 0.81)
        border = (edge > 0.80) & (edge < 0.90)
        r[border], b[border] = I["sash"], 0.4
        r[edge > 0.96] = I["felt"]
        d = np.abs(s) * 1.2 + np.abs(((z + 0.27) % 0.54) - 0.27)
        knot = (edge < 0.76) & (np.abs(d - 0.20) < 0.045)
        r[knot], b[knot] = I["ornament"], 0.8
        r[(edge < 0.76) & (d < 0.07)] = I["sash"]
        return r, b
    return wall_prop([(hang, m)], axis)


def door_braces(axis):
    """Iron bands and a bar behind the door."""
    bands = union(*[moved(box((0.94, 0.02, 0.10)), (TILE / 2, 0.015, z)) for z in (0.34, 1.02, 1.72)], *[moved(box((0.09, 0.02, 1.80)), (TILE / 2 + x, 0.012, 1.0)) for x in (-0.36, 0.36)])

    def m(q, n):
        r, b = np.full(len(q), I["metal"]), (n3(q, 6, 3) - 0.5) * 0.8 + 0.9
        rivet = np.hypot(((q[:, 0] - TILE / 2 + 0.36) % 0.36) - 0.0, 0) < 0.02
        b[rivet] += 0.8
        return r, b
    return wall_prop([(bands, m)], axis)


def nail_board():
    """Planks with the nails pointing up, half hidden in the snow."""
    planks = union(*[moved(box((1.02, 0.17, 0.05)), (0, y, 0.03)) for y in (-0.21, 0.0, 0.21)])
    nails = union(*[limb((x, y, 0.05), (x + 0.01, y, 0.17), 0.012) for x in np.linspace(-0.44, 0.44, 8) for y in (-0.21, 0.0, 0.21)])
    return dict(parts=[tile_part(planks, mat("greywood", 0.9, 3, snow_top=0.42, bias=0.2)), tile_part(nails, mat("metal", 0.2, 4, bias=1.4), outline=False)], size=(1.02, 0.6), height=0.1, sight=False, solids=[])


def tin_line(axis):
    """A string with empty tins. Whoever walks into it tells everybody."""
    lng = 2.4
    posts = union(*[limb((x, 0, 0), (x, 0, 0.62), 0.035) for x in (-lng / 2, lng / 2)])
    string = union(*[limb((x, 0, 0.55 - 0.05 * np.cos(x * 1.3)), (x + 0.24, 0, 0.55 - 0.05 * np.cos((x + 0.24) * 1.3)), 0.008) for x in np.arange(-lng / 2, lng / 2 - 0.1, 0.24)])
    tins = union(*[moved(cylinder(0.05, 0.12, 0.01), (x, 0, 0.42)) for x in (-0.80, -0.35, 0.10, 0.55, 0.92)])
    return dict(parts=[_front(axis, posts, mat("wood", 0.8, 3, bias=0.4)), _front(axis, string, "white"), _front(axis, tins, mat("metal", 0.5, 4, bias=1.1))],
                size=(lng, 0.1) if axis == "x" else (0.1, lng), slice=axis, height=0.6, sight=False, solids=[])


def snare():
    """Bent willow and wire on a hare's path."""
    bow = union(limb((-0.30, 0, 0), (-0.24, 0, 0.52), 0.022), limb((-0.24, 0, 0.52), (-0.02, 0, 0.62), 0.018), limb((-0.02, 0, 0.62), (0.04, 0, 0.40), 0.007))
    noose = cut(moved(ellipsoid((0.11, 0.012, 0.12)), (0.04, 0, 0.28)), moved(ellipsoid((0.088, 0.1, 0.098)), (0.04, 0, 0.28)))
    twigs = union(*[limb((x, y, 0), (x + 0.04, y, 0.24), 0.012) for x, y in ((0.22, 0.05), (0.26, -0.08), (-0.10, 0.10), (-0.08, -0.12))])
    return solid([tile_part(union(bow, twigs), mat("pack", 0.7, 3, bias=0.4)), tile_part(noose, mat("metal", 0.2, 4, bias=1.6))], (0.4, 0.2), 0.6) | {"solids": []}


def tool_wall():
    """Father's place, put in order: a shelf with jars, and every tool on its nail."""
    x0 = TILE / 2
    board = moved(box((1.36, 0.03, 0.62)), (x0, 0.02, 1.98))
    shelf = moved(box((1.36, 0.20, 0.04)), (x0, 0.11, 2.34))
    jars = union(*[moved(cylinder(0.055, 0.13, 0.01), (x0 + x, 0.11, 2.43)) for x in (-0.52, -0.36, -0.20, 0.40, 0.55)])
    saw = union(moved(box((0.46, 0.02, 0.13)), (x0 - 0.34, 0.05, 2.04)), limb((x0 - 0.62, 0.05, 1.98), (x0 - 0.62, 0.05, 2.12), 0.035))
    tongs = union(limb((x0 + 0.14, 0.05, 1.76), (x0 + 0.20, 0.05, 2.14), 0.018), limb((x0 + 0.28, 0.05, 1.76), (x0 + 0.20, 0.05, 2.14), 0.018), moved(box((0.12, 0.03, 0.06)), (x0 + 0.21, 0.05, 2.16)))
    mallet = union(limb((x0 + 0.48, 0.05, 1.74), (x0 + 0.48, 0.05, 2.10), 0.018), moved(box((0.22, 0.05, 0.10)), (x0 + 0.48, 0.05, 2.12)))
    return wall_prop([(board, mat("greywood", 0.8, 3, bias=0.1)), (shelf, mat("wood", 0.6, 4, bias=0.8)), (jars, mat("ornament", 0.4, 5, bias=0.9)),
                      (union(saw, tongs), mat("metal", 0.4, 6, bias=1.3)), (mallet, mat("orange", 0.4, 7, bias=0.6))], "n")


def drying_rack(is_full=False):
    """Two trestles and three poles: what hangs here in the draught keeps till spring."""
    lng, h = 1.10, 1.24
    frame = union(*[limb((x, y, 0), (x, 0, h), 0.028) for x in (-lng / 2, lng / 2) for y in (-0.24, 0.24)],
                  *[limb((-lng / 2 - 0.06, y, z), (lng / 2 + 0.06, y, z), 0.020) for y, z in ((0, h), (-0.11, 0.82), (0.11, 0.82))])
    parts = [tile_part(frame, mat("pack", 0.7, 3, bias=0.5))]
    if is_full:
        strips = union(*[moved(box((0.07, 0.02, 0.30 + 0.06 * (i % 2)), 0.01), (-0.44 + 0.11 * i, y, z - 0.17 - 0.03 * (i % 2))) for y, z in ((0, h), (0.11, 0.82)) for i in range(9)])
        parts.append(tile_part(strips, mat("blood", 0.6, 5, bias=0.7)))
    return solid(parts, (lng + 0.1, 0.5), 1.25, "x")


def onion_jars(is_full=False):
    """Three jam jars on a stool in the light: an onion on each, roots in the water."""
    seat = union(moved(box((0.76, 0.30, 0.05), 0.01), (0, 0, 0.62)), *[moved(box((0.05, 0.05, 0.60)), (x, y, 0.30)) for x in (-0.32, 0.32) for y in (-0.10, 0.10)])
    xs = (-0.24, 0.0, 0.24)
    glass = union(*[moved(cylinder(0.075, 0.15, 0.02), (x, 0, 0.72)) for x in xs])
    bulbs = union(*[moved(ellipsoid((0.062, 0.062, 0.055)), (x, 0, 0.82)) for x in xs])
    parts = [tile_part(seat, mat("wood", 0.6, 3, bias=0.4)), tile_part(glass, mat("glass", 0.3, 4, bias=1.0)), tile_part(bulbs, mat("orange", 0.4, 5, bias=0.9))]
    if is_full:
        leaves = union(*[limb((x + dx * 0.2, 0, 0.85), (x + dx, dy, 1.16 + 0.05 * i), 0.017) for x in xs for i, (dx, dy) in enumerate(((-0.08, 0.02), (0.02, -0.03), (0.09, 0.03)))])
        parts.append(tile_part(leaves, mat("green", 0.4, 6, bias=1.3)))
    return solid(parts, (0.76, 0.32), 1.0, "x")


def spike_row():
    """Sharpened poles, slanting towards the street."""
    poles = union(*[limb((x, -0.02 + 0.05 * (i % 2), 0), (x + 0.03 * (i % 3 - 1), -0.36, 0.52 + 0.07 * (i % 2)), 0.040, 0.012) for i, x in enumerate(np.linspace(-0.62, 0.62, 8))])
    rail = limb((-0.72, -0.13, 0.22), (0.72, -0.13, 0.22), 0.030)
    return dict(parts=[tile_part(poles, mat("wood", 0.8, 3, snow_top=0.7, bias=0.7)), tile_part(rail, mat("greywood", 0.7, 4, snow_top=0.4))], size=(1.45, 0.6), slice="x", height=0.6, sight=False, solids=[])


def basket():
    """Willow basket on a doorstep."""
    body = cut(moved(cylinder(0.24, 0.26, 0.03), (0, 0, 0.13)), moved(cylinder(0.20, 0.26), (0, 0, 0.20)))
    handle = union(*[limb((0.22 * np.cos(a), 0, 0.24 + 0.22 * np.sin(a)), (0.22 * np.cos(a + 0.4), 0, 0.24 + 0.22 * np.sin(a + 0.4)), 0.018) for a in np.arange(0, np.pi - 0.1, 0.4)])

    def weave(q, n):
        a = np.arctan2(q[:, 1], q[:, 0])
        return np.full(len(q), I["straw"]), np.where(((a * 5) % 1 < 0.5) ^ ((q[:, 2] * 14) % 1 < 0.5), 0.8, -0.4)
    return solid([tile_part(body, weave), tile_part(handle, mat("pack", 0.5, 4, bias=0.6)), tile_part(moved(ellipsoid((0.17, 0.17, 0.06)), (0, 0, 0.20)), mat("felt", 0.6, 5, bias=0.4))], (0.48, 0.48), 0.4)


# --- the second steps of what one can add ----------------------------------------------------------

def door_plates(axis):
    """Sheet iron over the whole door, riveted all around, and a beam in two hooks."""
    sheet = moved(box((0.96, 0.02, 1.86)), (TILE / 2, 0.012, 1.0))
    beam = moved(box((1.20, 0.07, 0.15), 0.01), (TILE / 2, 0.055, 1.10))
    hooks = union(*[moved(box((0.07, 0.10, 0.26)), (TILE / 2 + x, 0.05, 1.07)) for x in (-0.50, 0.50)])

    def iron(q, n):
        x, z = q[:, 0] - TILE / 2, q[:, 2] - 1.0
        r, b = np.full(len(q), I["metal"]), (n3(q, 6, 3) - 0.5) * 0.9 + 0.5
        b[np.abs(z - 0.02) < 0.02] -= 1.2
        rim = (np.abs(x) > 0.41) | (np.abs(z) > 0.86)
        b[rim] -= 0.5
        rivet = rim & (((z + 5) % 0.22 < 0.07) | (np.abs(z) > 0.86) & ((x + 5) % 0.22 < 0.07))
        b[rivet] += 1.8
        rust = n3(q, 7, 9) > 0.80
        r[rust], b[rust] = I["rust"], 0.2
        return r, b
    return wall_prop([(sheet, iron), (beam, mat("wood", 0.7, 4, bias=0.9)), (hooks, mat("dark", 0.3, 5, bias=1.2))], axis)


def stove_wall():
    """Brick and clay behind the stove: it drinks the heat by day and gives it back at night. His mittens dry on it."""
    lng, dep, h = 2.30, 0.20, 0.92
    body = moved(box((lng, dep, h), 0.01), (0, 0, h / 2))
    ledge = moved(box((lng + 0.08, dep + 0.08, 0.06), 0.01), (0, 0, h + 0.03))

    def bricks(q, n):
        row = np.floor(q[:, 2] * 7.5)
        joint = ((q[:, 2] * 7.5) % 1 < 0.20) | ((q[:, 0] * 3.8 + (row % 2) * 0.5) % 1 < 0.10)
        tone = noise.cells(np.floor(q[:, 0] * 3.8 + (row % 2) * 0.5) / 32 + 0.51, row / 32 + 0.01, 32, 64, 5)
        r, b = np.full(len(q), I["brick"]), (tone - 0.5) * 1.3 + 0.9
        r[joint], b[joint] = I["concrete"], -0.2
        return r, b
    pots = union(moved(cylinder(0.075, 0.13, 0.02), (-0.92, 0, h + 0.12)), moved(cylinder(0.06, 0.18, 0.02), (-0.72, 0, h + 0.15)))
    mittens = union(*[moved(box((0.11, 0.09, 0.07), 0.03), (x, 0.03, h + 0.09)) for x in (0.86, 1.00)])
    return solid([tile_part(body, bricks), tile_part(ledge, mat("white", 0.5, 4, bias=0.2)), tile_part(pots, mat("ornament", 0.4, 5, bias=0.9)), tile_part(mittens, mat("red", 0.4, 6, bias=0.9))],
                 (lng, dep), 1.1, "x") | {"solids": []}


def bed_canopy():
    """A curtain around the head of her bed, blue with yellow stars, and a string of paper flags. Stands behind the bed."""
    lng, wid, h = 1.62, 0.82, 1.62
    posts = union(*[limb((x, -wid / 2, 0.1), (x, -wid / 2, h), 0.028) for x in (-lng / 2, lng / 2)],
                  limb((-lng / 2, -wid / 2, h), (lng / 2, -wid / 2, h), 0.026), limb((-lng / 2, -wid / 2, h), (-lng / 2, wid / 2 - 0.06, h), 0.026))

    def drape(p):                                    # hangs in folds, and is gathered towards the foot
        fold = 0.025 * np.sin(p[..., 0] * 26)
        back = np.maximum(np.maximum(np.abs(p[..., 1] + wid / 2 + fold) - 0.02, np.abs(p[..., 0] + 0.10) - lng / 2 + 0.10), np.maximum(0.50 + 0.55 * np.clip(p[..., 0] + 0.15, 0, 1) - p[..., 2], p[..., 2] - h))
        fold = 0.025 * np.sin(p[..., 1] * 26)
        side = np.maximum(np.maximum(np.abs(p[..., 0] + lng / 2 + fold) - 0.02, np.abs(p[..., 1] + 0.03) - wid / 2 + 0.03), np.maximum(0.60 - p[..., 2], p[..., 2] - h))
        return np.minimum(back, side) * 0.7

    def stars(q, n):
        along = np.where(np.abs(q[:, 1] + wid / 2) < 0.06, q[:, 0], q[:, 1] + 3)
        r, b = np.full(len(q), I["ornament"]), (n3(q, 5, 3) - 0.5) * 0.6 - 0.1 + np.sin(along * 26) * 0.5
        row = np.floor(q[:, 2] / 0.24)
        dot = np.hypot(((along + 9 + 0.15 * (row % 2)) % 0.30) - 0.15, (q[:, 2] % 0.24) - 0.12) < 0.036
        r[dot], b[dot] = I["sash"], 1.4
        hem = q[:, 2] > h - 0.10
        r[hem], b[hem] = I["white"], 0.3
        return r, b
    return solid([tile_part(posts, mat("pack", 0.5, 4, bias=0.9)), tile_part(drape, stars)], (lng, wid), 1.6, "x") | {"solids": []}


def curtain(axis):
    """Two curtains on a rod, drawn to the sides of the window."""
    rod = limb((0.02, 0.07, 2.26), (TILE - 0.02, 0.07, 2.26), 0.020)

    def cloth(p):
        s = p[..., 0] - TILE / 2
        fold = 0.022 * np.sin(s * 42)
        waist = 0.05 * np.exp(-((p[..., 2] - 1.30) / 0.16) ** 2)
        inner = 0.44 + waist
        return np.maximum(np.maximum(np.abs(p[..., 1] - 0.07 - fold) - 0.018, np.maximum(inner - np.abs(s), np.abs(s) - 0.68)), np.maximum(0.84 - p[..., 2], p[..., 2] - 2.25)) * 0.7

    def m(q, n):
        s = q[:, 0] - TILE / 2
        r, b = np.full(len(q), I["green"]), np.sin(s * 42) * 0.6 + (n3(q, 6, 3) - 0.5) * 0.5 + 1.0
        hem = (q[:, 2] < 0.94) | (np.abs(q[:, 2] - 1.30) < 0.035)
        r[hem], b[hem] = I["sash"], 0.7
        return r, b
    return wall_prop([(rod, mat("pack", 0.3, 4, bias=0.8)), (cloth, m)], axis)


def garland(axis):
    """Paper flags that Nomin has cut out, on a string from wall to wall."""
    def height(s):
        return 2.44 - 0.16 * np.sin(np.pi * s / TILE)
    at = np.linspace(0, TILE, 9)
    string = union(*[limb((a, 0.05, height(a)), (c, 0.05, height(c)), 0.010) for a, c in zip(at, at[1:])])
    parts = [(string, mat("white", 0.2, 4, bias=0.4))]
    for i, ramp in enumerate(("red", "sash", "ornament", "white", "green")):
        s = TILE * (i + 0.5) / 5

        def flag(p, s=s):
            down = height(s) - p[..., 2]
            return np.maximum(np.maximum(np.abs(p[..., 1] - 0.05) - 0.012, -down), np.abs(p[..., 0] - s) - 0.115 + down * 0.36) * 0.8
        parts.append((lambda p, flag=flag, s=s: np.maximum(flag(p), (height(s) - p[..., 2]) - 0.29), mat(ramp, 0.3, 5 + i, bias=1.2)))
    return wall_prop(parts, axis)


def bowl_shelf():
    """A shelf over the washstand with their good bowls, and a jug."""
    x0 = TILE / 2
    shelf = union(moved(box((1.16, 0.22, 0.04)), (x0, 0.12, 1.86)), *[moved(box((0.04, 0.18, 0.18)), (x0 + x, 0.10, 1.76)) for x in (-0.46, 0.46)])
    bowls = union(*[moved(cylinder(0.075, 0.08, 0.02), (x0 + x, 0.12, z)) for x, z in ((-0.44, 1.92), (-0.44, 1.99), (-0.25, 1.92), (-0.25, 1.99), (-0.06, 1.92))])
    jug = moved(cylinder(0.07, 0.22, 0.03), (x0 + 0.20, 0.12, 2.0))
    plant = union(*[limb((x0 + 0.43, 0.12, 1.98), (x0 + 0.43 + dx, 0.14, 2.20 + dz), 0.022) for dx, dz in ((-0.12, 0.0), (-0.03, 0.08), (0.06, 0.05), (0.13, -0.05))])
    pot = moved(cylinder(0.065, 0.11, 0.01), (x0 + 0.43, 0.12, 1.94))
    return wall_prop([(shelf, mat("wood", 0.6, 4, bias=0.8)), (bowls, mat("ornament", 0.4, 5, bias=1.1)), (jug, mat("white", 0.4, 6, bias=0.8)), (pot, mat("brick", 0.4, 7, bias=0.8)), (plant, mat("green", 0.4, 8, bias=1.3))], "n")


def table_cloth():
    """A cloth with a border over the table."""
    top = moved(box((1.11, 0.81, 0.03), 0.01), (0, 0, 0.745))
    fall = cut(moved(box((1.12, 0.82, 0.24), 0.01), (0, 0, 0.63)), moved(box((1.07, 0.77, 0.30)), (0, 0, 0.60)))

    def m(q, n):
        r, b = np.full(len(q), I["white"]), (n3(q, 5, 3) - 0.5) * 0.5 + 0.5
        side = q[:, 2] < 0.72
        x = np.where(np.abs(n[:, 0]) > 0.5, q[:, 1], q[:, 0])
        zig = side & (np.abs(q[:, 2] - 0.60 - 0.05 * np.abs(((x * 7) % 1) - 0.5)) < 0.020)
        r[zig], b[zig] = I["blood"], 0.8
        b[side] -= 0.5
        edge = ~side & (np.maximum(np.abs(q[:, 0]) / 0.55, np.abs(q[:, 1]) / 0.40) > 0.80) & (np.maximum(np.abs(q[:, 0]) / 0.55, np.abs(q[:, 1]) / 0.40) < 0.90)
        r[edge], b[edge] = I["ornament"], 0.8
        return r, b
    stuff = union(moved(cylinder(0.10, 0.09, 0.01), (0.2, 0.05, 0.81)), moved(cylinder(0.045, 0.24, 0.01), (-0.2, -0.1, 0.88)))      # that of the table below
    return dict(parts=[tile_part(top, m), tile_part(fall, m), tile_part(stuff, mat("ornament", 0.5, 5, bias=0.4))], size=(1.05, 0.75), height=0.75, sight=False, solids=[], no_shadow=True)


# --- what stands in the rooms since 0.8.1 ------------------------------------------------------------

def shoe_rack():
    """Boots in a row inside the door: father's, mother's, his, hers."""
    lng, dep = 0.74, 0.30
    rack = union(*[moved(box((lng, dep, 0.03)), (0, 0, z)) for z in (0.10, 0.40)], *[moved(box((0.04, dep, 0.44)), (x, 0, 0.22)) for x in (-lng / 2, lng / 2)])

    def boot(x, z, size):
        return union(moved(box((0.085, 0.09, 0.22 * size), 0.02), (x, -0.06, z + 0.11 * size)), moved(box((0.085, 0.20, 0.08 * size), 0.02), (x, 0.0, z + 0.04 * size)))
    pairs = [((-0.27, -0.16), 0.415, 1.15, "dark"), ((-0.01, 0.10), 0.415, 1.0, "pack"), ((0.23, 0.31), 0.415, 0.65, "red"), ((-0.25, -0.14), 0.115, 0.9, "felt"), ((0.12, 0.23), 0.115, 0.8, "blue")]
    return solid([tile_part(rack, mat("wood", 0.6, 3, bias=0.6))] + [tile_part(union(*[boot(x, z, size) for x in xs]), mat(ramp, 0.4, 4 + i, bias=0.7)) for i, (xs, z, size, ramp) in enumerate(pairs)], (lng, dep), 0.7, "x")


def foot_mat():
    """Plaited from old cloth, for the snow on the boots."""
    def m(q, n):
        ring = np.floor(np.maximum(np.abs(q[:, 0]) / 0.50, np.abs(q[:, 1]) / 0.34) * 5.2).astype(int) % 3
        return np.choose(ring, [I["blue"], I["straw"], I["red"]]), (n3(q, 12, 3) - 0.5) * 1.6 + 0.2
    return dict(parts=[tile_part(moved(box((1.0, 0.68, 0.02), 0.01), (0, 0, 0.01)), m, outline=False)], size=(1.0, 0.68), height=0.05, sight=False, solids=[], no_shadow=True)


def prep_table():
    """Where the dough is rolled out: a board, flour, a rolling pin and a bowl."""
    lng, dep = 0.96, 0.58
    body = union(moved(box((lng, dep, 0.05), 0.01), (0, 0, 0.74)), moved(box((lng - 0.08, dep - 0.08, 0.03)), (0, 0, 0.22)), *[moved(box((0.06, 0.06, 0.72)), (x, y, 0.36)) for x in (-lng / 2 + 0.06, lng / 2 - 0.06) for y in (-dep / 2 + 0.06, dep / 2 - 0.06)])
    board = moved(box((0.48, 0.36, 0.03), 0.01), (-0.16, 0.02, 0.78))
    pin = limb((-0.36, 0.10, 0.82), (0.00, 0.02, 0.82), 0.026)
    dough = moved(ellipsoid((0.11, 0.09, 0.035)), (-0.12, -0.07, 0.80))
    bowl = cut(moved(cylinder(0.12, 0.10, 0.02), (0.28, 0.0, 0.81)), moved(cylinder(0.095, 0.10), (0.28, 0.0, 0.85)))
    pots = union(moved(cylinder(0.14, 0.17, 0.02), (-0.22, 0, 0.33)), moved(cylinder(0.11, 0.13, 0.02), (0.14, 0.03, 0.31)))
    return solid([tile_part(body, mat("wood", 0.7, 3, bias=0.5)), tile_part(board, mat("straw", 0.4, 4, bias=0.8)), tile_part(union(pin), mat("pack", 0.3, 5, bias=1.0)), tile_part(dough, mat("white", 0.2, 6, bias=0.9)),
                  tile_part(bowl, mat("ornament", 0.4, 7, bias=1.0)), tile_part(pots, mat("metal", 0.5, 8, bias=0.9))], (lng, dep), 0.85, "x")


def water_cans():
    """Water is fetched from the kiosk, in cans and in grandmother's churn."""
    cans = union(*[union(moved(box((0.22, 0.30, 0.38), 0.04), (x, y, 0.20)), moved(cylinder(0.035, 0.07), (x - 0.04, y, 0.41)), limb((x + 0.02, y - 0.08, 0.43), (x + 0.02, y + 0.08, 0.43), 0.018)) for x, y in ((-0.24, 0.0), (0.02, 0.06))])
    churn = union(moved(cylinder(0.13, 0.42, 0.03), (0.28, -0.04, 0.22)), moved(cylinder(0.085, 0.14, 0.01), (0.28, -0.04, 0.48)), moved(cylinder(0.10, 0.03, 0.01), (0.28, -0.04, 0.56)))
    ladle = limb((0.30, 0.10, 0.10), (0.36, 0.06, 0.60), 0.014)
    return solid([tile_part(cans, mat("blue", 0.5, 3, bias=0.9)), tile_part(churn, mat("metal", 0.5, 4, bias=1.0)), tile_part(ladle, mat("sash", 0.3, 5, bias=0.5))], (0.80, 0.40), 0.6, "x")


CATALOGUE = {
    "house_roof": house_roof, "home_stove": home_stove, "child_bed": child_bed, "bookshelf_x": lambda: bookshelf("x"), "bookshelf_y": lambda: bookshelf("y"),
    "family_photos_w": lambda: family_photos("w"), "play_corner": play_corner, "radio_table_x": lambda: radio_table("x"), "radio_table_y": lambda: radio_table("y"), "telephone": telephone,
    "coat_rack": coat_rack, "wood_box": wood_box, "pantry_shelf": pantry_shelf, "chair_x": lambda: chair("x"), "chair_y": lambda: chair("y"), "toolbox": toolbox, "letter": letter, "oil_lamp": oil_lamp,
    **with_open("big_chest", big_chest), "wall_felt_n": lambda: wall_felt("n"), "wall_felt_w": lambda: wall_felt("w"), "nail_board": nail_board, "tin_line_x": lambda: tin_line("x"), "tin_line_y": lambda: tin_line("y"),
    "bed_cover_x": lambda: _bed_cover("x", (2.0, 0.95), 0.32, 0.50, 1.05), "bed_cover_y": lambda: _bed_cover("y", (2.0, 0.95), 0.32, 0.50, 1.05),
    "child_bed_cover": lambda: _bed_cover("x", (1.62, 0.82), 0.44, 0.44, 0.60), "stove_box": stove_box,
    "tool_wall_n": tool_wall, "drying_rack": drying_rack, "drying_rack_full": lambda: drying_rack(True), "onion_jars": onion_jars, "onion_jars_full": lambda: onion_jars(True), "spike_row": spike_row,
    "snare": snare, "basket": basket, "door_n_braces": lambda: door_braces("n"), "door_w_braces": lambda: door_braces("w"),
    "door_n_plates": lambda: door_plates("n"), "door_w_plates": lambda: door_plates("w"), "house_roof_mended": lambda: house_roof(True), "stove_wall": stove_wall, "bed_canopy": bed_canopy,
    "curtain_n": lambda: curtain("n"), "curtain_w": lambda: curtain("w"), "garland_n": lambda: garland("n"), "garland_w": lambda: garland("w"), "bowl_shelf_n": bowl_shelf, "table_cloth": table_cloth,
    "shoe_rack": shoe_rack, "foot_mat": foot_mat, "prep_table": prep_table, "water_cans": water_cans,
} | {f"drawings_n_{i}": (lambda i=i: drawings("n", i)) for i in (1, 2, 3)}
