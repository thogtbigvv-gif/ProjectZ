"""Pictures of the works on the house, for the list at the workbench. 24 px, object centred.

The same models as the inventory icons, only smaller: `U` across is the whole picture.
"""
from __future__ import annotations

from pathlib import Path

import numpy as np

from items import I, paint, part, tilt, up
from render import box, cone, cut, cylinder, despeckle, ellipsoid, limb, moved, render, union, yaw_basis

CELL = 24
U = CELL / 32
FRONT = yaw_basis(20)


def _at(x, y, z):
    return (x * U, y * U, up(z * U))


def _slab(w, d, h, r=0.0):
    return box((w * U, d * U, up(h * U)), r)


def _planks(places, seed=3):
    """[x, z, width, height, tilt] in front of whatever it is."""
    return [part(_slab(w, 0.07, h, 0.01), paint("wood", 0.5, 2.0, seed + i), np.array(_at(x, 0.16, z)) @ FRONT, tilt(0.0, a) @ FRONT) for i, (x, z, w, h, a) in enumerate(places)]


def _door(is_battered=False):
    def wood(q, n):
        r, b = paint("wood", 0.5, 0.7, 3)(q, n)
        x, z = q[:, 0] / U, q[:, 2] / up(U)
        for low, high in ((-0.38, -0.04), (0.06, 0.40)):
            panel = (np.abs(x) < 0.17) & (z > low) & (z < high)
            edge = panel & ((np.abs(x) > 0.13) | (z < low + 0.05))
            b[panel], b[edge] = 0.1, -1.0
        if is_battered:
            hole = np.hypot((x - 0.05) * 1.3, z - 0.10 - 0.05 * np.sin(x * 40)) < 0.16
            r[hole], b[hole] = I["dark"], -1.0
        return r, b
    return part(_slab(0.52, 0.08, 0.96, 0.01), wood, (0, 0, 0), FRONT)


def _window(is_broken=False):
    def glass(q, n):
        x, z = q[:, 0] / U, q[:, 2] / up(U)
        r, b = np.full(len(q), I["white"]), np.full(len(q), 0.6)
        pane = (np.abs(x) < 0.30) & (np.abs(z) < 0.32) & (np.abs(x) > 0.03)
        r[pane], b[pane] = I["blue"], (0.4 + 0.9 * ((x + z) % 0.3 < 0.1))[pane]
        if is_broken:
            gone = pane & (np.abs(z - 0.02) < 0.20 + 0.09 * np.sin(x * 55))
            r[gone], b[gone] = I["dark"], -1.5
        return r, b
    return [part(_slab(0.74, 0.08, 0.80), glass, (0, 0, 0), FRONT), part(_slab(0.86, 0.18, 0.07), paint("white", 0.3, 1.0), np.array(_at(0, 0.05, -0.42)) @ FRONT, FRONT)]


def door():
    metal = paint("metal", 0.5, 1.1, 5, [(lambda q, n: (np.abs(np.abs(q[:, 0]) - 0.15) < 0.022) & (np.abs(n[:, 1]) > 0.5), "metal", 2.4)])
    return [_door(), *[part(_slab(0.54, 0.05, 0.13), metal, np.array(_at(0, 0.06, z)) @ FRONT, FRONT) for z in (-0.36, 0.38)],
            part(_slab(0.80, 0.09, 0.10, 0.01), paint("rust", 0.4, 0.9, 4), np.array(_at(0, 0.12, 0.02)) @ FRONT, FRONT)]


def windows():
    return _window() + _planks([(0.0, 0.27, 0.94, 0.17, 0.05), (0.0, 0.01, 0.94, 0.17, -0.06), (0.0, -0.25, 0.94, 0.17, 0.04)])


