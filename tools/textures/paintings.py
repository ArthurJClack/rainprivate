"""Paints the pictures that hang on walls: layer `art` of the prints set (assets/materials/p_art_c.png), four rows of three, and their
rows in tools/blender/prints.json (art_0 ... art_11). A scene is laid out in flat shapes, then painted over with strokes from
broad to fine, the way oil goes on. No fonts, so it runs anywhere:

    python tools/textures/paintings.py [preview.jpg]
"""
import json
import math
import os
import random
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))
OUT = os.path.join(ROOT, "assets", "materials")
SIZE, W, H, GAP = 2048, 664, 496, 8
LAYER = 7


def rgb(c):
    return tuple(int(c[i:i + 2], 16) for i in (0, 2, 4))


def mix(a, b, t):
    return tuple(int(x + (y - x) * t) for x, y in zip(a, b))


def sky(stops):
    im = Image.new("RGB", (W, H))
    d = ImageDraw.Draw(im)
    for y in range(H):
        t = y / H
        for (t0, c0), (t1, c1) in zip(stops, stops[1:]):
            if t0 <= t <= t1:
                d.line((0, y, W, y), mix(rgb(c0), rgb(c1), (t - t0) / max(t1 - t0, 1e-6)))
                break
    return im


def ridge(r, y, high, rough=.55, n=8):
    """A line of hills: heights by halving."""
    p = [r.uniform(-1, 1) for _ in range(2)]
    a = 1.0
    for _ in range(n):
        q = []
        for u, v in zip(p, p[1:]):
            q += [u, (u + v) / 2 + r.uniform(-1, 1) * a * .5]
        p = q + [p[-1]]
        a *= rough
    return [(i * W / (len(p) - 1), y - v * high) for i, v in enumerate(p)]


def fill(d, line, c, bottom=H):
    d.polygon([(0, bottom)] + line + [(W, bottom)], fill=c)


def firs(d, r, line, c, tall, every, light=None):
    x = r.uniform(0, every)
    while x < W:
        y = line[min(int(x / W * (len(line) - 1)), len(line) - 1)][1]
        h = tall * r.uniform(.6, 1.25)
        for i in range(6):
            t = i / 6
            w = h * .20 * (1 - t) + 1
            d.polygon([(x - w, y - h * t + h * .06), (x + w, y - h * t + h * .06), (x, y - h * (t + .26))], fill=mix(c, rgb(light), .12 * i) if light else c)
        x += every * r.uniform(.5, 1.5)


def glow(im, x, y, size, c, k):
    m = Image.new("L", (W, H), 0)
    ImageDraw.Draw(m).ellipse((x - size, y - size, x + size, y + size), fill=int(255 * k))
    return Image.composite(Image.new("RGB", (W, H), rgb(c)), im, m.filter(ImageFilter.GaussianBlur(size * .5)))


def mirrored(im, y, k, tint):
    """Water below y shows what is over it."""
    up = im.crop((0, max(2 * y - H, 0), W, y)).transpose(Image.FLIP_TOP_BOTTOM).resize((W, H - y))
    a = np.asarray(up).astype(float)
    rows = np.arange(a.shape[0])
    out = np.stack([np.roll(a[i], int(3 * math.sin(i * .9) * (1 + i * .03)), 0) for i in rows])
    out = out * (1 - k) + np.array(rgb(tint)) * k
    im.paste(Image.fromarray(out.clip(0, 255).astype("uint8")), (0, y))
    return im


