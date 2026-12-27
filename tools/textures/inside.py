"""Paints what walls, ceilings and wooden floors wear indoors (set "inside"): assets/materials/i_<id>_c.png and _n.png, 512 px for 1 m.

    python tools/textures/inside.py             all of them and a sheet, build/inside_sheet.png
    python tools/textures/inside.py brick tin   just these

Like make.py, but the alpha of the color says how far the paint of the room colors that spot (1 = all of it, 0 = it keeps
its own: grout, mortar, the rails of a ceiling), since nothing here needs the height. Shiny is what is painted, dull the
rest. The blue and alpha of the normals are left alone: the game keeps two channels of this set (`FLAT` in
src/render/texture_sets.gd). Which wall wears what: data/interiors/walls.json.
"""
import os
import sys

import numpy as np
from PIL import Image, ImageDraw

import make
from make import N, OUT, U, V, blur, flat, mix, noise, pick, rgb, rng, smooth, strokes

WHITE = rgb(250, 249, 246)


def shade(k):
    return flat(WHITE) * np.asarray(k)[..., None]


def wrap(x):
    """How far x is from the next whole number."""
    return np.abs(x - np.round(x))


def drawn(paint, over=4):
    """A shape drawn by PIL on a torus, 0..1. paint(d, s, ox, oy) draws in units of the tile times s, moved by ox, oy."""
    s = N * over
    im = Image.new("L", (s, s), 0)
    d = ImageDraw.Draw(im)
    for ox in (-s, 0, s):
        for oy in (-s, 0, s):
            paint(d, s, ox, oy)
    return np.asarray(im.resize((N, N), Image.LANCZOS), float) / 255.0


def petal(d, s, ox, oy, x, y, a, long, wide, fill=255):
    """A pointed leaf from x, y in the direction a."""
    t = np.linspace(0, 1, 14)
    w = np.sin(np.pi * t ** 0.8) * wide
    c, k = np.cos(a), np.sin(a)
    one = [(x + c * long * i - k * j, y + k * long * i + c * j) for i, j in zip(t, w)]
    two = [(x + c * long * i + k * j, y + k * long * i - c * j) for i, j in zip(t, w)]
    d.polygon([(px * s + ox, py * s + oy) for px, py in one + two[::-1]], fill=fill)


def stem(d, s, ox, oy, pts, wide):
    d.line([(x * s + ox, y * s + oy) for x, y in pts], fill=255, width=max(int(wide * s), 1), joint="curve")


# Each returns color (sRGB), how far the room's paint colors it, height 0..1, how deep that is in mm.
def i_paint(r):            # emulsion from a roller, over patches somebody filled
    lump, fine, big = noise(r, 60, 170, 0.4), noise(r, 120, 256, 0.1), noise(r, 1, 5, 1.2)
    lap = noise(r, 2, 22, 1.0, sy=9.0)
    return shade(0.967 + 0.012 * lump + 0.022 * big + 0.016 * lap), 1 + 0 * U, 0.7 * lump + 0.3 * fine, 0.17


def i_plaster(r):          # troweled by hand, with a few hairlines
    a, b = strokes(r, 520, 150, 26, 0.0)
    a, b = blur(a, 2.2), blur(b, 5.0)
    big, fine = noise(r, 1, 7, 1.0), noise(r, 70, 256, 0.2)
    line = smooth(0.006, 0.0, np.abs(noise(r, 2, 12, 1.6) - 0.5)) * smooth(0.62, 0.8, noise(r, 1, 4))
    c = shade(0.91 + 0.05 * b + 0.04 * big + 0.02 * fine)
    return c * (1 - 0.35 * line)[..., None], 1 + 0 * U, 0.8 * a + 0.1 * fine - 0.4 * line, 1.3


def paper(r, c, print_, deep=0.12):
    """Paper on a wall: its fibers, and a seam where two lengths meet."""
    fiber = noise(r, 40, 256, 0.3, sy=3.0)
    seam = smooth(0.0022, 0.0, wrap(U * 2) / 2)
    c = c * (0.985 + 0.018 * fiber - 0.10 * seam)[..., None]
    return c, 1 + 0 * U, 0.10 * fiber + 0.6 * print_ - 0.5 * seam, deep


