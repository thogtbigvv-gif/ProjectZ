"""Furniture of flats, gers, the garage and the shop's back rooms. See prop_kit for the axes.

Everything in here can be searched, slept on, sat on, read or broken up. Decoration without
a use does not belong here.
"""
from __future__ import annotations

import numpy as np

import noise
from prop_kit import I, _front, drawer, drawn, hollow, inside, leaf, mat, n3, rusty, solid, with_open
from render import box, cut, cylinder, ellipsoid, limb, moved, tile_part, union


def _lines(q, n, *tests):
    """Dark gaps on the front face, where any of the tests holds."""
    hit = np.zeros(len(q), bool)
    for t in tests:
        hit |= t
    return (n[:, 1] > 0.5) & hit


def desk(axis, is_open=False):
    """School desk with drawers on the right, a lamp and a child's drawing."""
    lng, dep = 1.10, 0.52
    top = moved(box((lng, dep, 0.05), 0.01), (0, 0, 0.74))
    legs = union(*[moved(box((0.05, 0.05, 0.72)), (-0.50, y, 0.36)) for y in (-0.21, 0.21)], moved(box((0.60, 0.03, 0.30)), (-0.22, -0.22, 0.56)))
    case = moved(box((0.42, dep - 0.06, 0.70), 0.01), (0.31, 0, 0.36))

    def drawers(q, n):
        r, b = np.full(len(q), I["wood"]), (n3(q, 5, 3) - 0.5) * 0.9 + 0.5
        b[_lines(q, n, np.abs(((q[:, 2] - 0.04) % 0.225) - 0.01) < 0.014)] -= 1.8
        knob = (n[:, 1] > 0.5) & (np.abs(q[:, 0] - 0.31) < 0.05) & (np.abs(((q[:, 2] - 0.04) % 0.225) - 0.12) < 0.018)
        r[knob], b[knob] = I["sash"], 0.8
        return r, b
    lamp = union(moved(cylinder(0.08, 0.03), (0.40, -0.12, 0.78)), limb((0.40, -0.12, 0.78), (0.32, -0.14, 1.04), 0.016), limb((0.32, -0.14, 1.04), (0.20, -0.06, 1.10), 0.016), moved(ellipsoid((0.09, 0.09, 0.07)), (0.16, -0.03, 1.08)))
    sheets = moved(box((0.26, 0.20, 0.012)), (-0.20, 0.06, 0.772))

    def drawing(q, n):
        r, b = np.full(len(q), I["white"]), np.full(len(q), 0.8)
        house = (np.abs(q[:, 0] + 0.16) < 0.05) & (np.abs(q[:, 1] - 0.07) < 0.04)
        r[house], b[house] = I["red"], 0.6
        return r, b
    out = []
    if is_open:                         # three drawers, each as far as somebody in a hurry pulled it
        d = dep - 0.06
        out = [_front(axis, drawer(d, 0.11, 0.51, z, z + 0.20, by), drawn(drawers, d, by)) for z, by in ((0.50, 0.26), (0.275, 0.10), (0.05, 0.18))]
    return solid(out + [_front(axis, top, mat("wood", 0.6, 4, bias=0.9)), _front(axis, legs, mat("wood", 0.5, 5, bias=-0.3)), _front(axis, case, drawers),
                  _front(axis, lamp, mat("green", 0.3, 4, bias=0.9)), _front(axis, sheets, drawing)], (lng, dep), 0.8, axis)


