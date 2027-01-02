#!/usr/bin/env python3
"""Regenerate every prototype sound: python3 tools/audio/build.py [name ...]

Needs only numpy. Output goes to assets/prototype/audio/, which holds nothing but
generated files: no recordings, nothing borrowed. Each entry of SOUNDS writes
<name>_1.wav, <name>_2.wav ... which data/sounds/*.tres refer to.
"""
import sys
import zlib
from multiprocessing import Pool
from pathlib import Path

import numpy as np

from synth import (LOOP_RATE, RATE, band, curve, echo, finish, grains, hit, mix, noise, ring, save, soften, span, sweep,
                   swell, times, trim, voice)

OUT = Path(__file__).resolve().parents[2] / "assets/prototype/audio"


# --- feet ------------------------------------------------------------------------------------
def step_snow(rng):
    """Dry, cold snow: crystals break under the heel, then under the toes, with a faint squeak."""
    length = 0.26
    density = 2600 * swell(length, 0.18, 2.5) + 1700 * np.roll(swell(length, 0.3, 3), span(0.07))
    crunch = grains(rng, length, density, 700, 7000)
    squeak = sweep(curve([(0, rng.uniform(900, 1200)), (1, rng.uniform(1300, 1700))], 0.07)) * swell(0.07) * noise(rng, 0.07, 0, 300)
    return mix(length, (0, 1.0, crunch), (0.05, 0.5, squeak), (0, 0.10, ring(rng, 0.12, [(82, 0.10, 1)])))


def step_hard(rng):
    click = noise(rng, 0.05, 1400, 6500) * hit(0.05, 0.001, 0.03)
    scuff = noise(rng, 0.14, 900, 4200) * swell(0.14, 0.3, 2)
    return mix(0.2, (0, 0.6, ring(rng, 0.1, [(rng.uniform(105, 130), 0.07, 1), (rng.uniform(190, 230), 0.05, 0.6)])), (0, 1.0, click), (0.035, 0.35, scuff))


def step_wood(rng):
    base = rng.uniform(0.9, 1.1)
    body = ring(rng, 0.22, [(88 * base, 0.16, 1), (147 * base, 0.12, 0.7), (263 * base, 0.08, 0.5), (510 * base, 0.05, 0.3)])
    return mix(0.24, (0, 0.8, body), (0, 0.5, noise(rng, 0.04, 500, 3500) * hit(0.04, 0.001, 0.03)), (0.06, 0.12, noise(rng, 0.12, 900, 3500) * swell(0.12)))


def step_soft(rng):
    return mix(0.2, (0, 1.0, noise(rng, 0.14, 60, 420) * hit(0.14, 0.006, 0.12)), (0.02, 0.2, noise(rng, 0.15, 900, 3800) * swell(0.15, 0.3)))


# --- doors --------------------------------------------------------------------------------------
def _latch(rng, bright=1.0):
    return mix(0.09, (0, 1.0, ring(rng, 0.06, [(1900 * bright, 0.03, 1), (3150 * bright, 0.02, 0.6)])), (0, 0.8, noise(rng, 0.02, 1500, 8000) * hit(0.02, 0.0005, 0.015)),
               (0.045, 0.6, ring(rng, 0.04, [(1450 * bright, 0.025, 1)])))


def _creak(rng, seconds, slow, fast, low, high):
    """A hinge sticks and slips; each slip rings the leaf."""
    rate = curve([(0, slow), (0.35, fast), (0.7, slow * 1.4), (1, slow * 0.8)], seconds) * (1 + 0.15 * band(rng.standard_normal(span(seconds)), 0, 9) / 0.02 * 0.02)
    slips = np.diff(np.floor(np.cumsum(rate) / RATE), prepend=0) * rng.uniform(0.5, 1.0, span(seconds))
    body = ring(rng, 0.05, [(low, 0.03, 1), (low * 1.9, 0.025, 0.7), (high, 0.018, 0.5)])
    size = len(slips) + len(body)
    x = np.fft.irfft(np.fft.rfft(slips, size) * np.fft.rfft(body, size), size)[:len(slips)]
    return x / (np.max(np.abs(x)) + 1e-9) * swell(seconds, 0.4, 1.0)


def _wood_thud(rng, size=1.0):
    return mix(0.35, (0, 1.0, ring(rng, 0.3, [(78 / size, 0.22, 1), (131 / size, 0.18, 0.8), (222 / size, 0.12, 0.6), (418 / size, 0.07, 0.4)])),
               (0, 0.7, noise(rng, 0.06, 300, 2600) * hit(0.06, 0.001, 0.05)))


def _steel_boom(rng, seconds=0.9, size=1.0):
    modes = [(f / size * rng.uniform(0.98, 1.02), d, a) for f, d, a in
             [(96, 0.7, 1), (171, 0.6, 0.8), (263, 0.5, 0.7), (417, 0.45, 0.5), (688, 0.35, 0.4), (1130, 0.25, 0.3), (1870, 0.16, 0.2)]]
    return mix(seconds, (0, 0.8, ring(rng, seconds, modes)), (0, 0.8, noise(rng, 0.05, 400, 5000) * hit(0.05, 0.0005, 0.04)))


def door_wood_open(rng):
    return mix(0.75, (0, 0.6, _latch(rng)), (0.09, 0.8, _creak(rng, 0.55, 38, 95, rng.uniform(520, 640), 1700)))


def door_wood_close(rng):
    return mix(0.7, (0, 0.45, _creak(rng, 0.25, 45, 90, 560, 1600)), (0.22, 1.0, _wood_thud(rng)), (0.25, 0.5, _latch(rng)))


def door_steel_open(rng):
    squeal = sweep(curve([(0, 640), (0.5, 910), (1, 720)], 0.5)) * noise(rng, 0.5, 0, 60) * swell(0.5)
    return mix(1.1, (0, 1.0, _latch(rng, 0.7)), (0.05, 0.5, _steel_boom(rng, 0.6)), (0.14, 0.7, _creak(rng, 0.6, 30, 70, 780, 2300)), (0.2, 0.5, squeal))


def door_steel_close(rng):
    return mix(1.2, (0, 0.35, _creak(rng, 0.25, 40, 80, 760, 2200)), (0.22, 1.0, _steel_boom(rng)), (0.26, 0.6, _latch(rng, 0.7)))


