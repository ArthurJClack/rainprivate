"""What stands in a jeweler's and in every shop with glass cases: the frames without their glass (src/view/cases_view.gd lays
that in, it breaks), and the trays in them, each a model of its own: full, and empty once somebody helped themselves."""
import math

from kit import (CARD, CHROME, FABRIC, LEATHER, PAINT, PAPER, PLASTIC, RUBBER, STEEL, WOOD, Mat, glow)
from . import model
from . import trinkets as t

GOLD, SILVER = t.GOLD, t.SILVER
BRASS = Mat("chrome", "e0b050", wear=.1)
DARK = PAINT.of("17181a")
PEARL = Mat("ceramic", "f2ebdf")
TAU = math.tau


def gem(k, r, at, color, turn=(0, 0, 0)):
    k.lathe([(0, -r * .8), (r, 0), (r * .62, r * .42), (0, r * .42)], at, Mat("chrome", color), turn, sides=8, angle=10, least=5)


# ---------------------------------------------------------------------------------------------------------------- frames
@model("furniture", "jewel_case", 3)
def jewel_case(k, n):
    w, h, d = 1.6, 1.0, .6
    wood = [WOOD.of("7a4222"), WOOD.of("4a2c1c"), PAINT.of("e6e0d2")][n]
    al = [BRASS, BRASS, SILVER][n]
    k.box((w - .10, .08, d - .10), (0, .04, 0), DARK)
    k.box((w, .64, d), (0, .40, 0), wood, bevel=.004)
    k.box((w + .02, .025, d + .02), (0, .0925, 0), wood, bevel=.008)
    k.box((w + .016, .030, d + .016), (0, .735, 0), wood, bevel=.009)
    for s in (-1, 1):                                                        # panels with a molding, front and back
        for i in range(3):
            x = -.51 + i * .51
            k.box((.44, .46, .008), (x, .41, s * (d / 2 + .001)), wood.shade(.8), bevel=.002, fine=2)
            for v in (-1, 1):
                k.box((.44, .018, .016), (x, .41 + v * .23, s * (d / 2 + .003)), wood, bevel=.005, fine=1)
                k.box((.018, .46, .016), (x + v * .22, .41, s * (d / 2 + .003)), wood, bevel=.005, fine=1)
            if s < 0:                                                        # the side of whoever sells
                k.cyl(.012, .014, (x + .17, .60, -d / 2 - .010), al, (90, 0, 0), sides=14, fine=1)
                k.cyl(.004, .016, (x + .17, .60, -d / 2 - .011), DARK, (90, 0, 0), sides=8, bevel=0, fine=1)
    k.box((w - .04, .012, d - .04), (0, .757, 0), FABRIC.of(["2a0d14", "141c30", "3a3f45"][n]), bevel=.002)
    for y in (.760, .990):
        for s in (-1, 1):
            k.box((w, .016, .016), (0, y, s * (d / 2 - .009)), al, bevel=.003)
            k.box((.016, .016, d - .036), (s * (w / 2 - .009), y, 0), al, bevel=.003)
    for x in (-1, 1):
        for z in (-1, 1):
            k.box((.016, .216, .016), (x * (w / 2 - .009), .875, z * (d / 2 - .009)), al, bevel=.003)
            k.ball(.012, (x * (w / 2 - .009), 1.004, z * (d / 2 - .009)), al, 12, fine=1)
    k.box((w - .10, .010, .016), (0, .977, -d / 2 + .028), glow("ffe6b0", 2.0), bevel=0)
    k.pane(.16, .05, (.50, .665, d / 2 + .0015), None, mat=al, fine=2)


