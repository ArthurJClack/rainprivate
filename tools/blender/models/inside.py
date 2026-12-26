"""Shops, garages and hallways, the second round: what stands by the till, tools on a wall, shoes on a rack, paper in a pocket.
Furniture like in shops.py, items like in things.py."""
import math

from kit import CARD, CAST, CHROME, FABRIC, GLASS, LEATHER, PAINT, PAPER, PLASTIC, RAW, RUBBER, STEEL, WOOD, ZINC, Mat, glow
from . import model
from .guns import HOLE
from .rough import WHITE, lay
from .shops import BLACK, RED, VINYL, f_
from .things import shoe
from .tools import BRASS, HEAVY, SANS, TAU, flat, ring, rod, tool

GRAY = PAINT.of("8a9094")
MAPLE = WOOD.of("c79a62")
SHOES = ("2a5a9a", "e8e4da", "b82a28", "26282c", "3a7a5a", "e0a030", "8a8a86", "7a4a8a")
HAND = "C:/Windows/Fonts/segoeprb.ttf"
SMOKES = ("smokes_kelp", "smokes_red", "smokes_gold", "smokes_menthol", "smokes_black")


def hung(k, what, n, x, y, z, turn=0, size=1.0):
    """An item that lies on its back in its own file, flat against a wall."""
    k.push((x, y, z), (90, 0, 0), size)
    k.push((0, 0, 0), (0, turn, 0))
    what(k, n)
    k.pop()
    k.pop()


# ---------------------------------------------------------------------------------------------------------- by the till
@f_("card_reader", 2)
def card_reader(k, n):
    """In the hand, on a stand."""
    if n:
        k.lathe([(0, 0), (.065, 0), (.068, .006), (.060, .012), (.016, .016), (.014, .11), (0, .11)], (0, 0, 0), BLACK, sides=26)
        k.push((0, .125, .01), (52, 0, 0))
    else:
        k.push((0, .014, 0), (4, 0, 0))
    k.box((.082, .026, .172), (0, 0, 0), BLACK, bevel=.008)
    k.box((.068, .003, .056), (0, .0130, -.045), GLASS.of("101820"), bevel=0)
    k.box((.062, .001, .050), (0, .0150, -.045), glow("a8d8e8", .7), bevel=0)
    k.text("$18.40", .013, (0, .0158, -.050), BLACK, (-90, 0, 0), font=HEAVY, depth=0, fine=1)
    k.text("TAP OR INSERT", .005, (0, .0158, -.034), BLACK, (-90, 0, 0), font=SANS, depth=0, fine=1)
    for r in range(4):
        for c in range(3):
            k.box((.017, .004, .010), (-.021 + c * .021, .0140, .002 + r * .0145), GRAY, bevel=.0015, fine=1)
            k.text("123456789*0#"[r * 3 + c], .006, (-.021 + c * .021, .0163, .002 + r * .0145), WHITE, (-90, 0, 0), font=HEAVY, depth=0, fine=2)
    for i, m in enumerate(("b83028", "d8a820", "2f8a4a")):
        k.box((.017, .004, .010), (-.021 + i * .021, .0140, .062), PLASTIC.of(m), bevel=.0015, fine=1)
    k.box((.060, .003, .010), (0, -.004, .087), HOLE, bevel=0)
    k.box((.054, .0010, .050), (0, -.004, .096), PLASTIC.of("2a4a8a"), bevel=0, fine=0 if n else 2)
    k.pop()
    if n:
        k.tube([(0, .10, -.02), (.01, .03, -.07), (.03, .004, -.12), (.10, .004, -.16)], .0025, BLACK, 5, fine=1)