def door_hit_wood(rng):
    return mix(0.5, (0, 1.0, _wood_thud(rng, rng.uniform(0.95, 1.2))), (0.01, 0.4, _wood_thud(rng, 0.7)), (0.05, 0.25, grains(rng, 0.2, 160 * swell(0.2, 0.2), 800, 5000)))


def door_hit_steel(rng):
    return mix(1.0, (0, 1.0, _steel_boom(rng, 1.0, rng.uniform(0.95, 1.1))), (0.04, 0.3, noise(rng, 0.2, 2000, 6000) * hit(0.2, 0.002, 0.15)))


def door_break_wood(rng):
    cracks = grains(rng, 0.7, 330 * hit(0.7, 0.001, 0.7), 500, 6000, (0.002, 0.012))
    pieces = [(rng.uniform(0.12, 0.8), rng.uniform(0.2, 0.5), _wood_thud(rng, rng.uniform(0.35, 0.7))) for _ in range(7)]
    return mix(1.2, (0, 1.0, _wood_thud(rng, 1.2)), (0, 1.2, cracks), *pieces)


def door_break_steel(rng):
    pieces = [(rng.uniform(0.2, 1.0), rng.uniform(0.2, 0.45), _steel_boom(rng, 0.5, rng.uniform(0.5, 0.8))) for _ in range(5)]
    return mix(1.7, (0, 1.0, _steel_boom(rng, 1.4, 1.35)), (0.03, 0.6, grains(rng, 0.4, 260 * hit(0.4, 0.001, 0.4), 1200, 8000)), *pieces)


# --- glass -----------------------------------------------------------------------------------------
def glass_break(rng):
    """The pane bursts, then the pieces rain down and ring."""
    shards = []
    for _ in range(70):
        at = min(rng.exponential(0.16), 1.1)
        freq = rng.uniform(2300, 9500)
        shards.append((0.01 + at, rng.uniform(0.05, 0.32) * np.exp(-at), ring(rng, 0.16, [(freq, rng.uniform(0.04, 0.15), 1), (freq * 1.47, 0.05, 0.4)])))
    burst = noise(rng, 0.2, 1800, 12000) * hit(0.2, 0.0005, 0.14)
    dust = grains(rng, 0.9, 500 * hit(0.9, 0.01, 0.9), 3000, 12000, (0.0005, 0.002))
    return mix(1.35, (0, 1.2, burst), (0, 0.5, ring(rng, 0.12, [(310, 0.09, 1), (720, 0.06, 0.7)])), (0.02, 0.7, dust), *shards)


def window_hit(rng):
    """A flat hand on the pane: the frame thuds, the glass shivers, and holds."""
    size = rng.uniform(0.94, 1.08)
    shiver = grains(rng, 0.35, 210 * hit(0.35, 0.004, 0.3), 1500, 6500, (0.0008, 0.003))
    return mix(0.6, (0, 1.0, _wood_thud(rng, 0.75 * size)), (0, 0.55, ring(rng, 0.3, [(265 * size, 0.16, 1), (610 * size, 0.10, 0.6), (1480 * size, 0.07, 0.35)])), (0.01, 0.45, shiver))


# --- fighting -----------------------------------------------------------------------------------------
def swing(rng):
    out = np.zeros(span(0.24))
    for low, high, peak in [(250, 700, 0.35), (600, 1500, 0.5), (1300, 3000, 0.55)]:
        out += noise(rng, 0.24, low, high) * swell(0.24, peak, 3.0)
    return out * rng.uniform(0.9, 1.0)


def _flesh(rng):
    wet = noise(rng, 0.16, 350, 1900) * hit(0.16, 0.002, 0.13) * (0.6 + 0.4 * np.sign(band(rng.standard_normal(span(0.16)), 20, 90)))
    drop = sweep(curve([(0, 150), (0.4, 62), (1, 48)], 0.16)) * hit(0.16, 0.001, 0.15)
    return mix(0.24, (0, 1.0, drop), (0.004, 0.9, wet))


def hit_blunt(rng):
    crack = grains(rng, 0.05, 700 * hit(0.05, 0.001, 0.05), 900, 5000, (0.001, 0.005))
    return mix(0.3, (0, 1.0, _flesh(rng)), (0.003, 0.9, crack), (0, 0.5, noise(rng, 0.03, 800, 4000) * hit(0.03, 0.0005, 0.02)))


def punch(rng):
    """A glove on cloth: duller and shorter than anything made of iron."""
    cloth = noise(rng, 0.09, 500, 3200) * hit(0.09, 0.001, 0.05)
    body = sweep(curve([(0, 190), (0.35, 88), (1, 60)], 0.12)) * hit(0.12, 0.001, 0.09)
    return mix(0.2, (0, 1.0, body), (0.001, 0.7, cloth), (0.006, 0.35, _flesh(rng)))


def hit_blade(rng):
    slice_ = noise(rng, 0.10, 2200, 8500) * swell(0.10, 0.15, 1.5)
    squelch = noise(rng, 0.2, 500, 1700) * swell(0.2, 0.3, 2) * (0.5 + 0.5 * np.sin(2 * np.pi * curve([(0, 30), (1, 55)], 0.2) * times(0.2)))
    return mix(0.32, (0, 0.9, slice_), (0.02, 0.6, _flesh(rng)), (0.05, 0.6, squelch))


def shove(rng):
    return mix(0.3, (0, 0.5, noise(rng, 0.18, 300, 2200) * swell(0.18, 0.4, 2)), (0.09, 0.9, _flesh(rng) * 0.8), (0.1, 0.3, noise(rng, 0.12, 1500, 5000) * swell(0.12, 0.2)))


def weapon_break(rng):
    parts = [(rng.uniform(0.12, 0.45), rng.uniform(0.2, 0.5), ring(rng, 0.12, [(rng.uniform(700, 2600), 0.08, 1)])) for _ in range(5)]
    return mix(0.7, (0, 1.0, grains(rng, 0.12, 900 * hit(0.12, 0.001, 0.1), 600, 7000, (0.002, 0.008))), (0, 0.7, _wood_thud(rng, 0.6)), *parts)