@model("furniture", "jewel_wall", 3)
def jewel_wall(k, n):
    w, h, d = 1.6, 2.2, .42
    wood = [WOOD.of("7a4222"), WOOD.of("4a2c1c"), PAINT.of("e6e0d2")][n]
    al = [BRASS, BRASS, SILVER][n]
    k.box((w - .06, .08, d - .05), (0, .04, 0), DARK)
    k.box((w, .84, d), (0, .50, 0), wood, bevel=.004)
    k.box((w + .02, .03, d + .02), (0, .915, .004), wood, bevel=.009)
    k.box((w, 1.28, .03), (0, 1.56, -d / 2 + .015), wood)
    for s in (-1, 1):
        k.box((.05, .77, d), (s * (w / 2 - .025), 1.315, 0), wood, bevel=.005)
        k.box((.72, .72, .010), (s * .385, .50, d / 2 + .002), wood.shade(.8), bevel=.002)
        for v in (-1, 1):
            k.box((.72, .024, .020), (s * .385, .50 + v * .36, d / 2 + .006), wood, bevel=.006, fine=2)
            k.box((.024, .72, .020), (s * .385 + v * .36, .50, d / 2 + .006), wood, bevel=.006, fine=2)
        k.tube([(s * .085, .56, d / 2 + .012), (s * .085, .56, d / 2 + .034), (s * .085, .68, d / 2 + .034), (s * .085, .68, d / 2 + .012)], .005, al, 8, fine=2)
        for z in (-1, 1):
            k.box((.010, .74, .012), (s * (w / 2 - .055), 1.315, z * (d / 2 - .012)), al, bevel=.002, fine=2)
    k.box((w, .30, d), (0, 1.85, 0), wood, bevel=.005)
    k.box((w + .06, .05, d + .05), (0, 2.025, .01), wood, bevel=.016)                       # a cornice in three steps
    k.box((w + .10, .04, d + .08), (0, 2.070, .02), wood, bevel=.012, fine=2)
    k.box((w, .11, .05), (0, 2.145, .16), wood, bevel=.02)
    k.text(["FINE JEWELRY", "WATCHES & RINGS", "FINE JEWELRY"][n], .085, (0, 1.85, d / 2 + .003), al, depth=.006, fine=2, font="C:/Windows/Fonts/georgiab.ttf")
    k.box((w - .10, .74, .004), (0, 1.32, -d / 2 + .033), Mat("chrome", "aab4b8", wear=0), bevel=0)      # the mirror
    k.box((w - .10, .012, d - .06), (0, .936, .01), FABRIC.of(["2a0d14", "141c30", "3a3f45"][n]), bevel=.002)
    k.box((w - .14, .014, .05), (0, 1.690, .12), glow("ffe6b0", 2.4), bevel=0)


@model("furniture", "case_frame", 4)
def case_frame(k, n):
    """The plain glass case, for shops where the glass can go."""
    w, h, d = 1.8, 1.0, .6
    wood = [WOOD.of("3d2415"), PAINT.of("1f2022"), WOOD.of("6e4526"), PAINT.of("e4e2da")][n]
    al = [BRASS, STEEL, STEEL, STEEL][n]
    k.box((w - .06, .07, d - .06), (0, .035, 0), DARK)
    k.box((w, .47, d), (0, .305, 0), wood, bevel=.004)
    for i in range(3):
        k.box((.54, .36, .014), (-.58 + i * .58, .31, d / 2 + .004), wood, bevel=.005, fine=2)
        k.box((.56, .38, .008), (-.58 + i * .58, .31, -d / 2 - .001), wood.shade(.85), bevel=.002, fine=1)
        k.cyl(.011, .012, (-.36 + i * .58, .44, -d / 2 - .008), CHROME, (90, 0, 0), sides=12, fine=1)
    for x in (-1, 1):
        for z in (-1, 1):
            k.box((.020, .45, .020), (x * (w / 2 - .010), .765, z * (d / 2 - .010)), al, bevel=.003)
    for y in (.548, .988):
        for s in (-1, 1):
            k.box((w, .022, .022), (0, y, s * (d / 2 - .011)), al, bevel=.003)
            k.box((.022, .022, d - .044), (s * (w / 2 - .011), y, 0), al, bevel=.003)
    k.box((w - .05, .010, d - .05), (0, .553, 0), FABRIC.of(["3a0f14", "24262a", "20302a", "24262a"][n]), bevel=.002)
    k.box((w - .10, .010, .018), (0, .972, -d / 2 + .034), glow("fff1d0", 2.2), bevel=0)
    k.cyl(.013, .014, (.0, .925, -d / 2 - .002), CHROME, (90, 0, 0), sides=14, fine=1)                    # a lock


# ----------------------------------------------------------------------------------------------------------------- trays
VELVET = FABRIC.of("191d2c")


