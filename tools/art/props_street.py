"""Things in streets and yards. Every one can be searched, gives shelter or is in the way."""
from __future__ import annotations

import numpy as np

import noise
from prop_kit import I, hollow, inside, leaf, lettering, mat, n3, rusty, solid, with_open
from render import box, cone, cut, cylinder, ellipsoid, limb, moved, tile_part, union


STOP = (3.40, 1.30, 2.25)       # bus stop: length, depth, height


def bus_stop():
    """Shelter of concrete with a seat. One can walk in: the roof is a prop of its own."""
    lng, dep, h = STOP
    back = moved(box((lng, 0.12, h)), (0, -dep / 2 + 0.06, h / 2))
    sides = union(*[moved(box((0.12, dep, h)), (x, 0, h / 2)) for x in (-lng / 2 + 0.06, lng / 2 - 0.06)])
    seat = union(moved(box((2.2, 0.36, 0.07)), (-0.2, -0.30, 0.46)), *[moved(box((0.10, 0.30, 0.44)), (x, -0.30, 0.22)) for x in (-1.1, 0.7)])

    def tiles(q, n):
        r, b = np.full(len(q), I["ornament"]), (n3(q, 4, 3) - 0.5) * 1.1
        x, z = q[:, 0], q[:, 2]
        low = z < 0.86
        r[low], b[low] = I["plaster"], (n3(q, 4, 5) - 0.5)[low] * 1.2 - 0.2
        b[(((x * 3.4) % 1) < 0.07) | (((z * 3.4) % 1) < 0.07)] -= 0.7
        sun = (n[:, 1] > 0.5) & (np.abs(np.hypot(x + 1.05, z - 1.36) - 0.20) < 0.05)       # mosaic of a sun, as such stops have
        r[sun], b[sun] = I["sash"], 0.7
        paper = (n[:, 1] > 0.5) & (np.abs(x - 1.05) < 0.17) & (np.abs(z - 1.35) < 0.22)
        r[paper], b[paper] = I["white"], 0.8 - 1.4 * (((z[paper] * 14) % 1) < 0.35)
        return r, b
    return solid([tile_part(back, tiles), tile_part(sides, mat("plaster", 1.0, 4)), tile_part(seat, mat("wood", 0.8, 6, snow_top=0.25, bias=0.4))], (lng, dep), 2.3, "x", sight=True) | {
        "solids": [[0, -dep / 2 + 0.06, lng, 0.12], [-lng / 2 + 0.06, 0, 0.12, dep], [lng / 2 - 0.06, 0, 0.12, dep], [-0.2, -0.32, 2.2, 0.36]]}


def bus_stop_roof():
    """Stands on the front edge of the shelter, so that it is drawn over whoever waits there."""
    lng, dep, h = STOP
    roof = moved(box((lng + 0.30, dep + 0.45, 0.14), 0.02), (0, -dep / 2 - 0.12, h + 0.07))
    board = moved(box((1.9, 0.08, 0.40), 0.01), (0, 0.12, h + 0.10))
    letters = lettering("БУУДАЛ", 8, 0.0, h + 0.10)

    def named(q, n):
        r, b = np.full(len(q), I["ornament"]), (n3(q, 4, 5) - 0.5) * 0.8 - 0.2
        t = letters(q, n)
        r[t], b[t] = I["white"], 1.2
        r[n[:, 2] > 0.5] = I["snow"]
        return r, b
    return solid([tile_part(roof, mat("concrete", 0.8, 5, snow_top=0.92)), tile_part(board, named)], (lng, 0.2), 2.4, "x") | {"solids": []}


