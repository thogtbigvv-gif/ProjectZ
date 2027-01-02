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


def chest_2():
    logs = []
    for row, count in enumerate((5, 4, 5, 4)):
        for i in range(count):
            x = -0.27 + 0.135 * i + 0.068 * (row % 2)
            logs.append(part(limb(_at(x, -0.14, -0.28 + 0.14 * row), _at(x, 0.18, -0.28 + 0.14 * row), 0.052), paint("pack", 0.5, 1.1 + 0.7 * ((i + row) % 2), i + 7 * row)))
    frame = union(*[limb(_at(x, 0.12, -0.40), _at(x, 0.12, 0.34), 0.034) for x in (-0.37, 0.37)])
    return logs + [part(frame, paint("wood", 0.5, 0.9, 3), (0, 0, 0)), part(_slab(0.82, 0.36, 0.07, 0.01), paint("wood", 0.5, 1.2, 4), _at(0, 0, -0.38)), part(_slab(0.82, 0.36, 0.07, 0.01), paint("wood", 0.5, 1.2, 5), _at(0, 0, 0.32))]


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


# --- the second steps, and what came with 0.8.1 -----------------------------------------------------

def door_2():
    metal = paint("metal", 0.5, 0.9, 5, [(lambda q, n: (np.maximum(np.abs(q[:, 0]) / 0.27 / U, np.abs(q[:, 2]) / up(0.48 * U)) > 0.80) & ((q[:, 2] * 9) % 1 < 0.45), "metal", 2.3)])
    return [_door(), part(_slab(0.54, 0.05, 0.96), metal, np.array(_at(0, 0.06, 0)) @ FRONT, FRONT), part(_slab(0.92, 0.10, 0.16, 0.01), paint("wood", 0.5, 1.9, 4), np.array(_at(0, 0.14, 0.02)) @ FRONT, FRONT),
            *[part(_slab(0.09, 0.14, 0.28), paint("dark", 0.3, 1.4), np.array(_at(x, 0.12, -0.02)) @ FRONT, FRONT) for x in (-0.34, 0.34)]]


def windows_2():
    leaves = [part(_slab(0.42, 0.08, 0.84), paint("wood", 0.4, 1.3, 3 + i, [(lambda q, n: (q[:, 0] * 9 % 1) < 0.16, "wood", -0.6)]), np.array(_at(x, 0.08, 0.02)) @ FRONT, FRONT) for i, x in enumerate((-0.215, 0.215))]
    iron = [part(_slab(0.88, 0.05, 0.08), paint("metal", 0.4, 1.4, 5), np.array(_at(0, 0.14, z)) @ FRONT, FRONT) for z in (-0.28, 0.32)]
    return leaves + iron + [part(_slab(0.94, 0.07, 0.11), paint("rust", 0.4, 1.2, 4), np.array(_at(0, 0.18, 0.02)) @ FRONT, FRONT)]


def insulation_2():
    turn = yaw_basis(36)

    def felt(q, n):
        r, b = paint("felt", 0.4, 1.3, 4)(q, n)
        x, y = np.abs(q[:, 0]) / U, np.abs(q[:, 1]) / U
        edge = np.maximum(x / 0.46, y / 0.40)
        rim = (edge > 0.74) & (edge < 0.92)
        r[rim], b[rim] = I["blood"], 0.8
        horn = (np.abs(np.hypot(x - 0.14, y - 0.08) - 0.09) < 0.032) & (edge < 0.66)
        r[horn], b[horn] = I["pack"], 0.9
        return r, b
    return [part(_slab(0.92, 0.80, 0.09, 0.02), felt, _at(0, 0, -0.10), turn), part(limb((-0.42 * U, 0, 0), (0.42 * U, 0, 0), 0.085), paint("felt", 0.4, 0.9, 6), np.array(_at(0, -0.40, 0.02)) @ turn, turn)]


def stove_2():
    def bricks(q, n):
        row = np.floor(q[:, 2] * 9)
        joint = ((q[:, 2] * 9) % 1 < 0.20) | ((q[:, 0] * 5 + (row % 2) * 0.5) % 1 < 0.13)
        r, b = paint("brick", 0.5, 1.3, 3)(q, n)
        r[joint], b[joint] = I["concrete"], 0.2
        return r, b
    flame = [part(_slab(0.24, 0.05, 0.20), paint("orange", 0.3, 1.8), np.array(_at(-0.14, 0.24, -0.20)) @ FRONT, FRONT)]
    return [part(_slab(0.88, 0.42, 0.66, 0.01), bricks, _at(0, 0, -0.10), FRONT), part(_slab(0.98, 0.50, 0.08, 0.01), paint("white", 0.3, 1.1), _at(0, 0, 0.27), FRONT),
            part(cylinder(0.10 * U, up(0.16 * U), 0.02), paint("blue", 0.3, 1.5), np.array(_at(0.24, 0, 0.38)) @ FRONT, FRONT)] + flame