def _pad(k, slots=None):
    """A leaning velvet tray with a rim. What lies on it is pushed the same way: y = 0 is the velvet."""
    k.push((0, .030, 0), (10.3, 0, 0))
    k.box((.245, .018, .195), (0, -.009, 0), VELVET, bevel=.003)
    for s in (-1, 1):
        k.box((.250, .016, .008), (0, .000, s * .097), LEATHER.of("20160f"), bevel=.002, fine=2)
        k.box((.008, .016, .186), (s * .121, .000, 0), LEATHER.of("20160f"), bevel=.002, fine=2)
    if slots:
        for z in slots:
            k.cyl(.007, .225, (0, .003, z), VELVET.shade(1.25), (0, 0, 90), sides=8, fine=1)
    k.pop()


def _card(k):
    k.push((.085, .036, .112), (-22, 0, 0))
    k.box((.050, .024, .0016), (0, 0, 0), PAPER.of("efe9d8", wear=0), bevel=0)
    k.text("NO. %d" % k.r.randrange(101, 989), .0095, (0, 0, .001), DARK, depth=0, fine=1)
    k.pop()


BUST = ((.0, .075, .048, -.03), (.02, .078, .050, -.03), (.10, .094, .040, -.030), (.17, .088, .034, -.040), (.205, .062, .032, -.048), (.235, .038, .032, -.052), (.33, .034, .032, -.056), (.337, .028, .026, -.056))


def _bust(k):
    """A neck to hang a chain on."""
    k.loft([[(math.cos(a) * w, y, z + math.sin(a) * d) for a in [TAU * i / 20 for i in range(20)]] for y, w, d, z in BUST], VELVET, angle=60)


def _on_bust(x, y):
    """How far out its front is there."""
    for (y0, *a), (y1, *b) in zip(BUST, BUST[1:]):
        if y0 <= y <= y1:
            u = (y - y0) / (y1 - y0)
            w, d, z = (p + (q - p) * u for p, q in zip(a, b))
            return z + d * math.sqrt(max(1 - (x / w) ** 2, 0)) + .003
    return 0.0


def tray(name, count=1, slots=None, busts=()):
    def deco(fn):
        @model("items", "tray_" + name, count)
        def one(k, n):
            if n in busts:
                _bust(k)
            else:
                _pad(k, slots)
            k.push((0, .030, 0), (10.3, 0, 0))
            fn(k, n)
            k.pop()
            _card(k)
        return one
    return deco


def _ring(k, x, z, metal, stone=None, r=.0098, thick=.0014):
    k.push((x, .0085, z), (12, 0, 0))
    k.tube(k.arc(r, 0, 360, (14, 8, 6)[k.lod], "xy")[:-1], thick * (1, 1.2, 1.5)[k.lod], metal, (6, 4, 3)[k.lod], close=True, least=3)
    if stone and k.lod:
        k.box((.008, .006, .008), (0, r + .005, 0), Mat("chrome", stone), bevel=0)
    elif stone:
        k.lathe([(0, 0), (.0030, .0022), (.0030, .0032), (0, .0032)], (0, r, 0), metal, sides=8, fine=1)
        gem(k, .0040, (0, r + .0052, 0), stone)
    k.pop()


@tray("empty", 2, None, (1,))
def empty(k, n):
    pass


@tray("rings", 3, (-.055, -.018, .018, .055))
def rings(k, n):
    """Diamonds, plain gold, and bangles."""
    if n == 2:
        for i in range(5):
            k.push((-.088 + i * .044, .034, .004), (0, 78, 0))
            k.tube(k.arc(.031, 0, 360, 22, "xy")[:-1], .0024 + .0008 * (i % 2), SILVER, 7, close=True, least=4)
            k.pop()
        k.cyl(.012, .225, (0, .014, .004), VELVET.shade(1.2), (0, 0, 90), sides=10)
        return
    for j, z in enumerate((-.055, -.018, .018, .055)):
        many = (5, 5, 3)[k.lod]
        for i in range(many):
            x = -.092 + i * .184 / (many - 1)
            if k.lod < 2 and k.r.random() < .06:
                continue
            _ring(k, x, z, (GOLD if n == 1 or j % 2 else SILVER), k.r.choice(["eaf6ff", "eaf6ff", "d8ecff", "8fd0ff"]) if n == 0 else None, thick=.0014 if n == 0 else .0019)


