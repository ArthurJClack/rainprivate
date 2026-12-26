"""The last pieces of data/interiors/pieces.json that were only boxes: the gym, the pets, the fish, the flower shop,
the card room, the tattoo parlor. Front = +z, the floor at y = 0, no bigger than the size in the row."""
import math

from kit import A, B, CARD, CAST, CHROME, CLOTH, CONCRETE, FABRIC, GLASS, LEATHER, PAINT, PAPER, PLASTIC, RAW, ROOMWOOD, RUBBER, STEEL, WOOD, ZINC, Mat, glow
from .curbside import bunch, squeeze
from .decor import HAND, frame, small_plant
from .goods import bottle, can
from .guns import HOLE
from .outside import YELLOW
from .rooms import garment, hanger
from .rough import WHITE
from .shops import BLACK, RED, barber_chair, f_, poker_table
from .tools import BRASS, HEAVY, SANS, TAU, headphones, laptop, rod, toy

ICE = Mat("chrome", "dfe8ea")


@f_("ammo_table", 1)
def ammo_table(k, n):
    """Priced by the box, sold by the case."""
    k.box((1.6, .045, .70), (0, .895, 0), ROOMWOOD, bevel=.006)
    k.box((1.54, .10, .62), (0, .82, 0), BLACK, bevel=.003)
    for x in (-.74, .74):
        for z in (-.28, .28):
            k.box((.06, .87, .06), (x, .435, z), BLACK, bevel=.004)
    k.box((1.48, .025, .56), (0, .18, 0), ROOMWOOD, bevel=.003)
    names = ("ammo_9", "ammo_12", "ammo_556", "ammo_308")
    cs = ("b8481c", "8a6a3a", "3a5a3a", "2c3a5a")
    for i in range(7):
        q = i % 4
        for z, m in ((-.17, 3), (.13, 2)):
            for j in range(m - (i * 3 + (z > 0)) % 2):
                x, y = -.66 + i * .22, .9175 + j * .062
                k.push((x + k.r.uniform(-.006, .006), y, z), (0, k.r.uniform(-4, 4), 0))
                k.box((.165, .060, .125), (0, .030, 0), PAINT.of(cs[q]), bevel=.002)
                k.pane(.160, .056, (0, .030, .0632), names[q])
                if z > 0 or j == 2:
                    k.pane(.160, .120, (0, .0606, 0), names[q], (-90, 0, 0), fine=1)
                k.pop()
        k.box((.090, .050, .003), (-.66 + i * .22, .945, .285), WHITE, (-14, 0, 0), bevel=0, fine=1)
        k.text(("$18", "$14", "$22", "$34")[q], .024, (-.66 + i * .22, .945, .2875), BLACK, (-14, 0, 0), font=HAND, depth=0, fine=2, res=1)
    for i in range(4):                                        # cans of the stuff underneath
        k.push((-.54 + i * .36, .1925, k.r.uniform(-.04, .06)), (0, k.r.uniform(-8, 8), 0))
        k.box((.155, .180, .28), (0, .090, 0), PAINT.of("4a5238"), bevel=.004)
        k.box((.165, .022, .29), (0, .190, 0), PAINT.of("4a5238").shade(.9), bevel=.004)
        k.tube([(0, .200, -.06), (0, .225, -.05), (0, .225, .05), (0, .200, .06)], .005, CAST, 6)
        k.text(("9MM 1000", "7.62", "5.56 840", "12 GA")[i], .020, (0, .11, .1412), YELLOW, font=HEAVY, depth=0, fine=1, res=1)
        k.pop()


@f_("barber_station", 2)
def barber_station(k, n):
    """A chair, a mirror, a jar of combs in something blue."""
    k.box((1.40, .050, .40), (0, .855, -.455), ROOMWOOD, bevel=.008)
    k.box((1.30, .78, .30), (0, .44, -.500), A, bevel=.004)
    for i in range(3):
        k.box((.41, .22, .012), (-.43 + i * .43, .70, -.345), A.shade(.88), bevel=.004)
        k.box((.10, .012, .016), (-.43 + i * .43, .76, -.332), CHROME, bevel=.003, fine=1)
        k.box((.41, .46, .012), (-.43 + i * .43, .33, -.345), A.shade(.93), bevel=.004)
    k.box((.92, 1.06, .030), (0, 1.47, -.650), ROOMWOOD, bevel=.006)
    k.box((.82, .96, .004), (0, 1.47, -.632), Mat("chrome", "c8d4d4"), bevel=0)
    for s in (-1, 1):
        for i in range(5):
            k.ball(.026, (s * .435, 1.08 + i * .195, -.622), glow("fff0d0", 3), 9, fine=0 if i % 2 == 0 else 1)
    k.lathe([(0, 0), (.036, 0), (.038, .15), (.030, .165), (.030, .170), (0, .170)], (-.50, .88, -.45), Mat("chrome", "4aa0c0", glass=True), sides=18)
    k.lathe([(0, .003), (.033, .003), (.034, .125), (0, .125)], (-.50, .88, -.45), Mat("chrome", "2a80b0", glass=True), sides=14, fine=1)
    for i in range(4):
        k.box((.022, .16, .003), (-.515 + i * .010, .97, -.455 + (i % 2) * .014), BLACK, (0, 30 * i, 5 - i * 3), bevel=0, fine=1)
    squeeze(k, -.36, .88, -.50, "d8a81c")
    squeeze(k, .50, .88, -.48, "b83a5a")
    k.lathe([(0, 0), (.026, 0), (.028, .11), (.012, .13), (.010, .16), (0, .16)], (.58, .88, -.42), PLASTIC.of("e8e4d8"), sides=14)
    k.box((.07, .035, .17), (.30, .898, -.38), BLACK, (0, 22, 0), bevel=.010)             # clippers
    k.box((.05, .010, .020), (.268, .900, -.300), CHROME, (0, 22, 0), bevel=.001)
    k.tube([(.332, .895, -.46), (.38, .888, -.52), (.45, .888, -.40), (.55, .80, -.34)], .004, BLACK, 5, fine=1)
    for i in range(3):
        k.soft((.19, .028, .12), (-.14, .895 + i * .027, -.46), Mat("knit", "e8e4d8" if i != 1 else "8ab0c0"), puff=.2, round_=.5, n=5)
    k.push((0, 0, .17), (0, 0, 0), .86)
    barber_chair(k, n)
    k.pop()


def creature(k, x, y, z, c, kind, turn=0):
    m = Mat("carpet", c)
    k.push((x, y, z), (0, turn, 0))
    if kind == 0:                                             # a cat, being bread
        k.soft((.15, .11, .24), (0, .055, 0), m, puff=.4, round_=.6, rough=.004, n=7)
        k.ball(.046, (0, .125, .105), m, 12, squash=(1, .9, .95))
        for s in (-1, 1):
            k.cut([(-.016, 0), (.016, 0), (s * .006, .034)], .010, (s * .026, .160, .100), m, bevel=.002)
            k.ball(.006, (s * .018, .132, .146), Mat("chrome", "a8b830"), 7, fine=1)
        k.ball(.006, (0, .118, .150), PAPER.of("d89a9a"), 6, fine=1)
        k.tube([(.05, .03, -.11), (.10, .025, -.05), (.10, .022, .05), (.06, .022, .11)], [.016, .017, .015, .010], m, 7)
    elif kind == 1:                                           # a rabbit
        k.soft((.12, .12, .18), (0, .06, 0), m, puff=.5, round_=.7, rough=.004, n=6)
        k.ball(.042, (0, .115, .085), m, 12)
        for s in (-1, 1):
            k.tube([(s * .014, .145, .075), (s * .020, .19, .062), (s * .022, .225, .045)], [.010, .016, .005], m, 7, flat=.5)
            k.ball(.0055, (s * .032, .122, .108), BLACK, 6, fine=1)
        k.ball(.022, (0, .055, -.095), Mat("carpet", "e8e4d8"), 8)
    else:                                                     # a guinea pig, all of it
        k.soft((.085, .080, .15), (0, .040, 0), m, puff=.6, round_=.8, rough=.006, n=6)
        k.ball(.030, (0, .045, .065), Mat("carpet", "e8dcc8"), 9)
        for s in (-1, 1):
            k.ball(.004, (s * .020, .055, .088), BLACK, 6, fine=1)
    k.pop()