# --- throats ------------------------------------------------------------------------------------------------
def zombie_groan(rng):
    seconds = rng.uniform(1.5, 2.3)
    base = rng.uniform(62, 88)
    pitch = curve([(0, base * 0.85), (0.3, base * 1.15), (0.65, base), (1, base * 0.7)], seconds)
    mouth = curve([(0, 380), (0.4, rng.uniform(520, 680)), (1, 360)], seconds)
    x = voice(rng, pitch, [(mouth, 90, 1.0), (mouth * 1.9 + 120, 130, 0.55), (2450, 260, 0.16)], breath=0.45, rough=0.8)
    return soften(x * swell(seconds, 0.35, 0.9), 1.6)


def zombie_growl(rng):
    seconds = rng.uniform(0.75, 1.0)
    base = rng.uniform(85, 110)
    pitch = curve([(0, base * 0.8), (0.25, base * 1.5), (0.7, base * 1.3), (1, base * 0.8)], seconds)
    mouth = curve([(0, 420), (0.3, 820), (1, 520)], seconds)
    x = voice(rng, pitch, [(mouth, 120, 1.0), (mouth * 1.7 + 200, 180, 0.7), (2700, 350, 0.3)], breath=0.7, rough=1.2)
    return soften(x * swell(seconds, 0.25, 0.7), 2.4)


def zombie_attack(rng):
    seconds = rng.uniform(0.45, 0.6)
    base = rng.uniform(105, 135)
    pitch = curve([(0, base), (0.3, base * 1.8), (1, base * 0.9)], seconds)
    mouth = curve([(0, 520), (0.35, 960), (1, 600)], seconds)
    x = voice(rng, pitch, [(mouth, 140, 1.0), (mouth * 1.6 + 250, 200, 0.8), (2900, 400, 0.4)], breath=0.9, rough=1.3)
    return soften(x * swell(seconds, 0.2, 0.6), 3.0)


def zombie_hurt(rng):
    seconds = rng.uniform(0.3, 0.42)
    base = rng.uniform(95, 125)
    x = voice(rng, curve([(0, base * 1.7), (0.4, base * 1.2), (1, base * 0.7)], seconds), [(curve([(0, 760), (1, 430)], seconds), 130, 1.0), (1500, 200, 0.6), (2600, 350, 0.25)], breath=0.7, rough=1.1)
    return soften(x * hit(seconds, 0.02, seconds * 1.4), 2.2)


def zombie_death(rng):
    seconds = rng.uniform(1.2, 1.5)
    base = rng.uniform(80, 100)
    pitch = curve([(0, base * 1.5), (0.2, base * 1.2), (1, base * 0.42)], seconds)
    x = voice(rng, pitch, [(curve([(0, 720), (1, 330)], seconds), 110, 1.0), (1300, 200, 0.5), (2400, 300, 0.2)], breath=0.8, rough=1.4)
    return mix(1.9, (0, 1.0, soften(x * swell(seconds, 0.12, 0.8), 2.0)), (seconds - 0.25, 0.7, _flesh(rng)), (seconds - 0.05, 0.4, noise(rng, 0.25, 200, 1500) * hit(0.25, 0.01, 0.2)))


def player_hurt(rng):
    seconds = rng.uniform(0.26, 0.34)
    base = rng.uniform(135, 160)
    x = voice(rng, curve([(0, base * 1.35), (0.3, base * 1.15), (1, base * 0.75)], seconds), [(curve([(0, 640), (1, 480)], seconds), 90, 1.0), (1180, 120, 0.6), (2550, 220, 0.25)], breath=0.35, rough=0.4)
    return mix(0.45, (0, 0.8, _flesh(rng)), (0.02, 1.0, x * hit(seconds, 0.015, seconds * 1.5)))


def player_death(rng):
    seconds = 1.1
    x = voice(rng, curve([(0, 175), (0.2, 150), (1, 72)], seconds), [(curve([(0, 700), (1, 400)], seconds), 90, 1.0), (1100, 130, 0.6), (2500, 240, 0.2)], breath=0.6, rough=0.6)
    fall = mix(0.4, (0, 1.0, _wood_thud(rng, 1.3)), (0.05, 0.6, noise(rng, 0.3, 300, 2500) * hit(0.3, 0.01, 0.25)))
    return mix(1.9, (0, 1.0, x * swell(seconds, 0.12, 0.8)), (1.0, 0.8, fall))


def shiver(rng):
    """Teeth and a breath that will not hold still."""
    seconds = 1.1
    shake = 0.55 + 0.45 * np.sin(2 * np.pi * 9.5 * times(seconds))
    breath = noise(rng, seconds, 700, 3600) * swell(seconds, 0.35, 1.2) * shake
    teeth = [(0.12 + i / rng.uniform(9.5, 11.5), rng.uniform(0.25, 0.5), ring(rng, 0.03, [(rng.uniform(2100, 2700), 0.018, 1), (4300, 0.01, 0.5)])) for i in range(8)]
    return mix(seconds, (0, 1.0, breath), *teeth)


def pant(rng):
    """In and out, through an open mouth."""
    a = noise(rng, 0.26, 1100, 4600) * swell(0.26, 0.6, 1.4)
    b = noise(rng, 0.34, 500, 2600) * swell(0.34, 0.3, 1.4)
    return mix(0.72, (0, 0.55, a), (0.33, 1.0, b))


# --- things ----------------------------------------------------------------------------------------------------
def _cloth(rng, seconds, low=900, high=6000):
    flutter = np.abs(band(rng.standard_normal(span(seconds)), 3, 28)) ** 0.8
    return noise(rng, seconds, low, high) * flutter / (np.max(flutter) + 1e-9) * swell(seconds, 0.35, 1.2)


def rustle(rng):
    return _cloth(rng, rng.uniform(0.28, 0.4))


def equip(rng):
    return mix(0.6, (0, 1.0, _cloth(rng, 0.5, 400, 4500)), (0.38, 0.35, _latch(rng, 1.2)))


def pickup(rng):
    return mix(0.24, (0, 0.7, _cloth(rng, 0.2)), (0.05, 0.4, ring(rng, 0.05, [(rng.uniform(600, 950), 0.04, 1)])))


def drop(rng):
    return mix(0.35, (0, 0.9, noise(rng, 0.1, 80, 700) * hit(0.1, 0.002, 0.09)), (0.02, 0.4, _cloth(rng, 0.25)))


