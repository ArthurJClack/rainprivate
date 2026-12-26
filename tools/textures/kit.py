"""Paints the surfaces every modeled thing is made of (the `kit` set in data/materials/world.json): what a steel tube, a sofa
or a cardboard box looks like from up close. Same files and channels as make.py. The model gives the color, so these are
mostly near white.

    python tools/textures/kit.py               all of them
    python tools/textures/kit.py wood fabric   just these

512 px cover 0.5 m. The order in LAYERS is the layer number that is written into every model: only append.
"""
import os
import sys

import numpy as np
from PIL import Image

import make
from make import N, OUT, U, V, blur, cells, flat, mix, noise, pick, rgb, rng, smooth, strokes

METERS = 0.5


def gray(x):
    return np.asarray(x)[..., None] * np.ones(3)


def wave(f, along):
    return 0.5 + 0.5 * np.sin(2 * np.pi * f * along)


# Each returns color (sRGB), height 0..1, its depth in mm, roughness.
def k_paint(r):            # sprayed enamel: orange peel, faint scratches
    peel = noise(r, 40, 130, 0.4)
    s, _ = strokes(r, 26, 90, 1, 3.0)
    big = noise(r, 1, 9)
    c = gray(0.93 + 0.05 * big + 0.02 * peel) * (1 - 0.03 * (s > 0))[..., None]
    return c, 0.5 + 0.3 * peel - 0.15 * (s > 0), 0.08, 0.36 + 0.16 * big + 0.08 * (s > 0)


def k_steel(r):            # rolled or brushed bare metal
    g = noise(r, 6, 256, 0.5, sx=40.0)
    big = noise(r, 1, 8)
    return gray(0.84 + 0.05 * g + 0.06 * big), g, 0.02, 0.32 + 0.10 * g + 0.10 * big


def k_cast(r):             # sand cast iron, parkerized gun steel
    f = noise(r, 40, 256, 0.3)
    return gray(0.80 + 0.16 * f), f, 0.28, 0.60 + 0.14 * f


def k_rust(r):
    a, b, f = noise(r, 2, 30), noise(r, 8, 90, 0.8), noise(r, 40, 256, 0.3)
    c = mix(flat(rgb(78, 42, 24)), flat(rgb(168, 92, 44)), np.clip(0.6 * a + 0.5 * b - 0.1, 0, 1)) * (0.75 + 0.45 * f)[..., None]
    return c, 0.5 * b + 0.5 * f, 0.9, 0.86 + 0.1 * f


def k_chrome(r):
    big, f = noise(r, 1, 10), noise(r, 60, 256, 0.2)
    pits = smooth(0.985, 1.0, f)
    return gray(0.92 - 0.35 * pits), 1 - pits, 0.05, 0.07 + 0.07 * big + 0.4 * pits


def k_plastic(r):          # molded, with a fine texture
    f = noise(r, 40, 200, 0.4)
    big = noise(r, 1, 7)
    return gray(0.92 + 0.02 * f + 0.05 * big), f, 0.03, 0.44 + 0.12 * big


def k_rubber(r):
    f, big = noise(r, 60, 256, 0.3), noise(r, 2, 12)
    return gray(0.80 + 0.12 * f + 0.10 * big), f, 0.16, 0.82 + 0.08 * f


def wood_base(r):
    # Rings cut lengthways: bands that wander, with pores in them.
    drift = noise(r, 1, 7, 1.4, sx=3.0)
    y = V * 9 + drift * 3.2
    ring = np.abs((y % 1.0) - 0.35)
    ring = smooth(0.0, 0.62, ring)
    pore = noise(r, 10, 256, 0.35, sx=34.0)
    fine = noise(r, 4, 200, 0.6, sx=14.0)
    return ring, pore, fine


def k_wood(r):             # varnished
    ring, pore, fine = wood_base(r)
    dark = smooth(0.80, 1.0, pore)
    c = gray(0.76 + 0.13 * ring + 0.10 * fine - 0.14 * dark) * np.array([1.0, 0.96, 0.90])
    return c, 0.8 - 0.5 * dark + 0.1 * ring, 0.12, 0.34 + 0.14 * fine + 0.15 * dark


