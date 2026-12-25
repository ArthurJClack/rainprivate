"""What stands about in the street (data/props.json). In the game their front is -z; they are modeled facing +z here like everything
else and turned around by prop(), except where flip=False says otherwise."""
import math

from kit import (BAG, CARD, CAST, CERAMIC, CHROME, CONCRETE, FABRIC, FOAM, GLASS, GRIP, LEAF, LEATHER, PAINT, PAPER, PLASTIC, PLATE, RAW, RUBBER, RUST, STEEL, STONE, VINYL, WOOD, ZINC, Mat, glow)
from . import model
from . import goods, trinkets
from .shelves import box_card, drum

IRON = PAINT.of("2b332f")          # the city's green black
DARK = PAINT.of("1b1d1f")


def prop(name, count=1, flip=True):
    def deco(fn):
        @model("props", name, count)
        def made(k, n):
            if flip:
                k.push((0, 0, 0), (0, 180, 0))
            fn(k, n)
            if flip:
                k.pop()
        return fn
    return deco


def stickers(k, spots, many=2):
    names = ["sticker_%d" % i for i in range(6)] + ["tag_%d" % i for i in range(4)]
    for p, turn, size in k.r.sample(spots, min(many, len(spots))):
        s = k.r.choice(names)
        k.pane(size, size * .52, p, s, (*turn[:2], turn[2] + k.r.uniform(-14, 14)), gloss=.3, fine=2)


@prop("lamp", 5)
def lamp(k, n):
    m = [IRON, ZINC, IRON, PAINT.of("3d3a33"), ZINC][n]
    bulb = glow("ffb45a", 6.0) if n != 4 else glow("ffd9a0", 6.0)
    # A cast base with a hatch, bolted down.
    if n in (0, 2, 3):
        k.lathe([(.20, 0), (.20, .05), (.185, .07), (.175, .30), (.18, .33), (.16, .40), (.13, .55), (.115, .66), (.125, .68), (.125, .71), (.095, .74)], (0, 0, 0), m, sides=8, angle=20, edges=(1, 4, 7, 8), least=6)
        k.box((.13, .19, .012), (0, .19, .172), m, (3, 0, 0), bevel=.003, fine=2)
        k.screw((.05, .19, .180)); k.screw((-.05, .19, .180))
    else:
        k.cut(k.rounded(.36, .36, .04), .028, (0, .014, 0), m, (-90, 0, 0), .003)
        k.cyl(.115, .24, (0, .14, 0), m, sides=16, r2=.095, bevel=.004)
        for s in range(4):
            a = math.radians(45 + s * 90)
            k.bolt((math.sin(a) * .195, .03, math.cos(a) * .195), .016, STEEL)
        k.box((.09, .15, .01), (0, .60, .082), m, bevel=.003, fine=2)
    fl = 12 if n in (0, 2) else 16
    k.lathe([(.092, .70 if n in (0, 2, 3) else .25), (.060, 6.95), (.066, 6.96), (.066, 7.02), (0, 7.03)], (0, 0, 0), m, sides=fl, angle=25 if fl == 12 else 50, least=6)
    if n in (0, 2):
        k.lathe([(.085, 3.2), (.098, 3.22), (.098, 3.30), (.080, 3.33)], (0, 0, 0), m, sides=12, fine=2)
    # The arm.
    pts = [(0, 6.72, 0), (0, 6.98, .35), (0, 7.14, .85), (0, 7.17, 1.45), (0, 7.15, 1.85)] if n != 3 else [(0, 7.10, 0), (0, 7.15, .9), (0, 7.17, 1.85)]
    k.tube(pts, [.036, .036, .034, .031, .029], m, 10, least=5) if len(pts) == 5 else k.tube(pts, .032, m, 10, least=5)
    k.tube([(0, 6.35, .03), (0, 6.70, .30), (0, 7.06, .62)], .012, m, 6, fine=2)
    for y in (6.35, 6.74):
        k.cyl(.076, .05, (0, y, 0), STEEL, sides=14, fine=2)
    # Its head.
    if n in (0, 1, 3):
        rings = []
        for z, w, lo, hi in ((1.78, .05, 7.10, 7.19), (1.88, .105, 7.075, 7.225), (2.05, .155, 7.04, 7.235), (2.25, .165, 7.03, 7.215), (2.40, .13, 7.035, 7.17), (2.46, .06, 7.05, 7.12)):
            mid = (lo + hi) / 2
            rings.append([(w * math.cos(a), mid + (hi - mid) * math.sin(a) * (1 if math.sin(a) > 0 else .55), z) for a in [2 * math.pi * i / (16 if k.lod == 0 else 8) for i in range(16 if k.lod == 0 else 8)]])
        k.loft(rings, m, angle=60)
        k.soft((.25, .075, .40), (0, 7.03, 2.18), bulb, puff=.2, round_=.5, n=6 if k.lod == 0 else 3)
        k.cyl(.030, .055, (0, 7.255, 2.02), PLASTIC.of("26282b"), sides=10, fine=2)
        k.ball(.029, (0, 7.283, 2.02), PLASTIC.of("8a8f92"), 10, fine=1, half=True)
    elif n == 2:                                      # a bell with a globe
        k.tube([(0, 7.15, 1.84), (0, 7.24, 2.02), (0, 7.24, 2.10)], .028, m, 8)
        k.lathe([(.205, 7.03), (.215, 7.04), (.20, 7.06), (.13, 7.14), (.055, 7.18), (.05, 7.24), (.02, 7.27), (0, 7.30)], (0, 0, 2.10), m, sides=20, edges=(0, 1))
        k.lathe([(0, 6.90), (.075, 6.92), (.14, 6.98), (.165, 7.04)], (0, 0, 2.10), bulb, sides=18, angle=80)
    else:                                             # new flat LED one
        k.box((.30, .055, .66), (0, 7.12, 2.12), m, bevel=.012, taper=(.1, .06))
        for i in range(9):
            k.box((.26, .03, .006), (0, 7.155, 1.88 + i * .06), m, bevel=0, fine=1)
        for i in range(3):
            k.box((.22, .008, .14), (0, 7.09, 1.94 + i * .18), glow("fff0d8", 6.0), bevel=0)
    # What a pole collects.
    k.pane(.10, .055, (0, 1.95, .0885), "sticker_4", (-.5, 0, 0), fine=1) if n != 2 else None
    k.box((.075, .115, .004), (0, 2.6, .082), PAINT.of("c9b13a"), bevel=0, fine=1)
    if n in (0, 3):
        k.pane(.15, .20, (0, 1.50, .091), ["flyer_cat", "flyer_room"][n % 2], (-.5, 0, 4), fine=2)
        for s in (-1, 1):
            k.box((.05, .015, .001), (s * .06, 1.60, .0912), PAPER.of("d9cfa8"), (0, 0, s * 30), bevel=0, fine=1)


@prop("bench", 5)
def bench(k, n):
    wood = [WOOD.of("8a5a30"), RAW.of("9a8a70"), WOOD.of("5a3018"), WOOD.of("a06a38"), None][n]
    leg = [IRON, DARK, IRON, ZINC, IRON][n]
    if wood is not None:
        for i, z in enumerate((.20, .072, -.056, -.184)):       # seat, front to back
            k.box((1.8, .042, .112), (0, .452 - .008 * abs(i - 1.5) + (0 if i else -.006), z), wood.shade(k.r.uniform(.85, 1.1)), (0, 0, 0), bevel=.007)
        for y, z in ((.60, -.262), (.745, -.292), (.89, -.322)):
            k.box((1.8, .112, .038), (0, y, z), wood.shade(k.r.uniform(.85, 1.1)), (-11.5, 0, 0), bevel=.007)
        for x in (-.75, 0, .75) if n != 3 else (-.75, .75):
            for z in (.20, .072, -.056, -.184):
                k.bolt((x, .474, z), .008, STEEL)
    else:                                             # steel straps, painted
        for i in range(13):
            k.tube([(-.88 + i * .1467, .40, .245), (-.88 + i * .1467, .45, .235), (-.88 + i * .1467, .455, -.16), (-.88 + i * .1467, .50, -.235), (-.88 + i * .1467, .95, -.335)], .024, IRON, 6, flat=.22, least=4)
        for y, z in ((.44, .24), (.92, -.33)):
            k.tube([(-.9, y, z), (.9, y, z)], .018, IRON, 8)
    for x in (-.75, .75) if n != 3 else (-.78, .78):
        if n in (0, 2, 4):                            # cast ends with a scrolled arm
            k.cut([(.255, 0), (.265, .02), (.21, .05), (.205, .30), (.23, .41), (-.17, .41), (-.235, .52), (-.345, .97), (-.375, .97), (-.275, .50), (-.215, .30), (-.255, .05), (-.31, .02), (-.30, 0), (-.20, 0), (-.165, .06), (-.13, .26), (-.05, .34), (.07, .34), (.14, .26), (.165, .06), (.19, 0)],
                  .05, (x, 0, 0), leg, (0, -90, 0), .004, holes=False)
            k.tube([(x, .43, .20), (x, .62, .215), (x, .66, .17), (x, .655, -.10), (x, .70, -.27)], [.016, .018, .024, .022, .016], leg, 8, fine=2)
        else:                                         # square tube
            for a, b in (((x, 0, .20), (x, .43, .20)), ((x, 0, -.20), (x, .43, -.20)), ((x, .415, .23), (x, .415, -.23)), ((x, .40, -.22), (x, .95, -.35))):
                k.tube([a, b], .026, leg, 4)
            for z in (.2, -.2):
                k.cut(k.rounded(.09, .09, .01), .008, (x, .004, z), leg, (-90, 0, 0))
    if n in (1, 4):                                   # so that nobody lies down
        for x in (-.3, .3):
            k.tube(k.arc(.13, 0, 180, 8, "zy", (x, .47, .02)), .013, leg, 8, fine=0)
    if n in (0, 3):
        k.box((.14, .05, .003), (0, .745, -.270), STEEL.of("b89a5a"), (-11.5, 0, 0), bevel=0, fine=1)
    stickers(k, [((.3, .89, -.300), (-11.5, 0, 0), .10), ((-.5, .60, -.240), (-11.5, 0, 0), .09), ((.62, .745, -.270), (-11.5, 0, 0), .08)], n % 3)


