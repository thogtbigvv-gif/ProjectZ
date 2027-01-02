"""Ground, snow-overlay, decal and wall atlases.

Ground textures are evaluated in continuous tile space with period 4, so painting
atlas column (x mod 4) + 4 * (y mod 4) at cell (x, y) is seamless and never shows
a one-tile repeat.
"""
from __future__ import annotations

import json
from pathlib import Path

import numpy as np
from PIL import Image

import noise
import palette as pal
from render import TILE, Part, box, cut, ellipsoid, limb, moved, render, tile_part, union
from sheet import PICTURES, PROPS_WIDTH

TW, TH, PERIOD = 64, 32, 4
I = pal.INDEX

_ys, _xs = np.mgrid[0:TH, 0:TW]
_dx, _dy = _xs + 0.5 - TW / 2, _ys + 0.5
LU = (_dx / (TW / 2) + _dy / (TH / 2)) / 2      # local tile coords 0..1
LV = (_dy / (TH / 2) - _dx / (TW / 2)) / 2
DIAMOND = (LU >= 0) & (LU < 1) & (LV >= 0) & (LV < 1)


def _colour(ramp, level):
    return pal.TABLE[ramp, np.clip(np.floor(level), 0, 5).astype(int)]


# --- ground materials: (u, v) in tiles -> (ramp array, level array) ---------------
def _full(u, name):
    return np.full(u.shape, I[name])


def snow(u, v):
    n = noise.fbm(u, v, 2, PERIOD, 1, 3)
    drift = noise.value(u + 0.35 * v, v, 1, PERIOD, 7)
    lvl = 4.35 + (n - 0.5) * 1.5 + (drift - 0.5) * 0.9
    lvl += (noise.cells(u, v, 16, PERIOD, 5) > 0.985) * 1.0
    return _full(u, "snow"), np.clip(lvl, 3.0, 5.9)


def drift(u, v):
    """Deep snow: the wind has heaped it into waves. Slows everybody down."""
    bend = noise.fbm(u, v, 1, PERIOD, 9, 2)
    wave = (u * 0.75 + v * 1.25 + bend * 1.6) * 1.0 % 1        # whole numbers of waves per period keep it seamless
    n = noise.fbm(u, v, 4, PERIOD, 10, 2)
    deep = np.clip((noise.fbm(u, v, 1, PERIOD, 12, 2) - 0.36) * 5, 0, 1)       # waves die out and begin again
    lvl = 4.7 - 2.4 * deep * np.clip((wave - 0.55) / 0.35, 0, 1) * (wave < 0.93) + (n - 0.5) * 1.3
    return _full(u, "snow"), np.clip(lvl, 1.8, 5.9)


def trampled(u, v):
    n = noise.fbm(u, v, 3, PERIOD, 21, 3)
    c = noise.cells(u, v, 12, PERIOD, 22)
    r = np.where(n + (c - 0.5) * 0.16 > 0.53, I["snow"], I["dirt"])
    lvl = np.where(r == I["snow"], 2.6 + (n - 0.5) * 5, 2.9 + (n - 0.42) * 6 + (c > 0.9) * 1.0)
    return r, np.clip(lvl, 1.2, 4.4)


def asphalt(u, v):
    n = noise.fbm(u, v, 2, PERIOD, 31, 3)
    c = noise.cells(u, v, 18, PERIOD, 32)
    crack = np.abs(noise.fbm(u, v, 2, PERIOD, 35, 2) - 0.5) < 0.008
    lvl = 2.5 + (n - 0.5) * 2.2 + (c > 0.94) * 0.9 - (c < 0.05) * 0.8 - crack * 1.6
    return _full(u, "asphalt"), lvl


def pavers(u, v):
    fu, fv = (u * 3) % 1, (v * 3) % 1
    seam = (fu < 0.10) | (fv < 0.10)
    tone = noise.cells(u, v, 3, PERIOD, 41)
    n = noise.fbm(u, v, 3, PERIOD, 42, 2)
    return _full(u, "concrete"), 3.1 + (tone - 0.5) * 0.9 + (n - 0.5) * 1.3 - seam * 1.2


def screed(u, v):
    n = noise.fbm(u, v, 2, PERIOD, 51, 3)
    stain = noise.value(u, v, 1, PERIOD, 52) > 0.70
    c = noise.cells(u, v, 14, PERIOD, 53)
    return _full(u, "concrete"), 2.3 + (n - 0.5) * 1.4 - stain * 0.7 + (c > 0.95) * 0.8


def boards(u, v):
    k = np.floor(v * 5)
    fv = (v * 5) % 1
    joint = np.abs(((u + (k % 3) * 0.37) % 1) - 0.5) < 0.018
    tone = noise.cells(u * 0 + k / 5 + 0.05, v * 0 + np.floor(u + (k % 3) * 0.37 + 0.5) + 0.5, 5, PERIOD * 2, 61)
    grain = noise.value(u * 0.5, v * 3, 8, 24, 62)
    return _full(u, "wood"), 3.0 + (tone - 0.5) * 1.1 + (grain - 0.5) * 0.9 - ((fv < 0.14) | joint) * 1.3


def lino(u, v):
    chk = (np.floor(u * 4) + np.floor(v * 4)) % 2
    n = noise.fbm(u, v, 3, PERIOD, 71, 2)
    worn = noise.value(u, v, 1, PERIOD, 73) > 0.72
    r = np.where(chk > 0, I["plaster"], I["green"])
    return r, np.where(chk > 0, 3.2, 3.0) + (n - 0.5) * 1.3 - worn * 0.7


def rug(u, v):
    fu, fv = u % 1, v % 1
    d = np.minimum(np.minimum(fu, 1 - fu), np.minimum(fv, 1 - fv))
    lozenge = np.abs(fu - 0.5) + np.abs(fv - 0.5)
    r = np.where((d > 0.10) & (d < 0.16), I["sash"], I["blood"])
    r = np.where(np.abs(lozenge - 0.24) < 0.045, I["ornament"], r)
    r = np.where(lozenge < 0.09, I["sash"], r)
    c = noise.cells(u, v, 16, PERIOD, 81)
    return r, 3.0 + (c - 0.5) * 1.2 - (r == I["sash"]) * 0.8


def shirdeg(u, v):
    """Quilted felt on the floor, as in a ger: white, with brown horns stitched on and a dark border."""
    fu, fv = u % 1 - 0.5, v % 1 - 0.5
    d = 0.5 - np.maximum(np.abs(fu), np.abs(fv))
    r, lvl = _full(u, "felt"), 4.3 + (noise.cells(u, v, 16, PERIOD, 88) - 0.5) * 1.0
    horn = np.minimum(np.abs(np.hypot(np.abs(fu) - 0.15, fv - 0.10) - 0.10), np.abs(np.hypot(np.abs(fu) - 0.15, fv + 0.10) - 0.10)) < 0.028
    middle = np.abs(fu) + np.abs(fv) < 0.07
    stitched = (horn | middle) & (d > 0.12)
    border = (d > 0.035) & (d < 0.085)
    r = np.where(stitched, I["pack"], np.where(border, I["blood"], r))
    return r, np.where(stitched, 2.6, np.where(border, 3.0, lvl)) - (d < 0.035) * 1.0


