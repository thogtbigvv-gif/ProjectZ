"""Shadow, light, fire and snow. The interface is not made of pixels: see assets/ui/ and ui/smooth.gd."""
from __future__ import annotations

from pathlib import Path

import numpy as np
from PIL import Image

import noise
import palette as pal



def blob_shadow():
    w, h = 26, 13
    ys, xs = np.mgrid[0:h, 0:w]
    r = np.hypot((xs + 0.5 - w / 2) / (w / 2), (ys + 0.5 - h / 2) / (h / 2))
    a = np.zeros((h, w, 4), np.uint8)
    a[r <= 1] = (*pal.SHADOW_RGBA[:3], 60)
    a[r <= 0.72] = (*pal.SHADOW_RGBA[:3], 105)
    return Image.fromarray(a, "RGBA")


BAYER = np.array([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]) / 16


def _light(level):
    """A few flat steps with dithered borders, so that light looks drawn like the rest."""
    h, w = level.shape
    steps = 6
    dither = np.tile(BAYER, (h // 4 + 1, w // 4 + 1))[:h, :w] - 0.5
    v = np.clip(np.floor(level * steps + 0.5 + dither * 0.55), 0, steps) / steps
    a = np.zeros((h, w, 4), np.uint8)
    a[..., :3] = (v[..., None] * 255).astype(np.uint8)
    a[..., 3] = 255
    return Image.fromarray(a, "RGBA")


def light_pool(w=256):
    """Round on the ground, so twice as wide as high."""
    ys, xs = np.mgrid[0:w // 2, 0:w]
    r = np.hypot((xs + 0.5) / (w / 2) - 1, (ys + 0.5) / (w / 4) - 1)
    return _light(np.clip(1 - r, 0, 1) ** 1.15)


def light_beam(facing, w=288, half_angle=0.42):
    """A cone on the ground from the centre towards one of eight directions."""
    ys, xs = np.mgrid[0:w // 2, 0:w]
    x, y = (xs + 0.5) / (w / 2) - 1, (ys + 0.5) / (w / 4) - 1
    r, a = np.hypot(x, y), np.arctan2(y, x) - facing * np.pi / 4
    a = np.abs((a + np.pi) % (2 * np.pi) - np.pi)
    cone = np.clip((half_angle - a) / 0.16 + 0.5, 0, 1) * np.clip((1 - r) * 1.35, 0, 1) ** 0.7
    near = np.clip(1 - r / 0.16, 0, 1) * 0.5
    return _light(np.maximum(cone, near))


FIRE = [(94, 34, 30), (171, 74, 36), (222, 128, 52), (244, 190, 92), (255, 236, 176)]


def flames(w, h, frames=6, seed=3):
    """Frames side by side. The noise repeats, so the loop has no seam."""
    ys, xs = np.mgrid[0:h, 0:w]
    sheet = np.zeros((h, w * frames, 4), np.uint8)
    up = 1 - (ys + 0.5) / h
    across = np.abs((xs + 0.5) / w * 2 - 1)
    for i in range(frames):
        n = noise.value(xs / w * 2 + 3, ys / h * 2 + i / frames * 4, 2, 4, seed) * 0.6 + noise.value(xs / w * 2 + 5, ys / h * 2 + i / frames * 4, 4, 8, seed + 1) * 0.4
        heat = 1.35 - up * 1.05 - across ** 2 * (0.75 + up * 1.4) + (n - 0.5) * 1.5
        level = np.clip(np.floor(heat * 4.6), 0, len(FIRE)).astype(int)
        cell = sheet[:, i * w:(i + 1) * w]
        for k, color in enumerate(FIRE):
            cell[level == k + 1] = (*color, 255)
    return Image.fromarray(sheet, "RGBA")


def embers(w=9, h=6, frames=4):
    """What shines through the hatch of a closed stove."""
    rng = np.random.default_rng(4)
    sheet = np.zeros((h, w * frames, 4), np.uint8)
    for i in range(frames):
        level = np.clip(rng.integers(1, 4, (h, w)) + (np.mgrid[0:h, 0:w][0] > h / 2), 0, 4)
        sheet[:, i * w:(i + 1) * w, :3] = np.array(FIRE, np.uint8)[level]
        sheet[:, i * w:(i + 1) * w, 3] = 255
    return Image.fromarray(sheet, "RGBA")


def snowflakes(size, count, big, seed):
    """One tile of falling snow; its edges match."""
    rng = np.random.default_rng(seed)
    a = np.zeros((size, size, 4), np.uint8)
    a[..., :3] = pal._rgb("#e6ecef")
    for x, y in rng.integers(0, size, (count, 2)):
        alpha = int(rng.integers(150, 250))
        a[y, x, 3] = alpha
        if big:
            a[(y + 1) % size, x, 3] = a[y, (x + 1) % size, 3] = alpha
            a[(y + 1) % size, (x + 1) % size, 3] = alpha * 2 // 3
    return Image.fromarray(a, "RGBA")


def snow_streaks(size=192, count=34, seed=7):
    """Flakes torn along by a storm, in the direction Snowfall.STORM."""
    rng = np.random.default_rng(seed)
    a = np.zeros((size, size, 4), np.uint8)
    a[..., :3] = pal._rgb("#e6ecef")
    for x, y in rng.integers(0, size, (count, 2)):
        length, alpha = int(rng.integers(9, 22)), int(rng.integers(90, 190))
        for i in range(length):
            a[int(y - i * 150 / 330) % size, (x + i) % size, 3] = alpha * (length - i) // length
    return Image.fromarray(a, "RGBA")


def frost(w=320, h=180):
    """Ice growing in from the edges of the picture."""
    ys, xs = np.mgrid[0:h, 0:w]
    edge = np.minimum(np.minimum(xs, w - 1 - xs) / w * 1.7, np.minimum(ys, h - 1 - ys) / h * 1.2)
    n = noise.fbm(xs / 24.0, ys / 24.0, 1, 64, 5, 4)
    needles = np.abs(noise.value(xs / 9.0 + ys / 23.0, ys / 9.0 - xs / 31.0, 1, 64, 9) - 0.5)
    ice = 0.24 - edge + (n - 0.5) * 0.34 + (0.10 - needles) * 0.35
    level = np.clip(np.floor(ice * 22), 0, 4)
    a = np.zeros((h, w, 4), np.uint8)
    a[..., :3] = pal._rgb("#cfdde6")
    a[..., 3] = (level * 46).astype(np.uint8)
    return Image.fromarray(a, "RGBA")


def build_all(fx: Path):
    fx.mkdir(parents=True, exist_ok=True)
    blob_shadow().save(fx / "blob_shadow.png")
    flames(18, 26).save(fx / "flame_large.png")
    flames(14, 12, seed=8).save(fx / "flame_small.png")
    embers().save(fx / "embers.png")
    snowflakes(128, 46, False, 5).save(fx / "snow_far.png")
    snowflakes(160, 26, True, 6).save(fx / "snow_near.png")
    snow_streaks().save(fx / "snow_streaks.png")
    frost().save(fx / "frost.png")
    light_pool().save(fx / "light_pool.png")
    for i, name in enumerate(("e", "se", "s", "sw", "w", "nw", "n", "ne")):
        light_beam(i).save(fx / f"light_beam_{name}.png")
    print("fx")


if __name__ == "__main__":
    import sys
    r = Path(sys.argv[1])
    build_all(r / "fx")