def _chain(k, pts, r, metal, link=True):
    if k.lod or not link:
        k.tube(pts, r, metal, 5, least=4)
        return
    for i in range(len(pts) - 1):
        a, b = pts[i], pts[i + 1]
        m = tuple((a[q] + b[q]) / 2 for q in range(3))
        dx, dy, dz = (b[q] - a[q] for q in range(3))
        yaw = math.degrees(math.atan2(dx, dz))
        pitch = -math.degrees(math.atan2(dy, math.hypot(dx, dz)))
        k.push(m, (pitch, yaw, 90 * (i % 2)))
        L = math.sqrt(dx * dx + dy * dy + dz * dz) * .72
        k.tube([(math.cos(c) * r * 1.5, 0, math.sin(c) * L) for c in [TAU * q / 8 for q in range(8)]], r * .55, metal, 4, close=True)
        k.pop()


def _drape(count, low, wide):
    """From one side of the neck down over the front to the other."""
    out = []
    for i in range(count):
        u = i / (count - 1) * 2 - 1
        y = low + (.236 - low) * abs(u) ** 1.8
        x = math.copysign(.034 * abs(u) + wide * math.sin(math.pi * min(abs(u), 1)) , u)
        out.append((x, y, _on_bust(x, y)))
    return out


@tray("chain", 4, None, (2, 3))
def chain(k, n):
    """Gold and pearls, flat in a low case and on a neck in a tall one."""
    pearls = n in (1, 3)
    if n < 2:
        for q in range(3 if not pearls else 2):
            pts = [(math.sin(a) * (.030 if not pearls else .046) + (-.074 + q * .074 if not pearls else -.054 + q * .108), .004, -math.cos(a) * .070) for a in [TAU * i / 22 for i in range(22)] + [0]]
            if pearls:
                for p in pts[:-1] if k.lod == 0 else pts[:-1:2]:
                    k.ball(.0046 if k.lod == 0 else .007, (p[0], .005, p[2]), PEARL, 8)
            else:
                _chain(k, pts, .0016 + q * .0004, GOLD)
                if q == 1:
                    gem(k, .006, (0, .008, .074), "2d5fc0")
        return
    k.push((0, -.030, 0), (-10.3, 0, 0))
    for q, (low, wide) in enumerate(((.082, .036), (.135, .024))):
        pts = _drape(26, low, wide)
        if pearls:
            for p in pts if k.lod == 0 else pts[::2]:
                k.ball(.0050 if k.lod == 0 else .0085, p, PEARL, 8)
        else:
            _chain(k, pts, .0021 - q * .0004, GOLD)
    if not pearls:
        k.lathe([(0, -.004), (.010, 0), (.011, .003), (.007, .005), (0, .005)], (0, .073, _on_bust(0, .073)), GOLD, (80, 0, 0), sides=14)
        gem(k, .006, (0, .074, _on_bust(0, .074) + .006), "a5161b", (80, 0, 0))
    k.pop()


