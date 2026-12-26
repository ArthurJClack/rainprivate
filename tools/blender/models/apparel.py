"""Clothes that nobody has on: shoes in pairs, gloves, folded stacks, and the shop furniture they lie and hang on."""
import math

from kit import CARD, CHROME, FABRIC, FOAM, KNIT, LEATHER, PAINT, PAPER, PLASTIC, RAW, ROOMWOOD, RUBBER, STEEL, WOOD, Mat
from . import model
from .shops import BLACK, f_
from .tools import HEAVY, SANS, TAU

WHITE = PAINT.of("ece8de")
DENIM = ("22304a", "3a5272", "15181e", "6a86a4")
TEES = ("ece8de", "26282c", "7b2f35", "2f4a36", "2b3a55", "b9572b", "8a8f92", "d8a840", "5a7a8a")
WOOL = ("7b2f35", "2f4a36", "c9b48c", "2b3a55", "8a8f92", "b9572b", "e4dcc8", "3c2f2a")
LINES = ("PORT HALLOWAY", "ROWING CLUB", "GULL ISLAND", "TIDE TABLE", "FERRY CREW", "CASCARA", "WET SINCE 1889")


def outline(k, y, back, front, w, s=0.0, heel=.80, n=22):
    """One slice of a foot, toes to +z. s: which foot, its big toe side."""
    n = max(int(n * (1, .5, .28)[k.lod]), 6)
    out = []
    mid, half = (back + front) / 2, (front - back) / 2
    for i in range(n):
        a = TAU * i / n
        c, q = math.cos(a), math.sin(a)
        t = (q + 1) / 2                                       # 0 at the heel, 1 at the toe
        wide = w * (heel + (1 - heel) * math.sin(min(t * 1.5, 1.0) * math.pi / 2))
        x = math.copysign(abs(c) ** .82, c) * wide * (1 - .10 * max(t - .8, 0) * 5)
        out.append((x + s * (.010 * math.sin(t * math.pi) - .006 * t), y, mid + math.copysign(abs(q) ** .90, q) * half))
    return out


# Slices of the upper from the sole to the ankle: height, heel, toe, half the width.
LOW = [(.024, -.130, .140, .044), (.040, -.133, .140, .046), (.056, -.133, .128, .045), (.070, -.130, .095, .042), (.082, -.127, .050, .038), (.092, -.125, .012, .035), (.100, -.126, -.018, .034)]
HIGH = LOW[:5] + [(.096, -.124, .018, .037), (.112, -.121, -.012, .036), (.135, -.120, -.026, .037), (.155, -.121, -.028, .039)]


def upper(k, rows, m, s, lift=0.0, inside=None):
    if k.lod == 2:
        k.loft([outline(k, y + lift, b, f, w, s) for y, b, f, w in (rows[0], rows[3], rows[-1])], m, caps=True, angle=60)
        return
    rings = [outline(k, y + lift, b, f, w, s) for y, b, f, w in rows]
    y, b, f, w = rows[-1]
    k.loft(rings + [outline(k, y + lift + .003, b + .003, f - .003, w - .003, s), outline(k, y + lift - .004, b + .007, f - .007, w - .007, s)], m, caps=False, angle=60)
    if k.lod < 2:
        k.loft([outline(k, y + lift - .004, b + .007, f - .007, w - .007, s), outline(k, max(y + lift - .055, .030), b + .010, f - .009, w - .010, s)], inside or FABRIC.of("2a2826"), caps=True, angle=60)


def clip(ring, y, zc, out):
    """What is in front of zc, the rest pressed flat there."""
    side = {}
    for i, (x, _, z) in enumerate(ring):
        x2, _, z2 = ring[(i + 1) % len(ring)]
        if (z < zc) != (z2 < zc):
            q = x + (x2 - x) * (zc - z) / (z2 - z)
            side[q > 0] = q
    lo, hi = side.get(False, 0) - out, side.get(True, 0) + out
    return [(x + math.copysign(out, x), y, z + out) if z >= zc else (min(max(x, lo), hi), y, zc) for x, _, z in ring]


def cap_of(k, rows, zc, m, s, lift=0.0, out=.0016, fine=2):
    """The front of an upper once more, a little further out: a toe cap."""
    rings = []
    for y, b, f, w in rows:
        rings.append(clip(outline(k, y, b, f, w, s), y + lift, zc, out))
    y, b, f, w = rows[-1]
    rings.append([(x * .95, y + .001, max(z - .005, zc)) for x, y, z in rings[-1]])
    k.loft(rings, m, caps=False, fine=fine, angle=70)


def front(rows, y):
    """How far forward the tongue is at a height."""
    for a, b in zip(rows, rows[1:]):
        if a[0] <= y <= b[0]:
            t = (y - a[0]) / (b[0] - a[0])
            return a[2] + (b[2] - a[2]) * t
    return rows[-1][2]


def laces(k, rows, m, ys, s, lift=0.0, r=.0021):
    for i, y in enumerate(ys):
        z = front(rows, y) - .012
        k.tube([(-.021, y + lift - .003, z - .006), (-.008, y + lift + .006, z + .010), (.010, y + lift + .006, z + .009), (.021, y + lift - .003, z - .008)], r, m, 5, fine=1 if i % 2 else 2)
    y = ys[-1]
    z = front(rows, y)
    for q in (-1, 1):
        k.tube([(0, y + lift + .004, z), (q * .016, y + lift + .012, z + .006), (q * .022, y + lift + .002, z + .012), (q * .004, y + lift + .002, z + .004)], r * .9, m, 5, fine=1)
        k.tube([(0, y + lift + .004, z), (q * .014, y + lift - .008, z + .020), (q * .024, y + lift - .022, z + .030)], r * .9, m, 5, fine=1)


def sole(k, m, s, thick=.024, w=.047, out=.004, y=0.0, lugs=0, back=-.137, toe=.146):
    k.loft([outline(k, y, back + .004, toe - .008, w - .003, s), outline(k, y + thick * .3, back - out * .3, toe, w, s), outline(k, y + thick * .85, back - out * .2, toe, w, s), outline(k, y + thick, back + .002, toe - .003, w - .002, s)], m, angle=50)
    if lugs and k.lod == 0:
        ring = outline(k, y + thick * .28, back - out * .3, toe, w, s, n=lugs * 3)
        for i, (x, h, z) in enumerate(ring):
            a, b = ring[i - 1], ring[(i + 1) % len(ring)]
            k.box((.012, thick * .62, .009), (x, h, z), m, (0, math.degrees(math.atan2(-(b[2] - a[2]), b[0] - a[0])), 0), bevel=0, fine=1)


