"""What the survivor looks like: his own clothes, what he puts on, what he carries, his wounds.

`figure()` is the whole person as (group, part). The game draws him in layers, like the state he
is in: the body in his own clothes, and over it one sheet for each thing that can be put on, held
or suffered. LAYERS says which groups belong to the sheet of a layer; characters.worn_frame()
keeps only those pixels of a picture of everything together, so whatever hides them in reality
does so in the game.

`g` is the solved skeleton, characters.Rig. Local axes are x forward, y right, z up.
"""
from __future__ import annotations

import numpy as np

import palette as pal
from render import Part, box, cut, ellipsoid, limb, moved, union

sin, cos = np.sin, np.cos


def _const(name, n):
    return np.full(n, pal.INDEX[name])


# --- his own clothes ---------------------------------------------------------------------------
def _torso(grow=0.0):
    return union(moved(ellipsoid((0.150 + grow, 0.205 + grow, 0.30)), (0, 0, 0.32)), moved(ellipsoid((0.145 + grow, 0.185 + grow, 0.17)), (0, 0, 0.04)), k=0.08)


def _jacket(q, n):
    seam = np.abs(((q[:, 2] + 0.02) % 0.13) - 0.065) > 0.052       # quilting
    zip_ = (np.abs(q[:, 1]) < 0.018) & (n[:, 0] > 0.3)
    hem = q[:, 2] < -0.045
    return np.where(zip_, pal.INDEX["dark"], pal.INDEX["jacket"]), np.where(hem & ~zip_, -1.0, np.where(seam & ~zip_, -0.9, 0.25))


def _face(q, n):
    r = _const("skin", len(q))
    b = np.full(len(q), 0.45)
    ahead = q[:, 0] > 0.05
    eyes = ahead & (np.abs(np.abs(q[:, 1]) - 0.054) < 0.017) & (np.abs(q[:, 2] + 0.022) < 0.018)
    hair = (q[:, 0] < 0.030) & (q[:, 2] > -0.085)
    strands = np.abs((np.arctan2(q[:, 1], q[:, 0]) * 2.6) % 1 - 0.5) > 0.27
    r[hair], b[hair] = pal.INDEX["wood"], np.where(strands, -1.2, -0.3)[hair]
    r[eyes], b[eyes] = pal.INDEX["dark"], -3
    return r, b


def _cap(q, n):
    cuff = q[:, 2] < 0.072
    rib = np.abs((np.arctan2(q[:, 1], q[:, 0]) * 3.2) % 1 - 0.5) > 0.36
    return np.where(cuff, pal.INDEX["fur"], pal.INDEX["wood"]), np.where(cuff, np.where(rib, -1.1, -0.5), np.where(rib, -0.7, 0.1))


def _boot(knee, ankle, toe):
    """The shaft reaches over the trousers; the sole is the darkest thing about him."""
    shaft = ankle + (knee - ankle) * 0.35
    way = (toe - ankle) / np.linalg.norm(toe - ankle)
    down = -((shaft - ankle) - way * ((shaft - ankle) @ way))
    down /= max(np.linalg.norm(down), 1e-6)

    def mat(q, n):
        sole = (q - ankle) @ down > 0.040
        return np.where(sole, pal.INDEX["dark"], pal.INDEX["pack"]), np.where(sole, 0.2, -0.45)
    return union(limb(shaft, ankle, 0.076, 0.074), limb(ankle, toe, 0.074, 0.062)), mat


def _sleeves(j, side, ramp, wrist, grow=0.0, cuff=0.86):
    """Both halves of a sleeve; `wrist` is (ramp, bias) of its last bit."""
    shoulder, elbow, hand = j[f"sh_{side}"], j[f"el_{side}"], j[f"ha_{side}"]
    way = (hand - elbow) / 0.25

    def lower(q, n):
        end = (q - elbow) @ way > 0.25 * cuff
        return np.where(end, pal.INDEX[wrist[0]], pal.INDEX[ramp]), np.where(end, wrist[1], 0.0)
    return [Part(limb(shoulder, elbow, 0.078 + grow, 0.066 + grow), ramp), Part(limb(elbow, hand, 0.066 + grow, 0.056 + grow), lower)]


