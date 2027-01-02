"""World props. Each prop writes pictures/<name>.png, <name>_shadow.png and a props.json entry.
sheet.py puts the pictures together.

Tile-aligned axes: local x follows tile +x (screen down-right), local y follows
tile +y (screen down-left). `size` is the solid footprint in metres on those axes.
"""
from __future__ import annotations

import json
import sys
from multiprocessing import Pool
from pathlib import Path

import numpy as np

import noise
import props_base
import props_block
import props_family
import props_fine
import props_homes
import props_street
import props_winter
from prop_kit import I, _axis_part, _front, drawer, drawn, hollow, inside, leaf, mat, n3, rusty, text_mask, wall_prop, with_open
from render import TILE, Part, box, cone, cut, cylinder, despeckle, ellipsoid, limb, moved, render, tile_part, union, yaw_basis
from sheet import PICTURES
from tiles import DOOR_H, DOOR_W, FENCE_H, THICK, WALL_H


# --- gers -----------------------------------------------------------------------------
GER_RADIUS, GER_WALL = 2.55, 1.45


def ger(door_axis="y"):
    """Outside. The doorway is dark; the leaf that hangs in it is a door of its own."""
    rad, wall, top = GER_RADIUS, GER_WALL, 2.42

    def felt(q, n):
        ang = np.arctan2(q[:, 1], q[:, 0])
        z = q[:, 2]
        r = np.full(len(q), I["felt"])
        b = (noise.value(ang * 2 + 8, z * 0.8 + 4, 5, 32, 3) - 0.5) * 1.1 - 0.15
        for band in (0.30, 0.78, 1.26):
            m = np.abs(z - band) < 0.035
            r[m], b[m] = I["wood"], 0.4
        b[z < 0.10] -= 1.2
        orn = (np.abs(z - 1.02) < 0.085)
        meander = ((ang * 9.0) % 1 < 0.62) ^ (np.abs(z - 1.02) < 0.03)
        r[orn & meander], b[orn & meander] = I["ornament"], 0.1
        return r, b

    def canopy(q, n):
        ang = np.arctan2(q[:, 1], q[:, 0])
        rr = np.hypot(q[:, 0], q[:, 1])
        r = np.full(len(q), I["felt"])
        b = (noise.value(ang * 2 + 8, rr + 4, 4, 32, 13) - 0.5) * 1.0 + 0.1
        rope = np.abs(((ang * 10 / (2 * np.pi)) % 1) - 0.5) < 0.030 / np.maximum(rr, 0.3)
        r[rope], b[rope] = I["wood"], 0.3
        sn = noise.fbm(q[:, 0] + 8, q[:, 1] + 8, 1, 32, 23, 3) > 0.50
        sn &= (rr > 0.55)
        r[sn], b[sn] = I["snow"], 0.25
        return r, b
    body = tile_part(cylinder(rad, wall, 0.03), felt, (0, 0, wall / 2))
    body.sdf = moved(cylinder(rad, wall, 0.03), (0, 0, wall / 2))
    body.pos = np.zeros(3)
    parts = [body]
    roof_h = top - wall
    parts.append(tile_part(moved(cone(rad + 0.07, 0.55, roof_h), (0, 0, wall + roof_h / 2)), canopy))
    parts.append(tile_part(moved(cylinder(0.56, 0.10, 0.02), (0, 0, top)), mat("orange", 0.5, 5)))
    parts.append(tile_part(union(*[limb((np.cos(a) * 0.5, np.sin(a) * 0.5, top + 0.06), (0, 0, top + 0.16), 0.035) for a in np.linspace(0, np.pi * 2, 9)]), mat("sash", 0.4, 6)))
    parts.append(tile_part(moved(cylinder(0.075, 0.95), (0.16, -0.18, top + 0.45)), mat("metal", 0.8, 8)))
    parts.append(tile_part(moved(cylinder(0.12, 0.07), (0.16, -0.18, top + 0.94)), "dark"))

    def door(q, n):
        a = q[:, 0] if door_axis == "y" else -q[:, 1]
        z = q[:, 2]
        r = np.full(len(q), I["dark"])
        b = np.full(len(q), -1.5)
        frame = (np.abs(a) > 0.47) | (z > 1.42)
        r[frame], b[frame] = I["blood"], ((n3(q, 6, 4) - 0.5) * 0.8)[frame]
        return r, b
    size, off = ((1.12, 0.34, 1.52), (0, rad - 0.10, 0.76)) if door_axis == "y" else ((0.34, 1.12, 1.52), (rad - 0.10, 0, 0.76))
    parts.append(tile_part(moved(box(size, 0.01), off), door))
    return dict(parts=parts, circle=rad + 0.05, height=2.5, sight=True, fade=True)


def _ger_ring(height, keep, door_axis=None):
    """Part of the round wall. `keep` is a solid that bounds it."""
    ring = cut(moved(cylinder(GER_RADIUS, height), (0, 0, height / 2)), moved(cylinder(GER_RADIUS - 0.10, height * 3), (0, 0, 0)))
    shape = lambda p: np.maximum(ring(p), keep(p))
    if door_axis is None:
        return shape
    gap = box((1.04, 1.2, 4.0)) if door_axis == "y" else box((1.2, 1.04, 4.0))
    return cut(shape, moved(gap, (0, GER_RADIUS, 0) if door_axis == "y" else (GER_RADIUS, 0, 0)))


def ger_back():
    """The far half of the wall, seen from inside: a wooden lattice in front of the felt."""
    def lattice(q, n):
        ang, z = np.arctan2(q[:, 1], q[:, 0]) * GER_RADIUS, q[:, 2]
        r = np.full(len(q), I["felt"])
        b = (noise.value(ang + 20, z + 4, 4, 64, 3) - 0.5) * 0.8 - 1.3
        k = 3.1
        bars = (((ang + z) * k) % 1 < 0.17) | (((ang - z) * k) % 1 < 0.17)
        r[bars], b[bars] = I["orange"], -0.2 + (noise.value(ang + 20, z + 9, 9, 64, 5) - 0.5)[bars]
        rail = z > GER_WALL - 0.10
        r[rail], b[rail] = I["blood"], 0.6
        band = np.abs(z - GER_WALL + 0.22) < 0.075
        r[band], b[band] = I["ornament"], np.where((ang * 5.0)[band] % 1 < 0.5, 0.9, -0.3)
        b[z < 0.08] -= 0.9
        return r, b
    far = lambda p: (p[..., 0] + p[..., 1]) * 0.7071
    return dict(parts=[tile_part(_ger_ring(GER_WALL, far), lattice)], size=(1, 1), height=1.5, sight=False, no_shadow=True)


def ger_front(door_axis):
    """The near half, cut down so that one can look in."""
    near = lambda p: -(p[..., 0] + p[..., 1]) * 0.7071
    return dict(parts=[tile_part(_ger_ring(0.26, near, door_axis), mat("felt", 0.7, 4, bias=-0.2))], size=(1, 1), height=0.3, sight=False, no_shadow=True)


def ger_floor():
    def boards(q, n):
        r = np.full(len(q), I["wood"])
        i = np.floor(q[:, 1] * 4.2)
        b = (noise.cells(i / 7 + 9.01, np.floor(q[:, 0] * 0.8 + i * 0.37) / 7 + 5, 7, 64, 3) - 0.5) * 1.1 - 0.5
        b[(q[:, 1] * 4.2) % 1 < 0.13] -= 0.9
        d = np.hypot(q[:, 0], q[:, 1])
        ang = np.arctan2(q[:, 1], q[:, 0])
        rug = (d < 1.62) & (d > 0.62)
        r[rug], b[rug] = I["blood"], (n3(q, 9, 5) - 0.5)[rug] * 0.7 + 0.6
        for at, width, ramp in ((1.54, 0.05, "sash"), (0.70, 0.05, "sash")):
            m = np.abs(d - at) < width
            r[m], b[m] = I[ramp], 0.2
        wave = rug & (np.abs(d - 1.12 - 0.17 * np.sin(ang * 12)) < 0.055)
        r[wave], b[wave] = I["ornament"], 0.8
        plate = (np.abs(q[:, 0]) < 0.52) & (np.abs(q[:, 1]) < 0.46)
        r[plate], b[plate] = I["metal"], (n3(q, 6, 8) - 0.5)[plate] - 0.8
        return r, b
    return dict(parts=[tile_part(moved(cylinder(GER_RADIUS - 0.02, 0.02), (0, 0, 0.01)), boards)], size=(1, 1), height=0.0, sight=False, no_shadow=True)


# --- vehicles ---------------------------------------------------------------------------
def _gap(m, wid, x0, x1):
    """What one sees through the open door of a car: a dark seat."""
    def f(q, n):
        r, b = m(q, n)
        k = (np.abs(q[:, 1]) < wid / 2 - 0.10) & (q[:, 0] > x0 - 0.02) & (q[:, 0] < x1 + 0.02) & (q[:, 2] < 1.36)
        r[k], b[k] = I["dark"], -0.6 + (q[k, 2] < 0.70) * 1.4
        return r, b
    return f


def _car_door(axis, side, wid, x0, x1, z0, z1, sill, paint):
    """The front door on the side one sees, open. It hangs at its front edge."""
    a = np.radians(80)
    along, w = np.array([-np.cos(a), side * np.sin(a)]), x1 - x0

    def turn(q):
        x, y = q[:, 0] - x1, q[:, 1] - side * (wid / 2 - 0.04)
        return np.stack([x * along[0] + y * along[1] - w / 2, -x * along[1] + y * along[0], q[:, 2] - (z0 + z1) / 2], -1)

    def m(q, n):
        r, b = paint(q, n)
        u, z = turn(q)[:, 0], q[:, 2]
        pane = (z > sill) & (z < z1 - 0.06) & (np.abs(u) < w / 2 - 0.08)
        r[pane], b[pane] = I["glass"], 0.2 + (np.abs(u[pane] + z[pane] - sill - 0.2) < 0.05) * 1.2
        return r, b
    return [_axis_part(axis, lambda q: box((w, 0.07, z1 - z0), 0.02)(turn(q)), m)]