def one_shoe(k, kind, c, s=0):
    """A single shoe standing on its sole, toe to +z. s: -1 the left one, 1 the right one."""
    pale = RUBBER.of("e6e2d6")
    if kind == "sneaker":
        m = FABRIC.of(c)
        sole(k, pale, s, .028, .049)
        k.loft([outline(k, .012, -.139, .147, .0495, s), outline(k, .015, -.139, .147, .0495, s)], RUBBER.of(c).shade(.8), fine=1)
        upper(k, LOW, m, s)
        cap_of(k, LOW[:4], .076, LEATHER.of(c).shade(1.35), s)
        for q in (-1, 1):                              # three bars, a mark of nobody
            for i in range(3):
                k.box((.002, .036, .008), (q * .0445 + s * .008, .056, -.030 + i * .017), WHITE, (0, 0, q * 6), bevel=0, fine=2)
        k.box((.022, .030, .003), (0, .078, -.1275), WHITE, (6, 0, 0), bevel=.001, fine=2)
        laces(k, LOW, FABRIC.of("efece2"), (.068, .074, .080, .086, .092), s)
    elif kind in ("work", "trail"):
        work = kind == "work"
        m = LEATHER.of(c) if work else FABRIC.of(c)
        rows = HIGH if work else LOW[:-1] + [(.094, -.124, .004, .036), (.108, -.124, -.018, .037)]
        sole(k, RUBBER.of("1c1a18") if work else RUBBER.of("d86a28"), s, .030, .050, lugs=9)
        if work:
            k.loft([outline(k, .030, -.138, .147, .0495, s), outline(k, .034, -.138, .147, .0495, s)], LEATHER.of("b08850"), fine=2)
            cap_of(k, LOW[:4], .072, m.shade(.8), s, .006)
        else:
            for q in (-1, 1):
                for i in range(4):
                    k.tube([(q * .046 + s * .008, .036, -.070 + i * .034), (q * .042 + s * .008, .074, -.050 + i * .020)], .0028, PLASTIC.of("2a2c30"), 5, flat=.4, fine=2 if i % 2 else 1)
            cap_of(k, LOW[:3], .098, RUBBER.of("2a2c30"), s, .006)
        upper(k, rows, m, s, .006)
        laces(k, rows, FABRIC.of("c8a050" if work else "2a2c30"), (.074, .082, .092, .106, .122, .140) if work else (.070, .078, .086, .096), s, .006, .0026)
        if work:
            k.tube([(-.010, .154, -.127), (-.010, .180, -.134), (.010, .180, -.134), (.010, .154, -.127)], .0035, m.shade(.7), 5, fine=1, flat=.4)
    elif kind == "rain":
        m = RUBBER.of(c)
        sole(k, RUBBER.of(c).shade(.55), s, .026, .048, lugs=7)
        rows = LOW[:5] + [(.100, -.124, .020, .039), (.130, -.120, -.004, .041), (.190, -.124, -.006, .046), (.255, -.128, .000, .050), (.300, -.130, .004, .052)]
        upper(k, rows, m, s, .002)
        y, b, f, w = rows[-1]
        k.loft([outline(k, y - .022, b - .002, f + .002, w + .002, s), outline(k, y - .016, b - .003, f + .003, w + .003, s), outline(k, y + .001, b - .003, f + .003, w + .003, s)], m.shade(.6), caps=False, fine=2)
        k.box((.018, .022, .003), (0, .270, .006), WHITE, bevel=.001, fine=2)
    elif kind == "dress":
        m = LEATHER.of(c)
        k.loft([outline(k, 0, -.128, -.062, .034, s, .9), outline(k, .022, -.130, -.060, .035, s, .9)], RUBBER.of("141210"))
        sole(k, LEATHER.of("5a3a20"), s, .009, .043, y=.014, back=-.132, toe=.152)
        rows = [(.024, -.127, .147, .0405), (.036, -.129, .147, .041), (.050, -.129, .128, .040), (.064, -.126, .082, .037), (.076, -.123, .036, .034), (.086, -.121, .000, .032), (.096, -.122, -.024, .031)]
        upper(k, rows, m, s, 0, LEATHER.of("8a6a44"))
        cap_of(k, rows[:4], .080, m.shade(.7), s, 0, .0010)
        laces(k, rows, FABRIC.of("1a1816"), (.068, .074, .080, .086), s, 0, .0014)
    elif kind == "sandal":
        sole(k, RUBBER.of("2a2622"), s, .022, .046, lugs=6)
        k.loft([outline(k, .022, -.130, .138, .043, s), outline(k, .027, -.131, .139, .043, s)], LEATHER.of("a47a4a"))
        m = LEATHER.of(c)
        for z, h, w in ((.086, .036, .046), (.038, .056, .047), (-.070, .062, .040))[:3 if k.lod < 2 else 0]:
            k.tube([(-w + s * .008, .018, z - .008), (-w * .86 + s * .008, .018 + h * .72, z), (0 + s * .008, .020 + h, z + .005), (w * .86 + s * .008, .018 + h * .72, z), (w + s * .008, .018, z - .008)], .0085, m, 7, flat=.30)
        k.tube([(-.034, .074, -.070), (-.031, .078, -.100), (0, .080, -.124), (.031, .078, -.100), (.034, .074, -.070)], .0075, m, 7, flat=.30)
        for q in (-1, 1):
            k.tube([(q * .031, .076, -.102), (q * .036, .040, -.098), (q * .037, .018, -.094)], .0065, m, 6, flat=.30, fine=2)
        k.box((.004, .016, .018), (.044 + s * .008, .060, .038), CHROME, (0, 0, 24), bevel=.001, fine=2)
    elif kind == "hightop":
        m = FABRIC.of(c)
        sole(k, pale, s, .026, .047, toe=.144)
        k.loft([outline(k, .020, -.138, .1455, .0482, s), outline(k, .023, -.138, .1455, .0482, s)], RUBBER.of("a82a24"), fine=2)
        upper(k, HIGH, m, s)
        cap_of(k, LOW[:4], .084, pale, s, 0, .0022, 0)
        k.cyl(.0175, .003, (-(s or 1) * .040 + s * .004, .118, -.074), WHITE, (0, 0, 90), sides=18, bevel=0, fine=2)
        k.text("PH", .010, (-(s or 1) * .0425 + s * .004, .1135, -.074), PAINT.of("1f3a6a"), (0, -(s or 1) * 90, 0), font=HEAVY, depth=0, fine=1)
        laces(k, HIGH, FABRIC.of("efece2"), (.074, .082, .092, .102, .114, .128, .144), s, 0, .0023)
    else:                                              # heels
        m = LEATHER.of(c)
        n = 13 if k.lod < 2 else 5
        def lift(t):
            return .072 * (1 - min(max((t - .08) / .62, 0), 1)) ** 1.5
        rings = []
        for i in range(n):
            t = i / (n - 1)
            z = -.105 + t * .225
            w = .027 + .014 * math.sin(min(t * 1.25, 1) * math.pi) + .004 * t
            w *= 1 - max(t - .82, 0) * 4.6
            x = s * (.008 * math.sin(t * math.pi))
            y = lift(t)
            h = (.052 - .075 * t) if t < .45 else .018 if t < .60 else .036 - abs(t - .74) * .06
            open_ = .008 < t < .60
            rings.append([(x - w, y, z), (x + w, y, z), (x + w, y + h * .7, z), (x + w * .72, y + h, z), (x + w * .60, y + (.006 if open_ else h * 1.08), z), (x - w * .60, y + (.006 if open_ else h * 1.08), z), (x - w * .72, y + h, z), (x - w, y + h * .7, z)])
        k.loft(rings, m, angle=50)
        k.lathe([(0, 0), (.0055, 0), (.0055, .004), (.0065, .020), (.012, .052), (.021, .070), (0, .074)], (0, 0, -.090), m, sides=14)


