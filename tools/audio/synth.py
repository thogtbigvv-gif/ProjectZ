"""Building blocks for the generated sounds: filtered noise, ringing bodies, voices, echo.

Everything is a float array of samples between -1 and 1. Filters work on the spectrum of
the whole sound, so noise made with loop=True joins up with itself without a click.
"""
import struct
import wave
from pathlib import Path

import numpy as np

RATE = 32000
LOOP_RATE = 22050


def span(seconds, rate=RATE):
    return int(round(seconds * rate))


def times(seconds, rate=RATE):
    return np.arange(span(seconds, rate)) / rate


def band(x, low, high, rate=RATE, slope=4):
    """Band-pass with soft edges. `low` 0 or `high` 0 leaves that side open."""
    f = np.fft.rfftfreq(len(x), 1 / rate)
    gain = np.ones(len(f))
    if low:
        gain /= np.sqrt(1 + (low / np.maximum(f, 1e-3)) ** (2 * slope))
    if high:
        gain /= np.sqrt(1 + (f / high) ** (2 * slope))
    return np.fft.irfft(np.fft.rfft(x) * gain, len(x))


def noise(rng, seconds, low=0, high=0, rate=RATE, slope=4):
    x = band(rng.standard_normal(span(seconds, rate)), low, high, rate, slope)
    return x / (np.std(x) + 1e-9) * 0.25


def hit(seconds, attack, decay, rate=RATE):
    """Envelope: quick rise, exponential fall to -60 dB after `decay` seconds."""
    t = times(seconds, rate)
    return np.minimum(t / max(attack, 1e-5), 1.0) * np.exp(-6.9 * np.maximum(t - attack, 0) / decay)


def swell(seconds, peak=0.5, sharp=2.0, rate=RATE):
    """Envelope that rises to `peak` (share of the length) and falls again."""
    t = np.linspace(0, 1, span(seconds, rate), endpoint=False)
    shape = np.where(t < peak, t / peak, (1 - t) / (1 - peak))
    return np.sin(np.clip(shape, 0, 1) * np.pi / 2) ** sharp


def curve(points, seconds, rate=RATE):
    """Straight lines through (share of the length, value)."""
    x, y = zip(*points)
    return np.interp(np.linspace(0, 1, span(seconds, rate)), x, y)


def ring(rng, seconds, modes, rate=RATE):
    """A struck body: (frequency, decay in s, loudness) for each way it vibrates."""
    t = times(seconds, rate)
    out = np.zeros(len(t))
    for freq, decay, amp in modes:
        out += amp * np.sin(2 * np.pi * freq * t + rng.uniform(0, 0.6)) * np.exp(-6.9 * t / decay)
    return out


def sweep(freq, rate=RATE):
    """Sine whose frequency follows the array `freq`."""
    return np.sin(2 * np.pi * np.cumsum(freq) / rate)


def grains(rng, seconds, density, low, high, length=(0.001, 0.004), rate=RATE):
    """Many tiny bursts, e.g. snow crystals giving way. `density` is an array: grains per second."""
    n = span(seconds, rate)
    out = np.zeros(n + span(0.05, rate))
    for at in np.nonzero(rng.random(n) < np.resize(density, n) / rate)[0]:
        size = span(rng.uniform(*length), rate) + 2
        out[at:at + size] += rng.standard_normal(size) * np.hanning(size) * rng.uniform(0.2, 1.0) ** 2
    return band(out[:n], low, high, rate, 3)


def mix(seconds, *layers, rate=RATE):
    """Adds up (start in s, loudness, samples)."""
    out = np.zeros(span(seconds, rate))
    for start, level, x in layers:
        at = span(start, rate)
        part = x[:max(len(out) - at, 0)]
        out[at:at + len(part)] += part * level
    return out


