"""Posed 3D characters rendered to 8-direction sprite sheets.

Sheet layout (the contract any replacement art must follow):
  one PNG per action, rows = directions E,SE,S,SW,W,NW,N,NE, columns = frames,
  64x64 cells, feet centred on pixel (32, 54).
"""
from __future__ import annotations

import functools
import json
import sys
from dataclasses import dataclass, field, replace
from multiprocessing import Pool
from pathlib import Path

import numpy as np
from PIL import Image

import noise
import palette as pal
import survivor_hands as hands
import survivor_moves as moves
import survivor_outfit as outfit
from atlas import pack
from render import Part, box, cut, despeckle, ellipsoid, limb, moved, render, union, yaw_basis

CELL, ORIGIN = 64, (32, 54)
DIRS = ["e", "se", "s", "sw", "w", "nw", "n", "ne"]
sin, cos, pi = np.sin, np.cos, np.pi


@dataclass
class Pose:
    lean: float = 0.05
    roll: float = 0.0
    twist: float = 0.0
    hips: tuple = (0.0, 0.0)          # left, right; + = forward
    knees: tuple = (0.06, 0.06)
    shoulders: tuple = (0.0, 0.0)
    elbows: tuple = (0.25, 0.25)
    spread: tuple = (0.16, 0.16)
    head_pitch: float = 0.0
    head_roll: float = 0.0
    lift: float = 0.0
    shift: float = 0.0
    fall: float = 0.0                 # 0 upright, 1 flat on the back
    extra: dict = field(default_factory=dict)


@dataclass(frozen=True)
class Rig:
    f: dict
    pelvis: np.ndarray
    chest: np.ndarray
    neck: np.ndarray
    head: np.ndarray
    torso_basis: np.ndarray
    head_basis: np.ndarray


def _rot(pitch, roll, yaw):
    cp, sp, cr, sr, cy, sy = cos(pitch), sin(pitch), cos(roll), sin(roll), cos(yaw), sin(yaw)
    p = np.array([[cp, 0, -sp], [0, 1, 0], [sp, 0, cp]])     # rows: fwd, right, up
    r = np.array([[1, 0, 0], [0, cr, sr], [0, -sr, cr]])
    y = np.array([[cy, sy, 0], [-sy, cy, 0], [0, 0, 1]])
    return r @ p @ y


def solve(p) -> Rig:
    """Forward kinematics in body space (x fwd, y right, z up); feet planted on z=0."""
    if isinstance(p, moves.Key):
        return Rig(**moves.joints(p, _rot))
    j = {}
    pelvis = np.array([p.shift, 0, 0.86])
    for s, side in ((-1, "l"), (1, "r")):
        i = 0 if s < 0 else 1
        hip = pelvis + [0, s * 0.095, 0]
        a, k = p.hips[i], p.knees[i]
        knee = hip + 0.42 * np.array([sin(a), 0, -cos(a)])
        ankle = knee + 0.38 * np.array([sin(a - k), 0, -cos(a - k)])
        toe_pitch = np.clip(a - k, -0.9, 0.5) * 0.7
        toe = ankle + 0.15 * np.array([cos(toe_pitch), 0, sin(toe_pitch)])
        j[f"hip_{side}"], j[f"knee_{side}"], j[f"ankle_{side}"], j[f"toe_{side}"] = hip, knee, ankle, toe
    tb = _rot(p.lean, p.roll, p.twist)
    chest = pelvis + 0.46 * tb[2]
    neck = pelvis + 0.60 * tb[2]
    for s, side in ((-1, "l"), (1, "r")):
        i = 0 if s < 0 else 1
        sh = chest + tb[1] * s * 0.215 + tb[2] * 0.04
        a, o, e = p.shoulders[i], p.spread[i], p.elbows[i]
        up = np.array([sin(a) * cos(o), s * sin(o), -cos(a) * cos(o)]) @ tb
        fo = np.array([sin(a + e) * cos(o * 0.4), s * sin(o * 0.4), -cos(a + e) * cos(o * 0.4)]) @ tb
        elbow = sh + 0.25 * up
        j[f"sh_{side}"], j[f"el_{side}"], j[f"ha_{side}"] = sh, elbow, elbow + 0.25 * fo
    hb = _rot(p.lean * 0.4 + p.head_pitch, p.roll * 0.5 + p.head_roll, p.twist * 0.3)
    head = neck + 0.135 * hb[2] + 0.015 * hb[0]
    low = min(j["ankle_l"][2], j["ankle_r"][2], j["toe_l"][2], j["toe_r"][2]) - 0.075
    dz = np.array([0, 0, -low + p.lift])
    out = {k: v + dz for k, v in j.items()}
    pelvis, chest, neck, head = pelvis + dz, chest + dz, neck + dz, head + dz
    if p.fall > 0:
        ang = p.fall * pi / 2
        m = np.array([[cos(ang), 0, -sin(ang)], [0, 1, 0], [sin(ang), 0, cos(ang)]])

        def tip(v):
            return m @ v + np.array([0.80, 0, 0.13]) * p.fall
        out = {k: tip(v) for k, v in out.items()}
        pelvis, chest, neck, head = tip(pelvis), tip(chest), tip(neck), tip(head)
        tb, hb = tb @ m.T, hb @ m.T
    return Rig(out, pelvis, chest, neck, head, tb, hb)


def _const(name, n):
    return np.full(n, pal.INDEX[name])


# --- outfits --------------------------------------------------------------------
def survivor(p) -> list[Part]:
    """In his own clothes, with nothing on his back. See survivor_outfit for the rest."""
    return [q for _, q in outfit.figure(solve(p), p.uses)]


