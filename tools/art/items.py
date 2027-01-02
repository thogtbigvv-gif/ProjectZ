"""Inventory icons. One PNG per item, 32 px per grid cell, object centred.

Units: 1.0 across is one cell. Up is stretched by 32 / 27.7 because the renderer looks
down at 30 degrees; `up()` compensates, so up(1.0) is one cell as well.
"""
from __future__ import annotations

import sys
from multiprocessing import Pool
from pathlib import Path

import numpy as np
from PIL import Image

import noise
import palette as pal
from render import PZ, Part, box, cone, cut, cylinder, despeckle, ellipsoid, limb, moved, render, union, yaw_basis

I = pal.INDEX
CELL = 32
TURN = yaw_basis(28)


def up(cells):
    return cells * CELL / PZ


def paint(base, wear=0.5, bias=0.2, seed=1, bands=()):
    """Ramp `base`; each band is (test(q, n), ramp, bias)."""
    def f(q, n):
        r = np.full(len(q), I[base])
        b = (noise.value(q[:, 0] + 0.4 * q[:, 2] + 9, q[:, 1] - 0.6 * q[:, 2] + 9, 5, 64, seed) - 0.5) * 2 * wear + bias
        for test, ramp, extra in bands:
            m = test(q, n)
            r[m], b[m] = I[ramp], extra
        return r, b
    return f


def part(sdf, mat, pos=(0, 0, 0), basis=TURN):
    return Part(sdf, mat, np.asarray(pos, float), basis)


def tilt(pitch=0.0, roll=0.0, yaw=0.0):
    cp, sp, cr, sr = np.cos(pitch), np.sin(pitch), np.cos(roll), np.sin(roll)
    a = np.array([[1, 0, 0], [0, cp, sp], [0, -sp, cp]])
    b = np.array([[cr, 0, sr], [0, 1, 0], [-sr, 0, cr]])
    return a @ b @ yaw_basis(yaw)


def lying(axis_yaw):
    """Local z becomes horizontal."""
    return np.array([[0, 0, 1.0], [0, 1, 0], [-1, 0, 0]]) @ yaw_basis(axis_yaw)


# --- food ------------------------------------------------------------------------------
def can(label, stripe):
    body = cylinder(0.31, up(0.58), 0.02)
    m = paint("metal", 0.4, 0.8, 2, [
        (lambda q, n: (np.abs(q[:, 2]) < up(0.21)) & (np.abs(n[:, 2]) < 0.5), label, 0.4),
        (lambda q, n: (np.abs(q[:, 2]) < up(0.05)) & (np.abs(n[:, 2]) < 0.5), stripe, 0.6)])
    rim = moved(cut(cylinder(0.31, 0.05), cylinder(0.26, 0.2)), (0, 0, up(0.29)))
    return [part(body, m), part(rim, paint("metal", 0.2, 1.4))]


def noodles():
    bag = box((0.78, 0.20, up(0.56)), 0.07)
    m = paint("orange", 0.4, 0.6, 3, [
        (lambda q, n: np.abs(np.abs(q[:, 2]) - up(0.26)) < 0.05, "white", 0.4),
        (lambda q, n: np.hypot(q[:, 0], q[:, 2] / 1.15) < 0.19, "sash", 1.0),
        (lambda q, n: (np.hypot(q[:, 0], q[:, 2] / 1.15) < 0.19) & (((q[:, 2] + q[:, 0]) % 0.10) < 0.04), "white", 0.6)])
    return [part(bag, m, basis=yaw_basis(12))]


def lumps(ramp, seed, count, size, bias=0.6, wear=0.5):
    rng = np.random.default_rng(seed)
    shapes = []
    for i in range(count):
        a = i / count * 2 * np.pi + 0.4
        r = 0.23 if count > 3 else 0.18
        shapes.append(moved(ellipsoid(np.array(size) * rng.uniform(0.85, 1.1)), (np.cos(a) * r, np.sin(a) * r * 1.3, rng.uniform(-0.06, 0.02))))
    shapes.append(moved(ellipsoid(np.array(size)), (0.02, 0, up(0.16))))
    return [part(s, paint(ramp, wear, bias, seed + i)) for i, s in enumerate(shapes)]


def strips():
    parts = []
    for i, (x, lean) in enumerate(((-0.24, 0.10), (-0.05, -0.06), (0.15, 0.05), (0.30, -0.08))):
        parts.append(part(limb((x, i * 0.05, up(-0.30)), (x + lean, i * 0.05, up(0.30)), 0.085, 0.065), paint("blood" if i % 2 else "wood", 0.9, 0.3, 4 + i), basis=np.eye(3)))
    string = limb((-0.34, 0.28, up(0.20)), (0.36, 0.30, up(0.16)), 0.028)
    return parts + [part(string, paint("straw", 0.3, 1.0), basis=np.eye(3))]


def chocolate():
    b = tilt(-0.5, 0.25, 10)
    return [part(box((0.50, 0.12, up(0.66)), 0.02), paint("deel", 0.3, 0.4, 2, [
                (lambda q, n: np.abs(q[:, 2]) < up(0.10), "sash", 0.8),
                (lambda q, n: q[:, 2] > up(0.20), "metal", 1.6)]), basis=b)]


def jam():
    jar = cylinder(0.27, up(0.50), 0.05)
    return [part(jar, paint("red", 0.5, 0.7, 3, [(lambda q, n: (np.abs(q[:, 2] + up(0.02)) < up(0.12)) & (np.abs(n[:, 2]) < 0.4), "white", 0.6)]), (0, 0, -up(0.05))),
            part(cylinder(0.24, up(0.12), 0.01), paint("sash", 0.3, 0.6), (0, 0, up(0.26)))]


# --- drinks ------------------------------------------------------------------------------
def bottle():
    body = union(cylinder(0.27, up(1.05), 0.07), moved(cone(0.25, 0.10, up(0.26)), (0, 0, up(0.62))), k=0.04)
    ridges = lambda q, n: (np.abs((q[:, 2] % 0.20) - 0.10) < 0.018) & (np.abs(q[:, 2] + 0.05) > up(0.20)) & (q[:, 2] < up(0.45))
    return [part(body, paint("ornament", 0.3, 1.1, 2, [(ridges, "ornament", 0.0), (lambda q, n: np.abs(q[:, 2] + 0.05) < up(0.18), "white", 0.7), (lambda q, n: np.abs(q[:, 2] + 0.05) < up(0.05), "blue", 0.8)]), (0, 0, -up(0.16))),
            part(cylinder(0.115, up(0.14), 0.01), paint("blue", 0.2, 0.4), (0, 0, up(0.66)))]


def empty_bottle():
    """The bottle again, clear and without its cap's seal, so that it reads as empty."""
    body = union(cylinder(0.27, up(1.05), 0.07), moved(cone(0.25, 0.10, up(0.26)), (0, 0, up(0.62))), k=0.04)
    ridges = lambda q, n: (np.abs((q[:, 2] % 0.20) - 0.10) < 0.018) & (q[:, 2] < up(0.45))
    return [part(body, paint("metal", 0.2, 1.1, 2, [(ridges, "metal", 0.1), (lambda q, n: q[:, 2] < -up(0.44), "ornament", 0.6)]), (0, 0, -up(0.16))),
            part(cylinder(0.105, up(0.10), 0.01), paint("metal", 0.2, 0.2), (0, 0, up(0.64)))]


def snow_bottle():
    parts = bottle()
    body = union(cylinder(0.275, up(0.95), 0.07), k=0.0)
    snow = paint("white", 0.9, 0.9, 5, [(lambda q, n: q[:, 2] > up(0.36), "metal", 1.2)])
    return [part(body, snow, (0, 0, -up(0.20)))] + parts


def buuz(steam=False):
    """Pleated dumplings: round, pinched at the top, with a small hole."""
    def one(at, seed):
        shape = union(ellipsoid((0.21, 0.21, up(0.15))), moved(cone(0.10, 0.045, up(0.12)), (0, 0, up(0.13))), k=0.05)
        pleats = lambda q, n: (((np.arctan2(q[:, 1], q[:, 0]) * 9 / np.pi) % 1) < 0.28) & (q[:, 2] > up(0.02))
        hole = lambda q, n: np.hypot(q[:, 0], q[:, 1]) < 0.035
        return part(shape, paint("felt" if steam else "white", 0.4, 1.1 if steam else 0.5, seed, [(pleats, "felt" if steam else "ornament", 0.2), (hole, "wood", 0.2)]), at)
    dish = part(cylinder(0.44, 0.06, 0.02), paint("orange" if steam else "metal", 0.3, 0.8), (0, 0, -up(0.26)))
    return [dish, one((-0.19, 0.10, -up(0.10)), 3), one((0.20, 0.12, -up(0.10)), 4), one((0.0, -0.20, -up(0.08)), 5), one((0.02, 0.02, up(0.14)), 6)]


