"""Weaves the rugs that lie in rooms: layer `rugs` of the prints set (assets/materials/p_rugs_c.png), five big ones and two runners, and
their rows in tools/blender/prints.json (weave_0 ... weave_4, runner_0, runner_1). A pattern is drawn knot by knot, one quarter of it,
turned over for the rest, and every knot gets its own bit of dye. No fonts, so it runs anywhere:

    python tools/textures/rugs.py [preview.jpg]
"""
import json
import math
import os
import random
import sys

import numpy as np
from PIL import Image, ImageDraw

ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))
OUT = os.path.join(ROOT, "assets", "materials")
SIZE, LAYER, GAP = 2048, 8, 8
W, H = 504, 332                        # in knots, two pixels each


def rgb(c):
    return tuple(int(c[i:i + 2], 16) for i in (0, 2, 4))


def four(im):
    """Its upper left quarter, turned over to the other three."""
    w, h = im.size
    q = im.crop((0, 0, w // 2, h // 2))
    im.paste(q.transpose(Image.FLIP_LEFT_RIGHT), (w - w // 2, 0))
    im.paste(im.crop((0, 0, w, h // 2)).transpose(Image.FLIP_TOP_BOTTOM), (0, h - h // 2))
    return im


def diamond(d, x, y, a, b, c):
    d.polygon([(x - a, y), (x, y - b), (x + a, y), (x, y + b)], fill=rgb(c))


def bloom(d, x, y, s, c, core, n=8):
    """A flower from above."""
    for i in range(n):
        t = i / n * math.tau
        px, py = x + math.cos(t) * s * .62, y + math.sin(t) * s * .62
        d.ellipse((px - s * .36, py - s * .36, px + s * .36, py + s * .36), fill=rgb(c))
    d.ellipse((x - s * .34, y - s * .34, x + s * .34, y + s * .34), fill=rgb(core))


def borders(d, w, h, bands):
    """Bands from the edge in: (how wide, color). Returns how far in the field begins."""
    at = 0
    for wide, c in bands:
        d.rectangle((at, at, w - 1 - at, h - 1 - at), fill=rgb(c))
        at += wide
    return at


def along(w, h, inset, step):
    """Places along a border, evenly, corners among them."""
    nx, ny = max(round((w - inset * 2) / step), 2), max(round((h - inset * 2) / step), 2)
    out = [(inset + (w - inset * 2) * i / nx, inset) for i in range(nx + 1)]
    return out + [(inset, inset + (h - inset * 2) * i / ny) for i in range(1, ny)]


def persian(r, w, h, red, blue, sand, cream, green):
    im = Image.new("RGB", (w, h))
    d = ImageDraw.Draw(im)
    f = borders(d, w, h, [(5, blue), (3, cream), (9, red), (2, cream), (30, blue), (2, cream), (9, green), (3, sand), (0, red)][:9 if h > 200 else 4])
    d.rectangle((f, f, w - 1 - f, h - 1 - f), fill=rgb(red))
    for i, (x, y) in enumerate(along(w, h, 34, 27) if h > 200 else []):      # the wide band: flowers and leaves in turn
        if i % 2 == 0:
            bloom(d, x, y, 10, sand, red)
        else:
            diamond(d, x, y, 11, 11, green)
            diamond(d, x, y, 6, 6, cream)
    for x, y in along(w, h, 12, 9) + (along(w, h, 56, 9) if h > 200 else []):
        diamond(d, x, y, 3, 3, sand)
    for i in range(210):               # vines and small flowers all over the field
        x, y = f + 8 + (i * 61.8) % (w / 2 - f), f + 8 + (i * 38.1 + i * i * .37) % (h / 2 - f)
        c = (blue, sand, green, cream)[i % 4]
        if i % 3:
            d.arc((x - 9, y - 7, x + 9, y + 7), i * 47 % 360, i * 47 % 360 + 200, fill=rgb(c), width=2)
        else:
            bloom(d, x, y, 6, c, red, 6)
    cx, cy = w / 2, h / 2
    q = min(1.0, h / H * 1.12)
    for a, b, c in ((150, 92, cream), (146, 88, blue), (112, 68, sand), (108, 64, red), (66, 42, cream), (62, 38, green), (34, 22, sand), (24, 15, blue)):
        p = []                         # a medallion with a scalloped edge
        for i in range(240):
            t = i / 240 * math.tau
            k = 1 + .075 * abs(math.sin(t * 8)) - .10 * abs(math.sin(t * 2))
            p.append((cx + math.cos(t) * a * k * q * (1.25 if q < 1 else 1), cy + math.sin(t) * b * k * q))
        d.polygon(p, fill=rgb(c))
    for i in range(16):
        t = i / 16 * math.tau
        if q == 1:
            bloom(d, cx + math.cos(t) * 124, cy + math.sin(t) * 76, 7, (sand, cream)[i % 2], red, 6)
            bloom(d, cx + math.cos(t) * 84, cy + math.sin(t) * 52, 5, (cream, sand)[i % 2], blue, 6)
    if q < 1:                          # a runner: no room for corners, two more medallions
        for a, c in ((26, cream), (23, blue), (14, sand), (8, red)):
            diamond(d, f + 62, cy, a * 1.6, a, c)
        return four(im)
    # a quarter of it in every corner
    for a, c in ((74, cream), (70, blue), (50, sand), (46, green), (22, red)):
        d.pieslice((f - a, f - a, f + a, f + a), 0, 90, fill=rgb(c))
    for i in range(5):
        t = math.pi / 2 * (i + .5) / 5
        bloom(d, f + math.cos(t) * 59, f + math.sin(t) * 59, 6, sand, red, 6)
    return four(im)


def kilim(r, w, h):
    im = Image.new("RGB", (w, h), rgb("d8c4a0"))
    d = ImageDraw.Draw(im)
    cs = ["a8402c", "26444e", "d89a3c", "efe4cc", "5c3226", "4f7a72"]
    x = 0
    for k, wide in enumerate((12, 6, 34, 6, 22, 6, 46, 6, 22, 6, 86, 20)):
        a, b = cs[(k * 5 + 1) % 6], cs[(k * 3) % 6]
        d.rectangle((x, 0, x + wide, h), fill=rgb(a if wide > 6 else "efe4cc"))
        if wide > 6:
            n = max(2, round(h / (wide * 1.1)))
            for i in range(-1, n + 1):
                y = h * (i + .5) / n
                if k % 4 == 2:
                    for q, c in ((1, b), (.66, "efe4cc"), (.36, cs[(k + 2) % 6])):      # stepped diamonds
                        for s in range(6):
                            m = wide * .5 * q * (6 - s) / 6
                            e = h / n * .5 * q * (s + 1) / 6
                            d.rectangle((x + wide / 2 - m, y - e, x + wide / 2 + m, y + e), fill=rgb(c))
                else:
                    d.polygon([(x, y - h / n / 2), (x + wide, y), (x, y + h / n / 2)], fill=rgb(b))
        x += wide
    return four(im)


def shapes(r, w, h):
    """The sixties: soft squares in squares."""
    im = Image.new("RGB", (w, h), rgb("c9b48a"))
    d = ImageDraw.Draw(im)
    cs = ["2f5a5e", "c4622d", "e0a840", "6d7a3c", "efe2c4", "7a3a24"]
    n = 6
    for i in range(n):
        for j in range(4):
            x, y, a, b = w * i / n, h * j / 4, w / n, h / 4
            k = (i * 7 + j * 5 + (i * j) % 3) % 6
            d.rectangle((x, y, x + a, y + b), fill=rgb(cs[k]))
            for q in range(1, 4):
                m = q * a * .125
                d.rounded_rectangle((x + m, y + m, x + a - m, y + b - m), 6 + q * 5, fill=rgb(cs[(k + q * (1 + j % 2)) % 6]))
    return im


def coast(r, w, h):
    """Bold bands, points and arrows in wool, the way blankets go around here."""
    im = Image.new("RGB", (w, h), rgb("d9cdb4"))
    d = ImageDraw.Draw(im)
    for x0, x1, c in ((0, 14, "1e2a30"), (22, 30, "8c2f24"), (38, 118, "2c4a52"), (126, 132, "d89a3c"), (140, 146, "8c2f24"), (156, 252, "9c3626")):
        d.rectangle((x0, 0, x1, h), fill=rgb(c))
    for j in range(9):
        y = h * (j + .5) / 8 - h / 16
        for s, c in ((1, "e8dcc0"), (.68, "d89a3c"), (.38, "1e2a30")):
            for q in range(7):
                m, e = 38 * s * (7 - q) / 7, h / 17 * s * (q + 1) / 7
                d.rectangle((78 - m, y - e, 78 + m, y + e), fill=rgb(c))
    for s, c in ((1, "1e2a30"), (.86, "e8dcc0"), (.66, "2c4a52"), (.42, "d89a3c"), (.2, "9c3626")):
        for q in range(12):
            m, e = 92 * s * (12 - q) / 12, h * .47 * s * (q + 1) / 12
            d.rectangle((252 - m, h / 2 - e, 252 + m, h / 2 + e), fill=rgb(c))
    return four(im)


def faded(r, w, h):
    """An old one, worn pale where people walk."""
    im = persian(r, w, h, "7a5a64", "46566a", "b8a48c", "d6ccba", "74807a")
    a = np.asarray(im).astype(float)
    small = np.array([[r.random() for _ in range(14)] for _ in range(10)])
    m = np.asarray(Image.fromarray((small * 255).astype("uint8")).resize((w, h), Image.BICUBIC)).astype(float) / 255
    a += (np.array(rgb("b4a898")) - a) * (m[..., None] ** 1.5 * .85)
    return Image.fromarray(a.astype("uint8"))


def woven(im, seed):
    """Every knot two pixels, dye that varies by row, and grooves between them."""
    g = np.random.default_rng(seed)
    a = np.asarray(im).astype(float)
    h, w = a.shape[:2]
    a *= 1 + g.normal(0, .045, (h, w, 1)) + np.repeat(g.normal(0, .025, (h, 1, 1)), w, 1)
    a = a.repeat(2, 0).repeat(2, 1)
    yy, xx = np.mgrid[0:h * 2, 0:w * 2]
    a *= (1 - .16 * (yy % 2) - .07 * ((xx + yy // 2) % 2))[..., None]
    return Image.fromarray((a.clip(0, 255).astype("uint8") & 0xF8) | 4)


def main():
    r = random.Random(11)
    big = [persian(r, W, H, "7c1f1c", "1d2b48", "c8a26a", "e6d6b2", "3f5a48"), kilim(r, W, H), shapes(r, W, H), coast(r, W, H), faded(r, W, H)]
    thin = [persian(r, 504, 158, "7c1f1c", "1d2b48", "c8a26a", "e6d6b2", "3f5a48"), coast(r, W, H).crop((0, 80, 504, 238))]
    with open(os.path.join(ROOT, "tools", "blender", "prints.json"), encoding="utf-8") as f:
        table = {k: v for k, v in json.load(f).items() if v[0] != LAYER}
    sheet = Image.new("RGB", (SIZE, SIZE), (128, 128, 128))
    places = [("weave_%d" % i, im, 8 + (i % 2) * 1024, 8 + (i // 2) * 680) for i, im in enumerate(big)]
    places += [("runner_%d" % i, im, 1032, 1368 + i * 332) for i, im in enumerate(thin)]
    for i, (name, im, x, y) in enumerate(places):
        p = woven(im, i)
        w, h = p.size
        sheet.paste(p.resize((w + GAP, h + GAP)), (x - GAP // 2, y - GAP // 2))
        sheet.paste(p, (x, y))
        table[name] = [LAYER, *(round(v / SIZE, 6) for v in (x, y, x + w, y + h)), w, h]
    sheet.convert("RGBA").save(os.path.join(OUT, "p_rugs_c.png"), optimize=True)
    Image.new("RGBA", (64, 64), (128, 128, 128, 255)).save(os.path.join(OUT, "p_rugs_n.png"))
    with open(os.path.join(ROOT, "tools", "blender", "prints.json"), "w", encoding="utf-8", newline="\n") as f:
        json.dump(dict(sorted(table.items())), f, separators=(",", ":"))
    if len(sys.argv) > 1:
        sheet.resize((1200, 1200)).save(sys.argv[1])


main()
