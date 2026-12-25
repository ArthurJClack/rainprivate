"""What the city puts on its curbs: carts that sell food, flowers and fruit, bins, a fire in a barrel, a dead TV.
The rows are in data/props.json already; the sizes are theirs. Front = +z here, `prop` turns it to where the game wants it."""
import math

from kit import CARD, CAST, CHROME, CONCRETE, FABRIC, GLASS, PAINT, PAPER, PLASTIC, RAW, RUBBER, RUST, STEEL, WOOD, ZINC, Mat, glow
from .food import food
from .guns import HOLE
from .outside import OLD, YELLOW
from .rough import WHITE, lay
from .shops import BLACK, RED
from .street import IRON, prop
from .tools import BRASS, HEAVY, SANS, TAU, rod

HAND = "C:/Windows/Fonts/segoeprb.ttf"
GREENS = ("3f7a34", "2f6a2c", "578a3c")


def cart_wheel(k, x, z, r, spokes=10):
    k.push((x, r, z), (0, 0, 90))
    if k.lod == 2:
        k.lathe([(0, -.014), (r, -.014), (r, .014), (0, .014)], (0, 0, 0), RUBBER, sides=26)
        k.pop()
        return
    k.lathe([(r * .86, -.020), (r, -.014), (r, .014), (r * .86, .020)], (0, 0, 0), RUBBER, sides=26)
    k.lathe([(r * .80, -.012), (r * .87, -.016), (r * .87, .016), (r * .80, .012)], (0, 0, 0), CHROME, sides=22)
    k.cyl(.030, .060, (0, 0, 0), CHROME, sides=12)
    for i in range(spokes):
        a = TAU * i / spokes
        rod(k, (0, .010 if i % 2 else -.010, 0), (math.cos(a) * r * .82, 0, math.sin(a) * r * .82), .0035, STEEL, 4, fine=0 if i % 2 else 1)
    k.pop()


def parasol(k, x, z, y0, y1, r, a, b, m=8, drop=.32):
    """A shade of m wedges in two colors, its rim at y1 - drop."""
    rod(k, (x, y0, z), (x, y1 + .02, z), .016, STEEL, 10)
    k.ball(.022, (x, y1 + .03, z), BRASS, 10)
    for i in range(m):
        c = a if i % 2 else b
        t0, t1 = TAU * i / m, TAU * (i + 1) / m
        p = [(x, y1, z)]
        for q in (.5, 1.0):
            for t in (t0, (t0 + t1) / 2, t1):
                rr = r * q * (1 if t != (t0 + t1) / 2 else .955)
                p.append((x + math.cos(t) * rr, y1 - drop * (q ** 1.5) + (.0 if t != (t0 + t1) / 2 else .012), z + math.sin(t) * rr))
        f = [(0, 2, 1), (0, 3, 2), (1, 2, 5, 4), (2, 3, 6, 5)]
        v = p + [(u, w - .004, q) for u, w, q in p]
        k.add(v, f + [tuple(j + 7 for j in reversed(q)) for q in f], c, angle=20)
        e = [(math.cos(t) * r, math.sin(t) * r) for t in (t0, (t0 + t1) / 2, t1)]
        e[1] = (e[1][0] * .955, e[1][1] * .955)
        v, f = [], []
        for j, (u, w) in enumerate(e):
            yy = y1 - drop + (.012 if j == 1 else 0)
            v += [(x + u, yy, z + w), (x + u, yy - (.10 if j == 1 else .07), z + w)]
        o = [(u * 1.0005, w, q * 1.0005) for u, w, q in v]
        k.add(v + o, [(0, 1, 3, 2), (2, 3, 5, 4), (8, 9, 7, 6), (10, 11, 9, 8)], c)
        rod(k, (x, y1 - .30, z), (x + math.cos(t0) * r * .55, y1 - drop * .43, z + math.sin(t0) * r * .55), .004, STEEL, 4, fine=1)


def tray(k, x, y, z, w, d, n=3):
    k.box((w, .012, d), (x, y + .006, z), STEEL, bevel=.002)
    for i in range(n):
        k.box((w / n - .02, .003, d - .04), (x - w / 2 + (i + .5) * w / n, y + .0135, z), HOLE, bevel=0)


def squeeze(k, x, y, z, c):
    k.lathe([(0, 0), (.030, 0), (.032, .008), (.032, .120), (.022, .140), (.014, .148), (.0035, .195), (0, .196)], (x, y, z), PLASTIC.of(c), sides=14)


def cart_body(k, c, trim, words, small, letters):
    """1.5 x .62, two wheels on the left, two legs on the right, a push bar at the right end."""
    k.box((1.5, .56, .62), (0, .62, 0), c, bevel=.014)
    k.box((1.53, .045, .65), (0, .365, 0), trim, bevel=.008)
    k.box((1.58, .035, .70), (0, .925, 0), STEEL.shade(1.1), bevel=.006)
    k.box((1.42, .40, .006), (0, .64, .312), trim, bevel=.002)
    k.box((1.38, .36, .006), (0, .64, .315), c, bevel=.002)
    if k.lod < 2:
        k.text(words, .125, (0, .675, .3195), letters, font=HEAVY, depth=.002 if k.lod == 0 else 0, width=1.25)
    else:
        k.box((1.0, .10, .004), (0, .675, .3195), letters, bevel=0)
    k.text(small, .042, (0, .535, .3195), letters, font=SANS, depth=0, fine=1, width=1.2)
    for s in (-1, 1):
        cart_wheel(k, -.79 + .03, s * .22, .19)
        rod(k, (.62, .02, s * .24), (.62, .36, s * .24), .018, STEEL, 9)
        k.lathe([(.030, 0), (.030, .014), (.016, .022)], (.62, 0, s * .24), RUBBER, sides=12)
        rod(k, (.74, .82, s * .22), (1.00, .88, s * .22), .012, CHROME, 8)
        k.box((.30, .30, .004), (-.36 if s < 0 else .36, .63, -.3125), c.shade(.85), bevel=.002)       # doors at the back
        k.box((.06, .014, .018), (-.36 if s < 0 else .36, .74, -.322), CHROME, bevel=.003, fine=1)
    rod(k, (-.84, .19, 0), (-.68, .19, 0), .012, STEEL, 7, fine=1)
    rod(k, (-.76, .19, -.22), (-.76, .19, .22), .014, STEEL, 8)
    rod(k, (1.00, .88, -.25), (1.00, .88, .25), .015, RUBBER, 10)
    k.lathe([(0, 0), (.10, 0), (.10, .30), (.07, .33), (0, .33)], (-.35, .06, -.05), ZINC, sides=16)        # the gas underneath