def _bricks(at_x, at_y, height):
    """What a car stands on whose wheels are gone."""
    stack = union(*[moved(box((0.30, 0.24, height), 0.01), (sx * at_x, sy * at_y, height / 2)) for sx in (-1, 1) for sy in (-1, 1)])

    def m(q, n):
        r, b = np.full(len(q), I["brick"]), (n3(q, 9, 3) - 0.5) * 1.2
        b[(q[:, 2] * 12) % 1 < 0.2] -= 1.0
        return r, b
    return stack, m


def _bay(m, x0, x1, half, z):
    """Without its bonnet: an empty hole where the engine was, with what nobody wanted hanging in it."""
    def f(q, n):
        r, b = m(q, n)
        k = (q[:, 0] > x0) & (q[:, 0] < x1) & (np.abs(q[:, 1]) < half) & (q[:, 2] < z)
        r[k], b[k] = I["dark"], -0.9 + (n3(q, 9, 5)[k] > 0.62) * 1.7
        return r, b
    return f


def hatchback(axis, paint, seed=1, wreck=False, is_open=False, stripped=False):
    lng, wid = 4.05, 1.68
    lower = union(moved(box((lng, wid, 0.52), 0.13), (0, 0, 0.55)), moved(box((lng - 0.9, wid, 0.2), 0.08), (-0.1, 0, 0.80)), k=0.06)
    cab = moved(box((2.55, wid - 0.16, 0.62), 0.16), (-0.42, 0, 1.12))
    slope = lambda q: (q[:, 0] - 0.88) * 0.62 + (q[:, 2] - 1.38) * 0.78     # raked windscreen
    slope_b = lambda q: (-q[:, 0] - 1.68) * 0.80 + (q[:, 2] - 1.32) * 0.60
    cabin = lambda q: np.maximum(np.maximum(cab(q), slope(q)), slope_b(q))

    def body(q, n):
        x, y, z = q.T
        r, b = rusty(paint, seed, 0.40 if wreck else 0.72)(q, n)
        door_gap = (np.abs(n[:, 1]) > 0.5) & ((np.abs(x - 0.55) < 0.022) | (np.abs(x + 0.45) < 0.022) | (np.abs(x + 1.25) < 0.022)) & (z > 0.38)
        b[door_gap] -= 1.6
        light = (x > lng / 2 - 0.20) & (np.abs(np.abs(y) - 0.62) < 0.16) & (np.abs(z - 0.66) < 0.09)
        r[light], b[light] = I["white"], 0.8
        tail = (x < -lng / 2 + 0.16) & (np.abs(np.abs(y) - 0.66) < 0.13) & (np.abs(z - 0.70) < 0.10)
        r[tail], b[tail] = I["red"], 0.6
        grille = (x > lng / 2 - 0.12) & (np.abs(y) < 0.42) & (np.abs(z - 0.56) < 0.10)
        r[grille], b[grille] = I["dark"], 0.4
        plate = (np.abs(x) > lng / 2 - 0.10) & (np.abs(y) < 0.24) & (np.abs(z - 0.38) < 0.055)
        r[plate], b[plate] = I["white"], 0.4
        r[z < 0.34], b[z < 0.34] = I["dark"], 0.0
        return r, b

    def glass(q, n):
        x, y, z = q.T
        r = np.full(len(q), I["glass"])
        b = np.full(len(q), -0.7)
        pillar = (np.abs(x + 0.45) < 0.05) | (np.abs(x + 1.30) < 0.05) | (z > 1.34) | (z < 0.90)
        side = np.abs(n[:, 1]) > 0.5
        pr, pb = rusty(paint, seed + 3, 0.40 if wreck else 0.72)(q, n)
        m = (side & pillar) | (n[:, 2] > 0.85) | (~side & ((np.abs(y) > 0.66) | (z > 1.36)))
        r[m], b[m] = pr[m], pb[m]
        frost = ~m & (n3(q, 6, seed + 8) > 0.60)
        r[frost], b[frost] = I["snow"], -1.4
        return r, b
    wheel = [moved(lambda q: cylinder(0.31, 0.20, 0.03)(q[:, [0, 2, 1]]), (sx * 1.24, sy * (wid / 2 - 0.09), 0.31 - (0.10 if wreck else 0))) for sx in (-1, 1) for sy in (-1, 1)]

    def tyre(q, n):
        d = np.minimum(np.hypot(q[:, 0] - 1.24, q[:, 2] - 0.31), np.hypot(q[:, 0] + 1.24, q[:, 2] - 0.31))
        return np.where(d < 0.17, I["metal"], I["dark"]), np.where(d < 0.17, -0.4, 0.2)
    arch = union(*[moved(lambda q: cylinder(0.37, 0.6)(q[:, [0, 2, 1]]), (sx * 1.24, sy * wid / 2, 0.30)) for sx in (-1, 1) for sy in (-1, 1)])
    door = []
    if is_open:
        side, x0, x1 = 1 if axis == "x" else -1, -0.43, 0.53
        gap = moved(box((x1 - x0, 0.9, 0.96)), ((x0 + x1) / 2, side * (wid / 2 - 0.25), 0.88))
        lower, cabin = cut(lower, gap), cut(cabin, gap)
        door, body, glass = _car_door(axis, side, wid, x0, x1, 0.40, 1.34, 0.92, rusty(paint, seed + 5, 0.40 if wreck else 0.72)), _gap(body, wid, x0, x1), _gap(glass, wid, x0, x1)
    under, rubber = union(*wheel), tyre
    if stripped:
        lower, body = cut(lower, moved(box((0.86, 1.30, 0.5)), (1.42, 0, 0.86))), _bay(body, 0.98, 1.86, 0.66, 0.79)
        under, rubber = _bricks(1.24, wid / 2 - 0.24, 0.34)
    parts = door + [_axis_part(axis, cut(lower, arch), body), _axis_part(axis, cabin, glass), _axis_part(axis, under, rubber)]
    return dict(parts=parts, size=(lng, wid) if axis == "x" else (wid, lng), slice=axis, height=1.45, sight=False)


def van(axis, paint="greywood", seed=5, is_open=False, stripped=False):
    """Loaf-shaped utility van, the kind that runs every countryside route."""
    lng, wid = 4.35, 1.88
    shell = moved(box((lng, wid, 1.62), 0.26), (0, 0, 1.17))
    nose = lambda q: (q[:, 0] - lng / 2 + 0.10) * 0.95 + (q[:, 2] - 1.45) * 0.28
    body_sdf = lambda q: np.maximum(shell(q), nose(q))

    def body(q, n):
        x, y, z = q.T
        r, b = rusty(paint, seed, 0.70)(q, n)
        side = np.abs(n[:, 1]) > 0.5
        b[z > 1.50] += 0.1
        belt = np.abs(z - 1.12) < 0.028
        b[belt] -= 1.0
        win = side & (np.abs(z - 1.47) < 0.21) & (((np.abs(x - 1.30) < 0.36)) | (np.abs(x - 0.42) < 0.36) | (np.abs(x + 0.42) < 0.36) | (np.abs(x + 1.26) < 0.36))
        scr = (n[:, 0] > 0.6) & (np.abs(z - 1.48) < 0.24) & (np.abs(np.abs(y) - 0.38) < 0.33)
        back = (n[:, 0] < -0.6) & (np.abs(z - 1.48) < 0.20) & (np.abs(np.abs(y) - 0.38) < 0.27)
        gl = win | scr | back
        r[gl], b[gl] = I["glass"], -0.6
        fr = gl & (n3(q, 7, seed + 2) > 0.62)
        r[fr], b[fr] = I["snow"], -1.6
        gap = side & (np.abs(np.abs(x - 0.86) - 0.0) < 0.022) & (z < 1.7)
        b[gap] -= 1.5
        lamp = (n[:, 0] > 0.5) & (np.hypot(np.abs(y) - 0.60, z - 0.86) < 0.13)
        r[lamp], b[lamp] = I["white"], 0.7
        grille = (n[:, 0] > 0.5) & (np.abs(y) < 0.34) & (np.abs(z - 0.84) < 0.11)
        r[grille], b[grille] = I["dark"], ((y * 14) % 1 > 0.5)[grille] * 1.2
        bump = z < 0.50
        r[bump], b[bump] = I["dark"], 0.5
        return r, b
    wheel = [moved(lambda q: cylinder(0.37, 0.22, 0.03)(q[:, [0, 2, 1]]), (sx * 1.30, sy * (wid / 2 - 0.10), 0.37)) for sx in (-1, 1) for sy in (-1, 1)]
    arch = union(*[moved(lambda q: cylinder(0.45, 0.6)(q[:, [0, 2, 1]]), (sx * 1.30, sy * wid / 2, 0.36)) for sx in (-1, 1) for sy in (-1, 1)])

    def tyre(q, n):
        d = np.minimum(np.hypot(q[:, 0] - 1.30, q[:, 2] - 0.37), np.hypot(q[:, 0] + 1.30, q[:, 2] - 0.37))
        return np.where(d < 0.18, I["white"], I["dark"]), np.where(d < 0.18, -1.2, 0.2)
    door = []
    if is_open:
        side, x0, x1 = 1 if axis == "x" else -1, -0.02, 0.84
        gap = moved(box((x1 - x0, 1.2, 1.22)), ((x0 + x1) / 2, side * (wid / 2 - 0.40), 1.12))
        solid_body = body_sdf
        body_sdf = cut(solid_body, gap)
        door, body = _car_door(axis, side, wid, x0, x1, 0.52, 1.72, 1.22, rusty(paint, seed + 5, 0.70)), _gap(body, wid, x0, x1)
    under, rubber = union(*wheel), tyre
    if stripped:                                   # the engine sits between the seats: grille, lamps and the slide door are gone
        solid_shell, side = body_sdf, 1 if axis == "x" else -1
        body_sdf = cut(solid_shell, union(moved(box((0.5, 1.36, 0.46)), (lng / 2 - 0.05, 0, 0.84)), moved(box((0.95, 1.2, 1.26)), (-0.52, side * (wid / 2 - 0.40), 1.10))))
        body = _gap(_bay(body, lng / 2 - 0.42, lng / 2 + 0.1, 0.70, 1.09), wid, -1.0, -0.04)
        under, rubber = _bricks(1.30, wid / 2 - 0.26, 0.42)
    parts = door + [_axis_part(axis, cut(body_sdf, arch), body), _axis_part(axis, under, rubber)]
    return dict(parts=parts, size=(lng, wid) if axis == "x" else (wid, lng), slice=axis, height=2.0, sight=True)


