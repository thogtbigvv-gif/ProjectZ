"""Tiny orthographic SDF renderer that outputs palette-quantised pixel art.

Space: metres. X = screen right, Y = towards the viewer along the ground, Z = up.
Projection (matches Iso in the game): 1 m = 32 px across, 16 px down, 27.71 px up.
A 64x32 ground tile is therefore a square with a side of sqrt(2) m.
"""
from __future__ import annotations

from dataclasses import dataclass, field
from typing import Callable

import numpy as np
from PIL import Image

import palette as pal

PX = 32.0
PY = 16.0
PZ = 32.0 * np.cos(np.radians(30))
TILE = float(np.sqrt(2.0))
VIEW = np.array([0.0, -np.cos(np.radians(30)), -np.sin(np.radians(30))])
LIGHT = np.array([-0.55, 0.30, 0.78])
LIGHT = LIGHT / np.linalg.norm(LIGHT)
AXIS_X = np.array([1.0, 1.0, 0.0]) / np.sqrt(2)   # tile +x on the ground
AXIS_Y = np.array([-1.0, 1.0, 0.0]) / np.sqrt(2)  # tile +y on the ground

Sdf = Callable[[np.ndarray], np.ndarray]


# --- primitives (local space) -------------------------------------------------
def box(size, r=0.0) -> Sdf:
    half = np.array(size, dtype=float) / 2 - r

    def f(p):
        q = np.abs(p) - half
        return np.linalg.norm(np.maximum(q, 0), axis=-1) + np.minimum(q.max(axis=-1), 0) - r
    return f


def ellipsoid(radii) -> Sdf:
    rad = np.array(radii, dtype=float)

    def f(p):
        k0 = np.linalg.norm(p / rad, axis=-1)
        k1 = np.linalg.norm(p / (rad * rad), axis=-1)
        return k0 * (k0 - 1.0) / np.maximum(k1, 1e-6)
    return f


def cylinder(radius, height, r=0.0) -> Sdf:
    def f(p):
        d = np.stack([np.linalg.norm(p[..., :2], axis=-1) - radius + r, np.abs(p[..., 2]) - height / 2 + r], -1)
        return np.minimum(d.max(-1), 0) + np.linalg.norm(np.maximum(d, 0), axis=-1) - r
    return f


def cone(r_bottom, r_top, height) -> Sdf:
    """Capped cone centred on the origin."""
    h = height / 2
    k2 = np.array([r_top - r_bottom, 2 * h])

    def f(p):
        q = np.stack([np.linalg.norm(p[..., :2], axis=-1), p[..., 2]], -1)
        ca_x = q[..., 0] - np.minimum(q[..., 0], np.where(q[..., 1] < 0, r_bottom, r_top))
        ca_y = np.abs(q[..., 1]) - h
        k1 = np.array([r_top, h])
        t = np.clip(((k1 - q) @ k2) / (k2 @ k2), 0, 1)
        cb = q - k1 + k2 * t[..., None]
        s = np.where((cb[..., 0] < 0) & (ca_y < 0), -1.0, 1.0)
        return s * np.sqrt(np.minimum(ca_x**2 + ca_y**2, (cb**2).sum(-1)))
    return f


def limb(a, b, ra, rb=None) -> Sdf:
    """Tapered capsule between two points."""
    a, b = np.asarray(a, float), np.asarray(b, float)
    rb = ra if rb is None else rb
    ba = b - a
    l2 = max(float(ba @ ba), 1e-9)

    def f(p):
        t = np.clip(((p - a) @ ba) / l2, 0, 1)
        return np.linalg.norm(p - a - t[..., None] * ba, axis=-1) - (ra + (rb - ra) * t)
    return f


def union(*fs: Sdf, k: float = 0.0) -> Sdf:
    def f(p):
        d = fs[0](p)
        for g in fs[1:]:
            e = g(p)
            if k > 0:
                h = np.clip(0.5 + 0.5 * (e - d) / k, 0, 1)
                d = e * (1 - h) + d * h - k * h * (1 - h)
            else:
                d = np.minimum(d, e)
        return d
    return f


