"""Draws Nomin's face for the panels: one row per expression, and in each row how she looks,
how she blinks and how she speaks. The same child as in characters.py, seen from close up.

    python3 tools/art/portraits.py assets/prototype/ui
"""
import sys
from pathlib import Path

import numpy as np
from PIL import Image

import palette as pal

CELL = 48
## Rows and columns, see SisterFace in the game.
EXPRESSIONS = ["calm", "happy", "laugh", "sad", "afraid", "cold", "ill", "tired", "asleep", "cheeky"]
COLUMNS = ["open", "blink", "speak"]
LIGHT = np.array([-0.50, -0.62, 0.60])
LIGHT = LIGHT / np.linalg.norm(LIGHT)
YS, XS = np.mgrid[0:CELL, 0:CELL] + 0.5
FACE = (24.0, 23.5, 12.6, 13.6)       # middle and radii


def ramp(name, shade):
    """Colours of a ramp for shades from 0 to 5."""
    return pal.TABLE[pal.INDEX[name]][np.clip(np.floor(shade), 0, 5).astype(int)]


class Picture:
    def __init__(self):
        self.rgb = np.zeros((CELL, CELL, 3), np.uint8)
        self.there = np.zeros((CELL, CELL), bool)

    def ball(self, x, y, rx, ry, name, base=2.6, span=2.4, where=None, tilt=0.0, line=True):
        """Something round, lit from the upper left, with a dark line around it."""
        c, s = np.cos(tilt), np.sin(tilt)
        dx, dy = XS - x, YS - y
        u, v = (dx * c + dy * s) / rx, (-dx * s + dy * c) / ry
        r2 = u * u + v * v
        inside = r2 <= 1.0
        if where is not None:
            inside &= where
        nz = np.sqrt(np.clip(1.0 - r2, 0, 1))
        nx, ny = u * c - v * s, u * s + v * c
        lit = nx * LIGHT[0] + ny * LIGHT[1] + nz * LIGHT[2]
        if line:
            self.outline(inside)
        self.rgb[inside] = ramp(name, base + span * (lit - 0.35))[inside]
        self.there |= inside
        return inside

    def outline(self, inside):
        grown = inside.copy()
        grown[1:] |= inside[:-1]
        grown[:-1] |= inside[1:]
        grown[:, 1:] |= inside[:, :-1]
        grown[:, :-1] |= inside[:, 1:]
        ring = grown & ~inside
        self.rgb[ring] = pal.OUTLINE_RGB
        self.there |= ring

    def dots(self, points, name, step):
        for x, y in points:
            self.rgb[int(y), int(x)] = pal.TABLE[pal.INDEX[name]][step]
            self.there[int(y), int(x)] = True

    def rows(self, x, y, lines, colours, mirror=False):
        """A little drawing in letters; `colours` says what each letter is."""
        for dy, line in enumerate(lines):
            for dx, letter in enumerate(reversed(line) if mirror else line):
                if letter in colours:
                    self.dots([(x + dx, y + dy)], *colours[letter])

    def image(self):
        rgba = np.dstack([self.rgb, np.where(self.there, 255, 0).astype(np.uint8)])
        return Image.fromarray(rgba, "RGBA")


INK = {"#": ("dark", 0), "+": ("dark", 3), "w": ("white", 5), "g": ("white", 3), "b": ("wood", 1), "r": ("red", 2), "R": ("red", 4), "d": ("red", 0), "s": ("skin", 2), "t": ("skin", 3), "h": ("skin", 5), "c": ("ornament", 5)}