# --- vegetation -----------------------------------------------------------------------------
def pine(seed, h):
    rng = np.random.default_rng(seed)
    parts = [Part(limb((0, 0, 0), (0, 0, h * 0.5), 0.11, 0.07), mat("wood", 0.8, seed, bias=-0.6))]
    layers = 6
    for i in range(layers):
        k = i / (layers - 1)
        z = 0.55 + k * (h - 1.25)
        r = 1.02 * (1 - k) ** 0.8 + 0.20
        off = rng.uniform(-0.05, 0.05, 2)

        def shape(q, r=r, seed=seed + i):
            ang = np.arctan2(q[:, 1], q[:, 0])
            jag = 0.13 * r * np.sin(ang * 9 + seed) + 0.08 * r * np.sin(ang * 5 + seed * 2.1)
            s = q.copy()
            s[:, :2] *= (r / np.maximum(r + jag, 0.05))[:, None]
            s[:, 2] += 0.10 * np.hypot(q[:, 0], q[:, 1])
            return cone(r, 0.05, 0.92)(s) * 0.6

        def needles(q, n, seed=seed + i, r=r):
            rr = np.hypot(q[:, 0], q[:, 1]) / r
            c = noise.cells(q[:, 0] + 9, q[:, 1] + 9 + q[:, 2], 14, 64, seed)
            ramp = np.full(len(q), I["pine"])
            b = (c - 0.5) * 2.0 - 0.5
            load = (n3(q, 4, seed + 40) > 0.50) & (rr > 0.30) & (n[:, 2] > 0.1) & (c > 0.25)
            ramp[load], b[load] = I["snow"], 0.3
            return ramp, b
        parts.append(Part(shape, needles, np.array([off[0], off[1], z + 0.35])))
    return dict(parts=parts, circle=0.26, height=h, sight=False)


def bare_tree(seed, h):
    rng = np.random.default_rng(seed)
    limbs = []

    def grow(a, d, length, r, depth):
        b = a + d * length
        limbs.append(limb(a, b, r, r * 0.68))
        if depth == 0:
            return
        for _ in range(2 if depth < 3 else 3):
            nd = d + rng.normal(0, 0.52, 3) * np.array([1, 1, 0.5])
            nd[2] = abs(nd[2]) * 0.75 + 0.28
            grow(b, nd / np.linalg.norm(nd), length * rng.uniform(0.62, 0.82), r * 0.62, depth - 1)
    grow(np.zeros(3), np.array([0.03, 0, 1.0]), h * 0.34, 0.125, 4)

    def bark(q, n):
        r = np.full(len(q), I["greywood"])
        b = (noise.cells(q[:, 0] + 9, q[:, 2] + 9, 10, 64, seed) - 0.5) * 1.3 - 0.7
        s = (n[:, 2] > 0.35) & (q[:, 2] > 0.8) & (n3(q, 5, seed) > 0.42)
        r[s], b[s] = I["snow"], 0.0
        return r, b
    return dict(parts=[Part(union(*limbs), bark)], circle=0.20, height=h, sight=False)


# --- street furniture -----------------------------------------------------------------------------
def street_lamp():
    pole = union(limb((0, 0, 0), (0, 0, 4.3), 0.075, 0.05), limb((0, 0, 4.3), (0.55, 0.55, 4.62), 0.045), moved(cylinder(0.13, 0.5, 0.02), (0, 0, 0.25)))
    head = moved(ellipsoid((0.26, 0.26, 0.09)), (0.68, 0.68, 4.62))
    return dict(parts=[tile_part(pole, mat("concrete", 0.6, 3, bias=-0.3)), tile_part(head, mat("metal", 0.4, 4, snow_top=0.6))], circle=0.15, height=4.6, sight=False)


def utility_pole():
    pole = union(limb((0, 0, 0), (0, 0, 4.7), 0.095, 0.07), limb((0.45, 0, 0), (0.06, 0, 2.0), 0.06))
    arm = moved(box((0.10, 1.5, 0.10)), (0, 0, 4.35))
    caps = union(*[moved(cylinder(0.05, 0.16, 0.01), (0, y, 4.48)) for y in (-0.65, -0.3, 0.3, 0.65)])
    return dict(parts=[tile_part(pole, mat("wood", 1.0, 7, bias=-0.3)), tile_part(arm, mat("wood", 0.8, 8, snow_top=0.7)), tile_part(caps, "white")], circle=0.17, height=4.7, sight=False)


def dumpster(is_open=False):
    body = moved(box((1.55, 0.95, 0.95), 0.04), (0, 0, 0.58))
    lid = moved(box((1.62, 1.02, 0.09), 0.03), (0, 0, 1.10))

    def m(q, n):
        r, b = rusty("green", 9, 0.60)(q, n)
        rib = ((q[:, 0] + 0.8) % 0.39) < 0.05
        b[rib & (np.abs(n[:, 1]) > 0.5)] += 0.9
        return r, b
    feet = union(*[moved(cylinder(0.09, 0.14), (x * 0.62, y * 0.34, 0.07)) for x in (-1, 1) for y in (-1, 1)])
    bags = union(moved(ellipsoid((0.30, 0.27, 0.24)), (1.02, 0.25, 0.20)), moved(ellipsoid((0.24, 0.26, 0.20)), (1.0, -0.22, 0.17)))
    rubbish = []
    if is_open:                         # the lid leans against the back
        body = cut(body, moved(box((1.42, 0.82, 0.60)), (0, 0, 0.98)))
        lid = lambda q: box((1.62, 0.07, 1.00), 0.03)(np.stack([q[:, 0], (q[:, 1] + 0.62) * 0.97 + (q[:, 2] - 1.50) * 0.24, -(q[:, 1] + 0.62) * 0.24 + (q[:, 2] - 1.50) * 0.97], -1))
        rubbish = [tile_part(union(moved(ellipsoid((0.30, 0.26, 0.16)), (-0.36, 0, 0.78)), moved(ellipsoid((0.26, 0.28, 0.15)), (0.18, 0.08, 0.76))), mat("dark", 0.8, 7, bias=0.7)),
                   tile_part(moved(box((0.34, 0.26, 0.16), 0.01), (0.46, -0.12, 0.82)), mat("pack", 0.8, 8, bias=0.1))]
    return dict(parts=rubbish + [tile_part(body, m), tile_part(lid, mat("green", 0.6, 3, snow_top=0.62, bias=-0.7)), tile_part(feet, "dark"), tile_part(bags, mat("dark", 0.8, 5, snow_top=0.4, bias=0.8))],
                size=(1.6, 1.0), slice="x", height=1.15, sight=False)


def bench():
    slats = union(*[moved(box((1.5, 0.11, 0.05)), (0, y, 0.46)) for y in (-0.16, 0.0, 0.16)], *[moved(box((1.5, 0.05, 0.11)), (0, -0.27, z)) for z in (0.66, 0.84)])
    legs = union(*[moved(box((0.12, 0.46, 0.44)), (x, 0, 0.22)) for x in (-0.55, 0.55)])
    return dict(parts=[tile_part(slats, mat("wood", 0.9, 3, snow_top=0.55)), tile_part(legs, mat("concrete", 0.6, 4))], size=(1.5, 0.55), slice="x", height=0.9, sight=False)


def swing_set():
    f = []
    for x in (-1.35, 1.35):
        f += [limb((x, -0.7, 0), (x, 0, 2.1), 0.045), limb((x, 0.7, 0), (x, 0, 2.1), 0.045)]
    f.append(limb((-1.4, 0, 2.1), (1.4, 0, 2.1), 0.05))
    chains = []
    seats = []
    for x, sway in ((-0.6, 0.12), (0.6, -0.05)):
        chains += [limb((x - 0.2, 0, 2.1), (x - 0.2, sway, 0.55), 0.016), limb((x + 0.2, 0, 2.1), (x + 0.2, sway, 0.55), 0.016)]
        seats.append(moved(box((0.48, 0.22, 0.05)), (x, sway, 0.52)))
    return dict(parts=[tile_part(union(*f), rusty("red", 3, 0.58)), tile_part(union(*chains), mat("metal", 0.4, 2, bias=-0.6), outline=False), tile_part(union(*seats), mat("wood", 0.6, 3, snow_top=0.6))],
                size=(2.8, 0.9), slice="x", height=2.1, sight=False)


def crates():
    def wood(q, n):
        r = np.full(len(q), I["wood"])
        b = (n3(q, 5, 4) - 0.5) * 1.2 + 0.4
        b[((q[:, 2] * 5.5) % 1) < 0.16] -= 1.3
        s = (n[:, 2] > 0.7) & (n3(q, 4, 9) < 0.5)
        r[s], b[s] = I["snow"], 0.2
        return r, b
    return dict(parts=[tile_part(moved(box((0.72, 0.72, 0.66), 0.01), (-0.18, 0.12, 0.33)), wood), tile_part(moved(box((0.5, 0.5, 0.46), 0.01), (-0.2, 0.06, 0.89)), wood), tile_part(moved(box((0.46, 0.46, 0.42), 0.01), (0.44, -0.12, 0.21)), wood)],
                size=(1.2, 0.9), height=1.1, sight=False)


