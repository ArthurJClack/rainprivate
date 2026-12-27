"""What stands in cellars, tunnels and attics (data/interiors/pieces.json): boilers, kegs, a press, a grow bed, what somebody put
up there under a sheet. Front = +z, the floor at y = 0, no bigger than the size in the row."""
import math

from kit import A, B, BAG, CARD, CAST, CHROME, CLOTH, CONCRETE, FABRIC, FOAM, GLASS, KNIT, LEAF, LEATHER, PAINT, PAPER, PLASTIC, RAW, RUBBER, RUST, STEEL, TILE, VINYL, WOOD, ZINC, Mat, glow
from . import model
from .goods import BEERS, SODAS, SPIRITS, WINES, bottle, can, carton, jug
from .shops import BLACK, RED, f_, loop, round_
from .tools import BRASS, HEAVY, SANS, TAU

C, S, R = math.cos, math.sin, math.radians
OLD = WOOD.of("7c5a3a")
PALE = RAW.of("c0a074")
WHITE = PAINT.of("e2dfd4")


def gauge(k, x, y, z, r=.05, turn=0):
    k.push((x, y, z), (90, 0, 0))
    k.lathe([(0, -.012), (r, -.012), (r * 1.06, 0), (r * 1.06, .014), (r * .92, .018), (r * .90, .010), (0, .010)], (0, 0, 0), BRASS, sides=20)
    k.pop()
    k.pane(r * 1.7, r * 1.7, (x, y, z + .0112), "gas_dial")


def strap(k, w, h, d, at, mat, t=.004, wide=.03, axis="x"):
    """An iron band all round a box of that size; axis = the way it is wide."""
    x, y, z = at
    if axis == "x":
        for s in (-1, 1):
            k.box((wide, h + t * 2, t), (x, y, z + s * (d / 2 + t / 2)), mat, bevel=.001)
            k.box((wide, t, d), (x, y + s * (h / 2 + t / 2), z), mat, bevel=.001)


def rows_of(k, w, h, d, ys, mat, post=.035, thick=.022):
    """A steel shelf: angle posts with holes, sheets with a lip."""
    for sx in (-1, 1):
        for sz in (-1, 1):
            x, z = sx * (w / 2 - post / 2), sz * (d / 2 - post / 2)
            k.box((post, h, .004), (x, h / 2, z + sz * post / 2 - sz * .002), mat, bevel=0)
            k.box((.004, h, post), (x + sx * (post / 2 - .002), h / 2, z), mat, bevel=0)
            for i in range(int(h / .10)):
                k.box((.010, .022, .0012), (x, .06 + i * .10, z + sz * post / 2 + sz * .0004), BLACK, bevel=0, fine=2)
    for y in ys:
        k.box((w - .012, .003, d - .010), (0, y, 0), mat, bevel=0)
        for s in (-1, 1):
            k.box((w - .012, thick, .003), (0, y - thick / 2, s * (d / 2 - .006)), mat, bevel=0)
            for sx in (-1, 1):
                k.bolt((sx * (w / 2 - post / 2), y - .012, s * (d / 2 + .001)), .005, STEEL, (90 * s, 0, 0))


# ------------------------------------------------------------------------------------------------------------------- the cellar
@f_("boiler", 2)
def boiler(k, n):
    """It heats the whole house and lets everybody know."""
    green = PAINT.of(("2c4a40", "5a3128")[n])
    k.box((1.28, .12, .98), (0, .06, 0), CONCRETE, bevel=.012)
    for x in (-.40, .40):
        for z in (-.28, .28):
            k.box((.10, .10, .10), (x, .16, z), CAST, bevel=.006)
    # sections of cast iron, one behind the other
    for i in range(6):
        z = -.36 + i * .125
        k.push((0, .80, z))
        k.cut([(-.50, -.60), (.50, -.60), (.50, .42), (.40, .58), (.18, .66), (-.18, .66), (-.40, .58), (-.50, .42)], .112, (0, 0, 0), green.shade(1 - .05 * (i % 2)), bevel=.014)
        k.pop()
    for y, x in ((.42, -.44), (1.18, .44)):
        k.tube([(x, y, -.42), (x, y, .36)], .012, STEEL, 6)
        k.bolt((x, y, .36), .016, STEEL, (90, 0, 0))
    z = .325
    # the fire door, and what burns behind its slots
    k.box((.44, .34, .034), (-.18, .46, z + .010), CAST, bevel=.010)
    k.box((.36, .26, .020), (-.18, .46, z + .034), CAST.shade(1.3), bevel=.008)
    for i in range(5):
        k.box((.030, .11, .004), (-.30 + i * .06, .47, z + .0445), glow("ff6a1c", 3.0), bevel=0)
        k.box((.038, .012, .010), (-.30 + i * .06, .535, z + .046), CAST, bevel=.002, fine=1)
    for y in (.37, .55):
        k.cyl(.013, .07, (-.405, y, z + .034), CAST, sides=10)
    k.tube([(.005, .46, z + .045), (.005, .46, z + .085), (.005, .40, z + .095)], .009, STEEL, 7)
    k.text("CASCARA", .040, (-.18, .345, z + .029), CAST.shade(1.6), font=HEAVY, depth=.006, fine=1, res=1)
    k.text("FOUNDRY 1931", .018, (-.18, .312, z + .029), CAST.shade(1.6), font=HEAVY, depth=.004, fine=2, res=1)
    k.box((.44, .10, .03), (-.18, .235, z + .012), CAST, bevel=.006)
    # what one reads off it
    gauge(k, .25, 1.06, z + .012, .065)
    gauge(k, .25, .88, z + .012, .042)
    k.tube([(.25, .995, z), (.25, .925, z)], .009, BRASS, 7)
    k.box((.15, .11, .06), (.29, .66, z + .020), PAINT.of("8a8d8c"), bevel=.004)
    k.box((.020, .030, .010), (.25, .66, z + .052), RED, bevel=.002)
    k.box((.016, .016, .006), (.32, .675, z + .051), glow("30ff50", 2), bevel=0)
    k.tube([(.36, .66, z + .02), (.44, .66, z + .03), (.46, .40, z), (.46, .13, .30)], .009, CAST, 7)
    k.pane(.11, .11, (.29, .52, z + .0565 - .055), "danger", fine=1)
    # the burner
    k.box((.22, .24, .16), (-.45, 1.02, .385), RED.shade(.8), bevel=.016)
    k.cyl(.075, .10, (-.45, .90, .39), RED.shade(.8), (0, 0, 0), 16)
    k.cyl(.034, .025, (-.45, 1.02, .468), CHROME, (90, 0, 0), 14, fine=1)
    # pipes: the flue, up and out, and the hot ones in their lagging
    k.cyl(.125, .46, (.20, 1.70, -.10), ZINC, sides=20, bevel=0)
    for y in (1.50, 1.72, 1.90):
        k.cyl(.130, .018, (.20, y, -.10), ZINC.shade(.85), sides=20, bevel=.002)
    for x, c in ((-.35, "e2ddcf"), (-.12, "d8d2c2")):
        k.tube([(x, 1.36, -.20), (x, 1.93, -.20)], .052, FABRIC.of(c), 12)
        for y in (1.46, 1.70, 1.88):
            k.cyl(.0545, .018, (x, y, -.20), BRASS, sides=14, bevel=0, fine=1)
    k.push((-.35, 1.58, -.145), (90, 0, 0))                    # a wheel to turn it off with
    k.tube(k.arc(.055, 0, 360, 16, "xz"), .007, RED, 6, close=True)
    for a in (0, 60, 120):
        k.tube([(C(R(a)) * .055, 0, S(R(a)) * .055), (-C(R(a)) * .055, 0, -S(R(a)) * .055)], .004, RED, 5, fine=1)
    k.cyl(.010, .05, (0, -.02, 0), BRASS, sides=10)
    k.pop()
    k.tube([(.50, .55, -.1), (.585, .55, -.1), (.585, .12, -.1)], .018, Mat("chrome", "b06a3c"), 9)
    k.tube([(.50, 1.0, -.2), (.60, 1.0, -.2), (.60, 1.93, -.2)], .022, Mat("chrome", "b06a3c"), 9)
    k.lathe([(0, 0), (.09, 0), (.115, .21), (.122, .215), (.115, .220), (.10, .19), (0, .17)], (.50, .12, .34), ZINC, sides=18)      # it drips


@f_("fuse_wall", 2)
def fuse_wall(k, n):
    """Three landlords' worth of wiring."""
    for i in range(6):
        k.box((.198, 1.30, .020), (-.50 + i * .20, 1.20, -.105 + .001 * (i % 2)), RAW.of(("9a8768", "8a7759", "a08e70")[i % 3]), bevel=.003)
    for y in (.75, 1.65):
        k.box((1.18, .07, .018), (0, y, -.120), RAW.shade(.8), bevel=.003)
    grays = (PAINT.of("7e8483"), PAINT.of("6a706e"), PAINT.of("59605e"))
    # the big one, its door open far enough to see the breakers
    k.box((.42, .62, .10), (-.32, 1.35, -.045), grays[0], bevel=.005)
    k.box((.36, .56, .004), (-.32, 1.35, .007), BLACK, bevel=0)
    for r in range(8):
        for s in (-1, 1):
            k.box((.115, .042, .020), (-.32 + s * .068, 1.56 - r * .056, .016), PLASTIC.of("202225"), bevel=.003)
            on = (r * 3 + s + n) % 7 != 0
            k.box((.026, .016, .014), (-.32 + s * (.036 if on else .060), 1.56 - r * .056, .030), PLASTIC.of("d8d8d0" if on else "c23b22"), bevel=.002, fine=1)
            k.box((.030, .020, .001), (-.32 + s * .098, 1.56 - r * .056, .0268), WHITE, bevel=0, fine=2)
    k.push((-.53, 1.35, .005), (0, -112, 0))
    k.box((.40, .60, .008), (.20, 0, 0), grays[0], bevel=.003)
    k.pane(.15, .11, (.20, .12, -.0048), "danger", (0, 180, 0))
    k.pane(.16, .22, (.20, -.12, -.0048), "notes", (0, 180, 0), fine=1)
    k.pop()
    # an older one with glass fuses
    k.box((.30, .42, .09), (.18, 1.45, -.050), grays[1], bevel=.005)
    k.pane(.12, .09, (.10, 1.59, -.0042), "danger", fine=1)
    for r in range(3):
        for c in range(2):
            x, y = .12 + c * .11, 1.50 - r * .085
            k.cyl(.027, .022, (x, y, .004), Mat("ceramic", "e0dccf"), (90, 0, 0), 14)
            k.cyl(.018, .010, (x, y, .018), Mat("chrome", ("c23b22", "2d7fc0", "4a8a3a")[(r + c) % 3], glass=False), (90, 0, 0), 12, fine=1)
    k.box((.03, .03, .01), (.28, 1.62, .0), glow("28e048", 2.5), bevel=0)
    # the meter
    k.box((.26, .30, .08), (.18, .95, -.055), grays[2], bevel=.006)
    k.lathe([(0, 0), (.088, 0), (.088, .012), (.075, .055), (.040, .078), (0, .082)], (.18, .97, -.015), GLASS, (90, 0, 0), 20)
    k.pane(.115, .115, (.18, .97, -.010), "gas_dial")
    k.lathe([(.088, 0), (.096, 0), (.096, .016), (.088, .016)], (.18, .97, -.015), STEEL, (90, 0, 0), 20)
    # a switch one pulls
    k.box((.16, .28, .08), (.46, 1.40, -.055), grays[2], bevel=.005)
    k.tube([(.545, 1.40, -.04), (.565, 1.40, -.03), (.565, 1.50, .02)], .009, STEEL, 7)
    k.cyl(.014, .05, (.565, 1.53, .035), RED, (20, 0, 0), 12)
    # pipes and what hangs loose
    for x, y0 in ((-.40, 1.66), (-.26, 1.66), (.14, 1.66), (.24, 1.66), (.46, 1.54)):
        k.tube([(x, y0, -.06), (x, 1.89, -.06)], .015, ZINC, 9)
        k.cyl(.021, .025, (x, y0 + .012, -.06), ZINC.shade(.8), sides=10, fine=1)
        k.box((.055, .014, .006), (x, 1.78, -.075), ZINC, bevel=.001, fine=1)
    k.tube([(-.11, 1.20, -.06), (-.03, 1.16, -.05), (.03, 1.20, -.06)], .010, BLACK, 7)
    k.tube([(.05, .92, -.07), (-.06, .74, -.05), (-.24, .66, -.06), (-.38, .80, -.07), (-.36, 1.04, -.06)], .008, FABRIC.of("3a3226"), 6)
    k.tube([(.46, 1.26, -.06), (.44, 1.05, -.05), (.31, .98, -.06)], .008, PLASTIC.of("d8a020"), 6)
    k.box((.09, .055, .012), (-.05, 1.82, -.090), CARD, (0, 0, -3), bevel=0, fine=1)
    k.text("DO NOT", .014, (-.05, 1.826, -.083), BLACK, (0, 0, -3), font=SANS, depth=0, fine=2, res=1)


def keg(k, x, y, z, turn=0, band="b8281c", tap=False):
    m = Mat("chrome", "b4b8ba")
    with k.push((x, y, z), (0, turn, 0)):
        k.lathe([(.148, 0), (.168, .002), (.170, .050), (.176, .060), (.176, .150), (.186, .162), (.186, .176), (.176, .188), (.176, .352), (.186, .364), (.186, .378), (.176, .390), (.176, .470), (.170, .485), (.168, .555), (.160, .560), (.156, .553), (.155, .500), (.120, .512), (0, .522)], (0, 0, 0), m, sides=26, angle=30)
        k.cyl(.1772, .050, (0, .270, 0), PAINT.of(band), sides=26, bevel=0, open_=True)
        for a in (0, 180):
            k.push((0, 0, 0), (0, a, 0))
            k.box((.095, .030, .014), (0, .528, .166), BLACK, bevel=.010)
            k.pop()
        k.lathe([(.030, 0), (.034, .004), (.034, .020), (.022, .022), (.020, .012), (0, .012)], (0, .520, 0), BRASS, sides=16)
        k.text("30 L", .026, (0, .420, .1765), STEEL.of("5a5e60"), font=HEAVY, depth=.002, fine=1, res=1)
        if tap:
            k.cyl(.026, .070, (0, .565, 0), CHROME, sides=14)
            k.tube([(0, .58, .02), (0, .59, .10), (0, .56, .15)], .008, BLACK, 7)
            k.tube([(.02, .59, 0), (.09, .60, -.02), (.16, .50, -.13), (.17, .20, -.16)], .006, PLASTIC.of("c8d0d0"), 6)