def cut(a: Sdf, b: Sdf) -> Sdf:
    return lambda p: np.maximum(a(p), -b(p))


def moved(f: Sdf, offset) -> Sdf:
    o = np.asarray(offset, float)
    return lambda p: f(p - o)


@dataclass
class Part:
    """One solid with one material.

    `mat` is a ramp name, or a callable (local_pos, local_normal) returning
    (ramp_index_array, shade_bias_array) with bias measured in ramp steps.
    """
    sdf: Sdf
    mat: object
    pos: np.ndarray = field(default_factory=lambda: np.zeros(3))
    basis: np.ndarray = field(default_factory=lambda: np.eye(3))  # rows = local axes in world space
    outline: bool = True
    casts_shadow: bool = True

    def local(self, p):
        return (p - self.pos) @ self.basis.T

    def dist(self, p):
        return self.sdf(self.local(p))


def yaw_basis(deg: float) -> np.ndarray:
    a = np.radians(deg)
    return np.array([[np.cos(a), np.sin(a), 0], [-np.sin(a), np.cos(a), 0], [0, 0, 1.0]])


TILE_BASIS = np.array([AXIS_X, AXIS_Y, [0, 0, 1.0]])


def tile_part(sdf, mat, pos=(0, 0, 0), **kw) -> Part:
    """Part whose local axes follow the tile grid; `pos` is (tile-x m, tile-y m, z)."""
    p = AXIS_X * pos[0] + AXIS_Y * pos[1] + np.array([0, 0, pos[2]])
    return Part(sdf, mat, p, TILE_BASIS, **kw)


@dataclass
class Result:
    rgba: np.ndarray
    shadow: np.ndarray
    part: np.ndarray
    depth: np.ndarray

    def image(self) -> Image.Image:
        return Image.fromarray(self.rgba, "RGBA")

    def shadow_image(self) -> Image.Image:
        return Image.fromarray(self.shadow, "RGBA")