# Eyes of the left side; the other one is the mirror image. 6 wide, 6 high, from (15, 22).
EYES = {
    "open": [".####.", "#ww##.", ".ww##.", ".wwbb.", "..gb..", "......"],
    "wide": [".####.", "#wwww#", "#ww#w#", "#wwbw#", ".wwww.", "......"],
    "half": ["......", ".####.", "#ww##.", ".wwbb.", "..gb..", "......"],
    "low": ["......", "......", "..####", ".####.", ".gwbb.", "..ss.."],
    "shut": ["......", "......", "......", "#...#.", ".###..", "......"],
    "smile": ["......", "......", ".###..", "#...#.", "......", "......"],
    "blink": ["......", "......", "......", "#####.", "......", "......"],
}
# Brows of the left side, 7 wide, 3 high, from (14, 18).
BROWS = {
    "calm": [".......", "..++++.", ".+....."],
    "up": ["..++++.", ".+....+", "......."],
    "worried": [".....++", "...++..", ".++...."],
    "flat": [".......", ".......", ".+++++."],
    "bold": [".......", "+++....", "...+++."],
}
# Mouths, 11 wide, 5 high, from (19, 31). The second is while she speaks.
MOUTHS = {
    "calm": ([".........", ".........", ".r.....r.", "..rrrrr..", "...ttt..."], [".........", "..rrrrr..", "..rdddr..", "...rrr...", "........."]),
    "happy": ([".........", ".r.....r.", ".rr...rr.", "..rrrrr..", "...ttt..."], [".r.....r.", "..rwwwr..", "..rdddr..", "...rRr...", "........."]),
    "laugh": (["rrrrrrrrr", "rwwwwwwwr", ".rdddddr.", "..rRRRr..", "...rrr..."], [".........", "rrrrrrrrr", ".rwwwwwr.", "..rrrrr..", "........."]),
    "sad": ([".........", ".........", "...rrr...", "..r...r..", "........."], [".........", "...rrr...", "..rdddr..", "..r...r..", "........."]),
    "afraid": (["...rrr...", "..rdddr..", "..rdddr..", "...rrr...", "........."], [".........", "..rrrrr..", "..rdddr..", "...rrr...", "........."]),
    "cold": ([".........", ".........", "..r.rr.r.", ".r.r..r..", "........."], [".........", "..rrrrr..", "..rwwwr..", "...rrr...", "........."]),
    "flat": ([".........", ".........", ".........", "..rrrrr..", "...ttt..."], [".........", ".........", "..rrrrr..", "...rdr...", "........."]),
    "small": ([".........", ".........", "...rrr...", "...rdr...", "....r...."], [".........", ".........", "...rrr...", "...rdr...", "....r...."]),
    "cheeky": ([".........", ".......r.", "......rr.", "..rrrrr..", "...ttt..."], ["........r", "..rrrrrr.", "..rwwwr..", "...rrr...", "........."]),
}
# eyes, left brow, right brow, mouth, redness of the cheeks, look of the skin
LOOKS = {
    "calm": ("open", "calm", "calm", "calm", 1, 0.0),
    "happy": ("open", "up", "up", "happy", 2, 0.2),
    "laugh": ("smile", "up", "up", "laugh", 3, 0.3),
    "sad": ("low", "worried", "worried", "sad", 1, -0.3),
    "afraid": ("wide", "worried", "worried", "afraid", 0, -0.2),
    "cold": ("half", "worried", "worried", "cold", 2, -0.3),
    "ill": ("low", "flat", "flat", "flat", 3, -0.1),
    "tired": ("half", "flat", "flat", "flat", 1, -0.3),
    "asleep": ("shut", "calm", "calm", "small", 2, -0.4),
    "cheeky": ("open", "bold", "up", "cheeky", 2, 0.2),
}