def k_rawwood(r):          # sawn, gone gray, splitting
    ring, pore, fine = wood_base(r)
    split = smooth(0.955, 0.995, noise(r, 4, 90, 0.7, sx=22.0))
    c = gray(0.78 + 0.11 * ring + 0.18 * (fine - 0.3) - 0.08 * pore) * np.array([1.0, 0.97, 0.92]) * (1 - 0.5 * split)[..., None]
    return c, np.clip(0.55 * fine + 0.3 * ring + 0.15 - 0.8 * split, 0, 1), 0.8, 0.86 + 0.08 * fine


def k_fabric(r):           # plain weave with some slub
    n = 128
    over = (np.floor(U * n) + np.floor(V * n)) % 2
    x, y = np.abs((U * n) % 1 - 0.5) * 2, np.abs((V * n) % 1 - 0.5) * 2
    h = np.where(over > 0, (1 - x * x) * (0.75 + 0.25 * (1 - y)), (1 - y * y) * (0.75 + 0.25 * (1 - x)))
    slub = np.where(over > 0, noise(r, 4, 128, 0.4, sy=14.0), noise(r, 4, 128, 0.4, sx=14.0))
    big = noise(r, 1, 8)
    return gray(0.55 + 0.28 * h + 0.20 * (slub - 0.3) + 0.06 * big), h, 0.7, 0.94 - 0.03 * h


def k_leather(r):
    d1, d2, w = cells(r, 3600)
    crease = smooth(0.0, 0.006, d2 - d1)
    f, big = noise(r, 30, 256, 0.4), noise(r, 1, 10)
    wrinkle = smooth(0.04, 0.0, np.abs(noise(r, 2, 16) - 0.5)) * 0.5
    c = gray(0.82 + 0.06 * crease + 0.08 * big + 0.04 * f - 0.10 * wrinkle)
    return c, np.clip(0.75 * crease + 0.2 * f - 0.5 * wrinkle, 0, 1), 0.45, 0.46 + 0.12 * big + 0.16 * (1 - crease)


def k_concrete(r):
    a, f = noise(r, 2, 40), noise(r, 30, 256, 0.3)
    d1, _, w = cells(r, 500)
    hole = smooth(0.012, 0.006, d1) * (pick(r, w) > 0.93)
    c = gray(0.80 + 0.09 * a + 0.10 * (f - 0.3)) * np.array([1.0, 0.985, 0.95]) * (1 - 0.45 * hole)[..., None]
    return c, np.clip(0.5 * a + 0.4 * f - 0.8 * hole, 0, 1), 1.4, 0.90


def k_cardboard(r):
    flute = wave(72, V)
    f, big = noise(r, 20, 256, 0.4, sx=5.0), noise(r, 1, 9)
    crease = smooth(0.03, 0.0, np.abs(noise(r, 1, 6) - 0.5)) * 0.25
    c = gray(0.82 + 0.07 * f + 0.09 * big + 0.03 * flute - 0.10 * crease)
    return c, np.clip(0.5 * flute + 0.2 * f + 0.2 - 0.6 * crease, 0, 1), 0.18, 0.90


def k_paper(r):
    f, big = noise(r, 40, 256, 0.3), noise(r, 1, 8)
    fold = smooth(0.02, 0.0, np.abs(noise(r, 1, 5) - 0.5))
    return gray(0.92 + 0.05 * f + 0.03 * big - 0.06 * fold), np.clip(0.5 * big + 0.2 * f - 0.3 * fold + 0.2, 0, 1), 0.5, 0.86


def k_ceramic(r):          # glaze, crazed in places
    d1, d2, _ = cells(r, 180)
    big = noise(r, 1, 7)
    line = smooth(0.0016, 0.0, d2 - d1) * smooth(0.55, 0.8, noise(r, 1, 5))
    return gray(0.95 + 0.03 * big - 0.16 * line), 1 - 0.5 * line, 0.05, 0.09 + 0.05 * big + 0.2 * line


