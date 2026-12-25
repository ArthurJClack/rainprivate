"""Paints assets/effects/leaves.png: what the crowns of trees and bushes are made of, two cells of 512 px side by side.

    py tools/textures/leaves.py

Left: a tuft of broad leaves, seen from outside the crown. Right: a spray of fir, stem at the bottom. Gray (the tree brings the color),
A = where there is any. src/render/foliage.gdshader draws them.
"""
import os

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

N, S = 512, 2                          # px, drawn this many times bigger
OUT = os.path.join(os.path.dirname(__file__), "..", "..", "assets", "effects", "leaves.png")


def leaf(d, x, y, turn, long, light):
    """A pointed leaf with a crease: one half catches more light."""
    c, s = np.cos(turn), np.sin(turn)
    out = [(0, 0), (0.18, 0.26), (0.42, 0.33), (0.72, 0.2), (1, 0)]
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
    for k in range(620):                # from the back to the front: darker first
        far = np.sqrt(r.random()) * 0.86
        a = r.random() * 2 * np.pi
        lumps = 0.84 + 0.16 * np.sin(a * 5 + 1.0) * np.cos(a * 2)
        x, y = m + np.cos(a) * far * lumps * m, m + np.sin(a) * far * lumps * m
        depth = k / 620
        leaf(d, x, y, a + r.normal(0, 1.0), m * r.uniform(0.11, 0.17), 0.34 + 0.5 * depth + r.uniform(-0.1, 0.1) - (y / m - 1) * 0.12)
    return im


def spray(r):
    im = Image.new("RGBA", (N * S, N * S), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    w = N * S
    def twig(x, y, turn, long, needles, light):
        steps = int(long / 5)
        for i in range(steps):
            t = i / steps
            px, py = x + np.cos(turn) * long * t, y + np.sin(turn) * long * t
            for side in (-1, 1):
                a = turn + side * r.uniform(0.7, 1.1)
                n = needles * (1.0 - 0.45 * t) * r.uniform(0.8, 1.15)
                g = int(np.clip(light + r.uniform(-0.12, 0.12) + 0.1 * t, 0, 1) * 255)
                d.line([(px, py), (px + np.cos(a) * n, py + np.sin(a) * n)], fill=(g, g, g, 255), width=9)
        d.line([(x, y), (x + np.cos(turn) * long, y + np.sin(turn) * long)], fill=(70, 70, 70, 255), width=6)
    up = -np.pi / 2
    for i in range(17):
        t = i / 17
        y = w * (0.97 - 0.80 * t)
        for side in (-1, 1):
            twig(w / 2, y, up + side * r.uniform(0.85, 1.05), w * (0.49 - 0.37 * t) * r.uniform(0.85, 1.0), w * 0.05, 0.5 + 0.3 * t)
    twig(w / 2, w * 0.98, up, w * 0.92, w * 0.045, 0.72)
    return im


def main():
    r = np.random.default_rng(12)
    sheet = Image.new("RGBA", (N * 2, N))
    for i, im in enumerate((tuft(r), spray(r))):
        im = im.resize((N, N), Image.BOX)
        x = np.asarray(im).astype(float)
        # What lies outside takes the color next to it, or every leaf has a dark rim in the distance.
        near = np.asarray(im.filter(ImageFilter.GaussianBlur(14))).astype(float)
        mean = x[..., 0][x[..., 3] > 200].mean()
        fill = np.where(near[..., 3] > 4, near[..., 0] * 255 / np.maximum(near[..., 3], 4), mean)
        a = x[..., 3:] / 255
        g = np.where(a[..., 0] > 0.5, x[..., 0], fill).clip(0, 255)
        a[:3], a[-3:], a[:, :3], a[:, -3:] = 0, 0, 0, 0
        sheet.paste(Image.fromarray(np.dstack([g, g, g, a[..., 0] * 255]).astype(np.uint8)), (i * N, 0))
    sheet.save(OUT)


main()
