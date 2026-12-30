"""Draws the faces of the two for the panels: one row per expression, and in each row how one
looks, blinks and speaks. The same people as in characters.py, seen from close up.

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


# --- Temuulen -------------------------------------------------------------------------------
# Sixteen: a longer face, a jaw, smaller eyes, stronger brows. See HeroReport in the game for when
# he looks like what.
HIS_EXPRESSIONS = ["calm", "glad", "worried", "tense", "cold", "tired", "hurt", "hungry"]
# Left eye, 6 wide, 5 high, from (15, 23).
HIS_EYES = {
    "open": ["......", ".#####", "##w##w", ".gwbbg", "......"],
    "wide": [".#####", "#wwwww", "#ww##w", ".gwbbg", "......"],
    "narrow": ["......", "......", "######", ".gwbbg", "..sss."],
    "low": ["......", "......", ".#####", "#.g#bg", ".ssss."],
    "smile": ["......", ".#####", "##w#b#", "..tttt", "......"],
    "blink": ["......", "......", "......", "######", "......"],
}
# Left brow, 8 wide, 3 high, from (13, 19).
HIS_BROWS = {
    "calm": ["........", ".#####++", "#######."],
    "up": [".#####..", "#######+", "........"],
    "worried": [".....###", "..#####.", "####...."],
    "bold": ["###.....", "#######.", "...#####"],
    "flat": ["........", "........", "########"],
}
# Mouth, 11 wide, 4 high, from (19, 34).
HIS_MOUTHS = {
    "calm": (["...........", "..rrrrrrr..", "...ttttt...", "..........."], ["..rrrrrrr..", "..rdddddr..", "...rrrrr...", "..........."]),
    "glad": ([".r.......r.", "..rrrrrrr..", "...ttttt...", "..........."], [".rrrrrrrrr.", "..rwwwwwr..", "...rrrrr...", "..........."]),
    "worried": (["...........", "...rrrrr...", "..r.....r..", "..........."], ["...rrrrr...", "..rdddddr..", "..rrrrrrr..", "..........."]),
    "tense": (["...........", "..rrrrrrr..", "..r.....r..", "...ttttt..."], ["..rrrrrrr..", "..rwwwwwr..", "..rrrrrrr..", "..........."]),
    "cold": (["...........", "..rr.rr.r..", "..r.rr.rr..", "..........."], ["..rrrrrrr..", "..rwwwwwr..", "...rrrrr...", "..........."]),
    "hurt": (["..rrrrrrr..", "..rwwwwwr..", "..rrrrrrr..", "..........."], ["..rrrrrrr..", "..rdddddr..", "..rrrrrrr..", "..........."]),
}
# eyes, left brow, right brow, mouth, light on the skin
HIS_LOOKS = {
    "calm": ("open", "calm", "calm", "calm", 0.0),
    "glad": ("smile", "up", "up", "glad", 0.25),
    "worried": ("open", "worried", "worried", "worried", -0.1),
    "tense": ("wide", "bold", "bold", "tense", 0.0),
    "cold": ("narrow", "worried", "worried", "cold", -0.25),
    "tired": ("low", "flat", "flat", "calm", -0.35),
    "hurt": ("narrow", "bold", "worried", "hurt", -0.3),
    "hungry": ("low", "worried", "worried", "calm", -0.2),
}


def draw_him(expression, column):
    eyes, left_brow, right_brow, mouth, light = HIS_LOOKS[expression]
    p = Picture()
    # The jacket with its collar of fur, and the zip.
    p.ball(24, 54.5, 23.5, 15.5, "jacket", 2.7, 2.2)
    p.rgb[(np.abs(XS - 24) < 1.0) & (YS > 43)] = pal.TABLE[pal.INDEX["dark"]][1]
    p.ball(24, 40.0, 8.0, 5.0, "skin", 2.7, 1.2)
    for s in (-1, 1):
        for i in range(5):
            p.ball(24 + s * (3.6 + 3.1 * i), 44.4 - 1.3 * i + 0.25 * i * i, 3.3, 2.9, "fur", 2.7, 2.6, line=False)
    # Ears, hair at the temples, and the face: a jaw below round cheeks.
    for s in (-1, 1):
        p.ball(24 + s * 11.7, 26.4, 2.3, 3.6, "skin", 3.2, 1.6)
    jaw = ((XS - 24) / 9.4) ** 4 + ((YS - 30.5) / 10.2) ** 4 < 1.0
    chin = np.abs(XS - 24) < 10.6 - np.clip(YS - 31.5, 0, 20) * 0.78
    skull = ((XS - 24) / 11.2) ** 2 + ((YS - 23.5) / 13.4) ** 2 < 1.0
    face = (skull | jaw) & chin & (YS < 41.2)
    p.outline(face)
    lit = 4.15 + light - 0.060 * (XS - 24) - 0.030 * (YS - 24)
    lit -= 0.8 * ((np.abs(XS - 24) > 6.4 + np.clip(36 - YS, 0, 9) * 0.38) & (YS > 28))       # below the cheekbones
    lit -= 0.9 * (YS > 38.8)
    p.rgb[face] = ramp("skin", lit)[face]
    p.there |= face
    temple = face & (np.abs(XS - 24) > 9.2) & (YS < 27.5) | face & (YS < 18.6 + 0.5 * np.sin(XS * 1.9)) & (YS > 15)
    p.rgb[temple] = ramp("wood", 0.7 + 1.0 * ((XS + YS).astype(int) % 3 == 0))[temple]
    # The cap that mother knitted.
    dome = p.ball(24, 15.5, 13.6, 13.8, "wood", 2.4, 2.4, where=YS < 17)
    rib = dome & ((XS + 0.12 * (XS - 24) * (YS - 4) / 8).astype(int) % 3 == 0)
    p.rgb[rib] = ramp("wood", 1.4 + 0.05 * (24 - XS))[rib]
    bend = YS - 0.018 * (XS - 24) ** 2
    cuff = (np.abs(XS - 24) < 14.0) & (bend > 11.0) & (bend < 16.6)
    p.outline(cuff)
    p.rgb[cuff] = ramp("fur", 2.9 - 0.075 * (XS - 24) - 0.9 * (XS.astype(int) % 3 == 0) - 0.5 * (bend > 15.4))[cuff]
    p.there |= cuff
    # What his face says.
    shown = eyes if column != "blink" else "blink"
    p.rows(15, 23, HIS_EYES[shown], INK)
    p.rows(27, 23, HIS_EYES[shown], INK, mirror=True)
    brow = {"#": ("wood", 0), "+": ("wood", 2)}
    p.rows(13, 19, HIS_BROWS[left_brow], brow)
    p.rows(27, 19, HIS_BROWS[right_brow], brow, mirror=True)
    p.dots([(25, y) for y in range(26, 31)], "skin", 3)
    p.dots([(23, 28), (23, 29), (23, 30)], "skin", 5)
    p.dots([(22, 31), (23, 31), (24, 31), (25, 31)], "skin", 2)
    p.rows(19, 34, HIS_MOUTHS[mouth][int(column == "speak")], INK | {"r": ("red", 1), "t": ("skin", 2)})
    for x, y in ((15, 30), (16, 31), (31, 31), (32, 30)):   # the frost has been at his cheeks
        p.dots([(x, y)], "red", 5)
    if expression == "cold":
        p.dots([(22, 30), (23, 30), (24, 30), (23, 31), (14, 30), (15, 31), (32, 31), (33, 30)], "red", 4)
        p.dots([(19, 17), (24, 16), (29, 17), (17, 21), (31, 21)], "white", 4)
    if expression in ("tired", "hungry"):
        p.dots([(16, 28), (17, 28), (18, 28), (19, 28), (28, 28), (29, 28), (30, 28), (31, 28)], "skin", 2)
    if expression == "hungry":
        p.dots([(15, 32), (16, 33), (17, 34), (32, 32), (31, 33), (30, 34)], "skin", 2)
    if expression == "hurt":                               # a graze on the cheekbone, nothing worse
        p.dots([(30, 30), (31, 30), (31, 31), (32, 31), (32, 32)], "red", 3)
        p.dots([(16, 21), (16, 22)], "ornament", 5)
    if expression == "tense":
        p.dots([(23, 21), (24, 22)], "skin", 2)
    return p.image()


def build(out: Path):
    for name, faces, picture in (("nomin", EXPRESSIONS, draw), ("temuulen", HIS_EXPRESSIONS, draw_him)):
        sheet = Image.new("RGBA", (CELL * len(COLUMNS), CELL * len(faces)))
        for row, expression in enumerate(faces):
            for i, column in enumerate(COLUMNS):
                sheet.paste(picture(expression, column), (i * CELL, row * CELL))
        sheet.save(out / f"{name}_faces.png", optimize=True)


if __name__ == "__main__":
    build(Path(sys.argv[1]))