def i_damask(r):           # an ogee net with a palmette in every eye, tone on tone
    def paint(d, s, ox, oy):
        for k in range(2):
            for j in range(-1, 3):
                x, y = 0.25 + 0.5 * k, 0.5 * j + (0.25 if k else 0.0)
                for i, (a, long, wide) in enumerate([(-90, .150, .040), (-62, .085, .017), (-118, .085, .017), (90, .110, .024), (148, .085, .020), (32, .085, .020), (120, .060, .012), (60, .060, .012)]):
                    petal(d, s, ox, oy, x, y + 0.02, np.radians(a), long, wide)
                petal(d, s, ox, oy, x, y - 0.018, np.radians(-90), 0.088, 0.022, 0)
                petal(d, s, ox, oy, x, y - 0.030, np.radians(-90), 0.058, 0.011)
                d.ellipse([(x - .019) * s + ox, (y + .001) * s + oy, (x + .019) * s + ox, (y + .039) * s + oy], fill=0)
                d.ellipse([(x - .010) * s + ox, (y + .010) * s + oy, (x + .010) * s + ox, (y + .030) * s + oy], fill=255)
                for side in (-1, 1):
                    t = np.linspace(0, 1, 40)
                    edge = [(x + side * (0.125 + 0.105 * np.cos(2 * np.pi * (q - 0.5))), y - 0.25 + 0.5 * q) for q in t]
                    stem(d, s, ox, oy, edge, 0.0085)
                    for q in range(5, 40, 7):
                        px, py = edge[q]
                        petal(d, s, ox, oy, px, py, np.radians(-90 + side * 55), 0.042, 0.010)
                        petal(d, s, ox, oy, px, py, np.radians(-90 - side * 55), 0.034, 0.009)
    p = drawn(paint)
    return paper(r, shade(0.80 + 0.19 * p + 0.03 * noise(r, 2, 9)), p)


def i_floral(r):           # sprigs with small flowers, thrown about evenly
    dots = np.random.default_rng(5)
    at = [((k + 0.5 + dots.uniform(-.2, .2)) / 4, (j + (k % 2) * 0.5 + dots.uniform(-.16, .16)) / 4, dots.uniform(0, 360), dots.integers(0, 3)) for k in range(4) for j in range(4)]

    def green(d, s, ox, oy):
        for x, y, a, _ in at:
            for side in (-1, 1):
                t = np.linspace(0, 1, 10)
                b = np.radians(a)
                pts = [(x + np.cos(b + side * q * 1.1) * 0.125 * q, y + np.sin(b + side * q * 1.1) * 0.125 * q) for q in t]
                stem(d, s, ox, oy, pts, 0.0032)
                for i in (4, 6, 8, 9):
                    petal(d, s, ox, oy, *pts[i], b + side * (i * 0.1 + 0.9), 0.040, 0.0095)
                    petal(d, s, ox, oy, *pts[i], b + side * (i * 0.1 - 0.4), 0.034, 0.0085)

    def bloom(which):
        def paint(d, s, ox, oy):
            for x, y, a, k in at:
                if k != which:
                    continue
                for i in range(6):
                    petal(d, s, ox, oy, x, y, np.radians(a + i * 60), 0.043, 0.0135)
        return paint

    def eye(d, s, ox, oy):
        for x, y, _, _ in at:
            d.ellipse([(x - .0085) * s + ox, (y - .0085) * s + oy, (x + .0085) * s + ox, (y + .0085) * s + oy], fill=255)
    c = shade(0.97 + 0 * U)
    leaf = drawn(green)
    c = mix(c, flat(rgb(142, 156, 122)), leaf * 0.85)
    tint = 1 - 0.55 * leaf
    all_ = leaf
    for i, tone in enumerate([(196, 112, 104), (204, 160, 92), (128, 142, 172)]):
        p = drawn(bloom(i))
        c, tint, all_ = mix(c, flat(rgb(*tone)), p * 0.9), np.where(p > 0.5, 0.35, tint), np.maximum(all_, p)
    c = mix(c, flat(rgb(214, 190, 120)), drawn(eye) * 0.9)
    out = paper(r, c, all_)
    return out[0], tint, out[2], out[3]