def walker(p: Pose) -> list[Part]:
    """An elderly herder in a torn winter deel, sash still tied."""
    g = solve(p)
    j, tb, hb = g.f, g.torso_basis, g.head_basis

    def grime(q, seed):
        return noise.value(q[:, 1] * 2 + 7, q[:, 2] * 2 + 5, 6, 32, seed)

    def deel(q, n):
        r = _const("deel", len(q))
        b = np.where(grime(q, 3) > 0.62, -0.9, 0.1)
        hem = (n[:, 0] > 0.15) & (np.abs(q[:, 1] - 0.09 + (q[:, 2] - 0.25) * 0.35) < 0.02) & (q[:, 2] > 0.18)
        r[hem], b[hem] = pal.INDEX["sash"], -0.4                      # diagonal enger trim
        gore = (n[:, 0] > 0.0) & (grime(q, 11) > 0.66) & (q[:, 2] > 0.05)
        r[gore], b[gore] = pal.INDEX["blood"], 0.6
        return r, b

    def skirt(q, n):
        r = _const("deel", len(q))
        b = np.where(grime(q, 5) > 0.6, -0.8, 0.0)
        height = q[:, 2]
        if p.fall > 0:                                                 # lying: measure along the legs
            legs = (j["ankle_l"] + j["ankle_r"]) / 2 - g.pelvis
            height = 0.86 - 0.78 * ((q - g.pelvis) @ legs) / (legs @ legs)
        low = height < 0.40 + 0.05 * np.sin(q[:, 1] * 40)
        r[low], b[low] = pal.INDEX["dirt"], -0.6                       # frozen mud at the hem
        return r, b

    def face(q, n):
        r = _const("deadskin", len(q))
        b = np.where(grime(q, 9) > 0.6, -0.7, 0.35)
        fwd = q[:, 0] > 0.05
        eyes = fwd & (np.abs(np.abs(q[:, 1]) - 0.052) < 0.026) & (np.abs(q[:, 2] - 0.012) < 0.026)
        mouth = fwd & (np.abs(q[:, 1] + 0.01) < 0.045) & (np.abs(q[:, 2] + 0.075) < 0.022)
        hair = (q[:, 0] < 0.02) & (q[:, 2] > -0.06) | (q[:, 2] > 0.075 + 0.02 * np.sin(q[:, 1] * 60))
        r[hair], b[hair] = pal.INDEX["dark"], 0.8
        r[eyes], b[eyes] = pal.INDEX["dark"], -4
        r[mouth], b[mouth] = pal.INDEX["blood"], 0
        return r, b

    parts = [Part(ellipsoid((0.132, 0.130, 0.150)), face, g.head, hb)]
    torso = union(moved(ellipsoid((0.145, 0.205, 0.29)), (0, 0, 0.31)), moved(ellipsoid((0.14, 0.175, 0.17)), (0, 0, 0.06)), k=0.08)
    parts.append(Part(torso, deel, g.pelvis, tb))
    parts.append(Part(ellipsoid((0.10, 0.11, 0.055)), "deel", g.neck - tb[2] * 0.005, tb))
    parts.append(Part(union(ellipsoid((0.168, 0.196, 0.055))), "sash", g.pelvis + tb[2] * 0.085, tb))
    parts.append(Part(limb(g.pelvis + tb[2] * 0.07 + tb[0] * 0.13 + tb[1] * 0.12,
                           g.pelvis - np.array([0, 0, 0.20]) + tb[0] * 0.17 + tb[1] * 0.13, 0.026, 0.030), "sash"))
    legs = []
    for s in ("l", "r"):
        mid = j[f"knee_{s}"] + (j[f"ankle_{s}"] - j[f"knee_{s}"]) * 0.22
        legs.append(limb(j[f"hip_{s}"], mid, 0.120, 0.150))
    parts.append(Part(union(*legs, k=0.10), skirt))
    for s in ("l", "r"):
        torn = s == "r"
        parts.append(Part(limb(j[f"sh_{s}"], j[f"el_{s}"], 0.080, 0.070), "deel"))
        el, ha = j[f"el_{s}"], j[f"ha_{s}"]
        if torn:
            parts.append(Part(limb(el, ha, 0.048, 0.040), "deadskin"))
        else:
            parts.append(Part(limb(el, el + (ha - el) * 0.85, 0.072, 0.066), "deel"))
        parts.append(Part(moved(ellipsoid((0.052, 0.052, 0.060)), ha + (ha - el) * 0.18), "deadskin"))
        parts.append(Part(union(limb(j[f"knee_{s}"], j[f"ankle_{s}"], 0.070, 0.070), limb(j[f"ankle_{s}"], j[f"toe_{s}"], 0.074, 0.056)), "wood"))
    return parts


CHILD = 0.66                          # size of a seven-year-old next to the grown-up skeleton
CHILD_HEAD = 1.52                     # her head is as large as an adult's


def _shrunk(part: Part, size=CHILD) -> Part:
    """The same part, smaller, towards the ground between the feet. Its material does not notice."""
    mat = part.mat if not callable(part.mat) else (lambda q, n, m=part.mat: m(q / size, n))
    return replace(part, sdf=lambda q, f=part.sdf: f(q / size) * size, mat=mat, pos=part.pos * size)


