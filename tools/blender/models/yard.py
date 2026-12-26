"""The docks, the building site, the gas station, the park and what hangs on walls and roofs. Props like in street.py (front -z in the game)."""
import math

from kit import BAG, CARD, CAST, CERAMIC, CHROME, CONCRETE, FABRIC, FOAM, GLASS, LEAF, LEATHER, PAINT, PAPER, PLASTIC, RAW, RUBBER, RUST, STEEL, STONE, WOOD, ZINC, Mat, glow
from .rough import BLACKISH, WHITE, lay, parted
from .street import DARK, IRON, prop, stickers
from .tools import BRASS, HEAVY, SANS, TAU, flat, ring, rod

ORANGE = PLASTIC.of("e8601c")
YELLOW = PAINT.of("e0a81c")
OLD = Mat("cast", "4f7264")          # bronze that has stood in the rain


def coil(k, r, rows, high, thick, mat, at=(0, 0, 0), sides=7, turn=(0, 0, 0)):
    """Rope laid down in rings, inside to outside, layer on layer."""
    k.push(at, turn)
    for y in range(high):
        for i in range(rows):
            q = r - i * thick * 1.9
            k.tube([(math.cos(a) * q, thick + y * thick * 1.7 + .15 * thick * math.sin(a * 3 + i + y), math.sin(a) * q) for a in [TAU * j / 26 for j in range(26)]], thick, mat.shade(1 - ((i + y) % 3) * .06), sides, close=True, fine=0 if (i == 0 or y == high - 1) and (i + y) % 2 == 0 else (1 if i == 0 or y == high - 1 else 2))
    k.pop()


def mesh_(k, a, b, c, d, nx, ny, r, mat, fine=0):
    """A net between four corners a b c d."""
    def at(u, v):
        return tuple((a[i] * (1 - u) + b[i] * u) * (1 - v) + (d[i] * (1 - u) + c[i] * u) * v for i in range(3))
    for i in range(nx + 1):
        rod(k, at(i / nx, 0), at(i / nx, 1), r, mat, 4, fine=fine if i % 2 == 0 else max(fine, 1))
    for i in range(ny + 1):
        rod(k, at(0, i / ny), at(1, i / ny), r, mat, 4, fine=fine if i % 2 == 0 else max(fine, 1))


# ------------------------------------------------------------------------------------------------------------- the docks
@parted("crab_pot", {"": [0], "__stack": [1]})
def crab_pot(k, n):
    def one(y, turn):
        k.push((0, y, 0), (0, turn, 0))
        r, h = .50, .27
        m_ = (24, 16, 12)[k.lod]
        for q in (.015, h):
            k.tube([(math.cos(a) * r, q, math.sin(a) * r) for a in [TAU * i / m_ for i in range(m_)]], .012, RUBBER.of("2a2c2a"), 6 if n == 0 else 4, close=True, fine=0 if n == 0 else 2)
        for i in range(8):
            a = TAU * i / 8
            rod(k, (math.cos(a) * r, .015, math.sin(a) * r), (math.cos(a) * r, h, math.sin(a) * r), .010, RUBBER.of("2a2c2a"), 6 if n == 0 else 4, fine=0 if n == 0 else 2)
        m = Mat("chrome", "b8b0a0")
        far = 0 if n == 0 else 1
        for y_ in (.015, h):
            for i in range(-6, 7):
                x = i * .075
                z = math.sqrt(max(r * r - x * x, 0))
                rod(k, (x, y_, -z), (x, y_, z), .0018, m, 3, fine=far if i % 3 == 0 else 1)
                rod(k, (-z, y_, x), (z, y_, x), .0018, m, 3, fine=far if i % 3 == 0 else 1)
        for i in range(48 if n == 0 else 30):
            a = TAU * i / (48 if n == 0 else 30)
            for s in (1, -1):
                rod(k, (math.cos(a) * r, .015, math.sin(a) * r), (math.cos(a + s * .16) * r, h, math.sin(a + s * .16) * r), .0016, m, 3, fine=1 if i % 2 else 2)
        k.cyl(.055, .20, (.12, .12, .10), PLASTIC.of("e8e0d0"), sides=12, fine=2)
        if k.lod and n:                               # from there it is a dark drum
            k.cyl(r * .97, h, (0, h / 2, 0), RUBBER.of("4a4a44"), sides=14, bevel=0)
        k.pop()
    if n == 0:
        one(0, 0)
        k.lathe([(0, 0), (.055, .02), (.07, .10), (.055, .18), (0, .20)], (.30, .27, -.25), PLASTIC.of("e8501c"), (0, 0, 70), 14)
        coil(k, .15, 2, 2, .008, FABRIC.of("3a7a5a"), (-.12, .275, .05), 5)
    else:
        for i in range(5):
            one(i * .285, i * 23)


@prop("buoy", 4)
def buoy(k, n):
    """A string of crab floats, a big ball, a channel marker, a can."""
    if n == 0:
        for i in range(6):
            c, c2 = [("e8501c", "f0ece0"), ("f0ece0", "2a5aa8"), ("e8c01c", "1a1a1c"), ("3a9a5a", "f0ece0"), ("d83a5a", "e8c01c"), ("f0ece0", "e8501c")][i]
            k.push((-.35 + i * .14, .075, .03 * (-1) ** i), (k.r.uniform(-12, 12), k.r.uniform(-20, 20), 0))
            k.push((0, 0, 0), (90, 0, 0))
            k.lathe([(0, -.15), (.045, -.14), (.072, -.09), (.074, 0)], (0, 0, 0), FOAM.of(c), sides=16)
            k.lathe([(.074, 0), (.072, .09), (.045, .14), (0, .15)], (0, 0, 0), FOAM.of(c2), sides=16)
            k.cyl(.012, .36, (0, 0, 0), WOOD.of("a08060"), sides=8, fine=2)
            k.pop()
            k.pop()
        k.tube([(-.42, .02, .17), (-.2, .015, .22), (.1, .02, .18), (.45, .012, .22), (.55, .012, .0)], .007, FABRIC.of("3a7a5a"), 5)
    elif n == 1:
        k.ball(.30, (0, .30, 0), VINYLY, 26)
        k.tube([(0, .58, 0), (0, .66, 0)], [.05, .035], PLASTIC.of("2a5aa8"), 12)
        k.push((0, .67, 0), (0, 0, 0))
        k.tube([(math.cos(a) * .035, math.sin(a) * .035, 0) for a in [TAU * i / 12 for i in range(12)]], .012, PLASTIC.of("2a5aa8"), 6, close=True)
        k.pop()
    elif n == 2:
        k.lathe([(0, 0), (.55, 0), (.62, .06), (.62, .34), (.55, .40), (.10, .44)], (0, 0, 0), PAINT.of("b8281c"), sides=28)
        for i in range(4):
            a = TAU * (i + .5) / 4
            rod(k, (math.cos(a) * .42, .40, math.sin(a) * .42), (math.cos(a) * .16, 1.75, math.sin(a) * .16), .024, PAINT.of("b8281c"), 8)
            b = TAU * (i + 1.5) / 4
            for y, q in ((.85, .33), (1.30, .245)):
                rod(k, (math.cos(a) * q, y, math.sin(a) * q), (math.cos(b) * q, y, math.sin(b) * q), .015, PAINT.of("b8281c"), 6)
        k.cyl(.20, .04, (0, 1.77, 0), PAINT.of("b8281c"), sides=20)
        k.lathe([(.06, 1.79), (.075, 1.80), (.075, 1.94), (.04, 1.99), (0, 2.0)], (0, 0, 0), glow("ff3a20", 2.2), sides=16)
        for s in (-1, 1):
            k.box((.42, .30, .010), (0, 1.40, s * .24), PAINT.of("b8281c"), (s * -9, 0, 0), bevel=.003)
            k.push((0, 0, 0), (0, 0 if s > 0 else 180, 0))
            k.text("14", .22, (0, 1.40, .249), WHITE, (-9, 0, 0), font=HEAVY, depth=0, fine=2)
            k.pop()
    else:
        k.lathe([(0, .0), (.25, 0), (.28, .03), (.28, .82), (.25, .85), (0, .86)], (0, 0, 0), PAINT.of("1e6a3a"), sides=26)
        for q in (.25, .55):
            k.lathe([(.281, q), (.290, q + .01), (.290, q + .03), (.281, q + .04)], (0, 0, 0), PAINT.of("1e6a3a"), sides=26, fine=2)
        k.lathe([(.2815, .60), (.2815, .74)], (0, 0, 0), WHITE, sides=26)
        k.tube([(-.05, .85, 0), (-.05, .95, 0), (.05, .95, 0), (.05, .85, 0)], .014, STEEL, 8)
        for i in range(26):
            a = k.r.uniform(0, TAU)
            k.ball(k.r.uniform(.012, .026), (math.cos(a) * .28, k.r.uniform(.01, .16), math.sin(a) * .28), Mat("stone", "8a8878"), 6, squash=(1, .8, 1), fine=1 if i % 2 else 2)


VINYLY = Mat("vinyl", "e8601c")


