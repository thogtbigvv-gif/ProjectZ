"""The logo of the game, cut out of the sheet it was drawn on.

    python3 tools/art/logo.py

tools/art/brand/sheet.jpg is not generated: it is the logo as its author gave it, with four versions
on one dark ground. This takes from it the logo for the title screen, the picture that is shown while
the game loads, and the icons of the app. Another sheet needs other boxes below, and nothing else.
"""
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[2]
SHEET = ROOT / "tools/art/brand/sheet.jpg"

# Where things are on the sheet: left, top, right, bottom.
LOGO = (422, 52, 922, 374)             # without the line below it, which the game writes in its own language
WHOLE = (422, 52, 922, 408)            # with it
EMBLEM = (148, 452, 374, 670)

GROUND = (13, 14, 20)                  # of the menu, see boot_splash/bg_color in project.godot
SCALE = 2                              # edges are drawn finer than on the sheet, for large screens


def cut(sheet: Image.Image, box, dark=16.0, light=58.0) -> Image.Image:
    """The part in `box` without the ground. What is darker than `dark` above it is ground, too."""
    part = sheet.crop(box)
    rgb = np.asarray(part.resize((part.width * SCALE, part.height * SCALE), Image.LANCZOS)).astype(float)
    edge = np.concatenate([rgb[:6].reshape(-1, 3), rgb[-6:].reshape(-1, 3), rgb[:, :6].reshape(-1, 3), rgb[:, -6:].reshape(-1, 3)])
    ground = np.median(edge, axis=0)
    alpha = np.clip(((rgb - ground).max(axis=2) - dark) / (light - dark), 0.0, 1.0)
    # An edge is a mixture of both: take the ground out of it again, or it leaves a dark rim.
    own = np.where(alpha[..., None] > 0.0, (rgb - ground * (1.0 - alpha[..., None])) / np.maximum(alpha[..., None], 0.15), 0.0)
    out = np.dstack([np.clip(own, 0, 255), alpha * 255.0]).round().astype(np.uint8)
    picture = Image.fromarray(out, "RGBA")
    return picture.crop(picture.getchannel("A").point(lambda a: 255 * (a > 40)).getbbox())


def fit(picture: Image.Image, size, share: float, down=0.0) -> Image.Image:
    """In the middle of a transparent square, as large as `share` of it."""
    room = Image.new("RGBA", (size, size))
    scale = size * share / max(picture.size)
    small = resize(picture, (round(picture.width * scale), round(picture.height * scale)))
    room.alpha_composite(small, ((size - small.width) // 2, round((size - small.height) / 2 + down * size)))
    return room


def resize(picture: Image.Image, size) -> Image.Image:
    return picture.convert("RGBa").resize(size, Image.LANCZOS).convert("RGBA")


def on_ground(picture: Image.Image, size, width: int) -> Image.Image:
    room = Image.new("RGBA", size, GROUND + (255,))
    small = resize(picture, (width, round(picture.height * width / picture.width)))
    room.alpha_composite(small, ((size[0] - small.width) // 2, (size[1] - small.height) // 2))
    return room.convert("RGB")


def night(size: int) -> Image.Image:
    """The ground of the icons: that of the sheet, a little lighter in the middle."""
    y, x = np.mgrid[0:size, 0:size] / (size - 1) - 0.5
    light = np.clip(1.0 - np.hypot(x, y) / 0.62, 0.0, 1.0)[..., None]
    rgb = np.array([13, 15, 20]) + light * np.array([17, 22, 28])
    return Image.fromarray(rgb.round().astype(np.uint8), "RGB").convert("RGBA")


def tile(size: int) -> Image.Image:
    """The icon with round corners, where the system does not cut its own shape."""
    large = night(size * 4)
    mask = Image.new("L", large.size)
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, size * 4 - 1, size * 4 - 1), radius=size * 4 * 0.18, fill=255)
    large.putalpha(mask)
    return resize(large, (size, size))


def build() -> None:
    sheet = Image.open(SHEET).convert("RGB")
    icons = ROOT / "assets/icon"
    logos = ROOT / "assets/logo"
    for folder in (icons, logos):
        folder.mkdir(parents=True, exist_ok=True)
    cut(sheet, LOGO).save(logos / "logo.png", optimize=True)

    whole = cut(sheet, WHOLE)
    on_ground(whole, (1280, 720), 640).save(logos / "loading.png", optimize=True)
    on_ground(whole, (1280, 480), 520).save(ROOT / "docs/logo.png", optimize=True)      # for the readme, which may be white

    emblem = cut(sheet, EMBLEM)
    for size in (192, 256):
        icon = tile(size)
        icon.alpha_composite(fit(emblem, size, 0.86, -0.01))
        icon.save(icons / f"icon_{size}.png", optimize=True)
    # Android cuts a circle or a square out of these, at the smallest one of 144 px around the middle.
    night(432).save(icons / "adaptive_background.png", optimize=True)
    front = fit(emblem, 432, 0.55, -0.02)
    y, x = np.nonzero(np.asarray(front)[..., 3] > 40)
    assert np.hypot(x - 215.5, y - 215.5).max() < 142.0, "a corner would be cut off"
    front.save(icons / "adaptive_foreground.png", optimize=True)
    # Themed icons take their colour from the phone, so only the shape counts.
    shape = np.asarray(front).astype(float)
    bright = np.clip(shape[..., :3].max(axis=2) / 150.0, 0.0, 1.0)
    white = np.full(shape.shape, 255, np.uint8)
    white[..., 3] = (shape[..., 3] * bright).round().astype(np.uint8)
    Image.fromarray(white, "RGBA").save(icons / "adaptive_monochrome.png", optimize=True)
    print("logo")


if __name__ == "__main__":
    build()