def container_wood(rng):
    slide = noise(rng, 0.32, 250, 1700) * swell(0.32, 0.6, 1.2) * (0.7 + 0.3 * np.sin(2 * np.pi * 41 * times(0.32)))
    return mix(0.6, (0, 0.8, slide), (0.28, 0.8, _wood_thud(rng, 0.65)))


def container_metal(rng):
    seal = noise(rng, 0.08, 500, 3000) * hit(0.08, 0.004, 0.07)
    clinks = [(rng.uniform(0.14, 0.4), rng.uniform(0.08, 0.2), ring(rng, 0.12, [(rng.uniform(1900, 3600), 0.1, 1)])) for _ in range(3)]
    return mix(0.65, (0, 0.9, seal), (0.03, 0.6, _wood_thud(rng, 0.9)), (0.05, 0.25, _steel_boom(rng, 0.4, 0.6)), *clinks)


def eat(rng):
    bites = [(0.05 + i * rng.uniform(0.27, 0.32), rng.uniform(0.7, 1.0), grains(rng, 0.13, 1300 * swell(0.13, 0.3), 700, 5000, (0.001, 0.005))) for i in range(4)]
    return mix(1.4, *bites)


def drink(rng):
    gulps = []
    for i in range(3):
        rise = sweep(curve([(0, 190), (0.6, 330), (1, 520)], 0.11)) * swell(0.11, 0.4, 1.5)
        gulps += [(0.1 + i * 0.36, 0.9, rise), (0.17 + i * 0.36, 0.25, noise(rng, 0.12, 400, 2200) * swell(0.12))]
    return mix(1.25, *gulps)


def bandage(rng):
    tear = grains(rng, 0.5, 900 * swell(0.5, 0.7, 1), 1500, 8000, (0.0005, 0.003))
    return mix(1.0, (0, 0.8, tear), (0.45, 0.7, _cloth(rng, 0.5)))


def repair(rng):
    tape = noise(rng, 0.45, 1200, 7000) * curve([(0, 0.2), (0.8, 1), (1, 0.1)], 0.45) * (0.7 + 0.3 * np.sign(np.sin(2 * np.pi * 130 * times(0.45))))
    return mix(1.0, (0, 0.8, tape), (0.52, 0.5, _wood_thud(rng, 0.5)), (0.7, 0.5, _cloth(rng, 0.25)))


def switch(rng):
    return mix(0.08, (0, 1.0, ring(rng, 0.03, [(2600, 0.015, 1), (4700, 0.008, 0.6)])), (0.03, 0.6, ring(rng, 0.03, [(2100, 0.012, 1)])))


def door_knock(rng):
    """Knuckles on a wooden door, three times, not too loud."""
    knock = lambda size: mix(0.2, (0, 1.0, ring(rng, 0.16, [(190 / size, 0.05, 1), (330 / size, 0.035, 0.7), (610 / size, 0.02, 0.4)])), (0, 0.5, noise(rng, 0.02, 500, 3500) * hit(0.02, 0.0005, 0.015)))
    return mix(0.95, (0.0, 0.8, knock(1.0)), (0.2, 0.9, knock(0.97)), (0.42, 1.0, knock(1.02)))


def build(rng):
    """Three blows with a hammer, and a board that settles."""
    blow = lambda f: mix(0.3, (0, 1.0, _wood_thud(rng, 0.6)), (0, 0.45, ring(rng, 0.14, [(f, 0.05, 1), (f * 1.9, 0.03, 0.5)])))
    return mix(1.25, (0.0, 0.8, blow(1500)), (0.34, 0.9, blow(1620)), (0.68, 1.0, blow(1710)), (0.95, 0.25, _creak(rng, 0.25, 20, 34, 300, 900)))


def cook(rng):
    """The spoon goes round in the pot, the lid settles."""
    stir = noise(rng, 0.5, 500, 2600) * swell(0.5, 0.5, 1.5)
    clink = ring(rng, 0.2, [(2350, 0.06, 1), (3900, 0.03, 0.5)])
    bubble = [(float(at), rng.uniform(0.2, 0.5), ring(rng, 0.05, [(rng.uniform(260, 520), 0.02, 1)])) for at in rng.uniform(0.0, 1.2, 14)]
    return mix(1.4, (0.0, 0.5, stir), (0.5, 0.45, stir), (0.14, 0.4, clink), (0.62, 0.35, clink), (1.05, 0.3, _steel_boom(rng, 0.2, 0.35)), *bubble)


def trap_nails(rng):
    return mix(0.6, (0.0, 1.0, _wood_thud(rng, 0.7)), (0.02, 0.5, noise(rng, 0.09, 700, 3800) * hit(0.09, 0.001, 0.06)), (0.18, 0.4, noise(rng, 0.25, 300, 1500) * hit(0.25, 0.01, 0.16)))


def trap_tins(rng):
    """Empty bottles on a string knock against each other."""
    clinks = []
    for at in np.cumsum(rng.uniform(0.03, 0.15, 12)):
        f = rng.uniform(1500, 2900)
        clinks.append((float(at), rng.uniform(0.3, 1.0), ring(rng, 0.25, [(f, 0.09, 1), (f * 2.31, 0.05, 0.4), (f * 3.9, 0.02, 0.2)])))
    return mix(1.7, *clinks)


def bones(rng):
    """Four ankle bones out of one hand: they click against each other, land on boards and roll out."""
    layers = [(0.0, 0.5, noise(rng, 0.10, 500, 2600) * hit(0.10, 0.02, 0.08))]
    for at in np.sort(rng.uniform(0.04, 0.30, 9)):
        f = rng.uniform(1300, 2500)
        layers.append((float(at), rng.uniform(0.35, 1.0) * (1.0 - at), ring(rng, 0.10, [(f, 0.030, 1), (f * 1.72, 0.018, 0.6), (f * 2.9, 0.008, 0.3)])))
        layers.append((float(at), 0.35, ring(rng, 0.12, [(rng.uniform(210, 330), 0.05, 1)])))
    return mix(0.62, *layers)


# Tunes of our own on the five notes of the old songs. [note, beats], notes counted from A3.
HUMS = [
    [(7, 1), (10, 1), (12, 2), (10, 1), (7, 1), (5, 2), (7, 1), (5, 1), (3, 1), (0, 3)],
    [(12, 1.5), (10, 0.5), (12, 1), (15, 2), (12, 1), (10, 1), (7, 2), (10, 1), (7, 1), (5, 3)],
    [(0, 1), (3, 1), (5, 1), (7, 3), (5, 0.5), (7, 0.5), (10, 1), (7, 1), (5, 1), (3, 1), (5, 3)],
]