def mountain(r):
    im = sky([(0, "3d5a80"), (.35, "9a8fb0"), (.55, "f0b090"), (1, "f6d8a8")])
    d = ImageDraw.Draw(im)
    for i in range(16):
        x, y = r.uniform(0, W), r.uniform(20, 150)
        d.ellipse((x, y, x + r.uniform(60, 190), y + r.uniform(5, 14)), fill=mix(rgb("f4c8b0"), rgb("8a86a8"), r.random()))
    top, peak = (360, 92), []
    for i in range(61):
        t = i / 60
        x = 90 + t * 540
        peak.append((x, 330 - 238 * math.exp(-((x - top[0]) / 135) ** 2 * .9) + r.uniform(-5, 5)))
    d.polygon(peak + [(630, 340), (90, 340)], fill=rgb("6d7698"))
    for i in range(240):               # snow, lit from the left
        x = r.uniform(230, 480)
        line = 330 - 238 * math.exp(-((x - top[0]) / 135) ** 2 * .9)
        y = line + r.uniform(0, 1) ** 1.6 * max(270 - line, 0)
        c = rgb("fbe4d8") if x < 352 + (y - 92) * .25 else rgb("a9b2d2")
        d.line((x, y, x + (x - 360) * .10 + r.uniform(-3, 3), y + r.uniform(8, 24)), fill=c, width=r.randrange(3, 8))
    l = ridge(r, 300, 22)
    fill(d, l, rgb("4a5a72"), 345)
    l = ridge(r, 322, 12)
    fill(d, l, rgb("2c4450"), 345)
    firs(d, r, l, rgb("22383e"), 40, 9)
    im = mirrored(im, 345, .22, "4a5a78")
    d = ImageDraw.Draw(im)
    fill(d, ridge(r, 478, 16), rgb("18262a"))
    for x in (40, 78, 122, 590, 628):
        h = r.uniform(170, 260)
        for i in range(9):
            t = i / 9
            w = h * .17 * (1 - t) + 2
            d.polygon([(x - w, 496 - h * t), (x + w, 496 - h * t), (x, 496 - h * (t + .2))], fill=rgb("14231f"))
    return im


def stacks(r):
    im = sky([(0, "274060"), (.3, "c96f4a"), (.48, "f7c870"), (.5, "f9dfa0"), (1, "f9dfa0")])
    im = glow(im, 430, 232, 70, "fff2c8", .9)
    d = ImageDraw.Draw(im)
    d.rectangle((0, 246, W, H), fill=rgb("3a5a70"))
    for i in range(420):
        y = 248 + (r.random() ** 1.5) * 248
        near = (y - 246) / 250
        x = r.gauss(430, 60 + near * 170) if i % 2 else r.uniform(0, W)
        d.line((x, y, x + 12 + near * 70, y), fill=rgb(r.choice(["f7c870", "e09a5a", "274a62", "88a0a8", "1d3a50"])), width=1 + int(near * 6))
    for x, w, h in ((120, 84, 176), (225, 38, 108), (560, 56, 128), (616, 30, 66)):
        p = [(x - w, 262)] + [(x - w * (1 - t) * .9 + r.uniform(-7, 7), 262 - h * t) for t in [i / 8 for i in range(9)]] + [(x + w * (1 - t) * .8 + r.uniform(-7, 7), 262 - h * t) for t in [1 - i / 8 for i in range(9)]] + [(x + w, 262)]
        d.polygon(p, fill=rgb("231f2c"))
        d.line([(a + 4, b) for a, b in p[-9:-1]], fill=rgb("b8683e"), width=5)
        for i in range(4):
            q = x - w * .2 + r.uniform(-w * .2, w * .3)
            d.polygon([(q - 5, 264 - h), (q + 5, 264 - h), (q, 264 - h - r.uniform(14, 28))], fill=rgb("16201c"))
        d.line((x - w - 8, 264, x + w + 8, 264), fill=rgb("f3e2c4"), width=4)
    for y, c in ((430, "cfd8d4"), (462, "eef0e4")):
        d.line([(x, y + 8 * math.sin(x * .021 + y) + r.uniform(-3, 3)) for x in range(-5, W + 9, 9)], fill=rgb(c), width=9)
    d.rectangle((0, 476, W, H), fill=rgb("8a6a50"))
    return im