KINDS = (("sneaker", "2a5a9a"), ("work", "8a5a2a"), ("rain", "c8a020"), ("dress", "1c1816"), ("trail", "4a6a5a"), ("sandal", "4a3020"), ("hightop", "26282c"), ("heel", "8a1c24"))


def pair(k, kind, c, at=(0, 0, 0), turn=0.0, gap=.056):
    with k.push(at, (0, turn, 0)):
        for s in (-1, 1):
            with k.push((s * gap, 0, k.r.uniform(-.006, .006)), (0, s * k.r.uniform(2, 6), 0)):
                one_shoe(k, kind, c, -s)


@model("items", "shoes_pair", 8)
def shoes_pair(k, n):
    """Sneakers, work boots, rain boots, dress shoes, trail shoes, sandals, high tops, heels."""
    pair(k, *KINDS[n])


# --------------------------------------------------------------------------------------------------------------- gloves
def glove(k, kind, c, at=(0, 0, 0), turn=0.0, s=1):
    """One, lying on its back, fingers to +z, the thumb on the side of s."""
    m = {"work": FABRIC, "leather": LEATHER, "latex": RUBBER, "winter": KNIT}[kind].of(c)
    fat = {"work": 1.0, "leather": .88, "latex": .78, "winter": 1.22}[kind]
    with k.push(at, (0, turn, 0)):
        k.soft((.090, .024 * fat, .100), (0, .012 * fat, 0), m, puff=.35, round_=.5, n=6)
        if k.lod == 2:
            k.box((.084, .018, .075), (0, .011 * fat, .080), m, bevel=0)
        for i, (x, l, a) in enumerate(() if k.lod == 2 else ((-.034, .062, -7), (-.0115, .080, -2), (.0115, .074, 3), (.034, .056, 9))):
            x, a = x * s * -1, math.radians(a * -s)
            z = .044
            k.tube([(x, .012 * fat, z - .012), (x + math.sin(a) * l * .5, .015 * fat, z + l * .5), (x + math.sin(a) * l, .010 * fat, z + l)], [.0118 * fat, .0112 * fat, .0088 * fat], m, 8, least=5)
        if k.lod < 2:
            k.tube([(s * -.036, .012 * fat, -.026), (s * -.062, .013 * fat, .004), (s * -.072, .011 * fat, .036)], [.0135 * fat, .0125 * fat, .0095 * fat], m, 8, least=5)
        cuff = {"work": FABRIC.of("3a5a8a"), "leather": m.shade(.75), "latex": m, "winter": KNIT.of("e4dcc8")}[kind]
        l = .062 if kind != "leather" else .030
        k.soft((.084 if kind != "latex" else .072, .024 * fat, l), (0, .012 * fat, -.046 - l / 2), cuff, puff=.15, round_=.45, n=5)
        if kind == "work":
            k.box((.064, .003, .050), (0, .0245, .008), LEATHER.of("c8a468"), bevel=.001, fine=2)
        elif kind == "leather":
            for i in range(3):
                k.tube([(-.022 + i * .022, .0225, -.026), (-.024 + i * .024, .0225, .026)], .0014, m.shade(.6), 5, fine=1)
        elif kind == "winter":
            for z in (-.008, .010, .028):
                k.box((.078, .004, .006), (0, .0275, z - .012), KNIT.of("e4dcc8"), bevel=.001, fine=2)


GLOVES = (("work", "c8bca0"), ("leather", "2a1c14"), ("latex", "4a7ab4"), ("winter", "7b2f35"))


@model("items", "gloves", 4)
def gloves(k, n):
    """Work, leather, latex, wool."""
    kind, c = GLOVES[n]
    glove(k, kind, c, (-.050, 0, 0), 6, -1)
    glove(k, kind, c, (.045, .004, .006), -10, 1)


# --------------------------------------------------------------------------------------------------------------- folded
def fold_tee(k, c, at, turn=0.0, line=None, collar=True):
    """A shirt folded around a card, front up, its collar to -z."""
    m = FABRIC.of(c)
    with k.push(at, (0, turn, 0)):
        k.soft((.245, .024, .315), (0, .012, 0), m, puff=.20, round_=.48, n=6 if collar else 4)
        if collar:
            k.tube([(.052 * math.cos(a), .0245, -.140 + .046 * math.sin(a)) for a in [math.pi * i / 8 for i in range(9)]], .0052, m.shade(.82), 6, fine=2, flat=.6)
        if line:
            ink = WHITE if sum(int(c[i:i + 2], 16) for i in (0, 2, 4)) < 380 else BLACK
            k.text(line, .016, (0, .0262, .010), ink, (-90, 0, 0), font=HEAVY, depth=0, fine=1, width=.19)
            k.text("EST. 1889", .008, (0, .0262, .032), ink, (-90, 0, 0), font=SANS, depth=0, fine=1)


def fold_shirt(k, c, at, turn=0.0, top=True):
    """With buttons and a stiff collar, plaid now and then."""
    m = FABRIC.of(c)
    with k.push(at, (0, turn, 0)):
        k.soft((.240, .030, .320), (0, .015, 0), m, puff=.18, round_=.45, n=6 if top else 4)
        if not top:
            return
        k.box((.026, .002, .300), (0, .0312, .006), m.shade(1.25), bevel=0, fine=2)
        for i in range(5):
            k.cyl(.0045, .002, (0, .0330, -.090 + i * .052), PLASTIC.of("e8e2d2"), sides=8, bevel=0, fine=1)
        for s in (-1, 1):
            k.box((.062, .008, .034), (s * .034, .034, -.140), m.shade(1.1), (0, s * -22, s * 4), bevel=.002, fine=2)
        k.box((.058, .003, .062), (.070, .0318, -.050), m.shade(1.15), bevel=.001, fine=1)