def nightstand(is_open=False):
    def m(q, n):
        r, b = np.full(len(q), I["wood"]), (n3(q, 6, 7) - 0.5) * 0.9 + 0.2
        b[_lines(q, n, np.abs(q[:, 2] - 0.30) < 0.014, np.abs(np.abs(q[:, 0]) - 0.19) < 0.012)] -= 1.7
        knob = (n[:, 1] > 0.5) & (np.abs(q[:, 0]) < 0.03) & ((np.abs(q[:, 2] - 0.39) < 0.02) | (np.abs(q[:, 2] - 0.18) < 0.02))
        r[knob], b[knob] = I["sash"], 0.8
        return r, b
    clock = union(moved(cylinder(0.055, 0.05, 0.01), (-0.08, -0.04, 0.55)), moved(cylinder(0.03, 0.10), (0.10, 0.0, 0.55)))
    body, out = moved(box((0.44, 0.38, 0.50), 0.01), (0, 0, 0.25)), []
    if is_open:
        holes = [(-0.18, 0.18, 0.05, 0.28)]
        out = [tile_part(drawer(0.38, -0.19, 0.19, 0.31, 0.47, 0.20), drawn(m, 0.38, 0.20)), tile_part(leaf("x", 0.38, -0.20, 0.38, 0.04, 0.29), mat("wood", 0.6, 8, bias=0.4))]
        body, m = hollow(body, 0.38, holes), inside(m, 0.38, holes)
    return solid(out + [tile_part(body, m), tile_part(clock, mat("red", 0.4, 3, bias=0.6))], (0.46, 0.40), 0.55)


def washstand(is_open=False):
    """Basin with a mirror cabinet above it."""
    base = moved(box((0.50, 0.40, 0.78), 0.02), (0, 0, 0.39))
    bowl = cut(moved(box((0.58, 0.46, 0.12), 0.05), (0, 0.01, 0.82)), moved(ellipsoid((0.20, 0.15, 0.10)), (0, 0.03, 0.90)))
    tap = union(limb((0, -0.17, 0.86), (0, -0.17, 1.0), 0.018), limb((0, -0.17, 1.0), (0, -0.06, 0.98), 0.016))
    back = moved(box((0.54, 0.04, 1.62)), (0, -0.21, 0.81))
    case = moved(box((0.54, 0.15, 0.52), 0.01), (0, -0.14, 1.42))

    def mirror(q, n):
        r, b = np.full(len(q), I["white"]), np.full(len(q), 0.2)
        glass = (n[:, 1] > 0.5) & (np.abs(q[:, 0]) < 0.22) & (np.abs(q[:, 2] - 1.42) < 0.20)
        r[glass], b[glass] = I["glass"], 1.2 + (np.abs(q[glass, 0] + q[glass, 2] - 1.36) < 0.05) * 1.2
        crack = glass & (np.abs(q[:, 0] - 0.10 - 0.5 * (q[:, 2] - 1.42)) < 0.012)
        b[crack] = -1.6
        return r, b

    def doors(q, n):
        r, b = np.full(len(q), I["white"]), (n3(q, 5, 3) - 0.5) * 0.9 - 0.3
        b[_lines(q, n, np.abs(q[:, 0]) < 0.012)] -= 1.6
        return r, b
    out = []
    if is_open:                         # the mirror is a door
        case = cut(case, moved(box((0.48, 0.15, 0.44)), (0, -0.11, 1.42)))
        glass = moved(leaf("x", 0.0, -0.27, 0.54, 1.16, 1.68, 0.03), (0, -0.065, 0))
        jars = union(moved(box((0.48, 0.10, 0.02)), (0, -0.14, 1.42)), *[moved(cylinder(0.03, 0.10, 0.01), (x, -0.13, z)) for x, z in ((-0.14, 1.27), (0.02, 1.27), (0.12, 1.49))])
        out = [tile_part(glass, mat("white", 0.4, 7, bias=0.0)), tile_part(jars, mat("rust", 0.5, 8, bias=0.4)), tile_part(leaf("x", 0.40, -0.24, 0.24, 0.05, 0.74), mat("white", 0.4, 9, bias=-0.2))]
        under = [(-0.22, 0.0, 0.07, 0.73)]
        base, doors = hollow(base, 0.40, under), inside(doors, 0.40, under, "dark", -0.6)

        def mirror(q, n):
            return np.full(len(q), I["white"]), np.where((n[:, 1] > 0.5) & (np.abs(q[:, 0]) < 0.235) & (np.abs(q[:, 2] - 1.42) < 0.215), -1.5, 0.2)
    return solid(out + [tile_part(base, doors), tile_part(bowl, mat("white", 0.4, 4, bias=0.7)), tile_part(tap, mat("metal", 0.2, 5, bias=1.2)),
                  tile_part(back, mat("white", 0.5, 6, bias=-0.6)), tile_part(case, mirror)], (0.58, 0.46), 1.68)