def ferry(r):
    im = sky([(0, "8fa3a6"), (.45, "c4cbc4"), (1, "b8c0b8")])
    d = ImageDraw.Draw(im)
    fill(d, ridge(r, 206, 26), rgb("a3b2b0"), 250)
    fill(d, ridge(r, 228, 14), rgb("90a29f"), 250)
    d.rectangle((0, 250, W, H), fill=rgb("7f9496"))
    d.polygon([(110, 268), (150, 300), (520, 300), (566, 262), (560, 250), (116, 250)], fill=rgb("2f5a4a"))
    d.rectangle((126, 212, 548, 252), fill=rgb("eceadd"))
    d.rectangle((160, 180, 516, 214), fill=rgb("e2e0d2"))
    d.rectangle((216, 158, 462, 182), fill=rgb("efece0"))
    d.rectangle((236, 136, 290, 160), fill=rgb("e6e3d6"))
    d.rectangle((394, 136, 442, 160), fill=rgb("e6e3d6"))
    d.rectangle((326, 108, 356, 160), fill=rgb("2f5a4a"))
    d.rectangle((326, 116, 356, 124), fill=rgb("e8c070"))
    for y, x0, x1 in ((226, 140, 536), (192, 172, 506), (166, 226, 452)):
        for x in range(x0, x1, 17):
            d.rectangle((x, y, x + 9, y + 9), fill=rgb("f6d27c") if r.random() < .7 else rgb("56686c"))
    d.rectangle((300, 236, 380, 270), fill=rgb("1c2a2c"))
    im = mirrored(im, 302, .45, "6f8688")
    d = ImageDraw.Draw(im)
    for i in range(150):
        y = r.uniform(300, H)
        d.line((x := r.uniform(0, W), y, x + r.uniform(15, 80), y), fill=rgb(r.choice(["a8b8b6", "647c80", "dfe2d6", "8fa3a3"])), width=r.randrange(1, 4))
    for i in range(5):                 # gulls
        x, y = r.uniform(60, 600), r.uniform(30, 120)
        d.line([(x - 13, y - 5), (x - 5, y - 8), (x, y), (x + 5, y - 8), (x + 13, y - 5)], fill=rgb("f4f2ea"), width=3)
    m = Image.new("L", (W, H), 0)
    ImageDraw.Draw(m).rectangle((0, 228, W, 330), fill=80)
    return Image.composite(Image.new("RGB", (W, H), rgb("c9d0ca")), im, m.filter(ImageFilter.GaussianBlur(34)))


def woods(r):
    im = sky([(0, "bcd08a"), (.5, "e6e6a0"), (.75, "6f8a4a"), (1, "33502e")])
    d = ImageDraw.Draw(im)
    for k, (c, n, w) in enumerate((("9fb878", 16, 9), ("6d8a56", 12, 16), ("3f5a38", 8, 28), ("1e2f22", 5, 50))):
        for i in range(n):
            x = (i + r.uniform(.1, .9)) * W / n
            q = w * r.uniform(.7, 1.3)
            foot = 330 + k * 48
            d.polygon([(x - q * .42, -5), (x + q * .42, -5), (x + q * .55, foot), (x + q, foot + 14), (x - q, foot + 14), (x - q * .55, foot)], fill=rgb(c))
            if k > 1:
                for j in range(24):
                    y = r.uniform(0, foot)
                    d.line((x + q * .28, y, x + q * .36, y + 16), fill=mix(rgb(c), rgb("d8e08a"), .5), width=3)
        for i in range(90):
            x, y = r.uniform(0, W), 330 + k * 46 + r.uniform(-14, 40)
            for a in (-1, -.4, .4, 1):
                d.line((x, y, x + a * r.uniform(12, 26), y - r.uniform(4, 18)), fill=mix(rgb(c), rgb("a8c85a"), r.uniform(.15, .6)), width=3)
    m = Image.new("L", (W, H), 0)
    q = ImageDraw.Draw(m)
    for x in (90, 190, 330, 420, 560):
        q.polygon([(x, -5), (x + 34, -5), (x - 90, H), (x - 190, H)], fill=78)
    return Image.composite(Image.new("RGB", (W, H), rgb("fdf6b8")), im, m.filter(ImageFilter.GaussianBlur(9)))