def fold_jeans(k, c, at, turn=0.0, top=True):
    """In three, the pocket up, the stitching at the front."""
    m = FABRIC.of(c)
    seam = FABRIC.of("c08038")
    with k.push(at, (0, turn, 0)):
        if k.lod:
            k.soft((.230, .047, .300), (0, .0235, 0), m, puff=.10, round_=.35, n=4)
        else:
            for i in range(3):
                k.soft((.230, .017, .300), (0, .0085 + i * .015, -.003 * i), m.shade(1 - .06 * i), puff=.16, round_=.5, n=5 if top and i == 2 else 3)
        if not top:
            return
        k.box((.200, .002, .0015), (0, .0478, .120), seam, bevel=0, fine=1)
        k.cut([(-.055, .06), (.055, .06), (.055, -.03), (0, -.055), (-.055, -.03)], .002, (0, .0470, .030), m.shade(1.12), (-90, 0, 0), fine=2)
        k.box((.046, .002, .030), (.070, .0475, -.105), LEATHER.of("a4703a"), bevel=0, fine=2)


def fold_knit(k, c, at, turn=0.0, top=True):
    m = KNIT.of(c)
    with k.push(at, (0, turn, 0)):
        k.soft((.265, .044, .310), (0, .022, 0), m, puff=.28, round_=.5, n=6 if top else 4)
        if not top:
            return
        k.tube([(.055 * math.cos(a), .044, -.130 + .040 * math.sin(a)) for a in [math.pi * i / 8 for i in range(9)]], .009, m.shade(.88), 7, fine=2, flat=.7)


HIGHS = {fold_tee: .0225, fold_shirt: .029, fold_jeans: .045, fold_knit: .040}


def stack(k, what, colors, at, turn=0.0, line=None):
    """The same thing in many sizes on top of each other. Where it ends: a height."""
    x, y, z = at
    if k.lod == 2 and len(set(colors)) == 1:
        h = HIGHS[what] * len(colors)
        k.box((.245, h, .31), (x, y + h / 2, z), (KNIT if what is fold_knit else FABRIC).of(colors[0]), (0, turn, 0), bevel=0)
        return y + h
    for i, c in enumerate(colors):
        q = (x + k.r.uniform(-.004, .004), y, z + k.r.uniform(-.006, .006))
        t = turn + k.r.uniform(-2.5, 2.5)
        if what is fold_tee:
            what(k, c, q, t, line if i == len(colors) - 1 else None, i == len(colors) - 1)
        else:
            what(k, c, q, t, i == len(colors) - 1)
        y += HIGHS[what]
    return y


def hanger(k, m=None):
    """The hook at the origin, its arms along x."""
    k.tube([(.018 * math.cos(a), -.020 + .018 * math.sin(a), 0) for a in [math.radians(200 - i * 26) for i in range(10)]] + [(0, -.052, 0), (0, -.066, 0)], .0022, STEEL, 6, fine=2)
    k.tube([(-.205, -.128, 0), (-.110, -.090, 0), (0, -.066, 0), (.110, -.090, 0), (.205, -.128, 0)], [.006, .008, .009, .008, .006], m or WOOD.of("a4774a"), 7, fine=2)


@model("items", "folded", 4)
def folded(k, n):
    """A stack of shirts, one of jeans, one on a hanger, and what one takes off at night."""
    if n == 0:
        y = stack(k, fold_tee, ("8a8f92", "ece8de", "2b3a55"), (0, 0, 0))
        fold_shirt(k, "7b2f35", (.004, y, 0), 3)
    elif n == 1:
        stack(k, fold_jeans, (DENIM[0], DENIM[2], DENIM[1]), (0, 0, 0))
    elif n == 2:
        k.push((0, .020, -.26), (-90, 0, 0))
        k.push((0, 0, 0), (0, 0, 180))
        k.push((0, 0, 0), (0, 0, 180))
        hanger(k)
        m = FABRIC.of("2f4a36")
        k.cut([(-.055, -.075), (-.21, -.125), (-.33, -.33), (-.245, -.375), (-.195, -.29), (-.205, -.70), (.205, -.70), (.195, -.29), (.245, -.375), (.33, -.33), (.21, -.125), (.055, -.075), (0, -.105)], .024, (0, 0, 0), m, bevel=.006)
        k.box((.022, .56, .003), (0, -.40, .0125), m.shade(1.3), bevel=0, fine=2)
        for i in range(6):
            k.cyl(.0055, .003, (0, -.16 - i * .095, .0145), PLASTIC.of("e8e2d2"), (90, 0, 0), sides=10, bevel=0, fine=1)
        for s in (-1, 1):
            k.cut([(0, 0), (s * .062, .032), (s * .070, -.018), (s * .020, -.050)], .006, (0, -.100, .013), m.shade(1.15), fine=2)
            k.box((.080, .090, .003), (s * .095, -.26, .0125), m.shade(1.15), bevel=.001, fine=2)
        for _ in range(3):
            k.pop()
    else:
        for i, (c, w) in enumerate((("2b3a55", .36), ("ece8de", .30), ("7b2f35", .26), ("3a3a40", .20))):
            k.soft((w, .050, w * .82), (k.r.uniform(-.04, .04), .022 + i * .026, k.r.uniform(-.03, .03)), FABRIC.of(c), (k.r.uniform(-8, 8), k.r.uniform(0, 180), k.r.uniform(-8, 8)), puff=.5, round_=.5, rough=.022, n=9)


# ----------------------------------------------------------------------------------------------------------- shop pieces
def card(k, words, at, high=.17, wide=.13, turn=0.0, c="b83028"):
    """A price in a stand."""
    with k.push(at, (0, turn, 0)):
        k.box((wide * .7, .008, .050), (0, .004, 0), Mat("chrome", "c8d4d8"), bevel=.002, fine=2)
        k.box((wide, high, .003), (0, .008 + high / 2, 0), PAPER.of("f2eee2"), (-6, 0, 0), bevel=0, fine=2)
        k.box((wide, high * .26, .001), (0, .008 + high * .85, .0010 + .0), PAPER.of(c), (-6, 0, 0), bevel=0, fine=1)
        for i, (w, h) in enumerate(words):
            k.text(w, h, (0, .008 + high * (.60 - i * .27), .0035), BLACK, (-6, 0, 0), font=HEAVY, depth=0, fine=1, width=wide * .9)


