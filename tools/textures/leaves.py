"""Paints assets/effects/leaves.png: what the crowns of trees and bushes are made of, two cells of 1024 px side by side.

    py tools/textures/leaves.py

Left: a tuft of broad leaves, seen from outside the crown. Right: a spray of fir, stem at the bottom. Gray (the tree brings the color),
A = where there is any. src/render/foliage.gdshader draws them.
"""
import os

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

N, S = 1024, 2                         # px, drawn this many times bigger
OUT = os.path.join(os.path.dirname(__file__), "..", "..", "assets", "effects", "leaves.png")


def leaf(d, x, y, turn, long, light):
    """A pointed leaf with a crease: one half catches more light."""
    c, s = np.cos(turn), np.sin(turn)
    out = [(0, 0), (0.10, 0.10), (0.14, 0.27), (0.26, 0.24), (0.36, 0.38), (0.47, 0.26), (0.66, 0.27), (0.72, 0.14), (1, 0)]      # with teeth
    at = lambda u, v: (x + (u * c - v * s) * long, y + (u * s + v * c) * long)
    for side, k in ((1, 1.0), (-1, 0.8)):
        g = int(np.clip(light * k, 0, 1) * 255)
        d.polygon([at(u, v * side) for u, v in out], fill=(g, g, g, 255))
    g = int(np.clip(light * 1.25, 0, 1) * 255)
    d.line([at(0, 0), at(0.95, 0)], fill=(g, g, g, 255), width=2)


def tuft(r):
    im = Image.new("RGBA", (N * S, N * S), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    m = N * S / 2
    # Twigs that come out of the middle and fork, leaves along each: thick inside, ragged with sky between them at the rim.
    for layer in range(3):               # from the back to the front: darker first
        for k in range(17):
            a = 2 * np.pi * (k + r.random()) / 17 + layer
            x, y = m + r.normal(0, 0.10) * m, m + r.normal(0, 0.10) * m
            turn, long = a, m * r.uniform(0.52, 0.86) * (1.0 - 0.10 * layer)
            steps = 15
            path = [(x, y)]
            for i in range(steps):
                turn += r.normal(0, 0.13)
                x, y = x + np.cos(turn) * long / steps, y + np.sin(turn) * long / steps
                path.append((x, y))
            d.line(path, fill=(74, 74, 74, 255), width=5)
            for i, (px, py) in enumerate(path[2:]):
                for side in (-1, 1):
                    out = np.hypot(px - m, py - m) / m
                    g = 0.30 + 0.17 * layer + 0.16 * out + r.uniform(-0.09, 0.09) - (py / m - 1) * 0.12
                    leaf(d, px, py, turn + side * r.uniform(0.4, 1.35), m * r.uniform(0.085, 0.140), g)
            leaf(d, x, y, turn, m * 0.12, 0.5 + 0.14 * layer)
    return im


def spray(r):
    im = Image.new("RGBA", (N * S, N * S), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    w = N * S
    def twig(x, y, turn, long, needles, light, bend=0.0):
        steps = max(int(long / 7), 1)
        for i in range(steps):
            t = i / steps
            px, py = x + np.cos(turn + bend * t) * long * t, y + np.sin(turn + bend * t) * long * t
            for side in (-1, 1):
                a = turn + side * r.uniform(0.7, 1.1)
                n = needles * (1.0 - 0.45 * t) * r.uniform(0.8, 1.15)
                g = int(np.clip(light + r.uniform(-0.12, 0.12) + 0.1 * t, 0, 1) * 255)
                d.line([(px, py), (px + np.cos(a) * n, py + np.sin(a) * n)], fill=(g, g, g, 255), width=6)
        d.line([(x + np.cos(turn + bend * t) * long * t, y + np.sin(turn + bend * t) * long * t) for t in np.linspace(0, 1, 9)], fill=(70, 70, 70, 255), width=7)
    up = -np.pi / 2
    for i in range(20):
        t = i / 20
        y = w * (0.97 - 0.80 * t)
        for side in (-1, 1):
            turn, long = up + side * r.uniform(0.72, 1.02), w * (0.49 - 0.38 * t) * r.uniform(0.66, 1.0)
            y += r.uniform(-0.012, 0.012) * w
            bend = r.normal(0, 0.16)
            for q in (0.38, 0.62):       # twigs of the twig
                if long > w * 0.2:
                    twig(w / 2 + np.cos(turn + bend * q) * long * q, y + np.sin(turn + bend * q) * long * q, turn - side * r.uniform(0.45, 0.7), long * (0.62 - 0.5 * q), w * 0.022, 0.44 + 0.3 * t)
            twig(w / 2, y, turn, long, w * 0.030, 0.5 + 0.3 * t, bend)
    twig(w / 2, w * 0.98, up, w * 0.92, w * 0.030, 0.70)
    return im


def main():
    r = np.random.default_rng(12)
    sheet = Image.new("RGBA", (N * 2, N))
    for i, im in enumerate((tuft(r), spray(r))):
        im = im.resize((N, N), Image.BOX)
        x = np.asarray(im).astype(float)
        # What lies outside takes the color next to it, or every leaf has a dark rim in the distance.
        near = np.asarray(im.filter(ImageFilter.GaussianBlur(28))).astype(float)
        mean = x[..., 0][x[..., 3] > 200].mean()
        fill = np.where(near[..., 3] > 4, near[..., 0] * 255 / np.maximum(near[..., 3], 4), mean)
        a = x[..., 3:] / 255
        g = np.where(a[..., 0] > 0.5, x[..., 0], fill).clip(0, 255)
        a[:6], a[-6:], a[:, :6], a[:, -6:] = 0, 0, 0, 0
        sheet.paste(Image.fromarray(np.dstack([g, g, g, a[..., 0] * 255]).astype(np.uint8)), (i * N, 0))
    sheet.save(OUT)


main()