def beds_2():
    star = paint("ornament", 0.3, 0.6, 3, [(lambda q, n: np.hypot(((q[:, 0] + 9) % 0.16) - 0.08, ((q[:, 2] + 9) % 0.20) - 0.10) < 0.034, "sash", 1.6)])
    return [part(_slab(0.84, 0.05, 0.62), star, np.array(_at(0, -0.24, 0.12)) @ FRONT, FRONT), part(limb((-0.46 * U, 0, 0), (0.46 * U, 0, 0), 0.030), paint("wood", 0.3, 1.6), np.array(_at(0, -0.22, 0.45)) @ FRONT, FRONT),
            part(_slab(0.92, 0.54, 0.16), paint("blue", 0.4, 1.0), _at(0, 0, -0.34), FRONT), part(_slab(0.84, 0.50, 0.13, 0.04), paint("red", 0.3, 1.0, 5), _at(0.04, 0, -0.22), FRONT),
            part(_slab(0.22, 0.40, 0.12, 0.04), paint("white", 0.2, 1.5), np.array(_at(-0.28, 0, -0.13)) @ FRONT, FRONT)]


def shell():
    def tin(q, n):
        r, b = paint("red", 0.4, 1.0, 3)(q, n)
        b[(q[:, 0] * 12 % 1) < 0.25] -= 1.0
        new = (q[:, 0] > 0.0) & (q[:, 0] < 0.22)
        r[new], b[new] = I["metal"], b[new] + 0.6
        return r, b
    sides = [part(_slab(0.60, 0.44, 0.10), tin, np.array(_at(x, 0.08, 0.10)) @ FRONT, tilt(0.0, lean) @ FRONT) for x, lean in ((-0.24, 0.55), (0.24, -0.55))]
    return [part(_slab(0.17, 0.18, 0.40), paint("brick", 0.4, 1.0), np.array(_at(-0.26, -0.12, 0.28)) @ FRONT, FRONT), part(_slab(0.25, 0.24, 0.06), paint("metal", 0.3, 1.8), np.array(_at(-0.26, -0.12, 0.47)) @ FRONT, FRONT),
            part(_slab(0.72, 0.30, 0.44), paint("blue", 0.3, 0.9), _at(0, 0, -0.24), FRONT), part(_slab(0.20, 0.06, 0.18), paint("white", 0.3, 1.0), np.array(_at(0, 0.16, -0.20)) @ FRONT, FRONT)] + sides


def shell_2():
    wall = [part(_slab(0.92, 0.10, 0.42), paint("white", 0.3, 0.9), np.array(_at(0, 0, 0.22)) @ FRONT, FRONT), part(_slab(0.92, 0.12, 0.08), paint("blue", 0.3, 1.0), np.array(_at(0, 0.02, 0.42)) @ FRONT, FRONT)]
    skirt = [part(_slab(0.96, 0.10, 0.13), paint("wood", 0.5, 1.2 + 0.5 * (i % 2), 3 + i), np.array(_at(0, 0.08, z)) @ FRONT, FRONT) for i, z in enumerate((-0.28, -0.13, 0.02))]
    return wall + skirt + [part(ellipsoid((0.48 * U, 0.20 * U, up(0.11 * U))), paint("white", 0.3, 1.5), np.array(_at(0, 0.14, -0.40)) @ FRONT)]


def fence():
    parts = [part(_slab(0.165, 0.07, 0.74 + 0.07 * (i * 5 % 3 - 1)), paint("wood", 0.5, 0.7 + 0.8 * (i % 2), 3 + i), np.array(_at(-0.40 + 0.20 * i, 0, -0.09)) @ FRONT, FRONT) for i in range(5)]
    wire = [limb((a * U, 0, up(z * U)), ((a + 0.16) * U, 0, up((z + dz) * U)), 0.017) for z in (0.36, 0.46) for a, dz in ((-0.48, 0.03), (-0.32, -0.03), (-0.16, 0.03), (0.0, -0.03), (0.16, 0.03), (0.32, -0.03))]
    return parts + [part(_slab(0.98, 0.05, 0.08), paint("wood", 0.4, 0.2), np.array(_at(0, 0.07, -0.18)) @ FRONT, FRONT), part(union(*wire), paint("metal", 0.2, 2.2), (0, 0, 0), FRONT)]


def cosy():
    sides = [part(_slab(0.24, 0.10, 0.82, 0.03), paint("green", 0.3, 1.3, 3, [(lambda q, n: (q[:, 0] * 14 % 1) < 0.3, "green", 0.2), (lambda q, n: q[:, 2] < up(-0.34 * U), "sash", 1.0)]), np.array(_at(x, 0.10, 0.0)) @ FRONT, FRONT) for x in (-0.34, 0.34)]
    return _window() + sides + [part(limb((-0.50 * U, 0, 0), (0.50 * U, 0, 0), 0.030), paint("wood", 0.3, 1.5), np.array(_at(0, 0.12, 0.43)) @ FRONT, FRONT)]


