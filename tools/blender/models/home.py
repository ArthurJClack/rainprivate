"""What people live with. Front = +z. Sizes: data/interiors/pieces.json. A, B, CLOTH, ROOMWOOD take the room's colors."""
import math

from kit import (A, B, BAG, CARD, CAST, CERAMIC, CHROME, CLOTH, FABRIC, FOAM, GLASS, KNIT, LEAF, LEATHER, PAINT, PAPER, PLASTIC, RAW, ROOMWOOD, RUBBER, STEEL, STONE, TILE, VINYL, WOOD, ZINC, Mat, glow)
from . import model
from . import food, goods, trinkets
from .street import leaves

BRASS = Mat("chrome", "b8893a")
DARK = PAINT.of("1b1d1f")
WHITE = PAINT.of("dedbd2")
BEDDING = ["d8d4c8", "8a9aa6", "c9b48c", "7a3a34", "3a4a44", "d9d6cc"]


def handle(k, at, long=.10, m=STEEL, turn=(0, 0, 0), fine=2):
    with k.push(at, turn):
        k.tube([(-long / 2, 0, 0), (-long / 2, 0, .020), (long / 2, 0, .020), (long / 2, 0, 0)], .0042, m, 6, fine=fine)


def knob(k, at, m=BRASS, r=.013, turn=(90, 0, 0), fine=2):
    k.lathe([(r * .55, 0), (r * .45, r * .8), (r, r * 1.3), (r * .95, r * 1.9), (0, r * 2.2)], at, m, turn, 12, fine)


def drawer(k, w, h, at, m, pull="knob", open_=0.0, deep=.3):
    """Its front, at = the middle of it."""
    x, y, z = at
    k.box((w, h, .018), (x, y, z + open_ + .009), m, bevel=.004)
    if h > .12:
        k.box((w - .05, h - .05, .004), (x, y, z + open_ + .0195), m.shade(.92), bevel=.002, fine=2)
    if open_:
        for s in (-1, 1):
            k.box((.012, h * .7, open_), (x + s * (w / 2 - .02), y - .01, z + open_ / 2), RAW.of("b59a74"), bevel=0, fine=2)
        k.box((w - .04, .008, open_), (x, y - h * .36, z + open_ / 2), RAW.of("b59a74"), bevel=0, fine=2)
    if pull == "knob":
        for s in ((-1, 1) if w > .5 else (0,)):
            knob(k, (x + s * w * .28, y, z + open_ + .020))
    else:
        handle(k, (x, y, z + open_ + .018), min(.12, w * .4), STEEL if pull == "steel" else BRASS)


def leg(k, x, z, h, m, kind=0, r=.028):
    if kind == 0:                                     # turned
        k.lathe([(r * .6, 0), (r * .75, .02), (r * .5, h * .15), (r * .95, h * .45), (r * .6, h * .62), (r * 1.1, h * .68), (r * .8, h * .72), (r * 1.1, h * .78), (r * 1.1, h)], (x, 0, z), m, sides=12, least=5)
    elif kind == 1:                                   # tapered
        k.box((r * 1.7, h, r * 1.7), (x, h / 2, z), m, bevel=.003, taper=(-.55, -.55))
    else:
        k.box((r * 2, h, r * 2), (x, h / 2, z), m, bevel=.004)


def lamp_small(k, at, n=0, base=None):
    """A table lamp, 0.42 high."""
    with k.push(at):
        m = base or [CERAMIC.of("2f5d62"), BRASS, WOOD.of("5a3018"), CERAMIC.of("d8c8a8")][n % 4]
        k.lathe([(0, 0), (.055, 0), (.058, .008), (.03, .018), (.045, .05), (.06, .09), (.048, .14), (.018, .17), (.012, .19), (.012, .25)], (0, 0, 0), m, sides=20)
        shade(k, (0, .20, 0), .075, .115, .19)


def shade(k, at, r0, r1, h, color="ffca82", power=1.5):
    k.lathe([(r1, 0), (r0, h)], at, Mat("fabric", "ffd9a0", glow=power), sides=26, angle=60)
    k.lathe([(r0 - .002, h), (r1 - .002, 0)], at, Mat("fabric", "ffe8c0", glow=power), sides=26, angle=60, fine=2)
    for r, y in ((r1, 0), (r0, h)):
        k.lathe([(r, y - .003), (r + .002, y - .003), (r + .002, y + .003), (r, y + .003)], at, FABRIC.of("c9b48c"), sides=26, fine=1)


def cushion(k, size, at, mat, turn=(0, 0, 0), n=8, puff=.22):
    k.soft(size, at, mat, turn, puff=puff, round_=.45, rough=.004, n=n)
    if k.lod == 0:                                    # piping along its edge
        w, h, d = size
        pts = [(x * w * .47, 0, z * d * .47) for x, z in ((-1, -.8), (-.8, -1), (.8, -1), (1, -.8), (1, .8), (.8, 1), (-.8, 1), (-1, .8))]
        k.tube(pts, .005, mat.shade(.75), 5, close=True, at=at, turn=turn)


@model("furniture", "sofa", 6)
def sofa(k, n):
    seat(k, n, 1.9, 2 if n % 2 else 3)


@model("furniture", "armchair", 5)
def armchair(k, n):
    seat(k, n, .85, 1)