def sister(p: Pose) -> list[Part]:
    """The little sister: knitted dress, felt boots, two braids with red ribbons.
    `extra` may hold what she is busy with: blanket, shawl (the same around her shoulders), book,
    toy, paper, bowl or broom."""
    g = solve(p)
    j, tb, hb = g.f, g.torso_basis, g.head_basis
    head = g.neck + (g.head - g.neck) * 1.42
    prop = p.extra.get("with", "")

    def knit(q, n):
        band = np.abs(q[:, 2] - 0.20) < 0.030
        collar = q[:, 2] > 0.52
        return np.where(band, pal.INDEX["red"], np.where(collar, pal.INDEX["white"], pal.INDEX["sash"])), np.where(band, 0.9, 0.35)

    def skirt(q, n):
        return _const("sash", len(q)), np.where(((np.arctan2(q[:, 1], q[:, 0] + 0.001) * 3.4) % 1) < 0.25, -0.6, 0.25)

    def face(q, n):
        r = _const("skin", len(q))
        b = np.full(len(q), 0.75)
        fwd = q[:, 0] > 0.05
        eyes = fwd & (np.abs(np.abs(q[:, 1]) - 0.054) < 0.017) & (np.abs(q[:, 2] + 0.004) < 0.026)
        cheeks = fwd & (np.abs(np.abs(q[:, 1]) - 0.078) < 0.026) & (np.abs(q[:, 2] + 0.052) < 0.020)
        parting = (np.abs(q[:, 1]) < 0.010) & (q[:, 2] > 0.06)
        hair = (q[:, 0] < 0.015) & (q[:, 2] > -0.10) | (q[:, 2] > 0.062)
        r[hair], b[hair] = pal.INDEX["dark"], np.where(parting, -0.8, 0.9)[hair]
        r[cheeks & ~hair], b[cheeks & ~hair] = pal.INDEX["red"], 1.4
        r[eyes & ~hair], b[eyes & ~hair] = pal.INDEX["dark"], -3 if not p.extra.get("asleep") else 1.5
        return r, b

    skull = ellipsoid((0.135, 0.138, 0.150))
    parts = [Part(lambda q: skull(q / CHILD_HEAD) * CHILD_HEAD, lambda q, n: face(q / CHILD_HEAD, n), head, hb)]
    for s in (-1, 1):
        root = head - hb[0] * 0.07 + hb[1] * s * 0.195 - hb[2] * 0.04
        end = root - hb[2] * 0.27 + hb[1] * s * 0.035 - hb[0] * 0.01 if p.fall < 0.5 else root - hb[2] * 0.02 + hb[1] * s * 0.16 + hb[0] * 0.02
        parts.append(Part(limb(root, end, 0.052, 0.036), "dark"))
        parts.append(Part(moved(ellipsoid((0.075, 0.070, 0.050)), root), "red"))
        parts.append(Part(moved(ellipsoid((0.046, 0.046, 0.034)), end), "red"))
    parts.append(Part(union(moved(ellipsoid((0.135, 0.175, 0.29)), (0, 0, 0.31)), moved(ellipsoid((0.145, 0.175, 0.17)), (0, 0, 0.06)), k=0.08), knit, g.pelvis, tb))
    hems = []
    for s in ("l", "r"):
        hems.append(limb(j[f"hip_{s}"], j[f"hip_{s}"] + (j[f"knee_{s}"] - j[f"hip_{s}"]) * 0.62, 0.135, 0.165))
        parts.append(Part(limb(j[f"sh_{s}"], j[f"el_{s}"], 0.080, 0.072), "sash"))
        el, ha = j[f"el_{s}"], j[f"ha_{s}"]
        parts.append(Part(limb(el, el + (ha - el) * 0.86, 0.072, 0.070), "sash"))
        parts.append(Part(moved(ellipsoid((0.066, 0.066, 0.068)), ha + (ha - el) * 0.14), "skin"))
        parts.append(Part(limb(j[f"knee_{s}"], j[f"ankle_{s}"], 0.084, 0.080), "jeans"))
        shaft = j[f"ankle_{s}"] + (j[f"knee_{s}"] - j[f"ankle_{s}"]) * 0.45
        parts.append(Part(union(limb(shaft, j[f"ankle_{s}"], 0.090, 0.088), limb(j[f"ankle_{s}"], j[f"toe_{s}"], 0.088, 0.070)), "felt"))
    parts.append(Part(union(*hems, k=0.10), skirt))
    hands = (j["ha_l"] + j["ha_r"]) / 2
    fwd = np.array([1.0, 0, 0])

    def patches(q, n, across=1):
        c = (np.floor(q[:, 0] * 5.5) + np.floor(q[:, across] * 5.5)) % 3
        return np.choose(c.astype(int), [pal.INDEX["red"], pal.INDEX["ornament"], pal.INDEX["straw"]]), np.full(len(q), 0.6)
    if prop == "blanket":
        lift = 0.03 * p.extra.get("breath", 0.0)
        parts.append(Part(moved(ellipsoid((0.98, 0.40, 0.25 + lift)), (0.30, 0, 0.09)), patches))
        parts.append(Part(moved(ellipsoid((0.24, 0.36, 0.10)), (-0.86, 0, 0.0)), "white"))
    elif prop == "shawl":
        # Hangs from the shoulders to the knees, or to the floor if she sits, and is open in front.
        low = p.extra.get("hem", -0.24)
        cape = union(moved(ellipsoid((0.235, 0.315, 0.21)), (0, 0, 0.43)), limb((-0.02, 0, 0.38), (-0.04, 0, low), 0.26, 0.285), k=0.06)
        opening = moved(box((0.40, 0.13, 1.6)), (0.28, 0, 0.0))
        parts.append(Part(cut(cape, opening), lambda q, n: patches(np.stack([q[:, 2] + 3, np.arctan2(q[:, 1], q[:, 0]) * 0.33 + 3, q[:, 2]], -1), n), g.pelvis, tb))
    elif prop == "book":
        open_book = union(*[lambda q, s=s: box((0.24, 0.19, 0.022))(np.stack([q[:, 0], q[:, 1] * 0.95 - s * 0.095 + 0 * q[:, 2], q[:, 2] - np.abs(q[:, 1]) * 0.30], -1)) for s in (-1, 1)])
        parts.append(Part(open_book, lambda q, n: (np.where(n[:, 2] > 0.3, pal.INDEX["white"], pal.INDEX["red"]), np.where(((q[:, 0] * 22) % 1) < 0.35, -0.2, 1.0)), hands + fwd * 0.07 + np.array([0, 0, 0.02])))
    elif prop == "toy":
        horse = union(limb((-0.10, 0, 0.14), (0.09, 0, 0.14), 0.05), limb((0.09, 0, 0.15), (0.16, 0, 0.25), 0.035), limb((0.16, 0, 0.25), (0.22, 0, 0.23), 0.028),
                      *[limb((x, y, 0.12), (x, y, 0.02), 0.020) for x in (-0.09, 0.08) for y in (-0.03, 0.03)])
        parts.append(Part(horse, "pack", j["ha_r"] + fwd * 0.10 - np.array([0, 0, 0.13 - p.extra.get("hop", 0.0)])))
    elif prop == "paper":
        def picture(q, n):
            r, b = _const("white", len(q)), np.full(len(q), 0.9)
            sun = np.hypot(q[:, 0] - 0.08, q[:, 1] - 0.09) < 0.04
            home = (np.abs(q[:, 0] + 0.05) < 0.05) & (np.abs(q[:, 1] + 0.05) < 0.06)
            r[sun], r[home] = pal.INDEX["orange"], pal.INDEX["blue"]
            return r, b
        parts.append(Part(box((0.32, 0.36, 0.014)), picture, np.array([hands[0] + 0.05, 0.02, 0.012])))
        parts.append(Part(limb(j["ha_r"], j["ha_r"] + np.array([0.05, 0, -0.07]), 0.016), "red"))
    elif prop == "bowl":
        parts.append(Part(cut(moved(ellipsoid((0.105, 0.105, 0.085)), (0, 0, 0)), moved(box((0.4, 0.4, 0.1)), (0, 0, 0.09))), "ornament", j["ha_l"] + fwd * 0.09 + np.array([0, 0, 0.04])))
    elif prop == "broom":
        top = hands + np.array([-0.10, 0, 0.30])
        foot = np.array([hands[0] + 0.30, hands[1] + p.extra.get("sweep", 0.0), 0.06])
        parts.append(Part(limb(top, foot, 0.020), "wood"))
        parts.append(Part(limb(foot + (top - foot) * 0.16, foot, 0.035, 0.085), "straw"))
    return [_shrunk(q) for q in parts]


# --- animation --------------------------------------------------------------------
def _gait(t, a, k0, k1):
    hips = (a * sin(t), a * sin(t + pi))
    knees = (k0 + k1 * max(0, cos(t)), k0 + k1 * max(0, cos(t + pi)))
    return hips, knees


def zb_death(u):
    w = [0.10, 0.30, 0.58, 0.86, 1.0, 1.0][int(u)]
    return Pose(lean=0.16 - 0.40 * w, twist=-0.15 * w, hips=(0.20 * w, -0.05), knees=(0.40 * w, 0.15 * w), shoulders=(1.1 * (1 - w) + 0.3, 0.7 * (1 - w) + 0.1),
                elbows=(0.5, 0.4), spread=(0.6 * w + 0.1, 0.9 * w + 0.1), fall=w, head_pitch=-0.2 * w, head_roll=0.35)