def kiosk():
    """ТҮЦ: a steel box that sold sweets, drinks and phone units on every corner."""
    lng, dep, h = 2.00, 1.50, 2.10
    body = moved(box((lng, dep, h), 0.02), (0, 0, h / 2 + 0.08))
    roof = moved(box((lng + 0.14, dep + 0.10, 0.10), 0.02), (0, -0.02, h + 0.12))
    letters = lettering("ТҮЦ", 16, 0.0, 1.88)

    def m(q, n):
        r, b = rusty("blue", 7, 0.66)(q, n)
        x, z = q[:, 0], q[:, 2]
        front = n[:, 1] > 0.5
        band = front & (z > 1.62)
        r[band], b[band] = I["red"], (n3(q, 4, 5) - 0.5)[band]
        glass = front & (np.abs(x) < 0.82) & (z > 0.92) & (z < 1.58)
        r[glass], b[glass] = I["glass"], -0.6
        goods = glass & (((z - 0.92) % 0.22) < 0.13) & (noise.cells(np.floor(x * 9) / 9 + 9, np.floor((z - 0.92) / 0.22) + 3, 9, 64, 5) > 0.55)
        r[goods], b[goods] = np.where(noise.cells(np.floor(x * 9) / 9 + 2, np.floor((z - 0.92) / 0.22) + 1, 9, 64, 6) > 0.5, I["sash"], I["orange"])[goods], 0.1
        bars = glass & (((x + 0.82) % 0.205) < 0.035)
        r[bars], b[bars] = I["metal"], 0.8
        hatch = front & (np.abs(x - 0.30) < 0.20) & (np.abs(z - 1.02) < 0.10)
        r[hatch], b[hatch] = I["dark"], -1.0
        t = letters(q, n)
        r[t], b[t] = I["white"], 1.2
        return r, b
    ledge = moved(box((1.70, 0.20, 0.05)), (0, dep / 2 + 0.06, 0.90))
    feet = union(*[moved(box((0.20, 0.20, 0.10)), (x, y, 0.05)) for x in (-0.8, 0.8) for y in (-0.55, 0.55)])
    return solid([tile_part(body, m), tile_part(roof, mat("metal", 0.7, 4, snow_top=0.88)), tile_part(ledge, mat("metal", 0.4, 5, snow_top=0.4, bias=0.6)), tile_part(feet, "dark")], (lng, dep), 2.25, "x", sight=True)


def trash_bin():
    """Cast concrete urn, as in front of every public building."""
    urn = cut(moved(cone(0.20, 0.27, 0.62), (0, 0, 0.33)), moved(cylinder(0.20, 0.3), (0, 0, 0.62)))
    litter = union(moved(ellipsoid((0.17, 0.15, 0.12)), (0.02, 0, 0.62)), moved(box((0.10, 0.08, 0.14)), (-0.06, 0.05, 0.70)))
    fallen = union(moved(box((0.16, 0.12, 0.05), 0.01), (0.34, 0.18, 0.03)), moved(cylinder(0.035, 0.11), (0.30, -0.12, 0.05)))
    return dict(parts=[tile_part(urn, mat("concrete", 0.9, 3, snow_top=0.4, bias=0.3)), tile_part(litter, mat("deel", 0.9, 4, snow_top=0.3, bias=0.6)), tile_part(fallen, mat("white", 0.8, 5))], circle=0.28, height=0.7, sight=False)


def trash_heap():
    rng = np.random.default_rng(12)
    bags = [moved(ellipsoid((rng.uniform(0.22, 0.32), rng.uniform(0.20, 0.28), rng.uniform(0.18, 0.26))), (x, y, z)) for x, y, z in ((-0.42, 0.05, 0.18), (0.02, -0.14, 0.22), (0.40, 0.08, 0.18), (-0.14, 0.22, 0.15), (0.05, 0.0, 0.46))]
    boxes = union(moved(box((0.42, 0.32, 0.26)), (0.52, -0.24, 0.13)), moved(box((0.26, 0.30, 0.18)), (-0.62, -0.18, 0.09)))
    chair = union(moved(box((0.36, 0.34, 0.04)), (-0.28, -0.26, 0.52)), limb((-0.44, -0.40, 0.50), (-0.52, -0.46, 0.98), 0.025), limb((-0.14, -0.40, 0.50), (-0.20, -0.46, 0.98), 0.025), limb((-0.50, -0.45, 0.88), (-0.20, -0.45, 0.88), 0.03))
    return solid([tile_part(union(*bags), mat("dark", 0.9, 3, snow_top=0.35, bias=0.9)), tile_part(boxes, mat("pack", 0.8, 4, snow_top=0.4, bias=0.3)), tile_part(chair, mat("wood", 0.6, 5, bias=0.4))], (1.45, 0.85), 0.7)