def seat(k, n, w, parts):
    m = [CLOTH, CLOTH, LEATHER.of("4a2a18"), CLOTH, VINYL.of("7a1f1c"), CLOTH][n]
    d = .78 if w > 1 else .75
    arm = .17 if w > 1 else .14
    k.box((w - .06, .19, d - .07), (0, .18, .01), m.shade(.9), bevel=.012)
    for sx in (-1, 1):
        for sz in (-1, 1):
            leg(k, sx * (w / 2 - .07), sz * (d / 2 - .07), .10, WOOD.of("2a160c"), 1, .022)
    if n in (0, 2):                                   # rolled arms
        for s in (-1, 1):
            k.box((arm - .03, .40, d - .03), (s * (w / 2 - arm / 2), .29, .0), m, bevel=.02)
            k.cyl(arm * .52, d - .01, (s * (w / 2 - arm / 2), .52, 0), m, (90, 0, 0), sides=16, bevel=.012)
            k.cyl(arm * .26, .012, (s * (w / 2 - arm / 2), .52, d / 2), WOOD.of("3a2012") if n == 2 else m.shade(.8), (90, 0, 0), sides=14, fine=2)
            for i in range(7):
                a = math.radians(-60 + i * 45)
                k.ball(.006, (s * (w / 2 - arm / 2) + math.cos(a) * arm * .42, .52 + math.sin(a) * arm * .42, d / 2 + .002), BRASS, 6, fine=1)
    else:
        for s in (-1, 1):
            k.soft((arm, .50, d), (s * (w / 2 - arm / 2), .33, 0), m, puff=.05, round_=.35, n=6)
    k.soft((w - .05, .62, .20), (0, .48, -d / 2 + .10), m, (-7, 0, 0), puff=.05, round_=.35, n=6)
    each = (w - arm * 2 + .01) / parts
    for i in range(parts):
        x = -(w / 2 - arm) + each * (i + .5) - .005
        cushion(k, (each, .17, d - .20), (x, .355, .075), m, (k.r.uniform(-1, 1), 0, k.r.uniform(-1, 1)))
        cushion(k, (each - .01, .15, .42), (x, .60, -.155), m, (78, 0, k.r.uniform(-2, 2)), puff=.3)
    if w > 1:                                         # throw pillows, a blanket, the remote
        for s, c in ((-1, "c9762c"), (1, "2f5d62")):
            if k.r.random() < .8:
                cushion(k, (.36, .12, .36), (s * (w / 2 - arm - .17), .60, .03), [KNIT, FABRIC][n % 2].of(k.r.choice([c, "d8c8a8", "7a2a24"])), (68, s * -18, 0), n=6, puff=.45)
        if n in (1, 5, 0):                            # a blanket over the arm
            top = .588 if n == 0 else .590
            q = arm / 2 + .022
            path = [(-q - .20, .462), (-q - .012, .468), (-q, .53), (-q * .7, top + .012), (0, top + .022), (q * .7, top + .012), (q, .53), (q + .006, .40), (q + .012, .27)]

            def drape(a, b):
                t = (b + 1) / 2 * (len(path) - 1)
                e = min(int(t), len(path) - 2)
                x, y = (path[e][v] + (path[e + 1][v] - path[e][v]) * (t - e) for v in (0, 1))
                return x + .006 * math.sin(a * 12) * (e > 4), y + .004 * math.sin(a * 9 + b * 3), a * .19 + .012 * math.sin(b * 5)
            k.sheet(1, 1, drape, (w / 2 - arm / 2, 0, .06), KNIT.of(["a63c3a", "c9b48c", "", "", "", "39443a"][n]), nx=10, nz=22)
        k.box((.045, .018, .16), (.28, .455, .14), PLASTIC.of("161719"), (0, 28, 0), bevel=.004, fine=2)
        for i in range(8):
            k.box((.007, .003, .007), (.265 + (i % 2) * .012 + (i // 2) * .010, .4645, .10 + (i // 2) * .02 + (i % 2) * -.006), PLASTIC.of("8a8f92"), (0, 28, 0), bevel=0, fine=1)
    elif n in (0, 3):
        cushion(k, (.34, .12, .34), (0, .60, .0), KNIT.of(["d8c8a8", "", "", "a63c3a"][n]), (66, 8, 0), n=6, puff=.45)
        goods.bookish(k, 21 + n, (.36, .585, .12), .20, .028, .13, (0, 0, 90))


@model("furniture", "coffee_table", 6)
def coffee_table(k, n):
    m = [ROOMWOOD, ROOMWOOD, WOOD.of("3d2415"), ROOMWOOD, PAINT.of("dedbd2"), ROOMWOOD][n]
    if n == 2:                                        # glass on a frame
        k.box((1.1, .012, .55), (0, .418, 0), GLASS, bevel=0)
        k.tube([(-.53, .40, -.255), (.53, .40, -.255), (.53, .40, .255), (-.53, .40, .255)], .014, CHROME, 8, close=True)
        for x in (-.53, .53):
            for z in (-.255, .255):
                k.tube([(x, 0, z), (x, .40, z)], .014, CHROME, 8)
    else:
        k.box((1.1, .034, .55), (0, .408, 0), m, bevel=.008)
        k.box((.98, .06, .44), (0, .362, 0), m.shade(.85), bevel=.003)
        for x in (-.49, .49):
            for z in (-.22, .22):
                leg(k, x, z, .39, m, n % 3, .025)
    k.box((.93, .018, .40), (0, .15, 0), m if n != 2 else GLASS, bevel=.003)
    r = k.r
    y = .425
    for i in range(3 + n % 2):                        # magazines fanned out, books, a mug, the ashtray, the mail
        k.push((-.30 + i * .035, y + .003 + i * .003, -.02 + i * .02), (0, 12 + i * 9, 0))
        k.box((.19, .0035, .25), (0, 0, 0), PAPER.of("e6e0d0"), bevel=0, prints={"t": "mag_%d" % ((n * 3 + i) % 12)})
        k.pop()
    for i in range(r.randrange(1, 4)):
        with k.push((.05, y + .014 + i * .028, -.10), (0, 90 + r.uniform(-14, 14), 0)):
            goods.bookish(k, n * 9 + i * 5, (.11, 0, 0), .22, .028, .15, (0, 0, 90))
    k.push((.28, y, .08), (0, r.uniform(0, 360), 0))
    food.cup(k, [2, 3, 0, 5, 6, 2][n])
    k.pop()
    if n in (1, 3):
        k.lathe([(0, 0), (.055, 0), (.06, .004), (.062, .028), (.055, .030), (.050, .010), (0, .010)], (.42, y, -.12), GLASS if n == 1 else CERAMIC.of("8a4a2c"), sides=18)
        for i in range(4):
            k.cyl(.0038, .028, (.42 + r.uniform(-.02, .02), y + .017, -.12 + r.uniform(-.02, .02)), PAPER.of("e0c48a"), (80, r.uniform(0, 360), 0), sides=6, bevel=0, fine=1)
        goods.smokes(k, n, (.42, y, .06), 24, True)
    if n in (0, 4):
        k.lathe([(0, 0), (.05, 0), (.10, .04), (.13, .075), (.125, .075), (.095, .045), (0, .012)], (.42, y, -.08), CERAMIC.of("2f5d62"), sides=24)
        for i in range(5):
            k.ball(.034, (.42 + r.uniform(-.05, .05), y + .06 + r.uniform(0, .02), -.08 + r.uniform(-.05, .05)), Mat("leather", r.choice(["e8771c", "b3261e", "8aae3c"])), 12)
    if n == 5:
        k.push((.34, y, .02), (0, 20, 0))
        food.food(k, 3)
        k.pop()
    k.box((.04, .016, .15), (-.02, y + .008, .20), PLASTIC.of("161719"), (0, 70, 0), bevel=.004, fine=2)
    k.pane(.19, .095, (.10, .162, .05), "mail_%d" % (n % 2), (-90, 0, 15), fine=2)
    k.box((.26, .06, .20), (-.25, .19, .0), CARD.of("a87f50"), (0, 6, 0), bevel=.002, fine=2) if n in (1, 3, 5) else None


@model("furniture", "tv", 5)
def tv(k, n):
    m = [ROOMWOOD, ROOMWOOD, DARK, ROOMWOOD, WHITE][n]
    k.box((1.4, .032, .42), (0, .434, 0), m, bevel=.006)
    k.box((1.36, .03, .39), (0, .06, 0), m, bevel=.003)
    for x in (-.685, -.23, .23, .685):
        k.box((.026, .40, .40), (x, .23, 0), m, bevel=.003)
    k.box((1.36, .38, .010), (0, .24, -.195), m.shade(.7), bevel=0)
    for s in (-1, 1):
        drawer(k, .43, .165, (s * .4575, .335, .20), m.shade(1.1), "steel" if n % 2 else "knob", .10 if n == 3 and s > 0 else 0)
        drawer(k, .43, .165, (s * .4575, .160, .20), m.shade(1.1), "steel" if n % 2 else "knob")
    k.box((.43, .06, .28), (0, .275, .02), PLASTIC.of("161719"), bevel=.004)          # player, console, what spills out of there
    k.pane(.40, .05, (0, .275, .1612), "clock_green", crop=(0, .2, 1, .8), shine=.7, fine=2)
    k.box((.44, .016, .36), (0, .235, 0), m, bevel=.002)
    for i in range(9):
        k.box((.014, .19, .135), (-.20 + i * .0165, .172, .05), PLASTIC.of(k.r.choice(["1b1b1c", "1f3a6e", "6a1a18", "e0ddd2"])), (0, 0, k.r.uniform(-3, 3)), bevel=.001, fine=2)
    k.box((.13, .05, .09), (.12, .10, .07), PLASTIC.of("26282b"), bevel=.012, fine=2)
    scr = ["tv_news", "tv_game", "tv_ad", "tv_static", "tv_news"][n]
    if n in (0, 1, 4):                                # flat
        k.box((1.10, .645, .030), (0, .835, -.05), PLASTIC.of("0c0d0e"), bevel=.005)
        k.box((.70, .40, .04), (0, .80, -.082), PLASTIC.of("161719"), bevel=.01, fine=2)
        k.pane(1.065, .60, (0, .842, -.0342), scr, shine=.75, gloss=.9)
        k.box((.09, .10, .03), (0, .50, -.07), PLASTIC.of("161719"), bevel=.004)
        k.box((.46, .014, .22), (0, .457, -.05), PLASTIC.of("0c0d0e"), bevel=.004)
        k.box((.03, .004, .002), (0, .526, -.0340), glow("ff3020", 2), bevel=0, fine=1)
    else:                                             # a big old tube
        c = PLASTIC.of("2a2826") if n == 2 else WOOD.of("4a2a14")
        k.box((.86, .64, .22), (0, .775, .02), c, bevel=.018)
        k.box((.62, .46, .18), (0, .76, -.13), PLASTIC.of("1b1b1c"), bevel=.03, taper=(.2, .2))
        k.box((.72, .54, .02), (-.04, .79, .125), PLASTIC.of("101112"), bevel=.012)
        k.soft((.64, .48, .05), (-.04, .79, .125), Mat("chrome", "0a0c0d"), puff=.2, round_=.2, n=5)
        k.pane(.62, .46, (-.04, .79, .1555), scr, shine=.75, gloss=.9)
        for i in range(2):
            k.cyl(.020, .02, (.375, .95 - i * .06, .135), CHROME, (90, 0, 0), sides=14, fine=2)
        for i in range(8):
            k.box((.05, .006, .004), (.375, .80 - i * .018, .131), PLASTIC.of("050505"), bevel=0, fine=1)
        for s in (-1, 1):
            k.tube([(s * .01, 1.095, -.02), (s * .16, 1.15 + .0, -.05)], .0025, CHROME, 5, fine=2)
    goods.bottle(k, "beer_brown", (.62, .45, .08)) if n in (1, 3) else None
    if n in (0, 4):
        with k.push((-.62, .45, 0)):
            k.box((.13, .17, .012), (0, .085, 0), WOOD.of("3a2012"), (-12, 0, 0), bevel=.003)
            k.pane(.10, .077, (0, .087, .0075), "photo", (-12, 0, 0), fine=2)


def bedding(k, w, long, y, n, twin):
    """Mattress to pillow. The head is at -z."""
    c = BEDDING[n % 6]
    k.soft((w, .20, long), (0, y, 0), FABRIC.of("e4e0d4"), puff=.02, round_=.35, n=8)
    r = k.r
    o = r.uniform(0, 6)
    hw = w / 2
    messy = n in (1, 4)

    def cover(a, b):                                  # over the edge on three sides
        x = a * (hw + .13)
        z = -long * .5 + long * (.34 if not messy else .42 + .08 * math.sin(a * 3)) + (b + 1) / 2 * long * (.68 if not messy else .60)
        h = y + .134 + .006 * math.sin(a * 9 + b * 5 + o) + .005 * math.sin(b * 13 + a * 4) + (.030 * (1 + math.sin(a * 7 + b * 9 + o)) if messy else 0)
        over = max(abs(x) - hw + .01, 0)
        if over:
            h -= over * 1.7
            x = math.copysign(hw + .030 + .012 * math.sin(b * 17 + o), x)
        return x, h, z
    m = CLOTH if n % 2 == 0 else FABRIC.of(c)
    k.sheet(1, 1, cover, (0, 0, 0), m, nx=22, nz=20)
    k.sheet(1, 1, lambda a, b: (a * (hw + .005), y + .146 + (.05 if messy else .0) + .003 * math.sin(a * 8 + o), -long * .5 + long * (.335 if not messy else .41) + (b + 1) * .10), (0, 0, 0), FABRIC.of("e8e4d8"), nx=14, nz=3)
    if n in (0, 3):
        k.soft((w * .98, .05, .40), (0, y + .155, long * .36), KNIT.of(["7a2a24", "", "", "c9b48c"][n]), puff=.1, round_=.5, rough=.008, n=8)
    for x in ((-w * .24, w * .24) if not twin else (0,)):
        k.soft((min(.62, w * .52), .15, .40), (x + r.uniform(-.02, .02), y + .155, -long * .5 + .24), FABRIC.of("ece8dc"), (r.uniform(-12, -4), r.uniform(-9, 9) * (2 if messy else 1), 0), puff=.42, round_=.45, rough=.010, n=9)
    if n in (0, 5) and not twin:
        cushion(k, (.38, .12, .30), (0, y + .23, -long * .5 + .42), KNIT.of("2f5d62"), (38, 6, 0), n=6, puff=.4)


@model("furniture", "bed", 6)
def bed(k, n):
    m = [ROOMWOOD, ROOMWOOD, IRON_, ROOMWOOD, WHITE, CLOTH][n]
    k.box((1.45, .16, 1.98), (0, .22, .01), m if n != 2 else DARK, bevel=.008)
    for x in (-.66, .66):
        for z in (-.93, .93):
            leg(k, x, z, .15, m if n != 5 else WOOD.of("2a160c"), 2 if n != 2 else 1, .03)
    if n == 2:                                        # iron with a curl
        for z, h in ((-.99, 1.0), (.985, .62)):
            for s in (-1, 1):
                k.tube([(s * .70, 0, z), (s * .70, h, z)], .016, IRON_, 10)
                k.ball(.026, (s * .70, h + .015, z), BRASS, 12)
            k.tube([(-.70, h * .72, z), (-.45, h * .86, z), (0, h * .95, z), (.45, h * .86, z), (.70, h * .72, z)], .012, IRON_, 8)
            k.tube([(-.70, .30, z), (.70, .30, z)], .010, IRON_, 8)
            for i in range(9):
                x = -.56 + i * .14
                k.tube([(x, .30, z), (x, h * (.95 - .35 * abs(x) ** 1.6), z)], .006, IRON_, 6, fine=0)
    elif n == 5:                                      # upholstered, buttons
        k.soft((1.45, .75, .11), (0, .60, -.975), CLOTH, puff=.10, round_=.4, n=8)
        for i in range(5):
            for j in range(2):
                k.ball(.013, (-.52 + i * .26, .62 + j * .20, -.916), CLOTH.shade(.6), 8, fine=2)
    else:
        k.box((1.45, .60, .045), (0, .65, -.985), m, bevel=.008)
        k.box((1.50, .045, .07), (0, .955 - .02, -.985), m, bevel=.012)
        for i in range(3 if n != 4 else 12):
            if n != 4:
                k.box((.42, .40, .012), (-.47 + i * .47, .66, -.960), m.shade(.88), bevel=.006, fine=2)
            else:
                k.box((.10, .50, .008), (-.63 + i * .115, .67, -.961), m, bevel=.003, fine=2)
        k.box((1.45, .30, .04), (0, .25, .985), m, bevel=.008)
    bedding(k, 1.40, 1.92, .42, n, False)


IRON_ = PAINT.of("1f2122")


@model("furniture", "bed_single", 5)
def bed_single(k, n):
    m = [ROOMWOOD, WHITE, IRON_, ROOMWOOD, PAINT.of("2f5d82")][n]
    k.box((1.0, .14, 1.90), (0, .22, .02), m, bevel=.008)
    for x in (-.45, .45):
        k.box((.055, .80, .055), (x, .40, -.965), m, bevel=.008)
        k.box((.055, .48, .055), (x, .24, .965), m, bevel=.008)
        k.ball(.032, (x, .815, -.965), m, 10, fine=2)
        k.ball(.032, (x, .495, .965), m, 10, fine=2)
    k.box((.90, .34, .022), (0, .58, -.965), m, bevel=.005)
    k.box((.90, .16, .022), (0, .36, .965), m, bevel=.005)
    bedding(k, .94, 1.86, .40, n + 1, True)


@model("furniture", "nightstand", 6)
def nightstand(k, n):
    m = [ROOMWOOD, ROOMWOOD, WHITE, WOOD.of("3d2415"), ROOMWOOD, ROOMWOOD][n]
    k.box((.45, .022, .40), (0, .489, 0), m, bevel=.005)
    for s in (-1, 1):
        k.box((.02, .42, .37), (s * .205, .27, 0), m, bevel=.002)
        for z in (-.16, .16):
            leg(k, s * .19, z, .10, m, 1, .018)
    k.box((.40, .40, .01), (0, .27, -.18), m.shade(.7), bevel=0)
    k.box((.40, .015, .36), (0, .08, 0), m, bevel=.002)
    drawer(k, .385, .14, (0, .40, .175), m, open_=.09 if n == 4 else 0)
    if n in (0, 3):
        drawer(k, .385, .22, (0, .20, .175), m)
    else:
        goods.book_row(k, -.17, .05, .09, .14, .20, n * 13, 0, 0)
    lamp_small(k, (-.06, .50, -.05), n)
    if n % 2:
        k.box((.13, .05, .07), (.13, .525, .07), PLASTIC.of("161719"), (0, -15, 0), bevel=.006)
        k.push((.13, .525, .07), (0, -15, 0)); k.pane(.11, .038, (0, .002, .0355), "clock_red", shine=1.4); k.pop()
    else:
        with k.push((.13, .514, .06), (0, 80, 0)):
            goods.bookish(k, n * 11 + 5, (.09, 0, 0), .18, .026, .12, (0, 0, 90))
    k.lathe([(0, 0), (.030, 0), (.034, .10), (.032, .10), (.028, .006), (0, .006)], (.15, .50, -.10), GLASS, sides=18, fine=2)
    with k.push((-.15, .50, .14), (0, 25, 0)):
        trinkets.phone(k, n, lit=False)


@model("furniture", "dresser", 5)
def dresser(k, n):
    m = [ROOMWOOD, WHITE, ROOMWOOD, WOOD.of("3d2415"), PAINT.of("4a6a66")][n]
    k.box((1.2, .025, .48), (0, .8875, 0), m, bevel=.007)
    k.box((1.16, .80, .43), (0, .475, -.01), m.shade(.9), bevel=.004)
    k.box((1.14, .07, .40), (0, .035, -.01), m.shade(.7))
    for i in range(3):
        for s in (-1, 1):
            drawer(k, .55, .235, (s * .285, .205 + i * .258, .206), m if n != 2 else B, "brass" if n in (1, 3) else "knob", .13 if (n, i, s) in ((2, 2, 1), (4, 1, -1)) else 0)
    if n in (2, 4):                                   # something hangs out
        x, y = (.285, .78) if n == 2 else (-.285, .52)
        k.sheet(.30, .22, lambda a, b: (a * .15, .0 - max(b, 0) * .13 + .010 * math.sin(a * 9), b * .11), (x, y + .055, .30), FABRIC.of("d8d4c8"), nx=10, nz=8)
    y = .90
    r = k.r
    k.box((.22, .11, .15), (.32, y + .055, -.02), LEATHER.of("5a1f1c") if n % 2 else WOOD.of("5a3018"), (0, -8, 0), bevel=.006)   # jewelry
    k.box((.222, .003, .152), (.32, y + .078, -.02), BRASS, (0, -8, 0), bevel=0, fine=2)
    for i in range(4):
        x = -.45 + i * .085
        h = r.uniform(.05, .10)
        k.cyl(r.uniform(.016, .026), h, (x, y + h / 2, -.08 + r.uniform(-.03, .03)), Mat("chrome", r.choice(["d9a0b0", "e0c070", "a0c0c8", "c8b0d8"])), sides=14)
    k.box((.16, .20, .014), (-.10, y + .10, -.12), BRASS, (-12, 0, 0), bevel=.003)
    k.pane(.13, .10, (-.10, y + .10, -.1125), "photo", (-12, 0, 0), fine=2)
    with k.push((.02, y, .09), (0, 30, 0)):
        trinkets.watch(k, n)
    if n == 1:
        lamp_small(k, (-.02, y, .02), 3)


@model("furniture", "wardrobe", 5)
def wardrobe(k, n):
    m = [ROOMWOOD, WHITE, ROOMWOOD, WOOD.of("3d2415"), ROOMWOOD][n]
    k.box((1.2, .05, .60), (0, 1.975, 0), m, bevel=.012)
    k.box((1.16, .08, .54), (0, .04, -.01), m.shade(.7))
    for s in (-1, 1):
        k.box((.025, 1.88, .56), (s * .5825, 1.01, -.01), m, bevel=.003)
    k.box((1.15, 1.88, .012), (0, 1.01, -.28), m.shade(.6), bevel=0)
    k.box((1.14, .02, .54), (0, .09, -.01), m, bevel=0)
    ajar = n in (2, 4)
    for s in (-1, 1):
        a = (-38 if s < 0 else 0) if ajar else 0
        k.push((s * .575, 0, .275), (0, a * -s if s > 0 else a, 0))
        x = -s * .2875
        k.box((.568, 1.84, .022), (x, 1.02, .011), m if n != 4 else B, bevel=.004)
        for y, h in ((1.45, .84), (.52, .74)):
            if n == 1 and s > 0 or n == 3:
                k.box((.40, h, .004), (x, y, .0235), Mat("chrome", "b0c0c4") if h > .8 else m.shade(.92), bevel=.002, fine=0 if h > .8 else 2)
            else:
                k.box((.40, h, .008), (x, y, .024), (m if n != 4 else B).shade(.92), bevel=.004, fine=2)
        knob(k, (-s * .53, 1.0, .022), BRASS if n != 1 else STEEL, .016)
        k.pop()
    if ajar:
        from .shelves import garment
        k.tube([(-.57, 1.72, 0), (.57, 1.72, 0)], .012, STEEL, 8)
        for i in range(7):
            garment(k, (-.50 + i * .085, 1.72, -.02), k.r.choice(["2b3a55", "6b5a3a", "7b2f35", "39443a", "8a8478", "1d1e22"]), .42, k.r.uniform(.7, 1.05), .045, i % 4, 0)
        for i in range(3):
            k.box((.12, .09, .27), (-.42 + i * .16, .15, 0), LEATHER.of("2a1c14"), bevel=.03, fine=2)
    box = k.r.random() < .8
    if box:
        from .shelves import box_card
        box_card(k, (.46, .24, .36), (.25, 2.0, -.05), n, 8)
    if n in (0, 3):
        k.box((.62, .20, .40), (-.25, 2.10, -.05), LEATHER.of("5a3a20"), (0, -4, 0), bevel=.02)
        handle(k, (-.25, 2.10, .152), .12, BRASS)


@model("furniture", "kitchen", 5)
def kitchen(k, n):
    c = B
    top = [STONE.of("4a4a48"), WOOD.of("8a5a30"), STONE.of("d8d3c6"), STONE.of("2a2c2e"), VINYL.of("a89878")][n]
    k.box((2.4, .09, .52), (0, .045, -.03), DARK)
    k.box((2.4, .77, .57), (0, .475, -.015), c.shade(.9), bevel=.003)
    k.box((2.42, .036, .64), (0, .898, 0), top, bevel=.006)
    k.box((2.42, .08, .016), (0, .955, -.305), top, bevel=.003, fine=2)
    k.box((2.40, .56, .010), (0, 1.22, -.305), TILE.of(["d8d4c8", "8ab0a8", "e4e0d6", "c9b48c", "d8d4c8"][n]), bevel=0)
    spots = [(-1.0, .38), (-.5, .58), (.0, .38)]
    for i, (x, w) in enumerate(((-1.0, .385), (-.6, .385), (-.2, .385), (.2, .385), (1.1, .185))):
        drawer(k, w, .15, (x, .775, .270), c, "steel", .16 if (n, i) == (3, 3) else 0)
        k.box((w, .54, .018), (x, .415, .279), c, bevel=.004)
        k.box((w - .09, .44, .004), (x, .415, .290), c.shade(.9), bevel=.002, fine=2)
        handle(k, (x + (w / 2 - .04) * (1 if i % 2 == 0 else -1), .60, .288), .10, STEEL, (0, 0, 90))
    # The stove.
    enamel = [PAINT.of("e8e6de"), PAINT.of("1b1d1f"), STEEL, PAINT.of("e8e6de"), PAINT.of("c9b48c")][n]
    k.box((.60, .84, .59), (.70, .49, .005), enamel, bevel=.008)
    k.box((.52, .34, .014), (.70, .52, .302), Mat("chrome", "0c0d0e"), bevel=.004)
    k.tube([(.46, .735, .30), (.46, .735, .335), (.94, .735, .335), (.94, .735, .30)], .009, CHROME, 8)
    k.box((.54, .15, .016), (.70, .20, .300), enamel, bevel=.004, fine=2)
    k.box((.60, .014, .56), (.70, .918, .02), Mat("ceramic", "121314"), bevel=.004)
    for i, (dx, dz) in enumerate(((-.15, -.12), (.15, -.12), (-.15, .14), (.15, .14))):
        r_ = .085 if i in (0, 3) else .068
        for q in range(3):
            k.tube([(.70 + dx + math.cos(a) * r_ * (1 - q * .3), .930, .02 + dz + math.sin(a) * r_ * (1 - q * .3)) for a in [math.pi * 2 * t / 14 for t in range(14)]], .0045, CAST, 5, close=True, fine=0 if q == 0 else 1)
    k.box((.60, .13, .045), (.70, .985, -.27), enamel, bevel=.006)
    k.pane(.56, .10, (.70, .985, -.2465), "stove_panel", shine=.25)
    # Pot and pan.
    k.lathe([(0, .935), (.085, .935), (.088, .94), (.088, 1.05), (.092, 1.052), (.084, 1.054), (.084, .945), (0, .945)], (.55, 0, -.10), STEEL, sides=24)
    k.tube([(.55 + .088, 1.03, -.10), (.55 + .20, 1.045, -.04)], .009, PLASTIC, 6, fine=2) if n % 2 else k.lathe([(.090, 1.053), (.07, 1.066), (.012, 1.072), (.010, 1.085), (.018, 1.095), (0, 1.098)], (.55, 0, -.10), STEEL, sides=22)
    if n in (1, 3):
        k.lathe([(0, .935), (.10, .935), (.125, .975), (.120, .975), (.098, .942), (0, .942)], (.85, 0, .14), CAST, sides=24)
        k.tube([(.85, .965, .26), (.86, .985, .42)], .010, CAST, 6, flat=.6)
    # The sink.
    k.box((.56, .012, .44), (-.5, .919, .02), STEEL, bevel=.004)
    for s, w in ((-1, .24), (1, .24)):
        k.box((w, .004, .36), (-.5 + s * .132, .9262, .02), STEEL.of("6a6d70"), bevel=0)
        k.cyl(.022, .003, (-.5 + s * .132, .929, .02), DARK, sides=14, fine=1)
    k.tube([(-.5, .92, -.20), (-.5, 1.13, -.20), (-.5, 1.18, -.16), (-.5, 1.18, -.08), (-.5, 1.12, -.05)], .011, CHROME, 10)
    for s in (-1, 1):
        k.cyl(.012, .035, (-.5 + s * .09, .94, -.20), CHROME, sides=12)
        k.tube([(-.5 + s * .09, .96, -.20), (-.5 + s * .13, .965, -.17)], .006, CHROME, 6, fine=2)
    r = k.r
    for i in range(3):
        k.lathe([(0, 0), (.055, 0), (.10, .014), (.102, .017), (.055, .006), (0, .006)], (-.63, .93 + i * .012, .04), CERAMIC, (r.uniform(-4, 4), 0, r.uniform(-4, 4)), sides=20, fine=2)
    k.lathe([(0, 0), (.026, 0), (.028, .02), (.028, .13), (.012, .16), (.010, .18), (.014, .185), (0, .19)], (-.30, .916, -.21), Mat("chrome", "3aa060"), sides=14, fine=2)
    k.box((.10, .03, .065), (-.27, .932, -.12), FOAM.of("e8c030"), (0, 20, 0), bevel=.006, fine=2)
    # Wall cupboards with the hood between.
    for x, w in ((-.98, .42), (-.55, .42), (-.12, .42), (1.10, .18)):
        k.box((w, .60, .32), (x, 1.80, -.14), c.shade(.9), bevel=.003)
        k.box((w - .012, .585, .018), (x, 1.80, .028), c, bevel=.004)
        k.box((w - .10, .47, .004), (x, 1.80, .039), c.shade(.9), bevel=.002, fine=2)
        handle(k, (x + (w / 2 - .035), 1.60, .037), .09, STEEL, (0, 0, 90))
    k.box((.18, .60, .32), (.20, 1.80, -.14), c.shade(.9), bevel=.003)
    k.cut([(-.31, 1.45), (.20, 1.45), (.20, 1.53), (.05, 1.62), (-.31, 1.62)], .60, (.70, 0, 0), enamel, (0, -90, 0), .004)
    k.box((.60, .48, .32), (.70, 1.86, -.14), c.shade(.95), bevel=.003)
    # Toaster, coffee, jars, a rack of knives, paper towels.
    k.box((.27, .17, .16), (.12, 1.005, -.12), CHROME if n % 2 else PAINT.of("a5161b"), bevel=.03)
    for s in (-1, 1):
        k.box((.20, .003, .022), (.12, 1.091, -.12 + s * .03), DARK, bevel=0, fine=2)
    k.box((.012, .03, .03), (.262, 1.02, -.12), PLASTIC, bevel=.003, fine=2)
    for i in range(3):
        h = .17 - i * .03
        k.cyl(.048 - i * .004, h, (-1.10 + i * .11, .916 + h / 2, -.20), CERAMIC.of(["d8d4c8", "2f5d62", "c9762c"][n % 3]), sides=18)
        k.cyl(.040 - i * .004, .015, (-1.10 + i * .11, .92 + h, -.20), WOOD.of("8a5a30"), sides=16, fine=2)
    k.cyl(.055, .25, (-.80, 1.045, -.18), PAPER.of("f0ede4"), sides=18, bevel=0, fine=2)
    k.box((.05, .16, .09), (.32, .995, -.21), WOOD.of("5a3018"), (-14, 0, 0), bevel=.004)
    for i in range(4):
        k.box((.012, .07, .018), (.305 + (i % 2) * .028, 1.09, -.235 + (i // 2) * .04), PLASTIC.of("161719"), (-14, 0, 0), bevel=.003, fine=1)
    if n in (0, 2, 4):
        goods.carton(k, ["cereal_moon", "", "cereal_bran", "", "cereal_loops"][n], (-.92, .916, .05), 25)
        goods.jug(k, "milk", (-1.10, .916, .06), 10)


@model("furniture", "fridge", 5)
def fridge(k, n):
    m = [PAINT.of("e4e2da"), STEEL, PAINT.of("e4e2da"), PAINT.of("7aa8a0"), PAINT.of("c8b070")][n]
    old = n in (3, 4)
    k.box((.70, 1.74, .60), (0, .93, -.045), m, bevel=.012 if not old else .05)
    k.box((.66, .06, .56), (0, .03, -.03), DARK)
    cut = 1.24 if not old else 1.30
    for y, h in ((.06 + (cut - .065) / 2, cut - .07), ((cut + 1.80) / 2, 1.80 - cut - .005)):
        k.box((.70, h, .075), (0, y, .295), m, bevel=.014 if not old else .032)
        k.box((.68, h - .01, .012), (0, y, .252), RUBBER.of("8a8a88"), bevel=0, fine=2)
    hm = CHROME if old or n == 1 else PLASTIC.of("e0ded6")
    for y0, y1 in ((.80, 1.18), (1.32, 1.52)):
        if old and y0 < 1:
            k.tube([(-.28, 1.0, .33), (-.28, 1.02, .375), (-.28, 1.20, .375), (-.28, 1.22, .33)], .013, hm, 8)
        else:
            k.tube([(-.29, y0, .33), (-.29, y0 + .02, .37), (-.29, y1 - .02, .37), (-.29, y1, .33)], .012, hm, 8, flat=.7)
    r = k.r                                           # what sticks to it
    names = ["photo", "notes", "receipt", "menu", "flyer_cat", "card_north", "calendar", "mail_1", "sticker_0", "sticker_3"]
    for i in range(3 + n % 3 + (n == 0) * 2):
        nm = names[(i * 3 + n) % len(names)]
        size = {"menu": (.15, .195), "calendar": (.18, .24), "photo": (.12, .092), "notes": (.075, .075), "receipt": (.06, .16)}.get(nm, (.11, .07) if nm != "flyer_cat" else (.14, .187))
        x, y = -.10 + (i % 3) * .16 + r.uniform(-.02, .02), 1.60 - (i // 3) * .30 if i < 3 else 1.05 - (i // 3 - 1) * .25
        k.pane(*size, (x, y, .3335 + i * .0002), nm, (0, 0, r.uniform(-6, 6)), fine=2)
        k.cyl(.010, .005, (x, y + size[1] * .42, .336), PLASTIC.of(r.choice(["b3261e", "1f4e9a", "2f8a4a", "e0a030"])), (90, 0, 0), sides=10, fine=1)
    if n in (0, 2):                                   # cereal and a basket on top
        goods.carton(k, "cereal_loops", (-.15, 1.80, .0), 15)
        goods.carton(k, "crackers", (.10, 1.80, -.05), -10)
    if n == 3:
        k.lathe([(0, 0), (.10, 0), (.15, .10), (.145, .10), (.095, .01), (0, .01)], (.05, 1.80, 0), RAW.of("a4824a"), sides=20)


@model("furniture", "bath", 3)
def bath(k, n):
    c = CERAMIC.of(["f0eee8", "f0eee8", "c8a8a0"][n])
    o = lambda w, d, r_, q=8: [(x, y) for x, y in k.rounded(w, d, r_, q)]
    lay = [(1.62, .72, .05, 0), (1.62, .72, .05, .50), (1.65, .75, .06, .505), (1.65, .75, .06, .56), (1.52, .60, .20, .575), (1.48, .56, .20, .55), (1.36, .46, .19, .16), (1.20, .36, .16, .12)]
    if n == 1:                                        # on claw feet
        lay = [(1.10, .34, .16, .14), (1.40, .55, .24, .20), (1.58, .68, .30, .50), (1.65, .75, .33, .57), (1.64, .74, .33, .59), (1.50, .60, .28, .575), (1.40, .52, .25, .24), (1.15, .36, .16, .19)]
        for x in (-.52, .52):
            for z in (-.20, .20):
                k.tube([(x, .20, z), (x * 1.12, .10, z * 1.25), (x * 1.10, .02, z * 1.35)], [.03, .02, .028], BRASS, 8)
    num = 8 if k.lod == 0 else 4 if k.lod == 1 else 2
    rings = []
    for w, d, r_, y in lay:
        pts = []
        for i in range(num * 4):
            a = math.pi / 2 * ((i % num) / max(num - 1, 1)) + math.pi / 2 * (i // num)
            qx, qz = (1, 1, -1, -1)[i // num], (1, -1, -1, 1)[i // num]
            # corner by corner, clockwise seen from above
            cx, cz = [(1, 1), (-1, 1), (-1, -1), (1, -1)][i // num]
            pts.append((cx * (w / 2 - r_) + r_ * math.cos(a), y, cz * (d / 2 - r_) + r_ * math.sin(a)))
        rings.append(pts[::-1])
    k.loft(rings, c, angle=60)
    k.box((1.30, .003, .44), (0, .34, 0), Mat("chrome", "9ab8b8"), bevel=0) if n == 0 else None
    k.tube([(-.72, .57, 0), (-.72, .69, 0), (-.66, .71, 0), (-.60, .67, 0)], .014, CHROME, 10)
    for s in (-1, 1):
        k.cyl(.020, .03, (-.74, .60, s * .11), CHROME, sides=12)
        for a in (0, 90):
            k.box((.055, .010, .010), (-.74, .622, s * .11), CHROME, (0, a, 0), bevel=.002, fine=1)
    k.cyl(.03, .006, (-.655, .50, 0) if n != 1 else (-.70, .50, 0), CHROME, (0, 0, 80), sides=14, fine=2)
    k.box((.09, .03, .06), (.70, .585, .25), Mat("ceramic", "8ab890"), (0, 15, 0), bevel=.010, fine=2)
    k.lathe([(0, 0), (.028, 0), (.030, .15), (.012, .17), (.012, .19), (0, .19)], (.72, .57, -.28), PLASTIC.of("2f8a7a"), sides=14, fine=2)
    k.lathe([(0, 0), (.028, 0), (.030, .13), (.012, .15), (.012, .17), (0, .17)], (.63, .57, -.30), PLASTIC.of("d98d3a"), sides=14, fine=2)
    k.sheet(.36, .60, lambda a, b: (a * .18, .58 + .006 * math.sin(a * 9) - (max(abs(b) - .12, 0) * .40), b * .02 + math.copysign(max(abs(b) - .08, 0) * .07, b)), (.25, .008, .355), KNIT.of("d8d4c8"), nx=10, nz=14) if n != 1 else None


@model("furniture", "toilet", 3)
def toilet(k, n):
    c = CERAMIC.of(["f0eee8", "f0eee8", "c8a8a0"][n])
    k.box((.40, .33, .17), (0, .60, -.225), c, bevel=.022, taper=(-.06, -.06))
    k.box((.425, .035, .195), (0, .775, -.222), c, bevel=.012)
    k.tube([(-.16, .70, -.135), (-.16, .70, -.115), (-.09, .695, -.115)], .007, CHROME, 8)
    rings = []
    num = 20 if k.lod == 0 else 10
    for y, w, d, z in ((0, .24, .44, -.02), (.03, .23, .42, -.02), (.16, .19, .34, -.03), (.28, .30, .44, .03), (.38, .36, .50, .06), (.40, .355, .49, .06)):
        rings.append([(w / 2 * math.sin(a), y, z + d / 2 * math.cos(a)) for a in [2 * math.pi * i / num for i in range(num)]])
    k.loft(rings, c, angle=60)
    seat_ = PLASTIC.of("f0eee8") if n != 1 else WOOD.of("8a5a30")
    up = n == 1
    egg = [(-.185 * math.sin(a), .245 * math.cos(a)) for a in [2 * math.pi * i / num for i in range(num)]]
    if up:
        k.lathe([(.12, .402), (.16, .404), (.175, .402)], (0, 0, .06), c, sides=22, squash=(1, 1.35))
        k.cyl(.12, .01, (0, .36, .06), Mat("chrome", "9ab8b8"), sides=20, bevel=0)
        k.cut(egg, .018, (0, .64, -.115), seat_, (-8, 0, 0), .006)
    else:
        k.cut(egg, .018, (0, .415, .06), seat_, (-90, 0, 0), .005)
        k.cut(egg, .016, (0, .433, .06), seat_, (-90, 0, 0), .006)
    k.cyl(.052, .10, (.12, .85, -.22), PAPER.of("f0ede4"), sides=18, bevel=0)
    k.cyl(.018, .102, (.12, .85, -.22), CARD, sides=10, bevel=0, fine=2)
    for s in (-1, 1):
        k.ball(.014, (s * .105, .02, .0), c, 8, fine=1, half=True)


@model("furniture", "basin", 4)
def basin(k, n):
    c = CERAMIC.of("f0eee8")
    if n in (0, 3):
        k.lathe([(.11, 0), (.10, .03), (.065, .12), (.06, .60), (.09, .74), (.12, .78)], (0, 0, -.06), c, sides=22)
    else:
        k.box((.54, .74, .36), (0, .40, -.02), B if n == 1 else ROOMWOOD, bevel=.005)
        for s in (-1, 1):
            k.box((.25, .60, .016), (s * .132, .42, .168), B if n == 1 else ROOMWOOD, bevel=.004)
            knob(k, (s * .03, .62, .176), STEEL)
    num = 24 if k.lod == 0 else 12
    rings = []
    for y, w, d, p in ((.76, .30, .24, 2.5), (.80, .50, .36, 3), (.86, .60, .42, 4), (.905, .60, .42, 4), (.91, .585, .405, 4), (.905, .45, .28, 2.4), (.83, .36, .22, 2.2), (.80, .14, .10, 2)):
        rings.append([(math.copysign(abs(math.sin(a)) ** (2 / p), math.sin(a)) * w / 2, y, (.0 if y > .84 and w > .5 else .02) + math.copysign(abs(math.cos(a)) ** (2 / p), math.cos(a)) * d / 2) for a in [2 * math.pi * (i + .5) / num for i in range(num)]])
    k.loft(rings, c, angle=60)
    k.tube([(0, .905, -.165), (0, .99, -.16), (0, 1.005, -.12), (0, .985, -.05)], .012, CHROME, 10)
    for s in (-1, 1):
        k.cyl(.017, .04, (s * .10, .925, -.165), CHROME, sides=12)
        k.box((.05, .009, .012), (s * .10, .95, -.158), CHROME, (0, s * 20, 0), bevel=.002, fine=2)
    k.cyl(.018, .003, (0, .803, .02), CHROME, sides=12, fine=1)
    if n in (0, 2):                                   # cabinet with a mirror door
        k.box((.50, .60, .11), (0, 1.40, -.155), PAINT.of("e0ded6"), bevel=.004)
        k.box((.475, .575, .005), (0, 1.40, -.098), Mat("chrome", "c0d0d4", wear=0), bevel=.001)
    else:
        k.box((.52, .62, .022), (0, 1.40, -.198), WOOD.of("5a3018") if n == 1 else BRASS, bevel=.007)
        k.box((.46, .56, .004), (0, 1.40, -.186), Mat("chrome", "c0d0d4", wear=0), bevel=.001)
    k.box((.36, .05, .05), (0, 1.75, -.18), CHROME, bevel=.006)
    for i in range(3):
        k.ball(.034, (-.12 + i * .12, 1.70, -.15), glow("ffe8c0", 1.6), 12)
    k.lathe([(0, 0), (.030, 0), (.032, .085), (.029, .085), (.026, .008), (0, .008)], (-.22, .91, -.12), GLASS, sides=16, fine=2)
    for i, cc in enumerate(("b3261e", "1f8a9a")):
        k.tube([(-.225 + i * .012, .92, -.12), (-.245 + i * .05, 1.05, -.13 + i * .02)], .0035, PLASTIC.of(cc), 6, fine=2)
        k.box((.010, .025, .012), (-.247 + i * .053, 1.055, -.13 + i * .02), PLASTIC.of("f0eee8"), bevel=.002, fine=1)
    k.box((.075, .024, .05), (.22, .922, -.10), Mat("ceramic", "8ab890"), (0, 20, 0), bevel=.008, fine=2)


@model("furniture", "plant", 8)
def plant(k, n):
    r = k.r
    pot = [A, CERAMIC.of("8a4a2c"), RAW.of("a4824a"), CERAMIC.of("d8d4c8"), A, CERAMIC.of("2f5d62"), CONCRETE_, CERAMIC.of("8a4a2c")][n]
    k.lathe([(0, 0), (.125, 0), (.13, .01), (.170, .32), (.182, .33), (.182, .36), (.160, .365), (.155, .32)], (0, 0, 0), pot, sides=26, edges=(3, 4), least=8)
    k.cyl(.155, .02, (0, .315, 0), Mat("carpet", "2a1c12"), sides=20, bevel=0)
    k.lathe([(0, 0), (.16, 0), (.175, .02), (.165, .02), (.155, .008)], (0, .001, 0), pot.shade(.8), sides=22, fine=2)
    if n in (0, 4):                                   # fig: big leaves up a trunk
        pts = [(0, .30, 0), (.02, .55, .01), (-.02, .85, -.01), (.01, 1.15, .02)]
        k.tube(pts, [.020, .017, .013, .006], RAW.of("6a5238"), 8)
        for i in range(34 if k.lod == 0 else 22):
            h = r.uniform(.55, 1.30)
            a = i * 137.5
            leaf(k, (0, h, 0), a, r.uniform(-10, 50) + (h - .6) * 40, .20, .10, "2f6a3a", stem=.05)
    elif n == 1:                                      # snake plant
        for i in range(17):
            a, h = r.uniform(0, 360), r.uniform(.45, .95)
            q = r.uniform(.02, .10)
            leaf(k, (math.sin(math.radians(a)) * q, .32, math.cos(math.radians(a)) * q), a, r.uniform(76, 90), h, .032, "4a7a3e", stem=0, fold=.4)
    elif n in (2, 7):                                 # palm
        for i in range(12 if k.lod < 2 else 7):
            a = i * 137.5 + r.uniform(-10, 10)
            h, out = r.uniform(.7, 1.0), r.uniform(.24, .34)
            s, c = math.sin(math.radians(a)), math.cos(math.radians(a))
            pts = [(0, .32, 0), (s * out * .25, .32 + h * .6, c * out * .25), (s * out * .65, .32 + h * .92, c * out * .65), (s * out, .32 + h * .86, c * out)]
            k.tube(pts, [.007, .006, .004, .002], LEAF.of("5a7a34"), 4)
            for q in range(9 if k.lod == 0 else 5):
                t = .35 + .65 * q / (9 if k.lod == 0 else 5)
                g = t * 3
                i0 = min(int(g), 2)
                f = g - i0
                p = [pts[i0][e] + (pts[i0 + 1][e] - pts[i0][e]) * f for e in range(3)]
                for side in (-1, 1):
                    leaf(k, p, a + side * 62, 12 - t * 30, .19 * (1.1 - t * .45), .013, "4a7a34", stem=0)
    elif n == 3:                                      # split leaves
        for i in range(13 if k.lod < 2 else 8):
            a, h, out = i * 137.5, r.uniform(.35, .85), r.uniform(.05, .16)
            s, c = math.sin(math.radians(a)), math.cos(math.radians(a))
            k.tube([(0, .32, 0), (s * out * .4, .32 + h * .7, c * out * .4), (s * out, .32 + h, c * out)], .006, LEAF.of("4a7a34"), 5)
            leaf(k, (s * out, .32 + h, c * out), a, r.uniform(-45, -5), .24, .115, "2a6a34", stem=0, notch=True)
    elif n == 5:                                      # ivy spilling over
        leaves(k, (0, .42, 0), (.20, .16, .20), "3a7a3a", 130, .055)
        for i in range(9):
            a = math.radians(i * 40 + r.uniform(-10, 10))
            s, c, q = math.sin(a), math.cos(a), r.uniform(.12, .26)
            pts = [(s * .10, .36, c * .10), (s * .19, .39, c * .19), (s * .215, .36 - q * .5, c * .215), (s * .21, .36 - q, c * .21)]
            k.tube(pts, .003, LEAF.of("5a7a34"), 4, fine=2)
            for j in range(8):
                p = pts[1 + j * 2 // 8]
                leaf(k, (p[0], .39 - q * j / 8, p[2]), math.degrees(a) + r.uniform(-60, 60), r.uniform(-60, 10), .055, .024, "3a7a3a", stem=0)
    else:                                             # a bush
        k.tube([(0, .3, 0), (.01, .6, 0), (0, .85, .01)], [.018, .014, .008], RAW.of("6a5238"), 8)
        leaves(k, (0, .92, 0), (.23, .30, .23), "3a6a30", 260, .075)


CONCRETE_ = Mat("concrete", "b8b2a4")


def leaf(k, at, yaw, up, long, wide, c, stem=0.0, fold=.25, notch=False):
    """One leaf that points out along yaw, rising by `up` degrees."""
    shade_ = k.r.uniform(.65, 1.3)
    m = LEAF.of(c).shade(shade_)
    if k.lod == 2:
        wide *= 1.3
    n = 5 if k.lod == 0 else 3 if k.lod == 1 else 2
    v, f, uv = [], [], []
    for i in range(n + 1):
        t = i / n
        w = wide * math.sin(math.pi * min(t * .92 + .06, 1)) ** .8
        if notch and i % 2 and k.lod == 0:
            w *= .62
        y = -long * .22 * t * t * (1 if up < 60 else 0)
        z = stem + long * t
        v += [(-w, y + w * fold, z), (0, y, z), (w, y + w * fold, z)]
    for i in range(n):
        for q in (0, 1):
            a = i * 3 + q
            f += [(a, a + 3, a + 4, a + 1), (a, a + 1, a + 4, a + 3)]
    k.push(at, (0, yaw, 0))
    k.push((0, 0, 0), (-up, 0, 0))
    if stem:
        k.tube([(0, 0, 0), (0, 0, stem)], .003, m, 4, fine=1)
    k.add(v, f, m, None, None, angle=70)
    k.pop()
    k.pop()


@model("furniture", "lamp_floor", 5)
def lamp_floor(k, n):
    m = [DARK, BRASS, ROOMWOOD, DARK, CHROME][n]
    if n == 2:                                        # tripod
        for a in (30, 150, 270):
            s, c = math.sin(math.radians(a)), math.cos(math.radians(a))
            k.tube([(s * .17, 0, c * .17), (s * .02, 1.28, c * .02)], [.011, .015], m, 8)
        k.cyl(.035, .05, (0, 1.29, 0), BRASS, sides=16)
    else:
        k.lathe([(0, 0), (.14, 0), (.145, .008), (.13, .022), (.04, .032), (.018, .06)], (0, 0, 0), m, sides=28)
        k.cyl(.0115, 1.28, (0, .68, 0), m, sides=10, bevel=0)
        for y in (.45, .92):
            k.ball(.021, (0, y, 0), m, 10, fine=2)
    if n in (0, 1, 2):
        shade(k, (0, 1.33, 0), .095, .165, .25)
        k.tube([(.05, 1.40, 0), (.05, 1.24, 0)], .0015, BRASS, 4, fine=1)
        k.ball(.006, (.05, 1.235, 0), BRASS, 6, fine=1)
    elif n == 3:                                      # uplighter
        k.lathe([(.02, 1.30), (.05, 1.34), (.15, 1.46), (.17, 1.52), (.166, 1.522), (.145, 1.465), (.04, 1.36), (0, 1.36)], (0, 0, 0), Mat("ceramic", "ffe0b0", glow=1.4), sides=26)
    else:                                             # three spots
        for i, (a, y) in enumerate(((20, 1.52), (150, 1.34), (270, 1.16))):
            k.push((0, y, 0), (0, a, 0))
            k.tube([(0, 0, 0), (0, .01, .05)], .006, m, 6)
            k.lathe([(.020, 0), (.028, .01), (.052, .085), (.050, .085), (.026, .012), (0, .01)], (0, .02, .06), PAINT.of(["a5161b", "e0a030", "2f5d62"][i]), (115, 0, 0), sides=18)
            k.ball(.024, (0, -.015, .115), glow("ffe0b0", 1.6), 10)
            k.pop()
    k.tube([(.10, .006, -.10), (.13, .004, -.15), (.10, .004, -.17)], .003, PLASTIC, 5, fine=1)


@model("furniture", "stereo", 4)
def stereo(k, n):
    m = [ROOMWOOD, WOOD.of("4a2a14"), ROOMWOOD, DARK][n]
    k.box((.90, .026, .40), (0, .487, 0), m, bevel=.004)
    for x in (-.437, 0, .437):
        k.box((.024, .43, .38), (x, .26, 0), m, bevel=.002)
    k.box((.88, .024, .38), (0, .045, 0), m, bevel=.002)
    k.box((.88, .42, .010), (0, .26, -.185), m.shade(.7), bevel=0)
    for s in (-1, 1):
        for z in (-.15, .15):
            leg(k, s * .40, z, .035, DARK, 2, .015)
    b = n * 5
    x = -.415
    while x < .41:                                    # records below
        if abs(x) > .02:
            goods.record(k, b, (x, .058, .02), (0, 90, k.r.uniform(-1.5, 1.5)))
            b += 1
        x += .0125 if k.lod == 0 else .03
    face = Mat("steel", "b8b4a8") if n in (0, 1) else PLASTIC.of("161719")
    k.box((.42, .13, .30), (0, .565, 0), face, bevel=.004)
    k.pane(.41, .12, (0, .566, .1512), "stereo_front", shine=.35, gloss=.4)
    for i, x in enumerate((-.17, .15)):
        k.cyl(.020, .020, (x, .55, .160), STEEL, (90, 0, 0), sides=18, bevel=.003, fine=2)
    if n in (0, 1, 2):                                # turntable
        k.box((.42, .045, .33), (0, .653, 0), WOOD.of("5a3018") if n else PLASTIC.of("161719"), bevel=.004)
        k.lathe([(0, .676), (.148, .676), (.150, .682), (.148, .688), (.05, .688), (.05, .6885), (0, .6885)], (-.04, 0, 0), Mat("plastic", "0c0c0d"), sides=36, least=12)
        k.cyl(.05, .001, (-.04, .6892, 0), PAPER.of(["b3261e", "e0a030", "2f5d62"][n]), sides=20, bevel=0)
        k.cyl(.018, .035, (.165, .692, -.11), CHROME, sides=12)
        k.tube([(.165, .705, -.11), (.155, .702, .05), (.10, .694, .085)], .004, CHROME, 6)
        k.box((.018, .010, .032), (.095, .692, .088), PLASTIC, (0, 55, 0), bevel=.002, fine=2)
    else:
        k.box((.34, .10, .26), (0, .69, 0), PLASTIC.of("26282b"), bevel=.01)
        k.pane(.32, .085, (0, .69, .1312), "radio_cd", shine=.6)
    for s in (-1, 1):                                 # speakers
        k.box((.20, .37, .25), (s * .335, .685, 0), m if n != 3 else PLASTIC.of("161719"), bevel=.004)
        k.box((.18, .35, .008), (s * .335, .685, .126), Mat("fabric", "141414") if n % 2 else PLASTIC.of("141414"), bevel=.003)
        if n % 2 == 0:
            for y, r_ in ((.62, .070), (.79, .032)):
                k.lathe([(r_, 0), (r_ * .97, .006), (r_ * .82, .004), (r_ * .35, -.012), (r_ * .30, -.004), (0, .002)], (s * .335, y, .130), RUBBER.of("26282b"), (90, 0, 0), sides=24)
                k.lathe([(r_ * 1.02, 0), (r_ * 1.10, .004), (r_ * 1.0, .007)], (s * .335, y, .130), STEEL, (90, 0, 0), sides=24, fine=2)


@model("furniture", "table_dining", 5)
def table_dining(k, n):
    m = [ROOMWOOD, ROOMWOOD, WOOD.of("a06a38"), WHITE, ROOMWOOD][n]
    k.box((1.5, .034, .9), (0, .743, 0), m if n != 3 else WOOD.of("8a5a30"), bevel=.009)
    for s in (-1, 1):
        k.box((1.28, .08, .022), (0, .686, s * .37), m)
        k.box((.022, .08, .70), (s * .66, .686, 0), m)
        for z in (-.38, .38):
            leg(k, s * .67, z, .726, m, n % 3, .036)
    y = .76
    r = k.r
    if n in (1, 4):
        k.sheet(1.0, .42, lambda a, b: .003 + .002 * math.sin(a * 14), (0, y, 0), CLOTH, nx=12, nz=4)
    if n in (0, 1, 4):                                # a bowl or flowers in the middle
        if n:
            k.lathe([(0, 0), (.045, 0), (.065, .05), (.055, .12), (.032, .16), (.042, .19), (.036, .19), (.028, .16), (0, .02)], (0, y + .004, 0), CERAMIC.of("2f5d62"), sides=22)
            for i in range(9):
                a, q, h = r.uniform(0, 6.3), r.uniform(.03, .11), r.uniform(.14, .22)
                k.tube([(0, y + .12, 0), (math.sin(a) * q * .5, y + .18 + h * .5, math.cos(a) * q * .5), (math.sin(a) * q, y + .17 + h, math.cos(a) * q)], .003, LEAF.of("4a7a34"), 4)
                k.lathe([(0, 0), (.022, .004), (.030, .016), (.020, .020), (0, .012)], (math.sin(a) * q, y + .17 + h, math.cos(a) * q), FOAM.of(r.choice(["e8c030", "d84a6a", "f0eee8", "c9462c"])), (r.uniform(-30, 30), 0, r.uniform(-30, 30)), sides=8)
            leaves(k, (0, y + .22, 0), (.07, .05, .07), "3a7a3a", 26, .06)
        else:
            k.lathe([(0, 0), (.06, 0), (.12, .05), (.15, .09), (.145, .09), (.11, .05), (0, .012)], (0, y, 0), CERAMIC.of("d8d4c8"), sides=28)
            for i in range(7):
                k.ball(.036, (r.uniform(-.07, .07), y + .075 + r.uniform(0, .03), r.uniform(-.07, .07)), Mat("leather", r.choice(["e8771c", "b3261e", "8aae3c", "e8c030"])), 12)
    if n in (2, 3, 0):                                # places set, or breakfast left standing
        for sx, sz, turn in ((-.38, .28, 0), (.38, -.28, 180), (-.38, -.28, 180), (.38, .28, 0))[:4 if n == 2 else 2]:
            k.push((sx, y, sz), (0, turn, 0))
            food.food(k, k.r.choice([7, 2, 8])) if n != 2 else k.lathe([(0, .004), (.055, .004), (.06, 0), (.115, .016), (.117, .019), (.066, .008), (0, .008)], (0, 0, 0), CERAMIC, sides=28)
            for q, x in enumerate((-.15, .15, .17)):
                k.box((.011, .002, .19), (x, .002, 0), STEEL, bevel=0, fine=2)
                k.box((.020, .002, .05), (x, .003, -.09), STEEL, bevel=0, fine=1)
            k.push((.16, 0, -.13)); food.cup(k, 2 if q % 2 else 7); k.pop()
            k.pop()
    if n in (3, 1):
        k.pane(.26, .17, (.35, y + .001, .12), "news_1", (-90, 0, 12), crop=(0, .5, 1, 1))
        k.pane(.19, .095, (-.42, y + .001, .20), "mail_0", (-90, 0, -8), fine=2)