def hum(rng, tune):
    """A child hums while it does something else: lips closed, not quite in time, and a breath between."""
    beat = 0.36
    total = sum(b for _, b in tune) * beat + 0.5
    n = span(total)
    pitch, loud = np.full(n, 220.0), np.zeros(n)
    at = 0.05
    for i, (note, beats) in enumerate(tune):
        s = beats * beat * rng.uniform(0.94, 1.07)
        a, b = span(at), min(span(at + s), n)
        pitch[a:b] = 220.0 * 2 ** ((note + rng.normal(0, 0.10)) / 12)
        loud[a:b] = curve([(0, 0.35), (0.18, 1.0), (0.7, 0.8), (1, 0.30)], (b - a) / RATE)[:b - a] if b > a else 0
        at += s
    pitch[span(at):] = pitch[max(span(at) - 1, 0)]
    loud[span(at):] = 0
    k = np.ones(span(0.055)) / span(0.055)                  # she slides from note to note
    pitch = np.convolve(np.pad(pitch, len(k), mode="edge"), k, "same")[len(k):-len(k)]
    loud = np.convolve(loud, k, "same")
    t = times(total)[:n]
    pitch = pitch * (1 + 0.006 * np.sin(2 * np.pi * 5.1 * t + rng.random() * 6))
    x = voice(rng, pitch, [(300, 130, 1.0), (1050, 160, 0.10), (2300, 300, 0.03)], 0.10, 0.04)[:n]
    x = 0.75 * x / (np.std(x) + 1e-9) * 0.25 + 0.45 * sweep(pitch) * 0.4        # through the nose: hardly any overtones
    return band(x * loud, 150, 2600) * curve([(0, 1), (0.93, 1), (1, 0)], total)[:n]


def radio_noise(rng):
    """Between two stations: hiss, crackle, and a whistle that slides through."""
    s = 1.6
    hiss = noise(rng, s, 500, 3400) * (0.6 + 0.4 * _drift(rng, s, 6.0, 0.2)[:span(s)] if RATE == LOOP_RATE else 0.8) * curve([(0, 0), (0.04, 1), (0.8, 0.8), (1, 0)], s)
    whistle = sweep(curve([(0, 1900), (0.4, 700), (0.7, 1100), (1, 900)], s)) * curve([(0, 0), (0.1, 0.5), (0.6, 0.25), (1, 0)], s)
    return mix(s, (0, 1.0, hiss), (0, 0.35, whistle), (0, 0.6, grains(rng, s, 30 * np.ones(1), 900, 4500, (0.001, 0.005))))


def radio_voice(rng):
    """Somebody talks between two stations. One hears that it is a voice, and not what it says."""
    s = 2.6
    n = span(s)
    slow = np.interp(np.arange(n), np.linspace(0, n, 15), rng.uniform(0.75, 1.25, 15))
    pitch = 128 * slow * curve([(0, 1.06), (0.45, 1.0), (1, 0.84)], s)
    first = np.interp(np.arange(n), np.linspace(0, n, 13), rng.uniform(330, 760, 13))
    second = np.interp(np.arange(n), np.linspace(0, n, 13), rng.uniform(950, 2100, 13))
    words = np.clip(np.interp(np.arange(n), np.linspace(0, n, 27), rng.choice([0.0, 0.35, 1.0, 1.0], 27)), 0, 1)
    speech = voice(rng, pitch, [(first, 90, 1.0), (second, 140, 0.55), (2600, 250, 0.2)], 0.25, 0.12) * words
    speech = band(soften(speech, 3.0), 420, 2700) * (0.55 + 0.45 * np.sin(2 * np.pi * (0.7 * times(s) + rng.random())))       # it fades in and out
    return mix(s, (0, 0.95, speech * curve([(0, 0), (0.05, 1), (0.9, 1), (1, 0)], s)), (0, 0.5, radio_noise(rng)), (0.95, 0.5, radio_noise(rng)))


def steps_above(rng):
    """Somebody heavy crosses the floor above, in no hurry. Something falls over first."""
    s = 4.2
    layers = [(0.0, 1.0, _wood_thud(rng, 1.5))]
    at = 1.3
    for number in range(5):
        layers.append((at, rng.uniform(0.45, 0.7), _wood_thud(rng, 1.25)))
        layers.append((at + 0.16, 0.18, _creak(rng, 0.35, 14, 30, 200, 900)))
        at += rng.uniform(0.5, 0.68)
    return band(mix(s, *layers), 35, 620)


def ui_click(rng):
    return mix(0.05, (0, 1.0, ring(rng, 0.03, [(880, 0.022, 1), (1760, 0.012, 0.3)])), (0, 0.3, noise(rng, 0.01, 2000, 8000) * hit(0.01, 0.0005, 0.008)))


def ui_refuse(rng):
    """Two dull knocks, falling: no."""
    knock = lambda f: ring(rng, 0.07, [(f, 0.03, 1), (f * 2.4, 0.012, 0.25)])
    return mix(0.16, (0, 1.0, knock(240)), (0.075, 0.9, knock(180)))


# --- fire ---------------------------------------------------------------------------------------------------------
def fire_light(rng):
    strike = noise(rng, 0.18, 2500, 9500) * curve([(0, 0.1), (0.3, 1), (1, 0.3)], 0.18)
    flare = noise(rng, 0.9, 120, 1100) * swell(0.9, 0.25, 1.2)
    return mix(1.3, (0, 0.7, strike), (0.15, 1.0, flare), (0.5, 0.7, grains(rng, 0.7, 40 * np.ones(1), 900, 6000, (0.001, 0.006))))


def fire_feed(rng):
    return mix(0.9, (0, 0.5, _steel_boom(rng, 0.4, 0.55)), (0.16, 1.0, _wood_thud(rng, 0.55)), (0.3, 0.7, _wood_thud(rng, 0.45)), (0.34, 0.5, grains(rng, 0.4, 90 * swell(0.4, 0.3), 900, 6000, (0.001, 0.006))),
               (0.62, 0.45, _steel_boom(rng, 0.28, 0.5)))


def fire_out(rng):
    return noise(rng, 1.0, 1800, 8000) * hit(1.0, 0.05, 1.0)