def shed(is_open=False):
    """Амбаар: every yard has one, for wood, coal, tools and meat."""
    lng, dep, h = 2.10, 1.60, 2.00

    def planks(q, n):
        r = np.full(len(q), I["greywood"])
        k = np.where(np.abs(n[:, 1]) > 0.5, q[:, 0], q[:, 1]) + 9.0
        i = np.floor(k * 6)
        tone = noise.cells(i / 6 + 0.01, i * 0 + 0.5, 6, 64, 3)
        r[tone > 0.62] = I["wood"]
        b = (tone - 0.5) * 1.2 - 1.5 * (((k * 6) % 1) < 0.13) + (noise.value(k * 2, q[:, 2] * 0.3, 16, 64, 6) - 0.5) * 0.8
        d = (n[:, 1] > 0.5) & (np.abs(q[:, 0] - 0.35) < 0.46) & (q[:, 2] < 1.72)
        edge = d & ((np.abs(np.abs(q[:, 0] - 0.35) - 0.44) < 0.03) | (np.abs(q[:, 2] - 1.70) < 0.03))
        b[edge] -= 1.7
        brace = d & (np.abs(q[:, 2] - 0.20 - 1.5 * (q[:, 0] + 0.10)) < 0.07)
        r[brace], b[brace] = I["wood"], 0.6
        lock = (n[:, 1] > 0.5) & (np.abs(q[:, 0] - 0.72) < 0.05) & (np.abs(q[:, 2] - 0.98) < 0.07)
        r[lock], b[lock] = I["sash"], 0.7
        return r, b
    walls = lambda q: np.maximum(moved(box((lng, dep, h + 0.4)), (0, 0, h / 2 + 0.2))(q), (q[:, 2] - h + q[:, 1] * 0.17) * 0.98)
    roof = lambda q: box((lng + 0.30, dep + 0.34, 0.08))(np.stack([q[:, 0], q[:, 1], q[:, 2] - h - 0.04 + q[:, 1] * 0.17], -1)) * 0.9
    lean = union(limb((-0.80, 0.98, 0.02), (-0.72, 0.84, 1.35), 0.028), moved(box((0.26, 0.05, 0.30), 0.01), (-0.81, 0.98, 0.17)))
    door, m = [], planks
    if is_open:
        holes = [(-0.09, 0.79, 0.04, 1.70)]
        door = [tile_part(leaf("x", dep, -0.10, 0.90, 0.04, 1.70, 0.05), mat("greywood", 0.9, 8, bias=0.6)),
                tile_part(union(moved(box((0.42, 0.42, 0.36), 0.01), (0.46, 0.10, 0.18)), moved(cylinder(0.14, 0.42, 0.02), (0.08, 0.18, 0.21))), mat("wood", 0.8, 9, bias=-0.8))]
        walls, m = hollow(walls, dep, holes), inside(planks, dep, holes, "greywood", -2.4)
    return solid(door + [tile_part(walls, m), tile_part(roof, mat("rust", 0.9, 5, snow_top=0.78)), tile_part(lean, mat("metal", 0.6, 6, bias=0.6))], (lng, dep), 2.1, "x", sight=True)


def doghouse():
    """Банхар no longer lives here. The bowl is empty and the chain is torn."""
    lng, dep, h = 1.05, 0.95, 0.72
    body = moved(box((lng, dep, h)), (0, 0, h / 2))

    def m(q, n):
        r, b = np.full(len(q), I["wood"]), (n3(q, 6, 4) - 0.5) * 1.3 + 0.2
        k = np.where(np.abs(n[:, 1]) > 0.5, q[:, 2], q[:, 2])
        b[((k * 6) % 1) < 0.14] -= 1.3
        hole = (n[:, 1] > 0.5) & (np.abs(q[:, 0]) < 0.21) & (q[:, 2] < 0.36 + np.sqrt(np.maximum(0.21**2 - q[:, 0]**2, 0)) * 0.8)
        r[hole], b[hole] = I["dark"], -1.6
        return r, b
    pitch = lambda q, extra: np.abs(q[:, 1]) * 0.50 + (q[:, 2] - h - 0.30 - extra) * 0.866
    gable = lambda q: np.maximum(np.maximum(np.abs(q[:, 0]) - lng / 2, pitch(q, 0.0)), h - 0.02 - q[:, 2])
    roof = lambda q: np.maximum(np.maximum(np.abs(q[:, 0]) - lng / 2 - 0.10, np.abs(q[:, 1]) - dep / 2 - 0.12), np.maximum(pitch(q, 0.07), -pitch(q, 0.0)))
    bowl = cut(moved(cylinder(0.13, 0.08, 0.02), (0.62, 0.52, 0.04)), moved(cylinder(0.10, 0.08), (0.62, 0.52, 0.08)))
    chain = union(limb((0.10, 0.50, 0.03), (0.30, 0.72, 0.03), 0.016), limb((0.30, 0.72, 0.03), (0.22, 0.92, 0.03), 0.016))
    return solid([tile_part(body, m), tile_part(gable, m), tile_part(roof, mat("rust", 0.8, 5, snow_top=0.75)), tile_part(union(bowl, chain), mat("metal", 0.4, 6, bias=0.9))], (lng, dep), 1.1)