def i_stripe(r):           # broad stripes with a fine line on each side
    x = U * 6
    f = x - np.floor(x)
    broad = smooth(0.0, 0.012, np.minimum(f, 1 - f)) * (np.floor(x) % 2)
    line = smooth(0.018, 0.010, np.abs(np.minimum(f, 1 - f) - 0.085))
    weave = 0.5 + 0.5 * np.sin(U * 170 * 2 * np.pi)
    return paper(r, shade(0.985 - 0.145 * broad - 0.13 * line + 0.012 * weave * broad), broad)


def i_retro(r):            # rings in rings, half a row apart
    x, y = U * 4, V * 4
    c, p = np.ones((N, N)) * 0.80, np.zeros((N, N))
    for shift in (0.0, 0.5):
        d = np.hypot(wrap(x + shift), wrap(y + shift))
        ring = smooth(0.355, 0.342, d)
        c = np.where(ring > 0, 0.80 + ring * 0.18, c)
        c = c - ring * smooth(0.268, 0.255, d) * 0.24 + smooth(0.178, 0.165, d) * 0.22 - smooth(0.085, 0.072, d) * 0.30
        p = np.maximum(p, ring * (1 - smooth(0.268, 0.255, d) + smooth(0.178, 0.165, d)))
    return paper(r, shade(c), p)


def i_grass(r):            # woven grass glued to paper: long threads across, thin ones down
    rows = 150
    y = V * rows + (noise(r, 1, 12, 1.0, sx=3.0) - 0.5) * 2.2
    f = y - np.floor(y)
    who = np.floor(y).astype(int) % rows
    thread = np.sin(np.pi * f) ** 0.7
    run, fine = noise(r, 3, 256, 0.6, sx=26.0), noise(r, 60, 256, 0.2)
    warp = smooth(0.0016, 0.0008, wrap(U * 64) / 64)
    c = mix(flat(rgb(196, 182, 150)), flat(rgb(248, 240, 220)), np.clip(0.30 * pick(r, who) + 0.62 * run + 0.08 * fine, 0, 1))
    c = c * (0.62 + 0.38 * thread)[..., None]
    c = mix(c, flat(rgb(226, 214, 184)), warp * 0.35)
    return c, 0.85 + 0 * U, thread * (0.6 + 0.4 * run), 0.7


def wood(r, who, lengthwise, waves):
    """Brown wood, its grain down the wall. A different piece for every board."""
    move = pick(r, who) * N
    row = ((V * N + move * 3.0).astype(int)) % N
    long = noise(r, 3, 256, 0.75, sy=lengthwise)[row, (U * N).astype(int)]
    ring = noise(r, 1, 9, 1.2, sy=4.5)[row, (U * N).astype(int)]
    grain = 0.5 + 0.5 * np.sin(ring * waves)
    c = mix(flat(rgb(118, 78, 46)), flat(rgb(196, 146, 96)), np.clip(0.45 * long + 0.35 * grain + 0.25 * pick(r, who + 60), 0, 1))
    pore = smooth(0.90, 0.99, noise(r, 20, 256, 0.3, sy=20.0))
    return c * (1 - 0.35 * pore)[..., None], long - 0.6 * pore


def i_panel(r):            # veneer sheets with grooves, as every rec room had them
    at = np.array([0.0, 0.115, 0.205, 0.34, 0.425, 0.555, 0.67, 0.765, 0.90])
    d = np.min([wrap(U - a) for a in at], axis=0)
    who = np.searchsorted(at, U, side="right")
    c, grain = wood(r, who, 26.0, 60)
    groove = smooth(0.0045, 0.0025, d)
    return c * (1 - 0.82 * groove)[..., None], 1 - 0.7 * groove, 1 - 0.9 * groove + 0.06 * grain, 2.4