def coal():
    rng = np.random.default_rng(8)
    parts = []
    for i, at in enumerate(((-0.20, 0.10, -up(0.14)), (0.20, 0.08, -up(0.16)), (0.0, -0.16, -up(0.10)), (0.03, 0.05, up(0.10)))):
        lump = cut(ellipsoid(np.array((0.24, 0.21, 0.19)) * rng.uniform(0.9, 1.1)), moved(box((1, 1, 1)), (0.68, 0.1, 0.05)))
        parts.append(part(lump, paint("dark", 1.2, 0.5, 4 + i, [(lambda q, n: n[:, 0] * 0.6 + n[:, 2] > 1.05, "metal", 0.9)]), at, yaw_basis(37 * i)))
    return parts


def carton():
    body = box((0.42, 0.42, up(0.56)), 0.01)
    m = paint("sash", 0.3, 0.7, 4, [(lambda q, n: q[:, 2] < -up(0.12), "green", 0.8), (lambda q, n: np.hypot(q[:, 0] - 0.02, q[:, 2] - up(0.06)) < 0.12, "orange", 1.0)])
    return [part(body, m, (0, 0, -up(0.08))), part(box((0.42, 0.06, up(0.14)), 0.01), paint("white", 0.2, 0.6), (0, 0, up(0.27)))]


def thermos():
    body = cylinder(0.27, up(1.02), 0.03)
    m = paint("red", 0.3, 0.6, 2, [(lambda q, n: np.abs(q[:, 2]) < up(0.10), "sash", 0.7), (lambda q, n: (np.abs(q[:, 2]) < up(0.06)) & (((np.arctan2(q[:, 1], q[:, 0]) * 3) % 1) < 0.5), "ornament", 0.9)])
    return [part(body, m, (0, 0, -up(0.20))), part(cylinder(0.24, up(0.30), 0.04), paint("metal", 0.3, 1.2), (0, 0, up(0.52))),
            part(union(limb((0.27, 0, up(0.14)), (0.40, 0, up(0.05)), 0.035), limb((0.40, 0, up(0.05)), (0.40, 0, -up(0.40)), 0.035), limb((0.40, 0, -up(0.40)), (0.27, 0, -up(0.48)), 0.035)), paint("dark", 0.3, 1.4), basis=yaw_basis(20))]


def soda():
    m = paint("ornament", 0.3, 0.7, 2, [(lambda q, n: np.abs(n[:, 2]) > 0.6, "metal", 1.2), (lambda q, n: (np.abs(n[:, 2]) < 0.6) & (np.abs(q[:, 2] - 0.4 * q[:, 0]) < 0.09), "white", 0.9), (lambda q, n: np.abs(q[:, 2]) > up(0.29), "metal", 0.8)])
    return [part(cylinder(0.25, up(0.66), 0.03), m)]


# --- medical ------------------------------------------------------------------------------
def bandage():
    roll = cylinder(0.27, 0.44, 0.02)
    spiral = lambda q, n: (np.abs(n[:, 2]) > 0.6) & ((np.hypot(q[:, 0], q[:, 1]) * 9 % 1) < 0.35)
    return [part(roll, paint("white", 0.3, 0.7, 2, [(spiral, "white", -0.8), (lambda q, n: (np.abs(n[:, 2]) < 0.6) & (np.abs(q[:, 2]) < 0.05), "felt", -0.4)]), (0, 0, up(0.04)), lying(35)),
            part(limb((0.05, 0.2, -up(0.24)), (0.38, 0.32, -up(0.26)), 0.05), paint("white", 0.3, 0.5), basis=np.eye(3))]


def rag():
    lump = union(*[moved(ellipsoid((0.20, 0.17, 0.11)), p) for p in ((-0.18, 0, 0), (0.12, 0.08, 0.05), (0.05, -0.12, 0.12), (0.22, -0.04, -0.05), (-0.06, 0.2, -0.05))], k=0.05)
    return [part(lump, paint("deel", 0.9, 0.7, 6, [(lambda q, n: ((q[:, 0] + q[:, 2]) % 0.16) < 0.04, "sash", 0.0)]))]


def pills():
    m = paint("white", 0.2, 0.8, 2, [(lambda q, n: np.abs(q[:, 2] + up(0.06)) < up(0.06), "green", 1.0), (lambda q, n: q[:, 2] > up(0.13), "blue", 0.8)])
    blister = paint("metal", 0.2, 1.3, 3, [(lambda q, n: (n[:, 1] > 0.4) & (np.hypot((q[:, 0] % 0.14) - 0.07, (q[:, 2] % 0.14) - 0.07) < 0.045), "white", 1.2)])
    return [part(box((0.60, 0.22, up(0.42)), 0.01), m, (-0.06, -0.1, up(0.06)), yaw_basis(18)), part(box((0.42, 0.04, up(0.26)), 0.01), blister, (0.16, 0.28, -up(0.14)), tilt(-0.7, 0, 18))]


def antiseptic():
    return [part(union(cylinder(0.23, up(0.44), 0.04), moved(cylinder(0.10, up(0.62)), (0, 0, up(0.06)))), paint("rust", 0.2, 0.9, 2, [(lambda q, n: (np.abs(q[:, 2]) < up(0.13)) & (np.hypot(q[:, 0], q[:, 1]) > 0.2), "white", 0.7), (lambda q, n: (np.abs(q[:, 2]) < up(0.03)) & (np.hypot(q[:, 0], q[:, 1]) > 0.2), "green", 0.8)]), (0, 0, -up(0.08))),
            part(cylinder(0.12, up(0.12), 0.01), paint("white", 0.2, 0.8), (0, 0, up(0.33)))]


def first_aid():
    """White cross on green, the ISO first-aid sign."""
    cross = lambda q, n: (n[:, 1] > 0.6) & (((np.abs(q[:, 0]) < 0.12) & (np.abs(q[:, 2]) < 0.36)) | ((np.abs(q[:, 2]) < 0.12) & (np.abs(q[:, 0]) < 0.34)))
    return [part(box((1.66, 0.50, up(1.16)), 0.08), paint("green", 0.4, 0.9, 2, [(cross, "white", 1.0), (lambda q, n: (n[:, 1] < 0.6) & (np.abs(q[:, 1]) < 0.03), "dark", 0.4)]), (0, 0, -up(0.10)), yaw_basis(10)),
            part(union(limb((-0.28, 0, up(0.50)), (-0.22, 0, up(0.70)), 0.05), limb((-0.22, 0, up(0.70)), (0.22, 0, up(0.70)), 0.05), limb((0.22, 0, up(0.70)), (0.28, 0, up(0.50)), 0.05)), paint("dark", 0.3, 1.6), basis=yaw_basis(10))]


# --- weapons: business end up ---------------------------------------------------------------
FACE = np.eye(3)


def knife():
    blade = cut(moved(box((0.22, 0.05, up(1.02)), 0.01), (0, 0, up(0.30))), moved(box((0.3, 0.3, 0.6)), (0.21, 0, up(0.86))))
    blade = cut(blade, lambda p: -((p[..., 0] - 0.11) + (p[..., 2] - up(0.55)) * 0.55) / 1.15)
    return [part(blade, paint("metal", 0.3, 1.6, 2, [(lambda q, n: q[:, 0] > 0.06, "white", 0.8)]), basis=FACE),
            part(box((0.17, 0.12, up(0.60)), 0.04), paint("wood", 0.5, 0.6, 3, [(lambda q, n: (np.abs(q[:, 0]) < 0.035) & (np.abs(np.abs(q[:, 2]) - 0.17) < 0.035), "metal", 1.4)]), (0, 0, -up(0.52)), FACE)]


def hammer():
    return [part(limb((0, 0, -up(0.80)), (0, 0, up(0.55)), 0.075, 0.055), paint("wood", 0.6, 1.0, 3), basis=FACE),
            part(union(moved(box((0.36, 0.20, up(0.20)), 0.02), (-0.02, 0, up(0.60))), moved(box((0.12, 0.26, up(0.26)), 0.02), (-0.26, 0, up(0.60))), limb((0.12, 0, up(0.62)), (0.36, 0, up(0.48)), 0.06, 0.025)), paint("metal", 0.6, 0.9, 5), basis=FACE)]


def pipe():
    m = paint("metal", 0.7, 0.8, 3, [(lambda q, n: noise.value(q[:, 0] * 3 + 5, q[:, 2] + 7, 4, 32, 8) > 0.66, "rust", 0.6)])
    return [part(limb((0, 0, -up(1.30)), (0, 0, up(1.20)), 0.095), m, basis=FACE), part(cylinder(0.155, up(0.26), 0.02), paint("rust", 0.6, 0.6, 4), (0, 0, up(1.12)), FACE)]