def water_cart():
    """Ger districts have no taps: water is fetched from the kiosk in a barrel on two wheels."""
    drum = moved(lambda q: cylinder(0.34, 0.96, 0.04)(q[:, [2, 1, 0]]), (0, 0, 0.68))
    frame = union(*[limb((-0.55, y, 0.34), (1.15, y * 0.8, 0.40), 0.035) for y in (-0.28, 0.28)], limb((1.15, -0.24, 0.40), (1.15, 0.24, 0.40), 0.035))
    wheels = union(*[moved(lambda q: cut(cylinder(0.30, 0.07, 0.01), cylinder(0.22, 0.2))(q[:, [0, 2, 1]]), (-0.10, y, 0.30)) for y in (-0.42, 0.42)], *[moved(lambda q: cylinder(0.05, 0.10)(q[:, [0, 2, 1]]), (-0.10, y, 0.30)) for y in (-0.42, 0.42)])
    ice = union(limb((0.50, 0.10, 0.44), (0.52, 0.10, 0.12), 0.05, 0.02), moved(ellipsoid((0.26, 0.20, 0.05)), (0.55, 0.12, 0.03)))

    def m(q, n):
        r, b = mat("blue", 0.7, 3, snow_top=0.45, bias=0.8)(q, n)
        hoop = np.abs(np.abs(q[:, 0]) - 0.24) < 0.025
        b[hoop] -= 0.8
        return r, b
    return solid([tile_part(drum, m), tile_part(frame, rusty("metal", 4, 0.6)), tile_part(wheels, mat("dark", 0.5, 5, bias=0.7)), tile_part(ice, mat("snow", 0.4, 6, bias=0.9))], (1.75, 0.95), 1.05, "x")


def coal_bin():
    lng, dep, h = 1.30, 0.90, 0.72
    case = cut(moved(box((lng, dep, h)), (0, 0, h / 2)), moved(box((lng - 0.14, dep - 0.14, 0.6)), (0, 0, h - 0.10)))
    rng = np.random.default_rng(5)
    lumps = union(*[moved(ellipsoid(rng.uniform(0.07, 0.14, 3)), (rng.uniform(-0.5, 0.5), rng.uniform(-0.30, 0.30), 0.55 + rng.uniform(-0.03, 0.09))) for _ in range(26)])
    spilt = union(*[moved(ellipsoid(rng.uniform(0.04, 0.08, 3)), (rng.uniform(-0.5, 0.6), rng.uniform(0.50, 0.66), 0.04)) for _ in range(6)])
    spade = union(limb((0.44, -0.18, 0.60), (0.60, -0.34, 1.32), 0.024), limb((0.54, -0.34, 1.32), (0.68, -0.34, 1.32), 0.022))

    def m(q, n):
        r, b = np.full(len(q), I["wood"]), (n3(q, 5, 4) - 0.5) * 1.3
        b[((q[:, 2] * 5) % 1) < 0.14] -= 1.4
        return r, b
    return solid([tile_part(case, m), tile_part(union(lumps, spilt), mat("dark", 1.4, 5, snow_top=0.16, bias=0.6)), tile_part(spade, mat("pack", 0.5, 6, bias=0.5))], (lng, dep), 0.8)


CATALOGUE = {"bus_stop": bus_stop, "bus_stop_roof": bus_stop_roof, "kiosk": kiosk, "trash_bin": trash_bin, "trash_heap": trash_heap, **with_open("shed", shed), "doghouse": doghouse, "water_cart": water_cart, "coal_bin": coal_bin}