def cosy_2():
    at = [(-0.48, 0.40), (-0.24, 0.26), (0.0, 0.21), (0.24, 0.26), (0.48, 0.40)]
    parts = [part(union(*[limb(_at(a[0], 0, a[1]), _at(b[0], 0, b[1]), 0.016) for a, b in zip(at, at[1:])]), paint("white", 0.2, 1.2))]
    for x, z, ramp in ((-0.36, 0.20, "red"), (-0.13, 0.10, "sash"), (0.12, 0.10, "ornament"), (0.36, 0.20, "green")):
        parts.append(part(cone(0.012, 0.11 * U, up(0.26 * U)), paint(ramp, 0.3, 1.3), _at(x, 0, z)))
    return parts + [part(_slab(0.90, 0.26, 0.07), paint("wood", 0.4, 1.3), _at(0, 0, -0.38)), part(cylinder(0.10 * U, up(0.14 * U), 0.02), paint("blue", 0.3, 1.5), _at(-0.24, 0, -0.27)),
                    part(cylinder(0.08 * U, up(0.24 * U), 0.02), paint("white", 0.3, 1.2), _at(0.02, 0, -0.23)), part(ellipsoid((0.12 * U, 0.10 * U, up(0.12 * U))), paint("green", 0.4, 1.4), _at(0.28, 0, -0.20))]


# --- what one only knows from books -----------------------------------------------------------------

def door_3():
    steel = paint("metal", 0.3, 1.5, 5, [(lambda q, n: np.abs((q[:, 0] + q[:, 2] * 0.5 + 2) % 0.5 - 0.2) < 0.05, "metal", 2.6)])
    ribs = [part(_slab(0.66, 0.08, 0.07), paint("metal", 0.3, 2.2), np.array(_at(0, 0.07, z)) @ FRONT, FRONT) for z in (-0.44, 0.44)]
    return [part(_slab(0.62, 0.10, 0.98, 0.01), steel, (0, 0, 0), FRONT)] + ribs + [part(_slab(0.90, 0.10, 0.10, 0.03), paint("dark", 0.3, 2.0), np.array(_at(0, 0.13, z)) @ FRONT, FRONT) for z in (-0.20, 0.18)]


def fence_2():
    def sheet(q, n):
        r, b = paint("jacket", 0.3, 1.4, 3)(q, n)
        b[(q[:, 0] * 12 % 1) < 0.3] -= 1.0
        x, z = q[:, 0] / U, q[:, 2] / up(U)
        mark = np.abs(np.abs(x) + np.abs(z) - 0.17) < 0.05
        r[mark], b[mark] = I["sash"], 1.4
        return r, b
    points = union(*[limb(_at(x, 0, 0.30), _at(x, 0, 0.50), 0.022) for x in (-0.42, -0.21, 0.0, 0.21, 0.42)])
    return [part(_slab(0.98, 0.09, 0.80), sheet, _at(0, 0, -0.08), FRONT), part(points, paint("metal", 0.2, 2.0), (0, 0, 0), FRONT), *[part(_slab(1.0, 0.12, 0.07), paint("metal", 0.3, 1.4), np.array(_at(0, 0.03, z)) @ FRONT, FRONT) for z in (-0.38, 0.22)]]


def insulation_3():
    def panel(q, n):
        r, b = paint("orange", 0.4, 0.8, 3)(q, n)
        x, z = np.abs(q[:, 0]) / U, np.abs(q[:, 2]) / up(U)
        edge = np.maximum(x / 0.42, z / 0.40)
        b[(edge > 0.72) & (edge < 0.86)] += 1.4
        horn = (np.abs(np.hypot(x - 0.12, q[:, 2] / up(U) - 0.03) - 0.08) < 0.035) | (x < 0.03) & (z < 0.18)
        r[horn], b[horn] = I["sash"], 1.6
        return r, b
    return [part(_slab(0.90, 0.10, 0.84, 0.01), panel, _at(0, 0, -0.06), FRONT), part(_slab(0.96, 0.13, 0.12), paint("blue", 0.3, 1.3), np.array(_at(0, 0.02, 0.43)) @ FRONT, FRONT)]


def stove_3():
    def tiles(q, n):
        r, b = paint("white", 0.2, 1.2, 3)(q, n)
        u, v = (q[:, 0] + q[:, 1] + 3) % 0.17 / 0.17 - 0.5, (q[:, 2] + 3) % 0.17 / 0.17 - 0.5
        spot = np.abs(u) + np.abs(v) < 0.34
        r[spot], b[spot] = I["blue"], 1.0
        return r, b
    return [part(_slab(0.74, 0.50, 0.50), tiles, _at(0, 0, -0.20), FRONT), part(_slab(0.84, 0.58, 0.07), paint("blue", 0.3, 1.4), _at(0, 0, 0.08), FRONT), part(_slab(0.32, 0.26, 0.40), tiles, np.array(_at(0.14, -0.08, 0.30)) @ FRONT, FRONT),
            part(_slab(0.26, 0.05, 0.22), paint("orange", 0.3, 1.9), np.array(_at(-0.10, 0.26, -0.24)) @ FRONT, FRONT)]


def beds_3():
    turn = yaw_basis(38)
    gold = paint("orange", 0.3, 1.0, 3, [(lambda q, n: np.hypot(q[:, 1], q[:, 2]) < 0.07, "sash", 1.6)])
    def place(x, y, z):
        return np.array(_at(x, y, z)) @ turn
    return [part(_slab(0.92, 0.54, 0.16), paint("blue", 0.4, 1.0), place(0, 0, -0.24), turn), part(_slab(0.09, 0.62, 0.66, 0.02), gold, place(-0.46, 0, 0.02), turn), part(_slab(0.09, 0.62, 0.42, 0.02), gold, place(0.46, 0, -0.12), turn),
            part(_slab(0.82, 0.52, 0.16, 0.04), paint("felt", 0.3, 1.0), place(0, 0, -0.11), turn), part(_slab(0.50, 0.58, 0.16, 0.06), paint("fur", 1.4, 0.8, 5), place(0.10, 0, -0.04), turn)]


