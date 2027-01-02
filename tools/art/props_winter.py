"""What the great cold does to the siblings' house: see world/climate/snow_cover.gd for when.
See prop_kit for the axes.
"""
from __future__ import annotations

import numpy as np

import noise
from prop_kit import I, _front, mat, n3, solid, wall_prop
from props_family import CHIMNEY, HOUSE
from render import TILE, box, cone, cut, cylinder, ellipsoid, limb, moved, tile_part, union
from tiles import WALL_H


def _snow(bias=0.3, seed=3):
    return mat("snow", 0.6, seed, bias=bias)


def roof_snow():
    """A thick blanket over the whole roof, with icicles along the eaves. The origin is that of house_roof()."""
    lng, dep = HOUSE[0] * TILE, HOUSE[1] * TILE
    ridge, slope, eave = WALL_H + 1.55, 1.55 / (dep / 2), 0.32
    tilt = np.sqrt(1 + slope * slope)
    cx, cy = CHIMNEY[0] * TILE, CHIMNEY[1] * TILE

    def blanket(p):
        x, y, z = p[..., 0] - lng / 2, np.sqrt((p[..., 1] - dep / 2) ** 2 + 0.05) - 0.2, p[..., 2]
        thick = 0.20 + 0.05 * np.sin(p[..., 0] * 1.7 + 1) * np.cos(p[..., 1] * 1.3)
        up = (z - (ridge - y * slope)) / tilt - 0.05
        edge = np.maximum(np.abs(x) - lng / 2 - eave - 0.05 + 0.6 * np.maximum(up - 0.06, 0) ** 2, y - dep / 2 - eave - 0.06)
        melted = 0.52 - np.hypot(p[..., 0] - cx, (p[..., 1] - cy) * 0.9)           # round the warm chimney
        return np.maximum(np.maximum(np.maximum(up - thick, -up), edge), melted) * 0.8

    rng = np.random.default_rng(12)
    low = ridge - (dep / 2 + eave) * slope
    icicles = []
    for x in np.arange(-eave + 0.1, lng + eave, 0.27):
        if rng.random() < 0.72:
            long = rng.uniform(0.22, 0.75)
            icicles.append(moved(cone(0.012, 0.085, long), (x + rng.uniform(-0.08, 0.08), dep + eave, low - long / 2 + 0.03)))
    return dict(parts=[tile_part(blanket, mat("snow", 1.0, 5, bias=-0.45)), tile_part(union(*icicles), mat("glass", 0.5, 6, bias=2.2), outline=False),
                       tile_part(union(moved(box((0.52, 0.46, 1.9)), (cx, cy, ridge - 0.35)), moved(box((0.62, 0.56, 0.10)), (cx, cy, ridge + 0.62))), "brick")], gaps=1,
                size=(1, 1), height=4.2, sight=False, no_shadow=True, wall="roof", canvas=(520, 400, 220, 150, 18.0, 160))


def _wedge(high, wide, half, seed, axis):
    """Snow the wind has leaned against something at y = -wide / 2: steep there, and running out to the front and the sides."""
    def f(p):
        s, d = (p[..., 0], p[..., 1]) if axis == "x" else (p[..., 1], p[..., 0])
        side = np.clip(1 - np.abs(s) / half, 0, 1)
        out = np.clip((d + wide / 2) / wide, 0, 1)
        wave = noise.fbm((s + 3) / 7, (d + 3) / 7, 7, 64, seed, 1)
        reach = np.clip(1.25 * (side * (2 - side)) ** 0.8 * (0.72 + 0.5 * wave), 0.01, 1.3)
        top = high * np.clip(1 - out / reach, 0, 1) ** 1.35 * np.clip(0.55 + wave * 0.8, 0, 1.2) + 0.02 * (side > 0.02) - 0.02
        return np.maximum(np.maximum((p[..., 2] - top) * 0.45, np.abs(s) - half), np.maximum(-d - wide / 2, d - wide / 2))
    return f


def drift(axis, high=0.60, wide=1.0):
    """Blown against a wall that runs along `axis`, behind it."""
    half, seed = 1.55, 5 if axis == "x" else 8
    size = (2 * half, wide) if axis == "x" else (wide, 2 * half)
    return solid([tile_part(_wedge(high, wide, half, seed + int(high * 10), axis), _snow(-0.1), casts_shadow=False, outline=False)], size, high) | {"solids": [], "slice": axis, "no_shadow": True}