def tail(r):
    im = sky([(0, "7fa8b8"), (.36, "cfe0d8"), (.4, "3f7484"), (1, "123a4c")])
    d = ImageDraw.Draw(im)
    fill(d, ridge(r, 168, 20), rgb("6c93a0"), 200)
    d.rectangle((0, 198, W, H), fill=rgb("2f6476"))
    for i in range(520):
        y = 200 + r.random() ** 1.3 * 296
        n = (y - 200) / 296
        x = r.uniform(-30, W)
        d.arc((x, y, x + 24 + n * 90, y + 8 + n * 22), 190, 350, fill=rgb(r.choice(["5f98a4", "1c4a5c", "a8d0cc", "123a4c"])), width=2 + int(n * 4))
    b = rgb("14181e")
    left = [(332, 330), (318, 250), (300, 206), (250, 158), (176, 132), (120, 138), (164, 160), (206, 196), (250, 214), (292, 214), (330, 200)]
    d.polygon(left + [(W + 4 - x, y) for x, y in left[::-1]], fill=b)
    d.line([(x, y + 4) for x, y in left[3:6]], fill=rgb("5a7480"), width=5)
    d.line([(W + 4 - x, y + 4) for x, y in left[3:6]], fill=rgb("48606e"), width=4)
    for i in range(330):
        a, q = r.uniform(0, math.pi * 2), r.random() ** .7
        x, y = 333 + math.cos(a) * q * 110, 332 + math.sin(a) * q * 20 - (r.random() ** 4) * 60
        s = r.uniform(1.5, 6)
        d.ellipse((x - s, y - s, x + s, y + s), fill=rgb(r.choice(["f4faf4", "cfe4e2", "9cc4c8"])))
    for i in range(70):
        x, y = 333 + r.choice((-1, 1)) * r.uniform(20, 190), r.uniform(165, 320)
        d.line((x, y, x, y + r.uniform(4, 16)), fill=rgb("e0f0ec"), width=2)
    return im


def fields(r):
    im = Image.new("RGB", (W, H), rgb("d8c2a0"))
    d = ImageDraw.Draw(im)
    for box, c in (((36, 30, 628, 170), "b8452c"), ((36, 184, 628, 300), "e0963c"), ((36, 314, 628, 466), "28404e")):
        for i in range(26):
            j = [v + r.uniform(-7, 7) for v in box]
            d.rectangle(j, fill=mix(rgb(c), rgb(r.choice(["f0d8a8", "1a1a1e", c])), r.uniform(0, .16)))
    return im


def circles(r):
    im = Image.new("RGB", (W, H), rgb("ece4d2"))
    d = ImageDraw.Draw(im)
    d.rectangle((0, 330, W, H), fill=rgb("d9c9a8"))
    for x, y, s, c in ((210, 210, 150, "1f3f4e"), (398, 262, 118, "d0562e"), (520, 130, 62, "e0a838"), (330, 120, 44, "7f9a88"), (110, 400, 52, "a83a34")):
        d.ellipse((x - s, y - s, x + s, y + s), fill=rgb(c))
    d.pieslice((60, 60, 360, 360), 40, 150, fill=rgb("3f7484"))
    d.pieslice((280, 144, 516, 380), 200, 300, fill=rgb("eebc98"))
    for a, b, w in (((40, 450), (610, 60), 7), ((120, 30), (470, 470), 4), ((30, 330), (640, 330), 3)):
        d.line(a + b, fill=rgb("1a1c20"), width=w)
    for i in range(7):
        d.line((560 + i * 11, 380, 560 + i * 11, 470), fill=rgb("1a1c20"), width=4)
    return im


def skyline(r):
    im = sky([(0, "0d1428"), (.5, "2a3560"), (.62, "8a5a70"), (1, "8a5a70")])
    d = ImageDraw.Draw(im)
    for i, (c, lo, hi, w) in enumerate((("2f3a5c", 90, 190, 34), ("1a2340", 60, 230, 44), ("0c1122", 40, 130, 56))):
        x = -10
        while x < W:
            b = r.uniform(.6, 1.3) * w
            h = r.uniform(lo, hi) * (.55 + .6 * math.exp(-((x - 350) / 170) ** 2))
            d.rectangle((x, 318 - h, x + b, 318), fill=rgb(c))
            if r.random() < .3:
                d.line((x + b / 2, 318 - h, x + b / 2, 296 - h), fill=rgb(c), width=3)
            for q in range(int(b * h / 150)):
                u, v = x + 4 + r.randrange(max(int((b - 8) / 8), 1)) * 8, 322 - h + 6 + r.randrange(max(int((h - 14) / 11), 1)) * 11
                d.rectangle((u, v, u + 4, v + 6), fill=rgb(r.choice(["f8d888", "f2b45a", "dfe8f0"])))
            x += b + r.uniform(-3, 8)
    im = mirrored(im, 318, .35, "111a30")
    d = ImageDraw.Draw(im)
    for i in range(170):
        y = 322 + r.random() * 174
        x = r.uniform(0, W)
        d.line((x, y, x + r.uniform(8, 46), y), fill=rgb(r.choice(["e8a850", "1a2648", "6a5a80", "0c1226"])), width=r.randrange(1, 4))
    return im