@f_("cages", 2)
def cages(k, n):
    """Free to a good home, or to yours."""
    for y in (.10, .72, 1.34, 1.88):
        k.box((1.5, .040, .55), (0, y, 0), STEEL, bevel=.004)
    for x in (-.735, 0, .735):
        k.box((.030, 1.90, .55), (x, .95, 0), STEEL.shade(.85), bevel=.003)
    k.box((1.5, 1.8, .010), (0, .98, -.268), STEEL.shade(.7), bevel=0)
    for r in range(3):
        y0 = .12 + r * .62
        for c in range(2):
            x0 = -.367 + c * .735
            for i in range(17 if k.lod == 0 else 9 if k.lod == 1 else 5):
                m = 17 if k.lod == 0 else 9 if k.lod == 1 else 5
                rod(k, (x0 - .335 + i * .67 / (m - 1), y0, .262), (x0 - .335 + i * .67 / (m - 1), y0 + .58, .262), .003, CHROME, 4)
            for j in (.18, .40):
                rod(k, (x0 - .34, y0 + j, .266), (x0 + .34, y0 + j, .266), .0035, CHROME, 4)
            k.box((.060, .034, .020), (x0 + .28, y0 + .29, .272), CHROME, bevel=.003)
            k.box((.62, .012, .46), (x0, y0 + .006, -.01), PAPER.of("d8c8a0"), bevel=0)                    # shavings
            for i in range(14):
                k.box((.024, .003, .012), (x0 + k.r.uniform(-.28, .28), y0 + .014, k.r.uniform(-.2, .2)), PAPER.of("c8a868"), (k.r.uniform(-20, 20), k.r.uniform(0, 180), 0), bevel=0, fine=1)
            q = (r * 2 + c + n * 3) % 6
            if q != 4:
                kind = (0, 1, 2, 0, 0, 1)[q]
                creature(k, x0 + (-.08 if c else .06), y0 + .012, .04, ("8a5a2a", "d8d2c0", "3a2a20", "2a2a2c", "a86a30", "7a7a7a")[q], kind, (30, -40, 80, -15, 0, 140)[q])
            k.lathe([(0, .004), (.036, .004), (.046, .030), (.042, .031), (.034, .010), (0, .010)], (x0 + .20, y0 + .012, .13), CHROME, sides=14)
            k.lathe([(0, 0), (.022, 0), (.022, .12), (.012, .14)], (x0 - .24, y0 + .20, .235), GLASS.of("9ac0d0"), sides=10, fine=1)
            k.box((.15, .055, .003), (x0 - .12, y0 + .505, .272), WHITE, bevel=0)
            k.text(("PUMPKIN", "SNOW", "MOP", "ADMIRAL", "ADOPTED!", "GREG")[q], .026, (x0 - .12, y0 + .505, .2742), BLACK, font=HAND, depth=0, fine=1, res=1)