# --- what he can put on ------------------------------------------------------------------------
def _leather(g):
    def hide(q, n):
        front = n[:, 0] > 0.25
        zip_ = front & (np.abs(q[:, 1] - 0.035 - 0.16 * np.clip(q[:, 2] - 0.30, 0, 1)) < 0.018)
        flap = front & (q[:, 2] > 0.36) & (np.abs(np.abs(q[:, 1]) - 0.095) < 0.020)
        belt = np.abs(q[:, 2] + 0.045) < 0.026
        return np.where(zip_ | belt, pal.INDEX["dark"], pal.INDEX["rust"]), np.where(belt | zip_, 0.9, np.where(flap, -0.5, 0.75))
    parts = [Part(_torso(0.004), hide, g.pelvis, g.torso_basis), Part(ellipsoid((0.128, 0.146, 0.062)), "dark", g.neck - g.torso_basis[2] * 0.01 - g.torso_basis[0] * 0.02, g.torso_basis)]
    for side in "lr":
        parts += _sleeves(g.f, side, "rust", ("rust", -1.3), 0.002)
    return parts


def _deel(g):
    """Blue winter deel: closed on the right side with a yellow border, orange sash, down over the knees."""
    j, tb = g.f, g.torso_basis

    def cloth(q, n):
        r, b = _const("blue", len(q)), np.full(len(q), 0.35)
        edge = (n[:, 0] > 0.05) & (np.abs(q[:, 2] - 0.47 + (q[:, 1] + 0.02) * 1.05) < 0.030) & (q[:, 1] > -0.04)
        side = (n[:, 0] > -0.2) & (np.abs(q[:, 1] - 0.150) < 0.017) & (q[:, 2] < 0.32)
        trim = edge | side
        r[trim], b[trim] = pal.INDEX["sash"], 0.3
        return r, b

    def skirt(q, n):
        r, b = _const("blue", len(q)), np.where(np.abs((np.arctan2(q[:, 1] - g.pelvis[1], q[:, 0] - g.pelvis[0]) * 1.9) % 1 - 0.5) > 0.40, -0.7, 0.15)
        away = np.stack([np.linalg.norm(q - end, axis=-1) for end in ends])
        down = np.where(away[0] < away[1], (q - j["knee_l"]) @ shin["l"], (q - j["knee_r"]) @ shin["r"])
        low = (down > 0.068) & (away.min(0) < 0.135)
        r[low], b[low] = pal.INDEX["sash"], -0.3
        return r, b

    shin, ends, folds = {}, [], []
    for side in "lr":
        hip, knee, ankle = j[f"hip_{side}"], j[f"knee_{side}"], j[f"ankle_{side}"]
        end = knee + (ankle - knee) * 0.10
        ends.append(end)
        shin[side] = (ankle - knee) / np.linalg.norm(ankle - knee)
        folds += [limb(hip, knee, 0.112, 0.112), limb(knee, end, 0.112, 0.112)]
    folds += [limb(g.pelvis, ends[0] + (ends[1] - ends[0]) * w, 0.120, 0.112) for w in (0.33, 0.67)]          # cloth between the legs
    parts = [Part(_torso(0.012), cloth, g.pelvis, tb), Part(ellipsoid((0.140, 0.156, 0.068)), lambda q, n: (_const("sash", len(q)), np.full(len(q), -0.6)), g.neck - tb[2] * 0.01 - tb[0] * 0.02, tb),
             Part(ellipsoid((0.176, 0.210, 0.058)), "orange", g.pelvis + tb[2] * 0.075, tb), Part(union(*folds, k=0.09), skirt)]
    for side in "lr":
        parts += _sleeves(j, side, "blue", ("sash", 0.2), 0.008)
    return parts


def _fur_hat(g):
    """Brown cloth with a thick rim of fur and the flaps tied up at the sides."""
    hb = g.head_basis
    at = g.head + hb[2] * 0.02 - hb[0] * 0.012
    dome = cut(ellipsoid((0.158, 0.158, 0.185)), moved(box((0.6, 0.6, 0.4)), (0, 0, -0.17)))
    rim = union(moved(ellipsoid((0.186, 0.182, 0.056)), (0, 0, 0.060)), *[moved(ellipsoid((0.085, 0.040, 0.078)), (-0.02, s * 0.150, 0.045)) for s in (-1, 1)], k=0.03)

    def fur(q, n):
        tuft = np.abs((np.arctan2(q[:, 1], q[:, 0]) * 3.7 + q[:, 2] * 5) % 1 - 0.5) > 0.32
        return _const("fur", len(q)), np.where(tuft, 0.1, 0.9)
    return [Part(dome, "wood", at, hb), Part(rim, fur, at, hb)]


