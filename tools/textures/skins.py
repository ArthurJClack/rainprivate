"""Fish skins, seen from the side: mouth at the left, tail at the right, back at the top. They go into the free lower half of the
`letters` sheet, so nothing that is there already moves (run this again after `prints.py letters`).

    py tools/textures/skins.py            # writes assets/materials/p_letters_c.png and tools/blender/prints.json
    py tools/textures/skins.py build/skins.png      # only to look at
"""
import json
import os
import sys

import numpy as np
from PIL import Image

from prints import OUT, SHEETS, SIZE, TABLE

W, H, FROM, PAD = 640, 208, 1024, 4
LAYER = SHEETS.index("letters")


def hexa(c):
    return np.array([int(c[i:i + 2], 16) for i in (0, 2, 4)], float) / 255


def step(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def lumps(r, w, h, nx, ny, more=3):
    """Soft noise, 0..1."""
    out = np.zeros((h, w))
    for o in range(more):
        g = (r.random((ny * 2 ** o + 1, nx * 2 ** o + 1)) * 255).astype(np.uint8)
        out += np.asarray(Image.fromarray(g).resize((w, h), Image.BICUBIC), float) / 255 / 2 ** o
    return out / sum(1 / 2 ** o for o in range(more))


def spots(r, w, h, n, size, where, odd=0.3):
    """How deep in a spot, 0..1. where(u, v) = whether there may be one."""
    y, x = np.mgrid[0:h, 0:w]
    out = np.zeros((h, w))
    for _ in range(n * 6):
        u, v = r.random(2)
        if r.random() > where(u, v):
            continue
        s = size * r.uniform(1 - odd, 1 + odd) * H
        a, b = r.uniform(0.75, 1.35, 2)
        d = np.hypot((x - u * w) / a, (y - v * h) / b) / s
        out = np.maximum(out, 1 - step(0.7, 1.15, d))
        n -= 1
        if n <= 0:
            break
    return out


# back, side, belly; how high the back reaches down; scales = how many along, how clear
FISH = {
    "coho": ("24464a", "8f9b9e", "c2c6c2", .38, 92, .16),
    "chinook": ("2b3a30", "858d86", "b8bab0", .44, 84, .18),
    "herring": ("1f4a66", "98a6ad", "c6cccc", .36, 46, .34),
    "perch": ("5a5f5a", "8c9086", "b8b7ab", .34, 44, .30),
    "rockfish": ("5a2a12", "a8652c", "e0c092", .46, 52, .20),
    "lingcod": ("3a3f2a", "75735a", "c2bfa4", .50, 110, .08),
    "dogfish": ("4a4b4a", "6e6f6b", "c4c3bb", .56, 0, 0),
    "flounder": ("3a2614", "6d4a26", "80592e", .50, 60, .10),
}


def skin(name, seed):
    r = np.random.default_rng(seed)
    y, x = np.mgrid[0:H, 0:W]
    u, v = (x + .5) / W, (y + .5) / H              # v = 0 back, 1 belly
    back, side, belly, down, many, clear = FISH[name]
    back, side, belly = hexa(back), hexa(side), hexa(belly)
    n1, n2, n3 = lumps(r, W, H, 8, 3), lumps(r, W, H, 26, 9), lumps(r, W, H, 120, 40, 2)
    edge = down + (n1 - .5) * .12
    c = back + (side - back) * step(edge - .14, edge + .14, v)[..., None]
    c = c + (belly - c) * step(.62, .88, v + (n1 - .5) * .08)[..., None]
    c *= (.90 + .20 * n2)[..., None]
    if many:                                       # rows of scales, each second one half a scale on
        su, sv = u * many, v * many * H / W * 1.15
        su = su + .5 * (np.floor(sv) % 2)
        a, b = su % 1 - .5, sv % 1 - .5
        arc = step(.30, .52, np.hypot(a + .18, b))
        c *= (1 + clear * (.35 - arc) * step(.17, .24, u))[..., None]
    if name in ("coho", "chinook", "herring"):       # silver turns pink and green with the light
        t = np.sin(u * 9 + v * 6 + n1 * 5)
        c += (np.stack([t * .035, t * -.012, -t * .02], -1) + (n3[..., None] - .5) * .05) * step(.25, .5, v)[..., None]
    if name == "coho":
        c += (hexa("10181a") - c) * (spots(r, W, H, 90, .017, lambda p, q: (q < .38) * (p > .16)) * .85)[..., None]
    elif name == "chinook":
        c += (hexa("0b0f0c") - c) * (spots(r, W, H, 120, .020, lambda p, q: (q < .50 - .15 * (p < .5)) * (p > .10), .45) * .88)[..., None]
    elif name == "perch":                            # dusky bars, and a dark one behind the middle
        bars = step(.35, .8, np.sin(u * 40 + n1 * 3)) * step(.8, .4, v) * .22 + np.exp(-((u - .52 - (n1 - .5) * .05) / .035) ** 2) * step(.75, .3, v) * .45
        c += (hexa("2c2f2c") - c) * bars[..., None]
    elif name == "rockfish":
        c += (hexa("3a1608") - c) * (step(.50, .64, n2 * .5 + n1 * .5) * .75)[..., None]
        c += (hexa("d9903a") - c) * (step(.56, .72, 1 - n1) * .5)[..., None]
        line = np.exp(-((v - .42) / .055) ** 2) * step(.42, .56, u)             # pale along the rear two thirds of its side
        c += (hexa("ecd0a0") - c) * (line * .85)[..., None]
        for k in (0, .9):                             # two bars run back from the eye
            c += (hexa("e8a040") - c) * (np.exp(-((v - .40 - (u - .10) * (.6 + k * 1.2)) / .022) ** 2) * step(.09, .11, u) * step(.26, .2, u) * .7)[..., None]
    elif name == "lingcod":
        c += (hexa("23281a") - c) * (step(.50, .60, n2 * .65 + n1 * .35) * step(.95, .6, v) * .8)[..., None]
        c += (hexa("a87a3c") - c) * (spots(r, W, H, 70, .030, lambda p, q: (q < .72) * (p > .08), .6) * .6)[..., None]
        c += (hexa("d6cfae") - c) * (spots(r, W, H, 60, .013, lambda p, q: q < .7) * .55)[..., None]
    elif name == "dogfish":
        c *= (.94 + .12 * n3)[..., None]
        c += (hexa("e4e4de") - c) * (spots(r, W, H, 26, .013, lambda p, q: (.24 < q < .48) * (.18 < p < .85), .2) * .9)[..., None]
        for k in range(5):                            # gills
            c *= (1 - .55 * np.exp(-((u - .195 - k * .014) / .0028) ** 2) * step(.42, .47, v) * step(.72, .66, v))[..., None]
    elif name == "flounder":
        c += (hexa("20140a") - c) * (step(.50, .66, n2) * .7)[..., None]
        star = spots(r, W, H, 260, .011, lambda p, q: p > .1, .5)
        c = c * (1 - .45 * np.roll(star, 2, 0))[..., None] + (hexa("a88654") - c) * (star * .55)[..., None]
    if name not in ("dogfish",):                     # the line along its side, and the cover of the gills
        way = .40 - .10 * np.exp(-((u - .25) / .12) ** 2) * (name != "flounder") + .015 * np.sin(u * 5)
        c *= (1 - .30 * np.exp(-((v - way) / .007) ** 2) * step(.20, .26, u))[..., None]
        g = u - (.205 - .10 * (v - .52) ** 2 * 3)
        c *= (1 - .60 * np.exp(-(g / .0045) ** 2) * step(.18, .28, v) * step(.95, .85, v))[..., None]
        c *= (1 + .10 * np.exp(-((g + .012) / .006) ** 2))[..., None]
        for k in range(3):                            # bones of the cheek
            c *= (1 - .16 * np.exp(-((u - .125 - .02 * k - .06 * (v - .5) ** 2) / .003) ** 2) * step(.38, .5, v) * step(.86, .7, v))[..., None]
    c *= (1 - .55 * np.exp(-((v - .60 - u * .8) / .012) ** 2) * step(.085, .07, u))[..., None]      # the corner of the mouth
    c *= (1 - .30 * step(.96, 1.0, u))[..., None]
    return Image.fromarray((np.clip(c, 0, 1) * 255).astype(np.uint8))


def blind(seed):
    """The side a flounder lies on."""
    r = np.random.default_rng(seed)
    y, x = np.mgrid[0:H, 0:W]
    su, sv = x / W * 60, y / H * 60 * H / W * 1.15
    a, b = (su + .5 * (np.floor(sv) % 2)) % 1 - .5, sv % 1 - .5
    c = hexa("c8c3b4") * (.93 + .1 * lumps(r, W, H, 14, 5) - .10 * step(.30, .52, np.hypot(a + .18, b)))[..., None]
    c *= (1 - .4 * np.exp(-((x / W - .205 + .3 * (y / H - .52) ** 2) / .0045) ** 2))[..., None]
    return Image.fromarray((np.clip(c, 0, 1) * 255).astype(np.uint8))


def fin(dark, pale, bars, seed, w=200, h=200):
    """A fin: its foot at the bottom, rays going up, thin and torn toward the edge. bars = dark ones across it."""
    r = np.random.default_rng(seed)
    y, x = np.mgrid[0:h, 0:w]
    u, v = x / w, 1 - y / h
    ray = .5 + .5 * np.cos(u * np.pi * 2 * 13)
    split = .5 + .5 * np.cos(u * np.pi * 2 * 26) * step(.4, .9, v)
    n = lumps(r, w, h, 9, 9)
    c = hexa(dark) + (hexa(pale) - hexa(dark)) * np.clip(ray * .45 + split * .2 + v * .35 + (n - .5) * .4, 0, 1)[..., None]
    if bars:
        c += (hexa("120c08") - c) * (step(.2, .6, np.sin(v * bars * 6.28 + 1)) * .85)[..., None]
    c *= (1 - .25 * step(.90, 1, v))[..., None]
    return Image.fromarray((np.clip(c, 0, 1) * 255).astype(np.uint8))


def eye(gold, seed):
    y, x = np.mgrid[0:64, 0:64]
    d = np.hypot(x - 31.5, y - 31.5) / 32
    r = np.random.default_rng(seed)
    a = np.arctan2(y - 31.5, x - 31.5)
    c = hexa(gold) * (.65 + .35 * np.abs(np.sin(a * 11 + r.random() * 6)))[..., None]
    c = c + (hexa("060606") - c) * (step(.60, .52, d) + step(.86, .97, d) * .8).clip(0, 1)[..., None]
    c += .9 * step(.13, .06, np.hypot(x - 24, y - 22) / 32)[..., None]
    return Image.fromarray((np.clip(c, 0, 1) * 255).astype(np.uint8))


def everything():
    out = [("skin_" + f, skin(f, 11 + i)) for i, f in enumerate(FISH)]
    out += [("skin_fin_silver", fin("4a5654", "9aa6a2", 0, 1)), ("skin_fin_spiny", fin("5a2c14", "b8793c", 0, 2)), ("skin_fin_brown", fin("3c4030", "8d8a68", 5, 3)),
            ("skin_fin_star", fin("8a4a14", "d9902e", 4, 4)), ("skin_fin_shark", fin("4a4b4a", "8a8b86", 0, 5)), ("skin_eye_gold", eye("c79a3a", 1)), ("skin_eye_silver", eye("c9cdc8", 2)), ("skin_eye_green", eye("4f9a6a", 3)), ("skin_blind", blind(6))]
    return out


if __name__ == "__main__":
    sheet = Image.new("RGB", (SIZE, SIZE), (128, 128, 128))
    look = len(sys.argv) > 1
    path = os.path.join(OUT, "p_letters_c.png")
    with open(TABLE, encoding="utf-8") as f:
        table = {k: v for k, v in json.load(f).items() if not k.startswith("skin_")}
    if max(v[4] for v in table.values() if v[0] == LAYER) * SIZE > FROM:
        raise SystemExit("the letters reach too far down")
    if not look:
        sheet.paste(Image.open(path).convert("RGB"))
    x, y, tall = 0, FROM, 0
    for name, p in everything():
        w, h = p.size
        if x + w + 2 * PAD > SIZE:
            x, y, tall = 0, y + tall, 0
        sheet.paste(p.resize((w + 2 * PAD, h + 2 * PAD)), (x, y))
        sheet.paste(p, (x + PAD, y + PAD))
        table[name] = [LAYER, *(round(q / SIZE, 6) for q in (x + PAD, y + PAD, x + PAD + w, y + PAD + h)), w, h]
        x, tall = x + w + 2 * PAD, max(tall, h + 2 * PAD)
    print("skins end at %d of %d" % (y + tall, SIZE))
    if look:
        sheet.crop((0, FROM, SIZE, y + tall)).save(sys.argv[1])
        sys.exit()
    sheet.convert("RGBA").save(path, optimize=True)
    with open(TABLE, "w", encoding="utf-8", newline="\n") as f:
        json.dump(dict(sorted(table.items())), f, separators=(",", ":"))