def drift_door():
    """The snow in front of the door of the house, up to the handle."""
    return solid([tile_part(_wedge(1.5, 1.7, 1.75, 3, "y"), _snow(-0.1, 7), casts_shadow=False, outline=False)], (1.7, 3.5), 1.3) | {"solids": [], "slice": "y", "no_shadow": True}


def frost(axis, is_thick):
    """Ferns of ice on the inside of a window; later all of it is white."""
    def ice(p):
        s, z = np.abs(p[..., 0] - TILE / 2), p[..., 2]
        edge = np.minimum(0.50 - s, np.minimum(z - 0.98, 2.06 - z))               # distance from the frame, inwards
        wave = noise.fbm((p[..., 0] + 1) / 2.1, (p[..., 2] + 1) / 2.1, 6, 32, 9 if axis == "n" else 15, 3)
        wide = 0.9 if is_thick else 0.05 + 0.34 * wave + 0.10 * np.clip(1.5 - z, 0, 1)
        hole = 0.0 if not is_thick else 0.15 - np.hypot(s, z - 1.46)               # somebody has breathed a hole into it
        return np.maximum(np.maximum(np.maximum(-edge, edge - wide), hole if is_thick else -1.0), np.abs(p[..., 1] - 0.035) - 0.012) * 0.6

    def m(q, n):
        fern = noise.fbm((q[:, 0] + 1) / 1.3, (q[:, 2] + 1) / 1.3, 9, 32, 4, 3)
        return np.full(len(q), I["snow"]), (fern - 0.5) * 3.4 + 0.1
    return wall_prop([(ice, m)], axis)


def hoar(axis):
    """White fur on a wall nobody heats, thickest in the corners and below."""
    def fur(p):
        s, z = p[..., 0] / TILE, p[..., 2]
        depth = noise.fbm((p[..., 0] + 2) / 3.1, (z + 1) / 3.1, 7, 32, 21 if axis == "n" else 27, 3) - 0.46 - 0.13 * np.clip(z / 1.4, 0, 1) + 0.10 * (z > 2.2)
        return np.maximum(np.maximum(np.abs(p[..., 1] - 0.02) - 0.012, -depth * 0.5), np.maximum(np.maximum(-s, s - 1) * TILE, np.maximum(0.04 - z, z - WALL_H + 0.05))) * 0.6
    return wall_prop([(fur, mat("snow", 1.1, 6, bias=-0.7))], axis)


def wood_rack():
    """Logs to the ceiling, dry and in reach of the stove: the winter in one piece of furniture."""
    lng, dep, h = 1.20, 0.50, 1.66
    posts = union(*[moved(box((0.07, 0.07, h)), (x * (lng / 2 - 0.035), y * (dep / 2 - 0.035), h / 2)) for x in (-1, 1) for y in (-1, 1)],
                  *[moved(box((lng, dep, 0.05)), (0, 0, z)) for z in (0.12, h - 0.04)], moved(box((lng, 0.04, 0.06)), (0, -dep / 2 + 0.03, 0.9)))
    rng = np.random.default_rng(3)
    logs = []
    for row in range(10):
        for i in range(8):
            z = 0.21 + row * 0.128
            x = -0.47 + i * 0.134 + (row % 2) * 0.05
            if x < 0.52 and (row < 9 or i in (1, 2, 5)):
                out = rng.uniform(-0.03, 0.05)
                logs.append(limb((x, -0.20, z), (x, 0.19 + out, z), rng.uniform(0.056, 0.066)))

    def bark(q, n):
        end = n[:, 1] > 0.6
        ring = (np.sin(np.hypot(q[:, 0] % 0.134 - 0.067, q[:, 2] % 0.128 - 0.064) * 150) > 0.5) * 0.5
        return np.where(end, I["pack"], I["greywood"]), np.where(end, 1.3 - ring + (n3(q, 7, 5) - 0.5) * 1.2, (n3(q, 8, 5) - 0.5) * 1.6 + 0.2)
    return solid([_front("y", posts, mat("wood", 0.8, 3, bias=0.6)), _front("y", union(*logs), bark)], (lng, dep), h, "y")


CATALOGUE = {
    "roof_snow": roof_snow, "drift_x": lambda: drift("x"), "drift_y": lambda: drift("y"), "drift_deep_x": lambda: drift("x", 1.05, 1.25), "drift_deep_y": lambda: drift("y", 1.05, 1.25), "drift_door": drift_door,
    "frost_n": lambda: frost("n", False), "frost_w": lambda: frost("w", False), "frost_thick_n": lambda: frost("n", True), "frost_thick_w": lambda: frost("w", True),
    "hoar_n": lambda: hoar("n"), "wood_rack_y": wood_rack,
}
