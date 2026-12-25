"""What the street musicians play (src/world/stands.gd), into assets/audio/street/<id>.ogg: dry, one channel, and it goes round.
The strings, drums and the page of notes are those of compose.py.

    python tools/radio/street.py [piece ...]
"""
import subprocess
import sys
from pathlib import Path

import numpy as np

from compose import RATE, Song, band, fade, pluck, rim, tom, ts

OUT = Path(__file__).resolve().parents[2] / "assets" / "audio" / "street"


def body(x):
    """The box of a guitar: a few warm bumps, and not much on top."""
    return x * 0.5 + 0.9 * band(x, 90, 240, 0.5) + 0.5 * band(x, 350, 700, 0.6) + 0.12 * band(x, 2500, 5200, 0.6)


def rain_waltz():
    s = Song(104, 32, 11, loose=0.014, beats=3)
    r = np.random.default_rng(11)
    ch = {"G": [43, 55, 59, 62, 67], "Em": [40, 55, 59, 64, 67], "C": [48, 55, 60, 64, 67], "D": [38, 57, 62, 66, 69], "Bm": [47, 54, 59, 62, 66], "Am": [45, 57, 60, 64, 69]}
    form = "G G Em Em C C D D G G Bm Em C D G G Am Am D D G Bm C C Am D Em C C D G G".split()
    tune = {0: 71, 1: 74, 2: 76, 3: 74, 4: 72, 5: 71, 6: 69, 7: 66, 8: 71, 9: 74, 10: 78, 11: 76, 12: 72, 13: 74, 14: 67, 15: 67, 16: 72, 17: 76, 18: 74, 19: 69, 20: 71, 21: 74, 22: 76, 23: 72,
            24: 69, 25: 74, 26: 71, 27: 67, 28: 76, 29: 74, 30: 67, 31: 67}
    for b, name in enumerate(form):
        c = ch[name]
        s.note("g", pluck, b, 0, c[0], 2.9, 0.75, bright=0.45, damp=0.997)
        for i, k in enumerate([2, 3, 4, 3, 2]):
            s.note("g", pluck, b, 0.5 + i * 0.5, c[k], 1.6, 0.34 + 0.1 * r.random(), bright=0.55, damp=0.995)
        s.note("g", pluck, b, 0, tune[b], 2.2, 0.62, bright=0.7, damp=0.996)
        if r.random() < 0.5 and b % 8 != 7:
            s.note("g", pluck, b, 2, tune[b] + int(r.choice([-2, 2, 3])) if tune[b] % 2 else tune[(b + 1) % 32], 0.9, 0.5, bright=0.7, damp=0.996)
    return body(s.parts["g"].sum(axis=0))


def slow_ferry():
    s = Song(88, 24, 12, loose=0.012)
    r = np.random.default_rng(12)
    ch = [[45, 57, 60, 64], [41, 57, 60, 65], [48, 55, 60, 64], [43, 55, 59, 62], [45, 57, 60, 64], [50, 57, 62, 65], [40, 56, 59, 64], [45, 57, 60, 64]]
    line = [76, 72, 79, 74, 76, 77, 71, 69, 72, 69, 67, 74, 72, 74, 76, 69, 81, 79, 76, 74, 76, 77, 80, 81]
    for b in range(24):
        c = ch[b % 8]
        for beat, k in [(0, 0), (0.5, 2), (1, 3), (1.5, 2), (2, 0), (2.5, 3), (3, 2), (3.5, 1)]:
            s.note("g", pluck, b, beat, c[k] if k or beat == 0 else c[0] + 7, 1.5, 0.62 if k == 0 else 0.36, bright=0.5, damp=0.996)
        s.note("g", pluck, b, 0, line[b], 1.9, 0.66, bright=0.75, damp=0.996)
        for beat in (2.0, 3.0):
            if r.random() < 0.6:
                s.note("g", pluck, b, beat, line[b] - int(r.choice([2, 4, 5])), 0.9, 0.5, bright=0.75, damp=0.996)
        if b % 4 == 3:                  # a hand on the strings
            s.put("g", b, 3.0, rim(0.25), 0.0)
    return body(s.parts["g"].sum(axis=0))