@prop("hydrant", 4)
def hydrant(k, n):
    c, cap = [("a0201a", "c8c6bc"), ("c9a01c", "2b5a8a"), ("a0201a", "a0201a"), ("b8bcb8", "8e1c18")][n]
    m, m2 = PAINT.of(c), PAINT.of(cap)
    k.lathe([(.150, 0), (.150, .035), (.105, .04), (.105, .075), (.150, .08), (.150, .115), (.098, .13), (.093, .50), (.105, .55), (.135, .565), (.135, .60), (.128, .61), (.122, .68), (.098, .735), (.055, .765), (.030, .770), (.030, .775), (0, .775)], (0, 0, 0), m, sides=24, edges=(0, 5, 9, 10, 11), least=8)
    for i in range(8):
        a = math.radians(i * 45 + 22)
        k.bolt((math.sin(a) * .128, .115, math.cos(a) * .128), .010, RUST)
        k.bolt((math.sin(a) * .121, .598, math.cos(a) * .121), .007, RUST)
    k.cyl(.021, .05, (0, .79, 0), m2, sides=5, bevel=.003)
    for turn, r, long in ((0, .068, .165), (90, .047, .205), (-90, .047, .205)):    # the big mouth and the two small ones
        k.push((0, .47, 0), (0, turn, 0))
        k.lathe([(r * 1.05, .06), (r * 1.05, long - .055), (r * 1.3, long - .05), (r * 1.3, long - .012), (r * 1.05, long), (r * .4, long + .008), (0, long + .008)], (0, 0, 0), m2, (90, 0, 0), sides=18, edges=(1, 2, 3), least=7)
        k.cyl(r * .30, .028, (0, 0, long + .018), m2, (90, 0, 0), sides=5, bevel=.002)
        for i in range(6):
            k.push((0, 0, long - .03), (0, 0, i * 60))
            k.box((.010, r * .10, .034), (0, r * 1.32, 0), m2, bevel=.002, fine=1)
            k.pop()
        k.pop()
    for s in (-1, 1):                                 # little chains
        k.tube([(s * .10, .40, .06), (s * .13, .355, .075), (s * .17, .385, .055), (s * .19, .43, .035)], .004, STEEL, 5, fine=1)
    if n == 1:
        k.lathe([(.0965, .28), (.0955, .36)], (0, 0, 0), PAINT.of("e8e6dc"), sides=24, fine=2)


@prop("bin", 6)
def bin_(k, n):
    m = [IRON, DARK, PAINT.of("1f5a4a"), CONCRETE.of("b0a898"), IRON, PAINT.of("2a5a9a")][n]
    lid = IRON if n != 5 else PAINT.of("2a5a9a")
    if n in (0, 4):                                   # iron slats around a liner
        for i in range(24 if k.lod == 0 else 16):
            a = 2 * math.pi * i / (24 if k.lod == 0 else 16)
            s, c = math.sin(a), math.cos(a)
            k.tube([(s * .235, .04, c * .235), (s * .245, .45, c * .245), (s * .265, .78, c * .265), (s * .29, .88, c * .29)], .017, m, 4 if k.lod else 6, flat=.35, caps=False)
        for y, r in ((.05, .245), (.42, .252), (.84, .285)):
            k.lathe([(r, y), (r + .008, y + .004), (r + .008, y + .036), (r, y + .04)], (0, 0, 0), m, sides=28)
        k.cyl(.225, .80, (0, .44, 0), PLASTIC.of("26282b"), sides=20, r2=.235, bevel=0, least=8)
    elif n in (1, 2, 5):                              # sheet steel
        k.lathe([(.25, .03), (.262, .035), (.262, .10), (.255, .11), (.262, .84), (.275, .86), (.275, .89), (.25, .90)], (0, 0, 0), m, sides=28, edges=(1, 5, 6), least=10)
        k.pane(.24, .11, (0, .55, .2595), "waste", fine=2) if n != 5 else k.pane(.20, .12, (0, .55, .2595), "relief", fine=2)
        for i in range(12):
            k.push((0, 0, 0), (0, 40 + i * 25, 0))
            k.box((.012, .60, .005), (0, .48, .261), m.shade(.6), bevel=0, fine=1)
            k.pop()
    else:                                             # washed concrete, square
        k.box((.52, .86, .52), (0, .43, 0), m, bevel=.02)
        k.box((.40, .10, .40), (0, .87, 0), DARK, bevel=.005)
        k.pane(.26, .12, (0, .55, .2612), "waste", fine=2)
    # Bag pulled over the rim, the lid, what sticks out.
    k.lathe([(.285, .80), (.292, .86), (.285, .905), (.255, .91), (.23, .86)], (0, 0, 0), BAG.of("17181a"), sides=22, angle=80) if n != 3 else None
    if n in (0, 1, 4):
        k.lathe([(.30, .93), (.305, .95), (.25, 1.005), (.165, 1.025), (.160, 1.02), (.235, .95), (.235, .93)], (0, 0, 0), lid, sides=26, edges=(0, 1))
        for i in range(3):
            a = math.radians(i * 120)
            k.box((.02, .05, .02), (math.sin(a) * .265, .92, math.cos(a) * .265), lid, bevel=0, fine=2)
    elif n in (2, 5):
        k.lathe([(.28, .90), (.29, .92), (.285, .96), (.22, 1.06), (.12, 1.10), (0, 1.11)], (0, 0, 0), lid, sides=26, edges=(0, 1))
        k.box((.30, .13, .05), (0, .985, .235), DARK, (-28, 0, 0), bevel=.01)
        k.pane(.17, .06, (0, 1.075, .155), "waste", (-55, 0, 0), crop=(0, .2, 1, .8), fine=1)
    if n in (0, 3, 4):
        k.soft((.30, .12, .30), (0, .90, 0), PAPER.of("b8b0a0"), puff=.2, rough=.03, n=5)
        with k.push((.06, .94, .05), (20, 30, 24)):
            goods.can(k, "soda_cola", (0, 0, 0))
        with k.push((-.08, .93, .02), (0, 0, -30)):
            k.lathe([(0, .004), (.028, .004), (.029, 0), (.041, .110), (.038, .110), (.027, .01), (0, .01)], (0, 0, 0), PAPER.of("f1ead9"), sides=16, fine=2)
    stickers(k, [((.10, .70, .262), (0, 20, 0), .09)], 1 if n in (1, 2) else 0)


@prop("newsbox", 6)
def newsbox(k, n):
    c = ["c9a01c", "1f4e9a", "a5161b", "e4e2da", "1f6a4a", "d9681f"][n]
    m = PAINT.of(c)
    k.box((.40, .035, .36), (0, .0175, 0), DARK, bevel=.004)
    k.box((.09, .33, .09), (0, .19, 0), DARK, bevel=.004)
    k.box((.50, .035, .42), (0, .36, 0), m, bevel=.006)
    k.cut([(-.21, .37), (-.21, 1.10), (.05, 1.10), (.21, .98), (.21, .37)], .50, (0, 0, 0), m, (0, -90, 0), .010)
    k.box((.42, .52, .012), (0, .70, .212), m, bevel=.005)
    k.box((.36, .36, .006), (0, .76, .2175), DARK, bevel=0)
    paper = "news_%d" % (n % 4) if n not in (3, 5) else None
    if paper:
        k.pane(.33, .335, (0, .76, .2212), paper, crop=(0, .30, 1, 1))
    else:
        k.pane(.33, .335, (0, .76, .2212), "weekly", crop=(.05, 0, .95, 1))
    k.box((.35, .35, .003), (0, .76, .2255), GLASS, bevel=0, fine=2)
    k.tube([(-.14, .535, .215), (-.14, .535, .25), (.14, .535, .25), (.14, .535, .215)], .009, CHROME, 8)
    k.push((0, 1.045, .125), (-53, 0, 0))
    k.pane(.40, .10, (0, .0, .008), "newsbox" if n not in (3, 5) else "weekly", crop=(0, .62, 1, 1))
    k.pop()
    if n not in (3, 5):                               # coins go in here; the weeklies are free
        k.box((.13, .15, .05), (.14, 1.13, -.06), DARK, bevel=.006)
        k.box((.05, .003, .012), (.14, 1.17, -.034), STEEL, bevel=0, fine=1)
        k.cyl(.012, .01, (.17, 1.12, -.033), CHROME, (90, 0, 0), sides=10, fine=1)
        k.pane(.05, .03, (.13, 1.09, -.0345), "sticker_1", fine=1)
    stickers(k, [((.2512, .75, 0), (0, 90, 0), .16), ((-.2512, .62, .05), (0, -90, 0), .18), ((-.2512, .85, -.05), (0, -90, 0), .10), ((.2512, .52, .06), (0, 90, 0), .10)], 1 + n % 3)
    k.tube([(-.02, .06, -.05), (-.10, .03, -.12), (-.16, .05, -.19)], .006, STEEL, 6, fine=1)


