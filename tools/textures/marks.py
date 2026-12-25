"""Paints assets/effects/marks.png: what bullets, blood and bangs leave on a surface, 8 x 4 cells of 128 px.

    py tools/textures/marks.py

R = how light (128 = the mark's own color, more is lighter), G = how thick it lies (what shines while wet), A = cover.
Top of a cell = the way a mark points: down the throw for spray and drops, up a wall. The order is Cell in src/view/marks.gd.
"""
import os

import numpy as np
from PIL import Image

N, COLS, ROWS = 128, 8, 4
OUT = os.path.join(os.path.dirname(__file__), "..", "..", "assets", "effects", "marks.png")
V, U = np.mgrid[0:N, 0:N] / (N - 1) * 2 - 1        # -1 .. 1, V down
R, A = np.hypot(U, V), np.arctan2(V, U)


def smooth(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def noise(r, fx, fy=None, octaves=3):
    """0 .. 1, about fx lumps across and fy down."""
    out, amp, total = np.zeros((N, N)), 1.0, 0.0
    fy = fy or fx
    for o in range(octaves):
        gx, gy = max(int(fx * 2 ** o), 1), max(int(fy * 2 ** o), 1)
        g = r.random((gy + 2, gx + 2))
        x, y = (U + 1) / 2 * gx, (V + 1) / 2 * gy
        ix, iy = x.astype(int), y.astype(int)
        tx, ty = smooth(0, 1, x - ix), smooth(0, 1, y - iy)
        out += amp * ((g[iy, ix] * (1 - tx) + g[iy, ix + 1] * tx) * (1 - ty) + (g[iy + 1, ix] * (1 - tx) + g[iy + 1, ix + 1] * tx) * ty)
        total += amp
        amp *= 0.5
    return out / total


def ragged(r, n, by):
    """A radius that wobbles round the clock."""
    return 1 + by * sum(np.sin(A * k + r.random() * 6.28) * r.uniform(0.4, 1) / k ** 0.6 for k in range(2, n)) / 2


def dot(x, y, r, soft=0.02, long=1.0, turn=0.0):
    c, s = np.cos(turn), np.sin(turn)
    a, b = (U - x) * c + (V - y) * s, -(U - x) * s + (V - y) * c
    d = np.hypot(a, b / long)
    return smooth(r + soft, r - soft, d)


def dome(cover):
    """Liquid stands thicker in the middle than at its edge."""
    b = cover.copy()
    for _ in range(10):
        b = (b + np.roll(b, 1, 0) + np.roll(b, -1, 0) + np.roll(b, 1, 1) + np.roll(b, -1, 1)) / 5
    return np.clip(b * 1.3 - 0.3, 0, 1) * cover


def liquid(cover, mottle=0.0, edge=0.25):
    t = dome(cover)
    return 1 + edge * (1 - t) - 0.12 * t + mottle, t, cover


def hole_metal(r):
    rag = R * ragged(r, 6, 0.06)
    lip = smooth(0.48, 0.38, rag) * smooth(0.26, 0.34, rag)
    bare = smooth(0.86, 0.5, rag * (0.8 + 0.4 * noise(r, 9)))
    dark = smooth(0.33, 0.28, rag)
    return np.where(dark > 0.5, 0.03, 0.8 + 1.0 * lip * (0.7 + 0.3 * np.sin(A + 2.2))), lip, np.maximum(dark, np.maximum(lip, bare * 0.7))


def hole_torn(r):
    rag = R * ragged(r, 14, 0.42)
    dark = smooth(0.36, 0.3, rag)
    paper = smooth(0.66, 0.56, rag * (0.85 + 0.3 * noise(r, 14)))
    return np.where(dark > 0.5, 0.05, 1.05 + 0.6 * smooth(0.36, 0.5, rag)), 0 * R, np.maximum(dark, paper * 0.95)


def hole_spall(r):
    rag = R * ragged(r, 11, 0.24)
    bowl = smooth(0.86, 0.72, rag * (0.9 + 0.2 * noise(r, 12)))
    facet = np.round(noise(r, 6) * 5) / 5
    light = 0.7 + 0.75 * facet + 0.35 * np.clip(-(U * 0.4 + V * 0.9), -1, 1) * smooth(0.2, 0.7, R)
    pit = smooth(0.26, 0.12, rag)
    return light * (1 - 0.93 * pit), 0 * R, np.maximum(bowl * 0.95, pit)


def hole_splinter(r):
    fiber = noise(r, 34, 3)
    dark = smooth(0.24, 0.2, np.hypot(U * 1.2, V * 0.9) * ragged(r, 9, 0.2))
    split = np.zeros((N, N))
    for _ in range(11):
        x, up, w = r.normal(0, 0.13), r.uniform(0.35, 0.92), r.uniform(0.04, 0.09)
        for side in (-1, 1):
            t = np.clip(V * side / (up * r.uniform(0.6, 1)), 0, 1)
            split = np.maximum(split, (V * side > -0.05) * (t < 1) * smooth(w, w * 0.4, np.abs(U - x * (1 + t)) + w * t))
    return np.where(dark > 0.5, 0.05, 0.75 + 0.9 * fiber), 0 * R, np.maximum(dark, split * 0.95)


def splat(r):
    cover = smooth(1.02, 0.94, R / 0.46 / ragged(r, 13, 0.5))
    for _ in range(26):
        a, d = r.uniform(0, 6.28), r.uniform(0.42, 0.92)
        s = r.uniform(0.015, 0.07) * (1.25 - d)
        cover = np.maximum(cover, dot(np.cos(a) * d, np.sin(a) * d, s * 1.2, 0.012, r.uniform(1, 2.6), a - np.pi / 2))
    return liquid(cover, 0.1 * (noise(r, 7) - 0.5))


def pool(r):
    rag = R * ragged(r, 7, 0.17) * (0.95 + 0.1 * noise(r, 5))
    cover = smooth(0.86, 0.83, rag)
    skin = noise(r, 5)
    return 0.82 + 0.35 * smooth(0.7, 0.86, rag) + 0.16 * (skin - 0.5), smooth(0.86, 0.6, rag), cover


def scorch(r):
    ray = noise(r, 3) * 0.5 + 0.5 * (0.5 + 0.5 * np.sin(A * 17 + 6 * noise(r, 4)))
    d = R * (0.8 + 0.42 * ray)
    return 0.5 + 0.9 * noise(r, 12) * smooth(0.1, 0.7, R), 0 * R, np.clip(smooth(1.0, 0.12, d) ** 1.2 * (0.85 + 0.25 * noise(r, 18)), 0, 1)


def sole(r):
    waist = 0.25 + 0.13 * smooth(0.1, -0.35, V) + 0.05 * smooth(0.35, 0.7, V)
    side = np.abs(U - 0.05 * smooth(0.2, -0.6, V))
    shape = smooth(waist + 0.03, waist, side) * smooth(1.0, 0.97, np.where(V < 0, ((V + 0.35) / 0.58) ** 2 + (side / 0.42) ** 2, ((V - 0.45) / 0.46) ** 2 + (side / 0.36) ** 2))
    lug = (np.sin(V * 34 + np.abs(U) * 14) > -0.35) * 1.0
    gap = smooth(0.05, 0.08, np.abs(V - 0.17))
    cover = shape * lug * gap * smooth(0.22, 0.42, noise(r, 9))
    return liquid(cover, 0, 0.15)


def smear(r):
    w = 0.62 + 0.2 * (noise(r, 2, 5) - 0.5)
    cover = smooth(w + 0.1, w - 0.06, np.abs(U)) * smooth(1.0, 0.85, np.abs(V)) * smooth(0.24, 0.62, noise(r, 26, 2) + 0.25 * smooth(-0.6, 0.9, V))
    return liquid(cover, 0.3 * (noise(r, 30, 2) - 0.5))


def shards(r):
    light, cover = np.ones((N, N)), np.zeros((N, N))
    for _ in range(46):
        x, y = np.clip(r.normal(0, 0.36, 2), -0.85, 0.85)
        s, t = r.uniform(0.03, 0.12), r.uniform(0, 6.28)
        inside = np.ones((N, N), bool)
        for k in range(3):
            a = t + k * 2.09 + r.uniform(-0.5, 0.5)
            inside &= (U - x) * np.cos(a) + (V - y) * np.sin(a) < s * r.uniform(0.25, 0.8)
        light = np.where(inside, r.uniform(0.5, 1.9), light)
        cover = np.where(inside, r.uniform(0.45, 0.95), cover)
    return light, cover, cover


def soot_up(r):
    y = (1 - V) / 2                                 # 0 at the floor .. 1
    flame = noise(r, 6, 2) * 0.6 + noise(r, 14, 4) * 0.4
    d = np.abs(U) / (0.92 - 0.4 * y) + 0.7 * (flame - 0.5)
    return 0.6 + 0.6 * flame, 0 * R, smooth(1.0, 0.25, d) * smooth(1.0, 0.35, y + 0.5 * (flame - 0.5)) * smooth(1, 0.94, np.abs(U)) * smooth(-1, -0.9, V)


def hole_glass(r):
    line = np.zeros((N, N))
    for _ in range(15):
        a, far = r.uniform(0, 6.28), r.uniform(0.45, 0.97)
        bend = np.angle(np.exp(1j * (A - a - 0.22 * np.sin(R * r.uniform(5, 11) + a) * R)))
        line = np.maximum(line, smooth(0.018, 0.005, np.abs(bend) * R) * smooth(far, far - 0.2, R) * (np.abs(bend) < 1))
    for ring in (0.3, 0.5):
        line = np.maximum(line, smooth(0.02, 0.006, np.abs(R * ragged(r, 9, 0.14) - ring)) * (noise(r, 5) > 0.45) * 0.8)
    crush = smooth(0.22, 0.12, R * ragged(r, 12, 0.3))
    dark = smooth(0.1, 0.07, R)
    return np.where(dark > 0.5, 0.03, 1.4 + 0.5 * noise(r, 30)), line, np.maximum(dark, np.maximum(line * 0.85, crush * 0.9))


def wound(r):
    rag = R * ragged(r, 9, 0.28)
    core = smooth(0.2, 0.12, rag)
    cover = smooth(0.85, 0.5, rag) * (0.75 + 0.25 * noise(r, 9))
    return 1.15 - 0.95 * core, smooth(0.6, 0.2, rag), np.maximum(core, cover)


def crater(r):
    rag = R * ragged(r, 10, 0.2)
    clods = noise(r, 13)
    return 0.45 + 0.9 * smooth(0.2, 0.6, rag) * clods + 0.25 * smooth(0.7, 0.4, rag) * np.clip(-V, 0, 1), 0 * R, np.clip(smooth(0.95, 0.35, rag + 0.5 * (clods - 0.5)), 0, 1)


def spray(r):
    cover = np.zeros((N, N))
    for _ in range(170):
        d, a = r.random() ** 0.75 * 1.75, r.normal(0, 0.33)
        x, y = np.sin(a) * d, 0.86 - np.cos(a) * d
        if abs(x) > 0.93 or y < -0.93:
            continue
        s = max(r.lognormal(-3.75, 0.5) * (1.35 - 0.45 * d), 0.009)
        long = 1 + d * r.uniform(0.7, 2.1)
        cover = np.maximum(cover, dot(x, y, s, 0.011, long, a))
        if s > 0.022:                               # the head of a drop that ran on ahead
            cover = np.maximum(cover, dot(x + np.sin(a) * s * long * 1.6, y - np.cos(a) * s * long * 1.6, s * 0.4, 0.01, 1.4, a))
    return liquid(cover)


def drip(r):
    cover = np.zeros((N, N))
    for k in range(6):
        x, w, end = -0.5 + k * 0.2 + r.uniform(-0.07, 0.07), r.uniform(0.018, 0.045), r.choice([r.uniform(-0.5, 0.2), r.uniform(0.2, 0.88)])
        cover = np.maximum(cover, dot(x, -0.84, w * r.uniform(1.4, 2.6), 0.015, r.uniform(0.7, 1.3)))
        way = x + 0.02 * np.sin(V * r.uniform(4, 9) + k)
        cover = np.maximum(cover, smooth(w + 0.012, w - 0.004, np.abs(U - way) * (1 + 0.3 * smooth(-0.8, end, V))) * (V > -0.85) * (V < end))
        cover = np.maximum(cover, dot(x + 0.02 * np.sin(end * 6 + k), end, w * 1.5, 0.012, 1.5))
    return liquid(cover)


def wipe(r):
    w = 0.7 - 0.22 * (V + 1) / 2 + 0.16 * (noise(r, 2, 4) - 0.5)
    streak = noise(r, 34, 1, 2) * 0.7 + noise(r, 9, 6) * 0.3
    cover = smooth(w + 0.05, w - 0.05, np.abs(U)) * smooth(-0.97, -0.86, V + 0.12 * (noise(r, 8, 1) - 0.5)) * smooth(0.99, 0.9, V)
    cover = cover * smooth(0.18 + 0.2 * (V + 1) / 2, 0.55, streak)
    return liquid(cover, 0.3 * (streak - 0.5))


def trail(r):
    cover = np.zeros((N, N))
    for k in range(6):
        x, y, s = r.uniform(-0.3, 0.3), -0.8 + k * 0.32 + r.uniform(-0.07, 0.07), r.uniform(0.055, 0.15)
        d = np.hypot(U - x, V - y)
        crown = 1 + 0.06 * np.sin(np.arctan2(V - y, U - x) * r.integers(7, 13) + r.random() * 6)
        cover = np.maximum(cover, smooth(s * crown + 0.012, s * crown - 0.008, d))
        for _ in range(4):
            a, far = r.uniform(0, 6.28), s * r.uniform(1.6, 2.6)
            cover = np.maximum(cover, dot(x + np.cos(a) * far, y + np.sin(a) * far, r.uniform(0.01, 0.022), 0.01))
    return liquid(cover)


def mist(r):
    cover = np.zeros((N, N))
    for _ in range(300):
        a, d = r.uniform(0, 6.28), abs(r.normal(0, 0.4))
        if d < 0.95:
            cover = np.maximum(cover, dot(np.cos(a) * d, np.sin(a) * d, r.uniform(0.006, 0.02), 0.011) * r.uniform(0.6, 1))
    return liquid(cover)


def hand(r):
    cover = smooth(1.04, 0.96, (np.abs(U / 0.36) ** 2.6 + np.abs((V - 0.3) / 0.38) ** 2.6))
    for x, tip, a in ((-0.29, -0.42, -0.16), (-0.1, -0.68, -0.04), (0.1, -0.64, 0.06), (0.28, -0.4, 0.18)):
        for t in np.linspace(0, 1, 12):
            if 0.42 < t < 0.5:                      # the crease of a finger leaves nothing
                continue
            cover = np.maximum(cover, dot(x + np.sin(a) * t * 0.25, 0.02 + (tip - 0.02) * t, 0.082 - 0.014 * t, 0.012))
    for t in np.linspace(0, 1, 10):
        cover = np.maximum(cover, dot(0.33 + 0.27 * t, 0.36 - 0.34 * t, 0.085 - 0.015 * t, 0.012))
    drag = smooth(0.3, 0.55, noise(r, 24, 1, 2)) * smooth(0.98, 0.5, V) * (V > 0.45) * (np.abs(U) < 0.32)
    cover = np.maximum(cover * smooth(0.16, 0.42, noise(r, 8)), drag * 0.8)
    return liquid(cover)


def grit(r):
    cover = 0.4 * smooth(1.0, 0.1, R + 0.5 * (noise(r, 5) - 0.5))
    light = np.full((N, N), 1.05)
    for _ in range(170):
        x, y = np.clip(r.normal(0, 0.36, 2), -0.93, 0.93)
        c = dot(x, y, r.uniform(0.008, 0.032), 0.009, r.uniform(1, 1.6), r.uniform(0, 3))
        light = np.where(c > 0.4, r.uniform(0.55, 1.5), light)
        cover = np.maximum(cover, c)
    return light, 0 * R, cover


def wash(r):
    return 1.05 + 0.3 * (noise(r, 5) - 0.5), 0.3 + 0 * R, 0.8 * smooth(0.98, 0.3, R * ragged(r, 6, 0.2) + 0.4 * (noise(r, 4) - 0.5))


def drop(r):
    body = np.hypot(U / 0.3, (V - 0.36) / 0.5)
    cover = np.maximum(smooth(1.04, 0.94, body), smooth(0.012, -0.012, np.abs(U) - 0.13 * np.clip((V + 0.72) / 0.8, 0, 1)) * (V < 0.2) * (V > -0.72))
    return liquid(np.maximum(cover, dot(0.0, -0.84, 0.055, 0.012)))


def round_drop(r):
    s = 0.5 * (1 + 0.07 * np.sin(A * 13 + 1) + 0.05 * np.sin(A * 8))
    cover = smooth(s + 0.02, s - 0.02, R)
    for _ in range(9):
        a, d = r.uniform(0, 6.28), r.uniform(0.66, 0.9)
        cover = np.maximum(cover, dot(np.cos(a) * d, np.sin(a) * d, r.uniform(0.02, 0.05), 0.015))
    return liquid(cover)


CELLS = [hole_metal, hole_torn, hole_spall, hole_splinter, splat, splat, splat, pool,
         scorch, sole, smear, shards, soot_up, hole_glass, wound, crater,
         spray, spray, drip, drip, wipe, trail, mist, hand,
         grit, wash, drop, round_drop]


def main():
    img = np.zeros((N * ROWS, N * COLS, 4), np.uint8)
    img[..., 0] = 128
    edge = smooth(1.0, 0.95, np.maximum(np.abs(U), np.abs(V)))         # nothing touches the next cell
    for i, paint in enumerate(CELLS):
        light, thick, cover = paint(np.random.default_rng(100 + i))
        cell = np.dstack(np.broadcast_arrays(light * 0.5, thick, 0 * R, cover * edge))
        y, x = i // COLS * N, i % COLS * N
        img[y:y + N, x:x + N] = (np.clip(cell, 0, 1) * 255 + 0.5).astype(np.uint8)
    os.makedirs(os.path.dirname(OUT), exist_ok=True)
    Image.fromarray(img, "RGBA").save(OUT)


if __name__ == "__main__":
    main()