@f_("kegs", 2)
def kegs(k, n):
    """What the bar upstairs runs on."""
    bands = ("b8281c", "2d5fa0", "d8a020", "2f7a3c")
    for i, x in enumerate((-.42, .0, .42)):
        keg(k, x, 0, k.r.uniform(-.02, .02), k.r.uniform(-60, 60), bands[(i + n) % 4], tap=(i == 2 and n == 0) or (i == 0 and n == 1))
        if (i, n) not in ((2, 0), (0, 1)):
            keg(k, x + k.r.uniform(-.012, .012), .562, k.r.uniform(-.015, .015), k.r.uniform(-60, 60), bands[(i * 2 + n) % 4])
    if n == 0:
        k.pane(.13, .10, (-.42, .30, .1995), "beer_brown", fine=1)


def barrel(k, x, y, z, r, long, turn=0, tap=True, wood="a8763f"):
    """Lying, its head to the front."""
    with k.push((x, y, z), (90, 0, 0)):
        k.push((0, 0, 0), (0, turn, 0))
        n = 22
        for i in range(n if k.lod == 0 else 0):               # every stave
            a0, a1 = TAU * (i + .03) / n, TAU * (i + .97) / n
            m = WOOD.of(wood).shade(1 + .22 * ((i * 7) % 5 - 2) / 2)
            rings = []
            for t in (-1, -.6, -.2, .2, .6, 1):
                q = r * (1 - .13 * t * t)
                rings.append([(C(a) * rr, t * long / 2, S(a) * rr) for a, rr in ((a0, q), (a1, q), (a1, q - .022), (a0, q - .022))])
            k.loft([g[::-1] for g in rings], m, angle=30)
        if k.lod:
            k.lathe([(r * .87, -long / 2), (r * .96, -long * .27), (r, 0), (r * .96, long * .27), (r * .87, long / 2)], (0, 0, 0), WOOD.of(wood), sides=20)
        for s in (-1, 1):
            k.cyl(r * .85, .020, (0, s * (long / 2 - .035), 0), WOOD.of(wood).shade(.72), sides=22, bevel=0)
            for t, w in ((.98, .034), (.66, .034), (.30, .030)):
                q = r * (1 - .13 * t * t) + .0025
                k.cyl(q, w, (0, s * t * (long / 2 - .017), 0), CAST.shade(1.7), sides=24, bevel=0, open_=True)
        k.pop()
        if tap:
            k.push((0, long / 2 - .026, r * .55))
            k.cyl(.014, .10, (0, .04, 0), BRASS, sides=10)
            k.cyl(.010, .05, (0, .075, .022), BRASS, (90, 0, 0), 9)
            k.box((.050, .012, .010), (0, .070, -.026), BRASS, bevel=.003)
            k.pop()


@f_("barrels", 2)
def barrels(k, n):
    """They were here before the stairs were."""
    for x in (-.37, .37):
        barrel(k, x, .40, 0, .345, .74, k.r.uniform(0, 20))
    if n == 0:
        barrel(k, 0, 1.055, 0, .335, .72, 8, False, "9a6a38")
    else:
        for i, x in enumerate((-.30, -.13, .05)):
            bottle(k, SPIRITS[i], (x, .78, .10 - .03 * i))
        k.box((.95, .022, .30), (-.02, .762, .04), OLD, bevel=.003)
        k.lathe([(0, 0), (.050, 0), (.010, .012), (.008, .07), (.032, .10), (.036, .15), (.033, .15), (.029, .105), (0, .085)], (.26, .773, .09), GLASS, sides=14)
    for z in (-.24, .24):                                     # cradles
        k.box((1.46, .070, .085), (0, .035, z), OLD, bevel=.006)
        for x in (-.70, -.04, .04, .70):
            k.cut([(-.055, 0), (.055, 0), (.055 if x < 0 and x < -.5 or x == .04 else -.055, .13)], .080, (x, .068, z), OLD.shade(.85))
    for x, s in ((-.37, "1931"), (.37, "OAK 14")):
        k.text(s, .060, (x, .52, .3475), BLACK, font=HEAVY, depth=0, fine=1, res=2)
        k.text("PT HALLOWAY", .026, (x, .47, .3475), BLACK, font=HEAVY, depth=0, fine=1, res=1)


@f_("wine_rack", 3)
def wine_rack(k, n):
    """The good ones are behind, says the one who owns them."""
    m = OLD.shade((1.1, 1.45, .9)[n])
    for x in (-.775, -.26, .26, .775):
        k.box((.046, 1.98, .38), (x, .99, 0), m, bevel=.004)
    ys = (.05, .45, .85, 1.25, 1.65, 1.97)
    for y in ys:
        k.box((1.58, .028, .39), (0, y, 0), m.shade(1.1), bevel=.003)
    for c, x in enumerate((-.5175, 0, .5175)):
        for r in range(5):
            y0, y1 = ys[r] + .014, ys[r + 1] - .014
            kind = (c * 2 + r + n) % 4
            if kind == 0:                                     # an X, and a heap in each corner of it
                for s in (-1, 1):
                    k.box((.60, .012, .36), (x, (y0 + y1) / 2, 0), m.shade(.9), (0, 0, s * 37), bevel=.002)
                spots = [(-.045, .036), (.045, .036), (0, .10), (-.19, .165), (-.19, .24), (.19, .165), (.19, .24), (0, .30)]
            elif kind == 3 and r in (1, 2):                   # standing, with their names to the front
                for i in range(5):
                    if k.r.random() < .9:
                        bottle(k, WINES[(i + r + n) % 4], (x - .18 + i * .09, y0, .06 + k.r.uniform(-.03, .05)))
                continue
            else:
                spots = [(-.19 + i * .095, .040) for i in range(5)] + [(-.1425 + i * .095, .118) for i in range(4)] + ([(-.095 + i * .095, .196) for i in range(3)] if kind == 1 else [])
            for i, (dx, dy) in enumerate(spots):
                if y0 + dy + .037 > y1 or k.r.random() < (.13 if k.lod < 2 else .3):
                    continue
                k.push((x + dx, y0 + dy, .165 + k.r.uniform(-.03, .015)), (90, 0, 0))
                w = WINES[(i * 5 + r + c) % 4]
                col, cap = {"wine_red": ("1c2a18", "4a1626"), "wine_white": ("6a7a3a", "c9b26a"), "wine_cheap": ("20301c", "a63c3a"), "champagne": ("16261a", "c8a04c")}[w]
                k.lathe([(0, -.29), (.030, -.29), (.037, -.28), (.037, -.10), (.014, -.045), (.0135, 0), (0, 0)], (0, 0, 0), Mat("chrome", col, wear=0), sides=11, least=4)
                k.cyl(.0160, .055, (0, -.006, 0), PLASTIC.of(cap), sides=9, bevel=0, fine=1)
                k.pop()
    for i, x in enumerate((-.5175, 0, .5175)):
        k.box((.12, .035, .003), (x, .846, .1965), PAPER, bevel=0, fine=1)
        k.text(("RED", "REDDER", "GIFTS")[(i + n) % 3], .016, (x, .846, .199), BLACK, font=SANS, depth=0, fine=2, res=1)


@f_("cot", 2)
def cot(k, n):
    """Somebody sleeps down here, some nights."""
    m = PAINT.of(("5c6250", "6d7478")[n])
    for s in (-1, 1):
        k.tube([(s * .36, .34, -.90), (s * .36, .34, .90)], .016, m, 9)
        k.tube([(-.36, .34, s * .90), (.36, .34, s * .90)], .016, m, 9)
        for q in (-1, 1):                                     # crossed legs
            k.tube([(q * .35, .02, s * .62), (-q * .35, .34, s * .62)], .013, m, 8)
        k.tube([(-.36, .34, s * .90), (-.36, .52 if s < 0 else .42, s * .915), (.36, .52 if s < 0 else .42, s * .915), (.36, .34, s * .90)], .014, m, 8)
    for i in range(15):
        k.tube([(-.35, .335, -.84 + i * .12), (0, .315, -.84 + i * .12), (.35, .335, -.84 + i * .12)], .003, STEEL, 4, fine=1)
    tick = FABRIC.of("c8c2b0")
    k.soft((.70, .11, 1.80), (0, .395, 0), tick, puff=.18, round_=.5, rough=.004, n=10, sag=.012)
    for i in range(9):
        k.box((.010, .003, 1.70), (-.28 + i * .07, .449, 0), FABRIC.of("3a5078"), bevel=0, fine=1)
    k.soft((.46, .10, .28), (.02, .485, -.70), FABRIC.of("dcd8cc"), (0, 6, 2), puff=.5, round_=.7, rough=.006, n=8, sag=.02)
    wool = CLOTH

    def lies(u, v):
        x = abs(u)
        fold = .012 * S(u * 9 + v * 4) + .008 * S(v * 17 + u * 5)
        return (.468 if x < .80 else .468 - (x - .80) * .85) + fold * (1 if x < .8 else .4)
    k.sheet(.88, 1.12, lies, (0, 0, .30), wool, nx=18, nz=20)
    k.tube([(-.34, .478, -.25), (-.1, .492, -.27), (.12, .490, -.24), (.33, .478, -.26)], [.018, .030, .028, .018], wool.shade(.9), 9)
    k.lathe([(0, 0), (.028, 0), (.030, .09), (.027, .09), (.025, .006), (0, .006)], (.10, 0, -.50), Mat("ceramic", "3a5a6a"), sides=14, fine=1)
    k.push((-.12, 0, .55), (0, 25, 0))                       # boots, side by side
    for s in (-1, 1):
        k.soft((.085, .075, .25), (s * .055, .040, .02), LEATHER.of("3a2a1c"), puff=.3, round_=.5, n=5)
        k.cyl(.040, .13, (s * .055, .125, -.06), LEATHER.of("3a2a1c"), sides=11, bevel=.004)
        k.box((.090, .014, .26), (s * .055, .007, .02), RUBBER, bevel=.004)
    k.pop()


@f_("punch_bag", 2)
def punch_bag(k, n):
    """It never hits back, that is the point of it."""
    m = LEATHER.of(("6a1f18", "2a2523")[n])

    def r(t):
        return .172 + .010 * S(t * 7) + .012 * (1 - t)
    prof = [(0, .665), (.13, .668), (.165, .690)] + [(r(i / 12), .71 + i * .080) for i in range(13)] + [(.150, 1.705), (.12, 1.715), (0, 1.715)]
    k.lathe(prof, (0, 0, 0), m, sides=26)
    for a in range(0, 360, 90):                               # seams, and tape where everybody hits it
        k.push((0, 0, 0), (0, a, 0))
        k.tube([(0, .72 + i * .096, r(i / 10) + .001) for i in range(11)], .0035, m.shade(.55), 4, fine=1)
        k.pop()
    for y, t in ((1.16, .012), (1.21, -.010), (1.255, .006)):
        k.cyl(r((y - .71) / .96) + .0035, .052, (0, y, 0), Mat("vinyl", "8f9294"), (t * 90, 0, t * 60), 26, bevel=0, open_=True)
    k.cyl(.1755, .07, (0, 1.63, 0), BLACK, sides=26, bevel=.004)
    for a in range(45, 360, 90):
        x, z = C(R(a)) * .165, S(R(a)) * .165
        k.tube([(x, 1.65, z), (x * .5, 1.80, z * .5), (0, 1.93, 0)], .006, STEEL, 5)
        for i in range(4 if k.lod == 0 else 0):               # links on them
            t = .2 + i * .2
            k.box((.018, .026, .006), (x * (1 - t), 1.65 + .28 * t, z * (1 - t)), STEEL, (0, a + 90 * (i % 2), 0), bevel=.003)
        k.box((.035, .055, .008), (C(R(a)) * .177, 1.63, S(R(a)) * .177), STEEL, (0, 90 - a, 0), bevel=.002, fine=1)
    k.tube([(0, 1.93, 0), (0, 2.09, 0)], .009, STEEL, 6)
    k.tube(k.arc(.022, 0, 360, 12, "xy", (0, 1.945, 0)), .006, STEEL, 6, close=True, fine=1)
    k.text(("KNOTT", "IRONSIDE")[n], .050, (0, 1.42, .186), PAINT.of("e2d8c0"), font=HEAVY, depth=0, fine=1, res=2)
    for s in (-1, 1):                                         # a pair of gloves on the floor, tied together
        k.push((.27 + s * .055, 0, .22 + s * .06), (0, 40 * s, 0))
        k.soft((.13, .12, .17), (0, .06, .03), LEATHER.of("b03020"), puff=.5, round_=.9, n=7)
        k.soft((.050, .055, .10), (s * -.065, .055, .0), LEATHER.of("b03020"), (0, 10, 0), puff=.5, round_=.9, n=5)
        k.cyl(.043, .10, (0, .050, -.085), LEATHER.of("e2dccb"), (90, 0, 0), 14)
        k.pop()