@tray("watch", 3)
def watches(k, n):
    """Divers, dress watches, and what a pawnshop has."""
    dial = [["10204a", "0c1014", "0f3a2c"], ["f4efe0", "e4dcc4", "f8f8f4"], ["d8c890", "f0ece0", "1a1c20"]][n]
    for i in range(3):
        m = [SILVER, GOLD if i != 1 else SILVER, [GOLD, SILVER, PAINT.of("2a2b2d")][i]][n]
        band = [[m, RUBBER.of("1d1d1e"), m][i], LEATHER.of(["3a2012", "16100c", "5a2c16"][i]), [LEATHER.of("5a3a1c"), m, RUBBER.of("1d1d1e")][i]][n]
        k.push((-.078 + i * .078, .016, 0), (0, 0, 0))
        k.soft((.050, .034, .060), (0, -.004, 0), VELVET.shade(1.35), puff=.3, round_=.4, n=5)
        k.push((0, .012, 0), (0, 0, 0), .92)
        for s in (-1, 1):                                                    # around the cushion
            k.tube([(0, .006, s * .018), (0, .004, s * .032), (0, -.010, s * .040), (0, -.024, s * .034)], [.0100, .0096, .0090, .0086], band, 8, flat=.26)
            if band is m:
                for q in range(4):
                    k.box((.0185, .0012, .0012), (0, .0082 - q * .0016, s * (.022 + q * .0045)), DARK, (s * 18, 0, 0), bevel=0, fine=1)
        k.lathe([(0, 0), (.018, 0), (.0195, .002), (.0195, .008), (.0180, .0104), (.0164, .0108), (.0160, .0094), (0, .0094)], (0, 0, 0), m, sides=26, edges=(3,), least=8)
        k.lathe([(.0159, .0096), (0, .0096)], (0, 0, 0), PAPER.of(dial[i], wear=0), sides=22, least=8)
        if n == 0:                                                           # the ring a diver turns
            k.lathe([(.0197, .0085), (.0205, .0100), (.0170, .0118), (.0164, .0108)], (0, 0, 0), PAINT.of(dial[i]), sides=26, least=8)
        for q in range(12):
            a = math.radians(q * 30)
            k.box((.0014, .0005, .0030), (math.sin(a) * .0132, .0099, math.cos(a) * .0132), PAPER.of("f8f8f0") if n == 0 else m, (0, q * 30, 0), bevel=0, fine=1)
        k.box((.0014, .0006, .0085), (.0028, .0101, -.0030), CHROME, (0, -42, 0), bevel=0, fine=1)
        k.box((.0011, .0006, .0125), (-.0045, .0102, -.0034), CHROME, (0, 52, 0), bevel=0, fine=1)
        k.cyl(.0024, .005, (.0215, .005, 0), m, (0, 0, 90), sides=10, fine=1)
        k.pop()
        k.pop()


@tray("stones", 3)
def stones(k, n):
    """Emeralds and mixed, garnets, tie pins."""
    for j in range(3):
        for i in range(4):
            x, z = -.084 + i * .056, -.056 + j * .056
            if n == 2:
                k.push((x, .004, z), (0, 20 * (i % 2) - 10, 0))
                k.box((.005, .002, .046), (0, 0, 0), GOLD if (i + j) % 2 else SILVER, bevel=.0008)
                gem(k, .0045, (0, .004, -.014), ["eaf6ff", "a5161b", "1c1c1e", "2d7f4a"][(i * 2 + j) % 4])
                k.pop()
                continue
            k.lathe([(.013, 0), (.0135, .004), (.011, .004), (.010, .001), (0, .001)], (x, 0, z), PAPER.of("e9e6dc"), sides=16, least=6, fine=2)
            c = k.r.choice([["1f9a55", "1f9a55", "2d5fc0", "e9f6ff", "e0a030"], ["8a0c1c", "a5161b", "6e0a20"]][n])
            gem(k, k.r.uniform(.0060, .0092), (x, .0090, z), c, (k.r.uniform(-14, 14), 0, k.r.uniform(-14, 14)))


@tray("coins")
def coins(k, n):
    for j in range(3):
        for i in range(4):
            k.push((-.084 + i * .056, .001, -.056 + j * .056), (0, k.r.uniform(-20, 20), 0))
            k.box((.046, .003, .046), (0, .0005, 0), CARD.of("efe9d8"), bevel=.0008)
            m = k.r.choice([GOLD, SILVER, Mat("chrome", "8a5a34")])
            k.lathe([(0, .002), (.0165, .002), (.017, .0034), (.0155, .0044), (.0148, .0038), (0, .0038)], (0, 0, 0), m, sides=22, least=7)
            k.lathe([(.007, .0038), (.004, .0050), (0, .0052)], (.001, 0, 0), m, sides=7, fine=1)
            k.pop()


@tray("camera")
def camera(k, n):
    k.push((0, .001, -.015), (0, -12, 0))
    t.camera(k, 1)
    k.pop()


