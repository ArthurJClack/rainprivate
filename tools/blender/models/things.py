"""Pockets, drawers and gutters: litter, cutlery, papers, pills, jewelry, cameras. Lying or standing at the origin."""
import math

from kit import BAG, CARD, CAST, CERAMIC, CHROME, FABRIC, FOAM, GLASS, LEAF, LEATHER, PAINT, PAPER, PLASTIC, RUBBER, STEEL, STONE, WOOD, ZINC, Mat, glow
from . import model
from .goods import bottle as stand_bottle, can as stand_can
from .tools import BRASS, HEAVY, SANS, TAU, flat, ring, rod

BLACK = PLASTIC.of("17181a")
HAND = "C:/Windows/Fonts/segoeprb.ttf"
SERIF = "C:/Windows/Fonts/cambriab.ttf"
SHARDS = Mat("chrome", "5a3210", wear=0)


def page(k, w, h, y, turn=0, at=(0, 0), name=None, mat=None, curl=0.0, fine=0):
    """A sheet of paper lying down, one corner up if curl."""
    if name and not curl:
        k.pane(w, h, (at[0], y, at[1]), name, (-90, turn, 0), fine=fine)
        k.box((w, .0004, h), (at[0], y - .0004, at[1]), mat or PAPER, (0, turn, 0), bevel=0, fine=max(fine, 2))
        return
    k.box((w, .0005, h), (at[0], y - .0002, at[1]), mat or PAPER, (0, turn, 0), bevel=0, fine=fine)


def lines(k, w, n, x, z, y, gap=.011, mat=None):
    """Writing one can't read from here."""
    for i in range(n):
        q = w * (k.r.uniform(.82, 1.0) if i < n - 1 else .5)
        k.box((q, .0002, gap * .28), (x - (w - q) / 2, y, z + i * gap), mat or PAINT.of("55585c"), bevel=0, fine=1)


@model("items", "plate", 3)
def plate(k, n):
    m = CERAMIC if n < 2 else PAPER.of("f0ece0")
    k.lathe([(0, .004), (.070, .004), (.078, .000), (.082, .003), (.128, .019), (.131, .021), (.128, .0225), (.080, .0085), (0, .0075)], (0, 0, 0), m, sides=36)
    if n < 2:
        k.lathe([(.119, .0195), (.126, .0220)][::-1], (0, .0006, 0), PAINT.of("2a5a8a"), sides=36, fine=2)
    if n == 1:
        k.soft((.075, .010, .050), (.01, .012, .01), Mat("crust", "8a3a1c"), (0, 30, 0), .5, .5, rough=.003)
        for i in range(11):
            a = k.r.uniform(0, TAU)
            k.ball(k.r.uniform(.003, .006), (math.cos(a) * .055, .010, math.sin(a) * .05), Mat("crust", "c89a5a"), 6, fine=2)
        k.push((.02, .022, -.01), (0, 62, 5))
        fork(k)
        k.pop()


def fork(k):
    k.tube([(-.100, .003, 0), (-.05, .004, 0), (.015, .003, 0), (.040, .005, 0)], [.0060, .0042, .0032, .0046], CHROME, 8, flat=.45)
    k.box((.026, .0018, .023), (.052, .0055, 0), CHROME, bevel=.0006)
    for i in range(4):
        k.tube([(.062, .0055, -.0098 + i * .0065), (.082, .0050, -.0098 + i * .0065), (.103, .0085, -.0092 + i * .0061)], [.0018, .0016, .0008], CHROME, 5)


@model("items", "cutlery", 4)
def cutlery(k, n):
    if n == 0:
        fork(k)
    elif n == 1:
        k.tube([(-.105, .004, 0), (-.05, .005, 0), (.0, .004, 0)], [.0068, .0062, .0045], CHROME, 8, flat=.55)
        flat(k, [(-.002, -.0045), (.05, -.009), (.095, -.0085), (.110, .002), (.100, .0075), (-.002, .0050)], .0012, .0032, CHROME, .0004)
    elif n == 2:
        k.tube([(-.100, .003, 0), (-.05, .004, 0), (.02, .003, 0), (.045, .005, 0)], [.0060, .0042, .0032, .0040], CHROME, 8, flat=.45)
        k.ball(.020, (.070, .0062, 0), CHROME, 18, squash=(1.5, .24, 1))
        k.ball(.017, (.070, .0088, 0), CHROME.shade(.45), 16, squash=(1.5, .16, 1), fine=2)
    else:
        for s in (-1, 1):
            rod(k, (-.115, .0035, s * .006), (.115, .0028, s * .003), .0034, WOOD.of("a83a28"), 8, .0018)
        k.box((.030, .012, .030), (.085, .0, 0), CERAMIC.of("3a5a7a"), bevel=.003)


@model("items", "kitchen_knife", 3)
def kitchen_knife(k, n):
    """Chef's, cleaver, bread."""
    h = [BLACK, WOOD.of("4a2a18"), WOOD.of("7a4a28")][n]
    k.box((.115, .020, .026), (-.115, .010, 0), h, bevel=.006)
    for i in range(3):
        k.cyl(.0032, .0206, (-.155 + i * .038, .010, 0), CHROME, sides=10, bevel=0, fine=2)
    if n == 0:
        flat(k, [(-.058, -.024), (.05, -.023), (.110, -.014), (.150, .010), (.05, .012), (-.058, .013)], .0020, .009, CHROME, .0006)
    elif n == 1:
        flat(k, [(-.058, -.060), (.115, -.060), (.120, -.055), (.120, .020), (.112, .025), (-.030, .025), (-.058, .012)], .0032, .0085, STEEL, .0010)
        flat(k, ring(.006, 12, x=.105, y=.012), .0004, .0118, BLACK.shade(.3), 0, 2)
    else:
        o = [(-.058, -.012)]
        for i in range(13):
            o += [(-.05 + i * .0165, -.013), (-.042 + i * .0165, -.0165)]
        flat(k, o + [(.172, -.004), (.165, .014), (-.058, .013)], .0018, .009, CHROME, 0)