def crowbar():
    s = union(limb((0.10, 0, -up(1.34)), (0, 0, -up(1.0)), 0.05, 0.075), limb((0, 0, -up(1.0)), (0, 0, up(1.0)), 0.075), limb((0, 0, up(1.0)), (-0.10, 0, up(1.24)), 0.075),
              limb((-0.10, 0, up(1.24)), (-0.28, 0, up(1.22)), 0.07), limb((-0.28, 0, up(1.22)), (-0.36, 0, up(1.00)), 0.065, 0.035))
    return [part(s, paint("red", 0.6, 1.0, 3, [(lambda q, n: (q[:, 2] < -up(1.12)) | (q[:, 0] < -0.24), "metal", 1.2)]), basis=FACE)]


def axe():
    head = cut(cut(moved(box((0.86, 0.14, up(0.62)), 0.01), (-0.22, 0, up(0.86))), moved(cylinder(0.42, 1.0), (0, 0, 0))), lambda p: p[..., 2] * 0 + 1.0)
    curve = lambda p: np.maximum(np.maximum(np.abs(p[..., 1]) - 0.07 * np.clip((p[..., 0] + 0.75) / 0.6, 0.15, 1.0), np.abs(p[..., 2] - up(0.86)) - (0.17 + 0.24 * np.clip(-(p[..., 0]) / 0.7, 0, 1) ** 1.6)), np.abs(p[..., 0] + 0.28) - 0.46) * 0.6
    return [part(limb((0.06, 0, -up(1.32)), (0, 0, -up(0.9)), 0.095, 0.075), paint("wood", 0.5, 1.0, 3), basis=FACE), part(limb((0, 0, -up(0.9)), (0, 0, up(1.14)), 0.075), paint("wood", 0.5, 1.0, 3), basis=FACE),
            part(curve, paint("metal", 0.5, 0.8, 5, [(lambda q, n: q[:, 0] < -0.60, "white", 1.0), (lambda q, n: np.abs(q[:, 0] + 0.22) < 0.12, "red", 0.8)]), basis=FACE)]


def plank():
    m = paint("wood", 0.4, 1.2, 3, [(lambda q, n: ((q[:, 0] + 0.03 * np.sin(q[:, 2] * 3)) % 0.13) < 0.022, "wood", 0.0), (lambda q, n: np.hypot(q[:, 0] - 0.08, (q[:, 2] - 0.5) * 0.7) < 0.055, "wood", -1.0)])
    nails = union(*[moved(cylinder(0.025, 0.16), (x, 0.0, 0.0)) for x in (0,)])
    return [part(box((0.42, 0.12, up(2.70)), 0.01), m, basis=yaw_basis(14)), part(nails, "metal", (0.0, 0.14, up(1.10)), tilt(1.57))]


def pan():
    disc = cut(cylinder(0.44, 0.16, 0.03), moved(cylinder(0.37, 0.2), (0, 0, 0.09)))
    face = tilt(-1.15)
    return [part(disc, paint("dark", 0.5, 1.0, 3), (0, 0, up(0.42)), face), part(limb((0, 0, -up(0.80)), (0, 0, up(0.04)), 0.075, 0.055), paint("wood", 0.4, 0.8, 4), basis=FACE)]


# --- tools, clothes, bags -----------------------------------------------------------------------
def tape():
    ring = cut(cylinder(0.33, 0.26, 0.02), cylinder(0.19, 1.0))
    return [part(ring, paint("metal", 0.3, 1.2, 2, [(lambda q, n: np.hypot(q[:, 0], q[:, 1]) < 0.22, "ochre", 0.6)]), basis=tilt(-0.75, 0.0, 20))]


def flashlight():
    body = paint("dark", 0.4, 1.3, 3, [(lambda q, n: ((q[:, 2] * 9) % 1.0 < 0.35) & (q[:, 2] < up(0.05)) & (q[:, 2] > -up(0.55)), "dark", 0.2)])
    return [part(limb((0, 0, -up(0.72)), (0, 0, up(0.30)), 0.115), body, basis=FACE), part(cone(0.13, 0.235, up(0.30)), paint("metal", 0.4, 1.0, 5), (0, 0, up(0.34)), FACE),
            part(cylinder(0.24, up(0.14), 0.02), paint("dark", 0.3, 1.6, 5), (0, 0, up(0.70)), FACE), part(cylinder(0.19, 0.05), paint("sash", 0.1, 2.2), (0, 0, up(0.79)), FACE),
            part(box((0.10, 0.08, up(0.14)), 0.02), "red", (0.0, 0.13, up(0.10)), FACE)]


def lighter():
    return [part(box((0.34, 0.18, up(0.46)), 0.05), paint("red", 0.3, 1.0, 3), (0, 0, -up(0.20)), yaw_basis(20)), part(box((0.32, 0.16, up(0.14)), 0.02), paint("metal", 0.3, 1.2, 4), (0, 0, up(0.10)), yaw_basis(20)),
            part(union(ellipsoid((0.07, 0.07, up(0.13))), moved(cone(0.05, 0.005, up(0.16)), (0, 0, up(0.08)))), paint("sash", 0.2, 2.0), (0.06, 0, up(0.27)), yaw_basis(20))]


def firewood():
    def log(q, n):
        r = np.full(len(q), I["wood"])
        b = (noise.value(q[:, 0] * 2 + 9, q[:, 2] * 5 + 9, 6, 64, 4) - 0.5) * 1.6 + 0.1
        end = np.abs(n[:, 0]) > 0.8
        b[end] = 1.6 + 0.5 * np.sin(np.hypot(q[end, 1], q[end, 2]) * 60)
        return r, b
    split = lambda s: cut(cylinder(0.24, 1.60, 0.02), moved(box((2, 2, 4)), (1.0 + s, 0, 0)))
    turn = np.array([[0, 0, 1.0], [0, 1, 0], [-1, 0, 0]])
    whole = lambda p: cylinder(0.21, 1.60, 0.02)(p @ turn.T)
    return [part(whole, log, (x, y, up(z)), yaw_basis(t)) for x, y, z, t in ((0.0, 0.10, -0.22, 10), (0.03, -0.14, 0.02, 4), (-0.03, 0.12, 0.22, 14))]


def fur_hat():
    dome = cut(ellipsoid((0.52, 0.44, up(0.40))), moved(box((3, 3, 1.0)), (0, 0, -0.52)))
    flaps = union(moved(ellipsoid((0.20, 0.26, up(0.24))), (-0.62, 0.05, -up(0.10))), moved(ellipsoid((0.20, 0.26, up(0.24))), (0.62, 0.05, -up(0.10))))
    return [part(dome, paint("wood", 0.5, 0.7, 3), (0, 0, 0), FACE), part(union(moved(ellipsoid((0.62, 0.40, up(0.15))), (0, 0.18, up(0.06))), flaps, k=0.06), paint("fur", 1.4, 1.1, 5), basis=FACE)]


def hard_hat():
    dome = cut(ellipsoid((0.56, 0.52, up(0.44))), moved(box((3, 3, 1.0)), (0, 0, -0.50)))
    ridge = cut(ellipsoid((0.10, 0.54, up(0.48))), moved(box((3, 3, 1.0)), (0, 0, -0.50)))
    brim = moved(ellipsoid((0.58, 0.74, 0.06)), (0, 0.10, -0.02))
    return [part(union(dome, brim), paint("sash", 0.4, 1.1, 3), (0, 0, -up(0.12)), yaw_basis(20)), part(ridge, paint("sash", 0.3, 1.5, 3), (0, 0, -up(0.12)), yaw_basis(20))]


def garment(cloth, trim, height, sleeve, belt=None):
    top = up(height / 2 - 0.16)
    body = union(limb((0, 0, top - 0.25), (0, 0, -top), 0.40, 0.56), k=0.0)
    flat = lambda p: np.maximum(body(p), np.abs(p[..., 1]) - 0.20)
    arms = union(limb((-0.34, 0, top - 0.10), (-0.74, 0, top - sleeve), 0.17, 0.15), limb((0.34, 0, top - 0.10), (0.74, 0, top - sleeve), 0.17, 0.15))
    bands = [(lambda q, n: np.abs(q[:, 0] - 0.03 - 0.22 * np.clip((q[:, 2] - top + 0.9) / 0.9, 0, 1)) < 0.035, trim, 0.5)]
    if belt:
        bands.append((lambda q, n: np.abs(q[:, 2] - 0.05) < 0.09, belt, 0.7))
    bands.append((lambda q, n: q[:, 2] < -top - 0.44, trim, 0.4))
    return [part(flat, paint(cloth, 0.6, 0.9, 3, bands), basis=FACE), part(arms, paint(cloth, 0.6, 0.6, 4, [(lambda q, n: np.abs(q[:, 0]) > 0.76, trim, 0.4)]), (0, 0.04, 0), FACE),
            part(moved(ellipsoid((0.24, 0.20, 0.10)), (0, 0.05, top + 0.12)), paint(trim, 1.0, 0.8, 5), basis=FACE)]