@f_("cigarette_rack", 2)
def cigarette_rack(k, n):
    """Behind the counter: full, and after the weekend."""
    w, h, d = 1.20, .92, .16
    k.box((w, h, .012), (0, h / 2, -d / 2), GRAY, bevel=.002)
    for s in (-1, 1):
        k.box((.014, h, d), (s * w / 2, h / 2, 0), BLACK, bevel=.003)
    k.box((w + .03, .16, d + .03), (0, h + .08, 0), PAINT.of("7a2420"), bevel=.008)
    k.text("TOBACCO", .080, (0, h + .10, d / 2 + .0165), WHITE, font=HEAVY, depth=0)
    k.text("UNDER 21 NO SALE", .026, (0, h + .032, d / 2 + .0165), WHITE, font=SANS, depth=0, fine=2)
    for r in range(6):
        y = .02 + r * .150
        k.box((w - .02, .006, d), (0, y, 0), BLACK, (6, 0, 0), bevel=.001)
        k.box((w - .02, .024, .004), (0, y - .002, d / 2), WHITE, bevel=0)
        for c in range(18):
            x = -w / 2 + .050 + c * .0647
            if n and k.r.random() < .55:
                continue
            nm = SMOKES[(c // 4 + r * 2) % 5]
            deep = .11 if not n else k.r.choice((.022, .044, .066))
            k.box((.056, .088, deep), (x, y + .054, d / 2 - .020 - deep / 2), PAPER, (6, 0, 0), bevel=.001, prints={"f": nm})
            if c % 3 == 0:
                k.text("$%d.%d9" % (8 + (c + r) % 5, (c * 3) % 10), .011, (x + .02, y - .002, d / 2 + .0024), RED, font=HEAVY, depth=0, fine=1)


@f_("gum_rack", 2)
def gum_rack(k, n):
    """Tiers of candy by the till; a spinning one with beef sticks."""
    r = k.r
    cols = ("c83a30", "e0a020", "3a8a4a", "2a6ab0", "8a3a8a", "e06a90", "20a0a0", "f0e8d8")
    if n == 0:
        for s in (-1, 1):
            k.cut([(-.17, 0), (.17, 0), (.17, .10), (-.12, .62), (-.17, .62)], .010, (s * .30, 0, 0), BLACK, (0, -90, 0), bevel=.002)
        for t in range(4):
            y, z = .05 + t * .14, .115 - t * .075
            k.box((.59, .006, .115), (0, y, z), BLACK, (14, 0, 0), bevel=.001)
            k.box((.59, .036, .005), (0, y + .002, z + .058), WHITE, bevel=0)
            for c in range(8):
                x = -.256 + c * .073
                col = cols[(c + t * 3) % 8]
                k.box((.066, .045, .100), (x, y + .028, z - .004), CARD.of(col), (14, 0, 0), bevel=.001)
                for q in range(4):
                    k.box((.054, .012, .017), (x, y + .055 - q * .006 + r.uniform(0, .004), z - .038 + q * .023), Mat("vinyl", col), (14 + r.uniform(-8, 8), r.uniform(-6, 6), 0), bevel=.002, fine=0 if q == 3 else 2)
                k.text("$1.%d9" % (c % 10), .014, (x, y + .002, z + .0610), RED, font=HEAVY, depth=0, fine=1)
        k.box((.60, .09, .008), (0, .665, -.165), RED, bevel=.002)
        k.text("GUM & CANDY", .055, (0, .665, -.1605), WHITE, font=HEAVY, depth=0, fine=2)
        return
    k.lathe([(0, 0), (.15, 0), (.15, .012), (.02, .022), (.008, .03)], (0, 0, 0), BLACK, sides=26)
    rod(k, (0, .02, 0), (0, .62, 0), .007, CHROME, 8)
    for t in range(3):
        y = .09 + t * .17
        k.lathe([(.118, y - .003), (.122, y), (.118, y + .003)], (0, 0, 0), CHROME, sides=22)
        k.cyl(.12, .004, (0, y, 0), BLACK, sides=22, bevel=0)
        for i in range(14):
            a = TAU * i / 14 + t * .2
            k.push((math.cos(a) * .098, y + .072, math.sin(a) * .098), (0, 90 - math.degrees(a), 0))
            k.box((.030, .135, .010), (0, 0, 0), Mat("vinyl", ("7a2a1c", "2a2a2a", "c08020")[t]), (-6, 0, r.uniform(-4, 4)), bevel=.002)
            k.box((.024, .040, .001), (0, .02, .0062), Mat("vinyl", "f0d890"), (-6, 0, 0), bevel=0, fine=1)
            k.pop()
    k.box((.19, .11, .006), (0, .675, 0), CARD.of("c08020"), bevel=.001)
    k.text("OLD SALT JERKY", .026, (0, .675, .0035), BLACK, font=HEAVY, depth=0, fine=2)


@f_("basket_stack", 1)
def basket_stack(k, n):
    """Shopping baskets by the door."""
    k.box((.40, .02, .28), (0, .01, 0), BLACK, bevel=.004)
    for i in range(7):
        k.push((k.r.uniform(-.004, .004), .025 + i * .058, k.r.uniform(-.004, .004)), (0, k.r.uniform(-1.5, 1.5), 0))
        c = PLASTIC.of("2f6a4a").shade(k.r.uniform(.85, 1.1))
        for s in (-1, 1):
            k.box((.42, .040 if i < 6 else .20, .005), (0, .205 if i < 6 else .125, s * .142), c, (s * -5, 0, 0), bevel=.001)
            k.box((.005, .040 if i < 6 else .20, .28), (s * .212, .205 if i < 6 else .125, 0), c, (0, 0, s * 5), bevel=.001)
            k.box((.46, .014, .014), (0, .228, s * .152), c, bevel=.004)
            k.box((.014, .014, .31), (s * .226, .228, 0), c, bevel=.004)
        if i == 0:
            for s in (-1, 1):
                k.box((.40, .17, .005), (0, .10, s * .134), c, (s * -5, 0, 0), bevel=0)
                k.box((.005, .17, .26), (s * .204, .10, 0), c, (0, 0, s * 5), bevel=0)
        if i == 6:
            k.box((.40, .005, .26), (0, .03, 0), c, bevel=0)
            for s in (-1, 1):
                for q in range(9):
                    k.box((.026, .14, .001), (-.17 + q * .0425, .12, s * .1462), HOLE, (s * -5, 0, 0), bevel=0, fine=1)
            for s in (-1, 1):
                k.tube([(-.20, .235, s * .02), (-.19, .238, s * .125), (.19, .238, s * .125), (.20, .235, s * .02)], .0045, BLACK, 6)
        k.pop()


@f_("condiments", 1)
def condiments(k, n):
    """The caddy on a diner's table."""
    k.box((.19, .008, .12), (0, .004, 0), CHROME, bevel=.002)
    k.tube([(-.09, .01, -.055), (-.09, .055, -.055), (.09, .055, -.055), (.09, .055, .055), (-.09, .055, .055), (-.09, .055, -.055)], .0022, CHROME, 6)
    k.tube([(0, .01, 0), (0, .19, 0), (.018, .215, 0), (0, .235, 0), (-.018, .215, 0), (-.001, .192, 0)], .0028, CHROME, 6)
    for x, z, c, h in ((-.060, -.028, "b02018", .135), (-.022, -.030, "d8a818", .135)):
        k.lathe([(0, .008), (.023, .008), (.0245, .02), (.023, h - .04), (.016, h - .02), (.012, h - .016), (.0035, h + .025), (0, h + .025)], (x, 0, z), PLASTIC.of(c), sides=18)
    k.lathe([(0, .008), (.018, .008), (.018, .085), (.009, .115), (.009, .135), (0, .135)], (.035, 0, -.030), Mat("chrome", "8a1c10"), sides=16)
    k.cyl(.0105, .018, (.035, .140, -.030), RED, sides=14)
    k.pane(.030, .045, (.035, .055, -.0117), "hot_sauce", fine=1)
    for x, c in ((-.065, "f4f2ec"), (-.032, "3a2e24")):              # salt, pepper
        k.lathe([(0, .008), (.014, .008), (.0125, .055), (0, .055)], (x, 0, .030), Mat("ceramic", c), sides=12)
        k.lathe([(.0145, .052), (.0150, .062), (.009, .072), (0, .074)], (x, 0, .030), CHROME, sides=12)
    k.box((.060, .035, .042), (.045, .026, .030), Mat("ceramic", "f0ece2"), bevel=.004)
    for i in range(11):
        k.box((.0032, .050, .034), (.022 + i * .0046, .045, .030), PAPER.of(("f4f0e8", "e8a0b0", "a0c0e0")[i // 4]), (0, 0, k.r.uniform(-4, 4)), bevel=0, fine=0 if i % 2 == 0 else 1)
    k.box((.10, .13, .003), (0, .13, -.052), PAPER, (-3, 0, 0), bevel=0)
    k.text("PIE $4", .026, (0, .150, -.049), RED, (-3, 0, 0), font=HAND, depth=0, fine=1)
    k.text("ask about today's", .010, (0, .120, -.0475), BLACK, (-3, 0, 0), font=HAND, depth=0, fine=1)


@f_("hood_vent", 1)
def hood_vent(k, n):
    """Over a restaurant's stoves. Its lower edge at y = 0."""
    k.cut([(-.50, 0), (.50, 0), (.50, .16), (.06, .55), (-.50, .55)], 2.0, (0, 0, 0), STEEL, (0, -90, 0), bevel=.004)
    k.box((1.90, .006, .90), (0, -.002, 0), HOLE, bevel=0)
    for i in range(4):                                                # filters
        k.push((-.72 + i * .48, .0, -.05), (0, 0, 0))
        k.box((.45, .020, .50), (0, -.010, 0), CHROME, (12, 0, 0), bevel=.003)
        for q in range(9):
            k.box((.026, .004, .44), (-.19 + q * .0475, -.021, 0), HOLE, (12, 0, 0), bevel=0, fine=1)
        k.pop()
    for x in (-.55, .55):
        k.ball(.055, (x, -.03, .32), glow("ffe8b8", 1.4), 14, squash=(1, .8, 1))
        k.lathe([(.056, -.035), (.062, -.02), (.062, 0)], (x, 0, .32), CHROME, sides=16)
    k.box((.55, .55, .42), (0, .80, -.18), STEEL, bevel=.003)
    for i in range(3):
        k.cyl(.012, .012, (.72 + i * .06, .08, .505), (RED, BLACK, BLACK)[i], (90, 0, 0), sides=14, fine=1)
    for x in (-.80, .80):
        rod(k, (x, .55, -.2), (x, 1.05, -.2), .006, STEEL, 6)
    for i in range(5):                                                # what it has seen
        k.lathe([(0, -.03), (.006, -.02), (.005, 0)], (-.8 + i * .4 + k.r.uniform(-.1, .1), 0, .49), Mat("chrome", "6a4a18"), sides=7, fine=2)


# ------------------------------------------------------------------------------------------------- garage, gun shop, hall
@f_("ammo_shelf", 2)
def ammo_shelf(k, n):
    """Boxes by caliber: a good week, a run on ammunition."""
    names = ("ammo_9", "ammo_12", "ammo_556", "ammo_308")
    for s in (-1, 1):
        k.box((.03, 1.95, .36), (s * .60, .975, 0), CAST, bevel=.003)
    k.box((1.20, 1.90, .012), (0, .975, -.17), GRAY.shade(.6), bevel=0)
    k.box((1.24, .18, .05), (0, 2.03, .16), PAINT.of("2a3a2c"), bevel=.006)
    k.text("AMMUNITION", .095, (0, 2.03, .1865), PAINT.of("e8d8a0"), font=HEAVY, depth=0)
    for r in range(5):
        y = .12 + r * .37
        k.box((1.17, .022, .34), (0, y, 0), STEEL, bevel=.002)
        k.box((1.17, .032, .006), (0, y - .002, .172), WHITE, bevel=0)
        for c in range(4):
            x = -.435 + c * .29
            nm = names[(c + r) % 4]
            k.text(nm[5:].replace("556", "5.56").replace("308", ".308").replace("12", "12 GA").replace("9", "9 MM") + "   $%d" % (17 + r * 4 + c * 3), .017, (x, y - .002, .1755), BLACK, font=HEAVY, depth=0, fine=1)
            for a in range(2):
                tall = 4 if n == 0 else k.r.choice((0, 0, 0, 1, 1, 2))
                if n == 0 and k.r.random() < .25:
                    tall = 3
                w, h, d = (.125, .062, .22)
                for t in range(tall):
                    k.box((w, h, d), (x - .066 + a * .132, y + .011 + h / 2 + t * (h + .001), .04 + k.r.uniform(-.008, .008)), CARD, (0, k.r.uniform(-2, 2) * (1 + 3 * n), 0), bevel=.001, prints={"f": nm, "t": nm})
        if n and r in (1, 3):
            k.box((.20, .10, .002), (.20, y + .10, .165), PAPER, (-8, 0, 0), bevel=0)
            k.text("2 PER CUSTOMER", .020, (.20, y + .10, .1675), RED, (-8, 0, 0), font=HAND, depth=0, fine=1, width=.17)


@f_("tool_wall", 2)
def tool_wall(k, n):
    """A pegboard with everything in its place; one where only the outlines are left."""
    k.box((1.80, 1.10, .012), (0, .55, .006), CARD.of("b99a6c"), bevel=.001)
    for s in (-1, 1):
        k.box((.035, 1.14, .025), (s * .90, .55, .010), PAINT.of("5a5e60"), bevel=.003)
        k.box((1.83, .035, .025), (0, .55 + s * .555, .010), PAINT.of("5a5e60"), bevel=.003)
    step = .10
    for i in range(17):
        for j in range(10):
            k.box((.007, .007, .001), (-.80 + i * step, .10 + j * step, .0125), HOLE, bevel=0, fine=1)
    spots = ((0, -.70, .80, 90), (1, -.50, .78, 90), (2, -.32, .78, 90), (3, -.14, .80, 90), (4, .04, .80, 90), (5, .24, .80, 90), (6, .46, .80, 90), (7, .70, .80, 90),
             (8, -.68, .32, 90), (9, -.48, .32, 90), (10, -.28, .32, 90))
    for t, x, y, turn in spots:
        if n:
            w = .035 + (t * 7 % 5) * .012
            o = [(-w, -.15), (w, -.15), (w, .05), (w * 1.9, .07), (w * 1.9, .13), (-w * 1.9, .13), (-w * 1.9, .07), (-w, .05)] if t % 3 else [(-w * .6, -.16), (w * .6, -.16), (w * .6, .0), *ring(w * 1.3, 10, -40, 220, 0, .08), (-w * .6, .0)]
            pts = [(x + a, y + b, .0135) for a, b in o]
            k.tube(pts, .0050, BLACK, 4, close=True, flat=.4)
        else:
            hung(k, tool, t, x, y, .016, turn)
        for s in (-1, 1):
            k.tube([(x + s * .022, y + .075, .012), (x + s * .022, y + .070, .045), (x + s * .022, y + .085, .052)], .0022, STEEL, 5, fine=1)
    for i in range(9):                                                 # wrenches by size
        x, l = .20 + i * .062, .11 + i * .013
        if n and i != 3:
            k.tube([(x - .006, .42 - l, .0135), (x + .006, .42 - l, .0135), (x + .006, .40, .0135), (x - .006, .40, .0135)], .0022, BLACK, 4, close=True, flat=.4, fine=1)
            continue
        k.box((.011, l, .005), (x, .42 - l / 2, .020), CHROME, bevel=.001)
        k.cut(ring(.010 + i * .0008, 10, 60, 390), .006, (x, .425, .020), CHROME, (0, 0, 30), bevel=.0005)
        k.cyl(.010 + i * .0007, .007, (x, .42 - l, .020), CHROME, (90, 0, 0), sides=12, bevel=.001)
        k.cyl(.0055 + i * .0004, .0074, (x, .42 - l, .020), HOLE, (90, 0, 0), sides=6, bevel=0, fine=1)
    k.box((1.30, .012, .10), (.15, .10, .06), STEEL, bevel=.002)
    for i in range(10):                                                # jars of screws, spray cans
        x = -.42 + i * .125
        if n and i % 3:
            continue
        if i % 3 == 0:
            k.cyl(.030, .15, (x, .182, .06), PLASTIC.of(("b02a20", "2a5a9a", "1c1c1e", "d8a020")[i // 3]), sides=16, wrap=None)
            k.cyl(.020, .03, (x, .272, .06), WHITE, sides=14)
        else:
            k.lathe([(0, .106), (.032, .106), (.032, .175), (.026, .185)], (x, 0, .06), GLASS, sides=14)
            k.cyl(.029, .040, (x, .128, .06), BRASS if i % 2 else STEEL, sides=12, bevel=0)
            k.cyl(.030, .014, (x, .190, .06), ZINC, sides=14, fine=2)
    if n:
        k.pane(.30, .20, (.55, .82, .018), "notes", (0, 0, -5), fine=1)
        k.text("WHO HAS MY 10 MM", .034, (.52, .62, .0135), BLACK, (0, 0, 3), font=HAND, depth=0, fine=1)


@f_("toolbox", 2)
def toolbox(k, n):
    """A steel one with a tray, a plastic one with its lid shut."""
    if n:
        k.box((.48, .19, .24), (0, .095, 0), BLACK, bevel=.012)
        k.box((.50, .055, .26), (0, .205, 0), PLASTIC.of("d8a020"), bevel=.012)
        k.tube([(-.13, .23, 0), (-.12, .275, 0), (.12, .275, 0), (.13, .23, 0)], .013, BLACK, 9)
        for s in (-1, 1):
            k.box((.05, .075, .018), (s * .15, .175, .128), PLASTIC.of("d8a020").shade(.8), bevel=.004)
            k.box((.12, .035, .10), (s * .13, .236, 0), GLASS.of("dfe6e8"), bevel=.003, fine=1)
        return
    c = PAINT.of("a8281e")
    for s in (-1, 1):
        k.box((.50, .17, .008), (0, .09, s * .105), c, bevel=.001)
        k.box((.008, .17, .21), (s * .246, .09, 0), c, bevel=.001)
        k.box((.50, .010, .014), (0, .176, s * .105), c.shade(.8), bevel=.002)
    k.box((.49, .006, .21), (0, .008, 0), c, bevel=0)
    k.push((0, .178, -.105), (-104, 0, 0))                             # the lid, thrown back
    k.cut([(0, 0), (.21, 0), (.17, .05), (.04, .05)], .50, (0, 0, 0), c, (0, -90, 0), bevel=.002)
    k.pop()
    k.box((.47, .040, .10), (0, .160, .045), c.shade(.75), bevel=.002)
    k.box((.455, .002, .088), (0, .181, .045), HOLE, bevel=0)
    for i in range(12):
        x = -.20 + i * .036
        k.cyl(.008 + (i % 4) * .002, .026, (x, .188, .065), CHROME, sides=10, fine=0 if i % 2 == 0 else 1)
        k.cyl(.005 + (i % 4) * .0014, .0265, (x, .1884, .065), HOLE, sides=6, bevel=0, fine=2)
    for i in range(3):
        k.push((-.12 + i * .12, .186, .025), (0, k.r.uniform(-9, 9), 0))
        k.box((.075, .018, .018), (-.03, 0, 0), PLASTIC.of(("d8b020", "b02a20", "2a5a9a")[i]), bevel=.005)
        rod(k, (0, 0, 0), (.075, 0, 0), .003, CHROME, 6)
        k.pop()
    k.push((.03, .055, -.045), (0, 0, 0))
    tool(k, 0)
    k.pop()
    k.pane(.12, .08, (-.13, .09, .1095), "sticker_2", (0, 0, 6), fine=1)
    k.box((.05, .035, .012), (0, .150, .112), CHROME, bevel=.003)


@f_("shoe_rack", 1)
def shoe_rack(k, n):
    """In the hall: three shelves, somebody's boots, one sneaker missing."""
    for s in (-1, 1):
        k.box((.022, .62, .29), (s * .40, .31, 0), MAPLE, bevel=.003)
    for i, y in enumerate((.10, .33, .605)):
        if i == 2:
            k.box((.83, .024, .31), (0, y, 0), MAPLE, bevel=.004)
        else:
            for q in range(5):
                k.box((.78, .014, .032), (0, y - q * -.006, .11 - q * .055), MAPLE.shade(.95), bevel=.002)
    for r, y in enumerate((.112, .342, .617)):
        for c in range(3 if r < 2 else 1):
            m = (r + c) % 2
            for s in (-1, 1):
                if (r, c, s) == (1, 2, 1):
                    continue
                k.push((-.25 + c * .25 + s * .052, y, .0), (-6 if r < 2 else 0, 180 + k.r.uniform(-5, 5), 0), .92)
                shoe(k, m, (("2a5a9a", "8a8a86", "b82a28"), ("8a5a2a", "2a2624", "6a4a34"))[m][(r + c) // 2 % 3])
                k.pop()
    k.lathe([(0, 0), (.055, 0), (.075, .022), (.071, .022), (.05, .006), (0, .006)], (.24, .617, .02), Mat("ceramic", "3a6a7a"), sides=20)
    k.box((.030, .004, .010), (.235, .626, .02), BRASS, (0, 35, 0), bevel=.001, fine=1)


@f_("shoe_wall", 1)
def shoe_wall(k, n):
    """A sports shop: one of each, on little shelves."""
    k.box((1.80, 1.90, .02), (0, .95, .01), WHITE, bevel=.001)
    for j in range(10):
        k.box((1.80, .006, .003), (0, .10 + j * .19, .0215), GRAY, bevel=0, fine=1)
    for r in range(4):
        for c in range(5):
            x, y = -.70 + c * .35, .35 + r * .38
            k.box((.13, .008, .15), (x, y, .095), GLASS.of("d8e4e8"), bevel=.001)
            k.push((x, y + .005, .10), (0, 90 + k.r.uniform(-6, 6), 0), .95)
            shoe(k, 0 if (r * 5 + c) % 4 else 1, SHOES[(r * 5 + c) * 3 % 8] if (r * 5 + c) % 4 else ("8a5a2a", "2a2624", "6a3a24")[r % 3])
            k.pop()
            k.box((.045, .022, .002), (x, y - .016, .171), PAPER, bevel=0, fine=2)
            k.text("$%d" % (49 + (r * 37 + c * 23) % 120), .014, (x, y - .016, .1725), BLACK, font=HEAVY, depth=0, fine=1)
    k.box((1.80, .16, .05), (0, 1.98, .03), BLACK, bevel=.004)
    k.text("FOOTWEAR", .095, (0, 1.98, .056), WHITE, font=HEAVY, depth=0)


@f_("fitting_mirror", 1)
def fitting_mirror(k, n):
    """Three wings, so one sees oneself from behind."""
    for s, x, z, t in ((0, 0, 0, 0), (-1, -.585, .20, 42), (1, .585, .20, -42)):
        k.push((x, 0, z), (0, t, 0))
        k.box((.62, 1.92, .03), (0, 1.0, 0), MAPLE.shade(.6), bevel=.006)
        k.box((.55, 1.84, .004), (0, 1.0, .0165), Mat("chrome", "e8f0f2"), bevel=0)
        k.box((.56, .04, .12), (0, .02, 0), MAPLE.shade(.6), bevel=.004)
        k.pop()
    k.box((.80, .12, .55), (0, .06, .48), Mat("carpet", "6a6f76"), bevel=.010)


@f_("litter_box", 1)
def litter_box(k, n):
    """The cat has been. So has the scoop."""
    k.cut([(x, y) for x, y in k.rounded(.52, .40, .06)], .008, (0, .006, 0), PLASTIC.of("5a7a9a"), (-90, 0, 0), bevel=0)
    rings = []
    for y, g in ((.004, 0), (.13, .02), (.135, .032), (.130, .034), (.128, .018), (.02, .0)):
        rings.append([(x * (1 + g * 3), y, z * (1 + g * 3)) for x, z in k.rounded(.52, .40, .06)])
    k.loft(rings, PLASTIC.of("5a7a9a"), caps=False)
    k.sheet(.50, .38, lambda u, v: .012 * math.sin(u * 11) * math.cos(v * 9) + .018 * math.exp(-((u - .7) ** 2 + (v - .3) ** 2) * 40), (0, .055, 0), Mat("concrete", "b8b0a2"), nx=14, nz=10)
    for i in range(4):
        k.soft((.05, .018, .020), (.10 + i * .012, .072, -.06 + i * .018), Mat("flesh", "4a3020"), (0, i * 50, 0), .5, .5, rough=.002, fine=0 if i == 0 else 2)
    k.push((-.12, .085, .05), (0, 30, 14))
    k.box((.085, .004, .10), (0, 0, 0), PLASTIC.of("d8d4c8"), bevel=.001)
    for i in range(5):
        k.box((.006, .0045, .075), (-.030 + i * .015, .0002, .005), HOLE, bevel=0, fine=1)
    k.box((.022, .010, .13), (0, .006, .11), PLASTIC.of("d8d4c8"), bevel=.003)
    k.pop()
    for i in range(22):
        a = k.r.uniform(0, TAU)
        k.box((.006, .004, .005), (math.cos(a) * k.r.uniform(.31, .37), .002, math.sin(a) * k.r.uniform(.25, .31)), Mat("concrete", "b8b0a2"), (0, k.r.uniform(0, 90), 0), bevel=0, fine=1 if i % 2 else 2)


# --------------------------------------------------------------------------------------------------------- for the pocket
def lines(k, x0, z0, w, rows, step, y, words=None, high=.0042):
    """Handwriting: lines, some of them words one can read."""
    for i in range(rows):
        if words and i < len(words) and words[i]:
            k.text(words[i], high, (x0, y, z0 + i * step), PAINT.of("24304a"), (-90, 0, 0), font=HAND, depth=0, align="LEFT", fine=1, res=1)
        k.box((w, .0001, .0003), (x0 + w / 2, y - .0001, z0 + i * step + step * .42), PAINT.of("9ab0c8"), bevel=0, fine=2)


@model("items", "notebook", 4)
def notebook(k, n):
    """Spiral, black with a ribbon, a ledger, a cop's."""
    if n == 0:
        k.box((.128, .002, .178), (0, .001, 0), CARD, bevel=0)
        k.box((.126, .009, .176), (0, .0065, 0), PAPER, bevel=0)
        k.box((.128, .0012, .178), (.0, .0116, 0), CARD.of("b83a2c"), bevel=0)
        k.box((.075, .0004, .034), (.004, .0124, -.045), PAPER, bevel=0)
        k.text("CHEM  per. 4", .009, (.004, .0128, -.045), BLACK, (-90, 0, 0), font=HAND, depth=0, fine=1)
        for i in range(17):
            k.lathe([(.0075, -.0006), (.0083, 0), (.0075, .0006)], (-.063, .0065, -.080 + i * .010), STEEL, (90, 0, 0), sides=9, fine=0 if i % 2 == 0 else 1)
    elif n == 1:
        k.box((.095, .014, .140), (0, .007, 0), LEATHER.of("17181a"), bevel=.0035)
        k.box((.090, .010, .1385), (.0035, .007, 0), PAPER.of("e8dfc8"), bevel=0)
        k.box((.005, .0150, .1405), (.036, .0072, 0), FABRIC.of("202022"), bevel=.0005)
        k.tube([(-.02, .013, .069), (-.018, .006, .076), (-.015, .001, .092)], .0022, FABRIC.of("a82a24"), 4, flat=.25)
    elif n == 2:
        k.box((.215, .003, .290), (0, .0015, 0), Mat("cardboard", "2f4a3a"), bevel=0)
        for s in (-1, 1):                                                   # open: columns of numbers
            k.push((s * .104, .003, 0))
            k.box((.200, .012 if s < 0 else .008, .280), (0, .006 if s < 0 else .004, 0), PAPER.of("e8e2cc"), bevel=.001)
            y = .0124 if s < 0 else .0084
            for i in range(20):
                k.box((.185, .0001, .0004), (0, y, -.115 + i * .0125), PAINT.of("8aa890"), bevel=0, fine=2)
            for x in (-.055, .030, .062):
                k.box((.0005, .0001, .262), (x, y + .0001, 0), RED, bevel=0, fine=1)
            for i in range(0, 13 if s > 0 else 10, 2 if s > 0 else 1):
                k.text(("rent", "fish", "ice", "diesel", "Marlo", "the harbor", "nets", "Orlov", "bait", "paint", "Marlo", "lawyer", "ice")[(i * 5 + (s > 0) * 3) % 13], .0062, (-.050, y + .0003, -.120 + i * .0125), BLACK, (-90, 0, 0), font=HAND, depth=0, align="LEFT", fine=1, res=1)
                k.text(str((i * 7919 + 311 * (s + 2)) % 4900 + 40), .0062, (.058, y + .0003, -.120 + i * .0125), RED if i % 4 == 3 else BLACK, (-90, 0, 0), font=HAND, depth=0, align="RIGHT", fine=1, res=1)
            k.pop()
    else:
        k.box((.078, .009, .125), (0, .0045, 0), PAPER, bevel=0)
        k.box((.080, .0015, .127), (0, .0008, 0), CARD, bevel=0)
        k.box((.080, .004, .012), (0, .0075, -.058), CAST, bevel=.001)
        for i in range(8):
            k.lathe([(.0060, -.0006), (.0068, 0), (.0060, .0006)], (-.031 + i * .0088, .0055, -.0635), STEEL, (0, 0, 90), sides=8, fine=0 if i % 2 == 0 else 1)
        lines(k, -.034, -.044, .068, 9, .0110, .0094, ("PIER 9  02:40", "gray van, no plate", "2 men, 1 dog", "dog friendly", "", "call harbor master", "coffee x2  $6.10"))
        rod(k, (.030, .012, -.035), (.036, .012, .055), .0035, BLACK, 7)
        k.tube([(.036, .012, .055), (.0367, .012, .063)], [.0032, .0008], CHROME, 7)


@model("items", "cassette", 1)
def cassette(k, n):
    k.box((.100, .0085, .064), (0, .0045, 0), PLASTIC.of("d8d2c0"), bevel=.0014)
    k.box((.070, .0110, .014), (0, .0055, .0245), PLASTIC.of("c8c2b0"), bevel=.001, taper=(.05, .1))
    k.box((.086, .0003, .038), (0, .0089, -.006), PAPER.of("e8a04a"), bevel=0)
    k.box((.046, .0004, .014), (0, .0091, -.001), GLASS.of("2a2622"), bevel=0)
    for s in (-1, 1):
        k.cyl(.0062, .0012, (s * .0212, .0092, -.001), WHITE, sides=16, bevel=0)
        k.cyl(.0040, .0014, (s * .0212, .0093, -.001), HOLE, sides=6, bevel=0, fine=1)
        for z in (-1, 1):
            k.cyl(.0016, .0004, (s * .046, .0089, z * .028), STEEL, sides=8, bevel=0, fine=1)
    k.text("rain songs vol. 2", .0060, (0, .0092, -.0180), BLACK, (-90, 0, 0), font=HAND, depth=0, fine=1)
    k.text("A", .0060, (-.038, .0092, -.0010), BLACK, (-90, 0, 0), font=HEAVY, depth=0, fine=1)


@model("items", "map_paper", 2)
def map_paper(k, n):
    """A road map folded, and one that will never be folded again."""
    if n == 0:
        for i in range(5):
            k.box((.105, .0012, .225), (i * .0006, .001 + i * .0016, 0), PAPER, (0, 0, .5 * (-1) ** i), bevel=0, prints={"t": ("map", (.1, .2, .55, .95))} if i == 4 else None)
        k.box((.104, .0003, .060), (.0024, .0083, -.080), PAINT.of("1f4f7a"), bevel=0)
        k.text("CASCARA", .016, (.0024, .0087, -.086), WHITE, (-90, 0, 0), font=HEAVY, depth=0, fine=1)
        k.text("ROADS & FERRIES", .0075, (.0024, .0087, -.066), WHITE, (-90, 0, 0), font=SANS, depth=0, fine=1)
        return
    m, d = 6, 4
    v, f, u = [], [], []
    for j in range(d + 1):
        for i in range(m + 1):
            up = .004 + (.016 if i % 2 else 0) + (.009 if j % 2 else 0) + k.r.uniform(0, .004)
            v.append((-.30 + .60 * i / m, up, -.225 + .45 * j / d))
    for j in range(d):
        for i in range(m):
            a = j * (m + 1) + i
            q = (a, a + m + 1, a + m + 2, a + 1)
            f.append(q)
            u.append([(v[x][0] / .60 + .5, .5 - v[x][2] / .45) for x in q])
    c = len(f)
    f += [tuple(x[::-1]) for x in f]
    u += [None] * c
    k.add(v, f, PAPER, u, prints=["map"] * c + [None] * c, angle=5)
    k.tube([(math.cos(TAU * i / 14) * .035 + .06, .028, math.sin(TAU * i / 14) * .030 - .03) for i in range(14)], .0012, RED, 4, close=True, flat=.4)


@model("items", "credit_card", 1)
def credit_card(k, n):
    k.cut(k.rounded(.0856, .0540, .0032), .0009, (0, .0006, 0), Mat("vinyl", "1f3f5a"), (-90, 0, 0), bevel=0)
    k.box((.0856, .0001, .016), (0, .00112, .010), Mat("vinyl", "2f6a8a"), bevel=0)
    k.box((.0115, .0002, .0090), (-.026, .00116, -.006), BRASS, bevel=0)
    k.text("CASCARA SAVINGS", .0050, (-.006, .0012, -.0195), WHITE, (-90, 0, 0), font=HEAVY, depth=0, fine=1)
    k.text("0000 1234 5678 0000", .0052, (0, .0012, .0080), WHITE, (-90, 0, 0), font=SANS, depth=0, fine=1)
    k.text("VALID THRU 09/29", .0030, (.012, .0012, .0165), WHITE, (-90, 0, 0), font=SANS, depth=0, fine=1)


@model("items", "price_gun", 1)
def price_gun(k, n):
    k.push((0, .022, 0), (0, 0, 0))
    k.box((.155, .038, .048), (0, 0, -.045), PLASTIC.of("d8b020"), bevel=.006)
    k.cyl(.034, .032, (.030, 0, -.078), PLASTIC.of("d8b020"), sides=22, bevel=.004)
    k.cyl(.026, .034, (.030, 0, -.078), PAPER, sides=20, bevel=0)
    k.box((.028, .026, .115), (.045, 0, .030), PLASTIC.of("2a2c30"), (0, 12, 0), bevel=.007)
    k.tube([(-.030, 0, -.020), (-.022, 0, .025), (.004, 0, .070)], [.008, .007, .006], CHROME, 8)
    k.box((.030, .022, .030), (-.090, 0, -.040), BLACK, bevel=.004)
    k.box((.022, .0006, .016), (-.108, -.010, -.040), PAPER, (0, 0, 18), bevel=0)
    k.text("$4.99", .0062, (-.108, -.0092, -.040), RED, (-90, 0, 0), font=HEAVY, depth=0, fine=1)
    k.pop()