def barrel():
    def m(q, n):
        r, b = rusty("blue", 4, 0.52)(q, n)
        b[(np.abs(q[:, 2] - 0.30) < 0.03) | (np.abs(q[:, 2] - 0.60) < 0.03)] += 0.9
        return r, b
    return dict(parts=[tile_part(moved(cylinder(0.29, 0.88, 0.02), (0, 0, 0.44)), m)], circle=0.31, height=0.9, sight=False)


def barrel_cut():
    """A sheet has been cut out of it. What is left is a rim and a bottom."""
    def m(q, n):
        r, b = rusty("blue", 4, 0.40)(q, n)
        within = np.hypot(q[:, 0], q[:, 1]) < 0.262
        r[within], b[within] = I["dark"], -0.6
        edge = ~within & (n[:, 2] > 0.5)
        r[edge], b[edge] = I["metal"], 1.0
        return r, b
    whole = moved(cylinder(0.29, 0.40, 0.01), (0, 0, 0.20))
    jag = lambda q: q[:, 2] - 0.27 - 0.05 * np.sin(np.arctan2(q[:, 1], q[:, 0]) * 5)
    shell = cut(lambda q: np.maximum(whole(q), jag(q)), moved(cylinder(0.265, 0.6), (0, 0, 0.36)))
    return dict(parts=[tile_part(shell, m)], circle=0.31, height=0.3, sight=False)


def supply_crate():
    """Came down on a parachute. The cloth lies where the wind has left it."""
    def wood(q, n):
        r = np.full(len(q), I["wood"])
        b = (n3(q, 5, 14) - 0.5) * 1.0 + 0.7
        b[(np.where(np.abs(n[:, 2]) > 0.7, q[:, 0], q[:, 2]) * 6.0) % 1 < 0.14] -= 1.2
        band = (np.abs(np.abs(q[:, 0]) - 0.34) < 0.05) | ((np.abs(q[:, 2] - 0.60) < 0.035) & (n[:, 2] < 0.6))
        r[band], b[band] = I["metal"], 0.7
        mark = (n[:, 1] > 0.6) & (np.abs(q[:, 0]) < 0.17) & (np.abs(q[:, 2] - 0.38) < 0.15)
        cross = mark & ((np.abs(q[:, 0]) < 0.05) | (np.abs(q[:, 2] - 0.38) < 0.05))
        r[mark], b[mark] = I["white"], 0.6
        r[cross], b[cross] = I["red"], 0.9
        return r, b

    def cloth(q, n):
        ang = np.arctan2(q[:, 1] + 0.55, q[:, 0] + 0.95)
        stripe = (ang * 5 / np.pi) % 1 < 0.5
        r = np.where(stripe, I["orange"], I["white"])
        b = (n3(q, 6, 21) - 0.5) * 1.8 + 0.3 - (n[:, 2] < 0.5) * 0.7
        return r, b
    folds = lambda q: moved(ellipsoid((1.02, 0.66, 0.15)), (-0.95, -0.55, 0.05))(q) - 0.05 * np.sin(q[:, 0] * 11 + q[:, 1] * 6) * np.sin(q[:, 1] * 9)
    lines = union(*[limb((-0.45, -0.3 + 0.12 * i, 0.10), (-0.36, -0.22 + 0.14 * i, 0.72), 0.012) for i in range(4)])
    return dict(parts=[tile_part(moved(box((0.98, 0.74, 0.70), 0.012), (0.12, 0.05, 0.37)), wood), tile_part(folds, cloth), tile_part(lines, "white")],
                size=(1.2, 0.9), height=0.75, sight=False)


def branches():
    """Brought down by the wind."""
    rng = np.random.default_rng(12)
    wood = []
    for i in range(5):
        a, l = rng.uniform(-0.5, 0.5) + (np.pi if i % 2 else 0), rng.uniform(0.7, 1.1)
        at = np.array([rng.uniform(-0.12, 0.12), rng.uniform(-0.22, 0.22), 0.05 + 0.03 * i])
        d = np.array([np.cos(a), np.sin(a), 0.06])
        wood.append(limb(at - d * l * 0.6, at + d * l * 0.6, 0.055, 0.03))
        for t in (0.1, 0.4):
            twig = np.array([np.cos(a + 0.8), np.sin(a + 0.8), 0.25])
            wood.append(limb(at + d * l * t, at + d * l * t + twig * 0.34, 0.024, 0.014))
    return dict(parts=[tile_part(union(*wood), mat("greywood", 1.0, 6, snow_top=0.35, bias=-0.2))], size=(0.9, 0.6), height=0.3, sight=False)


def woodpile():
    logs = []
    rng = np.random.default_rng(3)
    for row in range(4):
        for i in range(7 - row):
            logs.append(limb((-0.95 + row * 0.13 + i * 0.27, -0.34 + rng.uniform(-0.05, 0.05), 0.12 + row * 0.22), (-0.95 + row * 0.13 + i * 0.27, 0.34 + rng.uniform(-0.05, 0.05), 0.12 + row * 0.22), 0.125))

    def m(q, n):
        end = np.abs(n[:, 1]) > 0.6
        r = np.where(end, I["pack"], I["wood"])
        b = (n3(q, 8, 5) - 0.5) * 1.4 + np.where(end, 0.5, -0.5)
        s = (n[:, 2] > 0.6) & (q[:, 2] > 0.55) & (n3(q, 4, 2) < 0.6)
        r[s], b[s] = I["snow"], 0.2
        return r, b
    return dict(parts=[tile_part(union(*logs), m)], size=(1.95, 0.85), slice="x", height=0.9, sight=False)


def outhouse(is_open=False):
    def planks(q, n):
        r = np.full(len(q), I["wood"])
        k = np.where(np.abs(n[:, 1]) > 0.5, q[:, 0], q[:, 1])
        i = np.floor(k * 7)
        b = (noise.cells(i / 7 + 9.01, i * 0 + 0.5, 7, 64, 3) - 0.5) * 1.4 - 1.5 * (((k * 7) % 1) < 0.15) - 0.1
        d = (n[:, 1] > 0.5) & (np.abs(np.abs(q[:, 0]) - 0.34) < 0.025) & (q[:, 2] < 1.75)
        b[d] -= 1.4
        moon = (n[:, 1] > 0.5) & (np.hypot(q[:, 0], q[:, 2] - 1.45) < 0.09)
        r[moon], b[moon] = I["dark"], -1
        return r, b
    roof = lambda q: box((1.45, 1.45, 0.08))(np.stack([q[:, 0], q[:, 1], q[:, 2] - 2.06 + q[:, 1] * 0.16], -1)) * 0.9
    body, door, m = moved(box((1.15, 1.15, 2.0)), (0, 0, 1.0)), [], planks
    if is_open:
        holes = [(-0.33, 0.33, 0.04, 1.73)]
        door = [tile_part(leaf("x", 1.15, -0.34, 0.67, 0.04, 1.73, 0.045), mat("wood", 0.9, 8, bias=0.2)), tile_part(moved(box((0.66, 0.45, 0.42)), (0, -0.30, 0.21)), mat("wood", 0.7, 9, bias=-0.9))]
        body, m = hollow(body, 1.15, holes), inside(planks, 1.15, holes, "wood", -2.2)
    return dict(parts=door + [tile_part(body, m), tile_part(roof, mat("rust", 0.8, 4, snow_top=0.72))], size=(1.2, 1.2), height=2.1, sight=True)


def road_block():
    prof = lambda q: np.maximum(np.abs(q[:, 1]) - np.interp(q[:, 2], [0, 0.22, 0.5, 0.85], [0.32, 0.30, 0.13, 0.09]), np.maximum(np.abs(q[:, 0]) - 0.95, np.maximum(-q[:, 2], q[:, 2] - 0.85))) * 0.7

    def m(q, n):
        r, b = mat("concrete", 0.9, 3, snow_top=0.7, bias=0.3)(q, n)
        stripe = (np.abs(n[:, 1]) > 0.3) & (q[:, 2] > 0.42) & (((q[:, 0] + q[:, 2]) * 2.2) % 1 < 0.5) & (n3(q, 6, 7) > 0.32)
        r[stripe], b[stripe] = I["red"], 0.4
        return r, b
    return dict(parts=[tile_part(prof, m)], size=(1.9, 0.62), slice="x", height=0.85, sight=False)


# --- interiors ---------------------------------------------------------------------------------------
def shelf(axis):
    lng, dep, h = 1.36, 0.46, 1.70
    frame = union(*[moved(box((lng, dep, 0.04)), (0, 0, z)) for z in (0.12, 0.55, 0.98, 1.41)], moved(box((lng, 0.03, h)), (0, -dep / 2 + 0.015, h / 2)),
                  *[moved(box((0.04, dep, h)), (x, 0, h / 2)) for x in (-lng / 2 + 0.02, lng / 2 - 0.02)])
    rng = np.random.default_rng(6)
    goods = {}
    for z in (0.14, 0.57, 1.0, 1.43):
        x = -lng / 2 + 0.12
        while x < lng / 2 - 0.12:
            w, hh = rng.uniform(0.09, 0.17), rng.uniform(0.12, 0.27)
            if rng.random() < 0.52:
                goods.setdefault(rng.choice(["red", "sash", "white", "green", "ornament", "wood"]), []).append(moved(box((w, 0.20, hh), 0.01), (x, 0.06, z + hh / 2)))
            x += w + 0.03
    parts = [_front(axis, frame, mat("metal", 0.5, 3, bias=0.2))] + [_front(axis, union(*g), mat(k, 0.5, 4, bias=0.3)) for k, g in goods.items()]
    return dict(parts=parts, size=(lng, dep) if axis == "x" else (dep, lng), slice=axis, height=h, sight=True)