def rail(c, h, tint, r, top, skirt):
    """The rail on top of a panel as tall as the picture, and the skirting under it. y = 0 at the floor."""
    y = 1 - V
    cap = smooth(1 - top, 1 - top + 0.004, y)
    t = np.clip((y - (1 - top)) / top, 0, 1)
    round_ = np.sqrt(np.clip(1 - (2 * t - 1) ** 2, 0, 1))
    foot = smooth(skirt + 0.003, skirt, y)
    c = np.where((cap > 0.5)[..., None], shade(0.86 + 0.13 * round_), c)
    c = np.where((foot > 0.5)[..., None], shade(0.93 - 0.30 * smooth(skirt - 0.014, skirt, y) + 0 * U), c)
    under = smooth(0.05, 0.0, 1 - top - y) * (1 - cap)
    c = c * (1 - 0.40 * under)[..., None]
    c = c * (1 - 0.35 * smooth(0.02, 0.0, y))[..., None]
    h = np.where(cap > 0.5, 0.55 + 0.45 * round_, h)
    h = np.where(foot > 0.5, 0.75 - 0.25 * smooth(skirt - 0.014, skirt, y), h)
    return c, tint, h


def i_beads(r):            # tongue and groove boards, painted, with a rail
    x = U * 14
    f = wrap(x)
    groove = smooth(0.055, 0.02, f)
    bead = smooth(0.13, 0.10, np.abs(f - 0.0)) * (1 - groove)
    fine, big = noise(r, 6, 256, 0.6, sy=16.0), noise(r, 1, 8)
    c = shade(0.93 + 0.025 * fine + 0.03 * big - 0.42 * groove - 0.05 * bead)
    chip = smooth(0.965, 0.985, noise(r, 12, 90, 0.7)) * smooth(0.55, 0.1, 1 - V)
    c = mix(c, flat(rgb(150, 120, 88)), chip * 0.6)
    c, tint, h = rail(c, 0.55 - 0.45 * groove + 0.02 * fine, 1 - 0.6 * chip, r, 0.055, 0.12)
    return c, tint, h, 7.0


def i_wainscot(r):         # raised panels in a frame, two to the meter, with a rail
    y = 1 - V
    x = (U * 2) % 1 / 2
    inside = np.minimum(np.minimum(x - 0.055, 0.445 - x), np.minimum(y - 0.20, 0.86 - y))      # m from the edge of the opening
    fine = noise(r, 6, 256, 0.6, sy=16.0)
    dip = smooth(0.0, 0.008, inside)
    lift = smooth(0.012, 0.055, inside)
    h = 0.62 - 0.45 * dip + 0.40 * lift
    lit = np.where(y > 0.53, -1.0, 1.0) * smooth(0.0, 0.004, inside) * smooth(0.058, 0.052, inside)
    near_side = np.minimum(x - 0.055, 0.445 - x) < np.minimum(y - 0.20, 0.86 - y)
    c = shade(0.93 + 0.02 * fine + 0.02 * noise(r, 1, 8) + 0.05 * lit * ~near_side - 0.035 * (lit != 0) * near_side)
    c = c * (1 - 0.42 * smooth(0.007, 0.0, np.abs(inside - 0.004)))[..., None]
    c, tint, h = rail(c, h, 1 + 0 * U, r, 0.06, 0.13)
    return c, tint, h, 13.0