@model("items", "pill_bottle", 4)
def pill_bottle(k, n):
    if n == 3:                                        # a baggie of them
        k.soft((.062, .014, .080), (0, .007, 0), GLASS, puff=.4, round_=.25, n=6)
        k.box((.060, .002, .008), (0, .008, -.040), PLASTIC.of("d83a3a"), bevel=0)
        for i in range(17):
            k.cyl(.0038, .0028, (k.r.uniform(-.021, .021), .004 + (i % 3) * .0024, k.r.uniform(-.018, .03)), PAINT.of(["e8e4e0", "6aa8d8", "e8a0b8"][i % 3]), (k.r.uniform(-30, 30), 0, k.r.uniform(-30, 30)), sides=10, bevel=.0006, fine=0 if i % 2 else 2)
        return
    c = [Mat("chrome", "d8701c", glass=True), PLASTIC.of("e8e8e4"), PLASTIC.of("2a6a3a")][n]
    r, h = [(.017, .052), (.021, .062), (.024, .085)][n]
    k.lathe([(0, 0), (r - .001, 0), (r, .002), (r, h), (r * .82, h + .004), (r * .82, h + .008)], (0, 0, 0), c, sides=24)
    k.cyl(r * 1.02, .016, (0, h + .014, 0), PLASTIC.of("f0f0ec"), sides=22, bevel=.0015)
    for i in range(16):
        a = TAU * i / 16
        k.box((.0012, .013, .0012), (math.cos(a) * r * 1.02, h + .014, math.sin(a) * r * 1.02), PLASTIC.of("d8d8d4"), (0, -math.degrees(a), 0), bevel=0, fine=1)
    k.lathe([(r + .0004, .006), (r + .0004, h - .006)], (0, 0, 0), PAPER, (0, -90, 0), 24, print_band=[(0, ["rx", "painkiller", "vitamins"][n])])
    if n == 0:
        for i in range(12):
            k.ball(.0042, (k.r.uniform(-.009, .009), .005 + i * .0018, k.r.uniform(-.009, .009)), PAINT.of("f0ece4"), 6, squash=(1, .6, 1), fine=2)


@model("items", "drug_brick", 3)
def drug_brick(k, n):
    w = Mat("bag", "b08a50") if n < 2 else BAG.of("2a4a3a")
    k.box((.145, .052, .215), (0, .026, 0), w, bevel=.006)
    for z in (-.055, .055):
        k.box((.147, .0535, .044), (0, .026, z), Mat("bag", "c8a468"), bevel=.006, fine=2)
    if n == 1:
        k.box((.090, .0015, .070), (.01, .0522, .01), PAINT.of("f4f2ee"), (0, 18, 0), bevel=0)
        for s in (-1, 1):
            k.push((.01, .053, .01), (0, 18, 0))
            k.sheet(.040, .072, lambda u, v: .010 * (1 + u) ** 1.2 * .5, (s * .058, 0, 0), w.shade(.9), (0, 0 if s > 0 else 180, 0), nx=4, nz=3)
            k.pop()
        k.ball(.022, (.02, .050, .015), PAINT.of("f8f6f2"), 10, squash=(1.3, .5, 1), half=True)
        for i in range(8):
            k.ball(k.r.uniform(.002, .005), (.09 + k.r.uniform(0, .05), .002, k.r.uniform(-.05, .08)), PAINT.of("f4f2ee"), 6, fine=2)
    else:
        from .signs import star
        k.cyl(.034, .0004, (0, .0523, 0), PAINT.of("8a2020" if n == 0 else "d8c060"), sides=24, bevel=0, fine=2)
        flat(k, star(6, .026, .012), .0004, .0526, PAINT.of("e8d8b0" if n == 0 else "1a3a2a"), 0, 2)


@model("items", "baggie", 4)
def baggie(k, n):
    """Powder, pills, weed, crystal."""
    k.soft((.055, .012, .070), (0, .006, 0), GLASS, puff=.4, round_=.25, n=6)
    k.box((.054, .0018, .0045), (0, .0075, -.034), PLASTIC.of(["d83a3a", "3a6ad8", "3a9a4a", "e8e8e4"][n]), bevel=0)
    for i in range((9, 14, 16, 18)[n]):
        x, z = k.r.uniform(-.018, .018), k.r.uniform(-.012, .026)
        if n == 0:
            k.ball(k.r.uniform(.006, .011), (x, .004, z), PAINT.of("f4f2ee"), 7, squash=(1, .5, 1))
        elif n == 1:
            k.cyl(.0036, .0025, (x, .003 + i % 3 * .002, z), PAINT.of(["e8a0b8", "a0d0e8", "e8e0a0"][i % 3]), (k.r.uniform(-40, 40), 0, 0), sides=9, bevel=.0005)
        elif n == 2:
            k.ball(k.r.uniform(.005, .008), (x, .005, z), LEAF.of(["5a7a3a", "6a8a40", "7a6a3a"][i % 3]), 6, squash=(1, .8, 1.2))
        else:
            k.box((k.r.uniform(.003, .008), .003, k.r.uniform(.002, .005)), (x, .004 + i % 3 * .002, z), Mat("chrome", "d8ecf0", glass=True), (k.r.uniform(-40, 40), k.r.uniform(0, 180), k.r.uniform(-40, 40)), bevel=0)


@model("items", "scale_pocket", 1)
def scale_pocket(k, n):
    k.box((.075, .016, .125), (0, .008, 0), BLACK, bevel=.003)
    k.box((.062, .002, .068), (0, .0170, -.022), CHROME, bevel=.0008)
    k.pane(.044, .017, (0, .0164, .026), "scale_lcd", (-90, 0, 0), shine=.5)
    for i in range(4):
        k.box((.011, .0015, .006), (-.022 + i * .0147, .0165, .045), PLASTIC.of("4a4c50"), bevel=.0005, fine=2)
    k.ball(.005, (.005, .019, -.02), PAINT.of("f4f2ee"), 8, squash=(1.5, .5, 1.2))


@model("items", "jar", 4)
def jar(k, n):
    """Weed, moonshine, pickles, pennies."""
    r, h = .041, .115
    what = [LEAF.of("5a7a3a"), Mat("chrome", "dce8e8"), Mat("chrome", "8a9a3a"), Mat("chrome", "b0683a")][n]
    if n == 0:
        for i in range(34):
            a, q = k.r.uniform(0, TAU), k.r.uniform(0, .028)
            k.ball(k.r.uniform(.008, .012), (math.cos(a) * q, .012 + i * .0023, math.sin(a) * q), LEAF.of(k.r.choice(["5a7a3a", "6a8a40", "7a6a3a"])), 6, fine=0 if i % 2 else 2)
    elif n == 3:
        for i in range(60):
            a, q = k.r.uniform(0, TAU), k.r.uniform(.008, .029)
            k.cyl(.0095, .0016, (math.cos(a) * q, .005 + i * .0011, math.sin(a) * q), what.shade(k.r.uniform(.6, 1.2)), (k.r.uniform(-35, 35), 0, k.r.uniform(-35, 35)), sides=10, bevel=0, fine=0 if i % 3 == 0 else 2)
    else:
        k.cyl(r - .003, h * .84, (0, h * .43 + .003, 0), what, sides=20, bevel=0)
        if n == 2:
            for i in range(6):
                a = TAU * i / 6
                k.tube([(math.cos(a) * .031, .012, math.sin(a) * .031), (math.cos(a) * .034, .05, math.sin(a) * .034), (math.cos(a) * .030, .090, math.sin(a) * .030)], [.008, .0105, .007], Mat("ceramic", "6a8a2a"), 8)
    k.lathe([(0, .001), (r - .003, .001), (r, .005), (r, h - .012), (r * .84, h), (r * .84, h + .014)], (0, 0, 0), GLASS, sides=24)
    k.lathe([(r * .88, h), (r * .88, h + .015), (r * .80, h + .017), (0, h + .017)], (0, 0, 0), BRASS if n % 2 else ZINC, sides=24)
    if n in (1, 2):
        k.box((.044, .030, .0010), (0, .06, r), PAPER, bevel=0, fine=2)
        k.text(["", "XXX", "DILL"][n], .015, (0, .06, r + .0008), PAINT.of("2a2a2a"), font=HAND, depth=0, fine=1)