@f_("clothes_table", 5)
def clothes_table(k, n):
    """Tees, jeans, sweaters, shirts, shoes: piles by size on two levels."""
    m = (ROOMWOOD, RAW.of("b59a74"), ROOMWOOD, WOOD.of("5a3a24"), ROOMWOOD)[n]
    k.box((1.5, .038, .9), (0, .701, 0), m, bevel=.006)
    k.box((1.40, .030, .80), (0, .200, 0), m, bevel=.005)
    for s in (-1, 1):
        k.box((1.36, .075, .022), (0, .645, s * .39), m)
        k.box((.022, .075, .74), (s * .68, .645, 0), m)
        for t in (-1, 1):
            k.box((.062, .682, .062), (s * .69, .341, t * .385), m, bevel=.006)
    r = k.r
    top = .720
    if n == 4:
        k.box((1.28, .13, .30), (0, top + .065, -.24), m, bevel=.005)
        for i in range(6):
            kind, c = KINDS[(i * 3 + 1) % 7]
            pair(k, kind, c, (-.52 + i * .208, top + .13, -.24), r.uniform(-8, 8), .048)
        for i in range(6):
            kind, c = KINDS[(i * 5) % 7]
            if kind == "rain":
                kind, c = "sneaker", "b82a28"
            pair(k, kind, c, (-.58 + i * .232, top, .15), r.uniform(-8, 8), .050)
        for i in range(7):
            shoe_box(k, (-.52 + i * .19 - (.05 if i > 3 else 0), .216, r.uniform(-.06, .06)), i, 2 if i % 3 else 1, 90)
        card(k, (("SHOES", .020), ("2ND PAIR", .012), ("HALF OFF", .014)), (.60, top, .32), .15, .12, -14)
        return
    what = (fold_tee, fold_jeans, fold_knit, fold_shirt)[n]
    pal = (TEES, DENIM, WOOL, ("7b2f35", "2b3a55", "2f4a36", "c9b48c", "8a8f92"))[n]
    for j in range(2):
        for i in range(5):
            c = pal[(i + j * 3) % len(pal)]
            many = r.randrange(3, 8) if what is not fold_knit and what is not fold_jeans else r.randrange(2, 5)
            stack(k, what, [c] * many, (-.58 + i * .29, top, -.20 + j * .40), 0, LINES[(i + j * 2) % len(LINES)] if n == 0 else None)
    for i in range(5):
        c = pal[(i * 2 + 1) % len(pal)]
        stack(k, what, [c] * r.randrange(3, 6), (-.54 + i * .27, .216, .10))
    words = ((("TEES", .026), ("2 FOR $30", .016)), (("DENIM", .022), ("$54", .026)), (("WOOL", .024), ("$68", .026)), (("SHIRTS", .020), ("$42", .026)))[n]
    card(k, words, (.145, top, .0), .16, .13)


def shoe_box(k, at, i, high=1, turn=0.0, lid=True):
    c = ("b83028", "26282c", "d8a840", "2a5a9a", "e4dcc8")[i % 5]
    with k.push(at, (0, turn, 0)):
        if k.lod == 2:
            k.box((.20, .112 * high, .32), (0, .056 * high, 0), CARD.of(c), bevel=0)
            return
        for q in range(high):
            m = CARD.of(c)
            k.box((.195, .088, .315), (0, .046 + q * .112, 0), m, bevel=.002)
            k.box((.201, .026, .321), (0, .097 + q * .112, 0), m.shade(1.25), bevel=.002)
            k.box((.070, .036, .001), (.040, .046 + q * .112, .1582), PAPER, bevel=0, fine=2)
            k.text(str(7 + (i * 3 + q) % 6), .020, (.055, .037 + q * .112, .1592), BLACK, font=HEAVY, depth=0, fine=1)
            k.text(("GANNET", "TREADWELL", "OSPREY", "LOWTIDE", "KETTLE")[i % 5], .016, (-.045, .048 + q * .112, .1592), WHITE if c != "e4dcc8" else BLACK, font=HEAVY, depth=0, fine=1, width=.078)


@f_("clothes_shelf", 5)
def clothes_shelf(k, n):
    """Against the wall: jeans by size, knits, shoes over their boxes, boots, hats and gloves."""
    m = (ROOMWOOD, ROOMWOOD, WOOD.of("5a3a24"), RAW.of("b59a74"), ROOMWOOD)[n]
    k.box((1.80, 2.10, .016), (0, 1.05, -.200), m.shade(.85), bevel=.001)
    for x in (-.888, -.296, .296, .888):
        k.box((.024, 2.10, .40), (x, 1.05, 0), m, bevel=.003, fine=0 if abs(x) > .5 else 2)
    k.box((1.80, .09, .39), (0, .045, 0), m.shade(.7), bevel=.002)
    k.box((1.84, .16, .43), (0, 2.02, 0), m, bevel=.005)
    k.text(("DENIM", "KNITWEAR", "SHOES", "BOOTS", "HATS & GLOVES")[n], .070, (0, 1.985, .2165), WHITE, font=HEAVY, depth=0)
    ys = (.10, .47, .84, 1.21, 1.58) if n != 3 else (.10, .54, .98, 1.42)
    r = k.r
    for y in ys:
        k.box((1.76, .022, .385), (0, y - .011, 0), m, bevel=.003)
    for j, y in enumerate(ys):
        for b in range(3):
            x = -.592 + b * .592
            if n in (0, 1):
                what = (fold_jeans, fold_knit)[n] if (j + b) % 5 or n == 1 else fold_shirt
                pal = (DENIM, WOOL)[n]
                for q in (-1, 1):
                    c = pal[(j + b * 2 + (q > 0)) % len(pal)]
                    stack(k, what, [c] * r.randrange(3, 7), (x + q * .137, y, .015))
                if n == 0:
                    k.box((.060, .034, .002), (x - .20, y - .012, .1945), PAPER, bevel=0, fine=2)
                    k.text("W%d" % (28 + (j * 3 + b) * 2 % 16), .018, (x - .20, y - .021, .196), BLACK, font=HEAVY, depth=0, fine=1)
            elif n == 2:
                if j < 2:
                    for q in (-1, 1):
                        shoe_box(k, (x + q * .125, y, .02), j * 3 + b + (q > 0), 3 if r.random() < .8 else 2)
                else:
                    for q in (-1, 1):
                        kind, c = KINDS[(0, 3, 6, 4, 7, 5)[(j * 2 + b * 3 + (q > 0)) % 6]]
                        if r.random() < .5 and kind in ("sneaker", "trail"):
                            c = r.choice(("b82a28", "e8e4da", "3a7a5a", "7a4a8a", "26282c"))
                        pair(k, kind, c, (x + q * .135, y, .02), r.uniform(-7, 7), .052)
                        k.box((.044, .020, .002), (x + q * .135, y - .011, .1945), PAPER, bevel=0, fine=1)
            elif n == 3:
                for q in (-1, 1):
                    kind = ("rain", "work", "rain", "work")[(j + b) % 4]
                    c = r.choice(("c8a020", "2f4a36", "26282c", "a83228")) if kind == "rain" else r.choice(("8a5a2a", "4a3020", "26221e", "b08850"))
                    pair(k, kind, c, (x + q * .138, y, .02), r.uniform(-6, 6), .054)
            else:
                if j in (0, 1):
                    for q in (-1, 1):
                        stack(k, fold_knit, [WOOL[(j * 3 + b + (q > 0)) % len(WOOL)]] * r.randrange(2, 5), (x + q * .137, y, .015))
                elif j == 2:
                    for q in range(3):
                        for h in range(r.randrange(2, 4)):
                            kind, c = GLOVES[(b, b, 1, 3)[h % 4] if b != 2 else 1]
                            glove(k, kind, c, (x - .185 + q * .185, y + h * .026, -.01), r.uniform(-8, 8), 1 if h % 2 else -1)
                else:
                    for q in (-1, 1):
                        hat(k, r.choice(("beanie", "cap", "felt")) if j == 4 else ("beanie", "cap", "felt")[b], r.choice(WOOL + TEES), (x + q * .137, y, .0), r.uniform(-14, 14))


