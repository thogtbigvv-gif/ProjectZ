"""Touch controls, HUD icons, blob shadow and app icon."""
from __future__ import annotations

from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

import noise
import palette as pal
from render import render

LIGHT = (226, 224, 214, 255)
DARK = (14, 17, 24)
INK = (13, 14, 20)                  # UiStyle.INK


def disc(d, ring, fill_a, ring_a, pressed=False):
    ys, xs = np.mgrid[0:d, 0:d]
    r = np.hypot(xs + 0.5 - d / 2, ys + 0.5 - d / 2)
    a = np.zeros((d, d, 4), np.uint8)
    inside, rim = r <= d / 2, (r <= d / 2) & (r > d / 2 - ring)
    a[inside] = (*((70, 78, 86) if pressed else DARK), fill_a)
    a[rim] = (196, 198, 192, ring_a)
    return Image.fromarray(a, "RGBA")


def icon(draw_fn, size=24):
    im = Image.new("RGBA", (size, size))
    draw_fn(ImageDraw.Draw(im))
    return im


def _run(d):
    """A boot in a hurry. The three ways to move have to be told apart by their outline alone."""
    d.polygon([(9, 3), (15, 3), (15, 11), (21, 14), (22, 17), (22, 18), (7, 18), (7, 12), (9, 9)], fill=LIGHT)
    d.rectangle((7, 20, 22, 21), fill=LIGHT)
    for x in (12, 15):
        d.line((x, 11, x + 2, 9), fill=(*DARK, 255))
    d.line((9, 6, 15, 6), fill=(*DARK, 255))
    for y, x, length in ((7, 2, 4), (12, 1, 4), (17, 0, 5)):
        d.line((x, y, x + length - 1, y), fill=LIGHT)


def _shove(d):
    d.rectangle((3, 9, 8, 21), fill=LIGHT)
    for i, top in enumerate((4, 2, 3, 6)):
        d.rectangle((8 + i * 3, top, 9 + i * 3, 13), fill=LIGHT)
    d.rectangle((7, 11, 18, 20), fill=LIGHT)
    d.rectangle((9, 21, 16, 22), fill=LIGHT)
    d.line((3, 9, 5, 9), fill=(0, 0, 0, 0))
    d.point((3, 21), fill=(0, 0, 0, 0))


def _punch(d):
    d.rounded_rectangle((3, 6, 16, 18), 3, fill=LIGHT)
    for y in (9, 12, 15):
        d.line((3, y, 8, y), fill=(*DARK, 255))
    d.line((9, 7, 9, 17), fill=(*DARK, 255))
    d.rectangle((10, 11, 13, 13), fill=(*DARK, 255))
    d.rectangle((17, 8, 21, 16), fill=LIGHT)


def _crouch(d):
    """Seen from the front, close to the ground."""
    d.polygon([(8, 1), (15, 1), (15, 2), (12, 5), (11, 5), (8, 2)], fill=LIGHT)
    d.ellipse((9, 7, 14, 12), fill=LIGHT)
    d.polygon([(7, 14), (16, 14), (18, 18), (5, 18)], fill=LIGHT)
    d.line((5, 16, 2, 20), fill=LIGHT, width=3)
    d.line((18, 16, 21, 20), fill=LIGHT, width=3)
    d.rectangle((3, 20, 9, 21), fill=LIGHT)
    d.rectangle((14, 20, 20, 21), fill=LIGHT)
    d.line((12, 15, 12, 18), fill=(*DARK, 255))


def _dodge(d):
    """A way around something."""
    d.ellipse((8, 13, 15, 20), fill=LIGHT)
    d.arc((2, 4, 19, 24), 178, 338, fill=LIGHT, width=3)
    d.polygon([(14, 11), (23, 9), (20, 17)], fill=LIGHT)


def _attack(d):
    d.line((4, 20, 15, 9), fill=LIGHT, width=3)
    d.polygon([(12, 6), (16, 2), (22, 8), (18, 12)], fill=LIGHT)
    d.line((13, 17, 18, 21), fill=LIGHT, width=1)
    d.line((5, 6, 9, 10), fill=LIGHT, width=1)


def _hand(d):
    d.rectangle((9, 1, 11, 13), fill=LIGHT)
    d.rectangle((8, 9, 19, 19), fill=LIGHT)
    for x in (13, 16, 19):
        d.rectangle((x, 8, x + 1 if x < 19 else x, 12), fill=LIGHT)
    d.line((12, 9, 12, 12), fill=(*DARK, 255))
    d.line((15, 9, 15, 12), fill=(*DARK, 255))
    d.line((18, 9, 18, 12), fill=(*DARK, 255))
    d.line((8, 16, 4, 11), fill=LIGHT, width=3)
    d.rectangle((9, 20, 17, 22), fill=LIGHT)