@model("items", "lockpick", 3)
def lockpick(k, n):
    """A set in its roll, a slim jim, a bump key."""
    if n == 0:
        k.box((.155, .004, .105), (0, .002, 0), LEATHER.of("2a1a12"), bevel=.001)
        k.box((.155, .003, .045), (0, .0055, .028), LEATHER.of("3a2418"), bevel=.001)
        for i in range(9):
            x = -.062 + i * .0155
            k.box((.0060, .0012, .080), (x, .0075, -.008), STEEL, bevel=0, fine=0 if i % 2 == 0 else 2)
            tip = [(0, 0), (.004, .004), (-.003, .003), (.005, -.002), (0, .006)][i % 5]
            k.tube([(x, .0078, -.046), (x + .001, .0078, -.066), (x + tip[0], .0078 + abs(tip[1]) * .5, -.074)], [.0014, .0011, .0009], STEEL, 5)
            k.box((.0002, .0010, .044), (x + .0077, .0072, .028), LEATHER.of("c8a878"), bevel=0, fine=1)
    elif n == 1:
        flat(k, [(-.30, -.016), (.26, -.016), (.26, -.004), (.275, -.004), (.275, -.016), (.300, -.016), (.300, .016), (.272, .016), (.272, .006), (.258, .006), (.258, .016), (-.30, .016)], .0014, 0, STEEL, 0)
        k.box((.09, .006, .036), (-.265, .003, 0), RUBBER.of("b82a20"), bevel=.002)
    else:
        flat(k, ring(.0115, 16) + [], .0022, 0, BRASS, .0004)
        flat(k, [(.008, -.004), (.040, -.004), (.043, -.001), (.040, .001), (.0375, .0035), (.034, .0005), (.031, .0035), (.0275, .0005), (.0245, .0035), (.021, .0005), (.018, .0035), (.008, .004)], .0020, 0, BRASS, .0002)
        flat(k, ring(.0035, 10, x=-.005), .0002, .0022, BLACK.shade(.3), 0, 2)
        k.cyl(.0145, .0035, (.018, .0022 + .004, 0), RUBBER, (0, 0, 90), sides=14, bevel=0)


@model("items", "camera", 5)
def camera(k, n):
    """Digital, film, body cam, dash cam, camcorder."""
    if n < 2:
        body = BLACK if n == 0 else Mat("chrome", "b8bac0")
        k.box((.130, .085, .042), (0, .0425, 0), body, bevel=.008)
        k.box((.132, .046, .044), (0, .038, 0), LEATHER.of("1a1a1b"), bevel=.004, fine=2)
        k.cut([(-.025, 0), (.025, 0), (.017, .020), (-.017, .020)], .040, (0, .084, 0), body, bevel=.003)
        k.push((0, .042, .022), (90, 0, 0))
        k.lathe([(.034, 0), (.034, .012), (.031, .014), (.031, .040), (.029, .044), (.026, .044), (.022, .034), (0, .034)], (0, 0, 0), BLACK, sides=28)
        k.ball(.021, (0, .026, 0), Mat("chrome", "2a2a4a"), 14, squash=(1, .55, 1))
        for q in (.018, .024, .030):
            k.lathe([(.0316, q), (.0316, q + .002)], (0, 0, 0), BLACK.shade(2), sides=28, fine=1)
        k.pop()
        k.cyl(.0085, .008, (.045, .088, 0), CHROME, sides=16, bevel=.001)
        k.cyl(.011, .010, (-.045, .089, 0), BLACK if n == 0 else CHROME, sides=18, bevel=.001)
        k.text("LUMEN", .008, (0, .092, .0205), PAINT.of("e8e8e4"), font=HEAVY, depth=.0003, fine=1)
        if n == 0:
            k.box((.072, .050, .001), (-.012, .040, -.0215), glow("6a8aa8", .35), bevel=0)
        for s in (-1, 1):
            k.tube([(s * .064, .072, 0), (s * .10, .030, .01), (s * .11, .004, .04), (s * .04, .003, .09), (0, .003, .095)], .0035, FABRIC.of("1c1c1d"), 5, flat=.4)
    elif n == 2:
        k.box((.060, .088, .024), (0, .044, 0), BLACK, bevel=.006)
        k.cyl(.0135, .006, (0, .066, .0135), BLACK.shade(1.6), (90, 0, 0), sides=20, bevel=.001)
        k.ball(.008, (0, .066, .0150), Mat("chrome", "1a1a3a"), 10, squash=(1, 1, .4))
        k.cyl(.0025, .001, (.020, .078, .0125), glow("ff3020", 1.6), (90, 0, 0), sides=8, bevel=0)
        k.cyl(.013, .003, (0, .030, .013), BLACK.shade(1.8), (90, 0, 0), sides=20, bevel=.001)
        k.box((.030, .050, .008), (0, .040, -.016), STEEL, bevel=.002, fine=2)
        k.text("PCPD", .007, (0, .0495, .0123), PAINT.of("d8d8d4"), font=HEAVY, depth=0, fine=1)
    elif n == 3:
        k.box((.085, .046, .026), (0, .023, 0), BLACK, bevel=.005)
        k.push((-.015, .024, .013), (90, 0, 0))
        k.lathe([(.017, 0), (.017, .010), (.013, .012), (0, .009)], (0, 0, 0), BLACK.shade(1.4), sides=20)
        k.pop()
        k.tube([(0, .044, 0), (0, .062, -.004)], .005, BLACK, 8)
        k.cyl(.024, .008, (0, .067, -.006), RUBBER, (-20, 0, 0), sides=20, bevel=.002)
        k.box((.030, .020, .001), (.022, .026, .0133), glow("7090b0", .3), bevel=0, fine=2)
    else:
        k.box((.062, .066, .125), (0, .033, 0), BLACK.shade(1.7), bevel=.010)
        k.push((0, .036, .062), (90, 0, 0))
        k.lathe([(.026, 0), (.026, .028), (.022, .028), (.018, .018), (0, .018)], (0, 0, 0), BLACK, sides=24)
        k.pop()
        k.box((.004, .052, .075), (-.056, .036, .02), BLACK, (0, 60, 0), bevel=.002)
        k.box((.001, .044, .064), (-.0535, .036, .0225), glow("6a8aa8", .4), (0, 60, 0), bevel=0, fine=2)
        k.tube([(.030, .010, -.05), (.046, .020, -.02), (.046, .040, .02), (.030, .052, .05)], .008, LEATHER.of("1c1c1d"), 6, flat=.4)