def zb_idle(t):
    b = sin(t)
    return Pose(lean=0.16 + 0.03 * b, roll=0.06 * sin(t + 0.8), hips=(0.10, -0.08), knees=(0.18, 0.14), shoulders=(0.20 + 0.05 * b, 0.05), elbows=(0.30, 0.55),
                spread=(0.10, 0.16), head_pitch=0.22, head_roll=0.28 + 0.05 * b)


def zb_walk(t):
    h = (0.36 * sin(t), 0.20 * sin(t + pi) - 0.06)
    k = (0.14 + 0.50 * max(0, cos(t)), 0.10 + 0.14 * max(0, cos(t + pi)))
    return Pose(lean=0.17 + 0.03 * cos(2 * t), roll=0.13 * sin(t), hips=h, knees=k, shoulders=(0.15 - 0.22 * sin(t), 0.30 + 0.10 * sin(t)),
                elbows=(0.35, 0.95), spread=(0.12, 0.14), head_pitch=0.15, head_roll=0.26 + 0.10 * sin(t))


def zb_chase(t):
    h = (0.44 * sin(t), 0.30 * sin(t + pi))
    k = (0.16 + 0.62 * max(0, cos(t)), 0.12 + 0.28 * max(0, cos(t + pi)))
    return Pose(lean=0.26, roll=0.12 * sin(t), twist=0.10 * sin(t), hips=h, knees=k, shoulders=(1.25 + 0.10 * sin(t), 1.05 - 0.12 * sin(t)),
                elbows=(0.30, 0.45), spread=(0.10, 0.14), head_pitch=-0.10, head_roll=0.16)


def zb_attack(u):
    w = [0.0, -0.5, 0.35, 1.0, 0.7, 0.2][int(u)]
    return Pose(lean=0.16 + 0.32 * max(w, 0) - 0.14 * max(-w, 0), hips=(0.34 * abs(w), -0.22), knees=(0.30 * abs(w) + 0.1, 0.16),
                shoulders=(1.75 - 0.75 * w, 1.60 - 0.75 * w), elbows=(0.75 - 0.55 * max(w, 0),) * 2, spread=(0.14, 0.14),
                head_pitch=-0.18 + 0.25 * max(w, 0), head_roll=0.12)


def zb_stagger(u):
    w = [0.7, 1.0, 0.7, 0.3][int(u)]
    return Pose(lean=0.12 - 0.50 * w, twist=-0.30 * w, hips=(-0.35 * w, 0.30 * w), knees=(0.35 * w + 0.1, 0.45 * w + 0.1), shoulders=(1.0 * w, 0.6 * w),
                elbows=(0.5, 0.6), spread=(0.55 * w + 0.1, 0.65 * w + 0.1), head_pitch=-0.25 * w, head_roll=0.2)


def zb_climb(u):
    """Over a window sill: hands on it, a knee up, lies across, goes down on its hands, gets up. The game lifts it."""
    k = [dict(lean=0.30, hips=(0.25, -0.20), knees=(0.30, 0.15), shoulders=(1.75, 1.60), elbows=(0.45, 0.60), head_pitch=-0.20),
         dict(lean=0.62, hips=(1.55, -0.30), knees=(1.75, 0.35), shoulders=(1.35, 1.20), elbows=(0.70, 0.85), head_pitch=-0.35),
         dict(lean=1.15, hips=(0.55, -0.75), knees=(1.10, 0.50), shoulders=(1.60, 1.25), elbows=(0.35, 0.60), head_pitch=-0.45, roll=0.10),
         dict(lean=1.50, hips=(0.20, -0.55), knees=(0.70, 0.85), shoulders=(1.35, 1.60), elbows=(0.15, 0.25), head_pitch=-0.30, roll=-0.10),
         dict(lean=1.20, hips=(1.45, 0.95), knees=(1.95, 1.75), shoulders=(0.95, 1.20), elbows=(0.20, 0.30), head_pitch=0.10),
         dict(lean=0.55, hips=(0.75, 0.10), knees=(1.10, 0.55), shoulders=(0.55, 0.70), elbows=(0.45, 0.60), head_pitch=0.15)][int(u)]
    return Pose(**(dict(spread=(0.16, 0.16), head_roll=0.18) | k))


# The little sister. Sitting means on the floor, legs in front; `perch` is for chairs.
def si_idle(t):
    b = sin(t)
    return Pose(lean=0.02, roll=0.04 * b, hips=(0.03, -0.03), shoulders=(0.05 + 0.05 * b, 0.05 - 0.05 * b), elbows=(0.35, 0.35), spread=(0.20, 0.20), head_roll=0.07 * b)


def si_walk(t):
    h, k = _gait(t, 0.52, 0.10, 0.85)
    return Pose(lean=0.05, roll=0.05 * sin(t), twist=0.12 * sin(t), hips=h, knees=k, shoulders=(-0.55 * sin(t), 0.55 * sin(t)), elbows=(0.35, 0.35), spread=(0.22, 0.22), lift=0.03 * abs(cos(t)))


def si_run(t):
    h, k = _gait(t, 0.75, 0.22, 1.45)
    return Pose(lean=0.26, twist=0.16 * sin(t), hips=(h[0] + 0.12, h[1] + 0.12), knees=k, shoulders=(-0.9 * sin(t), 0.9 * sin(t)), elbows=(1.3, 1.3), spread=(0.24, 0.24),
                head_pitch=-0.10, lift=0.06 * abs(cos(t)))


def _on_floor(**kw):
    return Pose(**(dict(lean=0.05, hips=(1.42, 1.50), knees=(0.55, 0.30), spread=(0.16, 0.16)) | kw))


def si_sit(t):
    b = sin(t)
    return _on_floor(roll=0.05 * b, shoulders=(0.30, 0.30), elbows=(0.35, 0.35), head_roll=0.12 * b, head_pitch=0.04)


def si_read(t):
    turn = max(0.0, sin(t) - 0.6) * 2.2
    return _on_floor(lean=0.12, shoulders=(0.62, 0.62 + 0.25 * turn), elbows=(0.95, 0.95 - 0.3 * turn), spread=(0.02, 0.02), head_pitch=0.32, head_roll=0.05 * sin(t), extra={"with": "book"})


def si_draw(t):
    return _on_floor(lean=0.50, hips=(1.25, 1.30), knees=(2.72, 2.72), shoulders=(0.55, 0.62 + 0.10 * sin(t * 2)), elbows=(0.25, 0.35 + 0.12 * cos(t)), spread=(0.30, 0.05 + 0.10 * sin(t)), head_pitch=0.30, extra={"with": "paper"})


def si_play(t):
    hop = 0.10 * abs(sin(t))
    return _on_floor(lean=0.22, shoulders=(0.35, 0.80 + 0.2 * sin(t)), elbows=(0.30, 0.45), spread=(0.25, 0.10), head_pitch=0.20, head_roll=0.10 * sin(t), extra={"with": "toy", "hop": hop})