def heron(r):
    im = sky([(0, "e8dcc0"), (.45, "d4d8c4"), (.6, "a8bcb0"), (1, "6f8c84")])
    im = glow(im, 170, 110, 46, "f6b878", .95)
    d = ImageDraw.Draw(im)
    fill(d, ridge(r, 226, 12), rgb("9cb0a8"), 262)
    for i in range(130):
        y = r.uniform(270, H)
        x = r.uniform(-20, W)
        d.line((x, y, x + r.uniform(20, 120), y), fill=rgb(r.choice(["88a49c", "c4d0c0", "5f7e78", "e0c8a0"])), width=r.randrange(2, 5))
    g, dark = rgb("6d8096"), rgb("2a3648")
    d.line([(392, 330), (388, 400), (394, 452)], fill=dark, width=6)
    d.line([(412, 330), (420, 396), (414, 456)], fill=dark, width=6)
    d.polygon([(330, 236), (372, 214), (430, 236), (486, 300), (520, 344), (440, 336), (376, 326), (340, 284)], fill=g)
    for i in range(16):
        d.line((400 + i * 5, 250 + i * 5, 450 + i * 4.4, 300 + i * 3), fill=mix(g, dark, r.uniform(.1, .8)), width=4)
    d.line([(346, 262), (318, 222), (330, 176), (352, 146), (346, 112), (326, 100)], fill=rgb("a8b4bc"), width=17, joint="curve")
    d.ellipse((302, 82, 350, 114), fill=rgb("e4e6e0"))
    d.polygon([(306, 92), (222, 108), (306, 106)], fill=rgb("d8963c"))
    d.line([(318, 88), (352, 94), (392, 112)], fill=dark, width=6)
    d.ellipse((314, 92, 321, 99), fill=rgb("1a1a1a"))
    for i in range(70):
        x = r.choice((r.gauss(80, 60), r.gauss(600, 46)))
        h = r.uniform(120, 300)
        d.line([(x, H), (x + r.uniform(-8, 8), H - h * .6), (x + r.uniform(-26, 26), H - h)], fill=rgb(r.choice(["4a5c3a", "7d8a4a", "2f4030", "a89a58"])), width=4)
        if i % 5 == 0:
            d.line((x, H - h - 6, x + 3, H - h + 26), fill=rgb("5a3a22"), width=9)
    return im


def fern(r):
    im = Image.new("RGB", (W, H), rgb("efe6cf"))
    d = ImageDraw.Draw(im)
    for x0, lean, long, c in ((330, .02, 440, "35573a"), (200, -.42, 330, "5b7a45"), (470, .44, 340, "48693e")):
        n = 26
        for i in range(n):
            t = i / n
            x, y = x0 + lean * t * long * (.4 + t * .6), 480 - t * long
            s = long * .27 * math.sin(math.pi * (t * .86 + .12)) ** .8 * (1 - t * .3)
            for side in (-1, 1):
                a = -.38 - t * .5
                for j in range(9):
                    u = (j + .5) / 9
                    px, py = x + side * s * u * math.cos(a), y + s * u * math.sin(a)
                    q = 9.5 * (1 - u * .75) * (1 - t * .4)
                    d.polygon([(px, py - q * .4), (px + side * q * .9, py - q * 1.3), (px + side * q, py), (px + side * q * .7, py + q * 1.1)], fill=mix(rgb(c), rgb("a8b85a"), r.uniform(0, .45)))
                d.line((x, y, x + side * s * math.cos(a), y + s * math.sin(a)), fill=rgb("2a4028"), width=2)
        d.line([(x0 + lean * t * long * (.4 + t * .6), 480 - t * long) for t in [i / 20 for i in range(21)]], fill=rgb("5a4a2a"), width=5)
    return im