def bag(cloth, height, roll=False):
    h = up(height)
    parts = [part(union(box((1.16, 0.60, h), 0.16), moved(box((0.80, 0.30, h * 0.42), 0.10), (0, 0.34, -h * 0.20)), k=0.03), paint(cloth, 0.6, 0.7, 3, [(lambda q, n: np.abs(q[:, 2] - h * 0.20) < 0.035, "dark", 1.0), (lambda q, n: (q[:, 1] > 0.40) & (np.abs(q[:, 2] + h * 0.06) < 0.03), "dark", 0.8)]), basis=yaw_basis(14)),
             part(union(*[moved(box((0.09, 0.06, h * 0.56), 0.01), (x, 0.34, h * 0.12)) for x in (-0.30, 0.30)]), paint("sash", 0.4, 0.5), basis=yaw_basis(14))]
    if roll:
        parts.append(part(cylinder(0.24, 1.36, 0.05), paint("ornament", 0.4, 0.9, 6, [(lambda q, n: np.abs(np.abs(q[:, 2]) - 0.36) < 0.05, "dark", 1.0)]), (0, 0, h * 0.5 + 0.14), lying(14)))
    return parts


# --- materials, toys and food from the family's kitchen --------------------------------------
def nails():
    """An open box, because that is what it is called, and nails alone are a grey tangle."""
    rng = np.random.default_rng(8)
    card = paint("straw", 0.4, 0.6, 3, [(lambda q, n: (np.abs(q[:, 2] + up(0.02)) < up(0.13)) & (np.abs(n[:, 1]) > 0.5), "red", 0.5)])
    parts = [part(box((0.56, 0.32, up(0.48)), 0.02), card, (0, 0, up(-0.16)), yaw_basis(16))]
    for i in range(5):
        x, y = -0.19 + 0.095 * i, rng.uniform(-0.05, 0.05)
        nail = limb((0, 0, 0), (0.35 * x, 0, up(rng.uniform(0.24, 0.38))), 0.024)
        parts.append(part(nail, paint("metal", 0.3, 2.4, i), (x, y, up(0.08))))
    return parts


def felt_roll():
    roll = cylinder(0.42, 1.35, 0.06)
    m = paint("felt", 0.6, 0.5, 4, [
        (lambda q, n: (np.abs(n[:, 2]) > 0.6) & ((np.hypot(q[:, 0], q[:, 1]) * 9 % 1) < 0.35), "felt", -1.4),
        (lambda q, n: (np.abs(np.abs(q[:, 2]) - 0.36) < 0.05) & (np.abs(n[:, 2]) < 0.5), "red", 0.6)])
    return [part(roll, m, (0, 0, 0), lying(24))]


def sheet_metal():
    parts = []
    for i in range(3):
        def m(q, n, i=i):
            r, b = np.full(len(q), I["metal"]), np.sin(q[:, 0] * 2 * np.pi * 3.4) * 0.9 + 0.7
            rust = noise.value(q[:, 0] + 7, q[:, 1] + 7 + i, 4, 64, 5 + i) > 0.68
            r[rust] = I["rust"]
            return r, b
        parts.append(part(box((1.45, 0.95, 0.05)), m, (0, 0, -0.16 + i * 0.13), yaw_basis(22 + i * 9)))
    return parts


def wire():
    ring = cut(cylinder(0.33, 0.20, 0.06), cylinder(0.21, 0.5))
    m = paint("metal", 0.3, 0.7, 3, [(lambda q, n: ((np.hypot(q[:, 0], q[:, 1]) * 26) % 1 < 0.4), "metal", -0.9)])
    return [part(ring, m, (0, 0, 0), tilt(-0.5, 0.0, 10)), part(limb((0.28, 0, 0.05), (0.42, 0.05, 0.22), 0.022), paint("metal", 0.2, 1.2))]


def battery():
    parts = []
    for x, y in ((-0.13, 0.05), (0.13, -0.05)):
        m = paint("dark", 0.3, 0.8, 2, [(lambda q, n: q[:, 2] > up(0.10), "sash", 0.8)])
        parts += [part(cylinder(0.115, up(0.52), 0.02), m, (x, y, 0)), part(cylinder(0.045, 0.06), paint("metal", 0.2, 1.4), (x, y, up(0.29)))]
    return parts


def solar_panel():
    def cells(q, n):
        r, b = np.full(len(q), I["blue"]), noise.value(q[:, 0] + 3, q[:, 2] + 3, 5, 64, 4) * 0.8 - 0.5
        lines = (np.abs(q[:, 0] * 4.4 % 1 - 0.5) > 0.42) | (np.abs(q[:, 2] / up(1) * 4.4 % 1 - 0.5) > 0.42)
        b[lines] += 1.5
        rim = (np.abs(q[:, 0]) > 0.66) | (np.abs(q[:, 2]) > up(0.66))
        r[rim], b[rim] = I["metal"], 1.5
        return r, b
    board = box((1.44, 0.08, up(1.44)), 0.01)
    return [part(board, cells, basis=tilt(-0.30, 0.0, 24))]


def car_battery():
    case = box((1.30, 0.50, up(0.58)), 0.03)
    m = paint("dark", 0.4, 0.7, 3, [(lambda q, n: (np.abs(q[:, 2] + up(0.03)) < up(0.11)) & (np.abs(n[:, 2]) < 0.5), "sash", 0.5), (lambda q, n: q[:, 2] > up(0.20), "jeans", 0.5)])
    parts = [part(case, m, (0, 0, up(-0.10)), yaw_basis(24))]
    for x, colour in ((-0.44, "red"), (0.44, "blue")):
        parts.append(part(moved(cylinder(0.09, up(0.16)), (x, 0.0, up(0.33))), paint(colour, 0.2, 1.2), (0, 0, up(-0.10)), yaw_basis(24)))
    parts.append(part(moved(box((0.56, 0.06, 0.05)), (0, 0, up(0.33))), paint("metal", 0.2, 1.0), (0, 0, up(-0.10)), yaw_basis(24)))
    return parts


def light_bulb():
    glass = union(ellipsoid((0.25, 0.25, up(0.25))), moved(cylinder(0.12, up(0.24)), (0, 0, up(-0.24))), k=0.08)
    m = paint("white", 0.5, 0.9, 2, [(lambda q, n: (np.abs(q[:, 0]) < 0.07) & (np.abs(q[:, 2]) < up(0.10)), "sash", 0.8)])
    foot = paint("metal", 0.2, 1.0, 1, [(lambda q, n: (q[:, 2] * 9) % 1 < 0.4, "metal", -0.6)])
    return [part(glass, m, (0, 0, up(0.10)), tilt(0, 0.35, 10)), part(moved(cylinder(0.12, up(0.18)), (0, 0, up(-0.42))), foot, (0, 0, up(0.10)), tilt(0, 0.35, 10))]


def copper_pipe():
    m = paint("orange", 0.5, 0.9, 5, [(lambda q, n: noise.value(q[:, 0] + 5, q[:, 2] + 5, 6, 64, 9) > 0.74, "pine", 0.9)])
    tube = union(limb((-0.16, 0, up(-0.72)), (-0.16, 0, up(0.50)), 0.085), limb((-0.16, 0, up(0.50)), (0.0, 0, up(0.66)), 0.085), limb((0.0, 0, up(0.66)), (0.16, 0, up(0.50)), 0.085), limb((0.16, 0, up(0.50)), (0.16, 0, up(-0.30)), 0.085))
    nuts = union(moved(cylinder(0.13, 0.12), (-0.16, 0, up(-0.66))), moved(cylinder(0.13, 0.12), (0.16, 0, up(-0.28))))
    return [part(tube, m, basis=tilt(0, 0.16, 14)), part(nuts, paint("sash", 0.3, 0.9), basis=tilt(0, 0.16, 14))]


def camel_bell():
    """A tall brass bell with a clapper, as the lead camel of a caravan wears it."""
    def shape(p):
        z = np.clip(p[..., 2] / up(0.56) + 0.5, 0, 1)
        return np.maximum(np.hypot(p[..., 0], p[..., 1]) - (0.29 - 0.12 * z), np.abs(p[..., 2]) - up(0.28)) * 0.9
    m = paint("sash", 0.5, 0.5, 4, [(lambda q, n: np.abs(np.abs(q[:, 2]) - up(0.17)) < up(0.025), "sash", -1.2), (lambda q, n: q[:, 2] < up(-0.24), "sash", 1.6)])
    strap = cut(moved(cylinder(0.15, 0.07), (0, 0, 0)), cylinder(0.09, 0.5))
    return [part(shape, m, (0, 0, up(-0.06))), part(moved(ellipsoid((0.07, 0.07, 0.07)), (0, 0, up(-0.40))), paint("metal", 0.2, 1.0)), part(strap, paint("red", 0.3, 0.9), (0, 0, up(0.30)), lying(70))]