@prop("dumpster", 5)
def dumpster(k, n):
    c = ["1f4a34", "1f3f6e", "5a3a22", "2b2d2f", "1f4a34"][n]
    m = PAINT.of(c)
    # Slopes in at the front, ribs, pockets for the forks, lids, wheels.
    prof = [(-.52, .14), (-.55, 1.24), (.40, 1.24), (.55, .98), (.46, .14)]
    k.cut([(z, y) for z, y in prof], .03, (-.935, 0, 0), m, (0, -90, 0), .003)
    k.cut([(z, y) for z, y in prof], .03, (.935, 0, 0), m, (0, -90, 0), .003)
    k.box((1.88, 1.10, .02), (0, .69, -.535), m, (1.6, 0, 0))
    k.box((1.88, .845, .02), (0, .56, .505), m, (6.1, 0, 0))
    k.box((1.88, .30, .02), (0, 1.11, .475), m, (-30, 0, 0))
    k.box((1.88, .02, 1.0), (0, .145, -.03), m)
    for x in (-.62, -.21, .21, .62):
        k.box((.055, .80, .045), (x, .56, .525), m, (6.1, 0, 0), bevel=.004)
        k.box((.055, 1.0, .045), (x, .70, -.553), m, (1.6, 0, 0), bevel=.004, fine=2)
    k.tube([(-.95, 1.245, -.55), (-.95, 1.245, .40), (-.95, .985, .555), (.95, .985, .555), (.95, 1.245, .40), (.95, 1.245, -.55)], .026, m, 6, close=True)
    for s in (-1, 1):
        k.box((.10, .14, .62), (s * 1.0, .80, 0), m, bevel=.006)
        k.box((.102, .09, .56), (s * 1.0, .80, .035), DARK, bevel=0)
        for z in (-.42, .36):
            k.cyl(.075, .05, (s * .80, .075, z), RUBBER, (0, 0, 90), sides=14)
            k.box((.075, .06, .10), (s * .80, .135, z), STEEL, bevel=.003, fine=2)
    lid = PLASTIC.of("17181a")
    for i, s in enumerate((-1, 1)):                   # one may be thrown open
        open_ = (n == 1 and i == 1) or n == 4
        k.push((s * .475, 1.265, -.55), (-104 if open_ else (0 if not (n == 3 and i == 0) else -8), 0, 0))
        k.box((.93, .022, .97), (0, .012, .485), lid, bevel=.006)
        for x in (-.30, 0, .30):
            k.box((.05, .020, .86), (x, .030, .485), lid, bevel=.005, fine=2)
        k.box((.90, .20, .018), (0, -.075, 1.03), lid, (30, 0, 0), bevel=.004)
        k.pop()
    k.tube([(-.94, 1.27, -.565), (.94, 1.27, -.565)], .012, STEEL, 6)
    r = k.r
    if n in (1, 3, 4):
        for i in range(7 if n == 4 else 4):
            x = r.uniform(-.7, .7) if n == 4 else r.uniform(.1, .75)
            k.soft((.46, .36, .42), (x, 1.10 + r.uniform(0, .16), r.uniform(-.28, .22)), BAG.of(r.choice(["121315", "e6e4da", "121315"])), (r.uniform(-15, 15), r.uniform(0, 180), 0), puff=.3, rough=.04, n=7)
        box_card(k, (.42, .30, .30), (-.1 if n == 4 else .45, 1.18, -.02), 0, 24)
    k.pane(.35, .16, (0, .72, .548), "waste", (6.1, 0, 0))
    k.pane(.30, .15, (-.9515, .52, -.25), "tag_%d" % (n % 4), (0, -90, 5), fine=2)
    k.pane(.85, .42, (.35, .62, -.578), "tag_%d" % ((n + 1) % 4), (0, 180, 0), fine=2)
    k.pane(.26, .15, (.55, .95, .554), "sticker_%d" % n, (2, 0, 0), fine=2)


@prop("meter", 4)
def meter(k, n):
    pole = ZINC if n != 2 else IRON
    k.cyl(.036, 1.10, (0, .55, 0), pole, sides=14, bevel=0)
    k.lathe([(.075, 0), (.075, .015), (.045, .03), (.040, .07)], (0, 0, 0), pole, sides=16)
    m = [PAINT.of("4a4f52"), PAINT.of("2a3a4a"), STEEL, PAINT.of("4a4f52")][n]
    heads = (0,) if n != 3 else (-.095, .095)
    if n == 3:
        k.box((.26, .04, .06), (0, 1.09, 0), pole, bevel=.004)
    for x in heads:
        k.push((x, 0, 0))
        k.lathe([(.042, 1.07), (.062, 1.09), (.066, 1.12)], (0, 0, 0), m, sides=16)
        k.cut([(-.066, 1.11), (-.066, 1.32), (-.062, 1.35), (-.045, 1.385), (0, 1.40), (.045, 1.385), (.062, 1.35), (.066, 1.32), (.066, 1.11)], .115, (0, 0, 0), m, (0, 0, 0), .012)
        k.box((.095, .062, .006), (0, 1.335, .0575), DARK, bevel=.002)
        k.pane(.08, .05, (0, 1.335, .0612), "meter_lcd", shine=.8)
        k.box((.095, .062, .006), (0, 1.335, -.0575), DARK, bevel=.002, fine=2)
        k.box((.05, .028, .010), (-.012, 1.255, .058), STEEL, bevel=.002, fine=2)
        k.box((.003, .020, .002), (-.012, 1.255, .0638), PAINT.of("050505"), bevel=0, fine=1)
        k.box((.05, .006, .012), (-.012, 1.215, .058), DARK, bevel=.001, fine=1)
        k.cyl(.011, .010, (.038, 1.245, .062), Mat("plastic", ["2f8a4a", "b3261e"][n % 2]), (90, 0, 0), sides=10, fine=1)
        k.pane(.075, .04, (0, 1.165, .0582), "sticker_3", fine=1)
        k.cyl(.013, .012, (.0, 1.155, -.060), CHROME, (90, 0, 0), sides=12, fine=1)
        k.pop()


@prop("mailbox", 4)
def mailbox(k, n):
    m = PAINT.of(["1f4a44", "1f4a44", "2a5a6a", "6a2a22"][n])
    for s in (-1, 1):
        k.cut([(-.25, 0), (-.25, .21), (.25, .21), (.25, 0), (.19, 0), (.15, .10), (-.15, .10), (-.19, 0)], .05, (s * .225, 0, 0), m, (0, 90, 0), .003)
        k.bolt((s * .225, .004, .22), .008); k.bolt((s * .225, .004, -.22), .008)
    out = [(-.30, .20), (-.30, .95)] + [(.30 * math.cos(math.radians(a)), .95 + .29 * math.sin(math.radians(a))) for a in range(170, 5, -15 if k.lod == 0 else -30)] + [(.30, .95), (.30, .20)]
    k.cut(out, .56, (0, 0, 0), m, (0, 90, 0), .008)
    for s in (-1, 1):                                 # the seam of its sides
        k.cut([(z * .94, .23 + (y - .20) * .955) for z, y in out], .008, (s * .281, 0, 0), m, (0, 90, 0), .003, fine=2)
    k.push((0, 1.045, .275), (-26, 0, 0))             # the flap
    k.box((.44, .17, .012), (0, 0, .012), m, bevel=.005)
    k.box((.38, .012, .035), (0, -.075, .03), m, bevel=.004)
    k.pop()
    k.pane(.40, .20, (0, .74, .3015), "mail")
    k.pane(.16, .21, (.0, .44, .3015), "hours", fine=2)
    k.box((.22, .30, .006), (0, .43, .3005), m, bevel=.002, fine=2)
    k.cyl(.012, .010, (.16, .55, .303), CHROME, (90, 0, 0), sides=10, fine=1)
    for i in range(10):
        a = math.radians(10 + i * 18)
        for s in (-1, 1):
            k.screw((s * .286, .95 + .265 * math.sin(a), .27 * math.cos(a)), .005, m, (0, 0, -90 * s), fine=1)
    stickers(k, [((.2865, .60, .05), (0, 90, 0), .22), ((-.2865, .72, -.06), (0, -90, 0), .30), ((-.2865, .42, .10), (0, -90, 0), .12), ((.2865, .88, -.08), (0, 90, 0), .14)], n)


def post(k, h, m=ZINC, z=0.0):
    """A square sign post full of holes."""
    k.box((.048, h, .048), (0, h / 2, z), m, bevel=.003)
    for i in range(int(h / .05)):
        k.box((.012, .012, .0492), (0, .05 + i * .05, z), DARK, bevel=0, fine=1)
        if i % 2:
            k.box((.0492, .012, .012), (0, .05 + i * .05, z), DARK, bevel=0, fine=1)
    k.box((.062, .22, .062), (0, .11, z), m, bevel=.003)


@prop("stop", 6)
def stop(k, n):
    post(k, 2.68, ZINC if n != 3 else RAW.of("8a7a60"))
    z = .030
    o = [(.38 * math.cos(math.radians(22.5 + i * 45)) , .38 * math.sin(math.radians(22.5 + i * 45))) for i in range(8)]
    k.cut(o, .004, (0, 2.30, z), STEEL, (0, 0, 0))
    k.pane(.70, .70, (0, 2.30, z + .0028), "stop", crop=(.0, .0, 1, 1), gloss=.6) if False else k.cut([(x * .995, y * .995) for x, y in o], .0012, (0, 2.30, z + .0028), PAPER.of((1, 1, 1), wear=.6), name="stop")
    for y in (2.10, 2.50):
        k.bolt((0, y, z + .004), .009, STEEL, (90, 0, 0))
    if n == 1:
        k.pane(.30, .30, (.05, 2.20, z + .0045), "tag_1", (0, 0, 8), crop=(0, 0, 1, 1), tint=(.9, .9, .9), fine=2)
    elif n == 2:
        k.pane(.13, .07, (-.18, 2.14, z + .0045), "sticker_2", (0, 0, -9), fine=2)
        k.pane(.11, .06, (.17, 2.12, z + .0045), "sticker_5", (0, 0, 14), fine=2)
    elif n == 4:                                      # somebody practiced on it
        for i in range(5):
            p = (k.r.uniform(-.24, .24), 2.3 + k.r.uniform(-.24, .24), z + .0036)
            k.lathe([(.022, 0), (.010, .002), (.007, -.002), (0, -.003)], p, RUST.of("8a5a3a"), (90, 0, 0), sides=10, fine=2)
    elif n == 5:
        k.pane(.46, .155, (0, 1.80, z + .001), "oneway", gloss=.5, both=True)
    if n in (0, 5, 2):                                # street names on top
        for i, s in enumerate(("street_alder", "street_pier")):
            k.push((0, 2.74 + i * .165, 0), (0, 90 * i, 0))
            k.box((.76, .15, .003), (0, 0, 0), STEEL, bevel=0)
            k.pane(.76, .15, (0, 0, .0022), s, gloss=.5)
            k.pane(.76, .15, (0, 0, -.0022), s, (0, 180, 0), gloss=.5)
            k.pop()
        k.box((.05, .05, .05), (0, 2.83, 0), STEEL, bevel=.004, fine=2)


@prop("cone", 4)
def cone(k, n):
    o = PLASTIC.of(["e2541a", "e2541a", "d8481a", "b8d41c"][n])
    k.cut(k.rounded(.36, .36, .04), .03, (0, .015, 0), RUBBER.of("1b1b1c") if n != 1 else o, (-90, 0, 0), .004)
    white = PLASTIC.of("e8e8e2")
    def r(y):
        return .125 - (y - .03) * .155
    ys = [.03, .20, .30, .42, .50, .56, .65] if n != 2 else [.03, .33, .47, .48, .49, .56, .65]
    for i in range(6):
        k.lathe([(r(ys[i]), ys[i]), (r(ys[i + 1]), ys[i + 1])], (0, 0, 0), white if i in ((1, 3) if n != 2 else (1,)) else o, sides=24, angle=60)
    k.lathe([(r(.65), .65), (.024, .658), (.018, .655), (.018, .60)], (0, 0, 0), o, sides=16)
    k.lathe([(.150, .03), (.135, .034), (.125, .05)], (0, 0, 0), o, sides=24, fine=2)
    if n == 1:
        k.pane(.10, .05, (0, .12, .117), "tag_2", (-8.8, 0, 0), fine=1)