@prop("cart_dog", 1)
def cart_dog(k, n):
    """Hot dogs, 4 dollars, onions free."""
    cart_body(k, PAINT.of("b03028"), PAINT.of("e0b040"), "HARBOR DOGS", "$4  ONIONS FREE  NO OPINIONS ON KETCHUP", WHITE)
    parasol(k, -.10, -.20, .94, 2.42, .92, FABRIC.of("b8322a"), FABRIC.of("e8c040"))
    k.box((.52, .10, .42), (-.42, .992, .02), STEEL, bevel=.006)
    k.box((.46, .004, .36), (-.42, 1.043, .02), HOLE, bevel=0)
    if k.lod == 2:
        return
    for i in range(9):                                                        # rollers, sausages between them
        rod(k, (-.64, 1.048, -.13 + i * .038), (-.20, 1.048, -.13 + i * .038), .010, CHROME, 8, fine=0 if i % 2 == 0 else 1)
    for i in range(7):
        x = -.53 + (i % 3) * .115
        z = -.111 + (i // 3) * .076 + (.038 if i % 2 else 0)
        k.tube([(x - .062, 1.064, z), (x - .050, 1.066, z), (x + .050, 1.066, z), (x + .062, 1.064, z)], [.006, .012, .012, .006], PLASTIC.of(("a84a2a", "8a3420", "b85a34")[i % 3]), 8)
    k.box((.46, .15, .004), (-.42, 1.11, .222), GLASS, (-14, 0, 0), bevel=0)
    squeeze(k, .06, .943, .22, "b82a1e")
    squeeze(k, .15, .943, .22, "d8a81c")
    squeeze(k, .24, .943, .22, "3a7a3a")
    k.box((.30, .20, .24), (.52, 1.043, -.05), GLASS, bevel=0)                 # buns behind plastic
    for i in range(8):
        k.soft((.13, .055, .055), (.45 + (i % 2) * .14, .972 + (i // 4) * .056, -.10 + (i // 2 % 2) * .075), PAPER.of("d8a45a"), puff=.4, round_=.8, n=4)
    k.box((.16, .09, .10), (.42, .99, .24), WHITE, bevel=.004)                 # napkins
    k.box((.13, .012, .08), (.42, 1.04, .24), PAPER, bevel=.002)
    k.lathe([(0, 0), (.045, 0), (.052, .11), (.049, .112), (.042, .01), (0, .01)], (.62, .943, .24), GLASS, sides=16)     # tips
    for i in range(3):
        k.box((.05, .001, .022), (.62, .955 + i * .008, .24), PAPER.of("9ab088"), (12 * i, 50 * i, 8), bevel=0, fine=1)


@prop("cart_coffee", 1)
def cart_coffee(k, n):
    """An espresso machine that weighs more than the cart."""
    cart_body(k, PAINT.of("24483e"), PAINT.of("a88a5c"), "SECOND CUP", "ESPRESSO  DRIP  OAT IF YOU ASK NICELY", PAINT.of("ecdcb4"))
    parasol(k, -.10, -.20, .94, 2.42, .92, FABRIC.of("24483e"), FABRIC.of("e4d8bc"))
    k.box((.46, .30, .34), (-.45, 1.12, -.06), CHROME, bevel=.020)             # the machine
    k.box((.48, .05, .38), (-.45, 1.295, -.05), RED, bevel=.012)
    if k.lod == 2:
        return
    k.box((.46, .035, .16), (-.45, .962, .16), STEEL, bevel=.006)
    for i in range(7):
        k.box((.40, .003, .008), (-.45, .981, .10 + i * .020), HOLE, bevel=0, fine=1)
    for s in (-1, 1):
        x = -.45 + s * .11
        k.cyl(.034, .060, (x, 1.10, .135), CHROME, sides=16)
        k.lathe([(0, 0), (.022, 0), (.032, .012), (.032, .032), (0, .032)], (x, 1.045, .135), STEEL, sides=16)
        rod(k, (x, 1.060, .160), (x + s * .01, 1.050, .270), .011, BLACK, 9)
        k.lathe([(0, 0), (.024, 0), (.033, .070), (.030, .070), (.022, .006), (0, .006)], (x, .981, .135), WHITE, sides=16)
        k.tube([(-.45 + s * .205, 1.17, .10), (-.45 + s * .215, 1.14, .16), (-.45 + s * .212, 1.03, .175)], .005, CHROME, 7)
        k.ball(.016, (-.45 + s * .19, 1.21, .118), BLACK, 10)
    k.pane(.055, .055, (-.45, 1.22, .1125), "gas_dial")
    for i in range(6):                                                        # cups on top, upside down
        for q in range(1 + (i % 2)):
            k.lathe([(.034, 0), (.024, .070), (0, .071)], (-.60 + (i % 3) * .085, 1.321 + q * .018, -.11 + (i // 3) * .10), WHITE if i != 4 else PAINT.of("c85a3a"), sides=14)
    for i in range(2):                                                        # towers of paper cups
        for q in range(9 - i * 2):
            k.lathe([(.030, .0), (.043, .100), (.046, .104), (.041, .104)], (.12 + i * .12, .943 + q * .019, .10), PAPER.of("e8dfca"), sides=16, fine=0 if q in (0, 8 - i * 2) else 1)
    k.box((.34, .13, .28), (.52, 1.008, 0), WOOD.of("8a5a34"), bevel=.004)
    for i in range(5):                                                        # muffins, croissants
        x, z = .42 + (i % 3) * .10, -.07 + (i // 3) * .13
        if i % 2 == 0:
            k.lathe([(0, 0), (.026, 0), (.034, .040), (.044, .048), (.036, .070), (0, .082)], (x, 1.074, z), PAPER.of(("8a5a2a", "c89048", "5a3420")[i // 2]), sides=12)
        else:
            k.tube([(x - .05, 1.084, z + .025), (x - .03, 1.093, z), (x, 1.098, z - .010), (x + .03, 1.093, z), (x + .05, 1.084, z + .025)], [.006, .017, .022, .017, .006], PAPER.of("d09a50"), 8)
    k.box((.26, .20, .004), (.52, 1.02, .235), PAINT.of("22282a"), (-12, 0, 0), bevel=.002)
    for i, t in enumerate(("drip 2.50", "short 3", "tall 4", "advice 0")):
        k.text(t, .024, (.52, 1.088 - i * .042, .2505 - (i * -.009)), WHITE, (-12, 0, 0), font=HAND, depth=0, fine=1, res=1)


@prop("cart_taco", 1)
def cart_taco(k, n):
    """A griddle, three salsas, a lot of limes."""
    cart_body(k, PAINT.of("1f7a80"), PAINT.of("d86a2a"), "TACOS EL FARO", "FISH  CARNE  HONGOS  3 FOR $9", PAINT.of("f4e4b8"))
    parasol(k, -.10, -.20, .94, 2.42, .92, FABRIC.of("d86a2a"), FABRIC.of("1f7a80"))
    k.box((.62, .035, .50), (-.38, .960, .02), CAST, bevel=.006)
    for s in (-1, 1):
        k.box((.62, .035, .012), (-.38, .985, .02 + s * .25), STEEL, bevel=.002)
    if k.lod == 2:
        return
    for i in range(6):
        x, z = -.60 + (i % 3) * .12, -.09 + (i // 3) * .16
        k.lathe([(0, 0), (.052, .001), (.054, .003), (0, .006)], (x, .978, z), PAPER.of("e0b868"), sides=16)
    for i in range(26):                                                       # meat, chopped
        k.box((.018, .010, .014), (-.21 + k.r.uniform(-.05, .05), .983 + k.r.uniform(0, .010), k.r.uniform(-.13, .16)), PLASTIC.of(k.r.choice(("6a3018", "8a4420", "4a2212"))), (k.r.uniform(-30, 30), k.r.uniform(0, 90), 0), bevel=.002, fine=0 if i % 2 else 1)
    k.box((.10, .003, .085), (-.36, 1.000, .19), STEEL, (18, 0, 0), bevel=.001)
    rod(k, (-.36, 1.015, .23), (-.36, 1.050, .37), .010, WOOD.of("6a4428"), 8)
    for i, c in enumerate(("3a7a1c", "a8281a", "d8862a")):                    # salsas in steel wells with ladles
        x = .08 + i * .13
        k.lathe([(0, .008), (.050, .008), (.052, .075), (.060, .080), (.056, .084), (.050, .080)], (x, .943, .14), STEEL, sides=18)
        k.cyl(.0495, .003, (x, 1.005, .14), PLASTIC.of(c), sides=18, bevel=0)
        k.tube([(x, .985, .14), (x + .01, 1.05, .12), (x + .02, 1.11, .09), (x + .025, 1.115, .075)], .0035, CHROME, 5)
    for i in range(11):                                                       # limes
        k.ball(.021, (.14 + (i % 4) * .040 + (i // 4) * .018, .962 + (i // 8) * .022, -.10 + (i // 4 % 2) * .038), PLASTIC.of("6a9a2a" if i % 3 else "8ab03a"), 9, squash=(1.15, .95, 1))
    k.lathe([(0, 0), (.115, 0), (.120, .10), (.123, .105), (0, .106)], (.56, .943, -.06), RAW.of("c8a468"), sides=20)      # tortillas under a cloth
    k.sheet(.27, .27, lambda u, v: -.075 * max(abs(u), abs(v), .82) ** 6 + .010 * math.sin(u * 7) * math.sin(v * 6), (.56, 1.068, -.06), FABRIC.of("d8d0bc"), nx=8, nz=8)
    k.box((.20, .10, .12), (.56, .99, .21), WHITE, bevel=.004, fine=1)
    k.box((.17, .012, .09), (.56, 1.046, .21), PAPER, bevel=.002)


@prop("foodcart", 1)
def foodcart(k, n):
    """The bigger one, steel, with an umbrella: closed tonight or open, it smells the same."""
    k.box((1.5, .64, .75), (0, .66, 0), STEEL.shade(1.08), bevel=.012)
    k.box((1.55, .045, .85), (0, 1.0, 0), STEEL, bevel=.008)
    k.box((1.46, .22, .012), (0, .80, .380), RED, bevel=.003)
    k.text("MARLO'S HOT DOGS", .105, (0, .805, .3865), WHITE, font=HEAVY, depth=.002 if k.lod == 0 else 0, width=1.35, fine=2)
    for i in range(3):
        k.box((.44, .32, .008), (-.48 + i * .48, .50, .378), STEEL.shade(.93), bevel=.003)
        k.box((.12, .016, .020), (-.48 + i * .48, .63, .390), CHROME, bevel=.004, fine=1)
    for s in (-1, 1):
        cart_wheel(k, s * .60, .30, .25, 12)
        cart_wheel(k, s * .60, -.30, .25, 12) if s < 0 else rod(k, (.60, .0, -.30), (.60, .36, -.30), .020, STEEL, 9)
    parasol(k, 0, 0, 1.02, 2.42, 1.10, FABRIC.of("a82a20"), FABRIC.of("e0b838"), 8, .30)
    k.box((.50, .16, .35), (-.35, 1.10, 0), STEEL, bevel=.010)                 # wells with lids
    if k.lod == 2:
        return
    for s in (-1, 1):
        k.cut([(-.10, 0), (.10, 0), (.085, .045), (-.085, .045)], .30, (-.35 + s * .115, 1.182, 0), STEEL.shade(1.1), bevel=.006)
        k.tube([(-.35 + s * .115, 1.225, -.04), (-.35 + s * .115, 1.255, -.03), (-.35 + s * .115, 1.255, .03), (-.35 + s * .115, 1.225, .04)], .006, BLACK, 7)
    squeeze(k, .35, 1.023, .20, "b82a1e")
    squeeze(k, .50, 1.023, .20, "d8a81c")
    for i in range(5):                                                        # chips on clips, cans in a row
        k.lathe([(0, 0), (.026, 0), (.033, .010), (.033, .108), (.027, .120), (0, .118)], (.20 + i * .085, 1.023, -.24), PAINT.of(("b82a28", "2a7a3a", "d8862a", "b82a28", "3a4a9a")[i]), sides=14)
    k.box((.34, .40, .010), (.52, .50, -.380), WHITE, bevel=.003, fine=1)
    k.box((.20, .10, .12), (.16, 1.073, .10), WHITE, bevel=.005)
    k.box((.16, .012, .09), (.16, 1.128, .10), PAPER, bevel=.002)
    k.box((.36, .26, .004), (.50, 1.36, .36), PAINT.of("22282a"), bevel=.002)
    rod(k, (.50, 1.02, .345), (.50, 1.24, .355), .006, STEEL, 6)
    for i, t in enumerate(("DOG  4", "DOUBLE  6", "SODA  2")):
        k.text(t, .040, (.50, 1.435 - i * .072, .3625), WHITE, font=HAND, depth=0, fine=1, res=1)


# --------------------------------------------------------------------------------------------------- what grows, on a stand
def bunch(k, x, y, z, c, kind, many=8):
    if k.lod == 2:
        k.lathe([(.05, -.02), (.13, .10), (.09, .20), (0, .22)], (x, y, z), PAPER.of(c).shade(.8), sides=8, least=5)
        return
    if k.lod == 1:                                                 # from over there: green, with color on top
        k.lathe([(.05, -.02), (.12, .08), (.10, .12)], (x, y, z), PAINT.of(GREENS[1]), sides=6)
        k.lathe([(.10, .12), (.115, .15), (.07, .20), (0, .21)], (x, y, z), PAPER.of(c).shade(.85), sides=6)
    for i in range(many if k.lod == 0 else 4):
        a = i * 2.4 * (1 if k.lod == 0 else 1.6)
        r = .018 + .088 * math.sqrt(i / many)
        px, pz = x + math.cos(a) * r, z + math.sin(a) * r
        h = y + .19 - r * .7 + k.r.uniform(-.015, .015)
        k.tube([(x + math.cos(a) * r * .3, y - .02, z + math.sin(a) * r * .3), (px, h, pz)], .0028, PAINT.of(GREENS[i % 3]), 4, fine=1)
        col = PAPER.of(c).shade(k.r.uniform(.82, 1.12))
        if kind == 0:                                              # roses
            k.lathe([(0, -.016), (.014, -.010), (.021, .006), (.017, .017), (.008, .013), (0, .018)], (px, h, pz), col, sides=6)
        elif kind == 1:                                            # daisies
            k.lathe([(0, .002), (.028, .006), (.029, .003), (0, -.004)], (px, h, pz), col, (k.r.uniform(-25, 25), 0, k.r.uniform(-25, 25)), sides=10)
            k.ball(.009, (px, h + .005, pz), PAPER.of("d8a020"), 7, squash=(1, .6, 1))
        elif kind == 2:                                            # tulips
            k.lathe([(0, -.018), (.013, -.012), (.018, .006), (.013, .028), (.009, .026)], (px, h, pz), col, sides=6)
        else:                                                      # sprays
            for q in range(3):
                k.ball(.011, (px + k.r.uniform(-.018, .018), h - q * .022, pz + k.r.uniform(-.018, .018)), col, 6, fine=0 if q == 0 else 1)
    for i in range(6 if k.lod == 0 else 3):
        a = TAU * i / (6 if k.lod == 0 else 3) + .3
        k.tube([(x + math.cos(a) * .05, y, z + math.sin(a) * .05), (x + math.cos(a) * .10, y + .07, z + math.sin(a) * .10), (x + math.cos(a) * .135, y + .06, z + math.sin(a) * .135)], [.008, .020, .002], PAINT.of(GREENS[i % 3]), 5, flat=.15)


@prop("flowers", 1)
def flowers(k, n):
    """Two steps of buckets; half of them are for apologies."""
    w = RAW.of("a87a4c")
    for y, z in ((.35, .15), (.70, -.18)):
        for q in range(3):
            k.box((1.50, .024, .125), (0, y, z - .135 + q * .135), w.shade(.9 + q * .08), bevel=.003)
        k.box((1.50, .055, .020), (0, y - .035, z + .195), w.shade(.85), bevel=.003)
    for s in (-1, 1):
        k.box((.045, .70, .045), (s * .72, .35, -.33), w.shade(.8), bevel=.004)
        k.box((.045, .70, .045), (s * .72, .35, -.02), w.shade(.8), bevel=.004)
        k.box((.045, .36, .045), (s * .72, .18, .32), w.shade(.8), bevel=.004)
        k.box((.030, .045, .68), (s * .72, .30, 0), w.shade(.8), bevel=.003, fine=1)
    cs = (("b01828", 0), ("e0b020", 1), ("e8e6e0", 1), ("7a3a9a", 3), ("d87a8a", 2), ("d85a1c", 2), ("3a4ac0", 3), ("c02a6a", 0))
    for i in range(8):
        x, y, z = -.525 + (i % 4) * .35, (.365, .715)[i // 4], (.15, -.18)[i // 4]
        k.lathe([(0, .004), (.090, .0), (.115, .205), (.120, .210), (.112, .212), (.090, .02), (0, .02)], (x, y, z), ZINC if i % 3 else BLACK, sides=14)
        k.cyl(.104, .003, (x, y + .16, z), GLASS.of("6a8a8a"), sides=14, bevel=0, fine=1)
        bunch(k, x, y + .16, z, *cs[i])
        if i % 2 == 0:
            k.box((.085, .060, .003), (x, y + .10, z + .112), WHITE, (-6, 0, 0), bevel=0)
            k.text("$%d" % (6 + i), .034, (x, y + .10, z + .1145), BLACK, (-6, 0, 0), font=HAND, depth=0, fine=1, res=1)
    k.box((.80, .14, .012), (0, .20, .350), PAINT.of("24483e"), bevel=.003)
    k.text("SAY SORRY WITH THESE", .048, (0, .20, .3575), WHITE, font=HAND, depth=0, res=1, width=.74, fine=2)


@prop("produce", 1)
def produce(k, n):
    """Crates on a slope, prices on cardboard."""
    w = RAW.of("a87a4c")
    for x in (-.70, .70):
        k.box((.07, .56, .07), (x, .28, .28), w.shade(.8), bevel=.005)
        k.box((.07, .78, .07), (x, .39, -.30), w.shade(.8), bevel=.005)
        k.box((.030, .06, .62), (x, .22, 0), w.shade(.75), bevel=.003)
    k.push((0, .64, 0), (14.3, 0, 0))
    for q in range(5):
        k.box((1.60, .026, .150), (0, 0, -.32 + q * .16), w.shade(k.r.uniform(.85, 1.1)), bevel=.003)
    kinds = (("b8281c", .036, "ball"), ("d87a1c", .037, "ball"), ("7aa02c", .034, "ball"), ("e0c030", .030, "long"), ("5a1a3a", .026, "ball"), ("3a7a2a", .050, "leaf"), ("c84a24", .035, "ball"), ("8a7a34", .036, "pear"))
    prices = ("APPLES 1.99", "ORANGES 2", "PEARS??", "LEMONS 3/$1", "PLUMS 2.50", "KALE. SORRY.", "PEACHES 3", "PEARS 1.50")
    for i, (c, r, kind) in enumerate(kinds):
        x, z = -.585 + (i % 4) * .39, (.185, -.195)[i // 4]
        k.box((.360, .012, .320), (x, .022, z), w.shade(.7), bevel=.001)
        for s in (-1, 1):
            for y in (.052, .105):
                k.box((.360, .042, .010), (x, y, z + s * .160), RAW.of("c8a468").shade(k.r.uniform(.9, 1.1)), bevel=.002)
                k.box((.010, .042, .320), (x + s * .180, y, z), RAW.of("c8a468").shade(k.r.uniform(.9, 1.1)), bevel=.002, fine=2 if y > .1 else 1)
        if k.lod == 2:
            k.box((.34, .02, .30), (x, .110, z), PLASTIC.of(c), bevel=0)
            continue
        nx, nz = int(.33 / (r * 2)), int(.29 / (r * 2))
        if k.lod == 1 or r < .03:
            nx, nz, r = min(nx, 4), min(nz, 3), max(r, .036)
        for a in range(nx):
            for b in range(nz):
                px = x - .165 + r + a * (.33 - 2 * r) / max(nx - 1, 1)
                pz = z - .145 + r + b * (.29 - 2 * r) / max(nz - 1, 1)
                y = .100 + k.r.uniform(-.006, .012)
                m = PLASTIC.of(c).shade(k.r.uniform(.80, 1.15))
                q = 8 if k.lod == 0 else 5
                if kind == "leaf":
                    for j in range(4):
                        t = TAU * j / 4 + a + b
                        k.tube([(px, y - .01, pz), (px + math.cos(t) * r * .6, y + .035, pz + math.sin(t) * r * .6), (px + math.cos(t) * r * 1.2, y + .030, pz + math.sin(t) * r * 1.2)], [.006, .030, .006], m.shade(k.r.uniform(.8, 1.2)), 5, flat=.2, fine=0 if j % 2 else 1)
                elif kind == "pear":
                    k.lathe([(0, -r), (r * .8, -r * .7), (r, -.1 * r), (r * .6, r * .8), (r * .3, r * 1.4), (0, r * 1.5)], (px, y, pz), m, (k.r.uniform(-40, 40), 0, k.r.uniform(-40, 40)), sides=q)
                else:
                    k.ball(r, (px, y, pz), m, q, squash=(1, .92, 1) if kind == "ball" else (1.35, .95, .95))
        k.box((.150, .085, .004), (x + .06, .170, z + .166), CARD.of("c8a878"), (-6, 0, k.r.uniform(-4, 4)), bevel=0)
        k.text(prices[i], .020, (x + .06, .172, z + .170), BLACK, (-6, 0, 0), font=HAND, depth=0, fine=1, res=1, width=.135)
    k.pop()


@prop("umbrella", 2)
def umbrella(k, n):
    """Over a table outside, in a city where it does something else than intended."""
    k.lathe([(0, 0), (.25, 0), (.25, .05), (.22, .09), (.05, .10), (.045, .22), (.030, .225)], (0, 0, 0), CONCRETE, sides=24)
    rod(k, (0, .10, 0), (0, 2.50, 0), .025, WOOD.of("8a5a34"), 12)
    k.cyl(.034, .05, (0, .20, 0), STEEL, sides=12, fine=1)
    a, b = ((FABRIC.of("a02c24"), FABRIC.of("e0d8c4")), (FABRIC.of("24483e"), FABRIC.of("24483e").shade(1.15)))[n]
    parasol(k, 0, 0, 2.0, 2.52, 1.08, a, b, 8, .34)
    k.tube([(.02, 1.55, .03), (.05, 1.40, .05), (.03, 1.20, .035)], .004, FABRIC.of("d8d4c8"), 5, fine=1)


# --------------------------------------------------------------------------------------------------------- roads being dug
@prop("worklight", 1)
def worklight(k, n):
    """Two floods on a tripod."""
    for i in range(3):
        a = TAU * i / 3 + .5
        c, s = math.cos(a), math.sin(a)
        k.tube([(0, .62, 0), (c * .34, .02, s * .34)], .012, YELLOW, 8)
        k.ball(.020, (c * .34, .018, s * .34), RUBBER, 8)
        rod(k, (0, .22, 0), (c * .20, .275, s * .20), .008, YELLOW.shade(.8), 6, fine=1)
    rod(k, (0, .18, 0), (0, 1.05, 0), .019, YELLOW, 10)
    rod(k, (0, 1.05, 0), (0, 1.66, 0), .014, CHROME, 10)
    k.cyl(.026, .05, (0, 1.05, 0), BLACK, sides=10)
    k.box((.72, .035, .035), (0, 1.66, 0), YELLOW, bevel=.004)
    for s in (-1, 1):
        k.push((s * .175, 1.77, .02), (6, s * 5, 0))
        k.box((.30, .22, .09), (0, 0, 0), YELLOW, bevel=.012)
        k.box((.27, .19, .004), (0, 0, .0455), glow("fff0c4", 5), bevel=0)
        for q in range(7):
            k.box((.27, .005, .006), (0, -.08 + q * .027, .056), BLACK, bevel=0, fine=1)
        for q in range(8):
            k.box((.006, .18, .035), (-.12 + q * .034, 0, -.058), BLACK, bevel=.001, fine=1)
        k.pop()
        k.tube([(s * .175, 1.70, -.05), (s * .12, 1.55, -.05), (0, 1.40, -.03)], .005, BLACK, 5, fine=1)
    k.tube([(0, 1.40, -.03), (.03, .80, -.03), (.02, .20, -.04), (.12, .012, -.14), (.30, .010, -.10)], .006, Mat("rubber", "d86a1c"), 6)


@prop("drum", 2)
def drum(k, n):
    """A traffic drum, and one that has met traffic."""
    if n:
        k.push((0, 0, 0), (0, 0, 5))
    o = PLASTIC.of("e0581c")
    k.lathe([(0, .0), (.285, 0), (.290, .010), (.285, .055), (.240, .070)], (0, 0, 0), RUBBER, sides=8 if k.lod else 26)
    prof = [(.235, .06), (.232, .20), (.224, .205), (.222, .39), (.214, .395), (.212, .58), (.204, .585), (.202, .77), (.194, .775), (.190, .93), (.175, .955), (0, .960)]
    dent = 1 if n == 0 else .90
    k.lathe(prof, (0, 0, 0), o, sides=26, squash=(1, dent))
    for i in range(2):
        y = .225 + i * .38
        r = .2235 - i * .019
        k.lathe([(r + .0015, y), (r, y + .145)], (0, 0, 0), PAINT.of("ecebe4"), sides=26, squash=(1, dent))
    k.tube([(-.10, .955, 0), (-.09, 1.005, 0), (.09, 1.005, 0), (.10, .955, 0)], .016, o, 8, flat=.8)
    if n == 0:
        k.box((.09, .12, .05), (.0, 1.05, 0), YELLOW, bevel=.008)
        k.lathe([(.040, -.012), (.042, 0), (.030, .012), (0, .016)], (0, 1.10, .030), glow("ff9a20", 3), (90, 0, 0), sides=16)
    else:
        k.pane(.24, .18, (0, .32, .219), "sticker_2", (0, 0, 12), fine=1)
        k.pop()


@prop("cinder", 1)
def cinder(k, n):
    """Four blocks, or a front axle's place to be."""
    def block(x, y, z, t, s):
        m = CONCRETE.of("b0aca2").shade(s)
        k.push((x, y, z), (0, t, 0))
        for q in (-1, 1):
            k.box((.39, .19, .032), (0, .095, q * .079), m, bevel=.004)
            k.box((.034, .19, .13), (q * .178, .095, 0), m, bevel=.003)
        k.box((.036, .19, .13), (0, .095, 0), m, bevel=.003)
        k.pop()
    block(0, 0, -.11, 1, 1.0)
    block(.02, 0, .11, -2, .92)
    block(-.085, .192, 0, 88, 1.06)
    block(.13, .192, .02, 93, .96)


@prop("sandpile", 1)
def sandpile(k, n):
    """Sand, a shovel in it, and a cat's opinion of it."""
    w, d, h = 1.85, 1.45, .66
    def hill(u, v):
        x, z = u, v
        m = max(abs(x), abs(z))                                               # a round heap out of a square net
        far = math.hypot(x, z) or 1.0
        q = max(1 - m, 0)
        x, z = x * m / far, z * m / far
        edge = 1 + .07 * math.sin(math.atan2(z, x) * 5 + 1) * m
        return x * w / 2 * edge, h * (q ** 1.12) * (1 + .10 * math.sin(x * 7 + z * 3)) + .018 * math.sin(x * 23) * math.sin(z * 19) * (q > .05) + .002, z * d / 2 * edge
    k.sheet(w, d, hill, (0, 0, 0), Mat("concrete", "c0a270"), nx=26, nz=22, both=False)
    for i in range(26):
        a, r = k.r.uniform(0, TAU), k.r.uniform(.75, 1.05)
        k.ball(k.r.uniform(.008, .020), (math.cos(a) * r * w / 2, .006, math.sin(a) * r * d / 2), Mat("concrete", "a88a5c"), 5, squash=(1, .6, 1), fine=1)
    k.push((.40, .42, -.10), (-17, 0, 6))
    rod(k, (0, -.10, 0), (0, .86, 0), .016, WOOD.of("a87a48"), 10)
    k.tube([(-.055, .98, 0), (-.05, .93, 0), (0, .85, 0), (.05, .93, 0), (.055, .98, 0)], .010, BLACK, 7)
    rod(k, (-.06, .98, 0), (.06, .98, 0), .013, BLACK, 8)
    k.box((.21, .20, .006), (0, -.12, 0), STEEL, bevel=.002)
    k.pop()


# ------------------------------------------------------------------------------------------------------- left at the curb
@prop("oldtv", 2)
def oldtv(k, n):
    """It worked when somebody carried it down here. FREE."""
    k.box((.72, .54, .10), (0, .285, .17), WOOD.of("4a3020") if n == 0 else PLASTIC.of("26282a"), bevel=.010)
    k.box((.70, .52, .22), (0, .285, .02), PLASTIC.of("222426"), bevel=.012)
    k.box((.48, .36, .18), (0, .27, -.16), PLASTIC.of("1c1e20"), bevel=.030, taper=(0, 0))
    k.box((.55, .44, .012), (-.055, .295, .220), BLACK, bevel=.020)
    k.cut(k.rounded(.49, .38, .05), .014, (-.055, .295, .226), Mat("chrome", "1a2422"), bevel=.006)
    k.box((.105, .44, .008), (.285, .295, .222), STEEL.shade(.7), bevel=.003)
    for i, y in enumerate((.44, .35)):
        k.lathe([(.034, 0), (.032, .018), (.012, .022), (0, .022)], (.285, y, .226), BLACK, (90, 0, 0), sides=18)
        k.box((.006, .050, .010), (.285, y, .250), CHROME, (0, 0, 25 + i * 50), bevel=.001, fine=1)
    for i in range(7):
        k.box((.075, .006, .003), (.285, .26 - i * .016, .2265), HOLE, bevel=0, fine=1)
    k.text("CASCADIA 25", .014, (.285, .115, .2265), CHROME, font=SANS, depth=0, fine=1)
    for x in (-.28, .28):
        k.box((.06, .018, .30), (x, .009, .03), BLACK, bevel=.002)
    for s in (-1, 1):                                                        # the ears
        k.tube([(s * .02, .56, 0), (s * (.24 if s > 0 else .13), .90, -.05)], [.004, .002], CHROME, 5)
    k.lathe([(0, 0), (.05, 0), (.045, .02), (.02, .032), (0, .034)], (0, .553, 0), BLACK, sides=14)
    if n == 0:
        k.box((.22, .15, .002), (-.07, .36, .2345), PAPER.of("f0ead4"), (0, 0, -5), bevel=0)
        k.text("FREE", .062, (-.07, .375, .2362), RED, (0, 0, -5), font=HAND, depth=0, res=1)
        k.text("works?", .026, (-.068, .315, .2362), BLACK, (0, 0, -5), font=HAND, depth=0, fine=1, res=1)
    else:                                                                   # somebody checked with a brick
        k.cut([(-.10, -.02), (-.04, .07), (.03, .05), (.09, .09), (.08, -.02), (.02, -.09), (-.06, -.07)], .004, (-.09, .30, .2325), HOLE, bevel=0)
        for i in range(9):
            a = TAU * i / 9 + .2
            k.tube([(-.09 + math.cos(a) * .08, .30 + math.sin(a) * .07, .2340), (-.09 + math.cos(a + .2) * .17, .30 + math.sin(a + .2) * .13, .2340)], [.0016, .0004], WHITE, 4, fine=0 if i % 2 else 1)


@prop("milkcrate", 3)
def milkcrate(k, n):
    """Property of a dairy that has been asking since 1994."""
    m = PLASTIC.of(("24408a", "b8322a", "e8e4da")[n])
    w, h, t = .335, .275, .010
    for s in (-1, 1):
        for ax in (0, 1):
            k.push((0, 0, 0), (0, 90 * ax, 0))
            z = s * (w / 2 - t / 2)
            for y, hh in ((.014, .028), (.105, .012), (.170, .012), (h - .022, .044)):
                k.box((w, hh, t), (0, y, z), m, bevel=.002)
            for i in range(7):
                x = -w / 2 + .006 + i * (w - .012) / 6
                k.box((.012 if 0 < i < 6 else .022, h, t), (x, h / 2, z), m, bevel=.002, fine=0 if i % 3 == 0 else 1)
            for i in range(3):
                k.box((.10, .010, t * .8), (-.10 + i * .10, .138, z), m, (0, 0, 52 if i % 2 else -52), bevel=0, fine=2)
            k.box((.115, .045, t * 1.05), (0, h - .056, z), m, bevel=.002)
            k.box((.095, .024, t * 1.15), (0, h - .056, z), HOLE, bevel=0)
            k.pop()
    for i in range(6):
        k.box((w - .02, .006, .010), (0, .008, -.135 + i * .054), m, bevel=0)
        k.box((.010, .006, w - .02), (-.135 + i * .054, .008, 0), m, bevel=0)
    k.text("PROPERTY OF WETZEL DAIRY", .012, (0, h - .020, w / 2 + .001), WHITE if n < 2 else BLACK, font=HEAVY, depth=0, fine=1, res=1)


@prop("cardbed", 1)
def cardbed(k, n):
    """Somebody sleeps here."""
    for i in range(3):
        k.box((.86 + i * .03, .006, 1.20 if i else 1.86), ((i - 1) * .02, .004 + i * .006, (0, .30, -.34)[i]), CARD.shade(1.05 - i * .08), (0, (0, 3, -4)[i], 0), bevel=0)
    k.text("THIS SIDE UP", .060, (.18, .0245, .66), HOLE, (-90, 3, 0), font=HEAVY, depth=0, fine=1, res=1)
    k.soft((.68, .10, 1.36), (.02, .075, .12), FABRIC.of("35402f"), puff=.30, round_=.5, rough=.016, n=10, wave=1.2)
    k.soft((.50, .11, .28), (-.02, .080, -.70), FABRIC.of("8a867c"), puff=.45, round_=.7, rough=.010, n=7, wave=1.5)
    lay(k, .72, .56, .035, FABRIC.of("7a3a30"), (.0, .118, .02), 4)
    k.lathe([(0, 0), (.034, 0), (.040, .098), (.043, .100), (.037, .098), (.032, .008), (0, .008)], (.36, .012, -.66), PAPER.of("e8e4da"), sides=14)
    k.box((.13, .022, .19), (-.35, .024, -.56), PAPER.of("2a4a6a"), (0, 18, 0), bevel=.002)
    k.box((.125, .016, .185), (-.352, .0235, -.558), PAPER, (0, 18, 0), bevel=0)
    for s in (-1, 1):                                                        # shoes, side by side, always
        k.push((.33 + s * .05, .010, .80), (0, 176 + s * 3, 0))
        k.loft([[(math.cos(a) * w, y, z + math.sin(a) * l) for a in [TAU * i / 12 for i in range(12)]] for y, w, l, z in ((0, .040, .135, 0), (.024, .040, .136, 0), (.055, .034, .115, -.01), (.09, .029, .062, -.060))], PAINT.of("3a3630"))
        k.pop()


@prop("firebarrel", 1)
def firebarrel(k, n):
    """Company, mostly."""
    m = RUST.of("6a3e28")
    k.lathe([(0, .012), (.275, .012), (.285, 0), (.290, .010), (.280, .022), (.280, .285), (.290, .295), (.290, .305), (.280, .315), (.280, .585), (.290, .595), (.290, .605), (.280, .615), (.280, .862), (.290, .872), (.284, .882), (.272, .872), (.268, .55), (0, .55)], (0, 0, 0), m, sides=28)
    for r in range(3):
        for i in range(9):
            a = TAU * (i + r * .5) / 9
            y = .13 + r * .28
            c, s = math.cos(a), math.sin(a)
            k.push((c * .2805, y, s * .2805), (0, 90 - math.degrees(a), 0))
            k.lathe([(0, .002), (.022, .001)], (0, 0, 0), HOLE, (90, 0, 0), sides=6)
            k.lathe([(0, .0025), (.016, .0025)], (0, 0, 0), glow("ff5a14", 3.0 if r == 1 else 1.6), (90, 0, 0), sides=8)
            k.pop()
    k.lathe([(0, .74), (.10, .75), (.20, .725), (.268, .70)], (0, 0, 0), glow("ff4a0a", 2.2), sides=16)
    for i in range(13):                                                       # planks and a chair leg, burning
        a = k.r.uniform(0, TAU)
        c, s = math.cos(a), math.sin(a)
        up = .92 + k.r.uniform(-.06, .16)
        k.tube([(-c * .12, .70, -s * .12), (c * .20, up, s * .20)], .018 if i % 3 else .026, RAW.of("2a211a"), 5, fine=0 if i < 8 else 1)
        k.tube([(c * .10, .79 + (up - .88) * .4, s * .10), (c * .15, .83 + (up - .88) * .7, s * .15)], .0215 if i % 3 else .029, glow("ff6a18", 2.0), 5, fine=1)
    for i in range(9):                                                        # flames
        a = TAU * i / 9 + k.r.uniform(-.2, .2)
        r = k.r.uniform(.02, .16)
        x, z = math.cos(a) * r, math.sin(a) * r
        h = k.r.uniform(.20, .40) * (1.15 - r * 3)
        w = k.r.uniform(.030, .050)
        k.tube([(x, .74, z), (x + .012, .74 + h * .35, z + .008), (x - .014, .74 + h * .70, z), (x + .006, .74 + h, z + .010)], [w, w * .95, w * .5, .002], glow(("ffb040", "ff8420", "ffd070")[i % 3], 5), 6)


def wheelie(k, c, words, small):
    k.push((0, 0, 0))
    k.box((.50, .90, .54), (0, .555, .01), c, bevel=.020, taper=(-.16, -.14))
    k.box((.57, .050, .62), (0, 1.000, .0), c.shade(.9), bevel=.012)
    k.box((.585, .030, .66), (0, 1.050, .015), c.shade(.85), (3, 0, 0), bevel=.014)
    k.box((.44, .020, .50), (0, 1.072, .010), c.shade(.92), (3, 0, 0), bevel=.010)
    rod(k, (-.25, 1.00, -.355), (.25, 1.00, -.355), .017, c.shade(.8), 10)
    for s in (-1, 1):
        k.box((.030, .045, .10), (s * .22, 1.00, -.315), c.shade(.8), bevel=.006)
        k.push((s * .245, .10, -.24), (0, 0, 90))
        k.lathe([(0, -.028), (.070, -.028), (.078, -.022), (.100, -.024), (.100, .024), (.078, .022), (.070, .028), (0, .028)], (0, 0, 0), RUBBER, sides=20)
        k.pop()
        k.box((.020, .72, .020), (s * .10, .56, .292), c.shade(.92), bevel=.004, fine=1)
    rod(k, (-.24, .10, -.24), (.24, .10, -.24), .010, STEEL, 7)
    k.box((.42, .10, .05), (0, .16, .225), c.shade(.85), bevel=.012)
    k.box((.30, .20, .003), (0, .70, .3005), WHITE, (2, 0, 0), bevel=.001)
    k.text(words, .034, (0, .745, .3045), c, (2, 0, 0), font=HEAVY, depth=0, fine=1, width=.27)
    k.text(small, .017, (0, .690, .3030), c, (2, 0, 0), font=SANS, depth=0, fine=1, width=.27)
    k.text("PORT HALLOWAY UTILITIES", .012, (0, .635, .3010), BLACK, (2, 0, 0), font=SANS, depth=0, fine=2, res=1)
    k.pop()


@prop("wheelie_blue", 2)
def wheelie_blue(k, n):
    c = PLASTIC.of("2a5a9a")
    wheelie(k, c, "RECYCLING", "no pizza boxes. we check.")
    k.text(("1418", "22 B")[n], .075, (0, .42, .287), WHITE, (4, 0, 0), font=HAND, depth=0, res=1)
    if n:                                                                    # it is not shut
        k.box((.30, .20, .22), (.05, 1.10, .02), CARD, (6, 20, 12), bevel=.002)
        k.lathe([(0, 0), (.033, 0), (.033, .13), (.013, .19), (.013, .23), (0, .23)], (-.16, 1.05, .10), GLASS.of("4a7a3a"), (20, 0, 25), sides=14)


@prop("wheelie_green", 2)
def wheelie_green(k, n):
    c = PLASTIC.of("3a6a34")
    wheelie(k, c, "YARD WASTE", "leaves. not the dog's.")
    k.text(("1420", "9")[n], .075, (0, .42, .287), WHITE, (4, 0, 0), font=HAND, depth=0, res=1)
    if n:
        for i in range(9):
            a = k.r.uniform(0, TAU)
            c0, s0 = math.cos(a), math.sin(a)
            rod(k, (c0 * .06, 1.00, s0 * .06), (c0 * k.r.uniform(.15, .30), 1.06 + k.r.uniform(.10, .30), s0 * k.r.uniform(.15, .30)), .006, RAW.of("5a4630"), 5)
            for q in range(4):
                t = .5 + q * .14
                k.tube([(c0 * .28 * t, 1.04 + .22 * t, s0 * .28 * t), (c0 * .28 * t + k.r.uniform(-.05, .05), 1.07 + .22 * t, s0 * .28 * t + k.r.uniform(-.05, .05))], [.018, .003], PAINT.of(GREENS[q % 3]), 5, flat=.2, fine=0 if q % 2 else 1)


@prop("gumball", 2)
def gumball(k, n):
    """A quarter; the one with the eye in it costs two."""
    c = RED if n == 0 else PAINT.of("2a6a8a")
    k.lathe([(0, 0), (.155, 0), (.160, .010), (.150, .026), (.040, .050), (.028, .10), (.028, .62), (.045, .665), (0, .665)], (0, 0, 0), CAST, sides=22)
    k.lathe([(.060, .655), (.105, .670), (.122, .690), (.122, .800), (.112, .825), (.118, .840), (0, .840)], (0, 0, 0), c, sides=8, angle=30)
    k.lathe([(.108, .840), (.138, .905), (.146, .975), (.130, 1.055), (.095, 1.100)], (0, 0, 0), GLASS, sides=24)
    k.lathe([(.100, 1.095), (.108, 1.105), (.100, 1.130), (.060, 1.148), (.020, 1.152), (.016, 1.166), (0, 1.168)], (0, 0, 0), c, sides=22)
    cs = ("d83a2a", "e8b020", "2a8a4a", "f0ece4", "3a6ac0", "e87a1c", "c84a8a")
    m = 7
    for r in range(5):
        y = .857 + r * .031
        rr = (.080, .105, .118, .122, .112)[r]
        if k.lod == 2:
            k.lathe([(rr * .9, y - .016), (rr, y), (rr * .9, y + .016)], (0, 0, 0), PLASTIC.of(cs[r]), sides=12)
            continue
        for i in range(15 if r else 11):
            a = TAU * (i + r * .5) / (15 if r else 11)
            k.ball(.0165, (math.cos(a) * rr, y + k.r.uniform(-.003, .003), math.sin(a) * rr), PLASTIC.of(cs[(i * 3 + r * 5) % 7]), 7, fine=0 if (i + r) % 2 == 0 else 1)
    for i in range(12 if k.lod < 2 else 0):
        a = TAU * i * .382
        k.ball(.0165, (math.cos(a) * .10 * math.sqrt(i / 12), .998 + .006 * math.sin(i), math.sin(a) * .10 * math.sqrt(i / 12)), PLASTIC.of(cs[i % 7]), 7)
    if n:
        k.ball(.0170, (.02, 1.02, .085), WHITE, 10)
        k.ball(.0075, (.02, 1.021, .099), BLACK, 8)
    k.box((.062, .070, .012), (0, .750, .118), CHROME, bevel=.004)
    k.lathe([(.024, 0), (.024, .010), (0, .012)], (0, .762, .124), CHROME, (90, 0, 0), sides=16)
    k.box((.046, .012, .012), (0, .762, .142), CHROME, (0, 0, 20), bevel=.003)
    k.box((.046, .034, .020), (0, .700, .122), CHROME, bevel=.005)
    k.text("25c" if n == 0 else "50c", .018, (0, .806, .1145), WHITE, font=HEAVY, depth=0, fine=1, res=1)


@prop("shoebox", 1)
def shoebox(k, n):
    """Cardboard, flattened, and one box that wasn't."""
    names = ("KELP & CO", "FRAGILE", "PIER 9 FOODS")
    for i in range(7):
        k.box((k.r.uniform(.68, .88), .010, k.r.uniform(.56, .70)), (k.r.uniform(-.04, .05), .006 + i * .021, k.r.uniform(-.02, .03)), CARD.shade(k.r.uniform(.78, 1.1)), (k.r.uniform(-1, 1), k.r.uniform(-9, 9), k.r.uniform(-1.2, 1.2)), bevel=.001)
    y = .150
    k.push((.10, y, .05), (0, 11, 0))
    for s in (-1, 1):
        k.box((.44, .28, .006), (0, .14, s * .19), CARD, bevel=0)
        k.box((.006, .28, .38), (s * .22, .14, 0), CARD.shade(.93), bevel=0)
        k.box((.44, .006, .16), (0, .28 + (.055 if s > 0 else .02), s * (.262 if s > 0 else .255)), CARD.shade(1.05), (-42 * s if s > 0 else 25, 0, 0), bevel=0)
    k.box((.43, .004, .37), (0, .012, 0), CARD.shade(.7), bevel=0)
    k.text(names[1], .050, (0, .17, .1935), RED, font=HEAVY, depth=0, fine=1, res=1)
    k.text(names[2], .022, (0, .09, .1935), BLACK, font=SANS, depth=0, fine=1, res=1)
    for i in range(12):                                                       # packing paper
        k.soft((.12, .09, .12), (k.r.uniform(-.13, .13), .20 + k.r.uniform(0, .05), k.r.uniform(-.10, .10)), PAPER.of("d8d2c0"), puff=.4, round_=.6, rough=.014, n=3, wave=4, fine=0 if i < 4 else 1)
    k.pop()


@prop("ashcan", 1)
def ashcan(k, n):
    """Sand on top, regrets in it."""
    k.lathe([(0, 0), (.115, 0), (.118, .012), (.105, .020), (.105, .690), (.118, .700), (.130, .745), (.133, .770), (.126, .772), (.115, .742), (0, .742)], (0, 0, 0), BLACK, sides=24)
    k.lathe([(.133, .755), (.136, .768), (.133, .776), (.124, .774)], (0, 0, 0), CHROME, sides=24, fine=1)
    k.lathe([(0, .757), (.06, .760), (.118, .752)], (0, 0, 0), Mat("concrete", "c0a880"), sides=18)
    for i in range(11):
        a, r = k.r.uniform(0, TAU), k.r.uniform(.01, .095)
        x, z = math.cos(a) * r, math.sin(a) * r
        t = k.r.uniform(.006, .022)
        b = k.r.uniform(0, TAU)
        p, q = (x, .756, z), (x + math.cos(b) * t, .785 + k.r.uniform(-.010, .012), z + math.sin(b) * t)
        rod(k, p, q, .0040, PAPER.of("d8923a") if i % 3 else WHITE, 6, fine=0 if i < 6 else 1)
    k.box((.090, .120, .003), (0, .50, .1055), WHITE, bevel=0, fine=1)
    k.text("BUTTS", .020, (0, .525, .1078), RED, font=HEAVY, depth=0, fine=1, res=1)
    k.text("not gum", .014, (0, .490, .1078), BLACK, font=SANS, depth=0, fine=1, res=1)


@prop("ladder_long", 1)
def ladder_long(k, n):
    """An extension ladder against a wall; the wall is behind it."""
    k.push((0, 0, 0), (0, 180, 0))                                           # it leans to where its row says
    k.push((0, .02, 0), (10.3, 0, 0))
    for j, (y0, y1, z, w) in enumerate(((0, 2.10, 0, .21), (.90, 2.78, .034, .185))):
        for s in (-1, 1):
            k.box((.028, y1 - y0, .062), (s * w, (y0 + y1) / 2, z), ZINC if j == 0 else ZINC.shade(1.12), bevel=.004)
        for i in range(int((y1 - y0) / .30)):
            rod(k, (-w, y0 + .16 + i * .30, z), (w, y0 + .16 + i * .30, z), .0155, ZINC, 9)
        for s in (-1, 1):
            k.cyl(.022, .035, (s * w, y1, z), RUBBER, (0, 0, 90), sides=10, fine=1)
    for s in (-1, 1):
        k.box((.05, .030, .10), (s * .21, .005, 0), RUBBER, (-10, 0, 0), bevel=.005)
        k.box((.035, .07, .02), (s * .20, .98, .050), STEEL, bevel=.003, fine=1)
    k.tube([(.02, .30, -.03), (.02, 1.95, -.03), (.0, 2.02, -.01), (-.02, 1.95, .02), (-.02, 1.05, .055)], .005, FABRIC.of("d8c890"), 5)
    k.box((.012, .30, .050), (.226, 1.45, 0), YELLOW, bevel=0, fine=1)
    k.pop()
    k.pop()