def si_perch(t):
    b = sin(t)
    return Pose(lean=0.06, hips=(1.50, 1.50), knees=(1.35 + 0.18 * b, 1.35 - 0.18 * b), shoulders=(0.45, 0.45), elbows=(0.5, 0.5), spread=(0.12, 0.12), head_roll=0.08 * b)


def si_eat(u):
    up = [0.0, 0.5, 1.0, 1.0, 0.5, 0.0][int(u)]
    return Pose(lean=0.12, hips=(1.50, 1.50), knees=(1.4, 1.4), shoulders=(0.70, 0.55 + 0.45 * up), elbows=(1.25, 0.85 + 1.15 * up), spread=(0.02, 0.10), head_pitch=0.16 - 0.10 * up, extra={"with": "bowl"})


def si_sleep(t):
    return Pose(lean=0.0, hips=(0.10, 0.30), knees=(0.3, 0.6), shoulders=(0.05, 0.05), elbows=(0.1, 0.1), spread=(0.05, 0.05), fall=1.0, head_roll=0.25, extra={"with": "blanket", "asleep": True, "breath": sin(t)})


def si_hide(t):
    shake = 0.05 * sin(t * 2)
    return Pose(lean=0.62, roll=shake, hips=(1.95, 1.95), knees=(2.35, 2.35), shoulders=(1.9, 1.9), elbows=(2.0, 2.0), spread=(0.30, 0.30), head_pitch=0.35, head_roll=shake)


def si_embrace(t):
    """In her brother's arms, hers around his neck."""
    b = sin(t)
    return Pose(lean=0.12, hips=(0.06, 0.0), shoulders=(1.72, 1.62), elbows=(0.30, 0.42), spread=(0.02, 0.02), head_pitch=0.10 + 0.02 * b, head_roll=0.24, extra={"asleep": True})


def si_nestle(t):
    """Beside him on the floor, her head on his shoulder."""
    b = sin(t)
    return _on_floor(lean=0.02 + 0.015 * b, roll=-0.26, hips=(1.50, 1.62), knees=(0.40, 0.75), shoulders=(0.42, 0.55), elbows=(0.55, 0.75), spread=(-0.10, -0.10), head_roll=-0.26, head_pitch=0.08)


def si_sweep(t):
    s = sin(t)
    return Pose(lean=0.16, twist=0.25 * s, hips=(0.15, -0.12), shoulders=(0.75, 0.95), elbows=(0.55, 0.75), spread=(0.02, 0.02), head_pitch=0.18, extra={"with": "broom", "sweep": 0.20 * s})


# How one sees that she is not well: "<action>_cold" and "<action>_low" take the place of "<action>".
_WRAPPED = dict(shoulders=(0.42, 0.42), elbows=(2.05, 2.05), spread=(-0.12, -0.12), extra={"with": "shawl"})


def _shiver(t):
    """Every now and then, not all the time."""
    return 0.05 * sin(t * 4) * (cos(t) > 0.2)


def si_idle_cold(t):
    s = _shiver(t)
    return Pose(**(dict(lean=0.14, roll=s, hips=(0.05, 0.02), knees=(0.10, 0.06), head_pitch=0.22, head_roll=-s) | _WRAPPED))


def si_walk_cold(t):
    h, k = _gait(t, 0.36, 0.08, 0.60)
    return Pose(**(dict(lean=0.18, roll=0.06 * sin(t), hips=h, knees=k, head_pitch=0.20, lift=0.02 * abs(cos(t))) | _WRAPPED))


def si_sit_cold(t):
    s = _shiver(t)
    return _on_floor(**(dict(lean=0.24, roll=s, hips=(1.95, 1.95), knees=(2.05, 2.05), head_pitch=0.20, head_roll=-s) | _WRAPPED | dict(extra={"with": "shawl", "hem": 0.02})))


def si_idle_low(t):
    b = sin(t)
    return Pose(lean=0.17, roll=0.02 * b, hips=(0.06, -0.02), knees=(0.10, 0.06), shoulders=(0.16, 0.16), elbows=(0.12, 0.12), spread=(0.10, 0.10), head_pitch=0.46 + 0.04 * b, head_roll=0.06)


def si_walk_low(t):
    h, k = _gait(t, 0.34, 0.06, 0.55)
    return Pose(lean=0.20, roll=0.04 * sin(t), hips=h, knees=k, shoulders=(0.14 - 0.16 * sin(t), 0.14 + 0.16 * sin(t)), elbows=(0.12, 0.12), spread=(0.10, 0.10), head_pitch=0.42, lift=0.01 * abs(cos(t)))


def si_sit_low(t):
    """Knees drawn up, arms around them."""
    b = sin(t)
    return _on_floor(lean=0.40 + 0.03 * b, hips=(2.05, 2.05), knees=(2.15, 2.15), shoulders=(0.98, 0.98), elbows=(0.30, 0.30), spread=(-0.14, -0.14), head_pitch=0.46, head_roll=0.10)


# What she does once: a yawn, a wave, and a jump because somebody has come home.
def si_yawn(u):
    """One hand before her mouth, the other arm stretched out sideways and up."""
    w = [0.15, 0.55, 0.9, 1.0, 1.0, 0.85, 0.4, 0.1][int(u)]
    return Pose(lean=0.02 - 0.14 * w, shoulders=(0.05, 0.05 + 0.45 * w), elbows=(0.3 + 2.5 * w, 0.3 + 2.1 * w), spread=(0.20 + 2.2 * w, 0.20 - 0.34 * w), head_pitch=-0.24 * w, head_roll=0.12 * w, extra={"asleep": w > 0.8})


def si_wave(t):
    s = sin(t)
    return Pose(lean=0.0, roll=0.04 * s, hips=(0.03, -0.03), shoulders=(0.05, 2.75), elbows=(0.35, 0.20), spread=(0.20, 0.48 + 0.40 * s), head_roll=0.10 * s, head_pitch=-0.05)


def si_jump(u):
    knees, up, arms = [(0.75, 0.0, 0.0), (0.35, 0.10, 0.6), (0.25, 0.26, 1.0), (0.45, 0.30, 1.0), (0.25, 0.17, 0.9), (0.75, 0.0, 0.5), (0.30, 0.0, 0.15)][int(u)]
    return Pose(lean=0.10, hips=(knees * 0.55, knees * 0.45), knees=(knees, knees), shoulders=(-0.1, -0.1), elbows=(0.4 + 2.4 * arms, 0.4 + 2.4 * arms), spread=(0.30 + 2.1 * arms, 0.30 + 2.1 * arms), head_pitch=-0.10, lift=up)