def windows_3():
    steel = paint("metal", 0.3, 1.0, 5)
    leaves = [part(_slab(0.42, 0.10, 0.86), steel, np.array(_at(x, 0.06, 0.02)) @ FRONT, FRONT) for x in (-0.215, 0.215)]
    slots = [part(_slab(0.26, 0.05, 0.08), paint("dark", 0.1, -1.2), np.array(_at(x, 0.13, 0.28)) @ FRONT, FRONT) for x in (-0.215, 0.215)]
    edge = [part(_slab(0.94, 0.07, 0.08), paint("dark", 0.2, 1.9), np.array(_at(0, 0.12, z)) @ FRONT, FRONT) for z in (-0.40, 0.44)]
    return leaves + slots + edge + [part(_slab(0.98, 0.09, 0.12), paint("rust", 0.4, 1.4, 4), np.array(_at(0, 0.18, 0.0)) @ FRONT, FRONT)]


def fence_3():
    turns = np.linspace(0, 2 * np.pi * 4.5, 40)
    xs = np.linspace(-0.48, 0.48, 40)
    coil = union(*[limb(_at(xs[i], 0.1 * np.cos(turns[i]), 0.34 + 0.13 * np.sin(turns[i])), _at(xs[i + 1], 0.1 * np.cos(turns[i + 1]), 0.34 + 0.13 * np.sin(turns[i + 1])), 0.016) for i in range(39)])
    bags = union(*[moved(ellipsoid((0.16 * U, 0.12 * U, up(0.09 * U))), _at(x, 0.16, z)) for z, xs2 in ((-0.42, (-0.34, 0.0, 0.34)), (-0.28, (-0.17, 0.17))) for x in xs2])
    return fence_2()[:1] + [part(coil, paint("metal", 0.2, 2.3), (0, 0, 0), FRONT), part(bags, paint("straw", 0.5, 0.9), (0, 0, 0), FRONT)]


def spikes_3():
    poles = union(*[limb(_at(x, -0.1, -0.44), _at(x + 0.06, 0.1, 0.42 - 0.10 * (i % 2)), 0.050, 0.008) for i, x in enumerate((-0.36, -0.12, 0.12, 0.36))])
    return [part(poles, paint("metal", 0.3, 1.9), (0, 0, 0), FRONT), part(union(*[limb(_at(-0.48, 0, z), _at(0.48, 0, z), 0.040) for z in (-0.36, -0.10)]), paint("rust", 0.4, 1.2), (0, 0, 0), FRONT)]


def watch():
    legs = union(*[limb(_at(x * 1.3, 0, -0.48), _at(x, 0, 0.06), 0.040) for x in (-0.26, 0.26)], limb(_at(-0.32, 0, -0.40), _at(0.28, 0, 0.0), 0.024), limb(_at(0.32, 0, -0.40), _at(-0.28, 0, 0.0), 0.024))
    top = [part(_slab(0.78, 0.30, 0.09), paint("wood", 0.4, 1.4), np.array(_at(0, 0, 0.08)) @ FRONT, FRONT), part(_slab(0.74, 0.06, 0.07), paint("greywood", 0.4, 1.4), np.array(_at(0, 0.14, 0.34)) @ FRONT, FRONT)]
    posts = union(*[limb(_at(x, 0.05, 0.08), _at(x, 0.05, 0.48), 0.030) for x in (-0.34, 0.34)])
    return [part(legs, paint("wood", 0.4, 1.0), (0, 0, 0), FRONT), part(posts, paint("greywood", 0.4, 1.2), (0, 0, 0), FRONT)] + top + [part(ellipsoid((0.10 * U, 0.08 * U, up(0.12 * U))), paint("sash", 0.2, 1.8), _at(0, 0.10, 0.20))]


def watch_2():
    legs = union(*[limb(_at(x * 1.3, 0, -0.48), _at(x, 0, -0.06), 0.040) for x in (-0.26, 0.26)], limb(_at(-0.32, 0, -0.42), _at(0.28, 0, -0.1), 0.024), limb(_at(0.32, 0, -0.42), _at(-0.28, 0, -0.1), 0.024))
    return [part(legs, paint("wood", 0.4, 1.0), (0, 0, 0), FRONT), part(_slab(0.80, 0.24, 0.28), paint("metal", 0.4, 1.3), np.array(_at(0, 0.05, 0.06)) @ FRONT, FRONT), part(_slab(0.40, 0.05, 0.07), paint("dark", 0.1, -1.0), np.array(_at(0, 0.18, 0.10)) @ FRONT, FRONT),
            part(union(*[limb(_at(x, 0, 0.18), _at(x, 0, 0.40), 0.030) for x in (-0.34, 0.34)]), paint("greywood", 0.4, 1.2), (0, 0, 0), FRONT), part(_slab(0.98, 0.34, 0.11), paint("blue", 0.3, 1.4), np.array(_at(0, 0.02, 0.43)) @ FRONT, FRONT), part(ellipsoid((0.08 * U, 0.08 * U, up(0.09 * U))), paint("sash", 0.2, 1.8), _at(0.12, 0.12, 0.28))]