def salmon(r):
    im = sky([(0, "5c7a4c"), (.3, "8ea868"), (.32, "7fb0b0"), (1, "2a6470")])
    d = ImageDraw.Draw(im)
    firs(d, r, [(0, 160)] * 9, rgb("3a5a3a"), 130, 26, "8aa860")
    for i in range(500):
        y = 165 + r.random() * 330
        x = r.uniform(-30, W)
        d.line([(x, y), (x + 30, y + r.uniform(4, 14)), (x + r.uniform(50, 100), y + r.uniform(8, 30))], fill=rgb(r.choice(["cfe4dc", "4f98a0", "2a6470", "8cc4c0", "f2f8f0", "3a7a84"])), width=r.randrange(2, 7))
    for x, y, s in ((60, 330, 60), (580, 270, 74), (500, 460, 84), (190, 480, 60)):
        d.ellipse((x - s, y - s * .6, x + s, y + s * .5), fill=rgb("4a4e4c"))
        d.ellipse((x - s * .8, y - s * .6, x + s * .4, y - s * .1), fill=rgb("7f8680"))
    spine = [(190 + 300 * t, 330 - 190 * math.sin(math.pi * (t * .8 + .12))) for t in [i / 30 for i in range(31)]]
    for i in range(30):
        t = i / 29
        s = 40 * math.sin(math.pi * min(t * .93 + .06, 1)) ** .7 + 5
        x, y = spine[i]
        d.ellipse((x - 13, y - s, x + 13, y + s), fill=rgb("a8402c"))
        d.ellipse((x - 12, y - s, x + 12, y - s * .25), fill=rgb("4c5a38"))
        d.ellipse((x - 11, y + s * .35, x + 11, y + s), fill=rgb("e0a890"))
    x, y = spine[0]
    d.polygon([(x + 6, y), (x - 52, y - 24), (x - 36, y + 12), (x - 46, y + 54)], fill=rgb("5a4430"))
    x, y = spine[-1]
    d.polygon([(x - 8, y - 24), (x + 42, y + 14), (x + 30, y + 26), (x - 8, y + 26)], fill=rgb("4c5a38"))
    d.ellipse((x + 4, y - 8, x + 14, y + 2), fill=rgb("f0d060"))
    x, y = spine[16]
    d.polygon([(x - 22, y - 34), (x + 4, y - 66), (x + 24, y - 34)], fill=rgb("4c4a30"))
    for i in range(160):
        x, y = r.gauss(210, 60), r.gauss(400, 26)
        s = r.uniform(2, 8)
        d.ellipse((x - s, y - s, x + s, y + s), fill=rgb(r.choice(["ffffff", "d8ece8"])))
    return im


def pears(r):
    im = Image.new("RGB", (W, H), rgb("4a3a34"))
    im = glow(im, 180, 160, 190, "7a6048", .8)
    d = ImageDraw.Draw(im)
    d.rectangle((0, 330, W, H), fill=rgb("7a4a2a"))
    d.polygon([(90, 340), (560, 330), (620, 440), (60, 470)], fill=rgb("ddd6c4"))
    for i in range(14):
        d.line((90 + i * 34, 338, 70 + i * 40, 462), fill=rgb(r.choice(["c4bca8", "f2ecdc", "b0a894"])), width=8)
    d.rectangle((452, 120, 540, 384), fill=rgb("26402f"))
    d.polygon([(452, 124), (480, 74), (480, 30), (512, 30), (512, 74), (540, 124)], fill=rgb("26402f"))
    d.rectangle((464, 130, 474, 370), fill=rgb("7f9a78"))
    d.rectangle((452, 212, 540, 300), fill=rgb("e4d8b4"))
    for x, y, s, c, lean in ((190, 362, 62, "b8b040", -8), (308, 382, 66, "c88a34", 10), (396, 392, 46, "a83a28", 0)):
        d.ellipse((x - s * 1.3, y + s * .62, x + s * 1.5, y + s * .98), fill=rgb("8f8470"))
        if s > 50:
            d.ellipse((x - s * .5 + lean, y - s * 1.75, x + s * .5 + lean, y - s * .5), fill=rgb(c))
            d.polygon([(x - s * .5 + lean, y - s * 1.1), (x + s * .5 + lean, y - s * 1.1), (x + s * .9, y - s * .2), (x - s * .9, y - s * .2)], fill=rgb(c))
        for i in range(12):
            t = i / 12
            d.ellipse((x - s + t * s * .7, y - s * .85 + t * s * .5, x + s - t * s * 1.0, y + s * .85 - t * s * .9), fill=mix(mix(rgb(c), rgb("2a1a10"), .45), mix(rgb(c), rgb("fff0b0"), .55), t))
        d.line((x + lean, y - s * (1.7 if s > 50 else .8), x + lean + 9, y - s * (2.05 if s > 50 else 1.2)), fill=rgb("3a2a18"), width=6)
    return im


