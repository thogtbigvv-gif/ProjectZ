"""Deterministic, tileable value noise."""
import numpy as np


def _hash(ix, iy, seed):
    h = (ix.astype(np.int64) * 374761393 + iy.astype(np.int64) * 668265263 + seed * 982451653) & 0xFFFFFFFF
    h = ((h ^ (h >> 13)) * 1274126177) & 0xFFFFFFFF
    return ((h ^ (h >> 16)) & 0xFFFF) / 65535.0


def value(u, v, freq: int, period: int, seed: int):
    """Value noise. `freq` lattice cells per unit, repeating every `period` units."""
    wrap = freq * period
    x, y = np.asarray(u) * freq, np.asarray(v) * freq
    ix, iy = np.floor(x), np.floor(y)
    fx, fy = x - ix, y - iy
    fx, fy = fx * fx * (3 - 2 * fx), fy * fy * (3 - 2 * fy)
    ix, iy = ix.astype(np.int64), iy.astype(np.int64)
    a = _hash(ix % wrap, iy % wrap, seed)
    b = _hash((ix + 1) % wrap, iy % wrap, seed)
    c = _hash(ix % wrap, (iy + 1) % wrap, seed)
    d = _hash((ix + 1) % wrap, (iy + 1) % wrap, seed)
    return (a * (1 - fx) + b * fx) * (1 - fy) + (c * (1 - fx) + d * fx) * fy


def fbm(u, v, freq: int, period: int, seed: int, octaves: int = 3):
    total, amp, norm = 0.0, 1.0, 0.0
    for o in range(octaves):
        total = total + value(u, v, freq * 2**o, period, seed + o * 17) * amp
        norm += amp
        amp *= 0.5
    return total / norm


def cells(u, v, freq: int, period: int, seed: int):
    """Per-cell constant random value: hard-edged speckle."""
    wrap = freq * period
    ix = np.floor(np.asarray(u) * freq).astype(np.int64) % wrap
    iy = np.floor(np.asarray(v) * freq).astype(np.int64) % wrap
    return _hash(ix, iy, seed)