@prop("barrier", 4)
def barrier(k, n):
    wood = [PLASTIC.of("e8e8e2"), PAINT.of("e8e4d8"), PLASTIC.of("e2541a"), PAINT.of("e8e4d8")][n]
    legs = [RAW.of("b59a74"), RAW.of("b59a74"), ZINC, RAW.of("b59a74")][n]
    for x in (-.75, .75):
        for s in (-1, 1):
            k.box((.09, 1.10, .04), (x, .53, s * .15), legs, (s * -15.5, 0, 0), bevel=.003)
        k.box((.022, .025, .24), (x, .25, 0), STEEL, fine=2)
        k.bolt((x, 1.0, .055), .009, turn=(90, 0, 0))
    boards = (.95, .62) if n != 1 else (.95,)
    for b, y in enumerate(boards):
        k.box((1.8, .20, .022), (0, y, .055 + (.95 - y) * .27), wood, (-15.5, 0, 0) if False else (0, 0, 0), bevel=.003)
        for i in range(6):                            # the slanted bars
            x = -.80 + i * .30
            k.cut([(x, -.10), (x + .15, -.10), (x + .25, .10), (x + .10, .10)], .0012, (0, y, .0665 + (.95 - y) * .27), PAINT.of("d8481a", wear=.3))
            k.cut([(x, -.10), (x + .15, -.10), (x + .25, .10), (x + .10, .10)], .0012, (0, y, .0435 + (.95 - y) * .27), PAINT.of("d8481a", wear=.3), fine=2)
    if n in (0, 2):
        for x in (-.75,) if n == 0 else (-.75, .75):
            k.box((.12, .035, .08), (x, 1.075, .05), PLASTIC.of("d9a01c"), bevel=.005)
            k.box((.13, .15, .07), (x, 1.12 - .03, .05), PLASTIC.of("d9a01c"), bevel=.01, fine=0) if False else None
            k.cyl(.058, .055, (x, 1.15, .05), glow("ffa020", 3.0), (90, 0, 0), sides=18, bevel=.012)
            k.cyl(.064, .035, (x, 1.15, .05), PLASTIC.of("2a2b2d"), (90, 0, 0), sides=18)
    if n == 1:
        k.box((.62, .45, .01), (0, .66, .06), STEEL, fine=0)
        k.pane(.60, .43, (0, .66, .0662), "slip" if False else "danger", gloss=.5)
    if n == 3:
        k.pane(.55, .206, (0, .62, .1575), "detour", gloss=.4)
    k.box((.30, .06, .001), (.45, .95, .0672), PAINT.of("1b1b1c"), bevel=0, fine=1)
    for s in (-1, 1):
        k.soft((.42, .10, .20), (s * .75, .05, .10), FABRIC.of("a8905a"), (0, 88 + s * 5, 0), puff=.3, n=5, rough=.01) if n in (0, 3) else None