def lock():
    """A padlock with two hinges."""
    body = box((0.38, 0.16, up(0.32)), 0.04)
    m = paint("sash", 0.4, 0.6, 3, [(lambda q, n: (np.hypot(q[:, 0], q[:, 2] + 0.02) < 0.055) & (n[:, 1] > 0.3), "dark", -1.0)])
    bow = union(limb((-0.12, 0, up(0.10)), (-0.12, 0, up(0.32)), 0.035), limb((-0.12, 0, up(0.32)), (0.12, 0, up(0.32)), 0.035), limb((0.12, 0, up(0.32)), (0.12, 0, up(0.10)), 0.035))
    hinge = union(box((0.30, 0.04, up(0.22)), 0.01), moved(cylinder(0.04, up(0.26)), (0.15, 0, 0)))
    return [part(body, m, (-0.12, 0.10, up(-0.14)), yaw_basis(16)), part(bow, paint("metal", 0.3, 1.2), (-0.12, 0.10, up(-0.04)), yaw_basis(16)), part(hinge, paint("metal", 0.5, 0.4, 7), (0.22, 0.14, up(-0.02)), yaw_basis(20))]


def bricks():
    parts = []
    for i, (x, y, z, yaw) in enumerate([(-0.17, 0.05, -0.20, 18), (0.20, -0.04, -0.20, 24), (0.0, 0.0, 0.06, 64)]):
        m = paint("brick", 0.7, 0.5, 3 + i, [(lambda q, n: noise.value(q[:, 0] + 4, q[:, 1] + 4, 7, 64, 5) > 0.76, "plaster", 0.3)])
        parts.append(part(box((0.33, 0.60, up(0.20)), 0.02), m, (x, y, up(z)), yaw_basis(yaw)))
    return parts


def flour():
    sack = union(box((0.62, 0.40, up(1.05)), 0.12), moved(ellipsoid((0.36, 0.26, up(0.30))), (0, 0, up(-0.30))), k=0.1)
    m = paint("felt", 0.5, 0.8, 5, [
        (lambda q, n: (np.hypot(q[:, 0], q[:, 2] / 1.15) < 0.19) & (n[:, 1] > 0.3), "red", 0.6),
        (lambda q, n: (np.hypot(q[:, 0], q[:, 2] / 1.15) < 0.10) & (n[:, 1] > 0.3), "sash", 1.0)])
    return [part(sack, m, basis=yaw_basis(14)), part(box((0.46, 0.14, up(0.14)), 0.04), paint("felt", 0.4, 1.2), (0, 0, up(0.62)), yaw_basis(14))]


def hare(roasted=False):
    if roasted:
        leg = union(ellipsoid((0.21, 0.17, 0.17)), moved(ellipsoid((0.13, 0.11, 0.11)), (0.17, 0, 0.04)), k=0.08)
        bone = union(limb((0.24, 0, 0.05), (0.42, 0, 0.14), 0.04), moved(ellipsoid((0.06, 0.05, 0.05)), (0.42, 0, 0.17)))
        return [part(leg, paint("rust", 0.9, 0.3, 4), (-0.08, 0, 0), yaw_basis(24)), part(bone, paint("white", 0.3, 0.6), (-0.08, 0, 0), yaw_basis(24))]
    body = union(ellipsoid((0.42, 0.20, 0.19)), moved(ellipsoid((0.17, 0.14, 0.14)), (0.50, 0, 0.05)), k=0.08)
    ears = union(limb((0.55, 0.05, 0.14), (0.28, 0.10, 0.27), 0.045), limb((0.55, -0.05, 0.14), (0.30, -0.12, 0.27), 0.045))
    legs = union(limb((-0.30, 0.1, -0.05), (-0.66, 0.14, -0.10), 0.05), limb((0.28, 0.1, -0.08), (0.48, 0.24, -0.14), 0.04))
    m = paint("felt", 0.7, 0.4, 6)
    return [part(union(body, legs, k=0.05), m, basis=yaw_basis(24)), part(ears, paint("greywood", 0.4, 0.7), basis=yaw_basis(24)), part(ellipsoid((0.09, 0.09, 0.09)), paint("white", 0.2, 1.0), (-0.40, 0.17, 0.08))]


def soup():
    bowl = cut(cut(ellipsoid((0.37, 0.37, 0.36)), moved(box((1, 1, 1)), (0, 0, 0.54))), moved(ellipsoid((0.32, 0.32, 0.30)), (0, 0, 0.04)))
    m = paint("ornament", 0.4, 0.7, 2, [(lambda q, n: q[:, 2] > -0.06, "white", 0.9)])
    broth = paint("orange", 0.6, 0.3, 7, [(lambda q, n: np.hypot((q[:, 0] * 5 % 1) - 0.5, (q[:, 1] * 5 % 1) - 0.5) < 0.28, "sash", 1.0)])
    steam = union(limb((-0.08, 0, 0.16), (-0.02, 0, 0.30), 0.025), limb((-0.02, 0, 0.30), (-0.08, 0, 0.42), 0.022), limb((0.12, 0, 0.14), (0.17, 0, 0.26), 0.022), limb((0.17, 0, 0.26), (0.12, 0, 0.36), 0.02))
    return [part(bowl, m, (0, 0, -0.08)), part(cylinder(0.31, 0.04), broth, (0, 0, -0.10)), part(steam, paint("white", 0.1, 0.9), (0, 0, -0.05))]


def shagai():
    """Four ankle bones of a sheep, each lying on another side: horse, camel, sheep, goat."""
    def bone(seed):
        return union(box((0.19, 0.12, 0.12), 0.04), moved(ellipsoid((0.07, 0.07, 0.08)), (-0.08, 0, 0.03)), moved(ellipsoid((0.06, 0.07, 0.07)), (0.09, 0, -0.02)), k=0.03)
    return [part(bone(i), paint(ramp, 0.4, 1.0, i), at, tilt(p, r, y)) for i, (at, p, r, y, ramp) in enumerate((
        ((-0.22, 0.05, 0.12), 0.2, 0.3, 20, "white"), ((0.18, 0.12, 0.13), 1.4, 0.1, 70, "felt"), ((-0.08, -0.05, -0.20), 0.1, 1.2, -30, "red"), ((0.24, -0.08, -0.16), 0.6, 0.4, 40, "white")))]


def crayons():
    parts = []
    for i, ramp in enumerate(("red", "sash", "green", "ornament", "orange")):
        stick = union(cylinder(0.05, up(0.44), 0.01), moved(cone(0.05, 0.005, 0.10), (0, 0, up(0.26))))
        parts.append(part(stick, paint(ramp, 0.2, 0.9), (-0.22 + i * 0.11, 0.05, up(0.05) + (i % 2) * 0.05)))
    return parts + [part(box((0.62, 0.20, up(0.36)), 0.02), paint("pack", 0.3, 0.8, 3, [(lambda q, n: np.abs(q[:, 2]) < 0.06, "white", 0.8)]), (0, -0.02, up(-0.16)), yaw_basis(8))]


def rag_doll():
    dress = union(cone(0.25, 0.07, up(0.62)), moved(ellipsoid((0.11, 0.10, 0.13)), (0, 0, up(0.16))), k=0.05)
    arms = union(limb((-0.07, 0, up(0.18)), (-0.24, 0.05, up(-0.02)), 0.045), limb((0.07, 0, up(0.18)), (0.24, 0.05, up(-0.02)), 0.045))
    m = paint("deel", 0.4, 0.8, 3, [(lambda q, n: np.abs(q[:, 2] - up(0.02)) < 0.035, "sash", 0.9), (lambda q, n: ((q[:, 0] * 9 + q[:, 2] * 5) % 1) < 0.12, "white", 0.7)])
    face = paint("skin", 0.2, 1.2, 1, [(lambda q, n: (np.abs(np.abs(q[:, 0]) - 0.055) < 0.022) & (np.abs(q[:, 2] - 0.02) < 0.03) & (n[:, 1] > 0.2), "dark", -1.0), (lambda q, n: q[:, 2] - q[:, 1] * 0.8 > 0.06, "wood", 0.0)])
    legs = union(limb((-0.07, 0, up(-0.28)), (-0.08, 0.03, up(-0.60)), 0.05), limb((0.07, 0, up(-0.28)), (0.08, 0.03, up(-0.60)), 0.05))
    return [part(dress, m), part(arms, paint("skin", 0.2, 0.9)), part(legs, paint("white", 0.3, 0.5)), part(ellipsoid((0.17, 0.15, 0.17)), face, (0, 0, up(0.46)), yaw_basis(8))]