def echo(rng, x, seconds, level, low=0, high=2500, rate=RATE):
    """Open-air tail: decaying noise as the impulse response."""
    tail = rng.standard_normal(span(seconds, rate)) * np.exp(-6.9 * times(seconds, rate) / seconds)
    tail = band(tail, low, high, rate, 2)
    tail[:span(0.02, rate)] = 0
    size = len(x) + len(tail)
    wet = np.fft.irfft(np.fft.rfft(x, size) * np.fft.rfft(tail, size), size)
    dry = np.concatenate([x, np.zeros(len(tail))])
    return dry * (1 - level) + wet / (np.max(np.abs(wet)) + 1e-9) * np.max(np.abs(x)) * level


def voice(rng, pitch, formants, breath=0.2, rough=0.25, rate=RATE):
    """A throat: pulses at `pitch` (array of Hz) shaped by moving resonances.

    formants  list of (array or number in Hz, width in Hz, loudness)
    rough     irregular pulses; the dead do not hold a note
    """
    n = len(pitch)
    slow = band(rng.standard_normal(n), 0, 14, rate, 2)
    slow /= np.std(slow) + 1e-9
    phase = np.cumsum(pitch * (1 + rough * 0.10 * slow)) / rate
    beat = np.floor(phase).astype(int)
    uneven = 1 + rough * rng.uniform(-1, 1, beat[-1] + 2)[beat]
    fall = phase % 1.0
    source = (np.exp(-5 * fall) - 0.2) * uneven          # sharp opening, then closing
    source += rough * 0.6 * (np.exp(-5 * ((phase / 2) % 1.0)) - 0.2)      # an octave below: growl
    source += breath * rng.standard_normal(n) * (0.4 + 0.6 * np.exp(-3 * fall))
    out = np.zeros(n)
    size, hop = 1024, 256
    window = np.hanning(size + 1)[:-1]
    f = np.fft.rfftfreq(size, 1 / rate)
    padded = np.concatenate([source, np.zeros(size)])
    result = np.zeros(n + size)
    for at in range(0, n, hop):
        gain = np.zeros(len(f))
        for centre, width, amp in formants:
            c = centre[min(at, n - 1)] if np.ndim(centre) else centre
            gain += amp / (1 + ((f - c) / width) ** 2)
        result[at:at + size] += np.fft.irfft(np.fft.rfft(padded[at:at + size] * window) * gain, size)
    out = result[:n]
    return out / (np.max(np.abs(out)) + 1e-9)


def soften(x, drive=1.0):
    return np.tanh(x * drive) / np.tanh(drive)


def finish(x, peak=0.8, fade=0.004, rate=RATE):
    """Same peak for everybody, no clicks at the ends. Loudness is set in data/sounds."""
    x = x - np.mean(x)
    x = x / (np.max(np.abs(x)) + 1e-9) * peak
    n = span(fade, rate)
    if n:
        x[:n // 4] *= np.linspace(0, 1, n // 4)
        x[-n:] *= np.linspace(1, 0, n)
    return x


def trim(x, floor=0.004):
    """Cuts silence off the end."""
    loud = np.nonzero(np.abs(x) > floor * np.max(np.abs(x)))[0]
    return x[:loud[-1] + 1] if len(loud) else x


def save(path: Path, x, rate=RATE, loop=False):
    data = (np.clip(x, -1, 1) * 32767).astype("<i2").tobytes()
    with wave.open(str(path), "wb") as file:
        file.setnchannels(1)
        file.setsampwidth(2)
        file.setframerate(rate)
        file.writeframes(data)
    if loop:                             # Godot reads the loop from this chunk on import
        chunk = struct.pack("<4sI9I6I", b"smpl", 60, 0, 0, 10**9 // rate, 60, 0, 0, 0, 1, 0, 0, 0, 0, len(x) - 1, 0, 0)
        raw = bytearray(path.read_bytes()) + chunk
        raw[4:8] = struct.pack("<I", len(raw) - 8)
        path.write_bytes(raw)