@prop("anchor", 2)
def anchor(k, n):
    m = RUST if n == 0 else PAINT.of("1a1c1e")
    s = 1.0 if n == 0 else .62
    k.push((0, .10 * s, 0), (-78 if n == 0 else -82, 0, 0), s)
    rod(k, (0, 0, 0), (0, 1.25, 0), .040, m, 12, .032)
    pts = [(math.cos(math.radians(a)) * .52, .46 + math.sin(math.radians(a)) * .48, 0) for a in range(-162, -17, 12)]
    k.tube(pts, [.022 + .024 * math.sin(math.pi * i / (len(pts) - 1)) for i in range(len(pts))], m, 10)
    for x in (-1, 1):
        k.push((x * .50, .36, 0), (0, 0, x * -28))
        k.cut([(-.085, -.05), (.085, -.05), (.035, .12), (0, .17), (-.035, .12)], .028, (0, 0, 0), m, (0, 90, 0), bevel=.006)
        k.pop()
    rod(k, (0, 1.06, -.42), (0, 1.06, .42), .026, m, 10)
    for z in (-.42, .42):
        k.ball(.045, (0, 1.06, z), m, 10)
    k.tube([(math.cos(a) * .085, 1.34 + math.sin(a) * .085, 0) for a in [TAU * i / 16 for i in range(16)]], .017, m, 8, close=True)
    k.pop()
    for i in range(9):
        k.push((.10 * s + i * .075 * s, .025 * s, (-1.30 - .12 * math.sin(i * .8)) * s), (90 * (i % 2), 12, 0), s)
        k.tube([(math.cos(a) * .062, math.sin(a) * .034, 0) for a in [TAU * j / 12 for j in range(12)]], .013, m, 6, close=True)
        k.pop()


@prop("cleat", 2)
def cleat(k, n):
    if n == 0:
        k.cut(k.rounded(.34, .14, .05), .03, (0, .015, 0), ZINC, (-90, 0, 0), .005)
        for s in (-1, 1):
            k.tube([(s * .05, .02, 0), (s * .045, .11, 0)], [.032, .026], ZINC, 10)
            k.bolt((s * .13, .032, 0), .012)
        k.tube([(-.23, .155, 0), (-.13, .130, 0), (0, .125, 0), (.13, .130, 0), (.23, .155, 0)], [.012, .024, .028, .024, .012], ZINC, 10)
        k.tube([(-.10, .115, .045), (.02, .085, .05), (.10, .115, .01), (.03, .16, -.02), (-.10, .115, -.045), (.10, .10, -.05), (.18, .03, .02), (.22, .012, .16), (.10, .012, .26)], .012, FABRIC.of("c8b890"), 7)
    else:
        k.lathe([(.26, 0), (.26, .04), (.17, .08), (.14, .20), (.14, .42), (.22, .50), (.23, .56), (.18, .61), (0, .63)], (0, 0, 0), PAINT.of("1a1c1e"), sides=26)
        for i in range(6):
            a = TAU * i / 6
            k.bolt((math.cos(a) * .215, .045, math.sin(a) * .215), .018, RUST)
        for i in range(3):
            k.tube([(math.cos(a) * .162, .21 + i * .045 + .010 * math.sin(a + i), math.sin(a) * .162) for a in [TAU * j / 22 for j in range(22)]], .022, FABRIC.of("b8a47c"), 8, close=True)
        k.tube([(.14, .28, .08), (.30, .12, .22), (.55, .03, .40), (.95, .022, .50)], .022, FABRIC.of("b8a47c"), 8)


@prop("rope_coil", 2)
def rope_coil(k, n):
    m = FABRIC.of("b8a47c" if n == 0 else "2a6a8a")
    coil(k, .34, 5, 3, .017, m)
    k.tube([(.32, .09, .05), (.42, .05, .12), (.60, .018, .10), (.72, .018, .24)], .017, m, 7)


@prop("net_pile", 2)
def net_pile(k, n):
    c = FABRIC.of("1f5a48" if n == 0 else "6a5a3a")
    lay(k, 1.9, 1.5, .52, c, wild=1.0, nx=20, nz=18, round_=.8)
    lay(k, 1.3, 1.1, .74, c.shade(.8), (.1, .02, -.05), 40, 1.0, 16, 14, round_=.8)
    r = k.r
    for i in range(26):
        a, q = r.uniform(0, TAU), r.uniform(.15, .75)
        y = .50 * (1 - q) + .10
        k.tube([(math.cos(a + j * .22) * (q + .05 * math.sin(j * 2 + i)), y + .05 * math.sin(j * 1.7 + i), math.sin(a + j * .22) * (q + .05 * math.sin(j * 2 + i)) * .8) for j in range(6)], .006, c.shade(1.5), 4, fine=1 if i % 2 else 2)
    for i in range(12):
        a, q = r.uniform(0, TAU), r.uniform(.2, .8)
        k.push((math.cos(a) * q, .42 * (1 - q) + .20, math.sin(a) * q * .8), (r.uniform(0, 90), r.uniform(0, 180), 0))
        k.lathe([(.012, -.06), (.040, -.05), (.048, 0), (.040, .05), (.012, .06)], (0, 0, 0), FOAM.of(["e8601c", "f0ece0", "e8b01c"][(i + n) % 3]), sides=12, fine=0 if i < 8 else 2)
        k.pop()


@prop("fish_tote", 2)
def fish_tote(k, n):
    m = PLASTIC.of("8a9aa8" if n == 0 else "3a6a9a")
    w, d, h = 1.2, 1.05, .72
    for x in (-.45, 0, .45):
        k.box((.14, .10, d * .96), (x, .05, 0), m, bevel=.012)
    k.box((w * .94, .04, d * .94), (0, .12, 0), m, bevel=.01)
    for s in (-1, 1):
        k.box((.055, h - .12, d), (s * (w / 2 - .028), .12 + (h - .12) / 2, 0), m, bevel=.014)
        k.box((w, h - .12, .055), (0, .12 + (h - .12) / 2, s * (d / 2 - .028)), m, bevel=.014)
        for q in (-.3, 0, .3):
            k.box((.07, h - .22, .035), (q, .42, s * (d / 2 + .004)), m.shade(.9), bevel=.010, fine=2)
        k.box((.075, .07, d + .03), (s * (w / 2 - .02), h - .03, 0), m, bevel=.014)
        k.box((w + .03, .07, .075), (0, h - .03, s * (d / 2 - .02)), m, bevel=.014)
    k.text("COLDWATER", .11, (0, .46, d / 2 + .0225), WHITE, font=HEAVY, depth=0, fine=2)
    if n == 0:
        k.sheet(w * .9, d * .9, lambda u, v: .03 * math.sin(u * 9) * math.cos(v * 8) + .02 * math.sin(u * 23 + v * 19), (0, .60, 0), Mat("chrome", "c8dce4"), nx=18, nz=16)
        for i in range(9):
            k.push((k.r.uniform(-.38, .38), .635, k.r.uniform(-.32, .32)), (0, k.r.uniform(0, 360), k.r.uniform(-6, 6)))
            k.loft([[(x, math.sin(a) * hh, math.cos(a) * ww) for a in [TAU * j / 10 for j in range(10)]] for x, hh, ww in ((-.27, .004, .004), (-.20, .024, .030), (-.05, .036, .052), (.12, .028, .036), (.21, .011, .012))], Mat("chrome", "8a9aa8"), fine=0 if i < 6 else 2)
            k.cut([(.20, 0), (.29, .055), (.265, 0), (.29, -.055)], .005, (0, .0, 0), Mat("chrome", "6a7a88"), (-90, 0, 0), fine=0 if i < 6 else 2)
            k.pop()


# ----------------------------------------------------------------------------------------------------------- building sites
@prop("cable_spool", 2)
def cable_spool(k, n):
    r, w = .55, .62
    k.push((0, r, 0), (90, 0, 0))
    for s in (-1, 1):
        k.cyl(r, .045, (0, s * w / 2, 0), RAW, sides=32, bevel=.004)
        for i in range(6):
            a = TAU * i / 6
            k.bolt((math.cos(a) * .17, s * (w / 2 + .024), math.sin(a) * .17), .014)
        k.cyl(.045, .05, (0, s * w / 2, 0), DARK, sides=14, bevel=0)
        for i in range(-4, 5):
            k.box((.003, .001, 2 * math.sqrt(max(r * r - (i * .115) ** 2, 0)) * .98), (i * .115, s * (w / 2 + .0232), 0), DARK, bevel=0, fine=2)
    k.cyl(.20, w, (0, 0, 0), RAW.shade(.8), sides=20, bevel=0)
    if n == 1:
        for i in range(13):
            y = -.27 + i * .045
            k.lathe([(.40, y - .022), (.422, y), (.40, y + .022)], (0, 0, 0), PLASTIC.of("16171a"), sides=26, fine=0 if i % 2 == 0 else 1)
        k.cyl(.402, w - .04, (0, 0, 0), PLASTIC.of("16171a"), sides=24, bevel=0)
    k.pop()


@prop("pipe_stack", 3)
def pipe_stack(k, n):
    """Concrete, steel, PVC, lying along x."""
    r, l, m, rows = [(.30, 1.9, CONCRETE, (3, 2)), (.085, 3.0, RUST, (7, 6, 5, 4)), (.055, 3.0, PLASTIC.of("e8e8e0"), (9, 8, 7, 6, 5))][n]
    y = r
    for j, many in enumerate(rows):
        for i in range(many):
            if k.lod == 2 and n and 0 < j < len(rows) - 1 and 0 < i < many - 1:
                continue                              # nobody sees it from there
            z = (i - (many - 1) / 2) * r * 2.02
            k.push((k.r.uniform(-.03, .03), y, z), (0, 0, 90))
            k.lathe([(r * .80, -l / 2), (r, -l / 2), (r, l / 2), (r * .80, l / 2)], (0, 0, 0), m.shade(k.r.uniform(.85, 1.05)), sides=22 if n == 0 else 12 if k.lod < 2 else 6)
            k.lathe([(r * .80, l / 2), (r * .80, l / 2 - .5)], (0, 0, 0), m.shade(.35), sides=14, fine=1 if n else 2)
            k.lathe([(r * .80, -l / 2 + .5), (r * .80, -l / 2)], (0, 0, 0), m.shade(.35), sides=14, fine=1 if n else 2)
            k.pop()
        y += r * 1.75
    for x in (-l * .3, l * .3):
        for s in (-1, 1):
            k.box((.09, .09, .16), (x, .045, s * (rows[0] * r + .06)), RAW, bevel=.003)