def toy_horse():
    body = union(limb((-0.18, 0, 0.06), (0.14, 0, 0.06), 0.11), limb((0.14, 0, 0.08), (0.24, 0, 0.32), 0.075), limb((0.24, 0, 0.33), (0.38, 0, 0.27), 0.055), *[limb((x, y, 0.0), (x * 1.15, y, -0.34), 0.042) for x in (-0.20, 0.16) for y in (-0.07, 0.07)], k=0.03)
    mane = union(limb((0.06, 0, 0.22), (0.20, 0, 0.42), 0.035), limb((-0.28, 0, 0.10), (-0.36, 0, -0.12), 0.035))
    return [part(body, paint("pack", 0.7, 0.8, 5), basis=yaw_basis(18)), part(mane, paint("dark", 0.3, 0.8), basis=yaw_basis(18)), part(box((0.17, 0.24, 0.05), 0.02), paint("red", 0.3, 0.8), (-0.02, 0, 0.17), yaw_basis(18))]


def story_book():
    cover = box((0.62, 0.13, up(0.72)), 0.015)
    m = paint("ornament", 0.4, 0.4, 4, [
        (lambda q, n: (np.maximum(np.abs(q[:, 0]) / 0.25, np.abs(q[:, 2]) / up(0.30)) > 0.86) & (np.maximum(np.abs(q[:, 0]) / 0.25, np.abs(q[:, 2]) / up(0.30)) < 1.0), "sash", 0.8),
        (lambda q, n: (np.hypot(q[:, 0], q[:, 2] - 0.10) < 0.11), "sash", 1.2),
        (lambda q, n: (np.abs(q[:, 0]) < 0.16) & (np.abs(q[:, 2] + 0.15) < 0.035), "white", 0.9)])
    return [part(cover, m, basis=yaw_basis(20)), part(box((0.57, 0.09, up(0.67))), paint("white", 0.3, 0.8), (0.03, -0.01, 0.02), yaw_basis(20))]


def flat_key():
    """A flat key on a wire ring, with a tag cut from a tin lid."""
    ring = union(*[limb((0.17 * np.cos(a), 0, 0.20 + up(0.17) * np.sin(a)), (0.17 * np.cos(a + np.pi / 5), 0, 0.20 + up(0.17) * np.sin(a + np.pi / 5)), 0.028) for a in np.arange(10) * np.pi / 5])
    blade = union(limb((0.10, 0, 0.06), (-0.20, 0, up(-0.34)), 0.042), limb((-0.20, 0, up(-0.34)), (-0.29, 0, up(-0.26)), 0.034), limb((-0.12, 0, up(-0.24)), (-0.20, 0, up(-0.17)), 0.030), moved(ellipsoid((0.10, 0.03, up(0.10))), (0.08, 0, 0.04)))
    tag = box((0.26, 0.035, up(0.24)), 0.02)
    m = paint("red", 0.5, 1.0, 3, [(lambda q, n: np.abs(np.abs(q[:, 0]) - 0.045) < 0.022, "white", 1.2)])
    return [part(ring, paint("metal", 0.3, 0.9)), part(blade, paint("sash", 0.4, 0.8, 4)), part(tag, m, (0.24, -0.02, up(-0.12)), yaw_basis(14))]


# --- made by himself ----------------------------------------------------------------------------
def nailed_club():
    nails = union(*[limb((s * 0.16, 0.05, up(z)), (s * 0.38, 0.09, up(z + t)), 0.034, 0.014) for z, s, t in ((1.16, 1, 0.08), (1.02, -1, 0.05), (0.86, 1, 0.02), (0.70, -1, 0.06), (0.54, 1, 0.05))],
                  *[limb((x, 0.05, up(z)), (x * 1.5, 0.30, up(z + 0.03)), 0.034, 0.014) for x, z in ((0.05, 1.08), (-0.06, 0.78))])
    grip = lambda p: np.maximum(box((0.36, 0.17, up(0.62)), 0.03)(p - np.array([0, 0, -up(1.02)])), -1.0)
    return [part(box((0.32, 0.12, up(2.70)), 0.02), paint("wood", 0.5, 0.9, 5, [(lambda q, n: ((q[:, 0] + 0.03 * np.sin(q[:, 2] * 3)) % 0.13) < 0.022, "wood", -0.2)]), basis=FACE),
            part(grip, paint("felt", 0.4, 0.1, 6, [(lambda q, n: ((q[:, 2] * 6 + q[:, 0] * 2) % 1) < 0.22, "felt", -1.4)]), basis=FACE), part(nails, paint("metal", 0.2, 1.8), basis=FACE)]


def spear():
    shaft = limb((0.05, 0, -up(1.36)), (0, 0, up(0.72)), 0.070, 0.062)
    blade = lambda p: np.maximum(np.abs(p[..., 1]) - 0.030, np.abs(p[..., 0]) - 0.130 * np.clip((up(1.40) - p[..., 2]) / up(0.45), 0, 1) * np.clip((p[..., 2] - up(0.60)) / up(0.10), 0.3, 1)) * 0.8
    tied = paint("felt", 0.3, 0.6, 3, [(lambda q, n: ((q[:, 2] * 8) % 1) < 0.3, "felt", -1.2)])
    return [part(shaft, paint("wood", 0.5, 1.0, 3), basis=FACE), part(cut(blade, moved(box((2, 2, 2)), (0, 0, up(0.72) - 1.0))), paint("metal", 0.3, 1.5, 2, [(lambda q, n: q[:, 0] > 0.04, "white", 0.8)]), basis=FACE),
            part(limb((0, 0, up(0.52)), (0, 0, up(0.82)), 0.095, 0.085), tied, basis=FACE)]


def hatchet():
    """A piece of a roof on a stick: it looks it."""
    head = lambda p: np.maximum(np.maximum(np.abs(p[..., 1]) - 0.045, np.abs(p[..., 2] - up(0.52)) - (0.16 + 0.24 * np.clip(-p[..., 0] / 0.5, 0, 1))), np.abs(p[..., 0] + 0.14) - 0.30) * 0.7
    tied = paint("metal", 0.3, 0.4, 3, [(lambda q, n: ((q[:, 2] * 11) % 1) < 0.4, "dark", 0.6)])
    return [part(limb((0.05, 0, -up(0.86)), (0, 0, up(0.82)), 0.078, 0.066), paint("wood", 0.6, 0.6, 4), basis=FACE),
            part(head, paint("metal", 0.6, 0.6, 7, [(lambda q, n: q[:, 0] < -0.36, "white", 0.9), (lambda q, n: noise.value(q[:, 0] * 3 + 5, q[:, 2] * 2 + 7, 4, 32, 9) > 0.60, "rust", 0.6)]), basis=FACE),
            part(limb((0, 0, up(0.30)), (0, 0, up(0.72)), 0.105), tied, basis=FACE)]


def pelt():
    skin = lambda p: np.maximum(np.minimum.reduce([ellipsoid((0.30, 0.34, up(0.40)))(p), *[limb((x * 0.6, 0, z * 0.6), (x, 0, z), 0.10, 0.05)(p) for x in (-0.36, 0.36) for z in (-up(0.36), up(0.34))], limb((0, 0, up(0.3)), (0, 0, up(0.46)), 0.09)(p)]), np.abs(p[..., 1]) - 0.055)
    hair = paint("fur", 1.3, 0.9, 5, [(lambda q, n: np.abs(np.hypot(q[:, 0] * 1.2, q[:, 2]) - 0.02) < 0.10, "wood", 0.9)])
    return [part(skin, hair, basis=yaw_basis(10))]


def mittens():
    def one(x, side, turn):
        flat = lambda p: np.maximum(union(ellipsoid((0.165, 0.5, up(0.25))), moved(limb((0, 0, up(-0.10)), (0.19 * side, 0, up(0.10)), 0.075, 0.060), (0.02 * side, 0, 0)), k=0.02)(p), np.abs(p[..., 1]) - 0.09)
        return [part(flat, paint("pack", 0.5, 1.0, 3, [(lambda q, n: np.abs(np.abs(q[:, 0]) - 0.05) < 0.014, "pack", -0.6)]), (x, 0, up(0.10)), tilt(0, turn)),
                part(box((0.31, 0.24, up(0.17)), 0.05), paint("fur", 1.3, 1.1, 5), (x - turn * 0.25, 0, up(-0.22)), tilt(0, turn))]
    return one(-0.22, -1, 0.10) + one(0.22, 1, -0.10)


