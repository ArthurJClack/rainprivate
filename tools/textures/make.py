"""Paints the tiling material textures in code, so everything is ours: assets/materials/<id>_c.png (color, height in
alpha) and <id>_n.png (normal x, normal y, roughness, occlusion).

    python tools/textures/make.py             all of them
    python tools/textures/make.py brick sand  just these

512 px cover 2 m: the 256 px/m of the world's density class. Needs numpy and Pillow. To use a photo or a scan instead,
put files with the same names and channels in place and drop the id from RECIPES. Colors of tintable materials (walls)
are near white: the building's own color multiplies them.
"""
import os
import sys

import numpy as np
from PIL import Image, ImageDraw

N = 512
METERS = 2.0
OUT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "..", "assets", "materials"))
V, U = np.mgrid[0:N, 0:N] / N          # v runs down


def rng(name):
    return np.random.default_rng(sum(ord(c) * 131 ** i for i, c in enumerate(name)) % 2**32)


def noise(r, lo, hi, slope=1.0, sx=1.0, sy=1.0):
    """Tiling noise between two scales, in features per tile. 0..1 with an even spread. sx, sy > 1 stretch it."""
    f = np.fft.fft2(r.standard_normal((N, N)))
    k = np.fft.fftfreq(N) * N
    q = np.hypot(k[None, :] * sx, k[:, None] * sy)
    band = np.where((q >= lo) & (q <= hi), np.maximum(q, 1e-6) ** -slope, 0.0)
    x = np.real(np.fft.ifft2(f * band))
    order = np.empty(N * N)
    order[np.argsort(x, axis=None)] = np.linspace(0, 1, N * N)
    return order.reshape(N, N)