def roof(u, v):
    n = noise.fbm(u, v, 2, PERIOD, 95, 3)
    cover = n + (noise.cells(u, v, 14, PERIOD, 96) - 0.5) * 0.08 > 0.42
    r, lvl = snow(u, v)
    return np.where(cover, r, I["asphalt"]), np.where(cover, lvl - 0.35, 1.9 + n * 1.5)


def parquet(u, v):
    """Herringbone, waxed until it shines."""
    k = 5.0
    a, b = (u + v) * k / 2, (u - v) * k / 2
    left = np.floor(a) % 2 == 0
    stave = np.where(left, np.floor((u - v) * k), np.floor((u + v) * k))
    edge = np.where(left, ((u - v) * k) % 1, ((u + v) * k) % 1)
    tone = noise.cells((stave % 20) / 20 + 0.01, (np.floor(a) % 20) / 20 + 0.01, 20, 20, 91)
    shine = noise.value(u, v, 2, PERIOD, 93) > 0.62
    return _full(u, "pack"), 2.9 + (tone - 0.5) * 1.5 - (edge < 0.14) * 1.1 - ((a % 1) < 0.05) * 0.9 + shine * 0.5


def ulzii(u, v):
    """A knotted carpet, deep blue, with the endless knot in gold."""
    fu, fv = np.abs(u % 1 - 0.5), np.abs(v % 1 - 0.5)
    d, c = np.maximum(fu, fv), fu + fv
    r, b = _full(u, "jeans"), 2.9 + (noise.value(u, v, 40, PERIOD * 40, 95) - 0.5) * 1.0
    border = (d > 0.40) & (d < 0.46)
    r[border], b[border] = I["sash"], 3.6
    field = d >= 0.46
    r[field], b[field] = I["blood"], 3.2
    knot = (np.abs(c - 0.30) < 0.030) | (np.abs(c - 0.17) < 0.028) | (np.abs(np.abs(fu - fv) - 0.10) < 0.022) & (c < 0.30)
    r[knot & (d < 0.38)], b[knot & (d < 0.38)] = I["sash"], 4.0
    return r, b


GROUND = {"snow": snow, "trampled": trampled, "asphalt": asphalt, "pavers": pavers, "screed": screed, "boards": boards, "lino": lino, "rug": rug, "roof": roof, "drift": drift, "shirdeg": shirdeg, "parquet": parquet, "ulzii": ulzii}


