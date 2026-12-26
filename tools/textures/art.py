"""Drawing for covers, labels, posters and signs: motifs that take a palette, and text that fits. Used by prints.py."""
import math
import random

from PIL import Image, ImageDraw, ImageFilter, ImageFont

FONTS = "C:/Windows/Fonts/"
FACE = {
    "sans": "bahnschrift.ttf", "bold": "arialbd.ttf", "black": "ariblk.ttf", "impact": "impact.ttf", "narrow": "framd.ttf",
    "serif": "georgia.ttf", "serifb": "georgiab.ttf", "serifi": "georgiai.ttf", "book": "pala.ttf", "bookb": "palab.ttf", "booki": "palabi.ttf",
    "roman": "times.ttf", "romanb": "timesbd.ttf", "type": "courbd.ttf", "mono": "consolab.ttf", "hand": "segoeprb.ttf", "script": "segoescb.ttf",
    "ink": "Inkfree.ttf", "fancy": "Gabriola.ttf", "round": "trebucbd.ttf", "roundi": "trebucbi.ttf", "comic": "comicbd.ttf", "thin": "corbel.ttf",
    "marker": "comicz.ttf", "soft": "candarab.ttf", "slab": "constanb.ttf", "semi": "seguisb.ttf", "ultra": "seguibl.ttf"}
_fonts = {}


def font(face, size):
    key = (face, int(size))
    if key not in _fonts:
        _fonts[key] = ImageFont.truetype(FONTS + FACE[face], max(int(size), 4))
    return _fonts[key]


def hexc(c):
    if isinstance(c, str):
        c = c.lstrip("#")
        return tuple(int(c[i:i + 2], 16) for i in (0, 2, 4))
    return tuple(int(x) for x in c[:3])


def mix(a, b, t):
    a, b = hexc(a), hexc(b)
    return tuple(int(x + (y - x) * t) for x, y in zip(a, b))


def light(c):
    c = hexc(c)
    return (c[0] * 0.3 + c[1] * 0.59 + c[2] * 0.11) / 255


def on(c, a="f4efe2", b="16140f"):
    """A color one can read on c."""
    return a if light(c) < 0.55 else b