@model("items", "jewelry", 6)
def jewelry(k, n):
    gem = Mat("chrome", "d8f0ff")
    if n == 0:
        k.push((0, .0098, 0), (90, 0, 0))
        k.tube([(math.cos(a) * .0092, 0, math.sin(a) * .0092) for a in [TAU * i / 24 for i in range(24)]], .0011, BRASS, 8, close=True)
        k.pop()
        k.lathe([(0, 0), (.0034, .0032), (.0026, .0046), (0, .0046)], (0, .0188, 0), gem, sides=8, angle=10)
        for i in range(4):
            a = TAU * (i + .5) / 4
            rod(k, (math.cos(a) * .0012, .0185, math.sin(a) * .0012), (math.cos(a) * .0034, .0232, math.sin(a) * .0034), .0004, BRASS, 4, fine=2)
    elif n in (1, 2):
        many = 46 if n == 1 else 34
        pts = [(math.cos(TAU * i / many) * (.062 + .008 * math.sin(3 * TAU * i / many)), .003, math.sin(TAU * i / many) * (.050 + .006 * math.cos(2 * TAU * i / many))) for i in range(many)]
        if k.lod:                                     # a string of it is enough from there
            k.tube(pts, .0022 if n == 1 else .0044, BRASS if n == 1 else Mat("ceramic", "f0e8dc"), 6, close=True)
        elif n == 1:
            for i, p in enumerate(pts):
                q = pts[(i + 1) % many]
                a = -math.degrees(math.atan2(q[2] - p[2], q[0] - p[0]))
                k.push(p, (0, a, 0))
                k.push((0, 0, 0), (90 * (i % 2), 0, 0))
                k.tube([(math.cos(b) * .0058, 0, math.sin(b) * .0034) for b in [TAU * j / 10 for j in range(10)]], .0013, BRASS, 5, close=True)
                k.pop()
                k.pop()
        else:
            for i, p in enumerate(pts):
                k.ball(.0048, (p[0], .0048, p[2]), Mat("ceramic", "f0e8dc"), 10)
    elif n == 3:
        for s in (-1, 1):
            k.push((s * .012, .0025, 0), (0, s * 14, 0))
            k.lathe([(0, 0), (.0042, .0015), (.0034, .0035), (0, .0035)], (0, 0, 0), Mat("chrome", "2a9a5a"), sides=8, angle=10)
            k.tube([(0, .001, -.004), (0, .003, -.010), (.002, .002, -.013), (.004, .001, -.010)], .0005, BRASS, 5)
            k.lathe([(0, 0), (.0032, .0012), (.0025, .003), (0, .003)], (0, 0, .009), gem, sides=8, angle=10)
            k.pop()
    elif n == 4:
        from .signs import fish
        k.push((0, .003, 0), (-90, 0, 0))
        k.cut(fish(0, 0, .046), .004, (0, 0, 0), BRASS, bevel=.0014)
        k.pop()
        k.ball(.0022, (.012, .0056, -.002), Mat("chrome", "b82a30"), 8)
        for i in range(6):
            k.ball(.0014, (-.010 + i * .0034, .0056, .001 + .002 * math.sin(i)), gem, 6, fine=2)
    else:
        for i in range(17):
            a, q = k.r.uniform(0, TAU), k.r.uniform(0, .032)
            c = ["d8f0ff", "c02a3a", "2a9a5a", "2a4ac0", "d8f0ff"][i % 5]
            s = k.r.uniform(.0024, .0052)
            k.lathe([(0, -s * .8), (s, .0), (s * .7, s * .4), (0, s * .4)], (math.cos(a) * q, s * .8, math.sin(a) * q), Mat("chrome", c), (k.r.uniform(-25, 25), 0, k.r.uniform(-25, 25)), 8, angle=10, fine=0 if i < 11 else 2)


@model("items", "glasses_item", 2)
def glasses_item(k, n):
    m = BLACK if n == 0 else Mat("chrome", "c8a050")
    for s in (-1, 1):
        o = [(s * .033 + math.cos(a) * .026 * (1 if abs(math.cos(a)) < .9 else .96), .021 + math.sin(a) * (.019 if n == 0 else .017), .0) for a in [TAU * i / 24 for i in range(24)]]
        k.tube(o, .0024 if n == 0 else .0011, m, 6, close=True)
        k.cut([(p[0], p[1]) for p in o], .0012, (0, 0, 0), Mat("chrome", "14161a") if n == 0 else GLASS)
        k.tube([(s * .059, .028, 0), (s * .066, .028, -.006), (s * .066, .027, -.09), (s * .064, .014, -.130)], [.003, .0028, .0022, .0026] if n == 0 else .0012, m, 6)
    k.tube([(-.0085, .026, 0), (0, .029, .002), (.0085, .026, 0)], .0024 if n == 0 else .0011, m, 6)


@model("items", "umbrella_item", 1)
def umbrella_item(k, n):
    k.push((0, .030, 0), (0, 0, -90))
    k.lathe([(.004, -.42), (.012, -.40), (.030, -.22), (.034, -.02), (.026, .16), (.030, .19)], (0, 0, 0), FABRIC.of("1c2c3c"), sides=12)
    for i in range(8):
        a = TAU * i / 8
        k.tube([(math.cos(a) * .013, -.40, math.sin(a) * .013), (math.cos(a + .3) * .033, -.12, math.sin(a + .3) * .033), (math.cos(a + .5) * .029, .18, math.sin(a + .5) * .029)], .003, FABRIC.of("16222e"), 5, fine=2)
    k.lathe([(.031, .03), (.0345, .035), (.0345, .05), (.031, .055)], (0, 0, 0), BLACK, sides=14)
    k.pop()
    rod(k, (-.47, .030, 0), (-.40, .030, 0), .004, CHROME, 8)
    k.tube([(.17, .030, 0), (.34, .030, 0), (.385, .030, .012), (.405, .030, .040), (.385, .030, .066), (.350, .030, .070)], .011, WOOD.of("8a5a30"), 10)


