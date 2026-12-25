"""Writes and plays the music on the car radio: every song in SONGS, from nothing but numbers, into assets/audio/radio/<id>.ogg.
Needs numpy and an ffmpeg with libvorbis.

    python tools/radio/compose.py [song ...]

A song is a function that lays notes on a Song (beats, not seconds) and says how the parts are mixed. The same seed gives the
same song. What is on which station: data/radio.json.
"""
import subprocess
import sys
from pathlib import Path

import numpy as np

RATE = 32000
OUT = Path(__file__).resolve().parents[2] / "assets" / "audio" / "radio"


# ---------------------------------------------------------------- helpers

def hz(midi):
    return 440.0 * 2.0 ** ((midi - 69) / 12.0)


def ts(s):
    return np.arange(int(s * RATE)) / RATE


def fade(x, a=0.004, r=0.02):
    n, m = min(int(a * RATE), len(x)), min(int(r * RATE), len(x))
    if n:
        x[:n] *= np.linspace(0, 1, n)
    if m:
        x[-m:] *= np.linspace(1, 0, m)
    return x


def band(x, low=0.0, high=20000.0, soft=0.25):
    """Low cut and high cut, with slopes soft octaves wide."""
    n = len(x)
    f = np.maximum(np.fft.rfftfreq(n, 1 / RATE), 1e-3)
    g = 1.0 / (1.0 + (f / high) ** (2.0 / soft * 0.5))
    if low > 0:
        g *= 1.0 / (1.0 + (low / f) ** (2.0 / soft * 0.5))
    return np.fft.irfft(np.fft.rfft(x) * g, n)


def convolve(x, h):
    n = 1 << int(np.ceil(np.log2(len(x) + len(h))))
    return np.fft.irfft(np.fft.rfft(x, n) * np.fft.rfft(h, n), n)[: len(x)]


def room(x, s, mix, seed=1, dark=4500.0):
    """x: [2, n]. An echo of noise that dies away within s seconds."""
    r = np.random.default_rng(seed)
    t = ts(s)
    out = []
    for c in range(2):
        h = r.standard_normal(len(t)) * np.exp(-t * 6.9 / s)
        h[: int(0.012 * RATE)] = 0
        h = band(h, 180, dark)
        h /= np.sqrt(np.sum(h * h))
        out.append(x[c] + convolve(x[c], h) * mix)
    return np.array(out)


def echo(x, s, back, mix, dark=2600.0):
    """Ping-pong."""
    d = int(s * RATE)
    out = x.copy()
    wet = band((x[0] + x[1]) * 0.5, 200, dark)
    for k in range(1, 7):
        g = mix * back ** (k - 1)
        if g < 0.02 or k * d >= x.shape[1]:
            break
        out[k % 2, k * d:] += wet[: x.shape[1] - k * d] * g
        out[1 - k % 2, k * d:] += wet[: x.shape[1] - k * d] * g * 0.35
    return out


# ---------------------------------------------------------------- instruments: (midi, seconds, loudness) -> mono

def harmonic(f, s, amps, drift=0.0, vib=0.0, phase=None):
    t = ts(s)
    w = TAU * f * t
    if vib:
        w += vib * np.sin(TAU * 5.1 * t) * np.minimum(t * 2.0, 1.0)
    if drift:
        w += drift * np.sin(TAU * 0.7 * t + f)
    x = np.zeros(len(t))
    for i, a in enumerate(amps, 1):
        if f * i > RATE * 0.45:
            break
        if abs(a) > 0.0005:
            x += a * np.sin(w * i + (phase[i % len(phase)] if phase is not None else 0.0))
    return x


TAU = 2 * np.pi


def saw_amps(f, cut, top=60):
    """A saw behind a low-pass at cut Hz."""
    i = np.arange(1, top + 1)
    return (1.0 / i) / (1.0 + (f * i / cut) ** 4)


def square_amps(f, cut, top=60):
    i = np.arange(1, top + 1)
    return np.where(i % 2 == 1, 1.0 / i, 0.0) / (1.0 + (f * i / cut) ** 4)


def keys(m, s, v):
    """Electric piano: a tine that barks when hit hard."""
    f, t = hz(m), ts(s + 0.35)
    bark = np.exp(-t * 7.0) * (0.6 + 1.5 * v)
    x = np.sin(TAU * f * t + bark * np.sin(TAU * f * t)) + 0.16 * np.sin(TAU * f * 14.0 * t) * np.exp(-t * 28.0) * v
    env = np.exp(-t * (1.1 + m / 90.0)) * np.where(t > s, np.exp(-(t - s) * 14.0), 1.0)
    return fade(x * env * v * 0.55)


def organ(m, s, v):
    f, t = hz(m), ts(s + 0.06)
    x = sum(a * np.sin(TAU * f * h * t) for h, a in [(0.5, 0.5), (1, 1.0), (1.5, 0.35), (2, 0.6), (3, 0.3), (4, 0.25)] if f * h < RATE * 0.45)
    x = x * (1 + 0.12 * np.sin(TAU * 6.3 * t))
    x[: int(0.008 * RATE)] += np.random.default_rng(m).standard_normal(int(0.008 * RATE)) * 0.3
    return fade(x * v * 0.26, 0.004, 0.05)