CYC = 2 * pi
PACKED = ("survivor",)                # many frames: the game loads them packed, see pack_character()
# action: (pose function, frames, fps, loops, reference ground speed m/s or 0)
SETS = {
    "survivor": (survivor, moves.MOVES | hands.HANDS),
    "walker": (walker, {
        "idle": (zb_idle, 4, 3, True, 0), "walk": (zb_walk, 8, 6, True, 0.6), "chase": (zb_chase, 8, 9, True, 1.35),
        "attack": (zb_attack, 6, 9, False, 0), "stagger": (zb_stagger, 4, 8, False, 0), "death": (zb_death, 6, 10, False, 0),
        "climb": (zb_climb, 6, 6, False, 0)}),
    "sister": (sister, {
        "idle": (si_idle, 6, 4, True, 0), "walk": (si_walk, 8, 11, True, 1.1), "run": (si_run, 8, 14, True, 2.4),
        "sit": (si_sit, 6, 3, True, 0), "read": (si_read, 6, 2, True, 0), "draw": (si_draw, 6, 5, True, 0), "play": (si_play, 6, 5, True, 0),
        "perch": (si_perch, 6, 4, True, 0), "eat": (si_eat, 6, 4, True, 0), "sleep": (si_sleep, 4, 1.5, True, 0), "hide": (si_hide, 4, 6, True, 0),
        "embrace": (si_embrace, 4, 2, True, 0), "nestle": (si_nestle, 4, 2, True, 0), "sweep": (si_sweep, 6, 5, True, 0),
        "idle_cold": (si_idle_cold, 12, 9, True, 0), "walk_cold": (si_walk_cold, 8, 9, True, 0.75), "sit_cold": (si_sit_cold, 12, 9, True, 0),
        "idle_low": (si_idle_low, 6, 3, True, 0), "walk_low": (si_walk_low, 8, 8, True, 0.65), "sit_low": (si_sit_low, 6, 2, True, 0),
        "yawn": (si_yawn, 8, 6, False, 0), "wave": (si_wave, 6, 9, True, 0), "jump": (si_jump, 7, 11, False, 0)}),
}

# What the two do together: how far ahead of him and to his right she is, in metres, and how she is
# turned, in eighths. They are drawn as one, and each keeps only what the other does not cover. So
# both pictures fit together however they are sorted, if the game puts her exactly there: see
# get_partner_offset(), which is also in her sheet.json.
PAIRS = {"embrace": (0.40, 0.0, 4), "nestle": (0.06, -0.37, 0)}


def get_partner_offset(action, d):
    """Pixels from his feet to hers, if he looks towards `d`."""
    ahead, right, _ = PAIRS[action]
    at = np.array([ahead, right, 0.0]) @ yaw_basis(d * 45.0)
    return round(float(at[0]) * 32.0), round(float(at[1]) * 16.0)


def _partner(name, action, d, i):
    """The other one of the two, as seen from `name`, who is drawn at the origin."""
    turn = PAIRS[action][2]
    his = d if name == "survivor" else (d - turn) % 8
    x, y = get_partner_offset(action, his)
    other, sign, od = ("sister", 1, (d + turn) % 8) if name == "survivor" else ("survivor", -1, his)
    fn, n, *_ = SETS[other][1][action]
    at = np.array([x / 32.0, y / 16.0, 0.0]) * sign
    return [replace(q, pos=q.pos + at) for q in _turned(SETS[other][0](fn(i / n * CYC)), yaw_basis(od * 45.0))]


# --- layers over the survivor ---------------------------------------------------------
# Rendered together with the body, but only their own pixels are kept. Drawn on top of
# the body's sprite that gives correct occlusion for every direction and pose.
# CARRY is how each thing hangs from the hand while nothing happens: the angle between arm and tool.
CARRY = {"spiked": 0.48, "spear": 0.35, "hatchet": 0.60, "flashlight": 1.45, "blade": 1.00, "hammer": 0.60, "pan": 0.60, "club": 0.48, "crowbar": 0.48, "plank": 0.48, "axe": 0.48}
HELD_CELL, HELD_ORIGIN = 96, (48, 74)      # a raised axe does not fit into the cell of the body
LOOK = dict(reach=4.0, steps=48, ambient=0.46, diffuse=0.50, shadows=False, crease=0.07)


def _blade(a, side):
    return [(limb(a * -0.06, a * 0.07, 0.024), "wood"), (limb(a * 0.07, a * 0.33, 0.026, 0.010), "white")]


def _hammer(a, side):
    return [(limb(a * -0.08, a * 0.34, 0.020), "wood"), (limb(a * 0.34 - side * 0.09, a * 0.34 + side * 0.10, 0.042), "metal")]


def _pan(a, side):
    """Struck with the flat of it."""
    def disc(q):
        flat, z = q @ side, q @ a - 0.36
        round_ = np.sqrt(np.maximum((q * q).sum(-1) - flat**2 - (q @ a) ** 2, 0) + z**2)
        return np.maximum(round_ - 0.125, np.abs(flat) - 0.026) * 0.8
    return [(limb(a * -0.10, a * 0.22, 0.022), "wood"), (disc, "metal")]


def _club(a, side):
    return [(limb(a * -0.14, a * 0.66, 0.027), "metal"), (limb(a * 0.55, a * 0.68, 0.036), "rust")]


def _crowbar(a, side):
    return [(limb(a * -0.16, a * 0.60, 0.024), "red"), (union(limb(a * 0.60, a * 0.68 + side * 0.05, 0.024), limb(a * 0.68 + side * 0.05, a * 0.62 + side * 0.13, 0.024, 0.016)), "metal")]


def _plank(a, side):
    flat = np.cross(a, side)

    def board(q):
        return np.maximum(np.maximum(np.abs(q @ side) - 0.052, np.abs(q @ flat) - 0.018), np.abs(q @ a - 0.28) - 0.44) * 0.9
    return [(board, "wood")]


def _spiked(a, side):
    flat = np.cross(a, side)
    nails = union(*[limb(a * z + side * s * 0.03, a * (z + 0.02) + side * s * 0.10, 0.013, 0.008) for z, s in ((0.64, 1), (0.58, -1), (0.51, 1), (0.44, -1))], *[limb(a * z + flat * s * 0.02, a * z + flat * s * 0.09, 0.013, 0.008) for z, s in ((0.61, 1), (0.48, -1))])

    def board(q):
        return np.maximum(np.maximum(np.abs(q @ side) - 0.040, np.abs(q @ flat) - 0.020), np.abs(q @ a - 0.28) - 0.42) * 0.9
    return [(board, "wood"), (nails, "white"), (limb(a * -0.10, a * 0.10, 0.034), "felt")]


def _spear(a, side):
    return [(limb(a * -0.42, a * 0.78, 0.021), "wood"), (limb(a * 0.70, a * 0.80, 0.032), "felt"), (limb(a * 0.80, a * 1.04, 0.030, 0.008), "white")]