def counter(axis):
    lng = 2.7
    base = moved(box((lng, 0.55, 0.90)), (0, 0, 0.45))
    top = moved(box((lng + 0.08, 0.68, 0.07), 0.01), (0, 0, 0.94))
    till = union(moved(box((0.36, 0.32, 0.16), 0.02), (0.75, 0, 1.05)), moved(box((0.28, 0.06, 0.18), 0.01), (0.75, -0.10, 1.22)))

    def m(q, n):
        r = np.full(len(q), I["wood"])
        b = (n3(q, 5, 3) - 0.5) * 0.9 - 1.3 * (((q[:, 0] + 1.35) % 0.54) < 0.04) - 0.2
        return r, b
    return dict(parts=[_front(axis, base, m), _front(axis, top, mat("plaster", 0.6, 4)), _front(axis, till, mat("dark", 0.5, 5, bias=1.0))],
                size=(lng, 0.62) if axis == "x" else (0.62, lng), slice=axis, height=1.0, sight=False)


def fridge(is_open=False):
    def m(q, n):
        r = np.full(len(q), I["white"])
        b = (n3(q, 4, 3) - 0.5) * 1.0 - 0.2
        front = n[:, 1] > 0.5
        b[front & (np.abs(q[:, 2] - 1.20) < 0.02)] -= 1.8
        hnd = front & (np.abs(q[:, 0] - 0.22) < 0.025) & ((np.abs(q[:, 2] - 1.38) < 0.10) | (np.abs(q[:, 2] - 0.98) < 0.13))
        r[hnd], b[hnd] = I["metal"], -1
        rust = (q[:, 2] < 0.24) & (n3(q, 8, 5) > 0.5)
        r[rust], b[rust] = I["rust"], 0
        return r, b
    spec = dict(size=(0.68, 0.68), height=1.7, sight=False)
    body = moved(box((0.66, 0.66, 1.68), 0.03), (0, 0, 0.85))
    if not is_open:
        return dict(parts=[tile_part(body, m)], **spec)
    holes = [(-0.28, 0.28, 0.14, 1.16), (-0.28, 0.28, 1.25, 1.62)]
    racks = union(*[moved(box((0.56, 0.46, 0.02)), (0, -0.02, z)) for z in (0.45, 0.72, 0.98)])
    left = union(moved(cylinder(0.05, 0.16, 0.01), (-0.12, 0.05, 0.54)), moved(box((0.20, 0.14, 0.08), 0.01), (0.08, 0.05, 0.77)))
    doors = union(leaf("x", 0.66, -0.33, 0.66, 0.06, 1.18, 0.07), leaf("x", 0.66, -0.33, 0.66, 1.22, 1.69, 0.07))
    return dict(parts=[tile_part(hollow(body, 0.66, holes), inside(m, 0.66, holes, "white", -1.5)), tile_part(racks, mat("metal", 0.2, 4, bias=-0.4)),
                       tile_part(left, mat("ornament", 0.4, 5, bias=-0.4)), tile_part(doors, mat("white", 0.6, 6, bias=-0.1))], **spec)


def bed(axis):
    lng, wid = 2.0, 0.95
    frame = union(moved(box((lng, wid, 0.16)), (0, 0, 0.30)), *[moved(box((0.07, wid, h)), (x, 0, h / 2)) for x, h in ((-lng / 2, 0.82), (lng / 2, 0.55))])
    mattress = moved(box((lng - 0.1, wid - 0.06, 0.18), 0.05), (0, 0, 0.46))
    pillow = moved(ellipsoid((0.22, 0.34, 0.10)), (-lng / 2 + 0.32, 0, 0.58))
    blanket = moved(box((1.25, wid + 0.02, 0.20), 0.05), (0.30, 0, 0.475))

    def quilt(q, n):
        chk = (np.floor(q[:, 0] * 5) + np.floor(q[:, 1] * 5)) % 2
        return np.where(chk > 0, I["blood"], I["deel"]), (n3(q, 5, 3) - 0.5) * 1.0 + 0.5
    return dict(parts=[_axis_part(axis, frame, mat("wood", 0.7, 2)), _axis_part(axis, mattress, mat("plaster", 0.6, 3)), _axis_part(axis, pillow, mat("white", 0.3, 4)), _axis_part(axis, blanket, quilt)],
                size=(lng, wid) if axis == "x" else (wid, lng), slice=axis, height=0.8, sight=False)


def table():
    top = moved(box((1.05, 0.75, 0.05), 0.01), (0, 0, 0.72))
    legs = union(*[moved(box((0.06, 0.06, 0.70)), (x * 0.45, y * 0.31, 0.35)) for x in (-1, 1) for y in (-1, 1)])
    stuff = union(moved(cylinder(0.10, 0.09, 0.01), (0.2, 0.05, 0.79)), moved(cylinder(0.045, 0.24, 0.01), (-0.2, -0.1, 0.86)))
    return dict(parts=[tile_part(top, mat("wood", 0.7, 3, bias=0.4)), tile_part(legs, mat("wood", 0.5, 4, bias=-0.4)), tile_part(stuff, mat("ornament", 0.5, 5, bias=0.4))], size=(1.05, 0.75), height=0.75, sight=False)


def cabinet(axis, is_open=False):
    """Orange-lacquered painted chest (avdar)."""
    lng, dep, h = 1.20, 0.50, 0.78

    def m(q, n):
        r = np.full(len(q), I["orange"])
        b = (n3(q, 6, 3) - 0.5) * 0.7
        front = n[:, 1] > 0.5
        x, z = q[:, 0], q[:, 2]
        border = front & ((np.abs(np.abs(x) - 0.54) < 0.03) | (np.abs(z - 0.10) < 0.03) | (np.abs(z - 0.68) < 0.03))
        r[border], b[border] = I["sash"], 0.4
        d = np.abs(np.abs(x) - 0.27) + np.abs(z - 0.39) * 1.1
        orn = front & (((d < 0.21) & (d > 0.14)) | (d < 0.06))
        r[orn], b[orn] = I["ornament"], 0.7
        return r, b
    pics = union(moved(box((0.24, 0.05, 0.30)), (-0.25, -0.1, h + 0.15)), moved(box((0.18, 0.05, 0.22)), (0.18, -0.1, h + 0.11)))
    body, doors = moved(box((lng, dep, h), 0.02), (0, 0, h / 2)), []
    if is_open:
        holes = [(-0.51, 0.51, 0.13, 0.65)]
        doors = [_front(axis, union(leaf(axis, dep, -0.54, 0.53, 0.11, 0.67), leaf(axis, dep, 0.54, -0.53, 0.11, 0.67)), mat("orange", 0.7, 9, bias=-0.5)),
                 _front(axis, union(moved(box((0.36, 0.30, 0.14), 0.03), (-0.26, 0, 0.21)), moved(box((0.30, 0.28, 0.09), 0.03), (-0.24, 0, 0.32))), mat("felt", 0.7, 5, bias=-0.7))]
        body, m = hollow(body, dep, holes), inside(m, dep, holes)
    return dict(parts=doors + [_front(axis, body, m), _front(axis, pics, mat("sash", 0.8, 4, bias=-0.6))],
                size=(lng, dep) if axis == "x" else (dep, lng), slice=axis, height=0.8, sight=False)


def kitchen_cabinet(axis, is_open=False):
    """Low unit with a sink; stands under windows."""
    lng, dep, h = 1.22, 0.54, 0.86

    def m(q, n):
        r = np.full(len(q), I["ornament"])
        b = (n3(q, 6, 5) - 0.5) * 0.8 - 0.1
        front, x, z = n[:, 1] > 0.5, q[:, 0], q[:, 2]
        gaps = front & (z > 0.10) & ((np.abs(np.abs(x) - 0.20) < 0.018) | (np.abs(z - 0.64) < 0.016))
        b[gaps] -= 1.7
        knob = front & (((np.abs(np.abs(x) - 0.27) < 0.022) & (np.abs(z - 0.50) < 0.05)) | ((np.abs(x) < 0.05) & (np.abs(z - 0.72) < 0.018)))
        r[knob], b[knob] = I["metal"], 1.4
        r[z < 0.08], b[z < 0.08] = I["dark"], 0.2
        return r, b
    top = cut(moved(box((lng + 0.05, dep + 0.05, 0.05), 0.01), (0, 0, h + 0.02)), moved(box((0.42, 0.32, 0.2), 0.03), (0.28, 0.02, h + 0.10)))
    tap = union(limb((0.28, -0.20, h), (0.28, -0.20, h + 0.24), 0.022), limb((0.28, -0.20, h + 0.24), (0.28, -0.06, h + 0.22), 0.02))
    things = union(moved(cylinder(0.11, 0.12, 0.01), (-0.34, -0.04, h + 0.10)), moved(box((0.10, 0.10, 0.20), 0.01), (-0.10, -0.12, h + 0.14)))
    body, doors = moved(box((lng, dep, h), 0.01), (0, 0, h / 2)), []
    if is_open:
        holes = [(-0.57, -0.23, 0.13, 0.62), (0.23, 0.57, 0.13, 0.62)]
        doors = [_front(axis, union(leaf(axis, dep, -0.60, 0.38, 0.11, 0.63), leaf(axis, dep, 0.60, -0.38, 0.11, 0.63)), mat("ornament", 0.6, 6, bias=0.5)),
                 _front(axis, drawer(dep, -0.18, 0.18, 0.66, 0.80, 0.24), drawn(m, dep, 0.24)),
                 _front(axis, union(moved(cylinder(0.09, 0.15, 0.02), (-0.40, 0.02, 0.21)), moved(cylinder(0.06, 0.22, 0.01), (0.42, 0.04, 0.24))), mat("metal", 0.4, 8, bias=-0.3))]
        body, m = hollow(body, dep, holes), inside(m, dep, holes)
    return dict(parts=doors + [_front(axis, body, m), _front(axis, top, mat("metal", 0.4, 4, bias=0.5)),
                       _front(axis, tap, mat("metal", 0.2, 4, bias=1.0)), _front(axis, things, mat("red", 0.6, 7, bias=0.4))],
                size=(lng, dep) if axis == "x" else (dep, lng), slice=axis, height=0.9, sight=False)