class Art:
    """A picture drawn three times too big. x and y in 0..1 of it unless said otherwise."""
    K = 3

    def __init__(self, w, h, seed, back="ffffff"):
        self.w, self.h = w * self.K, h * self.K
        self.im = Image.new("RGB", (self.w, self.h), hexc(back))
        self.d = ImageDraw.Draw(self.im)
        self.r = random.Random(seed)

    def done(self, wear=0.0):
        im = self.im
        if wear > 0:
            # Rubbed corners and specks where the ink came off.
            n = Image.effect_noise((self.w // 6, self.h // 6), 90).resize(im.size, Image.BICUBIC)
            mask = n.point(lambda v: 255 if v > 255 - 70 * wear else 0).filter(ImageFilter.GaussianBlur(self.K * 0.6))
            im = Image.composite(Image.new("RGB", im.size, (222, 214, 198)), im, mask.point(lambda v: int(v * 0.55)))
        return im.resize((self.w // self.K, self.h // self.K), Image.LANCZOS)

    def px(self, x, y):
        return x * self.w, y * self.h

    def box(self, x0, y0, x1, y1, c, line=None, lw=0.0, r=0.0):
        p = [min(x0, x1) * self.w, min(y0, y1) * self.h, max(x0, x1) * self.w, max(y0, y1) * self.h]
        kw = {"fill": hexc(c) if c is not None else None, "outline": hexc(line) if line else None, "width": max(int(lw * self.w), 1) if line else 1}
        if r > 0:
            self.d.rounded_rectangle(p, r * min(self.w, self.h), **kw)
        else:
            self.d.rectangle(p, **kw)

    def dot(self, x, y, r, c, line=None, lw=0.0, ry=None):
        """r in shares of the width, so it stays round."""
        a, b, rr = x * self.w, y * self.h, r * self.w
        rb = (ry * self.w) if ry is not None else rr
        self.d.ellipse([a - rr, b - rb, a + rr, b + rb], fill=hexc(c) if c is not None else None, outline=hexc(line) if line else None, width=max(int(lw * self.w), 1))

    def poly(self, pts, c):
        self.d.polygon([(x * self.w, y * self.h) for x, y in pts], fill=hexc(c))

    def line(self, pts, c, w):
        self.d.line([(x * self.w, y * self.h) for x, y in pts], fill=hexc(c), width=max(int(w * self.w), 1), joint="curve")

    def fade(self, y0, y1, a, b):
        t0, t1 = int(y0 * self.h), int(y1 * self.h)
        for y in range(t0, t1):
            self.d.line([(0, y), (self.w, y)], fill=mix(a, b, (y - t0) / max(t1 - t0, 1)))

    def text(self, s, x0, y0, x1, y1, face, c, align="c", most=9.0, shadow=None, lead=1.0, turn=0):
        """Fills the box: tries line breaks and takes the biggest letters that fit."""
        W, H = (x1 - x0) * self.w, (y1 - y0) * self.h
        if turn in (90, 270):
            W, H = H, W
        words = s.split(" ")
        best = None
        for n in range(1, min(len(words), 6) + 1):
            for lines in ([_wrap(words, n)] if "\n" not in s else [s.split("\n")]):
                probe = font(face, 100)
                wide = max(probe.getlength(l) for l in lines) or 1
                a, de = probe.getmetrics()
                tall = (a + de) * 0.86 * lead
                size = min(W / wide, H / (tall * len(lines)), most) * 100
                if best is None or size > best[0]:
                    best = (size, lines, tall)
            if "\n" in s:
                break
        size, lines, tall = best
        f = font(face, size)
        step = tall * int(size) / 100
        im = Image.new("L", (max(int(W), 1), max(int(H), 1)), 0)
        d = ImageDraw.Draw(im)
        y = (H - step * len(lines)) / 2 - step * 0.06
        for l in lines:
            n = f.getlength(l)
            x = {"c": (W - n) / 2, "l": 0, "r": W - n}[align]
            d.text((x, y), l, 255, f)
            y += step
        if turn:
            im = im.rotate(turn, expand=True)
        at = (int(x0 * self.w), int(y0 * self.h))
        if shadow:
            o = max(int(size * 0.045), 1)
            self.im.paste(hexc(shadow), (at[0] + o, at[1] + o), im)
        self.im.paste(hexc(c), at, im)
        return size / self.h

    def lines(self, x0, y0, x1, y1, n, c, w=0.012, ragged=True):
        """Print too small to read."""
        for i in range(n):
            y = y0 + (y1 - y0) * (i + 0.5) / n
            x = x0
            end = x1 if not ragged or i < n - 1 else x0 + (x1 - x0) * 0.6
            while x < end:
                l = self.r.uniform(0.02, 0.07) * (1 if self.w > self.h else 1.4)
                self.box(x, y, min(x + l, end), y + (y1 - y0) / n * 0.42, c)
                x += l + 0.014

    def code(self, x0, y0, x1, y1):
        self.box(x0, y0, x1, y1, "ffffff")
        x = x0 + (x1 - x0) * 0.08
        while x < x1 - (x1 - x0) * 0.08:
            w = self.r.choice([1, 1, 2, 3]) * (x1 - x0) / 90
            self.box(x, y0 + (y1 - y0) * 0.08, x + w, y1 - (y1 - y0) * 0.22, "101010")
            x += w + self.r.choice([1, 1, 2]) * (x1 - x0) / 90


def _wrap(words, n):
    """n lines, as even as they get."""
    total = sum(len(w) + 1 for w in words)
    out, cur, used = [], [], 0
    for i, w in enumerate(words):
        cur.append(w)
        used += len(w) + 1
        if len(out) < n - 1 and used >= total * (len(out) + 1) / n - 1.5 and len(words) - i - 1 >= n - len(out) - 1:
            out.append(" ".join(cur))
            cur = []
    if cur:
        out.append(" ".join(cur))
    return out


# ------------------------------------------------------------------------------------------------------------- motifs
# Each paints into the box x0 y0 x1 y1 with a palette [back, main, second, accent].
def _b(a, box):
    x0, y0, x1, y1 = box
    return lambda x, y: (x0 + (x1 - x0) * x, y0 + (y1 - y0) * y)


def ridge(a, b, base, high, c, n=26, rough=1.0):
    p = _b(a, b)
    pts, y = [], 0.0
    f = [(a.r.uniform(0.8, 6) * k, a.r.uniform(0, 6.3), a.r.uniform(0.4, 1) / k) for k in (1, 2, 4)]
    for i in range(n * 3 + 1):
        x = i / (n * 3)
        y = sum(math.sin(x * w + o) * s for w, o, s in f) * 0.4 + a.r.uniform(-0.08, 0.08) * rough
        pts.append(p(x, max(0.0, min(1.0, base - high * (0.5 + y)))))
    a.poly(pts + [p(1, 1), p(0, 1)], c)


def firs(a, b, base, high, c, n=16):
    p = _b(a, b)
    for i in range(n):
        x, h, w = a.r.random(), high * a.r.uniform(0.5, 1.0), a.r.uniform(0.03, 0.06)
        for k in range(5):
            t = k / 5
            ww = w * (0.3 + t)
            y = base - h * (1 - t * 0.9)
            a.poly([p(x, y - h * 0.08), p(min(x + ww, 1), min(y + h * 0.24, 1)), p(max(x - ww, 0), min(y + h * 0.24, 1))], c)


def mountains(a, b, c):
    p = _b(a, b)
    a.box(*b, c[0])
    q = p(a.r.uniform(0.25, 0.75), a.r.uniform(0.2, 0.36))
    a.dot(q[0], q[1], (b[2] - b[0]) * a.r.uniform(0.08, 0.16), c[3])
    for i, t in enumerate((0.25, 0.5, 0.78)):
        ridge(a, b, 0.62 + i * 0.13, 0.36 - i * 0.07, mix(c[0], c[1], t + 0.1), rough=1.4 - i * 0.5)
    firs(a, b, 1.0, 0.24, mix(c[1], "000000", 0.35), 18)


def sea(a, b, c):
    p = _b(a, b)
    a.box(*b, c[0])
    a.dot(*p(0.5, 0.42), (b[2] - b[0]) * 0.2, c[3])
    ridge(a, b, 0.56, 0.12, mix(c[0], c[1], 0.5))
    q0, q1 = p(0, 0.55), p(1, 1)
    a.box(q0[0], q0[1], q1[0], q1[1], c[1])
    for i in range(34):
        y = 0.56 + 0.44 * (i / 34) ** 1.4
        w = a.r.uniform(0.05, 0.24)
        x = a.r.uniform(0, 1 - w) if i % 3 else 0.5 - w / 2
        q = p(x, y), p(x + w, y + 0.006)
        a.box(q[0][0], q[0][1], q[1][0], q[1][1], c[3] if i % 3 == 0 else c[2])


def lighthouse(a, b, c):
    p = _b(a, b)
    a.box(*b, c[0])
    a.poly([p(0.52, 0.27), p(1, 0.08), p(1, 0.42)], mix(c[0], c[3], 0.45))
    a.poly([p(0.42, 0.9), p(0.46, 0.33), p(0.57, 0.33), p(0.61, 0.9)], c[2])
    for i in range(3):
        y = 0.42 + i * 0.17
        a.poly([p(0.455 - i * 0.012, y), p(0.575 + i * 0.012, y), p(0.582 + i * 0.012, y + 0.075), p(0.448 - i * 0.012, y + 0.075)], c[1])
    q0, q1 = p(0.455, 0.24), p(0.575, 0.33)
    a.box(q0[0], q0[1], q1[0], q1[1], c[3])
    a.poly([p(0.44, 0.24), p(0.59, 0.24), p(0.515, 0.17)], c[1])
    ridge(a, b, 0.94, 0.12, mix(c[1], "000000", 0.5))


def fish(a, b, c, back=True):
    p = _b(a, b)
    if back:
        a.box(*b, c[0])
    n = 40
    top = [p(0.1 + 0.66 * i / n, 0.5 - 0.2 * math.sin(math.pi * (i / n) ** 0.75) - 0.01) for i in range(n + 1)]
    bot = [p(0.1 + 0.66 * i / n, 0.5 + 0.2 * math.sin(math.pi * (i / n) ** 0.75) + 0.01) for i in range(n, -1, -1)]
    a.poly([p(0.7, 0.5), p(0.93, 0.28), p(0.87, 0.5), p(0.93, 0.72)], c[1])
    a.poly([p(0.36, 0.34), p(0.5, 0.19), p(0.58, 0.35)], c[1])
    a.poly(top + bot, c[1])
    a.poly(bot[:] + [p(0.1 + 0.66 * i / n, 0.52 + 0.05 * math.sin(math.pi * i / n)) for i in range(n + 1)], c[2])
    for i in range(24):
        q = p(a.r.uniform(0.28, 0.68), a.r.uniform(0.36, 0.46))
        a.dot(q[0], q[1], (b[2] - b[0]) * 0.008, mix(c[1], "000000", 0.5))
    q = p(0.2, 0.46)
    a.dot(q[0], q[1], (b[2] - b[0]) * 0.022, c[3])
    a.dot(q[0], q[1], (b[2] - b[0]) * 0.011, "101010")
    a.line([p(0.29, 0.36), p(0.31, 0.5), p(0.28, 0.63)], mix(c[1], "000000", 0.4), 0.006)


def skyline(a, b, c):
    p = _b(a, b)
    a.box(*b, c[0])
    a.dot(*p(0.72, 0.24), (b[2] - b[0]) * 0.1, c[3])
    for row, t in ((0, 0.5), (1, 1.0)):
        x = 0.0
        while x < 1:
            w = min(a.r.uniform(0.06, 0.16), 1 - x)
            h = a.r.uniform(0.25, 0.68) * (1.0 if row == 0 else 0.72)
            q0, q1 = p(x, 1 - h), p(x + w, 1)
            a.box(q0[0], q0[1], q1[0], q1[1], mix(c[0], c[1], 0.45 + 0.55 * row))
            if row:
                for i in range(int(w / 0.025)):
                    for k in range(int(h / 0.05)):
                        if a.r.random() < 0.36:
                            s = p(x + 0.008 + i * 0.025, 1 - h + 0.02 + k * 0.05)
                            e = p(x + 0.02 + i * 0.025, 1 - h + 0.045 + k * 0.05)
                            a.box(s[0], s[1], e[0], e[1], c[3])
            x += w


def road(a, b, c):
    p = _b(a, b)
    a.box(*b, c[0])
    ridge(a, b, 0.52, 0.22, mix(c[0], c[1], 0.6))
    q0, q1 = p(0, 0.5), p(1, 1)
    a.box(q0[0], q0[1], q1[0], q1[1], c[2])
    a.poly([p(0.485, 0.5), p(0.515, 0.5), p(0.95, 1), p(0.05, 1)], mix(c[1], "000000", 0.45))
    for i in range(6):
        t, u = (i / 6) ** 1.9, ((i + 0.55) / 6) ** 1.9
        a.poly([p(0.5 - 0.002 - t * 0.02, 0.5 + t * 0.5), p(0.5 + 0.002 + t * 0.02, 0.5 + t * 0.5), p(0.5 + 0.002 + u * 0.02, 0.5 + u * 0.5), p(0.5 - 0.002 - u * 0.02, 0.5 + u * 0.5)], c[3])
    firs(a, b, 0.54, 0.2, mix(c[1], "000000", 0.3), 14)


def face(a, b, c):         # somebody in a hat, seen from behind the light
    p = _b(a, b)
    a.box(*b, c[0])
    for i in range(16):
        x = i / 16
        a.poly([p(0.5, 0.42), p(min(x * 1.4 - 0.2, 1) if x * 1.4 - 0.2 > 0 else 0, 0), p(max(0, min(x * 1.4 - 0.16, 1)), 0)], mix(c[0], c[2], 0.35))
    q = p(0.5, 0.42)
    a.dot(q[0], q[1], (b[2] - b[0]) * 0.13, c[1])
    a.poly([p(0.12, 1), p(0.2, 0.72), p(0.42, 0.6), p(0.58, 0.6), p(0.8, 0.72), p(0.88, 1)], c[1])
    a.poly([p(0.27, 0.36), p(0.73, 0.36), p(0.67, 0.31), p(0.62, 0.2), p(0.4, 0.2), p(0.34, 0.31)], mix(c[1], "000000", 0.4))
    q0, q1 = p(0.36, 0.29), p(0.65, 0.325)
    a.box(q0[0], q0[1], q1[0], q1[1], c[3])


def shapes(a, b, c):
    p = _b(a, b)
    a.box(*b, c[0])
    for i in range(9):
        x, y, s = a.r.random(), a.r.random(), a.r.uniform(0.1, 0.34)
        col = a.r.choice(c[1:])
        q = p(x, y)
        k = a.r.randrange(3)
        lim = lambda t: max(0.0, min(1.0, t))
        if k == 0 and s < x < 1 - s and s < y < 1 - s:
            a.dot(q[0], q[1], s * (b[2] - b[0]) * 0.6, col)
        elif k == 1:
            a.poly([p(lim(x), lim(y)), p(lim(x + s), lim(y)), p(lim(x), lim(y + s))], col)
        else:
            q0, q1 = p(lim(x), lim(y)), p(lim(x + s), lim(y + s * 0.4))
            a.box(q0[0], q0[1], q1[0], q1[1], col)


def rays(a, b, c):
    p = _b(a, b)
    a.box(*b, c[0])
    for i in range(0, 24, 2):
        t0, t1 = i / 24 * 2 * math.pi, (i + 1) / 24 * 2 * math.pi
        cl = lambda t: p(max(0, min(1, 0.5 + 0.9 * math.cos(t))), max(0, min(1, 0.5 + 0.9 * math.sin(t))))
        a.poly([p(0.5, 0.5), cl(t0), cl(t1)], c[1])


def waves(a, b, c):
    p = _b(a, b)
    a.box(*b, c[0])
    for i in range(7):
        base = 0.2 + i * 0.13
        pts = [p(k / 40, min(1, base + 0.045 * math.sin(k / 40 * 19 + i * 1.7))) for k in range(41)]
        a.poly(pts + [p(1, 1), p(0, 1)], [c[1], c[2], c[3]][i % 3])


def rainy(a, b, c):
    p = _b(a, b)
    skyline(a, b, c)
    for i in range(140):
        x, y = a.r.uniform(0.02, 0.98), a.r.uniform(0, 0.93)
        a.line([p(x, y), p(x - 0.012, y + a.r.uniform(0.02, 0.06))], mix(c[2], "ffffff", 0.3), 0.003)


def crow(a, b, c):
    p = _b(a, b)
    a.box(*b, c[0])
    a.dot(*p(0.55, 0.42), (b[2] - b[0]) * 0.3, c[3])
    a.poly([p(0.2, 0.36), p(0.33, 0.29), p(0.42, 0.29), p(0.52, 0.42), p(0.74, 0.58), p(0.92, 0.78), p(0.72, 0.72), p(0.56, 0.74), p(0.4, 0.66), p(0.33, 0.5), p(0.33, 0.39)], c[1])
    a.line([p(0.48, 0.7), p(0.47, 0.84)], c[1], 0.012)
    a.line([p(0.56, 0.72), p(0.56, 0.84)], c[1], 0.012)
    a.line([p(0.02, 0.86), p(0.98, 0.84)], mix(c[1], "000000", 0.3), 0.02)
    q = p(0.375, 0.335)
    a.dot(q[0], q[1], (b[2] - b[0]) * 0.012, c[3])


def anchor(a, b, c):
    p = _b(a, b)
    a.box(*b, c[0])
    w = (b[2] - b[0]) * 0.05
    q = p(0.5, 0.2)
    a.dot(q[0], q[1], (b[2] - b[0]) * 0.07, None, c[1], w * 0.6)
    a.line([p(0.5, 0.26), p(0.5, 0.82)], c[1], w)
    a.line([p(0.32, 0.36), p(0.68, 0.36)], c[1], w)
    a.line([p(0.5 + 0.32 * math.cos(t / 10 * math.pi), 0.56 + 0.26 * math.sin(t / 10 * math.pi)) for t in range(11)], c[1], w)
    a.poly([p(0.12, 0.62), p(0.18, 0.46), p(0.26, 0.6)], c[1])
    a.poly([p(0.88, 0.62), p(0.82, 0.46), p(0.74, 0.6)], c[1])


def key(a, b, c):
    p = _b(a, b)
    a.box(*b, c[0])
    q = p(0.5, 0.25)
    a.dot(q[0], q[1], (b[2] - b[0]) * 0.17, c[3])
    a.dot(q[0], q[1], (b[2] - b[0]) * 0.08, c[0])
    q0, q1 = p(0.46, 0.34), p(0.54, 0.86)
    a.box(q0[0], q0[1], q1[0], q1[1], c[3])
    for y, w in ((0.66, 0.16), (0.74, 0.11), (0.81, 0.18)):
        q0, q1 = p(0.53, y), p(0.53 + w, y + 0.045)
        a.box(q0[0], q0[1], q1[0], q1[1], c[3])


def leaves(a, b, c):
    p = _b(a, b)
    a.box(*b, c[0])
    for i in range(26):
        x, y, t, s = a.r.random(), a.r.random(), a.r.uniform(0, 6.3), a.r.uniform(0.08, 0.2)
        cl = lambda u, v: p(max(0, min(1, x + math.cos(t) * u - math.sin(t) * v)), max(0, min(1, y + (math.sin(t) * u + math.cos(t) * v) * 0.7)))
        a.poly([cl(0, 0), cl(s * 0.4, s * 0.22), cl(s, 0), cl(s * 0.4, -s * 0.22)], a.r.choice(c[1:3]))
        a.line([cl(0, 0), cl(s, 0)], c[0], 0.004)


def grid(a, b, c):
    p = _b(a, b)
    a.box(*b, c[0])
    n, m = 5, 7
    for i in range(n):
        for k in range(m):
            q0, q1 = p((i + 0.08) / n, (k + 0.08) / m), p((i + 0.92) / n, (k + 0.92) / m)
            a.box(q0[0], q0[1], q1[0], q1[1], a.r.choice([c[1], c[1], c[2], c[3], mix(c[0], c[1], 0.4)]))


def boat(a, b, c):
    p = _b(a, b)
    sea(a, b, c)
    a.poly([p(0.2, 0.6), p(0.82, 0.6), p(0.72, 0.72), p(0.29, 0.72)], mix(c[1], "000000", 0.55))
    q0, q1 = p(0.32, 0.48), p(0.46, 0.6)
    a.box(q0[0], q0[1], q1[0], q1[1], "e8e2d2")
    a.line([p(0.56, 0.6), p(0.56, 0.3)], mix(c[1], "000000", 0.6), 0.012)
    a.line([p(0.56, 0.32), p(0.78, 0.56)], mix(c[1], "000000", 0.6), 0.006)


def eye(a, b, c):
    p = _b(a, b)
    a.box(*b, c[0])
    pts = [p(0.08 + 0.84 * i / 20, 0.5 - 0.2 * math.sin(i / 20 * math.pi)) for i in range(21)] + [p(0.92 - 0.84 * i / 20, 0.5 + 0.2 * math.sin(i / 20 * math.pi)) for i in range(21)]
    a.poly(pts, c[2])
    q = p(0.5, 0.5)
    for r, col in ((0.17, c[1]), (0.12, c[3]), (0.065, "0c0c0c")):
        a.dot(q[0], q[1], (b[2] - b[0]) * r, col)
    a.dot(q[0] + 0.03 * (b[2] - b[0]), q[1] - 0.02, (b[2] - b[0]) * 0.02, "ffffff")


def mug(a, b, c):
    p = _b(a, b)
    a.box(*b, c[0])
    q = p(0.72, 0.6)
    a.dot(q[0], q[1], (b[2] - b[0]) * 0.13, None, c[1], (b[2] - b[0]) * 0.045)
    q0, q1 = p(0.24, 0.42), p(0.7, 0.82)
    a.box(q0[0], q0[1], q1[0], q1[1], c[1], r=0.03)
    for i in range(3):
        a.line([p(0.34 + i * 0.13 + 0.025 * math.sin(k * 1.1), 0.36 - k * 0.03) for k in range(8)], c[3], 0.012 * (b[2] - b[0]) / 0.7)


def star(a, b, c):
    p = _b(a, b)
    rays(a, b, c)
    asp = (b[3] - b[1]) * a.h / ((b[2] - b[0]) * a.w)
    pts = [p(0.5 + (0.36 if i % 2 == 0 else 0.15) * math.sin(i * math.pi / 5), 0.5 - (0.36 if i % 2 == 0 else 0.15) * math.cos(i * math.pi / 5) / max(asp, 0.3)) for i in range(10)]
    a.poly(pts, c[3])


MOTIFS = {f.__name__: f for f in (mountains, sea, lighthouse, fish, skyline, road, face, shapes, rays, waves, rainy, crow, anchor, key, leaves, grid, boat, eye, mug, star)}
