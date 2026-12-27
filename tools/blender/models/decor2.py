"""More of what hangs, lies and stands about (data/interiors/decor.json): what people keep because somebody gave it to them.
Walls: the wall is z = 0, the middle at eye height is y = 0, 0.42 up and down at most. Floors: y = 0, 0.3 high at most.
Counters: front = +z. Ceilings: y = 0 is the ceiling."""
import math

from kit import B, CARD, CAST, CHROME, CLOTH, CONCRETE, FABRIC, GLASS, KNIT, LEAF, LEATHER, PAINT, PAPER, PLASTIC, RAW, ROOMWOOD, RUBBER, STEEL, WOOD, ZINC, Mat, glow
from .decor import FLOOR, HAND, frame, small_plant
from .goods import SPIRITS, bottle, carton
from .rough import WHITE
from .shops import BLACK, RED, f_, round_
from .tools import BRASS, HEAVY, SANS, TAU, rod

C, S, R = math.cos, math.sin, math.radians
BONE, ROPE = Mat("ceramic", "d8ccb0"), FABRIC.of("c8b48a")
SCRIPT = "C:/Windows/Fonts/segoescb.ttf"
DARKWOOD = WOOD.of("6a4428")


def ring(k, x, y, z, r, t, mat, sides=8, n=24, fine=0, plane="xy"):
    k.tube(round_(x, y, z, r, n if k.lod == 0 else max(n // 2, 8), plane), t, mat, sides, close=True, fine=fine)


def plaque(k, w, h, mat=DARKWOOD, y=0.0):
    k.cut([(-w / 2, h * .30), (-w * .36, h / 2), (w * .36, h / 2), (w / 2, h * .30), (w * .42, -h * .22), (0, -h / 2), (-w * .42, -h * .22)], .022, (0, y, .011), mat, bevel=.004)


# ------------------------------------------------------------------------------------------------------------------------ walls
@f_("antlers", 3)
def antlers(k, n):
    """Six points, says the brass. Everybody who was there says four."""
    plaque(k, .24, .30, y=-.14)
    k.ball(.055, (0, -.10, .045), BONE, 12, squash=(1.1, .8, .8))
    for s in (-1, 1):
        w = (.30, .22, .34)[n]
        main = [(s * .03, -.09, .06), (s * w * .55, .0, .13), (s * w * 1.05, .12, .17), (s * w * 1.10, .26, .15), (s * w * .82, .39, .12)]
        k.tube(main, [.020, .017, .014, .010, .003], BONE.shade(.82), 9)
        for i, (t, up, out) in enumerate(((1, .17, .02), (2, .16, .07), (3, .10, .09))):
            x, y, z = main[t]
            k.tube([(x, y, z), (x + s * out * .3, y + up * .55, z + .05), (x + s * out * .1, y + up, z + .055)], [.012, .008, .002], BONE.shade(.9), 7)
        k.tube([(s * .05, -.07, .07), (s * .09, .02, .15), (s * .08, .08, .17)], [.011, .008, .002], BONE.shade(.9), 7)
    k.box((.09, .028, .003), (0, -.235, .024), BRASS, bevel=.001)
    k.text(("OLD PETE 1974", "COLD CREEK", "MILEPOST 19")[n], .010, (0, -.239, .026), BLACK, font=SANS, depth=0, fine=1, res=1)


@f_("oars", 2)
def oars(k, n):
    """Crossed, and one of them is older than the other."""
    for s, c in ((-1, ("b8281c", "2d5f7a")[n]), (1, ("e2dfd4", "d8a020")[n])):
        k.push((0, 0, .030 + .016 * s), (0, 0, s * 62))
        k.tube([(0, -.62, 0), (0, .30, 0)], .014, WOOD.of("a87440"), 9)
        k.cut([(-.018, 0), (-.062, .10), (-.066, .30), (-.045, .345), (.045, .345), (.066, .30), (.062, .10), (.018, 0)], .012, (0, .27, 0), PAINT.of(c), bevel=.004)
        k.cyl(.019, .10, (0, -.60, 0), LEATHER.of("3a2414"), sides=10)
        for y in (-.20, -.17):
            k.cyl(.0165, .014, (0, y, 0), BRASS, sides=10, fine=1)
        k.pop()
    k.box((.10, .05, .03), (0, 0, .012), DARKWOOD, bevel=.004)


@f_("life_ring", 4)
def life_ring(k, n):
    """Off a boat that didn't need it any more."""
    c = ("d8541c", "b8281c", "e8e4d8", "2d5f7a")[n]
    parts = 32 if k.lod == 0 else 16
    for q in range(4):
        a0 = R(45 + 90 * q)
        pts = [(C(a0 + R(90) * i / 8) * .26, S(a0 + R(90) * i / 8) * .26, .055) for i in range(9)]
        k.tube(pts, .052, PAINT.of(c), 12, flat=.85)
        a = R(45 + 90 * q)
        k.push((C(a) * .26, S(a) * .26, .055), (0, 0, 45 + 90 * q))
        k.cyl(.055, .06, (0, 0, 0), PAINT.of("e8e4d8" if n != 2 else "b8281c"), sides=14, bevel=0)
        k.pop()
        k.tube([(C(a + R(90) * i / 8) * (.325 + .022 * S(math.pi * i / 8)), S(a + R(90) * i / 8) * (.325 + .022 * S(math.pi * i / 8)), .055) for i in range(9)], .006, ROPE, 6)
    name = ("M/V KESTREL", "ST. OSWIN", "F/V LORNA", "GANNET")[n]
    for i, ch in enumerate(name):
        a = R(90 + (len(name) / 2 - .5 - i) * min(10, 68 / len(name)))
        if ch != " ":
            k.text(ch, .034, (C(a) * .247, S(a) * .247, .1075), BLACK, (0, 0, math.degrees(a) - 90), font=HEAVY, depth=0, fine=1, res=1)
    for i, ch in enumerate("PORT HALLOWAY"):
        a = R(270 - (6 - i) * 5.4)
        if ch != " ":
            k.text(ch, .025, (C(a) * .262, S(a) * .262, .1075), BLACK, (0, 0, math.degrees(a) + 90), font=HEAVY, depth=0, fine=1, res=1)


@f_("quilt_wall", 4)
def quilt_wall(k, n):
    """Three winters of somebody's evenings."""
    cols = (("7a2430", "d8c8a0", "2a3f5a", "c87a3c"), ("2f6a6a", "e0d8c0", "a83a2c", "d8a030"), ("3f5a3c", "d8ccb0", "7a4a2a", "c8a04c"), ("4a3a6a", "d8d0dc", "2a5a7a", "b85a7a"))[n]
    k.tube([(-.50, .40, .035), (.50, .40, .035)], .012, DARKWOOD, 9)
    for s in (-1, 1):
        k.ball(.020, (s * .51, .40, .035), DARKWOOD, 10)
    w = .115
    for i in range(8):
        for j in range(7):
            x, y = -.4025 + i * w, .345 - j * w
            z = .022 + .010 * S(i * 1.3 + j * .5)
            a, b = cols[(i + j) % 2], cols[2 + (i // 2 + j // 2) % 2]
            k.box((w - .003, w - .003, .012), (x, y, z), FABRIC.of(a), bevel=.004)
            if (i + j) % 2 == 0 or n == 2:
                k.box((w * .56, w * .56, .003), (x, y, z + .0065), FABRIC.of(b), (0, 0, 45), bevel=0)
                k.box((w * .28, w * .28, .003), (x, y, z + .0085), FABRIC.of(cols[1]), (0, 0, 0), bevel=0, fine=1)
    for x in (-.40, -.13, .13, .40):
        k.box((.05, .055, .035), (x, .392, .034), FABRIC.of(cols[0]), bevel=.008)


@f_("plates_wall", 3)
def plates_wall(k, n):
    """Not for eating from."""
    cols = (("e8e4da", "2d5fa0"), ("e8e0cc", "a83a2c"), ("dce4dc", "3f6a4a"))[n]
    for i, (x, y, r) in enumerate(((0, .17, .115), (-.24, .06, .085), (.24, .06, .085), (-.13, -.17, .080), (.13, -.17, .080), (0, -.05, .062))):
        k.push((x, y, .012), (90, 0, 0))
        k.lathe([(0, .004), (r * .60, .004), (r * .66, .010), (r * .97, .022), (r, .020), (r * .66, 0), (0, 0)], (0, 0, 0), Mat("ceramic", cols[0]), sides=26)
        k.pop()
        ring(k, x, y, .0335, r * .93, .0016, PAINT.of(cols[1]), 4, 26)
        ring(k, x, y, .0220, r * .66, .0012, PAINT.of(cols[1]), 4, 22, fine=1)
        for q in range(6):
            a = TAU * q / 6 + i
            k.ball(r * .13, (x + C(a) * r * .32, y + S(a) * r * .32, .0165), PAINT.of(cols[1]), 7, squash=(1, 1, .10), fine=1)
        k.ball(r * .12, (x, y, .0165), PAINT.of("d8a030"), 7, squash=(1, 1, .14), fine=1)


@f_("masks", 3)
def masks(k, n):
    """From the drama society, mostly."""
    for s, col in ((-1, ("e2dccb", "a83a2c", "3a3a44")[n]), (1, ("2a2a2e", "2d5f7a", "c8a04c")[n])):
        k.push((s * .17, .04 * s, .02), (0, 0, -s * 9))
        m = Mat("ceramic", col)
        pts = [(0, -.19), (.055, -.165), (.095, -.09), (.110, .02), (.105, .11), (.07, .165), (0, .175), (-.07, .165), (-.105, .11), (-.110, .02), (-.095, -.09), (-.055, -.165)]
        k.loft([[(x, y, 0) for x, y in pts], [(x * .92, y * .93, .035) for x, y in pts], [(x * .62, y * .66, .068) for x, y in pts], [(x * .15, y * .15, .078) for x, y in pts]], m, angle=60)
        ink = BLACK if s < 0 or n else PAPER
        for q in (-1, 1):
            k.ball(.026, (q * .042, .045, .070), ink, 10, squash=(1.0, .55, .35))
            k.tube([(q * .018, .080, .076), (q * .045, .096 if s < 0 else .080, .070), (q * .075, .080 if s < 0 else .098, .052)], [.003, .005, .002], ink, 5)
        k.tube([(0, .05, .070), (0, -.015, .095), (0, -.030, .080)], [.008, .014, .010], m, 8)
        up = 1 if s < 0 else -1
        k.tube([(-.055, -.085 + .025 * up, .050), (-.028, -.090 - .010 * up, .062), (0, -.092 - .018 * up, .066), (.028, -.090 - .010 * up, .062), (.055, -.085 + .025 * up, .050)], [.004, .010, .012, .010, .004], ink, 7)
        k.tube([(-.11, .06, .01), (-.13, -.12, .012), (-.12, -.27, .012)], .004, Mat("fabric", "a83a2c"), 5, flat=.4, fine=1)
        k.pop()


@f_("rods_wall", 2)
def rods_wall(k, n):
    """The one that caught the big one is on top."""
    for x in (-.42, .42):
        k.box((.035, .52, .022), (x, 0, .011), DARKWOOD, bevel=.004)
        for y in (.18, .02, -.14):
            k.tube([(x, y - .016, .02), (x, y - .020, .055), (x, y + .004, .070)], .006, BRASS, 6)
    for i, (y, c) in enumerate(((.19, "b8281c"), (.03, "2a4a3a"), (-.13, "c8a04c"))):
        s = 1 if (i + n) % 2 else -1
        k.tube([(-s * .60, y, .05), (-s * .30, y, .05)], .0125, Mat("wood", "c8a878"), 10)
        k.tube([(-s * .30, y, .05), (s * .62, y + .004, .05)], [.0065, .002], PAINT.of(c), 7)
        k.cyl(.020, .035, (-s * .40, y - .036, .055), CHROME if i else BLACK, (0, 0, 90), 14)
        k.cyl(.024, .006, (-s * .382, y - .036, .055), BLACK, (0, 0, 90), 14)
        k.tube([(-s * .40, y - .036, .075), (-s * .40, y - .062, .080)], .003, CHROME, 5, fine=1)
        k.ball(.007, (-s * .40, y - .066, .082), BLACK, 7, fine=1)
        for j in range(5):
            ring(k, s * (-.12 + j * .17), y - .008, .05, .006 - .0007 * j, .0010, CHROME, 4, 8, fine=1)
        k.tube([(-s * .40, y - .018, .055), (s * .10, y - .012, .053), (s * .60, y - .004, .051)], .0006, PLASTIC.of("d8e0d8"), 3, fine=1, least=3)


@f_("key_rack", 3)
def key_rack(k, n):
    """Half of them fit nothing any more."""
    k.box((.44, .12, .018), (0, .02, .009), (DARKWOOD, PAINT.of("8aa8a0"), PAINT.of("d8d0bc"))[n], bevel=.005)
    k.text(("KEYS", "HOME", "NOT YOURS")[n], .030, (0, .034, .0185), BRASS if n == 0 else BLACK, font=SCRIPT, depth=0 if n else .002, fine=0, res=2)
    for i in range(6):
        x = -.18 + i * .072
        k.tube([(x, -.005, .018), (x, -.008, .034), (x, .002, .040)], .0025, BRASS, 5)
        if (i * 5 + n) % 6 == 0:
            continue
        ring(k, x, -.022, .035, .012, .0011, STEEL, 4, 12)
        for q in range(1 + (i + n) % 3):
            t = (q - .5) * 16
            k.push((x, -.034, .034 + q * .003), (0, 0, t))
            m = (STEEL, BRASS, Mat("chrome", "b87048"))[(i + q) % 3]
            ring(k, 0, -.010, 0, .008, .0026, m, 5, 10)
            k.box((.0045, .038, .002), (0, -.036, 0), m, bevel=0)
            for j in range(3):
                k.box((.004, .003, .002), (.003, -.040 - j * .006, 0), m, bevel=0, fine=1)
            k.pop()
        if i % 2:
            k.box((.020, .040, .004), (x + .012, -.075, .040), (LEATHER.of("7a3a1c"), PLASTIC.of("d8a020"), PLASTIC.of("2d5fa0"))[(i // 2 + n) % 3], (0, 0, 9), bevel=.002)


@f_("barometer", 2)
def barometer(k, n):
    """It says RAIN. It is usually right."""
    k.cut([(-.05, .33), (.05, .33), (.065, .27), (.045, .18), (.055, .06), (.11, -.02), (.125, -.10), (.09, -.19), (.03, -.235), (.045, -.30), (0, -.345), (-.045, -.30), (-.03, -.235), (-.09, -.19), (-.125, -.10), (-.11, -.02), (-.055, .06), (-.045, .18), (-.065, .27)], .026, (0, 0, .013), (DARKWOOD, WOOD.of("a8713f"))[n], bevel=.006)
    k.lathe([(0, 0), (.090, 0), (.096, .006), (.096, .020), (.086, .024), (.084, .014)], (0, -.095, .026), BRASS, (90, 0, 0), 28)
    k.cyl(.084, .004, (0, -.095, .037), PAPER.of("eee8d6"), (90, 0, 0), 26, bevel=0)
    for i, t in enumerate(("STORM", "RAIN", "MORE", "FAIR", "DRY")):
        a = R(200 - i * 55)
        k.text(t, .009, (C(a) * .055, -.098 + S(a) * .055, .0398), BLACK, (0, 0, math.degrees(a) - 90), font=SANS, depth=0, fine=1, res=1)
    for i in range(40 if k.lod == 0 else 0):
        a = R(230 - i * 7.2)
        k.box((.0010, .006 if i % 5 else .010, .0006), (C(a) * .074, -.095 + S(a) * .074, .0396), BLACK, (0, 0, math.degrees(a) - 90), bevel=0, fine=2)
    a = R(142)
    k.tube([(-C(a) * .02, -.095 - S(a) * .02, .042), (C(a) * .062, -.095 + S(a) * .062, .042)], [.0024, .0008], BLACK, 5)
    k.ball(.005, (0, -.095, .043), BRASS, 8)
    k.box((.028, .15, .005), (0, .165, .028), PAPER.of("eee8d6"), bevel=.001)
    k.tube([(0, .105, .033), (0, .228, .033)], .0026, GLASS, 6)
    k.tube([(0, .102, .033), (0, .16, .033)], .0016, RED, 5)
    k.ball(.0055, (0, .100, .033), RED, 8)
    k.ball(.012, (0, .335, .018), BRASS, 10)


@f_("license_plates", 3)
def license_plates(k, n):
    """Every car that ever died here."""
    for i, (x, y, t) in enumerate(((-.23, .22, -4), (.12, .24, 3), (-.15, .07, 5), (.21, .08, -6), (-.24, -.09, 2), (.10, -.08, -3), (-.08, -.24, 6), (.25, -.23, -2))):
        k.push((x, y, .006 + .004 * (i % 3)), (0, 0, t))
        k.box((.305, .152, .0024), (0, 0, 0), PLASTIC.of(("e0ded4", "c8b060", "2a4a6a")[(i + n) % 3]), bevel=.001)
        if (i + n) % 3 == 0:
            k.pane(.298, .146, (0, 0, .0018), ("plate_cascara", "plate_dealer", "plate_gov")[(i // 3 + n) % 3])
        else:
            ink = PAINT.of(("e0ded4", "1a1a1c", "e8d8a0")[(i + n) % 3])
            k.text(("KZR 418", "RAIN-1", "HAL 077", "OLD 66", "4-CRAB", "BT 9031", "SEA 512", "NO MO")[(i + n * 3) % 8], .062, (0, -.014, .0014), ink, font=SANS, depth=.0016, width=.26, fine=0 if i < 5 else 1, res=2)
            k.text("CASCARA", .016, (0, .048, .0014), ink, font=SANS, depth=.001, fine=1, res=1)
        for s in (-1, 1):
            k.screw((s * .10, .062, .002), .005, STEEL)
        k.pop()


@f_("gold_records", 3)
def gold_records(k, n):
    """Everybody in the band got one. Two of them sold theirs."""
    for i, x in enumerate((-.26, .26)):
        k.push((x, 0, 0), (0, 0, (-.8, .5)[i]))
        k.box((.46, .56, .012), (0, 0, .008), Mat("fabric", ("1a1a1e", "3a1420", "14243a")[n]), bevel=0)
        for s in (-1, 1):
            k.box((.022, .60, .030), (s * .240, 0, .015), (BLACK, BRASS)[(i + n) % 2], bevel=.004)
            k.box((.46, .022, .030), (0, s * .289, .015), (BLACK, BRASS)[(i + n) % 2], bevel=.004)
        m = Mat("chrome", ("e0b040", "c8ccd0")[(i + n) % 2])
        k.lathe([(0, 0), (.150, 0), (.150, .003), (.052, .0036), (.050, .003), (0, .003)], (0, .075, .015), m, (90, 0, 0), 36)
        for r in (.065, .08, .095, .110, .125, .138):
            ring(k, 0, .075, .0186, r, .0006, m.shade(.6), 3, 30, fine=1)
        k.pane(.090, .090, (0, .075, .0192), "record_%d" % ((i * 5 + n * 3) % 12), fine=0)
        k.box((.15, .055, .002), (0, -.165, .0155), m, bevel=.0005)
        k.text(("MOLD", "THE GALES", "LORNA VANE")[(i + n) % 3], .015, (0, -.163, .017), BLACK, font=HEAVY, depth=0, width=.13, fine=1, res=1)
        k.text("500,000 SOLD", .008, (0, -.181, .017), BLACK, font=SANS, depth=0, fine=2, res=1)
        k.box((.438, .558, .0015), (0, 0, .027), GLASS, bevel=0)
        k.pop()


@f_("hats_wall", 3)
def hats_wall(k, n):
    """One for each weather. There is only one weather."""
    k.box((.92, .075, .018), (0, .20, .009), DARKWOOD, bevel=.005)
    cols = (("3a2a1c", "2a3a4a", "b8281c", "6a6a5a"), ("1a1a1e", "d8a020", "3f5a3c", "8a3a2a"), ("7a5a3a", "2d5fa0", "e0d8c4", "2a2a2e"))[n]
    for i in range(4):
        x = -.345 + i * .23
        k.tube([(x, .20, .015), (x, .20, .07), (x, .215, .082)], .008, BRASS, 7)
        k.push((x, .125, .085), (72, 0, k.r.uniform(-9, 9)))
        m = FABRIC.of(cols[i])
        kind = (i + n) % 3
        if kind == 0:                                         # a felt hat
            k.lathe([(.150, .012), (.148, .004), (.085, .000), (.082, .010), (.078, .075), (.060, .098), (0, .088)], (0, -.02, 0), m, sides=24, squash=(1, 1.15))
            k.cyl(.0835, .022, (0, .002, 0), BLACK, sides=22, bevel=0, open_=True) if k.lod < 2 else 0
        elif kind == 1:                                       # a cap
            k.lathe([(.088, 0), (.090, .03), (.076, .075), (.040, .100), (0, .106)], (0, -.02, 0), m, sides=18)
            k.cut([(-.078, 0), (-.070, .05), (-.035, .085), (.035, .085), (.070, .05), (.078, 0)], .006, (0, -.012, .070), m.shade(.8), (78, 0, 0), bevel=.002)
            k.ball(.008, (0, .086, 0), m.shade(.8), 7, fine=1)
        else:                                                 # wool
            k.lathe([(.086, -.01), (.094, 0), (.094, .032), (.086, .036), (.080, .075), (.045, .108), (0, .116)], (0, -.02, 0), KNIT.of(cols[i]), sides=18)
            k.ball(.028, (0, .108, 0), KNIT.of("e0d8c4"), 10)
        k.pop()


@f_("map_wall", 3)
def map_wall(k, n):
    """Pins where they have been. String to where they meant to go."""
    k.box((.98, .72, .016), (0, 0, .008), Mat("carpet", "a87c4c"), bevel=.003)
    k.pane(.90, .64, (0, 0, .0172), ("map", "map", "map")[n])
    for s in (-1, 1):
        k.box((.022, .74, .026), (s * .489, 0, .013), (DARKWOOD, BLACK, PALEW)[n], bevel=.003)
        k.box((.96, .022, .026), (0, s * .361, .013), (DARKWOOD, BLACK, PALEW)[n], bevel=.003)
    pins = [(k.r.uniform(-.38, .38), k.r.uniform(-.26, .26)) for _ in range(9)]
    for i, (x, y) in enumerate(pins):
        k.tube([(x, y, .017), (x, y + .002, .030)], .0008, STEEL, 4, fine=1)
        k.ball(.0065, (x, y + .003, .032), PLASTIC.of(("b8281c", "2d5fa0", "d8a020")[i % 3]), 8)
    order = pins[:6]
    k.tube([(x, y, .027) for x, y in order], .0013, FABRIC.of(("b8281c", "b8281c", "1a1a1c")[n]), 4)
    for i, (x, y) in enumerate(pins[6:]):
        k.box((.085, .055, .0008), (min(max(x + .05, -.40), .40), y - .035, .019), PAPER.of(("f0e08a", "e8e4da", "a8d0e0")[i]), (0, 0, k.r.uniform(-9, 9)), bevel=0)
        k.text(("HERE?", "NO CELL", "ASK DAD", "2 AM", "FISH", "DON'T", "HIS CAR", "SAFE", "WHO")[(i + n * 3) % 9], .013, (min(max(x + .05, -.40), .40), y - .040, .0197), BLACK, font=HAND, depth=0, fine=1, res=1)


PALEW = WOOD.of("c8a06a")


@f_("spice_shelf", 2)
def spice_shelf(k, n):
    """Alphabetical, by whoever stopped at G."""
    for y in (-.13, .05, .23):
        k.box((.50, .012, .075), (0, y, .040), PALEW, bevel=.002)
        k.tube([(-.24, y + .030, .074), (.24, y + .030, .074)], .003, BRASS, 5, fine=1)
    for s in (-1, 1):
        k.box((.014, .46, .080), (s * .25, .055, .040), PALEW, bevel=.002)
    cols = ("b83a1c", "c88a2c", "4a5a2c", "2a1a12", "d8b04c", "8a3a2a", "e0d8c4", "6a4a2a")
    for r in range(2):
        for i in range(8 if k.lod < 2 else 5):
            x, y = -.214 + i * (.061 if k.lod < 2 else .10), -.124 + r * .18
            k.cyl(.021, .070, (x, y + .035, .040), Mat("plastic", cols[(i * 3 + r + n) % 8]), sides=11, bevel=0)
            k.cyl(.0225, .018, (x, y + .079, .040), (BLACK, CHROME)[n], sides=11, bevel=.002)
            k.box((.026, .026, .001), (x, y + .036, .0615), PAPER, bevel=0, fine=1)
    for i in range(3):
        k.tube([(-.16 + i * .16, -.137, .05), (-.16 + i * .16, -.165, .05), (-.16 + i * .16, -.175, .065)], .003, BRASS, 5, fine=1)
    k.lathe([(0, 0), (.030, 0), (.036, .05), (.034, .055), (0, .05)], (-.10, .236, .040), Mat("ceramic", "c87a4c"), sides=14)
    small_plant(k, .12, .236, .040, .8, "e0dccf", 0)


@f_("pots_rail", 2)
def pots_rail(k, n):
    """All the bottoms black, all the handles loose."""
    k.tube([(-.50, .26, .06), (.50, .26, .06)], .009, CAST if n == 0 else BRASS, 8)
    for x in (-.45, .45):
        k.tube([(x, .30, .0), (x, .30, .05), (x, .26, .06)], .008, CAST if n == 0 else BRASS, 7)
        k.box((.03, .06, .008), (x, .30, .004), CAST, bevel=.002)
    copper, m = Mat("chrome", "b8683a"), CHROME
    for i, x in enumerate((-.36, -.13, .11, .34)):
        k.tube([(x, .275, .06), (x + .008, .262, .066), (x, .235, .062), (x, .215, .060)], .003, STEEL, 5, fine=1)
        mat = (CAST, copper, m, copper)[(i + n) % 4]
        if (i + n) % 4 == 3:                                  # a ladle and a whisk
            k.tube([(x - .03, .22, .055), (x - .03, -.04, .05)], .004, m, 6)
            k.ball(.034, (x - .03, -.06, .055), m, 12, squash=(1, .8, .8))
            for a in range(5):
                k.push((x + .04, .0, .055), (0, a * 36, 0))
                k.tube([(0, .06, 0), (.024, -.02, 0), (.020, -.075, 0), (0, -.09, 0), (-.020, -.075, 0), (-.024, -.02, 0), (0, .06, 0)], .0011, m, 4, fine=0 if a % 2 == 0 else 1)
                k.pop()
            k.tube([(x + .04, .22, .055), (x + .04, .05, .055)], .006, m, 7)
        else:
            r = (.105, .085, .070, .09)[i]
            k.box((.022, .17, .006), (x, .145, .050), mat, bevel=.002)
            k.push((x, .06 - r, .030), (90, 0, 0))
            k.lathe([(0, 0), (r * .90, 0), (r, .012), (r * 1.02, .050 if i % 2 else .075), (r * .97, .050 if i % 2 else .075), (r * .94, .014), (0, .006)], (0, -.025, 0), mat, sides=22)
            k.pop()


@f_("coat_rail", 3)
def coat_rail(k, n):
    """Somebody is always here, by the look of it."""
    k.box((.86, .085, .020), (0, .30, .010), (DARKWOOD, PAINT.of("d8d0bc"), PALEW)[n], bevel=.005)
    for i in range(5):
        x = -.34 + i * .17
        k.tube([(x, .305, .018), (x, .325, .055), (x, .345, .060)], .0055, BRASS if n else CAST, 6)
        k.tube([(x, .295, .018), (x, .270, .045), (x, .285, .060)], .0055, BRASS if n else CAST, 6)
    # a raincoat
    c = FABRIC.of(("d8a41c", "3a4a3a", "2a3a5a")[n])
    x = -.34
    k.loft([[(x + C(TAU * i / 14) * w, y, .062 + S(TAU * i / 14) * d) for i in range(14)][::-1] for y, w, d in ((-.42, .125, .042), (-.2, .110, .046), (.05, .098, .045), (.20, .080, .036), (.28, .030, .020))], c, angle=60)
    for s in (-1, 1):
        k.tube([(x + s * .075, .20, .07), (x + s * .120, .03, .07), (x + s * .118, -.16, .072)], [.034, .035, .030], c.shade(.92), 9)
    k.soft((.13, .13, .07), (x, .245, .082), c.shade(.85), puff=.4, round_=.7, n=5)
    k.box((.006, .52, .003), (x, -.10, .108), c.shade(.5), bevel=0, fine=1)
    for y in (.08, -.05, -.18, -.31):
        k.cyl(.007, .004, (x + .012, y, .109), BLACK, (90, 0, 0), 8, fine=1)
    # a scarf, a bag, an umbrella
    sc = KNIT.of(("a83a2c", "c87a3c", "7a2430")[n])
    k.tube([(.0, .325, .068), (-.028, .22, .062), (-.030, -.05, .058), (-.032, -.22, .058)], .030, sc, 8, flat=.35)
    k.tube([(.0, .325, .068), (.030, .20, .072), (.034, .0, .070), (.033, -.12, .070)], .030, sc.shade(1.1), 8, flat=.35)
    for i in range(6):
        k.tube([(-.055 + i * .009, -.22, .058), (-.057 + i * .010, -.27, .058)], .0022, sc, 4, fine=1)
    if n != 1:
        k.soft((.19, .17, .07), (.17, -.02, .055), LEATHER.of(("5a3018", "", "2a2a2e")[n]), puff=.2, round_=.3, n=6)
        k.tube([(.10, .05, .055), (.165, .30, .062), (.24, .05, .055)], .006, LEATHER.of("3a2010"), 6, flat=.5)
        k.box((.03, .02, .006), (.17, .0, .094), BRASS, bevel=.002, fine=1)
    u = (.34, .0, .065)
    k.lathe([(.004, -.36), (.010, -.32), (.026, -.10), (.030, .10), (.012, .17)], (u[0], 0, u[2]), FABRIC.of(("1a1a1e", "2d5f7a", "3f5a3c")[n]), sides=10)
    k.tube([(u[0], .16, u[2]), (u[0], .28, u[2]), (u[0] + .02, .315, u[2]), (u[0] + .042, .29, u[2])], .007, DARKWOOD, 8)
    k.cyl(.029, .012, (u[0], .02, u[2]), BLACK, sides=10, fine=1)


@f_("first_aid", 2)
def first_aid(k, n):
    """There is one bandage in it and a sandwich menu."""
    k.box((.30, .34, .11), (0, 0, .055), PAINT.of(("e4e2da", "b8281c")[n]), bevel=.008)
    k.box((.29, .33, .006), (0, 0, .112), PAINT.of(("e8e6de", "c02c20")[n]), bevel=.003)
    m = PAINT.of(("2f8a4a", "e8e6de")[n])
    k.box((.13, .040, .002), (0, .03, .116), m, bevel=0)
    k.box((.040, .13, .002), (0, .03, .1162), m, bevel=0)
    k.text("FIRST AID", .024, (0, -.090, .1155), m, font=HEAVY, depth=0, fine=0, res=2)
    k.text("TELL SOMEBODY IF YOU TAKE ONE", .008, (0, -.115, .1155), m, font=SANS, depth=0, fine=2, res=1)
    k.box((.018, .050, .012), (.128, -.01, .118), CHROME, bevel=.003)
    for y in (-.11, .11):
        k.cyl(.006, .045, (-.152, y, .108), STEEL, sides=8, fine=1)


@f_("time_clock", 2)
def time_clock(k, n):
    """You were four minutes late in 1998 and it knows."""
    k.box((.26, .36, .13), (-.10, 0, .065), PAINT.of(("6a706e", "4a5a5a")[n]), bevel=.012)
    k.lathe([(0, 0), (.088, 0), (.094, .008), (.090, .016), (.084, .010)], (-.10, .075, .130), CHROME, (90, 0, 0), 26)
    k.pane(.160, .160, (-.10, .075, .1385), "clock_face")
    k.box((.13, .012, .014), (-.10, -.055, .134), BLACK, bevel=.002)
    k.box((.10, .05, .050), (-.10, -.115, .140), PAINT.of("3a3e40"), bevel=.006)
    k.text("PUNCH IN", .014, (-.10, -.162, .1305), WHITE, font=SANS, depth=0, fine=1, res=1)
    k.box((.17, .56, .035), (.16, 0, .018), PAINT.of("5a605e"), bevel=.003)
    for i in range(10):
        y = .235 - i * .052
        k.box((.15, .006, .045), (.16, y - .026, .030), PAINT.of("4a504e"), bevel=0, fine=1)
        if (i * 7 + n) % 5:
            k.box((.085, .070, .0014), (.16 + k.r.uniform(-.01, .01), y + .008, .034 + .001 * (i % 2)), PAPER.of(("e8d8a8", "e0c890")[i % 2]), (-8, 0, k.r.uniform(-3, 3)), bevel=0)
            k.box((.080, .008, .0004), (.16, y + .030, .0385), PAINT.of("a83a2c"), (-8, 0, 0), bevel=0, fine=1)


@f_("trophy_shelf", 3)
def trophy_shelf(k, n):
    """Third place, mostly."""
    k.box((.92, .024, .16), (0, -.12, .080), DARKWOOD, bevel=.004)
    for s in (-1, 1):
        k.cut([(0, 0), (.13, 0), (.02, -.11), (0, -.11)], .018, (s * .36, -.132, .0), DARKWOOD, (0, -90, 0), bevel=.003)
    gold, silver = Mat("chrome", "d8a83c"), Mat("chrome", "c8ccd0")
    for i, x in enumerate((-.36, -.19, -.03, .14, .31)):
        h = (.24, .15, .30, .18, .13)[(i + n) % 5]
        m = (gold, silver, gold, Mat("chrome", "b8703c"), silver)[(i * 2 + n) % 5]
        k.push((x, -.108, .080))
        k.box((.085, .040, .075), (0, .020, 0), (Mat("stone", "3a3a3e"), DARKWOOD)[i % 2], bevel=.003)
        k.box((.055, .020, .001), (0, .020, .0385), gold, bevel=0, fine=1)
        if (i + n) % 3 == 0:                                  # a cup
            k.lathe([(.030, 0), (.026, .008), (.008, .020), (.007, h * .35), (.020, h * .42), (.044, h * .62), (.050, h - .04), (.047, h - .04), (.040, h * .62), (0, h * .45)], (0, .040, 0), m, sides=18)
            for s in (-1, 1):
                k.tube([(s * .044, .04 + h * .78, 0), (s * .078, .04 + h * .74, 0), (s * .070, .04 + h * .55, 0), (s * .030, .04 + h * .50, 0)], .004, m, 6)
        elif (i + n) % 3 == 1:                                # somebody who bowls, or throws
            k.cyl(.010, h * .4, (0, .04 + h * .2, 0), Mat("chrome", "2d5fa0"), sides=12)
            b = .04 + h * .4
            q = h * .55
            for s in (-1, 1):
                k.tube([(s * .012 * q * 10, b, 0), (s * .004, b + q * .45, 0)], [.006, .009], m, 7)
            k.tube([(0, b + q * .42, 0), (0, b + q * .80, 0)], [.010, .014], m, 9)
            k.ball(.012, (0, b + q * .95, 0), m, 9)
            k.tube([(.010, b + q * .76, 0), (.035, b + q * .90, .004), (.045, b + q * 1.15, .006)], [.006, .005, .004], m, 6)
            k.tube([(-.010, b + q * .76, 0), (-.032, b + q * .62, .010), (-.022, b + q * .48, .022)], [.006, .005, .004], m, 6)
        else:                                                 # a fish on a stand
            k.tube([(0, .04, 0), (0, .04 + h * .5, 0)], .004, m, 7)
            k.tube([(-.060, .062 + h * .5, 0), (-.035, .050 + h * .5, 0), (0, .046 + h * .5, 0), (.035, .052 + h * .5, 0), (.056, .064 + h * .5, 0)], [.004, .013, .021, .016, .004], m, 9)
            k.cut([(0, 0), (-.022, .018), (-.018, -.018)], .004, (-.056, .062 + h * .5, 0), m)
        k.pop()
    for i, c in enumerate(("2d5fa0", "b8281c", "2f7a3c")):    # medals
        x = -.27 + i * .27
        k.tube([(x - .016, -.135, .163), (x, -.24, .165), (x + .016, -.135, .163)], .006, FABRIC.of(c), 5, flat=.3)
        k.cyl(.019, .004, (x, -.258, .166), (gold, silver, Mat("chrome", "b8703c"))[(i + n) % 3], (90, 0, 0), 16)


@f_("bike_wall", 3)
def bike_wall(k, n):
    """Too good for the hall downstairs."""
    c = PAINT.of(("2d7f8a", "b8281c", "d8a020")[n])
    for x in (-.17, .15):
        k.tube([(x, .22, 0), (x, .22, .13), (x, .245, .15)], .010, BLACK, 7)
    z = .10
    k.push((0, -.06, 0))
    for s, x in ((-1, -.40), (1, .42)):
        ring(k, x, -.08, z, .265, .014, RUBBER, 8, 36)
        ring(k, x, -.08, z, .247, .007, CHROME, 6, 32)
        k.cyl(.016, .06, (x, -.08, z), CHROME, (90, 0, 0), 10)
        for i in range(18 if k.lod == 0 else 8):
            a = TAU * i / (18 if k.lod == 0 else 8)
            k.tube([(x + C(a + .3) * .014, -.08 + S(a + .3) * .014, z + .015 * (1 if i % 2 else -1)), (x + C(a) * .245, -.08 + S(a) * .245, z)], .0009, STEEL, 3, least=3)
    bb, seat, head, fork = (-.03, -.12, z), (-.13, .24, z), (.27, .22, z), (.30, .12, z)
    for a, b, r in ((bb, seat, .014), (seat, head, .013), (bb, fork, .016), ((-.40, -.08, z), bb, .008), ((-.40, -.08, z), (-.125, .22, z), .007), (head, fork, .017), (fork, (.42, -.08, z), .010)):
        k.tube([a, b], r, c, 9)
    k.tube([(-.13, .24, z), (-.145, .315, z)], .010, CHROME, 8)
    k.soft((.22, .035, .10), (-.15, .33, z), LEATHER.of("2a1a10"), puff=.3, round_=.7, n=6)
    k.tube([(.27, .22, z), (.262, .29, z), (.31, .30, z)], .010, CHROME, 8)
    for s in (-1, 1):
        k.tube([(.31, .30, z), (.31, .30, z + s * .08), (.36, .285, z + s * .085), (.375, .23, z + s * .085), (.33, .20, z + s * .085)], .010, BLACK, 8)
    k.cyl(.075, .004, (bb[0], bb[1], z + .035), CHROME, (90, 0, 0), 24)
    k.tube([(bb[0], bb[1], z + .045), (bb[0] + .09, bb[1] - .11, z + .045)], .007, CHROME, 7)
    k.box((.075, .016, .05), (bb[0] + .09, bb[1] - .11, z + .075), BLACK, bevel=.003)
    k.tube([(bb[0], bb[1] + .073, z + .035), (-.40, -.055, z + .025), (-.425, -.08, z + .025), (-.40, -.105, z + .025), (bb[0], bb[1] - .073, z + .035)], .0025, CAST, 4)
    k.pop()


@f_("butterflies", 2)
def butterflies(k, n):
    """Pinned, labelled, and very quiet."""
    k.box((.60, .46, .010), (0, 0, .006), PAPER.of("e8e2d0"), bevel=0)
    for s in (-1, 1):
        k.box((.022, .50, .040), (s * .311, 0, .020), DARKWOOD, bevel=.004)
        k.box((.60, .022, .040), (0, s * .239, .020), DARKWOOD, bevel=.004)
    cols = (("2d6fb0", "1a1a1c"), ("d8781c", "1a1a1c"), ("e0d8a0", "6a4a2a"), ("7a3a7a", "d8a020"), ("3f7a5a", "1a2a1a"), ("c8c4b8", "3a3a3e"))
    for r in range(3):
        for i in range(4):
            x, y, q = -.21 + i * .14, .145 - r * .145, .8 + .3 * ((i * 5 + r * 3) % 4) / 3
            a, b = cols[(i * 2 + r + n) % 6]
            for s in (-1, 1):
                k.push((x, y, .020), (0, s * -16, 0), (q, q, q))
                k.cut([(0, .004), (s * .018, .036), (s * .046, .040), (s * .050, .018), (s * .030, .002)][::s], .0012, (0, 0, 0), PAINT.of(a))
                k.cut([(0, 0), (s * .030, -.002), (s * .038, -.020), (s * .022, -.036), (s * .006, -.018)][::s], .0012, (0, 0, 0), PAINT.of(a).shade(.8))
                k.ball(.006, (s * .036, .026, .001), PAINT.of(b), 6, squash=(1, 1, .15), fine=1)
                k.ball(.005, (s * .024, -.018, .001), PAINT.of(b), 6, squash=(1, 1, .15), fine=1)
                k.tube([(0, .020, 0), (s * .010, .040, .004)], .0004, BLACK, 3, fine=2, least=3)
                k.pop()
            k.tube([(x, y + .020 * q, .021), (x, y - .024 * q, .021)], [.0028, .0016], BLACK, 6)
            k.box((.050, .010, .0006), (x, y - .058, .0116), PAPER, bevel=0, fine=1)
    k.box((.60, .46, .0015), (0, 0, .034), GLASS, bevel=0)


@f_("ship_model", 2)
def ship_model(k, n):
    """Four thousand matches and one divorce."""
    k.box((.86, .022, .19), (0, -.26, .095), DARKWOOD, bevel=.004)
    for s in (-1, 1):
        k.tube([(s * .33, -.27, .02), (s * .33, -.36, .012)], .010, DARKWOOD, 7)
        k.box((.020, .055, .10), (s * .12, -.225, .095), PALEW, bevel=.003)
    hull = []
    for t, w, y in ((-1, .004, .085), (-.8, .030, .050), (-.4, .048, .030), (.2, .050, .028), (.7, .042, .045), (1, .026, .080)):
        x = t * -.30
        hull.append([(x, y, .095 - w), (x, y - .055 * (1 - abs(t) * .45), .095 - w * .55), (x, y - .078 * (1 - abs(t) * .35), .095), (x, y - .055 * (1 - abs(t) * .45), .095 + w * .55), (x, y, .095 + w)])
    k.push((0, -.175, 0))
    k.loft(hull, (DARKWOOD, PAINT.of("1a1e24"))[n], angle=60)
    k.loft([[(p[0][0], p[0][1] - .004, p[0][2] + .002), (p[4][0], p[4][1] - .004, p[4][2] - .002)] + [(p[4][0], p[4][1] - .008, p[4][2] - .002), (p[0][0], p[0][1] - .008, p[0][2] + .002)] for p in hull], PALEW)
    k.tube([(.29, .085, .095), (.42, .145, .095)], [.006, .002], PALEW, 6)
    for i, (x, h) in enumerate(((.16, .40), (-.02, .46), (-.19, .36))):
        k.tube([(x, .03, .095), (x, h, .095)], [.006, .002], PALEW, 7)
        for j, (y, w) in enumerate(((.12, .105), (.23, .085), (.32, .060))):
            if y + .08 > h:
                continue
            k.tube([(x, y + .075, .095 - w), (x, y + .075, .095 + w)], .0025, DARKWOOD, 5)
            hi = .085 if j < 2 else .065
            k.loft([[(x + .012 + b, y + .073 - hi * t, .095 - w * (.86 + .1 * t)), (x + .020 + b * 1.7, y + .073 - hi * t, .095), (x + .012 + b, y + .073 - hi * t, .095 + w * (.86 + .1 * t)), (x + .010 + b, y + .073 - hi * t, .095 + w * (.86 + .1 * t)), (x + .018 + b * 1.7, y + .073 - hi * t, .095), (x + .010 + b, y + .073 - hi * t, .095 - w * (.86 + .1 * t))] for t, b in ((0, 0), (.35, .012), (.7, .012), (1, .002))], FABRIC.of("e4dcc4"), angle=70)
        for s in (-1, 1):
            k.tube([(x, h * .85, .095), (x - .03, .03, .095 + s * .045)], .0008, BLACK, 3, least=3, fine=1)
    for a, b in (((.42, .145, .095), (.16, .38, .095)), ((.16, .38, .095), (-.02, .44, .095)), ((-.02, .44, .095), (-.19, .34, .095)), ((-.19, .34, .095), (-.30, .08, .095))):
        k.tube([a, b], .0008, BLACK, 3, least=3)
    k.pop()
    k.box((.13, .018, .002), (0, -.26, .191), BRASS, bevel=0, fine=1)


@f_("wanted_board", 2)
def wanted_board(k, n):
    """Do you know this man? He knows you."""
    k.box((.84, .64, .018), (0, 0, .009), Mat("carpet", "a87c4c"), bevel=.003)
    for s in (-1, 1):
        k.box((.024, .68, .028), (s * .421, 0, .014), STEEL, bevel=.003)
        k.box((.84, .024, .028), (0, s * .321, .014), STEEL, bevel=.003)
    what = ("wanted", "flyer_cat", "warrant", "forlease", "flyer_room", "news_1", "wanted", "sale")
    for i, (x, y, w, h) in enumerate(((-.27, .12, .19, .26), (-.04, .13, .17, .23), (.19, .14, .18, .25), (.33, -.13, .13, .18), (-.31, -.17, .16, .21), (-.12, -.16, .17, .22), (.08, -.15, .16, .22), (.21, -.20, .10, .13))):
        t = k.r.uniform(-7, 7)
        k.push((x, y, .0190 + .0009 * i), (k.r.uniform(-1.5, 0), 0, t))
        k.pane(w, h, (0, 0, 0), what[(i + n * 2) % 8])
        k.ball(.007, (0, h * .44, .004), PLASTIC.of(("b8281c", "2d5fa0", "d8a020", "2f7a3c")[i % 4]), 8)
        k.pop()


@f_("string_lights", 3)
def string_lights(k, n):
    """Up since the holidays. Which ones, nobody asks."""
    pts = [(-.62 + 1.24 * i / 16, .12 - .16 * (1 - abs((i % 8) / 4 - 1)) , .012) for i in range(17)]
    k.tube(pts, .0024, PLASTIC.of("1f3a26"), 5)
    cols = (("ff4a2a", "ffc040", "40c060", "4080ff"), ("ffd890",) * 4, ("ff70c0", "70e0ff", "c080ff", "ffe070"))[n]
    for i, (x, y, z) in enumerate(pts):
        k.cyl(.005, .016, (x, y - .010, z), PLASTIC.of("1f3a26"), sides=7, bevel=0, fine=1)
        k.lathe([(0, 0), (.007, .005), (.0095, .014), (.006, .026), (0, .028)][::1], (x, y - .046, z), glow(cols[i % 4], 3.2), sides=8, least=5)
    for i in (0, 8, 16):
        k.box((.012, .012, .010), (pts[i][0], pts[i][1] + .004, .005), PLASTIC.of("d8d8d0"), bevel=.002, fine=1)


@f_("macrame", 2)
def macrame(k, n):
    """An owl, if you know it is an owl."""
    k.tube([(-.26, .34, .025), (.0, .347, .025), (.26, .335, .025)], .014, WOOD.of("8a6a4a"), 8)
    k.tube([(-.22, .345, .025), (0, .415, .01), (.22, .345, .025)], .003, ROPE, 5)
    rope = ROPE.shade((1, .8)[n])
    q = 13 if k.lod == 0 else 7
    for i in range(q):
        x = -.21 + .42 * i / (q - 1)
        low = -.10 - .28 * (1 - abs(x) / .21) ** .9
        wave = [(x + (.016 * S(j * math.pi / 2 + i * math.pi) if j < 7 else 0), .335 - (.335 - low) * j / 9, .024 + .003 * (j % 2)) for j in range(10)]
        k.tube(wave, .0048, rope, 5)
        k.tube([(x, low, .024), (x - .003, low - .06, .024)], [.0058, .0066], rope.shade(1.1), 5)
    for s in (-1, 1):
        k.ball(.022, (s * .055, .16, .036), WOOD.of("6a4428"), 10, squash=(1, 1, .6))


@f_("sconce", 3)
def sconce(k, n):
    """It makes everybody ten years younger."""
    m = (BRASS, CAST, CHROME)[n]
    k.lathe([(0, 0), (.055, 0), (.052, .010), (.030, .018), (0, .020)], (0, -.06, 0), m, (90, 0, 0), 20)
    k.tube([(0, -.06, .015), (0, -.09, .07), (0, -.06, .12), (0, -.01, .12)], .008, m, 8)
    k.lathe([(0, 0), (.028, .002), (.030, .012), (.012, .016), (0, .016)], (0, -.012, .12), m, sides=14)
    if n == 1:
        k.cyl(.012, .09, (0, .045, .12), PAPER.of("f0e8d0"), sides=10)
        k.ball(.011, (0, .105, .12), glow("ffb850", 5), 8, squash=(.8, 1.7, .8))
    else:
        k.lathe([(.075, 0), (.050, .13), (.048, .13), (.073, 0)], (0, .02, .12), Mat("fabric", ("e8d8b0", "", "d8dcd8")[n]), sides=20)
        k.ball(.026, (0, .065, .12), glow("ffd9a0", 4), 10)
        k.cyl(.0755, .006, (0, .023, .12), m, sides=20, bevel=0, open_=True, fine=1)


@f_("canoe_paddle_sign", 2)
def canoe_paddle_sign(k, n):
    """An old plank with an opinion."""
    k.box((.86, .17, .024), (0, 0, .014), WOOD.of(("7a5a3a", "4a6a72")[n]), bevel=.007)
    for i in range(5):
        k.box((k.r.uniform(.2, .5), .0016, .001), (k.r.uniform(-.2, .2), -.06 + i * .03, .0264), BLACK, bevel=0, fine=1)
    k.text(("GONE FISHING", "WIPE YOUR FEET")[n], .066, (0, 0, .0265), PAINT.of("e8e0c8"), font=HEAVY, depth=0, width=.76, fine=0, res=2)
    for s in (-1, 1):
        k.tube([(s * .38, .075, .020), (s * .20, .17, .008), (0, .22, .005)], .004, ROPE, 6)
        k.screw((s * .40, -.055, .027), .008, CAST)
    k.ball(.010, (0, .22, .008), CAST, 8)


@f_("wall_phone", 3)
def wall_phone(k, n):
    """Somebody still pays for the line."""
    m = PLASTIC.of(("c8b888", "a83a2c", "26282a")[n])
    k.box((.20, .24, .050), (0, 0, .025), m, bevel=.014)
    k.box((.19, .11, .035), (0, -.05, .058), m, (-8, 0, 0), bevel=.012)
    k.push((0, -.045, .079), (-8, 0, 0))
    if n == 1:
        k.lathe([(.024, 0), (.066, 0), (.066, .006), (.060, .010), (.026, .010)], (0, 0, 0), Mat("chrome", "d8dadc"), (90, 0, 0), 24)
        for i in range(10):
            a = R(60 - i * 30)
            k.cyl(.0085, .003, (C(a) * .046, S(a) * .046, .0105), BLACK, (90, 0, 0), 9, bevel=0, fine=0 if i % 2 == 0 else 1)
    else:
        for i in range(12):
            k.box((.024, .018, .008), (-.036 + (i % 3) * .036, .036 - (i // 3) * .025, .003), PLASTIC.of("e8e4d8"), bevel=.003)
            k.text("123456789*0#"[i], .010, (-.036 + (i % 3) * .036, .031 - (i // 3) * .025, .0073), BLACK, font=SANS, depth=0, fine=2, res=1)
    k.pop()
    k.tube([(-.045, .105, .062), (-.03, .118, .085), (0, .122, .092), (.03, .118, .085), (.045, .105, .062)], .001, m, 4, fine=1)
    k.tube([(-.085, .10, .075), (-.055, .108, .092), (.055, .108, .092), (.085, .10, .075)], [.020, .017, .017, .020], m, 11)
    for s in (-1, 1):
        k.cyl(.026, .030, (s * .088, .098, .068), m, (90, 0, 0), 14)
    coil = []
    for i in range(70 if k.lod == 0 else 24):
        t = i / (69 if k.lod == 0 else 23)
        a = i * (1.55 if k.lod == 0 else 2.2)
        x, y = -.10 + .02 * S(t * 3), .08 - .44 * S(t * math.pi) * (1 if t < .5 else .85)
        coil.append((x - .02 * t + C(a) * .008, y, .045 + S(a) * .008))
    k.tube(coil, .0022, m, 4)
    k.box((.07, .045, .001), (.04, .055, .0508), PAPER, (0, 0, -4), bevel=0, fine=1)


@f_("moose", 2)
def moose(k, n):
    """It has seen every fight in here."""
    plaque(k, .40, .56, y=-.05)
    fur = FABRIC.of(("4a3424", "6a4c30")[n])
    k.tube([(0, -.14, .02), (0, -.08, .10), (0, .02, .17)], [.125, .110, .085], fur, 14)
    k.tube([(0, .05, .14), (0, .045, .22), (0, .0, .31), (0, -.045, .375)], [.080, .072, .058, .050], fur, 14)
    k.ball(.056, (0, -.055, .372), fur.shade(.75), 14, squash=(1.05, .85, .8))
    k.tube([(0, -.10, .16), (0, -.19, .17), (0, -.23, .165)], [.030, .020, .004], fur.shade(.7), 8)
    for s in (-1, 1):
        k.ball(.013, (s * .066, .055, .225), BLACK, 9)
        k.ball(.011, (s * .026, -.045, .412), BLACK, 7, squash=(1, .7, .6))
        k.tube([(s * .070, .085, .13), (s * .125, .115, .12), (s * .165, .110, .125)], [.012, .026, .004], fur.shade(.85), 8, flat=.5)
        if n == 0:
            k.tube([(s * .050, .105, .14), (s * .15, .125, .13), (s * .22, .15, .13)], [.020, .018, .022], BONE.shade(.7), 9)
            k.cut([(0, 0), (.05, .10), (.02, .17), (.09, .13), (.08, .24), (.14, .15), (.16, .25), (.19, .12), (.25, .17), (.20, .02), (.10, -.05)][::1 if s > 0 else -1] if s > 0 else [(-x, y) for x, y in ((0, 0), (.05, .10), (.02, .17), (.09, .13), (.08, .24), (.14, .15), (.16, .25), (.19, .12), (.25, .17), (.20, .02), (.10, -.05))][::-1], .020, (s * .20, .13, .13), BONE.shade(.7), (-12, 0, 0), bevel=.006)
    k.box((.13, .032, .003), (0, -.285, .024), BRASS, bevel=.001)
    k.text(("GERALD", "GERALD'S WIFE")[n], .012, (0, -.290, .026), BLACK, font=SANS, depth=0, fine=1, res=1)
    if n == 0:                                                # somebody gave him a scarf
        k.tube([(-.09, -.04, .06), (-.07, -.10, .20), (0, -.12, .23), (.07, -.10, .20), (.09, -.04, .06)], .020, KNIT.of("b8281c"), 8, flat=.6)


# ------------------------------------------------------------------------------------------------------------------------ floors
@f_("cat_bed", 3)
def cat_bed(k, n):
    """Occupied, in one of three."""
    m = KNIT.of(("8a7a9a", "c8a878", "4a6a72")[n])
    k.tube(round_(0, .055, 0, .165, 18), .052, m, 10, close=True)
    k.lathe([(0, .030), (.14, .034), (.15, .01), (0, .008)], (0, 0, 0), FABRIC.of("e0d8c4"), sides=20)
    if n == 1:                                                # a cat, wound up
        f = FABRIC.of("d8812c")
        k.tube([(C(a) * .075, .080, S(a) * .075) for a in (R(0), R(45), R(90), R(135), R(180), R(225), R(260))], [.038, .052, .056, .056, .052, .046, .034], f, 11)
        k.ball(.040, (.085, .092, -.035), f, 12, squash=(1, .85, 1))
        for s in (-1, 1):
            k.tube([(.095 + s * .018, .118, -.045 + s * .012), (.100 + s * .022, .143, -.050 + s * .014)], [.012, .002], f, 6)
        k.tube([(-.02, .07, -.085), (.05, .062, -.095), (.115, .060, -.06), (.125, .062, .0)], [.016, .015, .013, .006], f.shade(.8), 8)
        for i in range(4):
            a = R(50 + i * 40)
            k.tube([(C(a) * .035, .118, S(a) * .035), (C(a) * .078, .136, S(a) * .078), (C(a) * .118, .108, S(a) * .118)], .006, f.shade(.65), 5, flat=.4, fine=1)
    else:
        k.ball(.022, (.05, .050, .04), PLASTIC.of("b8281c"), 10)
        k.tube([(-.06, .042, .03), (-.03, .046, -.02), (.0, .044, -.05)], .006, FABRIC.of("8a8a92"), 6, fine=1)


@f_("record_crate", 3)
def record_crate(k, n):
    """Mostly the same four bands."""
    m = (RAW.of("b8925c"), PLASTIC.of("b8281c"), PLASTIC.of("2d5f7a"))[n]
    for s in (-1, 1):
        for y in (.04, .125, .21):
            k.box((.36, .070, .010), (0, y, s * .165), m, bevel=.002)
            k.box((.010, .070, .32), (s * .175, y, 0), m, bevel=.002)
    k.box((.35, .010, .33), (0, .006, 0), m, bevel=0)
    q = 26 if k.lod == 0 else 12
    for i in range(q):
        z = -.145 + .29 * i / (q - 1)
        lean = -14 + 22 * (i / q)
        k.box((.310, .275, .0045), (k.r.uniform(-.008, .008), .150, z), PAPER.of(("a83a2c", "e0d8c4", "2d5f7a", "1a1a1e", "d8a030", "5a7a4a", "7a4a7a")[(i * 3 + n) % 7]), (lean, 0, 0), bevel=0)
    k.push((0, .150, .152), (8, 0, 0))
    k.pane(.31, .275, (0, 0, .004), "record_%d" % (n * 4 % 12))
    k.pop()


@f_("skateboard", 4)
def skateboard(k, n):
    """The stairs were a mistake."""
    g = PAINT.of(("b8281c", "2f7a6a", "d8a020", "3a3a6a")[n])
    k.push((0, .105, 0), (0, 0, 0))
    out = [(-.36, .017), (-.25, 0), (0, -.002), (.25, 0), (.36, .017)]
    k.loft([[(z_, y, -w), (z_, y, w), (z_, y - .010, w * .97), (z_, y - .010, -w * .97)] for (z_, y), w in zip([(-.40, .034)] + out + [(.40, .034)], (.045, .085, .100, .100, .100, .085, .045))], Mat("grip", "1c1d1f"), angle=50)
    k.loft([[(z_, y - .011, -w), (z_, y - .011, w), (z_, y - .0135, w * .97), (z_, y - .0135, -w * .97)] for (z_, y), w in zip([(-.40, .034)] + out + [(.40, .034)], (.044, .083, .098, .098, .098, .083, .044))], g, angle=50)
    for s in (-1, 1):
        k.box((.055, .012, .080), (s * .225, -.020, 0), STEEL, bevel=.002)
        k.tube([(s * .225, -.050, -.085), (s * .225, -.050, .085)], .008, STEEL, 8)
        k.box((.030, .035, .060), (s * .225, -.038, 0), STEEL, bevel=.006)
        for z in (-.082, .082):
            k.cyl(.027, .034, (s * .225, -.078 + .026, z), PLASTIC.of("e8e0c8"), (90, 0, 0), 16)
        for x in (-.02, .02):
            for z in (-.02, .02):
                k.screw((s * .225 + x, .001, z), .004, STEEL, (0, 0, 0))
    k.pop()


@f_("dumbbells", 3)
def dumbbells(k, n):
    """Bought in January."""
    for i, (x, z, t, r) in enumerate(((-.08, -.07, 8, .055), (.02, .08, -14, .055), (.15, -.02, 80, .042))):
        k.push((x, r, z), (0, t, 0))
        m = (CAST, PLASTIC.of(("2d7f8a", "8a3a6a", "3a3a3e")[n]))[1 if i == 2 or n else 0]
        k.cyl(.014, .13, (0, 0, 0), CHROME, (0, 0, 90), 12)
        for s in (-1, 1):
            k.cyl(r, .050, (s * .085, 0, 0), m, (0, 0, 90), 6, bevel=.006, least=6)
            k.text(("20", "20", "8")[i], r * .55, (s * .1105, -r * .25, 0), WHITE, (0, s * 90, 0), font=HEAVY, depth=0, fine=1, res=1)
        k.pop()


@f_("tackle_box", 2)
def tackle_box(k, n):
    """Everything but the one you need."""
    c = PLASTIC.of(("3a5a3c", "b8641c")[n])
    k.box((.40, .13, .20), (0, .065, 0), c, bevel=.010)
    for s in (-1, 1):                                         # trays that climb out of it
        for j in range(2):
            y, z = .165 + j * .055, s * (.075 + j * .055)
            k.box((.36, .006, .085), (0, y - .015, z), c.shade(1.4), bevel=0)
            for e in (-1, 1):
                k.box((.36, .030, .004), (0, y, z + e * .042), c.shade(1.4), bevel=0)
                k.box((.004, .030, .085), (e * .18, y, z), c.shade(1.4), bevel=0)
            for i in range(5):
                k.box((.003, .024, .080), (-.12 + i * .06, y - .003, z), c.shade(1.2), bevel=0, fine=1)
            for i in range(6):
                x = -.15 + i * .06
                kind = (i + j * 2 + (s > 0) + n) % 4
                col = ("d8301c", "e0c02c", "3fa06a", "c8ccd0", "e87a2c", "2d7fc0")[(i * 5 + j) % 6]
                if kind == 0:
                    k.tube([(x, y - .004, z - .025), (x, y + .002, z), (x, y - .002, z + .025)], [.003, .008, .002], Mat("plastic", col), 8)
                    k.tube([(x, y - .006, z), (x + .006, y - .012, z + .004), (x + .010, y - .004, z + .008)], .0009, STEEL, 4, fine=1)
                elif kind == 1:
                    k.ball(.013, (x, y, z), PLASTIC.of(col), 10)
                    k.ball(.0132, (x, y - .001, z), PLASTIC.of("e8e4d8"), 10, squash=(1, .55, 1), fine=1)
                elif kind == 2:
                    k.ball(.012, (x, y - .006, z), Mat("chrome", "d8dcdf"), 9, squash=(.8, .25, 1.9))
                else:
                    for q in range(4):
                        k.ball(.005, (x - .008 + q * .006, y - .009, z - .012 + q * .009), Mat("cast", "6a6e72"), 6, fine=1)
    for x in (-.17, .17):
        for s in (-1, 1):
            k.tube([(x, .11, s * .05), (x, .20, s * .13)], .003, STEEL, 5, fine=1)
    k.tube([(-.10, .125, .0), (-.09, .15, .0), (.09, .15, .0), (.10, .125, .0)], .008, BLACK, 7)


@f_("guitar_case", 3)
def guitar_case(k, n):
    """It is a guitar. Probably."""
    m = Mat("vinyl", ("1a1b1e", "5a3418", "3a2a4a")[n])
    o = [(-.52, .045), (-.48, .055), (-.10, .060), (.02, .11), (.12, .125), (.20, .105), (.27, .10), (.36, .15), (.46, .165), (.52, .12), (.535, 0)]
    out = [(x, y) for x, y in o] + [(x, -y) for x, y in o[-2::-1]]
    k.push((0, 0, 0), (-90, 0, 0))
    k.cut(out[::-1], .048, (0, 0, .024), m, bevel=.008)
    k.cut(out[::-1], .044, (0, 0, .073), m.shade(1.12), bevel=.014)
    k.cut([(x * 1.004, y * 1.03) for x, y in out][::-1], .006, (0, 0, .050), BRASS, fine=1)
    k.pop()
    for x, z in ((-.30, .060), (.02, .108), (.40, .163)):
        k.box((.030, .030, .010), (x, .052, z), BRASS, bevel=.003)
    k.tube([(.14, .05, .125), (.15, .05, .155), (.23, .05, .15), (.24, .05, .108)], .009, BLACK, 8)
    for i, (x, z, t) in enumerate(((.40, .04, 12), (.33, -.07, -20), (.12, .02, 5), (-.25, 0, 88), (.46, -.06, 40))):
        k.pane(.085, .065, (x, .0957, z), "sticker_%d" % ((i + n * 2) % 6), (-90, 0, t), fine=0 if i < 3 else 1)


@f_("drip_bucket", 2)
def drip_bucket(k, n):
    """The landlord has been told."""
    k.lathe([(0, 0), (.095, 0), (.125, .22), (.132, .222), (.132, .230), (.122, .228), (.093, .008), (0, .008)], (0, 0, 0), (ZINC, PLASTIC.of("2d6fb0"))[n], sides=22)
    k.cyl(.113, .004, (0, .13, 0), Mat("chrome", "4a5a60"), sides=20, bevel=0)
    ring(k, .02, .1325, .01, .030, .0014, Mat("chrome", "9ab0b8"), 4, 18, fine=1, plane="xz")
    ring(k, .02, .1325, .01, .058, .0010, Mat("chrome", "9ab0b8"), 4, 20, fine=1, plane="xz")
    k.tube([(.129, .21, 0), (.14, .15, .05), (.115, .10, .115), (0, .075, .145), (-.115, .10, .115), (-.14, .15, .05), (-.129, .21, 0)], .0032, STEEL, 5)
    k.lathe([(0, .0025), (.17, .0022), (.20, .0006), (0, .0005)], (.02, 0, .03), Mat("chrome", "3a4044", glass=False), sides=18, squash=(1, .8), fine=1) if k.lod == 0 else 0
    k.soft((.24, .022, .18), (-.13, .011, .12), FABRIC.of("a8a090"), (0, 30, 0), puff=.1, round_=.4, rough=.010, n=7)


@f_("mail_pile", 2)
def mail_pile(k, n):
    """FINAL NOTICE, and under it the other ones."""
    for i in range(16):
        x, z, t = k.r.gauss(0, .075), k.r.gauss(0, .055), k.r.uniform(-70, 70)
        w, h = ((.22, .11), (.16, .11), (.23, .16))[i % 3]
        y = .002 + i * .0021
        k.box((w, .0014, h), (x, y, z), PAPER.of(("e8e4da", "d8c090", "e0dcd0", "c8d4dc")[i % 4]), (k.r.uniform(-2, 2), t, 0), bevel=0)
        if i > 7:
            k.pane(w * .94, h * .94, (x, y + .0018, z), ("mail_0", "mail_1", "mail")[i % 3], (-90, 0, t))
    k.push((-.02, .040, .01), (-90, 0, -12))
    k.box((.22, .11, .0014), (0, 0, 0), PAPER.of("e8b0a0"), bevel=0)
    k.text(("FINAL NOTICE", "PAST DUE")[n], .020, (0, -.008, .001), RED, font=HEAVY, depth=0, fine=0, res=1)
    k.pop()


@f_("tool_bag", 2)
def tool_bag(k, n):
    """He said he'd be right back."""
    m = FABRIC.of(("6a5a3a", "2a3a4a")[n])
    k.soft((.38, .20, .22), (0, .10, 0), m, puff=.12, round_=.25, rough=.008, n=8)
    k.box((.32, .02, .14), (0, .198, 0), BLACK, bevel=.004)
    k.tube([(-.17, .215, 0), (.17, .215, 0)], .009, STEEL, 8)
    k.tube([(-.10, .205, .08), (-.09, .27, .05), (.09, .27, .05), (.10, .205, .08)], .010, LEATHER.of("5a3418"), 7)
    for s in (-1, 1):
        k.box((.09, .10, .018), (s * .11, .08, .118), m.shade(.8), bevel=.005)
        k.box((.012, .19, .006), (s * .175, .10, .113), LEATHER.of("5a3418"), bevel=.002, fine=1)
    k.tube([(-.10, .17, -.03), (-.15, .29, -.04)], .013, PLASTIC.of("b8281c"), 9)
    k.tube([(.02, .17, -.05), (.05, .285, -.06)], .010, WOOD.of("a87440"), 8)
    k.box((.030, .024, .10), (.052, .285, -.055), CAST, (0, 0, -14), bevel=.004)
    k.tube([(.12, .17, -.03), (.16, .27, -.02)], .012, PLASTIC.of("d8a020"), 9)
    k.box((.26, .020, .045), (-.02, .235, -.085), PLASTIC.of("d8a020"), (0, 0, 9), bevel=.003)
    k.cyl(.011, .020, (-.02, .235, -.0850), glow("b0e040", .6), (0, 0, 99), 10, fine=1)


@f_("roomba", 2)
def roomba(k, n):
    """It has a name. It is not allowed in the bathroom."""
    k.cyl(.165, .070, (0, .043, 0), PLASTIC.of(("26282b", "d8dad8")[n]), sides=36, bevel=.010)
    k.cyl(.120, .004, (0, .079, 0), PLASTIC.of(("3a3d42", "b8bcbc")[n]), sides=30, bevel=.001)
    k.cyl(.028, .006, (0, .083, 0), CHROME, sides=20, bevel=.001)
    k.cyl(.012, .003, (0, .087, 0), glow("40e070", 2.5), sides=12, bevel=0)
    k.tube([(C(R(a)) * .168, .04, S(R(a)) * .168) for a in range(20, 161, 14)], .012, BLACK, 7, flat=.7)
    for a in range(0, 360, 60):
        k.tube([(.10, .010, .10), (.10 + C(R(a)) * .065, .004, .10 + S(R(a)) * .065)], [.003, .001], PLASTIC.of("d8d8d0"), 4, fine=1)
    k.pane(.07, .05, (-.05, .0815, .05), "sticker_%d" % n, (-90, 0, 24), fine=1)
    if n == 0:                                                # eyes, on tape
        for s in (-1, 1):
            k.cyl(.013, .003, (s * .035, .083, .095), PLASTIC.of("f0f0ea"), sides=14, bevel=0)
            k.cyl(.006, .003, (s * .035 + .003, .085, .098), BLACK, sides=10, bevel=0)


@f_("yarn_basket", 3)
def yarn_basket(k, n):
    """A sleeve, so far."""
    m = RAW.of(("b08a54", "8a6a40", "c8a878")[n])
    for i in range(9 if k.lod == 0 else 4):
        t = i / (8 if k.lod == 0 else 3)
        ring(k, 0, .012 + t * .15, 0, .125 + .025 * t, .0105 * (1 if k.lod == 0 else 1.9), m.shade(.85 + .3 * (i % 2)), 6, 24, plane="xz")
    k.cyl(.120, .012, (0, .006, 0), m, sides=20, bevel=0)
    cols = (("a83a2c", "e0d8c4", "3a5a6a", "d8a030"), ("5a7a4a", "c87a9a", "e0d8c4", "4a3a6a"), ("2a3f5a", "c8b48a", "7a2430", "8a9a8a"))[n]
    for i, (x, y, z, r) in enumerate(((-.05, .155, -.04, .058), (.06, .150, -.03, .055), (.0, .160, .055, .056), (.0, .215, -.01, .046))):
        k.ball(r, (x, y, z), KNIT.of(cols[i]), 14)
        for j in range(5 if k.lod == 0 else 0):               # wound round and round
            k.push((x, y, z), (j * 37, j * 50 + i * 20, j * 23))
            ring(k, 0, 0, 0, r * 1.005, .0026, KNIT.of(cols[i]).shade(1.15), 4, 18, fine=1)
            k.pop()
    for s in (-1, 1):
        k.tube([(s * .02, .19, .02), (s * .09, .295, .05 * s)], .0032, STEEL, 6)
        k.ball(.007, (s * .092, .297, .051 * s), PLASTIC.of("b8281c"), 7)
    k.sheet(.11, .15, lambda u, v: .245 - .05 * u * u - .035 * v * v, (.03, 0, .03), KNIT.of(cols[0]), nx=6, nz=6)


@f_("yoga_mat", 3)
def yoga_mat(k, n):
    m = Mat("foam", ("7a5a9a", "3f8a7a", "c86a5a")[n])
    pts = []
    turns = 4 if k.lod == 0 else 2
    q = 14 * turns
    for i in range(q + 1):
        a = TAU * turns * i / q
        r = .014 + .046 * i / q
        pts.append((C(a) * r, S(a) * r + .062))
    out = pts + [(x * 1.0 + C(TAU * turns * i / q) * -.006, y - S(TAU * turns * i / q) * .006) for i, (x, y) in reversed(list(enumerate(pts)))]
    k.push((0, 0, 0), (0, 90, 0))
    k.cut(out, .60, (0, 0, 0), m)
    k.pop()
    for x in (-.17, .17):
        ring_ = [(x, .062 + S(TAU * i / 16) * .0635, C(TAU * i / 16) * .0635) for i in range(16)]
        k.tube(ring_, .005, FABRIC.of("26282a"), 5, close=True, flat=.5)
    k.lathe([(0, 0), (.034, 0), (.036, .12), (.030, .145), (.017, .155), (.017, .175), (0, .175)], (.22, 0, .13), Mat("chrome", ("3a7ab0", "d8dadc", "e0b040")[n]), sides=16)


@f_("ashtray_stand", 2)
def ashtray_stand(k, n):
    """Nobody quit in here."""
    k.lathe([(0, 0), (.085, 0), (.088, .012), (.040, .022), (.012, .030), (.012, .24), (.030, .25), (.095, .262), (.100, .285), (.094, .287), (.085, .268), (0, .264)], (0, 0, 0), (BRASS, CHROME)[n], sides=26)
    k.cyl(.080, .006, (0, .268, 0), Mat("carpet", "6a6660"), sides=18, bevel=0)
    for i in range(7):
        a, r = i * 2.4, .02 + .045 * k.r.random()
        x, z = C(a) * r, S(a) * r
        k.tube([(x, .272, z), (x + C(a * 2) * .012, .283, z + S(a * 2) * .012)], .0038, PAPER, 6)
        k.cyl(.0040, .010, (x + C(a * 2) * .014, .285, z + S(a * 2) * .014), PAPER.of("c87a3c"), (30, a * 30, 30), 6, bevel=0, fine=1)


# ------------------------------------------------------------------------------------------------------------- next to the register
@f_("lucky_cat", 3)
def lucky_cat(k, n):
    """It waves at everybody. It means it."""
    m = Mat("ceramic", ("e8e4da", "d8a83c", "1f2024")[n])
    k.lathe([(0, 0), (.050, 0), (.056, .012), (.054, .060), (.042, .088), (0, .096)], (0, .008, 0), m, sides=20, squash=(1, .92))
    k.box((.115, .012, .100), (0, .006, 0), RED, bevel=.003)
    k.ball(.043, (0, .122, .004), m, 16, squash=(1.12, .92, .95))
    for s in (-1, 1):
        k.tube([(s * .026, .145, 0), (s * .034, .176, 0)], [.016, .002], m, 8)
        k.tube([(s * .027, .150, .006), (s * .033, .168, .004)], [.008, .001], PAINT.of("c87a7a"), 6, fine=1)
        k.tube([(s * .010, .128, .043), (s * .018, .133, .042), (s * .026, .128, .038)], .0018, BLACK if n < 2 else BRASS, 5)
        for q in (-1, 1):
            k.tube([(s * .020, .116 + q * .003, .042), (s * .045, .117 + q * .007, .034)], .0006, BLACK if n < 2 else BRASS, 3, fine=2, least=3)
        k.ball(.014, (s * .030, .014, .044), m, 10)
    k.ball(.004, (0, .118, .046), PAINT.of("c84a4a"), 7)
    k.tube(round_(0, .092, .002, .041, 16), .0050, RED, 6, close=True)
    k.ball(.0095, (0, .083, .043), BRASS, 10)
    k.tube([(.045, .075, .010), (.062, .115, .018), (.060, .160, .022)], [.015, .014, .013], m, 10)      # the arm that waves
    k.ball(.016, (.060, .172, .024), m, 10)
    k.tube([(-.040, .070, .025), (-.030, .050, .050), (-.012, .045, .055)], [.014, .013, .012], m, 9)
    k.cut([(C(TAU * i / 14) * .017, S(TAU * i / 14) * .024) for i in range(14)], .005, (.0, .042, .058), Mat("chrome", "d8a83c"), bevel=.001)


@f_("fishbowl", 3)
def fishbowl(k, n):
    """His name is Dennis."""
    k.lathe([(0, .002), (.050, .002), (.088, .040), (.098, .080), (.088, .125), (.066, .155), (.072, .165), (.069, .166), (.062, .155), (.084, .123), (.094, .080), (.084, .042), (0, .006)], (0, 0, 0), GLASS, sides=26)
    k.lathe([(0, .008), (.080, .038), (.092, .080), (.086, .118), (0, .118)], (0, 0, 0), Mat("chrome", "a8c8d0", glass=True), sides=20, fine=1)
    q = 60 if k.lod == 0 else 14
    for i in range(q):
        a, r = i * 2.4, .062 * math.sqrt(i / q)
        k.ball(.0065 if k.lod == 0 else .012, (C(a) * r, .012 + .15 * r + .005 * (i % 3), S(a) * r), Mat("ceramic", (("2d7fc0", "e8e4da"), ("d85a9a", "e8e4da"), ("8a8a82", "b8a888"))[n][i % 2]), 5)
    f = Mat("plastic", ("e8701c", "e8b82c", "b8281c")[n])
    for j, (x, y, z, t) in enumerate(((.015, .082, .02, 25), (-.03, .062, -.02, 200))[:1 + (n == 1)]):
        k.push((x, y, z), (0, t, 0))
        k.tube([(.030, 0, 0), (.020, .001, 0), (.004, .001, 0), (-.012, 0, 0)], [.004, .010, .011, .004], f, 10, flat=1.0)
        k.cut([(0, 0), (-.026, .017), (-.018, 0), (-.026, -.017)], .0014, (-.011, 0, 0), f.shade(1.2))
        k.cut([(.010, 0), (0, .012), (-.010, 0)], .0012, (.004, .009, 0), f.shade(1.2))
        for s in (-1, 1):
            k.ball(.0022, (.022, .003, s * .008), BLACK, 6)
        k.pop()
    for i in range(4):
        a = i * 1.7
        k.tube([(-.035 + .012 * C(a), .025, -.02 + .012 * S(a)), (-.040 + .02 * C(a), .065, -.022 + .016 * S(a)), (-.036 + .024 * C(a), .098 + .006 * i, -.02 + .02 * S(a))], [.003, .005, .001], LEAF.of("3f8a3c"), 5, flat=.3)


@f_("snow_globe", 3)
def snow_globe(k, n):
    """In here it snows. Out there it just rains."""
    k.lathe([(0, 0), (.046, 0), (.046, .008), (.038, .028), (.036, .030), (0, .030)], (0, 0, 0), (DARKWOOD, BLACK, RED)[n], sides=24)
    k.box((.044, .012, .002), (0, .014, .0425), BRASS, (-18, 0, 0), bevel=0, fine=1)
    k.lathe([(0, .031), (.036, .031), (.034, .036), (0, .038)], (0, 0, 0), Mat("ceramic", "eef0f0"), sides=18)
    if n == 0:                                                # the lighthouse
        k.cyl(.007, .036, (.004, .056, 0), WHITE, sides=12, r2=.005, bevel=0)
        for y in (.048, .060):
            k.cyl(.0068, .005, (.004, y, 0), RED, sides=12, bevel=0)
        k.cyl(.005, .006, (.004, .077, 0), glow("ffd060", 3), sides=10, bevel=0)
        k.lathe([(.007, 0), (0, .007)], (.004, .080, 0), RED, sides=10)
        k.box((.014, .010, .012), (-.012, .041, .004), WHITE, bevel=.001)
    elif n == 1:                                              # the ferry
        k.box((.040, .008, .014), (0, .042, 0), WHITE, bevel=.002)
        k.box((.028, .007, .011), (0, .049, 0), WHITE, bevel=.001)
        k.box((.012, .005, .009), (.002, .055, 0), PAINT.of("2f6a4a"), bevel=.001)
        k.cyl(.0025, .008, (-.006, .061, 0), BLACK, sides=8, bevel=0)
    else:                                                     # a tree, the smallest of them all
        for i in range(4):
            k.lathe([(.015 - .003 * i, 0), (0, .016)], (0, .040 + .009 * i, 0), LEAF.of("2f6a3c"), sides=9)
        k.ball(.003, (0, .084, 0), glow("ffd060", 3), 7)
    for i in range(16 if k.lod == 0 else 0):
        a, r = i * 2.4, .030 * k.r.random() ** .5
        k.ball(.0011, (C(a) * r, k.r.uniform(.045, .092), S(a) * r), Mat("ceramic", "f4f6f6"), 4, fine=1)
    k.lathe([(.033, .030), (.041, .050), (.042, .068), (.032, .092), (.016, .103), (0, .106)], (0, 0, 0), GLASS, sides=24)


@f_("flower_vase", 4)
def flower_vase(k, n):
    """Changed on Mondays."""
    v = (Mat("ceramic", "3a6a7a"), GLASS, Mat("ceramic", "e4dfd2"), Mat("ceramic", "a85a3a"))[n]
    k.lathe([(0, 0), (.030, 0), (.044, .040), (.042, .075), (.022, .110), (.026, .125), (.023, .125), (.019, .110), (0, .10)], (0, 0, 0), v, sides=20)
    cols = (("e8d050", "e8e4da"), ("c83a4a", "e08a9a"), ("8a6ab0", "e8e4da"), ("e07a2c", "d8b02c"))[n]
    q = 7 if k.lod < 2 else 4
    for i in range(q):
        a, r = i * 2.4, .018 + .055 * math.sqrt(i / q)
        x, y, z = C(a) * r, .25 - .5 * r + .012 * (i % 3), S(a) * r
        k.tube([(x * .1, .10, z * .1), (x * .5, .18, z * .5), (x, y, z)], .0020, LEAF.of("4a7a34"), 5)
        petals = (9, 6, 5)[k.lod]
        for j in range(petals):
            b = TAU * j / petals
            k.ball(.0125 if k.lod < 2 else .017, (x + C(b) * .015, y + .003, z + S(b) * .015), PAINT.of(cols[i % 2]), 6, squash=(1, .35, 1))
        k.ball(.0085, (x, y + .005, z), PAINT.of(("8a5a1c", "e8c040")[i % 2] if n != 0 else "8a5a1c"), 8)
        if i % 2:
            k.tube([(x * .4, .16, z * .4), (x * .4 + C(a + 1) * .03, .185, z * .4 + S(a + 1) * .03), (x * .4 + C(a + 1) * .055, .175, z * .4 + S(a + 1) * .055)], [.001, .010, .001], LEAF.of("5a8a3c"), 5, flat=.2)


@f_("card_holder", 3)
def card_holder(k, n):
    """Take one. Please, take several."""
    k.box((.100, .012, .048), (0, .006, 0), (GLASS, DARKWOOD, BLACK)[n], bevel=.002)
    k.box((.100, .040, .004), (0, .028, -.018), (GLASS, DARKWOOD, BLACK)[n], (-12, 0, 0), bevel=.001)
    k.box((.100, .016, .004), (0, .018, .020), (GLASS, DARKWOOD, BLACK)[n], (-12, 0, 0), bevel=.001)
    for i in range(12):
        k.box((.088, .050, .0008), (k.r.uniform(-.001, .001), .038, -.012 + i * .0018), PAPER.shade(1 - .06 * (i % 2)), (-12, 0, k.r.uniform(-1, 1)), bevel=0, fine=0 if i % 3 == 0 else 1)
    k.push((0, .038, .0095), (-12, 0, 0))
    k.box((.088, .050, .0008), (0, 0, 0), PAPER, bevel=0)
    k.text(("LINDQUIST", "HALBERD", "TERN & SONS")[n], .009, (0, .006, .0006), BLACK, font=HEAVY, depth=0, fine=0, res=1)
    k.box((.060, .0010, .0002), (0, 0, .0006), RED, bevel=0, fine=1)
    k.text("OPEN MOST DAYS", .0045, (0, -.010, .0006), BLACK, font=SANS, depth=0, fine=1, res=1)
    k.pop()


@f_("desk_lamp", 3)
def desk_lamp(k, n):
    """Green glass, brass chain, a very old moth."""
    if n == 2:
        k.lathe([(0, 0), (.065, 0), (.068, .010), (.050, .020), (0, .024)], (0, 0, 0), BLACK, sides=20)
        k.tube([(0, .02, 0), (-.05, .15, 0), (.05, .27, 0)], .006, CHROME, 7)
        k.ball(.011, (-.05, .15, 0), BLACK, 9)
        k.push((.075, .265, 0), (0, 0, 50))
        k.lathe([(.055, -.05), (.050, -.02), (.022, .030), (0, .034)], (0, 0, 0), RED, sides=18)
        k.ball(.022, (0, -.028, 0), glow("ffe0a8", 4), 10)
        k.pop()
        return
    k.lathe([(0, 0), (.075, 0), (.078, .010), (.060, .018), (.020, .026), (.009, .040), (.009, .20), (.014, .21), (0, .215)], (0, 0, 0), BRASS, sides=22)
    m = Mat("chrome", ("1f7a4a", "a86a2c")[n])
    k.loft([[(x, .215 + .045 * S(R(a)), .062 * C(R(a)) + .008) for a in (0, 30, 60, 90, 120, 150, 180)] + [(x, .211 + .041 * S(R(a)), .058 * C(R(a)) + .008) for a in (180, 150, 120, 90, 60, 30, 0)] for x in (-.115, .115)], m, angle=60)
    k.cyl(.012, .17, (0, .226, .008), glow("fff0c8", 4), (0, 0, 90), 10, bevel=0)
    for i in range(9):
        k.ball(.0018, (.05, .205 - i * .008, .045), BRASS, 5, fine=1)
    k.ball(.005, (.05, .130, .045), BRASS, 8)


@f_("counter_radio", 3)
def counter_radio(k, n):
    """AM 1090. Rain, then sports about rain."""
    m = (Mat("wood", "7a4a28"), PLASTIC.of("c83a2c"), PLASTIC.of("d8d0b8"))[n]
    k.box((.24, .14, .085), (0, .074, 0), m, bevel=.018)
    for s in (-1, 1):
        k.box((.03, .010, .06), (s * .085, .004, 0), RUBBER, bevel=.002)
    k.box((.115, .100, .004), (-.050, .076, .0425), Mat("fabric", "a8916a"), bevel=.002)
    for i in range(8):
        k.box((.110, .003, .004), (-.050, .036 + i * .0115, .0450), BRASS, bevel=0, fine=1)
    k.pane(.082, .040, (.062, .104, .0432), "radio_dial")
    for x in (.040, .084):
        k.cyl(.015, .016, (x, .052, .050), (BRASS, BLACK, BRASS)[n], (90, 0, 0), 16)
        k.box((.002, .010, .001), (x, .056, .0585), WHITE, bevel=0, fine=2)
    k.tube([(.09, .14, -.03), (.16, .29, -.04)], [.0025, .0014], CHROME, 6)
    k.tube([(-.07, .143, 0), (-.06, .160, 0), (.06, .160, 0), (.07, .143, 0)], .005, LEATHER.of("3a2010"), 7)


@f_("gumballs", 3)
def gumballs(k, n):
    """A quarter. It was a dime until 1981."""
    m = PAINT.of(("b8281c", "2d5fa0", "2f7a3c")[n])
    k.lathe([(0, 0), (.062, 0), (.064, .010), (.048, .022), (.044, .075), (.054, .095), (.056, .102), (0, .104)], (0, 0, 0), m, sides=22)
    k.lathe([(.050, .100), (.080, .135), (.088, .175), (.074, .215), (.048, .238), (0, .240)], (0, 0, 0), GLASS, sides=24)
    k.lathe([(.052, .236), (.054, .246), (.035, .262), (.012, .268), (.012, .276), (0, .280)], (0, 0, 0), m, sides=20)
    q = (90, 34, 14)[k.lod]
    r0 = (.0105, .015, .024)[k.lod]
    for i in range(q):
        t = i / q
        a = i * 2.4
        y = .115 + .085 * t
        r = max(0, .078 * math.sqrt(max(0, 1 - ((y - .165) / .062) ** 2)) - r0) * (1 if i % 3 else .6)
        k.ball(r0, (C(a) * r, y, S(a) * r), Mat("plastic", ("d8301c", "e8c02c", "2d7fc0", "f0ece0", "3fa04a", "e87a2c")[(i * 5) % 6]), 6)
    k.cyl(.020, .010, (0, .060, .046), CHROME, (90, 0, 0), 16)
    k.box((.008, .032, .010), (0, .060, .054), CHROME, bevel=.002)
    k.box((.030, .024, .016), (0, .028, .048), CHROME, bevel=.004)
    k.text("25¢", .012, (0, .082, .0515), WHITE, font=HEAVY, depth=0, fine=1, res=1)


# --------------------------------------------------------------------------------------------------------------- under the ceiling
@f_("disco_ball", 1)
def disco_ball(k, n):
    """One Saturday in 1979 it was the best place on the coast."""
    k.cyl(.05, .03, (0, -.015, 0), BLACK, sides=16)
    k.tube([(0, -.03, 0), (0, -.17, 0)], .003, CHROME, 5)
    r, rows = .19, (14, 9, 6)[k.lod]
    k.ball(r - .004, (0, -.36, 0), CAST, 14)
    for j in range(rows):
        a = math.pi * (j + .5) / rows
        q = max(int(rows * 2 * S(a)), 3)
        w = TAU * r * S(a) / q
        for i in range(q):
            b = 360 * (i + .5 * (j % 2)) / q
            k.push((0, -.36, 0), (0, b, 0))
            k.push((0, C(a) * r, S(a) * r), (-(90 - math.degrees(a)), 0, 0))
            k.box((w * .94, math.pi * r / rows * .94, .004), (0, 0, 0), Mat("chrome", ("e8ecef", "c8ccd2", "f4f0e4")[(i + j) % 3]), bevel=0)
            k.pop()
            k.pop()


@f_("canoe_up", 2)
def canoe_up(k, n):
    """The boat over the bar. Nobody remembers how."""
    c = PAINT.of(("a83a2c", "2f5a4a")[n])
    ribs = []
    for t in (-1, -.92, -.7, -.35, 0, .35, .7, .92, 1):
        w = .30 * (1 - abs(t) ** 2.6) + .004
        d = .20 * (1 - abs(t) ** 5 * .5)
        lift = .09 * abs(t) ** 3
        ribs.append([(-w, -.16 - lift * -1 - .0, t * 1.55), (-w * .92, -.16 - d * .55 + lift, t * 1.55), (-w * .5, -.16 - d * .95 + lift, t * 1.55), (0, -.16 - d + lift, t * 1.55), (w * .5, -.16 - d * .95 + lift, t * 1.55), (w * .92, -.16 - d * .55 + lift, t * 1.55), (w, -.16 + lift, t * 1.55)])
    k.loft([r_[::-1] for r_ in ribs], c, angle=70)
    for s in (0, 6):
        k.tube([(r_[s][0], r_[s][1], r_[s][2]) for r_ in ribs], .012, WOOD.of("a87440"), 7)
    for z in (-.75, 0, .75):
        k.box((.56, .020, .09), (0, -.165, z), WOOD.of("a87440"), bevel=.004)
    for z in (-.95, .95):
        for s in (-1, 1):
            k.tube([(s * .20, 0, z), (s * .25, -.15, z), (s * .20, -.32, z), (0, -.375, z)], .005, ROPE, 5)


@f_("plants_up", 3)
def plants_up(k, n):
    """Watered on the stairs, more or less."""
    for x, z, h in ((-.22, .1, .30), (.24, -.12, .22)):
        for i in range(3):
            a = TAU * i / 3
            k.tube([(x, 0, z), (x + C(a) * .105, -h, z + S(a) * .105), (x, -h - .17, z)], .003, ROPE, 5)
        k.ball(.012, (x, -.008, z), BRASS, 8)
        k.lathe([(0, 0), (.055, .004), (.095, .055), (.105, .11), (.098, .11), (0, .10)], (x, -h - .11, z), Mat("ceramic", ("b8683a", "e0dccf", "3a6a7a")[(n + (x > 0)) % 3]), sides=20)
        q = (16, 9, 6)[k.lod]
        for i in range(q):
            a = i * 2.4
            r = .10 + .05 * (i % 3)
            low = -h - .10 - .035 * (i % 5) - (.12 if n == 0 else 0)
            g = LEAF.of(("4a8a3c", "3a7a34", "6a9a4a")[(i + n) % 3])
            if n == 1:                                        # a fern
                k.tube([(x, -h, z), (x + C(a) * r * .8, -h + .06, z + S(a) * r * .8), (x + C(a) * r * 1.7, low + .05, z + S(a) * r * 1.7)], [.004, .022, .002], g, 5, flat=.15)
            else:
                pts = [(x + C(a) * .05, -h + .01, z + S(a) * .05), (x + C(a) * r, -h - .01, z + S(a) * r), (x + C(a) * r * 1.12, low, z + S(a) * r * 1.12)]
                k.tube(pts, .0018, g, 4, fine=1)
                for j in range(4 if k.lod == 0 else 2):
                    t = (j + 1) / (4 if k.lod == 0 else 2)
                    y = -h - .01 + (low + h + .01) * t
                    b = a + (j % 2 - .5) * 2
                    k.tube([(x + C(a) * r * 1.1, y, z + S(a) * r * 1.1), (x + C(a) * r * 1.1 + C(b) * .025, y + .006, z + S(a) * r * 1.1 + S(b) * .025), (x + C(a) * r * 1.1 + C(b) * .05, y - .012, z + S(a) * r * 1.1 + S(b) * .05)], [.001, .019, .001], g, 5, flat=.15)


@f_("exit_lamp", 2)
def exit_lamp(k, n):
    k.box((.07, .02, .07), (0, -.010, 0), PLASTIC.of("d8d8d0"), bevel=.003)
    k.tube([(0, -.02, 0), (0, -.09, 0)], .007, STEEL, 7)
    k.box((.34, .19, .045), (0, -.185, 0), PLASTIC.of(("d8d8d0", "26282a")[n]), bevel=.008)
    for s in (0, 180):
        k.push((0, -.185, 0), (0, s, 0))
        k.text("EXIT", .105, (0, 0, .0232), glow(("ff3a24", "38e068")[n], 2.6), font=HEAVY, depth=0, width=.27, fine=0, res=2)
        k.pop()


@f_("flags_string", 3)
def flags_string(k, n):
    """GRAND OPENING. It was, too."""
    cols = (("b8281c", "2d5fa0", "e0b020", "2f7a3c"), ("d85a9a", "3fa0b0", "e8c850", "8a5ab0"), ("b8281c", "e8e4da", "b8281c", "e8e4da"))[n]
    for z, off in ((-.35, 0), (.35, 1.3)):
        pts = [(-1.0 + 2.0 * i / 16, -.03 - .20 * (1 - (i / 8 - 1) ** 2), z) for i in range(17)]
        k.tube(pts, .0025, ROPE, 4)
        for i in range(14):
            x = -.90 + i * .138
            y = -.03 - .20 * (1 - (x / 1.0) ** 2)
            t = 8 * S(i * 1.7 + off)
            k.push((x, y, z), (t, 0, 0))
            k.cut([(-.055, 0), (0, -.15), (.055, 0)], .0016, (0, 0, 0), PLASTIC.of(cols[i % 4]))
            k.pop()


@f_("ceiling_net", 2)
def ceiling_net(k, n):
    """Glass floats, a crab, and dust from three owners."""
    q = (9, 6, 4)[k.lod]

    def y(u, v):
        return -.06 - .20 * (1 - u * u) * (1 - v * v) - .04 * S(u * 5 + v * 3)
    for i in range(q + 1):
        u = -1 + 2 * i / q
        k.tube([(u * .75, y(u, -1 + 2 * j / 8), (-1 + j / 4) * .95) for j in range(9)], .0032 * (1, 1.3, 2)[k.lod], ROPE.shade(.7), 4)
        k.tube([((-1 + j / 4) * .75, y(-1 + j / 4, u), u * .95) for j in range(9)], .0032 * (1, 1.3, 2)[k.lod], ROPE.shade(.7), 4)
    for i, (u, v, r) in enumerate(((-.3, .2, .075), (.15, -.1, .095), (.35, .4, .06), (-.1, -.5, .07))):
        k.ball(r, (u * .75, y(u, v) + r * .6, v * .95), Mat("chrome", ("3a9a8a", "2d7a5a", "6ab0c0", "b8783a")[(i + n) % 4]), 16)
        ring(k, u * .75, y(u, v) + r * .6, v * .95, r * 1.01, .003, ROPE, 4, 18, fine=1, plane="xz")
    k.push((.10, y(.1, .55) + .035, .50), (0, 40, 0))         # the crab
    m = PAINT.of("c8481c")
    k.ball(.065, (0, 0, 0), m, 12, squash=(1.25, .45, .85))
    for s in (-1, 1):
        for i in range(4):
            a = R(-30 + i * 28)
            k.tube([(s * .065, 0, -.02 + i * .012), (s * (.11 + .02 * C(a)), .03, S(a) * .06), (s * .155, -.03, S(a) * .10)], [.008, .007, .002], m, 5)
        k.tube([(s * .055, 0, .04), (s * .095, .015, .085), (s * .060, .012, .125)], [.012, .013, .010], m, 7)
        k.tube([(s * .060, .012, .115), (s * .040, .012, .150)], [.018, .003], m, 7, flat=.6)
        k.tube([(s * .070, .012, .115), (s * .068, .012, .152)], [.012, .002], m, 6, flat=.6, fine=1)
    k.pop()