def hat(k, kind, c, at, turn=0.0):
    with k.push(at, (0, turn, 0)):
        if kind == "beanie":
            m = KNIT.of(c)
            k.lathe([(.086, 0), (.094, .004), (.095, .050), (.090, .054), (.090, .080), (.074, .115), (.040, .138), (0, .143)], (0, 0, 0), m, sides=24, angle=60)
            k.lathe([(.0945, .002), (.0985, .008), (.0985, .046), (.0945, .052)], (0, 0, 0), m.shade(.82), sides=24, fine=2)
            k.box((.030, .020, .003), (0, .027, .098), LEATHER.of("a4703a"), bevel=.001, fine=2)
        elif kind == "cap":
            m = FABRIC.of(c)
            k.lathe([(.088, .004), (.092, .030), (.090, .062), (.074, .094), (.040, .110), (0, .114)], (0, 0, 0), m, sides=24, angle=60, squash=(.94, 1.06))
            k.cyl(.007, .006, (0, .116, 0), m, sides=10, fine=2)
            k.sheet(.155, .080, lambda u, v: .012 - .016 * u * u - .006 * (v + 1), (0, .004, .118), m.shade(.8), nx=10, nz=4, thick=.003)
            k.box((.044, .036, .004), (0, .060, .092), WHITE, (-14, 0, 0), bevel=.001, fine=2)
            k.text("PH", .020, (0, .052, .0965), BLACK, (-14, 0, 0), font=HEAVY, depth=0, fine=1)
        else:
            m = FABRIC.of(c).shade(.7)
            k.lathe([(.140, .010), (.142, .013), (.092, .010), (.088, .030), (.082, .082), (.070, .104), (.030, .098), (0, .092)], (0, 0, 0), m, sides=28, angle=60, squash=(.90, 1.06))
            k.lathe([(.0925, .012), (.0915, .030)], (0, 0, 0), BLACK, sides=28, fine=2, squash=(.90, 1.06))


@f_("accessory_stand", 3)
def accessory_stand(k, n):
    """A thing that turns and squeaks: gloves on hooks, belts and ties, caps."""
    k.lathe([(0, 0), (.23, 0), (.235, .012), (.20, .026), (.030, .034), (.020, .05), (.020, 1.62), (0, 1.63)], (0, 0, 0), BLACK, sides=28)
    k.cyl(.13, .05, (0, 1.66, 0), WHITE, sides=28, bevel=.004)
    k.push((0, 0, 0), (0, 20, 0))
    r = k.r
    rows = ((1.46, 1.13, .80, .47), (1.48,), (1.48, 1.22, .96, .70, .44))[n]
    for y in rows:
        if k.lod == 2 and n != 1:
            k.lathe([(.12, y - .22), (.21, y - .12), (.17, y)], (0, 0, 0), KNIT.of(WOOL[int(y * 9) % 8]), sides=10)
            continue
        k.lathe([(.120, y - .006), (.126, y), (.120, y + .006), (.114, y)], (0, 0, 0), CHROME, sides=24)
        for i in range(4):
            a = TAU * i / 4
            k.tube([(.018 * math.cos(a), y, .018 * math.sin(a)), (.120 * math.cos(a), y, .120 * math.sin(a))], .004, CHROME, 6, fine=2)
        many = (6, 12, 5)[n]
        for i in range(many):
            a = 360 / many * i + (18 if rows.index(y) % 2 else 0)
            k.push((0, y, 0), (0, a, 0))
            k.tube([(0, 0, .122), (0, 0, .215), (0, .010, .222)], .0026, CHROME, 5, fine=1)
            if n == 0:
                kind, c = GLOVES[(i + rows.index(y)) % 4]
                if kind == "latex":
                    kind, c = "leather", "6a3a1c"
                if r.random() < .5:
                    c = r.choice(WOOL)
                k.push((0, -.120, .175), (90, 0, 0))
                glove(k, kind, c, (0, 0, 0), r.uniform(-4, 4), 1)
                glove(k, kind, c, (.005, -.024, .004), r.uniform(-4, 4), -1)
                k.pop()
                k.box((.050, .034, .002), (0, -.030, .206), PAPER.of("f2eee2"), bevel=0, fine=2)
            elif n == 1:
                if i % 2:
                    c = LEATHER.of(r.choice(("2a1c14", "6a3a1c", "1a1816", "8a5a2a")))
                    l = r.uniform(.98, 1.12)
                    k.box((.034, l, .004), (0, -l / 2, .200), c, bevel=.001)
                    k.tube([(-.022, .002, .204), (.022, .002, .204), (.022, -.044, .206), (-.022, -.044, .206)], .0028, CHROME, 6, close=True, fine=2)
                    k.tube([(0, -.002, .206), (0, -.044, .210)], .0024, CHROME, 5, fine=1)
                    for q in range(5):
                        k.cyl(.003, .001, (0, -l + .06 + q * .025, .2025), BLACK, (90, 0, 0), sides=6, bevel=0, fine=1)
                else:
                    c = FABRIC.of(r.choice(WOOL))
                    k.cut([(-.016, 0), (.016, 0), (.040, -.62), (0, -.67), (-.040, -.62)], .005, (0, 0, .205), c, bevel=.001)
                    for q in range(5):
                        k.box((.090, .010, .001), (0, -.12 - q * .10, .2082), c.shade(1.6), (0, 0, 32), bevel=0, fine=1)
            else:
                k.push((0, -.060, .205), (58, 0, 0))
                hat(k, "cap" if (i + rows.index(y)) % 3 else "beanie", r.choice(TEES), (0, 0, 0))
                k.pop()
            k.pop()
    k.pop()