def power_3():
    bolt = union(limb(_at(0.12, 0.2, 0.46), _at(-0.12, 0.2, 0.02), 0.055), limb(_at(-0.12, 0.2, 0.02), _at(0.12, 0.2, 0.02), 0.045), limb(_at(0.12, 0.2, 0.02), _at(-0.10, 0.2, -0.44), 0.055, 0.01))
    wires = union(*[limb(_at(-0.44, 0, z), _at(0.44, 0, z), 0.020) for z in (-0.26, 0.02, 0.30)])
    return [part(wires, paint("orange", 0.2, 1.6), (0, 0, 0), FRONT), part(union(*[limb(_at(x, 0, -0.46), _at(x, 0, 0.44), 0.045) for x in (-0.44, 0.44)]), paint("dark", 0.3, 1.8), (0, 0, 0), FRONT), part(bolt, paint("sash", 0.1, 2.0), (0, 0, 0), FRONT)]


def shell_3():
    def wall(q, n):
        r, b = paint("white", 0.3, 1.0, 3)(q, n)
        z, x = q[:, 2] / up(U), (q[:, 0] / U + 3) % 0.22 - 0.11
        for low, high in ((0.20, 0.5), (-0.5, -0.16)):
            band = (z > low) & (z < high)
            r[band], b[band] = I["blue"], 0.9
        curl = (np.abs(np.hypot(x, z - 0.33) - 0.06) < 0.026) | (np.abs(np.hypot(x, z + 0.32) - 0.06) < 0.026)
        r[curl], b[curl] = I["white"], 1.5
        return r, b
    return [part(_slab(0.92, 0.12, 0.92), wall, _at(0, 0, 0), FRONT), *[part(_slab(0.96, 0.15, 0.05), paint("sash", 0.3, 1.3), np.array(_at(0, 0.01, z)) @ FRONT, FRONT) for z in (0.19, -0.15)]]


def cosy_3():
    body = paint("green", 0.2, 1.6, 3, [(lambda q, n: np.maximum(np.abs(q[:, 0]) / 0.17, np.abs(q[:, 2]) / 0.19) > 0.78, "pack", 1.0), (lambda q, n: np.abs(np.abs(q[:, 0]) - 0.04) < 0.016, "white", 1.6)])
    return [part(_slab(0.46, 0.14, 0.46, 0.01), body, _at(-0.06, 0, -0.22), FRONT), part(limb(_at(-0.06, 0, 0.0), _at(-0.02, 0, 0.36), 0.036), paint("pack", 0.3, 1.0), (0, 0, 0)), part(ellipsoid((0.08 * U, 0.08 * U, up(0.11 * U))), paint("pack", 0.3, 1.6), _at(0.0, 0, 0.42)),
            part(union(limb(_at(-0.05, 0.1, 0.22), _at(0.10, 0.12, -0.10), 0.045), limb(_at(-0.05, 0.1, 0.22), _at(-0.20, 0.12, 0.0), 0.040)), paint("blue", 0.3, 2.4), (0, 0, 0)), part(limb(_at(0.30, 0, -0.42), _at(0.24, 0, 0.36), 0.020), paint("sash", 0.2, 1.5), (0, 0, 0))]


def stove_4():
    drum = paint("orange", 0.3, 0.9, 3, [(lambda q, n: np.abs(np.abs(q[:, 2]) - 0.13) < 0.022, "sash", 1.5), (lambda q, n: np.abs(np.arctan2(q[:, 1], q[:, 0]) - 1.2) < 0.18, "orange", 2.2)])
    return [part(union(cylinder(0.25 * U, up(0.66 * U), 0.02), moved(ellipsoid((0.25 * U, 0.25 * U, up(0.14 * U))), (0, 0, up(0.33 * U)))), drum, _at(-0.10, 0, -0.06)), part(ellipsoid((0.10 * U, 0.05 * U, up(0.10 * U))), paint("white", 0.1, 2.0), _at(-0.08, 0.26, 0.10)),
            part(union(limb(_at(-0.10, 0, 0.38), _at(-0.10, 0, 0.48), 0.030), limb(_at(-0.10, 0, 0.47), _at(0.36, 0, 0.47), 0.030), limb(_at(0.36, 0, 0.47), _at(0.36, 0, -0.44), 0.030)), paint("orange", 0.2, 1.7), (0, 0, 0)),
            part(ellipsoid((0.09 * U, 0.05 * U, up(0.09 * U))), paint("red", 0.2, 1.8), _at(0.36, 0.08, 0.02)), *[part(limb(_at(x, 0.1, -0.46), _at(x, 0.1, -0.34), 0.030), paint("dark", 0.2, 1.6), (0, 0, 0)) for x in (-0.26, 0.06)]]