def draw(expression, column):
    eyes, left_brow, right_brow, mouth, cheeks, light = LOOKS[expression]
    p = Picture()
    fx, fy, frx, fry = FACE
    is_wrapped = expression in ("cold", "ill", "asleep")
    # Behind her: the hair, and the braids that hang down to her shoulders.
    p.ball(24, 21.5, 15.6, 16.0, "dark", 1.9, 2.4)
    for s in (-1, 1):
        x = 24 + s * 15.2
        for i, y in enumerate((30, 34.4, 38.6)):
            p.ball(x + s * 0.5 * i, y, 3.5 - 0.3 * i, 3.2, "dark", 2.2, 2.8)
    # The dress with its collar, or a blanket.
    body = p.ball(24, 52.5, 19.5, 15.0, "sash", 2.7, 2.2)
    if is_wrapped:
        patch = ((np.floor((XS + YS * 0.35) / 6.5) + np.floor((YS - XS * 0.2) / 5.5)) % 3).astype(int)
        shade = 2.9 + 1.4 * ((24 - XS) / 24 * 0.5 + (44 - YS) / 24)
        for i, name in enumerate(("red", "ornament", "straw")):
            at = body & (patch == i)
            p.rgb[at] = ramp(name, shade)[at]
        p.ball(24, 40.4, 11.5, 4.2, "red", 2.6, 2.0)
    else:
        knit = body & (XS.astype(int) % 3 == 0)
        p.rgb[knit] = ramp("sash", np.full((CELL, CELL), 1.6))[knit]
        p.ball(24, 39.8, 9.2, 3.8, "white", 3.4, 2.2)
        p.dots([(x, y) for x in range(17, 32, 2) for y in (39, 40, 41)], "white", 2)
    # The face, and the hair that falls into it on both sides of the parting.
    p.ball(fx, fy, frx, fry, "skin", 4.15 + light, 1.25, line=False)
    shadow = (YS < 14.5) & (((XS - fx) / frx) ** 2 + ((YS - fy) / fry) ** 2 < 1.0)
    p.rgb[shadow] = ramp("skin", np.full((CELL, CELL), 3.2))[shadow]
    fringe = (((XS - 24) / 14.6) ** 2 + ((YS - 20.5) / 15.0) ** 2 < 1.0) & (YS < 13.6 + 0.075 * (XS - 24) ** 2 * (np.abs(XS - 24) > 1) - 1.2 * (np.abs(XS - 24) < 2.2))
    fringe |= (np.abs(XS - 24) > 11.2) & (YS < 31) & (YS > 10) & (((XS - 24) / 14.2) ** 2 + ((YS - 21.5) / 14.5) ** 2 < 1.0)
    fringe &= ~((np.abs(XS - 24) < 9.6) & (YS > 18.2))
    strands = 1.9 + 1.7 * np.clip((18 - YS) / 16, 0, 1) * ((XS + 0.6 * YS).astype(int) % 5 < 2) + 0.9 * (XS < 24) * (YS < 13)
    p.rgb[fringe] = ramp("dark", strands)[fringe]
    p.dots([(23, y) for y in range(5, 12)], "skin", 1)
    for s in (-1, 1):                                     # the ribbons
        x = 24 + s * 14.6
        p.ball(x - s * 1.6, 28.4, 2.7, 1.9, "red", 3.3, 2.2, tilt=s * 0.5)
        p.ball(x + s * 1.8, 28.4, 2.7, 1.9, "red", 3.0, 2.2, tilt=-s * 0.5)
        p.ball(x + s * 1.2, 41.6, 2.4, 1.7, "red", 3.0, 2.2)
    # What her face says.
    shown = eyes if column != "blink" or eyes in ("shut", "smile") else "blink"
    p.rows(15, 22, EYES[shown], INK)
    p.rows(27, 22, EYES[shown], INK, mirror=True)
    p.rows(14, 18, BROWS[left_brow], INK)
    p.rows(27, 18, BROWS[right_brow], INK, mirror=True)
    if shown in ("open", "half"):                          # the light is on the same side in both eyes
        p.dots([(18, 23 + (shown == "half")), (28, 23 + (shown == "half"))], "white", 5)
    p.dots([(23, 29), (24, 29)], "skin", 2)
    p.dots([(22, 28)], "skin", 5)
    p.rows(20, 31, MOUTHS[mouth][int(column == "speak")], INK)
    if cheeks:
        spots = [(14, 29), (15, 29), (16, 29), (15, 30)] if cheeks < 3 else [(14, 28), (15, 28), (16, 28), (14, 29), (15, 29), (16, 29), (17, 29), (15, 30), (16, 30)]
        tone = ("red", 5) if cheeks < 2 else ("red", 4)
        p.dots(spots, *tone)
        p.dots([(47 - x, y) for x, y in spots], *tone)
    if expression == "cold":
        p.dots([(22, 28), (23, 28), (24, 28), (23, 29), (24, 29)], "red", 4)
    if expression == "sad":
        p.dots([(16, 28), (16, 29)], "ornament", 5)
    if expression == "ill":
        p.dots([(33, 15), (33, 16), (32, 17), (33, 17), (34, 17), (33, 18)], "ornament", 5)
    if expression == "tired":
        p.dots([(16, 28), (17, 28), (18, 28), (29, 28), (30, 28), (31, 28)], "skin", 2)
    return p.image()


def build(out: Path):
    sheet = Image.new("RGBA", (CELL * len(COLUMNS), CELL * len(EXPRESSIONS)))
    for row, expression in enumerate(EXPRESSIONS):
        for i, column in enumerate(COLUMNS):
            sheet.paste(draw(expression, column), (i * CELL, row * CELL))
    sheet.save(out / "nomin_faces.png", optimize=True)


if __name__ == "__main__":
    build(Path(sys.argv[1]))
