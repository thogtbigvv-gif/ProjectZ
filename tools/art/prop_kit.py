"""What every prop model needs: weathered materials and placing a model on a tile axis.

Tile-aligned axes: local x follows tile +x (screen down-right), local y follows tile +y
(screen down-left).
"""
from __future__ import annotations

from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFont

import noise
import palette as pal
from render import Part, box, cut, moved, tile_part, union
from tiles import _wall_basis

I = pal.INDEX
FONT = Path(__file__).resolve().parents[2] / "assets/fonts/Tiny5.ttf"


def n3(q, freq, seed):
    return noise.value(q[:, 0] + 0.37 * q[:, 2] + 9, q[:, 1] - 0.61 * q[:, 2] + 9, freq, 64, seed)


def mat(name, wear=0.8, seed=1, snow_top=0.0, bias=0.0):
    def f(q, n):
        r = np.full(len(q), I[name])
        b = (n3(q, 5, seed) - 0.5) * 2 * wear + bias
        if snow_top:
            s = (n[:, 2] > 0.55) & (n3(q, 4, seed + 5) < snow_top)
            r[s], b[s] = I["snow"], 0.1
        return r, b
    return f


def rusty(name, seed, amount=0.62):
    def f(q, n):
        r = np.full(len(q), I[name])
        k = n3(q, 5, seed) * 0.65 + n3(q, 13, seed + 1) * 0.35
        rust = k > amount
        b = (k - 0.5) * 0.8
        r[rust], b[rust] = I["rust"], 0.0
        s = (n[:, 2] > 0.8) & (n3(q, 3, seed + 5) < 0.62)
        r[s], b[s] = I["snow"], 0.1
        return r, b
    return f


def _axis_part(axis, sdf, m, show_front=False):
    """Model built along local x; turned a quarter for axis y.

    Vehicles turn nose towards +y. With `show_front` the model's +y side ends up
    facing +x instead, so the front of a shelf or chest stays visible.
    """
    if axis == "x":
        return tile_part(sdf, m)
    rot = np.array([[0, 1, 0], [-1, 0, 0], [0, 0, 1.0]])
    if show_front:
        rot = rot.T
    q = tile_part(sdf, m)
    q.basis = rot @ q.basis
    return q


def _front(axis, sdf, m):
    return _axis_part(axis, sdf, m, show_front=True)


def wall_prop(items, axis, lift=0.0, **meta):
    basis, origin = _wall_basis(axis)
    parts = [Part(f, m, origin + np.array([0, 0, lift]), basis) for f, m in items]
    return dict(parts=parts, wall=axis, no_shadow=True, **meta)


def text_mask(text, size):
    font = ImageFont.truetype(str(FONT), size)
    x0, y0, x1, y1 = font.getbbox(text)
    im = Image.new("L", (x1 - x0, y1 - y0), 0)
    d = ImageDraw.Draw(im)
    d.fontmode = "1"
    d.text((-x0, -y0), text, font=font, fill=255)
    return np.array(im) > 127


def lettering(text, size, centre_x, centre_z):
    """Test (q, n) -> bool for text on the front (+y) of a model, one font pixel per screen pixel."""
    mask = text_mask(text, size)
    cols, rows = 32 / np.sqrt(2), 32 * np.cos(np.radians(30))

    def f(q, n):
        px = np.floor((q[:, 0] - centre_x) * cols + mask.shape[1] / 2).astype(int)
        py = np.floor((centre_z - q[:, 2]) * rows + mask.shape[0] / 2).astype(int)
        ok = (px >= 0) & (px < mask.shape[1]) & (py >= 0) & (py < mask.shape[0]) & (n[:, 1] > 0.5)
        hit = np.zeros(len(q), bool)
        hit[ok] = mask[py[ok], px[ok]]
        return hit
    return f


def solid(parts, size, height, axis=None, sight=False):
    """Catalogue entry of a prop modelled along x. `axis` turns the footprint and cuts the picture
    into depth slices, which long things need."""
    spec = dict(parts=parts, size=tuple(size) if axis != "y" else (size[1], size[0]), height=height, sight=sight)
    if axis:
        spec["slice"] = axis
    return spec


# --- things that have been opened -----------------------------------------------------------------
# `holes` are openings in the front (+y) of a case: [(x0, x1, z0, z1), ...] in metres.

def hollow(sdf, dep, holes):
    return cut(sdf, union(*[moved(box((x1 - x0, dep, z1 - z0)), ((x0 + x1) / 2, 0.05, (z0 + z1) / 2)) for x0, x1, z0, z1 in holes]))


def inside(m, dep, holes, lining="wood", dark=-1.9):
    """The material of a case, and that of what one sees through the holes in it: the deeper, the darker."""
    def f(q, n):
        r, b = m(q, n)
        for x0, x1, z0, z1 in holes:
            k = (np.abs(q[:, 1]) < dep / 2 - 0.015) & (q[:, 0] > x0 - 0.01) & (q[:, 0] < x1 + 0.01) & (q[:, 2] > z0 - 0.01) & (q[:, 2] < z1 + 0.01)
            r[k], b[k] = I[lining], dark + 1.2 * (q[k, 1] / dep) + (n3(q, 5, 11)[k] - 0.5) * 0.5
        return r, b
    return f


def leaf(axis, dep, hinge, width, z0, z1, thick=0.035, angle=None):
    """A door swung open. It hangs at x = `hinge` and reached to the right if `width` is positive, else to
    the left. The one next to the viewer folds back further, or it would hide what is behind it."""
    is_near = (width < 0) == (axis == "x")
    a = np.radians(angle if angle is not None else 150 if is_near else 104)
    along = np.array([np.cos(a) * np.sign(width), np.sin(a)])
    w = abs(width)
    flat = box((w, thick, z1 - z0), 0.004)

    def f(q):
        x, y = q[:, 0] - hinge, q[:, 1] - dep / 2
        return flat(np.stack([x * along[0] + y * along[1] - w / 2, -x * along[1] + y * along[0], q[:, 2] - (z0 + z1) / 2], -1))
    return f


def drawer(dep, x0, x1, z0, z1, out):
    """Pulled out by `out`, and open at the top."""
    y = dep / 2 + out / 2
    case = moved(box((x1 - x0, out + 0.02, z1 - z0)), ((x0 + x1) / 2, y, (z0 + z1) / 2))
    return cut(case, moved(box((x1 - x0 - 0.05, out - 0.02, z1 - z0)), ((x0 + x1) / 2, y - 0.01, (z0 + z1) / 2 + 0.03)))


def drawn(m, dep, out):
    """The material of a drawer: its front is that of the case it belongs to, its inside lies in shadow."""
    def f(q, n):
        r, b = m(q, n)
        b[(q[:, 1] < dep / 2 + out - 0.012) & (n[:, 2] > -0.5)] = -0.5
        return r, b
    return f


def with_open(name, make):
    """Catalogue entries of a thing and of the same thing opened: `make(is_open)`. It keeps its shadow."""
    return {name: lambda: make(False), name + "_open": lambda: make(True) | {"no_shadow": True}}