def render(parts: list[Part], w: int, h: int, ox: float, oy: float, *, reach=9.0, steps=72,
           ambient=0.40, diffuse=0.52, ao=True, outline=1.0, crease=0.10, shadows=True, clip_ground=True) -> Result:
    ys, xs = np.mgrid[0:h, 0:w]
    gx = (xs.ravel() + 0.5 - ox) / PX
    gy = (ys.ravel() + 0.5 - oy) / PY
    ground = np.stack([gx, gy, np.zeros_like(gx)], -1)
    origin = ground - VIEW * reach
    n = w * h
    t = np.zeros(n)
    hit = np.full(n, -1)
    active = np.arange(n)
    t_max = reach if clip_ground else reach * 2
    for _ in range(steps):
        if active.size == 0:
            break
        p = origin[active] + VIEW * t[active, None]
        d = np.stack([q.dist(p) for q in parts], -1)
        k = d.argmin(-1)
        dm = d[np.arange(len(k)), k]
        done = dm < 0.004
        hit[active[done]] = k[done]
        t[active[~done]] += dm[~done] * 0.92
        keep = ~done
        keep[~done] = t[active[~done]] < t_max
        active = active[keep]

    rgba = np.zeros((n, 4), np.uint8)
    shade = np.zeros(n)
    ramp = np.zeros(n, int)
    solid = np.nonzero(hit >= 0)[0]
    pos = origin + VIEW * t[:, None]
    normals = np.zeros((n, 3))
    eps = 0.006
    for i, q in enumerate(parts):
        ids = np.nonzero(hit == i)[0]
        if not ids.size:
            continue
        pl = q.local(pos[ids])
        g = np.stack([q.sdf(pl + e) - q.sdf(pl - e) for e in np.eye(3) * eps], -1)
        g /= np.maximum(np.linalg.norm(g, axis=-1, keepdims=True), 1e-9)
        nw = g @ q.basis
        normals[ids] = nw
        if callable(q.mat):
            r, b = q.mat(pl, g)
            ramp[ids] = r
            shade[ids] = b
        else:
            ramp[ids] = pal.INDEX[q.mat]
    if solid.size:
        nw = normals[solid]
        lit = ambient + diffuse * np.maximum(nw @ LIGHT, 0) + 0.10 * nw[:, 2]
        if ao:
            occ = np.zeros(solid.size)
            for dist, weight in ((0.06, 0.6), (0.18, 0.4)):
                s = pos[solid] + nw * dist
                d = np.min([q.dist(s) for q in parts], 0)
                d = np.minimum(d, np.maximum(s[:, 2], 0) + 0.02) if clip_ground else d
                occ += weight * np.clip(1 - d / dist, 0, 1)
            lit = lit - 0.22 * occ
        shade[solid] += lit * pal.STEPS

    # Outlines: silhouettes and creases are darkened within their own ramp.
    part2, depth2 = hit.reshape(h, w), t.reshape(h, w)
    sil = np.zeros((h, w), bool)
    crease_mask = np.zeros((h, w), bool)
    for dy, dx in ((0, 1), (0, -1), (1, 0), (-1, 0)):
        npart = np.full((h, w), -1)
        ndepth = np.full((h, w), 1e9)
        sy, sx = slice(max(dy, 0), h + min(dy, 0)), slice(max(dx, 0), w + min(dx, 0))
        ty, tx = slice(max(-dy, 0), h + min(-dy, 0)), slice(max(-dx, 0), w + min(-dx, 0))
        npart[ty, tx], ndepth[ty, tx] = part2[sy, sx], depth2[sy, sx]
        sil |= (part2 >= 0) & (npart < 0)
        crease_mask |= (part2 >= 0) & (npart >= 0) & (depth2 - ndepth > crease)
    wants = np.array([q.outline for q in parts] + [False])[part2]
    shade2 = shade.reshape(h, w)
    shade2 -= outline * 1.6 * (sil & wants) + outline * 1.1 * (crease_mask & wants & ~sil)
    idx = np.clip(np.floor(shade2), 0, pal.STEPS - 1).astype(int)
    rgb = pal.TABLE[ramp.reshape(h, w), idx]
    mask = part2 >= 0
    out = rgba.reshape(h, w, 4)
    out[mask, :3], out[mask, 3] = rgb[mask], 255

    shadow = np.zeros((h, w, 4), np.uint8)
    casters = [q for q in parts if q.casts_shadow]
    if shadows and casters:
        s = np.full(n, 0.01)
        act = np.arange(n)
        dark = np.zeros(n, bool)
        for _ in range(40):
            if not act.size:
                break
            d = np.min([q.dist(ground[act] + LIGHT * s[act, None]) for q in casters], 0)
            dark[act[d < 0.01]] = True
            s[act] += np.maximum(d, 0.02)
            act = act[(d >= 0.01) & (s[act] < 5.0)]
        shadow[dark.reshape(h, w)] = pal.SHADOW_RGBA
    return Result(out.copy(), shadow, part2, depth2)


def despeckle(img: Image.Image) -> Image.Image:
    """Replace single orphan pixels by the most common neighbour colour."""
    a = np.array(img)
    key = (a.astype(np.uint32) * np.array([1, 256, 65536, 16777216], np.uint32)).sum(-1)
    h, w = key.shape
    out = a.copy()
    for y in range(1, h - 1):
        for x in range(1, w - 1):
            if a[y, x, 3] == 0:
                continue
            nb = [key[y - 1, x], key[y + 1, x], key[y, x - 1], key[y, x + 1]]
            if key[y, x] in nb:
                continue
            for i, k in enumerate(nb):
                if nb.count(k) >= 3 and (k >> 24) > 0:
                    yy, xx = ((y - 1, x), (y + 1, x), (y, x - 1), (y, x + 1))[i]
                    out[y, x] = a[yy, xx]
                    break
    return Image.fromarray(out, "RGBA")