@f_("bag_wall", 2)
def bag_wall(k, n):
    """Slats with backpacks and hanging shirts, and one of them has what one came for."""
    k.box((1.80, 2.02, .020), (0, 1.01, .010), WHITE.shade(.92), bevel=.001)
    for j in range(13):
        k.box((1.80, .007, .003), (0, .10 + j * .152, .0215), PAINT.of("8a8c8c"), bevel=0, fine=1)
    r = k.r
    k.box((1.80, .13, .05), (0, 2.03, .025), BLACK, bevel=.004)
    k.text(("PACKS", "RAINWEAR")[n], .070, (0, 1.995, .0515), WHITE, font=HEAVY, depth=0)
    if n == 0:
        for j in range(3):
            for i in range(4):
                x, y = -.66 + i * .44, 1.56 - j * .56
                c = r.choice(("2f4a36", "26282c", "2b3a55", "b9572b", "7b2f35", "5a7a8a"))
                m = FABRIC.of(c)
                k.tube([(x, y + .20, .02), (x, y + .20, .13), (x, y + .215, .14)], .004, CHROME, 6, fine=2)
                k.tube([(x - .03, y + .17, .10), (x - .02, y + .205, .10), (x + .02, y + .205, .10), (x + .03, y + .17, .10)], .006, BLACK, 6, fine=2)
                k.soft((.29, .41, .16), (x, y - .03, .110), m, puff=.32, round_=.55, n=7)
                k.soft((.23, .18, .07), (x, y - .115, .190), m.shade(.85), puff=.35, round_=.5, n=6)
                k.tube([(x - .105, y - .04, .222), (x, y - .032, .232), (x + .105, y - .04, .222)], .003, BLACK, 5, fine=1)
                k.box((.050, .026, .003), (x, y + .05, .198), LEATHER.of("a4703a"), bevel=.001, fine=2)
                for s in (-1, 1):
                    k.tube([(x + s * .11, y - .20, .10), (x + s * .145, y - .06, .115), (x + s * .10, y + .13, .09)], .010, BLACK, 6, flat=.4, fine=2)
    else:
        for j in range(2):
            for i in range(4):
                x, y = -.66 + i * .44, 1.80 - j * .92
                c = r.choice(("c8a020", "2f4a36", "2b3a55", "b83028", "4a6a7a"))
                m = VINYLISH.of(c)
                k.tube([(x, y - .02, .02), (x, y - .02, .10)], .004, CHROME, 6, fine=2)
                k.push((x, y, .085))
                hanger(k, PLASTIC.of("1c1c1e"))
                k.cut([(-.060, -.080), (-.18, -.125), (-.235, -.56), (-.170, -.575), (-.150, -.30), (-.175, -.78), (.175, -.78), (.150, -.30), (.170, -.575), (.235, -.56), (.18, -.125), (.060, -.080)], .050, (0, 0, .004), m, bevel=.014)
                k.soft((.20, .13, .06), (0, -.120, .012), m.shade(.85), puff=.35, round_=.5, n=6)
                k.box((.020, .66, .003), (0, -.45, .0305), BLACK, bevel=0, fine=2)
                for s in (-1, 1):
                    k.box((.095, .012, .004), (s * .090, -.56, .0305), m.shade(.7), (0, 0, s * 12), bevel=.001, fine=2)
                k.box((.034, .055, .002), (.13, -.52, .034), PAPER, (0, 0, 8), bevel=0, fine=1)
                k.pop()


VINYLISH = RUBBER


# ------------------------------------------------------------------------------------------------------- held in the hand
def canopy(k, mats, wide=.52, high=.20, top=.80, scallop=.05, inside=None):
    """Eight panels between eight ribs, each of them hanging through a little."""
    rows, across = ((9, 6), (6, 3), (3, 1))[k.lod]
    def at(a, t, drop=0.0):
        f = abs(math.sin(a * 4))                       # 0 on a rib, 1 between two
        q = math.sin(t * 1.25) / math.sin(1.25)
        r = wide * q * (1 - scallop * f * t)
        return (r * math.cos(a), top - high * (1 - math.cos(t * 1.25)) / (1 - math.cos(1.25)) - .012 * f * math.sin(t * math.pi) + .020 * f * t * t - drop, r * math.sin(a))
    for i in range(8):
        a0, a1 = TAU * i / 8, TAU * (i + 1) / 8
        for flip in (0, 1) if inside is not GLASSY else (0,):
            strips = []
            for j in range(rows + 1):
                t = .02 + .98 * j / rows
                line = [at(a0 + (a1 - a0) * q / across, t, .0025 * flip) for q in range(across + 1)]
                strips.append(line[::-1] if flip else line)
            m = mats[i % len(mats)]
            k.loft(strips, m.shade(.55) if flip else m, caps=False, close=False, angle=70)
    steel = Mat("chrome", "b8bcc0")
    for i in range(8):
        a = TAU * i / 8
        path = [at(a, t, .006) for t in (.04, .35, .68, 1.0)]
        k.tube(path, .0022, steel, 4, fine=2, least=3)
        x, y, z = at(a, .52, .008)
        k.tube([(0, top - .23, 0), (x, y, z)], .0018, steel, 4, fine=1)
        x, y, z = at(a, 1.0, .004)
        k.cyl(.004, .010, (x, y, z), steel, sides=6, bevel=0, fine=1)
    k.cyl(.0055, top + .02, (0, top / 2 - .02, 0), steel, sides=10)
    k.cyl(.011, .034, (0, top - .235, 0), BLACK, sides=10, fine=1)
    k.lathe([(.016, 0), (.012, .012), (.004, .018), (.0035, .055), (0, .057)], (0, top - .006, 0), BLACK, sides=10, fine=2)


GLASSY = object()


@model("items", "umbrella_open", 7)
def umbrella_open(k, n):
    """Black, a broken black one, tartan, two colors of a golf club, a clear dome, red, a store's own. The hand at the origin."""
    black = FABRIC.of("1c1d20")
    if n == 4:
        from kit import GLASS
        canopy(k, [GLASS.of("dfe8ea")], .44, .34, .82, .02, GLASSY)
    elif n == 3:
        canopy(k, [FABRIC.of("1f4a36"), FABRIC.of("e6e0d0")], .62, .22, .86)
    else:
        canopy(k, {0: [black], 1: [black], 2: [FABRIC.of("7a2a2c"), FABRIC.of("2c3a30")], 5: [FABRIC.of("b02a26")], 6: [FABRIC.of("c8542a"), FABRIC.of("ece4d2")]}[n], .54 if n != 1 else .48, .20)
    if n in (0, 1, 2):                                 # a crook
        m = WOOD.of("6a3f20") if n != 1 else BLACK
        k.tube([(0, .045, 0), (0, -.050, 0)] + [(0, -.050 - .034 * math.sin(a), .034 - .034 * math.cos(a)) for a in [math.pi * i / 7 for i in range(1, 8)]] + [(0, -.030, .068)], .0105, m, 9, least=5)
    else:
        k.lathe([(0, -.075), (.013, -.072), (.0155, -.050), (.0125, -.010), (.0145, .035), (.007, .048), (0, .048)], (0, 0, 0), (BLACK, BLACK, BLACK, WOOD.of("8a5a30"), PLASTIC.of("e8e4dc"), BLACK, PLASTIC.of("c8542a"))[n], sides=14)