def wardrobe(axis, is_open=False):
    lng, dep, h = 1.18, 0.56, 1.92

    def m(q, n):
        r = np.full(len(q), I["wood"])
        x, z = q[:, 0], q[:, 2]
        b = (noise.value(x * 4 + 9, z * 0.7 + 4, 6, 32, 7) - 0.5) * 1.2 + 0.1
        front = n[:, 1] > 0.5
        b[front & ((np.abs(x) < 0.018) | (np.abs(z - 0.34) < 0.016))] -= 1.8
        panel = front & (z > 0.44) & (z < 1.80) & (np.abs(np.abs(x) - 0.30) < 0.20)
        edge = panel & ~((z > 0.50) & (z < 1.74) & (np.abs(np.abs(x) - 0.30) < 0.155))
        b[edge] -= 0.9
        knob = front & (np.abs(np.abs(x) - 0.07) < 0.024) & (np.abs(z - 1.05) < 0.07)
        r[knob], b[knob] = I["sash"], 0.8
        return r, b
    trim = union(moved(box((lng + 0.08, dep + 0.06, 0.06), 0.01), (0, 0, h + 0.02)), moved(box((lng + 0.03, dep + 0.03, 0.09)), (0, 0, 0.045)))
    case = union(moved(box((0.56, 0.32, 0.20), 0.03), (-0.18, 0, h + 0.15)))
    body, doors = moved(box((lng, dep, h), 0.01), (0, 0, h / 2)), []
    if is_open:
        holes = [(-0.54, 0.54, 0.37, 1.85)]
        hung = union(*[moved(box((0.09, 0.34, z), 0.03), (x, 0.0, 1.68 - z / 2)) for x, z in ((-0.40, 0.92), (-0.27, 0.70), (0.02, 0.86), (0.36, 0.60))])
        doors = [_front(axis, union(leaf(axis, dep, -0.58, 0.57, 0.35, 1.87), leaf(axis, dep, 0.58, -0.57, 0.35, 1.87)), mat("wood", 0.7, 9, bias=0.5)),
                 _front(axis, union(limb((-0.55, 0, 1.72), (0.55, 0, 1.72), 0.018), *[limb((x, 0, 1.74), (x, 0, 1.66), 0.012) for x in (-0.14, 0.18, 0.27)]), mat("metal", 0.2, 5, bias=-0.2)),
                 _front(axis, hung, mat("jeans", 0.9, 8, bias=-0.3)), _front(axis, drawer(dep, -0.54, 0.54, 0.12, 0.33, 0.16), drawn(m, dep, 0.16))]
        body, m = hollow(body, dep, holes), inside(m, dep, holes)
    return dict(parts=doors + [_front(axis, body, m), _front(axis, trim, mat("wood", 0.5, 4, bias=-0.7)), _front(axis, case, mat("pack", 0.8, 6))],
                size=(lng, dep) if axis == "x" else (dep, lng), slice=axis, height=1.95, sight=True)


def medical_cabinet(axis, is_open=False):
    """White steel cabinet with glass doors. The sign is a green cross: the red one is
    a protected emblem."""
    lng, dep, h = 0.78, 0.42, 1.62

    def m(q, n):
        r = np.full(len(q), I["white"])
        x, z = q[:, 0], q[:, 2]
        b = (n3(q, 5, 3) - 0.5) * 0.7 + 0.1
        front = n[:, 1] > 0.5
        glass = front & (np.abs(np.abs(x) - 0.18) < 0.135) & (z > 0.66) & (z < 1.46)
        r[glass], b[glass] = I["glass"], -0.3
        shelf_line = glass & (np.abs(((z - 0.66) % 0.27) - 0.02) < 0.022)
        r[shelf_line], b[shelf_line] = I["white"], -0.6
        jars = glass & ~shelf_line & (((z - 0.66) % 0.27) < 0.16) & (noise.cells(np.floor(x * 16) / 16 + 9, np.floor((z - 0.66) / 0.27) + 5, 16, 64, 9) > 0.45)
        r[jars], b[jars] = I["rust"], 0.6
        cross = front & (((np.abs(x) < 0.045) & (np.abs(z - 0.36) < 0.15)) | ((np.abs(z - 0.36) < 0.045) & (np.abs(x) < 0.15)))
        r[cross], b[cross] = I["green"], 0.6
        b[front & (np.abs(x) < 0.014) & (z > 0.60)] -= 1.6
        b[front & (np.abs(z - 0.60) < 0.014)] -= 1.6
        r[z < 0.07], b[z < 0.07] = I["dark"], 0.2
        return r, b
    body, doors = moved(box((lng, dep, h), 0.015), (0, 0, h / 2)), []
    if is_open:
        holes = [(-0.35, 0.35, 0.64, 1.54)]
        jars = union(*[moved(cylinder(0.035, 0.12, 0.01), (x, 0.05, z)) for x, z in ((-0.26, 0.72), (-0.10, 0.72), (0.20, 1.00), (-0.20, 1.28), (0.08, 1.28))])

        def pane(q, n):
            r, b = np.full(len(q), I["white"]), np.full(len(q), 0.2)
            glass = (np.abs(q[:, 2] - 1.06) < 0.38) & (np.abs(q[:, 1] - dep / 2 - 0.18) < 0.13)
            r[glass], b[glass] = I["glass"], 0.2
            return r, b
        doors = [_front(axis, union(leaf(axis, dep, -0.38, 0.37, 0.61, 1.56), leaf(axis, dep, 0.38, -0.37, 0.61, 1.56)), pane),
                 _front(axis, union(*[moved(box((0.70, 0.30, 0.02)), (0, 0, z)) for z in (0.93, 1.21)]), mat("white", 0.3, 4, bias=-0.5)), _front(axis, jars, mat("rust", 0.4, 5, bias=0.3))]
        body, m = hollow(body, dep, holes), inside(m, dep, holes, "white", -1.7)
    return dict(parts=doors + [_front(axis, body, m)], size=(lng, dep) if axis == "x" else (dep, lng), slice=axis, height=1.6, sight=False)


def item_pile():
    """Stands for anything lying on the ground."""
    sack = union(moved(ellipsoid((0.23, 0.20, 0.15)), (-0.04, 0.0, 0.11)), moved(ellipsoid((0.07, 0.07, 0.09)), (0.02, -0.06, 0.26)), k=0.05)
    can_ = moved(cylinder(0.065, 0.16, 0.01), (0.24, 0.10, 0.08))
    stick = limb((-0.34, 0.20, 0.03), (0.16, 0.30, 0.05), 0.028)
    return dict(parts=[tile_part(sack, mat("pack", 0.8, 3, bias=0.3)), tile_part(can_, mat("red", 0.4, 4, bias=0.8)), tile_part(stick, mat("metal", 0.4, 5, bias=0.8))],
                size=(0.5, 0.5), height=0.3, sight=False)


def stove():
    body = moved(box((0.62, 0.46, 0.50), 0.03), (0, 0, 0.40))
    pipe = moved(cylinder(0.065, 1.7), (-0.18, 0, 1.45))
    legs = union(*[moved(box((0.05, 0.05, 0.16)), (x * 0.26, y * 0.18, 0.08)) for x in (-1, 1) for y in (-1, 1)])

    def m(q, n):
        r = np.full(len(q), I["dark"])
        b = (n3(q, 6, 3) - 0.5) * 1.0 + 0.9
        door = (n[:, 1] > 0.5) & (np.abs(q[:, 0] - 0.06) < 0.14) & (np.abs(q[:, 2] - 0.40) < 0.12)
        r[door], b[door] = I["rust"], 0.4
        return r, b
    return dict(parts=[tile_part(body, m), tile_part(pipe, mat("metal", 0.7, 4, bias=-0.7)), tile_part(legs, "dark")], size=(0.65, 0.5), height=0.7, sight=False)


def ger_stove():
    """Sheet-metal box on short legs. The pipe leaves through the crown of the roof."""
    body = moved(box((0.58, 0.44, 0.42), 0.02), (0, 0, 0.34))
    top = moved(box((0.64, 0.50, 0.03)), (0, 0, 0.56))
    pipe = moved(cylinder(0.06, 1.95), (0, -0.13, 1.54))
    pot = union(moved(cylinder(0.17, 0.12, 0.02), (0.02, 0.10, 0.64)), moved(ellipsoid((0.17, 0.17, 0.05)), (0.02, 0.10, 0.70)))
    legs = union(*[moved(box((0.05, 0.05, 0.14)), (x * 0.24, y * 0.17, 0.07)) for x in (-1, 1) for y in (-1, 1)])

    def m(q, n):
        r = np.full(len(q), I["rust"])
        b = (n3(q, 6, 3) - 0.5) * 1.3 - 0.6
        hatch = (n[:, 1] > 0.5) & (np.abs(q[:, 0]) < 0.15) & (np.abs(q[:, 2] - 0.34) < 0.12)
        r[hatch], b[hatch] = I["dark"], 0.9
        seam = (np.abs(np.abs(q[:, 0]) - 0.26) < 0.015) & ~hatch
        b[seam] -= 1.0
        return r, b
    return dict(parts=[tile_part(body, m), tile_part(top, mat("dark", 0.5, 4, bias=0.9)), tile_part(pipe, mat("metal", 0.7, 4, bias=-0.5)), tile_part(pot, mat("metal", 0.4, 6, bias=0.9)), tile_part(legs, "dark")],
                size=(0.62, 0.48), height=0.7, sight=False)