def _bag(d):
    d.arc((8, 0, 15, 8), 180, 360, fill=LIGHT, width=2)
    d.rounded_rectangle((4, 4, 19, 22), 4, fill=LIGHT)
    d.line((4, 11, 19, 11), fill=(*DARK, 255))
    d.rectangle((7, 14, 16, 19), outline=(*DARK, 255))
    d.rectangle((11, 10, 12, 13), fill=(*DARK, 255))


def _stick(d):
    """The thumb on its way to the right, for the page that explains the buttons."""
    d.ellipse((1, 3, 18, 20), outline=LIGHT)
    d.ellipse((9, 7, 18, 16), fill=LIGHT)
    d.polygon([(20, 8), (23, 11), (23, 12), (20, 15)], fill=LIGHT)


def _zoom(d):
    """Two fingers that move apart."""
    for sign, x, y in ((-1, 9, 14), (1, 14, 9)):
        d.line((x, y, x + sign * 5, y - sign * 5), fill=LIGHT, width=2)
        tip = (x + sign * 7, y - sign * 7)
        d.polygon([tip, (tip[0] - sign * 6, tip[1]), (tip[0], tip[1] + sign * 6)], fill=LIGHT)


def _pause(d):
    d.rectangle((7, 5, 10, 18), fill=LIGHT)
    d.rectangle((14, 5, 17, 18), fill=LIGHT)


# 7x7 icons beside the bars on the HUD, for the kinds of things, and on small buttons. White,
# because their colour says how things stand. One meaning, one icon: food is the same bowl in
# the bag and on the HUD.
STATS = {
    "health": "..#.#..,.#####.,.#####.,.#####.,..###..,...#...,.......",
    "stamina": "...##..,..##...,.##....,.#####.,...##..,..##...,.##....",
    "food": "..#..#.,...#..#,..#..#.,.......,#######,.#####.,..###..",
    "shield": "######.,######.,######.,######.,.####..,..##...,.......",
    "warmth": "..###..,..#.#..,..#.#..,..###..,.#####.,.#####.,..###..",
    "rest": "..###..,.##....,.#.....,.#.....,.##...#,..#####,...###.",
    "water": "...#...,...#...,..###..,.#####.,.#####.,.#####.,..###..",
    "medical": "..###..,..###..,#######,#######,#######,..###..,..###..",
    "weapon": ".....##,....###,...###.,#.###..,.###...,..#....,##.#...",
    "tool": ".#####.,######.,.#####.,...#...,...#...,...#...,...#...",
    "clothing": ".##.##.,#######,#######,#.###.#,..###..,..###..,..###..",
    "bag": "..###..,..#.#..,.#####.,#######,##...##,#######,#######",
    "material": "#######,#######,.......,.######,.######,.......,######.",
    "toy": "...#...,...#...,#######,.#####.,..###..,.##.##.,.#...#.",
    "eye": ".......,..###..,.#...#.,#..#..#,.#...#.,..###..,.......",
    "man": "..###..,..###..,..###..,.#####.,#######,#.###.#,..#.#..",
    "child": "..###..,..###..,...#...,.#####.,..###..,.#####.,..#.#..",
    "check": ".......,......#,.....##,#...##.,##.##..,.###...,..#....",
    "missing": ".......,##...##,.##.##.,..###..,..###..,.##.##.,##...##",
    "sort": "#######,.......,#####..,.......,###....,.......,#......",
    "back": "...#...,..##...,.######,#######,.######,..##...,...#...",
    "mind": ".#####.,#######,#######,.#####.,..#....,.......,.#.....",
    "sun": "...#...,.#...#.,..###..,#.###.#,..###..,.#...#.,...#...",
    "moon": "..###..,.##....,##.....,##.....,##.....,.##....,..###..",
    "better": "...#...,..###..,.#####.,#######,.......,.......,.......",
    "worse": ".......,.......,.......,#######,.#####.,..###..,...#...",
    "close": "#.....#,##...##,.##.##.,..###..,.##.##.,##...##,#.....#",
}


def stat(name):
    im = Image.new("RGBA", (7, 7))
    for y, row in enumerate(STATS[name].split(",")):
        for x, c in enumerate(row):
            if c == "#":
                im.putpixel((x, y), (255, 255, 255, 255))
    return im


def ornament():
    """One figure of the alkhan khee, the hammer pattern: a single line that never ends. White, tinted by `Ornament`."""
    rows = "######..,#....#..,#.##.#..,#.#..#..,#.######".split(",")
    a = np.zeros((len(rows), len(rows[0]), 4), np.uint8)
    a[..., :3] = 255
    a[..., 3] = [[255 if c == "#" else 0 for c in row] for row in rows]
    return Image.fromarray(a, "RGBA")


