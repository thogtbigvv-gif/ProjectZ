"""Footprints in snow: columns = 16 directions clockwise from east, rows = how deep, and last a foot
that is dragged along: that is how the dead walk.

A boot is laid out in metres on the ground and only then projected, so a print lies on the
snow like everything else and gets shorter where the ground does. The colours are those of
snow in shadow and in light, half transparent: a print darkens whatever snow it is in.
"""
from __future__ import annotations

import numpy as np
from PIL import Image

import palette as pal

CELL, DIRS, FINE = 24, 16, 4
PX_PER_M = 32
SNOW = pal.RAMPS["snow"]

# length and width in metres, then how strong: the hollow, its shaded edge, the lit rim, snow thrown up at the toe
DEPTHS = {
    "shallow": (0.30, 0.115, 145, 195, 105, 0),
    "deep": (0.32, 0.135, 175, 225, 155, 130),
    "deepest": (0.36, 0.175, 195, 240, 175, 160),
    "dragged": (0.29, 0.120, 150, 200, 115, 0),
}
DRAG = 0.36                            # metres from the middle of the foot back to where the furrow begins


def _boot(along, across, length, width):
    """The outline of a boot: broad at the toes, narrow in the middle, round at both ends."""
    a = along / (length / 2)
    half = width / 2 * np.where(a > 0, 1.0, 0.86) * (1 - 0.22 * np.exp(-((a + 0.15) / 0.22) ** 2))
    return np.abs(a) ** 2.6 + np.abs(across / half) ** 2.2 < 1


def _shift(mask, dx, dy):
    return np.roll(mask, (dy, dx), (0, 1))


def _furrow(along, across, length, width):
    """What a foot leaves that is not lifted: shallow, uneven, and narrower the further back."""
    back = np.clip(-along / DRAG, 0, 1)
    wobble = 0.012 * np.sin(along * 34)
    return (along < 0) & (along > -DRAG) & (np.abs(across - wobble) < width / 2 * (0.80 - 0.45 * back))


def footprint(direction, length, width, hollow, edge, rim, thrown, is_dragged=False) -> np.ndarray:
    n = CELL * FINE
    ys, xs = np.mgrid[0:n, 0:n]
    x, y = ((xs + 0.5) / FINE - CELL / 2) / PX_PER_M, ((ys + 0.5) / FINE - CELL / 2) / PX_PER_M * 2
    angle = 2 * np.pi * direction / DIRS
    along, across = x * np.cos(angle) + y * np.sin(angle), y * np.cos(angle) - x * np.sin(angle)

    def pixels(mask, share=0.5):
        return mask.reshape(CELL, FINE, CELL, FINE).mean((1, 3)) >= share

    inside = pixels(_boot(along, across, length, width), 0.45)
    shaded = inside & ~(_shift(inside, 1, 0) & _shift(inside, 0, 1))              # the light comes from the upper left
    lit = ~inside & (_shift(inside, 1, 1) | _shift(inside, 0, 1))
    spray = pixels(_boot(along - length * 0.62, across, length * 0.42, width * 1.25), 0.4) & ~inside & ~lit
    cell = np.zeros((CELL, CELL, 4), np.uint8)
    if is_dragged:
        furrow = pixels(_furrow(along, across, length, width), 0.4) & ~inside
        lit |= ~furrow & ~inside & _shift(furrow, 0, 1)
        cell[furrow] = (*bytes.fromhex(SNOW[0][1:]), 150)
    for mask, level, alpha in ((inside, 0, hollow), (shaded, 0, edge), (lit, 5, rim), (spray, 5, thrown)):
        cell[mask & (alpha > 0)] = (*bytes.fromhex(SNOW[level][1:]), alpha)
    return cell


def sheet() -> Image.Image:
    rows = [np.hstack([footprint(d, *depth, is_dragged=name == "dragged") for d in range(DIRS)]) for name, depth in DEPTHS.items()]
    return Image.fromarray(np.vstack(rows), "RGBA")