@tray("lens")
def lens(k, n):
    for x, high, r in ((-.066, .066, .030), (.012, .100, .026), (.080, .045, .032)):
        k.lathe([(0, 0), (r * .85, 0), (r * .88, .006), (r, .010), (r, high * .4), (r * .95, high * .42), (r * .95, high * .60), (r * 1.04, high * .62), (r * 1.04, high - .003), (r, high), (r * .86, high), (r * .80, high - .008), (0, high - .010)], (x, 0, 0), PLASTIC.of("17181a"), sides=28, edges=(1, 3, 5, 7), least=8)
        k.lathe([(r * .80, high - .009), (r * .5, high - .004), (0, high - .002)], (x, 0, 0), Mat("chrome", "34285a"), sides=20, least=8)
        k.lathe([(r * 1.006, high * .32), (r * 1.006, high * .36)], (x, 0, 0), PAINT.of("c03020"), sides=24, fine=1)
        for q in range(26):
            a = TAU * q / 26
            k.box((.0022, high * .30, .0022), (x + math.cos(a) * r * 1.04, high * .80, math.sin(a) * r * 1.04), RUBBER.of("0d0d0e"), (0, -math.degrees(a), 0), bevel=0, fine=1)


@tray("knives", 2)
def knives(k, n):
    """Pocket knives, and one for hunting with its sheath."""
    if n == 0:
        for i in range(4):
            k.push((.002, .001, -.063 + i * .042), (0, k.r.uniform(-4, 4), 0), .86)
            t.knife(k, i)
            k.pop()
        return
    k.push((.012, .003, -.040))
    k.cut([(0, -.011), (0, .012), (-.075, .014), (-.118, -.004), (-.085, -.012)], .0034, (0, .006, 0), STEEL, (-90, 0, 0), .0014)
    k.box((.006, .012, .034), (.003, .006, 0), BRASS, bevel=.002)
    k.lathe([(0, 0), (.011, 0), (.0125, .02), (.011, .05), (.013, .085), (.010, .094), (0, .096)], (.006, .009, 0), WOOD.of("5a2c16"), (0, 0, -90), sides=14, squash=(.75, 1))
    k.pop()
    k.cut([(.055, -.020), (.055, .020), (-.05, .019), (-.095, .002), (-.05, -.017)], .010, (.0, .006, .040), LEATHER.of("4a2814"), (-90, 0, 0), .003)
    for i in range(12):
        k.box((.004, .0012, .0012), (.048 - i * .0085, .0115, .0545), PAPER.of("d8c8a0"), bevel=0, fine=1)


@tray("meter")
def meter(k, n):
    for i in range(3):
        k.push((-.076 + i * .076, .001, 0), (0, (i - 1) * 6, 0))
        k.box((.054, .022, .092), (0, .011, 0), [PLASTIC.of("1d1e20"), PLASTIC.of("8a867a"), LEATHER.of("2a1c14")][i], bevel=.005)
        k.box((.044, .002, .030), (0, .0225, -.022), PAPER.of("f0ecdc"), bevel=0)
        k.box((.0012, .001, .022), (.004, .0240, -.020), PAINT.of("c03020"), (0, 24, 0), bevel=0, fine=1)
        k.lathe([(0, 0), (.018, 0), (.0185, .004), (.016, .006), (0, .006)], (0, .022, .022), CHROME, sides=24, least=8)
        k.ball(.012, (0, .013, -.047), PAPER.of("f8f6ee"), 14)
        k.pop()


@tray("binoculars", 2)
def binoculars(k, n):
    k.push((0, .002, -.01), (0, 0, 0), .95)
    t.binoculars(k, n)
    k.pop()


@tray("radio")
def radio(k, n):
    for i in range(2):
        k.push((-.058 + i * .116, .001, -.004), (0, 0, 0))
        c = PLASTIC.of(["26282b", "8e2f2a"][i])
        k.box((.100, .036, .130), (0, .018, 0), c, bevel=.006)
        for q in range(9):
            k.box((.050, .0016, .0026), (-.018, .0364, -.040 + q * .0072), DARK, bevel=0, fine=1)
        k.box((.080, .002, .018), (0, .0366, .042), PAPER.of("f0e6c0"), bevel=0)
        k.box((.0014, .0014, .016), (.012, .0380, .042), PAINT.of("c03020"), bevel=0, fine=1)
        for q in range(2):
            k.lathe([(0, 0), (.011, 0), (.010, .009), (0, .0095)], (.034, .036, -.036 + q * .032), CHROME, sides=18, least=6)
        k.tube([(-.044, .030, -.066), (.044, .034, -.068)], .0022, CHROME, 6, fine=2)
        k.pop()