def bench_2():
    vise = union(moved(_slab(0.34, 0.20, 0.13), (-0.22 * U, 0, up(-0.06 * U))), moved(_slab(0.10, 0.22, 0.30), (-0.34 * U, 0, up(0.06 * U))), moved(_slab(0.10, 0.22, 0.30), (-0.10 * U, 0, up(0.06 * U))))
    stone = lambda p: np.maximum(np.hypot(p[..., 0] - 0.24 * U, (p[..., 2] - up(0.10 * U)) * 0.9) - 0.19 * U, np.abs(p[..., 1]) - 0.07)
    return [part(_slab(1.0, 0.44, 0.13, 0.01), paint("wood", 0.5, 1.3, 6), _at(0, 0.0, -0.26), FRONT), *[part(_slab(0.12, 0.34, 0.20), paint("wood", 0.4, 0.5), np.array(_at(x, 0, -0.42)) @ FRONT, FRONT) for x in (-0.38, 0.38)],
            part(vise, paint("blue", 0.3, 1.4), (0, 0, 0), FRONT), part(stone, paint("concrete", 0.4, 1.9), (0, 0, 0), FRONT), part(limb(_at(0.24, 0.10, 0.10), _at(0.42, 0.14, 0.26), 0.022), paint("sash", 0.2, 1.5), (0, 0, 0), FRONT)]


def power():
    bulb = part(ellipsoid((0.20 * U, 0.20 * U, up(0.22 * U))), paint("sash", 0.1, 2.8), _at(0.10, 0, 0.18))
    return [bulb, part(cylinder(0.10 * U, up(0.14 * U), 0.01), paint("metal", 0.3, 1.4), _at(0.10, 0, -0.06)), part(_slab(0.52, 0.34, 0.32, 0.01), paint("dark", 0.3, 1.8), _at(-0.12, 0, -0.30), FRONT),
            *[part(cylinder(0.05 * U, up(0.10 * U)), paint(ramp, 0.3, 1.5), np.array(_at(-0.12 + x, 0, -0.10)) @ FRONT, FRONT) for x, ramp in ((-0.16, "red"), (0.10, "blue"))]]


def power_2():
    def cells(q, n):
        r, b = paint("jeans", 0.2, 0.8, 3)(q, n)
        lines = ((q[:, 0] + 3) % 0.15 < 0.022) | ((q[:, 2] + 3) % 0.15 < 0.025)
        r[lines], b[lines] = I["metal"], 1.6
        shine = np.abs((q[:, 0] + q[:, 2] + 3) % 0.6 - 0.2) < 0.045
        b[shine] += 1.5
        return r, b
    return [part(_slab(0.90, 0.07, 0.66), cells, _at(0, 0, 0.14), FRONT), part(union(*[limb(_at(x, -0.1, 0.0), _at(x, -0.1, -0.48), 0.030) for x in (-0.28, 0.28)]), paint("metal", 0.3, 1.2), (0, 0, 0), FRONT), part(_slab(0.96, 0.05, 0.06), paint("metal", 0.2, 2.0), np.array(_at(0, 0.03, 0.48)) @ FRONT, FRONT)]


def bench_3():
    def front(q, n):
        x, z = q[:, 0] / U, q[:, 2] / up(U)
        r, b = np.full(len(q), I["jacket"]), np.full(len(q), 1.5)
        b[(np.abs((x + 0.36) % 0.36 - 0.02) < 0.02) | (np.abs((z + 0.5) % 0.25 - 0.01) < 0.025)] = -0.6
        label = (np.abs((x + 0.36) % 0.36 - 0.20) < 0.09) & (np.abs((z + 0.5) % 0.25 - 0.15) < 0.05)
        r[label], b[label] = I["white"], 1.5
        return r, b
    stone = lambda p: np.maximum(np.hypot(p[..., 0] - 0.22 * U, (p[..., 2] - up(0.20 * U)) * 0.9) - 0.20 * U, np.abs(p[..., 1]) - 0.07)
    return [part(_slab(0.72, 0.30, 0.94, 0.01), front, _at(-0.10, 0, 0), FRONT), part(stone, paint("concrete", 0.4, 2.1), _at(0.10, 0.34, -0.10), FRONT), part(limb(_at(0.28, 0.44, 0.08), _at(0.46, 0.46, -0.10), 0.024), paint("sash", 0.2, 1.6), (0, 0, 0), FRONT)]


def _drape(ramp, border, xs, is_padded):
    def cloth(q, n):
        r, b = paint(ramp, 0.5, 1.0, 3)(q, n)
        b += 0.7 * np.sin(q[:, 0] * 60)
        z = q[:, 2] / up(U)
        for at in (-0.36, 0.0):
            line = np.abs(z - at) < 0.035
            r[line], b[line] = I[border], 1.4
        return r, b
    parts = [part(limb(_at(-0.46, 0, 0.42), _at(0.46, 0, 0.42), 0.026), paint("wood", 0.4, 1.3), (0, 0, 0), FRONT), *[part(limb(_at(x, 0, 0.42), _at(x, 0, -0.46), 0.022), paint("wood", 0.4, 0.8), (0, 0, 0), FRONT) for x in (-0.44, 0.44)]]
    parts += [part(_slab(w, 0.10, 0.84, 0.03), cloth, np.array(_at(x, 0.06, -0.02)) @ FRONT, FRONT) for x, w in xs]
    return parts + ([part(_slab(0.94, 0.14, 0.18, 0.02), paint(ramp, 0.4, 1.7, 5, [(lambda q, n: np.abs(((q[:, 0] + 2) % 0.13) - 0.065) < 0.025, border, 1.6)]), np.array(_at(0, 0.10, 0.36)) @ FRONT, FRONT)] if is_padded else [])