@model("items", "drumstick", 1)
def drumstick(k, n):
    """Hickory, chewed by rims. Its grip at the origin, its tip at -z."""
    k.lathe([(0, 0), (.0065, .002), (.0078, .010), (.0078, .27), (.0070, .32), (.0042, .375), (.0036, .384), (.0052, .390), (.0056, .397), (.0040, .404), (0, .406)], (0, 0, .045), WOOD.of("c89a5c"), (-90, 0, 0), sides=12)
    for i in range(7):
        k.box((.004, .0012, .007), (k.r.uniform(-.003, .003), .0072, -.20 - i * .009), WOOD.of("e0c090"), (0, k.r.uniform(-30, 30), 0), bevel=0, fine=1)
    k.cyl(.0080, .030, (0, 0, -.02), BLACK, (90, 0, 0), sides=12, bevel=0, fine=2)


@model("items", "street_food", 6)
def street_food(k, n):
    """What people eat standing up: a hot dog in paper, a burger in its wrap, a slice, a burrito, a cone, a pretzel. In the hand at the
    origin, the end one bites at -z."""
    r = k.r
    paper = PAPER.of("efe8d8")
    bun = FOAMY.of("c88a3c")
    if n == 0:
        for s in (-1, 1):
            k.soft((.034, .046, .158), (s * .0165, .012, 0), bun, (0, 0, s * -14), puff=.4, round_=.5, n=6)
        k.tube([(0, .030, .094), (0, .033, .05), (0, .034, 0), (0, .033, -.05), (0, .030, -.094)], [.010, .0145, .0150, .0145, .010], FOAMY.of("8a3018"), 10, least=6)
        k.tube([(.006 * math.sin(i * 1.7), .0485, .070 - i * .0100) for i in range(15)], .0034, FOAMY.of("e0b020"), 6, fine=2)
        k.sheet(.105, .100, lambda u, v: -.018 + .046 * abs(u) ** 1.6, (0, 0, .035), paper, nx=8, nz=3, thick=.0012)
    elif n == 1:
        k.push((0, .010, -.010), (0, 0, 0))
        k.lathe([(0, -.030), (.046, -.028), (.050, -.018), (.048, -.008), (0, -.008)], (0, 0, 0), bun, sides=22)
        k.lathe([(0, -.008), (.050, -.007), (.051, .004), (0, .005)], (0, 0, 0), FOAMY.of("4a2414"), sides=18)
        k.sheet(.092, .092, lambda u, v: .008 - .010 * (abs(u) * abs(v)), (0, 0, 0), FOAMY.of("e8a828"), (0, 30, 0), nx=4, nz=4, thick=.002, fine=2)
        k.sheet(.108, .108, lambda u, v: .012 + .005 * math.sin(u * 14) * math.cos(v * 11), (0, 0, 0), FOAMY.of("5a9a34"), nx=12, nz=12, fine=1)
        k.lathe([(0, .012), (.050, .013), (.052, .022), (.042, .040), (.022, .049), (0, .051)], (0, 0, 0), bun, sides=22)
        for i in range(16):
            a, q = r.uniform(0, TAU), r.uniform(.004, .034)
            k.soft((.004, .002, .003), (q * math.cos(a), .0500 - q * q * 9, q * math.sin(a)), FOAMY.of("efe2c0"), (0, r.uniform(0, 90), 0), n=2, fine=1)
        k.pop()
        k.sheet(.125, .080, lambda u, v: -.022 + .050 * abs(u) ** 2.2, (0, 0, .030), PAPER.of("e8b030"), nx=8, nz=4, thick=.0012)
    elif n == 2:
        k.push((0, .004, .030))
        k.cut([(0, .150), (-.062, .012), (-.040, .002), (0, -.002), (.040, .002), (.062, .012)], .007, (0, 0, 0), FOAMY.of("e8b450"), (-90, 0, 0), bevel=.002)
        k.tube([(-.064, .004, -.010), (-.036, .006, .003), (0, .007, .007), (.036, .006, .003), (.064, .004, -.010)], .0095, bun, 8, least=5)
        for x, z in ((-.024, -.028), (.020, -.038), (-.004, -.072), (.026, -.014), (.004, -.106)):
            k.cyl(.0110, .003, (x, .0045, z), FOAMY.of("9a2818"), sides=12, fine=2)
        k.pop()
        k.sheet(.120, .085, lambda u, v: -.006 + .012 * abs(u), (0, 0, .020), paper, nx=5, nz=3, thick=.0010)
    elif n == 3:
        k.tube([(0, .010, .082), (0, .010, .03), (0, .010, -.03), (0, .010, -.076)], [.026, .029, .029, .024], FOAMY.of("e4cc9c"), 14, least=6)
        k.tube([(0, .010, .090), (0, .010, .03), (0, .010, -.012)], [.027, .0305, .0308], Mat("chrome", "c8ccd0"), 14, least=6)
        for i in range(9):
            k.soft((.010, .008, .008), (r.uniform(-.014, .014), .010 + r.uniform(-.014, .014), -.078), FOAMY.of(r.choice(("4a2414", "5a9a34", "c83a20", "efe2c0"))), n=2, fine=1)
    elif n == 4:
        k.lathe([(0, -.075), (.004, -.075), (.024, .025), (.026, .030), (0, .030)], (0, 0, 0), FOAMY.of("d09848"), sides=16)
        k.lathe([(.022, .026), (.036, .034), (.038, .054), (.028, .076), (0, .086)], (0, 0, 0), FOAMY.of("e8b8c0"), sides=18)
        k.lathe([(.018, .078), (.030, .086), (.030, .102), (.018, .118), (0, .124)], (.004, 0, 0), FOAMY.of("f0e6d0"), sides=16)
        k.lathe([(.0265, -.045 + .0), (.0275, .028)], (0, 0, 0), paper, sides=16, fine=2)
    else:
        path = [(0, .02, .052), (-.050, .02, .030), (-.062, .02, -.020), (-.034, .02, -.052), (0, .022, -.030), (.024, .026, .010), (.030, .022, .048)]
        for s in (1, -1):
            k.tube([(x * s, y, z) for x, y, z in path], [.010, .013, .0135, .013, .011, .009, .008], FOAMY.of("7a3e18"), 10, least=5)
        for i in range(12):
            k.box((.003, .003, .003), (r.uniform(-.055, .055), .034, r.uniform(-.050, .040)), WHITE, (20, 40, 10), bevel=0, fine=1)


FOAMY = FOAM