def toilet(axis, is_open=False):
    foot = moved(box((0.24, 0.34, 0.34), 0.08), (0, 0.04, 0.17))
    bowl = moved(ellipsoid((0.21, 0.27, 0.13)), (0, 0.10, 0.36))
    seat = cut(moved(cylinder(0.22, 0.035, 0.01), (0, 0.11, 0.45)), moved(cylinder(0.13, 0.2), (0, 0.12, 0.45)))
    tank = moved(box((0.42, 0.18, 0.36), 0.03), (0, -0.20, 0.66))
    lid = moved(box((0.45, 0.21, 0.04), 0.01), (0.05, -0.19, 0.86))
    if is_open:                         # the lid of the cistern has been put on the seat
        tank = cut(tank, moved(box((0.36, 0.12, 0.30)), (0, -0.20, 0.76)))
        lid = moved(box((0.45, 0.21, 0.04), 0.01), (0.02, 0.10, 0.49))
    return solid([_front(axis, union(foot, bowl, k=0.05), mat("white", 0.6, 3, bias=0.4)), _front(axis, seat, mat("wood", 0.4, 4, bias=0.6)),
                  _front(axis, tank, mat("white", 0.5, 5, bias=0.3)), _front(axis, lid, mat("white", 0.4, 6, bias=0.9))], (0.46, 0.66), 0.88) | ({} if axis == "x" else {"size": (0.66, 0.46)})


def washer(is_open=False):
    """Top of the line in 1985."""
    def m(q, n):
        r, b = np.full(len(q), I["white"]), (n3(q, 4, 9) - 0.5) * 1.0 - 0.1
        x, z = q[:, 0], q[:, 2]
        front = n[:, 1] > 0.5
        d = np.hypot(x, z - 0.42)
        ring = front & (d < 0.20)
        r[ring], b[ring] = I["metal"], 0.6
        port = front & (d < 0.15)
        r[port], b[port] = I["glass"], -0.4 + (np.abs(x[port] + z[port] - 0.36) < 0.03) * 1.4
        panel = front & (z > 0.70)
        r[panel], b[panel] = I["ornament"], 0.2
        knob = panel & (np.hypot(np.abs(x) - 0.14, z - 0.77) < 0.035)
        r[knob], b[knob] = I["dark"], 0.6
        return r, b
    heap = union(moved(ellipsoid((0.18, 0.15, 0.09)), (-0.06, 0, 0.88)), moved(ellipsoid((0.13, 0.12, 0.07)), (0.12, 0.05, 0.87)))
    body, out = moved(box((0.58, 0.54, 0.84), 0.02), (0, 0, 0.42)), []
    if is_open:
        def port(q, y, r, t):           # a disc in the front
            return cylinder(r, t)(np.stack([q[:, 0], q[:, 2] - 0.42, q[:, 1] - y], -1))
        body = cut(body, lambda q: port(q, 0.17, 0.155, 0.5))
        case = m

        def m(q, n):
            r, b = case(q, n)
            drum = (np.hypot(q[:, 0], q[:, 2] - 0.42) < 0.17) & (q[:, 1] < 0.255)
            r[drum], b[drum] = I["metal"], -2.0
            return r, b
        a = np.radians(104)

        def ring(q):                    # hangs on the left
            x, y = q[:, 0] + 0.20, q[:, 1] - 0.29
            return cylinder(0.19, 0.05, 0.01)(np.stack([x * np.cos(a) + y * np.sin(a) - 0.19, q[:, 2] - 0.42, -x * np.sin(a) + y * np.cos(a)], -1))
        out = [tile_part(ring, mat("metal", 0.4, 4, bias=0.4))]
    return solid(out + [tile_part(body, m), tile_part(heap, mat("deel", 0.9, 5, bias=0.8))], (0.60, 0.56), 0.85)