# --- far away -----------------------------------------------------------------------------------------------------
def door_locked(rng):
    """The handle goes down twice and nothing gives."""
    return mix(0.5, (0.0, 0.8, _latch(rng)), (0.02, 0.5, _wood_thud(rng, 0.6)), (0.21, 0.7, _latch(rng, 0.9)), (0.23, 0.6, _wood_thud(rng, 0.7)))


def body_fall(rng):
    """A heavy body drops into the snow, arms last."""
    return mix(0.6, (0.0, 1.0, _wood_thud(rng, 0.5)), (0.0, 0.8, noise(rng, 0.3, 90, 700) * hit(0.3, 0.003, 0.22)), (0.13, 0.5, noise(rng, 0.2, 300, 1800) * hit(0.2, 0.004, 0.12)))


def door_bolt(rng):
    """A bolt is drawn back."""
    return mix(0.45, (0.0, 0.35, noise(rng, 0.2, 1200, 4200) * swell(0.2, 0.7)), (0.19, 1.0, _latch(rng, 1.1)))


def pry(rng):
    """Steel bites into the frame, wood complains, something gives."""
    return mix(1.3, (0.0, 0.6, _latch(rng, 0.8)), (0.08, 0.8, _creak(rng, 0.7, 14, 34, 260, 900)), (0.8, 1.0, _wood_thud(rng, 0.9)), (0.82, 0.5, noise(rng, 0.25, 700, 5200) * hit(0.25, 0.002, 0.2)))


def paper(rng):
    return mix(0.42, (0.0, 0.8, noise(rng, 0.2, 2200, 9000) * swell(0.2, 0.3)), (0.17, 1.0, noise(rng, 0.22, 1800, 8000) * swell(0.22, 0.5)))


def car_alarm(rng):
    """The horn, on what is left of the battery: two reeds a third apart, sagging a little."""
    n = len(times(0.52))
    sag = np.linspace(1.0, 0.985, n)
    reeds = np.sign(sweep(392 * sag)) * 0.5 + np.sign(sweep(494 * sag)) * 0.45
    tone = band(reeds, 280, 3400) * curve([(0, 0), (0.03, 1), (0.93, 1), (1, 0)], 0.52)
    return mix(0.75, (0.0, 1.0, tone), (0.0, 0.25, echo(rng, tone, 0.6, 0.5)))


def _bark(rng, base):
    seconds = rng.uniform(0.13, 0.19)
    x = voice(rng, curve([(0, base), (0.25, base * 1.5), (1, base * 0.8)], seconds), [(700, 180, 1.0), (1350, 250, 0.8), (2600, 400, 0.2)], breath=0.4, rough=0.5)
    return x * swell(seconds, 0.2, 0.8)


def far_dog(rng):
    base = rng.uniform(260, 420)
    barks, at = [], 0.0
    for _ in range(rng.integers(3, 7)):
        barks.append((at, rng.uniform(0.6, 1.0), _bark(rng, base)))
        at += rng.uniform(0.28, 0.6)
    return band(echo(rng, mix(at + 0.3, *barks), 1.6, 0.5, 200, 1800), 250, 1900)


def far_howl(rng):
    seconds = rng.uniform(2.6, 3.4)
    top = rng.uniform(480, 620)
    pitch = curve([(0, top * 0.55), (0.18, top * 0.96), (0.35, top), (0.75, top * 0.93), (1, top * 0.6)], seconds)
    pitch = pitch * (1 + 0.012 * np.sin(2 * np.pi * 5.2 * times(seconds)))
    x = (sweep(pitch) + 0.35 * sweep(pitch * 2) + 0.12 * sweep(pitch * 3)) * swell(seconds, 0.4, 0.8)
    return band(echo(rng, x + noise(rng, seconds, 400, 1500) * 0.05 * swell(seconds), 2.4, 0.55, 200, 1400), 200, 1700)


def far_raven(rng):
    caws, at = [], 0.0
    for _ in range(rng.integers(2, 4)):
        seconds = rng.uniform(0.28, 0.4)
        base = rng.uniform(330, 390)
        x = voice(rng, curve([(0, base * 0.9), (0.3, base * 1.1), (1, base * 0.75)], seconds), [(1150, 180, 1.0), (1900, 260, 0.8), (3000, 400, 0.4)], breath=0.6, rough=1.3)
        caws.append((at, rng.uniform(0.7, 1.0), soften(x * swell(seconds, 0.25, 0.7), 1.8)))
        at += seconds + rng.uniform(0.18, 0.4)
    return band(echo(rng, mix(at + 0.2, *caws), 1.2, 0.35, 300, 3000), 400, 3400)


def far_metal(rng):
    """Loose sheet metal in the wind."""
    size = rng.uniform(0.9, 1.4)
    knocks = [(rng.uniform(0, 1.9), rng.uniform(0.25, 1.0), _steel_boom(rng, 0.9, size)) for _ in range(rng.integers(3, 6))]
    return band(echo(rng, mix(2.8, *knocks), 1.8, 0.45, 100, 1500), 90, 1500)


def far_shot(rng):
    """One round, so far away that only the valley answers."""
    crack = noise(rng, 0.25, 60, 1100) * hit(0.25, 0.001, 0.2)
    return band(echo(rng, mix(0.4, (0, 1.0, crack)), 2.8, 0.6, 50, 700), 50, 1000)


def far_blast(rng):
    """Something big, beyond the hills. First the ground, then the air, then all that rolls back."""
    s = 1.6
    push = sweep(curve([(0, 62), (0.3, 38), (1, 26)], s)) * hit(s, 0.012, 0.75)
    air = noise(rng, s, 25, 210) * hit(s, 0.03, 0.55)
    late = noise(rng, s, 30, 120) * swell(s, 0.55, 2.0)
    return band(echo(rng, mix(s, (0, 1.0, push), (0.02, 0.9, air), (0.3, 0.5, late)), 5.5, 0.55, 25, 260), 24, 420)