def painted(im, r, flat=False):
    """Strokes of the colors below them, along the edges, broad ones first."""
    a = np.asarray(im.filter(ImageFilter.GaussianBlur(1.6))).astype(float)
    g = np.asarray(im.convert("L").filter(ImageFilter.GaussianBlur(5))).astype(float)
    gy, gx = np.gradient(g)
    out = im.filter(ImageFilter.GaussianBlur(3)).copy()
    d = ImageDraw.Draw(out)
    for n, long, wide, off in ((2600, 34, 11, 13), (9000, 17, 5, 11), (16000, 9, 2, 10)):
        if flat:
            n //= 3
        for _ in range(n):
            x, y = r.randrange(W), r.randrange(H)
            steep = math.hypot(gx[y, x], gy[y, x])
            if wide > 8 and steep > 3:
                continue
            t = math.atan2(gx[y, x], -gy[y, x]) if steep > .5 else .25 + .5 * math.sin(x * .011 + y * .017)
            t += r.uniform(-.25, .25)
            c = a[y, x] + r.uniform(-off, off) + np.array([r.uniform(-4, 4) for _ in range(3)])
            q = long * r.uniform(.5, 1.2) * (.5 if steep > 6 else 1)
            u, v = math.cos(t) * q * .5, math.sin(t) * q * .5
            d.line((x - u, y - v, x + u, y + v), fill=tuple(int(i) for i in c.clip(0, 255)), width=wide)
    # Thick paint catches light from the upper left; a weave shows where it is thin.
    b = np.asarray(out).astype(float)
    l = b.mean(2)
    relief = (l - np.roll(np.roll(l, 1, 0), 1, 1)).clip(-14, 14) * .55
    yy, xx = np.mgrid[0:H, 0:W]
    weave = ((xx % 4 < 2) ^ (yy % 4 < 2)) * 3.0 - 1.5
    return Image.fromarray((b + relief[..., None] + weave[..., None]).clip(0, 255).astype("uint8"))


SCENES = [mountain, stacks, ferry, woods, tail, fields, circles, skyline, heron, fern, salmon, pears]


def main():
    sheet = Image.new("RGB", (SIZE, SIZE), (128, 128, 128))
    with open(os.path.join(ROOT, "tools", "blender", "prints.json"), encoding="utf-8") as f:
        text = f.read()
    table = {k: v for k, v in json.loads(text).items() if not k.startswith("art_")}
    for i, scene in enumerate(SCENES):
        r = random.Random("%s 3" % scene.__name__)
        im = painted(scene(r), r, scene in (fields, circles))
        x, y = GAP + (i % 3) * (W + GAP * 2), GAP + (i // 3) * (H + GAP * 2)
        sheet.paste(im.resize((W + GAP * 2, H + GAP * 2)), (x - GAP, y - GAP))      # the edge goes on a little, or its neighbor bleeds in
        sheet.paste(im, (x, y))
        table["art_%d" % i] = [LAYER, round(x / SIZE, 6), round(y / SIZE, 6), round((x + W) / SIZE, 6), round((y + H) / SIZE, 6), W, H]
    a = np.asarray(sheet) & 0xF8 | 4                  # nobody sees the last bits under the strokes, and it is half the file
    Image.fromarray(a.astype("uint8")).convert("RGBA").save(os.path.join(OUT, "p_art_c.png"), optimize=True)
    Image.new("RGBA", (64, 64), (128, 128, 128, 255)).save(os.path.join(OUT, "p_art_n.png"))
    with open(os.path.join(ROOT, "tools", "blender", "prints.json"), "w", encoding="utf-8", newline="\n") as f:
        f.write(json.dumps(dict(sorted(table.items())), separators=(",", ":")) + ("\n" if text.endswith("\n") else ""))
    if len(sys.argv) > 1:
        sheet.resize((1400, 1400)).save(sys.argv[1])


main()