def _hatchet(a, side):
    flat = np.cross(a, side)

    def head(q):
        x, y, z = q @ side, q @ flat, q @ a
        return np.maximum(np.maximum(np.abs(y) - 0.020, np.abs(x - 0.06) - 0.09), np.abs(z - 0.34) - (0.040 + 0.34 * np.clip(x, 0, 1))) * 0.7
    return [(limb(a * -0.08, a * 0.42, 0.022), "wood"), (head, "metal")]


def _axe(a, side):
    flat = np.cross(a, side)

    def head(q):
        x, y, z = q @ side, q @ flat, q @ a
        return np.maximum(np.maximum(np.abs(y) - 0.022, np.abs(x - 0.09) - 0.12), np.abs(z - 0.60) - (0.055 + 0.30 * np.clip(x, 0, 1))) * 0.7
    return [(limb(a * -0.14, a * 0.68, 0.026), "wood"), (head, "metal")]


def _flashlight(a, side):
    return [(limb(a * -0.10, a * 0.14, 0.026), "dark"), (limb(a * 0.14, a * 0.22, 0.034, 0.046), "metal"), (limb(a * 0.225, a * 0.235, 0.036), "sash")]


HELD = {"spiked": _spiked, "spear": _spear, "hatchet": _hatchet, "flashlight": _flashlight, "blade": _blade, "hammer": _hammer, "pan": _pan, "club": _club, "crowbar": _crowbar, "plank": _plank, "axe": _axe}


def held_parts(look, pose):
    g = solve(pose)
    hand = g.f["ha_r"]
    fore = hand - g.f["el_r"]
    fore = fore / np.linalg.norm(fore)
    axis = np.array(pose.light if look == "flashlight" and any(pose.light) else pose.axis, float)
    if not axis.any():
        arm = hand - g.f["sh_r"]                           # half the whole arm, half the forearm: a loose wrist
        arm = fore + arm / np.linalg.norm(arm)
        arm /= np.linalg.norm(arm)
        side = np.cross(arm, g.torso_basis[1])
        axis = cos(CARRY[look]) * arm + sin(CARRY[look]) * side / np.linalg.norm(side)
    axis /= np.linalg.norm(axis)
    edge = np.cross(g.torso_basis[1], axis)                # pointing up it faces forward, pointing forward it faces down
    edge /= max(np.linalg.norm(edge), 1e-6)
    at = hand + fore * 0.045
    return [Part(sdf, ramp, at) for sdf, ramp in HELD[look](axis, edge)]


def _window(at, tool, cell=HELD_CELL, origin=HELD_ORIGIN, size=0.80, step=0.10, near=0.10):
    """The part of the cell in which the tool can be seen: tracing the rest would be a waste of time."""
    line = np.arange(-size, size + 0.01, step)
    grid = at + np.stack(np.meshgrid(line, line, line), -1).reshape(-1, 3)
    grid = grid[np.min([q.dist(grid) for q in tool], 0) < near]
    x = origin[0] + grid[:, 0] * 32.0
    y = origin[1] + grid[:, 1] * 16.0 - grid[:, 2] * 27.71
    low, high = np.floor([x.min(), y.min()]) - 5, np.ceil([x.max(), y.max()]) + 5
    return (*np.clip(low, 0, cell - 1).astype(int).tolist(), *np.clip(high, 1, cell).astype(int).tolist())


def _pose(action, d, i):
    fn, n, _, loop, *_ = SETS["survivor"][1][action]
    return fn(i / n * CYC if loop else i), yaw_basis(d * 45.0)


def _turned(parts, basis):
    return [replace(q, pos=q.pos @ basis, basis=q.basis @ basis) for q in parts]


def held_frame(args):
    look, action, d, i = args
    pose, basis = _pose(action, d, i)
    body = survivor(pose)
    parts = _turned(body + held_parts(look, pose), basis)
    left, top, right, bottom = _window(parts[-1].pos, parts[len(body):])
    res = render(parts, right - left, bottom - top, HELD_ORIGIN[0] - left, HELD_ORIGIN[1] - top, **LOOK)
    rgba = np.array(res.image())
    rgba[res.part < len(body)] = 0
    cell = Image.new("RGBA", (HELD_CELL, HELD_CELL))
    cell.paste(Image.fromarray(rgba, "RGBA"), (left, top))
    return cell


# The pixel above or to the left belongs to the body, so this is no edge of him: fx/moonlit.gdshader
# leaves such pixels alone. Nobody can see the difference.
INNER = 254


@functools.lru_cache(4)
def _sheet(path: Path) -> np.ndarray:
    return np.array(Image.open(path).convert("RGBA"))


def worn_frame(args):
    """What `look` changes about the picture of the body: its own pixels, and those it throws a shadow on."""
    look, action, d, i, sheets = args
    pose, basis = _pose(action, d, i)
    g = solve(pose)
    own, beside = outfit.LAYERS[outfit.LOOKS[look]]
    groups, parts = zip(*outfit.figure(g, pose.uses, look))
    parts = _turned(parts, basis)
    if action in PAIRS:
        her = _partner("survivor", action, d, i)
        parts, groups = parts + her, (*groups, *["her"] * len(her))
    mine = [q for name, q in zip(groups, parts) if name == own]
    if not mine:
        return Image.new("RGBA", (CELL, CELL))
    left, top, right, bottom = _window(g.chest @ basis, mine, CELL, ORIGIN, 1.0)
    res = render(parts, right - left, bottom - top, ORIGIN[0] - left, ORIGIN[1] - top, **LOOK)
    whole = np.array(despeckle(res.image()))
    bare = _sheet(sheets / f"{action}.png")[d * CELL:(d + 1) * CELL, i * CELL:(i + 1) * CELL][top:bottom, left:right]
    group = np.array([*groups, ""])[res.part]
    differs = (whole[..., :3] != bare[..., :3]).any(-1) | ((whole[..., 3] > 0) != (bare[..., 3] > 0))
    shaded = np.isin(group, beside) & differs
    shaded[[0, -1]] = shaded[:, [0, -1]] = False           # at the edge of the window everything has an outline
    keep = (group == own) | shaded
    gone = (bare[..., 3] > 0) & (whole[..., 3] == 0)
    if gone.sum() > 8:
        raise ValueError(f"{look} does not cover {gone.sum()} pixels of what it replaces: {args[1:4]}")
    if beside:                                             # a pixel of its outline that was missed by a hair
        for y, x in zip(*np.nonzero(gone)):
            near = [(y + dy, x + dx) for dy, dx in ((0, 1), (0, -1), (1, 0), (-1, 0)) if (group == own)[min(y + dy, len(group) - 1), min(x + dx, len(group[0]) - 1)]]
            if near:
                whole[y, x], keep[y, x] = whole[near[0]], True
    whole[~keep] = 0
    solid, mine = res.part >= 0, whole[..., 3] > 0
    above, beside_ = np.zeros_like(solid), np.zeros_like(solid)
    above[1:], beside_[:, 1:] = solid[:-1] & ~mine[:-1], solid[:, :-1] & ~mine[:, :-1]
    covered = np.zeros_like(solid)
    covered[1:] = solid[:-1]
    whole[mine & (above | covered & beside_), 3] = INNER
    cell = Image.new("RGBA", (CELL, CELL))
    cell.paste(Image.fromarray(whole, "RGBA"), (left, top))
    return cell