@f_("amps", 2)
def amps(k, n):
    """A stack, a combo, a guitar that was somebody's rent."""
    def box(w, h, d, x, y, cloth, cones, name):
        k.box((w, h, d), (x, y + h / 2, 0), Mat("vinyl", "161719"), bevel=.010)
        k.box((w - .07, h - .16, .012), (x, y + h / 2 - .04, d / 2), Mat("fabric", cloth), bevel=.003)
        for cx, cy, r in cones:                               # what pushes the cloth out from behind
            k.lathe([(r, 0), (r * .92, .004), (r * .5, -.0005), (0, .003)], (x + cx, y + cy, d / 2 + .0065), Mat("fabric", cloth).shade(.62), (90, 0, 0), 22, fine=1)
        for sx in (-1, 1):
            for sy in (0, 1):
                k.box((.045, .045, .045), (x + sx * (w / 2 - .018), y + .018 + sy * (h - .036), d / 2 - .018), BLACK, bevel=.008, fine=1)
        k.text(name, .036, (x - w * .18, y + h - .115, d / 2 + .014), CHROME, font="C:/Windows/Fonts/segoescb.ttf", depth=.004, fine=1, res=2)
    box(.70, .70, .36, -.375, .02, "2a2622", [(-.15, .19, .13), (.15, .19, .13), (-.15, .47, .13), (.15, .47, .13)], "Gale")
    y = .72
    k.box((.66, .26, .24), (-.375, y + .13, -.03), Mat("vinyl", "161719"), bevel=.010)
    k.box((.60, .085, .008), (-.375, y + .075, .093), Mat("chrome", "c8a860"), bevel=.002)
    for i in range(8):
        k.cyl(.013, .020, (-.605 + i * .058, y + .075, .106), BLACK, (90, 0, 0), 12)
        k.box((.002, .012, .002), (-.605 + i * .058, y + .080, .1165), WHITE, (0, 0, k.r.uniform(-120, 120)), bevel=0, fine=2)
    k.box((.016, .016, .010), (-.115, y + .075, .100), glow("ff2a1a", 3), bevel=0)
    k.box((.60, .10, .006), (-.375, y + .19, .091), Mat("fabric", "2a2622"), bevel=0)
    k.text("Gale", .050, (-.375, y + .172, .095), CHROME, font="C:/Windows/Fonts/segoescb.ttf", depth=.004, fine=1, res=2)
    k.tube([(-.50, y + .262, -.03), (-.47, y + .285, -.03), (-.28, y + .285, -.03), (-.25, y + .262, -.03)], .010, BLACK, 7)
    box(.60, .56, .30, .42, .0, "b8a478", [(0, .22, .17)], "Tern")
    for i in range(5):
        k.cyl(.012, .022, (.24 + i * .055, .572, -.05), CHROME, sides=12)
    # the guitar, leaning on it
    red = Mat("chrome", ("a82a1c", "2a5a7a")[n])
    k.push((.44, .0, .215), (-11, 0, 4))
    body = [(-.15, .03), (-.17, .10), (-.13, .19), (-.12, .25), (-.155, .33), (-.13, .41), (-.06, .40), (-.035, .37), (.035, .37), (.07, .44), (.13, .43), (.145, .34), (.11, .25), (.125, .18), (.165, .10), (.14, .03), (.06, .0), (-.06, .0)]
    k.cut(body, .040, (0, 0, 0), red, bevel=.010)
    k.cut([(-.10, .08), (-.09, .20), (-.03, .30), (.09, .33), (.06, .20), (.10, .07)], .003, (0, 0, .0215), PLASTIC.of("e6e0cc"), fine=0)
    for y0 in (.15, .22, .29):
        k.box((.072, .018, .010), (0, y0, .026), BLACK, bevel=.004)
    k.box((.075, .025, .012), (0, .09, .026), CHROME, bevel=.003)
    k.box((.050, .56, .020), (0, .645, .012), WOOD.of("c49a5a"), bevel=.006, taper=(.18, 0))
    k.box((.046, .56, .005), (0, .645, .024), WOOD.of("2c1a10"), bevel=.001, taper=(.18, 0))
    for i in range(12):
        k.box((.046 - .0007 * i, .0022, .0018), (0, .40 + .49 * (1 - .93 ** (i + 1)) * 1.75, .0272), CHROME, bevel=0, fine=1)
    k.cut([(-.022, 0), (-.045, .05), (-.050, .17), (.012, .19), (.036, .12), (.024, 0)], .016, (0, .918, .010), red, bevel=.003)
    for i in range(6):
        k.cyl(.006, .022, (-.055, .955 + i * .022, .010), CHROME, (0, 0, 90), 8, fine=1)
        k.tube([(-.017 + i * .0068, .10, .033), (-.014 + i * .0056, .925, .029)], .0006, STEEL, 3, fine=2, least=3)
    k.pop()
    k.tube([(.30, .02, .19), (.05, .008, .20), (-.05, .008, .205), (-.12, .20, .19), (-.10, .72, .12)], .004, BLACK, 5)