def k_grip(r):             # stippled polymer
    d1, _, w = cells(r, 4900)
    dot = smooth(0.0075, 0.002, d1)
    return gray(0.78 + 0.16 * dot), dot, 0.6, 0.78 - 0.12 * dot


def k_bag(r):              # thin plastic film, crumpled
    h = np.zeros((N, N))
    for lo, hi, a in ((2, 9, 0.6), (5, 24, 0.35), (14, 60, 0.15)):
        h += a * (1 - np.abs(noise(r, lo, hi, 1.2) * 2 - 1))
    big = noise(r, 1, 8)
    return gray(0.78 + 0.22 * smooth(0.5, 0.95, h)), h, 7.0, 0.22 + 0.16 * big


def k_carpet(r):           # tufts
    d1, d2, w = cells(r, 8100)
    t = smooth(0.0095, 0.0, d1)
    tone, big = pick(r, w, 9000), noise(r, 1, 10)
    return gray(0.45 + 0.34 * t + 0.20 * tone + 0.08 * big), t, 2.2, 0.97


def k_galvanized(r):       # spangled zinc
    d1, d2, w = cells(r, 420)
    f = noise(r, 30, 256, 0.4)
    tone = pick(r, w)
    return gray(0.66 + 0.18 * tone + 0.07 * f), 0.5 + 0.1 * f, 0.05, 0.34 + 0.20 * tone


def k_crust(r):            # bread, pastry, fried things
    a, b, f = noise(r, 3, 30), noise(r, 10, 90, 0.7), noise(r, 40, 256, 0.3)
    c = mix(flat(rgb(255, 236, 200)), flat(rgb(196, 126, 62)), np.clip(0.55 * a * b + 0.25 * a, 0, 1)) * (0.90 + 0.12 * f)[..., None]
    return c, 0.6 * b + 0.4 * f, 1.4, 0.68 + 0.15 * f


def k_leaf(r):             # veins along u
    side = np.abs(((U * 14 + np.abs(V - 0.5) * 9) % 1) - 0.5)
    vein = np.maximum(smooth(0.06, 0.0, side) * 0.6, smooth(0.012, 0.0, np.abs(V - 0.5)))
    f, big = noise(r, 20, 256, 0.4), noise(r, 1, 9)
    c = gray(0.72 + 0.16 * f + 0.14 * big) * np.array([0.98, 1.0, 0.9]) + gray(0.14 * vein)
    return c, np.clip(0.4 + 0.5 * vein + 0.1 * f, 0, 1), 0.6, 0.48 + 0.12 * f


def k_plate(r):            # diamond tread plate
    n = 12
    x, y = (U * n) % 1 - 0.5, (V * n) % 1 - 0.5
    odd = (np.floor(U * n) + np.floor(V * n)) % 2
    a, b = (x + y) * 0.7071, (x - y) * 0.7071
    lug = np.where(odd > 0, np.hypot(a / 0.46, b / 0.13), np.hypot(a / 0.13, b / 0.46))
    h = smooth(1.0, 0.6, lug)
    f = noise(r, 20, 256, 0.4)
    return gray(0.62 + 0.24 * h + 0.10 * f), h * 0.95 + 0.05 * f, 1.8, 0.48 - 0.18 * h + 0.10 * f


def k_knit(r):             # ribs of wool
    n = 40
    x = (U * n) % 1 - 0.5
    y = (V * 64 + np.abs(x) * 1.4) % 1 - 0.5
    h = np.clip(1 - (x * x * 3.4 + y * y * 2.4), 0, 1)
    f, big = noise(r, 60, 256, 0.3), noise(r, 1, 8)
    return gray(0.46 + 0.36 * h + 0.14 * f + 0.06 * big), h * 0.9 + 0.1 * f, 2.2, 0.97