def insulation():
    def felt(q, n):
        r, b = paint("felt", 0.6, 0.6, 4)(q, n)
        x, z = np.abs(q[:, 0]) / U, np.abs(q[:, 2]) / up(U)
        trim = (np.maximum(x / 0.40, z / 0.40) > 0.78) & (np.maximum(x / 0.40, z / 0.40) < 0.94)
        r[trim], b[trim] = I["red"], 0.6
        cross = np.abs(x + z - 0.17) < 0.045
        r[cross], b[cross] = I["ornament"], 0.8
        return r, b
    return [part(_slab(0.84, 0.08, 0.80, 0.02), felt, _at(0, 0, 0.06), FRONT), part(_slab(0.94, 0.10, 0.07), paint("wood", 0.4, 1.0), np.array(_at(0, 0.02, 0.45)) @ FRONT, FRONT),
            part(limb((-0.42 * U, 0, 0), (0.42 * U, 0, 0), 0.075), paint("felt", 0.5, 0.2, 6), np.array(_at(0, 0.06, -0.40)) @ FRONT, FRONT)]


def stove():
    def iron(q, n):
        r, b = paint("metal", 0.5, 0.2, 5)(q, n)
        front, x, z = n[:, 1] > 0.5, q[:, 0] / U, q[:, 2] / up(U)
        fire = front & (np.abs(x) < 0.15) & (np.abs(z + 0.02) < 0.10)
        r[fire], b[fire] = I["orange"], 1.4
        bars = fire & ((x * 13) % 1 < 0.35)
        r[bars], b[bars] = I["dark"], 0.2
        return r, b
    return [part(_slab(0.62, 0.50, 0.44, 0.02), iron, _at(0, 0, -0.18), FRONT), part(_slab(0.72, 0.58, 0.06), paint("metal", 0.3, 1.6), _at(0, 0, 0.07), FRONT),
            part(cylinder(0.09 * U, up(0.50 * U)), paint("metal", 0.5, 1.2, 7), np.array(_at(0.16, -0.10, 0.28)) @ FRONT, FRONT),
            *[part(_slab(0.09, 0.09, 0.12), paint("metal", 0.3, 0.0), np.array(_at(x, 0.18, -0.43)) @ FRONT, FRONT) for x in (-0.25, 0.25)]]


def beds():
    turn = yaw_basis(38)
    plaid = paint("red", 0.3, 0.6, 3, [(lambda q, n: (q[:, 0] * 11 % 1) < 0.3, "orange", 0.6), (lambda q, n: (q[:, 1] * 11 % 1) < 0.3, "sash", 0.6)])
    def place(x, y, z):
        return np.array(_at(x, y, z)) @ turn
    return [part(_slab(0.94, 0.56, 0.16), paint("wood", 0.4, 0.8), place(0, 0, -0.22), turn), part(_slab(0.08, 0.60, 0.44, 0.01), paint("wood", 0.4, 1.1), place(-0.46, 0, -0.06), turn),
            part(_slab(0.88, 0.54, 0.14, 0.03), paint("felt", 0.3, 0.8), place(0.01, 0, -0.09), turn), part(_slab(0.62, 0.60, 0.17, 0.05), plaid, place(0.16, 0, -0.03), turn),
            part(_slab(0.20, 0.42, 0.13, 0.04), paint("white", 0.2, 1.4), place(-0.30, 0, 0.04), turn)]


def chest():
    trim = [(lambda q, n: np.abs(np.abs(q[:, 0]) - 0.26 * U) < 0.035, "metal", 1.0)]
    ornament = trim + [(lambda q, n: (n[:, 1] > 0.5) & (np.abs(np.abs(q[:, 0]) + np.abs(q[:, 2]) - 0.10) < 0.026), "ornament", 1.0)]
    turn = yaw_basis(28)
    return [part(_slab(0.84, 0.50, 0.40, 0.01), paint("orange", 0.4, 0.4, 3, ornament), _at(0, 0, -0.18), turn),
            part(_slab(0.86, 0.52, 0.17, 0.07), paint("orange", 0.4, 0.9, 4, trim), _at(0, 0, 0.09), turn),
            part(_slab(0.09, 0.05, 0.14), "metal", np.array(_at(0, 0.27, 0.0)) @ turn, turn)]