def stair_block():
    """Flight of concrete stairs. Somebody has thrown furniture onto it: nobody gets up there."""
    steps = [moved(box((1.18, 0.30, 0.19 * (i + 1))), (0, 1.15 - 0.29 * i, 0.095 * (i + 1))) for i in range(8)]
    rail = union(limb((0.58, 1.25, 0.95), (0.58, -0.95, 2.35), 0.03), *[limb((0.58, 1.15 - 0.58 * i, 0.38 * i + 0.2), (0.58, 1.15 - 0.58 * i, 0.38 * i + 1.0), 0.02) for i in range(4)])
    door = lambda q: box((0.95, 0.06, 1.7))(np.stack([q[:, 0] + 0.08, (q[:, 1] - 0.55) * 0.78 + (q[:, 2] - 0.95) * 0.62, -(q[:, 1] - 0.55) * 0.62 + (q[:, 2] - 0.95) * 0.78], -1))
    case = moved(box((0.62, 0.42, 0.72), 0.01), (0.14, 0.92, 0.62))
    planks = union(limb((-0.56, 1.28, 0.25), (0.52, 1.10, 1.18), 0.055), limb((-0.50, 1.24, 1.05), (0.55, 1.30, 0.55), 0.055))
    return solid([tile_part(union(*steps), mat("concrete", 0.8, 3, bias=0.1)), tile_part(rail, mat("green", 0.5, 4, bias=0.2), outline=False), tile_part(door, mat("wood", 0.8, 5, bias=0.3)),
                  tile_part(case, mat("orange", 0.8, 6, bias=-0.3)), tile_part(planks, mat("pack", 0.7, 7, bias=0.7))], (1.24, 2.62), 2.3, sight=True) | {"slice": "y"}


def workbench():
    lng, dep = 1.60, 0.60
    top = moved(box((lng, dep, 0.08), 0.01), (0, 0, 0.84))
    legs = union(*[moved(box((0.09, 0.09, 0.82)), (x, y, 0.41)) for x in (-0.72, 0.72) for y in (-0.22, 0.22)], moved(box((1.44, 0.46, 0.04)), (0, 0, 0.22)))
    vice = union(moved(box((0.20, 0.16, 0.14), 0.02), (-0.52, 0.12, 0.95)), moved(box((0.14, 0.08, 0.10), 0.01), (-0.52, 0.28, 0.96)), limb((-0.62, 0.36, 0.95), (-0.42, 0.36, 0.95), 0.015))
    board = moved(box((lng, 0.04, 0.72)), (0, -0.28, 1.28))

    def tools(q, n):
        r, b = np.full(len(q), I["wood"]), (n3(q, 5, 3) - 0.5) * 0.8 - 0.5
        x, z = q[:, 0], q[:, 2]
        f = n[:, 1] > 0.5
        for cx, h, wide, ramp in ((-0.55, 0.40, 0.13, "metal"), (-0.22, 0.34, 0.10, "red"), (0.12, 0.44, 0.06, "metal"), (0.44, 0.30, 0.15, "sash")):
            shaft = f & (np.abs(x - cx) < 0.022) & (np.abs(z - 1.30) < h / 2)
            head = f & (np.abs(x - cx) < wide / 2 + 0.03) & (np.abs(z - 1.30 - h / 2) < 0.035)
            r[shaft], b[shaft] = I["pack"], 0.7
            r[head], b[head] = I[ramp], 1.2
        return r, b
    box_ = moved(box((0.42, 0.26, 0.22), 0.01), (0.30, 0, 0.36))
    jars = union(moved(cylinder(0.06, 0.14, 0.01), (0.46, -0.06, 0.95)), moved(cylinder(0.05, 0.11, 0.01), (0.62, 0.02, 0.93)))
    return solid([tile_part(top, mat("wood", 0.9, 4, bias=0.7)), tile_part(legs, mat("wood", 0.6, 5, bias=-0.3)), tile_part(vice, rusty("metal", 6, 0.66)), tile_part(board, tools),
                  tile_part(box_, mat("red", 0.7, 7, bias=0.3)), tile_part(jars, mat("ornament", 0.5, 8, bias=0.6))], (lng, dep), 1.62, "x")