def inner():
    return _drape("felt", "blood", [(-0.28, 0.30)], False)


def inner_2():
    return _drape("deel", "sash", [(-0.28, 0.32), (0.31, 0.24)], True)


def _drop(x, z, size=1.0):
    return part(union(moved(ellipsoid((0.11 * U * size, 0.09 * U * size, up(0.11 * U * size))), (0, 0, 0)), moved(cone(0.085 * U * size, 0.0, up(0.20 * U * size)), (0, 0, up(0.13 * U * size)))), paint("ornament", 0.2, 2.2), _at(x, 0.36, z))


def water():
    def staves(q, n):
        around = np.arctan2(q[:, 1], q[:, 0])
        r, b = paint("wood", 0.5, 1.6, 3)(q, n)
        b[((around * 2.4) % 1) < 0.14] -= 1.6
        for z in (-0.28, 0.20):
            hoop = np.abs(q[:, 2] / up(U) - z) < 0.045
            r[hoop], b[hoop] = I["metal"], 1.5
        return r, b
    return [part(cylinder(0.33 * U, up(0.80 * U), 0.03), staves, _at(-0.06, 0, -0.06)), part(cylinder(0.29 * U, up(0.06 * U)), paint("pack", 0.3, 1.8), _at(-0.06, 0, 0.37)), _drop(0.34, -0.14, 1.1)]


def water_2():
    copper = paint("orange", 0.3, 0.9, 3, [(lambda q, n: np.abs(np.abs(q[:, 2]) - 0.13) < 0.022, "sash", 1.5), (lambda q, n: np.abs(np.arctan2(q[:, 1], q[:, 0]) - 1.9) < 0.16, "orange", 2.2)])
    bricks = paint("brick", 0.7, 1.0, 4, [(lambda q, n: (q[:, 2] + 2) % 0.09 < 0.018, "brick", -0.6)])
    return [part(union(cylinder(0.27 * U, up(0.58 * U), 0.02), moved(ellipsoid((0.27 * U, 0.27 * U, up(0.13 * U))), (0, 0, up(0.29 * U)))), copper, _at(-0.08, 0, 0.06)), part(_slab(0.70, 0.5, 0.22, 0.01), bricks, _at(-0.08, 0, -0.36), FRONT),
            part(union(limb(_at(0.10, 0.25, -0.12), _at(0.30, 0.25, -0.12), 0.030), limb(_at(0.30, 0.25, -0.12), _at(0.30, 0.25, -0.20), 0.028), limb(_at(0.16, 0.25, -0.02), _at(0.30, 0.25, -0.02), 0.020)), paint("sash", 0.2, 1.7), (0, 0, 0)), _drop(0.34, -0.38, 0.9)]


def larder():
    pan = lambda p: np.maximum(np.hypot(p[..., 0] + 0.24 * U, (p[..., 2] + up(0.16 * U)) * 0.9) - 0.16 * U, np.abs(p[..., 1]) - 0.03)
    return [part(_slab(0.98, 0.28, 0.09, 0.01), paint("wood", 0.5, 1.4, 3), _at(0, 0, 0.18), FRONT), *[part(cylinder(0.10 * U, up(0.20 * U), 0.01), paint(r, 0.3, 1.6), np.array(_at(x, 0, 0.32)) @ FRONT, FRONT) for x, r in ((-0.32, "ornament"), (-0.08, "red"), (0.30, "ornament"))],
            part(pan, paint("dark", 0.3, 2.4), np.array(_at(0, 0.12, 0)) @ FRONT, FRONT), part(limb(_at(-0.24, 0.12, 0.0), _at(-0.24, 0.12, 0.16), 0.022), paint("dark", 0.2, 2.0), (0, 0, 0), FRONT),
            *[part(ellipsoid((0.085 * U, 0.085 * U, up(0.075 * U))), paint("orange", 0.3, 1.5), np.array(_at(0.26 + 0.05 * (-1) ** i, 0.14, 0.06 - 0.13 * i)) @ FRONT) for i in range(4)]]


def larder_2():
    parts = [part(_slab(0.98, 0.30, 0.07, 0.01), paint("wood", 0.5, 1.3, 3), _at(0, 0, z), FRONT) for z in (-0.44, 0.02)]
    for z in (-0.25, 0.21):
        for i, x in enumerate((-0.32, 0.0, 0.32)):
            ramp = ("blood", "sash", "green")[(i + int(z > 0)) % 3]
            parts += [part(cylinder(0.125 * U, up(0.26 * U), 0.02), paint(ramp, 0.3, 1.5), np.array(_at(x, 0.05, z)) @ FRONT, FRONT), part(cylinder(0.13 * U, up(0.06 * U), 0.01), paint("white", 0.2, 1.4), np.array(_at(x, 0.05, z + 0.16)) @ FRONT, FRONT)]
    return parts