def k_vinyl(r):            # diner booth, bar stool: soft sheen, fine grain, a few cracks
    d1, d2, w = cells(r, 4000)
    g = smooth(0.0, 0.007, d2 - d1)
    c1, c2, _ = cells(r, 26)
    crack = smooth(0.003, 0.0, c2 - c1) * smooth(0.78, 0.92, noise(r, 1, 6))
    big = noise(r, 1, 8)
    return gray(0.86 + 0.08 * g + 0.05 * big - 0.4 * crack), np.clip(0.7 * g + 0.2 - 0.8 * crack, 0, 1), 0.14, 0.32 + 0.12 * big + 0.4 * crack


def k_flesh(r):            # fish, meat, wax: wet and mottled
    a, b = noise(r, 2, 20), noise(r, 10, 90, 0.8)
    return gray(0.76 + 0.16 * a + 0.10 * b), 0.6 * a + 0.4 * b, 0.6, 0.24 + 0.14 * b


def k_stone(r):            # terrazzo and counter tops
    d1, d2, w = cells(r, 1200)
    chip = smooth(0.003, 0.007, d2 - d1) * (pick(r, w) > 0.35)
    tone = pick(r, w + 1300)
    return gray(0.78 + 0.08 * noise(r, 1, 9)) * (1 + (0.42 * (tone - 0.55) * chip)[..., None]), 0.5 + 0 * U, 0.02, 0.20 + 0.06 * chip


def k_foam(r):             # torn upholstery, styrofoam, stuffing
    h, big = noise(r, 60, 256, 0.3), noise(r, 2, 14)
    return gray(0.84 + 0.10 * h + 0.06 * big), h, 0.4, 0.95


def k_tile(r):             # glazed wall tile, four to the half meter
    y, x = np.mgrid[0:N, 0:N] / N * 4
    edge = np.minimum(np.minimum(x % 1, 1 - x % 1), np.minimum(y % 1, 1 - y % 1))
    t = smooth(0.012, 0.035, edge)
    each = r.uniform(-1, 1, (4, 4))[(y.astype(int)) % 4, (x.astype(int)) % 4]
    big = noise(r, 2, 40)
    c = gray((0.93 + 0.03 * each + 0.02 * big) * t + (0.55 + 0.10 * noise(r, 20, 90)) * (1 - t))
    return c, t + 0.05 * each, 0.25, 0.12 * t + 0.85 * (1 - t) + 0.04 * big


LAYERS = [k_paint, k_steel, k_cast, k_rust, k_chrome, k_plastic, k_rubber, k_wood, k_rawwood, k_fabric, k_leather, k_concrete,
          k_cardboard, k_paper, k_ceramic, k_grip, k_bag, k_carpet, k_galvanized, k_crust, k_leaf, k_plate, k_knit, k_vinyl,
          k_flesh, k_stone, k_foam, k_tile]
RECIPES = {f.__name__: f for f in LAYERS}


if __name__ == "__main__":
    make.METERS = METERS
    make.RECIPES = RECIPES
    os.makedirs(OUT, exist_ok=True)
    for name in ["k_" + a.removeprefix("k_") for a in sys.argv[1:]] or RECIPES:
        make.write(name)
        print(name, flush=True)
    if len(sys.argv) == 1:
        sheet = Image.new("RGB", (9 * 170, 3 * 170))
        for i, n in enumerate(RECIPES):
            im = Image.open(os.path.join(OUT, n + "_c.png")).convert("RGB").resize((168, 168))
            nn = Image.open(os.path.join(OUT, n + "_n.png")).convert("RGB").resize((168, 168))
            im.paste(nn.crop((0, 84, 168, 168)), (0, 84))
            sheet.paste(im, (i % 9 * 170, i // 9 * 170))
        os.makedirs(os.path.join(OUT, "..", "..", "build"), exist_ok=True)
        sheet.save(os.path.join(OUT, "..", "..", "build", "kit_sheet.png"))
