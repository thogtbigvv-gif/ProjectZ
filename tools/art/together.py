"""Pictures of what Nomin and her brother can do together, for the lists of her panel, and of the
ankle bones they play with. 24 px like the works on the house; a bone of the game is 28 x 20.

What exists as a thing in the inventory uses the same model: a story is the book, drawing the crayons.
"""
from __future__ import annotations

from dataclasses import replace
from pathlib import Path

import numpy as np
from PIL import Image

import items
import palette as pal
from items import I, paint, part, tilt, up
from render import box, cone, cut, cylinder, despeckle, ellipsoid, limb, moved, render, union, yaw_basis

CELL = 24
U = CELL / 32
FRONT = yaw_basis(20)
BONE = (28, 20)


def _small(parts, size=U):
    """A model of the inventory, as it is here."""
    return [replace(q, sdf=lambda p, f=q.sdf: f(p / size) * size, mat=(lambda p, n, m=q.mat: m(p / size, n)) if callable(q.mat) else q.mat, pos=q.pos * size) for q in parts]


def _head(x, z, r, hair="dark", skin="skin"):
    """From the front, with hair."""
    look = paint(skin, 0.1, 1.3, 1, [(lambda q, n: q[:, 2] > r * 0.30, hair, 1.4), (lambda q, n: (np.abs(np.abs(q[:, 0]) - r * 0.42) < r * 0.20) & (np.abs(q[:, 2] + r * 0.02) < r * 0.24) & (n[:, 1] > 0.2), "dark", -2.0)])
    return part(ellipsoid((r, r, r * 1.05)), look, (x, 0.06, up(z)), yaw_basis(4))


def talk():
    def bubble(x, z, w, h, side, ramp):
        body = union(ellipsoid((w, 0.10, up(h))), moved(limb((side * w * 0.45, 0, -up(h) * 0.5), (side * w * 0.95, 0, -up(h) * 1.45), 0.07, 0.015), (0, 0, 0)), k=0.03)
        dots = [(lambda q, n, c=c: np.hypot(q[:, 0] - c * w * 0.5, q[:, 2]) < 0.042, "dark", 0.6) for c in (-1, 0, 1)]
        return part(body, paint(ramp, 0.1, 1.5, 2, dots), (x, 0, up(z)), yaw_basis(0))
    return [bubble(-0.07, 0.10, 0.27, 0.19, -1, "white"), bubble(0.15, -0.16, 0.18, 0.13, 1, "sash")]


def hug():
    """His arm around her."""
    return [_head(-0.10, 0.20, 0.135, "wood"), _head(0.13, 0.09, 0.120),
            part(ellipsoid((0.21, 0.13, up(0.26))), paint("jacket", 0.2, 1.7), (-0.11, 0, up(-0.16))),
            part(ellipsoid((0.15, 0.13, up(0.22))), paint("sash", 0.2, 0.9), (0.14, 0.03, up(-0.20))),
            part(limb((-0.27, 0.12, up(-0.08)), (0.04, 0.24, up(-0.16)), 0.060), paint("jacket", 0.1, 2.3), basis=yaw_basis(0)),
            part(ellipsoid((0.055, 0.05, 0.055)), paint("skin", 0.1, 1.2), (0.10, 0.24, up(-0.16)))]


def together():
    """His hand and hers, meeting."""
    arm = lambda side, z, ramp, size: [part(limb((side * 0.42, 0, up(z - 0.20)), (side * 0.17, 0, up(z - 0.03)), 0.105 * size), paint(ramp, 0.2, 1.9), basis=yaw_basis(0)),
            part(limb((side * 0.13, 0.04, up(z - 0.01)), (side * 0.01, 0.08, up(z + 0.05)), 0.085 * size, 0.075 * size), paint("skin", 0.1, 1.4), basis=yaw_basis(0))]
    spark = lambda x, z: part(limb((x, 0, up(z)), (x * 1.6, 0, up(z + 0.11)), 0.026), paint("sash", 0.1, 2.6), basis=yaw_basis(0))
    return arm(-1, -0.02, "jacket", 1.15) + arm(1, -0.02, "sash", 0.92) + [spark(-0.13, 0.22), spark(0.13, 0.22), part(limb((0, 0, up(0.25)), (0, 0, up(0.38)), 0.026), paint("sash", 0.1, 2.6), basis=yaw_basis(0))]