def mattress():
    """Somebody slept here: a mattress, a sleeping bag and an empty tin."""
    pad = moved(box((1.90, 0.86, 0.14), 0.05), (0, 0, 0.08))
    roll = union(moved(box((1.35, 0.70, 0.13), 0.06), (0.22, 0.02, 0.20)), moved(ellipsoid((0.24, 0.33, 0.10)), (0.86, 0.02, 0.20)), k=0.06)
    pillow = moved(ellipsoid((0.20, 0.30, 0.09)), (-0.72, 0, 0.20))

    def stripes(q, n):
        r = np.where(((q[:, 1] * 6) % 1) < 0.3, I["blue"], I["plaster"])
        return r, (n3(q, 4, 3) - 0.5) * 1.2 - 0.2
    return solid([tile_part(pad, stripes), tile_part(roll, mat("green", 0.8, 4, bias=0.6)), tile_part(pillow, mat("felt", 0.6, 5, bias=0.3))], (1.90, 0.86), 0.3, "x")


def armchair(axis):
    """Soft enough to rest in until morning."""
    seat = moved(box((0.62, 0.62, 0.28), 0.06), (0, 0.03, 0.30))
    back = moved(box((0.74, 0.18, 0.62), 0.06), (0, -0.26, 0.62))
    arms = union(*[moved(box((0.14, 0.64, 0.42), 0.05), (x, 0.0, 0.40)) for x in (-0.36, 0.36)])
    blanket = moved(box((0.40, 0.24, 0.36), 0.03), (0.12, -0.22, 0.80))

    def check(q, n):
        c = (np.floor(q[:, 0] * 11) + np.floor(q[:, 2] * 11)) % 2
        return np.where(c > 0, I["sash"], I["blue"]), (n3(q, 5, 3) - 0.5) * 0.7 + 0.5
    return solid([_front(axis, union(seat, back, arms, k=0.03), mat("green", 0.9, 3, bias=0.3)), _front(axis, blanket, check)], (0.86, 0.74), 0.9) | ({} if axis == "x" else {"size": (0.74, 0.86)})


def ger_shelf(axis):
    """Kitchen shelf of a ger: bowls above, a ladle, pots and a churn below."""
    lng, dep, h = 0.86, 0.36, 1.08
    frame = union(*[moved(box((lng, dep, 0.035)), (0, 0, z)) for z in (0.10, 0.52, 0.92)], *[moved(box((0.045, dep, h)), (x, 0, h / 2)) for x in (-lng / 2 + 0.02, lng / 2 - 0.02)], moved(box((lng, 0.03, h)), (0, -dep / 2 + 0.015, h / 2)))
    bowls = union(*[moved(cylinder(0.075, 0.09, 0.02), (x, 0.03, 0.59)) for x in (-0.28, -0.10, 0.08)], *[moved(cylinder(0.075, 0.08, 0.02), (x, 0.03, 0.98)) for x in (-0.22, 0.0)])
    pots = union(moved(cylinder(0.14, 0.24, 0.03), (-0.20, 0.02, 0.24)), moved(cylinder(0.05, 0.03), (-0.20, 0.02, 0.38)))
    churn = union(moved(cylinder(0.10, 0.30, 0.02), (0.20, 0.02, 0.27)), limb((0.20, 0.02, 0.40), (0.20, 0.02, 0.50), 0.02))
    kettle = union(moved(ellipsoid((0.11, 0.10, 0.09)), (0.26, 0.03, 1.02)), limb((0.34, 0.05, 1.02), (0.42, 0.07, 1.10), 0.02))

    def painted(q, n):
        r, b = np.full(len(q), I["orange"]), (n3(q, 6, 3) - 0.5) * 0.8
        edge = (n[:, 1] > 0.5) & (((q[:, 0] * 9) % 1) < 0.4) & (np.abs(q[:, 2] - 0.92) < 0.03)
        r[edge], b[edge] = I["ornament"], 0.6
        return r, b
    return solid([_front(axis, frame, painted), _front(axis, bowls, mat("ornament", 0.4, 4, bias=1.0)), _front(axis, pots, mat("dark", 0.5, 5, bias=1.0)),
                  _front(axis, churn, mat("wood", 0.6, 6, bias=0.6)), _front(axis, kettle, mat("metal", 0.3, 7, bias=1.0))], (lng, dep), 1.1, axis)