def _hard_hat(g):
    hb = g.head_basis
    at = g.head + hb[2] * 0.02 - hb[0] * 0.012
    dome = cut(ellipsoid((0.172, 0.166, 0.186)), moved(box((0.6, 0.6, 0.4)), (0, 0, -0.158)))
    brim = moved(ellipsoid((0.205, 0.182, 0.024)), (0.022, 0, 0.050))

    def shell(q, n):
        ridge = (np.abs(q[:, 1]) < 0.022) & (q[:, 2] > 0.08)
        return _const("sash", len(q)), np.where(ridge, 1.3, 0.55)
    return [Part(union(dome, brim, k=0.01), shell, at, hb)]


def _straps(g, ramp):
    """Two bands from the shoulders down the chest and back under the arms."""
    body = _torso(0.022)

    def band(p):
        x, y, z = p[..., 0], np.abs(p[..., 1]), p[..., 2]
        down = np.maximum(np.abs(y - 0.105 - 0.16 * np.clip(0.34 - z, 0, 1)) - 0.021, 0.19 - z)
        return np.maximum(body(p), down) * 0.8
    return Part(band, ramp, g.pelvis, g.torso_basis)


def _bag(g, ramp, size, height, forward, roll=False):
    tb = g.torso_basis
    depth, width, tall = size

    def cloth(q, n):
        line = np.abs(q[:, 2] - tall * 0.25) < 0.018
        buckle = (n[:, 0] < -0.3) & (np.abs(np.abs(q[:, 1]) - width * 0.27) < 0.016) & (q[:, 2] > -tall * 0.12)
        lid = q[:, 2] > tall * 0.25
        return np.where(line, pal.INDEX["dark"], np.where(buckle, pal.INDEX["sash"], pal.INDEX[ramp])), np.where(lid, 0.4, -0.2)
    sack = union(box((depth, width, tall), 0.05), moved(box((depth * 0.6, width * 0.74, tall * 0.39), 0.04), (-depth * 0.53, 0, -tall * 0.19)), k=0.02)
    at = g.pelvis + tb[2] * height - tb[0] * (0.130 + depth / 2)
    parts = [Part(sack, cloth, at, tb), _straps(g, forward)]
    if roll:
        def mat(q, n):
            tie = np.abs(np.abs(q[:, 1]) - 0.105) < 0.017
            return np.where(tie, pal.INDEX["dark"], pal.INDEX["ornament"]), np.where(np.abs(q[:, 1]) > 0.185, 1.0, 0.3)
        parts.append(Part(limb((0, -0.165, 0), (0, 0.165, 0), 0.066), mat, at + tb[2] * (tall / 2 + 0.045) + tb[0] * 0.01, tb))
    return parts


def _plated(g):
    """The leather jacket with pieces of a roof wired onto chest, back and shoulders."""
    body = _torso(0.020)

    def plates(p):
        x, y, z = np.abs(p[..., 0]), np.abs(p[..., 1]), p[..., 2]
        gap = np.maximum(np.maximum(0.045 - x, 0.012 - y), y - 0.155)
        rows = np.maximum(np.abs(z - 0.27) - 0.185, 0.010 - np.abs(z - 0.25))
        return np.maximum(body(p), np.maximum(gap, rows)) * 0.8

    def rust(q, n):
        spot = np.sin(q[:, 0] * 31 + q[:, 1] * 23) * np.sin(q[:, 2] * 27 + 1.0) > 0.45
        return np.where(spot, pal.INDEX["rust"], pal.INDEX["metal"]), np.where(spot, -0.2, 0.5)
    parts = _leather(g) + [Part(plates, rust, g.pelvis, g.torso_basis)]
    for side in "lr":
        shoulder, elbow = g.f[f"sh_{side}"], g.f[f"el_{side}"]
        parts.append(Part(moved(ellipsoid((0.105, 0.100, 0.075)), shoulder + (elbow - shoulder) * 0.12 + np.array([0.0, 0.0, 0.03])), rust))
    return parts


def _mittens(g):
    parts = []
    for s in "lr":
        hand = g.f[f"ha_{s}"]
        fore = (hand - g.f[f"el_{s}"]) / 0.25
        parts += [Part(moved(ellipsoid((0.066, 0.066, 0.072)), hand + fore * 0.047), "ochre"), Part(limb(hand - fore * 0.020, hand + fore * 0.004, 0.072), "fur")]
    return parts


