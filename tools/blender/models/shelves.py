"""Shop fittings with things on them."""
import math

from kit import (A, B, CARD, CHROME, CLOTH, FABRIC, GLASS, KNIT, LEATHER, PAINT, PAPER, PLASTIC, RAW, ROOMWOOD, RUBBER, STEEL, WOOD, ZINC, Mat, glow)
from . import model
from .goods import (BOOKS, RECORDS, bottle, book_row, bookish, can, carton, fill, jug, pouch, price_strip, record, smokes)

METAL = PAINT.of("c9c8c0")
DARK = PAINT.of("3a3d40")


def upright(k, h, x, z, m=METAL):
    k.box((.032, h, .032), (x, h / 2, z), m, bevel=.003)
    for i in range(int(h / .10)):                     # the slots shelves hook into
        for dx in (-.007, .007):
            k.box((.004, .022, .002), (x + dx, .10 + i * .10, z + .0165), PAINT.of("1a1a1a"), bevel=0, fine=1)


def metal_shelf(k, w, d, y, z, m=METAL, price=True):
    k.box((w, .028, d), (0, y - .014, z), m, bevel=.003)
    k.box((w, .034, .006), (0, y - .008, z + d / 2 + .003), m, bevel=.0015, fine=2)
    for s in (-1, 1):
        k.cut([(0, 0), (d * .8, 0), (0, -.075)], .003, (s * (w / 2 - .004), y - .028, z - d / 2), m, (0, -90, 0), fine=1)
    if price:
        price_strip(k, -w / 2, w / 2, y - .008, z + d / 2 + .009)


THEMES = [["box", "tins", "sacks", "sauce"], ["jugs", "hard", "paint", "spray", "oil"], ["meds", "pills", "box"], ["chips", "box", "tins", "pets"], ["hard", "oil", "jugs", "spray"], ["box", "tins", "chips", "sacks"]]


@model("furniture", "shelf_wall", 6)
def shelf_wall(k, n):
    k.box((1.8, 2.06, .012), (0, 1.05, -.196), METAL)
    for x in (-.884, 0, .884):
        upright(k, 2.1, x, -.178)
    k.box((1.8, .10, .38), (0, .05, -.01), DARK, bevel=.004)
    k.box((1.8, .14, .02), (0, 2.03, -.17), A, fine=2)
    full = (.96, .95, .97, .55, .30, .93)[n]
    for i, y in enumerate((.13, .50, .88, 1.26, 1.64)):
        d = .38 if i < 2 else .33
        metal_shelf(k, 1.74, d, y, -.17 + d / 2)
        fill(k, THEMES[n], -.85, .85, y, -.17 + d - .012, d, .34 if i < 4 else .40, full)


@model("furniture", "shelf_low", 4)
def shelf_low(k, n):
    k.box((1.8, 1.31, .012), (0, .68, -.196), METAL)
    for x in (-.884, 0, .884):
        upright(k, 1.35, x, -.178)
    k.box((1.8, .10, .38), (0, .05, -.01), DARK, bevel=.004)
    for i, y in enumerate((.13, .52, .93)):
        d = .38 if i == 0 else .33
        metal_shelf(k, 1.74, d, y, -.17 + d / 2)
        fill(k, THEMES[(n * 2 + 1) % 6], -.85, .85, y, -.17 + d - .012, d, .36, .94)


@model("furniture", "gondola", 5)
def gondola(k, n):
    k.box((2.4, .12, .86), (0, .06, 0), DARK, bevel=.005)
    k.box((2.36, 1.26, .02), (0, .75, 0), METAL)
    for s in (0, 180):
        k.push((0, 0, 0), (0, s, 0))
        for x in (-1.18, 0, 1.18):
            upright(k, 1.38, x, .024)
        what = THEMES[(n + (3 if s else 0)) % 6]
        for i, y in enumerate((.15, .55, .95)):
            d = .39 if i == 0 else .34
            metal_shelf(k, 2.33, d, y, .035 + d / 2)
            fill(k, what, -1.15, 1.15, y, .035 + d - .012, d, .37, .94, two=False)
        k.pop()
    k.box((2.4, .03, .10), (0, 1.385, 0), METAL)
    for x in (-1.0, 1.0):                             # the aisle's end: a clip with an offer
        k.pane(.16, .11, (x, 1.33, .035), "sale", (-6, 0, 0), fine=1)


WOODS = [WOOD.of("6e4526"), WOOD.of("3d2415"), ROOMWOOD, WOOD.of("a4774a"), ROOMWOOD]


def case(k, w, h, d, m, ys, back=True, feet=.07):
    t = .024
    for s in (-1, 1):
        k.box((t, h, d), (s * (w / 2 - t / 2), h / 2, 0), m, bevel=.002)
    k.box((w + .02, .030, d + .015), (0, h - .015, .004), m, bevel=.005)
    k.box((w - t * 2, feet, .018), (0, feet / 2, d / 2 - .022), m)
    if back:
        k.box((w - t * 2, h - feet, .008), (0, h / 2 + feet / 2, -d / 2 + .008), m.shade(.75), bevel=0)
    for y in ys:
        k.box((w - t * 2, .022, d - .02), (0, y - .011, .004), m, bevel=.002)