def tiles(r, rows, cols, half, joint, grout):
    y = V * rows
    x = U * cols + half * (np.floor(y) % 2)
    fx, fy = wrap(x) / cols, wrap(y) / rows
    who = (np.floor(y).astype(int) % rows) * cols + np.floor(x).astype(int) % cols
    d = np.minimum(fx, fy)
    t = smooth(joint * 0.5, joint * 0.5 + 0.0022, d)
    pillow = smooth(joint * 0.5, joint * 0.5 + 0.007, d)
    each = pick(r, who)
    c = shade(0.925 + 0.06 * each + 0.02 * noise(r, 2, 30) - 0.05 * (1 - pillow))
    crazed = smooth(0.012, 0.0, np.abs(noise(r, 12, 60, 1.0) - 0.5)) * (pick(r, who + 700) > 0.94)
    c = c * (1 - 0.22 * crazed)[..., None]
    dirt = noise(r, 2, 60, 0.8)
    c = mix(flat(rgb(*grout)) * (0.72 + 0.42 * dirt)[..., None], c, t)
    tilt = (pick(r, who + 300) - 0.5) * (wrap(x) - 0.25) * 0.12
    return c, t, t * (0.65 + 0.25 * pillow) + tilt * t, 1.6


def i_subway(r):
    return tiles(r, 10, 5, 0.5, 0.0036, (138, 133, 124))


def i_square(r):
    return tiles(r, 9, 9, 0.0, 0.0044, (118, 114, 106))


def i_brick(r):
    rows, cols = 14, 5
    y = V * rows
    x = U * cols + 0.5 * (np.floor(y) % 2)
    x, y = x + (noise(r, 3, 20) - 0.5) * 0.030, y + (noise(r, 3, 20) - 0.5) * 0.09
    who = (np.floor(y).astype(int) % rows) * cols + np.floor(x).astype(int) % cols
    edge = np.minimum(wrap(x) / cols, wrap(y) / rows) * 1000 + (noise(r, 16, 110, 0.7) - 0.5) * 3.4
    body = smooth(4.2, 7.5, edge)
    tone, fine, pit = pick(r, who), noise(r, 30, 256, 0.5), noise(r, 40, 220, 0.3)
    c = shade(0.66 + 0.24 * tone + 0.12 * fine)
    c = mix(c, c * rgb(140, 128, 132), (pick(r, who + 300) > 0.88) * 0.4)
    c = mix(c, flat(rgb(238, 232, 222)), smooth(0.86, 1.0, noise(r, 2, 20)) * 0.25)
    mortar = flat(rgb(176, 168, 154)) * (0.72 + 0.4 * fine)[..., None]
    hole = smooth(0.95, 1.0, pit)
    return mix(mortar, c * (1 - 0.35 * hole)[..., None], body), 0.12 + 0.88 * body, body * (0.72 + 0.16 * tone + 0.08 * fine - 0.3 * hole) + (1 - body) * 0.22 * fine, 6.0


def i_block(r):            # concrete blocks under many coats of paint
    rows, cols = 4, 2
    y = V * rows
    x = U * cols + 0.5 * (np.floor(y) % 2)
    who = (np.floor(y).astype(int) % rows) * cols + np.floor(x).astype(int) % cols
    edge = np.minimum(wrap(x) / cols, wrap(y) / rows)
    body = smooth(0.0035, 0.0085, edge)
    pit, fine = noise(r, 50, 200, 0.2), noise(r, 100, 256, 0.1)
    hole = smooth(0.86, 0.98, pit)
    c = shade(0.93 + 0.03 * pick(r, who) - 0.20 * (1 - body) - 0.20 * hole + 0.02 * noise(r, 1, 8))
    return c, 1 + 0 * U, body * 0.55 + 0.25 - 0.35 * hole + 0.08 * fine, 5.0


def i_concrete(r):         # poured against boards: a seam, the holes of the ties, sand and bubbles
    big, mid, fine = noise(r, 1, 6), noise(r, 6, 40), noise(r, 60, 256, 0.3)
    c = 0.80 + 0.10 * big + 0.05 * mid + 0.05 * fine
    drip = noise(r, 2, 40, 0.9, sy=10.0)
    c = c - 0.07 * smooth(0.72, 1.0, drip)
    seam = smooth(0.003, 0.001, wrap(V + 0.02)) + 0.5 * smooth(0.002, 0.0008, wrap(U + 0.02))
    tie = smooth(0.016, 0.0145, np.hypot(wrap(U - 0.27), wrap(V - 0.5)))
    d1, _, who = make.cells(r, 1600)
    bub = smooth(0.0045, 0.002, d1) * (pick(r, who) > 0.945)
    c = c - 0.22 * np.clip(seam, 0, 1) - 0.42 * tie - 0.22 * bub
    return shade(c), 1 + 0 * U, np.clip(0.8 + 0.06 * mid + 0.05 * fine - 0.4 * np.clip(seam, 0, 1) - 0.7 * tie - 0.5 * bub, 0, 1), 3.0