def fireplace():
    """Brick stove with an open hearth, as in the houses at the edge of the city."""
    block = cut(moved(box((1.20, 0.60, 1.20), 0.01), (0, 0, 0.60)), moved(box((0.56, 0.60, 0.50)), (0, 0.18, 0.39)))
    shelf = moved(box((1.30, 0.70, 0.07), 0.01), (0, 0, 1.23))
    chimney = moved(box((0.42, 0.36, 1.30)), (0, -0.10, 1.90))

    def bricks(q, n):
        r = np.full(len(q), I["brick"])
        k = np.where(np.abs(n[:, 1]) > 0.5, q[:, 0], q[:, 1])
        row = np.floor(q[:, 2] * 9.5)
        col = k * 4.6 + (row % 2) * 0.5
        b = (noise.cells(np.floor(col) / 7 + 9.01, row / 7 + 9.01, 7, 64, 4) - 0.5) * 1.5 + 0.2
        joint = ((q[:, 2] * 9.5) % 1 < 0.20) | (col % 1 < 0.12)
        r[joint], b[joint] = I["concrete"], -0.4
        soot = (q[:, 2] > 0.62) & (np.abs(q[:, 0]) < 0.30) & (n[:, 1] > 0.5) & (n3(q, 6, 5) + (0.95 - q[:, 2]) > 0.62)
        b[soot] -= 1.4
        inside = (np.abs(q[:, 0]) < 0.285) & (q[:, 1] < 0.28) & (q[:, 2] > 0.13) & (q[:, 2] < 0.645)
        r[inside], b[inside] = I["dark"], -0.6
        return r, b
    grate = union(*[limb((-0.24 + i * 0.12, 0.24, 0.20), (-0.24 + i * 0.12, 0.24, 0.34), 0.012) for i in range(5)], limb((-0.27, 0.24, 0.32), (0.27, 0.24, 0.32), 0.014))
    logs = union(limb((-0.18, 0.10, 0.20), (0.16, 0.14, 0.22), 0.05), limb((-0.12, 0.16, 0.28), (0.18, 0.08, 0.27), 0.045))
    return dict(parts=[tile_part(block, bricks), tile_part(shelf, mat("concrete", 0.7, 3, bias=0.3)), tile_part(chimney, bricks), tile_part(grate, mat("metal", 0.3, 4)), tile_part(logs, mat("wood", 0.8, 5, bias=-0.4))],
                size=(1.20, 0.60), slice="x", height=1.3, sight=False)


def fire_barrel():
    """A drum with holes punched into it, for burning whatever there is."""
    shell = cut(moved(cylinder(0.30, 0.86, 0.01), (0, 0, 0.43)), moved(cylinder(0.265, 0.60), (0, 0, 0.75)))

    def m(q, n):
        r = np.full(len(q), I["rust"])
        b = (n3(q, 6, 4) - 0.5) * 1.6 - 0.4
        ang = np.arctan2(q[:, 1], q[:, 0])
        inside = np.hypot(q[:, 0], q[:, 1]) < 0.28
        r[inside], b[inside] = I["dark"], -0.4
        holes = ~inside & (np.hypot(((ang * 2.2) % 1 - 0.5) * 0.45, q[:, 2] - 0.20) < 0.055)
        r[holes], b[holes] = I["dark"], -1.5
        b[~inside & ((np.abs(q[:, 2] - 0.32) < 0.025) | (np.abs(q[:, 2] - 0.58) < 0.025))] += 1.0
        b[~inside & (q[:, 2] > 0.70)] -= 0.9
        return r, b
    coals = moved(cylinder(0.26, 0.04), (0, 0, 0.62))
    return dict(parts=[tile_part(shell, m), tile_part(coals, mat("dark", 1.6, 5, bias=0.3))], circle=0.32, height=0.9, sight=False)


# --- wall-mounted: origin is the tile's top vertex ("n") or left vertex ("w") ----------------------------------
def door_leaf(axis, style, state):
    """`state`: closed, damaged, half (on its way), open or broken (rubble on the floor)."""
    s0 = (TILE - DOOR_W) / 2 + 0.07
    w, h, t = DOOR_W - 0.14, {"ger": 1.42, "gate": FENCE_H - 0.10}.get(style, DOOR_H - 0.08), 0.05
    name = {"wood": "wood", "steel": "blue", "ger": "orange", "gate": "greywood"}[style]
    if state == "broken":
        light = style != "steel"
        rng = np.random.default_rng(4 if light else 5)
        pieces = []
        for i in range(7 if light else 3):
            size = (rng.uniform(0.35, 0.75), rng.uniform(0.07, 0.16), 0.035) if light else (rng.uniform(0.5, 0.8), rng.uniform(0.35, 0.55), 0.04)
            turn = yaw_basis(rng.uniform(0, 180))
            at = np.array([s0 + w / 2 + rng.uniform(-0.22, 0.22), rng.uniform(-0.75, 0.05), 0.03 + 0.02 * i])
            pieces.append(lambda q, size=size, turn=turn, at=at: box(size)((q - at) @ turn.T))
        return wall_prop([(union(*pieces), mat(name, 1.2, 5, bias=0.3))], axis)
    if state == "open":                             # swung inwards, hinged on the left jamb
        shape = moved(box((t, w, h)), (s0 + t / 2, -THICK / 2 - w / 2, h / 2))
        along = lambda q: -(q[:, 1] + THICK / 2)
        face = lambda n: np.abs(n[:, 0]) > 0.5
    elif state == "half":
        ahead, across = np.array([0.7071, -0.7071, 0.0]), np.array([0.7071, 0.7071, 0.0])
        hinge = np.array([s0, -THICK / 2, 0.0])
        shape = lambda q: box((w, t, h))(np.stack([(q - hinge) @ ahead - w / 2, (q - hinge) @ across, q[:, 2] - h / 2], -1))
        along = lambda q: (q - hinge) @ ahead
        face = lambda n: np.abs(n @ across) > 0.5
    else:
        shape = moved(box((w, t, h)), (s0 + w / 2, -THICK / 2, h / 2))
        along = lambda q: q[:, 0] - s0
        face = lambda n: np.abs(n[:, 1]) > 0.5

    def m(q, n):
        a, z, f = along(q), q[:, 2], face(n)
        r = np.full(len(q), I[name])
        b = (noise.value(a * 3 + 4, z * 0.7 + 4, 6, 32, 5) - 0.5) * 1.1 + 0.3
        if style == "wood":
            p = f & (np.abs(a - w / 2) < w / 2 - 0.14) & ((np.abs(z - 0.55) < 0.34) | (np.abs(z - 1.42) < 0.38))
            edge = p & ~((np.abs(a - w / 2) < w / 2 - 0.19) & ((np.abs(z - 0.55) < 0.29) | (np.abs(z - 1.42) < 0.33)))
            b[edge] -= 1.3
        elif style == "ger":
            c = np.abs(a - w / 2)
            panel = f & (np.abs(c - 0.20) < 0.12) & (np.abs(z - 0.36) < 0.22)
            r[panel], b[panel] = I["ornament"], 0.1
            d = np.abs(c - 0.20) + np.abs(z - 0.92)
            knot = f & (d < 0.15) & (d > 0.06)
            r[knot], b[knot] = I["sash"], 0.4
            b[f & (c < 0.018)] -= 1.6
        elif style == "gate":
            b[f & (((a * 6.2) % 1) < 0.16)] -= 1.6
            brace = f & ((np.abs(z - 0.28) < 0.06) | (np.abs(z - 1.20) < 0.06) | (np.abs(z - 0.28 - (a - 0.06) * 1.12) < 0.07) & (z < 1.2))
            r[brace], b[brace] = I["wood"], 0.7
        else:
            rust = n3(q, 7, 3) > 0.66
            r[rust], b[rust] = I["rust"], 0.2
            b[f & ((np.abs(z - 0.25) < 0.02) | (np.abs(z - 1.75) < 0.02))] -= 1.2
        knob = f & (np.abs(a - w + 0.10) < 0.035) & (np.abs(z - 1.0) < 0.05)
        r[knob], b[knob] = I["sash"], 0.8
        if state == "damaged":
            ragged = noise.value(a * 5 + 3, z * 5 + 3, 6, 64, 9) * 0.16
            hole = f & (np.hypot((a - w * 0.55) * 1.2, z - 1.34) < 0.12 + ragged)
            rim = f & ~hole & (np.hypot((a - w * 0.55) * 1.2, z - 1.34) < 0.19 + ragged)
            crack = f & (np.abs(a - w * 0.45 - 0.10 * np.sin(z * 9) - 0.12 * (z - 1.0)) < 0.020) & (z > 0.3)
            b[rim] += -1.6 if style == "steel" else 1.4
            b[crack] -= 2.4
            r[hole], b[hole] = I["dark"], -2.0
        return r, b
    return wall_prop([(shape, m)], axis, slice_wall=True)


def door_boards(axis):
    """Planks that somebody nailed across a door from the outside. Low enough for a ger."""
    nailed = [limb((0.10, 0.03, z - lean), (TILE - 0.10, 0.03, z + lean), 0.075) for z, lean in ((0.38, 0.09), (0.84, -0.07), (1.26, 0.10))]
    return wall_prop([(lambda q: np.maximum(union(*nailed)(q), np.abs(q[:, 1] - 0.02) - 0.03), mat("pack", 0.9, 8, bias=0.6))], axis)