@prop("lumber_stack", 2)
def lumber_stack(k, n):
    if n == 0:
        for x in (-.9, 0, .9):
            k.box((.09, .09, 1.1), (x, .045, 0), RAW.shade(.8), bevel=.003)
        for j in range(7):
            for i in range(11):
                if j == 6 and i > 6:
                    continue
                k.box((2.44, .038, .089), (k.r.uniform(-.03, .03), .11 + j * .0395, (i - 5) * .0915), RAW.shade(k.r.uniform(.85, 1.12)), bevel=.002, fine=0 if j == 6 or i in (0, 10) else (1 if j == 5 and i > 6 else 2 if j else 2))
        k.box((2.40, .23, .95), (0, .21, 0), RAW.shade(.6), bevel=0)
        for x in (-.7, .7):
            k.box((.03, .30, 1.03), (x, .235, 0), STEEL, bevel=0, fine=2)
    else:
        for x in (-.9, 0, .9):
            k.box((.09, .09, 1.2), (x, .045, 0), RAW.shade(.8), bevel=.003)
        for j in range(16):
            k.box((2.44, .0175, 1.22), (k.r.uniform(-.015, .015), .10 + j * .0182, k.r.uniform(-.012, .012)), WOOD.of("c8a26a").shade(.8 + .3 * (j % 2)), bevel=0, fine=0 if j in (0, 15) or j % 4 == 0 else 1)
        k.box((2.40, .28, 1.19), (0, .235, 0), RAW.shade(.7), bevel=0)


@prop("cement_mixer", 1)
def cement_mixer(k, n):
    o = PAINT.of("d8781c")
    k.tube([(-.38, .22, .30), (-.36, .60, .10), (0, .72, .02), (.36, .60, .10), (.38, .22, .30)], .022, o, 8)
    for s in (-1, 1):
        rod(k, (s * .36, .60, .10), (s * .34, .05, -.45), .022, o, 8)
        k.push((s * .42, .20, .30), (0, 0, 90))
        k.lathe([(.12, -.03), (.19, -.035), (.20, -.02), (.20, .02), (.19, .035), (.12, .03)], (0, 0, 0), RUBBER, sides=20)
        k.cyl(.12, .03, (0, 0, 0), STEEL, sides=16)
        k.pop()
    rod(k, (-.34, .05, -.45), (.34, .05, -.45), .020, o, 8)
    k.push((0, .86, .02), (52, 0, 0))
    k.lathe([(0, -.36), (.16, -.36), (.33, -.20), (.36, .02), (.33, .14), (.21, .40), (.20, .40), (.32, .13)], (0, 0, 0), o, sides=24)
    k.lathe([(.362, -.03), (.385, -.025), (.385, .025), (.362, .03)], (0, 0, 0), CAST, sides=30)
    k.lathe([(.205, .41), (.30, .12), (.33, .0)][::-1], (0, 0, 0), CONCRETE.shade(.6), sides=18)
    k.pop()
    k.box((.20, .30, .34), (.36, .78, .05), PAINT.of("2a2c30"), bevel=.02)
    k.tube([(-.38, .86, .02), (-.44, .86, .02)], .02, STEEL, 8)
    k.push((-.45, .86, .02), (0, 0, 90))
    k.tube([(math.cos(a) * .19, 0, math.sin(a) * .19) for a in [TAU * i / 20 for i in range(20)]], .012, CAST, 6, close=True)
    for i in range(3):
        a = math.pi * i / 3
        rod(k, (math.cos(a) * -.19, 0, math.sin(a) * -.19), (math.cos(a) * .19, 0, math.sin(a) * .19), .009, CAST, 5)
    k.pop()


@prop("wheelbarrow", 2)
def wheelbarrow(k, n):
    m = PAINT.of("2a6a4a")
    hi = [(-.32, .66, -.38), (.32, .66, -.38), (.27, .58, .44), (-.27, .58, .44)]
    lo = [(-.21, .36, -.22), (.21, .36, -.22), (.17, .34, .24), (-.17, .34, .24)]
    v = lo + hi
    f = [(0, 1, 2, 3)] + [(i, 4 + i, 4 + (i + 1) % 4, (i + 1) % 4) for i in range(4)]
    k.add(v, f, m, outward=False, angle=30)
    k.add([(x * .985, y + .004, z * .985) for x, y, z in v], [g[::-1] for g in f], m.shade(.8), angle=30)
    k.tube(hi, .011, m, 6, close=True)
    for s in (-1, 1):
        k.tube([(s * .05, .19, .62), (s * .17, .33, .20), (s * .25, .40, -.35), (s * .28, .56, -.95)], .017, WOOD.of("b88a54"), 8)
        k.cyl(.021, .13, (s * .279, .55, -.90), RUBBER, (75, 0, 0), sides=10)
        k.tube([(s * .20, .36, -.10), (s * .23, .02, -.30), (s * .21, .37, -.42)], .012, m, 6)
    k.push((0, .19, .62), (0, 0, 90))
    k.lathe([(.10, -.035), (.17, -.045), (.19, -.025), (.19, .025), (.17, .045), (.10, .035)], (0, 0, 0), RUBBER, sides=22)
    k.cyl(.10, .04, (0, 0, 0), STEEL, sides=16)
    k.cyl(.014, .16, (0, 0, 0), STEEL, sides=8)
    k.pop()
    if n == 1:
        k.sheet(.50, .66, lambda u, v: .17 * max(1 - (u * u * .9 + v * v * .9), 0) + .02 * math.sin(u * 13) * math.cos(v * 11), (0, .55, .02), Mat("concrete", "5a4634"), nx=14, nz=14)
        rod(k, (.05, .62, -.05), (.32, 1.35, -.42), .016, WOOD.of("c8995c"), 10)
        k.tube([(.26, 1.33, -.44), (.38, 1.38, -.42)], .014, WOOD.of("6a4022"), 8)


@prop("ladder", 2)
def ladder(k, n):
    m = Mat("steel", "b4b8ba") if n else PAINT.of("d8881c")
    if n == 0:                                        # an A
        for z, s in ((.42, 1), (-.42, -1)):
            for x in (-1, 1):
                rod(k, (x * .28, 0, z), (x * .19, 1.78, z * .10), .022, m, 4)
            for i in range(6):
                t = (i + .7) / 6.7
                if s > 0:
                    k.box(((.28 - .09 * t) * 2, .022, .085), (0, 1.78 * t, z * (1 - .9 * t)), STEEL, bevel=.003)
                elif i % 2 == 0:
                    rod(k, (-(.28 - .09 * t), 1.78 * t, z * (1 - .9 * t)), ((.28 - .09 * t), 1.78 * t, z * (1 - .9 * t)), .012, m, 6)
        k.box((.42, .035, .17), (0, 1.80, 0), PLASTIC.of("d8281c"), bevel=.008)
        for x in (-1, 1):
            k.tube([(x * .245, .75, .245), (x * .245, .72, 0), (x * .245, .75, -.245)], .006, STEEL, 5, fine=2)
            for z in (-.42, .42):
                k.box((.06, .04, .06), (x * .28, .02, z), RUBBER, bevel=.006)
        k.box((.004, .26, .04), (.262, .55, .32), PAINT.of("e8c01c"), bevel=0, fine=2)
    else:                                             # an extension ladder lying along x
        for q in (0, 1):
            for z in (-1, 1):
                k.box((3.0, .070, .028), (q * .25 - .12, .040 + q * .075, z * (.21 - q * .03)), m, bevel=.003)
            for i in range(10):
                x = -1.42 + i * .315 + q * .25
                rod(k, (x, .040 + q * .075, -.21 + q * .03), (x, .040 + q * .075, .21 - q * .03), .0145, m, 10, fine=0 if i % 2 == 0 else 1)
        for z in (-1, 1):
            k.box((.10, .10, .05), (-1.65, .05, z * .21), RUBBER, bevel=.008)
        k.tube([(1.2, .16, 0), (.4, .17, .02), (-.5, .16, -.02), (-1.5, .10, 0)], .005, FABRIC.of("e8b01c"), 5, fine=2)