def tub(v, f, s=0.22, seed=0):
    """A plastic bucket under a stick: a hollow thud with a slap on it."""
    t = ts(s)
    r = np.random.default_rng(int(f) + seed)
    x = np.sin(2 * np.pi * (f * t + 0.9 * (1 - np.exp(-t * 40)))) * np.exp(-t * 19) + 0.5 * np.sin(2 * np.pi * f * 2.32 * t) * np.exp(-t * 34)
    x += band(r.standard_normal(len(t)), 700, 4200, 0.4) * np.exp(-t * 90) * 0.9
    return fade(x * v, 0.0005, 0.03)


def pot(v):
    t = ts(0.5)
    return fade(sum(np.sin(2 * np.pi * f * t) * np.exp(-t * d) for f, d in [(812, 11), (1377, 14), (2210, 19), (3105, 26)]) * 0.28 * v, 0.0005, 0.05)


def buckets():
    s = Song(118, 24, 13, loose=0.004)
    r = np.random.default_rng(13)
    low, mid, high = tub(1.0, 92, 0.3), tub(0.8, 168), tub(0.7, 262, 0.16)
    beats = [("x...o.x...x.o...", "....x.......x..o", "x.ox..oxx.ox..ox"), ("x..x..x...x..x..", "....x..o....x...", "o.x.o.xxo.x.o.xx"), ("x.x...x.x..xo...", "....x.......x.xx", "xoxxoxxoxxoxxoxx")]
    for b in range(24):
        k = beats[b // 8 if b % 8 < 6 else 1]
        if b % 8 == 7:                  # round the row, and a crash
            for i in range(16):
                s.put("d", b, i * 0.25, [high, mid, low][min(i // 5, 2)], 0.0, 0.5 + 0.03 * i)
            continue
        s.hits("d", b, k[0], low, v=0.95)
        s.hits("d", b, k[1], mid, v=0.9)
        s.hits("d", b, k[2], high, v=0.42)
        if b % 8 == 0 or b % 4 == 2 and r.random() < 0.8:
            s.put("d", b, 0, pot(1.0), 0.0, 0.7)
        if b >= 16:
            s.hits("d", b, "..x...x...x...x.", pot(0.4))
        if b % 4 == 3:
            s.put("d", b, 3.5, tom(0.4, 150), 0.0)
    return s.parts["d"].sum(axis=0)


PIECES = {f.__name__: [f, bars * beats * 60.0 / bpm] for f, bars, beats, bpm in [(rain_waltz, 32, 3, 104), (slow_ferry, 24, 4, 88), (buckets, 24, 4, 118)]}


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    for name in sys.argv[1:] or PIECES:
        how, long = PIECES[name]
        x, n = how(), int(PIECES[name][1] * RATE)
        x = np.pad(x, (0, max(2 * n - len(x), 0)))
        x = x[:n] + x[n:2 * n]          # what still rings at the end runs into the beginning
        x = np.tanh(x / np.sqrt(np.mean(x ** 2)) * 0.15 * 1.1)
        pcm = (np.clip(x, -1, 1) * 32700).astype("<i2").tobytes()
        subprocess.run(["ffmpeg", "-v", "error", "-y", "-f", "s16le", "-ar", str(RATE), "-ac", "1", "-i", "-", "-c:a", "libvorbis", "-q:a", "2",
                        "-map_metadata", "-1", str(OUT / f"{name}.ogg")], input=pcm, check=True)
        print("%-12s %5.1f s  rms %.3f  peak %.2f" % (name, n / RATE, float(np.sqrt(np.mean(x ** 2))), float(np.abs(x).max())))


if __name__ == "__main__":
    main()