def nails():
    turn = yaw_basis(26)
    parts = [part(_slab(0.96, 0.44, 0.10, 0.01), paint("wood", 0.5, 1.0, 3), _at(0, 0, -0.20), turn)]
    for i, (x, y) in enumerate((x, y) for y in (-0.12, 0.12) for x in (-0.36, -0.12, 0.12, 0.36)):
        parts.append(part(cone(0.040, 0.012, up(0.40 * U)), paint("metal", 0.2, 2.2, i), np.array(_at(x + 0.05 * (y > 0), y, 0.05)) @ turn))
    return parts


def tins():
    parts = [part(limb(_at(x, 0, -0.44), _at(x, 0, 0.44), 0.035, 0.030), paint("wood", 0.5, 0.8, 3)) for x in (-0.44, 0.44)]
    sag = [(-0.44, 0.34), (-0.22, 0.24), (0.0, 0.20), (0.22, 0.24), (0.44, 0.34)]
    parts.append(part(union(*[limb(_at(*[a[0], 0, a[1]]), _at(*[b[0], 0, b[1]]), 0.016) for a, b in zip(sag, sag[1:])]), paint("metal", 0.2, 1.8)))
    for x, z, ramp, lean in ((-0.23, 0.02, "green", 0.12), (0.01, -0.04, "orange", -0.05), (0.24, 0.02, "blue", -0.14)):
        bottle = union(cylinder(0.085 * U * 1.15, up(0.26 * U), 0.02), moved(cylinder(0.035, up(0.14 * U)), (0, 0, up(0.18 * U))), k=0.03)
        parts.append(part(bottle, paint(ramp, 0.3, 1.0, 5, [(lambda q, n: q[:, 0] < -0.03, "white", 0.6)]), _at(x, 0, z), tilt(0, lean)))
    return parts


def snares():
    bow = union(limb(_at(-0.34, 0, -0.44), _at(-0.28, 0, 0.18), 0.034), limb(_at(-0.28, 0, 0.18), _at(0.0, 0, 0.42), 0.028), limb(_at(0.0, 0, 0.42), _at(0.16, 0, 0.24), 0.020))
    ring = cut(moved(cylinder(0.23 * U, 0.05), (0, 0, 0)), cylinder(0.175 * U, 0.2))
    twigs = union(*[limb(_at(x, 0, -0.46), _at(x + 0.07, 0, -0.18), 0.018) for x in (0.24, 0.34)])
    return [part(union(bow, twigs), paint("wood", 0.5, 0.9, 3)), part(ring, paint("metal", 0.2, 2.0), _at(0.15, 0.02, 0.0), tilt(np.pi / 2)),
            part(ellipsoid((0.44 * U, 0.18 * U, up(0.07 * U))), paint("white", 0.3, 0.9), _at(0, 0, -0.44))]


def _hammer(x, z, lean, size=1.0):
    basis = tilt(0.0, lean) @ FRONT
    k = U * size
    return [part(limb((0, 0, -up(0.40 * k)), (0, 0, up(0.30 * k)), 0.035 * size), paint("wood", 0.5, 1.4, 3), _at(x, 0.42, z), basis),
            part(union(moved(box((0.36 * k, 0.13 * k, up(0.15 * k)), 0.01), (0, 0, up(0.34 * k)))), paint("metal", 0.4, 1.5, 5), _at(x, 0.42, z), basis)]


def mend_door():
    return [_door(True)] + _planks([(0.0, 0.08, 0.80, 0.15, 0.42)])


def mend_window():
    return _window(True) + _planks([(0.0, 0.12, 0.92, 0.17, 0.16)])


def mend_trap():
    return nails() + _hammer(0.06, 0.16, 0.75, 1.1)