@prop("gas_cylinder", 3)
def gas_cylinder(k, n):
    """Oxygen, acetylene, a pair on a cart with its hoses."""
    def one(c, r, h):
        k.lathe([(0, 0), (r * .94, 0), (r, .015), (r, h - r), (r * .80, h - r * .42), (r * .36, h - .01), (r * .34, h + .05)], (0, 0, 0), PAINT.of(c), sides=22)
        k.cyl(.022, .09, (0, h + .09, 0), BRASS, sides=10)
        k.cyl(.034, .014, (0, h + .145, 0), CAST, sides=10, fine=2)
        k.cyl(.014, .05, (0, h + .085, .035), BRASS, (90, 0, 0), sides=8)
    if n < 2:
        one(["2a7a4a", "8a2a20"][n], [.115, .15][n], [1.30, 1.0][n])
        k.text(["OXYGEN", "ACETYLENE"][n], [.085, .075][n], (0, .75 if n == 0 else .55, [.1155, .1505][n]), WHITE, (0, 0, 90), font=HEAVY, depth=0, fine=2)
        return
    k.box((.62, .03, .30), (0, .12, .0), PAINT.of("1a1c1e"), bevel=.004)
    for x, c, r, h in ((-.15, "2a7a4a", .115, 1.20), (.16, "8a2a20", .14, .92)):
        k.push((x, .135, .02))
        one(c, r, h)
        k.pop()
    for s in (-1, 1):
        k.tube([(s * .30, .12, -.14), (s * .28, 1.15, -.17), (s * .20, 1.32, -.30)], .014, PAINT.of("1a1c1e"), 8)
        k.push((s * .36, .15, -.12), (0, 0, 90))
        k.lathe([(.08, -.028), (.14, -.03), (.15, 0), (.14, .03), (.08, .028)], (0, 0, 0), RUBBER, sides=18)
        k.cyl(.08, .03, (0, 0, 0), STEEL, sides=14)
        k.pop()
    rod(k, (-.20, 1.32, -.30), (.20, 1.32, -.30), .014, RUBBER, 8)
    k.tube([(-.30, .82, .10), (0, .82, .17), (.30, .82, .10)], .006, CHROME, 5)
    for q, c in ((0, "2a7a4a"), (1, "a82a20")):
        k.tube([(-.15 + q * .31, 1.45 - q * .28, .06), (.10, 1.15, .20 + q * .02), (.32, .70, .20), (.36, .40, .16 + q * .03), (.30, .62, .22), (.12, 1.0, .24)], .008, RUBBER.of(c), 6)
        for w in (0, 1):
            k.cyl(.028, .02, (-.19 + q * .31 + w * .07, 1.47 - q * .28, .085), WHITE, (90, 0, 0), sides=14, fine=2)


@prop("generator", 2)
def generator(k, n):
    r = PAINT.of("b8281c" if n == 0 else "e0a81c")
    w, h, d = .68, .52, .48
    for x in (-1, 1):
        k.tube([(x * w / 2, .03, -d / 2), (x * w / 2, h - .05, -d / 2), (x * w / 2, h, -d / 2 + .05), (x * w / 2, h, d / 2 - .05), (x * w / 2, h - .05, d / 2), (x * w / 2, .03, d / 2)], .015, CAST, 8)
        for z in (-1, 1):
            k.cyl(.028, .03, (x * w / 2, .015, z * d / 2), RUBBER, sides=10)
    for z in (-1, 1):
        for y in (.05, h):
            rod(k, (-w / 2, y, z * (d / 2 - (.05 if y == h else 0))), (w / 2, y, z * (d / 2 - (.05 if y == h else 0))), .015, CAST, 8)
    k.box((.58, .15, .38), (0, .44, 0), r, bevel=.03)
    k.cyl(.035, .02, (.12, .525, 0), BLACKISH, sides=14)
    k.box((.27, .30, .34), (-.16, .20, 0), CAST, bevel=.02)
    for i in range(7):
        k.box((.28, .008, .35), (-.16, .10 + i * .034, 0), STEEL.shade(.6), bevel=0, fine=2)
    k.cyl(.13, .30, (.16, .20, 0), STEEL.shade(.7), (0, 0, 90), sides=20, bevel=.01)
    k.box((.25, .20, .03), (.17, .24, .225), DARK, bevel=.004)
    for i in range(3):
        k.cyl(.022, .012, (.09 + i * .07, .21, .242), WHITE.shade(.7), (90, 0, 0), sides=12, bevel=.002, fine=2)
    k.box((.05, .03, .008), (.10, .30, .242), glow("ff5030", .9), bevel=0, fine=2)
    k.cyl(.10, .05, (-.16, .22, .20), CAST, (90, 0, 0), sides=18, fine=2)
    k.box((.022, .022, .06), (-.10, .22, .24), RUBBER, bevel=.003, fine=2)
    k.text("GANNET 5500", .045, (0, .44, .191), WHITE, font=HEAVY, depth=0, fine=2)


@prop("hand_truck", 1)
def hand_truck(k, n):
    m = PAINT.of("a8281c")
    k.box((.38, .008, .20), (0, .02, .12), STEEL, bevel=.002)
    for s in (-1, 1):
        k.tube([(s * .16, .02, .02), (s * .16, 1.0, -.02), (s * .14, 1.20, -.10), (s * .05, 1.27, -.15), (0, 1.27, -.15)], .014, m, 8)
        k.push((s * .22, .12, -.10), (0, 0, 90))
        k.lathe([(.06, -.028), (.11, -.03), (.12, 0), (.11, .03), (.06, .028)], (0, 0, 0), RUBBER, sides=20)
        k.cyl(.06, .03, (0, 0, 0), STEEL, sides=14)
        k.pop()
        rod(k, (s * .16, .30, .01), (s * .16, .12, -.10), .010, m, 6)
    rod(k, (-.22, .12, -.10), (.22, .12, -.10), .010, STEEL, 8)
    for y in (.32, .62, .92):
        k.box((.32, .035, .008), (0, y, .012 - y * .03), m, bevel=.002)


@prop("pallet_jack", 1)
def pallet_jack(k, n):
    m = PAINT.of("e0a81c")
    for s in (-1, 1):
        k.box((.16, .05, 1.10), (s * .19, .09, .30), m, bevel=.010)
        k.cyl(.038, .10, (s * .19, .040, .74), PLASTIC.of("c85a2a"), (0, 0, 90), sides=14)
    k.box((.54, .20, .16), (0, .17, -.30), m, bevel=.014)
    k.cyl(.055, .26, (0, .32, -.36), CAST, sides=16)
    for s in (-1, 1):
        k.cyl(.090, .05, (s * .055, .090, -.42), PLASTIC.of("c85a2a"), (0, 0, 90), sides=20)
    rod(k, (0, .22, -.42), (0, 1.10, -.62), .019, CAST, 10)
    k.tube([(0, 1.08, -.615), (-.13, 1.14, -.63), (-.13, 1.25, -.655), (0, 1.29, -.665), (.13, 1.25, -.655), (.13, 1.14, -.63)], .014, RUBBER, 8, close=True)
    k.box((.012, .09, .012), (.04, 1.16, -.63), PAINT.of("b8281c"), bevel=.002, fine=2)