def build_held(out: Path, pool, only=None):
    """One packed sheet per look, with all actions in which that thing may be seen."""
    actions = SETS["survivor"][1]
    for look in [o for o in only or HELD if o in HELD]:
        cells = [(a, d, i) for a in moves.HELD_MOVES[look] + hands.HELD_HANDS[look] for d in range(8) for i in range(actions[a][1])]
        _build_layer(out, pool, held_frame, look, cells, HELD_CELL)
    print("held")


def build_worn(out: Path, pool, only=None):
    """One packed sheet for everything he can put on, and for every wound."""
    actions = SETS["survivor"][1]
    for look in [o for o in only or outfit.LOOKS if o in outfit.LOOKS]:
        cells = [(a, d, i) for a in actions if a not in outfit.TAKEN_OFF.get(outfit.LOOKS[look], ()) for d in range(8) for i in range(actions[a][1])]
        _build_layer(out, pool, worn_frame, look, cells, CELL, out.parent / "survivor/sheets")
    print("worn")


def _build_layer(out, pool, draw, look, cells, cell, *more):
    out.mkdir(parents=True, exist_ok=True)
    atlas, places = pack(pool.map(draw, [(look, *c, *more) for c in cells], chunksize=16), 1024 if len(cells) > 2500 else 512)
    atlas.save(out / f"{look}.png", optimize=True)
    _write_places(out / f"{look}.json", cells, places, cell)


def _write_places(path: Path, cells, places, cell=CELL):
    """action -> direction -> frame -> [x, y, w, h, left, top]"""
    actions: dict = {}
    for (action, d, _), place in zip(cells, places):
        actions.setdefault(action, [[] for _ in range(8)])[d].append(place)
    lines = ",\n".join(f' "{a}": {json.dumps(rows, separators=(",", ":"))}' for a, rows in actions.items())
    path.write_text('{"cell": %d, "frames": {\n%s\n}}\n' % (cell, lines))


def pack_character(dir_: Path):
    """Turns sheets/<action>.png, one row per direction, into the one texture the game loads."""
    actions = json.loads((dir_ / "sheet.json").read_text())["actions"]
    cells, frames = [], []
    for action, info in actions.items():
        sheet = Image.open(dir_ / "sheets" / f"{action}.png").convert("RGBA")
        for d in range(8):
            for i in range(info["frames"]):
                cells.append((action, d, i))
                frames.append(sheet.crop((i * CELL, d * CELL, (i + 1) * CELL, (d + 1) * CELL)))
    atlas, places = pack(frames, 2048)
    atlas.save(dir_ / f"{dir_.name}.png", optimize=True)
    _write_places(dir_ / "atlas.json", cells, places)
    print("packed", dir_.name, atlas.size)


def frame(args):
    name, action, d, i = args
    build, actions = SETS[name]
    fn, n, _, loop, *_ = actions[action]
    pose = fn(i / n * CYC if loop else i)
    basis = yaw_basis(d * 45.0)
    parts = _turned(build(pose), basis)
    if action not in PAIRS:
        return despeckle(render(parts, CELL, CELL, *ORIGIN, **LOOK).image())
    res = render(parts + _partner(name, action, d, i), CELL, CELL, *ORIGIN, **LOOK)
    return _keep_only(despeckle(res.image()), res.part < len(parts))


def _keep_only(image, mask):
    """What belongs to one of two. Where the other one is above or to the left of it is no edge, see INNER."""
    rgba = np.array(image)
    other = (rgba[..., 3] > 0) & ~mask
    rgba[~mask] = 0
    inner = np.zeros_like(mask)
    inner[1:] |= other[:-1]
    inner[:, 1:] |= other[:, :-1]
    rgba[mask & inner & (rgba[..., 3] > 0), 3] = INNER
    return Image.fromarray(rgba, "RGBA")


def _mouth(fn, n, loop, size=1.0):
    """Where the breath comes from, on average: metres ahead of the feet and above the ground."""
    rigs = [solve(fn(i / n * CYC if loop else i)) for i in range(n)]
    at = np.mean([g.head + g.head_basis[0] * 0.17 - g.head_basis[2] * 0.05 for g in rigs], 0)
    return {"mouth": [round(float(at[0]) * size, 2), round(float(at[2]) * size, 2)]}


def build_all(out: Path, only=None, pool=None):
    """`only` is a list of actions, held or worn things, "held", "worn", or names of characters."""
    who = [o for o in only or [] if o in SETS]
    only = [o for o in only or [] if o not in SETS] or None
    for name, (_, actions) in SETS.items():
        if who and name not in who or only and not any(o in actions for o in only):
            continue
        meta = {"cell": CELL, "origin": ORIGIN, "directions": DIRS, "actions": {}}
        sheets = out / name / "sheets" if name in PACKED else out / name
        sheets.mkdir(parents=True, exist_ok=True)
        for action, (fn, n, fps, loop, speed, *more) in actions.items():
            if name == "sister" and action in PAIRS:
                more = [{"from_him": [get_partner_offset(action, d) for d in range(8)], "turn": PAIRS[action][2]}]
            meta["actions"][action] = {"frames": n, "fps": fps, "loop": loop, "speed": speed} | (more[0] if more else {}) | ({} if name == "walker" else _mouth(fn, n, loop, CHILD if name == "sister" else 1.0))
            if only and action not in only:
                continue
            jobs = [(name, action, d, i) for d in range(8) for i in range(n)]
            sheet = Image.new("RGBA", (CELL * n, CELL * 8))
            for job, im in zip(jobs, pool.map(frame, jobs, chunksize=8)):
                sheet.paste(im, (job[3] * CELL, job[2] * CELL))
            sheet.save(sheets / f"{action}.png", optimize=True)
        (out / name / "sheet.json").write_text(json.dumps(meta, indent=2) + "\n")
        if name in PACKED:
            (sheets / ".gdignore").touch()
            pack_character(out / name)
        print("character", name)
    if not who and (not only or "held" in only or any(o in HELD for o in only)):
        build_held(out / "held", pool, only and "held" not in only and only)
    if not who and (not only or "worn" in only or any(o in outfit.LOOKS for o in only)):
        build_worn(out / "worn", pool, only and "worn" not in only and only)


if __name__ == "__main__":
    if "--pack" in sys.argv:                      # sheets drawn by somebody else: leave them as they are
        pack_character(Path(sys.argv[1]) / sys.argv[sys.argv.index("--pack") + 1])
        sys.exit()
    with Pool() as pool:
        build_all(Path(sys.argv[1]), sys.argv[2:] or None, pool)