@model("furniture", "bookcase", 6)
def bookcase(k, n):
    m = WOODS[n % 5]
    ys = (.092, .44, .79, 1.14, 1.48, 1.82)
    case(k, 1.2, 2.2, .32, m, ys)
    k.box((1.24, .05, .03), (0, 2.155, .158), m, bevel=.008, fine=2)
    for i, y in enumerate(ys):
        gaps, mess = (.08, .10) if n != 3 else (.45, .25)
        book_row(k, -.565, .565, y, .128, .33, k.r.randrange(BOOKS), gaps, mess)
    if n in (4, 5):                                   # a few things that aren't books
        k.lathe([(0, 0), (.03, 0), (.055, .05), (.045, .11), (.025, .14), (.032, .155)], (.40, 1.82, .04), Mat("ceramic", "2f5d62"), sides=16)


@model("furniture", "bookcase_low", 5)
def bookcase_low(k, n):
    m = WOODS[(n + 3) % 5]
    k.box((1.6, .03, .42), (0, 1.185, 0), m, bevel=.005)
    k.box((1.56, .07, .34), (0, .035, 0), m)
    for s in (-1, 1):
        k.box((.026, 1.17, .40), (s * .787, .585, 0), m, bevel=.003)
    k.box((1.55, 1.1, .012), (0, .63, 0), m.shade(.8), bevel=0)
    for s in (0, 180):
        k.push((0, 0, 0), (0, s, 0))
        for i, y in enumerate((.085, .45, .81)):
            k.box((1.55, .02, .19), (0, y - .01, .10), m, bevel=.002)
            if i == 2 and n % 2 == 0:                 # the top one shows covers
                x, b = -.70, k.r.randrange(BOOKS)
                while x < .68:
                    k.push((x, y, .135), (-14, 0, 0))
                    for q in range(3 if k.lod == 0 else 1):
                        bookish(k, b, (0, 0, -q * .022 + .01), .235, .021, .155, front=True)
                    k.pop()
                    x += .185
                    b += 1
                k.box((1.55, .025, .012), (0, y + .012, .188), m, fine=2)
            else:
                book_row(k, -.76, .76, y, .175, .33, k.r.randrange(BOOKS), .07, .10)
        k.pop()
    for i in range(3):                                # new arrivals on top
        x = -.55 + i * .5
        for q in range(k.r.randrange(2, 5)):
            with k.push((x, 1.20 + q * .032, k.r.uniform(-.02, .02)), (0, k.r.uniform(-9, 9), 0)):
                bookish(k, i * 9 + q + n * 11, (.12, .016, 0), .24, .032, .16, turn=(0, 0, 90))


@model("furniture", "magazine_rack", 2)
def magazine_rack(k, n):
    for s in (-1, 1):
        k.tube([(s * .45, 0, .16), (s * .45, .05, .16), (s * .45, 1.62, -.14), (s * .45, 1.62, -.16), (s * .45, 0, -.16)], .011, DARK, 8)
    i = n * 5
    for row in range(5):
        y, z = .16 + row * .30, .135 - row * .056
        k.box((.90, .012, .06), (0, y, z), DARK, bevel=.002)
        k.tube([(-.45, y + .07, z + .035), (.45, y + .07, z + .035)], .004, CHROME, 6, fine=2)
        for x in range(4 if n else 5):
            w = .165 if n == 0 else .20
            for q in range(3 if k.lod == 0 else 1):
                k.pane(w * .97, .22, ((x - (1.5 if n else 2)) * (w + .012), y + .118, z + .012 - q * .006), "mag_%d" % ((i + x + row * 5) % 12) if n == 0 else "news_%d" % ((x + row) % 4), (-10.5, k.r.uniform(-2, 2), 0), gloss=.75 if n == 0 else 0,
                       both=q == 2)