# ------------------------------------------------------------------------------------------------------- the gas station, money
@prop("gas_pump", 3)
def gas_pump(k, n):
    """New, diesel, an old one with rolling numbers."""
    r = k.r
    c = [PAINT.of("e8e4d8"), PAINT.of("2a5a3a"), PAINT.of("b8281c")][n]
    k.box((.92, .12, .62), (0, .06, 0), CONCRETE, bevel=.012)
    if n < 2:
        k.box((.80, .92, .46), (0, .58, 0), c, bevel=.012)
        k.box((.76, .50, .40), (0, 1.29, 0), DARK, bevel=.010)
        k.box((.84, .30, .48), (0, 1.69, 0), c, bevel=.014)
        k.text(["OTTER", "DIESEL"][n], .15, (0, 1.69, .2415), PAINT.of(["1a5a7a", "f0e8d0"][n]), font=HEAVY, depth=.001, fine=2)
        for q, (t, v) in enumerate((("SALE $", "42.17"), ("GALLONS", "9.604"))):
            k.box((.36, .085, .006), (-.13, 1.44 - q * .12, .201), glow("a8b8a0", .45), bevel=0)
            k.text(v, .055, (-.08, 1.44 - q * .12, .2045), DARK, font=SANS, depth=0, fine=1)
            k.text(t, .018, (-.27, 1.44 - q * .12, .2045), DARK, font=SANS, depth=0, fine=1)
        k.box((.17, .10, .006), (.22, 1.44, .201), glow("70b0e0", .6), bevel=0)
        for i in range(12):
            k.box((.030, .022, .010), (.18 + i % 3 * .040, 1.34 - i // 3 * .032, .203), CHROME, bevel=.003, fine=1)
        k.box((.10, .035, .02), (.22, 1.17, .205), DARK, bevel=.004, fine=2)
        for i in range(3 if n == 0 else 1):
            x = -.24 + i * .24 if n == 0 else 0
            k.box((.20, .15, .006), (x, .93, .233), PAINT.of([["e8c01c", "2a5aa8", "b8281c"][i], "1a1a1c"][n]), bevel=.002)
            k.text([["87", "89", "92"][i], "2"][n], .085, (x, .935, .2365), WHITE, font=HEAVY, depth=0, fine=2)
            k.box((.18, .025, .012), (x, .82, .236), WHITE.shade(.8), bevel=.003, fine=2)
    else:
        k.box((.62, 1.20, .42), (0, .72, 0), c, bevel=.05)
        k.cyl(.31, .42, (0, 1.32, 0), c, (90, 0, 0), sides=32, bevel=.03)
        k.cyl(.225, .010, (0, 1.32, .214), WHITE, (90, 0, 0), sides=30, bevel=0)
        k.lathe([(.225, 0), (.245, .004), (.245, .016), (.225, .020)], (0, 1.32, .210), CHROME, (90, 0, 0), 30)
        for q, v in enumerate(("0 4 8 2", "0 6 1 4")):
            k.box((.26, .070, .006), (0, 1.385 - q * .115, .221), DARK, bevel=0)
            k.text(v, .045, (0, 1.385 - q * .115, .2245), WHITE, font=HEAVY, depth=0, fine=2)
        k.lathe([(.07, 0), (.075, .03), (.19, .12), (.215, .22), (.17, .34), (0, .38)], (0, 1.62, 0), glow("fff0d0", 1.1), sides=24, squash=(1, .42))
        k.text("OTTER", .10, (0, 1.82, .093), PAINT.of("1a5a7a"), font=HEAVY, depth=0, fine=2)
        k.box((.40, .32, .008), (0, .62, .214), c.shade(1.1), bevel=.004)
        k.text("REGULAR", .07, (0, .66, .2195), WHITE, font=HEAVY, depth=0, fine=2)
    for s in ((-1, 1) if n == 0 else (1,)):           # hose and nozzle
        x = s * (.42 if n < 2 else .33)
        k.box((.05, .24, .16), (x, .98, .02), DARK, bevel=.010)
        k.push((x + s * .035, 1.0, .03), (0, 0, 0))
        k.box((.035, .15, .05), (0, .05, 0), PLASTIC.of("1a3a2a" if n == 1 else "1a1a1c"), (22, 0, 0), bevel=.010)
        k.tube([(0, .12, .03), (0, .15, .07), (0, .12, .13), (0, .05, .17)], .011, CHROME, 8)
        k.pop()
        k.tube([(x + s * .035, .97, .02), (x + s * .09, .60, .03), (x + s * .11, .28, .05), (x + s * .13, .22, .0), (x + s * .11, .50, -.10), (x + s * .05, 1.3, -.10), (x, 1.62, -.06)], .015, RUBBER, 8)


@prop("atm", 2)
def atm(k, n):
    """Standing in a store or out on the walk; and the one that got pulled out with a truck."""
    c = PAINT.of("1f4a6a")
    if n == 1:
        k.push((0, .30, .55), (-86, 9, 0))
    k.box((.56, .82, .52), (0, .41, 0), PAINT.of("d0d0cc"), bevel=.012)
    k.box((.58, .56, .50), (0, 1.10, 0), c, bevel=.016)
    k.push((0, 1.12, .255), (-14, 0, 0))
    k.box((.46, .42, .03), (0, 0, 0), DARK, bevel=.008)
    k.pane(.26, .20, (-.06, .08, .0162), "atm_screen", shine=.9 if n == 0 else 0)
    for i in range(12):
        k.box((.026, .020, .010), (-.115 + i % 3 * .034, -.075 - i // 3 * .028, .018), CHROME, bevel=.003, fine=1)
    k.box((.09, .012, .016), (.13, .10, .018), glow("40ff80", .9), bevel=.002, fine=2)
    k.box((.09, .012, .012), (.13, .02, .018), CHROME, bevel=.002, fine=2)
    k.pop()
    k.box((.24, .055, .06), (.02, .80, .262), CHROME, bevel=.008)
    k.box((.19, .018, .02), (.02, .80, .286), BLACKISH, bevel=0, fine=2)
    k.box((.58, .20, .30), (0, 1.48, -.06), glow("e0f0ff", .9 if n == 0 else 0) if n == 0 else WHITE.shade(.6), bevel=.010)
    k.text("CASH", .12, (0, 1.48, .0915), PAINT.of("1f4a6a"), font=HEAVY, depth=.001, fine=2)
    if n == 1:
        for x in (-.20, .20):
            for z in (-.18, .18):
                rod(k, (x, 0, z), (x + .02, -.12, z), .010, RUST, 6)
        k.pop()
        for i in range(12):
            k.push((k.r.uniform(-.6, .6), .003, k.r.uniform(.6, 1.1)), (0, k.r.uniform(0, 360), 0))
            k.box((k.r.uniform(.03, .10), .03, k.r.uniform(.03, .08)), (0, .012, 0), CONCRETE, (k.r.uniform(-20, 20), 0, 0), bevel=.004, fine=0 if i % 2 else 2)
            k.pop()
        for i in range(4):
            c_ = ["b8281c", "e8c01c", "1a1a1c", "2a5aa8"][i]
            k.tube([(-.05 + i * .03, .25, .55), (-.1 + i * .06, .10, .75), (-.15 + i * .10, .012, .95 + i * .03)], .005, PLASTIC.of(c_), 5)
    stickers(k, [((-.20, .55, .261), (0, 0, 0), .16), ((.18, .30, .261), (0, 0, 0), .18)], 1) if n == 0 else None


@prop("ev_charger", 2)
def ev_charger(k, n):
    w, h = (.34, 1.45) if n == 0 else (.62, 2.0)
    k.box((w + .14, .06, .40), (0, .03, 0), CONCRETE, bevel=.008)
    k.box((w, h, .26 if n == 0 else .42), (0, .06 + h / 2, 0), WHITE, bevel=.025)
    f = .13 if n == 0 else .21
    k.box((w * .86, h * .30, .012), (0, h * .78, f), DARK, bevel=.006)
    k.pane(w * .66, h * .17, (0, h * .80, f + .0068), "evcharge", shine=.8)
    k.box((w * 1.01, .03, f * 2.02), (0, h * .60, 0), glow("30e080", 1.2), bevel=.004)
    k.text("VOLT & VINE", w * .105, (0, h * .53, f + .002), PAINT.of("1a5a3a"), font=HEAVY, depth=0, fine=2)
    for s in ((1,) if n == 0 else (-1, 1)):
        k.box((.09, .17, .07), (s * w * .28, h * .40, f + .02), DARK, bevel=.010)
        k.tube([(s * w * .28, h * .36, f + .06), (s * w * .28, h * .22, f + .12), (s * w * .40, h * .08, f + .12), (s * (w * .5 + .06), h * .06, .06), (s * (w * .5 + .05), h * .30, 0), (s * w * .5, h * .5, 0)], .013, RUBBER, 8)
        k.cyl(.034, .09, (s * w * .28, h * .42, f + .07), PLASTIC.of("17181a"), (70, 0, 0), sides=14, bevel=.006)


# ----------------------------------------------------------------------------------------------------------------- the park
@prop("picnic_table", 2)
def picnic_table(k, n):
    m = [WOOD.of("9a7448"), PAINT.of("2a5a4a")][n]
    for i in range(5):
        k.box((1.80, .038, .135), (0, .74, (i - 2) * .143), m.shade(1 - (i % 2) * .08), bevel=.005)
    for s in (-1, 1):
        for q in (0, 1):
            k.box((1.80, .038, .135), (0, .44, s * (.62 + q * .143)), m.shade(1 - q * .08), bevel=.005)
        for x in (-.62, .62):
            k.push((x, .37, s * .32), (s * 28, 0, 0))
            k.box((.038, .84, .089), (0, 0, 0), m.shade(.9), bevel=.004)
            k.pop()
            k.bolt((x + .022, .40, s * .36), .010, None, (0, 0, -90))
    for x in (-.62, .62):
        k.box((.038, .089, 1.50), (x + .04, .378, 0), m.shade(.85), bevel=.004)
        k.box((.038, .089, .70), (x + .04, .675, 0), m.shade(.85), bevel=.004)
    if n == 0:
        k.text("D + R", .06, (.3, .7605, .02), DARK, (-90, 0, 12), font="C:/Windows/Fonts/segoeprb.ttf", depth=0, fine=1)


@prop("basketball_hoop", 1)
def basketball_hoop(k, n):
    rod(k, (0, 0, -1.0), (0, 3.0, -1.0), .057, ZINC, 14)
    k.tube([(0, 2.9, -1.0), (0, 3.25, -.75), (0, 3.35, -.12)], .045, ZINC, 12)
    rod(k, (0, 2.6, -.98), (0, 3.05, -.12), .025, ZINC, 8)
    k.box((1.40, .92, .035), (0, 3.33, -.06), WHITE, bevel=.006)
    for s in (-1, 1):
        k.box((.035, .92, .002), (s * .68, 3.33, -.0415), PAINT.of("b8281c"), bevel=0)
        k.box((1.40, .035, .002), (0, 3.33 + s * .442, -.0415), PAINT.of("b8281c"), bevel=0)
        k.box((.030, .34, .002), (s * .225, 3.27, -.0413), PAINT.of("b8281c"), bevel=0)
        k.box((.48, .030, .002), (0, 3.27 + s * .155, -.0413), PAINT.of("b8281c"), bevel=0)
    k.tube([(math.cos(a) * .23, 3.05, .23 + math.sin(a) * .23) for a in [TAU * i / 24 for i in range(24)]], .010, PAINT.of("e8601c"), 8, close=True)
    k.box((.12, .10, .06), (0, 3.05, -.03), PAINT.of("e8601c"), bevel=.006)
    for i in range(12):
        a, b = TAU * i / 12, TAU * (i + 1) / 12
        for s in (0, 1):
            a0, a1 = (a, b) if s == 0 else (b, a)
            k.tube([(math.cos(a0) * .225, 3.04, .23 + math.sin(a0) * .225), (math.cos((a0 + a1) / 2) * .165, 2.86, .23 + math.sin((a0 + a1) / 2) * .165), (math.cos(a1) * .125, 2.66, .23 + math.sin(a1) * .125)], .0035, FABRIC.of("e8e4d8"), 4, fine=0 if i % 2 == 0 else 1)
    k.lathe([(.16, 0), (.16, .02), (.07, .03)], (0, 0, -1.0), ZINC, sides=18)


@parted("playground", {"__slide": [0], "__swing": [1], "__orca": [2]})
def playground(k, n):
    r_, b_, y_ = PAINT.of("c8281c"), PAINT.of("2456a8"), PAINT.of("e8b01c")
    if n == 0:
        for x in (-.32, .32):
            for z in (-1.55, -.75):
                rod(k, (x, 0, z), (x, 2.35, z), .035, b_, 10)
            k.tube([(x, 1.45, -1.55), (x, 1.5, -1.9), (x, .02, -2.35)], .022, b_, 8)
            for y in (1.85, 2.30):
                rod(k, (x, y, -1.55), (x, y, -.75), .018, b_, 6)
        for i in range(5):
            t = i / 5
            rod(k, (-.32, 1.38 - 1.36 * t, -1.94 - .40 * t), (.32, 1.38 - 1.36 * t, -1.94 - .40 * t), .018, y_, 6)
        k.box((.70, .05, .86), (0, 1.40, -1.15), STEEL, bevel=.006)
        rings = []
        for z, y in ((-.74, 1.43), (-.45, 1.34), (.75, .42), (1.05, .30), (1.40, .27)):
            rings.append([(-.26, y + .16, z), (-.23, y, z), (.23, y, z), (.26, y + .16, z), (.29, y + .16, z), (.26, y - .03, z), (-.26, y - .03, z), (-.29, y + .16, z)][::-1])
        k.loft(rings, PLASTIC.of("e8b01c"), angle=30)
        for x in (-.2, .2):
            rod(k, (x, 0, 1.2), (x, .27, 1.2), .025, b_, 8)
        k.push((0, 2.35, -1.15))
        k.cut([(-.55, 0), (.55, 0), (0, .45)], .95, (0, 0, 0), r_, bevel=.01)
        k.pop()
    elif n == 1:
        for x in (-1.55, 1.55):
            for z in (-.85, .85):
                rod(k, (x + math.copysign(.12, x), 0, z), (x, 2.3, 0), .038, b_, 10)
            rod(k, (x + math.copysign(.055, x), 1.0, -.48), (x + math.copysign(.055, x), 1.0, .48), .022, b_, 8)
        rod(k, (-1.60, 2.32, 0), (1.60, 2.32, 0), .045, r_, 12)
        for q, (x, sw) in enumerate(((-.70, .0), (.70, .30))):
            for s in (-1, 1):
                top, bot = (x + s * .22, 2.28, 0), (x + s * .20, .52 + sw * .15, sw)
                for i in range(18):
                    t = i / 18
                    p = tuple(top[j] + (bot[j] - top[j]) * t for j in range(3))
                    p2 = tuple(top[j] + (bot[j] - top[j]) * (t + 1 / 18) for j in range(3))
                    rod(k, p, p2, .0055 if i % 2 else .0085, ZINC, 4, fine=0 if i % 2 == 0 else 1)
                if k.lod:
                    rod(k, top, bot, .006, ZINC, 4)
            k.sheet(.46, .17, lambda u, v: .045 * u * u, (x, .49 + sw * .15, sw), RUBBER, nx=8, nz=2)
    else:
        for i in range(30 if k.lod < 2 else 0):
            a = i * .9
            k.tube([(math.cos(a + j * .3) * .085, .04 + (i + j * .33) * .0105, math.sin(a + j * .3) * .085) for j in range(4)], .012, CAST, 6)
        k.box((.40, .03, .40), (0, .015, 0), CAST, bevel=.004)
        b, wh = PAINT.of("16181c"), WHITE
        k.push((0, .38, 0), (0, -90, 0))
        k.loft([[(x, y + math.sin(a) * h, math.cos(a) * w) for a in [TAU * i / 18 for i in range(18)]] for x, y, w, h in ((-.52, .22, .02, .02), (-.40, .19, .05, .06), (-.20, .16, .105, .115), (.05, .15, .135, .14), (.25, .15, .12, .125), (.38, .15, .08, .085), (.45, .14, .02, .025))], b)
        k.soft((.56, .08, .17), (.10, .035, 0), wh, puff=.4, round_=.5, n=8)
        k.cut([(-.07, 0), (.10, 0), (-.03, .22), (-.07, .21)], .035, (-.10, .27, 0), b, bevel=.012)
        flat(k, [(-.50, 0), (-.67, .17), (-.62, .03), (-.62, -.03), (-.67, -.17)], .03, .21, b, .008)
        for s in (-1, 1):
            k.ball(.034, (.30, .205, s * .090), wh, 12, squash=(1.5, .7, .5))
            rod(k, (.20, .23, s * .06), (.20, .25, s * .22), .015, y_, 8)
        k.box((.22, .03, .20), (.03, .295, 0), y_, bevel=.010)
        k.pop()


@prop("drinking_fountain", 1)
def drinking_fountain(k, n):
    k.lathe([(.15, 0), (.15, .04), (.10, .08), (.085, .70), (.12, .78), (.19, .84), (.20, .90), (.185, .90), (.14, .85), (0, .83)], (0, 0, 0), IRON, sides=24)
    k.tube([(.10, .88, -.08), (.09, .955, -.07), (.05, .965, -.03)], .010, CHROME, 8)
    k.cyl(.022, .02, (0, .80, .155), CHROME, (60, 0, 0), sides=14)
    k.cyl(.018, .004, (0, .835, 0), BLACKISH, sides=12, bevel=0, fine=2)


@prop("statue", 3)
def statue(k, n):
    """A fisherman hauling a line, an orca breaching, a heron. Bronze that has seen some weather."""
    k.box((1.5, .16, 1.5), (0, .08, 0), STONE, bevel=.015)
    k.box((1.15, .85, 1.15), (0, .58, 0), STONE.shade(.92), bevel=.02)
    k.box((1.28, .10, 1.28), (0, 1.05, 0), STONE, bevel=.02)
    k.box((.62, .34, .02), (0, .62, .580), PAINT.of("3a3022"), bevel=.004)
    k.text(["LOST AT SEA", "SHE KEEPS WATCH", "PATIENCE"][n], .055 if n != 1 else .045, (0, .67, .5915), BRASS, font="C:/Windows/Fonts/cambriab.ttf", depth=0, fine=2)
    k.text(["1889 1962", "CASCARA 1974", "GIFT OF THE PORT"][n], .035, (0, .57, .5915), BRASS, font="C:/Windows/Fonts/cambriab.ttf", depth=0, fine=2)
    k.push((0, 1.10, 0))
    m = OLD
    if n == 0:
        for s, z in ((-1, .16), (1, -.14)):
            k.tube([(s * .16, 0, z), (s * .15, .48, z + .05), (s * .11, .95, 0)], [.095, .10, .13], m, 12)
            k.soft((.17, .12, .34), (s * .16, .06, z + .06), m, puff=.3, round_=.45, n=6)
        k.loft([[(math.cos(a) * w, y, z + math.sin(a) * d) for a in [TAU * i / 18 for i in range(18)]][::-1] for y, w, d, z in ((.62, .30, .22, 0), (.95, .24, .18, 0), (1.25, .28, .19, .03), (1.45, .27, .17, .05), (1.55, .12, .11, .06))], m)
        k.ball(.125, (0, 1.72, .09), m, 18, squash=(.86, 1.12, 1))
        k.soft((.17, .15, .12), (0, 1.63, .17), m, puff=.4, round_=.5, n=6)
        k.lathe([(.27, 0), (.24, .02), (.14, .05), (.125, .13), (.05, .16), (0, .165)], (0, 1.78, .07), m, (-8, 0, 0), 22, squash=(1, 1.2))
        for s, h in ((-1, (-.12, 1.20, .52)), (1, (.10, 1.02, .46))):
            k.tube([(s * .25, 1.42, .05), (s * .37, 1.14, .16), h], [.085, .078, .058], m, 12)
            k.ball(.062, h, m, 10)
        k.tube([(-.12, 1.40, .75), (-.12, 1.20, .52), (.10, 1.02, .46), (.22, .60, .52), (.30, .10, .45), (.10, .02, .50), (-.2, .03, .42)], .017, m, 8)
        coil(k, .20, 2, 3, .017, m, (-.30, 0, .40), 6)
    elif n == 1:
        k.sheet(1.15, 1.15, lambda u, v: .16 * max(1 - (u * u + v * v), 0) + .05 * math.sin(u * 9) * math.cos(v * 8) * max(1 - (u * u + v * v), 0), (0, 0, 0), m, nx=18, nz=18)
        path = [(-.18, .05, .30, .26), (-.16, .50, .31, .29), (-.05, .95, .29, .28), (.10, 1.35, .22, .22), (.24, 1.62, .13, .14), (.32, 1.75, .03, .03)]
        k.loft([[(x + math.cos(a) * w * .85, y - math.cos(a) * w * .35, math.sin(a) * d) for a in [TAU * i / 20 for i in range(20)]][::-1] for x, y, w, d in path], m)
        k.push((-.38, .88, 0), (0, 0, 66))
        k.cut([(-.16, 0), (.17, 0), (-.04, .46), (-.12, .44)], .06, (0, 0, 0), m, bevel=.02)
        k.pop()
        for s in (-1, 1):
            k.push((.16, .95, s * .25), (s * 38, 0, -30))
            k.soft((.22, .05, .44), (0, 0, s * .20), m, puff=.4, round_=.5, n=6)
            k.pop()
    else:
        for s in (-1, 1):
            k.tube([(s * .05, 0, 0), (s * .045, .40, -.03), (s * .04, .80, .02)], .014, m, 8)
            for a in (-30, 0, 30, 180):
                rod(k, (s * .05, .012, 0), (s * .05 + math.sin(math.radians(a)) * .12, .008, math.cos(math.radians(a)) * .12), .010, m, 5, .004)
        k.push((0, .95, 0), (-22, 0, 0))
        k.loft([[(math.cos(a) * w, math.sin(a) * h, z) for a in [TAU * i / 16 for i in range(16)]] for z, w, h in ((-.52, .02, .015), (-.36, .09, .08), (-.10, .14, .15), (.15, .11, .14), (.27, .045, .06))], m)
        k.pop()
        k.tube([(0, 1.05, .22), (0, 1.20, .33), (0, 1.36, .24), (0, 1.52, .20), (0, 1.64, .28)], [.055, .040, .032, .030, .036], m, 12)
        k.ball(.05, (0, 1.66, .31), m, 12, squash=(.8, .85, 1.3))
        k.tube([(0, 1.655, .35), (0, 1.64, .62)], [.024, .003], m, 8)
        k.tube([(0, 1.70, .27), (0, 1.70, .14), (0, 1.66, .06)], [.012, .008, .002], m, 6)
        for i in range(9):
            a = -.6 + i * .15
            k.tube([(.35 + .02 * i - .1, 0, -.35 + .03 * i), (.36 + .02 * i - .1, .5, -.36 + .03 * i), (.36 + .02 * i - .1 + math.sin(a) * .18, .85 + .1 * (i % 3), -.36 + .03 * i)], [.012, .010, .003], m, 5, fine=0 if i % 2 else 2)
    k.pop()


# ------------------------------------------------------------------------------------------------------- streets and walls
SIGNS = [("no_parking", "noparking", .30, .45), ("tow_away", "towaway", .30, .45), ("one_way", "oneway", .91, .30), ("dne", "dne", .75, .75), ("yield", "yield", .75, .67), ("dead_end", "deadend", .75, .75),
         ("speed25", "speed25", .60, .75), ("speed35", "speed35", .60, .75), ("school", "school", .75, .75), ("work", "work", .75, .75), ("loading", "loading", .30, .45), ("ferry", "ferry", .60, .45), ("tsunami", "tsunami", .60, .60), ("nrtor", "nrtor", .60, .75)]


@prop("road_sign", len(SIGNS))
def road_sign(k, n):
    _, name, w, h = SIGNS[n]
    top = 2.25 + h
    k.box((.045, top + .04, .030), (0, top / 2, -.022), ZINC, bevel=.004)
    for i in range(int(top / .10)):
        k.cyl(.0055, .002, (0, .06 + i * .10, -.0065), DARK, (90, 0, 0), sides=6, bevel=0, fine=1)
    if name in ("yield", "deadend", "school", "work"):
        o = {"yield": [(0, -h / 2), (w / 2, h / 2), (-w / 2, h / 2)], "school": [(-w / 2, -h / 2), (w / 2, -h / 2), (w / 2, h * .1), (0, h / 2), (-w / 2, h * .1)]}.get(name, [(0, -h / 2), (w / 2, 0), (0, h / 2), (-w / 2, 0)])
        k.cut(o, .004, (0, top - h / 2, -.0025), ZINC)
        # the print is square, so only what lies on the plate may show: cut its outline out of it
        v = [(x, top - h / 2 + y, .0006) for x, y in o]
        k.add(v, [tuple(range(len(o)))], Mat("paper", (1, 1, 1), wear=.5), [[(x / w + .5, y / h + .5) for x, y in o]], prints=[name])
    else:
        k.cut(k.rounded(w, h, .03), .004, (0, top - h / 2, -.0025), ZINC)
        k.pane(w * .985, h * .985, (0, top - h / 2, .0006), name, gloss=.5)
        if name.startswith("speed"):                  # big enough to read from a car
            k.box((w * .90, h * .90, .0004), (0, top - h / 2, .0012), WHITE, bevel=0)
            k.text("SPEED", h * .13, (0, top - h * .17, .0016), DARK, font=HEAVY, depth=0, fine=2)
            k.text("LIMIT", h * .13, (0, top - h * .34, .0016), DARK, font=HEAVY, depth=0, fine=2)
            k.text(name[5:], h * .42, (0, top - h * .69, .0016), DARK, font=HEAVY, depth=0)
    for q in (.25, .75):
        k.cyl(.008, .006, (0, top - h * q, .003), STEEL, (90, 0, 0), sides=8, fine=1)


@prop("parking_block", 2)
def parking_block(k, n):
    m = CONCRETE if n == 0 else RUBBER
    k.cut([(-.10, 0), (.10, 0), (.06, .13), (-.06, .13)], 1.8, (0, 0, 0), m, (0, 90, 0), bevel=.010)
    for s in (-1, 1):
        k.cyl(.012, .01, (s * .65, .133, 0), RUST, sides=8, fine=2)
        if n == 1:
            for q in (.25, .55):
                k.box((.10, .090, .004), (s * q, .065, .0825), YELLOW, (-17, 0, 0), bevel=0, fine=2)
    if n == 0:
        k.tube([(.60, .13, .02), (.70, .06, .085), (.78, .02, .10)], .004, RUST, 4, fine=2)


@prop("guardrail", 2)
def guardrail(k, n):
    """Four meters of it, one straight and one that met a car."""
    pro = [(-.155, .0), (-.135, .035), (-.095, .075), (-.055, .075), (-.02, .012), (.02, .012), (.055, .075), (.095, .075), (.135, .035), (.155, 0)]
    def z_of(x):
        return -.42 * math.exp(-((x - .3) / .55) ** 2) if n else 0
    xs = [-2 + 4 * i / 16 for i in range(17)] if n else [-2, 2]
    rows = [[(x, .55 + y - (.12 * math.exp(-((x - .3) / .55) ** 2) if n else 0), .02 + z + z_of(x)) for y, z in pro] for x in xs]
    v = [p for r in rows for p in r]
    m = len(pro)
    f = [(j * m + i, (j + 1) * m + i, (j + 1) * m + i + 1, j * m + i + 1) for j in range(len(rows) - 1) for i in range(m - 1)]
    k.add(v, f, ZINC, angle=45)
    k.add([(x, y, z - .004) for x, y, z in v], [g[::-1] for g in f], ZINC.shade(.8), angle=45)
    for x in (-1.0, 1.0) if not n else (-1.0, .55, 1.6):
        lean = z_of(x) * 60
        k.push((x, 0, z_of(x) * .55 - .10), (lean, 0, 0))
        k.box((.10, .82, .15), (0, .41, 0), WOOD.of("6a5a48"), bevel=.006)
        k.box((.10, .32, .10), (0, .56, .07), WOOD.of("6a5a48"), bevel=.005, fine=2)
        k.pop()
    if not n:
        for x in (-1.9, 1.9):
            for y in (.45, .55, .65):
                k.bolt((x, y, .075), .011, None, (90, 0, 0))


@prop("utility_pole", 2)
def utility_pole(k, n):
    w = WOOD.of("6a5442")
    k.lathe([(.16, 0), (.15, 2.0), (.115, 10.2), (0, 10.22)], (0, 0, 0), w, sides=14)
    k.box((2.5, .11, .09), (0, 9.55, .13), w, bevel=.006)
    k.box((2.1, .11, .09), (0, 8.75, .13), w, bevel=.006)
    for s in (-1, 1):
        rod(k, (s * .75, 9.50, .13), (0, 8.95, .13), .014, ZINC, 6)
        for q, y in ((1.12, 9.60), (.62, 9.60), (.92, 8.80)):
            k.lathe([(.018, 0), (.018, .05), (.048, .06), (.040, .09), (.050, .10), (.036, .14), (0, .15)], (s * q, y, .13), CERAMIC.of("6a4a3a"), sides=12, fine=0)
    if n == 0:
        k.push((0, 7.3, .36))
        k.lathe([(0, 0), (.20, 0), (.215, .03), (.215, .80), (.19, .86), (0, .89)], (0, 0, 0), PAINT.of("8a9090"), sides=22)
        for a in range(-60, 61, 24):
            k.box((.008, .64, .05), (math.sin(math.radians(a)) * .235, .42, math.cos(math.radians(a)) * .235), PAINT.of("8a9090"), (0, a, 0), bevel=0, fine=2)
        for s in (-1, 1):
            k.lathe([(.03, 0), (.045, .02), (.03, .05), (.045, .07), (.03, .10), (.02, .16)], (s * .10, .87, 0), CERAMIC.of("c8c8c0"), sides=12)
            k.tube([(s * .10, 1.03, 0), (s * .14, 1.30, -.12), (s * .62, 2.40, -.22)], .008, RUBBER, 5)
        k.pop()
        k.box((.10, .5, .10), (0, 7.7, .16), ZINC, bevel=.004)
    else:
        k.tube([(0, 6.3, .12), (0, 6.75, .7), (0, 6.9, 1.6)], .030, ZINC, 10)
        k.loft([[(-w_, y, z), (w_, y, z), (w_ * .8, y + h_, z), (-w_ * .8, y + h_, z)] for z, y, w_, h_ in ((1.55, 6.86, .06, .08), (1.70, 6.83, .13, .14), (2.05, 6.83, .15, .13), (2.22, 6.86, .08, .06))], ZINC)
        k.box((.20, .03, .34), (0, 6.83, 1.90), glow("ffb45a", 5.0), bevel=.006)
    k.cyl(.11, .30, (.17, 3.4, 0), PAINT.of("8a9090"), sides=14)
    rod(k, (.155, 0, .02), (.13, 3.3, .02), .016, ZINC, 6)
    k.pane(.20, .28, (0, 1.75, .155), "flyer_cat", (0, 0, 5))
    k.pane(.18, .25, (-.03, 1.42, .1575), "flyer_room", (0, 0, -7))
    for i in range(16):
        k.box((.012, .003, .002), (k.r.uniform(-.06, .06), k.r.uniform(1.2, 2.0), .1585), CHROME, (0, 0, k.r.uniform(-60, 60)), bevel=0, fine=1)
    k.box((.09, .05, .003), (0, 2.25, .150), Mat("chrome", "b0b4b6"), bevel=0, fine=2)


@prop("standpipe", 1)
def standpipe(k, n):
    m = PAINT.of("b8281c")
    k.cyl(.055, .55, (0, .27, 0), m, sides=14)
    k.lathe([(.09, 0), (.09, .02), (.058, .03)], (0, 0, 0), m, sides=16)
    k.box((.20, .13, .13), (0, .60, 0), m, bevel=.03)
    for s in (-1, 1):
        k.push((s * .09, .61, .05), (68, s * 28, 0))
        k.cyl(.045, .13, (0, .05, 0), BRASS, sides=16)
        k.cyl(.054, .035, (0, .125, 0), BRASS, sides=8, bevel=.004)
        k.tube([(.0, .14, 0), (.03, .10, .05), (.03, .0, .06)], .0025, CHROME, 4, fine=2)
        k.pop()
    k.text("AUTO SPKR", .028, (0, .672, .0655), WHITE, font=HEAVY, depth=0, fine=1)


@prop("ac_unit", 2)
def ac_unit(k, n):
    """One for a window sill (its back at -z, sticking out), one for a roof."""
    r = k.r
    if n == 0:
        k.box((.62, .40, .55), (0, .20, 0), WHITE.shade(.85), bevel=.012)
        for i in range(13):
            k.box((.56, .008, .010), (0, .055 + i * .024, .278), DARK, (30, 0, 0), bevel=0, fine=1)
        for s in (-1, 1):
            for i in range(6):
                k.box((.010, .012, .30), (s * .311, .10 + i * .035, .02), DARK, bevel=0, fine=2)
        k.tube([(.22, .01, .24), (.22, -.10, .26)], .006, RUST, 5, fine=2)
        k.box((.05, .10, .002), (.24, .06, .2795), RUST, bevel=0, fine=2)
    else:
        for x in (-.45, .45):
            k.box((.10, .10, 1.0), (x, .05, 0), WOOD.of("5a4a3a"), bevel=.005)
        k.box((1.20, .80, 1.0), (0, .50, 0), WHITE.shade(.75), bevel=.014)
        for z, t in ((.505, 0), (-.505, 180)):
            for i in range(26):
                k.box((.006, .62, .012), (-.54 + i * .0432, .50, z), DARK if i % 2 else STEEL, bevel=0, fine=1 if i % 2 else 2)
        k.cyl(.40, .06, (0, .92, 0), DARK, sides=30, bevel=.004)
        for i in range(5):
            a = TAU * i / 5
            k.push((math.cos(a) * .20, .945, math.sin(a) * .20), (0, -math.degrees(a), 0))
            k.box((.32, .006, .13), (0, 0, 0), CAST, (18, 0, 0), bevel=0, fine=2)
            k.pop()
        for q in (.10, .20, .30, .39):
            k.tube([(math.cos(a) * q, .965, math.sin(a) * q) for a in [TAU * i / 26 for i in range(26)]], .004, STEEL, 4, close=True, fine=0 if q == .39 else 2)
        k.tube([(.60, .25, .30), (.80, .25, .30), (.85, .05, .30), (1.2, .04, .30)], .022, FOAM.of("2a2a2a"), 8)


@prop("satellite_dish", 1)
def satellite_dish(k, n):
    k.tube([(0, 0, -.22), (0, .28, -.22), (0, .42, -.12)], .020, ZINC, 10)
    k.box((.16, .012, .16), (0, .006, -.22), ZINC, bevel=.003)
    k.push((0, .50, 0), (58, 0, 0))
    k.lathe([(0, 0), (.10, .008), (.20, .032), (.29, .070), (.295, .072), (.290, .062), (.20, .022), (0, -.012)], (0, 0, 0), WHITE.shade(.8), sides=28, squash=(1, 1.12))
    k.tube([(0, .02, .30), (0, .22, .26), (0, .36, .06)], .010, ZINC, 6)
    k.cyl(.030, .08, (0, .36, .03), WHITE, sides=12, bevel=.004)
    k.pop()
    k.tube([(0, .30, -.20), (.10, .10, -.25), (.12, .008, -.40)], .005, RUBBER, 5, fine=2)


@prop("vent", 3)
def vent(k, n):
    """A mushroom, a turbine, a kitchen's."""
    if n == 0:
        k.box((.42, .06, .42), (0, .03, 0), ZINC, bevel=.006)
        k.cyl(.14, .36, (0, .22, 0), ZINC, sides=20)
        k.lathe([(.24, .38), (.25, .40), (.20, .48), (.08, .53), (0, .54)], (0, 0, 0), ZINC, sides=24)
        k.lathe([(.14, .40), (.24, .38)], (0, 0, 0), DARK, sides=20)
    elif n == 1:
        k.box((.44, .05, .44), (0, .025, 0), ZINC, bevel=.006)
        k.cyl(.16, .24, (0, .16, 0), ZINC, sides=20)
        for i in range(20):
            a = TAU * i / 20
            pts = [(math.cos(a + t * .35) * q, y, math.sin(a + t * .35) * q) for t, (q, y) in enumerate(((.17, .30), (.24, .40), (.24, .52), (.15, .62), (.05, .65)))]
            k.tube(pts, .016, Mat("steel", "c0c4c6"), 4, flat=.25, fine=0 if i % 2 == 0 else 2)
        k.ball(.15, (0, .46, 0), DARK, 12)
        k.cyl(.17, .02, (0, .29, 0), ZINC, sides=20)
    else:
        k.box((.70, .30, .70), (0, .15, 0), ZINC, bevel=.008)
        k.tube([(0, .25, 0), (0, .85, 0), (0, 1.05, .10), (0, 1.10, .42)], .20, ZINC, 18)
        k.cyl(.205, .02, (0, 1.10, .43), DARK, (84, 0, 0), sides=20, bevel=0)
        for y in (.45, .75):
            k.lathe([(.202, y), (.215, y + .008), (.215, y + .022), (.202, y + .03)], (0, 0, 0), ZINC, sides=20, fine=2)
        for i in range(8):
            k.box((k.r.uniform(.02, .06), k.r.uniform(.05, .22), .003), (k.r.uniform(-.25, .25), k.r.uniform(.05, .20), .3515), Mat("chrome", "3a2a14"), bevel=0, fine=2)


@prop("water_tank", 1)
def water_tank(k, n):
    """Up on a roof, on legs."""
    for x in (-1, 1):
        for z in (-1, 1):
            rod(k, (x * .95, 0, z * .95), (x * .80, 1.8, z * .80), .06, RUST, 8)
            k.box((.24, .02, .24), (x * .95, .01, z * .95), RUST, bevel=.003)
        rod(k, (x * .92, .35, -.92), (x * .82, 1.6, .82), .018, RUST, 6)
        rod(k, (x * .92, .35, .92), (x * .82, 1.6, -.82), .018, RUST, 6)
        rod(k, (-.92, .35, x * .92), (.82, 1.6, x * .82), .018, RUST, 6)
    for i in range(7):
        k.box((2.3, .09, .14), (0, 1.86, -.9 + i * .30), WOOD.of("5a4a3a"), bevel=.004)
    many = 32
    for i in range(many):
        a = TAU * i / many
        k.push((math.cos(a) * 1.05, 3.0, math.sin(a) * 1.05), (0, 90 - math.degrees(a), 0))
        k.box((TAU * 1.05 / many * .985, 2.2, .05), (0, 0, 0), WOOD.of("7a5a3e").shade(.8 + .35 * k.r.random()), bevel=.004, fine=1)
        k.pop()
    if k.lod:
        k.cyl(1.07, 2.2, (0, 3.0, 0), WOOD.of("7a5a3e"), sides=20, bevel=0)
    for i in range(7):
        y = 2.0 + i * .32 * (1 + i * .01)
        k.lathe([(1.077, y), (1.092, y + .008), (1.077, y + .016)], (0, 0, 0), RUST, sides=32, fine=0 if i % 2 == 0 else 2)
    k.lathe([(1.22, 4.06), (1.20, 4.12), (0, 4.75)], (0, 0, 0), ZINC, sides=24)
    k.cyl(.10, .16, (0, 4.76, 0), ZINC, sides=12)
    rod(k, (0, 1.8, 0), (0, 0, 0), .07, ZINC, 12)
    for s in (-1, 1):
        rod(k, (s * .20, .02, 1.16), (s * .20, 4.05, 1.16), .014, RUST, 6)
    for i in range(12):
        rod(k, (-.20, .25 + i * .33, 1.16), (.20, .25 + i * .33, 1.16), .010, RUST, 5, fine=0 if i % 2 else 2)


@prop("flagpole", 1)
def flagpole(k, n):
    k.lathe([(.18, 0), (.18, .04), (.10, .10), (.055, .12), (.030, 7.6), (0, 7.62)], (0, 0, 0), Mat("steel", "c0c4c6"), sides=16)
    k.ball(.07, (0, 7.68, 0), BRASS, 14)
    rod(k, (.07, 1.2, 0), (.045, 7.5, 0), .004, FABRIC.of("e8e4d8"), 4)
    k.box((.03, .14, .03), (.07, 1.25, 0), ZINC, bevel=.004, fine=2)
    def wave(u, v):
        return (.05 + .10 * (u + 1) / 2) * math.sin(u * 5.5 + v * .8)
    for (v0, v1, c) in ((.33, 1.0, "1f4a6a"), (-.33, .33, "e8e4d8"), (-1.0, -.33, "2a6a4a")):
        nx = 16 if k.lod == 0 else 8 if k.lod == 1 else 4
        ny = 3 if k.lod == 0 else 1
        v = [(.05 + 1.5 * i / nx, 6.95 + .45 * (v0 + (v1 - v0) * j / ny) - .10 * (i / nx) ** 2, wave(i / nx * 2 - 1, 0)) for j in range(ny + 1) for i in range(nx + 1)]
        f = [(j * (nx + 1) + i, j * (nx + 1) + i + 1, (j + 1) * (nx + 1) + i + 1, (j + 1) * (nx + 1) + i) for j in range(ny) for i in range(nx)]
        k.add(v, f, FABRIC.of(c), angle=80)
        k.add([(x, y, z - .003) for x, y, z in v], [g[::-1] for g in f], FABRIC.of(c), angle=80)
