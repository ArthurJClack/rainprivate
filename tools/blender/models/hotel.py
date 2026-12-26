"""What a hotel has and nobody else: breakfast laid out along a wall of the lobby, and the cart of whoever cleans the rooms."""
import math

from kit import CHROME, CRUST, FABRIC, LEAF, PAPER, PLASTIC, STEEL, WOOD, Mat
from . import food, model, things
from .clinic import caster
from .rough import WHITE
from .shops import BLACK, f_
from .tools import TAU, rod

CERAMIC = Mat("ceramic", "f0ece2")
LINEN = FABRIC.of("e9e5da")


def cloth(k, w, d, h, m, deep=.016):
    """A tablecloth down to the floor, its sides in folds. The back is flat against the wall."""
    n = (64, 28, 12)[k.lod]

    def ring(y, wave):
        out = []
        for i in range(n):                                # along the back, up a side, along the front, down the other
            t = i / n * 2 * (w + d)
            if t < w:
                x, z, nx, nz = -w / 2 + t, -d / 2, 0, 0
            elif t < w + d:
                x, z, nx, nz = w / 2, -d / 2 + t - w, 1, 0
            elif t < 2 * w + d:
                x, z, nx, nz = w / 2 - (t - w - d), d / 2, 0, 1
            else:
                x, z, nx, nz = -w / 2, d / 2 - (t - 2 * w - d), -1, 0
            q = wave * (.5 + .5 * math.sin(t * 38)) if k.lod < 2 else wave * .5
            out.append((x + nx * q, y, z + nz * q))
        return out
    k.loft([ring(.012, deep * 1.6), ring(h * .5, deep), ring(h - .03, deep * .25), ring(h, 0)], m, angle=70)


def urn(k, at, m):
    """Coffee for forty: a tap, a sight glass, two handles, a lid with a knob."""
    k.push(at)
    k.lathe([(0, 0), (.115, 0), (.115, .012), (.095, .022), (.095, .050), (.118, .066), (.122, .30), (.112, .325), (.118, .330), (.118, .342), (.070, .366), (.020, .374), (0, .374)], (0, 0, 0), m, sides=30, angle=50)
    k.lathe([(0, .374), (.012, .376), (.018, .390), (.010, .402), (0, .404)], (0, 0, 0), BLACK, sides=14, fine=1)
    k.cyl(.011, .055, (0, .092, .140), CHROME, (90, 0, 0), sides=10, bevel=.002)
    k.box((.010, .050, .014), (0, .118, .158), BLACK, (-14, 0, 0), bevel=.003, fine=1)
    k.cyl(.009, .030, (0, .076, .162), CHROME, sides=10, bevel=.002, fine=1)
    k.box((.012, .150, .006), (.050, .215, .1125), Mat("chrome", "5a3214"), (0, 24, 0), bevel=.002, fine=1)
    for s in (-1, 1):
        k.tube([(s * .118, .245, 0), (s * .150, .245, 0), (s * .150, .195, 0), (s * .118, .195, 0)], .007, BLACK, 7, fine=1)
    k.pop()


def cups(k, at, rows, high):
    """Mugs in stacks, upside down."""
    x, y, z = at
    for i in range(rows):
        for j in range(2):
            for h in range(high - (i + j) % 2):
                k.lathe([(.037, .0), (.039, .004), (.036, .070), (.030, .078), (0, .078)], (x + i * .088, y + h * .052, z + j * .090), CERAMIC, sides=18)