def _felt_boots(g):
    """Grey felt up to the knee, a red border, a thick sole."""
    parts = []
    for s in "lr":
        knee, ankle, toe = g.f[f"knee_{s}"], g.f[f"ankle_{s}"], g.f[f"toe_{s}"]
        top = ankle + (knee - ankle) * 0.62
        up_ = (top - ankle) / np.linalg.norm(top - ankle)
        way = (toe - ankle) / np.linalg.norm(toe - ankle)
        down = -(up_ - way * (up_ @ way))
        down /= max(np.linalg.norm(down), 1e-6)

        def mat(q, n, ankle=ankle, up_=up_, down=down, tall=np.linalg.norm(top - ankle)):
            sole = (q - ankle) @ down > 0.046
            rim = ((q - ankle) @ up_ > tall - 0.020) & ~sole
            return np.where(sole, pal.INDEX["dark"], np.where(rim, pal.INDEX["red"], pal.INDEX["felt"])), np.where(sole, 0.2, np.where(rim, 0.3, -1.3))
        parts.append(Part(union(limb(top, ankle, 0.088, 0.082), limb(ankle, toe, 0.082, 0.070)), mat))
    return parts


BACK = {"rucksack": lambda g: _bag(g, "pack", (0.17, 0.27, 0.36), 0.33, "wood"),
        "hiking_pack": lambda g: _bag(g, "green", (0.20, 0.30, 0.47), 0.30, "metal", True)}
HEAD = {"fur_hat": _fur_hat, "hard_hat": _hard_hat}
BODY = {"leather_jacket": _leather, "winter_deel": _deel, "plated_jacket": _plated}
HANDS = {"mittens": _mittens}
FEET = {"felt_boots": _felt_boots}


# --- what happens to him -------------------------------------------------------------------------
def _forearm(g, a, b):
    elbow, hand = g.f["el_l"], g.f["ha_l"]
    return elbow + (hand - elbow) * a, elbow + (hand - elbow) * b


def _patch(*of):
    """Only as much of a surface as the blob beside it covers."""
    return lambda p: np.max([f(p) for f in of], 0)


def _torn_sleeve(g):
    """A gash across the outside of the forearm, and what ran out of it."""
    j, tb = g.f, g.torso_basis
    a, b = _forearm(g, 0.20, 0.78)
    out = tb[0] * 0.55 - tb[1] * 0.75
    way = (b - a) / np.linalg.norm(b - a)
    out = out - way * (out @ way)
    out = out / np.linalg.norm(out) * 0.050
    side = np.cross(way, out)
    gash = union(limb(a + (b - a) * 0.22 + out - side * 0.7, a + (b - a) * 0.62 + out + side * 0.7, 0.030, 0.036), limb(a + (b - a) * 0.60 + out * 0.8, b + out * 0.8, 0.026, 0.018))

    def mat(q, n):
        raw = np.abs((q - a) @ way / np.linalg.norm(b - a) - 0.42) < 0.13
        return np.where(raw, pal.INDEX["red"], pal.INDEX["blood"]), np.where(raw, -0.6, -0.2)
    return [Part(_patch(limb(a, b, 0.071, 0.066), gash), mat, outline=False)]


def _bandage(g, soaked=False):
    a, b = _forearm(g, 0.26, 0.70)
    way = (b - a) / np.linalg.norm(b - a)

    def mat(q, n):
        t = (q - a) @ way / np.linalg.norm(b - a)
        fold = np.abs((t * 3.0) % 1 - 0.5) > 0.36
        stain = soaked & (np.abs(t - 0.55) < 0.30) & (np.sin(q[:, 0] * 50 + q[:, 1] * 60) > -0.55)
        return np.where(stain, pal.INDEX["blood"], pal.INDEX["white"]), np.where(stain, 0.6, np.where(fold, -1.2, -0.3))
    return [Part(limb(a, b, 0.0745, 0.0715), mat)]


def _torn_thigh(g):
    """On the right thigh: the leg he spares when he limps."""
    j = g.f
    hip, knee = j["hip_r"], j["knee_r"]
    bone = knee - hip
    ahead = np.cross(np.cross(bone, np.array([1.0, 0.25, 0.0])), bone)
    ahead = ahead / max(np.linalg.norm(ahead), 1e-6)
    at = hip + bone * 0.72 + ahead * 0.035
    long = bone / np.linalg.norm(bone)
    return [Part(limb(at - long * 0.055, at + long * 0.045, 0.058, 0.050), "blood", outline=False)]


# `wound_leg` is drawn below the coat, everything else above it.
MARKS = {"wound_arm": _torn_sleeve, "bandage": _bandage, "bandage_soaked": lambda g: _bandage(g, True), "wound_leg": _torn_thigh}