def panel(size=24, corner=5):
    """What everything stands on: a hairline, brighter at the corners, and a dark edge that lifts it off the snow."""
    im = Image.new("RGBA", (size, size), (*INK, 246))
    d = ImageDraw.Draw(im)
    d.rectangle((0, 0, size - 1, size - 1), outline=(*INK, 200))
    d.rectangle((1, 1, size - 2, size - 2), outline=(*pal._rgb("#363842"), 255))
    for x, dx in ((1, 1), (size - 2, -1)):
        for y, dy in ((1, 1), (size - 2, -1)):
            d.line((x, y, x + dx * (corner - 1), y), fill=(*pal._rgb("#8d8f92"), 255))
            d.line((x, y, x, y + dy * (corner - 1)), fill=(*pal._rgb("#8d8f92"), 255))
    return im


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


def _landscape(n=108):
    """Dawn behind Bogd-like hills over a snow field."""
    ys, xs = np.mgrid[0:n, 0:n]
    im = np.zeros((n, n, 4), np.uint8)
    bands = ["#141a28", "#1d2536", "#2b3245", "#423f52", "#63505a", "#8a6459", "#b27d5a", "#d09b66"]
    k = np.clip((ys / (n * 0.56) * len(bands) + ((xs + ys) % 2) * 0.35), 0, len(bands) - 1).astype(int)
    table = np.array([pal._rgb(b) for b in bands], np.uint8)
    im[..., :3], im[..., 3] = table[k], 255
    for base, amp, seed, col in ((0.52, 0.17, 3, "#2a3044"), (0.60, 0.11, 8, "#1c2233")):
        ridge = n * (base - amp * (noise.fbm(xs / n * 4, xs * 0.0, 1, 4, seed, 4) - 0.2))
        im[ys > ridge, :3] = pal._rgb(col)
    f = ys > n * 0.64
    lv = np.clip(3.2 - (ys / n - 0.64) * 5 + (noise.fbm(xs / n * 4, ys / n * 8, 2, 8, 4, 3) - 0.5) * 2.4, 0, 5).astype(int)
    im[f, :3] = pal.TABLE[pal.INDEX["snow"], lv[f]]
    return Image.fromarray(im, "RGBA")


def app_icon():
    import characters
    import props
    from render import yaw_basis
    from dataclasses import replace
    bg = _landscape()
    fg = Image.new("RGBA", bg.size)
    g = render(props.ger("x")["parts"], 200, 180, 100, 120, reach=12, steps=110, shadows=False).image()
    g = g.crop(g.getbbox()).resize((84, 68), Image.NEAREST)
    fg.alpha_composite(g, (4, 26))
    basis = yaw_basis(45)
    parts = [replace(q, pos=q.pos @ basis, basis=q.basis @ basis) for q in characters.walker(characters.zb_chase(1.2))]
    z = render(parts, 64, 64, 32, 54, reach=4, steps=48, shadows=False).image()
    fg.alpha_composite(z, (44, 36))
    full = bg.copy()
    full.alpha_composite(fg)
    return bg, fg, full


def build_all(ui: Path, icon_dir: Path, fx: Path):
    for p in (ui, icon_dir, fx):
        p.mkdir(parents=True, exist_ok=True)
    disc(112, 2, 70, 120).save(ui / "stick_base.png")
    disc(46, 2, 150, 235).save(ui / "stick_knob.png")
    for name, d in (("button", 48), ("button_large", 62)):
        disc(d, 2, 120, 150).save(ui / f"{name}.png")
        disc(d, 3, 170, 255, True).save(ui / f"{name}_pressed.png")
    for name, fn in (("run", _run), ("attack", _attack), ("shove", _shove), ("punch", _punch), ("crouch", _crouch), ("dodge", _dodge), ("interact", _hand), ("bag", _bag), ("pause", _pause), ("stick", _stick), ("zoom", _zoom)):
        icon(fn).save(ui / f"icon_{name}.png")
    for name in STATS:
        stat(name).save(ui / f"stat_{name}.png")
    ornament().save(ui / "ornament.png")
    panel().save(ui / "panel.png")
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
    bg, fg, full = app_icon()
    full.crop((6, 6, 102, 102)).resize((192, 192), Image.NEAREST).save(icon_dir / "icon_192.png")
    full.crop((6, 6, 102, 102)).resize((768, 768), Image.NEAREST).resize((256, 256), Image.LANCZOS).save(icon_dir / "icon_256.png")
    bg.resize((432, 432), Image.NEAREST).save(icon_dir / "adaptive_background.png")
    pad = Image.new("RGBA", (162, 162))
    pad.alpha_composite(fg, (27, 27))
    pad.resize((486, 486), Image.NEAREST).crop((27, 27, 459, 459)).save(icon_dir / "adaptive_foreground.png")
    print("ui")


if __name__ == "__main__":
    import sys
    r = Path(sys.argv[1])
    build_all(r / "ui", r / "icon", r / "fx")