def larder_3():
    def bricks(q, n):
        x, z = q[:, 0] / U, q[:, 2] / up(U)
        row = np.floor((z + 1) / 0.15).astype(int)
        r, b = paint("brick", 0.7, 1.1, 4)(q, n)
        b[((z + 1) % 0.15 < 0.035) | ((x + 0.14 * (row % 2) + 2) % 0.28 < 0.03)] = -0.6
        mouth = (np.abs(x + 0.14) < 0.22) & (z < 0.06) & (np.hypot((x + 0.14) * 1.0, np.maximum(z + 0.10, 0) * 1.4) < 0.22)
        r[mouth], b[mouth] = I["dark"], 0.2
        glow = mouth & (z < -0.14)
        r[glow], b[glow] = I["orange"], 2.0
        return r, b
    return [part(_slab(0.92, 0.40, 0.62, 0.01), bricks, _at(0, 0, -0.16), FRONT), part(_slab(1.0, 0.48, 0.09, 0.01), paint("concrete", 0.4, 2.0), _at(0, 0, 0.19), FRONT),
            part(cylinder(0.19 * U, up(0.20 * U), 0.02), paint("dark", 0.2, 2.4), np.array(_at(0.16, 0, 0.33)) @ FRONT), part(ellipsoid((0.15 * U, 0.10 * U, up(0.09 * U))), paint("pack", 0.3, 1.8), np.array(_at(-0.24, 0.05, 0.29)) @ FRONT)]


def medicine():
    def door(q, n):
        x, z = q[:, 0] / U, q[:, 2] / up(U)
        r, b = np.full(len(q), I["white"]), np.full(len(q), 1.2)
        b[(np.abs(np.abs(x) - 0.27) < 0.02) | (np.abs(np.abs(z) - 0.42) < 0.02)] = -0.6
        cross = ((np.abs(x) < 0.065) & (np.abs(z - 0.02) < 0.21)) | ((np.abs(x) < 0.21) & (np.abs(z - 0.02) < 0.065))
        r[cross], b[cross] = I["red"], 1.6
        return r, b
    return [part(_slab(0.66, 0.26, 0.94, 0.02), door, _at(0, 0, 0), FRONT)]


def medicine_2():
    basin = cut(cylinder(0.24 * U, up(0.20 * U), 0.03), moved(cylinder(0.20 * U, up(0.20 * U)), (0, 0, up(0.08 * U))))
    return [part(_slab(0.92, 0.36, 0.09, 0.01), paint("wood", 0.5, 1.4, 3), _at(0, 0, -0.12), FRONT), *[part(_slab(0.08, 0.10, 0.34), paint("wood", 0.4, 0.8), np.array(_at(x, 0.1, -0.33)) @ FRONT, FRONT) for x in (-0.38, 0.38)],
            part(basin, paint("white", 0.2, 1.6), np.array(_at(-0.18, 0, 0.03)) @ FRONT), part(cylinder(0.19 * U, up(0.03 * U)), paint("ornament", 0.2, 2.0), np.array(_at(-0.18, 0, 0.06)) @ FRONT), part(_slab(0.20, 0.10, 0.30, 0.02), paint("red", 0.3, 1.5), np.array(_at(-0.36, 0.2, -0.02)) @ FRONT, FRONT),
            part(ellipsoid((0.16 * U, 0.14 * U, up(0.14 * U))), paint("blue", 0.3, 1.8), np.array(_at(0.26, 0, 0.06)) @ FRONT), part(union(limb(_at(0.16, 0, 0.14), _at(0.26, 0, 0.32), 0.018), limb(_at(0.26, 0, 0.32), _at(0.36, 0, 0.14), 0.018)), paint("dark", 0.2, 2.0), (0, 0, 0), FRONT)]


WORKS = {"bench_3": bench_3, "inner": inner, "inner_2": inner_2, "water": water, "water_2": water_2, "larder": larder, "larder_2": larder_2, "larder_3": larder_3, "medicine": medicine, "medicine_2": medicine_2, "bench": bench, "rack": rack, "jars": jars, "spikes": spikes, "flue": flue, "door": door, "windows": windows, "insulation": insulation, "stove": stove, "beds": beds, "chest": chest, "chest_2": chest_2, "nails": nails, "tins": tins, "snares": snares,
         "mend_door": mend_door, "mend_window": mend_window, "mend_trap": mend_trap,
         "door_2": door_2, "windows_2": windows_2, "insulation_2": insulation_2, "stove_2": stove_2, "beds_2": beds_2, "shell": shell, "shell_2": shell_2, "fence": fence, "cosy": cosy, "cosy_2": cosy_2,
         "door_3": door_3, "fence_2": fence_2, "insulation_3": insulation_3, "stove_3": stove_3, "stove_4": stove_4, "windows_3": windows_3, "fence_3": fence_3, "spikes_3": spikes_3, "watch": watch, "watch_2": watch_2, "power_3": power_3, "bench_2": bench_2, "beds_3": beds_3, "shell_3": shell_3, "cosy_3": cosy_3, "power": power, "power_2": power_2}


def build_all(out: Path):
    out.mkdir(parents=True, exist_ok=True)
    for name, model in WORKS.items():
        image = render(model(), CELL, CELL, CELL / 2, CELL / 2, reach=4.0, steps=90, shadows=False, clip_ground=False, ambient=0.46, diffuse=0.50, crease=0.05).image()
        despeckle(image).save(out / f"{name}.png", optimize=True)
    print("works", len(WORKS))
