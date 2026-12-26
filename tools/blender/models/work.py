"""Where people work, wait and drink: offices, bars, laundries, warehouses. Front = +z. Sizes: data/interiors/pieces.json."""
import math

from kit import (A, B, CARD, CARPET, CAST, CERAMIC, CHROME, CLOTH, CONCRETE, FABRIC, FOAM, GLASS, GRIP, LEATHER, PAINT, PAPER, PLASTIC, PLATE, RAW, ROOMWOOD, RUBBER, RUST, STEEL, STONE, VINYL, WOOD, ZINC, Mat, glow)
from . import model
from . import food, goods, shelves, street, trinkets
from .home import BRASS, DARK, WHITE, drawer, handle, knob, leaf, leg

GRAY = PAINT.of("8a9094")
BLACK = PLASTIC.of("161719")


def keyboard(k, at, turn=0.0):
    k.push(at, (0, turn, 0))
    k.box((.44, .018, .145), (0, .009, 0), PLASTIC.of("26282b"), bevel=.004)
    k.pane(.43, .135, (0, .0186, 0), "keyboard", (-90, 0, 0), gloss=.2)
    k.pop()


def mouse(k, at, turn=0.0):
    k.soft((.06, .034, .10), (at[0], at[1] + .015, at[2]), PLASTIC.of("26282b"), (0, turn, 0), puff=.2, round_=.5, n=4, fine=2)


def monitor(k, at, screen, turn=0.0, old=False, w=.52):
    k.push(at, (0, turn, 0))
    if old:
        k.box((.40, .34, .05), (0, .26, .10), PLASTIC.of("b8b2a0"), bevel=.012)
        k.box((.36, .30, .30), (0, .25, -.07), PLASTIC.of("b0aa98"), bevel=.03, taper=(.15, .1))
        k.pane(.32, .26, (0, .27, .1262), screen, shine=.8, gloss=.8)
        k.cyl(.10, .06, (0, .05, .0), PLASTIC.of("a8a290"), sides=16)
        k.box((.26, .02, .24), (0, .01, 0), PLASTIC.of("a8a290"), bevel=.006)
    else:
        h = w * .6
        k.box((w, h, .022), (0, .13 + h / 2, 0), BLACK, bevel=.004)
        k.box((w * .5, h * .5, .02), (0, .13 + h / 2, -.018), BLACK, bevel=.006, fine=2)
        k.pane(w - .024, h - .03, (0, .134 + h / 2, .0116), screen, shine=.8, gloss=.8)
        k.box((.05, .20, .025), (0, .10, -.035), BLACK, bevel=.004)
        k.box((.22, .012, .16), (0, .006, -.02), BLACK, bevel=.004)
    k.pop()


def papers(k, at, many=5, spread=.02, turn=0.0, top="receipt"):
    r = k.r
    for i in range(many):
        a = turn + r.uniform(-9, 9)
        x, z = at[0] + r.uniform(-spread, spread), at[2] + r.uniform(-spread, spread)
        k.box((.215, .0016, .28), (x, at[1] + .001 + i * .0018, z), PAPER.of(r.choice(["efeadc", "f2efe6", "e8d890"])), (0, a, 0), bevel=0, fine=0 if i > many - 3 else 1)
        if i == many - 1:
            k.push((x, at[1] + .0024 + i * .0018, z), (0, a, 0))
            for q in range(9):
                k.box((r.uniform(.09, .17), .0002, .004), (-.02, 0, -.10 + q * .022), PAPER.of("55555a"), bevel=0, fine=1)
            k.pop()


def desk_phone(k, at, turn=0.0):
    k.push(at, (0, turn, 0))
    k.cut([(-.10, 0), (.10, 0), (.10, .025), (-.10, .065)], .17, (0, 0, 0), PLASTIC.of("26282b"), (0, 90, 0), .004)
    k.pane(.07, .095, (.03, .0475, .0), "keypad", (-78, 0, 0), fine=2)
    k.tube([(-.055, .085, -.085), (-.055, .095, -.05), (-.055, .078, .05), (-.055, .062, .085)], .016, PLASTIC.of("1b1d1f"), 8, flat=.8)
    k.tube([(-.055, .05, .09), (-.09, .012, .10), (-.12, .008, .02), (-.10, .012, -.06)], .004, BLACK, 5, fine=2)
    k.pop()


SAFES = ["26302c", "1b1d1f", "4a4c4e", "2a3a4a"]


@model("furniture", "safe", 4)
def safe(k, n):
    """Hollow, and without its door: that is `safe_door`, which src/view/vault_view.gd hangs in it and swings open."""
    m = PAINT.of(SAFES[n])
    for x in (-.36, .36):
        k.box((.08, 1.0, .62), (x, .55, -.02), m, bevel=.012)
    k.box((.66, .055, .62), (0, .0725, -.02), m, bevel=0)
    k.box((.66, .075, .62), (0, 1.0125, -.02), m, bevel=0)
    k.box((.66, .90, .03), (0, .54, -.313), m, bevel=0)
    for x in (-.32, .32):
        for z in (-.24, .24):
            k.cyl(.04, .05, (x, .025, z), CAST, sides=12)
    for s in (-1, 1):                                 # lined, and the holes the bolts go in
        k.box((.004, .87, .58), (s * .318, .54, -.01), CAST, bevel=0)
        for y in (.26, .54, .82):
            k.cyl(.021, .002, (s * .3155, y, .245), STEEL, (0, 0, 90), sides=12, fine=1)
            k.cyl(.016, .003, (s * .3150, y, .245), BLACK, (0, 0, 90), sides=12, fine=1)
    k.box((.632, .87, .004), (0, .54, -.296), CAST, bevel=0)
    k.box((.632, .004, .58), (0, .102, -.01), CAST, bevel=0)
    k.box((.632, .004, .58), (0, .973, -.01), CAST, bevel=0)
    k.box((.632, .018, .50), (0, .54, -.045), STEEL, bevel=.002)
    k.box((.632, .026, .006), (0, .536, .205), STEEL, bevel=.002, fine=1)
    for s in (-1, 1):
        k.box((.012, .02, .46), (s * .310, .521, -.045), STEEL, bevel=.002, fine=1)
        k.box((.004, .90, .012), (s * .322, .54, .292), BLACK, bevel=0, fine=1)      # the seal round the opening
        k.box((.64, .012, .004), (0, .54 + s * .445, .291), BLACK, bevel=0, fine=1)
    for y in (.28, .82):                              # hinges
        k.cyl(.020, .13, (-.375, y, .312), CHROME, sides=12)
        k.box((.05, .10, .006), (-.365, y, .293), CHROME, bevel=.002, fine=1)
    papers(k, (.12, 1.05, -.05), 4)
    if n == 1:
        shelves.box_card(k, (.34, .16, .28), (-.15, 1.05, -.05), 3, 12)


@model("furniture", "safe_door", 4)
def safe_door(k, n):
    """Measured from its hinge: x to the right, y from the middle of the opening, front at z = 0."""
    m = PAINT.of(SAFES[n])
    c = .32
    k.box((.68, .92, .055), (c, 0, -.0325), m, bevel=.012)
    k.box((.61, .85, .004), (c, 0, -.0035), m, bevel=.0015, fine=1)
    k.lathe([(.075, 0), (.075, .012), (.055, .020), (.048, .040), (.040, .046), (0, .046)], (c, .16, -.002), CHROME, (90, 0, 0), 32)
    for i in range(50):
        a = i * math.tau / 50
        long = .012 if i % 5 == 0 else .006
        k.box((.0016, long, .001), (c + math.sin(a) * .066, .16 + math.cos(a) * .066, .0150), BLACK, (0, 0, -math.degrees(a)), bevel=0, fine=2 if i % 5 else 1)
    k.box((.006, .014, .002), (c, .245, .001), BRASS, bevel=0, fine=1)
    if n == 2:
        k.box((.115, .150, .016), (c + .17, .16, .006), BLACK, bevel=.005)
        k.pane(.09, .12, (c + .17, .16, .0146), "keypad", shine=.2)
    arms = 5 if n == 1 else 3
    for i in range(arms):                             # the wheel
        a = math.radians(i * 360 / arms + 20)
        k.tube([(c, -.06, .045), (c + math.sin(a) * .10, -.06 + math.cos(a) * .10, .050)], .009, CHROME, 8)
        k.ball(.017, (c + math.sin(a) * .105, -.06 + math.cos(a) * .105, .050), CHROME, 10)
    k.lathe([(.045, 0), (.045, .006), (.028, .010), (.028, .055), (.020, .062), (0, .062)], (c, -.06, -.002), CHROME, (90, 0, 0), 24)
    k.box((.19 if n % 2 else .225, .040, .003), (c, .34, .0), BRASS, bevel=.001)
    k.text("GRANITE" if n % 2 else "HARBOR LOCK", .017, (c, .345, .0018), BLACK, depth=.001, fine=1)
    k.text("PORT HALLOWAY, CASCARA", .007, (c, .328, .0018), BLACK, depth=.001, fine=2)
    if n in (0, 3):                                   # pinstripes, old money
        for s in (-1, 1):
            k.box((.004, .80, .001), (c + s * .29, 0, -.001), BRASS, bevel=0, fine=2)
            k.box((.58, .004, .001), (c, s * .40, -.001), BRASS, bevel=0, fine=2)
    # The back of it: a plate with screws, the works behind a slot, and the bolts.
    k.box((.58, .82, .030), (c, 0, -.074), CAST, bevel=.004)
    k.box((.50, .74, .003), (c, 0, -.0905), STEEL, bevel=.001)
    for x in (-.23, .23):
        for y in (-.35, -.12, .12, .35):
            k.cyl(.006, .003, (c + x, y, -.0930), CHROME, (90, 0, 0), sides=8, fine=2)
    k.box((.20, .16, .012), (c, .16, -.0975), BRASS, bevel=.003, fine=1)
    k.cyl(.035, .010, (c, -.06, -.0970), CHROME, (90, 0, 0), sides=20, fine=1)
    for y in (-.28, 0, .28):
        k.box((.46, .022, .008), (c, y, -.0955), CHROME, bevel=.002, fine=1)
        k.cyl(.015, .05, (c + .300, y, -.075), CHROME, (0, 0, 90), sides=14)
        k.cyl(.015, .02, (c - .295, y, -.075), CHROME, (0, 0, 90), sides=14, fine=1)
    k.box((.014, .62, .008), (c + .20, 0, -.1010), CHROME, bevel=.002, fine=1)


def _strap(k, at, turn, c, band):
    """A bundle of bills with a paper band."""
    k.push(at, (0, turn, 0))
    k.box((.155, .024, .066), (0, .012, 0), FABRIC.of(c), bevel=.0015)
    for i in range(4):
        k.box((.1555, .0006, .0665), (0, .004 + i * .005, 0), FABRIC.of("7f8a70"), bevel=0, fine=2)
    k.box((.126, .0005, .044), (0, .0243, 0), FABRIC.of("8d9a7c"), bevel=0, fine=1)
    k.cyl(.013, .0006, (0, .0246, 0), FABRIC.of("5f6d54"), sides=16, fine=1)
    k.box((.032, .0252, .0675), (0, .0122, 0), FABRIC.of(band), bevel=0)
    k.pop()


def _paper(k, size, at, turn, c, lines=0):
    k.push(at, (0, turn, 0))
    k.box(size, (0, size[1] / 2, 0), FABRIC.of(c), bevel=0)
    for i in range(lines):
        k.box((size[0] * (.7 if i % 3 else .45), .0003, .003), (0, size[1] + .0002, -size[2] * .38 + i * size[2] * .76 / max(lines - 1, 1)), FABRIC.of("4a4a48"), bevel=0, fine=2)
    k.pop()