@tray("phone")
def phones(k, n):
    for i in range(3):
        k.push((-.080 + i * .080, .002, 0), (0, 0, 0), .98)
        t.phone(k, i, lit=i != 1)
        k.pop()


@tray("headphones")
def headphones(k, n):
    c, c2 = PLASTIC.of("1b1c1e"), LEATHER.of("2a2a2c")
    k.push((0, .006, .062), (-82, 0, 0))
    pts = [(math.cos(a) * .078, .028 + math.sin(a) * .088, 0) for a in [math.pi * i / 16 for i in range(17)]]
    k.tube(pts, .010, c2, 8, flat=.5)
    k.pop()
    for s in (-1, 1):
        k.push((s * .078, .018, .058), (0, s * 12, 0))
        k.lathe([(0, 0), (.030, 0), (.034, .005), (.032, .018), (0, .020)], (0, -.012, 0), c, sides=22, least=8)
        k.tube([(math.cos(a) * .025, .012, math.sin(a) * .025) for a in [TAU * i / 18 for i in range(18)]], .009, c2, 8, close=True, least=5)
        k.pop()


@tray("holster")
def holster(k, n):
    le = LEATHER.of("5a3018")
    k.cut([(-.045, .085), (.050, .085), (.058, .035), (.030, .015), (.022, -.085), (-.030, -.085), (-.042, .0)], .020, (-.03, .011, 0), le, (-90, 0, 0), .006)
    k.cut([(-.050, .092), (.060, .092), (.060, .052), (-.050, .052)], .008, (-.03, .024, 0), le.shade(.85), (-90, 0, 0), .003)
    k.cyl(.007, .004, (.005, .030, -.040), BRASS, sides=14, fine=2)
    for i in range(16):
        k.box((.0012, .0012, .005), (-.068 + (i / 15) * .010, .0215, -.03 + i * .007), PAPER.of("d8c8a0"), bevel=0, fine=1)
    k.lathe([(.034, 0), (.038, .004), (.038, .030), (.034, .034), (.031, .030), (.031, .004)], (.072, .0, .02), le.shade(.8), sides=22, least=8)
    k.box((.030, .036, .006), (.072, .018, .060), BRASS, bevel=.003)


@tray("revolver")
def revolver(k, n):
    st = STEEL.of("5a5d61")
    k.push((-.012, .012, 0), (-90, 0, 0))
    k.cyl(.0075, .115, (-.052, .030, 0), st, (0, 0, 90), sides=14)
    k.box((.115, .006, .006), (-.052, .0395, 0), st, bevel=.001)
    k.box((.006, .010, .003), (-.104, .045, 0), st, bevel=.001, fine=2)
    k.cut([(.0, .044), (.062, .044), (.074, .030), (.070, .002), (.040, -.004), (.0, .004)], .014, (0, 0, 0), st, (0, 0, 0), .003)
    k.cyl(.0185, .040, (.028, .024, 0), st.shade(.8), (0, 0, 90), sides=18, bevel=.002)
    for i in range(6):
        a = TAU * i / 6
        k.box((.028, .004, .007), (.022, .024 + math.sin(a) * .0185, math.cos(a) * .0185), DARK, (math.degrees(-a) + 90, 0, 0), bevel=0, fine=1)
    k.cut([(.062, .030), (.078, .026), (.106, -.050), (.096, -.062), (.070, -.058), (.058, .0)], .020, (0, 0, 0), WOOD.of("5a2c16"), (0, 0, 0), .006)
    k.tube([(.018, .0, 0), (.022, -.018, 0), (.040, -.020, 0), (.054, -.004, 0)], .0026, st, 6)
    k.box((.004, .014, .004), (.036, -.008, 0), st, (0, 0, 14), bevel=.001, fine=2)
    k.box((.010, .020, .006), (.074, .046, 0), st, (0, 0, -30), bevel=.002, fine=2)
    k.pop()
    k.cyl(.0035, .010, (-.070, .012, .030), PAINT.of("c03020"), (0, 0, 90), sides=10, fine=2)