@model("furniture", "table_goods", 5)
def table_goods(k, n):
    m = ROOMWOOD if n % 2 else RAW.of("b59a74")
    k.box((1.5, .038, .9), (0, .766, 0), m, bevel=.006)
    for s in (-1, 1):
        k.box((1.36, .09, .022), (0, .70, s * .39), m)
        k.box((.022, .09, .74), (s * .68, .70, 0), m)
        for t in (-1, 1):
            k.box((.065, .745, .065), (s * .69, .372, t * .385), m, bevel=.006, taper=(-.25, -.25))
    r = k.r
    if n in (0, 1):                                   # books in piles, one propped on top of each
        b = n * 31
        for i in range(6):
            for j in range(3):
                x, z = -.60 + i * .24, -.27 + j * .27
                y = .785
                for q in range(r.randrange(2, 6) if j else r.randrange(5, 8)):
                    with k.push((x, y + .0145, z), (0, r.uniform(-5, 5) + 90, 0)):
                        bookish(k, b, (.115, 0, 0), .23, .029, .155, turn=(0, 0, 90))
                    y += .029
                b += 1
    elif n == 2:                                      # folded sweaters
        for i in range(5):
            for j in range(2):
                y = .787
                c = r.choice(["7b2f35", "2f4a36", "c9b48c", "2b3a55", "8a8f92", "b9572b"])
                for q in range(r.randrange(2, 6)):
                    k.soft((.25, .042, .30), (-.58 + i * .29, y + .021, -.20 + j * .40), KNIT.of(c), (0, r.uniform(-3, 3), 0), puff=.25, round_=.48, n=5)
                    y += .037
                k.pane(.05, .03, (-.58 + i * .29, y - .02, -.20 + j * .40 + .152), "receipt", crop=(.06, .6, .94, .8), fine=1)
    elif n == 3:                                      # candles, soap, jars
        for i in range(9):
            for j in range(5):
                x, z = -.66 + i * .165, -.34 + j * .17
                c = r.choice(["e8dcc0", "a63c3a", "2f5d62", "d9a441", "8a9a78", "efeadc"])
                h = r.uniform(.07, .12)
                k.cyl(.034, h, (x, .785 + h / 2, z), Mat("ceramic", c), sides=14)
                k.cyl(.036, .012, (x, .785 + h, z), STEEL, sides=14, fine=2)
                k.pane(.045, .04, (x, .785 + h * .5, z + .0345), "vitamins", crop=(.28, .3, .72, .68), fine=1)
    else:
        fill(k, ["box", "sacks", "tins"], -.70, .70, .787, .40, .3, .3, .95)
        fill(k, ["tins", "sauce", "box"], -.70, .70, .787, .02, .3, .3, .95)