def _used(what, g):
    """What is eaten, drunk or tied on. It goes with the left arm."""
    j, tb = g.f, g.torso_basis
    hand = j["ha_l"]
    fore = (hand - j["el_l"]) / np.linalg.norm(hand - j["el_l"])
    if what == "food":
        return [Part(moved(ellipsoid((0.050, 0.050, 0.038)), hand + fore * 0.075 + tb[0] * 0.02), "straw")]
    if what == "bottle":
        lips = g.head + tb[0] * 0.13 - tb[2] * 0.07
        way = lips - hand                                     # the neck always points at the mouth
        way = way / np.linalg.norm(way)
        way = way + np.array([0.0, 0.0, 0.8]) * (np.linalg.norm(lips - hand) > 0.24)
        way = way / np.linalg.norm(way)
        at = hand + fore * 0.03
        return [Part(limb(at - way * 0.10, at + way * 0.08, 0.044), "blue"), Part(limb(at + way * 0.08, at + way * 0.15, 0.022), "white")]
    if what == "bandage":
        return [Part(limb(j["el_l"] + fore * 0.09, j["el_l"] + fore * 0.21, 0.076), "white"), Part(moved(ellipsoid((0.036, 0.036, 0.036)), j["ha_r"] + (j["ha_r"] - j["el_r"]) * 0.30), "white")]
    return []


# --- everything together --------------------------------------------------------------------------
# Which groups of parts belong to the sheet of a layer: its own, and those next to it, where only
# what it changes about them is kept (the shadow of a skirt on the boots, a face under a brim).
LAYERS = {"coat": ("coat", ("legs", "hands")), "hat": ("hat", ("head",)), "bag": ("bag", ()), "mark": ("mark", ()), "gloves": ("gloves", ()), "boots": ("boots", ())}
LOOKS = {name: "bag" for name in BACK} | {name: "hat" for name in HEAD} | {name: "coat" for name in BODY} | {name: "mark" for name in MARKS} | {name: "gloves" for name in HANDS} | {name: "boots" for name in FEET}
# Nobody goes to bed with a rucksack on.
TAKEN_OFF = {"bag": ("to_lie", "lie")}


def figure(g, uses="", *looks) -> list[tuple[str, Part]]:
    """The survivor, wearing and suffering `looks`."""
    j, tb, hb = g.f, g.torso_basis, g.head_basis
    on = {LOOKS[look] for look in looks}
    parts = [("head", Part(ellipsoid((0.135, 0.135, 0.150)), _face, g.head, hb))]
    parts += [("head", Part(moved(ellipsoid((0.032, 0.026, 0.036)), (0.012, s * 0.128, -0.018)), "skin", g.head, hb)) for s in (-1, 1)]
    if "hat" not in on:
        parts.append(("cap", Part(cut(ellipsoid((0.152, 0.152, 0.165)), moved(box((0.6, 0.6, 0.4)), (0, 0, -0.166))), _cap, g.head + hb[2] * 0.02 - hb[0] * 0.012, hb)))
    if "coat" not in on:
        parts += [("jacket", Part(_torso(), _jacket, g.pelvis, tb)), ("jacket", Part(ellipsoid((0.135, 0.150, 0.065)), "fur", g.neck - tb[2] * 0.01 - tb[0] * 0.02, tb))]
        parts += [("jacket", q) for side in "lr" for q in _sleeves(j, side, "jacket", ("jacket", -1.4))]
    for s in "lr":
        parts.append(("hands", Part(moved(ellipsoid((0.058, 0.058, 0.062)), j[f"ha_{s}"] + (j[f"ha_{s}"] - j[f"el_{s}"]) * 0.18), "dark")))
        parts.append(("legs", Part(union(limb(j[f"hip_{s}"], j[f"knee_{s}"], 0.098, 0.076), limb(j[f"knee_{s}"], j[f"ankle_{s}"], 0.076, 0.062)), "jeans")))
        parts.append(("legs", Part(*_boot(j[f"knee_{s}"], j[f"ankle_{s}"], j[f"toe_{s}"]))))
    for look in looks:
        if look not in MARKS or uses != "bandage":         # while he ties one on, that is drawn with the hands
            parts += [(LOOKS[look], q) for q in (BACK | HEAD | BODY | MARKS | HANDS | FEET)[look](g)]
    return parts + [("used", q) for q in _used(uses, g)]