def felt_boots():
    """Tall boots of grey felt with a red border and a thick sole."""
    def one(x, y):
        shaft = union(limb((0, 0, up(0.24)), (0, 0, up(-0.14)), 0.150, 0.140), limb((0, 0, up(-0.20)), (0.20, 0, up(-0.24)), 0.135, 0.115), k=0.05)
        m = paint("felt", 0.8, -0.9, 4, [(lambda q, n: q[:, 2] > up(0.19), "red", 0.6), (lambda q, n: q[:, 2] < up(-0.29), "dark", 0.7), (lambda q, n: (np.abs(q[:, 2] - up(0.02)) < 0.028), "red", 0.2)])
        return part(shaft, m, (x, y, up(0.04)), yaw_basis(16))
    return [one(-0.28, -0.14), one(0.10, 0.12)]


def plated_jacket():
    parts = garment("pack", "dark", 1.62, 0.80)
    top = up(1.62 / 2 - 0.16)
    plate = lambda x, z, w, h: moved(box((w, 0.10, up(h)), 0.02), (x, 0.21, up(z)))
    metal = paint("metal", 0.7, 0.9, 6, [(lambda q, n: noise.value(q[:, 0] * 2 + 5, q[:, 2] * 2 + 7, 4, 32, 12) > 0.66, "rust", 0.6), (lambda q, n: ((np.abs(q[:, 0]) * 10) % 1 < 0.16) & ((np.abs(q[:, 2]) * 6) % 1 < 0.2), "dark", 0.8)])
    return parts + [part(union(plate(-0.20, 0.18, 0.34, 0.44), plate(0.22, 0.18, 0.34, 0.44)), metal, basis=FACE), part(union(plate(-0.20, -0.26, 0.36, 0.36), plate(0.22, -0.26, 0.36, 0.36)), metal, basis=FACE),
                    part(union(*[moved(ellipsoid((0.17, 0.20, up(0.11))), (s * 0.44, 0.06, top - 0.10)) for s in (-1, 1)]), metal, basis=FACE)]


def onions():
    skin = paint("ochre", 0.3, 0.8, 4, [(lambda q, n: (np.abs((np.arctan2(q[:, 1], q[:, 0]) * 3.2) % 1 - 0.5) > 0.38), "rust", 0.7), (lambda q, n: q[:, 2] > 0.17, "straw", 0.8)])
    bulb = union(ellipsoid((0.20, 0.20, 0.18)), limb((0, 0, 0.12), (0.02, 0, 0.32), 0.06, 0.02), k=0.05)
    green = union(*[limb((0, 0, 0.16), (x, 0.02, up(0.42)), 0.032, 0.014) for x in (-0.10, 0.03, 0.14)])
    return [part(bulb, skin, (-0.18, 0.02, -0.12)), part(bulb, skin, (0.17, 0.10, -0.17), tilt(0.2, 0.3)), part(green, paint("green", 0.4, 1.2, 2), (-0.18, 0.0, -0.10))]


def stew():
    """A deep bowl with pieces of meat, and it steams."""
    bowl = cut(cut(ellipsoid((0.42, 0.42, 0.40)), moved(box((2, 2, 1)), (0, 0, 0.56))), moved(ellipsoid((0.36, 0.36, 0.34)), (0, 0, 0.04)))
    meat = [part(ellipsoid((0.09, 0.08, 0.06)), paint(r, 0.4, 0.9, i), (x, y, 0.0)) for i, (x, y, r) in enumerate(((-0.15, 0.06, "rust"), (0.10, 0.12, "rust"), (0.02, -0.12, "sash"), (0.18, -0.06, "green"), (-0.08, 0.20, "straw")))]
    steam = union(*[limb((x, 0, 0.18), (x + 0.05, 0, 0.42), 0.024, 0.010) for x in (-0.12, 0.08)])
    return [part(bowl, paint("orange", 0.3, 0.5, 3, [(lambda q, n: np.abs(q[:, 2] + 0.02) < 0.035, "white", 0.8)]), (0, 0, -0.06)), part(cylinder(0.35, 0.04), paint("ochre", 0.4, 0.3, 4), (0, 0, -0.06)), *meat, part(steam, paint("white", 0.2, 0.6))]


def berry_tea():
    """A glass of something dark red, with berries in it and steam over it."""
    cup = cut(cut(ellipsoid((0.30, 0.30, 0.40)), moved(box((2, 2, 1)), (0, 0, 0.62))), moved(ellipsoid((0.25, 0.25, 0.35)), (0, 0, 0.04)))
    handle = lambda p: np.hypot(np.hypot(p[..., 0] - 0.30, p[..., 2] + 0.06) - 0.10, p[..., 1]) - 0.030
    berries = union(*[moved(ellipsoid((0.055, 0.055, 0.045)), (x, y, 0.03)) for x, y in ((-0.10, 0.06), (0.06, 0.11), (0.02, -0.07))])
    steam = union(*[limb((x, 0, 0.16), (x + 0.05, 0, 0.44), 0.024, 0.010) for x in (-0.12, 0.06)])
    return [part(cup, paint("white", 0.2, 0.9, 3, [(lambda q, n: np.abs(q[:, 2] + 0.10) < 0.035, "blood", 0.9)]), (0, 0, -0.04)), part(handle, paint("white", 0.2, 0.6), (0, 0, -0.04)), part(cylinder(0.24, 0.04), paint("blood", 0.3, 1.2, 4), (0, 0, -0.04)),
            part(berries, paint("red", 0.3, 1.8), (0, 0, -0.04)), part(steam, paint("white", 0.2, 0.6))]


def bantan():
    """Flour soup with crumbs of dough and dried meat in a dark bowl, and a spoon."""
    bowl = cut(cut(ellipsoid((0.42, 0.42, 0.40)), moved(box((2, 2, 1)), (0, 0, 0.56))), moved(ellipsoid((0.36, 0.36, 0.34)), (0, 0, 0.04)))
    crumbs = [part(ellipsoid((0.055, 0.050, 0.035)), paint(r, 0.4, b, i), (x, y, 0.0)) for i, (x, y, r, b) in enumerate(((-0.16, 0.05, "straw", 1.6), (0.10, 0.14, "straw", 1.6), (0.02, -0.12, "blood", 1.3), (-0.06, 0.20, "blood", 1.3), (-0.03, 0.04, "green", 1.5), (0.17, -0.02, "straw", 1.6)))]
    spoon = limb((0.10, 0.05, 0.02), (0.40, -0.05, 0.36), 0.030)
    steam = union(*[limb((x, 0, 0.18), (x + 0.05, 0, 0.42), 0.024, 0.010) for x in (-0.16, -0.02)])
    return [part(bowl, paint("blue", 0.3, 0.6, 3, [(lambda q, n: np.abs(q[:, 2] + 0.02) < 0.035, "sash", 0.9)]), (0, 0, -0.06)), part(cylinder(0.35, 0.04), paint("felt", 0.4, 0.9, 4), (0, 0, -0.06)), *crumbs, part(spoon, paint("pack", 0.3, 1.0)), part(steam, paint("white", 0.2, 0.6))]


def manual(cover, sign):
    """A worn paperback; `sign` tells which one it is."""
    m = paint(cover, 0.6, 0.6, 4, [(lambda q, n: sign(q[:, 0], q[:, 2] - 0.06) & (n[:, 1] > 0.3), "white", 1.0), (lambda q, n: (np.abs(q[:, 0]) < 0.19) & (np.abs(np.abs(q[:, 2] + 0.02) - up(0.27)) < 0.025) & (n[:, 1] > 0.3), "white", 0.6)])
    return [part(box((0.52, 0.12, up(0.70)), 0.01), m, basis=yaw_basis(16)), part(box((0.48, 0.09, up(0.66))), paint("straw", 0.3, 0.9), (0.03, -0.01, 0.02), yaw_basis(16))]