def smooth(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def blur(x, px):
    k = np.fft.fftfreq(N) * N
    g = np.exp(-2 * (np.pi * px / N) ** 2 * (k[None, :] ** 2 + k[:, None] ** 2))
    return np.real(np.fft.ifft2(np.fft.fft2(x) * g))


def cells(r, count):
    """Tiling Voronoi: distance to the nearest point, to the second nearest, and which point. In tiles."""
    side = int(np.sqrt(count))
    gx, gy = np.meshgrid(np.arange(side), np.arange(side))
    px = (gx + r.random((side, side)) * 0.95) / side
    py = (gy + r.random((side, side)) * 0.95) / side
    cx, cy = (U * side).astype(int), (V * side).astype(int)
    d1 = np.full((N, N), 9.0)
    d2 = d1.copy()
    who = np.zeros((N, N), int)
    for oy in (-1, 0, 1):
        for ox in (-1, 0, 1):
            ix, iy = cx + ox, cy + oy
            wx, wy = ix % side, iy % side
            d = np.hypot(px[wy, wx] + (ix - wx) / side - U, py[wy, wx] + (iy - wy) / side - V)
            closer = d < d1
            d2 = np.where(closer, d1, np.minimum(d2, d))
            who = np.where(closer, wy * side + wx, who)
            d1 = np.where(closer, d, d1)
    return d1, d2, who


def pick(r, who, n=4096):
    return r.random(n)[who]


def strokes(r, count, length, width, spread, direction=None):
    """Blades, needles, twigs: a height image and a random value per stroke, wrapped at the edges."""
    h = Image.new("F", (N, N), 0.0)
    tone = Image.new("F", (N, N), 0.5)
    dh, dt = ImageDraw.Draw(h), ImageDraw.Draw(tone)
    for i in range(count):
        a = r.random() * 2 * np.pi if direction is None else direction + r.normal() * spread
        n = length * (0.6 + 0.8 * r.random())
        x, y = r.random(2) * N
        bend = r.normal() * 0.4
        mid = (x + np.cos(a) * n * 0.5, y + np.sin(a) * n * 0.5)
        end = (mid[0] + np.cos(a + bend) * n * 0.5, mid[1] + np.sin(a + bend) * n * 0.5)
        top, t = 0.25 + 0.75 * i / count, r.random()
        for ox in (-N, 0, N):
            for oy in (-N, 0, N):
                if -n < x + ox < N + n and -n < y + oy < N + n:
                    line = [(x + ox, y + oy), (mid[0] + ox, mid[1] + oy), (end[0] + ox, end[1] + oy)]
                    dh.line(line, fill=float(top), width=width)
                    dt.line(line, fill=float(t), width=width)
    return np.array(h), np.array(tone)


def rgb(*c):
    return np.array(c, float) / 255.0


def mix(a, b, t):
    return a + (b - a) * np.asarray(t)[..., None]


def flat(c):
    return np.ones((N, N, 1)) * c


# Each recipe returns color (sRGB), height 0..1, how deep that height is in mm, roughness.
def brick(r):
    rows, cols = 24, 8
    y = V * rows
    x = U * cols + 0.5 * (np.floor(y) % 2)
    x, y = x + (noise(r, 4, 24) - 0.5) * 0.03, y + (noise(r, 4, 24) - 0.5) * 0.10
    who = (np.floor(y).astype(int) % rows) * cols + np.floor(x).astype(int) % cols
    fx, fy = x - np.floor(x), y - np.floor(y)
    edge = np.minimum(np.minimum(fx, 1 - fx) * 250, np.minimum(fy, 1 - fy) * 83)   # mm to the brick's edge
    edge += (noise(r, 20, 120, 0.7) - 0.5) * 3.0
    body = smooth(4.0, 7.5, edge)
    tone, fine, pit = pick(r, who), noise(r, 30, 256, 0.5), noise(r, 60, 256, 0.2)
    c = flat(rgb(214, 208, 204)) * (0.70 + 0.42 * tone + 0.20 * (fine - 0.5))[..., None]
    c = mix(c, c * rgb(150, 140, 140), (pick(r, who + 300) > 0.86) * 0.75)               # a few burnt ones
    c = mix(c, flat(rgb(236, 232, 226)), smooth(0.82, 1.0, noise(r, 2, 20)) * 0.35)      # lime bloom
    mortar = flat(rgb(168, 163, 152)) * (0.8 + 0.35 * fine)[..., None]
    h = body * (0.72 + 0.14 * tone + 0.10 * fine - 0.35 * smooth(0.93, 1.0, pit)) + (1 - body) * 0.25 * fine
    return mix(mortar, c, body), h, 7.0, 0.88 + 0.1 * (1 - body) - 0.08 * tone


def siding(r):
    boards = 12
    y = V * boards
    who = np.floor(y).astype(int) % boards
    f = 1.0 - (y - np.floor(y))                       # 0 at the bottom lip, 1 where it goes under the next
    lip = smooth(0.0, 0.05, f)
    grain = noise(r, 6, 256, 0.6, sx=22.0)
    peel = smooth(0.80, 0.90, noise(r, 5, 90, 0.9, sx=2.5) * 0.8 + 0.2 * grain)
    c = flat(rgb(232, 230, 225)) * (0.88 + 0.10 * pick(r, who) + 0.10 * (grain - 0.5))[..., None]
    c = mix(c, flat(rgb(150, 138, 122)) * (0.7 + 0.5 * grain)[..., None], peel * 0.85)
    c *= (0.45 + 0.55 * lip * smooth(1.0, 0.86, f) + 0.0)[..., None]
    joint = np.minimum.reduce([np.abs(U - x) for x in (0.0, 1.0)])
    c *= (1 - 0.5 * (joint < 0.002) * (who % 3 == 0))[..., None]
    h = lip * (1.0 - 0.62 * f) + 0.05 * grain - 0.06 * peel
    return c, h, 14.0, 0.72 + 0.2 * peel + 0.08 * grain


def concrete(r):
    big, mid, fine = noise(r, 1, 6), noise(r, 6, 40), noise(r, 40, 256, 0.4)
    d1, _, who = cells(r, 900)
    hole = smooth(0.006, 0.003, d1) * (pick(r, who) > 0.88)
    streak = noise(r, 3, 60, 0.8, sy=9.0)
    c = flat(rgb(206, 203, 196)) * (0.80 + 0.14 * big + 0.10 * mid + 0.10 * fine)[..., None]
    c = mix(c, flat(rgb(140, 136, 126)), smooth(0.7, 1.0, streak) * 0.35)
    crack = smooth(0.012, 0.0, np.abs(noise(r, 2, 14, 1.6) - 0.5)) * smooth(0.5, 0.7, noise(r, 1, 4))
    c *= (1 - 0.55 * hole - 0.4 * crack)[..., None]
    return c, 0.75 + 0.12 * mid + 0.10 * fine - 0.6 * hole - 0.5 * crack, 3.0, 0.86 + 0.08 * fine - 0.08 * big


def metal(r):
    wave = 0.5 + 0.5 * np.cos(U * 28 * 2 * np.pi)
    sheet = np.abs(V - 0.5) * 2
    lap = smooth(0.985, 1.0, sheet)
    rust = smooth(0.93, 1.12, noise(r, 2, 60, 1.1, sy=2.5) + 0.25 * lap)
    fine = noise(r, 30, 256, 0.5)
    c = flat(rgb(222, 224, 224)) * (0.82 + 0.10 * wave + 0.08 * noise(r, 1, 10))[..., None]
    c = mix(c, mix(flat(rgb(120, 66, 36)), flat(rgb(78, 44, 30)), fine), rust * 0.9)
    c *= (1 - 0.3 * lap)[..., None]
    screw = np.zeros((N, N))
    for v in (0.04, 0.54):
        for k in range(7):
            screw = np.maximum(screw, smooth(0.0045, 0.003, np.hypot(U - (k * 4 + 2) / 28, V - v)))
    c = mix(c, flat(rgb(120, 118, 114)), screw * 0.8)
    return c, np.clip(wave * 0.9 + 0.1 * screw + 0.03 * fine * rust, 0, 1), 17.0, 0.42 + 0.5 * rust + 0.06 * fine


def logs(r):
    rows = 7
    y = V * rows
    who = np.floor(y).astype(int) % rows
    f = (y - np.floor(y)) * 2 - 1
    round_ = np.sqrt(np.clip(1 - (f / 1.02) ** 2, 0, 1))
    grain = noise(r, 5, 256, 0.6, sx=16.0)
    chink = smooth(0.90, 0.95, np.abs(f))
    check = smooth(0.94, 0.985, noise(r, 5, 80, 0.8, sx=14.0)) * (np.abs(f) < 0.7)
    c = flat(rgb(214, 202, 184)) * (0.62 + 0.25 * pick(r, who) + 0.35 * (grain - 0.3))[..., None]
    c = mix(c, flat(rgb(176, 168, 150)), chink * 0.8)
    c *= (1 - 0.65 * check)[..., None]
    return c * (0.55 + 0.45 * round_)[..., None], round_ * 0.9 + 0.08 * grain - 0.12 * check, 60.0, 0.82 + 0.12 * grain


def shingles(r):
    rows, cols = 14, 10
    y = V * rows
    x = U * cols + 0.5 * (np.floor(y) % 2)
    who = (np.floor(y).astype(int) % rows) * cols + np.floor(x).astype(int) % cols
    f, fx = y - np.floor(y), x - np.floor(x)
    f = f + (pick(r, who + 500) - 0.5) * 0.06
    gap = smooth(0.022, 0.008, np.minimum(fx, 1 - fx))
    lip = smooth(1.0, 0.955, f)
    grit, big = noise(r, 60, 256, 0.1), noise(r, 1, 8)
    c = flat(rgb(208, 206, 204)) * (0.55 + 0.42 * pick(r, who) + 0.35 * (grit - 0.5))[..., None]
    moss = smooth(0.80, 0.97, 0.65 * noise(r, 3, 40, 1.0) + 0.35 * (f * 0.8 + 0.2 * big))
    c = mix(c, flat(rgb(96, 108, 58)) * (0.6 + 0.7 * grit)[..., None], moss * 0.8)
    c *= ((1 - 0.6 * gap) * (0.5 + 0.5 * lip))[..., None]
    return c, np.clip((0.3 + 0.6 * f) * lip * (1 - 0.8 * gap) + 0.12 * grit + 0.2 * moss, 0, 1), 9.0, 0.93 + 0.05 * grit


def stucco(r):
    lump, fine, big = noise(r, 20, 110, 0.6), noise(r, 80, 256, 0.2), noise(r, 1, 6)
    patch = smooth(0.90, 0.92, noise(r, 1, 9, 1.8))
    c = flat(rgb(232, 229, 220)) * (0.82 + 0.10 * big + 0.12 * lump + 0.05 * fine)[..., None]
    c = mix(c, flat(rgb(170, 164, 152)) * (0.8 + 0.3 * fine)[..., None], patch * 0.1)       # it comes back every 2 m, so no spot may stand out
    crack = smooth(0.010, 0.0, np.abs(noise(r, 2, 16, 1.5) - 0.5)) * smooth(0.55, 0.75, noise(r, 1, 4))
    c *= (1 - 0.5 * crack)[..., None]
    return c, 0.45 * lump + 0.2 * fine + 0.3 * (1 - patch) - 0.4 * crack, 4.0, 0.9 + 0.06 * fine


def grass(r):
    h, t = strokes(r, 11000, 34, 2, 1.0)
    big, dry = noise(r, 1, 7), noise(r, 2, 14)
    c = mix(flat(rgb(50, 57, 32)), flat(rgb(114, 119, 74)), np.clip(h * 0.75 + t * 0.45 - 0.15, 0, 1))
    c = mix(c, mix(flat(rgb(120, 108, 66)), flat(rgb(168, 154, 104)), h), smooth(0.72, 0.9, 0.55 * t + 0.45 * dry) * 0.8)
    c *= (0.62 + 0.45 * h + 0.10 * big)[..., None]
    return c, h, 35.0, 0.86 + 0.08 * t


def forest_floor(r):
    h, t = strokes(r, 9000, 26, 1, 1.0)
    h2, t2 = strokes(r, 60, 120, 5, 1.0)
    d1, d2, who = cells(r, 700)
    leaf = smooth(0.016, 0.013, d1) * (pick(r, who) > 0.7)
    soil = noise(r, 6, 120)
    c = mix(flat(rgb(44, 34, 24)), flat(rgb(132, 92, 54)), np.clip(0.8 * t * h + 0.3 * soil, 0, 1))
    c = mix(c, mix(flat(rgb(128, 84, 38)), flat(rgb(92, 88, 40)), pick(r, who + 900)), leaf * 0.8)
    moss = smooth(0.70, 0.9, noise(r, 2, 26, 1.1))
    c = mix(c, flat(rgb(74, 88, 34)) * (0.5 + 0.8 * soil)[..., None], moss * 0.75)
    twig = h2 > 0
    c = np.where(twig[..., None], rgb(96, 78, 60) * (0.55 + 0.7 * t2[..., None]), c)
    height = 0.45 * h + 0.2 * soil + 0.25 * leaf + 0.2 * moss
    return c * (0.6 + 0.5 * h)[..., None], np.where(twig, 0.9, height), 22.0, 0.9 - 0.1 * leaf


def sand(r):
    y = V * 14 + (noise(r, 1, 6, 1.6) - 0.5) * 3.0
    ripple = 0.5 + 0.5 * np.sin(y * 2 * np.pi)
    grit, fine, big = noise(r, 70, 256, 0.0), noise(r, 20, 120, 0.4), noise(r, 1, 6)
    d1, _, who = cells(r, 1600)
    bit = smooth(0.0035, 0.0022, d1) * (pick(r, who) > 0.80)
    c = flat(rgb(162, 150, 130)) * (0.78 + 0.12 * ripple + 0.28 * (grit - 0.5) + 0.14 * big)[..., None]
    c = mix(c, mix(flat(rgb(70, 66, 62)), flat(rgb(214, 208, 196)), pick(r, who + 1700)), bit * 0.9)
    return c, 0.5 * ripple + 0.12 * fine + 0.08 * grit + 0.3 * bit, 9.0, 0.94 - 0.05 * grit


def rock(r):
    layer = noise(r, 3, 60, 1.2, sx=3.5)
    ridge = 1 - np.abs(noise(r, 2, 40, 1.3) - 0.5) * 2
    fine = noise(r, 40, 256, 0.5)
    h = 0.45 * layer + 0.35 * ridge + 0.2 * noise(r, 4, 30)
    c = mix(flat(rgb(78, 78, 76)), flat(rgb(150, 146, 138)), np.clip(0.2 + 0.8 * h + 0.35 * (fine - 0.5), 0, 1))
    lichen = smooth(0.84, 0.92, noise(r, 4, 70, 0.9))
    c = mix(c, flat(rgb(160, 160, 126)), lichen * 0.55)
    crack = smooth(0.012, 0.0, np.abs(noise(r, 2, 18, 1.4) - 0.5)) * smooth(0.5, 0.8, noise(r, 1, 5))
    c *= (1 - 0.6 * crack)[..., None]
    return c, h - 0.35 * crack + 0.06 * fine, 55.0, 0.86 + 0.08 * fine


def mud(r):
    big, mid, fine = noise(r, 1, 9, 1.5), noise(r, 6, 50), noise(r, 50, 256, 0.3)
    wet = smooth(0.45, 0.2, big)
    d1, _, who = cells(r, 1200)
    stone = smooth(0.009, 0.006, d1) * (pick(r, who) > 0.82)
    c = mix(flat(rgb(74, 58, 42)), flat(rgb(122, 100, 76)), np.clip(0.5 * big + 0.4 * mid + 0.3 * (fine - 0.5), 0, 1))
    c = mix(c, flat(rgb(118, 112, 104)), stone * 0.8)
    c *= (1 - 0.35 * wet)[..., None]
    return c, 0.6 * big + 0.25 * mid + 0.05 * fine + 0.15 * stone, 40.0, 0.88 - 0.55 * wet


def stones(r, count, dark, light, bed, seed):
    d1, d2, who = cells(r, count)
    size = 1.0 / np.sqrt(count)
    top = smooth(0.0, 0.42, (d2 - d1) / size)
    t = pick(r, who + seed, 20000)
    fine = noise(r, 50, 256, 0.3)
    c = mix(flat(rgb(*dark)), flat(rgb(*light)), np.clip(t + 0.35 * (fine - 0.5), 0, 1))
    return mix(flat(rgb(*bed)), c, top) * (0.55 + 0.45 * top)[..., None], top * (0.55 + 0.45 * t), fine


def gravel(r):
    c, h, fine = stones(r, 5200, (84, 80, 74), (170, 164, 152), (92, 80, 64), 10)
    dust = smooth(0.45, 0.8, noise(r, 1, 12))
    c = mix(c, flat(rgb(138, 122, 98)) * (0.8 + 0.4 * fine)[..., None], dust * 0.6)
    return c, h * (1 - 0.6 * dust) + 0.2 * dust, 14.0, 0.93 + 0.04 * fine


def paving(r, count, dark, light, binder, seed, share):
    # Stones of all sizes in tar: only some of them reach the top, the rest is sand and binder.
    d1, d2, who = cells(r, count)
    size = 1.0 / np.sqrt(count)
    fine = noise(r, 60, 256, 0.2)
    edge = 0.10 + 0.35 * pick(r, who + seed + 1, 20000)
    top = smooth(edge, edge + 0.25, (d2 - d1) / size) * (pick(r, who + seed + 2, 20000) < share)
    t = pick(r, who + seed, 20000)
    stone = mix(flat(rgb(*dark)), flat(rgb(*light)), np.clip(t + 0.3 * (fine - 0.5), 0, 1))
    bed = flat(rgb(*binder)) * (0.72 + 0.56 * fine)[..., None]
    return mix(bed, stone, top), 0.35 + 0.25 * fine + top * (0.15 + 0.25 * t), fine


def asphalt(r):
    c, h, fine = paving(r, 16000, (62, 62, 63), (112, 110, 106), (68, 68, 70), 40, 0.45)
    c = c * (0.78 + 0.18 * noise(r, 1, 8))[..., None]
    return c, h, 2.6, 0.90 - 0.08 * h


def asphalt_old(r):
    c, h, fine = paving(r, 14400, (88, 87, 84), (150, 146, 138), (104, 102, 98), 70, 0.6)
    a = np.abs(noise(r, 3, 26, 1.3) - 0.5)
    crack = smooth(0.016, 0.0, a) * smooth(0.35, 0.6, noise(r, 1, 4))
    c = c * (1 - 0.6 * crack)[..., None] * (0.72 + 0.22 * noise(r, 1, 7))[..., None]
    return c, h - 0.35 * crack, 4.0, 0.93 - 0.05 * h


def pavement(r):
    c, h, d, rough = concrete(r)
    e = np.minimum(np.minimum(U, 1 - U), np.minimum(V, 1 - V)) * METERS * 1000
    e = np.minimum(e, np.minimum(np.abs(U - 0.5), np.abs(V - 0.5)) * METERS * 1000)
    joint = smooth(7.0, 4.0, e)
    d1, _, who = cells(r, 400)
    gum = smooth(0.007, 0.005, d1) * (pick(r, who + 60) > 0.96)
    c = c * (1 - 0.6 * joint - 0.45 * gum)[..., None] * (0.92 + 0.08 * smooth(4, 40, e))[..., None]
    return c, np.clip(h * (1 - joint), 0, 1), 8.0, rough


def poured(r):
    # Outdoor concrete that lost some of its skin: paste, sand, and here and there a stone. No joints: walk.gdshader draws them.
    sand_, h, fine = stones(r, 15000, (128, 122, 112), (226, 220, 208), (172, 168, 160), 90)
    big, mid = noise(r, 1, 6), noise(r, 6, 40)
    skin = smooth(0.24, 0.50, 0.55 * mid + 0.45 * noise(r, 20, 120, 0.5))
    paste = flat(rgb(192, 188, 180)) * (0.86 + 0.10 * big + 0.12 * fine)[..., None]
    c = mix(mix(sand_, paste, 0.35), paste, skin * 0.9)
    d1, _, who = cells(r, 1500)
    hole = smooth(0.0035, 0.0015, d1) * (pick(r, who) > 0.8)
    c = c * (1 - 0.4 * hole)[..., None]
    return c, np.clip(0.5 * h * (1 - skin) + 0.55 * skin + 0.12 * fine - 0.4 * hole, 0, 1), 3.0, 0.90 - 0.05 * big


def planks(r):
    boards = 10
    y = V * boards
    who = np.floor(y).astype(int) % boards
    f = y - np.floor(y)
    gap = smooth(0.045, 0.02, np.minimum(f, 1 - f))
    end = (pick(r, who + 40) + 0.0)
    gap = np.maximum(gap, smooth(0.0035, 0.002, np.abs((U - end + 0.5) % 1.0 - 0.5)))
    grain = noise(r, 6, 256, 0.6, sx=20.0)
    split = smooth(0.95, 0.99, noise(r, 6, 100, 0.7, sx=16.0))
    c = mix(flat(rgb(92, 84, 74)), flat(rgb(164, 154, 138)), np.clip(0.35 * pick(r, who) + 0.65 * grain, 0, 1))
    c = mix(c, flat(rgb(84, 92, 62)), smooth(0.8, 1.0, noise(r, 2, 20)) * 0.4)
    nail = np.zeros((N, N))
    for b in range(boards):
        for u in (0.12, 0.62):
            for v in (0.28, 0.72):
                nail = np.maximum(nail, smooth(0.004, 0.0025, np.hypot(U - u, V - (b + v) / boards)))
    c *= ((1 - 0.85 * gap) * (1 - 0.6 * split) * (1 - 0.6 * nail))[..., None]
    return c, np.clip((0.8 + 0.15 * grain - 0.4 * split) * (1 - gap), 0, 1), 16.0, 0.85 + 0.1 * grain


RECIPES = {f.__name__: f for f in (brick, siding, concrete, metal, logs, shingles, stucco, grass, forest_floor, sand, rock,
                                   mud, gravel, asphalt, asphalt_old, pavement, planks, poured)}


def write(name):
    c, h, depth_mm, rough = RECIPES[name](rng(name))
    h = np.clip(h, 0, 1)
    k = depth_mm / 1000.0 / (METERS / N) / 2.0
    dx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * k
    dy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * k
    n = 1 / np.sqrt(dx * dx + dy * dy + 1)
    ao = np.clip(1 - np.clip(blur(h, 6) - h, 0, 1) * 1.4, 0.25, 1)
    rough = np.clip(np.broadcast_to(rough, (N, N)), 0, 1)
    out = lambda *ch: Image.fromarray((np.clip(np.dstack(ch), 0, 1) * 255 + 0.5).astype(np.uint8), "RGBA")
    out(c, h).save(os.path.join(OUT, name + "_c.png"))
    out(0.5 - 0.5 * dx * n, 0.5 + 0.5 * dy * n, rough, ao).save(os.path.join(OUT, name + "_n.png"))


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    for name in sys.argv[1:] or RECIPES:
        write(name)
        print(name)