def far_plane(rng):
    """Four propellers, low over the hills: comes, passes, goes."""
    s = 11.0
    t = np.arange(span(s)) / RATE
    near = swell(s, 0.42, 1.8)
    fall = curve([(0, 1.06), (0.40, 1.05), (0.55, 0.95), (1, 0.93)], s)          # Doppler
    phase = 2 * np.pi * np.cumsum(fall) / RATE
    drone = sum(level * np.sin(phase * f + i) for i, (f, level) in enumerate([(56, 1.0), (57.3, 0.8), (112, 0.6), (113.9, 0.45), (168, 0.3), (225, 0.18)]))
    drone *= 1.0 + 0.35 * np.sin(2 * np.pi * 1.3 * t)
    wash = noise(rng, s, 60, 700) * 0.35
    return band(echo(rng, (drone * 0.4 + wash) * near, 2.0, 0.35, 40, 900), 35, 1500)


def far_groan(rng):
    return band(echo(rng, zombie_groan(rng), 2.2, 0.55, 100, 1100), 90, 1000)


def house_creak(rng):
    return band(echo(rng, _creak(rng, rng.uniform(0.7, 1.2), 14, rng.uniform(26, 44), rng.uniform(260, 380), 900), 0.7, 0.35, 100, 1600), 120, 2000)


def house_pipes(rng):
    """Heating pipes of a panel block, contracting in the cold."""
    freq = rng.uniform(420, 640)
    pings = [(float(at), rng.uniform(0.4, 1.0), ring(rng, 0.5, [(freq, 0.35, 1), (freq * 2.76, 0.2, 0.5), (freq * 5.4, 0.1, 0.25)])) for at in np.cumsum(rng.uniform(0.12, 0.7, rng.integers(2, 6)))]
    return band(echo(rng, mix(3.6, *pings), 0.9, 0.4, 200, 2600), 200, 3200)


def house_groan(rng):
    """Rafters under more snow than they were made for: a long low complaint, and a crack at the end."""
    seconds = rng.uniform(2.2, 3.0)
    t = times(seconds)
    bend = 62 + 20 * np.sin(np.linspace(0, np.pi, len(t))) + 6 * np.sin(2 * np.pi * 1.7 * t)
    stick = np.sign(np.sin(2 * np.pi * np.cumsum(bend) / RATE)) * swell(seconds, 0.6, 1.4)
    wood = band(stick + 0.5 * noise(rng, seconds, 90, 420) * swell(seconds, 0.6, 1.4), 70, 620)
    crack = noise(rng, 0.10, 260, 2600) * hit(0.10, 0.001, 0.03)
    return mix(seconds + 0.4, (0, 0.8, wood), (seconds * 0.62, 0.9, crack))


def frost_crack(rng):
    """Timber and frozen ground split in the great cold: like a shot, with nobody there."""
    snap = noise(rng, 0.16, 180, 3600) * hit(0.16, 0.0006, 0.035)
    low = noise(rng, 0.5, 60, 240) * hit(0.5, 0.002, 0.14)
    return band(echo(rng, mix(1.4, (0, 1.0, snap), (0.004, 0.8, low), (rng.uniform(0.10, 0.22), 0.35, snap)), 0.8, 0.35, 120, 1800), 60, 3600)


def wind_howl(rng):
    """The storm in the chimney and under the door."""
    seconds = 5.0
    tone = sweep(curve([(0, 210), (0.25, 330), (0.5, 270), (0.72, 395), (1, 200)], seconds))
    high = sweep(curve([(0, 420), (0.3, 640), (0.55, 560), (0.75, 800), (1, 400)], seconds))
    breath = noise(rng, seconds, 0, 14)
    return (0.6 * tone * (1 + 0.5 * breath) + 0.22 * high * noise(rng, seconds, 0, 30) + 0.5 * noise(rng, seconds, 180, 900, slope=2)) * swell(seconds, 0.5, 1.5)


def wind_gust(rng):
    seconds = 4.0
    x = noise(rng, seconds, 130, 700, slope=2) * swell(seconds, 0.45, 1.6)
    whistle = sweep(curve([(0, 420), (0.45, 690), (1, 440)], seconds)) * noise(rng, seconds, 0, 25) * swell(seconds, 0.45, 3)
    return x + 0.25 * whistle


# --- loops -----------------------------------------------------------------------------------------------------------
def _drift(rng, seconds, fastest, low=0.35):
    """Slow random movement that ends where it began."""
    n = span(seconds, LOOP_RATE)
    x = band(rng.standard_normal(n), 0, fastest, LOOP_RATE, 3)
    x = (x - x.min()) / (x.max() - x.min())
    return low + (1 - low) * x


def wind_loop(rng):
    s = 14.0
    low = noise(rng, s, 70, 330, LOOP_RATE, 2) * _drift(rng, s, 0.35)
    mid = noise(rng, s, 330, 900, LOOP_RATE, 2) * _drift(rng, s, 0.5, 0.1)
    return low + 0.45 * mid


def storm_loop(rng):
    s = 14.0
    low = noise(rng, s, 80, 480, LOOP_RATE, 2) * _drift(rng, s, 0.6, 0.45)
    hiss = noise(rng, s, 1500, 5200, LOOP_RATE, 2) * _drift(rng, s, 0.9, 0.2)
    howl = np.zeros(span(s, LOOP_RATE))
    for freq in (415, 560, 742):          # narrow bands sing like wires and window gaps
        howl += noise(rng, s, freq * 0.985, freq * 1.015, LOOP_RATE, 6) * _drift(rng, s, 0.4, 0.0) ** 2
    return low + 0.30 * hiss + 0.55 * howl


def trap_wire(rng):
    """Current finds a way through somebody: a crack, and a hum that breaks off."""
    buzz = np.sign(np.sin(2 * np.pi * 50 * times(0.34))) * (0.5 + 0.5 * noise(rng, 0.34, 20, 90)) * hit(0.34, 0.002, 0.22)
    sparks = grains(rng, 0.40, 420 * hit(0.40, 0.001, 0.30), 1800, 9000, (0.001, 0.006))
    return mix(0.6, (0, 0.55, buzz), (0, 1.0, sparks), (0.0, 0.7, noise(rng, 0.03, 900, 8000) * hit(0.03, 0.0005, 0.02)), (0.22, 0.5, _flesh(rng)))


def lookout_bell(rng):
    """A small ship's bell on a wire, pulled three times."""
    tones = [(880 * rng.uniform(0.99, 1.01), 0.55, 1.0), (1766, 0.35, 0.5), (2420, 0.22, 0.35), (3690, 0.12, 0.2)]
    return mix(1.6, *[(at, level, ring(rng, 1.0, tones)) for at, level in ((0.0, 0.8), (0.22, 1.0), (0.43, 0.7))])