@prop("crate", 5)
def crate(k, n):
    m = [RAW.of("b59a74"), RAW.of("9a8a70"), RAW.of("b59a74"), PLASTIC.of("1f4e9a"), RAW.of("7a6a50")][n]
    if n == 3:                                        # a fish tote
        k.loft([[(sx * w, y, sz * d) for sx, sz in ((-1, 1), (1, 1), (1, -1), (-1, -1))] for y, w, d in ((0, .28, .23), (.46, .31, .26))], m)
        k.box((.66, .04, .56), (0, .47, 0), m, bevel=.008)
        k.box((.58, .03, .48), (0, .485, 0), DARK, bevel=0)
        for i in range(7):
            k.box((.012, .38, .014), (-.24 + i * .08, .23, .250), m, (3.5, 0, 0), bevel=.003, fine=2)
        k.pane(.26, .12, (0, .26, .262), "stamp_fish", (3.5, 0, 0), tint=m.color, fine=2)
        return
    w, h, d, t = .60, .50, .50, .018
    for s in (-1, 1):
        for i in range(4):
            y = .062 + i * .125
            c = m.shade(k.r.uniform(.82, 1.12))
            k.box((w, .112, t), (0, y, s * (d / 2 - t / 2)), c, bevel=.003)
            k.box((t, .112, d - t * 2), (s * (w / 2 - t / 2), y, 0), c, bevel=.003)
        for x in (-1, 1):
            k.box((.07, h, .020), (x * (w / 2 - .035), h / 2, s * (d / 2 + .008)), m.shade(.85), bevel=.003)
            k.box((.020, h, .07), (x * (w / 2 + .008), h / 2, s * (d / 2 - .035)), m.shade(.85), bevel=.003)
            for y in (.05, .19, .31, .45):
                for q in (-1, 1):
                    k.cyl(.0035, .002, (x * (w / 2 - .035) + q * .018, y, s * (d / 2 + .019)), STEEL.of("4a4038"), (90, 0, 0), sides=6, bevel=0, fine=1)
    if n in (0, 4, 2):
        k.cut([(-.27, -.19), (-.23, -.21), (.27, .19), (.23, .21)], .016, (0, .25, d / 2 + .006), m.shade(.9), bevel=.002, fine=0)
        for i in range(4):
            k.box((w, .016, .118), (0, h - .004, -.186 + i * .124), m.shade(k.r.uniform(.85, 1.1)), bevel=.003)
    else:                                             # open, straw and bottles in it
        k.box((w - .04, .30, d - .04), (0, .17, 0), FABRIC.of("c9a860"), bevel=0)
        for i in range(12):
            with k.push((-.21 + (i % 4) * .14, .22, -.14 + (i // 4) * .14)):
                goods.bottle(k, ["whiskey_rye", "whiskey_oak"][i % 2], (0, 0, 0))
    k.pane(.30, .14, (.0, .37 if n in (0, 4, 2) else .25, d / 2 + .0145 if n in (0, 4, 2) else d / 2 + .0008), "stamp_freight" if n != 2 else "stamp_fish", tint=m.color, gloss=.02, fine=2)
    k.pane(.26, .12, (w / 2 + .0008, .25, 0), "stamp_freight", (0, 90, 0), tint=m.color, gloss=.02, fine=2)


@prop("pallet", 3)
def pallet(k, n):
    m = [RAW.of("b59a74"), RAW.of("8a7f6c"), PAINT.of("1f4e9a")][n]
    for i in range(7):
        if n == 1 and i == 4:
            k.box((.62, .018, .098), (-.29, .132, -.45 + i * .15), m.shade(.9), (0, 2, 0), bevel=.002)
            continue
        k.box((1.2, .018, .10), (k.r.uniform(-.004, .004), .134, -.45 + i * .15), m.shade(k.r.uniform(.8, 1.12)), (0, k.r.uniform(-.7, .7), 0), bevel=.002)
    for z in (-.42, 0, .42):
        k.cut([(-.6, .02), (-.6, .125), (.6, .125), (.6, .02), (.42, .02), (.39, .055), (.21, .055), (.18, .02), (-.18, .02), (-.21, .055), (-.39, .055), (-.42, .02)], .042, (0, 0, z), m.shade(k.r.uniform(.8, 1)), bevel=.002)
    for x in (-.53, 0, .53):
        pass
    for z in (-.45, 0, .45):
        k.box((1.2, .016, .10), (0, .010, z), m.shade(.8), bevel=.002)
    for i in range(7):
        for x in (-.55, 0, .55):
            for q in (-1, 1):
                pass
        for z in (-.45 + i * .15,):
            for x in (-.56, -.3, .3, .56):
                k.cyl(.0035, .0016, (x, .1435, z), STEEL.of("4a4038"), sides=6, bevel=0, fine=1)
    k.pane(.12, .055, (.3, .09, .4412), "stamp_freight", tint=m.color, gloss=.02, fine=1)


@prop("barrel", 7)
def barrel(k, n):
    c = ["1f4e9a", "8e2f2a", "2a2b2d", "2f5a3a", "c9a01c", "6a6d70", "1f4e9a"][n]
    drum(k, (0, 0, 0), c, label=[None, "flammable", None, "corrosive", "flammable", None, "corrosive"][n])
    if n in (2, 5):
        k.lathe([(.2865, .02), (.2865, .15), (.2860, .16)], (0, 0, 0), RUST, sides=28, fine=2)
    if n == 4:
        k.lathe([(.2868, .40), (.2868, .48)], (0, 0, 0), PAINT.of("1b1b1c"), sides=28, fine=2)


@prop("box", 8)
def box(k, n):
    r = k.r
    if n < 6:
        box_card(k, (.5, .36, .40), (0, 0, 0), n, open_=n in (3, 5), tint=["b98f5f", "a87f50", "c49a68", "b08a62", "a07848", "b98f5f"][n])
        if n == 5:
            for i in range(6):
                goods.bookish(k, i * 7 + 3, (-.17 + i * .045, .01, -.03), .23, .032, .16, (0, 90, 0))
        if n == 4:                                    # it got wet
            k.box((.503, .07, .403), (0, .035, 0), CARD.of("6a4a2c"), bevel=.004, fine=2)
    else:
        box_card(k, (.5, .20, .40), (0, 0, 0), n)
        box_card(k, (.34, .16, .28), (-.04, .20, .02), n + 1, 9)


def trash_bag(k, size, c="101113", tie=None, seed=0):
    w, h, d = size
    o = k.r.uniform(0, 9)

    def dent(x, y, z):
        return .018 * math.sin(x * 7 + o) * math.cos(z * 6 + y * 5) + .012 * math.sin(y * 13 + x * 4)
    k.soft((w, h, d), (0, h / 2, 0), BAG.of(c), puff=.20, round_=.42, rough=.010, n=12, dent=dent)
    pr = [(.075, h - .035), (.040, h + .010), (.020, h + .035), (.030, h + .065), (.062, h + .105), (.050, h + .110), (.012, h + .055)]
    k.lathe(pr, (.01, 0, 0), BAG.of(c), sides=12, angle=70, squash=(1, .7))
    k.tube(k.arc(.022, 0, 360, 8, "xz", (.01, h + .036, 0))[:-1], .006, PLASTIC.of(tie or c), 5, close=True)
    if tie:
        k.tube([(.03, h + .036, 0), (.075, h + .06, .02), (.085, h + .01, .035)], .006, PLASTIC.of(tie), 5, flat=.3, fine=2)


@prop("bag", 6)
def bag(k, n):
    trash_bag(k, [(.50, .42, .44), (.46, .46, .42), (.52, .36, .46), (.48, .42, .44), (.42, .40, .40), (.50, .44, .44)][n], ["101113", "101113", "14171a", "d8d6cc", "101113", "2a3a2c"][n], [None, "a5161b", None, "a5161b", "d9a01c", None][n])
    if n == 2:                                        # torn
        for i in range(4):
            k.soft((.10, .05, .08), (.20 + k.r.uniform(-.04, .08), .03 + i * .02, .16 + k.r.uniform(-.05, .07)), PAPER.of(k.r.choice(["d8d2c0", "b9a888", "8a9a90"])), (0, k.r.uniform(0, 180), 0), rough=.012, n=4)
        with k.push((.22, .01, .26), (0, 40, 90)):
            goods.can(k, "beans", (0, 0, 0))


@prop("garbage", 2)
def garbage(k, n):
    trash_bag(k, (.44, .38, .40), "101113", ["a5161b", "d9a01c"][n])


@prop("table", 4)
def table(k, n):
    top = [STEEL, WOOD.of("5a3018"), PAINT.of("2b332f"), STONE.of("d8d3c6")][n]
    if n == 2:                                        # mesh
        k.lathe([(.32, .705), (.34, .715), (.34, .735), (.32, .74)], (0, 0, 0), top, sides=32)
        for i in range(17 if k.lod == 0 else 7):
            q = -.30 + i * (.60 / (16 if k.lod == 0 else 6))
            l = math.sqrt(max(.328 ** 2 - q * q, 0))
            k.box((.007, .005, l * 2), (q, .729, 0), top, bevel=0)
            k.box((l * 2, .005, .007), (0, .733, q), top, bevel=0)
    elif n == 0:
        k.lathe([(0, .705), (.32, .705), (.338, .712), (.340, .725), (.334, .735), (.325, .731), (0, .731)], (0, 0, 0), top, sides=36, edges=(2, 3), least=12)
    else:
        k.box((.68, .035, .68), (0, .722, 0), top, bevel=.006)
    leg = IRON if n != 0 else CAST
    k.cyl(.028, .68, (0, .36, 0), leg, sides=14, bevel=0)
    k.lathe([(.05, .03), (.045, .06), (.03, .10)], (0, 0, 0), leg, sides=14)
    k.lathe([(.03, .64), (.09, .695), (.09, .705)], (0, 0, 0), leg, sides=14)
    for i in range(4):
        k.push((0, 0, 0), (0, 45 * (n in (1, 3)) + i * 90, 0))
        k.cut([(0, .015), (0, .06), (.10, .05), (.24, .022), (.25, .0), (.21, .0), (.20, .012)], .045, (0, 0, 0), leg, (0, -90, 0), .004)
        k.pop()
    if n in (0, 1):
        k.lathe([(0, .74), (.040, .74), (.042, .752), (.034, .754), (.030, .746), (0, .746)], (.12, 0, .10), GLASS if n else PLASTIC.of("1b1b1c"), sides=16, fine=2)
        for i in range(3):
            k.cyl(.0035, .024, (.12 + (i - 1) * .012, .752, .10 + i * .006), PAPER.of("d9c49a"), (0, i * 50, 80), sides=6, bevel=0, fine=1)
    if n == 3:
        k.push((-.14, .74, .05), (0, 25, 0))
        k.lathe([(0, 0), (.036, 0), (.040, .004), (.041, .092), (.036, .092), (.035, .010), (0, .010)], (0, 0, 0), CERAMIC.of("f1ead9"), sides=20, fine=2)
        k.pop()


@prop("chair", 5)
def chair(k, n):
    c = [PAINT.of("a03020"), PAINT.of("2b332f"), PLASTIC.of("e4e2da"), PAINT.of("2a5a6a"), WOOD.of("8a5a30")][n]
    leg = DARK if n not in (1, 2) else c
    if n == 2:                                        # the white plastic one everybody has
        k.soft((.43, .035, .42), (0, .44, .01), c, puff=.0, round_=.4, sag=.02, n=8)
        for i in range(5):
            k.box((.045, .40, .012), (-.14 + i * .07, .65, -.205), c, (-9, 0, 0), bevel=.003)
        k.tube([(-.19, .42, -.17), (-.20, .84, -.235), (-.12, .875, -.245), (.12, .875, -.245), (.20, .84, -.235), (.19, .42, -.17)], .016, c, 8)
        for s in (-1, 1):
            k.tube([(s * .20, .70, -.21), (s * .225, .66, -.05), (s * .225, .645, .13), (s * .215, .60, .19), (s * .20, .43, .19)], .017, c, 8, flat=.6)
            for z in (-.18, .19):
                k.tube([(s * .185, .44, z * .95), (s * .205, .0, z * 1.1)], [.022, .017], c, 6)
        return
    for s in (-1, 1):
        k.tube([(s * .19, 0, -.235), (s * .185, .43, -.195), (s * .18, .70, -.205), (s * .165, .885, -.245)], .0125, leg, 8)
        k.tube([(s * .19, 0, .215), (s * .18, .435, .18)], .0125, leg, 8)
        for z in (-.235, .215):
            k.cyl(.016, .02, (s * .19, .01, z), RUBBER, sides=10, fine=1)
        k.tube([(s * .187, .20, -.215), (s * .185, .20, .20)], .008, leg, 6, fine=2)
    k.tube([(-.18, .435, .185), (.18, .435, .185)], .0125, leg, 8)
    k.tube([(-.165, .885, -.245), (.165, .885, -.245)], .0125, leg, 8)
    if n in (0, 3):                                   # pressed steel
        k.soft((.42, .022, .40), (0, .45, 0), c, puff=.0, round_=.45, sag=.010, n=8)
        k.box((.05, .003, .04), (0, .452, .0), DARK, bevel=0, fine=1)
        k.cut(k.rounded(.36, .22, .04), .012, (0, .76, -.215), c, (-10, 0, 0), .004)
        k.cut(k.rounded(.18, .035, .015), .0125, (0, .81, -.223), DARK, (-10, 0, 0), fine=2)
    elif n == 1:                                      # slats
        for i in range(6):
            k.box((.40, .010, .052), (0, .446, -.17 + i * .068), c, bevel=.003)
        for i in range(4):
            k.box((.36, .045, .008), (0, .62 + i * .072, -.200 - i * .012), c, (-9, 0, 0), bevel=.003)
    else:                                             # bent wood
        k.cyl(.205, .022, (0, .452, 0), c, sides=28, bevel=.006)
        k.cut([(-.17, 0), (-.18, .22), (-.12, .28), (0, .30), (.12, .28), (.18, .22), (.17, 0), (0, .02)], .012, (0, .62, -.205), c, (-9, 0, 0), .004)


@prop("shelter", 3)
def shelter(k, n):
    m = [IRON, ZINC, PAINT.of("1f3a4a")][n]
    for x in (-1.7, 0, 1.7):
        k.box((.075, 2.38, .075), (x, 1.19, -.60), m, bevel=.005)
        k.cut(k.rounded(.17, .17, .015), .014, (x, .007, -.60), m, (-90, 0, 0), .002)
        for q in (-1, 1):
            k.bolt((x + q * .06, .014, -.60 + q * .06), .008)
        k.cut([(0, 2.10), (0, 2.38), (1.15, 2.40), (1.15, 2.36), (.30, 2.32)], .05, (x, 0, -.60), m, (0, -90, 0), .004)
    # The roof: a frame around ribbed panels, a gutter, a light.
    k.box((3.7, .07, 1.5), (0, 2.43, -.05), m, bevel=.012)
    k.box((3.56, .012, 1.36), (0, 2.392, -.05), PAINT.of("c9cac6"), bevel=0)
    for i in range(13):
        k.box((.03, .022, 1.44), (-1.74 + i * .29, 2.473, -.05), m, bevel=.004, fine=2)
    k.box((3.0, .035, .13), (0, 2.37, -.10), PAINT.of("e8e8e4"), bevel=.004)
    k.box((2.96, .008, .10), (0, 2.351, -.10), glow("d8e8ff", 3.0), bevel=0)
    k.box((1.2, .20, .03), (0, 2.42, .705), m, bevel=.004)
    k.pane(1.05, .165, (0, 2.42, .7212), "street_viaduct" if n == 0 else "street_alder" if n == 1 else "street_kelp", shine=.0)
    for x0 in (-.85, .85):                            # back panes in rails
        k.box((1.62, .05, .035), (x0, .28, -.60), m, bevel=.003)
        k.box((1.62, .05, .035), (x0, 2.02, -.60), m, bevel=.003)
        k.box((1.62, 1.70, .010), (x0, 1.15, -.60), GLASS, bevel=0)
    if n != 1:
        k.box((.02, 1.95, .62), (1.72, 1.20, -.25), m, bevel=.004)       # the ad at the end
        for s in (-1, 1):
            k.box((.012, 1.6, .60), (1.72 + s * .010, 1.22, -.25), m, bevel=0)
            k.pane(.54, .80, (1.72 + s * .0172, 1.62, -.25), ["poster_3", None, "poster_7"][n], (0, 90 * s, 0), shine=.5)
            k.pane(.54, .74, (1.72 + s * .0172, .82, -.25), ["poster_5", None, "poster_9"][n], (0, 90 * s, 0), shine=.5)
    for i in range(4):                                # seat
        k.box((2.2, .035, .072), (0, .462, -.50 + i * .082), WOOD.of("8a5a30") if n != 1 else STEEL, bevel=.006)
    for x in (-.9, 0, .9):
        k.tube([(x, .0, -.40), (x, .43, -.40)], .028, m, 8)
        k.box((.05, .03, .30), (x, .43, -.38), m, bevel=.004)
    for x in (-.45, .45):
        k.tube(k.arc(.12, 0, 180, 8, "zy", (x, .48, -.38)), .012, STEEL, 8, fine=2)
    k.box((.50, .70, .035), (-1.18, 1.42, -.572), m, bevel=.006)
    k.pane(.44, .44, (-1.18, 1.52, -.553), "map")
    k.pane(.20, .20, (-1.29, 1.19, -.553), "hours", crop=(0, .2, 1, 1), fine=2)
    k.pane(.20, .20, (-1.06, 1.19, -.553), "calendar", crop=(0, .2, 1, 1), fine=2)
    k.pane(.18, .33, (.85, 1.60, -.593), "bus")
    k.pane(.5, .26, (.55, .62, -.593), "tag_%d" % n, (0, 0, -6), tint=(1, 1, 1), fine=2)
    with k.push((.72, .0, -.12), (0, 30, 90)):
        goods.can(k, "beer_ipa", (.033, -.06, 0))


@prop("plant", 5)
def plant(k, n):
    r = k.r
    if n in (0, 2):
        k.box((.60, .45, .60), (0, .225, 0), CONCRETE.of("b8b2a4"), bevel=.018, taper=(-.0, -.0))
        k.box((.61, .05, .61), (0, .435, 0), CONCRETE.of("c0baac"), bevel=.012)
    elif n in (1, 3):
        k.lathe([(0, 0), (.21, 0), (.22, .02), (.29, .38), (.31, .39), (.31, .45), (.27, .455), (.26, .41)], (0, 0, 0), CERAMIC.of(["", "8a4a2c", "", "2f4a52"][n]) if n == 3 else CONCRETE.of("a05a38"), sides=28, edges=(3, 4), least=9)
    else:                                             # half a whiskey barrel
        k.lathe([(.25, 0), (.29, .14), (.30, .30), (.29, .45), (.26, .45), (.26, .40)], (0, 0, 0), WOOD.of("6a4424"), sides=22, angle=20)
        for y, rr in ((.08, .283), (.32, .304)):
            k.lathe([(rr, y - .02), (rr + .004, y - .02), (rr + .004, y + .02), (rr, y + .02)], (0, 0, 0), RUST, sides=22)
    k.box((.50, .02, .50), (0, .42, 0), Mat("carpet", "2a1c12"), bevel=0) if n in (0, 2) else k.cyl(.26, .02, (0, .41, 0), Mat("carpet", "2a1c12"), sides=20, bevel=0)
    if n == 0:                                        # clipped box
        k.soft((.46, .42, .46), (0, .62, 0), LEAF.of("2f5a26"), puff=.35, rough=.03, n=10)
        leaves(k, (0, .64, 0), (.25, .23, .25), "3a6a2c", 150, .05)
    elif n == 1:                                      # rosemary and geraniums
        leaves(k, (0, .52, 0), (.27, .16, .27), "3f6a34", 130, .075)
        for i in range(16):
            p = (r.uniform(-.24, .24), .62 + r.uniform(-.06, .12), r.uniform(-.24, .24))
            k.ball(.026, p, FOAM.of(r.choice(["b3261e", "d84a6a", "b3261e"])), 7, squash=(1, .7, 1))
    elif n == 2:                                      # grasses
        for i in range(90 if k.lod == 0 else 34 if k.lod == 1 else 14):
            a, q = r.uniform(0, 6.28), r.uniform(.10, .40)
            h = r.uniform(.35, .75)
            x, z = r.uniform(-.13, .13), r.uniform(-.13, .13)
            k.tube([(x, .42, z), (x + math.sin(a) * q * .3, .42 + h * .7, z + math.cos(a) * q * .3), (x + math.sin(a) * q, .42 + h, z + math.cos(a) * q)], [.006, .005, .001], LEAF.of(r.choice(["7a8a3a", "a89a4a", "5a7a34"])), 3, caps=False, flat=.3)
    elif n == 3:                                      # a small conifer
        for i in range(7):
            y = .45 + i * .13
            k.lathe([(.24 - i * .032, y), (.17 - i * .026, y + .08), (.05, y + .19)], (0, 0, 0), LEAF.of("1f4a2a"), sides=11, angle=20)
            leaves(k, (0, y + .04, 0), (.25 - i * .032, .06, .25 - i * .032), "2a5a34", 26, .07)
    else:
        leaves(k, (0, .60, 0), (.27, .22, .27), "2f6a3a", 120, .12)
        leaves(k, (0, .50, 0), (.33, .10, .33), "6a7a34", 60, .09)
    k.cyl(.004, .03, (.17, .435, .16), PAPER.of("d9c49a"), (70, 20, 0), sides=6, fine=1)


def leaves(k, at, size, c, many, long):
    """Loose leaves around an egg shape."""
    r = k.r
    many = int(many * (1, .45, .22)[k.lod])
    long *= (1, 1.5, 2.1)[k.lod]
    for _i in range(many):
        a, b = r.uniform(0, 6.283), math.asin(r.uniform(-.7, 1))
        q = r.uniform(.75, 1.05)
        p = (at[0] + math.cos(b) * math.sin(a) * size[0] * q, at[1] + math.sin(b) * size[1] * q, at[2] + math.cos(b) * math.cos(a) * size[2] * q)
        w = long * .32
        shade = r.uniform(.6, 1.35)
        v = [(0, 0, 0), (-w, long * .45, .1 * long), (0, long, -.1 * long), (w, long * .45, .1 * long)]
        k.add(v, [(0, 3, 2, 1), (0, 1, 2, 3)], LEAF.of(c).shade(shade), None, None, p, (math.degrees(a) + r.uniform(-40, 40), 0, 0) if False else (r.uniform(20, 95), math.degrees(a) + r.uniform(-40, 40), r.uniform(-30, 30)), 60)


@prop("signal", 2, flip=False)
def signal(k, n):
    """Its lamps are drawn by src/view/signals.gd and sit just in front of the black faces here."""
    m = [ZINC, IRON][n]
    y_ = PAINT.of("d09a14") if n == 0 else PAINT.of("2b2d2f")
    k.cut(k.rounded(.46, .46, .05), .035, (0, .018, 0), m, (-90, 0, 0), .003)
    for s in range(4):
        a = math.radians(45 + s * 90)
        k.bolt((math.sin(a) * .255, .036, math.cos(a) * .255), .020)
    k.lathe([(.155, .03), (.135, .30), (.085, 5.58), (.092, 5.59), (.092, 5.64), (0, 5.66)], (0, 0, 0), m, sides=16, least=8)
    k.box((.11, .20, .012), (0, .55, .131), m, bevel=.003, fine=2)
    k.box((.05, .30, .19), (-.125, 5.42, 0), m, bevel=.005)
    k.tube([(-.13, 5.38, 0), (-1.4, 5.44, 0), (-3.0, 5.465, 0), (-4.45, 5.46, 0)], [.070, .062, .052, .045], m, 12, least=6)
    k.cyl(.052, .02, (-4.46, 5.46, 0), m, (0, 0, 90), sides=12, fine=2)

    def head(x, y, z, boxes, face, deep):
        """boxes: how many lamps high. face = z of its black front."""
        h = .335
        for i in range(boxes):
            yy = y + (boxes - 1) * h / 2 - i * h
            k.box((.335, h - .008, deep), (x, yy, face - deep / 2 - .004), y_, bevel=.014)
            k.box((.30, h - .035, .010), (x, yy, face - .005), DARK, bevel=.002)
            for q in (-1, 1):
                k.box((.018, .05, .03), (x + q * .172, yy, face - .03), y_, bevel=.003, fine=1)
            a = [math.radians(t) for t in range(-28, 209, 18 if k.lod == 0 else 47)]     # the visor over the lamp
            rr = .142
            rings = [[(x + rr * math.cos(t), yy + rr * math.sin(t), face - .002) for t in a] + [(x + (rr - .004) * math.cos(t), yy + (rr - .004) * math.sin(t), face - .002) for t in reversed(a)],
                     [(x + rr * math.cos(t), yy + rr * math.sin(t), face + .06 + .15 * max(math.sin(t), -.2)) for t in a] + [(x + (rr - .004) * math.cos(t), yy + (rr - .004) * math.sin(t), face + .06 + .15 * max(math.sin(t), -.2)) for t in reversed(a)]]
            k.loft(rings, DARK, angle=40)
    head(-4.2, 5.1, 0, 3, .135, .20)
    head(0, 3.0, 0, 3, .375, .20)
    head(-4.55, 4.78, 0, 1, .125, .18) if False else None
    k.box((.32, .36, .20), (-4.55, 4.78, .015), y_, bevel=.014)
    k.box((.275, .315, .010), (-4.55, 4.78, .121), DARK, bevel=.002)
    k.box((.13, .045, .08), (-4.36, 4.78, -.02), y_, bevel=.004, fine=2)
    k.box((.06, .34, .06), (-4.2, 5.44, -.0), STEEL, bevel=.004)
    k.box((.40, 1.10, .006), (-4.2, 5.1, .0), DARK) if False else None
    for y in (3.45, 2.55):
        k.tube([(0, y, .07), (0, y, .26)], .026, m, 8)
    # Walk and don't walk, off to the side.
    k.box((.24, .42, .40), (-.205, 2.42, 0), y_, bevel=.014)
    k.box((.010, .37, .35), (-.330, 2.42, 0), DARK, bevel=.002)
    k.tube([(-.03, 2.55, 0), (-.10, 2.55, 0)], .025, m, 8)
    k.box((.10, .16, .06), (0, 1.05, .145), PAINT.of("d09a14"), bevel=.008)
    k.cyl(.026, .02, (0, 1.03, .180), CHROME, (90, 0, 0), sides=16, bevel=.004)
    k.pane(.08, .035, (0, 1.105, .1758), "restroom", crop=(.0, .3, 1, .74), fine=1)
    k.box((.42, .62, .26), (.0, 1.60, -.24), STEEL, bevel=.008) if n == 0 else None
    k.pane(.26, .30, (-2.6, 5.05, .02), "nrtor", gloss=.5) if n == 0 else k.pane(.70, .245, (-2.2, 5.18, .02), "oneway", gloss=.5, both=True)
    k.box((.03, .30, .02), (-2.6 if n == 0 else -2.2, 5.33, 0), STEEL, fine=2)
    k.box((1.25, .275, .012), (-1.3, 5.12, .03), STEEL, bevel=0)
    for s in (-1, 1):
        k.pane(1.24, .27, (-1.3, 5.12, .03 + s * .0068), ["street_viaduct", "street_kelp"][n], (0, 0 if s > 0 else 180, 0), shine=.35)
    for x in (-1.8, -.8):
        k.tube([(x, 5.42, .02), (x, 5.25, .03)], .010, STEEL, 6, fine=2)
    k.pane(.15, .20, (0, 1.42, .1175), "flyer_cat", (-.6, 0, -3), fine=2)


@prop("boards", 5)
def boards(k, n):
    m = RAW.of(["9a8468", "8a8074", "7a6248", "9a8468", "6a5a4a"][n])
    for i in range(16 if n != 3 else 5):
        if n == 3:
            w, x = .47, -.96 + i * .48
        else:
            w, x = .142, -1.125 + i * .15
        h = 1.94 + k.r.uniform(-.02, .02)
        if n == 1 and i == 6:
            h = 1.2
        if n == 4 and i == 10:
            continue
        c = m.shade(k.r.uniform(.72, 1.2))
        if n in (1, 2) or n == 0:                     # dog ears
            k.cut([(-w / 2, 0), (w / 2, 0), (w / 2, h - .03), (w / 2 - .03, h), (-w / 2 + .03, h), (-w / 2, h - .03)], .020, (x, .08, .0), c, (0, 0, k.r.uniform(-.5, .5)), .002)
        else:
            k.box((w, h, .020), (x, .08 + h / 2, 0), c, (0, 0, k.r.uniform(-.3, .3)), bevel=.002)
        for y in (.40, 1.70):
            for q in (-1, 1):
                k.cyl(.0035, .002, (x + q * w * .28, y + k.r.uniform(-.01, .01), .0112), RUST.of("5a4030"), (90, 0, 0), sides=6, bevel=0, fine=1)
    for y in (.40, 1.70):
        k.box((2.4, .09, .040), (0, y, -.031), m.shade(.8), bevel=.003)
    for s in (-1, 1):
        k.box((.09, 2.10, .09), (s * 1.17, 1.05, -.02), RAW.of("6a5a46"), bevel=.005)
        k.box((.11, .02, .11), (s * 1.17, 2.11, -.02), RAW.of("5a4a38"), bevel=.004, fine=2)
    if n in (0, 3):
        k.pane(1.3, .65, (-.1, 1.05, .0125), "tag_%d" % (n % 4), tint=(1, 1, 1), gloss=.1, fine=0)
    if n == 3:
        for i, p in enumerate(("poster_1", "poster_4", "poster_1", "poster_8")):
            k.pane(.30, .45, (-.95 + i * .33, 1.5, .0135), p, (0, 0, k.r.uniform(-2, 2)), gloss=.05)
        k.pane(.16, .21, (.75, 1.45, .0135), "flyer_cat", (0, 0, 4), fine=2)
    if n == 2:
        k.pane(.38, .27, (.3, 1.45, .0125), "beware", (0, 0, -1.5))


@prop("sheets", 4)
def sheets(k, n):
    m = [ZINC, PAINT.of("4a7a74"), RUST, PAINT.of("6a6f72")][n]
    step = 24 if k.lod == 0 else 12 if k.lod == 1 else 0
    for i in range(3):                                # corrugated, three sheets lapping
        x0, w = -.80 + i * .795, .83
        z = .002 * (i % 2)
        if step:
            a = [(x0 - w / 2 + w * q / step, .013 * math.cos(q * math.pi * (1 if step == 24 else 1) / 1.0) + z) for q in range(step + 1)]
        else:
            a = [(x0 - w / 2, z), (x0 + w / 2, z)]
        if step == 24:                                # rounder waves
            a = [(x0 - w / 2 + w * q / 48, .013 * math.cos(q * math.pi / 2.0) + z) for q in range(49)]
        lo, hi = .08, 2.02 + k.r.uniform(-.015, .015)
        c = m if not (n == 0 and i == 1) else RUST.of("d8c8b8")
        ring = lambda y: [(x, y, zz + .0006) for x, zz in a] + [(x, y, zz - .0006) for x, zz in reversed(a)]
        k.loft([ring(lo), ring(hi)], c, angle=80)
    for y in (.35, 1.75):
        k.box((2.4, .06, .055), (0, y, -.045), DARK if n != 1 else PAINT.of("3a5a56"), bevel=.004)
        for i in range(12):
            k.cyl(.010, .004, (-1.1 + i * .2, y, .0165), STEEL, (90, 0, 0), sides=8, fine=1)
    for s in (-1, 1):
        k.box((.08, 2.10, .08), (s * 1.17, 1.05, -.05), DARK, bevel=.004)
    k.pane(1.5, .75, (.1, 1.10, .0165), "tag_%d" % ((n + 2) % 4), tint=(1, 1, 1), gloss=.1)
    if n == 1:
        k.pane(.45, .32, (-.65, 1.55, .017), "private")
    if n == 3:
        k.pane(.40, .30, (.65, 1.55, .017), "camera", crop=(0, .12, 1, .88))


# ------------------------------------------------------------------------------------------------ what one can pick up
@prop("smokes", 3)
def smokes(k, n):
    box_card(k, (.52, .34, .38), (0, 0, 0), 1, tint=["b98f5f", "a87f50", "c49a68"][n], open_=n == 2)
    if n == 2:
        for i in range(8):
            for q in range(2):
                k.box((.058, .28, .085) if False else (.056, .088, .30), (-.215 + i * .0615, .24 - q * .092, 0), PAPER.of(["f1ead9", "b3261e", "2f5a3a"][(i // 3) % 3]), bevel=.002, prints={"t": ("smokes_carton", (0, 0, 1, 1))} if q == 0 else None)
    else:
        for z in (-1, 1):
            k.pane(.24, .11, (.10, .09, z * .1915), "smokes_carton", (0, 0 if z > 0 else 180, 0), fine=2)
        k.pane(.10, .05, (-.15, .3415, .08), "receipt", (-90, 0, 8), crop=(.05, .3, .95, .6), fine=2)


def chest(k, body, lid, w=.65, h=.37, d=.43):
    """A cooler: body with a waist, a lid with a lip, swing handles."""
    k.box((w - .035, h - .075, d - .035), (0, (h - .075) / 2, 0), body, bevel=.018, taper=(-.035, -.05))
    k.box((w - .015, .02, d - .015), (0, h - .078, 0), body.shade(.85), bevel=.004)
    k.box((w, .062, d), (0, h - .035, 0), lid, bevel=.016)
    k.box((w - .10, .008, d - .10), (0, h - .002, 0), lid.shade(.92), bevel=.003, fine=2)
    for s in (-1, 1):
        k.cyl(.016, .012, (s * (w / 2 - .010), h - .12, .10), STEEL, (0, 0, 90), sides=12, fine=2)
        k.cyl(.016, .012, (s * (w / 2 - .010), h - .12, -.10), STEEL, (0, 0, 90), sides=12, fine=2)
        k.tube([(s * (w / 2 - .003), h - .12, .10), (s * (w / 2 + .006), h - .15, .10), (s * (w / 2 + .006), h - .165, .07), (s * (w / 2 + .006), h - .165, -.07), (s * (w / 2 + .006), h - .15, -.10), (s * (w / 2 - .003), h - .12, -.10)], .007, lid.shade(.6), 6)
    k.box((.05, .04, .014), (0, h - .075, d / 2 - .002), STEEL, bevel=.003, fine=2)
    k.cyl(.012, .02, (w / 2 - .02, .05, d * .3), lid, (0, 0, 90), sides=10, fine=2)


@prop("cooler", 3)
def cooler(k, n):
    chest(k, FOAM.of("eceae4") if n == 0 else PLASTIC.of("e4e6e4"), [PLASTIC.of("1f4a6a"), PLASTIC.of("e4e6e4"), PLASTIC.of("1f5a4a")][n])
    for s in (-1, 1):
        k.pane(.27, .125, (0, .15, s * .2055), "stamp_fish", (0, 0 if s > 0 else 180, 0), tint=(1, .97, .88), fine=2)
    for x in (-.2, .2):                               # taped shut
        k.box((.05, .004, .435), (x, .369, 0), PLASTIC.of("c9b48a"), bevel=0, fine=2)
        for s in (-1, 1):
            k.box((.05, .13, .003), (x, .305, s * .2165), PLASTIC.of("c9b48a"), bevel=0, fine=2)
    k.pane(.10, .055, (.02, .3705, .06), "receipt", (-90, 0, 5), crop=(.05, .3, .95, .55), fine=1)


@prop("icebox", 4)
def icebox(k, n):
    chest(k, PLASTIC.of(["a5161b", "1f4e9a", "2f5a3a", "d9681f"][n]), PLASTIC.of("e4e6e2"), .60, .38, .38)
    k.pane(.20, .085, (0, .19, .182), "sticker_%d" % n, fine=2)


@prop("hardcase", 4)
def hardcase(k, n):
    m = PLASTIC.of(["33402c", "1b1d1f", "8a7a58", "d9681f"][n])
    k.box((.71, .125, .39), (0, .0635, 0), m, bevel=.016)
    k.box((.71, .105, .39), (0, .185, 0), m, bevel=.016)
    k.box((.725, .018, .405), (0, .130, 0), RUBBER, bevel=.003)
    for x in (-.27, -.13, .13, .27):
        k.box((.03, .010, .36), (x, .2385, 0), m, bevel=.004, fine=2)
        k.box((.03, .19, .012), (x, .12, -.196), m, bevel=.004, fine=2)
    for x in (-.20, .20):
        k.box((.065, .085, .020), (x, .145, .205), m.shade(.6), bevel=.004)
        k.box((.05, .012, .012), (x, .112, .218), STEEL, bevel=.002, fine=1)
        k.box((.045, .10, .022), (x, .13, -.202), STEEL, bevel=.002, fine=2)
    k.tube([(-.085, .115, .205), (-.085, .115, .235), (.085, .115, .235), (.085, .115, .205)], .010, RUBBER, 8)
    for sx in (-1, 1):
        for sz in (-1, 1):
            k.box((.05, .235, .05), (sx * .338, .122, sz * .178), m.shade(.85), bevel=.012, fine=2)
        k.box((.012, .03, .12), (sx * .362, .15, 0), RUBBER, bevel=.003, fine=2)
    k.cyl(.012, .010, (.0, .165, .200), STEEL, (90, 0, 0), sides=10, fine=1)
    if n in (0, 2):
        k.pane(.20, .09, (0, .2412, .06), "stamp_freight", (-90, 0, 0), tint=(1.6, 1.5, 1.1) if False else m.shade(.35).color, fine=2)


@prop("cashbag", 3)
def cashbag(k, n):
    m = FABRIC.of(["a89468", "3a4a3c", "8a8a80"][n])
    k.soft((.34, .22, .20), (0, .11, 0), m, puff=.30, rough=.012, n=10)
    k.lathe([(.10, .19), (.055, .215), (.042, .235), (.055, .262), (.085, .285), (.075, .287), (.035, .24)], (0, 0, 0), m, sides=16, angle=80, squash=(1.2, .8))
    k.tube(k.arc(.052, 0, 360, 12, "xz", (0, .236, 0))[:-1], .006, FABRIC.of("e0d8c0"), 6, close=True)
    if n != 0:
        trinkets.cash_band(k, (.03, .25, .0), "bill_20", 20)
    k.pane(.15, .062, (0, .125, .1175), "bill_1", (4, 0, 0), crop=(.3, .1, .7, .9), tint=(.7, .7, .6), fine=2)


def straps(k, w, d, y, m, x=.17, up=.11):
    for s in (-1, 1):                                 # two loops of webbing over a bag
        for q in (-1, 1):
            k.tube([(q * x, .015, s * d * .42), (q * x, y * .55, s * (d / 2 + .012)), (q * x, y * .92, s * d * .40)], .019, m, 6, flat=.16)
        k.tube([(-x, y * .92, s * d * .40), (-x * .8, y + up * .5, s * .035), (0, y + up * .62, s * .018), (x * .8, y + up * .5, s * .035), (x, y * .92, s * d * .40)], .010, m, 8, flat=.6)


@prop("duffel", 5)
def duffel(k, n):
    m = FABRIC.of(["1d1e22", "3a4430", "26364a", "4a2a22", "5a5a58"][n])
    k.soft((.78, .30, .33), (0, .15, 0), m, puff=.22, round_=.45, rough=.012, n=12, sag=.01)
    w = FABRIC.of("6a5f48" if n != 0 else "4a4438")
    straps(k, .78, .33, .30, w)
    k.tube([(-.31, .297, 0), (0, .303, .0), (.31, .297, 0)], .008, STEEL.of("6a6c6e"), 6, flat=.4, fine=2)
    k.box((.02, .008, .035), (.24, .307, .012), CHROME, (0, 25, 0), bevel=.001, fine=1)
    k.box((.20, .11, .012), (0, .15, .168), m.shade(.8), (0, 0, 0), bevel=.005, fine=2)
    for s in (-1, 1):
        k.tube([(s * .392, .19, -.06), (s * .408, .17, 0), (s * .392, .19, .06)], .012, w, 6, flat=.4, fine=2)


@prop("gymbag", 5)
def gymbag(k, n):
    c, t = [("8a1c1c", "d8d4c8"), ("1f3a6e", "e0a030"), ("1d1e22", "a5161b"), ("2f6a5a", "f1ead9"), ("8a5a78", "1d1e22")][n]
    m = VINYL.of(c)
    k.soft((.52, .26, .27), (0, .13, 0), m, puff=.12, round_=.45, n=10, rough=.004)
    for s in (-1, 1):
        k.cyl(.105, .012, (s * .256, .13, 0), VINYL.of(t), (0, 0, 90), sides=22, bevel=.004)
    for z in (-1, 1):
        k.box((.50, .040, .006), (0, .135, z * .1335), VINYL.of(t), bevel=.002)
    straps(k, .52, .27, .25, FABRIC.of("1d1e22"), .11, .12)
    k.tube([(-.20, .2575, 0), (.20, .2575, 0)], .006, STEEL, 6, flat=.4, fine=2)
    k.pane(.14, .075, (0, .19, .131), "sticker_%d" % n, (-14, 0, 0), fine=2)


@prop("backpack", 5)
def backpack(k, n):
    m = FABRIC.of(["4a5a30", "26364a", "7a2a24", "3a3a3e", "8a6a30"][n])
    k.soft((.31, .45, .18), (0, .225, -.02), m, puff=.16, round_=.45, rough=.008, n=10)
    k.soft((.24, .20, .07), (0, .14, .085), m.shade(1.15), puff=.2, round_=.5, rough=.004, n=8)
    k.soft((.27, .09, .15), (0, .435, .0), m.shade(.85), puff=.2, round_=.5, n=6)
    for s in (-1, 1):
        k.tube([(s * .06, .42, -.10), (s * .09, .33, -.14), (s * .10, .20, -.135), (s * .12, .08, -.10)], .022, m.shade(.7), 6, flat=.35)
        k.tube([(s * .155, .30, .05), (s * .158, .14, .05)], .008, STEEL.of("55585a"), 6, flat=.4, fine=2)
        k.soft((.035, .16, .10), (s * .160, .10, -.01), m.shade(.9), puff=.2, n=5, fine=2)
        k.tube([(s * .06, .455, .06), (s * .06, .37, .085), (s * .06, .25, .118)], .010, LEATHER.of("5a3a20"), 6, flat=.25, fine=2)
        k.box((.022, .018, .006), (s * .06, .30, .108), Mat("chrome", "c8a04c"), (-14, 0, 0), bevel=.001, fine=1)
    k.tube([(-.04, .465, -.075), (-.03, .515, -.08), (.03, .515, -.08), (.04, .465, -.075)], .008, m.shade(.7), 6, flat=.5)
    k.tube([(-.085, .232, .122), (.085, .232, .122)], .005, STEEL, 5, fine=1)
    if n == 1:                                        # a mat rolled under it
        k.cyl(.055, .36, (0, .06, .02), FOAM.of("5a7a8a"), (0, 0, 90), sides=16) if False else k.pane(.09, .05, (0, .15, .1215), "sticker_5", fine=1)


@prop("briefcase", 4)
def briefcase(k, n):
    m = [LEATHER.of("5a2f16"), LEATHER.of("1d1b1a"), Mat("steel", "b4b6b8"), LEATHER.of("3a1614")][n]
    br = Mat("chrome", "c8a04c") if n != 2 else CHROME
    k.box((.45, .315, .052), (0, .160, .0285), m, bevel=.010)
    k.box((.45, .315, .052), (0, .160, -.0285), m, bevel=.010)
    k.box((.446, .311, .012), (0, .160, 0), br.of(wear=.5), bevel=.001)
    for x in (-.14, .14):
        k.box((.045, .030, .020), (x, .310, .045), br, bevel=.003)
        k.box((.022, .010, .006), (x, .327, .045), br, bevel=.001, fine=1)
        for q in range(3):
            k.cyl(.0045, .012, (x + .035 + q * .006 - .006, .314, .045), CHROME, (0, 0, 90), sides=8, bevel=0, fine=1)
    k.tube([(-.075, .320, 0), (-.072, .348, 0), (-.05, .360, 0), (.05, .360, 0), (.072, .348, 0), (.075, .320, 0)], .0095, LEATHER.of("26150c") if n != 2 else PLASTIC, 8)
    for sx in (-1, 1):
        for y in (.03, .29):
            k.box((.035, .035, .113), (sx * .2115, y, 0), m.shade(.75) if n != 2 else m, bevel=.006, fine=2)
    if n == 1:
        k.pane(.06, .035, (.15, .06, .0552), "sticker_4", (0, 0, 6), fine=1)


@prop("jerrycan", 4)
def jerrycan(k, n):
    m = PAINT.of(["a5201a", "4a5234", "c9a01c", "1f4e9a"][n]) if n != 2 else PLASTIC.of("c9a01c")
    k.cut([(-.165, .02), (-.165, .33), (-.135, .39), (.11, .40), (.165, .375), (.165, .02), (.145, 0), (-.145, 0)], .068, (0, 0, .038), m, bevel=.014)
    k.cut([(-.165, .02), (-.165, .33), (-.135, .39), (.11, .40), (.165, .375), (.165, .02), (.145, 0), (-.145, 0)], .068, (0, 0, -.038), m, bevel=.014)
    k.box((.31, .37, .012), (0, .195, 0), m.shade(.8), bevel=0)
    for s in (-1, 1):                                 # the pressed X
        for a in (38, -38):
            k.box((.27, .016, .005), (0, .19, s * .0725), m, (0, 0, a), bevel=.002, fine=2)
        k.cyl(.045, .006, (0, .19, s * .0725), m, (90, 0, 0), sides=18, fine=2)
    for z in (-.045, 0, .045):
        k.tube([(-.045, .395, z), (-.040, .445, z), (.125, .445, z), (.13, .39, z)], .0085, m, 8, fine=0 if z == 0 else 2)
    k.push((-.115, .375, 0), (0, 0, 38))
    k.cyl(.034, .05, (0, .025, 0), m, sides=16)
    k.lathe([(.040, .045), (.040, .062), (.034, .068), (0, .068)], (0, 0, 0), CAST, sides=16)
    k.pop()
    if n in (0, 2):
        k.pane(.10, .10, (0, .19, .0775), "flammable", (0, 0, 0), fine=2)


@prop("guitar", 3)
def guitar(k, n):
    m = VINYL.of(["1b1918", "5a3a1c", "3a1a18"][n])
    def outline(g):
        pts = []
        for x, w in ((-.52, .0), (-.515, .09), (-.47, .15), (-.38, .180), (-.28, .182), (-.19, .150), (-.12, .125), (-.04, .132), (.04, .135), (.11, .115), (.17, .075), (.30, .068), (.40, .068), (.44, .075), (.51, .070), (.52, .055)):
            pts.append((x * (1 - g), w * (1 - g * 2.4)))
        return [(x, -w) for x, w in pts] + [(x, w) for x, w in reversed(pts)][:-1]
    k.cut(outline(0), .062, (0, .034, 0), m, (-90, 0, 0), .006)
    k.cut(outline(0), .062, (0, .104, 0), m, (-90, 0, 0), .010)
    k.cut(outline(.004), .010, (0, .069, 0), Mat("chrome", "c8a04c", wear=.4), (-90, 0, 0))
    for x, z in ((-.40, .176), (-.22, .160), (.0, .134), (.30, .068)):
        k.box((.032, .032, .012), (x, .075, z + .002), Mat("chrome", "c8a04c"), bevel=.002, fine=2)
    k.tube([(-.16, .069, .135), (-.155, .069, .172), (-.045, .069, .172), (-.04, .069, .133)], .009, LEATHER.of("26150c"), 8)
    for i, p in enumerate(((-.33, .02, 12), (-.27, -.08, -20), (-.12, .03, 5))[:n + 1]):
        k.pane(.12, .064, (p[0], .1355, p[1]), "sticker_%d" % ((i + n) % 6), (-90, 0, p[2]), fine=2)


@prop("tray", 1)
def tray(k, n):
    trinkets.cash_tray(k, (0, 0, 0), k.r)