def bench():
    front = _planks([(0.0, 0.10, 0.94, 0.62, 0.0)])
    saw = part(union(_slab(0.52, 0.05, 0.15), moved(_slab(0.13, 0.07, 0.22, 0.02), (-0.30 * U, 0, 0))), paint("metal", 0.3, 1.8, 5), np.array(_at(-0.04, 0.26, 0.24)) @ FRONT, tilt(0.0, 0.10) @ FRONT)
    return front + [saw] + _hammer(0.24, 0.02, 0.2, 0.75) + [part(_slab(1.0, 0.44, 0.11, 0.01), paint("wood", 0.5, 1.3, 6), _at(0, 0.1, -0.32), FRONT)]


def rack():
    frame = union(*[limb(_at(x, y, -0.46), _at(x, 0, 0.40), 0.030) for x in (-0.40, 0.40) for y in (-0.16, 0.16)], limb(_at(-0.46, 0, 0.40), _at(0.46, 0, 0.40), 0.028))
    strips = [part(_slab(0.10, 0.05, 0.50 + 0.10 * (i % 2), 0.01), paint("blood", 0.4, 1.0, i), _at(-0.27 + 0.18 * i, 0.04, 0.10 - 0.05 * (i % 2))) for i in range(4)]
    return [part(frame, paint("wood", 0.5, 1.0, 3))] + strips


def jars():
    parts = [part(_slab(0.96, 0.34, 0.09, 0.01), paint("wood", 0.5, 1.0, 3), _at(0, 0, -0.42))]
    for x in (-0.28, 0.02, 0.32):
        parts += [part(cylinder(0.12 * U, up(0.26 * U), 0.02), paint("glass", 0.2, 1.4, 4), _at(x, 0, -0.24)), part(ellipsoid((0.11 * U, 0.11 * U, up(0.10 * U))), paint("orange", 0.3, 1.0, 5), _at(x, 0, -0.06)),
                  *[part(limb(_at(x, 0, 0.0), _at(x + dx, 0, 0.40 + dz), 0.020), paint("green", 0.3, 1.4, 6)) for dx, dz in ((-0.10, 0.0), (0.02, 0.06), (0.11, -0.05))]]
    return parts


def spikes():
    return [*[part(limb(_at(x, 0, -0.44), _at(x + 0.16, 0.1, 0.30 + 0.12 * (i % 2)), 0.050, 0.010), paint("wood", 0.5, 1.2, i)) for i, x in enumerate((-0.44, -0.24, -0.04, 0.16, 0.34))],
            part(limb(_at(-0.46, 0.12, -0.12), _at(0.48, 0.12, -0.12), 0.034), paint("wood", 0.4, 0.4, 8))]


def flue():
    pipe = [part(cylinder(0.17 * U, up(0.92 * U)), paint("metal", 0.5, 0.9, 5), _at(-0.16, 0, 0)), part(cylinder(0.20 * U, up(0.09 * U)), paint("metal", 0.3, 1.6), _at(-0.16, 0, 0.36))]
    brush = [part(limb(_at(0.28, 0.1, -0.46), _at(0.28, 0.1, 0.12), 0.026), paint("wood", 0.4, 1.2, 3)), part(ellipsoid((0.17 * U, 0.14 * U, up(0.17 * U))), paint("dark", 0.6, 1.0, 4), _at(0.28, 0.1, 0.24))]
    return pipe + brush


WORKS = {"bench": bench, "rack": rack, "jars": jars, "spikes": spikes, "flue": flue, "door": door, "windows": windows, "insulation": insulation, "stove": stove, "beds": beds, "chest": chest, "nails": nails, "tins": tins, "snares": snares,
         "mend_door": mend_door, "mend_window": mend_window, "mend_trap": mend_trap}


def build_all(out: Path):
    out.mkdir(parents=True, exist_ok=True)
    for name, model in WORKS.items():
        image = render(model(), CELL, CELL, CELL / 2, CELL / 2, reach=4.0, steps=90, shadows=False, clip_ground=False, ambient=0.46, diffuse=0.50, crease=0.05).image()
        despeckle(image).save(out / f"{name}.png", optimize=True)
    print("works", len(WORKS))