def ground_atlas() -> Image.Image:
    img = np.zeros((TH * len(GROUND), TW * PERIOD**2, 4), np.uint8)
    for row, fn in enumerate(GROUND.values()):
        for col in range(PERIOD**2):
            r, lvl = fn(LU + col % PERIOD, LV + col // PERIOD)
            cell = img[row * TH:(row + 1) * TH, col * TW:(col + 1) * TW]
            cell[..., :3], cell[..., 3] = _colour(r, lvl), 255 * DIAMOND
    return Image.fromarray(img, "RGBA")


def snow_overlay_atlas() -> Image.Image:
    """Rows = 4x4 position, columns = corner mask (1 top, 2 right, 4 bottom, 8 left)."""
    img = np.zeros((TH * PERIOD**2, TW * 16, 4), np.uint8)
    for row in range(PERIOD**2):
        u, v = LU + row % PERIOD, LV + row // PERIOD
        r, lvl = snow(u, v)
        wobble = (noise.fbm(u, v, 3, PERIOD, 91, 3) - 0.5) * 0.95
        for m in range(16):
            top, right, bottom, left = m & 1, (m >> 1) & 1, (m >> 2) & 1, (m >> 3) & 1
            f = (top * (1 - LU) + right * LU) * (1 - LV) + (left * (1 - LU) + bottom * LU) * LV
            g = f + wobble * (0.0 if m in (0, 15) else 1.0)
            a = g > 0.5
            edge = a & (g < 0.60) & (m != 15)
            lv = np.where(edge, lvl - 1.4, lvl)
            cell = img[row * TH:(row + 1) * TH, m * TW:(m + 1) * TW]
            cell[..., :3], cell[..., 3] = _colour(r, lv), 255 * (a & DIAMOND & (m > 0))
            rim = (g > 0.40) & ~a & DIAMOND & (m not in (0, 15))
            cell[rim] = (*pal.TABLE[I["snow"], 1], 90)
    return Image.fromarray(img, "RGBA")


def snow_rise(size: int = 256) -> Image.Image:
    """In which order deep snow covers the ground, see deep_snow.gdshader: every grey is as common as any other."""
    v, u = (np.mgrid[0:size, 0:size] + 0.5) / size
    high = noise.fbm(u, v, 6, 1, 33, 4)
    rank = np.empty(size * size)
    rank[np.argsort(high, axis=None)] = np.linspace(1, 255, size * size)
    return Image.fromarray(rank.reshape(size, size).astype(np.uint8), "L")


def snow_mask(overlay: Image.Image) -> Image.Image:
    """White where snow is to be seen: the ground atlas, and below it the snow overlay."""
    ground = np.zeros((TH * len(GROUND), TW * PERIOD**2), bool)
    for row, fn in enumerate(GROUND.values()):
        for col in range(PERIOD**2):
            r, _ = fn(LU + col % PERIOD, LV + col // PERIOD)
            ground[row * TH:(row + 1) * TH, col * TW:(col + 1) * TW] = (r == I["snow"]) & DIAMOND
    return Image.fromarray(np.vstack([ground, np.array(overlay)[..., 3] == 255]))


def decal_atlas() -> tuple[Image.Image, list[str]]:
    u, v = LU, LV
    c = noise.cells(u, v, 18, 1, 5)
    worn = noise.fbm(u, v, 5, 1, 15, 2) > 0.40
    cells: list[tuple[str, np.ndarray, np.ndarray, np.ndarray]] = []

    def add(name, mask, ramp, level, alpha=255):
        lv = np.broadcast_to(np.asarray(level, float), u.shape)
        cells.append((name, mask & DIAMOND, _colour(np.full(u.shape, I[ramp]), lv), np.full(u.shape, alpha)))

    add("lane_x", (np.abs(v - 0.03) < 0.045) & (u > 0.15) & (u < 0.85) & worn, "white", 3.4)
    add("lane_y", (np.abs(u - 0.03) < 0.045) & (v > 0.15) & (v < 0.85) & worn, "white", 3.4)
    add("zebra_x", ((v * 2) % 1 < 0.5) & worn & (u > 0.06) & (u < 0.94), "white", 3.6)
    add("zebra_y", ((u * 2) % 1 < 0.5) & worn & (v > 0.06) & (v < 0.94), "white", 3.6)
    for name, a, b in (("track_x", v, u), ("track_y", u, v)):
        wob = 0.02 * np.sin(b * 2 * np.pi)
        m = (np.abs(a - 0.28 + wob) < 0.05) | (np.abs(a - 0.80 + wob) < 0.05)
        add(name, m & (c > 0.12), "snow", np.where(c > 0.7, 2.6, 1.6), 125)
    for name, s, w in (("steps_x", u, v), ("steps_y", v, u)):
        m = np.zeros(u.shape, bool)
        for k in range(3):
            for side, off in ((0.42, 0.0), (0.56, 0.166)):
                m |= ((s - (k / 3 + off + 0.08)) / 0.065) ** 2 + ((w - side) / 0.035) ** 2 < 1
        add(name, m, "snow", 2.4, 230)
    rng = np.random.default_rng(4)
    for k in range(3):
        m = np.zeros(u.shape, bool)
        lv = np.full(u.shape, 2.0)
        for _ in range(3 + k * 2):
            bx, by = rng.integers(16, 48), rng.integers(10, 25)
            for _ in range(5):
                lean, height = rng.uniform(-0.5, 0.5), rng.integers(3, 7)
                shade = rng.uniform(1.4, 4.2)
                for q in range(height):
                    x, y = int(bx + lean * q), by - q
                    if 0 <= y < TH and 0 <= x < TW:
                        m[y, x], lv[y, x] = True, shade
        add(f"grass_{k}", m, "straw", lv)
    m = (np.hypot(u - 0.5, v - 0.5) < 0.30)
    ring = (np.hypot(u - 0.5, v - 0.5) > 0.24) | (((u * 9) % 1 < 0.35) ^ ((v * 9) % 1 < 0.35))
    add("manhole", m, "metal", np.where(ring, 1.4, 2.4))
    blob = np.hypot(u - 0.5, (v - 0.5)) + (noise.fbm(u, v, 4, 1, 8, 2) - 0.5) * 0.55
    add("blood", blob < 0.24, "blood", np.where(blob < 0.13, 1.4, 2.3), 225)
    add("blood_drag", (np.abs(v - 0.5 + 0.05 * np.sin(u * 7)) < 0.09) & (noise.fbm(u * 0.5, v * 2, 6, 4, 9, 2) > 0.42), "blood", 1.9, 215)
    paper = np.zeros(u.shape, bool)
    lv = np.full(u.shape, 3.5)
    for _ in range(6):
        a, b, w, h = *rng.uniform(0.15, 0.8, 2), *rng.uniform(0.03, 0.08, 2)
        q = (np.abs(u - a) < w) & (np.abs(v - b) < h)
        paper |= q
        lv[q] = rng.uniform(2, 4.6)
    add("litter", paper, "white", lv)
    rub = np.zeros(u.shape, bool)
    lv = np.full(u.shape, 2.0)
    for _ in range(16):
        a, b, r = *rng.uniform(0.15, 0.85, 2), rng.uniform(0.02, 0.06)
        q = np.hypot(u - a, v - b) < r
        rub |= q
        lv[q] = np.where((v - u)[q] > (b - a), 1.6, 3.8)
    add("rubble", rub, "concrete", lv)
    img = np.zeros((TH, TW * len(cells), 4), np.uint8)
    for i, (_, mask, rgb, alpha) in enumerate(cells):
        cell = img[:, i * TW:(i + 1) * TW]
        cell[..., :3], cell[..., 3] = rgb, alpha * mask
    return Image.fromarray(img, "RGBA"), [n for n, *_ in cells]


# --- walls --------------------------------------------------------------------------
WALL_H, STUB_H, FENCE_H, THICK = 2.60, 0.30, 1.55, 0.14
DOOR_W, DOOR_H = 1.06, 2.05
WCELL_W, WCELL_H, WBASE = 24, 104, 84     # half-tile cell; WBASE = row of the tile's top vertex
WALLS_PER_BLOCK = 14                       # ten blocks of them fit beside the props, see sheet.py and Building.wall_tile()


def _face(q):
    """Wall-local coords: s along the wall (0..TILE), z height."""
    return q[:, 0], q[:, 2]


def skin_panel(kind, seed, axis):
    """Soviet prefab concrete panel. "ext" kept its yellowish plaster, "grey" never had any, and of the
    paint on "green" about half is left."""
    base, worn = {"ext": ("ochre", None), "grey": ("concrete", None), "green": ("concrete", "green")}[kind]

    def f(q, n):
        s, z = _face(q)
        k = s / TILE
        r = np.full(len(q), I[base])
        b = (noise.fbm(k, z / 2.6, 4, 1, seed, 3) - 0.5) * 1.5 + (0.35 if kind == "ext" else 0.95)
        if worn:
            left = noise.fbm(k, z / 2.6, 3, 1, seed + 7, 3) < 0.60
            r[left], b[left] = I[worn], b[left] - 0.15
        streak = (noise.value(k, k * 0, 10, 1, seed + 3) > 0.72) & (noise.value(k, z / 2.6, 3, 1, seed + 4) > 0.45)
        b -= streak * 0.8
        b -= ((k < 0.03) | (k > 0.97)) * 1.3
        b -= (z > WALL_H - 0.07) * 1.4
        plinth = z < 0.38
        r[plinth] = I["concrete"]
        b[plinth] -= 0.7 if kind == "ext" else 1.1
        front = n[:, 1] > 0.5
        snowcap = n[:, 2] > 0.5
        r[snowcap], b[snowcap] = I["concrete"], -1.6
        b[~front & ~snowcap] -= 0.3
        return r, b
    return f


def skin_painted(name, lower, seed):
    """Two-tone institutional interior: oil paint below, whitewash above."""
    def f(q, n):
        s, z = _face(q)
        k = s / TILE
        r = np.where(z < 1.15, I[lower], I[name])
        b = (noise.fbm(k, z / 2.6, 3, 1, seed, 3) - 0.5) * 1.2 + np.where(z < 1.15, 0.0, 0.1)
        b -= (np.abs(z - 1.15) < 0.035) * 1.0
        b -= (z < 0.10) * 1.4
        b -= (noise.value(k, z / 2.6, 5, 1, seed + 9) > 0.82) * 0.9
        top = n[:, 2] > 0.5
        r[top], b[top] = I["concrete"], -2.2
        return r, b
    return f


def skin_wallpaper(seed):
    def f(q, n):
        s, z = _face(q)
        k = s / TILE
        stripe = ((k * 6) % 1) < 0.28
        dot = (((k * 6) % 1) > 0.52) & (((k * 6) % 1) < 0.76) & (((z * 4.2 + np.floor(k * 6) * 0.5) % 1) < 0.30)
        r = np.full(len(q), I["wallpaper"])
        b = (noise.fbm(k, z / 2.6, 3, 1, seed, 3) - 0.5) * 1.1 - stripe * 0.6 + dot * 0.7
        skirting = z < 0.14
        r[skirting], b[skirting] = I["wood"], -0.4
        peeled = noise.fbm(k, z / 2.6, 3, 1, seed + 2, 2) > 0.70
        r[peeled & ~skirting] = I["plaster"]
        top = n[:, 2] > 0.5
        r[top], b[top] = I["concrete"], -2.2
        return r, b
    return f


def skin_olive(seed):
    """Wallpaper with broad stripes, and a paler patch where a wardrobe or a picture was."""
    def f(q, n):
        s, z = _face(q)
        k = s / TILE
        stripe = ((k * 4) % 1) < 0.5
        r = np.where(stripe, I["straw"], I["ochre"])
        b = (noise.fbm(k, z / 2.6, 3, 1, seed, 3) - 0.5) * 1.1 - 0.35 - (((k * 4) % 0.5) < 0.05) * 0.8
        b += ((np.abs(k - 0.5) < 0.22) & (np.abs(z - 1.55) < 0.28)) * 0.55
        damp = noise.fbm(k, z / 2.6, 3, 1, seed + 2, 2) + (z > 2.1) * 0.08 > 0.70
        r[damp] = I["concrete"]
        skirting = z < 0.14
        r[skirting], b[skirting] = I["wood"], -0.4
        top = n[:, 2] > 0.5
        r[top], b[top] = I["concrete"], -2.2
        return r, b
    return f


def skin_blue(seed):
    """Wallpaper with small diamonds, as half the block had it."""
    def f(q, n):
        s, z = _face(q)
        k = s / TILE
        d = np.abs(((k * 5) % 1) - 0.5) + np.abs(((z * 3.4) % 1) - 0.5)
        r = np.full(len(q), I["ornament"])
        b = (noise.fbm(k, z / 2.6, 3, 1, seed, 3) - 0.5) * 1.1 - 0.2 + (np.abs(d - 0.36) < 0.07) * 0.8 + (d < 0.10) * 0.8
        torn = noise.fbm(k, z / 2.6, 3, 1, seed + 2, 2) > 0.68
        r[torn], b[torn] = I["plaster"], -0.3
        skirting = z < 0.14
        r[skirting], b[skirting] = I["wood"], -0.4
        top = n[:, 2] > 0.5
        r[top], b[top] = I["concrete"], -2.2
        return r, b
    return f


def skin_sooty(seed):
    """Where a stove stood without a chimney: bare plaster, black towards the ceiling, paper in strips."""
    def f(q, n):
        s, z = _face(q)
        k = s / TILE
        r = np.full(len(q), I["plaster"])
        soot = np.clip((z - 1.0) / 1.5, 0, 1)
        b = (noise.fbm(k, z / 2.6, 3, 1, seed, 3) - 0.5) * 1.7 - 0.7 - soot * (1.1 + noise.fbm(k, z / 2.6, 3, 1, seed + 3, 2))
        strip = noise.fbm(k, z / 5.2, 5, 1, seed + 2, 2) > 0.62
        r[strip] = I["wallpaper"]
        skirting = z < 0.12
        r[skirting], b[skirting] = I["wood"], -1.0
        top = n[:, 2] > 0.5
        r[top], b[top] = I["concrete"], -2.2
        return r, b
    return f


def skin_lime(seed):
    """Outside of the family's house: whitewash over brick, renewed every spring but the last."""
    def f(q, n):
        s, z = _face(q)
        k = s / TILE
        r = np.full(len(q), I["white"])
        b = (noise.fbm(k, z / 2.6, 3, 1, seed, 3) - 0.5) * 1.6 - 0.35
        b -= (noise.value(k, z / 2.6, 2, 1, seed + 4) > 0.66) * 0.5
        bare = noise.fbm(k, z / 2.6, 4, 1, seed + 5, 3) + (z < 0.7) * 0.06 > 0.665
        r[bare], b[bare] = I["brick"], np.where((z / 0.13) % 1 < 0.24, -0.6, 0.2)[bare]
        trim = (z > WALL_H - 0.16) & (z < WALL_H - 0.06)
        r[trim], b[trim] = I["blue"], 0.5
        base = z < 0.36
        r[base], b[base] = I["concrete"], -0.7
        top = n[:, 2] > 0.5
        r[top], b[top] = I["concrete"], -1.8
        return r, b
    return f


def skin_clad(seed):
    """The same after he has seen to it: fresh whitewash above, a skirt of planks stuffed with felt below,
    and the snow heaped against it."""
    def f(q, n):
        s, z = _face(q)
        k = s / TILE
        r = np.full(len(q), I["white"])
        b = (noise.fbm(k, z / 2.6, 3, 1, seed, 3) - 0.5) * 1.1 + 0.25
        trim = (z > WALL_H - 0.16) & (z < WALL_H - 0.06)
        r[trim], b[trim] = I["blue"], 0.9
        skirt = z < 0.92
        row = np.floor(z / 0.155)
        joint = ((k + (row % 3) * 0.33) % 1) < 0.018
        tone = noise.cells(np.floor(k + (row % 3) * 0.33) / 8 + 0.01, row / 8 + 0.01, 8, 1, seed + 2)
        r[skirt], b[skirt] = I["wood"], (0.9 + (tone - 0.5) * 1.2 - ((z / 0.155) % 1 < 0.17) * 1.3 - joint * 1.2)[skirt]
        rail = (z > 0.90) & (z < 0.99)
        r[rail], b[rail] = I["blue"], 0.3
        heap = z < 0.20 + 0.12 * noise.value(k, k * 0, 4, 1, seed + 3)
        r[heap], b[heap] = I["snow"], 0.1
        top = n[:, 2] > 0.5
        r[top], b[top] = I["concrete"], -1.8
        return r, b
    return f


def skin_cosy(seed):
    """Inside of it: boards below, wallpaper with small flowers above."""
    def f(q, n):
        s, z = _face(q)
        k = s / TILE
        r = np.full(len(q), I["straw"])
        i, m = (k * 5) % 1, ((z * 3.3 + np.floor(k * 5) * 0.5) % 1)
        b = (noise.fbm(k, z / 2.6, 3, 1, seed, 3) - 0.5) * 0.9 + 0.55
        flower = np.hypot(i - 0.5, (m - 0.5) * 0.8) < 0.17
        r[flower], b[flower] = I["deel"], 1.3
        panel = z < 0.92
        r[panel] = I["wood"]
        b[panel] = ((noise.cells(np.floor(k * 9) / 9 + 0.01, k * 0 + 0.5, 9, 1, seed + 1) - 0.5) * 0.9 + 0.75 - (((k * 9) % 1) < 0.14) * 1.2)[panel]
        rail = np.abs(z - 0.92) < 0.04
        r[rail], b[rail] = I["pack"], 0.8
        b[z < 0.12] -= 0.8
        top = n[:, 2] > 0.5
        r[top], b[top] = I["concrete"], -2.2
        return r, b
    return f


def _horns(x, z, size):
    """The ram's horn of Mongolian ornament, as a test."""
    u, v = np.abs(x) / size, z / size
    curl = np.abs(np.hypot(u - 0.42, v - 0.10) - 0.30) < 0.13
    return (curl & ~((u > 0.42) & (v < 0.0) & (v > -0.26))) | ((u < 0.12) & (v > -0.62) & (v < 0.45)) | ((np.abs(v + 0.55) < 0.11) & (u < 0.5))


def skin_fine(seed):
    """Inside, as in the houses of old masters: carved panels below, a frieze of horns, cream above."""
    def f(q, n):
        s, z = _face(q)
        k = s / TILE
        r, b = np.full(len(q), I["sash"]), (noise.fbm(k, z / 2.6, 3, 1, seed, 2) - 0.5) * 0.5 + 1.0
        stripe = np.abs((k * 6) % 1 - 0.5) < 0.05
        b[stripe] -= 0.5
        low = z < 1.10
        u, v = (k * 3) % 1 - 0.5, (z - 0.55) / 0.42
        r[low], b[low] = I["orange"], ((noise.value(k * 2, z * 3, 9, 64, seed + 1) - 0.5) * 0.8 + 0.1)[low]
        edge = low & (np.maximum(np.abs(u) / 0.42, np.abs(v)) > 0.84) & (np.maximum(np.abs(u) / 0.42, np.abs(v)) < 1.0)
        b[edge] += 1.3
        gap = low & (np.maximum(np.abs(u) / 0.42, np.abs(v)) >= 1.0)
        b[gap] -= 0.5
        carved = low & _horns(u * TILE / 3, z - 0.55, 0.20)
        r[carved], b[carved] = I["sash"], 1.3
        frieze = (z > 1.10) & (z < 1.30)
        r[frieze], b[frieze] = I["blue"], 1.0
        wave = frieze & (np.abs(z - 1.20 - 0.045 * np.sin(k * 2 * np.pi * 6)) < 0.022)
        r[wave], b[wave] = I["white"], 1.3
        rail = (np.abs(z - 1.10) < 0.025) | (np.abs(z - 1.30) < 0.025) | (np.abs(z - WALL_H + 0.10) < 0.05)
        r[rail], b[rail] = I["pack"], 1.0
        foot = z < 0.10
        r[foot], b[foot] = I["pack"], -0.4
        top = n[:, 2] > 0.5
        r[top], b[top] = I["concrete"], -2.2
        return r, b
    return f


def skin_ornate(seed):
    """The facade painted white and blue, with a meander along the foot and horns under the eaves."""
    def f(q, n):
        s, z = _face(q)
        k = s / TILE
        r, b = np.full(len(q), I["white"]), (noise.fbm(k, z / 2.6, 3, 1, seed, 3) - 0.5) * 0.5 + 0.9
        band = z > WALL_H - 0.44
        r[band], b[band] = I["blue"], 0.8
        horn = band & _horns((k * 4) % 1 * TILE / 4 - TILE / 8, z - WALL_H + 0.20, 0.17)
        r[horn], b[horn] = I["white"], 1.3
        low = z < 0.86
        r[low], b[low] = I["blue"], ((noise.value(k, z, 6, 64, seed + 2) - 0.5) * 0.4 + 0.5)[low]
        a, c = (k * 8) % 1, (z - 0.56) / 0.20
        meander = (c > 0) & (c < 1) & (((c > 0.80) & (a < 0.84)) | (a < 0.16) | ((a > 0.68) & (a < 0.84) & (c > 0.30)) | ((c > 0.30) & (c < 0.50) & (a > 0.34) & (a < 0.84)) | ((c < 0.18) & (a > 0.84)))
        r[meander], b[meander] = I["white"], 1.1
        rail = (np.abs(z - 0.86) < 0.035) | (np.abs(z - WALL_H + 0.44) < 0.03)
        r[rail], b[rail] = I["sash"], 1.2
        heap = z < 0.14 + 0.10 * noise.value(k, k * 0, 4, 1, seed + 3)
        r[heap], b[heap] = I["snow"], 0.1
        top = n[:, 2] > 0.5
        r[top], b[top] = I["concrete"], -1.8
        return r, b
    return f


def skin_brick(seed, paint=None):
    def f(q, n):
        s, z = _face(q)
        k = s / TILE
        row = np.floor(z / 0.13)
        fs = ((k * 5 + (row % 2) * 0.5) % 1)
        mortar = (fs < 0.10) | ((z / 0.13) % 1 < 0.24)
        tone = noise.cells(np.floor(k * 5 + (row % 2) * 0.5) / 5 + 0.01, row / 20 + 0.001, 20, 1, seed)
        b = (tone - 0.5) * 1.1 - mortar * 0.8 + (noise.fbm(k, z / 2.6, 3, 1, seed + 1, 2) - 0.5) * 1.0 + 0.2
        r = np.full(len(q), I["brick"])
        if paint:
            flake = noise.fbm(k, z / 2.6, 4, 1, seed + 5, 3) > 0.60
            r = np.where(flake, I["brick"], I[paint])
            b = np.where(flake, b - 0.2, (noise.fbm(k, z / 2.6, 3, 1, seed + 6, 2) - 0.5) * 1.2 - mortar * 0.35 + 0.1)
        base = z < 0.32
        r[base], b[base] = I["concrete"], -0.8
        top = n[:, 2] > 0.5
        r[top], b[top] = I["concrete"], -1.8
        return r, b
    return f


def skin_planks(seed):
    """Weathered hashaa boards."""
    def f(q, n):
        s, z = _face(q)
        k = s / TILE
        i = np.floor(k * 8)
        gap = ((k * 8) % 1) < 0.16
        tone = noise.cells(i / 8 + 0.01, i * 0 + 0.5, 8, 1, seed)
        grain = noise.value(k * 2, z * 0.25, 16, 2, seed + 1)
        r = np.where(tone > 0.55, I["greywood"], I["wood"])
        b = (tone - 0.5) * 1.3 + (grain - 0.5) * 0.9 - gap * 1.7
        rail = (np.abs(z - 0.35) < 0.05) | (np.abs(z - 1.20) < 0.05)
        b = np.where(rail & ~gap, b - 0.5, b)
        rime = z < 0.10 + 0.10 * noise.value(k, k * 0, 5, 1, seed + 3)
        r[rime], b[rime] = I["snow"], -0.3
        top = n[:, 2] > 0.5
        r[top], b[top] = I["snow"], 0.0
        return r, b
    return f


def skin_sheets(seed):
    """Fence of corrugated roofing sheets, as in newer hashaa."""
    def f(q, n):
        s, z = _face(q)
        k = s / TILE
        sheet = np.floor(k * 2)
        r = np.where(noise.cells(sheet / 2 + 0.01, sheet * 0 + 0.5, 2, 1, seed) > 0.5, I["blue"], I["metal"])
        b = np.sin(k * 2 * np.pi * 9) * 0.75 + (noise.fbm(k, z / 2.6, 3, 1, seed + 1, 2) - 0.5) * 1.2
        rust = noise.fbm(k, z / 2.6, 4, 1, seed + 2, 3) + (z < 0.35) * 0.12 > 0.60
        r[rust] = I["rust"]
        b[((k * 2) % 1) < 0.05] -= 1.6
        rime = z < 0.09 + 0.10 * noise.value(k, k * 0, 5, 1, seed + 3)
        r[rime], b[rime] = I["snow"], -0.3
        top = n[:, 2] > 0.5
        r[top], b[top] = I["snow"], 0.0
        return r, b
    return f


def fence_low():
    """Pickets one can look over, but not climb."""
    pickets = [moved(box((0.10, 0.04, 0.86 + 0.07 * ((i * 5) % 3 - 1))), (0.12 + i * 0.235, -THICK / 2, 0.43)) for i in range(6) if i != 3]
    rails = [moved(box((TILE, 0.05, 0.08)), (TILE / 2, -THICK / 2 - 0.03, z)) for z in (0.25, 0.66)]
    return [(union(*pickets), "greywood"), (union(*rails), "wood")]


def fence_iron():
    """Sheets of iron taller than a man, painted, between posts, with points along the top."""
    top = 2.10

    def sheets(q, n):
        s, z = _face(q)
        r, b = np.full(len(q), I["jacket"]), np.sin(s * 2 * np.pi * 5.0 / TILE * 1.6) * 0.5 + (noise.value(s, z, 5, 64, 7) - 0.5) * 0.5 + 1.0
        horn = _horns(s - TILE / 2, z - 1.15, 0.34)
        r[horn], b[horn] = I["sash"], 0.9
        low = z < 0.16
        r[low], b[low] = I["snow"], 0.1
        return r, b
    slab = moved(box((TILE, 0.06, top)), (TILE / 2, -THICK / 2, top / 2))
    rails = union(*[moved(box((TILE, 0.11, 0.07)), (TILE / 2, -THICK / 2, z)) for z in (0.42, 1.80)])
    post = moved(box((0.10, 0.13, top + 0.06)), (0.05, -THICK / 2, top / 2))
    points = union(*[limb((a, -THICK / 2, top - 0.03), (a, -THICK / 2, top + 0.20), 0.020) for a in np.linspace(0.16, TILE - 0.10, 7)])
    return [(slab, sheets), (rails, "metal"), (post, "dark"), (points, "metal")]


def fence_fort():
    """The iron fence with struts behind it, a row of sandbags at its foot and coils of razor wire on top."""
    top = 2.10
    turns = np.linspace(0, 2 * np.pi * 5, 46)
    s = np.linspace(0.0, TILE, 46)
    coil = union(*[limb((s[i], -THICK / 2 + 0.13 * np.cos(turns[i]), top + 0.17 + 0.15 * np.sin(turns[i])), (s[i + 1], -THICK / 2 + 0.13 * np.cos(turns[i + 1]), top + 0.17 + 0.15 * np.sin(turns[i + 1])), 0.011) for i in range(45)])
    bags = union(*[moved(ellipsoid((0.19, 0.12, 0.085)), (x, 0.08, z)) for z, off in ((0.07, 0.0), (0.20, 0.177)) for x in np.arange(0.177 + off, TILE, 0.354)])
    brace = union(limb((0.10, 0.03, 0.30), (TILE - 0.06, 0.03, 1.78), 0.030), limb((TILE - 0.06, 0.03, 0.30), (0.10, 0.03, 1.78), 0.030))
    return [part for part in fence_iron()[:3]] + [(brace, "metal"), (coil, "glass"), (bags, "straw")]


def fence_high(skin):
    """He has nailed new planks on top of the old ones, and wire along the top of that."""
    top, low = 2.02, FENCE_H - 0.12
    planks = [moved(box((0.155, 0.035, top - low + 0.05 * ((i * 5) % 3 - 1))), (0.09 + i * 0.177, -THICK / 2 + 0.06, (top + low) / 2)) for i in range(8)]
    rail = moved(box((TILE, 0.05, 0.08)), (TILE / 2, 0.03, low + 0.14))
    posts = [limb((s, 0.0, low), (s, 0.0, top + 0.26), 0.018) for s in (0.30, 1.10)]
    wire = [limb((a, 0, z - 0.03 * (i % 2)), (a + TILE / 6, 0, z - 0.03 * ((i + 1) % 2)), 0.008) for z in (top + 0.14, top + 0.25) for i, a in enumerate(np.linspace(0, TILE * 5 / 6, 6))]

    def fresh(q, n):
        i = np.floor((q[:, 0] - 0.01) / 0.177)
        r, b = np.full(len(q), I["wood"]), 0.9 + (noise.cells(i / 8 + 0.01, i * 0 + 0.5, 8, 1, 7) - 0.5) * 1.4 + (noise.value(q[:, 0] * 2, q[:, 2] * 0.3, 16, 64, 8) - 0.5) * 0.7
        cap = n[:, 2] > 0.5
        r[cap], b[cap] = I["snow"], 0.0
        return r, b
    return [(_slab(FENCE_H), skin), (union(*planks), fresh), (rail, "greywood"), (union(*posts), "metal"), (union(*wire), "metal")]


def fence_gap(skin):
    """Boards torn out in the middle: wide enough to slip through."""
    hole = union(moved(box((1.02, 1.0, 4)), (TILE / 2, 0, 0)), moved(box((0.16, 1.0, 2)), (0.19, 0, 1.75)))
    stumps = [moved(box((0.12, 0.04, h)), (x, -THICK / 2, h / 2)) for x, h in ((0.34, 0.28), (0.98, 0.20))]
    fallen = moved(box((0.95, 0.13, 0.03)), (0.70, 0.30, 0.03))
    return [(cut(_slab(FENCE_H), hole), skin), (union(*stumps, fallen), "greywood")]


def skin_gate(seed):
    """The sheet steel leaves of a garage, with a small door cut into one."""
    def f(q, n):
        s, z = _face(q)
        k = s / TILE
        r = np.full(len(q), I["green"])
        b = (noise.fbm(k, z / 2.6, 3, 1, seed, 3) - 0.5) * 1.4 + 0.1
        rust = noise.fbm(k, z / 2.6, 4, 1, seed + 2, 3) + (z < 0.4) * 0.10 > 0.61
        r[rust], b[rust] = I["rust"], b[rust] + 0.2
        b[(np.abs(k - 0.5) < 0.014) | (np.abs(z - 2.20) < 0.03) | (np.abs(z - 1.10) < 0.02) | (k < 0.03) | (k > 0.97)] -= 1.5
        lintel = z > 2.23
        r[lintel], b[lintel] = I["concrete"], (noise.fbm(k, z / 2.6, 3, 1, seed + 1, 2) - 0.5)[lintel] * 1.2
        top = n[:, 2] > 0.5
        r[top], b[top] = I["concrete"], -1.8
        return r, b
    return f


def _slab(height, z0=0.0, s0=0.0, s1=TILE):
    return moved(box((s1 - s0, THICK, height)), ((s0 + s1) / 2, -THICK / 2, z0 + height / 2))


def _window(s0, s1, z0, z1, frame="white", lit=False, boarded=False, barred=False, broken=False, shuttered=False, armoured=False):
    """Recessed glazing with a frame; returns (hole sdf, parts factory)."""
    hole = moved(box((s1 - s0, 1.0, z1 - z0)), ((s0 + s1) / 2, 0, (z0 + z1) / 2))

    def glass(q, n):
        s, z = q[:, 0], q[:, 2]
        fr = (s - s0 < 0.055) | (s1 - s < 0.055) | (z - z0 < 0.055) | (z1 - z < 0.055) | (np.abs(s - (s0 + (s1 - s0) * 0.62)) < 0.03)
        glint = np.abs((s - s0) * 1.0 + (z - z0) - 0.62) < 0.06
        r = np.where(fr, I[frame], I["glass"])
        b = np.where(fr, 0.2, np.where(glint, 0.4, -1.0))
        curtain = ~fr & (s < s0 + 0.24)
        r[curtain], b[curtain] = I["wallpaper"], -1.6
        if barred:
            bar = ~fr & (((s - s0) % 0.19) < 0.035)
            r[bar], b[bar] = I["dark"], 0.6
        if broken:                       # a dark hole with splinters left around the edge
            edge = np.minimum(np.minimum(s - s0, s1 - s), np.minimum(z - z0, z1 - z))
            along = np.where(np.minimum(s - s0, s1 - s) < np.minimum(z - z0, z1 - z), z, s)
            tooth = 0.07 + 0.30 * noise.cells(along + 9, np.zeros(len(s)), 7, 64, 77) * (1 - 2 * np.abs((along * 7) % 1 - 0.5))
            hole = ~fr & (edge > tooth)
            r[hole], b[hole] = I["dark"], -1.4
            rim = ~fr & ~hole & (edge > tooth - 0.05)
            r[rim], b[rim] = I["glass"], 1.6
        if shuttered:                    # two leaves of thick boards, iron bands and a bar across
            leaf = (s - s0) / (s1 - s0)
            r, b = np.full(len(s), I["wood"]), 0.5 - (((s - s0) * 7.2) % 1 < 0.16) * 1.3 + (noise.value(s * 3, z, 9, 64, 31) - 0.5) * 0.7
            b[np.abs(leaf - 0.5) < 0.018] = -1.8
            band = (np.abs(z - z0 - 0.20) < 0.045) | (np.abs(z1 - z - 0.20) < 0.045)
            r[band], b[band] = I["metal"], 0.6 + ((s * 9) % 1 < 0.3)[band] * 0.9
            bar = np.abs(z - (z0 + z1) / 2) < 0.055
            r[bar], b[bar] = I["rust"], 1.1
            rim = (s - s0 < 0.04) | (s1 - s < 0.04) | (z - z0 < 0.04) | (z1 - z < 0.04)
            r[rim], b[rim] = I[frame], 0.2
        if armoured:                     # two leaves of steel, riveted, a slot to look and to strike through
            leaf = (s - s0) / (s1 - s0)
            r, b = np.full(len(s), I["metal"]), 0.2 + (noise.value(s * 2, z, 7, 64, 41) - 0.5) * 0.6
            x = (np.abs(leaf - 0.5) * 2) % 1
            brace = np.abs((z - z0) / (z1 - z0) - 0.12 - x * 0.36) < 0.045
            b[brace] = 1.6
            b[np.abs(leaf - 0.5) < 0.018] = -2.0
            rim = (s - s0 < 0.07) | (s1 - s < 0.07) | (z - z0 < 0.07) | (z1 - z < 0.07)
            r[rim], b[rim] = I["dark"], 1.3 + (((s + z) * 11) % 1 < 0.35)[rim] * 1.6
            slot = (np.abs(z - z1 + 0.34) < 0.05) & (np.abs(x - 0.5) < 0.30)
            r[slot], b[slot] = I["dark"], -1.5
            bar = np.abs(z - (z0 + z1) / 2) < 0.06
            r[bar], b[bar] = I["rust"], 1.0
        if boarded:
            plank = ((z - z0 + (s - s0) * 0.10) % 0.34) < 0.24
            r[plank], b[plank] = I["wood"], 0.0 - ((z * 9) % 1 < 0.3)[plank] * 0.6
        return r, b
    pane = (moved(box((s1 - s0, 0.02, z1 - z0)), ((s0 + s1) / 2, -0.055 if not (boarded or shuttered or armoured) else -0.01, (z0 + z1) / 2)), glass)

    def sill_mat(q, n):
        return np.where(n[:, 2] > 0.5, I["snow"], I["metal"]), np.where(n[:, 2] > 0.5, 0.3, 0.0)
    sill = (moved(box((s1 - s0 + 0.08, 0.10, 0.05)), ((s0 + s1) / 2, 0.02, z0 - 0.02)), sill_mat)
    return hole, [pane, sill]


def wall_parts(skin, feature=None, height=WALL_H, **kw):
    """List of (sdf, material) in wall space: s along, y=0 the visible face, z up."""
    slab = _slab(height)
    if feature is None:
        return [(slab, skin)]
    if feature == "door":
        s0 = (TILE - DOOR_W) / 2
        hole = moved(box((DOOR_W, 1.0, DOOR_H)), (TILE / 2, 0, DOOR_H / 2 - 0.001))
        if height < DOOR_H:
            return [(cut(slab, moved(box((DOOR_W, 1.0, 4)), (TILE / 2, 0, 0))), skin)]
        trim = "greywood"
        jamb = [(moved(box((0.07, THICK + 0.05, DOOR_H)), (s0 + 0.035, -THICK / 2, DOOR_H / 2)), trim),
                (moved(box((0.07, THICK + 0.05, DOOR_H)), (TILE - s0 - 0.035, -THICK / 2, DOOR_H / 2)), trim),
                (moved(box((DOOR_W, THICK + 0.05, 0.08)), (TILE / 2, -THICK / 2, DOOR_H - 0.03)), trim)]
        return [(cut(slab, hole), skin)] + jamb
    z0, z1 = kw.pop("z", (0.95, 2.10))
    s0, s1 = kw.pop("s", (0.16, TILE - 0.16))
    hole, extra = _window(s0, s1, z0, z1, **kw)
    return [(cut(slab, hole), skin)] + extra


# Two walls per tile: axis "n" lies on the cell's NE edge, axis "w" on its NW edge.
def _wall_basis(axis):
    from render import AXIS_X, AXIS_Y
    up = np.array([0, 0, 1.0])
    if axis == "n":
        return np.array([AXIS_X, AXIS_Y, up]), np.zeros(3)
    # Along -y so that s still runs left to right on screen, face looking to +x.
    return np.array([-AXIS_Y, AXIS_X, up]), AXIS_Y * TILE


def render_wall(items, axis, lift=0.0) -> Image.Image:
    basis, origin = _wall_basis(axis)
    parts = [Part(f, m, origin + np.array([0, 0, lift]), basis, casts_shadow=False) for f, m in items]
    w, h = 64 + 16, WCELL_H
    res = render(parts, w, h, 40, WBASE, reach=9, steps=90, shadows=False, outline=0.55, clip_ground=False, ambient=0.42, diffuse=0.50)
    return res.image()


def slice_wall(img: Image.Image, axis) -> tuple[Image.Image, Image.Image]:
    """Cut into screen-left and screen-right halves, each in a WCELL_W-wide cell.

    The left half also owns everything left of the wall, the right half everything
    to the right, so end caps are never lost.
    """
    a = np.array(img)
    x0 = 40 if axis == "n" else 8          # first column of the wall face
    mid = x0 + 16
    out = []
    for lo, hi, anchor in ((0, mid, x0), (mid, a.shape[1], mid)):
        cell = np.zeros((WCELL_H, WCELL_W, 4), np.uint8)
        left = anchor - (WCELL_W - 16) // 2
        for c in range(WCELL_W):
            sx = left + c
            if lo <= sx < hi and 0 <= sx < a.shape[1]:
                cell[:, c] = a[:, sx]
        out.append(Image.fromarray(cell, "RGBA"))
    return out[0], out[1]


def wall_set() -> dict:
    """name -> dict(items, flags). Flags drive collision/sight in the TileSet builder."""
    sets = {}

    def add(name, items, solid=True, sight=True, door=False):
        sets[name] = dict(items=items, solid=solid, sight=sight, door=door)

    ext, shop = skin_panel("ext", 11, "n"), skin_brick(23, "green")
    stair, flat = skin_painted("plaster", "green", 31), skin_wallpaper(41)
    store = skin_painted("plaster", "ornament", 51)
    fence = skin_planks(61)
    for name, skin, win in (("panel", ext, {}), ("shop", shop, {"barred": True}), ("stair", stair, {}), ("flat", flat, {}), ("store", store, {})):
        add(f"{name}_solid", wall_parts(skin))
        add(f"{name}_window", wall_parts(skin, "window", **win), sight=False)
        add(f"{name}_door", wall_parts(skin, "door"), door=True, sight=False)
        add(f"{name}_stub", wall_parts(skin, height=STUB_H))
        add(f"{name}_stub_door", wall_parts(skin, "door", height=STUB_H), door=True, sight=False)
    add("panel_boarded", wall_parts(ext, "window", boarded=True))
    add("shop_display", wall_parts(shop, "window", z=(0.55, 2.15), s=(0.04, TILE - 0.04), barred=True), sight=False)
    add("fence_solid", wall_parts(fence, height=FENCE_H))
    for name, skin, win in (("panel", ext, {}), ("shop", shop, {}), ("stair", stair, {}), ("flat", flat, {}), ("store", store, {})):
        add(f"{name}_window_broken", wall_parts(skin, "window", broken=True, **win), sight=False)
    add("shop_display_broken", wall_parts(shop, "window", z=(0.55, 2.15), s=(0.04, TILE - 0.04), broken=True), sight=False)
    add("fence_metal", wall_parts(skin_sheets(71), height=1.72))
    add("fence_low", fence_low(), sight=False)
    add("fence_gap", fence_gap(fence), door=True, sight=False)
    brick = skin_brick(83)
    add("garage_solid", wall_parts(brick))
    add("garage_window", wall_parts(brick, "window", z=(1.35, 2.05), s=(0.30, TILE - 0.30)), sight=False)
    add("garage_door", wall_parts(brick, "door"), door=True, sight=False)
    add("garage_stub", wall_parts(brick, height=STUB_H))
    add("garage_stub_door", wall_parts(brick, "door", height=STUB_H), door=True, sight=False)
    add("garage_gate", wall_parts(skin_gate(87)))
    add("garage_window_broken", wall_parts(brick, "window", z=(1.35, 2.05), s=(0.30, TILE - 0.30), broken=True), sight=False)
    # The family's house. Its windows can be boarded up, seen from outside and from inside.
    lime, cosy = skin_lime(93), skin_cosy(97)
    for name, skin in (("home", lime), ("cosy", cosy)):
        add(f"{name}_solid", wall_parts(skin))
        add(f"{name}_window", wall_parts(skin, "window", frame="ornament"), sight=False)
        add(f"{name}_door", wall_parts(skin, "door"), door=True, sight=False)
        add(f"{name}_stub", wall_parts(skin, height=STUB_H))
        add(f"{name}_stub_door", wall_parts(skin, "door", height=STUB_H), door=True, sight=False)
        add(f"{name}_window_broken", wall_parts(skin, "window", frame="ornament", broken=True), sight=False)
    for name, skin in (("home", lime), ("cosy", cosy), ("store", store)):
        add(f"{name}_window_boarded", wall_parts(skin, "window", boarded=True))
    # The block of flats: more kinds of concrete outside, and what people pasted on it inside.
    for name, skin in (("grey", skin_panel("grey", 13, "n")), ("green", skin_panel("green", 17, "n"))):
        add(f"{name}_solid", wall_parts(skin))
        add(f"{name}_window", wall_parts(skin, "window"), sight=False)
        add(f"{name}_boarded", wall_parts(skin, "window", boarded=True))
    for name, skin in (("olive", skin_olive(101)), ("blue", skin_blue(107)), ("sooty", skin_sooty(113))):
        add(f"{name}_solid", wall_parts(skin))
        add(f"{name}_window", wall_parts(skin, "window"), sight=False)
        add(f"{name}_door", wall_parts(skin, "door"), door=True, sight=False)
        add(f"{name}_stub", wall_parts(skin, height=STUB_H))
        add(f"{name}_stub_door", wall_parts(skin, "door", height=STUB_H), door=True, sight=False)
        add(f"{name}_window_broken", wall_parts(skin, "window", broken=True), sight=False)
        add(f"{name}_window_boarded", wall_parts(skin, "window", boarded=True))
    for name, skin in (("stair", stair), ("flat", flat)):
        add(f"{name}_window_boarded", wall_parts(skin, "window", boarded=True))
    # What the family's house gets in the course of time
    clad = skin_clad(127)
    add("clad_solid", wall_parts(clad))
    add("clad_door", wall_parts(clad, "door"), door=True, sight=False)
    add("clad_window", wall_parts(clad, "window", frame="ornament"), sight=False)
    add("clad_window_broken", wall_parts(clad, "window", frame="ornament", broken=True), sight=False)
    add("clad_window_boarded", wall_parts(clad, "window", boarded=True))
    for name, skin in (("clad", clad), ("home", lime), ("cosy", cosy)):
        add(f"{name}_window_shuttered", wall_parts(skin, "window", frame="ornament", shuttered=True))
    add("fence_high", fence_high(fence))
    # And what he has read about, see props_fine.py
    fine, ornate = skin_fine(131), skin_ornate(137)
    for name, skin in (("fine", fine), ("ornate", ornate)):
        add(f"{name}_solid", wall_parts(skin))
        add(f"{name}_door", wall_parts(skin, "door"), door=True, sight=False)
        add(f"{name}_window", wall_parts(skin, "window", frame="pack" if name == "fine" else "blue"), sight=False)
        add(f"{name}_window_broken", wall_parts(skin, "window", frame="pack" if name == "fine" else "blue", broken=True), sight=False)
        add(f"{name}_window_boarded", wall_parts(skin, "window", boarded=True))
        add(f"{name}_window_shuttered", wall_parts(skin, "window", frame="ornament", shuttered=True))
    add("fine_stub", wall_parts(fine, height=STUB_H))
    add("fine_stub_door", wall_parts(fine, "door", height=STUB_H), door=True, sight=False)
    add("fence_iron", fence_iron())
    add("fence_fort", fence_fort())
    for name, skin in (("home", lime), ("cosy", cosy), ("clad", clad), ("fine", fine), ("ornate", ornate)):
        add(f"{name}_window_armoured", wall_parts(skin, "window", frame="ornament", armoured=True))
    return sets


def wall_atlas() -> tuple[Image.Image, dict]:
    """Rows of four half walls, in blocks side by side."""
    sets = wall_set()
    blocks = -(-len(sets) // WALLS_PER_BLOCK)
    assert blocks <= 10, "no room left beside the props"
    img = Image.new("RGBA", (WCELL_W * 4 * blocks, WCELL_H * WALLS_PER_BLOCK))
    meta = {"cell": [WCELL_W, WCELL_H], "base": WBASE, "columns": ["n_left", "n_right", "w_left", "w_right"], "per_block": WALLS_PER_BLOCK, "at": [PROPS_WIDTH, 0], "rows": {}}
    for row, (name, d) in enumerate(sets.items()):
        x, y = WCELL_W * 4 * (row // WALLS_PER_BLOCK), WCELL_H * (row % WALLS_PER_BLOCK)
        for i, axis in enumerate(("n", "w")):
            left, right = slice_wall(render_wall(d["items"], axis), axis)
            img.paste(left, (x + WCELL_W * i * 2, y))
            img.paste(right, (x + WCELL_W * (i * 2 + 1), y))
        meta["rows"][name] = {"row": row, "solid": d["solid"], "sight": d["sight"], "door": d["door"]}
    return img, meta


def build_all(out: Path):
    out.mkdir(parents=True, exist_ok=True)
    ground_atlas().save(out / "ground.png", optimize=True)
    overlay = snow_overlay_atlas()
    overlay.save(out / "snow_overlay.png", optimize=True)
    snow_mask(overlay).save(out / "snow_mask.png", optimize=True)
    decals, names = decal_atlas()
    decals.save(out / "decals.png", optimize=True)
    walls, meta = wall_atlas()
    (out / PICTURES).mkdir(exist_ok=True)
    walls.save(out / PICTURES / "walls.png", optimize=True)
    meta_all = {"ground_rows": list(GROUND), "period": PERIOD, "decals": names, "walls": meta}
    (out / "tiles.json").write_text(json.dumps(meta_all, indent=2) + "\n")
    print("tiles")


if __name__ == "__main__":
    import sys
    build_all(Path(sys.argv[1]))