def balcony(axis, enclosed):
    w, d = TILE - 0.06, 0.85
    base = moved(box((w, d, 0.14)), (TILE / 2, d / 2, 0.40))
    front = union(moved(box((w, 0.06, 0.90)), (TILE / 2, d, 0.88)), moved(box((0.06, d, 0.90)), (0.03, d / 2, 0.88)), moved(box((0.06, d, 0.90)), (TILE - 0.03, d / 2, 0.88)))

    def m(q, n):
        r, b = mat("concrete", 1.1, 3, snow_top=0.55, bias=0.1)(q, n)
        k = np.where(np.abs(n[:, 1]) > 0.5, q[:, 0], q[:, 1])
        b[(((k * 5.5) % 1) < 0.18) & (n[:, 2] < 0.5)] -= 0.8
        return r, b
    items = [(base, "concrete"), (front, m)]
    if enclosed:
        glz = union(moved(box((w, 0.04, 0.95)), (TILE / 2, d, 1.80)), moved(box((0.04, d, 0.95)), (0.03, d / 2, 1.80)), moved(box((0.04, d, 0.95)), (TILE - 0.03, d / 2, 1.80)))

        def g(q, n):
            k = np.where(np.abs(n[:, 1]) > 0.5, q[:, 0], q[:, 1])
            fr = ((k * 2.2) % 1 < 0.12) | (np.abs(q[:, 2] - 1.36) < 0.05) | (np.abs(q[:, 2] - 2.24) < 0.05)
            return np.where(fr, I["white"], I["glass"]), np.where(fr, -0.4, -0.6 + (n3(q, 4, 3) > 0.6) * 0.8)
        items += [(glz, g), (moved(box((w + 0.08, d + 0.08, 0.06)), (TILE / 2, d / 2, 2.31)), mat("metal", 0.6, 3, snow_top=0.9))]
    else:
        laundry = union(moved(box((0.36, 0.02, 0.46)), (0.45, d - 0.12, 1.50)), moved(box((0.28, 0.02, 0.36)), (0.92, d - 0.12, 1.55)))
        items += [(laundry, mat("deel", 0.7, 3, bias=0.4)), (moved(box((w, 0.015, 0.015)), (TILE / 2, d - 0.12, 1.74)), "dark")]
    return wall_prop(items, axis)


def sign(axis, text, tiles, ground, ink, size=16, height=0.72, z=2.18):
    """Shop sign: one font pixel is exactly one screen pixel on the slanted wall."""
    mask = text_mask(text, size)
    w = tiles * TILE - 0.2
    cols, rows = 32 / np.sqrt(2), 32 * np.cos(np.radians(30))

    def m(q, n):
        px = np.floor((q[:, 0] - 0.1 - w / 2) * cols + mask.shape[1] / 2).astype(int)
        py = np.floor((z + height / 2 - q[:, 2]) * rows + mask.shape[0] / 2).astype(int)
        ok = (px >= 0) & (px < mask.shape[1]) & (py >= 0) & (py < mask.shape[0]) & (n[:, 1] > 0.5)
        t = np.zeros(len(q), bool)
        t[ok] = mask[py[ok], px[ok]]
        r, b = np.full(len(q), I[ground]), (n3(q, 4, 5) - 0.5) * 1.0 - 0.3
        s = n[:, 2] > 0.5
        r[s], b[s] = I["snow"], 0.2
        r[t], b[t] = I[ink], 0.8
        return r, b
    return wall_prop([(moved(box((w, 0.10, height), 0.01), (0.1 + w / 2, 0.05, z + height / 2)), m)], axis, tiles=tiles)


def entrance_canopy(axis):
    slab = moved(box((TILE + 0.5, 1.15, 0.12)), (TILE / 2, 0.57, 2.28))
    posts = union(*[moved(box((0.08, 0.08, 2.25)), (x, 1.05, 1.12)) for x in (-0.12, TILE + 0.12)])
    return wall_prop([(slab, mat("concrete", 0.8, 3, snow_top=0.95)), (posts, mat("metal", 0.6, 4))], axis)


def with_stripped(name, make):
    """The same thing after everything of use has been taken off it, see Salvage. It keeps its shadow."""
    return {name + "_stripped": lambda: make() | {"no_shadow": True}}


CATALOGUE = {
    "ger_a": lambda: ger("y"), "ger_b": lambda: ger("x"), "ger_back": ger_back, "ger_front_a": lambda: ger_front("y"), "ger_front_b": lambda: ger_front("x"), "ger_floor": ger_floor,
    **with_open("car_blue_x", lambda o: hatchback("x", "blue", 2, is_open=o)), **with_open("car_blue_y", lambda o: hatchback("y", "blue", 2, is_open=o)),
    **with_open("car_white_x", lambda o: hatchback("x", "white", 4, is_open=o)), **with_open("car_white_y", lambda o: hatchback("y", "white", 4, is_open=o)),
    **with_open("car_wreck_x", lambda o: hatchback("x", "dark", 6, True, o)), **with_open("car_red_y", lambda o: hatchback("y", "red", 8, is_open=o)),
    **with_open("van_x", lambda o: van("x", is_open=o)), **with_open("van_y", lambda o: van("y", "green", 9, o)),
    **with_stripped("car_blue_x", lambda: hatchback("x", "blue", 2, stripped=True)), **with_stripped("car_blue_y", lambda: hatchback("y", "blue", 2, stripped=True)),
    **with_stripped("car_white_x", lambda: hatchback("x", "white", 4, stripped=True)), **with_stripped("car_white_y", lambda: hatchback("y", "white", 4, stripped=True)),
    **with_stripped("car_wreck_x", lambda: hatchback("x", "dark", 6, True, stripped=True)), **with_stripped("car_red_y", lambda: hatchback("y", "red", 8, stripped=True)),
    **with_stripped("van_x", lambda: van("x", stripped=True)), **with_stripped("van_y", lambda: van("y", "green", 9, stripped=True)), **with_stripped("barrel", barrel_cut),
    "pine_a": lambda: pine(1, 4.4), "pine_b": lambda: pine(5, 3.5), "tree_a": lambda: bare_tree(3, 3.9), "tree_b": lambda: bare_tree(11, 3.3),
    "street_lamp": street_lamp, "utility_pole": utility_pole, **with_open("dumpster", dumpster), "bench": bench, "swing_set": swing_set,
    "crates": crates, "supply_crate": supply_crate, "branches": branches, "barrel": barrel, "woodpile": woodpile, **with_open("outhouse", outhouse), "road_block": road_block,
    "shelf_x": lambda: shelf("x"), "shelf_y": lambda: shelf("y"), "counter_x": lambda: counter("x"), "counter_y": lambda: counter("y"),
    **with_open("fridge", fridge), "bed_x": lambda: bed("x"), "bed_y": lambda: bed("y"), "table": table,
    **with_open("cabinet_x", lambda o: cabinet("x", o)), **with_open("cabinet_y", lambda o: cabinet("y", o)), "stove": stove, "ger_stove": ger_stove, "fireplace": fireplace, "fire_barrel": fire_barrel,
    **with_open("kitchen_cabinet_x", lambda o: kitchen_cabinet("x", o)), **with_open("wardrobe_x", lambda o: wardrobe("x", o)), **with_open("wardrobe_y", lambda o: wardrobe("y", o)),
    **with_open("medical_cabinet_x", lambda o: medical_cabinet("x", o)), "item_pile": item_pile,
    "sign_shop": lambda: sign("n", "ДЭЛГҮҮР", 4, "red", "white"),
    "sign_bread": lambda: sign("w", "ХҮНС 24", 3, "ornament", "white"),
    "sign_block": lambda: sign("w", "14-р БАЙР", 3, "ornament", "white", 8, 0.42, 1.95),
    "sign_clinic": lambda: sign("n", "ЭМНЭЛЭГ", 4, "white", "red"),
    "sign_warehouse": lambda: sign("n", "АГУУЛАХ", 4, "metal", "white"),
    "canopy_n": lambda: entrance_canopy("n"),
}
for _a in ("n", "w"):
    CATALOGUE[f"door_{_a}_boards"] = lambda a=_a: door_boards(a)
    for _e in (0, 1):
        CATALOGUE[f"balcony_{'glazed' if _e else 'open'}_{_a}"] = lambda a=_a, e=_e: balcony(a, bool(e))
    for _s in ("wood", "steel", "ger", "gate"):
        for _o in ("closed", "half", "open", "damaged", "broken"):
            CATALOGUE[f"door_{_s}_{_a}_{_o}"] = lambda a=_a, s=_s, o=_o: door_leaf(a, s, o)
CATALOGUE.update(props_homes.CATALOGUE)
CATALOGUE.update(props_street.CATALOGUE)
CATALOGUE.update(props_family.CATALOGUE)
CATALOGUE.update(props_fine.CATALOGUE)
CATALOGUE.update(props_block.CATALOGUE)
CATALOGUE.update(props_winter.CATALOGUE)
CATALOGUE.update(props_base.CATALOGUE)


def make(args):
    name, out = args
    spec = CATALOGUE[name]()
    w, h, ox, oy, reach, steps = spec.get("canvas", (340, 340, 170, 230, 12.0, 110))
    res = render(spec["parts"], w, h, ox, oy, reach=reach, steps=steps, shadows=not spec.get("no_shadow"), outline=0.8,
                 clip_ground=not spec.get("wall"), ambient=0.42, diffuse=0.50)
    if spec.get("gaps"):                         # the last parts only stand in the way, something else draws them
        res.rgba[res.part >= len(spec["parts"]) - spec["gaps"]] = 0
    img = despeckle(res.image())
    meta = {k: spec[k] for k in ("size", "circle", "slice", "height", "sight", "fade", "wall", "slice_wall", "tiles", "solids") if k in spec}
    for suffix, im in (("", img), ("_shadow", res.shadow_image())):
        bb = im.getbbox()
        if bb is None:
            continue
        im.crop(bb).save(Path(out) / PICTURES / f"{name}{suffix}.png", optimize=True)
        meta["origin" + suffix] = [ox - bb[0], oy - bb[1]]
    return name, meta


def build_all(out: Path, only=None, pool=None):
    (out / PICTURES).mkdir(parents=True, exist_ok=True)
    path = out / "props.json"
    metas = json.loads(path.read_text()) if path.exists() and only else {}
    names = [n for n in CATALOGUE if not only or any(n.startswith(o) for o in only)]
    for name, meta in pool.imap(make, [(n, str(out)) for n in names]):
        metas[name] = meta
    path.write_text(json.dumps({k: metas[k] for k in CATALOGUE if k in metas}, indent=1) + "\n")
    print("props", len(names))


if __name__ == "__main__":
    with Pool() as pool:
        build_all(Path(sys.argv[1]), sys.argv[2:] or None, pool)