def room_loop(rng):
    s = 10.0
    return noise(rng, s, 35, 150, LOOP_RATE, 2) * _drift(rng, s, 0.3, 0.7) + 0.10 * noise(rng, s, 300, 1200, LOOP_RATE, 2) * _drift(rng, s, 0.4, 0.4)


def fire_loop(rng):
    s = 8.0
    n = span(s, LOOP_RATE)
    roar = noise(rng, s, 60, 380, LOOP_RATE, 2) * _drift(rng, s, 3.0, 0.5)
    pops = np.zeros(n)
    for _ in range(95):
        size = span(rng.uniform(0.002, 0.012), LOOP_RATE)
        at = (rng.integers(0, n) + np.arange(size)) % n        # around the end, so that the loop has no gap
        pops[at] += rng.standard_normal(size) * np.exp(-5 * np.arange(size) / size) * rng.uniform(0.1, 1.0) ** 2
    return roar + band(pops, 700, 7000, LOOP_RATE, 2) * 2.2


def hum_loop(rng):
    """A tube that has not been lit for weeks."""
    s = 4.0
    t = times(s, LOOP_RATE)
    hum = sum(level * np.sin(2 * np.pi * 50 * part * t) for part, level in [(1, 0.25), (2, 1.0), (4, 0.45), (6, 0.22), (10, 0.12)])
    crackle = np.zeros(span(s, LOOP_RATE))
    n = len(crackle)
    for _ in range(26):
        size = span(rng.uniform(0.002, 0.008), LOOP_RATE)
        at = (rng.integers(0, n) + np.arange(size)) % n
        crackle[at] += rng.standard_normal(size) * np.exp(-5 * np.arange(size) / size)
    return hum * 0.5 + band(crackle, 1200, 7000, LOOP_RATE, 2) * 1.2


# name -> (function, number of variants)
SOUNDS = {
    "step_snow": (step_snow, 5), "step_hard": (step_hard, 4), "step_wood": (step_wood, 4), "step_soft": (step_soft, 3),
    "door_wood_open": (door_wood_open, 2), "door_wood_close": (door_wood_close, 2), "door_steel_open": (door_steel_open, 1), "door_steel_close": (door_steel_close, 1),
    "door_hit_wood": (door_hit_wood, 3), "door_hit_steel": (door_hit_steel, 3), "door_break_wood": (door_break_wood, 1), "door_break_steel": (door_break_steel, 1),
    "glass_break": (glass_break, 3), "window_hit": (window_hit, 3), "door_locked": (door_locked, 1), "door_bolt": (door_bolt, 1), "body_fall": (body_fall, 2), "pry": (pry, 2), "paper": (paper, 2), "door_knock": (door_knock, 2), "build": (build, 2), "cook": (cook, 2),
    "trap_nails": (trap_nails, 2), "trap_tins": (trap_tins, 2), "trap_wire": (trap_wire, 2), "lookout_bell": (lookout_bell, 1), "radio_noise": (radio_noise, 2), "radio_voice": (radio_voice, 4), "steps_above": (steps_above, 2), "bones": (bones, 3), "hum": (hum, len(HUMS)), "car_alarm": (car_alarm, 1),
    "swing": (swing, 3), "hit_blunt": (hit_blunt, 3), "punch": (punch, 3), "hit_blade": (hit_blade, 3), "shove": (shove, 2), "weapon_break": (weapon_break, 1),
    "zombie_groan": (zombie_groan, 5), "zombie_growl": (zombie_growl, 3), "zombie_attack": (zombie_attack, 3), "zombie_hurt": (zombie_hurt, 3), "zombie_death": (zombie_death, 2),
    "player_hurt": (player_hurt, 3), "player_death": (player_death, 1), "shiver": (shiver, 2), "pant": (pant, 2),
    "rustle": (rustle, 3), "equip": (equip, 2), "pickup": (pickup, 2), "drop": (drop, 2), "container_wood": (container_wood, 2), "container_metal": (container_metal, 2),
    "eat": (eat, 2), "drink": (drink, 1), "bandage": (bandage, 1), "repair": (repair, 1), "switch": (switch, 1), "ui_click": (ui_click, 1), "ui_refuse": (ui_refuse, 1),
    "fire_light": (fire_light, 1), "fire_feed": (fire_feed, 2), "fire_out": (fire_out, 1),
    "far_dog": (far_dog, 3), "far_howl": (far_howl, 2), "far_raven": (far_raven, 2), "far_metal": (far_metal, 2), "far_shot": (far_shot, 3), "far_blast": (far_blast, 1), "far_plane": (far_plane, 1), "far_groan": (far_groan, 2),
    "house_creak": (house_creak, 2), "house_groan": (house_groan, 2), "frost_crack": (frost_crack, 2), "wind_howl": (wind_howl, 2), "house_pipes": (house_pipes, 2), "wind_gust": (wind_gust, 2),
    "wind_loop": (wind_loop, 1), "storm_loop": (storm_loop, 1), "room_loop": (room_loop, 1), "fire_loop": (fire_loop, 1), "hum_loop": (hum_loop, 1),
}


def make(job):
    name, number = job
    function = SOUNDS[name][0]
    rng = np.random.default_rng([zlib.crc32(name.encode()), number])
    x = function(rng, HUMS[number - 1]) if name == "hum" else function(rng)
    loop = name.endswith("_loop")
    x = finish(x, fade=0) if loop else finish(trim(x))
    rate = LOOP_RATE if loop else RATE
    if name.startswith(("far_", "house_", "frost_", "wind_gust", "wind_howl")):      # nothing above 4 kHz in there
        x, rate = band(x, 0, 6500, slope=8)[::2], RATE // 2
    save(OUT / f"{name}_{number}.wav", x, rate, loop)
    return name, number, len(x) / rate, float(np.sqrt(np.mean(x ** 2)))


if __name__ == "__main__":
    OUT.mkdir(parents=True, exist_ok=True)
    wanted = sys.argv[1:] or list(SOUNDS)
    with Pool() as pool:
        for name, number, seconds, loudness in pool.imap(make, [(n, i + 1) for n in wanted for i in range(SOUNDS[n][1])]):
            print(f"{name}_{number:<3} {seconds:5.2f} s   rms {loudness:.3f}")