@f_("buffet", 2)
def buffet(k, n):
    """Coffee and tea, bread, something warm under a lid, fruit, and plates at the end one begins with."""
    r = k.r
    top = .90
    cloth(k, 1.92, .60, top, (LINEN, FABRIC.of("40525e"))[n])
    if n == 1:                                          # a runner in white over the dark one
        k.box((1.93, .004, .36), (0, top + .002, 0), LINEN, bevel=0)
    y = top + .005
    urn(k, (-.80, y, -.10), CHROME)
    urn(k, (-.52, y, -.12), (CHROME, STEEL.shade(1.1))[n])
    k.box((.50, .010, .10), (-.66, y + .005, .070), BLACK, bevel=.003)      # what drips
    cups(k, (-.87, y, .165), 5, 2)
    # Bread in a basket, a cloth in it.
    x = -.10
    k.lathe([(0, .004), (.150, .004), (.156, 0), (.182, .070), (.188, .076), (.180, .078), (.150, .012), (0, .012)], (x, y, -.06), WOOD.of("a87840"), sides=26, squash=(1.12, .82))
    k.sheet(.38, .27, lambda a, b: .014 + .055 * max(abs(a), abs(b)) ** 3 + .005 * math.sin(a * 8 + b * 5), (x, y, -.06), WHITE, nx=12, nz=10, thick=.002)
    for i in range(9):
        p = (x - .105 + (i % 5) * .052 + r.uniform(-.006, .006), y + (.020 if i < 5 else .058), -.075 + (i % 2) * .062 + (0 if i < 5 else .01))
        a = r.uniform(0, 180)
        if n == 0:                                      # croissants
            k.push(p, (0, a, 0))
            k.tube([(math.sin(math.radians(q)) * .046, .016, math.cos(math.radians(q)) * .040 - .03) for q in range(-80, 81, 20)], [.004, .011, .017, .021, .022, .021, .017, .011, .004], CRUST.of(r.choice(["b8742e", "c4823a", "a8662a"])), 9)
            k.pop()
        else:                                           # rolls
            k.soft((.078, .046, .066), (p[0], p[1] + .022, p[2]), CRUST.of(r.choice(["c08a48", "b0783c", "9a5f30"])), (0, a, 0), puff=.4, round_=.45, n=6)
    k.lathe([(0, 0), (.034, 0), (.040, .006), (.040, .052), (.036, .054), (.034, .044), (0, .042)], (x - .10, y, .175), Mat("ceramic", "8a1c26"), sides=18)      # jam
    k.lathe([(0, 0), (.034, 0), (.040, .006), (.040, .052), (.036, .054), (.034, .044), (0, .042)], (x - .005, y, .180), Mat("ceramic", "e0a020"), sides=18)
    k.soft((.085, .030, .050), (x + .10, y + .015, .180), Mat("foam", "f2dc8a"), puff=.1, round_=.2, n=4)
    # Eggs and bacon over a flame, the lid leaning open.
    x = .36                                             # in front of it there is room for a tray: src/economy/supper.gd
    k.push((0, 0, -.03))
    for s in (-1, 1):
        for t in (-1, 1):
            rod(k, (x + s * .19, y, t * .12 - .05), (x + s * .19, y + .10, t * .12 - .05), .006, CHROME, 7)
    k.box((.44, .055, .30), (x, y + .115, -.05), CHROME, bevel=.010)
    k.box((.40, .006, .26), (x, y + .141, -.05), STEEL.shade(.7), bevel=0)
    k.box((.012, .010, .26), (x + .02, y + .146, -.05), CHROME, bevel=.002, fine=1)
    for i in range(46 if k.lod == 0 else 16):
        big = 1 if k.lod == 0 else 1.7
        k.soft((.034 * big, .020, .030 * big), (x + r.uniform(-.17, -.005), y + .148 + r.uniform(0, .012), -.05 + r.uniform(-.105, .105)), Mat("foam", r.choice(["f2d060", "f6da78", "eac850"])), (0, r.uniform(0, 180), 0), puff=.3, round_=.4, n=3)
    for i in range(7):
        k.sheet(.15, .026, lambda a, b: .006 + .006 * math.sin(a * 9 + i), (x + .11, y + .146 + .003 * (i % 2), -.15 + i * .033), Mat("flesh", ("8e2f1c", "a8402a")[i % 2]), (0, r.uniform(-9, 9), 0), nx=14, nz=1)
    k.push((x, y + .148, -.20), (-62, 0, 0))
    k.loft([[(sx * .22 * q, h, sz * .15 * q + .15) for sx, sz in ((-1, -1), (1, -1), (1, 1), (-1, 1))] for q, h in ((1, 0), (.98, .05), (.80, .085), (.60, .092))], CHROME, angle=30)
    k.tube([(-.05, .092, .15), (-.05, .118, .15), (.05, .118, .15), (.05, .092, .15)], .006, BLACK, 7, fine=1)
    k.pop()
    k.tube([(x - .10, y + .160, -.02), (x - .15, y + .176, -.01), (x - .22, y + .200, .0)], .006, CHROME, 6, fine=1)      # a spoon in it
    k.pop()
    # Fruit.
    x = .73
    k.lathe([(0, 0), (.060, 0), (.062, .008), (.100, .036), (.132, .080), (.128, .082), (.096, .042), (0, .014)], (x, y, -.13), CERAMIC, sides=28)
    for i in range(9):
        a = i * TAU / 6
        p = (x + math.cos(a) * .066, y + .072, -.13 + math.sin(a) * .066) if i < 6 else (x + math.cos(a + .5) * .030, y + .118, -.13 + math.sin(a + .5) * .030)
        c = ("b3261e", "e8771c", "6fae3c")[(i + n) % 3]
        k.lathe([(0, -.032), (.018, -.036), (.034, -.020), (.038, .002), (.031, .026), (.013, .032), (0, .025)], p, Mat("leather" if c == "e8771c" else "ceramic", c), (r.uniform(-25, 25), 0, r.uniform(-25, 25)), sides=16, angle=80)
    # Plates, and what one eats with.
    for i in range(11):
        k.lathe([(0, .003), (.066, .003), (.072, 0), (.112, .016), (.114, .019), (.108, .018), (.070, .006), (0, .006)], (.80, y + i * .0085, .135), CERAMIC, sides=26 if i in (0, 10) else 16, fine=0 if i % 3 == 1 or i == 10 else 1)
    for s in range(3):
        k.lathe([(0, 0), (.030, 0), (.033, .004), (.034, .100), (.030, .100), (.029, .006), (0, .006)], (.52 + s * .075, y, .205), CHROME, sides=14)
        for i in range(5):
            a = i * 1.3 + s
            k.box((.009, .135, .0025), (.52 + s * .075 + math.cos(a) * .014, y + .085, .205 + math.sin(a) * .014), CHROME.shade(1.1), (r.uniform(-7, 7), r.uniform(0, 180), r.uniform(-7, 7)), bevel=.001, fine=1)