@model("furniture", "safe_full", 2)
def safe_full(k, n):
    """What stands in it, from the middle of the opening: the floor at -.434, the shelf at .011."""
    r = k.r
    low, up = -.434, .013
    bands = ["c9b26a", "a04438", "4a6a90"]
    for x in range(3 if n == 0 else 2):               # the money
        for z in range(2):
            for y in range(3 + (x + z + n) % 3):
                _strap(k, (-.20 + x * .17, low + y * .0252, -.17 - z * .078), r.uniform(-4, 4), "6f7d60" if y % 2 else "77866a", bands[(x + z) % 3])
    for i in range(7):                                # coins in paper rolls
        k.cyl(.012 if i % 2 else .0105, .07, (.10 + (i % 4) * .026, low + .012 + (i // 4) * .021, -.10), FABRIC.of(["b86a4a", "5a7ab0", "4a8a5a"][i % 3]), (90, 0, 0), sides=14)
    k.box((.20, .055, .13), (.19, low + .0275, -.36 + .13), Mat("steel", "3a4a42"), bevel=.004)      # the till's drawer money
    k.box((.03, .012, .006), (.19, low + .040, -.162), CHROME, bevel=.002, fine=1)
    if n == 0:
        k.box((.25, .10, .19), (-.15, up + .05, -.18), Mat("steel", "2f3436"), bevel=.006)       # a cash box
        k.box((.252, .003, .192), (-.15, up + .078, -.18), BLACK, bevel=0, fine=1)
        k.tube([(-.19, up + .102, -.18), (-.185, up + .118, -.18), (-.115, up + .118, -.18), (-.11, up + .102, -.18)], .004, CHROME, 8, fine=1)
        k.cyl(.008, .004, (-.15, up + .055, -.084), CHROME, (90, 0, 0), sides=12, fine=1)
        for i in range(3):
            _paper(k, (.23, .012, .30), (.15, up + i * .0125, -.20), r.uniform(-5, 5), ["b89a62", "a8875a", "c2a66e"][i])
        _paper(k, (.20, .002, .26), (.15, up + .0378, -.20), 6, "e4e0d2", 12)
    else:
        for i in range(4):                            # the books, standing
            h = r.uniform(.24, .29)
            k.box((.030, h, .21), (-.27 + i * .034, up + h / 2, -.18), LEATHER.of(["3a2620", "24382e", "4a1f22", "23303f"][i]), bevel=.003)
            k.box((.026, h - .012, .004), (-.27 + i * .034, up + h / 2, -.0745), LEATHER.of(["3a2620", "24382e", "4a1f22", "23303f"][i]), bevel=.001, fine=1)
            k.box((.024, .035, .001), (-.27 + i * .034, up + h * .72, -.0722), FABRIC.of("d8c890"), bevel=0, fine=1)
        k.box((.15, .055, .11), (.05, up + .0275, -.16), LEATHER.of("2a2430"), bevel=.008)        # somebody's ring box, and a watch
        k.box((.152, .002, .112), (.05, up + .034, -.16), BRASS, bevel=0, fine=1)
        k.cyl(.021, .009, (.20, up + .009, -.12), BRASS, sides=24)
        k.cyl(.017, .001, (.20, up + .014, -.12), FABRIC.of("e8e4d8"), sides=24, fine=1)
        for s in (-1, 1):
            k.box((.020, .003, .075), (.20, up + .004, -.12 + s * .055), LEATHER.of("3a2418"), bevel=.001)
        for i in range(2):
            _paper(k, (.21, .006, .11), (.18, up + i * .0062, -.28), r.uniform(-8, 8), "d8c9a0")


@model("furniture", "safe_bare", 2)
def safe_bare(k, n):
    """What nobody wanted."""
    low, up = -.434, .013
    _paper(k, (.14, .002, .20), (-.12, low, -.18), 14 - n * 40, "e4e0d2", 10)
    _paper(k, (.12, .002, .17), (.08, low + .0022, -.24), -22, "c8b88a", 7)
    _paper(k, (.21, .006, .11), (.16, up, -.20), 9, "d8c9a0")
    k.push((.20, low, -.10), (0, 30, 0))              # a torn band, one roll of pennies
    k.box((.034, .0006, .067), (0, .0004, 0), FABRIC.of("c9b26a"), bevel=0)
    k.pop()
    k.cyl(.0105, .07, (.02 + n * .1, low + .0105, -.08), FABRIC.of("b86a4a"), (90, 35, 0), sides=14)
    for i in range(6):
        k.cyl(.0095, .0016, (-.24 + i * .043, low + .001, -.06 - (i * 37 % 11) * .012), Mat("steel", "9a6a48" if i % 2 else "a8a8a4"), sides=14, fine=1)
    k.box((.03, .002, .012), (-.18, up + .001, -.12), BRASS, bevel=.0005, fine=1)
    k.tube([(-.205 + math.cos(a * .9) * .011, up + .002, -.12 + math.sin(a * .9) * .011) for a in range(8)], .0018, BRASS, 6, fine=1)


@model("furniture", "desk", 7)
def desk(k, n):
    m = [ROOMWOOD, ROOMWOOD, WOOD.of("b08a5a"), ROOMWOOD, STONE.of("d8d6d0"), ROOMWOOD, WOOD.of("3d2415")][n]
    body = GRAY if n in (2, 4) else m
    k.box((1.5, .032, .75), (0, .744, 0), m, bevel=.005)
    if n == 6:
        k.box((.80, .004, .50), (.12, .7615, .06), LEATHER.of("2a4a3a"), bevel=0)
    k.box((.42, .66, .66), (-.50, .395, -.01), body, bevel=.004)
    k.box((.40, .06, .60), (-.50, .035, -.02), DARK)
    for i, (y, h) in enumerate(((.655, .12), (.50, .16), (.245, .32))):
        drawer(k, .39, h, (-.50, y, .32), body, "steel" if n in (1, 2, 4) else "knob", .14 if (n, i) in ((1, 1), (5, 0)) else 0)
    if n in (2, 4):
        for z in (-.32, .32):
            k.tube([(.70, .0, z), (.70, .73, z)], .016, STEEL, 8)
        k.box((.05, .02, .70), (.70, .02, 0), STEEL, bevel=.003)
    else:
        k.box((.035, .73, .70), (.725, .365, 0), m, bevel=.003)
    k.box((.98, .40, .018), (.22, .53, -.34), body, bevel=0)
    y = .762
    r = k.r
    scr = ["laptop", "breaker", "calc", "laptop_code", "monitor_cctv", "laptop", ""][n]
    if n in (0, 1, 4):
        monitor(k, (.10, y, -.18), scr, r.uniform(-8, 8), n == 1)
        if n == 4:
            monitor(k, (.60, y, -.12), "breaker", -28, w=.40)
        keyboard(k, (.10, y, .12), r.uniform(-3, 3))
        mouse(k, (.42, y, .13), 10)
        k.box((.18, .40, .40), (.58, .21, -.08), BLACK, bevel=.006)
        k.ball(.005, (.55, .36, .122), glow("40ff70", 2), 6, fine=1)
    elif n in (3, 5):                                 # a laptop
        k.box((.34, .016, .24), (.10, y + .008, .02), Mat("steel", "9a9da0") if n == 3 else BLACK, bevel=.004)
        k.pane(.31, .10, (.10, y + .0165, -.02), "keyboard", (-90, 0, 0), fine=2)
        k.push((.10, y + .014, -.10), (-14, 0, 0))
        k.box((.34, .225, .008), (0, .115, 0), Mat("steel", "9a9da0") if n == 3 else BLACK, bevel=.003)
        k.pane(.32, .20, (0, .118, .0046), scr, shine=.8, gloss=.8)
        k.pop()
        mouse(k, (.36, y, .06), -10)
    if n == 6:                                        # a study: typewriter, banker's lamp
        k.box((.34, .09, .30), (.12, y + .045, .02), PAINT.of("2f4a42"), bevel=.02, taper=(.05, .2))
        k.cyl(.022, .40, (.12, y + .125, -.07), RUBBER, (0, 0, 90), sides=14)
        for s in (-1, 1):
            k.cyl(.020, .018, (.12 + s * .21, y + .125, -.07), PLASTIC, (0, 0, 90), sides=14)
        k.box((.21, .20, .001), (.12, y + .22, -.085), PAPER, (-14, 0, 0), bevel=0)
        for a in range(4):
            for b in range(10 - a % 2):
                k.cyl(.008, .012, (-.005 + b * .026 + a * .006, y + .055 + (3 - a) * .012, .16 - (3 - a) * .024), PLASTIC.of("e0d8c0"), (12, 0, 0), sides=8, fine=2, bevel=0)
        k.lathe([(0, 0), (.08, 0), (.08, .012), (.02, .022), (.010, .04), (.010, .28)], (.60, y, -.16), BRASS, sides=22)
        k.cut([(math.cos(a) * .065, math.sin(a) * .055) for a in [math.pi * i / 8 for i in range(9)]], .26, (.60, y + .26, -.13), Mat("ceramic", "1f7a4a", glow=.7), (0, 90, 0), .004)
    papers(k, (-.40, y, .12), 7, .02, 8)
    if n in (0, 2, 5):
        papers(k, (-.62, y, -.12), 14, .01, -4)
    desk_phone(k, (.55 if n != 4 else -.22, y, .14 if n != 6 else .20), -12)
    k.lathe([(0, 0), (.035, 0), (.036, .095), (.032, .095), (.031, .006), (0, .006)], (-.30, y, -.24), Mat("steel", "33363a"), sides=16)
    for i in range(5):
        a = i * 73
        k.tube([(-.30, y + .008, -.24), (-.30 + math.sin(a) * .035, y + .15 + (i % 3) * .012, -.24 + math.cos(a) * .035)], .0038, PLASTIC.of(["1f3a6e", "b3261e", "e0a030", "1b1b1c", "2f8a4a"][i]), 6, fine=2)
    with k.push((-.24, y, .02), (0, 40, 0)):
        food.cup(k, [2, 5, 0, 6, 2, 3, 2][n])
    k.box((.12, .15, .012), (.38, y + .075, -.26), m.shade(.7), (-14, 20, 0), bevel=.003, fine=2)
    if n in (0, 3):
        goods.book_row(k, -.70, -.46, y, -.30, .24, n * 7 + 3, 0, 0)
    if n in (2,):
        k.box((.24, .055, .17), (.10, y + .028, .05), PLASTIC.of("c8c2b0"), (0, 6, 0), bevel=.01)
        k.push((.10, y + .057, .05), (0, 6, 0)); k.pane(.15, .10, (0, 0, .02), "calc", (-90, 0, 0), shine=.2); k.pop()
        k.box((.32, .22, .24), (.52, y + .11, -.18), WHITE, bevel=.01)
        k.box((.22, .003, .16), (.52, y + .16, -.02), PAPER, (12, 0, 0), bevel=0)


@model("furniture", "chair", 6)
def chair(k, n):
    m = [A, A, ROOMWOOD, STEEL, VINYL.of("7a1f1c"), ROOMWOOD][n]
    if n in (0, 1, 2, 5):                             # wood
        w = ROOMWOOD if n != 1 else WHITE
        for s in (-1, 1):
            leg(k, s * .185, .185, .43, w, 1, .018)
            k.tube([(s * .185, 0, -.20), (s * .185, .44, -.185), (s * .180, .70, -.205), (s * .175, .91, -.245)], [.015, .019, .017, .014], w, 8)
            k.tube([(s * .185, .20, .18), (s * .185, .20, -.19)], .009, w, 6)
        k.tube([(-.185, .20, 0), (.185, .20, 0)], .009, w, 6, fine=0)
        k.box((.42, .028, .42), (0, .438, 0), w, bevel=.010)
        if n in (0, 1):
            k.soft((.40, .06, .40), (0, .468, .005), A, puff=.12, round_=.4, n=6)
        if n in (0, 5):
            for y, z in ((.62, -.198), (.74, -.212), (.86, -.234)):
                k.cut([(-.175, -.028), (0, -.024), (.175, -.028), (.175, .022), (0, .034), (-.175, .022)], .014, (0, y, z), w, (-6, 0, 0), .003)
        else:
            k.box((.36, .06, .022), (0, .88, -.236), w, (-8, 0, 0), bevel=.007)
            for i in range(5):
                x = -.13 + i * .065
                k.tube([(x, .45, -.185), (x, .87, -.232)], .0075, w, 6)
    elif n == 3:                                      # folding, steel
        c = PAINT.of("6a6456")
        for s in (-1, 1):
            k.tube([(s * .20, 0, .20), (s * .20, .46, -.06), (s * .195, .86, -.20)], .011, c, 8)
            k.tube([(s * .175, 0, -.22), (s * .175, .44, .17)], .010, c, 8)
        k.box((.38, .018, .38), (0, .455, .01), c, bevel=.007)
        k.box((.38, .17, .014), (0, .77, -.168), c, (-19, 0, 0), bevel=.006)
        k.tube([(-.195, .86, -.20), (0, .885, -.205), (.195, .86, -.20)], .011, c, 8)
        k.pane(.10, .05, (0, .77, -.1595), "sticker_2", (-19, 0, 0), fine=2)
    else:                                             # diner: chrome and vinyl
        for s in (-1, 1):
            k.tube([(s * .19, .0, .20), (s * .19, .42, .19), (s * .19, .43, -.17), (s * .185, .60, -.20), (s * .17, .88, -.235)], .012, CHROME, 8)
            k.tube([(s * .19, .0, -.22), (s * .19, .42, -.15)], .012, CHROME, 8)
        k.soft((.42, .075, .42), (0, .46, .0), m, puff=.14, round_=.4, n=6)
        k.soft((.36, .30, .055), (0, .73, -.205), m, (-8, 0, 0), puff=.14, round_=.4, n=6)
        k.box((.425, .022, .425), (0, .445, 0), CHROME, bevel=.006)
    for x in (-.19, .19):
        for z in (-.2, .2):
            k.cyl(.013, .006, (x, .003, z), RUBBER, sides=8, bevel=0, fine=1)


@model("furniture", "stool", 5)
def stool(k, n):
    if n in (0, 1, 3):
        m = [CHROME, DARK, BRASS][[0, 1, 0, 2][n]]
        k.lathe([(0, 0), (.17, 0), (.175, .006), (.16, .018), (.05, .032), (.028, .06), (.026, .64), (.05, .67), (.05, .68)], (0, 0, 0), m, sides=28)
        k.tube([(math.sin(i * math.tau / 20) * .14, .26, math.cos(i * math.tau / 20) * .14) for i in range(20)], .008, m, 6, close=True)
        for a in (0, 120, 240):
            k.tube([(0, .26, 0), (math.sin(math.radians(a)) * .14, .26, math.cos(math.radians(a)) * .14)], .006, m, 6)
        k.lathe([(0, .676), (.165, .676), (.175, .684), (.175, .702), (.168, .706)], (0, 0, 0), m, sides=28)
        k.lathe([(.168, .704), (.183, .716), (.186, .732), (.170, .752), (.10, .762), (0, .764)], (0, 0, 0), A, sides=28, angle=60)
        k.cyl(.012, .006, (0, .765, 0), A.shade(.6), sides=10, fine=1)
    else:                                             # four legs, worn seat
        w = ROOMWOOD if n == 2 else STEEL
        for i in range(4):
            a = math.radians(45 + i * 90)
            s, c = math.sin(a), math.cos(a)
            k.tube([(s * .24, 0, c * .24), (s * .15, .72, c * .15)], [.017, .015] if n == 2 else .011, w, 8)
            b = a + math.pi / 2
            for y, q in ((.22, .213), (.42, .187)):
                k.tube([(s * q, y + (i % 2) * .04, c * q), (math.sin(b) * q, y + (i % 2) * .04, math.cos(b) * q)], .010 if n == 2 else .007, w, 6)
        k.lathe([(0, .708), (.165, .708), (.178, .718), (.178, .738), (.168, .748), (.09, .742), (0, .738)], (0, 0, 0), w if n == 2 else A, sides=28)


@model("furniture", "table_small", 7)
def table_small(k, n):
    m = [ROOMWOOD, ROOMWOOD, STONE.of("d8d3c6"), ROOMWOOD, VINYL.of("b8302a"), ROOMWOOD, WOOD.of("5a3018")][n]
    if n in (2, 5):
        k.lathe([(0, .728), (.365, .728), (.375, .738), (.375, .752), (.368, .76), (0, .76)], (0, 0, 0), m, sides=36, least=12)
    else:
        k.box((.75, .034, .75), (0, .743, 0), m, bevel=.008)
        if n == 4:
            k.box((.756, .024, .756), (0, .743, 0), CHROME, bevel=.004)
    k.lathe([(0, 0), (.225, 0), (.23, .006), (.20, .02), (.06, .045), (.036, .08), (.034, .66), (.06, .70), (.14, .722), (.14, .728)], (0, 0, 0), CAST if n != 4 else CHROME, sides=26)
    y = .76
    r = k.r
    k.box((.09, .11, .10), (-.27 if n not in (2, 5) else -.20, y + .055, -.24 if n not in (2, 5) else -.18), CHROME, bevel=.006)   # napkins
    k.box((.07, .085, .102), (-.27 if n not in (2, 5) else -.20, y + .055, -.24 if n not in (2, 5) else -.18), PAPER, bevel=.002, fine=2)
    for i, c in enumerate((GLASS, GLASS)):            # salt and pepper
        x, z = -.17 + i * .045, -.27 if n not in (2, 5) else -.22
        k.lathe([(0, 0), (.017, 0), (.015, .05), (0, .05)], (x, y, z), Mat("ceramic", ["f0eee8", "26221e"][i]), sides=10)
        k.lathe([(.016, .05), (.015, .062), (.008, .068), (0, .069)], (x, y, z), STEEL, sides=10, fine=2)
    if n in (0, 1, 4):
        k.lathe([(0, 0), (.026, 0), (.028, .10), (.010, .14), (.006, .18), (0, .18)], (-.09, y, -.27), PLASTIC.of("b3261e"), sides=14)
        k.lathe([(0, 0), (.026, 0), (.028, .10), (.010, .14), (.006, .18), (0, .18)], (-.03, y, -.27), PLASTIC.of("e0b020"), sides=14)
    if n in (1, 3, 5, 6):                             # someone was here
        k.push((.05, y, .10), (0, r.uniform(-20, 20), 0)); food.food(k, [0, 7, 0, 2, 0, 10, 4][n]); k.pop()
        k.push((.23, y, -.02), (0, 50, 0)); food.cup(k, [0, 2, 0, 4, 0, 3, 5][n]); k.pop()
    elif n == 0:
        k.push((.18, y, .12), (0, 50, 0)); food.cup(k, 2); k.pop()
        k.pane(.20, .26, (-.08, y + .0012, .10), "news_2", (-90, 0, 12), crop=(0, .5, 1, 1))
    if n in (2, 4, 0):
        k.push((.12, y + .001, -.16), (0, -20, 0))
        k.box((.16, .004, .21), (0, .002, 0), PLASTIC.of("3a1a14"), bevel=0, prints={"t": "menu"})
        k.pop()


@model("furniture", "booth", 5)
def booth(k, n):
    m = [A, VINYL.of("7a1f1c"), A, VINYL.of("2f5d62"), LEATHER.of("4a2a18")][n]
    for s in (-1, 1):
        z = s * .7
        k.box((1.5, .30, .50), (0, .21, z), ROOMWOOD, bevel=.005)
        k.box((1.46, .07, .42), (0, .035, z), DARK)
        k.box((1.5, 1.08, .07), (0, .54, s * .912), ROOMWOOD, bevel=.006)
        k.box((1.53, .035, .10), (0, 1.095, s * .90), ROOMWOOD, bevel=.010)
        k.soft((1.48, .15, .52), (0, .42, s * .67), m, puff=.10, round_=.35, n=8)
        many = 6 if n in (1, 3) else 3                # the back: channels or buttons
        for i in range(many):
            w = 1.46 / many
            k.soft((w, .58, .12), (-.73 + w * (i + .5), .77, s * .84), m, (s * 6, 0, 0), puff=.12, round_=.4, n=4 if many > 3 else 6)
        if n in (0, 2, 4):
            for i in range(6):
                for j in range(2):
                    k.ball(.010, (-.61 + i * .245, .68 + j * .18, s * (.772 + j * .02)), m.shade(.6), 8, fine=1)
        if n == 1:                                    # tape over a split
            k.box((.20, .003, .05), (.35, .505, s * .62), PLASTIC.of("8a8f92"), (0, 12, 0), bevel=0, fine=2)
    top = [ROOMWOOD, STONE.of("d8d3c6"), ROOMWOOD, VINYL.of("d8d0b0"), WOOD.of("3d2415")][n]
    k.box((1.4, .034, .68), (0, .748, 0), top, bevel=.007)
    if n in (1, 3):
        k.box((1.406, .026, .686), (0, .748, 0), CHROME, bevel=.003)
    k.lathe([(0, 0), (.24, 0), (.24, .012), (.06, .04), (.038, .07), (.038, .69), (.12, .73)], (0, 0, 0), CAST if n not in (1, 3) else CHROME, sides=24)
    y = .765
    x = -.60
    k.box((.09, .12, .10), (x, y + .06, 0), CHROME, bevel=.006)
    k.box((.07, .095, .102), (x, y + .06, 0), PAPER, bevel=.002, fine=2)
    for i, c in enumerate(("b3261e", "e0b020")):
        k.lathe([(0, 0), (.026, 0), (.028, .10), (.010, .14), (.006, .18), (0, .18)], (x + .02, y, -.10 - i * .065), PLASTIC.of(c), sides=14)
    k.cut([(-.05, 0), (.05, 0), (0, .17)], .10, (x + .01, y, .13), PAPER, (0, 90, 0))
    k.pane(.09, .15, (x + .036, y + .078, .13), "chalk_soup", (0, 90, 0), fine=2)
    if n in (0, 2, 3):
        k.push((.15, y, .15), (0, 0, 0)); food.food(k, [7, 0, 0, 8][n]); k.pop()
        k.push((.38, y, .20), (0, 40, 0)); food.cup(k, 3); k.pop()
        k.push((.10, y, -.17), (0, 180, 0)); food.food(k, [2, 0, 7, 0][n]); k.pop()
        k.push((-.16, y, -.20), (0, 200, 0)); food.cup(k, 2); k.pop()
    for s in (-1, 1):                                 # menus
        k.push((-.30, y + .001, s * .16), (0, 8 * s + (180 if s < 0 else 0), 0))
        k.box((.16, .004, .21), (0, .002, 0), PLASTIC.of("3a1a14"), bevel=0, prints={"t": "menu"})
        k.pop()


@model("furniture", "bar_counter", 4)
def bar_counter(k, n):
    m = [ROOMWOOD, WOOD.of("3d2415"), ROOMWOOD, DARK][n]
    top = [WOOD.of("2a160c"), WOOD.of("5a3018"), ZINC, STONE.of("33363a")][n]
    k.box((3.96, .10, .50), (0, .05, -.06), DARK)
    k.box((4.0, .96, .54), (0, .58, -.07), m, bevel=.006)
    k.box((4.1, .055, .76), (0, 1.088, 0), top, bevel=.016)
    k.box((4.04, .05, .62), (0, 1.04, -.04), m, bevel=.008)
    for i in range(6):                                # panels between pilasters
        x = -1.65 + i * .66
        k.box((.52, .64, .012), (x, .56, .205), m.shade(.9), bevel=.006)
        if n in (0, 1):
            k.box((.40, .52, .010), (x, .56, .213), m.shade(1.12), bevel=.008, fine=2)
        elif n == 3:
            k.soft((.50, .62, .05), (x, .56, .205), LEATHER.of("5a1f1c"), puff=.15, round_=.4, n=5)
    for i in range(7):
        x = -1.98 + i * .66
        k.box((.07, .90, .035), (x, .56, .212), m, bevel=.006)
        k.box((.09, .05, .05), (x, .135, .215), m, bevel=.006, fine=2)
        k.box((.09, .05, .06), (x, 1.0, .215), m, bevel=.008, fine=2)
    metal = BRASS if n != 2 else CHROME
    k.tube([(-1.96, .20, .36), (1.96, .20, .36)], .022, metal, 12)
    for i in range(5):
        x = -1.9 + i * .95
        k.tube([(x, .20, .36), (x, .20, .27), (x, .12, .22)], .013, metal, 8)
        k.ball(.030, (x, .20, .36), metal, 12, fine=2)
    for s in (-1, 1):
        k.ball(.032, (s * 1.96, .20, .36), metal, 12)
    y = 1.116
    k.lathe([(0, 0), (.06, 0), (.06, .02), (.045, .03), (.045, .12), (.05, .13)], (-.75, y, -.2), metal, sides=20)   # the tap tower
    k.tube([(-1.22, y + .16, -.2), (-.28, y + .16, -.2)], .040, metal, 16)
    for s in (-1.22, -.28):
        k.ball(.042, (s, y + .16, -.2), metal, 14)
    for i in range(4):
        x = -1.14 + i * .26
        k.tube([(x, y + .16, -.16), (x, y + .155, -.10), (x, y + .11, -.085)], .009, CHROME, 8)
        k.cut([(-.018, 0), (.018, 0), (.030, .14), (0, .19), (-.030, .14)], .022, (x, y + .20, -.19), [PAINT.of("b3261e"), PAINT.of("1f4e9a"), PAINT.of("2f6a3a"), WOOD.of("a06a30")][(i + n) % 4], (-6, 0, 0), .004)
        k.cyl(.010, .03, (x, y + .195, -.19), CHROME, sides=10, fine=2)
        k.pane(.034, .05, (x, y + .30, -.189), ["beer_lager", "beer_brown", "beer_light", "beer_green"][(i + n) % 4], (-6, 0, 0), fine=2)
    k.box((1.0, .012, .16), (-.75, y + .006, -.09), STEEL, bevel=.003)
    for i in range(14):
        k.box((.92, .003, .004), (-.75, y + .0135, -.16 + i * .0105), STEEL.of("55585a"), bevel=0, fine=1)
    r = k.r
    for i in range(6):                                # what's being drunk
        x, z = .15 + i * .32 + r.uniform(-.06, .06), r.uniform(.02, .20)
        k.push((x, y, z), (0, r.uniform(0, 360), 0))
        k.cyl(.047, .004, (0, .002, 0), CARD, sides=16, bevel=0, fine=2)
        q = (i + n) % 4
        if q == 0:
            goods.bottle(k, r.choice(["beer_brown", "beer_green"]), (0, .004, 0))
        elif q == 1:
            food.cup(k, 7)
        elif q == 2:
            food.cup(k, 4)
        else:                                         # a pint
            k.lathe([(0, 0), (.030, 0), (.042, .15), (.039, .15), (.028, .008), (0, .008)], (0, .004, 0), GLASS, sides=20)
            k.lathe([(0, .012), (.0275, .012), (.036, .118), (0, .118)], (0, .004, 0), Mat("ceramic", ["c8841c", "3a1a0c"][i % 2]), sides=18)
            k.lathe([(0, .118), (.036, .118), (.038, .135), (0, .138)], (0, .004, 0), FOAM.of("f4ecd8"), sides=18)
        k.pop()
    for x in (.45, 1.45):                             # nuts
        k.lathe([(0, 0), (.035, 0), (.062, .035), (.058, .035), (.030, .008), (0, .008)], (x, y, -.02), WOOD.of("5a3018"), sides=18)
        for i in range(12):
            k.ball(.009, (x + r.uniform(-.035, .035), y + .028 + r.uniform(0, .008), -.02 + r.uniform(-.035, .035)), Mat("crust", "c89858"), 6, fine=1)
    k.lathe([(0, 0), (.055, 0), (.055, .17), (.050, .17), (.048, .01), (0, .01)], (1.85, y, -.15), GLASS, sides=20)     # tips
    for i in range(4):
        k.pane(.10, .043, (1.85 + r.uniform(-.01, .01), y + .05 + i * .02, -.15 + r.uniform(-.01, .01)), "bill_1", (r.uniform(-70, -30), i * 80, 0), both=True, fine=2)


@model("furniture", "pool_table", 4)
def pool_table(k, n):
    m = [ROOMWOOD, WOOD.of("3d2415"), ROOMWOOD, DARK][n]
    felt = FABRIC.of(["1f6a42", "1f4a7a", "1f6a42", "7a1f24"][n])
    k.box((2.34, .012, 1.24), (0, .806, 0), felt, bevel=0)
    k.box((2.30, .16, 1.20), (0, .715, 0), m.shade(.85), bevel=.004)
    for s in (-1, 1):                                 # rails, in the gaps between pockets
        for x0, x1 in ((-1.10, -.075), (.075, 1.10)):
            k.box((x1 - x0, .055, .10), ((x0 + x1) / 2, .832, s * .635), m, bevel=.010)
            k.cut([(0, 0), (.05, .012), (.05, .034), (0, .034)], x1 - x0 - .05, ((x0 + x1) / 2, .812, s * .590), felt, (0, 90 if s > 0 else -90, 0), 0)
            for i in range(3):
                k.box((.010, .001, .010), (x0 + (x1 - x0) * (i + 1) / 4, .8602, s * .645), CERAMIC, (0, 45, 0), bevel=0, fine=1)
        k.box((.10, .055, 1.06), (s * 1.185, .832, 0), m, bevel=.010)
        k.cut([(0, 0), (.05, .012), (.05, .034), (0, .034)], 1.0, (s * 1.140, .812, 0), felt, (0, 180 if s > 0 else 0, 0), 0)
        k.box((2.42, .10, .03), (0, .76, s * .685), m, bevel=.008)
        k.box((.03, .10, 1.36), (s * 1.225, .76, 0), m, bevel=.008)
    for x in (-1.16, 0, 1.16):                        # pockets
        for s in (-1, 1):
            z = s * (.61 if x else .645)
            k.lathe([(.056, .012), (.056, -.02), (.046, -.09), (0, -.10)], (x, .815, z), LEATHER.of("1c120c"), sides=18, angle=60)
            k.lathe([(.058, .044), (.075, .046), (.080, .036), (.060, .030)], (x, .818, z), BRASS if n < 2 else BLACK, sides=20)
    for x in (-1.0, 1.0):
        for s in (-1, 1):
            if n in (0, 2):
                k.lathe([(.05, 0), (.06, .02), (.045, .06), (.075, .22), (.085, .36), (.055, .46), (.05, .50), (.075, .54), (.075, .64)], (x, 0, s * .45), m, sides=20)
            else:
                k.box((.13, .64, .13), (x, .32, s * .45), m, bevel=.012, taper=(-.25, -.25))
    if n in (1, 3):
        k.box((1.9, .06, .08), (0, .16, 0), m, bevel=.01)
    r = k.r
    colors = ["e0b020", "1f3a8a", "b3261e", "5a2a7a", "e0701c", "1f6a3a", "6a1a1c", "101010"]
    spots = []
    if n in (0, 3):                                   # racked
        for a in range(5):
            for b in range(a + 1):
                spots.append((.52 + a * .0497, (b - a / 2) * .0575))
    else:
        while len(spots) < 9:
            p = (r.uniform(-.95, .95), r.uniform(-.48, .48))
            if all(math.dist(p, q) > .10 for q in spots):
                spots.append(p)
    for i, (x, z) in enumerate(spots):
        turn = (r.uniform(-50, 50), r.uniform(0, 360), r.uniform(-50, 50))
        c = Mat("ceramic", colors[i % 8])
        if i < 8:
            k.ball(.0285, (x, .8405, z), c, 14, turn=turn)
        else:                                         # stripes
            k.ball(.0283, (x, .8405, z), CERAMIC, 14, turn=turn)
            k.lathe([(math.cos(a) * .0288, math.sin(a) * .0288) for a in (-.55, -.28, 0, .28, .55)], (x, .8405, z), c, turn, 14, 1)
        k.push((x, .8405, z), turn)
        k.cyl(.010, .0572, (0, 0, 0), CERAMIC, sides=10, bevel=0, fine=1)
        k.pop()
    k.ball(.0285, (-.60, .8405, .05), CERAMIC, 16)
    k.tube([(-1.12, .875, .22), (-.35, .868, -.15), (.18, .85, -.40)] if n != 1 else [(-1.0, .872, -.62), (.45, .872, -.62)], [.014, .010, .006] if n != 1 else [.014, .006], WOOD.of("c89858"), 8)
    k.box((.022, .022, .022), (-.45, .872, .63), Mat("cardboard", "2f6ab0"), bevel=.002, fine=2)
    if n == 2:
        k.push((.4, .86, .63), (0, 0, 0)); goods.bottle(k, "beer_brown", (0, 0, 0)); k.pop()


@model("furniture", "juke", 3)
def juke(k, n):
    m = [ROOMWOOD, PAINT.of("7a1f24"), WOOD.of("3d2415")][n]
    out = [(-.40, 0), (.40, 0), (.40, 1.10)] + [(math.cos(a) * .40, 1.10 + math.sin(a) * .40) for a in [math.pi * i / 14 for i in range(1, 14)]] + [(-.40, 1.10)]
    k.cut(out, .48, (0, 0, -.03), m, bevel=.012)
    tubes = ["ff8a30", "40c0ff", "ff4080"][n]
    for q, (r_, c) in enumerate(((.355, tubes), (.305, "ffd060"))):                                     # light arches
        pts = [(-r_, .12, .225)] + [(math.cos(a) * r_, 1.10 + math.sin(a) * r_, .225) for a in [math.pi - math.pi * i / 16 for i in range(17)]] + [(r_, .12, .225)]
        k.tube(pts, .021, glow(c, 1.8), 10)
        for s in (-1, 1):
            for y in (.12, .62, 1.10):
                k.cyl(.027, .035, (s * r_, y, .225), CHROME, sides=12, fine=2)
    inn = [(-.265, .78), (.265, .78), (.265, 1.10)] + [(math.cos(a) * .265, 1.10 + math.sin(a) * .265) for a in [math.pi * i / 12 for i in range(1, 12)]] + [(-.265, 1.10)]
    k.cut(inn, .012, (0, 0, .212), Mat("chrome", "141210"), bevel=0)
    for i in range(18):                               # records standing in the window
        k.cyl(.085, .003, (-.17 + i * .020, 1.10, .245), Mat("plastic", "0c0c0d"), (0, 0, 90), sides=18, bevel=0, fine=0 if i % 3 == 0 else 1)
        k.cyl(.030, .0036, (-.17 + i * .020, 1.10, .245), PAPER.of(["b3261e", "e0a030", "2f5d62", "d8d0c0"][i % 4]), (0, 0, 90), sides=10, bevel=0, fine=2)
    k.pane(.50, .16, (0, .87, .247), "juke_list", (-12, 0, 0), shine=.35)
    k.box((.54, .06, .06), (0, .755, .235), CHROME, bevel=.010)
    for i in range(12):
        k.box((.030, .022, .02), (-.20 + i * .036, .757, .272), PLASTIC.of("e8e0c8" if i % 2 else "b3261e"), bevel=.004, fine=2)
    k.box((.50, .52, .012), (0, .42, .215), Mat("fabric", "8a6a3a"), bevel=0)
    for i in range(9):
        k.box((.014, .52, .022), (-.22 + i * .055, .42, .225), CHROME, bevel=.003)
    k.lathe([(.11, 0), (.10, .012), (.05, .02), (0, .024)], (0, .42, .232), CHROME, (90, 0, 0), 8)
    k.box((.80, .10, .50), (0, .05, -.02), CHROME, bevel=.015)
    k.box((.05, .08, .02), (.23, .69, .225), STEEL, bevel=.004, fine=2)


@model("furniture", "file_cabinet", 5)
def file_cabinet(k, n):
    m = [GRAY, PAINT.of("6a7060"), PAINT.of("26282b"), PAINT.of("b0a888"), GRAY][n]
    k.box((.50, 1.27, .56), (0, .665, -.015), m, bevel=.006)
    k.box((.46, .04, .50), (0, .02, -.02), DARK)
    for i in range(4):
        y = .195 + i * .31
        o = .20 if (n, i) in ((1, 2), (4, 1)) else 0
        k.box((.455, .29, .018), (0, y, .272 + o), m, bevel=.004)
        k.box((.09, .045, .006), (0, y + .07, .283 + o), STEEL, bevel=.001)
        k.box((.078, .034, .002), (0, y + .07, .2868 + o), PAPER, bevel=0, fine=2)
        k.box((.14, .030, .028), (0, y - .01, .290 + o), STEEL, bevel=.006)
        if o:
            for s in (-1, 1):
                k.box((.008, .24, o), (s * .215, y - .01, .264 + o / 2), m.shade(.8), bevel=0)
            for q in range(9):
                k.box((.40, .22, .003), (0, y - .02 + (q % 3) * .006, .272 + q * .020), CARD.of(["c8a868", "b89858", "8aa0a8"][q % 3]), (-5, 0, 0), bevel=0, fine=0 if q % 3 == 0 else 2)
                k.box((.07, .02, .003), (-.14 + (q % 4) * .09, y + .10 + (q % 3) * .006, .262 + q * .020), PAPER, (-5, 0, 0), bevel=0, fine=1)
    k.cyl(.009, .008, (.20, 1.25, .270), CHROME, (90, 0, 0), sides=10, fine=2)
    y = 1.30
    papers(k, (-.05, y, -.02), 6)
    if n in (0, 2):
        shelves.box_card(k, (.38, .25, .30), (.02, y + .012, -.06), 5, 6)
    elif n == 1:
        k.lathe([(0, 0), (.06, 0), (.08, .11), (.074, .11), (.06, .09), (0, .09)], (.10, y, -.10), CERAMIC.of("8a4a2c"), sides=18)
        for i in range(13):
            leaf(k, (.10, y + .09, -.10), i * 137.5, k.r.uniform(20, 70), .20, .018, "4a7a34", stem=0)
    k.pane(.10, .10, (-.10, 1.12 if n != 1 else .82, .2816), "sticker_%d" % n, (0, 0, 6), fine=2)


@model("furniture", "copier", 3)
def copier(k, n):
    m = [PLASTIC.of("d0ccc0"), PLASTIC.of("c8ccd0"), PLASTIC.of("d0ccc0")][n]
    dark = PLASTIC.of("3a3d40")
    k.box((.72, .60, .60), (0, .355, -.01), m, bevel=.010)
    k.box((.72, .20, .16), (0, .72, -.23), m, bevel=.004)
    k.box((.05, .20, .50), (-.335, .72, -.05), m, bevel=.004)
    k.box((.70, .05, .56), (0, .03, -.01), dark)
    for i in range(2 + n % 2):
        h = .54 / (2 + n % 2)
        k.box((.68, h - .012, .018), (0, .08 + h * (i + .5), .296), m.shade(.94), bevel=.004)
        k.box((.22, .025, .02), (0, .08 + h * (i + .75), .299), dark, bevel=.004)
        k.box((.05, .03, .002), (.27, .08 + h * (i + .5), .3065), PAPER, bevel=0, fine=2)
    k.box((.72, .13, .56), (0, .75, -.03), dark, bevel=.006)                            # where the pages come out
    k.box((.60, .02, .46), (-.02, .695, .02), m, (3, 0, 0), bevel=.004)
    papers(k, (-.02, .712, .06), 5, .008)
    k.box((.76, .13, .60), (0, .885, -.01), m, bevel=.012)
    k.box((.70, .012, .50), (0, .955, -.03), Mat("chrome", "26302e"), bevel=0)
    k.push((0, .965, -.28), (-22 if n == 1 else 0, 0, 0))
    k.box((.68, .05, .52), (0, .025, .26), m, bevel=.012)
    k.box((.40, .06, .42), (-.08, .075, .24), m.shade(.96), bevel=.014, fine=2)
    k.box((.23, .003, .30), (-.08, .115, .26), PAPER, (-6, 0, 0), bevel=0, fine=2)
    k.pop()
    k.box((.34, .035, .14), (.14, .955, .245), dark, (24, 0, 0), bevel=.006)
    k.push((.14, .955, .245), (24, 0, 0))
    k.pane(.13, .085, (-.08, .0185, 0), "register_touch", (-90, 0, 0), shine=.9)
    k.pane(.06, .085, (.05, .0185, 0), "keypad", (-90, 0, 0))
    k.cyl(.014, .008, (.13, .02, .02), PLASTIC.of("2f8a4a"), sides=12, fine=2)
    k.pop()
    k.pane(.16, .10, (-.22, .87, .2915), "outoforder", (0, 0, -4)) if n == 2 else None
    for s in (-1, 1):
        k.cyl(.025, .02, (s * .30, .01, .22), RUBBER, (0, 0, 90), sides=10, fine=1)


@model("furniture", "meeting", 3)
def meeting(k, n):
    m = [ROOMWOOD, STONE.of("33363a"), ROOMWOOD][n]
    if n == 2:
        pts = [(math.copysign(abs(math.cos(a)) ** .55, math.cos(a)) * 1.3, math.copysign(abs(math.sin(a)) ** .75, math.sin(a)) * .6) for a in [math.tau * i / 40 for i in range(40)]]
        k.cut(pts, .045, (0, .737, 0), m, (-90, 0, 0), .008)
    else:
        k.box((2.6, .045, 1.2), (0, .737, 0), m, bevel=.010)
    for s in (-1, 1):
        k.box((.10, .68, .62), (s * .85, .36, 0), DARK if n else m, bevel=.008)
        k.box((.40, .035, .80), (s * .85, .018, 0), DARK if n else m, bevel=.008)
    k.box((1.6, .20, .03), (0, .55, 0), DARK if n else m, bevel=.004)
    y = .76
    r = k.r
    k.push((0, y, 0))                                 # a conference phone
    for a in (0, 120, 240):
        k.box((.07, .03, .16), (math.sin(math.radians(a)) * .07, .016, math.cos(math.radians(a)) * .07), BLACK, (0, a, 0), bevel=.012)
    k.cyl(.055, .042, (0, .022, 0), BLACK, sides=18)
    k.pane(.05, .035, (0, .0435, .02), "gps_screen", (-90, 0, 0), shine=.7, fine=2)
    k.pop()
    for i, (x, s) in enumerate(((-.95, 1), (-.30, 1), (.45, 1), (.95, -1), (.25, -1), (-.60, -1))):
        k.push((x, y, s * .42), (0, 0 if s > 0 else 180, 0))
        papers(k, (0, 0, 0), 2 + i % 3, .008)
        k.tube([(.13, .005, -.06), (.14, .005, .08)], .004, PLASTIC.of(["1f3a6e", "b3261e", "1b1b1c"][i % 3]), 6, fine=2)
        if (i + n) % 2:
            k.push((-.17, 0, -.06), (0, 30, 0)); food.cup(k, [2, 0, 5][i % 3]); k.pop()
        elif i % 3 == 0:
            k.box((.32, .016, .22), (.0, .02, -.02), STEEL.of("8a8d90"), bevel=.004)
            k.push((0, .026, -.125), (-16, 0, 0))
            k.box((.32, .21, .007), (0, .105, 0), STEEL.of("8a8d90"), bevel=.002)
            k.pane(.30, .185, (0, .108, .0042), "laptop" if i else "laptop_code", shine=.8)
            k.pop()
        k.pop()
    k.push((.62, y, .02), (0, 12, 0))
    food.food(k, 9)
    k.pop()


@model("furniture", "reception", 5)
def reception(k, n):
    face = [A, ROOMWOOD, A, STONE.of("4a4c4e"), A][n]
    k.box((2.6, 1.02, .10), (0, .56, .33), face, bevel=.006)
    k.box((2.56, .08, .08), (0, .04, .32), DARK)
    k.box((2.66, .04, .36), (0, 1.085, .25), ROOMWOOD if n != 3 else STONE.of("d8d3c6"), bevel=.008)
    if n in (0, 2, 4):
        for i in range(26 if n != 2 else 0):
            k.box((.05, .92, .018), (-1.25 + i * .10, .57, .387), ROOMWOOD, bevel=.004)
        for i in range(4 if n == 2 else 0):
            k.box((.56, .80, .014), (-.96 + i * .64, .57, .386), ROOMWOOD, bevel=.006)
    else:
        for i in range(3):
            k.box((2.56, .008, .006), (0, .30 + i * .26, .3815), BRASS if n == 1 else CHROME, bevel=0)
    k.box((2.5, .036, .62), (0, .742, -.07), ROOMWOOD, bevel=.006)
    for s in (-1, 1):
        k.box((.04, .90, .66), (s * 1.28, .45, -.04), ROOMWOOD, bevel=.004)
    k.box((.42, .60, .52), (-.95, .40, -.08), ROOMWOOD, bevel=.004)
    k.push((0, 0, 0), (0, 180, 0))
    for i in range(3):
        drawer(k, .39, .18, (.95, .21 + i * .20, .34), ROOMWOOD, "steel")
    monitor(k, (-.55, .76, .02), "laptop", 8)
    keyboard(k, (-.55, .76, .22))
    mouse(k, (-.22, .76, .22))
    desk_phone(k, (.25, .76, .18), 8)
    papers(k, (.65, .76, .16), 6)
    with k.push((-.95, .76, .12)):
        food.cup(k, 2)
    k.pop()
    y = 1.106
    k.lathe([(0, 0), (.045, 0), (.045, .006), (.040, .010), (.040, .014)], (.15, y, .27), BLACK, sides=18)           # the bell
    k.lathe([(.040, .012), (.036, .030), (.018, .042), (.005, .045), (.005, .054), (0, .054)], (.15, y, .27), CHROME if n % 2 else BRASS, sides=22)
    k.box((.30, .05, .06), (-.35, y + .025, .30), ROOMWOOD, bevel=.004)
    k.text("RECEPTION" if n != 4 else "PLEASE WAIT", .026, (-.35, y + .026, .3315), BRASS, depth=.002, fine=2)
    for i in range(3):                                # leaflets
        k.push((.75 + i * .13, y, .27))
        k.box((.115, .06, .05), (0, .03, 0), GLASS, bevel=0)
        k.pane(.10, .15, (0, .09, .006), ["flyer_room", "menu", "map"][i], (-10, 0, 0), both=True)
        k.pop()
    if n in (0, 1, 3):
        k.lathe([(0, 0), (.05, 0), (.07, .08), (.05, .17), (.06, .20), (.052, .20), (.04, .17), (0, .02)], (-1.05, y, .26), CERAMIC.of("d8d4c8"), sides=20)
        for i in range(12):
            leaf(k, (-1.05, y + .18, .26), i * 137.5, k.r.uniform(35, 80), .26, .035, "3a7a3a", stem=0)
    k.push((.45, y, .22), (0, -14, 0))
    k.box((.22, .02, .30), (0, .01, 0), LEATHER.of("2a1c14"), bevel=.003)
    k.box((.20, .004, .28), (0, .021, 0), PAPER, bevel=0)
    k.tube([(.05, .027, -.09), (.07, .027, .06)], .004, BRASS, 6, fine=2)
    k.pop()


@model("furniture", "lift", 3)
def lift(k, n):
    m = [STEEL, BRASS, STEEL.of("8a8078")][n]
    fr = [ZINC, WOOD.of("3d2415"), PAINT.of("33363a")][n]
    for s in (-1, 1):
        k.box((.12, 2.30, .10), (s * .59, 1.15, .0), fr, bevel=.008)
        k.box((.525, 2.12, .03), (s * .2645, 1.06, .012), m, bevel=.003)
        for q in range(3):
            k.box((.40, .56, .003), (s * .2645, .42 + q * .64, .0285), m.shade(.9), bevel=.002, fine=2)
    k.box((1.30, .18, .10), (0, 2.21, 0), fr, bevel=.008)
    k.box((.006, 2.12, .034), (0, 1.06, .010), BLACK, bevel=0)
    k.box((1.06, .012, .09), (0, .006, .01), ZINC, bevel=.002)
    k.box((.26, .085, .012), (0, 2.21, .052), BLACK, bevel=.003)
    for i in range(6):
        k.box((.020, .032, .003), (-.09 + i * .036, 2.21, .0595), glow("ff9a30", 2.2) if i == n + 1 else PLASTIC.of("3a2a1a"), bevel=0)
    k.box((.09, .22, .018), (.80, 1.10, .0), STEEL, bevel=.004)
    for i, y in enumerate((1.14, 1.06)):
        k.lathe([(.022, 0), (.022, .008), (.017, .010), (0, .010)], (.80, y, .009), glow("ffb050", 1.8) if i == n % 2 else CHROME, (90, 0, 0), 18)
    k.pane(.10, .06, (.80, 1.28, .001), "card_cedar", fine=2) if n == 0 else None


@model("furniture", "mailboxes", 3)
def mailboxes(k, n):
    m = [BRASS, STEEL.of("9a9da0"), PAINT.of("6a7060")][n]
    k.box((1.4, .92, .14), (0, 1.30, -.02), m.shade(.8), bevel=.006)
    r = k.r
    gap = (r.randrange(6), r.randrange(4))
    for i in range(6):
        for j in range(4):
            x, y = -.5625 + i * .225, .965 + j * .222
            a = -70 if (i, j) == gap else 0
            if a:
                k.box((.19, .185, .004), (x, y, .0515), BLACK, bevel=0)
                for q in range(3):
                    k.pane(.16, .08, (x, y - .04 + q * .012, .056 + q * .001), "mail_%d" % (q % 2), (0, 0, r.uniform(-9, 9)))
            k.push((x - .10, y, .052), (0, a, 0))
            k.box((.205, .20, .012), (.10, 0, .004), m, bevel=.003)
            k.box((.15, .035, .003), (.10, .045, .0108), BLACK, bevel=0, fine=2)
            k.cyl(.010, .006, (.17, -.03, .012), CHROME, (90, 0, 0), sides=10, fine=2)
            k.box((.05, .018, .002), (.08, -.03, .011), PAPER, bevel=0, fine=2)
            k.text(str(101 + i + j * 100), .011, (.08, -.03, .0122), BLACK, depth=0, fine=1, res=1)
            k.pop()
            if r.random() < .3 and not a:
                k.pane(.13, .06, (x + r.uniform(-.01, .01), y + .062, .068), "mail_%d" % r.randrange(2), (-30, 0, r.uniform(-7, 7)), fine=2)
    k.box((1.46, .04, .18), (0, 1.775, -.01), m, bevel=.008)


@model("furniture", "washer", 5)
def washer(k, n):
    m = [PAINT.of("dedcd4"), PAINT.of("dedcd4"), STEEL, PAINT.of("dedcd4"), PAINT.of("c8b070")][n]
    dry = n in (1, 3)
    k.box((.69, .86, .64), (0, .49, -.01), m, bevel=.012)
    k.box((.65, .06, .58), (0, .03, -.01), DARK)
    k.box((.69, .10, .16), (0, .955, -.25), m, bevel=.010)
    k.pane(.62, .085, (0, .957, -.1685), "washer_panel", shine=.35)
    k.box((.13, .15, .07), (.26, .84, .325), STEEL, bevel=.006)           # coins
    for i in range(3):
        k.box((.003, .024, .002), (.235 + i * .025, .85, .361), BLACK, bevel=0, fine=2)
    if n != 4:
        z = .312
        k.lathe([(.225, 0), (.225, .010), (.205, .026), (.180, .030), (.165, .018), (.165, .0)], (0, .48, z), CHROME if n != 3 else m.shade(.85), (90, 0, 0), 36, least=12)
        k.lathe([(.164, .004), (.164, -.14), (0, -.16)], (0, .48, z), STEEL.of("6a6d70"), (90, 0, 0), 30, angle=60)
        k.lathe([(.166, .016), (.12, .030), (.06, .038), (0, .040)], (0, .48, z), GLASS, (90, 0, 0), 30, angle=70)
        r = k.r                                       # the wash behind the glass
        for i in range(8 if not dry or n == 3 else 5):
            a = r.uniform(0, math.tau)
            q = r.uniform(.02, .085)
            k.soft((.13, .08, .10), (math.sin(a) * q, .43 + math.cos(a) * q * .7, z - .075), FABRIC.of(r.choice(["b3261e", "1f3a6e", "e8e4d8", "e0a030", "2f5d62", "8a8a8c"])), (r.uniform(-90, 90), r.uniform(-90, 90), 0), puff=.4, round_=.5, rough=.012, n=4)
        k.box((.045, .10, .030), (-.225 if n % 2 else .225, .48, z + .028), PLASTIC.of("33363a"), bevel=.008)
        k.box((.05, .16, .012), (.225 if n % 2 else -.225, .48, z + .004), CHROME, bevel=.004, fine=2)
    else:                                             # a top loader
        k.box((.58, .022, .42), (0, .932, .05), m, bevel=.008)
        k.box((.18, .012, .03), (0, .945, .24), CHROME, bevel=.004, fine=2)
        for i in range(3):
            k.box((.62, .006, .004), (0, .20 + i * .02, .3125), m.shade(.8), bevel=0, fine=2)
    k.pane(.12, .06, (-.22, .82, .3125), "outoforder" if n == 3 else "sticker_%d" % n, (0, 0, 3), fine=2)
    if n in (0, 2):
        goods.jug(k, "bleach", (-.20, .943 if n == 4 else .92, .10), 20)
    if n == 1:
        k.soft((.30, .10, .26), (0, .97, .10), FABRIC.of("d8d4c8"), puff=.2, round_=.3, rough=.01, n=6)
        k.soft((.28, .07, .25), (0, 1.045, .10), FABRIC.of("2f5d62"), (0, 5, 0), puff=.2, round_=.3, rough=.01, n=6)


@model("furniture", "washer_open", 4)
def washer_open(k, n):
    """The one in a laundry: what turns behind the glass is src/view/washers_view.gd's, .50 up and .336 out."""
    m = [PAINT.of("dedcd4"), PAINT.of("b4b9bc"), PAINT.of("dedcd4", wear=.8), PAINT.of("8fa9a6")][n]
    y0, r, z = .50, .165, .318
    k.box((.65, .06, .58), (0, .03, -.01), DARK)
    k.box((.69, .86, .44), (0, .49, -.11), m, bevel=.012)                 # behind, around, and the drum in between
    k.box((.69, .86 - .60, .21), (0, .92 - .13, z - .105), m, bevel=.010)
    k.box((.69, .24, .21), (0, .06 + .12, z - .105), m, bevel=.010)
    for s in (-1, 1):
        k.box((.15, .40, .21), (s * .27, .48, z - .105), m, bevel=.004)
    k.lathe([(r, .002), (.30, .002)], (0, y0, z - .012), m, (90, 0, 0), 28, least=14)
    k.lathe([(r + .001, .0), (r + .001, -.17), (0, -.19)], (0, y0, z), STEEL.of("8a8d90"), (90, 0, 0), 28, angle=60, least=12)
    for q in range(3):                                                    # what lifts the wash
        a = math.tau * q / 3 + .4
        k.box((.03, .02, .15), (math.cos(a) * (r - .012), y0 + math.sin(a) * (r - .012), z - .085), STEEL, (0, 0, math.degrees(a) + 90), bevel=.006, fine=2)
    for q in range(20):
        a = math.tau * q / 20
        for d in (-.05, -.10, -.15):
            k.box((.007, .002, .007), (math.cos(a) * (r - .0005), y0 + math.sin(a) * (r - .0005), z + d), DARK, (0, 0, math.degrees(a) + 90), bevel=0, fine=1)
    k.lathe([(.225, 0), (.226, .012), (.208, .030), (.182, .036), (.163, .030), (.160, .016), (.163, .0)], (0, y0, z), CHROME, (90, 0, 0), 40, least=14)
    k.box((.05, .17, .014), (-.222, y0, z + .008), CHROME, bevel=.004, fine=2)
    k.box((.042, .10, .030), (.222, y0, z + .036), PLASTIC.of("33363a"), bevel=.008)
    k.box((.69, .10, .16), (0, .955, -.25), m, bevel=.010)
    k.pane(.62, .085, (0, .957, -.1685), "washer_panel", shine=.35)
    k.box((.64, .10, .010), (0, .845, z + .003), STEEL.of("c8ccce"), bevel=.003)
    k.text(["HYDRA 20", "HYDRA 35", "HYDRA 20", "TIDEWELL"][n], .026, (-.10, .845, z + .009), DARK, depth=0, fine=1)
    k.box((.13, .15, .05), (.26, .84, z + .024), STEEL, bevel=.006)       # coins
    for i in range(3):
        k.box((.003, .024, .002), (.235 + i * .025, .85, z + .050), BLACK, bevel=0, fine=2)
    k.box((.09, .012, .004), (-.26, .20, z + .002), CHROME, bevel=.001, fine=1)
    k.pane(.12, .06, (-.25, .12, z + .0015), "sticker_%d" % n, (0, 0, 3), fine=2)
    if n == 0:
        goods.jug(k, "bleach", (-.20, .92, .10), 20)


@model("furniture", "oven", 3)
def oven(k, n):
    m = STEEL
    k.box((1.4, 1.52, .84), (0, .90, -.01), m, bevel=.008)
    for x in (-.62, .62):
        for z in (-.34, .34):
            k.cyl(.03, .14, (x, .07, z), CHROME, sides=12)
    for i, y in enumerate((.42, 1.03)):               # two decks
        k.box((1.14, .46, .016), (-.08, y, .412), m.shade(.9), bevel=.004)
        k.box((.94, .25, .006), (-.08, y + .03, .4225), glow("d8641c", .8) if i or n else Mat("chrome", "141210"), bevel=0)
        for q in range(5):                            # what's baking, dark against the glow
            if i or n:
                k.soft((.13, .07, .02), (-.44 + q * .18, y - .04, .427), Mat("crust", "a8642c"), puff=.4, round_=.5, n=4)
        for q in range(2):
            k.box((.94, .004, .004), (-.08, y - .07 + q * .12, .4275), STEEL.of("3a3d40"), bevel=0, fine=2)
        k.box((.96, .27, .004), (-.08, y + .03, .431), GLASS, bevel=0)
        k.tube([(-.58, y + .20, .42), (-.58, y + .20, .47), (.42, y + .20, .47), (.42, y + .20, .42)], .013, CHROME, 10)
        for q in range(3):
            k.lathe([(.030, 0), (.030, .012), (.024, .030), (0, .032)], (.60, y + .13 - q * .10, .411), PLASTIC, (90, 0, 0), 18)
            k.box((.005, .024, .004), (.60, y + .14 - q * .10, .443), PAPER, bevel=0, fine=1)
    k.box((1.42, .10, .86), (0, 1.62, 0), m, bevel=.012)
    k.pane(.20, .07, (.56, 1.36, .4105), "clock_red", shine=1.2)
    k.box((.40, .07, .012), (-.35, 1.36, .412), PAINT.of("a5161b"), bevel=.004)
    k.text("VULCANO", .040, (-.35, 1.36, .4185), CHROME, depth=.004, fine=2)
    for i in range(3):
        k.box((.60, .018, .40), (-.25, 1.68 + i * .022, .02), STEEL.of("8a8d90"), (0, i * 3, 0), bevel=.005, fine=0 if i == 2 else 2)
    if n:
        for i in range(3):
            k.soft((.26, .11, .13), (-.42 + i * .16, 1.79, .02 + k.r.uniform(-.02, .02)), Mat("crust", "b8742c"), (0, 84, 0), puff=.3, round_=.5, n=6)


@model("furniture", "espresso", 3)
def espresso(k, n):
    k.box((.90, .96, .48), (0, .51, 0), ROOMWOOD, bevel=.006)
    k.box((.86, .06, .44), (0, .03, 0), DARK)
    k.box((.92, .035, .52), (0, 1.0, 0), STONE.of("4a4a48"), bevel=.006)
    for s in (-1, 1):
        k.box((.42, .76, .016), (s * .222, .52, .245), ROOMWOOD, bevel=.004)
        knob(k, (s * .04, .60, .253), STEEL)
    m = [CHROME, PAINT.of("a5161b"), PAINT.of("2f5d62")][n]
    y = 1.018
    k.box((.68, .09, .40), (0, y + .065, -.02), CHROME, bevel=.010)
    k.box((.66, .012, .22), (0, y + .115, .09), STEEL.of("55585a"), bevel=0)
    k.box((.68, .24, .18), (0, y + .23, -.13), m, bevel=.018)
    k.box((.72, .10, .38), (0, y + .385, -.03), m, bevel=.022)
    k.box((.70, .012, .36), (0, y + .441, -.03), CHROME, bevel=.003)
    for x in (-.17, .17):                             # groups with handles
        k.cyl(.040, .06, (x, y + .315, .08), CHROME, sides=22)
        k.cyl(.036, .03, (x, y + .275, .08), STEEL, sides=20)
        k.tube([(x, y + .275, .11), (x + .01, y + .268, .22)], [.010, .015], BLACK, 10)
        k.tube([(x, y + .26, .08), (x, y + .235, .085)], .008, CHROME, 8)
        for q in range(3):
            k.cyl(.009, .004, (x - .03 + q * .03, y + .385, .162), CHROME if q else glow("40ff80", 1.5), (90, 0, 0), sides=10, fine=2)
        k.push((x, y + .122, .085), (0, 40, 0)); food.cup(k, 1); k.pop()
    for s in (-1, 1):                                 # steam
        k.tube([(s * .31, y + .36, .13), (s * .32, y + .30, .18), (s * .31, y + .14, .16)], .006, CHROME, 8)
        k.cyl(.020, .03, (s * .31, y + .38, .165), BLACK, (90, 0, 0), sides=14)
    k.lathe([(.030, 0), (.030, .006), (.026, .007), (0, .007)], (0, y + .385, .160), CERAMIC, (90, 0, 0), 20)
    for i in range(10):
        k.push((-.27 + (i % 5) * .13, y + .447, -.10 + (i // 5) * .11), (0, i * 50, 0)); k.lathe([(0, 0), (.020, 0), (.032, .05), (.029, .05), (.018, .006), (0, .006)], (0, 0, 0), CERAMIC, sides=14); k.pop()
    k.lathe([(0, 0), (.036, 0), (.040, .05), (.032, .09), (.036, .10), (.033, .10), (.028, .09), (0, .01)], (.40, y, .16), STEEL, sides=18)


@model("furniture", "crates", 5)
def crates(k, n):
    r = k.r
    for i, (x, y) in enumerate(((-.30, 0), (.30, 0), (-.05 + r.uniform(-.05, .05), .515))):
        turn = r.uniform(-3, 3) + (180 if r.random() < .5 else 0)
        k.push((x, y, r.uniform(-.02, .02)), (0, turn, 0))
        wood_crate(k, .56, .51, .88, (n * 3 + i) % 6, open_=(i == 2 and n in (1, 3)))
        k.pop()


def wood_crate(k, w, h, d, n, open_=False):
    c = RAW.of(["a08a6c", "8a7658", "b09a74", "94815f", "a89070", "7a6a50"][n])
    r = k.r
    k.box((w - .05, h - .04, d - .05), (0, h / 2, 0), c.shade(.45), bevel=0)
    slats = 4
    for s in (-1, 1):
        for i in range(slats):
            y = .03 + (h - .06) * (i + .5) / slats
            t = (h - .06) / slats - .010
            tint = r.uniform(.85, 1.12)
            k.box((w - .02, t, .018), (0, y, s * (d / 2 - .020)), c.shade(tint), (0, 0, r.uniform(-.4, .4)), bevel=.002)
            k.box((.018, t, d - .02), (s * (w / 2 - .020), y, 0), c.shade(r.uniform(.85, 1.12)), bevel=.002)
        for x in (-1, 1):
            k.box((.06, h - .01, .016), (x * (w / 2 - .035), h / 2, s * (d / 2 - .007)), c.shade(.95), bevel=.002)
            k.box((.016, h - .01, .06), (s * (w / 2 - .007), h / 2, x * (d / 2 - .045)), c.shade(.95), bevel=.002)
            for y in (.05, h - .05):
                k.cyl(.004, .003, (x * (w / 2 - .035), y, s * (d / 2 + .001)), STEEL.of("6a6d70"), (90, 0, 0), sides=6, bevel=0, fine=1)
    if open_:
        k.box((w - .06, .02, d - .06), (0, h - .10, 0), Mat("leaf", "b8a050"), bevel=0)
        for i in range(4):
            goods.can(k, r.choice(goods.TINS), (-.15 + i * .1, h - .10, r.uniform(-.2, .2)))
        k.push((w * .30, h * .5, d / 2 + .12), (68, 8, 0))
        k.box((w, .02, d * .7), (0, 0, 0), c, bevel=.002)
        k.pop()
    else:
        for i in range(4):
            k.box(((w - .02) / 4 - .008, .016, d - .01), (-w / 2 + .01 + (w - .02) * (i + .5) / 4, h - .008, 0), c.shade(r.uniform(.85, 1.1)), bevel=.002)
    k.pane(.30, .16, (0, h * .5, d / 2 - .0105), ["stamp_fish", "stamp_freight", "stamp_box"][n % 3], tint=c.color, fine=0)


@model("furniture", "pallet_load", 5)
def pallet_load(k, n):
    r = k.r
    c = RAW.of("a08a6c")
    for i in range(6):
        k.box((.13, .020, 1.0), (-.52 + i * .208, .130, 0), c.shade(r.uniform(.8, 1.1)), bevel=.002)
    for z in (-.45, 0, .45):
        k.box((1.2, .085, .09), (0, .075, z), c.shade(.85), bevel=.002)
    for x in (-.5, 0, .5):
        k.box((.10, .020, 1.0), (x, .012, 0), c.shade(.8), bevel=.002)
    y = .14
    if n in (0, 1, 4):                                # cartons, wrapped
        for lay in range(3):
            h = .42
            for i in range(3):
                for j in range(2):
                    if lay == 2 and (i, j) in ((2, 1), (1, 1)) and n == 1:
                        continue
                    k.push((-.375 + i * .375, y + lay * h, -.24 + j * .48), (0, r.uniform(-1.5, 1.5) + (180 if j == 0 else 0), 0))
                    shelves.box_card(k, (.365, h - .005, .47), (0, 0, 0), n * 2 + i, 0, tape=lay == 2)
                    k.pop()
        if n != 1:                                    # film
            k.box((1.15, 1.10, .985), (0, y + .60, 0), GLASS, bevel=.03)
            for q in range(5):
                k.box((1.165, .012, 1.0), (0, y + .16 + q * .21, 0), GLASS, (r.uniform(-2, 2), 0, r.uniform(-2, 2)), bevel=0, fine=2)
        else:
            for x in (-.25, .25):
                k.box((.018, .004, 1.0), (x, y + .846, 0), PLASTIC.of("1f4e9a"), bevel=0)
                for s in (-1, 1):
                    k.box((.018, .85, .003), (x, y + .425, s * .482), PLASTIC.of("1f4e9a"), bevel=0)
    elif n == 2:                                      # sacks
        for lay in range(6):
            for i in range(2):
                for j in range(3):
                    turn = lay % 2
                    x, z = (-.28 + i * .56, -.32 + j * .32)
                    k.soft((.55, .17, .33), (x + r.uniform(-.02, .02), y + .075 + lay * .145, z), PAPER.of(["c8b890", "d8ceb0"][(lay + i) % 2]), (0, r.uniform(-4, 4) + turn * 180, 0), puff=.16, round_=.4, rough=.005, n=5 if lay > 3 else 4)
    else:                                             # drums
        for i, (x, z) in enumerate(((-.29, -.24), (.29, -.24), (-.29, .24), (.29, .24))):
            shelves.drum(k, (x, y, z), ["1f4e9a", "1f4e9a", "2f6a3a", "b3261e"][i], .235, .86, i == 2, "danger" if i == 3 else None)
    k.pane(.15, .10, (-.30, y + .55, .4985), "receipt", (0, 0, 3), crop=(0, .4, 1, 1), fine=2) if n != 3 else None


@model("furniture", "cartons", 6)
def cartons(k, n):
    r = k.r
    spots = [(-.24, 0, 0, .49, .44, .48), (.26, 0, 0, .44, .39, .46), (-.20, .445, .01, .48, .38, .43)]
    if n % 2:
        spots.append((.27, .395, .02, .34, .24, .34))
    if n in (2, 4):
        spots.append((-.20, .83, .0, .30, .20, .26))
    for i, (x, y, z, w, h, d) in enumerate(spots):
        k.push((x, y, z), (0, r.uniform(-4, 4) if y == 0 else r.uniform(-9, 9), 0))
        op = i == len(spots) - 1 and n in (0, 3, 5)
        shelves.box_card(k, (w, h, d), (0, 0, 0), n * 3 + i, 0, open_=op)
        k.pop()
    if n == 4:
        k.cyl(.05, .045, (.26, .415, .10), PLASTIC.of("a8803c"), sides=18)


@model("furniture", "workbench", 5)
def workbench(k, n):
    c = RAW.of(["a08a6c", "8a7658", "b09a74", "94815f", "a08a6c"][n])
    for i in range(4):
        k.box((1.8, .05, .165), (0, .895, -.258 + i * .172), c.shade(k.r.uniform(.8, 1.05)), bevel=.004)
    for x in (-.82, .82):
        for z in (-.28, .28):
            k.box((.085, .87, .085), (x, .435, z), c.shade(.9), bevel=.005)
        k.box((.05, .09, .52), (x, .80, 0), c.shade(.85), bevel=.003)
    for z in (-.29, .29):
        k.box((1.62, .10, .035), (0, .81, z), c.shade(.9), bevel=.003)
    k.box((1.72, .022, .56), (0, .20, 0), c.shade(.8), bevel=.003)
    # Pegboard and what hangs on it.
    k.box((1.8, .66, .016), (0, 1.27, -.335), Mat("cardboard", "b08a5a"), bevel=.002)
    for i in range(29):
        for j in range(10):
            k.box((.006, .006, .001), (-.84 + i * .06, .99 + j * .06, -.3265), BLACK, bevel=0, fine=1)
    grips = ["b3261e", "e0a030", "1f4e9a", "2f8a4a", "1b1b1c"]
    z = -.315
    for i in range(6):                                # wrenches by size
        h = .24 - i * .022
        x = -.80 + i * .055
        k.box((.013, h, .006), (x, 1.42 - h / 2, z), CHROME, bevel=.002)
        k.lathe([(.008, -.004), (.017, -.004), (.017, .004), (.008, .004), (.008, -.004)], (x, 1.42 - h, z), CHROME, (90, 0, 0), 12, fine=2)
        k.cut([(-.017, -.012), (-.008, -.016), (-.007, .006), (.007, .006), (.008, -.016), (.017, -.012), (.016, .010), (.006, .018), (-.006, .018), (-.016, .010)], .007, (x, 1.425, z), CHROME, (0, 0, 180), 0, fine=2)
    for i in range(6):                                # screwdrivers
        x = -.42 + i * .042
        k.lathe([(0, 0), (.010, 0), (.013, .012), (.012, .08), (.008, .09), (0, .09)], (x, 1.35, z), PLASTIC.of(grips[i % 5]), sides=10)
        k.cyl(.003, .12, (x, 1.29, z), CHROME, sides=6, bevel=0)
    for i, (x, w) in enumerate(((-.12, .26), (.02, .30))):   # hammers
        k.tube([(x, 1.42, z), (x, 1.42 - w, z)], [.010, .014], WOOD.of("a8743c") if i else RUBBER.of("b3261e"), 8)
        k.box((.09, .026, .026), (x, 1.435, z), CAST, bevel=.005)
        k.cyl(.016, .03, (x + .05, 1.435, z), CAST, (0, 0, 90), sides=12)
    k.cut([(0, 0), (.42, .05), (.42, .10), (0, .12)], .003, (.13, 1.34, z), CHROME)           # saw
    k.cut([(-.10, -.02), (.0, 0), (.0, .12), (-.10, .10)], .022, (.13, 1.34, z), WOOD.of("7a4a24"), bevel=.004)
    for i in range(3):                                # tape, clamps
        k.lathe([(.030, -.012), (.052, -.012), (.052, .012), (.030, .012), (.030, -.012)], (.66 + i * .002, 1.44 - i * .115, z + .004), PLASTIC.of(["1b1b1c", "b8b0a0", "2f6ab0"][i]), (90, 0, 0), 22)
    k.tube([(.78, 1.50, z), (.84, 1.46, z), (.85, 1.38, z), (.80, 1.33, z), (.74, 1.36, z), (.74, 1.45, z), (.79, 1.49, z), (.83, 1.42, z)], .007, PLASTIC.of("e0701c"), 6)
    y = .921
    # The vise.
    k.push((-.62, y, .20), (0, 0, 0))
    k.box((.13, .035, .14), (0, .018, 0), PAINT.of("2f5a8a"), bevel=.008)
    k.box((.11, .09, .07), (0, .08, -.02), PAINT.of("2f5a8a"), bevel=.010)
    k.box((.11, .09, .045), (0, .08, .085), PAINT.of("2f5a8a"), bevel=.010)
    for s in (-.016, .062):
        k.box((.115, .028, .010), (0, .113, s + .012), STEEL, bevel=.001)
    k.cyl(.013, .18, (0, .065, .10), CHROME, (90, 0, 0), sides=12)
    k.tube([(-.08, .065, .19), (.08, .065, .19)], .006, CHROME, 8)
    k.pop()
    # A toolbox, a drill, cans, rags, screws.
    k.push((.55, y, -.08), (0, -8, 0))
    k.box((.42, .15, .20), (0, .075, 0), PAINT.of("a5161b"), bevel=.006)
    k.cut([(-.10, 0), (.10, 0), (.06, .06), (-.06, .06)], .42, (0, .152, 0), PAINT.of("a5161b"), (0, 90, 0), .004)
    k.tube([(-.09, .205, 0), (-.08, .24, 0), (.08, .24, 0), (.09, .205, 0)], .008, BLACK, 8)
    for s in (-1, 1):
        k.box((.03, .045, .008), (s * .13, .14, .102), CHROME, bevel=.002, fine=2)
    k.pop()
    k.push((-.10, y, .08), (0, 35 + n * 20, 0))       # drill lying on its side
    k.cyl(.030, .15, (0, .032, 0), PLASTIC.of(["e0b020", "2f6a6a", "b3261e", "e0701c", "e0b020"][n]), (90, 0, 0), sides=16)
    k.lathe([(.024, 0), (.024, .02), (.012, .045), (0, .045)], (0, .032, .075), BLACK, (90, 0, 0), 14)
    k.cyl(.003, .07, (0, .032, .14), CHROME, (90, 0, 0), sides=6)
    k.box((.13, .036, .036), (.08, .030, -.03), PLASTIC.of("1b1d1f"), (0, 10, 0), bevel=.010)
    k.box((.05, .05, .09), (.155, .030, -.02), PLASTIC.of("1b1d1f"), (0, 10, 0), bevel=.008)
    k.pop()
    goods.can(k, "spray_red" if n % 2 else "spray_black", (.20, y, -.22))
    goods.carton(k, "screws", (.32, y, -.16), 12)
    goods.jug(k, "oil_can", (-.35, y, -.22), 15) if "oil_can" in goods.JUGS else None
    k.soft((.18, .035, .14), (.10, y + .015, .20), FABRIC.of("a63c3a"), (0, 24, 0), puff=.3, round_=.5, rough=.014, n=6)
    for i in range(10):
        k.cyl(.004, .014, (.30 + k.r.uniform(-.06, .06), y + .004, .12 + k.r.uniform(-.06, .06)), CHROME, (90, k.r.uniform(0, 360), 0), sides=6, bevel=0, fine=1)
    shelves.box_card(k, (.40, .28, .34), (-.45, .212, 0), n, 5)
    shelves.pail(k, (.05, .212, .02))
    if n in (0, 3):
        k.push((.50, .212, 0))
        street.jerrycan(k, 0)
        k.pop()
    k.tube([(-.55, 1.62, -.30), (-.55, 1.62, -.10), (.55, 1.62, -.10), (.55, 1.62, -.30)], .010, DARK, 6)
    k.box((1.1, .05, .12), (0, 1.60, -.10), WHITE, bevel=.012)
    k.cyl(.014, 1.0, (0, 1.572, -.10), glow("e8f0ff", 1.8), (0, 0, 90), sides=10)


@model("furniture", "forklift", 3)
def forklift(k, n):
    c = PAINT.of(["d8701c", "e0b020", "2f6a4a"][n])
    # The body.
    k.cut([(-1.05, .28), (.38, .22), (.40, .52), (.20, .58), (.10, .50), (-.28, .50), (-.32, .92), (-.95, .96), (-1.08, .80)], .98, (0, 0, 0), c, (0, -90, 0), .03)
    k.cut([(-1.12, .24), (-.80, .24), (-.80, .90), (-1.04, .90), (-1.12, .74)], 1.06, (0, 0, 0), CAST.of("3a3d40"), (0, -90, 0), .04)     # counterweight
    k.box((.98, .02, .40), (0, .505, -.10), PLATE, bevel=0)
    k.pane(.26, .13, (0, .60, -1.122), "sticker_3", (0, 180, 0), fine=2)
    for z, r_, w in ((.33, .30, .22), (-.78, .24, .17)):
        for s in (-1, 1):
            shelves.tire(k, (s * (.46 if z > 0 else .43), r_, z), r_, w, (0, 0, 90), rim=None)
    # Seat, wheel, levers.
    k.soft((.46, .12, .44), (0, .98, -.52), VINYL.of("1b1d1f"), puff=.15, round_=.4, n=6)
    k.soft((.44, .46, .11), (0, 1.24, -.76), VINYL.of("1b1d1f"), (-10, 0, 0), puff=.15, round_=.4, n=6)
    k.cut([(.18, .50), (.36, .52), (.30, 1.04), (.20, 1.06)], .70, (0, 0, 0), PLASTIC.of("26282b"), (0, -90, 0), .012)
    k.tube([(0, 1.02, .20), (0, 1.14, .04)], .020, BLACK, 10)
    k.push((0, 1.15, .02), (42, 0, 0))
    k.tube([(math.sin(i * math.tau / 24) * .165, 0, math.cos(i * math.tau / 24) * .165) for i in range(24)], .013, BLACK, 8, close=True)
    for a in (0, 120, 240):
        k.tube([(0, 0, 0), (math.sin(math.radians(a)) * .16, 0, math.cos(math.radians(a)) * .16)], .009, BLACK, 6)
    k.ball(.022, (.12, .025, .11), BLACK, 10)
    k.pop()
    for i in range(3):
        x = .22 + i * .05
        k.tube([(x, 1.03, .24), (x, 1.17, .20)], .005, CHROME, 6)
        k.ball(.014, (x, 1.18, .197), BLACK, 8)
    # Overhead guard.
    for s in (-1, 1):
        k.tube([(s * .45, .52, .30), (s * .45, 1.30, .20), (s * .45, 2.02, .02), (s * .45, 2.06, -.06), (s * .45, 2.06, -.82), (s * .45, 1.98, -.88), (s * .46, .90, -.92)], .028, DARK, 8)
    for i in range(6):
        k.box((.90, .022, .035), (0, 2.06, -.10 - i * .14), DARK, bevel=.004)
    # Mast, chains, carriage, forks.
    for s in (-1, 1):
        k.box((.075, 1.98, .10), (s * .34, 1.09, .56), CAST.of("3a3d40"), bevel=.006)
        k.box((.05, 1.90, .07), (s * .27, 1.10, .585), STEEL.of("6a6d70"), bevel=.004)
        k.cyl(.030, 1.5, (s * .17, .92, .55), CHROME, sides=14)
        k.box((.022, 1.6, .006), (s * .10, 1.10, .60), CAST, bevel=0)
        k.tube([(s * .34, .60, .50), (s * .40, .56, .36)], .025, CHROME, 8)
    for y in (.16, 1.02, 2.04):
        k.box((.74, .09, .05), (0, y, .53), CAST.of("3a3d40"), bevel=.006)
    for y in (.18, .56):
        k.box((.92, .10, .045), (0, y, .655), CAST.of("2a2c2e"), bevel=.006)
    for s in (-1, 1):
        k.box((.05, .48, .045), (s * .38, .37, .655), CAST.of("2a2c2e"), bevel=.006)
        k.box((.11, .56, .040), (s * .27, .34, .70), STEEL.of("55585a"), bevel=.006)
        k.cut([(0, .055), (0, .105), (.10, .100), (.86, .072), (.86, .060)], .11, (s * .27, 0, .69), STEEL.of("55585a"), (0, -90, 0), .003)
    for i in range(5):                                # load backrest
        k.box((.022, .62, .022), (-.36 + i * .18, .92, .655), DARK, bevel=.003)
    k.box((.80, .03, .025), (0, 1.22, .655), DARK, bevel=.004)
    for s in (-1, 1):                                 # lights, beacon
        k.lathe([(.055, 0), (.050, .05), (.02, .07), (0, .07)], (s * .45, 1.55, .24), DARK, (-90, 0, 0), 16)
        k.cyl(.048, .006, (s * .45, 1.55, .243), glow("fff0d0", 1.4), (90, 0, 0), sides=16)
    k.cyl(.040, .07, (.32, 2.11, -.70), glow("ff9a20", 1.6), sides=14)
    k.cyl(.12, .42, (0, 1.02, -.96), PAINT.of("d8d4c8"), (0, 0, 90), sides=20)        # propane
    k.text(["TALLBOY 25", "MULE", "TALLBOY 25"][n], .066, (.501, .76, -.55), CAST, (0, 90, 0), depth=.004, fine=2)
    k.text(["TALLBOY 25", "MULE", "TALLBOY 25"][n], .066, (-.501, .76, -.55), CAST, (0, -90, 0), depth=.004, fine=2)


@model("furniture", "fish_tank", 4)
def fish_tank(k, n):
    m = [ROOMWOOD, DARK, ROOMWOOD, WHITE][n]
    k.box((1.2, .66, .43), (0, .37, 0), m, bevel=.006)
    k.box((1.14, .05, .39), (0, .025, 0), DARK)
    for s in (-1, 1):
        k.box((.57, .56, .016), (s * .29, .36, .219), m, bevel=.004)
        knob(k, (s * .04, .42, .227))
    k.box((1.2, .03, .45), (0, .705, 0), DARK, bevel=.004)
    k.box((1.17, .05, .41), (0, .745, 0), Mat("stone", ["c8a878", "3a4a6a", "8a8a84", "d8c8a0"][n]), bevel=.012)
    k.box((1.17, .49, .004), (0, .965, -.205), Mat("ceramic", "1f5a7a", glow=.6), bevel=0)
    r = k.r
    for i in range(6):
        k.soft((r.uniform(.08, .18), r.uniform(.07, .16), .12), (r.uniform(-.5, .5), .80, r.uniform(-.10, .06)), CONCRETE.of(r.choice(["6a665c", "4a5a5a", "8a7a6a"])), (0, r.uniform(0, 90), 0), puff=.2, round_=.5, rough=.02, n=4)
    for i in range(22 if k.lod < 2 else 10):
        x, z = r.uniform(-.55, .55), r.uniform(-.17, .10)
        leaf(k, (x, .76, z), r.uniform(0, 360), r.uniform(74, 90), r.uniform(.14, .36), r.uniform(.006, .016), r.choice(["3a8a3a", "5aa04a", "8a3a3a", "2f7a5a"]), stem=0)
    if n == 0:                                        # a sunken boat
        k.cut([(-.12, 0), (.10, 0), (.15, .07), (-.16, .07)], .08, (.22, .79, .03), RAW.of("6a4a2c"), (0, 12, 14), .006)
        k.tube([(.22, .84, .03), (.18, 1.02, .03)], .005, RAW.of("6a4a2c"), 6)
    elif n == 2:
        k.lathe([(.05, 0), (.045, .14), (.055, .15), (.055, .18), (.04, .18), (.04, .02)], (-.28, .77, .0), STONE.of("a8a090"), sides=8)
    for i in range(12 if n != 1 else 18):             # fish
        s = r.uniform(.035, .065) if i else .10
        c = r.choice([["e8701c", "f0c030"], ["40c0f0", "e04060"], ["e8e4d8", "e8701c"], ["c0c8d0", "f0c030"]][n])
        k.push((r.uniform(-.50, .50), r.uniform(.86, 1.14), r.uniform(-.13, .13)), (r.uniform(-8, 8), r.choice((90, -90)) + r.uniform(-30, 30), 0))
        k.lathe([(0, -s * .5), (s * .10, -s * .42), (s * .24, -.05 * s), (s * .20, s * .25), (0, s * .5)], (0, 0, 0), Mat("ceramic", c, glow=.35), (90, 0, 0), 8, squash=(.45, 1), angle=70)
        k.cut([(-s * .45, 0), (-s * .85, s * .24), (-s * .74, 0), (-s * .85, -s * .24)], .003, (0, 0, 0), Mat("ceramic", c, glow=.35), (0, -90, 0), 0)
        k.pop()
    k.box((1.18, .50, .42), (0, .97, 0), GLASS, bevel=0)
    for s in (-1, 1):
        for z in (-.215, .215):
            k.box((.014, .52, .014), (s * .59, .97, z), DARK, bevel=.002, fine=2)
    k.box((1.2, .055, .45), (0, 1.245, 0), DARK, bevel=.010)
    k.box((1.0, .008, .12), (0, 1.215, 0), glow("d0f0ff", 2.0), bevel=0)
    for i in range(16):
        k.ball(r.uniform(.003, .006), (.46 + r.uniform(-.012, .012), .80 + i * .025, -.10), Mat("ceramic", "e8f4f8", glow=.8), 6, fine=1)
    k.lathe([(0, 0), (.025, 0), (.025, .08), (0, .09)], (.40, 1.272, -.10), PLASTIC.of("e0701c"), sides=14)


@model("furniture", "guitars", 4)
def guitars(k, n):
    k.box((1.6, 1.6, .035), (0, 1.1, -.125), ROOMWOOD, bevel=.003)
    for i in range(12):
        k.box((1.6, .008, .003), (0, .36 + i * .132, -.1065), BLACK, bevel=0, fine=0)
    colors = ["b3261e", "c87a2c", "1b1b1c", "d8ceb0", "1f4e9a", "2f6a6a", "e0a030", "6a1a1c"]
    for i in range(4):
        x = -.555 + i * .37
        kind = (i + n) % 3
        k.push((x, .75, -.02), (0, 0, k.r.uniform(-1.5, 1.5)))
        if kind == 0:
            guitar(k, colors[(i * 3 + n) % 8], False)
        elif kind == 1:
            guitar(k, colors[(i * 3 + n + 1) % 8], True)
        else:
            guitar(k, "c87a2c" if i % 2 else "8a3a1c", None)
        k.pop()
        k.box((.05, .03, .06), (x, 1.44, -.08), BLACK, bevel=.006)
        k.pane(.05, .03, (x + .12, .60, -.004), "receipt", (0, 0, 8), crop=(0, .6, 1, 1), fine=2)
    for i in range(3):
        k.push((-.55 + i * .55, .315, -.03)); shelves.box_card(k, (.20, .10, .12), (0, -.0, 0), i + n, 0, tape=False); k.pop()
    k.box((1.6, .025, .20), (0, .305, -.03), ROOMWOOD, bevel=.004)


def guitar(k, c, sharp=False):
    """0.42 body around the origin, the neck up to +0.70. sharp None = acoustic."""
    def curve(pts, n=5):
        out = []
        m = len(pts)
        for i in range(m):
            p0, p1, p2, p3 = pts[i - 1], pts[i], pts[(i + 1) % m], pts[(i + 2) % m]
            for q in range(n):
                t = q / n
                out.append(tuple(.5 * (2 * p1[e] + (p2[e] - p0[e]) * t + (2 * p0[e] - 5 * p1[e] + 4 * p2[e] - p3[e]) * t * t + (3 * p1[e] - p0[e] - 3 * p2[e] + p3[e]) * t ** 3) for e in (0, 1)))
        return out
    q = 5 if k.lod == 0 else 2
    m = Mat("plastic", c)
    if sharp is None:
        o = curve([(.0, -.24), (.13, -.22), (.17, -.10), (.115, .03), (.13, .13), (.07, .20), (0, .205), (-.07, .20), (-.13, .13), (-.115, .03), (-.17, -.10), (-.13, -.22)], q)
        k.cut(o, .085, (0, 0, 0), WOOD.of("6a3a1c"), bevel=.004)
        k.cut([(a * .965, b * .97) for a, b in o], .003, (0, 0, .044), WOOD.of(c), bevel=0)
        k.cyl(.046, .002, (0, .06, .0464), BLACK, (90, 0, 0), sides=24, bevel=0)
        k.lathe([(.047, 0), (.056, 0), (.056, .001), (.047, .001)], (0, .06, .0462), PAPER.of("d8c8a0"), (90, 0, 0), 24, fine=2)
        k.box((.12, .018, .008), (0, -.10, .050), BLACK, bevel=.002)
        z = .052
    else:
        if sharp:
            o = curve([(.0, -.21), (.13, -.19), (.155, -.08), (.11, .02), (.135, .13), (.10, .18), (.055, .11), (0, .09), (-.05, .12), (-.11, .21), (-.15, .16), (-.115, .02), (-.155, -.08), (-.13, -.19)], q)
        else:
            o = curve([(.0, -.21), (.13, -.18), (.15, -.08), (.105, .02), (.12, .10), (.075, .13), (.05, .08), (-.05, .15), (-.12, .13), (-.105, .02), (-.15, -.08), (-.13, -.18)], q)
        k.cut(o, .042, (0, 0, .01), m, bevel=.007)
        k.cut(curve([(.0, -.12), (.09, -.13), (.085, -.04), (.055, .05), (-.03, .09), (-.08, .06), (-.06, -.03)], 3), .002, (0, 0, .0322), PLASTIC.of("ece6d4" if c != "d8ceb0" else "1b1b1c"), bevel=0)
        for y in (-.07, -.015, .04):
            k.box((.075, .018, .008), (0, y, .036), BLACK if sharp else CHROME, bevel=.003)
        k.box((.08, .03, .010), (0, -.115, .037), CHROME, bevel=.003)
        for x, y in ((.08, -.10), (.095, -.14)):
            k.cyl(.011, .012, (x, y, .038), PLASTIC.of("ece6d4"), (90, 0, 0), sides=12, fine=2)
        z = .044
    k.box((.050, .56, .020), (0, .36, .026), WOOD.of("a8743c"), bevel=.006)
    k.box((.050, .54, .006), (0, .37, .038), WOOD.of("26140c"), bevel=.001)
    for i in range(16):
        k.box((.050, .002, .0015), (0, .635 - .54 * (1 - 2 ** (-(i + 1) / 12)) * 1.55, .0418), CHROME, bevel=0, fine=1)
    for i in (2, 4, 6, 8, 11):
        k.cyl(.004, .0008, (0, .635 - .54 * (1 - 2 ** (-(i + .5) / 12)) * 1.55, .0414), CERAMIC, (90, 0, 0), sides=8, bevel=0, fine=1)
    k.cut([(-.028, 0), (.028, 0), (.040, .05), (.036, .14), (-.030, .15), (-.040, .05)], .015, (0, .635, .022), m if sharp is not None else WOOD.of("6a3a1c"), (-8, 0, 0), .003)
    for i in range(6):
        s = -1 if i < 3 else 1
        k.cyl(.005, .016, (s * .045, .675 + (i % 3) * .034, .012), CHROME, (0, 0, 90), sides=8, fine=2)
        x = -.018 + i * .0072
        k.tube([(x * 1.4, -.10, z), (x, .64, .044)], .0006 + .0001 * (5 - i), CHROME, 3, fine=1, least=3)


@model("furniture", "chairs_row", 4)
def chairs_row(k, n):
    m = [A, PLASTIC.of("c8701c"), A, PLASTIC.of("2f5d62")][n]
    for i in range(4):
        x = -.75 + i * .5
        if n in (0, 2):
            k.soft((.44, .075, .44), (x, .455, .01), A, puff=.12, round_=.35, n=6)
            k.soft((.44, .38, .06), (x, .68, -.225), A, (-8, 0, 0), puff=.12, round_=.35, n=6)
            k.box((.45, .02, .45), (x, .418, .01), BLACK, bevel=.006)
            for y in (.62, .72):
                k.box((.03, .16, .03), (x, .52, -.215), DARK, (-8, 0, 0), bevel=.003, fine=2)
        else:                                         # a molded shell
            num, rows = 9 if k.lod == 0 else 5, 14 if k.lod == 0 else 7
            path = [(.225, .435), (.20, .452), (.10, .440), (0, .428), (-.12, .432), (-.19, .47), (-.22, .56), (-.245, .70), (-.265, .84)]

            def shell(a, b):
                t = (b + 1) / 2 * (len(path) - 1)
                e = min(int(t), len(path) - 2)
                z, y = (path[e][q] + (path[e + 1][q] - path[e][q]) * (t - e) for q in (0, 1))
                w = .215 * (1 - .10 * max(t - 5, 0) / 3 - .06 * max(1 - t, 0))
                up = .035 * a * a
                return a * w, y + up * (1 if t < 5 else .3), z + up * (0 if t < 5 else 1.0)
            k.sheet(1, 1, shell, (x, 0, 0), m, nx=num, nz=rows, thick=.006)
    k.box((1.92, .05, .05), (0, .385, 0), STEEL.of("55585a"), bevel=.006)
    for s in (-1, 1):
        k.tube([(s * .80, .38, 0), (s * .80, .06, 0)], .022, CHROME, 10)
        k.tube([(s * .80, .02, -.25), (s * .80, .06, 0), (s * .80, .02, .25)], .018, CHROME, 8)
        for z in (-.25, .25):
            k.cyl(.022, .016, (s * .80, .008, z), RUBBER, sides=10, fine=2)
    if n in (0, 2):
        for i in range(5):
            x = -1.0 + i * .5
            k.tube([(x, .40, -.12), (x, .60, -.12), (x, .62, -.08), (x, .62, .14)], .010, CHROME, 8)
            k.box((.04, .02, .24), (x, .632, .02), BLACK, bevel=.007)
    k.push((.25 if n % 2 else -.75, .485 if n % 2 == 0 else .455, 0), (0, 14, 0))
    k.box((.21, .004, .28), (0, .004, 0), PAPER, bevel=0, prints={"t": "mag_%d" % (n * 2)})
    k.pop()