def i_drop(r):             # two by two mineral tiles in their rails
    d = np.minimum(wrap(U * 2), wrap(V * 2)) / 2
    bar = smooth(0.0115, 0.0105, d)
    c1, _, who = make.cells(r, 3600)
    size = 0.0016 + 0.0032 * pick(r, who, 8192) ** 2
    hole = smooth(size + 0.0008, size - 0.0004, c1)
    worm = smooth(0.90, 0.95, noise(r, 24, 70, 0.4, sx=2.6))
    dent = np.clip(hole + worm * 0.8, 0, 1) * (1 - bar)
    one = (np.floor(U * 2) + 2 * np.floor(V * 2)).astype(int)
    c = shade(0.93 + 0.03 * pick(r, one) + 0.03 * noise(r, 40, 256, 0.2) - 0.24 * dent)
    c = np.where((bar > 0.5)[..., None], shade(0.985 - 0.10 * smooth(0.0085, 0.0105, d)), c)
    gap = smooth(0.0030, 0.0008, np.abs(d - 0.0125))
    return c * (1 - 0.45 * gap)[..., None], 1 + 0 * U, 0.4 + 0.5 * bar - 0.35 * dent, 3.0


def i_tin(r):              # pressed sheets, painted so often that the edges are soft
    x, y = wrap(U * 2 + 0.5) * 2, wrap(V * 2 + 0.5) * 2          # 0 in the middle of a sheet, 1 at its edge
    q, d = np.maximum(x, y), np.hypot(x, y)
    a = np.arctan2(V * 2 % 1 - 0.5, U * 2 % 1 - 0.5)
    h = 0.35 + 0 * U
    for at, wide, up in ((0.96, 0.03, 0.5), (0.86, 0.05, 0.35), (0.70, 0.02, 0.25)):
        h = np.maximum(h, 0.35 + up * np.sqrt(np.clip(1 - ((q - at) / wide) ** 2, 0, 1)))
    rose = 0.42 + 0.10 * np.cos(a * 8)
    h = np.maximum(h, 0.35 + 0.42 * smooth(rose + 0.03, rose - 0.05, d) * (0.72 + 0.28 * np.cos(a * 16)) * smooth(0.10, 0.18, d))
    h = np.maximum(h, 0.35 + 0.55 * np.sqrt(np.clip(1 - (d / 0.12) ** 2, 0, 1)))
    corner = np.hypot(1 - x, 1 - y)
    h = np.maximum(h, 0.35 + 0.35 * np.sqrt(np.clip(1 - ((corner - 0.22) / 0.035) ** 2, 0, 1)))
    h = blur(h, 1.3)
    hollow = np.clip(blur(h, 6) - h, 0, 1)
    c = shade(0.90 + 0.10 * (h - 0.35) - 1.5 * hollow + 0.03 * noise(r, 1, 10))
    rust = smooth(0.965, 0.99, noise(r, 3, 60, 0.9)) * smooth(0.02, 0.06, hollow + 0.02)
    return mix(c, flat(rgb(150, 98, 60)), rust * 0.3), 1 - 0.4 * rust, h, 9.0


def boards(r, who, along, gap, wear):
    """A floor somebody sanded once: every board another piece of the tree, open joints, lacquer gone where people walk."""
    c, grain = wood(r, who, 20.0, 46) if along else [np.swapaxes(x, 0, 1) for x in wood(r, who.T, 20.0, 46)]
    gray = c.mean(-1, keepdims=True)
    c = (0.45 * c + 0.55 * gray * rgb(268, 252, 232)) * 1.12
    c = c * (0.85 + 0.22 * pick(r, who + 900))[..., None]
    return c * (1 - 0.72 * gap)[..., None], 1 - 0.55 * smooth(0.5, 0.9, wear) - 0.4 * gap, 0.7 - 0.6 * gap + 0.05 * grain, 1.8