@f_("maid_cart", 1)
def maid_cart(k, n):
    """0.94 long, 0.46 deep, the front (what one reaches into) at +z; at -x the sack for what was used."""
    r = k.r
    y0, y1 = .13, .92
    for x in (-.255, .42):
        k.box((.022, y1 - y0, .43), (x, (y0 + y1) / 2, 0), PLASTIC.of("5a6b74"), bevel=.006)
    k.box((.66, y1 - y0, .012), (.083, (y0 + y1) / 2, -.209), PLASTIC.of("5a6b74"), bevel=.003)
    for y in (.15, .42, .68):
        k.box((.66, .018, .42), (.083, y, 0), PLASTIC.of("8e9aa0"), bevel=.004)
        k.box((.66, .040, .010), (.083, y + .018, .208), PLASTIC.of("8e9aa0"), bevel=.003, fine=1)
    k.box((.72, .024, .46), (.083, y1, 0), PLASTIC.of("8e9aa0"), bevel=.008)
    k.box((.72, .040, .010), (.083, y1 + .028, .226), PLASTIC.of("5a6b74"), bevel=.003)
    k.box((.72, .040, .010), (.083, y1 + .028, -.226), PLASTIC.of("5a6b74"), bevel=.003)
    for x in (-.38, .40):
        for z in (-.17, .17):
            caster(k, (x, 0, z), .055, False)
    k.box((.86, .022, .40), (.01, .122, 0), STEEL, bevel=.005)
    k.tube([(.425, .80, -.19), (.462, .86, -.19), (.462, .86, .19), (.425, .80, .19)], .012, CHROME, 9)      # to push it by
    # The sack at the end, over a hoop, and what hangs out of it.
    sack = FABRIC.of("3a4f66")
    ring = ((-1, -1), (0, -1.05), (1, -1), (1.04, 0), (1, 1), (0, 1.05), (-1, 1), (-1.04, 0))
    k.loft([[(-.365 + sx * (.088 + b), y, sz * (.175 + b)) for sx, sz in ring] for y, b in ((.150, -.020), (.21, .008), (.42, .016), (.68, .006), (.86, .004), (.885, .014))], sack, angle=70)
    k.tube([(-.365 + sx * .105, .885, sz * .192) for sx, sz in ring], .009, CHROME, 7, close=True, fine=1)
    for i in range(4):
        k.push((-.365 + r.uniform(-.02, .02), .885 + i * .020, r.uniform(-.07, .07)), (0, i * 80, 0))
        k.sheet(.19, .24, lambda a, b: .048 * (1 - a * a) * (1 - b * b) + .010 * math.sin(a * 7 + i) * math.cos(b * 6), (0, 0, 0), (WHITE, LINEN, FABRIC.of("dfe6d8"), WHITE)[i], nx=10, nz=10, thick=.004)
        k.pop()
    k.push((-.275, .80, .17), (0, 30, 0))                 # a towel over the edge
    k.sheet(.10, .13, lambda a, b: -.05 * max(b, 0) ** 2 * 2, (0, .09, .03), WHITE, nx=4, nz=10, thick=.005, fine=1)
    k.pop()
    # Sheets below, bath towels in the middle, hand towels over them.
    for y, cols, many, m in ((.159, 2, 7, (LINEN, WHITE)), (.429, 3, 5, (WHITE, WHITE, FABRIC.of("b9a98c"))), (.689, 3, 4, (WHITE, FABRIC.of("b9a98c"), WHITE))):
        w = .62 / cols
        for c in range(cols):
            x = -.227 + w * (c + .5)
            h = (.030, .042, .046)[(y > .3) + (y > .5)]
            q = many - (c + int(y * 10)) % 2
            if k.lod == 2:
                k.box((w - .02, q * h, .36), (x, y + q * h / 2, -.01), m[c], bevel=0)
                continue
            for i in range(q):
                k.soft((w - .02 - r.uniform(0, .008), h - .002, .37 - r.uniform(0, .012)), (x + r.uniform(-.003, .003), y + h * (i + .5), -.01), m[c] if i % 3 else m[c].shade(.94), puff=.10, round_=.30, n=4)
    y = y1 + .012
    # On top: rolls, bottles, little soaps, a cloth, gloves, a clipboard.
    for i in range(8):
        if i < 6 or i == 7:
            k.lathe([(.020, 0), (.052, 0), (.054, .004), (.054, .092), (.052, .096), (.020, .096), (.020, 0)], (.36 - (i % 2) * .115 if i < 6 else .30, y + (.0 if i < 6 else .097), -.155 + (i % 6 // 2) * .115 if i < 6 else -.09), PAPER, sides=20)
    for i, c in enumerate(("2f7fb8", "d89a1c", "3a9a50", "c0392b")):
        x = -.21 + i * .085
        k.lathe([(0, 0), (.032, 0), (.035, .005), (.035, .120), (.028, .145), (.012, .160), (.012, .175), (0, .175)], (x, y, -.145), PLASTIC.of(c), sides=18, squash=(1, .8))
        k.box((.030, .024, .052), (x, y + .190, -.135), PLASTIC.of("e8e8e4"), bevel=.005)
        k.box((.008, .034, .012), (x, y + .165, -.108), PLASTIC.of("e8e8e4"), (-18, 0, 0), bevel=.002, fine=1)
        k.box((.046, .052, .001), (x, y + .070, -.1165), PAPER, bevel=0, fine=1)
    for i in range(15):
        k.box((.040, .014, .026), (-.21 + (i % 5) * .046, y + .007 + (i // 10) * .015, .055 + (i // 5 % 2) * .034), PAPER.of(("d8c8b0", "b8c8b4", "c8b4b8")[i % 3]), (0, r.uniform(-8, 8), 0), bevel=.002, fine=1)
    for i in range(6):
        k.lathe([(0, 0), (.013, 0), (.013, .044), (.007, .050), (.007, .058), (0, .058)], (-.21 + i * .036, y, .165), Mat("chrome", ("d8a850", "7aa88a")[i % 2]), sides=10, fine=1)
    k.soft((.16, .022, .11), (.105, y + .011, .125), FABRIC.of("d8b030"), (0, 14, 0), puff=.2, round_=.4, n=5)
    # A broom and a duster clipped to the end.
    rod(k, (.445, .16, -.215), (.445, 1.26, -.215), .011, WOOD.of("a87840"), 8)
    k.box((.030, .050, .22), (.448, .150, -.120), PLASTIC.of("2f7fb8"), bevel=.006)
    for i in range(9):
        k.box((.028, .085, .018), (.448, .085, -.215 + i * .024), Mat("foam", "c8a860"), bevel=.002, fine=1)


@f_("breakfast_table", 4)
def breakfast_table(k, n):
    """Laid for two, who sit at -z and +z: a plate each, a mug, a fork and a knife, flowers between them, the paper."""
    r = k.r
    k.lathe([(0, 0), (.225, 0), (.23, .006), (.20, .02), (.06, .045), (.036, .08), (.034, .66), (.06, .70), (.14, .728)], (0, 0, 0), STEEL.shade(.35), sides=26)
    k.box((.75, .030, .75), (0, .741, 0), WOOD.of("5a3018"), bevel=.008)
    y = .758
    c = (LINEN, FABRIC.of("40525e"), LINEN, FABRIC.of("7a2a2a"))[n]
    # A square cloth over it, a corner hanging down on every side.
    q, low = .345, .60
    k.sheet(.755, .755, lambda a, b: .001, (0, y, 0), c, nx=2, nz=2)
    for i in range(4):
        k.push((0, y, 0), (0, i * 90, 0))
        k.loft([[(-.377, 0, .3785), (.377, 0, .3785), (.377, -.001, .3765), (-.377, -.001, .3765)], [(-.30, low - y + .06, .386), (.30, low - y + .06, .386), (.30, low - y + .06, .384), (-.30, low - y + .06, .384)], [(-.02, low - y, .392), (.02, low - y, .392), (.02, low - y, .390), (-.02, low - y, .390)]], c, angle=20)
        k.pop()
    y += .002
    for s in (-1, 1):
        k.push((0, y, s * .215), (0, 0 if s > 0 else 180, 0))
        eaten = (n + (s > 0)) % 4
        if eaten == 3:                                  # nobody yet: a clean plate, the napkin on it
            things.plate(k, 0)
            k.soft((.10, .012, .06), (0, .016, 0), WHITE, (0, 20, 0), puff=.2, round_=.3, n=4)
        else:
            food.food(k, 7)
        k.push((.205, 0, -.055), (0, 40 + 60 * n, 0)); food.cup(k, 2 + (n + (s > 0)) % 2); k.pop()
        k.push((-.165, 0, .01), (0, 90, 0)); things.cutlery(k, 0); k.pop()
        k.push((.155, 0, .055), (0, 90, 0)); things.cutlery(k, 1); k.pop()
        k.pop()
    # Between them.
    k.lathe([(0, 0), (.024, 0), (.030, .020), (.022, .060), (.014, .085), (.018, .100), (.015, .100), (.011, .085), (0, .070)], (0, y, 0), Mat("ceramic", ("e8e4d8", "3a6a8a", "c8a040", "e8e4d8")[n]), sides=18)
    for i in range(5):
        a = i * TAU / 5 + n
        p = (math.cos(a) * .045, y + .185 + .018 * (i % 3), math.sin(a) * .045)
        k.tube([(0, y + .08, 0), (p[0] * .45, y + .14, p[2] * .45), p], .0022, LEAF.of("4d7a35"), 5, fine=1)
        k.ball(.017, p, Mat("flesh", ("f0c040", "e8e4f0", "d85a70", "f0a050")[(n + i) % 4]), 10, squash=(1, .55, 1))
        k.ball(.007, (p[0], p[1] + .008, p[2]), Mat("flesh", "8a5a18"), 7, fine=1)
    for x, w in ((-.09, "f0eee8"), (-.055, "26221e")):
        k.lathe([(0, 0), (.015, 0), (.013, .045), (0, .045)], (x, y, .02), Mat("ceramic", w), sides=10)
        k.lathe([(.014, .045), (.013, .056), (.007, .062), (0, .063)], (x, y, .02), STEEL, sides=10, fine=1)
    k.lathe([(0, 0), (.030, 0), (.034, .008), (.034, .036), (.031, .038), (.029, .030), (0, .030)], (.085, y, .0), Mat("ceramic", ("8a1c26", "e0a020")[n % 2]), sides=16, fine=1)
    if n in (0, 3):
        k.pane(.20, .26, (-.255, y + .0012, -.02), "news_2", (-90, 0, 8), crop=(0, .5, 1, 1))


def tray(k, m):
    """0.42 wide, 0.29 deep, with a rim and two grips."""
    k.box((.42, .008, .29), (0, .006, 0), m, bevel=.003)
    for z in (-1, 1):
        k.box((.42, .018, .007), (0, .013, z * .1415), m, bevel=.003)
    for x in (-1, 1):
        k.box((.007, .018, .29), (x * .2065, .013, 0), m, bevel=.003)
        k.tube([(x * .208, .018, -.055), (x * .222, .034, -.040), (x * .222, .034, .040), (x * .208, .018, .055)], .005, STEEL, 7, fine=1)
    k.box((.37, .002, .25), (0, .0108, 0), LINEN, bevel=0)


def glass(k, at, full):
    m = Mat("ceramic", "dfe8e8")
    k.lathe([(0, 0), (.026, 0), (.031, .090), (.029, .090), (.025, .006), (0, .006)], at, m, sides=16)
    if full:
        k.lathe([(0, .078), (.0285, .078)][::-1], at, Mat("ceramic", full), sides=16)


@model("items", "dinner_tray", 3)
def dinner_tray(k, n):
    """What comes up from the kitchen: a plate under a dome, a glass, a fork and a knife in a napkin, a flower."""
    tray(k, (WOOD.of("4a2a18"), STEEL, Mat("plastic", "1c1d20"))[n])
    y = .012
    k.push((-.055, y, .0)); things.plate(k, 0); k.pop()
    d = (CHROME, CHROME, STEEL.shade(1.1))[n]
    k.lathe([(.118, .018), (.120, .022), (.117, .030), (.112, .060), (.095, .092), (.062, .115), (.020, .124), (0, .125)], (-.055, y, 0), d, sides=34, angle=60)
    k.lathe([(0, .124), (.007, .126), (.006, .134), (.014, .142), (.013, .152), (0, .156)], (-.055, y, 0), BLACK if n else CHROME, sides=14)
    glass(k, (.145, y, -.085), ("7a1420", "d8a030", "3a2010")[n])
    k.soft((.055, .014, .150), (.105, y + .008, .045), WHITE, (0, 4, 0), puff=.2, round_=.25, n=5)
    for j in (0, 1):
        k.push((.096 + j * .020, y + .017, .045), (0, 94, 0)); things.cutlery(k, j); k.pop()
    k.lathe([(0, 0), (.016, 0), (.019, .020), (.010, .055), (.012, .064), (.009, .064), (0, .05)], (.168, y, .100), CERAMIC, sides=14)
    k.tube([(.168, y + .05, .100), (.166, y + .09, .097), (.160, y + .115, .092)], .0018, LEAF.of("4d7a35"), 5, fine=1)
    k.ball(.015, (.160, y + .120, .092), Mat("flesh", ("c02838", "f0ece4", "e8a040")[n]), 10, squash=(1, .7, 1))


@model("items", "dinner_tray_used", 3)
def dinner_tray_used(k, n):
    """The same an hour later, on the carpet outside the door."""
    r = k.r
    tray(k, (WOOD.of("4a2a18"), STEEL, Mat("plastic", "1c1d20"))[n])
    y = .012
    k.push((-.060, y, .010)); things.plate(k, 1); k.pop()
    # The dome upside down beside it, or half over the plate.
    k.push((-.030, y + .040, -.030), (24, 30 * n, 14))
    k.lathe([(.118, .000), (.120, .004), (.117, .012), (.112, .042), (.095, .074), (.062, .097), (.020, .106), (0, .107)], (0, 0, 0), (CHROME, CHROME, STEEL.shade(1.1))[n], sides=30, angle=60)
    k.lathe([(0, .106), (.007, .108), (.006, .116), (.014, .124), (.013, .134), (0, .138)], (0, 0, 0), BLACK if n else CHROME, sides=12)
    k.pop()
    glass(k, (.150, y, -.070), "")
    k.soft((.090, .036, .075), (.120, y + .018, .060), WHITE, (6, 40 + 30 * n, 4), puff=.7, round_=.35, rough=.012, n=8)
    k.push((.045, y + .002, .115), (0, 12 + 20 * n, 0)); things.cutlery(k, 1); k.pop()