@model("items", "rope", 2)
def rope(k, n):
    m = FABRIC.of("c8b084" if n == 0 else "d86a20")
    for i in range(7):
        q = .115 + .014 * math.sin(i * 2.1)
        k.tube([(math.cos(a) * q, .010 + (i % 4) * .013 + .004 * math.sin(a * 3 + i), math.sin(a) * q * .85 + (i // 4) * .010) for a in [TAU * j / 24 for j in range(24)]], .0072, m.shade(1 - (i % 3) * .06), 7, close=True, fine=0 if i % 2 == 0 else 2)
    k.tube([(.09, .055, .03), (.13, .062, .06), (.16, .010, .10), (.24, .008, .09), (.29, .008, .13)], .0072, m, 7)
    if n == 1:
        for i in range(6):
            k.tube([(.10 + .034 * math.cos(b), .032 + .034 * math.sin(b), -.03 + i * .011) for b in [TAU * j / 14 for j in range(14)]], .0068, m.shade(.9), 6, close=True, fine=0 if i % 2 == 0 else 2)


@model("items", "evidence_bag", 2)
def evidence_bag(k, n):
    k.sheet(.20, .28, lambda u, v: .003 + .010 * max(1 - u * u - v * v, 0) + .002 * math.sin(u * 9 + v * 5), (0, .010, 0), GLASS, nx=8, nz=10)
    k.box((.20, .0008, .28), (0, .0006, 0), PLASTIC.of("d8dcd8"), bevel=0)
    k.box((.196, .0004, .070), (0, .0165, -.100), PAPER, bevel=0)
    k.text("EVIDENCE", .022, (0, .0170, -.118), PAINT.of("b82018"), (-90, 0, 0), font=HEAVY, depth=0, fine=2)
    lines(k, .16, 3, 0, -.098, .0170)
    k.box((.196, .0006, .012), (0, .0168, -.137), PAINT.of("d83020"), bevel=0)
    if n == 0:
        k.push((0, .007, .045), (0, 24, 0), .8)
        flat(k, [(-.085, .020), (.085, .020), (.085, -.006), (.020, -.008), (.005, -.075), (-.040, -.075), (-.030, -.006), (-.085, -.004)], .013, 0, CAST, .002)
        k.pop()
    else:
        for i in range(3):
            k.push((-.03 + i * .03, .006, .04 + i % 2 * .02), (0, i * 50, 90))
            k.lathe([(0, -.009), (.0048, -.009), (.0048, .009), (.0044, .009), (.0044, -.006)], (0, 0, 0), BRASS, sides=12)
            k.pop()


@model("items", "document", 6)
def document(k, n):
    """Contract, passport, deed, warrant, photo, sticky notes."""
    if n in (0, 2):
        for i in range(3):
            page(k, .216, .279, .0006 + i * .0006, k.r.uniform(-4, 4))
        y = .0024
        k.text(["LEASE", "", "DEED"][n], .016, (0, y, -.112), PAINT.of("26282c"), (-90, 0, 0), font=SERIF, depth=0, fine=2)
        lines(k, .165, 13, 0, -.090, y)
        lines(k, .165, 1, .04, .10, y)
        k.text("M. Halvorsen", .012, (-.035, y, .094), PAINT.of("1c2c6a"), (-90, 0, 0), font="C:/Windows/Fonts/segoesc.ttf", depth=0, fine=1)
        if n == 2:
            for q, c in ((.021, "b8902c"), (.016, "d8b04c")):
                k.cyl(q, .0006, (.065, y + (.021 - q) * .04, .105), Mat("chrome", c), sides=26, bevel=0, fine=2)
            k.tube([(.060, y, .12), (.055, y, .145)], .004, FABRIC.of("a82a28"), 4, flat=.1, fine=2)
        else:
            k.box((.007, .001, .024), (-.095, y + .0004, -.128), STEEL, bevel=0, fine=2)
    elif n == 1:
        k.box((.088, .006, .125), (0, .003, 0), LEATHER.of("1a2a4a"), bevel=.0015)
        k.text("PASSPORT", .010, (0, .0062, -.044), Mat("chrome", "d0a040"), (-90, 0, 0), font=SERIF, depth=0, fine=2)
        flat(k, ring(.017, 24), .0003, .0060, Mat("chrome", "d0a040"), 0, 2)
        flat(k, ring(.014, 24), .0003, .0062, LEATHER.of("1a2a4a"), 0, 2)
        from .signs import star
        flat(k, star(5, .011, .0045), .0003, .0064, Mat("chrome", "d0a040"), 0, 2)
        k.box((.086, .0044, .123), (.0014, .003, 0), PAPER, bevel=0, fine=2)
    elif n == 3:
        page(k, .216, .279, .0008, 0, name="warrant")
        k.sheet(.216, .09, lambda u, v: .010 * (1 - v) * .5, (0, .0009, -.185), PAPER, nx=2, nz=4)
    elif n == 4:
        page(k, .10, .15, .0012, -8, name="photo")
        page(k, .10, .15, .0004, 14, (.02, .02))
    else:
        for i in range(12):
            k.box((.076, .0012, .076), (0, .0006 + i * .0012, 0), PAPER.of("f0dc60"), (0, k.r.uniform(-1, 1), 0), bevel=0, fine=0 if i in (0, 11) else 2)
        k.sheet(.076, .076, lambda u, v: .012 * max(v, 0) ** 2, (0, .0148, 0), PAPER.of("f4e070"), nx=2, nz=6)
        k.text("CALL DUTCH", .009, (0, .0152, -.018), PAINT.of("1c2c6a"), (-90, 0, 0), font=HAND, depth=0, fine=1)
        k.text("BEFORE 6", .009, (0, .0152, -.004), PAINT.of("1c2c6a"), (-90, 0, 0), font=HAND, depth=0, fine=1)


@model("items", "flowers", 3)
def flowers(k, n):
    """Bouquet lying down, a vase, a wreath."""
    r = k.r
    pal = [["d83a5a", "f0e8e0", "e8a0b0"], ["e8b030", "f0e8e0", "d86a20"], ["f0e8e0", "7a5aa8", "f0e8e0"]][n]
    def bloom(p, s, c, up=(0, 0, 0)):
        k.push(p, up)
        if k.lod:
            k.ball(s * .85, (0, 0, 0), FABRIC.of(c), 7 if k.lod == 1 else 5, squash=(1, .3, 1))
        for q in range(0 if k.lod else 2):
            for i in range(6 - q):
                a = TAU * i / (6 - q) + q * .5
                k.push((math.cos(a) * s * (.55 - q * .28), s * .12 * q, math.sin(a) * s * (.55 - q * .28)), (0, -math.degrees(a), 28 + q * 24))
                k.ball(s * .42, (0, 0, 0), FABRIC.of(c), 6, squash=(1, .18, .72), fine=0 if q == 0 else 1)
                k.pop()
        k.ball(s * .20, (0, s * .16, 0), PAINT.of("e8c040"), 6, fine=2)
        k.pop()
    if n == 0:
        k.push((0, .05, .05), (80, 0, 0))
        k.lathe([(.014, -.20), (.030, -.05), (.090, .10)], (0, 0, 0), PAPER.of("d8c8b0"), sides=14)
        for i in range(12):
            a, q = r.uniform(0, TAU), r.uniform(0, .065)
            bloom((math.cos(a) * q, .10 + r.uniform(-.01, .035), math.sin(a) * q), r.uniform(.026, .036), pal[i % 3])
            k.ball(.018, (math.cos(a + 1) * .070, .085, math.sin(a + 1) * .070), LEAF, 6, squash=(1, .2, .5), fine=2)
        for i in range(6):
            a = TAU * i / 6
            rod(k, (math.cos(a) * .008, -.19, math.sin(a) * .008), (math.cos(a) * .012, -.29, math.sin(a) * .012), .0024, LEAF, 5)
        k.tube([(math.cos(a) * .020, -.13, math.sin(a) * .020) for a in [TAU * i / 12 for i in range(12)]], .004, FABRIC.of("a82a4a"), 5, close=True)
        k.pop()
    elif n == 1:
        k.lathe([(0, .003), (.034, .003), (.046, .05), (.040, .12), (.026, .16), (.034, .185), (.031, .185), (.023, .16)], (0, 0, 0), Mat("ceramic", "3a6a8a"), sides=24)
        for i in range(9):
            a = TAU * i / 9
            q, h = (.055 if i % 2 else .10), .30 + r.uniform(-.03, .06)
            k.tube([(0, .15, 0), (math.cos(a) * q * .4, .23, math.sin(a) * q * .4), (math.cos(a) * q, h, math.sin(a) * q)], .0022, LEAF, 5)
            bloom((math.cos(a) * q, h, math.sin(a) * q), r.uniform(.030, .042), pal[i % 3], (math.sin(a) * 25, 0, -math.cos(a) * 25))
            k.push((math.cos(a + .4) * q * .5, .235, math.sin(a + .4) * q * .5), (0, -math.degrees(a), 30))
            k.ball(.030, (0, 0, 0), LEAF, 6, squash=(1, .12, .45), fine=0 if i % 2 else 2)
            k.pop()
    else:
        k.push((0, .19, 0), (90, 0, 0))
        k.tube([(math.cos(a) * .15, 0, math.sin(a) * .15) for a in [TAU * i / 24 for i in range(24)]], .028, LEAF.of("3a5a30"), 8, close=True)
        for i in range(44):
            a = TAU * i / 44
            q = .15 + r.uniform(-.035, .035)
            k.push((math.cos(a) * q, .018, math.sin(a) * q), (r.uniform(-30, 30), r.uniform(0, 360), r.uniform(-30, 30)))
            k.ball(.026, (0, 0, 0), LEAF.of(["3a5a30", "4d7a3a", "5a7a4a"][i % 3]), 6, squash=(1, .12, .4), fine=0 if i % 2 else 2)
            k.pop()
        for i in range(9):
            a = TAU * i / 9
            bloom((math.cos(a) * .15, .032, math.sin(a) * .15), .032, pal[i % 3])
        k.pop()
        for s in (-1, 1):
            k.tube([(0, .05, .035), (s * .03, .02, .04), (s * .045, -.0 + .012, .042)], .008, FABRIC.of("5a3a7a"), 4, flat=.12)


@model("items", "newspaper", 3)
def newspaper(k, n):
    """Folded, open, a bundle."""
    if n == 0:
        k.box((.29, .012, .19), (0, .006, 0), PAPER.shade(.92), bevel=.004)
        k.pane(.285, .185, (0, .0123, 0), "news_0", (-90, 0, 0), crop=(0, .5, 1, 1))
    elif n == 1:
        for s in (-1, 1):
            k.push((s * .145, 0, 0))
            k.sheet(.29, .38, lambda u, v: .004 + .012 * (1 - s * u) * .5 + .003 * math.sin(v * 6), (0, 0, 0), PAPER.shade(.92), nx=6, nz=6)
            k.pop()
        k.pane(.27, .355, (-.145, .0190, 0), "news_1", (-90, 0, 3.0), fine=0)
        k.pane(.27, .355, (.145, .0190, 0), "news_2", (-90, 0, -3.0), fine=0)
    else:
        for i in range(11):
            k.box((.29, .013, .38), (k.r.uniform(-.004, .004), .0065 + i * .0135, k.r.uniform(-.004, .004)), PAPER.shade(.80 + .12 * (i % 2)), bevel=.004, fine=0 if i % 3 else 2)
        k.pane(.285, .37, (0, .1502, 0), "news_3", (-90, 0, 0))
        k.box((.294, .152, .010), (0, .075, 0), PLASTIC.of("e8e8e0"), bevel=0)
        k.box((.010, .153, .384), (0, .075, 0), PLASTIC.of("e8e8e0"), bevel=0)


@model("items", "letter", 3)
def letter(k, n):
    if n == 0:
        k.box((.241, .0025, .105), (0, .00125, 0), PAPER, bevel=0)
        k.pane(.238, .102, (0, .0027, 0), "mail_0", (-90, 0, 0))
    elif n == 1:
        for i in range(8):
            k.box((.235 - i % 3 * .015, .0028, .105), (k.r.uniform(-.004, .004), .0015 + i * .003, 0), PAPER.shade(.8 + i % 3 * .1), (0, k.r.uniform(-3, 3), 0), bevel=0, fine=0 if i % 2 else 2)
        k.pane(.238, .102, (0, .0247, 0), "mail_1", (-90, 0, 0))
        k.box((.010, .028, .115), (.02, .0135, 0), RUBBER.of("b87a4a"), bevel=.001)
    else:
        k.box((.30, .12, .22), (0, .06, 0), CARD, bevel=.003)
        k.box((.302, .001, .050), (0, .1202, 0), Mat("plastic", "b08a50"), bevel=0)
        k.box((.0015, .05, .050), (.1505, .096, 0), Mat("plastic", "b08a50"), bevel=0, fine=2)
        k.pane(.10, .065, (-.07, .1210, .055), "mail_0", (-90, 4, 0))
        k.pane(.055, .035, (.10, .1210, -.075), "stamp_box", (-90, 0, 0), fine=2)


# -------------------------------------------------------------------------------------------------- what lies in the gutter
def crumpled(k, w, d, h, at, turn, mat, name=None):
    k.push(at, (0, turn, 0))
    s = k.r.uniform(0, 9)
    k.sheet(w, d, lambda u, v: .003 + h * abs(math.sin(u * 5 + s) * math.cos(v * 4 - s) + .5 * math.sin(u * 9 - v * 7 + s)) * (1 - .5 * (u * u + v * v) / 2), (0, 0, 0), mat, nx=8, nz=8)
    k.pop()


@model("items", "litter", 14)
def litter(k, n):
    """Bottles, cans, cups, food boxes, papers, butts, broken glass: each a small patch of it."""
    r = k.r
    if n < 3:                                         # bottles lying about
        for i, b in enumerate([["beer_brown", "beer_green", "beer_brown"], ["wine_cheap", "beer_lager"], ["forty", "whiskey_rye"]][n]):
            k.push((r.uniform(-.12, .12), .032 + (.01 if b in ("forty", "wine_cheap", "whiskey_rye") else 0), (i - .5) * .16), (0, r.uniform(0, 360), 90))
            try:
                stand_bottle(k, b, (0, 0, 0), full=.05)
            except KeyError:
                pass
            k.pop()
    elif n < 5:
        for i, c in enumerate([["soda_cola", "beer_lager", "soda_lime"], ["energy", "beer_light", "soda_orange", "beer_ipa"]][n - 3]):
            k.push((r.uniform(-.14, .14), .033, (i - 1.2) * .13), (0, r.uniform(0, 360), 90))
            try:
                stand_can(k, c, (0, -.05, 0), crushed=.5 if i % 2 else 0)
            except KeyError:
                pass
            k.pop()
    elif n == 5:                                      # cups
        for i, c in enumerate(("coffee_drizzle", None)):
            k.push((-.09 + i * .19, .040, i * .06), (0, 40 + i * 130, 84))
            k.lathe([(0, -.05), (.028, -.05), (.040, .055), (.042, .058), (.039, .058), (.027, -.046), (0, -.046)], (0, 0, 0), PAPER.of("e8e0d0") if i == 0 else PAINT.of("b82a20"), sides=18)
            if i == 0:
                k.lathe([(.0345, -.018), (.0395, .035)], (0, 0, 0), CARD, sides=18)
            k.pop()
        k.lathe([(.043, 0), (.044, .006), (.036, .012), (0, .012)], (.03, 0, -.10), PLASTIC.of("e8e8e4"), sides=20)
        rod(k, (.10, .004, .12), (.27, .004, .16), .003, PAINT.of("e8e8e4"), 6)
        k.cyl(.05, .001, (.14, .0008, .02), Mat("chrome", "3a2010"), sides=14, bevel=0)
    elif n == 6:                                      # pizza box, open
        k.box((.36, .035, .36), (0, .0175, 0), CARD, bevel=.002)
        k.box((.345, .001, .345), (0, .0355, 0), CARD.shade(.6), bevel=0, fine=2)
        k.push((0, .035, -.18), (-62, 0, 0))
        k.box((.36, .006, .36), (0, .0, -.18), CARD, bevel=0)
        k.pane(.34, .34, (0, -.0035, -.18), "pizza_lid", (90, 0, 0), fine=2)
        k.pop()
        for i in range(4):
            a = i * 1.7
            k.tube([(math.cos(a + j * .16) * .13, .042, math.sin(a + j * .16) * .13) for j in range(5)], .012, Mat("crust", "c88a4a"), 7)
        k.cyl(.05, .0008, (.05, .0362, .04), CARD.shade(.4), sides=14, bevel=0, fine=2)
    elif n == 7:                                      # noodle box, chopsticks
        k.push((0, .048, 0), (0, 25, 80))
        k.loft([[(-q, y, -q * .8), (q, y, -q * .8), (q, y, q * .8), (-q, y, q * .8)] for y, q in ((-.05, .035), (.05, .050))], PAINT.of("f0ece4"))
        k.text("PHO", .034, (0, .0, .0352), PAINT.of("b82a28"), (-6.5, 0, 0), font=HEAVY, depth=0, fine=2)
        k.text("HARBOR", .015, (0, -.024, .0326), PAINT.of("b82a28"), (-6.5, 0, 0), font=HEAVY, depth=0, fine=2)
        k.box((.088, .002, .070), (0, .048, 0), PAPER.shade(.35), bevel=0, fine=2)
        k.pop()
        for i in range(9):
            a = r.uniform(0, 6)
            k.tube([(.05 + j * .018, .004 + .003 * abs(math.sin(j * 2)), -.03 + i * .008 + .02 * math.sin(j * .9 + a)) for j in range(7)], .0022, Mat("crust", "e0c080"), 5, fine=0 if i % 2 else 2)
        for s in (0, 1):
            rod(k, (.02, .004, .09 + s * .02), (.24, .003, .12 - s * .03), .003, WOOD.of("c8a070"), 6)
    elif n == 8:                                      # wrappers
        crumpled(k, .20, .20, .030, (0, 0, 0), 20, Mat("bag", "e8c040"))
        crumpled(k, .16, .11, .022, (.17, 0, .08), 70, Mat("bag", "b82a28"))
        k.push((-.16, .035, .04), (0, 30, 0))
        k.loft([[(-w, y, -d), (w, y, -d), (w, y, d), (-w, y, d)] for y, w, d in ((-.034, .035, .018), (.02, .048, .022))], PAINT.of("b82a28"))
        for i in range(7):
            k.box((.007, .05, .007), (-.03 + i * .010, .022, r.uniform(-.008, .008)), Mat("crust", "e8b850"), (r.uniform(-14, 14), 0, r.uniform(-16, 16)), bevel=0, fine=0 if i % 2 else 2)
        k.pop()
    elif n == 9:                                      # papers
        page(k, .28, .36, .0012, 24, name="news_0")
        page(k, .11, .15, .0030, -30, (.17, .10), "flyer_cat")
        page(k, .055, .13, .0034, 60, (-.15, .14), "receipt")
        crumpled(k, .13, .10, .035, (-.18, 0, -.12), 0, PAPER)
    elif n == 10:                                     # flyer, map, slip
        page(k, .14, .21, .0010, -14, name="flyer_room")
        k.sheet(.30, .22, lambda u, v: .003 + .012 * abs(((u + 1) * 2) % 1 - .5), (.10, .002, .16), PAPER.of("d8e0c8"), (0, 32, 0), nx=16, nz=3)
        page(k, .06, .10, .0014, 80, (-.17, .04), "slip")
        page(k, .06, .10, .0012, 10, (-.12, -.12), "slip")
    elif n == 11:                                     # butts
        for i in range(15):
            a, q = r.uniform(0, TAU), r.random() ** .6 * .15
            t = r.uniform(0, 360)
            l = r.uniform(.006, .014)
            k.push((math.cos(a) * q, .004, math.sin(a) * q), (0, t, 0))
            rod(k, (-.011, 0, 0), (.004, 0, 0), .0038, Mat("cardboard", "c8884a"), 7)
            rod(k, (.004, 0, 0), (.004 + l, 0, 0), .0038, PAPER, 7)
            rod(k, (.004 + l, 0, 0), (.008 + l, 0, 0), .0032, BLACK.shade(.6), 6, .002, fine=2)
            k.pop()
        k.push((.11, 0, .10), (0, 25, 0))
        k.box((.056, .022, .088), (0, .011, 0), PAPER, bevel=.001)
        k.pane(.055, .086, (0, .0223, 0), "smokes_red", (-90, 0, 0))
        k.pop()
    elif n == 12:                                     # a broken bottle
        k.push((0, .033, 0), (0, 0, 90))
        k.lathe([(.0125, -.11), (.0135, -.108), (.0135, -.06), (.031, -.015), (.033, .015)], (0, 0, 0), SHARDS, sides=14)
        k.pop()
        for i in range(24):
            a, q = r.uniform(0, TAU), .04 + r.random() * .20
            s = r.uniform(.008, .030)
            k.push((math.cos(a) * q, .002, math.sin(a) * q), (0, r.uniform(0, 360), 0))
            k.cut([(0, 0), (s, s * r.uniform(-.4, .4)), (s * .4, s * r.uniform(.4, .9))], .003, (0, 0, 0), SHARDS, (-90, 0, 0), fine=0 if i % 2 else 2)
            k.pop()
    else:                                             # what a side window leaves
        for i in range(90):
            a, q = r.uniform(0, TAU), r.random() ** .7 * .34
            s = r.uniform(.006, .013)
            k.box((s, .005, s * r.uniform(.6, 1.2)), (math.cos(a) * q * 1.4, .003, math.sin(a) * q), Mat("chrome", "b8dcd4", glass=True), (0, r.uniform(0, 180), 0), bevel=0, fine=0 if i % 3 == 0 else (1 if i % 3 == 1 else 2))


@model("items", "shoe", 3)
def shoe(k, n, color=None):
    """A sneaker, a boot, a pair tied together."""
    def one(c, sole, high):
        k.loft([[(math.cos(a) * w + s, y, math.sin(a) * l) for a in [TAU * i / 16 for i in range(16)]] for y, w, l, s in ((.0, .040, .135, 0), (.022, .042, .140, 0))], sole)
        k.loft([[(math.cos(a) * w * (1 if math.sin(a) > -.2 else .82), y + max(math.sin(a), 0) * -d, z + math.sin(a) * l) for a in [TAU * i / 16 for i in range(16)]] for y, w, l, z, d in ((.022, .039, .133, 0, 0), (.050, .036, .120, -.008, .008), (.075, .031, .085, -.040, .012), (.095, .029, .058, -.066, .0)) + (((.16, .034, .056, -.070, 0), (.20, .037, .060, -.070, 0)) if high else ())], c)
        for i in range(5):
            z = .030 - i * .018
            k.tube([(-.020, .078 + i * .006 - (.012 if i == 0 else 0), z + .012), (0, .086 + i * .006 - (.012 if i == 0 else 0), z + .010), (.020, .078 + i * .006 - (.012 if i == 0 else 0), z + .012)], .0026, FABRIC.of("e8e8e4") if not high else FABRIC.of("c8a050"), 5, fine=2)
        k.box((.030, .003, .070), (0, .0955 if not high else .199, -.066), BLACK.shade(.3), bevel=0)
    if n == 0:
        one(FABRIC.of(color or "2a5a9a"), RUBBER.of("e8e8e4"), False)
    elif n == 1:
        one(LEATHER.of(color or "8a5a2a"), RUBBER, True)
    else:
        for s in (-1, 1):
            k.push((s * .07, 0, 0), (0, s * 16, 0))
            one(FABRIC.of("b82a28"), RUBBER.of("e8e8e4"), False)
            k.pop()
        k.tube([(-.07, .08, .03), (-.02, .10, .10), (0, .06, .13), (.02, .10, .10), (.07, .08, .03)], .0024, FABRIC.of("e8e8e4"), 5)


@model("items", "bucket", 3)
def bucket(k, n):
    """Five gallons, paint, a mop in one."""
    c = [PLASTIC.of("e8681c"), ZINC, PLASTIC.of("e8c01c")][n]
    r, h = [(.145, .37), (.085, .19), (.15, .29)][n]
    k.lathe([(0, 0), (r * .88, 0), (r * .89, .004), (r, h), (r + .006, h + .003), (r - .004, h), (r * .87, .007), (0, .007)], (0, 0, 0), c, sides=28)
    if n != 1:
        for q in (.80, .88):
            k.lathe([(r * .985, h * q), (r + .009, h * q + .002), (r + .009, h * q + .008), (r * .985, h * q + .010)], (0, 0, 0), c, sides=28, fine=2)
    k.tube([(r * 1.02 * math.cos(a), h * .86 - r * .92 * math.sin(a) * .85, r * .55 * math.sin(a) + r * .55 * math.sin(a)) for a in [math.pi * i / 14 for i in range(15)]], .0028, STEEL, 5)
    if n == 0:
        k.box((.13, .07, .002), (0, h * .45, r * .945), PAINT.of("f0ece0"), (-3, 0, 0), bevel=0, fine=2)
        k.text("TORVALD", .030, (0, h * .45, r * .957), PAINT.of("d8601c"), (-3, 0, 0), font=HEAVY, depth=0, fine=2)
    elif n == 1:
        k.cyl(r * .95, .004, (0, h * .72, 0), PAINT.of("2a7a8a"), sides=24, bevel=0)
        for i in range(5):
            a = 1.2 + i * .25
            k.tube([(math.cos(a) * r * 1.01, h + .002, math.sin(a) * r * 1.01), (math.cos(a) * r * .985, h * r_(k, .35, .75), math.sin(a) * r * .985)], [.006, .004], PAINT.of("2a7a8a"), 6)
    else:
        k.cyl(r * .93, .004, (0, h * .55, 0), Mat("chrome", "5a5a4a"), sides=24, bevel=0)
        rod(k, (.02, .10, .02), (-.18, 1.28, -.10), .0115, WOOD.of("c8a070"), 10)
        for i in range(16):
            a = TAU * i / 16
            k.tube([(.018, .24, .018), (.018 + math.cos(a) * .06, .19, .018 + math.sin(a) * .06), (.018 + math.cos(a) * .09, .10, .018 + math.sin(a) * .09)], .007, FABRIC.of("c8c4b4"), 5, fine=0 if i % 2 else 2)


def r_(k, a, b):
    return k.r.uniform(a, b)