@model("furniture", "rack_tall", 4)
def rack_tall(k, n):
    blue, orange = PAINT.of("1f4e9a"), PAINT.of("d9681f")
    for s in (-1, 1):
        for z in (-.44, .44):
            k.box((.085, 3.2, .065), (s * 1.26, 1.6, z), blue, bevel=.004)
            k.box((.13, .008, .11), (s * 1.26, .004, z), blue, fine=1)
            for i in range(30):
                k.box((.018, .035, .067), (s * 1.26, .15 + i * .10, z), PAINT.of("101820"), bevel=0, fine=1)
        for i in range(4):
            y = .3 + i * .75
            k.tube([(s * 1.26, y, -.44), (s * 1.26, y + .62, .44)], .014, blue, 6)
    r = k.r
    for i, y in enumerate((.16, 1.22, 2.28)):
        for z in (-.45, .45):
            k.box((2.44, .11, .045), (0, y - .055, z), orange, bevel=.004)
        for x in range(5):
            k.box((.46, .02, .92), (-.96 + x * .48, y + .010, 0), RAW.of("b59a74"), bevel=.002)
        y += .02
        kind = (n + i) % 4
        if kind == 0:                                 # cartons
            x = -1.17
            while x < 1.0:
                w, h, d = r.uniform(.34, .56), r.uniform(.28, .44), r.uniform(.5, .8)
                w = min(w, 1.18 - x)
                yy = y
                for _q in range(2 if h < .4 else 1):
                    box_card(k, (w - .02, h, d), (x + w / 2, yy, r.uniform(-.05, .05)), r.randrange(3))
                    yy += h
                x += w
        elif kind == 1:                               # drums
            for x in range(4):
                drum(k, (-.88 + x * .59, y, 0), ["1f4e9a", "2a2b2d", "8e2f2a", "2f5a3a"][(x + n) % 4])
        elif kind == 2:                               # tires on their sides
            for x in range(3):
                for q in range(4):
                    tire(k, (-.8 + x * .8, y + .10 + q * .2, 0), .33, .20)
        else:                                         # sacks and pails
            for x in range(2):
                for q in range(5):
                    k.push((-.72 + x * .62, y + q * .135, 0), (0, r.uniform(-4, 4) + (90 if q % 2 else 0), 0))
                    pouch(k, "cement", (0, 0, .29), lie=True)
                    k.pop()
            for x in range(4):
                pail(k, (.48 + (x % 2) * .34, y, -.2 + (x // 2) * .36), ["e8e4d8", "d9681f"][x % 2])


def box_card(k, size, at, print_=0, turn=0.0, open_=False, tint=None, tape=True):
    """A shipping box, its foot at `at`."""
    w, h, d = size
    m = CARD.of(tint or k.r.choice(["b98f5f", "a87f50", "c49a68", "b08a62"]))
    with k.push(at, (0, turn, 0)):
        if open_:
            t = .006
            for s in (-1, 1):
                k.box((t, h, d), (s * (w / 2 - t / 2), h / 2, 0), m, bevel=0)
                k.box((w, h, t), (0, h / 2, s * (d / 2 - t / 2)), m, bevel=0)
                k.box((w * .5, t, d), (s * (w / 2 + w * .21), h + w * .10, 0), m, (0, 0, s * 26), bevel=0)
                k.box((w, t, d * .35), (0, h - .02, s * (d / 2 + d * .15)), m, (s * 22, 0, 0), bevel=0)
            k.box((w - .01, t, d - .01), (0, t, 0), m, bevel=0)
        else:
            k.box((w, h, d), (0, h / 2, 0), m, bevel=.004)
            k.box((w * .996, .0015, .003), (0, h + .0004, 0), CARD.of("5a4028"), bevel=0, fine=1)
            if tape:
                k.box((w + .002, .0014, .052), (0, h + .0008, 0), PLASTIC.of("c9a878"), bevel=0, fine=2)
                for s in (-1, 1):
                    k.box((.0014, h * .22, .052), (s * (w / 2 + .0006), h * .89, 0), PLASTIC.of("c9a878"), bevel=0, fine=2)
            p = ["stamp_box", "stamp_freight", "stamp_fish"][print_ % 3]
            a = 200 / 130 if print_ % 3 == 0 else 260 / 120
            pw = min(w * .7, h * .6 * a)
            tone = m.color
            k.pane(pw, pw / a, (0, h * .5, d / 2 + .0012), p, tint=tone, gloss=.05, fine=2)
            pw = min(d * .7, h * .6 * a)
            k.pane(pw, pw / a, (w / 2 + .0012, h * .5, 0), p, (0, 90, 0), tint=tone, gloss=.05, fine=2)


def drum(k, at, color="1f4e9a", r=.29, h=.88, rust=False, label=None):
    m = PAINT.of(color)
    with k.push(at, (0, k.r.uniform(0, 360), 0)):
        pr = [(0, .012), (r * .95, .012), (r * .96, 0), (r, 0), (r, .012), (r * .985, .02), (r * .985, h * .31), (r * 1.012, h * .325), (r * 1.012, h * .345), (r * .985, h * .36), (r * .985, h * .64), (r * 1.012, h * .655), (r * 1.012, h * .675), (r * .985, h * .69),
              (r * .985, h - .02), (r, h - .012), (r, h), (r * .96, h), (r * .95, h - .014), (0, h - .014)]
        k.lathe(pr, (0, 0, 0), m, sides=28, edges=(2, 3, 6, 7, 8, 10, 11, 12, 15, 16), least=9)
        k.cyl(.030, .012, (r * .62, h - .008, 0), STEEL, sides=10, fine=1)
        k.cyl(.018, .012, (-r * .62, h - .008, 0), STEEL, sides=8, fine=1)
        if label:
            k.lathe([(r * .988, h * .38), (r * .988, h * .62)], (0, 0, 0), PAPER.of((1, 1, 1), wear=.2), sides=8, arc=52, fine=2, print_band=None)
            k.pane(.20, .20, (0, h * .5, r * 1.004), label, (0, 0, 0), fine=2)


def tire(k, at, r=.32, w=.20, turn=(0, 0, 0), rim=None):
    """Lies flat unless turned. at = its middle."""
    with k.push(at, turn):
        h = w / 2
        ri = r * .62
        pr = [(ri, -h * .72), (ri * 1.06, -h * .92), (r * .80, -h), (r * .94, -h * .88), (r, -h * .62), (r, -h * .20), (r * .985, -h * .18), (r * .985, -h * .12), (r, -h * .10), (r, h * .10), (r * .985, h * .12), (r * .985, h * .18), (r, h * .20), (r, h * .62), (r * .94, h * .88),
              (r * .80, h), (ri * 1.06, h * .92), (ri, h * .72)]
        if k.lod:
            pr = [pr[i] for i in (0, 2, 4, 13, 15, 17)]
        k.lathe(pr + [(ri * .985, 0), pr[0]], (0, 0, 0), RUBBER, sides=30, least=9)
        if k.lod == 0:                                # tread blocks cut the shoulders
            for i in range(30):
                a = i * 12
                for s in (-1, 1):
                    k.push((0, 0, 0), (0, a + (6 if s > 0 else 0), 0))
                    k.box((.007, w * .22, .010), (0, s * h * .70, r - .001), RUBBER.of("050505"), (0, 0, 0), bevel=0, fine=1)
                    k.pop()
        if rim:
            k.lathe([(0, h * .1), (ri * .25, h * .12), (ri * .3, h * .3), (ri * .75, h * .15), (ri * .82, h * .55), (ri * 1.0, h * .74), (ri * 1.04, h * .78)], (0, 0, 0), rim, sides=24, least=8)
            k.cyl(ri * .98, w * .5, (0, 0, 0), rim, sides=24, open_=True, least=8)
            for i in range(5):
                a = math.radians(i * 72)
                k.bolt((math.sin(a) * ri * .42, h * .24, math.cos(a) * ri * .42), .008)


def pail(k, at, color="e8e4d8", lid=True, label="paint_can"):
    with k.push(at, (0, k.r.uniform(0, 360), 0)):
        k.lathe([(0, 0), (.128, 0), (.133, .006), (.146, .30), (.153, .302), (.153, .315), (.146, .318), (.147, .355), (.151, .357), (.151, .366)] + ([(0, .366)] if lid else [(.143, .366), (.128, .02), (0, .02)]), (0, 0, 0), PLASTIC.of(color), sides=22, least=8)
        k.tube([(-.152, .31, 0)] + [(-.152 * math.cos(math.radians(a)), .31 - .12 * math.sin(math.radians(a)), .05 * math.sin(math.radians(a)) + .148 * math.sin(math.radians(a))) for a in range(20, 170, 20)] + [(.152, .31, 0)], .0025, STEEL, 5, fine=2)
        if label:
            k.pane(.15, .13, (0, .17, .1445), label, (2.5, 0, 0), crop=(.27, 0, .73, 1), fine=2)


@model("furniture", "bottles", 4)
def bottles(k, n):
    m = WOODS[n % 5]
    ys = (.10, .50, .87, 1.24, 1.61)
    case(k, 1.6, 2.1, .36, m, ys, feet=.08)
    for i, y in enumerate(ys):
        what = [["spirits"], ["wine"], ["spirits", "bottles"], ["wine", "spirits"]][n]
        fill(k, what, -.76, .76, y, .165, .33, .36, .95)
        k.box((1.55, .025, .006), (0, y + .045, .174), CHROME, fine=1)


@model("furniture", "back_bar", 3)
def back_bar(k, n):
    m = [WOOD.of("3d2415"), ROOMWOOD, WOOD.of("52301a")][n]
    k.box((3.2, .82, .42), (0, .41, 0), m, bevel=.004)
    for i in range(4):
        x = -1.2 + i * .8
        k.box((.74, .66, .02), (x, .42, .212), m, bevel=.006)
        k.box((.58, .50, .012), (x, .42, .221), m.shade(.8), bevel=.004, fine=2)
        k.ball(.014, (x + .31, .52, .235), Mat("steel", "c8a04c"), 8, fine=1)
    k.box((3.24, .045, .46), (0, .845, 0), m.shade(.7), bevel=.008)
    k.box((3.1, 1.2, .012), (0, 1.52, -.196), Mat("chrome", "8fa3a6"))
    for x in (-1.57, -.52, .52, 1.57):
        k.lathe([(.035, .87), (.045, .89), (.028, .93), (.028, 1.9), (.045, 1.98), (.05, 2.05)], (x, 0, .03), m, sides=12, fine=0)
    k.box((3.26, .13, .42), (0, 2.12, 0), m, bevel=.015)
    k.box((3.1, .012, .03), (0, 2.045, -.10), glow("ffb45a", 2.2), bevel=0)
    for i, y in enumerate((.87, 1.28, 1.66)):
        d = .24 if i else .34
        if i:
            k.box((3.08, .018, d), (0, y - .009, -.08), Mat("chrome", "a9c4c0", wear=0), bevel=.002)
        fill(k, [["spirits"], ["spirits", "wine"], ["spirits", "bottles"]][(i + n) % 3], -1.48, 1.48, y, .03 if i else .08, d, .36, .90)


@model("furniture", "record_bin", 4)
def record_bin(k, n):
    m = [RAW.of("b59a74"), ROOMWOOD, WOOD.of("3d2415"), RAW.of("8a7458")][n]
    for s in (-1, 1):
        k.cut([(-.34, 0), (-.34, .95), (-.28, .95), (.34, .80), (.34, 0)], .022, (s * .689, 0, 0), m, (0, 90, 0) if s < 0 else (0, 90, 0), .002)
    k.box((1.356, .55, .018), (0, .275, .325), m)
    k.box((1.356, .95, .018), (0, .475, -.325), m)
    k.box((1.356, .018, .64), (0, .50, 0), m)
    b = k.r.randrange(RECORDS)
    for i in range(4):
        x = -.51 + i * .34
        if i:
            k.box((.012, .30, .62), (x - .17, .65, 0), m, bevel=.001)
        z, many = -.28, 26 if k.lod == 0 else 9 if k.lod == 1 else 4
        for q in range(many):
            t = q / many
            record(k, b, (x + k.r.uniform(-.003, .003), .512, z + t * .50), (-18 + 30 * t + k.r.uniform(-1.5, 1.5), 0, 0))
            b += 1
        k.box((.16, .045, .002), (x, .85, -.03 - .02 * i), PLASTIC.of("f1f0ea"), (-8, 0, 0), bevel=0, fine=1)
        for q in range(8):                            # more of them underneath, on edge
            record(k, b + q * 3, (x - .11 + q * .031, .03, .1), (0, 90, 0)) if k.lod < 2 else None
    k.box((1.34, .02, .60), (0, .02, 0), m)


@model("furniture", "rail", 4)
def rail(k, n):
    for s in (-1, 1):
        k.tube([(s * .76, .06, -.26), (s * .76, .06, .26)], .014, CHROME, 10)
        k.tube([(s * .76, .06, 0), (s * .76, 1.52, 0)], .014, CHROME, 10)
        for z in (-.26, .26):
            k.cyl(.028, .022, (s * .76, .028, z), RUBBER, (0, 0, 90), sides=12)
    k.tube([(-.78, 1.52, 0), (.78, 1.52, 0)], .014, CHROME, 10)
    k.tube([(-.76, .16, 0), (.76, .16, 0)], .010, CHROME, 8)
    r = k.r
    x = -.70
    pal = [["2b3a55", "6b5a3a", "7b2f35", "39443a", "8a8478", "1d1e22"], ["c9b48c", "f1ead9", "a63c3a", "4a6a7a", "e0a030", "5a6a4a"], ["1d1e22", "3a3a40", "52301a", "26364a"], ["8a5a78", "2f5d62", "d98d3a", "efeadc", "a63c3a"]][n]
    while x < .70:
        c = r.choice(pal)
        kind = (n + r.randrange(2)) % 4
        wide, long = r.uniform(.40, .48), (.98, .72, .66, .92)[kind]
        t = r.uniform(.028, .05)
        garment(k, (x, 1.52, 0), c, wide, long, t, kind, r.uniform(-5, 5))
        x += t + (.004 if n != 3 else .05)


def garment(k, at, color, wide, long, thick, kind, turn=0.0):
    """On a hanger over a rail that runs along x: seen from the side it is `thick`."""
    r = k.r
    m = {0: FABRIC, 1: FABRIC, 2: KNIT, 3: FABRIC}[kind].of(color)
    if kind == 0 and r.random() < .3:
        m = LEATHER.of("2a1c14")
    with k.push(at, (0, 90 + turn, 0)):
        k.tube([(0, -.045, 0), (0, .0, 0), (.018, .022, 0), (0, .036, 0), (-.018, .022, 0)], .0022, STEEL, 5, fine=1)
        w = wide / 2
        k.tube([(0, -.05, 0), (w * .95, -.13, 0)], .006, WOOD.of("a4774a"), 6, fine=1)
        k.tube([(0, -.05, 0), (-w * .95, -.13, 0)], .006, WOOD.of("a4774a"), 6, fine=1)
        rows = [(-.050, .22), (-.075, .50), (-.13, .98), (-.22, 1.0), (-.42, .92), (-long * .8, .98 + .04 * (kind == 3)), (-long - .02, 1.02 + .15 * (kind == 3))]
        n = 18 if k.lod == 0 else 10 if k.lod == 1 else 6
        o = r.uniform(0, 6)
        rings = []
        for y, q in rows:
            ring = []
            deep = thick / 2 * (.55 if y > -.1 else 1.0)
            for i in range(n):
                a = 2 * math.pi * i / n
                fold = 1 + (.22 * math.sin(a * 5 + o) if y < -.3 else 0)
                ring.append((w * q * math.cos(a), y, deep * math.copysign(abs(math.sin(a)) ** .6, math.sin(a)) * fold))
            rings.append(ring)
        k.loft(rings, m, angle=80)
        if kind != 3:                                 # sleeves hang in front of the seams
            for s in (-1, 1):
                k.tube([(s * w * .93, -.14, 0), (s * w * 1.03, -.30, .004), (s * w * 1.0, -.62 if kind != 1 else -.34, .008)], [thick * .50, thick * .62, thick * .5], m, 8, least=4, flat=.8)
        if r.random() < .6:
            k.pane(.03, .055, (w * .5, -.19, thick * .6), "receipt", (0, 0, 8), crop=(.06, .4, .94, .8), fine=1, both=True)


@model("furniture", "cooler", 5)
def cooler(k, n):
    shell = [PAINT.of("d9dad6"), PAINT.of("a5161b"), PAINT.of("26282b"), PAINT.of("174a8c"), PAINT.of("d9dad6")][n]
    lit = n != 4
    k.box((1.0, .14, .68), (0, .07, -.02), DARK)
    for i in range(9):
        k.box((.86, .006, .012), (0, .03 + i * .011, .322), PAINT.of("111111"), bevel=0, fine=1)
    for s in (-1, 1):
        k.box((.05, 1.96, .66), (s * .475, 1.12, -.03), shell)
    k.box((.9, 1.96, .03), (0, 1.12, -.345), shell)
    k.box((1.0, .24, .66), (0, 1.98, -.03), shell)
    k.box((.9, .04, .62), (0, .16, -.03), shell)
    k.box((.92, .19, .008), (0, 1.98, .305), glow("ffffff", 1.1) if lit else PLASTIC.of("c9cac6"), bevel=0, prints={"f": ("vend_soda", (0, .66, 1, 1))} if n != 2 else {"f": ("vend_ice", (0, .1, 1, .75))})
    if lit:
        for s in (-1, 1):
            k.box((.012, 1.55, .02), (s * .435, 1.03, .26), glow("dff3ff", 2.6), bevel=0)
    for i, y in enumerate((.20, .56, .90, 1.23, 1.55)):
        k.box((.88, .006, .50), (0, y - .003, -.06), PAINT.of("e8e8e4"), bevel=0)
        for q in range(12 if k.lod == 0 else 0):
            k.tube([(-.41 + q * .0745, y, -.30), (-.41 + q * .0745, y, .19)], .0018, PAINT.of("f4f4f0"), 4, fine=1)
        price_strip(k, -.44, .44, y - .004, .195)
        what = [["soda"], ["soda", "water"], ["beer", "bottles"], ["milk", "soda", "water"], ["soda"]][n]
        if n != 4 or i in (1, 3):
            fill(k, what, -.42, .42, y, .18, .48, .31, .93 if n != 4 else .3)
    # The door: a frame, the glass, a long handle.
    f = PAINT.of("2a2c2e")
    for s in (-1, 1):
        k.box((.045, 1.70, .035), (s * .475, 1.0, .325), f)
    for y in (.17, 1.83):
        k.box((.95, .05, .035), (0, y, .325), f)
    k.box((.905, 1.61, .008), (0, 1.0, .325), GLASS, bevel=0)
    k.tube([(.41, .82, .345), (.41, .82, .385), (.41, 1.42, .385), (.41, 1.42, .345)], .011, CHROME, 8)


@model("furniture", "freezer_chest", 3)
def freezer_chest(k, n):
    c = ["e9eef0", "174a8c", "e9eef0"][n]
    k.box((1.4, .10, .62), (0, .05, 0), DARK)
    w, d = 1.5, .70
    for s in (-1, 1):
        k.box((w, .72, .05), (0, .46, s * (d / 2 - .025)), PAINT.of(c), bevel=.012)
        k.box((.05, .72, d - .1), (s * (w / 2 - .025), .46, 0), PAINT.of(c), bevel=.012)
    k.box((w - .1, .02, d - .1), (0, .30, 0), PAINT.of("dfe9ec"))
    for s in (-1, 1):
        k.box((w + .01, .03, .06), (0, .835, s * (d / 2 - .03)), PLASTIC.of("3a3d40"))
        k.box((.06, .03, d), (s * (w / 2 - .03), .835, 0), PLASTIC.of("3a3d40"))
    for i in range(2):
        k.box((w * .5, .006, d - .12), (-.34 + i * .68, .842 + i * .009, 0), GLASS, bevel=0)
        k.box((.02, .02, d - .12), (-.02 + i * .05, .846 + i * .009, 0), PLASTIC.of("a5161b"), fine=2)
    r = k.r
    for i in range(34 if k.lod == 0 else 16):
        name = r.choice(["fishsticks", "pizza_frozen", "candy_fish", "ice"] if n != 1 else ["ice"])
        p = (r.uniform(-.55, .55), .32 + r.uniform(0, .30), r.uniform(-.20, .20))
        if name in ("ice", "candy_fish"):
            pouch(k, name, p, r.uniform(0, 360), lie=True)
        else:
            k.push(p, (r.uniform(-20, 20), r.uniform(0, 360), r.uniform(-14, 14)))
            carton(k, name, (0, 0, 0), lie=True)
            k.pop()
    k.pane(.66, .44, (0, .47, d / 2 + .001), "vend_ice", fine=2)


@model("furniture", "glass_case", 6)
def glass_case(k, n):
    w, h, d = 1.8, 1.0, .6
    wood = [ROOMWOOD, WOOD.of("3d2415"), PAINT.of("1f2022"), WOOD.of("6e4526"), ROOMWOOD, PAINT.of("e4e2da")][n]
    k.box((w, .50, d), (0, .28, 0), wood, bevel=.004)
    k.box((w - .06, .07, d - .06), (0, .035, 0), DARK)
    for i in range(3):
        k.box((.54, .36, .014), (-.58 + i * .58, .29, d / 2 + .004), wood, bevel=.005, fine=2)
    al = STEEL.of("c8b27a") if n in (0, 1) else STEEL
    for sx in (-1, 1):
        for sz in (-1, 1):
            k.box((.018, .45, .018), (sx * (w / 2 - .009), .755, sz * (d / 2 - .009)), al, bevel=.002)
    for y in (.535, .985):
        for s in (-1, 1):
            k.box((w, .02, .02), (0, y, s * (d / 2 - .01)), al, bevel=.002)
            k.box((.02, .02, d - .04), (s * (w / 2 - .01), y, 0), al, bevel=.002)
    k.box((w - .02, .008, d - .02), (0, .992, 0), GLASS, bevel=0)
    k.box((w - .03, .43, .006), (0, .76, d / 2 - .008), GLASS, bevel=0)
    for s in (-1, 1):
        k.box((.006, .43, d - .04), (s * (w / 2 - .008), .76, 0), GLASS, bevel=0, fine=2)
    k.box((w - .04, .008, d * .62), (0, .765, -.08), GLASS, bevel=0)
    cloth = FABRIC.of(["1f2a44", "3a0f14", "24262a", "20302a", "4a4438", "24262a"][n])
    k.box((w - .04, .010, d - .04), (0, .535, 0), cloth, bevel=0)
    k.box((w - .08, .008, .02), (0, .97, d / 2 - .035), glow("fff1d0", 2.4), bevel=0)
    r = k.r
    from . import trinkets as t
    for level, (y, zs) in enumerate(((.542, (-.16, .06, .22)), (.771, (-.17, .0)))):
        for z in zs:
            x = -.80
            while x < .80:
                kind = [["watch", "ring", "necklace", "watch"], ["ring", "necklace", "coin"], ["phone", "phone", "camera"], ["knife", "lighter", "knife", "binoculars"], ["watch", "camera", "knife", "phone", "ring", "coin", "lighter"], ["phone", "camera", "phone"]][n]
                x += t.trinket(k, r.choice(kind), (x, y, z)) + r.uniform(.02, .06)


@model("furniture", "counter", 4)
def counter(k, n):
    body = [A, ROOMWOOD, PLATEISH, A][n]
    k.box((2.2, .92, .58), (0, .54, -.02), body, bevel=.006)
    k.box((2.12, .09, .52), (0, .045, -.03), DARK)
    for i in range(4):
        k.box((.50, .74, .016), (-.81 + i * .54, .55, .274), body, bevel=.006, fine=2)
    k.box((2.3, .042, .72), (0, 1.022, 0), [Mat("stone", "d8d3c6"), ROOMWOOD.of(role="wood"), STEEL, Mat("stone", "5a5a58")][n], bevel=.008)
    k.tube([(-1.12, .985, .345), (1.12, .985, .345)], .006, CHROME, 6, fine=1)
    from . import trinkets as t
    y = 1.043
    k.box((.40, .003, .26), (.10, y + .0015, .10), RUBBER.of("26282b"), bevel=0, fine=2)
    r = k.r
    # What piles up at a till: gum, lighters, a tip jar, flyers.
    if n != 2:
        for row in range(2):
            for i in range(6):
                k.box((.022, .075, .012), (-.93 + i * .03, y + .05 + row * .035, .20 - row * .05), PAPER.of(r.choice(["b3261e", "1f4e9a", "2f8a4a", "e0a030", "e6398b"]), wear=.6), (-14, 0, 0), bevel=.001, fine=1)
        k.box((.20, .035, .13), (-.855, y + .018, .17), PLASTIC.of("d9d6cc"), bevel=.003, fine=2)
        k.lathe([(0, 0), (.045, 0), (.05, .01), (.05, .10), (.042, .12), (.045, .135)], (.62, y, .18), GLASS, sides=16, fine=2)
        for i in range(5):
            k.cyl(.012, .002, (.62 + r.uniform(-.02, .02), y + .012 + i * .004, .18 + r.uniform(-.02, .02)), STEEL.of("b87a3c"), (r.uniform(-20, 20), 0, r.uniform(-20, 20)), sides=10, bevel=0, fine=1)
        k.pane(.10, .13, (.92, y + .072, .16), "flyer_room", (-18, -8, 0), both=True, fine=2)
    k.pane(.34, .22, (-.55, .60, .284), "help" if n == 0 else "sticker_2", (0, 0, 2), fine=2)


PLATEISH = PAINT.of("9aa0a2")


@model("furniture", "register", 4)
def register(k, n):
    from . import trinkets as t
    t.register(k, n)


@model("furniture", "pastry_case", 3)
def pastry_case(k, n):
    w, d = 1.8, .68
    k.box((w, .56, d), (0, .32, 0), A, bevel=.008)
    k.box((w - .06, .08, d - .06), (0, .04, 0), DARK)
    k.box((w + .01, .025, d + .01), (0, .60, 0), STEEL, bevel=.004)
    for s in (-1, 1):
        k.cut([(-.33, .60), (-.33, 1.24), (.10, 1.24), (.27, 1.12), (.335, .92), (.335, .60)], .008, (s * (w / 2 - .006), 0, 0), GLASS, (0, -90, 0))
        k.tube([(s * .894, .60, -.33), (s * .894, 1.24, -.33), (s * .894, 1.24, .10), (s * .894, 1.12, .27), (s * .894, .92, .335), (s * .894, .60, .335)], .007, CHROME, 6)
    k.box((w, .025, .46), (0, 1.245, -.11), STEEL, bevel=.004)
    v = [(-.33, 1.24), (.10, 1.24), (.19, 1.19), (.27, 1.12), (.32, 1.02), (.335, .92), (.335, .61)]
    k.loft([[(-w / 2 + .01, y, z) for z, y in v[1:]], [(w / 2 - .01, y, z) for z, y in v[1:]]], GLASS, caps=False, close=False, angle=60)
    k.box((w - .1, .012, .014), (0, 1.22, .04), glow("ffe2b0", 2.6), bevel=0)
    from .food import pastry
    r = k.r
    for y, z0, z1 in ((.625, -.22, .24), (.90, -.22, .16)):
        if y > .7:
            k.box((w - .03, .008, .44), (0, y - .006, -.04), GLASS, bevel=0)
        x = -.80
        while x < .74:
            kind = r.randrange(7)
            tray = .24 if kind != 5 else .28
            k.box((tray - .02, .012, z1 - z0), (x + tray / 2, y + .004, (z0 + z1) / 2), STEEL.of("d9dadc"), bevel=.003)
            if n == 2 and r.random() < .5:
                x += tray
                continue
            if kind == 5:
                pastry(k, kind, (x + tray / 2, y + .01, (z0 + z1) / 2), r)
            else:
                for i in range(2):
                    for j in range(4 if y < .7 else 3):
                        if r.random() < .9:
                            pastry(k, kind, (x + tray * (.27 + .46 * i), y + .01, z0 + .06 + j * .105), r)
            k.pane(.07, .04, (x + tray / 2, y + .03, z1 + .015), "receipt", (-10, 0, 0), crop=(.06, .6, .94, .74), fine=1)
            x += tray