def i_boards(r):           # strip floor, the boards down the picture
    cols = 14
    x = U * cols
    col = np.floor(x).astype(int) % cols
    start = r.random(cols)[col]
    other = 0.42 + 0.16 * r.random(cols)[col]
    cut = np.minimum(wrap(V + start), wrap(V + start - other))
    second = ((V + start) % 1.0 > other).astype(int)
    gap = np.maximum(smooth(0.0019, 0.0006, wrap(x) / cols), smooth(0.0019, 0.0006, cut))
    return boards(r, col * 2 + second, True, gap, noise(r, 1, 30, 1.0))


def i_parquet(r):          # five fingers to a square, every other one turned
    n = 4
    turned = (np.floor(U * n) + np.floor(V * n)) % 2 > 0.5
    a, b = np.where(turned, V, U) * n, np.where(turned, U, V) * n
    finger = np.floor(a * 5).astype(int) % (5 * n)
    who = finger * n + np.floor(b).astype(int) % n + turned * 100
    gap = np.maximum(smooth(0.0015, 0.0005, wrap(a * 5) / (5 * n)), smooth(0.0015, 0.0005, wrap(b) / n))
    one, two = boards(r, who, True, gap, noise(r, 1, 30, 1.0)), boards(r, who, False, gap, noise(r, 1, 30, 1.0))
    return np.where(turned[..., None], two[0], one[0]), np.where(turned, two[1], one[1]), np.where(turned, two[2], one[2]), 1.4


RECIPES = {f.__name__: f for f in (i_paint, i_plaster, i_damask, i_floral, i_stripe, i_retro, i_grass, i_panel, i_beads,
                                   i_wainscot, i_subway, i_square, i_brick, i_block, i_concrete, i_drop, i_tin, i_boards, i_parquet)}


def write(name):
    c, tint, h, deep = RECIPES[name](rng(name))
    h = np.clip(h, 0, 1)
    k = deep / 1000.0 * N / 2.0
    dx, dy = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * k, (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * k
    if name in ("i_beads", "i_wainscot"):          # as tall as the wall it stands on: its top doesn't go on in its foot
        dy[0], dy[-1] = 0.0, 0.0
    n = 1 / np.sqrt(dx * dx + dy * dy + 1)
    ao = np.clip(1 - np.clip(blur(h, 5) - h, 0, 1) * 0.6 * min(deep / 3.0, 1.0), 0.5, 1)
    out = lambda *ch: Image.fromarray((np.clip(np.dstack(ch), 0, 1) * 255 + 0.5).astype(np.uint8), "RGBA")
    one = np.ones((N, N))
    out(c * ao[..., None], tint).save(os.path.join(OUT, name + "_c.png"))
    out(0.5 - 0.5 * dx * n, 0.5 + 0.5 * dy * n, one, one).save(os.path.join(OUT, name + "_n.png"))


if __name__ == "__main__":
    names = ["i_" + a.removeprefix("i_") for a in sys.argv[1:]] or list(RECIPES)
    for name in names:
        write(name)
        print(name, flush=True)
    sheet = Image.new("RGB", (6 * 340, -(-len(names) // 6) * 340))
    for i, n in enumerate(names):
        im = Image.open(os.path.join(OUT, n + "_c.png")).convert("RGB")
        nn = Image.open(os.path.join(OUT, n + "_n.png")).convert("RGB")
        im.paste(nn.crop((0, 384, 256, 512)), (0, 384))
        sheet.paste(im.resize((336, 336)), (i % 6 * 340, i // 6 * 340))
    os.makedirs(os.path.join(OUT, "..", "..", "build"), exist_ok=True)
    sheet.save(os.path.join(OUT, "..", "..", "build", "inside_sheet.png"))