def note():
    """A sheet of paper with a stone on it, so that the draught does not take it."""
    def written(q, n):
        r, b = np.full(len(q), I["white"]), np.full(len(q), 1.2)
        line = (((q[:, 1] + 0.2) * 17) % 1 < 0.42) & (np.abs(q[:, 0]) < 0.11 + 0.03 * noise.cells(q[:, 1] * 0 + 0.5, q[:, 1] + 3, 17, 64, 4))
        r[line], b[line] = I["blue"], 0.0
        return r, b
    return dict(parts=[tile_part(moved(box((0.30, 0.38, 0.015)), (0, 0, 0.012)), written), tile_part(moved(ellipsoid((0.05, 0.04, 0.035)), (0.10, -0.13, 0.035)), mat("concrete", 0.5, 3, bias=0.4))],
                size=(0.3, 0.38), height=0.02, sight=False, solids=[])


def debris_wood():
    """What is left of furniture once somebody needed the wood."""
    rng = np.random.default_rng(14)

    def board(x, y, z, turn, lng, wide):
        c, d = np.cos(turn), np.sin(turn)
        flat = box((lng, wide, 0.035))
        return lambda q: flat(np.stack([(q[:, 0] - x) * c + (q[:, 1] - y) * d, (q[:, 1] - y) * c - (q[:, 0] - x) * d, q[:, 2] - z], -1))
    boards = [board(rng.uniform(-0.40, 0.40), rng.uniform(-0.26, 0.26), 0.02 + 0.012 * i, rng.uniform(0, np.pi), rng.uniform(0.24, 0.62), rng.uniform(0.07, 0.15)) for i in range(9)]
    return solid([tile_part(union(*boards[::2]), mat("wood", 0.9, 3, bias=0.6)), tile_part(union(*boards[1::2]), mat("wood", 0.9, 5, bias=-0.8))], (1.0, 0.7), 0.1)


def debris_metal():
    """What is left of a fridge or a shelf of steel: bent plates, rods and a coil."""
    rng = np.random.default_rng(23)

    def piece(x, y, z, turn, shape):
        c, d = np.cos(turn), np.sin(turn)
        flat = box(shape)
        return lambda q: flat(np.stack([(q[:, 0] - x) * c + (q[:, 1] - y) * d, (q[:, 1] - y) * c - (q[:, 0] - x) * d, q[:, 2] - z], -1))
    plates = [piece(rng.uniform(-0.28, 0.28), rng.uniform(-0.18, 0.18), 0.02 + 0.02 * i, rng.uniform(0, np.pi), (rng.uniform(0.26, 0.42), rng.uniform(0.18, 0.28), 0.02)) for i in range(4)]
    rods = [piece(rng.uniform(-0.30, 0.30), rng.uniform(-0.22, 0.22), 0.07 + 0.01 * i, rng.uniform(0, np.pi), (rng.uniform(0.35, 0.6), 0.035, 0.035)) for i in range(4)]
    return solid([tile_part(union(*plates[::2]), mat("white", 0.7, 3, bias=-1.0)), tile_part(union(*plates[1::2]), mat("metal", 0.8, 5)), tile_part(union(*rods), mat("rust", 0.8, 7, bias=0.4))], (1.0, 0.7), 0.12)


CATALOGUE = {
    **with_open("desk_x", lambda o: desk("x", o)), **with_open("desk_y", lambda o: desk("y", o)), **with_open("nightstand", nightstand), **with_open("washstand", washstand),
    **with_open("toilet_x", lambda o: toilet("x", o)), **with_open("toilet_y", lambda o: toilet("y", o)), **with_open("washer", washer),
    "stair_block": stair_block, "workbench": workbench, "mattress": mattress, "armchair_x": lambda: armchair("x"), "armchair_y": lambda: armchair("y"),
    "ger_shelf_x": lambda: ger_shelf("x"), "ger_shelf_y": lambda: ger_shelf("y"), "note": note, "debris_wood": debris_wood, "debris_metal": debris_metal,
}