SIGNS = {
    "saw": lambda x, z: (np.abs(z - 0.02) < 0.06) & (np.abs(x) < 0.17) & ~((z < 0.0) & ((x * 14) % 1 < 0.45)),
    "cross": lambda x, z: ((np.abs(x) < 0.045) & (np.abs(z) < 0.14)) | ((np.abs(z) < 0.045) & (np.abs(x) < 0.14)),
    "hare": lambda x, z: (np.hypot(x, (z + 0.06) * 0.9) < 0.09) | ((np.abs(np.abs(x) - 0.045) < 0.025) & (z > 0.0) & (z < 0.18)),
    "fist": lambda x, z: (np.abs(x) < 0.12) & (np.abs(z - 0.02) < 0.09) & ~((np.abs((x * 17) % 1 - 0.5) > 0.4) & (z > 0.0)) | ((np.abs(x) < 0.07) & (z < -0.05) & (z > -0.16)),
    "flame": lambda x, z: (np.hypot(x * 1.15, z + 0.05) < 0.10) | ((np.abs(x + 0.02) < 0.075 - (z - 0.02) * 0.42) & (z > 0.0) & (z < 0.19)) & ~(np.hypot(x - 0.01, z + 0.07) < 0.035),
    "anvil": lambda x, z: (np.abs(z - 0.05) < 0.045) & (x > -0.18) & (x < 0.15) | (np.abs(x) < 0.05) & (np.abs(z + 0.03) < 0.06) | (np.abs(x) < 0.11) & (np.abs(z + 0.11) < 0.03),
    "bolt": lambda x, z: (np.abs(x - 0.03 - z * 0.55) < 0.045) & (z > -0.01) & (z < 0.18) | (np.abs(x + 0.01 - z * 0.55) < 0.040) & (z < 0.03) & (z > -0.17) | (np.abs(z - 0.01) < 0.03) & (np.abs(x) < 0.09),
    "knot": lambda x, z: (np.abs(np.abs(x) + np.abs(z) - 0.13) < 0.026) | (np.abs(np.abs(x) - np.abs(z)) < 0.022) & (np.abs(x) + np.abs(z) < 0.13),
    "house": lambda x, z: (np.abs(x) < 0.12) & (z < 0.03) & (z > -0.13) & ~((np.abs(x) < 0.035) & (z < -0.03)) | (z >= 0.03) & (z < 0.16 - np.abs(x) * 0.85),
    "pot": lambda x, z: (np.abs(x) < 0.13) & (z < 0.03) & (z > -0.13) | (np.abs(x) < 0.16) & (np.abs(z - 0.055) < 0.016) | (np.abs(x) < 0.03) & (np.abs(z - 0.10) < 0.025) | (np.abs(np.abs(x) - 0.16) < 0.025) & (np.abs(z + 0.02) < 0.02),
    "peak": lambda x, z: (z < 0.13 - np.abs(x + 0.04) * 1.5) & (z > -0.13) | (z < 0.05 - np.abs(x - 0.12) * 1.3) & (z > -0.13),
}


# id: (columns, rows, model)
CATALOGUE = {
    "nailed_club": (1, 3, nailed_club), "spear": (1, 3, spear), "hatchet": (1, 2, hatchet), "hare_pelt": (1, 1, pelt), "mittens": (1, 1, mittens), "felt_boots": (1, 1, felt_boots),
    "plated_jacket": (2, 2, plated_jacket), "onion": (1, 1, onions), "hare_stew": (1, 1, stew), "berry_tea": (1, 1, berry_tea), "bantan": (1, 1, bantan),
    "book_builder": (1, 1, lambda: manual("brick", SIGNS["house"])), "book_kitchen": (1, 1, lambda: manual("straw", SIGNS["pot"])),
    "book_carpentry": (1, 1, lambda: manual("wood", SIGNS["saw"])), "book_first_aid": (1, 1, lambda: manual("green", SIGNS["cross"])), "book_hunter": (1, 1, lambda: manual("ochre", SIGNS["hare"])),
    "book_stoves": (1, 1, lambda: manual("orange", SIGNS["flame"])), "book_smith": (1, 1, lambda: manual("metal", SIGNS["anvil"])), "book_electric": (1, 1, lambda: manual("blue", SIGNS["bolt"])),
    "book_patterns": (1, 1, lambda: manual("deel", SIGNS["knot"])), "book_wrestler": (1, 1, lambda: manual("red", SIGNS["fist"])), "book_mountains": (1, 1, lambda: manual("ornament", SIGNS["peak"])),
    "canned_beef": (1, 1, lambda: can("red", "sash")), "canned_peas": (1, 1, lambda: can("green", "white")), "instant_noodles": (1, 1, noodles),
    "aaruul": (1, 1, lambda: lumps("felt", 3, 4, (0.20, 0.17, 0.13), 1.1)), "borts": (1, 1, strips), "boortsog": (1, 1, lambda: lumps("sash", 5, 4, (0.23, 0.15, 0.14), 0.9, 0.9)),
    "chocolate": (1, 1, chocolate), "jam_jar": (1, 1, jam),
    "water_bottle": (1, 2, bottle), "juice_carton": (1, 1, carton), "milk_tea": (1, 2, thermos), "soda_can": (1, 1, soda),
    "empty_bottle": (1, 2, empty_bottle), "snow_bottle": (1, 2, snow_bottle), "frozen_buuz": (1, 1, buuz), "buuz": (1, 1, lambda: buuz(True)), "coal": (1, 1, coal),
    "bandage": (1, 1, bandage), "rag": (1, 1, rag), "painkillers": (1, 1, pills), "antiseptic": (1, 1, antiseptic), "first_aid_kit": (2, 2, first_aid),
    "kitchen_knife": (1, 2, knife), "hammer": (1, 2, hammer), "frying_pan": (1, 2, pan), "steel_pipe": (1, 3, pipe), "crowbar": (1, 3, crowbar),
    "wooden_plank": (1, 3, plank), "axe": (2, 3, axe),
    "duct_tape": (1, 1, tape), "flashlight": (1, 2, flashlight), "lighter": (1, 1, lighter), "firewood": (2, 1, firewood),
    "fur_hat": (2, 1, fur_hat), "hard_hat": (2, 1, hard_hat), "winter_deel": (2, 3, lambda: garment("blue", "sash", 2.62, 0.95, "orange")),
    "leather_jacket": (2, 2, lambda: garment("pack", "dark", 1.62, 0.80)),
    "rucksack": (2, 2, lambda: bag("pack", 1.35)), "hiking_pack": (2, 3, lambda: bag("green", 1.95, True)),
    "nails": (1, 1, nails), "felt": (2, 1, felt_roll), "sheet_metal": (2, 2, sheet_metal), "wire": (1, 1, wire), "battery": (1, 1, battery),
    "flour": (1, 2, flour), "raw_hare": (2, 1, hare), "roast_hare": (1, 1, lambda: hare(True)), "hot_soup": (1, 1, soup),
    "shagai": (1, 1, shagai), "crayons": (1, 1, crayons), "rag_doll": (1, 2, rag_doll), "toy_horse": (1, 1, toy_horse), "story_book": (1, 1, story_book),
    "flat_key": (1, 1, flat_key),
    "solar_panel": (2, 2, solar_panel), "car_battery": (2, 1, car_battery), "light_bulb": (1, 1, light_bulb), "copper_pipe": (1, 2, copper_pipe),
    "camel_bell": (1, 1, camel_bell), "lock": (1, 1, lock), "bricks": (1, 1, bricks),
}


def make(args):
    name, out = args
    columns, rows, model = CATALOGUE[name]
    w, h = columns * CELL, rows * CELL
    image = render(model(), w, h, w / 2, h / 2, reach=6.0, steps=110, shadows=False, clip_ground=False, ambient=0.44, diffuse=0.50, crease=0.05).image()
    despeckle(image).save(Path(out) / f"{name}.png", optimize=True)
    return name


SMALL = 32


def small(icon):
    """What takes several cells in the bag, for a row in a list: the finished picture made smaller, long things aslant."""
    big = icon.crop(icon.getbbox())
    colours = np.unique(np.array(big).reshape(-1, 4), axis=0)
    colours = colours[colours[:, 3] > 0][:, :3].astype(int)
    big = big.resize((big.width * 6, big.height * 6), Image.NEAREST)
    if max(big.size) > min(big.size) * 1.7:
        big = big.rotate(-42 if big.height > big.width else 0, Image.BICUBIC, expand=True)
        big = big.crop(big.getbbox())
    k = (SMALL - 2) / max(big.size)
    a = np.array(big.resize((max(round(big.width * k), 1), max(round(big.height * k), 1)), Image.BOX, reducing_gap=None).convert("RGBA")).astype(int)
    nearest = np.abs(a[:, :, None, :3] - colours[None, None]).sum(-1).argmin(-1)
    out = np.zeros((*a.shape[:2], 4), np.uint8)
    solid = a[..., 3] > 110
    out[solid, :3] = colours[nearest[solid]]
    out[solid, 3] = 255
    made = Image.new("RGBA", (SMALL, SMALL))
    made.paste(Image.fromarray(out, "RGBA"), ((SMALL - out.shape[1]) // 2, (SMALL - out.shape[0]) // 2))
    return despeckle(made)


def build_small(folder: Path):
    (folder / "small").mkdir(exist_ok=True)
    for name in CATALOGUE:
        if CATALOGUE[name][:2] != (1, 1):
            small(Image.open(folder / f"{name}.png").convert("RGBA")).save(folder / "small" / f"{name}.png", optimize=True)


def build_all(out: Path, only=None, pool=None):
    out.mkdir(parents=True, exist_ok=True)
    names = [n for n in CATALOGUE if not only or n in only]
    list(pool.imap(make, [(n, str(out)) for n in names]))
    build_small(out)
    print("items", len(names))


if __name__ == "__main__":
    with Pool() as p:
        build_all(Path(sys.argv[1]), sys.argv[2:] or None, p)