def sit():
    """Two on the floor, seen from behind, in front of the fire."""
    fire = [part(box((0.62, 0.06, up(0.50)), 0.02), paint("metal", 0.2, 0.4, 3, [(lambda q, n: (np.abs(q[:, 0]) < 0.20) & (np.abs(q[:, 2]) < 0.16), "dark", -1.0),
            (lambda q, n: (np.abs(q[:, 0]) < 0.17) & (q[:, 2] > -0.15) & (q[:, 2] < 0.05 + 0.05 * np.sin(q[:, 0] * 45)), "orange", 1.6)]), (0, -0.2, up(0.15)), yaw_basis(0))]
    back = lambda x, z, r, ramp, wide: [part(ellipsoid((r, r, r)), paint("dark" if ramp == "sash" else "wood", 0.1, 1.5), (x, 0.2, up(z)), yaw_basis(0)),
            part(ellipsoid((wide, 0.12, up(0.20))), paint(ramp, 0.2, 1.4), (x, 0.2, up(z - 0.27)), yaw_basis(0))]
    return fire + back(-0.13, 0.05, 0.12, "jacket", 0.18) + back(0.15, -0.05, 0.11, "sash", 0.14)


def give():
    """Something wrapped in cloth, with a knot."""
    cloth = paint("red", 0.3, 1.0, 4, [(lambda q, n: np.abs(q[:, 0]) < 0.035, "sash", 1.0), (lambda q, n: (np.abs(q[:, 1]) < 0.035) & (n[:, 2] > 0.5), "sash", 1.0)])
    knot = union(moved(ellipsoid((0.10, 0.05, 0.065)), (-0.09, 0, 0.03)), moved(ellipsoid((0.10, 0.05, 0.065)), (0.09, 0, 0.03)), ellipsoid((0.045, 0.05, 0.05)))
    return [part(box((0.52, 0.34, up(0.40)), 0.04), cloth, (0, 0, up(-0.10))), part(knot, paint("sash", 0.2, 1.3), (0, 0, up(0.17)), yaw_basis(20))]


def ask():
    """A hand that shows where."""
    palm = union(box((0.24, 0.12, up(0.24)), 0.05), moved(limb((0.05, 0, 0.05), (0.32, 0, 0.07), 0.048), (0, 0, 0)), limb((-0.02, 0.03, 0.10), (0.06, 0.05, 0.22), 0.045), k=0.02)
    folds = [(lambda q, n: (q[:, 0] > 0.02) & (q[:, 0] < 0.125) & (((q[:, 2] + 0.14) * 14 % 1) < 0.22) & (q[:, 2] < 0.01), "skin", -1.0)]
    return [part(palm, paint("skin", 0.1, 1.2, 1, folds), (-0.02, 0, 0), yaw_basis(0)), part(box((0.17, 0.16, up(0.28)), 0.03), paint("jacket", 0.2, 1.8), (-0.24, 0, 0), yaw_basis(0))]


def watch():
    """The window, and somebody small in it."""
    def glass(q, n):
        x, z = q[:, 0] / U, q[:, 2] / up(U)
        r, b = np.full(len(q), I["white"]), np.full(len(q), 0.8)
        pane = (np.abs(x) < 0.30) & (np.abs(z) < 0.32) & (np.abs(x) > 0.03)
        r[pane], b[pane] = I["blue"], (0.5 + 0.9 * ((x + z) % 0.3 < 0.1))[pane]
        return r, b
    return [part(box((0.74 * U, 0.05, up(0.80 * U))), glass, (0, -0.1, up(0.05)), yaw_basis(0)), part(ellipsoid((0.125, 0.12, 0.13)), paint("dark", 0.1, 1.9), (0.06, 0.12, up(-0.08)), yaw_basis(0)),
            part(ellipsoid((0.17, 0.12, up(0.16))), paint("sash", 0.2, 1.1), (0.06, 0.12, up(-0.30)), yaw_basis(0)),
            *[part(ellipsoid((0.045, 0.04, 0.035)), paint("red", 0.1, 1.6), (0.06 + s * 0.13, 0.16, up(-0.10)), yaw_basis(0)) for s in (-1, 1)]]


def warm_up():
    """A stove door with the fire behind it."""
    flames = lambda q, n: (np.abs(q[:, 0]) < 0.17) & (q[:, 2] < 0.05 + 0.06 * np.sin(q[:, 0] * 42 + 1)) & (q[:, 2] > -0.17)
    look = paint("metal", 0.3, 0.8, 3, [(lambda q, n: (np.abs(q[:, 0]) < 0.20) & (np.abs(q[:, 2]) < 0.19), "dark", -1.0), (flames, "orange", 1.4), (lambda q, n: flames(q * np.array([1.6, 1, 1]) - np.array([0, 0, -0.05]), n), "sash", 2.0)])
    return [part(box((0.60, 0.16, up(0.56)), 0.03), look, (0, 0, up(-0.04)), FRONT), part(cylinder(0.08, up(0.22)), paint("metal", 0.2, 0.9), (0.10, 0, up(0.36)), FRONT)]