@f_("tank_wall", 1)
def tank_wall(k, n):
    """Four small oceans with a pump."""
    from .signs import fish
    for x in (-.86, 0, .86):
        k.box((.08, 1.9, .50), (x, .95, -.02), BLACK, bevel=.003)
    for y, h in ((.25, .50), (1.10, .24), (1.79, .22)):
        k.box((1.8, h, .50), (0, y, -.02), BLACK, bevel=.003)
    for i in range(4):
        x, y = (-.43, .43)[i % 2], (.75, 1.45)[i // 2]
        k.box((.80, .46, .006), (x, y, -.235), glow(("0c4a6a", "0c5a4a", "143a7a", "0c4a5a")[i], 1.0), bevel=0)
        k.box((.80, .030, .44), (x, y - .215, 0), PAPER.of(("c8a868", "3a5a8a", "8a7a5a", "b85a7a")[i]), bevel=0)
        for j in range(22):
            k.ball(.012, (x + k.r.uniform(-.37, .37), y - .198, k.r.uniform(-.16, .20)), PAPER.of(("d8b878", "4a7ac0", "6a5a40", "e88aa8")[i]).shade(k.r.uniform(.7, 1.2)), 5, fine=0 if j < 8 else 1)
        for j in range(5):                                    # weed
            a = x - .32 + j * .16 + k.r.uniform(-.03, .03)
            zz = k.r.uniform(-.17, .06)
            h = k.r.uniform(.16, .32)
            k.tube([(a, y - .20, zz), (a + .02, y - .20 + h * .4, zz), (a - .015, y - .20 + h * .75, zz + .01), (a + .01, y - .20 + h, zz)], [.010, .013, .010, .002], PAINT.of(("2f8a3c", "5a9a2c", "8a3a3a")[j % 3]), 5, flat=.3)
        if i == 0:                                            # a castle, naturally
            k.box((.12, .12, .08), (x + .16, y - .14, .0), CONCRETE, bevel=.003)
            for s in (-1, 1):
                k.cyl(.032, .18, (x + .16 + s * .065, y - .11, 0), CONCRETE, sides=10)
        elif i == 3:
            k.lathe([(0, 0), (.05, .02), (.06, .06), (.03, .10), (0, .11)], (x - .10, y - .20, .02), CONCRETE.shade(.6), sides=9)
        for j in range((7, 9, 5, 8)[i]):
            c = (("e87a1c", "f0ece0"), ("3ac0e0", "e83a5a"), ("e8c02a", "2a3ae0"), ("d83a2a", "e8a02a"))[i][j % 2]
            f = 1 if j % 3 else -1
            k.push((x + k.r.uniform(-.30, .30), y + k.r.uniform(-.12, .17), k.r.uniform(-.12, .17)), (0, k.r.uniform(-25, 25), k.r.uniform(-8, 8)))
            k.cut([(p[0], p[1]) for p in fish(0, 0, k.r.uniform(.055, .085), f)], .010, (0, 0, 0), glow(c, .55), bevel=.003)
            k.pop()
        for j in range(8):
            k.ball(.005, (x + .34, y - .17 + j * .045, .05 + .01 * math.sin(j * 2)), WHITE, 5, fine=1)
        k.box((.80, .004, .44), (x, y + .195, 0), Mat("chrome", "8ac0d0", glass=True), bevel=0)
        k.box((.80, .46, .005), (x, y, .235), GLASS, bevel=0)
        k.box((.70, .014, .10), (x, y + .222, .05), glow("d8f0ff", 3), bevel=0)
        k.box((.16, .046, .003), (x - .28, y - .262, .234), WHITE, bevel=0, fine=1)
        k.text(("GUPPY 2.50", "TETRA 3", "ANGEL 12", "not for sale")[i], .018, (x - .28, y - .262, .2362), BLACK, font=HAND, depth=0, fine=1, res=1)
    k.tube([(.36, 1.90, -.15), (.36, 1.94, -.12), (-.40, 1.94, -.12), (-.40, 1.90, -.15)], .006, PLASTIC.of("8ac0a0"), 6, fine=1)
    for s in (-1, 1):
        k.box((.80, .38, .010), (s * .43, .26, .235), BLACK.shade(1.6), bevel=.004)
        k.box((.012, .08, .012), (s * .08, .26, .246), CHROME, bevel=.003, fine=1)


@f_("toy_wall", 2)
def toy_wall(k, n):
    """At the height where it works."""
    k.box((1.60, 2.0, .030), (0, 1.0, -.193), B, bevel=0)
    for s in (-1, 1):
        k.box((.035, 2.0, .40), (s * .780, 1.0, 0), A, bevel=.006)
    for i in range(4):
        k.box((1.525, .025, .38), (0, .10 + i * .5, 0), WHITE, bevel=.003)
        k.box((1.525, .040, .006), (0, .095 + i * .5, .192), PAINT.of(("d83a2a", "e8b020", "2a8a4a", "2456a8")[i]), bevel=0)
    cs = ("d83a2a", "2456a8", "e8b020", "2a8a4a", "7a3a9a", "e87a1c")
    names = ("GALAXY VAN", "MR. SPUD?", "ZOOMERS", "DOLL, PLAIN", "ROBO-CRAB", "PUZZLE 999", "SLIME", "TRAIN SET")
    for r in range(4):
        y = .113 + r * .5
        x = -.70
        i = 0
        while x < .50:
            q = (r * 3 + i + n * 2) % 7
            if q in (0, 3, 5):                                # boxed, with a window
                w, h = k.r.uniform(.20, .26), k.r.uniform(.24, .36)
                c = PAINT.of(cs[(i * 2 + r + n) % 6])
                k.box((w, h, .16), (x + w / 2, y + h / 2, .06), c, bevel=.002)
                k.box((w * .70, h * .45, .003), (x + w / 2, y + h * .38, .1405), Mat("paper", "f0ead8"), bevel=0)
                k.text(names[(i + r * 3 + n) % 8], .030, (x + w / 2, y + h * .82, .1415), WHITE, font=HEAVY, depth=0, fine=1, res=1, width=w * .88)
                k.ball(h * .12, (x + w / 2, y + h * .40, .142), PAINT.of(cs[(i + 3) % 6]), 8, squash=(1, 1, .3), fine=1)
                k.box((w * .5, .020, .001), (x + w / 2, y + h * .06, .1412), YELLOW, bevel=0, fine=2)
            else:
                w, t = ((.20, 0), (.16, 1), (.22, 2), (.20, 3), (.24, 4))[{1: 0, 2: 1, 4: 2, 6: 4}.get(q, 3)]
                k.push((x + w / 2, y, .06), (0, -90 if t in (2, 4) and i % 2 else 0, 0), 1.35)
                toy(k, t)
                k.pop()
            x += w + .045
            i += 1


@f_("tv_wall", 2)
def tv_wall(k, n):
    """Six opinions at once."""
    k.box((2.0, 2.1, .040), (0, 1.05, -.175), BLACK, bevel=0)
    k.box((2.0, .43, .36), (0, .225, .0), ROOMWOOD, bevel=.006)
    for i in range(2):
        k.box((.94, .34, .010), (-.49 + i * .98, .22, .183), ROOMWOOD.shade(.85), bevel=.004)
        k.box((.20, .012, .016), (-.49 + i * .98, .345, .192), CHROME, bevel=.003, fine=1)
    shows = ("tv_news", "tv_game", "tv_ad", "tv_game", "tv_static", "tv_news") if n == 0 else ("tv_game", "tv_game", "tv_ad", "tv_news", "tv_ad", "tv_static")
    for i, (x, y, w, h) in enumerate(((-.50, .97, .92, .56), (.50, .97, .92, .56), (-.64, 1.62, .66, .42), (.02, 1.62, .60, .42), (.66, 1.62, .62, .42))):
        k.box((w, h, .050), (x, y, -.105), BLACK, bevel=.005)
        k.pane(w - .03, h - .04, (x, y + .006, -.0790), shows[i], shine=1.6)
        k.ball(.003, (x + w * .42, y - h / 2 + .010, -.079), glow("ff3020", 3), 5, fine=1)
        k.box((.13, .060, .002), (x - w * .34, y - h * .36, -.077), YELLOW, (0, 0, 4), bevel=0)
        k.text(("$899", "$749", "$299", "$199*", "$249")[i], .034, (x - w * .34, y - h * .36, -.0755), RED, (0, 0, 4), font=HEAVY, depth=0, fine=1, res=1)
    k.box((.90, .075, .10), (-.45, .485, .04), BLACK, bevel=.010)             # a sound bar, a game box, remotes
    k.box((.86, .060, .003), (-.45, .485, .0915), Mat("fabric", "26262a"), bevel=0, fine=1)
    k.box((.30, .055, .22), (.35, .470, .02), PLASTIC.of("e8e8ea"), bevel=.010)
    k.box((.060, .006, .003), (.27, .475, .1315), glow("40c0ff", 2), bevel=0, fine=1)
    for i in range(3):
        k.box((.045, .016, .15), (.66 + i * .075, .449, .06), BLACK, (0, k.r.uniform(-20, 20), 0), bevel=.005)
    k.text("*as is", .030, (.40, 1.84, -.150), WHITE, font=HAND, depth=0, fine=1, res=1)


@f_("gadget_table", 2)
def gadget_table(k, n):
    """Everything is on a wire so nobody gets ideas."""
    k.box((1.70, .040, .80), (0, .865, 0), WHITE, bevel=.008)
    for x in (-.78, .78):
        for z in (-.33, .33):
            k.box((.045, .845, .045), (x, .4225, z), STEEL, bevel=.004)
        k.box((.030, .030, .66), (x, .15, 0), STEEL, bevel=.003, fine=1)
    k.box((1.2, .070, .012), (0, .80, .392), PAINT.of("2456a8"), bevel=.002)
    k.text("TRY IT. GENTLY.", .040, (0, .80, .399), WHITE, font=HEAVY, depth=0, fine=1, res=1)
    k.push((-.56, .885, .02), (0, 14, 0), 1.0)
    laptop(k, 0)
    k.pop()
    k.push((-.10, .885, .10), (0, -20, 0))
    headphones(k, 0)
    k.pop()
    for i in range(4):                                        # phones on stands
        x = .22 + i * .15
        k.lathe([(0, 0), (.036, 0), (.034, .008), (.010, .014), (.008, .060), (0, .060)], (x, .885, .16), CHROME, sides=16)
        k.push((x, .955, .170), (-28, 0, 0))
        k.box((.076, .158, .010), (0, 0, 0), PLASTIC.of(("1c1c20", "d8d8da", "b83a5a", "2a4a7a")[(i + n) % 4]), bevel=.004)
        k.pane(.070, .150, (0, 0, .0056), ("phone_home", "phone_lock", "phone_map", "phone")[(i + n) % 4], shine=1.4)
        k.pop()
        k.tube([(x, .892, .13), (x + .02, .888, -.02), (x - .02, .888, -.12)], .0026, WHITE, 5, fine=1)
        k.box((.062, .036, .003), (x, .905, .270), WHITE, (-35, 0, 0), bevel=0)
        k.text(("$199", "$349", "$89", "$12/mo")[i], .016, (x, .9055, .2720), BLACK, (-35, 0, 0), font=HEAVY, depth=0, fine=1, res=1)
    k.lathe([(0, 0), (.055, 0), (.060, .010), (.060, .13), (.052, .145), (0, .147)], (.30, .885, -.20), Mat("fabric", "3a3a3e"), sides=22)       # a speaker that listens
    k.lathe([(.050, .1455), (.040, .1475)], (.30, .885, -.20), glow("40a0ff", 3), sides=22)
    k.box((.13, .095, .055), (.60, .9325, -.20), BLACK, bevel=.012)            # a camera
    k.lathe([(.036, 0), (.036, .040), (.031, .046), (.028, .040), (0, .030)], (.60, .930, -.172), BLACK, (90, 0, 0), sides=20)
    k.cyl(.025, .002, (.60, .930, -.138), Mat("chrome", "2a1a4a"), (90, 0, 0), sides=16, bevel=0)
    k.box((.24, .17, .012), (-.10, .97, -.24), BLACK, (-16, 0, 0), bevel=.004)
    k.pane(.225, .155, (-.10, .9718, -.2338), "phone_map" if n else "tv_ad", (-16, 0, 0), shine=1.3)


@f_("flower_stand", 2)
def flower_stand(k, n):
    """Somebody has done something wrong, or is about to."""
    for y, z in ((.26, .19), (.63, -.16)):
        k.box((1.60, .030, .32), (0, y, z), ROOMWOOD, bevel=.004)
        k.box((1.60, .050, .015), (0, y - .035, z + .155), ROOMWOOD.shade(.85), bevel=.003)
    for s in (-1, 1):
        k.box((.05, .66, .05), (s * .74, .33, -.28), ROOMWOOD.shade(.8), bevel=.004)
        k.box((.05, .66, .05), (s * .74, .33, -.03), ROOMWOOD.shade(.8), bevel=.004)
        k.box((.05, .27, .05), (s * .74, .135, .30), ROOMWOOD.shade(.8), bevel=.004)
    cs = [("b01828", 0), ("e0b020", 1), ("e8e6e0", 2), ("7a3a9a", 3), ("d87a8a", 0), ("d85a1c", 2), ("3a4ac0", 3), ("e8e6e0", 1), ("c02a6a", 0), ("e8a0b0", 2)]
    for i in range(10):
        x, y, z = -.62 + (i % 5) * .31, (.275, .645)[i // 5], (.19, -.16)[i // 5]
        k.lathe([(0, .004), (.076, 0), (.098, .225), (.104, .230), (.096, .232), (.076, .02), (0, .02)], (x, y, z), ZINC if (i + n) % 3 else Mat("ceramic", "2a4a5a"), sides=18)
        bunch(k, x, y + .19, z, *cs[(i * 3 + n * 4) % 10])
        k.box((.080, .050, .003), (x, y + .11, z + .100), WHITE, (-6, 0, 0), bevel=0, fine=1)
        k.text("$%d" % (5 + i * 3 % 11), .030, (x, y + .11, z + .1022), BLACK, (-6, 0, 0), font=HAND, depth=0, fine=1, res=1)
    k.lathe([(0, 0), (.10, 0), (.125, .16), (.128, .165), (.115, .165), (.09, .02), (0, .02)], (.45, 0, .05), PAINT.of("2a7a4a"), sides=16, fine=1)


@f_("flash_wall", 1)
def flash_wall(k, n):
    """Pick one. You will have it longer than the car."""
    k.box((1.60, 1.14, .025), (0, 1.52, -.145), BLACK, bevel=0)
    k.box((1.58, .84, .28), (0, .42, -.01), BLACK, bevel=.006)
    k.box((1.60, .025, .32), (0, .855, 0), STEEL, bevel=.004)
    for i in range(3):
        k.box((.50, .70, .010), (-.525 + i * .525, .43, .134), BLACK.shade(1.8), bevel=.004)
        k.box((.014, .10, .014), (-.32 + i * .525, .55, .146), CHROME, bevel=.003, fine=1)
    red, blk = PAINT.of("b82a20"), PAINT.of("1c1c20")
    from .signs import fish
    for i in range(12):
        x, y = -.65 + (i % 6) * .26, (1.24, 1.60)[i // 6]
        k.push((x, y, -.128), (0, 0, k.r.uniform(-2, 2)))
        k.box((.235, .31, .003), (0, 0, 0), PAPER.shade(k.r.uniform(.9, 1.05)), bevel=0)
        q = i % 6
        if q == 0:                                            # anchor
            k.tube([(0, .09, .003), (0, -.07, .003)], .006, blk, 5, flat=.4)
            k.tube([(-.055, -.02, .003), (-.045, -.06, .003), (0, -.080, .003), (.045, -.06, .003), (.055, -.02, .003)], .006, blk, 5, flat=.4)
            k.box((.07, .010, .003), (0, .055, .003), blk, bevel=0)
        elif q == 1:                                          # heart, with a word
            o = [(.075 * math.sin(t) ** 3, .062 * math.cos(t) - .024 * math.cos(2 * t) - .010 * math.cos(3 * t)) for t in [TAU * j / 26 for j in range(26)]]
            k.cut(o, .002, (0, .01, .003), red, bevel=0)
            k.box((.19, .030, .001), (0, 0, .0052), PAPER, (0, 0, 8), bevel=0)
            k.text("MOM" if i < 6 else "DALE", .024, (0, 0, .0062), blk, (0, 0, 8), font=HEAVY, depth=0, fine=1, res=1)
        elif q == 2:
            k.cut(fish(0, 0, .19), .002, (0, .01, .003), PAINT.of("2a5a7a"), bevel=0)
            for j in range(3):
                k.tube([(-.08 + j * .055, -.08, .003), (-.055 + j * .055, -.07, .003), (-.03 + j * .055, -.08, .003)], .003, blk, 4, fine=1)
        elif q == 3:                                          # dagger
            k.cut([(0, -.10), (.014, -.06), (.014, .03), (-.014, .03), (-.014, -.06)], .002, (0, 0, .003), STEEL, bevel=0)
            k.box((.075, .012, .003), (0, .036, .003), blk, bevel=0)
            k.box((.016, .05, .003), (0, .066, .003), red, bevel=0)
        elif q == 4:                                          # star, nautical
            for j in range(5):
                a, b = TAU * j / 5 + TAU / 4, TAU * (j + .5) / 5 + TAU / 4
                k.cut([(0, 0), (math.cos(b) * .032, math.sin(b) * .032), (math.cos(a) * .085, math.sin(a) * .085)][::-1], .001, (0, 0, .003), blk, bevel=0)
                b = TAU * (j - .5) / 5 + TAU / 4
                k.cut([(0, 0), (math.cos(b) * .032, math.sin(b) * .032), (math.cos(a) * .085, math.sin(a) * .085)], .001, (0, 0, .003), red, bevel=0)
        else:                                                 # a skull that means well
            k.ball(.052, (0, .02, .002), blk, 12, squash=(1, 1, .06))
            k.box((.05, .04, .003), (0, -.035, .003), blk, bevel=0)
            for s in (-1, 1):
                k.ball(.015, (s * .021, .015, .005), PAPER, 8, squash=(1, 1, .1))
        k.text(("No. %d" % (i * 7 + 3)), .011, (.07, -.140, .0022), blk, font=SANS, depth=0, fine=1, res=1)
        k.pop()
    k.box((.22, .12, .16), (-.55, .93, -.02), STEEL, bevel=.010)               # power supply, ink caps, the machine
    k.lathe([(.022, 0), (.020, .012), (0, .013)], (-.55, .94, .06), BLACK, (90, 0, 0), sides=14)
    for i in range(7):
        c = ("1c1c20", "b82a20", "2456a8", "2a8a4a", "e8b020", "7a3a9a", "e8e4d8")[i]
        k.lathe([(0, 0), (.017, 0), (.017, .065), (.006, .078), (.003, .095), (0, .095)], (-.22 + i * .055, .8675, -.06), PLASTIC.of(c), sides=10)
    k.box((.10, .03, .025), (.36, .885, .03), BRASS, (0, 30, 12), bevel=.003)
    for s in (0, 1):
        k.cyl(.014, .032, (.345 + s * .032, .91, .035 - s * .018), RED, sides=12)
    rod(k, (.32, .885, .055), (.24, .872, .10), .008, STEEL, 8)
    k.box((.22, .10, .11), (.62, .9175, .0), PAINT.of("a8c8d8"), bevel=.004)
    k.box((.16, .010, .05), (.62, .972, .0), WHITE, (0, 0, 10), bevel=0)


@f_("treadmill", 1)
def treadmill(k, n):
    """Going nowhere, uphill."""
    k.box((.70, .11, 1.60), (0, .105, 0), BLACK.shade(1.4), bevel=.020)
    k.box((.50, .012, 1.42), (0, .166, .06), RUBBER, bevel=0)
    for i in range(14):
        k.box((.47, .001, .008), (0, .1725, -.60 + i * .10), RUBBER.of("3a3a3c"), bevel=0, fine=1)
    for s in (-1, 1):
        k.box((.090, .022, 1.44), (s * .300, .166, .04), PLASTIC.of("5a5c60"), bevel=.004)
        k.tube([(s * .34, .16, -.56), (s * .355, .70, -.62), (s * .345, 1.24, -.64)], .028, STEEL, 9, flat=1)
        k.tube([(s * .350, 1.05, -.62), (s * .352, 1.09, -.40), (s * .350, 1.06, -.16), (s * .350, 1.00, -.12)], .019, RUBBER, 9)
        k.cyl(.05, .04, (s * .33, .05, .74), RUBBER, (0, 0, 90), sides=14)
    k.box((.62, .20, .30), (0, .155, -.70), BLACK.shade(1.2), bevel=.040)
    k.push((0, 1.26, -.615), (-20, 0, 0))
    k.box((.76, .27, .055), (0, 0, 0), BLACK, bevel=.020)
    k.box((.34, .15, .002), (0, .028, .0285), Mat("chrome", "0c1a16"), bevel=0)
    for i, (t, x) in enumerate((("4.0", -.10), ("12", .0), ("23:41", .095))):
        k.text(t, .036, (x, .045, .0302), glow("ff4020", 2.5), font=HEAVY, depth=0, fine=0, res=1)
        k.text(("MPH", "KCAL", "LEFT")[i], .012, (x, .010, .0302), glow("ff4020", 1.2), font=SANS, depth=0, fine=1, res=1)
    for i in range(6):
        k.box((.030, .016, .004), (-.10 + i * .04, -.075, .029), PLASTIC.of("8a8c90" if i else "c82a20"), bevel=.002, fine=1)
    for s in (-1, 1):
        k.lathe([(.045, 0), (.045, .010), (.038, .010), (.036, .002), (0, .002)], (s * .27, 0, .028), BLACK.shade(1.5), (90, 0, 0), sides=16, fine=1)
    k.pop()
    k.tube([(0, 1.16, -.55), (.02, 1.05, -.50), (.05, 1.0, -.45)], .003, RED, 5, fine=1)
    k.soft((.30, .030, .13), (.350, 1.085, -.36), Mat("knit", "d8dcd8"), (0, 90, 0), puff=.3, round_=.5, n=5)


def dumbbell(k, x, y, z, r, turn=0):
    k.push((x, y, z), (90, 0, turn))
    k.cyl(.014, .28, (0, 0, 0), CHROME, sides=10)
    for s in (-1, 1):
        k.lathe([(0, -.045), (r * .86, -.045), (r, -.033), (r, .033), (r * .86, .045), (0, .045)], (0, s * .105, 0), RUBBER, sides=8, angle=20)
        k.lathe([(0, 0), (r * .55, 0)], (0, s * .1505, 0), CHROME, (0 if s > 0 else 180, 0, 0), sides=12, fine=1)
    k.pop()


@f_("weights", 1)
def weights(k, n):
    """Put them back. (They are not back.)"""
    for s in (-1, 1):
        k.box((.05, 1.0, .06), (s * .77, .5, -.10), BLACK, bevel=.005)
        k.box((.05, .06, .52), (s * .77, .03, 0), BLACK, bevel=.005)
        for y in (.30, .80):
            k.box((.045, .045, .42), (s * .765, y, .0), BLACK, (-14, 0, 0), bevel=.004)
    for y in (.30, .80):
        for z in (-.115, .115):
            k.box((1.52, .012, .075), (0, y + .025 - z * .249, z), STEEL, (14, 0, 0), bevel=.003)
    for r in range(2):
        for i in range(8):
            if (r, i) == (1, 5):
                continue
            q = .085 - i * .004 if r == 0 else .062 - i * .004
            dumbbell(k, -.64 + i * .183, .325 + r * .50 + q, .0, q)
    dumbbell(k, .30, .058, .16, .058, 0)
    k.box((.60, .10, .006), (0, .985, -.095), YELLOW, bevel=.001)
    k.text("RE-RACK. YOUR MOTHER DOESN'T.", .034, (0, .985, -.0910), BLACK, font=HEAVY, depth=0, res=1, width=.55, fine=1)
    k.box((1.5, .040, .03), (0, .93, -.10), BLACK, bevel=.003)


@f_("bench_press", 1)
def bench_press(k, n):
    red = PAINT.of("a82a20")
    k.soft((.31, .095, 1.22), (0, .455, .08), Mat("vinyl", "1c1c1e"), puff=.12, round_=.35, n=8)
    k.box((.06, .06, 1.24), (0, .375, .06), red, bevel=.006)
    for z in (.52, -.40):
        k.box((.06, .35, .06), (0, .19, z), red, bevel=.006)
    k.box((.52, .05, .06), (0, .025, .56), red, bevel=.006)
    k.box((1.08, .05, .06), (0, .025, -.45), red, bevel=.006)
    for s in (-1, 1):
        k.box((.060, 1.12, .060), (s * .50, .58, -.45), red, bevel=.006)
        k.tube([(s * .50, 1.12, -.42), (s * .50, 1.02, -.425), (s * .50, 1.02, -.375), (s * .50, 1.085, -.365)], .013, CHROME, 7)
        k.box((.050, .030, .20), (s * .52, .025, -.52), RUBBER, bevel=.004)
        for i, (x, r, w) in enumerate(((.66, .215, .038), (.70, .215, .034), (.74, .150, .026))):
            k.push((s * x, 1.055, -.40), (0, 0, 90))
            k.lathe([(.030, -w / 2), (r * .55, -w / 2), (r * .62, -w / 2 + .008), (r * .88, -w / 2 + .008), (r * .92, -w / 2), (r, -w / 2 + .003), (r, w / 2 - .003), (r * .92, w / 2), (r * .88, w / 2 - .008), (r * .62, w / 2 - .008), (r * .55, w / 2), (.030, w / 2)], (0, 0, 0), CAST, sides=30)
            k.pop()
        k.text("45", .055, (s * .7185, 1.055 + .140, -.40), WHITE, (0, s * 90, 0), font=HEAVY, depth=0, fine=1, res=1)
        k.cyl(.030, .030, (s * .775, 1.055, -.40), CHROME, (0, 0, 90), sides=12)
    rod(k, (-.84, 1.055, -.40), (.84, 1.055, -.40), .0145, CHROME, 12)
    k.soft((.16, .020, .30), (.10, .512, .34), Mat("knit", "d8dcd8"), (0, 20, 0), puff=.3, round_=.5, n=5)
    k.lathe([(0, 0), (.036, 0), (.036, .19), (.022, .215), (.022, .235), (0, .238)], (.36, 0, .30), PLASTIC.of("2a6ab0"), sides=14)


@f_("medicine", 1)
def medicine(k, n):
    """Locked. The key is on a hook next to it."""
    k.box((1.20, .98, .38), (0, .49, -.02), WHITE, bevel=.006)
    for s in (-1, 1):
        k.box((.56, .86, .012), (s * .292, .49, .176), WHITE.shade(.95), bevel=.005)
        k.box((.014, .12, .018), (s * .05, .62, .190), CHROME, bevel=.003)
        k.box((.030, 1.02, .38), (s * .585, 1.49, -.02), WHITE, bevel=.003)
    k.box((1.20, .030, .38), (0, 1.985, -.02), WHITE, bevel=.003)
    k.box((1.16, 1.0, .010), (0, 1.48, -.200), glow("dce8ec", .35), bevel=0)
    names = ("painkiller", "cold_meds", "vitamins", "bandages")
    for r in range(3):
        y = .985 + r * .33
        if r:
            k.box((1.14, .008, .32), (0, y - .004, -.03), GLASS, bevel=0)
        x = -.54
        while x < .48:
            q = k.r.randint(0, 5)
            if q < 3:
                w, h = k.r.uniform(.07, .10), k.r.uniform(.10, .15)
                for d in range(2):
                    k.box((w, h, .05), (x + w / 2, y + h / 2, .06 - d * .09), WHITE.shade(k.r.uniform(.85, 1)), bevel=.001, fine=0 if d == 0 else 1)
                k.pane(w * .96, h * .96, (x + w / 2, y + h / 2, .0862), names[k.r.randint(0, 3)])
            else:
                w = .060
                c = ("c8641c", "e8e4d8", "2a5a8a")[q - 3]
                for d in range(2):
                    k.lathe([(0, 0), (.026, 0), (.027, .075), (.020, .085), (.022, .088), (.022, .108), (0, .110)], (x + w / 2, y, .05 - d * .08), PLASTIC.of(c), sides=12, fine=0 if d == 0 else 1)
                    k.lathe([(.0272, .015), (.0276, .060)], (x + w / 2, y, .05 - d * .08), WHITE, sides=12, fine=1)
            x += w + k.r.uniform(.012, .05)
    for s in (-1, 1):
        k.box((.555, .985, .006), (s * .285, 1.485, .168), GLASS, bevel=0)
        k.box((.012, .985, .014), (s * .008, 1.485, .172), CHROME, bevel=.002)
    k.lathe([(.012, 0), (.012, .008), (0, .009)], (.030, 1.45, .176), CHROME, (90, 0, 0), sides=12, fine=1)
    k.box((.12, .12, .003), (-.40, .75, .1838), WHITE, bevel=0)
    k.box((.085, .028, .002), (-.40, .75, .1862), RED, bevel=0)
    k.box((.028, .085, .002), (-.40, .75, .1862), RED, bevel=0)


@f_("card_table", 1)
def card_table(k, n):
    """Friendly game. Bring money."""
    k.push((0, 0, 0), (0, 0, 0), .862)
    poker_table(k, 0)
    k.pop()
    for i, (x, z, nm) in enumerate(((-.55, .30, "whiskey_rye"), (.62, -.28, "beer_brown"))):
        bottle(k, nm, (x, .665, z), 30 * i, .5)
    k.lathe([(0, 0), (.055, 0), (.060, .022), (.052, .024), (.046, .010), (0, .008)], (.20, .665, .32), GLASS.of("8a7a5a"), sides=18)
    for i in range(5):
        a = i * 1.7
        k.tube([(.20 + math.cos(a) * .02, .680, .32 + math.sin(a) * .02), (.20 + math.cos(a) * .055, .692, .32 + math.sin(a) * .055)], .0038, PAPER.of("e8e0d0"), 5, fine=1)


@f_("ice_case", 2)
def ice_case(k, n):
    """Twelve kinds. People want vanilla."""
    k.box((1.80, .78, .70), (0, .43, -.03), WHITE, bevel=.015)
    k.box((1.76, .06, .66), (0, .03, -.03), BLACK, bevel=0)
    k.box((1.70, .30, .008), (0, .56, .325), B, bevel=.003)
    k.text(("OYSTER BAY CREAMERY", "TWO SCOOPS MINIMUM")[n], .110, (0, .56, .3315), WHITE, font=HEAVY, depth=.002, width=1.5, res=2)
    k.box((1.80, .020, .66), (0, .80, -.02), STEEL, bevel=.003)
    cs = ("f0e4c0", "e8889a", "f0f0ec", "7ac09a", "4a2414", "b8783a", "e8b840", "a8304a", "c8b08a", "8a6ab0", "5a8ac0", "d8a88a")
    names = ("vanilla", "berry", "coconut", "mint chip", "dark", "salt caramel", "mango", "cherry", "coffee", "lavender", "blue", "peach")
    for i in range(12):
        x, z = -.735 + (i % 6) * .294, (.155, -.180)[i // 6]
        c = Mat("foam", cs[i])
        for s in (-1, 1):
            k.box((.262, .055, .006), (x, .835, z + s * .150), STEEL, bevel=0)
            k.box((.006, .055, .300), (x + s * .131, .835, z), STEEL, bevel=0)
        f = (i * 7 % 5) / 5
        k.sheet(.252, .292, lambda u, v, f=f, i=i: .030 - f * .012 * (v > 0) + .010 * math.sin(u * 5 + i) * math.cos(v * 6 + i * 2) + .006 * math.sin(u * 13 + v * 9), (x, .820, z), c, nx=9, nz=9, both=False)
        for j in range(5):
            k.ball(k.r.uniform(.006, .012), (x + k.r.uniform(-.10, .10), .858, z + k.r.uniform(-.12, .12)), c.shade(.45 if i not in (4,) else 2), 5, fine=1)
        if i % 3 == 0:
            k.push((x + .03, .868, z + .02), (0, 40 * i, 20))
            rod(k, (0, 0, 0), (.16, .03, 0), .010, BLACK, 8)
            k.ball(.030, (-.02, -.008, 0), CHROME, 12, squash=(1, .7, 1))
            k.pop()
        k.box((.13, .040, .002), (x, .885 if i > 5 else .868, z + (.145 if i > 5 else .152)), WHITE, (-20, 0, 0), bevel=0)
        k.text(names[i], .021, (x, .8855 if i > 5 else .8685, z + (.147 if i > 5 else .154)), BLACK, (-20, 0, 0), font=HAND, depth=0, fine=1, res=1, width=.118 if len(names[i]) > 7 else None)
    prof = [(.325, .80), (.365, .98), (.30, 1.14), (.10, 1.225), (-.10, 1.235)]
    for (z0, y0), (z1, y1) in zip(prof, prof[1:]):            # curved glass
        a = math.degrees(math.atan2(z1 - z0, y1 - y0))
        k.box((1.76, math.hypot(z1 - z0, y1 - y0), .006), (0, (y0 + y1) / 2, (z0 + z1) / 2), GLASS, (a, 0, 0), bevel=0)
    for s in (-1, 1):
        k.cut([(.32, .80), (.36, .98), (.295, 1.14), (.10, 1.225), (-.10, 1.235), (-.10, .80)][::-1], .008, (s * .885, 0, 0), GLASS, (0, -90, 0), bevel=0)
    k.box((1.80, .022, .12), (0, 1.235, -.15), STEEL, bevel=.003)
    for i in range(3):
        for j in range(8):
            k.lathe([(.006, 0), (.024, .085), (.030, .110), (.027, .110)], (-.30 + i * .10, 1.247 + j * .016, -.16), Mat("crust", "d8a050"), sides=10, fine=0 if j in (0, 7) else 1) if j < 1 else None
    small_plant(k, .62, 1.246, -.15, .7)


@f_("magazines", 1)
def magazines(k, n):
    """This is not a library."""
    k.box((1.20, 1.75, .030), (0, .875, -.180), ROOMWOOD, bevel=.004)
    for s in (-1, 1):
        k.cut([(-.19, 0), (.18, 0), (.18, .28), (-.10, 1.62), (-.19, 1.75)], .024, (s * .588, 0, 0), ROOMWOOD, (0, -90, 0), bevel=.003)
    names = ["mag_%d" % i for i in range(12)]
    for r in range(4):
        y, z = .22 + r * .375, .125 - r * .070
        k.box((1.155, .012, .080), (0, y, z), STEEL, bevel=.002)
        rod(k, (-.575, y + .085, z + .044), (.575, y + .085, z + .044), .004, CHROME, 6)
        k.box((1.155, .32, .005), (0, y + .16, z - .045), ROOMWOOD.shade(.8), (-10, 0, 0), bevel=0)
        for i in range(5):
            q = names[(r * 5 + i * 1) % 12]
            for j in range(3):
                k.push((-.455 + i * .2275 + j * .005, y + .148 + j * .003, z + .008 - j * .011), (-10, 0, k.r.uniform(-1.5, 1.5)))
                k.box((.205, .275, .004), (0, 0, 0), PAPER, bevel=0, fine=0 if j == 0 else 1)
                if j == 0:
                    k.pane(.203, .273, (0, 0, .0024), q, gloss=.6)
                k.pop()
    k.box((1.155, .10, .012), (0, 1.685, -.135), PAINT.of("b8281c"), bevel=.002)
    k.text("READ IT? BUY IT.", .058, (0, 1.685, -.128), WHITE, font=HEAVY, depth=0, res=1, width=.95)


@f_("cat_tree", 1)
def cat_tree(k, n):
    """Cost more than the couch."""
    k.box((.58, .055, .58), (0, .028, 0), Mat("carpet", "b8a888"), bevel=.012)
    for x, z, h in ((-.12, -.10, 1.49), (.20, .12, .68)):
        k.cyl(.045, h, (x, h / 2 + .05, z), RAW.of("c8a468"), sides=14, bevel=0)
        for i in range(int(h / .035)):
            k.tube([(x + math.cos(TAU * j / 8) * .049, .07 + i * .035, z + math.sin(TAU * j / 8) * .049) for j in range(8)], .006, RAW.of("d8b880"), 4, close=True, fine=1)
    k.box((.36, .32, .34), (.08, .22, .07), Mat("carpet", "b8a888"), bevel=.030)
    k.cyl(.095, .004, (.08, .21, .2415), HOLE, (90, 0, 0), sides=20, bevel=0)
    k.box((.46, .045, .40), (.06, .72, .03), Mat("carpet", "a89878"), bevel=.015)
    k.lathe([(0, 1.53), (.17, 1.53), (.20, 1.56), (.205, 1.61), (.185, 1.615), (.165, 1.565), (0, 1.555)], (-.12, 0, -.10), Mat("carpet", "b8a888"), sides=22)
    k.tube([(.22, .70, .20), (.225, .60, .21), (.22, .52, .20)], .002, FABRIC.of("d8d0b8"), 4)
    k.ball(.026, (.22, .50, .20), Mat("carpet", "d83a2a"), 9)
    creature(k, -.12, 1.555, -.10, "a8642c", 0, 35)


@f_("coats", 2)
def coats(k, n):
    """Everyone's here."""
    m = ROOMWOOD
    k.lathe([(.024, .05), (.024, .20), (.030, .24), (.022, .28), (.022, 1.62), (.032, 1.66), (.020, 1.72), (.030, 1.76), (0, 1.80)], (0, 0, 0), m, sides=14)
    for i in range(4):
        a = TAU * (i + .5) / 4
        c, s = math.cos(a), math.sin(a)
        k.tube([(0, .20, 0), (c * .12, .14, s * .12), (c * .20, .02, s * .20), (c * .23, .015, s * .23)], .016, m, 8)
        k.tube([(0, 1.62, 0), (c * .08, 1.60, s * .08), (c * .14, 1.66, s * .14), (c * .15, 1.71, s * .15)], .010, m, 7)
        k.ball(.015, (c * .15, 1.715, s * .15), m, 9)
    for i, c in enumerate((("4a4a30", "1c2a3a", "8a2a24"), ("6a5a40", "2a2a2c", "3a5a4a"))[n]):
        a = TAU * (i + .5) / 4
        k.push((math.cos(a) * .135, .10 - .02 * i, math.sin(a) * .135), (0, -math.degrees(a), 0))
        garment(k, 0, 1.62, 0, c, ("coat", "coat", "shirt")[i], .052)
        k.pop()
    a = TAU * 3.5 / 4
    k.push((math.cos(a) * .13, 1.70, math.sin(a) * .13), (22, 0, -10))
    k.lathe([(.145, .0), (.150, .004), (.085, .012), (.080, .070), (.060, .095), (0, .085)], (0, 0, 0), FABRIC.of(("3a2a1c", "2a2c30")[n]), sides=22, squash=(1, .85))
    k.lathe([(.0835, .016), (.0820, .036)], (0, 0, 0), FABRIC.of("8a2a24"), sides=22, squash=(1, .85), fine=1)
    k.pop()
    k.tube([(math.cos(a) * .15, 1.66, math.sin(a) * .15), (math.cos(a) * .18, 1.40, math.sin(a) * .18), (math.cos(a) * .17, 1.08, math.sin(a) * .17)], [.022, .030, .026], Mat("knit", "b8862a"), 7, flat=.5)


@f_("bike_in", 3)
def bike_in(k, n):
    """Leaning on the wall because of the last one."""
    m = PAINT.of(("a82a24", "2a6a7a", "d8a828")[n])
    k.push((0, 0, 0), (-3, 0, 0))
    R = .335
    axles = ((-.52, R), (.50, R))
    for x, y in axles:
        k.push((x, y, 0), (90, 0, 0))
        k.lathe([(R - .030, -.014), (R - .006, -.015), (R, 0), (R - .006, .015), (R - .030, .014)], (0, 0, 0), RUBBER, sides=40)
        k.lathe([(R - .044, -.010), (R - .028, -.012), (R - .028, .012), (R - .044, .010)], (0, 0, 0), CHROME, sides=36)
        k.cyl(.020, .085, (0, 0, 0), CHROME, sides=12)
        for i in range(28 if k.lod == 0 else 12 if k.lod == 1 else 0):
            a = TAU * i / (28 if k.lod == 0 else 12)
            b = a + (.35 if i % 2 else -.35)
            rod(k, (math.cos(b) * .018, .026 if i % 4 < 2 else -.026, math.sin(b) * .018), (math.cos(a) * (R - .04), 0, math.sin(a) * (R - .04)), .0011, CHROME, 3)
        k.pop()
    bb, seat, head, headlow = (-.08, .30), (-.22, .80), (.33, .86), (.365, .73)
    P = lambda p, z=0: (p[0], p[1], z)
    for a, b, r in ((bb, seat, .016), (seat, head, .015), (bb, headlow, .018), (head, headlow, .020)):
        rod(k, P(a), P(b), r, m, 12)
    for s in (-1, 1):
        rod(k, (-.52, R, s * .055), (-.08, .30, s * .030), .009, m, 8)
        rod(k, (-.52, R, s * .055), (-.215, .78, s * .018), .008, m, 8)
        k.tube([(.375, .69, s * .035), (.395, .60, s * .050), (.50, R, s * .055)], [.013, .012, .008], m, 8)
    k.box((.05, .035, .090), (.372, .705, 0), m, bevel=.008)
    rod(k, P(seat), (-.25, .92, 0), .012, CHROME, 10)
    k.soft((.27, .050, .145), (-.255, .955, 0), LEATHER.of("2a1c14"), puff=.3, round_=.6, n=6)
    rod(k, P(head), (.315, .955, 0), .013, CHROME, 10)
    rod(k, (.315, .955, 0), (.375, .975, 0), .013, CHROME, 10)
    k.tube([(.36, 1.00, -.27), (.40, .99, -.19), (.378, .975, -.05), (.378, .975, .05), (.40, .99, .19), (.36, 1.00, .27)], .011, CHROME, 9)
    for s in (-1, 1):
        k.tube([(.33, 1.005, s * .30), (.365, 1.00, s * .19)], .015, RUBBER, 9)
        k.tube([(.41, .99, s * .18), (.43, .965, s * .21), (.41, .96, s * .27)], .004, CHROME, 5, fine=1)
        k.tube([(.41, .98, s * .17), (.46, .93, s * .08), (.40, .80, s * .02), (.36, .66, 0)], .0025, BLACK, 5, fine=1)
    k.lathe([(.085, -.002), (.092, 0), (.085, .002), (.070, .001), (.070, -.001)], (-.08, .30, .045), CHROME, (90, 0, 0), sides=28)
    for i in range(5):
        a = TAU * i / 5
        rod(k, (-.08, .30, .045), (-.08 + math.cos(a) * .073, .30 + math.sin(a) * .073, .045), .005, CHROME, 5, fine=1)
    k.lathe([(0, -.004), (.040, -.003), (.044, 0), (.040, .003), (0, .004)], (-.52, R, .045), CAST, (90, 0, 0), sides=16)
    k.tube([(-.52, R + .043, .045), (-.08, .30 + .088, .045)], .0045, CAST, 5)
    k.tube([(-.52, R - .043, .045), (-.08, .30 - .088, .045)], .0045, CAST, 5)
    for s in (-1, 1):                                         # cranks, pedals
        rod(k, (-.08, .30, s * .055), (-.08 + s * .10, .30 - s * .13, s * .065), .008, CHROME, 7)
        k.box((.085, .020, .080), (-.08 + s * .10, .30 - s * .13, s * .110), BLACK, bevel=.004)
    rod(k, (-.14, .30, -.02), (-.24, .005, -.13), .007, CAST, 6)
    k.text(("HERON", "GULLWING", "KESTREL")[n], .024, (.13, .565, .0195), WHITE, (0, 0, 40), font=HEAVY, depth=0, fine=1, res=1)
    k.lathe([(0, 0), (.034, 0), (.036, .15), (.022, .175), (.022, .195), (0, .197)], (.06, .43, .045), PLASTIC.of("d8dcd8"), (0, 0, -47), sides=12, fine=1)
    k.pop()


@f_("dish_shelf", 1)
def dish_shelf(k, n):
    """The good plates. Nobody has been good enough yet."""
    k.box((1.40, .85, .38), (0, .455, 0), ROOMWOOD, bevel=.006)
    k.box((1.42, .035, .41), (0, .895, .0), ROOMWOOD, bevel=.006)
    for i in range(3):
        x = -.455 + i * .455
        k.box((.42, .17, .014), (x, .765, .194), ROOMWOOD.shade(.92), bevel=.004)
        k.box((.42, .54, .014), (x, .375, .194), ROOMWOOD.shade(.92), bevel=.004)
        k.box((.30, .42, .006), (x, .375, .201), ROOMWOOD.shade(1.05), bevel=.003, fine=1)
        for y in (.765, .60):
            k.ball(.014, (x if y > .7 else x + (.15 if i < 2 else -.15), y, .214), BRASS, 9)
    k.box((1.40, 1.05, .025), (0, 1.43, -.185), ROOMWOOD.shade(.85), bevel=0)
    for s in (-1, 1):
        k.box((.025, 1.05, .26), (s * .688, 1.43, -.065), ROOMWOOD, bevel=.003)
    for y in (1.29, 1.63, 1.945):
        k.box((1.38, .022, .25), (0, y, -.065), ROOMWOOD, bevel=.003)
    cs = ("2a4a7a", "e8e4d8")
    for r in range(2):
        y = 1.301 + r * .34
        rod(k, (-.67, y + .018, .005), (.67, y + .018, .005), .005, ROOMWOOD, 5, fine=1)
        for i in range(6):
            x = -.55 + i * .22
            k.push((x, y + .110, -.115), (-10, 0, 0))
            c = Mat("ceramic", "ece8dc")
            k.lathe([(0, .004), (.060, .004), (.085, .016), (.106, .020), (.106, .023), (.084, .021), (.060, .010), (0, .009)], (0, 0, 0), c, (90, 0, 0), sides=26)
            k.lathe([(.086, .0222), (.101, .0238)], (0, 0, 0), PAINT.of("2a4a7a" if r == 0 else "8a2a24"), (90, 0, 0), sides=26)
            if i % 2 == 0:
                k.lathe([(.0, .0100), (.030, .0104)], (0, 0, 0), PAINT.of("2a4a7a" if r == 0 else "8a2a24"), (90, 0, 0), sides=7, fine=1)
            k.pop()
    for i in range(5):                                        # cups on hooks, a teapot
        x = -.50 + i * .25
        k.tube([(x, 1.278, .02), (x, 1.262, .02), (x + .012, 1.255, .02)], .0025, BRASS, 4, fine=1)
        k.lathe([(0, 0), (.022, 0), (.036, .040), (.038, .056), (.035, .056), (.020, .006)], (x + .01, 1.180, .02), Mat("ceramic", cs[i % 2]), (0, 0, 28), sides=16)
    k.lathe([(0, 0), (.045, 0), (.078, .045), (.072, .090), (.035, .115), (.030, .122), (.010, .128), (.012, .140), (0, .145)], (-.40, .913, .02), Mat("ceramic", "2a4a7a"), sides=24)
    k.tube([(-.33, .955, .02), (-.29, .975, .02), (-.265, 1.02, .02)], [.016, .012, .008], Mat("ceramic", "2a4a7a"), 8)
    k.tube([(-.47, .99, .02), (-.52, 1.00, .02), (-.525, .955, .02), (-.475, .935, .02)], .006, Mat("ceramic", "2a4a7a"), 7)
    for i in range(6):
        k.lathe([(0, .004), (.050, .004), (.082, .018), (.082, .021), (.048, .008), (0, .008)], (.05, .913 + i * .009, .02), Mat("ceramic", "ece8dc"), sides=22, fine=0 if i in (0, 5) else 1)
    k.lathe([(0, 0), (.050, 0), (.095, .060), (.105, .085), (.098, .086), (.045, .010), (0, .010)], (.42, .913, .02), WOOD.of("a86a34"), sides=24)
    for i in range(4):
        a = i * 1.6
        k.ball(.035, (.42 + math.cos(a) * .040, .965 + (i == 3) * .035, .02 + math.sin(a) * .040), PLASTIC.of(("b8281c", "d87a1c", "7aa02c", "e0c030")[i]), 10)


@f_("noodle_bar", 1)
def noodle_bar(k, n):
    """Eat, slurp, leave room for the next one."""
    k.box((2.40, .055, .60), (0, 1.00, -.10), ROOMWOOD, bevel=.012)
    k.box((2.30, .94, .28), (0, .48, -.20), A, bevel=.004)
    for i in range(12):
        k.box((.012, .90, .008), (-1.10 + i * .20, .48, -.057), A.shade(.7), bevel=0, fine=1)
    rod(k, (-1.10, .22, .02), (1.10, .22, .02), .018, BRASS, 10)
    for x in (-.9, 0, .9):
        rod(k, (x, .22, .02), (x, .22, -.07), .012, BRASS, 8, fine=1)
    for x in (-.80, 0, .80):                                  # stools
        k.lathe([(0, 0), (.150, 0), (.155, .010), (.060, .030), (.026, .045), (.026, .62), (0, .62)], (x, 0, .24), CHROME, sides=20)
        k.lathe([(0, .62), (.140, .62), (.155, .635), (.155, .675), (.135, .695), (0, .700)], (x, 0, .24), Mat("vinyl", "9a2a22"), sides=22)
        k.lathe([(.1565, .640), (.1580, .655), (.1565, .670)], (x, 0, .24), CHROME, sides=22, fine=1)
    y = 1.028
    for i, x in enumerate((-.85, .10, .95)):
        k.lathe([(0, 0), (.026, 0), (.028, .080), (.012, .105), (.010, .118), (0, .118)], (x, y, -.26), PLASTIC.of("7a1c14" if i % 2 == 0 else "1c1410"), sides=12)
        k.lathe([(0, 0), (.032, 0), (.034, .12), (.030, .12), (.028, .01), (0, .01)], (x + .10, y, -.26), WOOD.of("6a3c1e"), sides=14)
        for j in range(7):
            a = j * 1.9
            rod(k, (x + .10 + math.cos(a) * .010, y + .01, -.26 + math.sin(a) * .010), (x + .10 + math.cos(a) * .026, y + .21, -.26 + math.sin(a) * .026), .0028, RAW.of("c8a468"), 4, fine=0 if j < 4 else 1)
        k.box((.11, .075, .075), (x + .22, y + .038, -.26), CHROME, bevel=.006, fine=1)
        k.box((.09, .020, .012), (x + .22, y + .040, -.219), WHITE, bevel=0, fine=1)
    for i, x in enumerate((-.42, .72)):                       # two bowls, one finished
        c = Mat("ceramic", ("1c2a4a", "a82a20")[i])
        k.lathe([(0, 0), (.044, 0), (.046, .010), (.095, .062), (.102, .078), (.096, .078), (.085, .055), (.040, .014), (0, .013)], (x, y, .02), c, sides=28)
        if i == 0:
            k.lathe([(0, .060), (.088, .060)], (x, y, .02), Mat("chrome", "b8782a"), sides=22)
            for j in range(9):
                a = j * .8
                k.tube([(x + math.cos(a + q * .5) * (.030 + q * .009), y + .064 + .006 * math.sin(q * 2 + j), .02 + math.sin(a + q * .5) * (.030 + q * .009)) for q in range(5)], .0032, PAPER.of("e8c880"), 4, fine=0 if j < 5 else 1)
            for s in (-1, 1):
                k.ball(.022, (x + s * .024, y + .066, .055), WHITE, 10, squash=(1, .6, 1.2))
                k.ball(.011, (x + s * .024, y + .0755, .055), PLASTIC.of("e8961c"), 8, squash=(1, .5, 1.1))
            k.box((.055, .070, .002), (x - .06, y + .095, -.04), PAINT.of("16241a"), (-12, 20, 0), bevel=0)
            for j in range(9):
                k.ball(.005, (x + k.r.uniform(-.06, .06), y + .070, .02 + k.r.uniform(-.06, .06)), PAINT.of("4a9a3a"), 5, fine=1)
        else:
            k.lathe([(0, .018), (.055, .026)], (x, y, .02), Mat("chrome", "8a5a22"), sides=18)
        for s in (0, 1):
            rod(k, (x + .13, y + .005, -.08 + s * .012), (x + .15 + s * .01, y + .005, .14), .0032, RAW.of("c8a468"), 5)
    k.push((-.12, y, -.30), (0, 0, 0))                        # a cat that waves at money
    k.soft((.075, .085, .06), (0, .043, 0), Mat("ceramic", "f0ece0"), puff=.5, round_=.7, n=6)
    k.ball(.034, (0, .110, 0), Mat("ceramic", "f0ece0"), 14)
    for s in (-1, 1):
        k.cut([(-.011, 0), (.011, 0), (0, .020)], .008, (s * .020, .134, 0), Mat("ceramic", "e89a8a"), bevel=.001)
        k.ball(.004, (s * .013, .114, .031), BLACK, 6, fine=1)
    k.tube([(.030, .07, .01), (.044, .10, .012), (.042, .145, .014)], .011, Mat("ceramic", "f0ece0"), 7)
    k.lathe([(.029, .080), (.031, .084), (.029, .088)], (0, 0, 0), RED, sides=14)
    k.ball(.007, (0, .078, .030), BRASS, 7)
    k.pop()


@f_("canvas", 3)
def canvas(k, n):
    """Untitled. All of them are untitled."""
    w, h = 1.36, 1.46
    k.box((w, h, .040), (0, 1.2, -.100), PAPER.of("e8e2d0"), bevel=.004)
    r = k.r
    z = -.0785
    if n == 0:                                                # squares somebody was sure about
        k.box((w - .01, h - .01, .001), (0, 1.2, z), PAINT.of("d8cdb0"), bevel=0)
        for i, (x, y, a, b, c) in enumerate(((-.28, 1.48, .62, .62, "a83020"), (.34, 1.30, .46, .98, "1c3a5a"), (-.20, .88, .78, .42, "d8a02a"), (.10, 1.12, .30, .30, "1a1a1c"))):
            k.box((a, b, .002), (x, y, z + .0015 + i * .0015), PAINT.of(c), (0, 0, r.uniform(-2, 2)), bevel=0)
    elif n == 1:                                              # the sea, or a bad day
        for i in range(16):
            t = i / 15
            k.box((w - .01, h / 15.4, .001 + .0004 * (i % 3)), (0, .50 + t * (h - .09), z), PAINT.of((.05 + .35 * t ** 2, .10 + .38 * t ** 1.4, .16 + .36 * t)), bevel=0)
        for i in range(26):
            k.box((r.uniform(.10, .60), r.uniform(.006, .022), .002), (r.uniform(-.38, .38), .52 + r.random() ** 1.6 * .75, z + .003), PAINT.of("dfe6e4").shade(r.uniform(.45, 1)), (0, 0, r.uniform(-4, 4)), bevel=0, fine=0 if i < 12 else 1)
        k.ball(.075, (.30, 1.68, z + .002), PAINT.of("e8b060"), 18, squash=(1, 1, .03))
        k.box((.012, .10, .002), (-.32, 1.17, z + .004), BLACK, bevel=0)
        k.cut([(0, 0), (.06, 0), (0, .085)], .001, (-.314, 1.13, z + .004), PAINT.of("a82a20"), bevel=0)
    else:                                                     # thrown, from over there
        k.box((w - .01, h - .01, .001), (0, 1.2, z), PAINT.of("f0ece0"), bevel=0)
        for i in range(24):
            c = PAINT.of(("1a1a1c", "b8281c", "e0b020", "2456a8", "1a1a1c")[i % 5])
            x, y = r.uniform(-.55, .55), r.uniform(.60, 1.80)
            p = [(x, y, z + .002)]
            for q in range(5):
                x, y = max(-.64, min(.64, x + r.uniform(-.28, .28))), max(.52, min(1.88, y + r.uniform(-.24, .24)))
                p.append((x, y, z + .002))
            k.tube(p, [r.uniform(.002, .012) for _ in p], c, 4, flat=.25, fine=0 if i < 13 else 1)
        for i in range(60):
            k.ball(r.uniform(.004, .022), (r.uniform(-.62, .62), r.uniform(.52, 1.88), z + .001), PAINT.of(("1a1a1c", "b8281c", "e0b020", "2456a8")[i % 4]), 7, squash=(1, r.uniform(.6, 1.4), .06), fine=0 if i < 24 else 1)
    k.box((.13, .080, .003), (.61, .38, -.115), WHITE, bevel=0)
    k.text("UNTITLED (%d)" % (4 + n * 9), .011, (.61, .398, -.1130), BLACK, font=HEAVY, depth=0, fine=1, res=1)
    k.text("$%s,000" % (3 + n * 5), .011, (.61, .372, -.1130), BLACK, font=SANS, depth=0, fine=1, res=1)
    for s in (-1, 1):
        k.box((.40, .003, .06), (s * .35, 1.945, -.03), CAST, (18, 0, 0), bevel=.001, fine=1)
        rod(k, (s * .35, 1.95, -.12), (s * .35, 1.965, -.02), .006, CAST, 6, fine=1)


def whole_fish(k, x, y, z, l, c, belly, turn):
    k.push((x, y, z), (0, turn, 0))
    m, n = Mat("chrome", c), 9 if k.lod == 0 else 5
    rings = []
    for i in range(n + 1):
        t = i / n
        a = l * .105 * math.sin(math.pi * min(t * 1.02 + .035, 1)) ** .62 * (1 - .45 * t) + .002
        s = 10 if k.lod == 0 else 6
        rings.append([(-l / 2 + t * l * .86, a * .55 + math.sin(TAU * j / s) * a * .55, math.cos(TAU * j / s) * a * 1.25) for j in range(s)])
    k.loft(rings, m)
    k.cut([(l * .34, 0), (l * .50, l * .12), (l * .46, 0), (l * .50, -l * .12)], .004, (0, l * .025, 0), m.shade(.75), (-90, 0, 0), bevel=0)
    k.cut([(-l * .05, l * .11), (l * .08, l * .17), (l * .14, l * .08)], .003, (0, l * .04, 0), m.shade(.7), (-90, 0, 0), bevel=0, fine=1)
    k.ball(l * .020, (-l * .40, l * .070, l * .030), WHITE, 7)
    k.ball(l * .012, (-l * .402, l * .085, l * .031), BLACK, 6)
    k.tube([(-l * .30, l * .10, -l * .05), (-l * .28, l * .115, 0), (-l * .30, l * .10, l * .07)], l * .004, m.shade(.5), 4, fine=1)
    k.pop()


@f_("fish_ice", 2)
def fish_ice(k, n):
    """Caught this morning. By somebody."""
    k.box((1.80, .64, .86), (0, .36, -.03), STEEL, bevel=.008)
    k.box((1.70, .05, .76), (0, .025, -.03), BLACK, bevel=0)
    k.box((1.70, .26, .006), (0, .46, .402), PAINT.of("1c4a6a"), bevel=.002)
    k.text(("FRESH. ASK THE GULLS.", "TODAY'S BOAT: THE ADA MARIE")[n], .085, (0, .46, .4065), WHITE, font=HEAVY, depth=0, width=1.5, res=2)
    for s in (-1, 1):
        k.box((.020, .16, .90), (s * .890, .76, 0), STEEL, bevel=.003)
        k.box((1.80, .13 if s > 0 else .20, .020), (0, .745 if s > 0 else .78, s * .440), STEEL, bevel=.003)
    k.push((0, .755, 0), (9, 0, 0))
    k.sheet(1.75, .84, lambda u, v: .012 * math.sin(u * 23) * math.sin(v * 17) + .010 * math.sin(u * 41 + v * 29) + .006, (0, 0, 0), ICE, nx=30, nz=16, both=False)
    for i in range(70):
        k.box((.024, .020, .022), (k.r.uniform(-.85, .85), .022, k.r.uniform(-.40, .40)), Mat("chrome", "cfe0e6", glass=True), (k.r.uniform(0, 90), k.r.uniform(0, 90), 0), bevel=0, fine=0 if i < 24 else 1)
    kinds = (("8a5a50", "e8c8b8", .40), ("9aa0a4", "e8e8e4", .36), ("5a6a72", "d8dcdc", .42), ("a83a30", "e8b0a0", .34), ("4a5a50", "d0d0c0", .38))
    for i in range(8):
        c, b, l = kinds[(i // 2 + n) % 5]
        whole_fish(k, -.68 + (i % 4) * .30, .022, (.17, -.02)[i // 4] - .02 * (i % 2), l * .74, c, b, 72 + k.r.uniform(-5, 5))
    for i in range(6):                                        # fillets
        k.box((.17, .026, .065), (-.68 + i * .115, .030, -.28), PLASTIC.of("e8745a" if i < 3 else "f0dcd0"), (0, 80 + k.r.uniform(-6, 6), 0), bevel=.010)
        for j in range(4):
            k.box((.002, .001, .055), (-.68 + i * .115, .0435, -.34 + j * .036), PLASTIC.of("f8c8b8"), (0, 60, 0), bevel=0, fine=1)
    for c in range(2):                                        # crabs, both offended
        x, z = .58 + c * .20 - .02, .17 - c * .28
        m = PLASTIC.of("c84a20")
        k.soft((.15, .055, .10), (x, .045, z), m, puff=.4, round_=.7, n=7)
        for s in (-1, 1):
            for j in range(4):
                zz = z - .035 + j * .022
                k.tube([(x + s * .06, .045, zz), (x + s * .11, .065, zz - .010 + j * .008), (x + s * .145, .018, zz - .020 + j * .018)], [.008, .007, .003], m, 5)
            k.tube([(x + s * .05, .045, z + .04), (x + s * .085, .050, z + .085), (x + s * .055, .045, z + .115)], [.010, .014, .018], m, 6)
            k.tube([(x + s * .055, .045, z + .115), (x + s * .030, .045, z + .145)], [.012, .003], m.shade(1.2), 5)
            k.ball(.005, (x + s * .018, .066, z + .050), BLACK, 5, fine=1)
    for i in range(9):                                        # oysters, lemon
        k.lathe([(0, .0), (.030, .004), (.040, .014), (.032, .013), (0, .008)], (.16 + (i % 3) * .095, .022, -.32 + (i // 3) * .075), CONCRETE.shade(.75), (0, i * 40, 0), sides=9, squash=(1, .7))
        k.ball(.018, (.16 + (i % 3) * .095, .034, -.32 + (i // 3) * .075), ICE, 7, squash=(1.2, .3, .8), fine=1)
    for i in range(3):
        k.ball(.030, (.42 + i * .07, .040, -.32), PLASTIC.of("e8cc2a"), 10, squash=(1.25, .95, .95))
    for i, t in enumerate(("ROCKFISH 9", "COD 11", "SABLE 24", "CRAB: ASK")):
        k.box((.17, .085, .003), (-.62 + i * .42, .085, .335), WHITE, (-14, 0, k.r.uniform(-3, 3)), bevel=0)
        k.text(t, .026, (-.62 + i * .42, .085, .3375), BLACK, (-14, 0, 0), font=HAND, depth=0, fine=1, res=1, width=.155)
        rod(k, (-.62 + i * .42, .0, .330), (-.62 + i * .42, .05, .330), .003, STEEL, 4, fine=1)
    k.pop()