@f_("egg_wall", 2)
def egg_wall(k, n):
    """So the street doesn't hear the drums."""
    k.box((1.78, 1.92, .018), (0, 1.04, -.048), Mat("fabric", "26272b"), bevel=.002)
    dark = [FOAM.of(c) for c in (("2c2d31", "3a3b40") if n == 0 else ("5a2620", "2c2d31"))]
    for c in range(6):
        for r in range(6):
            x, y, m = -.75 + c * .30, .25 + r * .30, dark[(c + r) % 2]
            if (c * 5 + r * 3 + n) % 17 == 0:                 # one has come off
                for q in range(4):
                    k.box((.05, .04, .003), (x + (q % 2 - .5) * .18, y + (q // 2 - .5) * .18, -.037), Mat("vinyl", "b8b090"), (0, 0, k.r.uniform(-30, 30)), bevel=0, fine=1)
                continue
            k.box((.292, .292, .014), (x, y, -.031), m, bevel=0)
            if (c + r) % 2:                                   # wedges
                for i in range(5):
                    k.push((x, y, -.024))
                    k.cut([(-.028, 0), (.028, 0), (0, .058)], .288, (-.1165 + i * .0583, 0, 0), m, (90, 0, 0))
                    k.pop()
            else:
                g = 4 if k.lod == 0 else 2                    # and pyramids
                w = .288 / g
                for i in range(g):
                    for j in range(g):
                        k.lathe([(w * .70, 0), (.002, .056)], (x - .144 + w * (i + .5), y - .144 + w * (j + .5), -.024), m, (90, 45, 0), 4, least=4)


def milk_crate(k, x, y, z, c, turn=0, full=None):
    m = PLASTIC.of(c)
    with k.push((x, y, z), (0, turn, 0)):
        for s in (-1, 1):
            for a in (0, 90):
                k.push((0, 0, 0), (0, a, 0))
                for h in (.012, .10, .19, .265):
                    k.box((.33, .022, .010), (0, h, s * .160), m, bevel=.002)
                for i in range(6):
                    k.box((.012, .26, .008), (-.15 + i * .06, .135, s * .160), m, bevel=0)
                k.pop()
        k.box((.32, .010, .32), (0, .010, 0), m, bevel=0)
        if full == "bottles":
            for i in range(4):
                for j in range(4):
                    if k.r.random() < .85 and (k.lod < 2 or (i + j) % 2):
                        bottle(k, ("beer_brown", "beer_green")[(i + j) % 2], (-.108 + i * .072, .016, -.108 + j * .072))


@f_("cold_shelf", 2)
def cold_shelf(k, n):
    """Everything the kitchen is out of upstairs."""
    m = Mat("chrome", "a8adb0")
    for sx in (-1, 1):
        for sz in (-1, 1):
            k.cyl(.0145, 1.98, (sx * .875, .99, sz * .225), m, sides=11, bevel=.002)
            k.cyl(.020, .03, (sx * .875, .015, sz * .225), BLACK, sides=11)
    ys = (.19, .69, 1.19, 1.69)
    for y in ys:                                              # wire
        for sz in (-1, 0, 1):
            k.tube([(-.875, y, sz * .225), (.875, y, sz * .225)], .005, m, 5)
        for sx in (-1, 1):
            k.tube([(sx * .875, y, -.225), (sx * .875, y, .225)], .005, m, 5)
        for i in range((34, 12, 6)[k.lod]):
            q = (33, 11, 5)[k.lod]
            k.box((.0035, .0035, .45), (-.85 + i * 1.70 / q, y + .004, 0), m, bevel=0)
        k.tube([(-.875, y - .035, .225)] + [(-.85 + i * .10, y - (.035 if i % 2 else .004), .225) for i in range(18)] + [(.875, y - .035, .225)], .0022, m, 4, fine=1)
    greens = ("5a8a34", "7a9a3c", "3f6a2c")

    def crate(x, y, what):
        for s in (-1, 1):
            for h in (.05, .13, .21):
                k.box((.36, .055, .008), (x, y + h, s * .175), PALE, bevel=.001)
                k.box((.008, .055, .34), (x + s * .176, y + h, 0), PALE, bevel=.001)
        k.box((.35, .008, .34), (x, y + .010, 0), PALE, bevel=0)
        for i in range(12 if k.lod < 2 else 5):
            px, pz = x - .115 + (i % 4) * .076, -.10 + (i // 4) * .10
            if what == "cabbage":
                if i < 6:
                    k.ball(.080, (x - .09 + (i % 3) * .09, y + .19, -.08 + (i // 3) * .16), LEAF.of(greens[i % 3]), 10, squash=(1, .85, 1))
            elif what == "carrots":
                k.tube([(px, y + .23 + .01 * (i % 3), -.14), (px + .01, y + .24, .10), (px + .01, y + .235, .15)], [.018, .013, .003], Mat("plastic", "d8701c"), 7)
            else:
                c = {"apples": ("b82a1c", "a8b83a"), "onions": ("b8783a", "c8944e"), "lemons": ("e0c02c", "d8b020")}[what][i % 2]
                k.ball(.041, (px, y + .205 + .012 * ((i * 5) % 3), pz), Mat("plastic", c), 9, squash=(1, .92, 1))
    stuff = ("cabbage", "milk", "apples", "beer", "box", "onions", "carrots", "pan", "eggs", "lemons", "beer", "box", "pan", "box", "milk", "eggs")
    for r, y in enumerate(ys):
        for c, x in enumerate((-.66, -.22, .22, .66)):
            w = stuff[(r * 4 + c + n * 5) % 16]
            y0, top = y + .006, .28 if r == 3 else .46
            if w in ("cabbage", "apples", "onions", "carrots", "lemons"):
                crate(x, y0, w)
            elif w == "beer":
                milk_crate(k, x, y0, 0, ("2d5fa0", "b8281c")[c % 2], 0, "bottles")
            elif w == "milk":
                for i in range(6):
                    jug(k, "milk", (x - .13 + (i % 2) * .22 - .02, y0, -.13 + (i // 2) * .13), 90)
            elif w == "eggs":
                for t in range(3):
                    k.box((.31, .030, .31), (x, y0 + .02 + t * .055, 0), Mat("cardboard", "8f8a80"), bevel=.006)
                for i in range(25 if k.lod == 0 else 9):
                    g = 5 if k.lod == 0 else 3
                    k.ball(.022, (x - .125 + (i % g) * .25 / (g - 1), y0 + .165, -.125 + (i // g) * .25 / (g - 1)), Mat("ceramic", ("e8dcc8", "d8b890")[(i * 7) % 3 == 0]), 8, squash=(1, 1.25, 1))
            elif w == "pan":
                for t in range(2 if top > .3 else 1):
                    k.box((.36, .14, .40), (x, y0 + .07 + t * .16, 0), m, bevel=.010)
                    k.box((.38, .008, .42), (x, y0 + .145 + t * .16, 0), m, bevel=.003)
                    k.tube([(x - .05, y0 + .15 + t * .16, 0), (x - .04, y0 + .158 + t * .16, 0), (x + .04, y0 + .158 + t * .16, 0), (x + .05, y0 + .15 + t * .16, 0)], .004, m, 5, fine=1)
                    k.box((.09, .035, .002), (x, y0 + .08 + t * .16, .2015), PAPER, bevel=0, fine=1)
                    k.text(("STOCK", "CHILI", "TUE", "NO!!")[(r + c + t) % 4], .016, (x, y0 + .08 + t * .16, .203), BLACK, font=SANS, depth=0, fine=2, res=1)
            else:
                h = min(top - .05, .34)
                k.box((.37, h, .38), (x, y0, 0), CARD, bevel=.003, foot=True)
                k.box((.06, .002, .382), (x, y0 + h + .001, 0), Mat("vinyl", "b09060"), bevel=0)
                k.pane(.16, .16, (x + .02, y0 + h * .5, .1905), ("stamp_fish", "stamp_box", "stamp_freight")[(r + c) % 3], fine=1)


# ------------------------------------------------------------------------------------------------------------ paper, and what is locked up
@f_("archive", 3)
def archive(k, n):
    """Everything anybody ever signed."""
    m = PAINT.of(("5a605a", "6a5f4e", "4a5058")[n])
    for x in (-.885, 0, .885):
        k.box((.028, 2.09, .44), (x, 1.045, 0), m, bevel=.002)
    ys = (.09, .59, 1.09, 1.59, 2.075)
    for y in ys:
        k.box((1.77, .022, .445), (0, y, 0), m, bevel=.002)
    for s in (-1, 1):
        k.box((.86, .010, .004), (s * .4425, 1.1, -.220), STEEL, (0, 0, 49 * s), bevel=0, fine=1)
        k.box((.86, 1.98, .003), (s * .4425, 1.08, -.219), m.shade(.7), bevel=0)
    words = ("1987 A-F", "TAXES", "PERMITS", "LOST", "CLAIMS", "1991", "PAYROLL", "BOATS", "KEEP", "DON'T", "EVIDENCE", "MISC", "MISC 2", "WATER", "DEEDS", "G-M")
    i = 0
    for r in range(4):
        for c in range(4):
            i += 1
            x, y0 = -.665 + c * .4425 + (.0 if c < 2 else .0), ys[r] + .011
            kind = (i * 7 + n * 3) % 9
            if kind == 0:
                continue
            if kind in (1, 5):                                # binders
                w = 0
                while w < .36:
                    t = k.r.choice((.035, .055, .075))
                    if w + t > .38:
                        break
                    col = k.r.choice(("1f2f4a", "3a3a3c", "7a2018", "2c4a34", "c8c0a8"))
                    k.box((t - .003, .315, .28), (x - .19 + w + t / 2, y0 + .1575, .04), PLASTIC.of(col), (0, 0, 0), bevel=.003)
                    k.box((t * .6, .10, .001), (x - .19 + w + t / 2, y0 + .20, .1808), PAPER, bevel=0, fine=1)
                    k.cyl(.009, .004, (x - .19 + w + t / 2, y0 + .06, .181), STEEL, (90, 0, 0), 10, fine=2)
                    w += t
                continue
            q = CARD.shade(k.r.uniform(.85, 1.15)) if kind % 3 else PAPER.of("d8d4c8")
            k.push((x + k.r.uniform(-.01, .01), y0, k.r.uniform(-.015, .02)), (0, k.r.uniform(-3, 3), 0))
            k.box((.36, .25, .37), (0, .125, 0), q, bevel=.003)
            k.box((.374, .065, .384), (0, .245, 0), q.shade(.95), bevel=.003)
            k.cut(k.rounded(.09, .028, .014), .002, (0, .175, .1856), BLACK, fine=0)
            k.box((.15, .06, .001), (0, .085, .1857), PAPER, bevel=0, fine=1)
            k.text(words[(i + n * 5) % 16], .024, (0, .076, .1865), BLACK, font=SANS, depth=0, width=.14, fine=1, res=1)
            if kind == 4 and r < 3:                          # a stack of folders on it
                for t in range(5):
                    k.box((.25, .012, .32), (k.r.uniform(-.02, .02), .285 + t * .013, 0), PAPER.of(("d8b878", "c8a868", "e0c890")[t % 3]), (0, k.r.uniform(-5, 5), 0), bevel=0)
            k.pop()


@f_("cage", 2)
def cage(k, n):
    """What the staff doesn't get to borrow."""
    m = ZINC
    for x in (-1.08, 0, 1.08):
        for z in (-.63, .63):
            k.box((.040, 2.08, .040), (x, 1.04, z), m, bevel=.003)
            k.box((.09, .006, .09), (x, .003, z), m, bevel=0, fine=1)
    for z in (-.63, .63):
        for y in (.05, 1.04, 2.07):
            k.box((2.16, .034, .030), (0, y, z), m, bevel=.002)
    for x in (-1.08, 1.08):
        for y in (.05, 1.04, 2.07):
            k.box((.030, .034, 1.24), (x, y, 0), m, bevel=.002)

    def mesh(w, h, at, turn):                                 # diamonds of wire
        k.push(at, turn)
        step = .085 if k.lod == 0 else .17 if k.lod == 1 else .34
        t = -h
        while t < w:
            for s in (1, -1):
                x0, y0 = t, 0
                if x0 < 0:
                    x0, y0 = 0, -t
                x1, y1 = t + h, h
                if x1 > w:
                    x1, y1 = w, w - t
                if y1 - y0 > .01:
                    a, b = (x0 - w / 2) * s, (x1 - w / 2) * s
                    k.tube([(a, y0 - h / 2, .003 * s), (b, y1 - h / 2, .003 * s)], .0022 * (1, 1.4, 2.2)[k.lod], m, 3, least=3, caps=False)
            t += step
        k.pop()
    for x in (-.54, .54):
        for y in (.545, 1.555):
            mesh(1.02, .96, (x, y, .63), (0, 0, 0))
    for x in (-1.08, 1.08):
        for y in (.545, 1.555):
            mesh(1.20, .96, (x, y, 0), (0, 90, 0))
    # the lock
    k.box((.11, .16, .050), (.06, 1.06, .640), CAST, bevel=.006)
    k.box((.060, .055, .030), (.06, 1.00, .645), BRASS, bevel=.006)
    k.tube([(.04, 1.028, .645), (.04, 1.060, .645), (.08, 1.060, .645), (.08, 1.028, .645)], .006, CHROME, 7)
    k.pane(.18, .13, (.54, 1.62, .640), "private")
    # inside
    for y in (.50, 1.05, 1.55):
        k.box((2.08, .022, .52), (0, y, -.34), RAW, bevel=.002)
    for i in range(9):
        x, r = -.84 + (i % 3) * .62 + k.r.uniform(-.05, .05), i // 3
        y = (.011, .511, 1.061)[r]
        h = (.32, .36, .30)[(i * 5 + n) % 3]
        if (i + n) % 4 == 1:
            carts = ["smokes_carton"] * 5
            for j in range(5):
                carton(k, carts[j], (x - .10 + (j % 2) * .02, y + j * .092 if y + j * .092 < y + .40 else y, -.30))
        elif (i + n) % 4 == 2:
            for j in range(6):
                bottle(k, SPIRITS[j], (x - .20 + j * .085, y, -.20 - .08 * (j % 2)))
        else:
            k.box((.46, h, .38), (x, y, -.34), CARD.shade(.9 + .05 * i % .3), bevel=.003, foot=True)
            k.pane(.20, .20, (x, y + h * .5, -.1495), ("stamp_box", "stamp_freight", "stamp_fish")[i % 3], fine=1)
    k.push((.55, 0, .25), (0, 18, 0))                         # something with a handle and a tarp
    k.soft((.62, .55, .42), (0, .28, 0), FABRIC.of("2f4a5a"), puff=.04, round_=.18, rough=.012, n=9)
    k.tube(k.arc(.25, 0, 180, 9, "xy", (0, .50, 0)), .010, FABRIC.of("c8a860"), 6, fine=1)
    k.pop()


@f_("press", 2)
def press(k, n):
    """It prints menus by day."""
    g = PAINT.of(("35574a", "4a5a68")[n])
    k.box((1.36, .14, .76), (0, .09, 0), CAST, bevel=.010)
    for x in (-.62, .62):
        k.box((.09, .74, .72), (x, .42, 0), g, bevel=.010)
    k.box((1.16, .56, .66), (0, .40, 0), g.shade(.85), bevel=.008)
    for i in range(9):
        k.box((.30, .010, .004), (.30, .26 + i * .024, .3325), BLACK, bevel=0, fine=1)
    k.box((1.38, .05, .78), (0, .80, 0), g, bevel=.008)
    # the rollers in their frame
    for z in (-.32, .32):
        k.cut([(-.62, 0), (.06, 0), (.06, .26), (-.04, .44), (-.24, .52), (-.50, .52), (-.62, .40)], .045, (0, .825, z), g, bevel=.008)
    rolls = [(-.34, .96, .110, CHROME), (-.12, .98, .100, Mat("rubber", "2a4a7a")), (-.24, 1.16, .095, CHROME), (-.42, 1.19, .050, RUBBER), (-.08, 1.15, .045, RUBBER), (-.50, 1.10, .035, CHROME), (-.33, 1.295, .038, RUBBER)]
    for x, y, r, m in rolls:
        k.cyl(r, .60, (x, y, 0), m, (90, 0, 0), 22, bevel=.004)
        k.cyl(r * .35, .74, (x, y, 0), STEEL, (90, 0, 0), 12, fine=1)
    for i, (x, y, r) in enumerate(((-.34, .96, .105), (-.12, .98, .095), (-.24, 1.16, .090))):       # gears on the outside
        q = max(int(26 * (1, .5, .3)[k.lod]), 8)
        o = []
        for t in range(q):
            for d, rr in ((.0, r * .92), (.3, r * 1.04), (.6, r * 1.04), (.9, r * .92)):
                a = TAU * (t + d) / q
                o.append((C(a) * rr, S(a) * rr))
        k.cut(o, .022, (x, y, .362), STEEL.shade(.8), bevel=0)
        k.cyl(.022, .03, (x, y, .372), CAST, (90, 0, 0), 12)
    # sheets in, sheets out
    for t in range(6):
        k.box((.44, .012, .56), (.40 + k.r.uniform(-.006, .006), .832 + t * .0125, k.r.uniform(-.006, .006)), PAPER.shade(1 - .04 * (t % 2)), (0, k.r.uniform(-1.2, 1.2), 0), bevel=0)
    k.sheet(.30, .56, lambda u, v: .92 + .035 * (1 - u) + .01 * S(u * 3), (.13, 0, 0), PAPER, nx=8, nz=2)
    for i in range(6):                                        # what came out
        k.pane(.13, .18, (.26 + (i % 3) * .14, .9015, -.14 + (i // 3) * .24), ("menu", "flyer_cat")[n], (-90, 0, 0), fine=0 if i < 3 else 1)
    k.box((.012, .10, .56), (.635, .87, 0), STEEL, bevel=.002)
    # what one turns and presses
    k.push((.02, 1.10, .385))
    k.tube(k.arc(.115, 0, 360, 20, "xy"), .010, CHROME, 8, close=True)
    for a in (0, 120, 240):
        k.tube([(0, 0, 0), (C(R(a)) * .115, S(R(a)) * .115, 0)], .007, CHROME, 6)
    k.cyl(.012, .06, (.10, .06, .03), BLACK, (90, 0, 0), 10)
    k.pop()
    k.box((.20, .15, .025), (-.45, .60, .338), PAINT.of("8a8d8c"), bevel=.004)
    for i, c in enumerate(("2f9a3c", "b8281c", "d8a020")):
        k.cyl(.016, .018, (-.51 + i * .06, .615, .355), PLASTIC.of(c), (90, 0, 0), 12)
    k.box((.014, .014, .006), (-.45, .565, .352), glow("30ff50", 2.5), bevel=0)
    k.text("MERIDIAN 46", .034, (.25, .60, .3325), PAINT.of("d8c890"), font=HEAVY, depth=.003, fine=1, res=1)
    for i, c in enumerate(("1a1a1c", "b8281c", "2d5fa0")):    # ink
        k.cyl(.045, .07, (.33 + i * .10, .015 + .035, .40), PAINT.of(c), sides=16)
        k.cyl(.047, .008, (.33 + i * .10, .087, .40), STEEL, sides=16, fine=1)


@f_("dark_sinks", 2)
def dark_sinks(k, n):
    """Three baths, a red lamp, and pictures of people who didn't know."""
    k.box((1.78, .045, .58), (0, .865, 0), OLD, bevel=.005)
    k.box((1.72, .10, .50), (0, .79, -.02), OLD.shade(.8), bevel=.003)
    for x in (-.82, .82):
        k.box((.07, .84, .50), (x, .42, -.02), OLD.shade(.8), bevel=.004)
    k.box((1.60, .025, .46), (0, .22, -.02), OLD.shade(.9), bevel=.003)
    for i, x in enumerate((-.62, -.40, -.16, .10, .36, .60)):
        if i % 3 == 2:
            jug(k, ("bleach", "coolant")[n], (x, .233, .02), 0)
        else:
            k.lathe([(0, 0), (.062, 0), (.064, .19), (.050, .22), (.022, .235), (.022, .262), (0, .262)], (x, .233, -.02), Mat("chrome", ("3a1c0c", "2a1408")[i % 2]), sides=16)
            k.box((.078, .070, .002), (x, .33, .0435), PAPER, bevel=0)
            k.text(("DEV", "STOP", "FIX", "BATH", "DEV 2", "FIX")[i], .020, (x, .322, .0455), RED, font=SANS, depth=0, width=.07, fine=1, res=1)
    for x, c, q in ((-.55, "a02a1c", "d8a86a"), (0, "d8d6cc", "c8d0c8"), (.55, "2a4a7a", "a8b8c8")):      # trays
        m = PLASTIC.of(c)
        for s in (-1, 1):
            k.box((.42, .055, .014), (x, .9155, .02 + s * .175), m, (s * 10, 0, 0), bevel=.003)
            k.box((.014, .055, .35), (x + s * .205, .9155, .02), m, (0, 0, -s * 10), bevel=.003)
        k.box((.41, .008, .35), (x, .892, .02), m, bevel=0)
        k.box((.392, .003, .336), (x, .920, .02), Mat("chrome", q, glass=True), bevel=0)
        k.pane(.17, .12, (x - .03, .912, .02), ("photo", "paint_orca", "tv_news")[int(x * 2 + 1) % 3], (-90, 0, k.r.uniform(-14, 14)), fine=1)
        for s in (-1, 1):                                    # tongs
            k.box((.006, .003, .20), (x + .12 + s * .008, .945, .11), PALE, (0, s * 3 + 20, 0), bevel=0, fine=1)
    # drying
    k.tube([(-.88, 1.47, -.10), (-.4, 1.440, -.10), (0, 1.432, -.10), (.4, 1.440, -.10), (.88, 1.47, -.10)], .003, FABRIC.of("c8b890"), 4)
    for s in (-1, 1):
        k.box((.035, 1.49, .035), (s * .87, .745, -.245), OLD, bevel=.003)
        k.box((.030, .030, .16), (s * .87, 1.47, -.17), OLD, bevel=.003)
    names = ("photo", "tv_news", "monitor_cctv", "paint_orca", "photo", "tv_game", "police_mdt")
    for i in range(7):
        x, y = -.70 + i * .225, 1.432 + abs(i - 3) * .006
        t = k.r.uniform(-5, 5)
        k.push((x, y, -.098), (k.r.uniform(-6, 6), 0, t))
        k.box((.150, .195, .0012), (0, -.105, 0), PAPER, bevel=0)
        k.pane(.130, .155, (0, -.098, .0012), names[(i + n * 2) % 7], tint=(.62, .60, .58))
        k.box((.010, .045, .012), (0, -.005, .002), PALE, bevel=.002)
        k.pop()
    # the enlarger's lamp, and the clock
    k.push((.66, 0, -.18))
    k.lathe([(.075, 0), (.078, .012), (.050, .10), (.022, .14), (0, .145)], (0, 1.115, 0), CAST, sides=18)
    k.ball(.036, (0, 1.105, 0), glow("ff1a0c", 3.5), 12)
    k.tube([(0, 1.255, 0), (0, 1.29, -.03), (0, 1.24, -.09), (0, .888, -.09)], .008, CAST, 7)
    k.pop()
    k.cyl(.055, .035, (-.05, .945, -.20), PLASTIC.of("d8d4c8"), (90, 0, 0), 18)
    k.pane(.090, .090, (-.05, .945, -.1815), "clock_face")
    k.tube([(.28, .888, -.24), (.28, 1.06, -.24), (.28, 1.10, -.19), (.28, 1.07, -.12)], .012, CHROME, 9)


@f_("dryer_stack", 2)
def dryer_stack(k, n):
    """Somebody's sock has been in there since May."""
    m = PAINT.of(("e0ded6", "c8c090")[n])
    for i, y in enumerate((.0, .965)):
        k.box((.755, .945, .68), (0, y + .485, -.02), m, bevel=.012)
        k.box((.70, .14, .012), (0, y + .865, .322), PAINT.of("3a3e42"), bevel=.004)
        k.pane(.30, .10, (-.17, y + .865, .3285), "washer_panel", fine=1)
        k.cyl(.034, .030, (.12, y + .865, .335), CHROME, (90, 0, 0), 18)
        k.box((.005, .024, .003), (.12, y + .872, .352), RED, bevel=0, fine=2)
        for j in range(3):
            k.box((.030, .018, .010), (.20 + j * .045, y + .865, .331), PLASTIC.of(("d8d8d0", "d8a020", "2f9a3c")[j]), bevel=.003, fine=1)
        k.push((0, y + .45, .320), (90, 0, 0))                # the door, and the wash behind it
        k.lathe([(.235, 0), (.242, .012), (.232, .030), (.180, .034), (.172, .026), (.172, .004)], (0, 0, 0), CHROME, sides=30)
        k.lathe([(.172, .016), (.12, -.006), (0, -.014)], (0, 0, 0), GLASS, sides=26)
        k.pop()
        k.lathe([(0, 0), (.172, 0)], (0, y + .45, .3215), Mat("chrome", "4a4e52"), (90, 0, 0), 26)
        for j in range(6):
            a = j * 1.1 + i
            k.ball(.052, (C(a) * .085, y + .385 + abs(S(a)) * .05, .322), Mat("knit", ("b8281c", "e0dcd0", "2d5fa0", "8a9a6a", "d8a86a", "3a3a40")[(j + n) % 6]), 8, squash=(1.2, .8, .16), fine=0 if j < 4 else 1)
        k.box((.018, .12, .030), (.215, y + .45, .352), CHROME, bevel=.005)
        k.box((.60, .06, .008), (0, y + .075, .3225), m.shade(.85), bevel=.003)
        for j in range(12):
            k.box((.003, .045, .003), (-.27 + j * .049, y + .075, .3275), BLACK, bevel=0, fine=2)
    if n == 1:
        k.push((-.12, .74, .338), (0, 0, -4))
        k.box((.20, .10, .002), (0, .06, 0), PAPER, bevel=0)
        k.text("EATS SOCKS", .022, (0, .05, .002), BLACK, font=SANS, depth=0, width=.18, fine=1, res=1)
        k.pop()


@f_("mop_corner", 2)
def mop_corner(k, n):
    """The one sink nobody argues about."""
    m = Mat("ceramic", "cfcbbd")
    for s in (-1, 1):
        k.box((.90, .52, .055), (0, .28, s * .205 + .0), m, bevel=.014)
        k.box((.055, .52, .40), (s * .4225, .28, 0), m, bevel=.014)
    k.box((.82, .30, .38), (0, .18, 0), m.shade(.75), bevel=0)
    k.cyl(.030, .006, (.08, .333, 0), CHROME, sides=16)
    k.box((.92, .03, .47), (0, .015, 0), CONCRETE, bevel=.006)
    k.box((.90, .60, .012), (0, .84, -.236), TILE, bevel=0)
    for i in range(4):
        k.box((.90, .003, .002), (0, .60 + i * .15, -.2295), CONCRETE.shade(.6), bevel=0, fine=1)
        k.box((.003, .60, .002), (-.3 + i * .2, .84, -.2295), CONCRETE.shade(.6), bevel=0, fine=1)
    for x, c in ((-.07, "2d5fa0"), (.07, "b8281c")):          # taps
        k.tube([(x, .92, -.23), (x, .92, -.175), (0, .93, -.165)], .013, BRASS, 9)
        k.push((x, .92, -.165), (90, 0, 0))
        k.lathe([(0, 0), (.014, 0), (.014, .018), (.030, .020), (.030, .030), (0, .032)], (0, 0, 0), PAINT.of(c), sides=8, least=6)
        k.pop()
    k.tube([(0, .93, -.17), (0, .96, -.10), (0, .94, -.03), (0, .87, -.02)], .014, BRASS, 10)
    k.tube([(0, .88, -.02), (.02, .74, .0), (.12, .56, .05), (.16, .48, .10)], .012, Mat("rubber", "7a2a20"), 8)
    # the bucket with its wringer
    y = PLASTIC.of("d8a41c")
    k.push((-.22, .335, .03), (0, 14, 0))
    k.box((.27, .28, .24), (0, .14, 0), y, bevel=.016, taper=(-.10, -.10))
    k.box((.26, .02, .23), (0, .262, 0), Mat("chrome", "5a5648"), bevel=0)
    k.box((.17, .15, .13), (.03, .33, -.02), y.shade(.85), bevel=.010, taper=(-.2, -.2))
    k.tube([(.11, .36, -.02), (.13, .52, .0), (.10, .60, .02)], .009, STEEL, 7)
    k.tube(k.arc(.15, 0, 180, 9, "xy", (0, .24, .10)), .005, STEEL, 6, fine=1)
    k.pop()
    # a mop, a broom
    k.tube([(.33, .36, .06), (.40, 1.47, -.17)], .0125, PALE, 9)
    for i in range(24 if k.lod == 0 else 10):
        a, r = i * 2.4, .035 + .05 * (i % 5) / 5
        k.tube([(.332, .47, .055), (.332 + C(a) * r * .7, .42, .055 + S(a) * r * .6), (.332 + C(a) * r, .352, .055 + S(a) * r)], [.006, .009, .006], KNIT.of(("c8c2b0", "b8b09a")[i % 2]), 4)
    k.box((.09, .035, .05), (.335, .475, .052), RED, (12, 0, -4), bevel=.008)
    k.tube([(.22, .36, -.10), (.20, 1.38, -.20)], .0115, PAINT.of("2d5fa0"), 9)
    k.box((.24, .035, .055), (.22, .47, -.115), RED.shade(.8), bevel=.006)
    for i in range(14 if k.lod == 0 else 6):
        q = 13 if k.lod == 0 else 5
        k.box((.010, .11, .040), (.115 + i * .21 / q, .405, -.115), PLASTIC.of("c8b060"), bevel=0, fine=0)
    k.box((.32, .018, .10), (-.27, 1.20, -.185), PALE, bevel=.003)
    for i, c in enumerate(("bleach", "wiper")):
        jug(k, c, (-.36 + i * .17, 1.209, -.180), 0)


# ---------------------------------------------------------------------------------------------------------------------- pastimes
@f_("ping_pong", 2)
def ping_pong(k, n):
    """The champion of the building is whoever says so."""
    top = PAINT.of(("1f4a6a", "1f5a3c")[n])
    for s in (-1, 1):
        k.box((1.285, .022, 1.44), (s * .648, .757, 0), top, bevel=.003)
        k.box((1.24, .045, .022), (s * .648, .724, .69), BLACK, bevel=.002)
        k.box((1.24, .045, .022), (s * .648, .724, -.69), BLACK, bevel=.002)
        k.box((.020, .0012, 1.44), (s * 1.280, .7686, 0), WHITE, bevel=0)
        for z in (-1, 1):
            k.box((1.285, .0012, .020), (s * .648, .7686, z * .710), WHITE, bevel=0)
        k.box((1.285, .0012, .006), (s * .648, .7686, 0), WHITE, bevel=0)
        for z in (-.52, .52):
            k.tube([(s * 1.05, .735, z), (s * 1.05, .035, z)], .017, STEEL, 9)
            k.tube([(s * 1.05, .40, z), (s * .70, .73, z)], .010, STEEL, 7)
            k.cyl(.035, .025, (s * 1.05, .035, z), RUBBER, (90, 0, 0), 14)
        k.tube([(s * 1.05, .20, -.52), (s * 1.05, .20, .52)], .012, STEEL, 7)
    for s in (-1, 1):
        k.box((.014, .17, .014), (0, .84, s * .715), CAST, bevel=.002)
        k.box((.05, .06, .035), (0, .745, s * .705), CAST, bevel=.004)
    k.tube([(0, .917, -.715), (0, .912, 0), (0, .917, .715)], .005, WHITE, 5)
    g = (48, 20, 8)[k.lod]
    for i in range(g + 1):
        k.box((.0014, .135, .0014 * (1, 1.6, 3)[k.lod]), (0, .845, -.70 + 1.40 * i / g), FABRIC.of("2a4a3a"), bevel=0)
    for j in range((6, 3, 2)[k.lod]):
        k.box((.0014, .0014 * (1, 1.6, 3)[k.lod], 1.40), (0, .782 + j * .13 / ((6, 3, 2)[k.lod] - 1), 0), FABRIC.of("2a4a3a"), bevel=0)
    for x, z, c, t in ((.72, .30, "b8281c", 30), (-.80, -.22, "1a1a1c", -140)):      # bats and a ball
        k.push((x, .768, z), (0, t, 0))
        k.push((0, .008, 0), (-90, 0, 0))
        k.cut([(C(TAU * i / 20) * .076, S(TAU * i / 20) * .080) for i in range(20)], .013, (0, 0, 0), Mat("rubber", c), bevel=.002)
        k.box((.030, .11, .020), (0, -.125, 0), WOOD.of("c49a5a"), bevel=.006)
        k.pop()
        k.pop()
    for x, z in ((.55, .12), (.60, -.45)):
        k.ball(.020, (x, .7885, z), PLASTIC.of("f0eee4" if z > 0 else "e08a20"), 12)


@f_("dart_wall", 2)
def dart_wall(k, n):
    """Everything round it has been hit more often."""
    for i in range(5):
        k.box((.198, 1.00, .022), (-.40 + i * .20, 1.43, -.045), OLD.shade((1.1, .9, 1.0)[i % 3]), bevel=.003)
    for y in (.93, 1.93):
        k.box((1.0, .035, .035), (0, y, -.040), OLD.shade(.7), bevel=.004)
    for i in range(26):                                       # the ones that missed
        a, r = k.r.uniform(0, TAU), k.r.uniform(.26, .42)
        k.cyl(.0022, .002, (C(a) * r, 1.50 + S(a) * r * .9, -.0338), BLACK, (90, 0, 0), 5, bevel=0, fine=1)
    k.lathe([(0, 0), (.232, 0), (.236, .006), (.236, .032), (.226, .038), (0, .038)], (0, 1.50, -.034), Mat("rubber", "141416"), (90, 0, 0), 36)
    k.pane(.452, .452, (0, 1.50, .0045), "dartboard")
    if k.lod == 0:
        for r in (.017, .038, .106, .114, .168, .176):
            k.tube(round_(0, 1.50, .0055, r, 30, "xy"), .0009, STEEL, 3, close=True, least=3, fine=1)
    for s in (-1, 1):                                         # the doors, with the score
        k.push((s * .245, 1.50, -.012), (0, -s * 12, 0))
        k.box((.225, .47, .016), (s * .115, 0, .0), OLD.shade(1.3), bevel=.003)
        k.box((.185, .40, .004), (s * .115, 0, .0095), PAINT.of("1c211e"), bevel=0)
        for i, t in enumerate((("HOME", "501", "360", "241", "60") if s < 0 else ("THEM", "501", "420", "401", "OK?"))):
            k.text(t, .028 if i == 0 else .034, (s * .115, .145 - i * .072, .0125), PAPER.of("e0dccf"), font="C:/Windows/Fonts/segoepr.ttf", depth=0, fine=1, res=1)
        k.pop()
    for x, y, c in ((.035, 1.545, "b8281c"), (-.052, 1.49, "2d7fc0"), (.10, 1.40, "b8281c")):
        k.push((x, y, .004), (k.r.uniform(-8, 4), k.r.uniform(-8, 8), 0))
        k.cyl(.0012, .022, (0, 0, .010), STEEL, (90, 0, 0), 5, bevel=0)
        k.cyl(.0040, .036, (0, 0, .036), BRASS, (90, 0, 0), 9)
        for a in (0, 90):
            k.box((.026, .001, .026), (0, 0, .068), PLASTIC.of(c), (0, 0, a + 45), bevel=0)
        k.pop()
    k.box((.22, .030, .040), (-.36, 1.02, -.012), OLD.shade(1.2), bevel=.004)
    for i in range(3):
        k.cyl(.004, .05, (-.43 + i * .06, 1.05, -.008), BRASS, sides=8, fine=1)


# ------------------------------------------------------------------------------------------------------------- machines that hum
@f_("server_row", 2)
def server_row(k, n):
    """Nobody upstairs knows what it computes."""
    for c, x in enumerate((-.37, .37)):
        k.box((.70, 1.96, .72), (x, .99, -.03), Mat("vinyl", "141619"), bevel=.006)
        for s in (-1, 1):
            k.box((.035, 1.90, .020), (x + s * .315, .99, .338), PAINT.of("2a2d31"), bevel=.003)
            for i in range(19):
                k.box((.006, .006, .002), (x + s * .315, .12 + i * .10, .3485), BLACK, bevel=0, fine=2)
        y = .10
        i = 0
        while y < 1.84:
            u = (1, 2, 1, 4, 1, 2, 3)[(i * 3 + c * 2 + n) % 7]
            h = u * .0445
            if y + h > 1.88:
                break
            kind = (i * 5 + c + n) % 6
            m = PAINT.of(("23262a", "3a3e44", "1a1c1f", "6a6e72")[(i + c) % 4])
            k.box((.60, h - .004, .020), (x, y + h / 2, .335), m, bevel=.002)
            if kind in (0, 3) and u >= 2:                     # disks
                q = 8 if k.lod < 2 else 4
                for j in range(q):
                    k.box((.56 / q - .006, h - .018, .010), (x - .28 + .56 / q * (j + .5), y + h / 2, .348), Mat("steel", "7a7f84"), bevel=.002)
                    k.box((.005, .005, .002), (x - .28 + .56 / q * (j + .5) - .02, y + h - .016, .3535), glow("30ff60" if (j * 7 + i) % 5 else "ffb020", 3), bevel=0, fine=0)
            elif kind == 1:                                   # a switch, with its wires
                for j in range(12):
                    k.box((.014, .012, .004), (x - .24 + j * .040, y + h / 2, .3465), BLACK, bevel=0, fine=1)
                    if (j * 3 + i) % 4:
                        col = ("2d7fc0", "d8a020", "c23b22", "3a9a4a", "8a8d90")[(j + i) % 5]
                        px = x - .24 + j * .040
                        k.tube([(px, y + h / 2, .348), (px, y + h / 2 - .01, .366), (px + .02 * (j - 6), max(y - .05, .08), .362), (x + (.29 if j > 5 else -.29), max(y - .10 - .012 * j, .07), .352)], .0028, PLASTIC.of(col), 4, fine=0 if j % 3 == 0 else 1)
            else:
                k.box((.40, h * .5, .004), (x + .05, y + h / 2, .3455), Mat("cast", "0c0d0e"), bevel=0)
                for j in range(3):
                    k.box((.006, .006, .002), (x - .27 + j * .014, y + h / 2, .346), glow(("30ff60", "3090ff", "ffb020")[(j + i) % 3], 3), bevel=0)
            y += h + (.0445 if i % 4 == 3 else 0)
            i += 1
        if c == n:                                            # one of them has a door still
            k.box((.62, 1.80, .006), (x, .98, .378), GLASS, bevel=0)
            for s in (-1, 1):
                k.box((.030, 1.84, .014), (x + s * .315, .98, .378), CAST, bevel=.002)
                k.box((.66, .030, .014), (x, .98 + s * .905, .378), CAST, bevel=.002)
            k.box((.018, .14, .024), (x + .315, 1.02, .394), CHROME, bevel=.004)
        k.box((.62, .05, .02), (x, .045, .335), PAINT.of("2a2d31"), bevel=.003)
        k.text(("RACK A", "RACK B")[c], .030, (x, 1.905, .3315), WHITE, font=SANS, depth=0, fine=1, res=1)
    k.tube([(-.60, 1.965, -.2), (-.55, 1.985, -.1), (.55, 1.985, -.1), (.6, 1.965, -.2)], .014, BLACK, 7)
    k.pane(.13, .10, (.52, .30, .3465), "danger", fine=1)


# --------------------------------------------------------------------------------------------------------------------- the attic
@f_("trunk", 3)
def trunk(k, n):
    """Came over on a ship. Hasn't been opened by anybody who will say so."""
    hide = LEATHER.of(("4a2e1a", "2c3a34", "5a2a20")[n])
    k.box((.98, .34, .53), (0, .185, 0), hide, bevel=.008)
    lid = []                                                  # its lid is a barrel's
    for x in (-.49, .49):
        lid.append([(x, .375, .265)] + [(x, .375 + .20 * S(R(a)) ** .8, .265 * C(R(a))) for a in (15, 40, 65, 90, 115, 140, 165)] + [(x, .375, -.265)])
    k.loft([lid[0], lid[1]], hide.shade(1.08), angle=50)
    brass = Mat("chrome", "a8843c")
    for x in (-.46, -.17, .17, .46):                          # wooden ribs over it
        k.tube([(x, .38, .272)] + [(x, .377 + .207 * S(R(a)) ** .8, .270 * C(R(a))) for a in (15, 40, 65, 90, 115, 140, 165)] + [(x, .38, -.272)], .015, OLD, 6, flat=.6)
        k.box((.034, .34, .012), (x, .185, .272), OLD, bevel=.003)
        for y in (.05, .18, .32):
            k.screw((x, y, .279), .007, brass)
        for a in (30, 65, 90, 115):
            k.ball(.0065, (x, .390 + .207 * S(R(a)) ** .8, .270 * C(R(a))), brass, 6, fine=1)
    for y in (.030, .355, .395):
        k.box((.995, .024, .006), (0, y, .268), brass, bevel=.001)
        k.box((.006, .024, .53), (.4925, y, 0), brass, bevel=.001)
        k.box((.006, .024, .53), (-.4925, y, 0), brass, bevel=.001)
    for sx in (-1, 1):
        for y in (.045, .335):
            k.box((.075, .075, .010), (sx * .455, y, .272), brass, bevel=.004)
        k.tube([(sx * .497, .25, -.075), (sx * .520, .235, -.055), (sx * .520, .235, .055), (sx * .497, .25, .075)], .011, LEATHER.of("2a1a10"), 8)
    k.box((.11, .12, .010), (0, .345, .277), brass, bevel=.004)
    k.cut([(C(TAU * i / 12) * .009, S(TAU * i / 12) * .009 + .006) for i in range(12)], .002, (0, .335, .283), BLACK, fine=1)
    k.box((.045, .075, .012), (0, .400, .283), brass, bevel=.004)
    for sx in (-.30, .30):
        k.box((.035, .11, .008), (sx, .375, .277), LEATHER.of("2a1a10"), bevel=.002)
        k.box((.044, .032, .010), (sx, .350, .281), brass, bevel=.003, fine=1)
    for i, (x, y, t) in enumerate(((-.31, .20, 8), (.05, .15, -6), (.31, .22, 11))):          # where it has been
        k.pane(.13, .10, (x, y, .2665), ("sticker_0", "ferry", "sticker_3", "stamp_freight", "sticker_5", "sticker_1", "sticker_2", "stamp_fish", "sticker_4")[(i + n * 3) % 9], (0, 0, t), fine=0 if i == 0 else 1)
    k.text(("E. ASKELAND", "M. OYE", "THE COLONEL")[n], .030, (0, .255, .2665), PAINT.of("d8c8a0"), font=HEAVY, depth=0, fine=1, res=1)
    for sx in (-1, 1):
        for sz in (-1, 1):
            k.cyl(.016, .022, (sx * .43, .010, sz * .21), CAST, sides=9, bevel=0)


@f_("sheeted", 3)
def sheeted(k, n):
    """A sofa. A piano. Or somebody sitting very still."""
    cloth = FABRIC.of(("d2cdbe", "c8c6bc", "d8cfb8")[n])

    def over(u, v):
        x, z = u * .84, v * .47
        if n == 0:                                            # a sofa: arms, a back, a seat
            h = .52
            if z < -.10:
                h = max(h, 1.00 - max(0, (z + .16)) * 2.0)
            if abs(x) > .58:
                h = max(h, .72)
            edge = min(.84 - abs(x), .47 - abs(z))
        elif n == 1:                                          # a round table with chairs on it
            r = math.hypot(x / .80, z / .45)
            h = .78 + (.22 if abs(x + .25) < .16 and z < .1 else 0) + (.17 if abs(x - .30) < .15 and z > -.2 else 0)
            edge = (1 - r) * .45
        else:                                                 # an upright piano and a stool
            h = 1.0 if z < .02 else (.72 if z < .22 else .50 if abs(x) < .28 else .30)
            edge = min(.84 - abs(x), .47 - abs(z))
        soft = .5 + .5 * math.tanh((edge - .035) * 38)
        sway = .014 * S(x * 13 + z * 7) + .010 * S(z * 21 - x * 5)
        return .012 + max(h - .012, 0) * soft + sway * soft
    # Smoothed: cloth spans what is under it.
    def lies(u, v):
        got = 0
        for du, dv, w in ((0, 0, .34), (.05, 0, .12), (-.05, 0, .12), (0, .08, .12), (0, -.08, .12), (.08, .12, .09), (-.08, -.12, .09)):
            got += over(max(min(u + du, 1), -1), max(min(v + dv, 1), -1)) * w
        side = min(.84 - abs(u * .84), .47 - abs(v * .47))        # it falls in folds
        return max(got * (1 + .30 * math.exp(-((side - .035) / .045) ** 2) * S((u * .84 if abs(v) > abs(u) * .9 else v * .47) * 62)), .006)
    k.sheet(1.68, .94, lies, (0, 0, 0), cloth, nx=84, nz=40)
    if n == 0:
        for x in (-.62, .62):
            k.cyl(.024, .06, (x, .03, .36), OLD, sides=10)
    k.box((.09, .05, .001), (.52, lies(.62, .62) * .55 + .1, .462), PAPER, (0, 0, 8), bevel=0, fine=1) if n == 1 else None


@f_("rocking_horse", 2)
def rocking_horse(k, n):
    """It moves when nobody is up there, says the smallest of them."""
    coat = PAINT.of(("dcd6c8", "7a4a2a")[n])
    mane = KNIT.of(("3a2a1c", "d8c8a0")[n])
    for s in (-1, 1):                                         # rockers
        k.tube([(-.43, .110, s * .13), (-.30, .050, s * .13), (-.10, .022, s * .13), (.10, .022, s * .13), (.30, .050, s * .13), (.43, .110, s * .13)], .019, RED, 8)
    for x in (-.27, .25):
        k.box((.05, .020, .28), (x, .062, 0), RED.shade(.8), bevel=.004)

    def limb(pts, rs, m=coat, sides=12, flat=1.0):
        k.tube(pts, rs, m, sides, flat=flat)
    limb([(-.32, .50, 0), (-.28, .515, 0), (-.16, .510, 0), (0, .495, 0), (.14, .510, 0), (.24, .53, 0), (.285, .54, 0)], [.03, .095, .112, .108, .112, .095, .03], sides=18)
    limb([(.16, .54, 0), (.25, .64, 0), (.30, .76, 0), (.32, .83, 0)], [.090, .078, .058, .045], sides=14)
    limb([(.27, .845, 0), (.315, .855, 0), (.38, .815, 0), (.425, .765, 0), (.438, .745, 0)], [.030, .054, .043, .036, .018], sides=14)
    for s in (-1, 1):
        k.tube([(.285, .885, s * .024), (.290, .935, s * .028)], [.014, .003], coat, 7)
        k.ball(.0095, (.345, .855, s * .040), BLACK, 9)
        k.ball(.005, (.430, .765, s * .019), BLACK, 6, fine=1)
        limb([(.20, .47, s * .065), (.27, .33, s * .10), (.29, .20, s * .12), (.30, .085, s * .13)], [.045, .032, .024, .022])
        limb([(-.22, .48, s * .065), (-.30, .36, s * .10), (-.28, .22, s * .12), (-.31, .085, s * .13)], [.052, .036, .024, .022])
        for x in (.30, -.31):
            k.cyl(.026, .035, (x, .080, s * .13), BLACK, sides=12)
        k.tube([(.425, .785, s * .030), (.36, .74, s * .052), (.24, .70, s * .080), (.13, .64, s * .06)], .0045, LEATHER.of("2a1a10"), 5)      # reins
        k.tube([(.02, .60, s * .10), (.02, .50, s * .122), (.03, .40, s * .125)], .006, LEATHER.of("2a1a10"), 5)
        k.tube(k.arc(.030, 0, 360, 12, "xy", (.03, .37, s * .125)), .005, BRASS, 6, close=True, fine=1)
        for i in range(4):                                    # dapples
            k.cyl(.014 + .004 * (i % 2), .003, (-.20 + i * .10, .53 + .02 * (i % 2), s * .108), coat.shade(.78), (90, 0, 0), 9, bevel=0, fine=1)
    for i in range(18 if k.lod == 0 else 8):                  # its mane and its tail, what is left of them
        t = i / (17 if k.lod == 0 else 7)
        x, y = .16 + .13 * t, .66 + .25 * t
        s = 1 if i % 2 else -1
        k.tube([(x, y, 0), (x - .030, y - .02, s * .045), (x - .035, y - .095, s * .062)], [.009, .010, .003], mane, 5)
    for i in range(9):
        k.tube([(-.31, .55, 0), (-.39, .52, .010 * (i - 4)), (-.42 + .006 * (i % 3), .34 + .02 * (i % 4), .009 * (i - 4))], [.010, .011, .003], mane, 5, fine=0 if i % 2 == 0 else 1)
    k.tube([(.425, .785, 0), (.418, .80, .034), (.39, .765, .0), (.418, .80, -.034)], .005, LEATHER.of("2a1a10"), 5, close=True, fine=1)
    k.soft((.21, .055, .23), (.0, .605, 0), A, puff=.3, round_=.5, n=7, dent=lambda x, y, z: .010 * (1 - z * z))
    k.tube([(.095, .625, -.05), (.105, .650, 0), (.095, .625, .05)], .012, A.shade(.8), 7)
    k.tube([(-.09, .625, -.06), (-.105, .655, 0), (-.09, .625, .06)], .013, A.shade(.8), 7)
    k.tube([(.285, .735, -.13), (.285, .735, .13)], .012, PALE, 9)


@f_("easel", 4)
def easel(k, n):
    """Not finished. It was not finished last winter either."""
    m = RAW.of("b8925c")
    for s in (-1, 1):
        k.tube([(s * .40, .012, .18), (s * .16, 1.70, -.06)], .018, m, 6)
        k.cyl(.024, .012, (s * .40, .010, .18), RUBBER, sides=8, fine=1)
    k.tube([(0, .012, -.33), (0, 1.52, -.075)], .017, m, 6)
    k.box((.050, 1.62, .022), (0, .93, .045), m, (-8, 0, 0), bevel=.003)
    k.box((.66, .040, .024), (0, .40, .125), m, (-8, 0, 0), bevel=.004)
    k.box((.78, .034, .085), (0, .715, .118), m, (-8, 0, 0), bevel=.004)
    k.box((.10, .045, .060), (0, 1.63, -.035), m, (-8, 0, 0), bevel=.004)
    k.cyl(.016, .045, (0, .70, .165), BRASS, (90, 0, 0), 10, fine=1)
    k.push((0, 1.10, .088), (-8, 0, 0))                       # the canvas, stapled round its sides
    w, h = ((.82, .66), (.56, .74), (.82, .66), (.66, .70))[n]
    y = (h - .74) / 2 + .015
    k.box((w, h, .022), (0, y, 0), FABRIC.of("ded8c6"), bevel=.003)
    k.pane(w - .006, h - .006, (0, y, .0125), ("paint_land", "photo", "paint_orca", "paint_abstract")[n])
    for i in range(7 if k.lod == 0 else 0):                   # thick where he got angry
        x0, y0 = k.r.uniform(-w * .36, w * .30), y + k.r.uniform(-h * .36, h * .3)
        c = (("c8b060", "4a7a8a", "e0d8c0"), ("c89078", "3a2a28", "e8d0b0"), ("e0e4e4", "1c3a50", "88a8b0"), ("c23b22", "e0b020", "1f3a6a"))[n][i % 3]
        k.tube([(x0, y0, .0135), (x0 + .05, y0 + .012, .0155), (x0 + .11, y0 - .004, .0135)], [.004, .011, .005], Mat("plastic", c), 6, flat=.35, fine=1)
    k.pop()
    for i in range(3):                                        # brushes in the tray
        k.tube([(-.24 + i * .10, .742, .140), (-.08 + i * .12, .742, .150)], [.003, .0055], WOOD.of(("b8281c", "2a2a2c", "c8a060")[i]), 6)
        k.tube([(-.08 + i * .12, .742, .150), (-.045 + i * .12, .742, .152)], [.0065, .002], KNIT.of("4a3424"), 6, fine=1)
    k.push((-.10, .006, .24), (-90, 0, 0))
    k.cut([(C(TAU * i / 18) * (.135 + .014 * S(i * .9)), S(TAU * i / 18) * .095) for i in range(18)], .006, (0, 0, .003), WOOD.of("a8713f"), bevel=.001)
    for i, c in enumerate(("c23b22", "e0b020", "2d5fa0", "e8e6dc", "2f7a3c", "1a1a1c")):
        k.ball(.014, (C(i * .8 - .4) * .092, S(i * .8 - .4) * .062, .008), Mat("plastic", c), 8, squash=(1.2, .9, .45))
    k.pop()
    k.lathe([(0, 0), (.036, 0), (.038, .095), (.033, .10), (.033, .008), (0, .008)], (.24, 0, .24), GLASS, sides=16)
    k.cyl(.0325, .055, (.24, .036, .24), Mat("chrome", "6a7a74", glass=True), sides=14, bevel=0, fine=1)
    for i in range(3):
        k.tube([(.24, .012, .24), (.24 + .05 * C(i * 2.1), .19 + .015 * i, .24 + .045 * S(i * 2.1))], [.004, .0055], WOOD.of(("c8a060", "2a2a2c", "b8281c")[i]), 6)
        k.ball(.0095, (.24 + .055 * C(i * 2.1), .205 + .015 * i, .24 + .050 * S(i * 2.1)), KNIT.of("4a3424"), 7, squash=(.8, 1.7, .8))
    for i in range(12):                                       # and what fell down
        k.cyl(k.r.uniform(.006, .022), .0012, (k.r.uniform(-.38, .38), .0008, k.r.uniform(.02, .32)), Mat("plastic", ("c23b22", "e0b020", "2d5fa0", "e8e6dc")[i % 4]), sides=9, bevel=0, fine=1)


@f_("cloth_rolls", 3)
def cloth_rolls(k, n):
    """Bolts of it, and the good wool on the bottom, where nobody looks."""
    m = PALE
    for x in (-.775, .775):
        k.box((.036, 1.86, .47), (x, .93, 0), m, bevel=.004)
    ys = (.12, .72, 1.32)
    for y in ys + (1.85,):
        k.box((1.52, .030, .47), (0, y, 0), m.shade(1.06), bevel=.003)
    k.box((1.52, .10, .02), (0, .055, .20), m.shade(.85), bevel=.002)
    k.box((1.52, 1.74, .006), (0, .98, -.23), m.shade(.7), bevel=0)
    cols = ("7a2430", "2a3f5a", "c8b48a", "3f5a3c", "8a6a9a", "c87a3c", "d8d4c8", "3a3a40", "a8a030", "2f6a6a")
    i = n * 3
    for y in ys:
        for layer, zs in enumerate(((-.13, .015, .155), (-.06, .085))):
            for z in zs:
                i += 1
                r = k.r.uniform(.058, .070)
                l = k.r.uniform(1.24, 1.42)
                x = k.r.uniform(-.03, .03)
                h = y + .016 + r + layer * .118
                c = (A, B, CLOTH)[i % 3] if i % 2 else FABRIC.of(cols[i % 10])
                k.cyl(r, l, (x, h, z), c, (0, 0, 90), 18, bevel=.004)
                for s in (-1, 1):                             # the tube in the middle, the turns of the cloth
                    k.cyl(.021, .02, (x + s * (l / 2 + .006), h, z), CARD, (0, 0, 90), 11, fine=0)
                    if k.lod == 0:
                        for q in (.034, .046):
                            k.tube([(x + s * (l / 2 + .0008), h + S(TAU * t / 14) * q, z + C(TAU * t / 14) * q) for t in range(14)], .0012, c.shade(.6), 3, close=True, least=3, fine=1)
                if i % 3 == 0:                                # stripes or checks
                    for t in range(12):
                        k.cyl(r + .0007, .018, (x - l * .46 + t * l * .083, h, z), c.shade(.55 if i % 2 else 1.7), (0, 0, 90), 18, bevel=0, open_=True, fine=1)
                k.box((.050, .034, .001), (x + l * .36, h - .01, z + r + .004), PAPER, (-8, 0, k.r.uniform(-9, 9)), bevel=0, fine=1)
    k.loft([[(-.18, 1.40 - .0, .222), (.34, 1.40, .222), (.34, 1.40, .226), (-.18, 1.40, .226)], [(-.18, 1.30, .238), (.33, 1.30, .240), (.33, 1.30, .243), (-.18, 1.30, .241)], [(-.17, 1.12, .232), (.35, 1.09, .236), (.35, 1.09, .239), (-.17, 1.12, .235)]], B.shade(.95), angle=60)


@f_("sewing_table", 2)
def sewing_table(k, n):
    """Hems, zippers, and one wedding dress nobody came back for."""
    k.box((1.18, .034, .60), (0, .735, 0), WOOD.of(("a8713f", "6a4424")[n]), bevel=.006)
    for i in range(20):                                       # inches along the front edge
        k.box((.0014, .001, .018 if i % 4 else .034), (-.55 + i * .0508, .7525, .285), BLACK, bevel=0, fine=2)
    for s in (-1, 1):                                         # cast iron with a lot of air in it
        x = s * .50
        k.tube([(x, .715, -.24), (x, .40, -.12), (x, .40, .12), (x, .715, .24)], .013, CAST, 7)
        k.tube([(x, .40, -.12), (x, .03, -.25)], .013, CAST, 7)
        k.tube([(x, .40, .12), (x, .03, .25)], .013, CAST, 7)
        k.tube(k.arc(.085, 0, 360, 16, "zy", (x, .545, 0)), .008, CAST, 6, close=True)
        k.tube(k.arc(.055, 0, 360, 14, "zy", (x, .255, 0)), .007, CAST, 6, close=True, fine=1)
        k.tube([(x, .22, -.17), (x, .20, 0), (x, .22, .17)], .010, CAST, 6)
        for z in (-.25, .25):
            k.cyl(.020, .024, (x, .022, z), CAST, (0, 0, 90), 11)
    k.tube([(-.50, .21, 0), (.50, .21, 0)], .012, CAST, 7)
    k.box((.30, .014, .20), (0, .085, .10), CAST, (14, 0, 0), bevel=.003)
    for i in range(6):
        k.box((.26, .018, .008), (0, .097 + .0062 * (3 - i), .025 + i * .030), CAST.shade(1.3), (14, 0, 0), bevel=0, fine=1)
    k.push((.36, .30, -.05), (0, 90, 0))
    k.tube(k.arc(.165, 0, 360, 24, "xy"), .010, CAST, 7, close=True)
    for a in range(0, 360, 60):
        k.tube([(0, 0, 0), (C(R(a)) * .165, S(R(a)) * .165, 0)], .005, CAST, 5, fine=1)
    k.pop()
    for q in (-.012, .012):
        k.tube([(.36, .46, -.05 + q * 6), (.36, .84, -.03 + q * 3)], .0035, LEATHER.of("3a2414"), 5)
    # the machine: black and gold
    b = Mat("chrome", "0e0f12")
    k.push((.10, .752, -.02))
    k.box((.42, .034, .175), (0, .017, 0), b, bevel=.008)
    k.loft([[(.135 + .042 * C(TAU * i / 14), y, .050 * S(TAU * i / 14)) for i in range(14)][::-1] for y in (.030, .070, .150, .200)], b)
    k.tube([(.150, .215, 0), (.08, .235, 0), (-.04, .232, 0), (-.13, .225, 0)], [.050, .044, .036, .038], b, 14)
    k.box((.055, .165, .060), (-.150, .185, 0), b, bevel=.012)
    k.tube([(-.150, .10, 0), (-.150, .038, 0)], .0035, CHROME, 6)
    k.box((.030, .006, .024), (-.150, .040, .004), CHROME, bevel=.002)
    k.cyl(.052, .020, (.212, .215, 0), CHROME, (0, 0, 90), 22)
    k.cyl(.018, .05, (.215, .215, 0), b, (0, 0, 90), 12, fine=1)
    k.box((.060, .100, .003), (-.150, .185, .0315), Mat("chrome", "c8a04c"), bevel=.001, fine=1)
    k.text("ALDER", .030, (.0, .222, .0450), Mat("chrome", "c8a04c"), font="C:/Windows/Fonts/segoescb.ttf", depth=.001, fine=1, res=2)
    for z in (-.080, .080):
        k.box((.39, .001, .004), (0, .0345, z), Mat("chrome", "c8a04c"), bevel=0, fine=1)
    k.cyl(.004, .06, (.10, .30, 0), CHROME, sides=6, fine=1)
    k.lathe([(0, 0), (.018, 0), (.018, .004), (.013, .006), (.013, .040), (.018, .042), (.018, .046), (0, .046)], (.10, .280, 0), B, sides=14)
    k.tube([(.10, .315, .013), (-.02, .285, .03), (-.13, .275, .035), (-.150, .06, .005)], .0008, B, 3, fine=1, least=3)
    k.pop()

    def runs(u, v):                                           # what is under the needle, and over the edge
        z = v * .30
        return .764 + .010 * S(u * 8 + v * 3) * (1 if z < .24 else .2)
    k.sheet(.44, .52, runs, (-.30, 0, .03), CLOTH, nx=14, nz=10)
    k.loft([[(-.52 + .44 * t, y, z + .012 * S(t * 17)) for t in (0, .14, .28, .42, .56, .70, .85, 1)] + [(-.52 + .44 * t, y, z + .012 * S(t * 17) - .004) for t in (1, .85, .70, .56, .42, .28, .14, 0)] for y, z in ((.772, .285), (.750, .308), (.62, .306), (.47, .300))], CLOTH.shade(.95), angle=60)
    for i in range(7):                                        # spools
        k.lathe([(0, 0), (.017, 0), (.017, .004), (.012, .006), (.012, .034), (.017, .036), (.017, .040), (0, .040)], (.30 + (i % 4) * .044, .752, .17 + (i // 4) * .05), Mat("knit", ("c23b22", "2d5fa0", "e0b020", "e8e6dc", "2f7a3c", "1a1a1c", "c87a9a")[i]), sides=12, fine=0 if i < 4 else 1)
    k.ball(.035, (.50, .775, .06), FABRIC.of("b8281c"), 12, squash=(1, .75, 1))
    for i in range(8):
        a = i * 2.4
        k.tube([(.50 + C(a) * .015, .79, .06 + S(a) * .015), (.50 + C(a) * .034, .822, .06 + S(a) * .034)], .0008, STEEL, 3, fine=2, least=3)
    k.push((.44, .756, .24), (0, 60, 0))                      # shears
    for s in (-1, 1):
        k.box((.012, .004, .13), (s * .004, .002 + .002 * s, .06), CHROME, (0, s * 7, 0), bevel=0, fine=1)
        k.tube(k.arc(.022, 0, 360, 12, "xz", (s * .024, .003, -.045)), .0045, BLACK, 6, close=True, fine=1)
    k.pop()


@f_("grow_bed", 3)
def grow_bed(k, n):
    """Tomatoes, says the note on the door."""
    m = RAW.of("a88a5c")
    for s in (-1, 1):
        for i in range(3):
            k.box((1.58, .092, .024), (0, .20 + i * .096, s * .372), m.shade(1 + .08 * (i % 2)), bevel=.003)
            k.box((.024, .092, .72), (s * .778, .20 + i * .096, 0), m.shade(1.04), bevel=.003)
        for x in (-.74, .74):
            k.box((.05, .46, .05), (x, .23, s * .335), m.shade(.85), bevel=.003)
    k.box((1.53, .02, .72), (0, .16, 0), m.shade(.7), bevel=0)
    k.sheet(1.53, .72, lambda u, v: .415 + .010 * S(u * 23) * S(v * 11), (0, 0, 0), Mat("carpet", "2a1c12"), nx=20, nz=8)
    k.tube([(-.76, .445, -.20), (.70, .445, -.20), (.70, .445, .20), (-.70, .445, .20)], .008, BLACK, 7)      # water, a drop at a time
    spec = (("4a7a34", .15), ("5a8a3c", .13), ("3c6a2e", .16))[n]
    for c in range(4 if k.lod < 2 else 4):
        for r in range(2):
            x, z = -.56 + c * .373 + k.r.uniform(-.02, .02), -.17 + r * .34
            h = k.r.uniform(.52, .74) * (1, .8, 1.05)[n]
            top = Vector_((x + k.r.uniform(-.03, .03), .42 + h, z + k.r.uniform(-.03, .03)))
            k.tube([(x, .41, z), (x + .01, .42 + h * .5, z), top], [.0085, .006, .003], LEAF.of("6a7a3c"), 6)
            rows = (9, 6, 4)[k.lod]
            for j in range(rows):
                t = .12 + .86 * j / (rows - 1)
                a = j * 2.4 + c + r
                long = spec[1] * (1.25 - .75 * t)
                y = .42 + h * t
                g = LEAF.of(spec[0]).shade(.8 + .5 * t + k.r.uniform(-.1, .1))
                for side in (0, math.pi):
                    b = a + side
                    if n == 1:                                # tomatoes after all
                        for q in (-.5, .5, 0):
                            d = b + q
                            k.tube([(x, y, z), (x + C(d) * long * .55, y + .025, z + S(d) * long * .55), (x + C(d) * long, y - .02, z + S(d) * long)], [.002, long * .20, .002], g, 5, flat=.14, fine=0 if q == 0 else 1)
                    else:                                     # seven fingers to a hand
                        px, py, pz = x + C(b) * long * .45, y + .030, z + S(b) * long * .45
                        k.tube([(x, y, z), (px, py, pz)], .002, LEAF.of("6a7a3c"), 4, fine=1)
                        for f in ((-2, -1, 0, 1, 2) if k.lod == 0 else (-1, 0, 1)):
                            d = b + f * (.50 if k.lod == 0 else .8)
                            l2 = long * (.80 - .13 * abs(f))
                            k.tube([(px, py, pz), (px + C(d) * l2 * .5, py + .006, pz + S(d) * l2 * .5), (px + C(d) * l2, py - .030 - .01 * abs(f), pz + S(d) * l2)], [.002, long * (.085 if k.lod == 0 else .15), .001], g, 4, flat=.16, least=4)
            if n == 1:
                for j in range(5):
                    a = j * 1.9 + c
                    k.ball(.026, (x + C(a) * .075, .55 + j * .075, z + S(a) * .075), Mat("plastic", ("c23b22", "d8701c", "8a9a3a")[(j + c) % 3]), 9, squash=(1, .88, 1))
            else:
                for j in range(4):
                    k.ball(.022 - .003 * j, (top[0], top[1] - .035 + j * .022, top[2]), KNIT.of(("7a9a4a", "8a7a9a", "9aa85a")[n]), 8, squash=(1, 1.3, 1), fine=0 if j % 2 == 0 else 1)
            k.tube([(x + .03, .40, z + .02), (x + .03, .42 + h * .8, z + .02)], .004, RAW, 5, fine=1)
    # the lamp on its frame
    for s in (-1, 1):
        k.tube([(s * .775, .40, -.355), (s * .775, 1.325, -.355), (s * .775, 1.325, .0)], .013, STEEL, 7)
        k.tube([(s * .50, 1.325, 0), (s * .50, 1.300, 0)], .003, STEEL, 4, fine=1)
    k.tube([(-.775, 1.325, 0), (.775, 1.325, 0)], .011, STEEL, 7)
    k.cut([(-.17, 0), (.17, 0), (.10, .045), (-.10, .045)], 1.36, (0, 1.262, 0), PAINT.of("d8dadc"), (0, 90, 0), bevel=.002)
    for z in (-.09, 0, .09):
        k.cyl(.013, 1.30, (0, 1.254, z), glow("ff8ac8", 2.6), (0, 0, 90), 9, bevel=0)
    k.box((.11, .15, .05), (-.70, .92, -.335), PAINT.of("8a8d8c"), bevel=.004)
    k.pane(.07, .04, (-.70, .945, -.309), "clock_red", fine=1)
    k.tube([(-.70, .845, -.335), (-.70, .50, -.345), (-.755, .35, -.40 + .01)], .005, BLACK, 5)


def Vector_(p):
    return tuple(p)


@f_("count_table", 2)
def count_table(k, n):
    """What it is counted with. The money itself is `count_money`: there is more of it every hour."""
    k.box((1.68, .045, .76), (0, .745, 0), WOOD.of("7a5230"), bevel=.006)
    k.box((1.56, .08, .64), (0, .685, 0), WOOD.of("5a3a20"), bevel=.003)
    for x in (-.76, .76):
        for z in (-.31, .31):
            k.box((.065, .72, .065), (x, .36, z), WOOD.of("5a3a20"), bevel=.005)
    y = .768
    # the counter
    k.push((-.42, y, -.05), (0, 8, 0))
    k.box((.28, .15, .24), (0, .075, 0), PLASTIC.of("c8c6bc"), bevel=.014)
    k.box((.25, .07, .15), (0, .185, -.035), PLASTIC.of("2a2d30"), bevel=.010, taper=(0, .3))
    for s in (-1, 1):
        k.box((.010, .06, .10), (s * .095, .205, .03), PLASTIC.of("4a4e52"), bevel=.002)
    k.box((.155, .055, .066), (0, .215, .02), PAPER.of("7a8a68"), (-24, 0, 0), bevel=0)
    k.pane(.156, .067, (0, .2345, .042), "bill_20", (-24, 0, 0), fine=1)
    k.box((.10, .034, .004), (-.06, .095, .121), BLACK, bevel=.001)
    k.text("0480", .022, (-.06, .086, .1235), glow("40ff70", 3), font=SANS, depth=0, fine=0, res=1)
    for i in range(6):
        k.box((.018, .014, .005), (.035 + (i % 3) * .028, .105 - (i // 3) * .024, .1215), PLASTIC.of("e0ded6" if i else "2f9a3c"), bevel=.002, fine=1)
    k.box((.17, .010, .10), (0, .012, .16), PLASTIC.of("2a2d30"), bevel=.003)
    for i in range(3):
        k.box((.155, .004, .066), (.002 * i, .020 + i * .004, .16), PAPER.of("8a9a78"), (0, 3 - i * 3, 0), bevel=0)
    k.pane(.155, .066, (.004, .0305, .16), "bill_20", (-90, 0, 0), fine=1)
    k.pop()

    k.push((.60, y, .16), (0, -12, 0))                        # who gets what
    k.box((.22, .012, .29), (0, .006, 0), LEATHER.of("1f2a24"), bevel=.002)
    k.pane(.20, .27, (0, .0125, 0), "notes", (-90, 0, 0))
    k.tube([(.03, .018, .10), (.11, .018, .02)], .004, BLACK, 6)
    k.pop()
    k.lathe([(0, 0), (.036, 0), (.039, .088), (.035, .088), (.032, .008), (0, .008)], (.40, y, .26), Mat("ceramic", "e0dccf"), sides=18)
    k.cyl(.034, .003, (.40, y + .072, .26), Mat("chrome", "1a0e08"), sides=16, bevel=0, fine=1)
    k.lathe([(0, 0), (.062, 0), (.066, .024), (.054, .026), (.050, .010), (0, .010)], (-.70, y, .22), GLASS, sides=20)
    for i in range(4):
        k.tube([(-.72 + i * .015, y + .014, .21 + .01 * i), (-.70 + i * .015, y + .018, .235 + .006 * (i % 2))], .0036, PAPER, 6, fine=1)
    k.push((.50, 0, .02), (0, 20, 0))                         # the bag it goes home in
    k.soft((.52, .24, .26), (0, .125, 0), FABRIC.of("36424e"), puff=.08, round_=.30, rough=.008, n=9)
    k.box((.44, .008, .035), (0, .236, 0), STEEL, bevel=.002, fine=1)
    for s in (-1, 1):
        k.tube(k.arc(.12, 0, 180, 9, "xy", (0, .20, s * .07)), .009, FABRIC.of("1a1c1e"), 6, flat=.5)
    k.pop()


@model("items", "count_money", 5)
def count_money(k, n):
    """What lies on `count_table`, from the first hour to the last: bricks with paper bands, and what isn't counted yet. All of it in twenties, all of it wet."""
    def brick(x, y0, z, turn, high, what="bill_20", band="c8a04c"):
        k.push((x, y0, z), (0, turn, 0))
        k.box((.156, high, .066), (0, high / 2, 0), PAPER.of("93a081"), bevel=0)
        for i in range(int(high / .006) if k.lod == 0 else 0):
            k.box((.1566, .0012, .0666), (0, .003 + i * .006, 0), PAPER.of("5a684c"), bevel=0, fine=2)
        k.pane(.156, .066, (0, high + .0004, 0), what, (-90, 0, 0))
        k.box((.032, high + .002, .068), (0, high / 2, 0), PAPER.of(band), bevel=0)
        k.pop()
    bands = ("c8a04c", "a63c3a", "4a6a9a")
    for i in range((2, 5, 8, 10, 12)[n]):
        c, r = i % 4, i // 4
        for t in range(1 + (i * 7 + n) % (2, 2, 3, 4, 5)[n]):
            brick(.02 + c * .175, t * .0305, -.24 + r * .085, k.r.uniform(-5, 5), .030, ("bill_20", "bill_100", "bill_20")[(i + t) % 3], bands[(i + t) % 3])
    for i in range((14, 11, 9, 9, 6)[n]):                     # loose ones
        k.pane(.156, .066, (-.12 + k.r.uniform(-.16, .28), .001 + i * .0006, .22 + k.r.uniform(-.06, .08)), ("bill_20", "bill_1", "bill_100")[i % 3], (-90, k.r.uniform(-80, 80), 0), fine=0 if i < 5 else 1)


@f_("shower_row", 2)
def shower_row(k, n):
    """Hot from six to seven, says the sign."""
    wet = TILE.of(("a8bcb8", "c8c4b0")[n])
    k.box((1.78, .09, .93), (0, .045, 0), Mat("ceramic", "cfcbbf"), bevel=.010)
    for s in (-1, 1):
        k.box((.80, .006, .78), (s * .44, .0905, 0), TILE.of("8a9694"), bevel=0)
        k.cyl(.040, .004, (s * .44, .0945, -.05), CHROME, sides=18, bevel=0)
        for i in range(5):
            k.box((.055 - .006 * abs(i - 2) * 2, .0012, .005), (s * .44, .0970, -.05 + (i - 2) * .012), BLACK, bevel=0, fine=1)
    k.box((1.78, 1.98, .024), (0, 1.09, -.447), wet, bevel=0)
    for i in range(12):
        k.box((1.77, .003, .0014), (0, .18 + i * .16, -.4345), CONCRETE.shade(.55), bevel=0, fine=0 if i % 2 == 0 else 1)
    for i in range(11):
        k.box((.003, 1.97, .0014), (-.80 + i * .16, 1.09, -.4345), CONCRETE.shade(.55), bevel=0, fine=0 if i % 2 == 0 else 1)
    part = PAINT.of(("7d8785", "5a6a7a")[n])
    for x in (-.875, 0, .875):
        k.box((.030, 1.62, .86), (x, 1.03, -.005), part, bevel=.004)
        k.box((.036, .024, .87), (x, 1.85, -.005), CHROME, bevel=.004)
        for z in (-.36, .38):
            k.cyl(.013, .14, (x, .16, z), CHROME, sides=10)
    k.tube([(-.88, 1.93, .40), (.88, 1.93, .40)], .012, CHROME, 9)
    for s in (-1, 1):
        x = s * .44
        k.tube([(x, 1.10, -.425), (x, 1.96, -.425), (x, 2.02, -.38), (x, 2.02, -.30), (x, 1.99, -.26)], .010, CHROME, 9)
        k.push((x, 1.975, -.245), (22, 0, 0))
        k.lathe([(.055, 0), (.060, .006), (.050, .022), (.016, .040), (0, .042)], (0, 0, 0), CHROME, sides=20)
        k.lathe([(0, 0), (.055, 0)], (0, -.0005, 0), BLACK, (180, 0, 0), 18, fine=1)
        k.pop()
        for dx, c in ((-.075, "b8281c"), (.075, "2d5fa0")):
            k.push((x + dx, 1.10, -.425), (90, 0, 0))
            k.lathe([(0, 0), (.026, 0), (.024, .012), (.010, .016), (.010, .034), (.030, .036), (.030, .050), (.020, .056), (0, .056)], (0, 0, 0), CHROME, sides=12)
            k.cyl(.010, .003, (0, .057, 0), PAINT.of(c), sides=10, bevel=0, fine=1)
            k.pop()
        k.tube([(x - .075, 1.10, -.42), (x + .075, 1.10, -.42)], .009, CHROME, 8)
        k.box((.13, .012, .085), (x + .22, 1.22, -.392), CHROME, bevel=.003)
        k.box((.075, .024, .048), (x + .22, 1.238, -.392), Mat("ceramic", ("e8d8c0", "a8d0b8")[n]), (0, 12, 0), bevel=.010)
    # a curtain each, one of them half drawn
    for s, x0, x1 in ((-1, -.86, -.50), (1, .08, .82)):
        q = max(int((x1 - x0) * 60 * (1, .5, .25)[k.lod]), 6)
        rings = []
        for y, w in ((1.90, .012), (1.60, .020), (1.0, .024), (.18, .030)):
            f = [(x0 + (x1 - x0) * i / q, y, .400 + w * S(i / q * (x1 - x0) * 60)) for i in range(q + 1)]
            rings.append([p for p in f] + [(p[0], p[1], p[2] - .003) for p in f[::-1]])
        k.loft(rings, CLOTH, angle=70)
        for i in range(int((x1 - x0) / .09) + 1):
            k.tube(k.arc(.018, 0, 360, 10, "zy", (x0 + .02 + i * .085, 1.918, .40)), .0025, CHROME, 5, close=True, fine=1)
    k.pane(.24, .10, (.44, 1.70, -.4335), "restroom", fine=1)
    for s in (-1, 1):                                         # what somebody left there
        k.push((.12 * s + .60, .092, .06), (0, 20 * s, 0))
        k.soft((.09, .022, .25), (0, .011, 0), RUBBER.of("2d7fc0"), puff=.1, round_=.6, n=5, fine=1)
        k.tube([(-.035, .02, .02), (0, .055, .05), (.035, .02, .02)], .008, RUBBER.of("1c4a80"), 6, fine=1)
        k.pop()


@f_("suitcase", 1)
def suitcase(k, n):
    """What a suitcase stands on in a hotel."""
    m = WOOD.of("4a2c18")
    for s in (-1, 1):
        for q in (-1, 1):
            k.tube([(s * .36, .012, q * .19), (s * .36, .425, -q * .19)], .014, m, 8)
        k.tube([(-.385, .430, s * .19), (.385, .430, s * .19)], .015, m, 9)
        k.tube([(-.36, .10, s * .155), (.36, .10, s * .155)], .009, m, 7)
        k.screw((s * .376, .220, 0), .008, BRASS, (0, 0, 90))
    for x in (-.22, 0, .22):
        k.loft([[(x - .025, .447 - .012 * (1 - abs(t)), t * .19), (x + .025, .447 - .012 * (1 - abs(t)), t * .19), (x + .025, .444 - .012 * (1 - abs(t)), t * .19), (x - .025, .444 - .012 * (1 - abs(t)), t * .19)] for t in (-1, -.5, 0, .5, 1)], CLOTH, angle=60)
        for s in (-1, 1):
            k.cyl(.0165, .052, (x, .430, s * .19), CLOTH, (0, 0, 90), 10, bevel=0)