def nap():
    pillow = part(ellipsoid((0.17, 0.15, 0.075)), paint("white", 0.2, 1.4), (-0.17, 0, up(0.08)), yaw_basis(12))
    return [part(box((0.66, 0.34, up(0.13)), 0.03), paint("wood", 0.4, 1.0), (0, 0, up(-0.22)), yaw_basis(12)), pillow,
            part(ellipsoid((0.27, 0.20, up(0.15))), paint("red", 0.3, 1.0, 2, [(lambda q, n: ((q[:, 0] * 6) % 1 < 0.3), "ornament", 1.2)]), (0.10, 0, up(-0.06)), yaw_basis(12))]


def tuck_in():
    return [part(ellipsoid((0.32, 0.25, up(0.16))), paint("red", 0.3, 1.0, 2, [(lambda q, n: ((np.floor(q[:, 0] * 7) + np.floor(q[:, 1] * 7)) % 3 == 0), "ornament", 1.4), (lambda q, n: ((np.floor(q[:, 0] * 7) + np.floor(q[:, 1] * 7)) % 3 == 1), "straw", 1.4)]), (0.05, 0, up(-0.12)), yaw_basis(0)),
            part(ellipsoid((0.20, 0.14, 0.07)), paint("white", 0.2, 1.3), (-0.15, -0.05, up(0.10)), yaw_basis(0)),
            part(ellipsoid((0.115, 0.115, 0.115)), paint("skin", 0.1, 1.2, 1, [(lambda q, n: (q[:, 2] > 0.03) | (q[:, 0] < -0.05), "dark", 1.4)]), (-0.12, 0.05, up(0.12)), yaw_basis(0))]


def wake():
    """The sun over the edge of the hills."""
    rays = union(*[limb((np.cos(a) * 0.27, 0, up(np.sin(a) * 0.27)), (np.cos(a) * 0.39, 0, up(np.sin(a) * 0.39)), 0.030) for a in np.radians((15, 53, 90, 127, 165))])
    return [part(ellipsoid((0.19, 0.08, up(0.19))), paint("sash", 0.1, 2.2), (0, 0, up(-0.10)), yaw_basis(0)), part(rays, paint("orange", 0.1, 2.0), (0, 0, up(-0.10)), yaw_basis(0)),
            part(ellipsoid((0.40, 0.08, up(0.16))), paint("ornament", 0.3, 0.8), (0, 0.12, up(-0.33)), yaw_basis(0))]


def let_sleep():
    moon = cut(ellipsoid((0.29, 0.08, up(0.29))), moved(ellipsoid((0.25, 0.4, up(0.26))), (0.15, 0, up(0.07))))
    star = lambda x, z, r: part(union(box((r * 2, 0.05, 0.05)), box((0.05, 0.05, up(r * 2)))), paint("white", 0.1, 1.8), (x, 0, up(z)), yaw_basis(0))
    return [part(moon, paint("sash", 0.2, 2.0), (-0.04, 0, 0), yaw_basis(0)), star(0.17, 0.14, 0.075), star(0.28, -0.10, 0.045)]


def sweep():
    basis = tilt(0.0, 0.55)
    return [part(limb((0, 0, up(-0.10)), (0, 0, up(0.44)), 0.030), paint("wood", 0.3, 1.5), (0.02, 0, 0), basis),
            part(union(cone(0.17, 0.055, up(0.26)), moved(cylinder(0.075, 0.05), (0, 0, up(0.06)))), paint("straw", 0.9, 1.3, 5, [(lambda q, n: np.abs(q[:, 2] - up(0.04)) < 0.02, "red", 1.0)]), np.array((0, 0, up(-0.20))) @ basis + np.array((0.02, 0, 0)), basis)]


def help_():
    """Bowls, one in the other."""
    bowl = cut(ellipsoid((0.24, 0.24, 0.22)), moved(box((1, 1, 1)), (0, 0, 0.52)))
    look = lambda ramp: paint(ramp, 0.3, 1.0, 2, [(lambda q, n: q[:, 2] > -0.045, "white", 1.3)])
    return [part(bowl, look("ornament"), (-0.03, 0, up(z))) for z in (-0.14, 0.00)] + [part(bowl, look("red"), (-0.03, 0, up(0.14)))]


def read():
    pages = union(*[lambda q, s=s: box((0.36, 0.34, 0.05))(np.stack([q[:, 0] - s * 0.18, q[:, 1], q[:, 2] + np.abs(q[:, 0]) * -0.28 + 0.06], -1)) for s in (-1, 1)])
    text = [(lambda q, n: n[:, 2] < 0.4, "ornament", 0.8), (lambda q, n: ((q[:, 1] * 13) % 1 < 0.35) & (np.abs(np.abs(q[:, 0]) - 0.18) < 0.12), "white", -0.6)]
    return [part(pages, paint("white", 0.1, 1.4, 1, text), (0, 0, up(-0.04)), yaw_basis(14))]