def pluck(m, s, v, bright=0.5, damp=0.996, seed=0):
    """A string: noise that goes round and is smoothed on every round."""
    f = hz(m)
    p = max(int(round(RATE / f - 0.5)), 2)
    r = np.random.default_rng(seed + m)
    cur = r.uniform(-1, 1, p)
    for _ in range(int(3 * (1.0 - bright) + 0.5)):
        cur = 0.5 * (cur + np.roll(cur, 1))
    cur -= cur.mean()
    n = int((s + 0.25) * RATE)
    out = np.zeros(n + p)
    out[:p] = cur
    keep = damp ** (440.0 / max(f, 60.0) * 0.6)
    for k in range(1, n // p + 1):
        prev = np.concatenate([cur[-1:], cur])
        cur = (0.5 * (prev[1:] + prev[:-1])) * keep
        out[k * p:(k + 1) * p] = cur[: len(out) - k * p]
    x = out[:n]
    # Rounded to whole samples the high ones are off: read it at the right speed.
    x = np.interp(np.arange(n) * (f / (RATE / (p + 0.5))), np.arange(n), x, right=0.0)
    t = ts(s + 0.25)[:n]
    x = x[: len(t)] * np.where(t > s, np.exp(-(t - s) * 18.0), 1.0)
    return fade(x * v * 1.3, 0.001, 0.02)


def bass(m, s, v, cut=700.0, decay=2.0, drive=1.0):
    f = hz(m)
    a = harmonic(f, s + 0.05, saw_amps(f, cut, 24))
    b = harmonic(f, s + 0.05, saw_amps(f, cut * 0.35, 12))
    t = ts(s + 0.05)
    k = np.exp(-t * 9.0)
    x = np.tanh((a * k + b * (1 - k) + 0.5 * np.sin(TAU * f * t)) * drive) / max(drive ** 0.5, 1.0)
    return fade(x * np.exp(-t * decay) * v * 0.7, 0.004, 0.04)


def sub(m, s, v):
    f, t = hz(m), ts(s + 0.05)
    return fade(np.tanh(np.sin(TAU * f * t) * 1.5 + 0.2 * np.sin(TAU * 2 * f * t)) * v * 0.75, 0.008, 0.05)


def upright(m, s, v):
    f, t = hz(m), ts(s + 0.1)
    x = harmonic(f, s + 0.1, [1.0, 0.55, 0.3, 0.16, 0.1, 0.06]) * np.exp(-t * 2.6)
    n = np.random.default_rng(m).standard_normal(len(t)) * np.exp(-t * 90.0) * 0.12
    return fade((x + n) * v * 0.6, 0.006, 0.08)


def pad(m, s, v, cut=1400.0, slow=0.5):
    f = hz(m)
    ph = np.random.default_rng(m).uniform(0, TAU, 40)
    x = sum(harmonic(f * d, s + slow, saw_amps(f, cut, 30), 0.3, 0.0, np.roll(ph, k * 7)) for k, d in enumerate([0.994, 1.0, 1.0065]))
    return fade(x * v * 0.16, slow, slow)


def choir(m, s, v):
    """Ooh."""
    f = hz(m)
    i = np.arange(1, 25)
    fr = f * i
    amps = (np.exp(-((fr - 420) / 170.0) ** 2) + 0.35 * np.exp(-((fr - 900) / 180.0) ** 2) + 0.06 * np.exp(-((fr - 2600) / 400.0) ** 2)) + 0.05 / i
    ph = np.random.default_rng(m + 5).uniform(0, TAU, 40)
    x = sum(harmonic(f * d, s + 0.4, amps, 0.2, 0.25, np.roll(ph, k * 3)) for k, d in enumerate([0.996, 1.003]))
    return fade(x * v * 0.3, 0.35, 0.4)


def lead(m, s, v, cut=2400.0, vib=0.35):
    f = hz(m)
    x = harmonic(f, s + 0.08, square_amps(f, cut, 30), 0.0, vib) + 0.5 * harmonic(f * 1.004, s + 0.08, saw_amps(f, cut, 30))
    t = ts(s + 0.08)
    return fade(x * (0.55 + 0.45 * np.exp(-t * 5.0)) * v * 0.35, 0.012, 0.08)


def stab(m, s, v, cut=1800.0):
    f = hz(m)
    t = ts(s + 0.2)
    x = sum(harmonic(f * d, s + 0.2, saw_amps(f, cut, 40)) for d in (0.995, 1.005))
    return fade(x * np.exp(-t * 9.0) * v * 0.35, 0.002, 0.05)


def acid(m, s, v, cut):
    f = hz(m)
    t = ts(s)
    i = np.arange(1, 50)
    x = np.zeros(len(t))
    env = cut * (0.25 + 0.75 * np.exp(-t * 14.0))
    for k in i:
        if f * k > 7000:
            break
        r = f * k / env
        x += np.sin(TAU * f * k * t) / k * (1.0 / (1.0 + r ** 4)) * (1.0 + 2.5 * np.exp(-((r - 0.9) * 4) ** 2))
    return fade(np.tanh(x * 1.6) * v * 0.45, 0.002, 0.012)


def horn(m, s, v):
    """Something blown, with a mute in it."""
    f, t = hz(m), ts(s + 0.1)
    i = np.arange(1, 16)
    amps = (0.8 / i ** 0.7) * np.exp(-((f * i - 1100.0) / 1000.0) ** 2) + 0.35 / i ** 2
    x = harmonic(f, s + 0.1, amps, 0.0, 0.3)
    breath = band(np.random.default_rng(m).standard_normal(len(t)), 900, 5000) * 0.035
    return fade((x + breath) * (0.75 + 0.25 * np.exp(-t * 6.0)) * v * 0.42, 0.035, 0.09)


# drums

def kick(v, f0=150.0, f1=48.0, s=0.32, click=0.4):
    t = ts(s)
    w = TAU * (f1 * t + (f0 - f1) / 34.0 * (1 - np.exp(-34.0 * t)))
    x = np.sin(w) * np.exp(-t * 4.2 / s * 0.45 * 2.2)
    x += np.random.default_rng(3).standard_normal(len(t)) * np.exp(-t * 500) * click
    return fade(np.tanh(x * 1.5) * v * 0.9, 0.0005, 0.03)


def snare(v, tone=190.0, s=0.2, snap=1.0, dark=8000.0, seed=4):
    t = ts(s)
    n = band(np.random.default_rng(seed).standard_normal(len(t)), 900, dark)
    x = n * np.exp(-t * 3.6 / s) * 0.7 * snap + (np.sin(TAU * tone * t) + 0.6 * np.sin(TAU * tone * 1.6 * t)) * np.exp(-t * 26.0) * 0.6
    return fade(np.tanh(x * 1.3) * v * 0.7, 0.0005, 0.02)


def clap(v):
    t = ts(0.22)
    n = band(np.random.default_rng(9).standard_normal(len(t)), 800, 5500)
    e = np.exp(-t * 22.0) * 0.7
    for d in (0.0, 0.011, 0.022):
        e += np.where(t >= d, np.exp(-(t - d) * 190.0), 0.0) * 0.8
    return fade(n * e * v * 0.7, 0.0005, 0.02)


def hat(v, s=0.05, low=6500.0):
    t = ts(max(s * 2.2, 0.03))
    x = band(np.random.default_rng(int(s * 1000)).standard_normal(len(t)), low, 14000)
    return fade(x * np.exp(-t * 3.2 / s) * v * 0.5, 0.0005, 0.01)


def ride(v):
    t = ts(0.9)
    x = sum(np.sin(TAU * f * t + f) for f in (3120.0, 4270.0, 5210.0, 6890.0, 8330.0, 9740.0)) * 0.12
    x += band(np.random.default_rng(5).standard_normal(len(t)), 5000, 12000) * 0.25
    return fade(x * (np.exp(-t * 4.0) * 0.5 + np.exp(-t * 40.0)) * v * 0.4, 0.0005, 0.1)


def brush(v, s=0.24):
    t = ts(s)
    x = band(np.random.default_rng(6).standard_normal(len(t)), 1500, 7000)
    return fade(x * np.sin(np.pi * t / s) ** 1.5 * v * 0.35, 0.01, 0.05)


def rim(v):
    t = ts(0.06)
    return fade((np.sin(TAU * 1720 * t) + 0.7 * np.sin(TAU * 540 * t)) * np.exp(-t * 80) * v * 0.6, 0.0004, 0.01)


def shaker(v):
    t = ts(0.09)
    x = band(np.random.default_rng(8).standard_normal(len(t)), 4500, 11000)
    return fade(x * np.sin(np.pi * t / 0.09) ** 2 * v * 0.35, 0.002, 0.01)


def tom(v, f=110.0):
    t = ts(0.4)
    return fade(np.sin(TAU * (f * t + f * 0.02 * (1 - np.exp(-t * 20)))) * np.exp(-t * 8.0) * v * 0.8, 0.001, 0.05)


# ---------------------------------------------------------------- a song

class Song:
    def __init__(self, bpm, bars, seed, swing=0.0, loose=0.006, beats=4):
        self.beat = 60.0 / bpm
        self.beats = beats
        self.bars = bars
        self.swing = swing              # share of a half beat that every second eighth or sixteenth comes late
        self.loose = loose              # s a hand is off, at most
        self.r = np.random.default_rng(seed)
        self.n = int((bars * beats * self.beat + 3.5) * RATE)
        self.parts = {}
        self._cache = {}

    def s(self, beats):
        return beats * self.beat

    def at(self, bar, beat=0.0):
        b = bar * self.beats + beat
        if self.swing:
            sixteenth = round(beat * 4) % 4
            if sixteenth == 2 and self.swing_on == 8:
                b += self.swing * 0.5
            elif sixteenth % 2 == 1 and self.swing_on == 16:
                b += self.swing * 0.25
        return b * self.beat

    swing_on = 16

    def put(self, part, bar, beat, x, pan=0.0, gain=1.0, tight=False):
        if part not in self.parts:
            self.parts[part] = np.zeros((2, self.n))
        t = self.at(bar, beat) + (0.0 if tight else self.r.uniform(0, self.loose))
        i = int(max(t, 0) * RATE)
        m = min(len(x), self.n - i)
        if m <= 0:
            return
        a = (pan + 1) * np.pi / 4
        self.parts[part][0, i:i + m] += x[:m] * np.cos(a) * 1.414 * gain
        self.parts[part][1, i:i + m] += x[:m] * np.sin(a) * 1.414 * gain

    def note(self, part, how, bar, beat, midi, beats, v=0.8, pan=0.0, **kw):
        key = (how.__name__, midi, round(beats, 3), round(v, 1), tuple(sorted(kw.items())))
        if key not in self._cache:
            self._cache[key] = how(midi, self.s(beats), max(round(v, 1), 0.1), **kw)
        self.put(part, bar, beat, self._cache[key], pan, v / max(round(v, 1), 0.1))

    def hits(self, part, bar, pattern, x, step=0.25, v=1.0, pan=0.0):
        """pattern: x loud, o soft, . nothing; one sign a step."""
        for i, c in enumerate(pattern):
            if c in "xo":
                self.put(part, bar, i * step, x, pan, v * (1.0 if c == "x" else 0.45) * self.r.uniform(0.88, 1.0))

    def duck(self, part, every=1.0, depth=0.7, bars=None):
        """The part makes room for the kick."""
        p = self.parts[part]
        t = np.arange(self.n) / RATE / self.beat
        g = 1.0 - depth * np.exp(-((t % every) / every) * 5.5)
        if bars is not None:
            inside = np.zeros(self.n, bool)
            for a, b in bars:
                inside |= (t >= a * self.beats) & (t < b * self.beats)
            g = np.where(inside, g, 1.0)
        self.parts[part] = p * g

    def mix(self, levels, loud=0.17, warm=1.0):
        x = np.zeros((2, self.n))
        for k, p in self.parts.items():
            x += p * levels.get(k, 1.0)
        for c in range(2):
            x[c] = band(x[c], 32, 14500)
        rms = np.sqrt(np.mean(x[:, RATE * 4: -RATE * 4] ** 2))
        x = np.tanh(x * loud / rms * warm) / warm
        x *= min(0.93 / np.abs(x).max(), 1.6)
        t = np.arange(self.n) / RATE
        x *= np.clip((t[-1] - t) / 3.0, 0, 1)
        return x


MINOR, MAJOR, DORIAN = [0, 2, 3, 5, 7, 8, 10], [0, 2, 4, 5, 7, 9, 11], [0, 2, 3, 5, 7, 9, 10]
PENTA_MINOR, PENTA_MAJOR = [0, 3, 5, 7, 10], [0, 2, 4, 7, 9]


def tune(song, root, scale, chords, low, high, rhythm, seed):
    """A melody over chords: [[(beat, beats, midi)] a bar]. rhythm: a few bars of [(beat, beats)] it goes through, so that it repeats
    itself as people do. Long notes and downbeats sit on the chord, the rest walks along the scale and turns back at the ends."""
    r = np.random.default_rng(seed)
    pool = [m for m in range(low, high + 1) if (m - root) % 12 in scale]
    at = len(pool) // 2
    out = []
    shapes = [[int(r.choice([-2, -1, -1, 1, 1, 2])) for _ in range(12)] for _ in rhythm]
    for b, chord in enumerate(chords):
        k = b % len(rhythm)
        tones = {c % 12 for c in chord}
        bar = []
        for i, (beat, beats) in enumerate(rhythm[k]):
            at += shapes[k][i % 12]
            if at < 1 or at > len(pool) - 2:
                at = int(np.clip(at, 1, len(pool) - 2)) + (1 if at < 1 else -1)
            if beats >= 0.75 or beat == 0:
                near = [j for j in range(len(pool)) if pool[j] % 12 in tones]
                if near:
                    at = min(near, key=lambda j: abs(j - at))
            bar.append((beat, beats, pool[at]))
        out.append(bar)
    return out


def play_tune(song, part, how, first_bar, bars, v=0.8, pan=0.0, **kw):
    for b, bar in enumerate(bars):
        for beat, beats, m in bar:
            song.note(part, how, first_bar + b, beat, m, beats * 0.93, v * song.r.uniform(0.85, 1.0), pan, **kw)


def crackle(song, v):
    x = np.zeros(song.n)
    k = song.r.integers(0, song.n, int(song.n / RATE * 9))
    x[k] = song.r.uniform(-1, 1, len(k)) ** 3
    song.parts["dust"] = np.array([band(x, 700, 7000), band(np.roll(x, 40), 700, 7000)]) * 6 * v + band(song.r.standard_normal(song.n), 300, 4000) * 0.006 * v


# ---------------------------------------------------------------- SLACKWATER 88.7: slow beats, dusty keys

def low_tide():
    s = Song(82, 32, 11, swing=0.32, loose=0.012)
    ch = [[50, 60, 64, 65, 69], [43, 59, 62, 65, 69], [48, 59, 62, 64, 67], [45, 60, 64, 67, 71]]     # Dm9 G13 Cmaj9 Am9
    for b in range(32):
        c = ch[b % 4]
        for i, m in enumerate(c[1:]):
            s.note("keys", keys, b, 0, m, 1.6, 0.6, (i - 1.5) * 0.2)
            s.note("keys", keys, b, 2.5, m, 1.1, 0.42, (i - 1.5) * 0.2)
        if b >= 4:
            quiet = 16 <= b < 20
            if not quiet:
                s.hits("drums", b, "x..o..x...x....." if b % 2 == 0 else "x..o..x..x....o.", kick(0.95, 120, 46, 0.3, 0.15))
                s.hits("drums", b, "....x.......x..o" if b % 4 != 3 else "....x.......x.oo", snare(0.75, 175, 0.2, 0.9, 5200))
            s.hits("drums", b, "x.o.x.oox.o.x.o.", hat(0.4, 0.04, 5500), pan=0.25)
            for beat, n, d in [(0, 0, 1.4), (1.75, 0, 0.5), (2.5, 7, 0.9), (3.5, 12, 0.4)]:
                s.note("bass", sub, b, beat, c[0] - 12 + n, d, 0.8)
    mel = tune(s, 60, MAJOR, ch * 2, 69, 86, [[(0.5, 0.5), (1, 0.5), (1.5, 1.5)], [(0, 0.5), (0.75, 0.75), (2.5, 1.0)], [(0.5, 0.5), (1, 0.5), (1.5, 0.5), (2, 1.5)], [(1, 2.0)]], 5)
    for at in (8, 20):
        play_tune(s, "bell", keys, at, mel, 0.5, -0.3)
    for b in range(16, 28):
        for m in ch[b % 4][2:4]:
            s.note("ooh", choir, b, 0, m, 3.6, 0.5, 0.3)
    s.parts["keys"] = room(s.parts["keys"], 1.1, 0.25)
    s.parts["bell"] = echo(room(s.parts["bell"], 1.6, 0.3), s.s(0.75), 0.5, 0.4)
    crackle(s, 0.8)
    for k in ("keys", "bell"):
        s.parts[k] = np.array([band(c, 120, 3800) for c in s.parts[k]])
    return s.mix({"keys": 0.75, "drums": 0.95, "bass": 0.6, "bell": 0.7, "ooh": 0.5})


def dry_socks():
    s = Song(74, 28, 21, swing=0.36, loose=0.014)
    ch = [[41, 60, 63, 65, 68], [46, 61, 65, 68, 72], [39, 58, 62, 65, 67], [44, 60, 63, 67, 72], [37, 60, 63, 65, 68], [43, 58, 61, 65, 67], [36, 58, 64, 67, 70], [36, 58, 64, 68, 70]]
    for b in range(28):
        c = ch[b % 8]
        for i, m in enumerate(c[1:]):
            for beat, d in [(0, 0.9), (1.5, 0.4), (2.25, 1.6)]:
                s.note("gtr", pluck, b, beat + i * 0.03, m, d, 0.55, (i - 1.5) * 0.25, bright=0.2, damp=0.992)
        if b >= 2 and not 14 <= b < 16:
            s.hits("drums", b, "x.....xo..x.....", kick(0.95, 110, 44, 0.34, 0.1))
            s.hits("drums", b, "....x..o....x...", snare(0.7, 160, 0.22, 0.8, 4200))
            s.hits("drums", b, "x.x.x.xxx.x.x.x.", shaker(0.5), pan=-0.3)
        if b >= 2:
            for beat, m, d in [(0, c[0], 1.3), (1.5, c[0], 0.4), (2.5, c[0] + 12, 0.4), (3, c[0] + 7, 0.8)]:
                s.note("bass", upright, b, beat, m, d, 0.9)
    mel = tune(s, 65, MINOR, ch, 65, 82, [[(0, 1.5), (1.5, 0.5), (2, 1.0)], [(0.5, 0.5), (1, 0.5), (1.5, 1.5)], [(0, 1.0), (1.25, 0.25), (1.5, 0.5), (2.5, 1.0)], [(0, 2.5)]], 8)
    play_tune(s, "horn", horn, 4, mel, 0.7, 0.15)
    play_tune(s, "horn", horn, 16, mel, 0.75, 0.15)
    s.parts["horn"] = echo(room(s.parts["horn"], 1.8, 0.4), s.s(0.75), 0.4, 0.3)
    s.parts["gtr"] = room(s.parts["gtr"], 0.9, 0.2)
    crackle(s, 1.0)
    return s.mix({"gtr": 0.9, "drums": 0.9, "bass": 0.95, "horn": 0.75})


# ---------------------------------------------------------------- KNOT 94.1: guitars, too loud, in a garage

def crunch(song, part, notes, drive=9.0, dark=3600.0, pan=0.0):
    """notes: [(bar, beat, [midi], beats, muted)], strummed, then through an amplifier and a box with a speaker in it."""
    raw = np.zeros(song.n)
    for bar, beat, ms, d, mute in notes:
        for i, m in enumerate(ms):
            x = pluck(m, song.s(d) if not mute else 0.07, 0.8, 0.7 if not mute else 0.25, 0.9992 if not mute else 0.97, seed=int(pan * 100) + 200)
            t0 = int((song.at(bar, beat) + i * 0.005 + song.r.uniform(0, 0.005)) * RATE)
            n = min(len(x), song.n - t0)
            raw[t0:t0 + n] += x[:n]
    raw = band(raw, 90, 6000)
    x = np.tanh(raw * drive)
    x = band(x, 95, dark, 0.18)
    x += 0.5 * band(x, 700, 2300)
    a = (pan + 1) * np.pi / 4
    add = np.array([x * np.cos(a), x * np.sin(a)]) * 0.5
    song.parts[part] = song.parts.get(part, 0) + add


def rock_drums(s, b, fill, half=False, wild=False):
    if fill:
        s.hits("drums", b, "x...x...x.......", kick(1.0, 160, 52, 0.24, 0.5))
        s.hits("drums", b, "....x...xoxxxxxx", snare(0.95, 200, 0.24, 1.1))
        s.hits("drums", b, "..........x.x...", tom(0.8, 120), pan=-0.3)
        return
    if half:
        s.hits("drums", b, "x.......x.x.....", kick(1.0, 160, 52, 0.24, 0.5))
        s.hits("drums", b, "........x.......", snare(1.0, 190, 0.3, 1.1))
    else:
        s.hits("drums", b, "x.....x.x.x....." if b % 2 else "x.....x.x.......", kick(1.0, 160, 52, 0.24, 0.5))
        s.hits("drums", b, "....x.......x...", snare(1.0, 195, 0.25, 1.1))
    s.hits("drums", b, "x.x.x.x.x.x.x.x.", hat(0.55 if not wild else 0.75, 0.05 if not wild else 0.22, 5000), pan=0.3)
    if b % 4 == 0:
        s.put("drums", b, 0, ride(1.6), -0.3)


def wet_cement():
    s = Song(112, 48, 31, loose=0.007)
    fifth = lambda m: [m, m + 7, m + 12]
    verse, chorus = [40, 43, 45, 48], [36, 43, 38, 40]           # E G A C / C G D E
    quiet = [(b, "v") for b in range(0, 12)] + [(b, "v") for b in range(20, 28)] + [(b, "q") for b in range(36, 40)]
    loud = list(range(12, 20)) + list(range(28, 36)) + list(range(40, 48))
    clean, chug = [], []
    for b, _ in quiet:
        m = verse[b % 4]
        for i, k in enumerate([0, 7, 12, 15 if m == 40 else 16, 12, 7, 12, 7]):
            s.note("clean", pluck, b, i * 0.5, m + k + 12, 0.8, 0.6, -0.25, bright=0.6, damp=0.997)
    for pan in (-0.75, 0.75):
        notes = []
        for b in loud:
            m = chorus[b % 4]
            notes += [(b, 0, fifth(m), 1.4, False), (b, 1.5, fifth(m), 0.45, False), (b, 2, fifth(m), 0.9, False), (b, 3, fifth(m), 0.45, False), (b, 3.5, fifth(m + (2 if b % 4 != 3 else 0)), 0.45, False)]
        for b in range(8, 12):
            m = verse[b % 4]
            notes += [(b, i * 0.5, fifth(m), 0.5, i not in (0, 5)) for i in range(8)]
        crunch(s, "dirt", notes, 10.0, 3400.0, pan)
    for b in range(4, 48):
        on = b in loud
        m = (chorus if on else verse)[b % 4]
        if 36 <= b < 38:
            continue
        for i in range(8):
            s.note("bass", bass, b, i * 0.5, m - (0 if m < 43 else 12), 0.48, 0.85, cut=900.0, decay=1.0, drive=2.2)
        rock_drums(s, b, b in (11, 19, 27, 39), False, on)
    ch = [[m, m + 7, m + 16 if m != 40 else m + 15] for m in chorus]
    mel = tune(s, 64, PENTA_MINOR, ch * 2, 64, 79, [[(0, 1.0), (1, 0.5), (1.5, 1.5), (3, 1.0)], [(0, 0.5), (0.5, 1.5), (2.5, 1.0)], [(0, 1.0), (1, 1.0), (2, 0.5), (2.5, 1.5)], [(0, 3.0)]], 3)
    for at in (12, 28, 40):
        play_tune(s, "lead", lead, at, mel, 0.75, 0.1, cut=2600.0, vib=0.5)
    s.parts["lead"] = np.array([np.tanh(c * 3) * 0.4 for c in s.parts["lead"]])
    s.parts["lead"] = echo(room(s.parts["lead"], 1.4, 0.3), s.s(0.75), 0.4, 0.3)
    s.parts["clean"] = room(s.parts["clean"], 1.6, 0.4)
    s.parts["drums"] = room(s.parts["drums"], 0.7, 0.22)
    return s.mix({"clean": 0.9, "dirt": 0.85, "bass": 0.6, "drums": 0.95, "lead": 0.6}, 0.2, 1.2)


def rent_is_due():
    s = Song(168, 64, 37, loose=0.005)
    a, c = [45, 45, 41, 43], [48, 43, 45, 41]                    # A A F G / C G Am F
    for pan in (-0.75, 0.75):
        notes = []
        for b in range(4 if pan > 0 else 0, 64):
            if 40 <= b < 44:
                continue
            part = c if 16 <= b < 32 or 44 <= b < 60 else a
            m = part[b % 4]
            for i in range(8):
                notes.append((b, i * 0.5, [m, m + 7, m + 12], 0.48, part is a and i % 4 not in (0, 3)))
        crunch(s, "dirt", notes, 7.0, 4200.0, pan)
    for b in range(4, 64):
        big = 16 <= b < 32 or 44 <= b < 60
        m = (c if big else a)[b % 4]
        for i in range(8):
            s.note("bass", bass, b, i * 0.5, m - 12 + (0 if i != 7 else 2), 0.45, 0.85, cut=1200.0, decay=1.0, drive=1.8)
        if b % 8 == 7:
            rock_drums(s, b, True)
        else:
            s.hits("drums", b, "x.......x.x.....", kick(1.0, 160, 54, 0.2, 0.5))
            s.hits("drums", b, "....x.......x...", snare(1.0, 210, 0.2, 1.1))
            s.hits("drums", b, "x...x...x...x..." if big else "x.x.x.x.x.x.x.x.", hat(0.7, 0.2 if big else 0.04, 5000), pan=0.3)
    ch = [[m, m + 4 if m != 45 else m + 3, m + 7] for m in c]
    mel = tune(s, 60, PENTA_MAJOR, ch * 2, 67, 84, [[(0, 1.5), (1.5, 0.5), (2, 1.0), (3, 1.0)], [(0, 1.0), (1, 1.0), (2, 2.0)], [(0, 0.5), (0.5, 0.5), (1, 1.0), (2, 1.0), (3, 1.0)], [(0, 3.5)]], 12)
    for at in (16, 24, 44, 52):
        play_tune(s, "lead", organ, at, mel, 0.8, -0.1)
    s.parts["drums"] = room(s.parts["drums"], 0.5, 0.18)
    s.parts["lead"] = room(s.parts["lead"], 0.9, 0.25)
    return s.mix({"dirt": 0.8, "bass": 0.6, "drums": 0.95, "lead": 0.7}, 0.2, 1.2)


# ---------------------------------------------------------------- COLD STORAGE 99.3: four on the floor

def loading_bay():
    s = Song(126, 56, 41, loose=0.002)
    line = [0, 0, 12, 0, 3, 0, 10, 12, 0, 0, 15, 0, 7, 10, 0, 12]
    for b in range(56):
        full = 8 <= b < 28 or 36 <= b < 52
        if b >= 4 and not 28 <= b < 36:
            s.hits("kick", b, "x...x...x...x...", kick(1.0, 170, 47, 0.3, 0.3))
        if full:
            s.hits("drums", b, "....x.......x...", clap(0.8))
        if b >= 2:
            s.hits("drums", b, "..x...x...x...x.", hat(0.7, 0.13, 6000), pan=0.2)
        if b >= 8:
            s.hits("drums", b, "xooxxooxxooxxoox", hat(0.3, 0.03, 7500), pan=-0.25)
        if b % 8 == 7 and full:
            s.hits("drums", b, "............x.xx", snare(0.5, 220, 0.12))
        up = (b % 28) / 28.0
        cut = 350.0 + 2600.0 * up ** 1.6
        key = 33 + [0, 0, 0, 0, -4, -4, -2, -2][(b // 2) % 8]
        for i, n in enumerate(line):
            if (i + b) % 7 == 3:
                continue
            s.note("acid", acid, b, i * 0.25, key + 12 + n, 0.22, 0.8 if i % 4 else 0.95, 0.1, cut=round(cut, -1))
        if b >= 8:
            for i in range(4):
                s.note("bass", sub, b, i + 0.5, key + (12 if key < 31 else 0), 0.35, 0.8)
        if 16 <= b < 52 and b % 2 == 0:
            for m in (57, 60, 64, 67):
                s.note("stab", stab, b, 0.75, m + key - 33, 0.3, 0.6)
                s.note("stab", stab, b, 2.5, m + key - 33, 0.3, 0.45)
        if 24 <= b < 40 and b % 4 == 0:
            for m in (45, 57, 60, 64):
                s.note("pad", pad, b, 0, m + key - 33, 15.0, 0.7, cut=900.0, slow=1.5)
    s.parts["stab"] = echo(room(s.parts["stab"], 2.2, 0.5), s.s(0.75), 0.6, 0.6)
    s.duck("acid", 1.0, 0.45, [(4, 28), (36, 56)])
    s.duck("pad", 1.0, 0.8, [(24, 28), (36, 40)])
    return s.mix({"kick": 1.0, "drums": 0.75, "acid": 0.5, "bass": 0.7, "stab": 0.6, "pad": 0.7}, 0.2, 1.1)


def night_shift():
    s = Song(122, 56, 43, swing=0.18, loose=0.003)
    ch = [[45, 60, 64, 67, 71], [41, 60, 64, 67, 69], [38, 60, 62, 65, 69], [40, 59, 62, 67, 71]]     # Am9 Fmaj7 Dm7 Em7
    for b in range(56):
        c = ch[(b // 2) % 4]
        rest = 28 <= b < 34
        if b >= 4 and not rest:
            s.hits("kick", b, "x...x...x...x...", kick(1.0, 150, 49, 0.28, 0.25))
        if b >= 8 and not rest:
            s.hits("drums", b, "....x.......x...", clap(0.75))
        s.hits("drums", b, "..x...x...x...x.", hat(0.6, 0.11, 6000), pan=0.15)
        s.hits("drums", b, "x.oxo.x.oxo.x.ox", shaker(0.6), pan=-0.3)
        for i, m in enumerate(c[1:]):
            for beat, v in [(0.0, 0.6), (0.75, 0.45), (1.5, 0.6), (2.75, 0.5), (3.5, 0.4)]:
                s.note("organ", keys, b, beat, m, 0.3, v, (i - 1.5) * 0.2)
        if b >= 8:
            for beat, n, d in [(0.5, 0, 0.3), (1.25, 0, 0.2), (1.75, 12, 0.2), (2.5, 0, 0.3), (3.25, 7, 0.2), (3.75, 10, 0.2)]:
                s.note("bass", bass, b, beat, c[0] - 12 if c[0] >= 45 else c[0], d, 0.9, cut=600.0, decay=3.0) if n == 0 else \
                    s.note("bass", bass, b, beat, (c[0] - 12 if c[0] >= 45 else c[0]) + n, d, 0.7, cut=600.0, decay=3.0)
        if b >= 16 and b % 2 == 0:
            for m in c[1:4]:
                s.note("pad", pad, b, 0, m + 12, 7.5, 0.55, cut=1600.0, slow=0.8)
    mel = tune(s, 69, PENTA_MINOR, [ch[(b // 2) % 4] for b in range(8)], 69, 88, [[(0, 0.75), (0.75, 0.75), (1.5, 1.0)], [(0.5, 0.25), (0.75, 0.75), (2, 1.5)]], 17)
    for at in (16, 34, 42):
        play_tune(s, "ooh", choir, at, [[(b, max(d, 0.5), m - 12) for b, d, m in bar] for bar in mel], 0.9, 0.0)
        play_tune(s, "bell", stab, at, mel, 0.45, 0.35, cut=3000.0)
    s.parts["bell"] = echo(s.parts["bell"], s.s(0.75), 0.55, 0.6)
    s.parts["ooh"] = echo(room(s.parts["ooh"], 1.8, 0.4), s.s(0.5), 0.4, 0.25)
    s.parts["organ"] = room(s.parts["organ"], 0.8, 0.2)
    s.duck("pad", 1.0, 0.8, [(4, 28), (34, 56)])
    s.duck("organ", 1.0, 0.35, [(4, 28), (34, 56)])
    return s.mix({"kick": 1.0, "drums": 0.7, "organ": 0.6, "bass": 0.75, "pad": 0.6, "ooh": 0.6, "bell": 0.45}, 0.19, 1.1)


# ---------------------------------------------------------------- LANTERN 91.5: a trio, after midnight

def walking(s, r, chords, first, bars, how=upright, v=0.85):
    """Four to the bar: root, two tones on the way, and a step into the next root."""
    for b in range(bars):
        c, n = chords[b % len(chords)], chords[(b + 1) % len(chords)]
        root, to = c[0], n[0]
        tones = [root + ((m - root) % 12) for m in c[1:]]
        way = [root, int(r.choice(tones)), int(r.choice(tones)), to + int(r.choice([-1, 1, 2]))]
        for i, m in enumerate(way):
            while m > 52:
                m -= 12
            s.note("bass", how, first + b, i, m, 0.92, v * r.uniform(0.85, 1.0))
            if r.random() < 0.12:
                s.note("bass", how, first + b, i + 0.5, m, 0.3, 0.5)


def last_ferry():
    s = Song(132, 64, 51, swing=0.33, loose=0.012)
    s.swing_on = 8
    r = np.random.default_rng(51)
    A = [[38, 60, 65, 69, 64], [43, 59, 65, 69, 64], [36, 59, 64, 67, 62], [45, 61, 64, 67, 70], [38, 60, 65, 69, 64], [43, 59, 65, 68, 63], [36, 59, 64, 67, 62], [36, 59, 64, 67, 62]]
    B = [[43, 58, 65, 69, 62], [36, 58, 64, 69, 62], [41, 57, 64, 67, 60], [41, 57, 64, 67, 60], [45, 60, 66, 67, 64], [38, 60, 66, 69, 64], [43, 59, 65, 69, 62], [43, 59, 63, 68, 65]]
    form = A + A + B + A
    for b in range(64):
        c = form[b % 32]
        s.hits("drums", b, "x...x.x.x...x.x.", ride(0.75), pan=0.3)
        s.hits("drums", b, "....x.......x...", hat(0.5, 0.05, 6000), pan=-0.2)
        s.hits("drums", b, "x...x...x...x...", brush(0.8), pan=-0.1)
        s.hits("drums", b, "x.......o.......", kick(0.35, 90, 50, 0.22, 0.0))
        if r.random() < 0.3:
            s.put("drums", b, float(r.choice([1.5, 2.5, 3.5])), snare(0.25, 200, 0.14, 0.8), 0.0)
        for beat, d in [[(0, 0.4), (1.5, 0.4)], [(0.5, 0.3), (2, 1.5)], [(1.5, 1.4)], [(0, 1.0), (2.5, 0.4)]][int(r.integers(0, 4))]:
            for i, m in enumerate(c[1:]):
                s.note("comp", keys, b, beat, m, d, 0.42 if b >= 8 else 0.5, -0.3 + i * 0.05)
    walking(s, r, form, 0, 64)
    rh = [[(0, 1.0), (1, 0.5), (1.5, 1.0), (2.5, 0.5), (3, 1.0)], [(0, 0.5), (0.5, 0.5), (1, 1.5), (3, 0.5), (3.5, 0.5)], [(0, 1.5), (1.5, 0.5), (2, 0.5), (2.5, 1.5)], [(0, 2.0)]]
    play_tune(s, "horn", horn, 0, tune(s, 60, MAJOR, form[:16], 62, 80, rh, 4), 0.75, 0.15)
    play_tune(s, "horn", horn, 16, tune(s, 60, MAJOR, form[16:], 62, 80, rh, 9), 0.8, 0.15)
    solo = [[(i * 0.5, 0.5) for i in range(7)], [(0, 1.0), (1, 0.5), (1.5, 0.5), (2, 0.5), (2.5, 1.0)], [(0.5, 0.5), (1, 0.5), (1.5, 0.5), (2, 1.5)], [(0, 0.5), (0.5, 1.5)]]
    play_tune(s, "solo", keys, 32, tune(s, 60, MAJOR, form[:24], 67, 88, solo, 22), 0.8, -0.05)
    play_tune(s, "horn", horn, 56, tune(s, 60, MAJOR, form[24:], 62, 80, rh, 4), 0.75, 0.15)
    for k in list(s.parts):
        s.parts[k] = room(s.parts[k], 1.0, 0.16, 7)
    return s.mix({"drums": 0.75, "comp": 0.75, "bass": 1.0, "horn": 0.75, "solo": 0.8}, 0.14, 0.8)


def lamp_in_the_window():
    s = Song(66, 28, 53, swing=0.3, loose=0.02, beats=4)
    s.swing_on = 8
    r = np.random.default_rng(53)
    ch = [[39, 58, 62, 65, 67], [36, 58, 63, 67, 70], [41, 56, 60, 63, 67], [34, 56, 62, 65, 72], [43, 58, 62, 65, 69], [36, 58, 64, 67, 73], [41, 57, 60, 63, 67], [34, 56, 62, 63, 67]]
    for b in range(28):
        c = ch[b % 8]
        s.hits("drums", b, "o.......o.......", brush(1.0, 0.7), pan=-0.1)
        s.hits("drums", b, "....x.......x...", brush(0.9, 0.16), pan=0.1)
        s.hits("drums", b, "x.....o.x.....o.", ride(0.35), pan=0.35)
        for i, m in enumerate(c[1:]):
            s.note("comp", keys, b, 0.02 * i, m, 1.9, 0.5, -0.25 + i * 0.1)
            s.note("comp", keys, b, 2.5 + 0.02 * i, m, 1.2, 0.35, -0.25 + i * 0.1)
        for beat, m, d in [(0, c[0], 1.8), (2, c[0] + 7, 1.4), (3.5, ch[(b + 1) % 8][0] + 1, 0.4)]:
            s.note("bass", upright, b, beat, m, d, 0.85)
    rh = [[(0.5, 0.5), (1, 1.0), (2, 1.5)], [(0, 1.5), (1.5, 0.5), (2, 2.0)], [(0.5, 0.5), (1, 0.5), (1.5, 0.5), (2, 1.0), (3, 1.0)], [(0, 3.0)]]
    play_tune(s, "horn", horn, 2, tune(s, 63, MAJOR, (ch[2:] + ch + ch)[:14], 63, 82, rh, 6), 0.8, 0.1)
    play_tune(s, "solo", keys, 16, tune(s, 63, MAJOR, ch, 70, 91, [[(0, 0.5), (0.5, 0.5), (1, 0.5), (1.5, 1.0), (3, 0.5)], [(0, 1.0), (1, 0.5), (1.5, 1.5)]], 14), 0.7, 0.0)
    play_tune(s, "horn", horn, 24, tune(s, 63, MAJOR, ch[:4], 63, 80, rh, 6), 0.7, 0.1)
    for k in list(s.parts):
        s.parts[k] = room(s.parts[k], 1.7, 0.25, 7)
    return s.mix({"drums": 0.7, "comp": 0.8, "bass": 0.95, "horn": 0.75, "solo": 0.8}, 0.13, 0.8)


# ---------------------------------------------------------------- TIMBER 104.5: wood and wire

def picked(s, b, c, part="gtr", v=0.65, pan=-0.2):
    """Travis picking: the thumb goes back and forth, the fingers fall in between."""
    low, fifth, hi = c[0], c[0] + 7, sorted(c[1:])[-3:]
    for i, m in enumerate([low, hi[1], fifth, hi[2], low, hi[0], fifth, hi[1]]):
        s.note(part, pluck, b, i * 0.5, m, 1.3 if i % 2 == 0 else 0.9, v * (1.0 if i % 2 == 0 else 0.8), pan, bright=0.65, damp=0.998)


def highway_nine():
    s = Song(104, 48, 61, loose=0.01)
    G, C, D, Em = [43, 59, 62, 67], [48, 60, 64, 67], [50, 62, 66, 69], [40, 59, 64, 67]
    v, c = [G, G, C, G, Em, C, D, D], [C, G, D, Em, C, G, D, G]
    form = [v[i % 8] for i in range(4)] + v + c + v + c + c + v[:4]
    for b in range(48):
        ch = form[b % len(form)]
        picked(s, b, ch)
        if b >= 4:
            s.hits("drums", b, "x.......x.....x.", kick(0.8, 120, 52, 0.2, 0.2))
            s.hits("drums", b, "....x..o....x..o", brush(1.3, 0.13))
            s.hits("drums", b, "x.x.x.x.x.x.x.x.", shaker(0.45), pan=0.35)
            root = ch[0] if ch[0] < 46 else ch[0] - 12
            for beat, n in [(0, 0), (2, 7 if root < 43 else -5)]:
                s.note("bass", upright, b, beat, root + n, 1.6, 0.85)
        big = 12 <= b < 20 or 28 <= b < 44
        if big:
            for i, up in enumerate([0, 1, 1.5, 2, 2.5, 3, 3.5]):
                for k, m in enumerate(sorted(ch[1:]) if i % 2 == 0 else sorted(ch[1:])[::-1]):
                    s.note("strum", pluck, b, up + k * 0.022, m + (12 if k == 0 else 0), 0.5, 0.42, 0.45, bright=0.8, damp=0.995)
    rh = [[(0, 1.0), (1, 0.5), (1.5, 0.5), (2, 1.5)], [(0, 0.5), (0.5, 0.5), (1, 1.0), (2.5, 1.0)], [(0, 1.5), (1.5, 0.5), (2, 1.0), (3, 0.5), (3.5, 0.5)], [(0, 3.0)]]
    for at, part in [(4, v), (12, c), (20, v), (28, c), (36, c)]:
        t = tune(s, 67, PENTA_MAJOR, part, 62, 81, rh, 2 if part is v else 7)
        play_tune(s, "fiddle", lead, at, t, 0.6 if part is v else 0.75, 0.15, cut=1900.0, vib=0.55)
    s.parts["fiddle"] = room(s.parts["fiddle"], 1.3, 0.35)
    for k in ("gtr", "strum", "drums"):
        s.parts[k] = room(s.parts[k], 0.6, 0.15)
    return s.mix({"gtr": 0.95, "strum": 0.8, "bass": 0.95, "drums": 0.7, "fiddle": 0.5}, 0.16, 0.9)


def the_mill_shut():
    s = Song(96, 40, 63, loose=0.012, beats=3)
    Am, F, C, G, E = [45, 60, 64, 69], [41, 60, 65, 69], [48, 60, 64, 67], [43, 59, 62, 67], [40, 59, 64, 68]
    form = [Am, Am, F, C, G, G, Am, Am, F, F, C, G, E, E, Am, Am]
    for b in range(40):
        ch = form[b % 16]
        hi = sorted(ch[1:])
        for i, m in enumerate([ch[0], hi[0], hi[1], hi[2], hi[1], hi[0]]):
            s.note("gtr", pluck, b, i * 0.5, m, 1.4, 0.7 if i == 0 else 0.55, -0.2, bright=0.55, damp=0.998)
        if b >= 8:
            root = ch[0] if ch[0] < 46 else ch[0] - 12
            s.note("bass", upright, b, 0, root, 2.4, 0.85)
            s.hits("drums", b, "x...........", kick(0.6, 100, 48, 0.3, 0.1))
            s.hits("drums", b, "....x...x...", brush(1.0, 0.14))
        if b >= 16:
            for m in hi[:2]:
                s.note("ooh", choir, b, 0, m, 2.9, 0.55, 0.3)
    rh = [[(0, 1.5), (1.5, 0.5), (2, 1.0)], [(0, 2.0), (2, 0.5), (2.5, 0.5)], [(0, 1.0), (1, 1.0), (2, 1.0)], [(0, 2.5)]]
    t = tune(s, 69, MINOR, form, 64, 79, rh, 15)
    play_tune(s, "mel", lead, 8, t, 0.65, 0.1, cut=1500.0, vib=0.5)
    play_tune(s, "mel", lead, 24, t, 0.7, 0.1, cut=1700.0, vib=0.5)
    s.parts["mel"] = room(s.parts["mel"], 1.8, 0.45)
    s.parts["gtr"] = room(s.parts["gtr"], 1.0, 0.2)
    return s.mix({"gtr": 1.0, "bass": 0.9, "drums": 0.7, "mel": 0.5, "ooh": 0.5}, 0.14, 0.9)


# ---------------------------------------------------------------- NIGHT CROSSING 107.7: machines from another decade

def headlights():
    s = Song(104, 48, 71, loose=0.002)
    ch = [[45, 57, 60, 64], [41, 57, 60, 65], [48, 55, 60, 64], [43, 55, 59, 62]]
    for b in range(48):
        c = ch[(b // 2) % 4]
        rest = 24 <= b < 28
        root = c[0] - 12 if c[0] > 40 else c[0]
        if b >= 2:
            for i in range(8):
                s.note("bass", bass, b, i * 0.5, root + (12 if i % 2 else 0), 0.4, 0.9, cut=850.0 + 500.0 * (b >= 12), decay=2.5)
        if b % 2 == 0:
            for i, m in enumerate(c[1:]):
                s.note("pad", pad, b, 0, m, 7.6, 0.8, (i - 1) * 0.5, cut=1500.0, slow=0.6)
        if b >= 4 and not rest:
            s.hits("drums", b, "x.......x......." if b % 4 != 3 else "x.......x.x.....", kick(1.0, 150, 48, 0.3, 0.35))
            s.hits("snare", b, "....x.......x...", snare(1.0, 170, 0.34, 1.0, 6500))
            s.hits("drums", b, "x.x.x.x.x.x.x.x.", hat(0.4, 0.04, 6500), pan=0.2)
        if b % 8 == 7 and b >= 4:
            for i, f in enumerate([190, 150, 115, 85]):
                s.put("snare", b, 2 + i * 0.5, tom(0.9, f), -0.5 + i * 0.33)
        if b >= 8:
            for i in range(16):
                s.note("arp", stab, b, i * 0.25, sorted(c[1:])[[0, 1, 2, 1][i % 4]] + (12 if i % 8 < 4 else 24), 0.15, 0.4, 0.5 if i % 2 else -0.5, cut=2600.0)
    rh = [[(0, 1.5), (1.5, 0.5), (2, 1.5)], [(0, 1.0), (1, 0.5), (1.5, 2.0)], [(0, 1.5), (1.5, 0.5), (2, 1.0), (3, 1.0)], [(0, 3.5)]]
    t = tune(s, 69, MINOR, [ch[(b // 2) % 4] for b in range(8)], 69, 86, rh, 19)
    for at in (12, 28, 36):
        play_tune(s, "lead", lead, at, t, 0.75, 0.0, cut=3000.0, vib=0.4)
    s.parts["snare"] = room(s.parts["snare"], 1.1, 0.55, 3, 6000.0)
    s.parts["lead"] = echo(room(s.parts["lead"], 1.5, 0.3), s.s(0.75), 0.45, 0.4)
    s.parts["arp"] = echo(s.parts["arp"], s.s(0.75), 0.45, 0.35)
    return s.mix({"bass": 0.75, "pad": 0.75, "drums": 0.9, "snare": 0.7, "arp": 0.4, "lead": 0.6}, 0.18, 1.1)


def rain_on_chrome():
    s = Song(88, 40, 73, loose=0.002)
    ch = [[40, 59, 64, 67], [36, 60, 64, 67], [43, 59, 62, 67], [38, 57, 62, 66]]
    for b in range(40):
        c = ch[b % 4]
        for i, m in enumerate(c[1:]):
            s.note("pad", pad, b, 0, m, 3.9, 0.8, (i - 1) * 0.5, cut=1100.0 + 25.0 * b, slow=0.5)
        if b >= 4:
            for beat, d in [(0, 0.7), (0.75, 0.7), (1.5, 0.9), (2.5, 0.4), (3, 0.4), (3.5, 0.4)]:
                s.note("bass", bass, b, beat, c[0] - (12 if c[0] > 38 else 0), d, 0.9, cut=700.0, decay=1.2)
        if b >= 8 and not 24 <= b < 26:
            s.hits("drums", b, "x.....x...x.....", kick(1.0, 140, 46, 0.34, 0.3))
            s.hits("snare", b, "....x.......x...", snare(1.0, 165, 0.36, 1.0, 6000))
            s.hits("drums", b, "x.xxx.xxx.xxx.xx", hat(0.35, 0.03, 7000), pan=0.25)
        for i in range(8):
            s.note("arp", keys, b, i * 0.5, sorted(c[1:])[[0, 2, 1, 2][i % 4]] + 12, 0.45, 0.45, 0.4 if i % 2 else -0.4)
    rh = [[(0, 2.0), (2, 1.0), (3, 1.0)], [(0, 3.0), (3, 1.0)], [(0, 1.0), (1, 1.0), (2, 2.0)], [(0, 3.5)]]
    t = tune(s, 64, MINOR, ch * 2, 64, 83, rh, 27)
    for at in (12, 28):
        play_tune(s, "lead", lead, at, t, 0.7, 0.0, cut=2200.0, vib=0.45)
    s.parts["snare"] = room(s.parts["snare"], 1.3, 0.6, 3, 5500.0)
    s.parts["arp"] = echo(s.parts["arp"], s.s(0.75), 0.5, 0.5)
    s.parts["lead"] = echo(room(s.parts["lead"], 1.8, 0.35), s.s(0.75), 0.45, 0.4)
    return s.mix({"bass": 0.75, "pad": 0.8, "drums": 0.9, "snare": 0.65, "arp": 0.55, "lead": 0.55}, 0.17, 1.1)


# ---------------------------------------------------------------- KCAS 90.3: what runs under the news

def desk():
    s = Song(96, 24, 81, loose=0.003)
    ch = [[38, 57, 62, 65], [34, 58, 62, 65], [41, 57, 60, 65], [36, 55, 60, 64]]
    for b in range(24):
        c = ch[b % 4]
        for i in range(8):
            s.note("arp", pluck, b, i * 0.5, sorted(c[1:])[[0, 1, 2, 1][i % 4]] + 12, 0.4, 0.5, 0.3 if i % 2 else -0.3, bright=0.4, damp=0.99)
        for m in c[1:]:
            s.note("pad", pad, b, 0, m, 3.9, 0.5, 0.0, cut=900.0, slow=0.4)
        s.note("bass", sub, b, 0, c[0], 1.4, 0.7)
        s.note("bass", sub, b, 2.5, c[0], 1.2, 0.6)
        if b >= 2:
            s.hits("drums", b, "x.......x.......", kick(0.6, 110, 50, 0.22, 0.1))
            s.hits("drums", b, "....x.......x...", rim(0.6), pan=0.2)
            s.hits("drums", b, "x.o.x.o.x.o.x.o.", shaker(0.4), pan=-0.3)
    return s.mix({"arp": 0.9, "pad": 0.6, "bass": 0.7, "drums": 0.7}, 0.08, 0.9)


SONGS = {f.__name__: f for f in [low_tide, dry_socks, wet_cement, rent_is_due, loading_bay, night_shift, last_ferry, lamp_in_the_window,
                                 highway_nine, the_mill_shut, headlights, rain_on_chrome, desk]}


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    for name in sys.argv[1:] or SONGS:
        x = SONGS[name]()
        pcm = (np.clip(x.T, -1, 1) * 32700).astype("<i2").tobytes()
        subprocess.run(["ffmpeg", "-v", "error", "-y", "-f", "s16le", "-ar", str(RATE), "-ac", "2", "-i", "-", "-c:a", "libvorbis", "-q:a", "2",
                        "-map_metadata", "-1", str(OUT / f"{name}.ogg")], input=pcm, check=True)
        print("%-20s %5.1f s  rms %.3f  peak %.2f" % (name, x.shape[1] / RATE, float(np.sqrt(np.mean(x ** 2))), float(np.abs(x).max())))


if __name__ == "__main__":
    main()