PICTURES = {"talk": talk, "comfort": hug, "together": together, "sit": sit, "give": give, "ask": ask, "watch": watch, "warm_up": warm_up, "nap": nap, "tuck_in": tuck_in, "wake": wake, "close": let_sleep,
            "sweep": sweep, "help": help_, "read": read, "story": lambda: _small(items.story_book()), "draw": lambda: _small(items.crayons()), "play": lambda: _small(items.toy_horse()), "race": lambda: _small(items.shagai(), 0.86)}


# --- the ankle bones --------------------------------------------------------------------------------

def _blob(xs, ys, x, y, rx, ry):
    """1 in the middle of it, 0 at its edge, less outside."""
    return 1.0 - ((xs - x) / rx) ** 2 - ((ys - y) / ry) ** 2


def bone(side, ramp="white", size=1.0):
    """From above, as it has fallen. The broad sides are the sheep, which bulges, and the goat, which
    is hollow; the narrow ones the horse, with a wavy ridge, and the camel, with a groove."""
    w, h = BONE
    ys, xs = np.mgrid[0:h, 0:w]
    xs, ys = (xs + 0.5 - w / 2) / size, (ys + 0.5 - h / 2) / size
    if side in ("sheep", "goat"):
        ends = [_blob(xs, ys, s * 7.6, k * 3.9, 4.6, 4.2) for s in (-1, 1) for k in (-1, 1)]
        solid = np.max([*ends, _blob(xs, ys, 0, 0.0, 10.5, 5.6)], 0)
        height = 2.6 * np.sqrt(np.clip(solid, 0, 1)) + 1.4 * np.clip(np.max(ends, 0), 0, 1)
        middle = np.clip(_blob(xs, ys, 0, 0.0, 6.2, 4.4), 0, 1)
        height += (2.6 if side == "sheep" else -4.6) * middle ** 0.7
    else:
        ends = [_blob(xs, ys, s * 8.4, 0.3 * s, 3.9, 4.5) for s in (-1, 1)]
        solid = np.max([*ends, _blob(xs, ys, 0, 0.0, 11.5, 4.2)], 0)
        height = 2.6 * np.sqrt(np.clip(solid, 0, 1))
        if side == "horse":
            height += 2.8 * np.clip(1.0 - np.abs(ys + 1.0 - 2.1 * np.sin(xs * 0.52)) / 1.8, 0, 1) * (np.abs(xs) < 9.5)
        else:
            height -= 4.4 * np.clip(1.0 - np.abs(ys) / 2.3, 0, 1) ** 0.6 * (np.abs(xs) < 7.6)
    dy, dx = np.gradient(height)
    shade = 3.5 + 1.05 * (dx * 0.8 + dy * 1.0) + 0.10 * height
    there = solid > 0.0
    rgba = np.zeros((h, w, 4), np.uint8)
    colours = pal.TABLE[pal.INDEX[ramp]][np.clip(np.floor(shade), 1, 5).astype(int)]
    rgba[there, :3], rgba[there, 3] = colours[there], 255
    ring = np.zeros_like(there)
    ring[1:] |= there[:-1]
    ring[:-1] |= there[1:]
    ring[:, 1:] |= there[:, :-1]
    ring[:, :-1] |= there[:, 1:]
    rgba[ring & ~there] = (*pal.OUTLINE_RGB, 255)
    return Image.fromarray(rgba, "RGBA")


SIDES = ["horse", "camel", "sheep", "goat"]


def _draw(model, w, h):
    return despeckle(render(model, w, h, w / 2, h / 2, reach=4.0, steps=90, shadows=False, clip_ground=False, ambient=0.46, diffuse=0.52, crease=0.05).image())


def build_all(out: Path):
    out.mkdir(parents=True, exist_ok=True)
    for name, model in PICTURES.items():
        _draw(model(), CELL, CELL).save(out / f"{name}.png", optimize=True)
    for side in SIDES:
        bone(side).save(out / f"bone_{side}.png", optimize=True)
    for who, ramp in (("his", "ornament"), ("hers", "red")):        # the two that race are dyed
        bone("horse", ramp, 0.62).crop((5, 4, 23, 16)).save(out / f"racer_{who}.png", optimize=True)
    print("together", len(PICTURES) + len(SIDES) + 2)


if __name__ == "__main__":
    import sys
    build_all(Path(sys.argv[1]))
