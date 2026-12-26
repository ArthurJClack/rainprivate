"""What stands around a house on its own lawn: the mailbox at the walk, and behind the house a shed, beds of vegetables, the
wash, firewood, a grill, a ring of stones for a fire, a trampoline. Placed by src/bake/garden.gd. Front = +z, to the street."""
import math

from kit import CAST, CHROME, CONCRETE, FABRIC, GLASS, PAINT, PAPER, PLASTIC, RAW, RUBBER, RUST, STEEL, WOOD, ZINC, Mat
from .guns import HOLE
from .land import leaf
from .shops import BLACK
from .street import prop
from .tools import BRASS, HEAVY, SANS, TAU, rod

CEDAR = RAW.of("a0714a")
OLD = RAW.of("8b8478")
WHITE = PAINT.of("dcd8cc")
SOIL = Mat("fabric", "2c1f16", wear=0)
ROOF = Mat("concrete", "3a3d40")
STONE = Mat("concrete", "8a857c")
SEGOE = "C:/Windows/Fonts/segoeprb.ttf"


def leafy(c):
    return Mat("leaf", c, wear=0)


def gable(w, h, r):
    """The front of a rural mailbox: flat below, round above."""
    return [(-w, 0), (w, 0), (w, h)] + [(math.cos(a) * w, h + math.sin(a) * r) for a in [math.pi * i / 10 for i in range(1, 10)]] + [(-w, h)]


def tin_box(k, y, c, number, flag=True, up=False, l=.48, w=.085, h=.11):
    """The round topped box itself, its door to the front, lying on y."""
    o = gable(w, h, w * .92)
    k.cut(o, l, (0, y, 0), c, bevel=.004)
    k.cut(gable(w + .005, h, w * .92 + .005), .016, (0, y - .002, l / 2 + .006), c.shade(.93), bevel=.003)
    k.box((.016, .034, .020), (0, y + h + w * .70, l / 2 + .022), c.shade(.8), bevel=.003, fine=1)
    k.cyl(.005, w * 1.7, (0, y + .006, l / 2 + .012), STEEL, (0, 0, 90), sides=8, fine=1)
    if number:
        k.text(number, .050, (0, y + .060, l / 2 + .0155), WHITE if c.color[0] < .3 else BLACK, font=HEAVY, depth=.001, fine=1)
    if flag:
        k.push((w + .008, y + h * .80, .03), (0, 0, 0))
        k.cyl(.010, .012, (0, 0, 0), STEEL, (0, 0, 90), sides=10, fine=1)
        k.push((0, 0, 0), (0 if up else 90, 0, 0))
        k.box((.003, .150, .016), (0, .070, 0), PAINT.of("b8281c"), bevel=0)
        k.box((.003, .045, .062), (0, .135, .023), PAINT.of("b8281c"), bevel=0)
        k.pop()
        k.pop()


@prop("home_mailbox", 6)
def home_mailbox(k, n):
    """Six neighbors and what they think a mailbox should say about them."""
    q = k.r
    if n == 0:                                                # the plain one on a cedar post with an arm
        k.box((.098, 1.06, .098), (0, .53, -.06), CEDAR, bevel=.006)
        k.box((.090, .040, .50), (0, 1.045, .06), CEDAR.shade(.9), bevel=.004)
        k.push((0, .87, .06), (42, 0, 0))
        k.box((.060, .040, .34), (0, 0, 0), CEDAR.shade(.85), bevel=.004)
        k.pop()
        tin_box(k, 1.068, PAINT.of("9a9d9c", wear=.8), "2214")
        for i in range(4):
            a = i * TAU / 4 + .6
            for j in range(3):
                leaf(k, (math.cos(a) * .06, .01, -.06 + math.sin(a) * .06), (math.cos(a + j * .5) * .6, .8, math.sin(a + j * .5) * .6), .20, .014, leafy("5a7a34"), .6) if k.lod == 0 else None
    elif n == 1:                                              # black, on a white turned post, with a box of flowers under it
        k.box((.13, .46, .13), (0, .23, 0), WHITE, bevel=.006)
        k.lathe([(.055, .46), (.062, .48), (.040, .52), (.046, .62), (.052, .74), (.040, .90), (.058, .94), (.058, .98), (0, .98)], (0, 0, 0), WHITE, sides=18)
        k.box((.20, .030, .50), (0, .995, 0), WHITE, bevel=.004)
        tin_box(k, 1.010, PAINT.of("16181a", wear=.3), "41", up=True)
        k.box((.40, .13, .17), (0, .56, .15), WHITE.shade(.95), bevel=.005)
        k.box((.36, .01, .13), (0, .622, .15), SOIL, bevel=0)
        for i in range((26, 14, 7)[k.lod]):
            a = i * 2.4
            x, z = math.cos(a) * .17 * ((i % 5) / 5 + .2), .15 + math.sin(a) * .06
            leaf(k, (x, .62, z), (math.cos(a) * .7, .6, math.sin(a) * .5 + .3), .11, .022, leafy(("4a7a34", "5a8a3c")[i % 2]), .5)
        for i in range(11):
            a = i * 2.4
            k.ball(.022, (math.cos(a) * .16, .69 + (i % 3) * .018, .17 + math.sin(a) * .055), Mat("vinyl", ("c83a5a", "e88aa0", "e8d8dc")[i % 3]), 8, squash=(1, .7, 1), fine=1)
    elif n == 2:                                              # a salmon: somebody took a class
        k.cyl(.045, 1.0, (0, .50, 0), OLD, sides=12)
        k.tube([(-.05 + .1 * (i % 2), .15 + i * .075, .046) for i in range(10)], .008, FABRIC.of("b8a076"), 5, fine=1)
        s, b, d = PAINT.of("b04a30"), PAINT.of("5a6a44"), PAINT.of("c87a5a")
        rings = []
        for t, w, h in ((0, .02, .03), (.06, .055, .07), (.16, .085, .105), (.34, .100, .125), (.55, .090, .115), (.74, .058, .072), (.86, .030, .040), (.90, .024, .036)):
            z = .42 - t * .92
            rings.append([(math.cos(a) * w, 1.15 + math.sin(a) * h, z) for a in [TAU * i / 14 for i in range(14)]])
        k.loft(rings, s)
        k.push((0, 1.15, -.40), (0, 90, 0))
        k.cut([(-.03, .03), (.11, .14), (.075, 0), (.11, -.13), (-.03, -.03)], .020, (0, 0, 0), b, bevel=.004)
        k.pop()
        k.push((0, 1.265, .06), (0, 90, 0))
        k.cut([(-.10, 0), (-.06, .075), (.09, .035), (.10, 0)], .014, (0, 0, 0), b, bevel=.003)
        k.pop()
        for sx in (-1, 1):
            k.ball(.017, (sx * .070, 1.180, .335), PAINT.of("e8d8a0"), 12)
            k.ball(.009, (sx * .083, 1.182, .340), BLACK, 8, fine=1)
            k.tube([(sx * .087, 1.23, .27), (sx * .100, 1.17, .245), (sx * .090, 1.08, .27)], .005, b, 5, fine=1)
            k.push((sx * .092, 1.09, .18), (0, 0, sx * 35))
            k.cut([(0, 0), (.02, -.09), (-.05, -.10), (-.06, -.01)], .010, (0, 0, 0), b, (0, 90, 0), bevel=.002)
            k.pop()
            for i in range(8):
                k.cyl(.007, .004, (sx * (.062 + .010 * (i % 2)), 1.228 - (i % 2) * .012, .20 - i * .05), b, (0, 0, -sx * 50), sides=7, fine=1)
        k.text("THE LUNDS", .040, (.103, 1.135, .03), WHITE, (0, 90, 0), font=SEGOE, depth=.001, fine=1)
    elif n == 3:                                              # two boxes and a tube for the paper on one plank: a shared drive
        for x in (-.26, .26):
            k.box((.088, 1.0, .088), (x, .50, 0), OLD, bevel=.005)
        k.box((.86, .040, .30), (0, 1.02, 0), OLD.shade(1.1), bevel=.005)
        for i, (x, c, num) in enumerate(((-.27, "2a4a3a", "118 A"), (.02, "c8c4b4", "118 B"))):
            k.push((x, 0, 0))
            tin_box(k, 1.042, PAINT.of(c, wear=.8), None, up=i == 1)
            k.text(num, .034, (0, 1.105, .2555), WHITE if i == 0 else BLACK, font=HEAVY, depth=.001, fine=1)
            k.pop()
        k.lathe([(.062, -.20), (.066, -.20), (.066, .20), (.058, .20), (.058, -.19), (0, -.19)], (.29, 1.106, .02), PLASTIC.of("d8a020"), (90, 0, 0), sides=16)
        k.cyl(.045, .30, (.29, 1.098, .09), PAPER.of("c8c4b8"), (90, 0, 0), sides=12, fine=1)
        k.push((.358, 1.106, .02), (0, 90, 0))
        k.text("GAZETTE", .042, (0, -.014, 0), BLACK, font=HEAVY, depth=.001, fine=1)
        k.pop()
    elif n == 4:                                              # brick, for good
        k.box((.50, .06, .50), (0, .03, 0), CONCRETE, bevel=.008)
        for r in range(14):
            y = .10 + r * .073
            off = (r % 2) * .055
            for i in range(4):
                a = i * 90
                k.push((0, y, 0), (0, a, 0))
                for j, x in enumerate((-.110 - off * .5, .105 - off * .5)):
                    if i == 0 and 9 <= r <= 11:
                        continue
                    k.box((.200, .062, .085), (x + .02, 0, .170), Mat("stone", ("8a4634", "7a3c2e", "96523c")[(r * 3 + i + j) % 3]), bevel=.004, fine=0)
                k.pop()
        k.box((.34, 1.03, .34), (0, .575, 0), CONCRETE.shade(.75), bevel=0)
        k.box((.46, .24, .02), (0, .83, .190), CONCRETE.shade(.6), bevel=0)
        k.push((0, .755, .0))
        tin_box(k, 0, PAINT.of("1c2a24", wear=.4), "7", flag=False, l=.42)
        k.pop()
        k.box((.54, .055, .54), (0, 1.125, 0), CONCRETE, bevel=.012)
        k.lathe([(.11, 0), (.12, .03), (.05, .06), (.09, .13), (.075, .19), (0, .22)], (0, 1.15, 0), CONCRETE.shade(.95), sides=18)
        k.box((.003, .15, .016), (.222, .90, .10), PAINT.of("b8281c"), bevel=0)
    else:                                                     # hit twice, fixed with tape, in an old milk can of cement
        k.lathe([(0, 0), (.145, 0), (.150, .02), (.150, .30), (.100, .40), (.105, .46), (.120, .47), (.120, .50), (0, .49)], (0, 0, 0), ZINC, sides=20)
        k.push((0, .45, 0), (3, 0, 7))
        k.cyl(.030, .62, (0, .31, 0), RUST, sides=12)
        k.box((.12, .025, .40), (0, .62, 0), OLD, bevel=.003)
        k.push((0, .635, 0), (0, 9, -4))
        tin_box(k, 0, Mat("rust", "a09488"), "60?", up=False)
        for z in (-.12, .10):
            k.cut(gable(.089, .11, .083), .055, (0, .001, z), Mat("vinyl", "8a8c90"), bevel=0)
        k.pop()
        k.pop()


def boards(k, w, h, z, mat, step=.15, gap=.004, x0=0.0):
    """Upright siding, each board its own shade."""
    n = max(int(w / step), 1)
    s = w / n
    for i in range(n):
        k.box((s - gap, h, .020), (x0 - w / 2 + s * (i + .5), h / 2, z), mat.shade(.90 + ((i * 7) % 5) * .045), bevel=.002)


def shingles(k, w, l, mats, rows=6, cols=11):
    """A roof slope lying in x, z: rows from the eave (+z) up."""
    k.box((w, .022, l), (0, -.012, 0), RAW.shade(.7), bevel=0)
    if k.lod == 2:
        k.box((w + .02, .014, l + .02), (0, .008, 0), mats[0], bevel=0)
        return
    for r in range(rows):
        d = l / rows
        for c in range(cols + r % 2):
            a = w / cols
            x = -w / 2 + a * (c + (.5 if r % 2 == 0 else 0))
            lo, hi = max(x - a / 2, -w / 2), min(x + a / 2, w / 2)
            if hi - lo > .02:
                k.box((hi - lo - .004, .010, d * 1.12), ((lo + hi) / 2, .008 + .002 * ((r + c) % 2), l / 2 - d * (r + .5)), mats[(r * 5 + c * 3) % len(mats)], (3, 0, 0), bevel=0)


@prop("garden_shed", 3)
def garden_shed(k, n):
    """Cedar with a window, a red one like a barn, and a tin one that came in a box. 2.6 x 2.0 m."""
    w, d = 2.40, 1.80
    if n < 2:
        m = [CEDAR.shade(.95), PAINT.of("7a2a20", wear=.8)][n]
        t = [CEDAR.shade(.75), WHITE][n]
        h = 1.95
        for x in (-1.05, 0, 1.05):
            for z in (-.72, .72):
                k.box((.30, .14, .20), (x, .07, z), CONCRETE, bevel=.008)
        k.box((w, .11, d), (0, .19, 0), RAW.shade(.7), bevel=.004)
        k.push((0, .24, 0))
        dx = -.42 if n == 0 else 0.0
        dw = .86 if n == 0 else 1.30
        left, right = dx - dw / 2 + w / 2, w / 2 - dx - dw / 2
        boards(k, left, h, d / 2, m, x0=-w / 2 + left / 2)
        boards(k, right, h, d / 2, m, x0=w / 2 - right / 2)
        k.push((0, 0, 0), (0, 180, 0))
        boards(k, w, h, d / 2, m)
        k.pop()
        # The ends go up into the roof.
        top = [[(-d / 2, h), (0, h + .62), (d / 2, h)], [(-d / 2, h), (-.66, h + .46), (0, h + .74), (.66, h + .46), (d / 2, h)]][n]
        for s in (-1, 1):
            k.push((s * w / 2, 0, 0), (0, s * 90, 0))
            boards(k, d, h, 0, m)
            k.cut(top, .022, (0, 0, 0), m.shade(.93), bevel=.002)
            k.box((d, .09, .016), (0, h, .014), t, bevel=.003)
            for e in (-1, 1):
                k.box((.08, h, .016), (e * (d / 2 - .03), h / 2, .014), t, bevel=.003)
            k.cut([(-.11, h + .16), (.11, h + .16), (.11, h + .30), (0, h + .38), (-.11, h + .30)], .012, (0, 0, .016), t, bevel=.003, fine=1)
            for i in range(4):
                k.box((.17, .010, .026), (0, h + .185 + i * .032, .024), t.shade(.8), (30, 0, 0), bevel=0, fine=1)
            k.pop()
            for e in (-1, 1):
                k.box((.08, h, .016), (s * (w / 2 - .03), h / 2, e * (d / 2 + .014)), t, bevel=.003)
        over = .16
        for e in (-1, 1):
            pts = top[len(top) // 2:]                          # from the ridge down
            for i in range(len(pts) - 1):
                (a0, b0), (a1, b1) = pts[i], pts[i + 1]
                if i == len(pts) - 2:
                    f = over / math.hypot(a1 - a0, b1 - b0)
                    a1, b1 = a1 + (a1 - a0) * f, b1 + (b1 - b0) * f
                l = math.hypot(a1 - a0, b1 - b0)
                k.push((0, (b0 + b1) / 2 + .025, e * (a0 + a1) / 2), (0, 0 if e > 0 else 180, 0))
                k.push((0, 0, 0), (math.degrees(math.atan2(b0 - b1, a1 - a0)), 0, 0))
                shingles(k, w + .30, l, [ROOF.shade(s) for s in (.8, 1.0, 1.15, .92)] if n == 0 else [ROOF.of(c) for c in ("4a4640", "565048", "403c38")], rows=(7, 4)[n] if len(pts) == 2 or i == 0 else 6)
                k.pop()
                k.pop()
        k.box((w + .32, .020, .16), (0, top[len(top) // 2][1] + .045, 0), ROOF.shade(.8), bevel=.004)
        # The door, and what keeps it shut.
        z = d / 2 + .012
        leaves = [(dx, dw)] if n == 0 else [(-dw / 4, dw / 2 - .006), (dw / 4, dw / 2 - .006)]
        k.box((dw + .16, .08, .018), (dx, 1.86, z + .006), t, bevel=.003)
        k.box((dw, .10, .02), (dx, 1.91, d / 2), m, bevel=0)
        for s in (-1, 1):
            k.box((.08, 1.84, .018), (dx + s * (dw / 2 + .04), .92, z + .006), t, bevel=.003)
        for i, (x, ww) in enumerate(leaves):
            k.push((x, .02, d / 2))
            boards(k, ww - .01, 1.79, 0, m.shade(1.06), step=.14)
            for y in (.14, .92, 1.66):
                k.box((ww - .02, .09, .018), (0, y, .019), t, bevel=.003)
            for a, b in ((.14, .92), (.92, 1.66)):
                l, u = ww - .12, b - a - .09
                k.box((.075, math.hypot(l, u), .016), (0, (a + b) / 2, .018), t, (0, 0, math.degrees(math.atan2(l, u)) * (1 if (a < .5) == (i == 0) else -1)), bevel=.002)
            s = -1 if i == 0 else 1
            for y in (.14, 1.66):
                k.box((.20, .034, .005), (s * (ww / 2 - .09), y, .031), BLACK, bevel=.001)
                k.cyl(.009, .10, (s * (ww / 2 + .002), y, .026), BLACK, sides=8, fine=1)
                for j in range(3):
                    k.bolt((s * (ww / 2 - .03 - j * .055), y, .034), .007, STEEL, (90, 0, 0))
            k.pop()
        hx = dx + (dw / 2 - .07 if n == 0 else 0)
        k.box((.13, .036, .006), (hx, .97, z + .034), ZINC, bevel=.001)
        k.tube([(hx - .012, .955, z + .046), (hx - .012, .985, z + .046), (hx + .012, .985, z + .046), (hx + .012, .955, z + .046)], .004, CHROME, 6, fine=1)
        k.box((.044, .042, .018), (hx, .932, z + .046), BRASS, bevel=.004)
        # A window with a box under it, or a horseshoe over the door.
        if n == 0:
            x = .66
            k.box((.62, .62, .016), (x, 1.33, z + .004), t, bevel=.003)
            k.box((.50, .50, .008), (x, 1.33, z + .012), GLASS, bevel=0)
            for a in ((.50, .022), (.022, .50)):
                k.box((a[0], a[1], .012), (x, 1.33, z + .018), t.shade(1.1), bevel=.002)
            k.box((.62, .15, .16), (x, .92, z + .08), t.shade(1.05), bevel=.004)
            for i in range((22, 12, 6)[k.lod]):
                a = i * 2.4
                leaf(k, (x + (i % 7 - 3) * .08, .99, z + .08), (math.cos(a) * .6, .7, math.sin(a) * .5 + .2), .14, .026, leafy(("4a7a34", "6a8a3c")[i % 2]), .6)
            for i in range(9):
                k.ball(.026, (x - .26 + i * .065, 1.07 + (i % 3) * .02, z + .11 + (i % 2) * .03), Mat("vinyl", ("d0641c", "e0a020")[i % 2]), 8, squash=(1, .7, 1), fine=1)
        else:
            k.tube([(.33 + math.cos(a) * .055, 1.34 + math.sin(a) * .065, z + .03) for a in [math.radians(x) for x in range(-60, 241, 30)]], .011, RUST, 7, fine=1)
        # What leans on it.
        k.push((w / 2 + .02, 0, 0), (0, 90, 0))
        k.push((-.45, -.24, .10), (-7, 0, 3))
        k.cyl(.014, 1.35, (0, .78, 0), RAW, sides=8)
        for i in range(12):
            k.tube([(0, .20, 0), ((i - 5.5) * .036, .03, .01), ((i - 5.5) * .038, .01, .05)], .003, PAINT.of("3a7a4a"), 4, fine=1)
        k.box((.44, .012, .010), (0, .055, .008), PAINT.of("3a7a4a"), bevel=0)
        k.pop()
        k.push((-.05, -.24, .10), (-8, 0, -4))
        k.cyl(.016, 1.05, (0, .72, 0), RAW, sides=8)
        k.cut([(-.10, .24), (.10, .24), (.095, .06), (0, -.02), (-.095, .06)], .008, (0, .02, 0), STEEL, bevel=.002)
        k.box((.13, .022, .024), (0, 1.25, 0), RAW, bevel=.006)
        k.pop()
        k.pop()
        k.pop()
    else:
        c, t = PAINT.of("7a8a7c", wear=.6), PAINT.of("d0cdc0", wear=.6)
        h = 1.78
        k.box((w + .06, .05, d + .06), (0, .025, 0), t.shade(.8), bevel=.004)
        for s in (-1, 1):
            for along, off, turn in ((w, d / 2, 0 if s > 0 else 180), (d, w / 2, 90 * s)):
                k.push((0, 0, 0), (0, turn, 0))
                n2 = int(along / .12)
                if not (turn == 0):
                    k.box((along, h, .010), (0, .05 + h / 2, off), c, bevel=0)
                    for i in range(n2):
                        k.box((.05, h, .012), ((i - (n2 - 1) / 2) * along / n2, .05 + h / 2, off + .010), c.shade(1.05), bevel=.004, fine=1)
                k.box((along + .03, .07, .02), (0, .05 + h, off + .010), t, bevel=.004)
                k.pop()
                for e in (-1, 1):
                    k.box((.06, h, .06), (s * (w / 2 - .005), .05 + h / 2, e * (d / 2 - .005)), t, bevel=.004)
        # Two doors that slide, one a hand open.
        for s in (-1, 1):
            k.box((.52, h, .010), (s * .94, .05 + h / 2, d / 2), c, bevel=0)
            for i in range(4):
                k.box((.05, h, .012), (s * (.76 + i * .12), .05 + h / 2, d / 2 + .010), c.shade(1.05), bevel=.004, fine=1)
        for x, z in ((-.40, .025), (.30, .045)):
            k.box((.70, h - .06, .012), (x, .05 + h / 2 - .02, d / 2 + z), t.shade(.98), bevel=.003)
            for sx in (-1, 1):
                k.box((.03, h - .06, .018), (x + sx * .335, .05 + h / 2 - .02, d / 2 + z + .004), t.shade(.9), bevel=.003)
            for y in (.35, 1.35):
                k.box((.62, .03, .010), (x, y, d / 2 + z + .010), t.shade(.9), bevel=.002)
            k.box((.03, .16, .03), (x + (.26 if x < 0 else -.26), 1.0, d / 2 + z + .018), BLACK, bevel=.006)
        k.box((w - .1, h - .1, .02), (0, .05 + h / 2, d / 2 - .06), HOLE, bevel=0)
        for s in (-1, 1):
            k.push((s * w / 2, 0, 0), (0, s * 90, 0))
            k.cut([(-d / 2, h + .05), (0, h + .33), (d / 2, h + .05)], .012, (0, 0, 0), c.shade(.95), bevel=0)
            k.pop()
            k.push((0, h + .205, s * d / 4), (s * 17.3, 0, 0))
            k.box((w + .12, .012, d / 2 + .12), (0, 0, s * .03), t, bevel=0)
            for i in range(8):
                k.box((.024, .024, d / 2 + .12), ((i - 3.5) * .335, .012, s * .03), t.shade(1.05), bevel=.003)
            k.pop()
        k.box((w + .12, .03, .14), (0, h + .345, 0), t.shade(.9), bevel=.006)
        k.box((.20, .28, .006), (.95, 1.35, d / 2 + .022), PAINT.of("d8b030"), bevel=.001)
        k.text("BEWARE\nOF GOOSE", .040, (.95, 1.37, d / 2 + .026), BLACK, font=HEAVY, depth=0, fine=1, width=.17)


@prop("veg_bed", 4)
def veg_bed(k, n):
    """1.1 x 2.6 m of somebody's dinner: tomatoes in cages, cabbages, pumpkins, beans on poles."""
    q = k.r
    m = [CEDAR, OLD, RAW.of("7a5a40"), CEDAR.shade(.8)][n]
    if n == 2:                                                # cinder blocks instead of boards
        for s in (-1, 1):
            for i in range(6):
                k.box((.19, .19, .392), (s * .46, .13, (i - 2.5) * .41), CONCRETE.shade(.92 + (i % 3) * .06), bevel=.008)
        for s in (-1, 1):
            for x in (-.17, .17):
                k.box((.33, .19, .19), (x, .13, s * 1.15), CONCRETE.shade(.95 + x), bevel=.008)
    else:
        for y in (.09, .26):
            for s in (-1, 1):
                k.box((.038, .165, 2.56), (s * .53, y, 0), m.shade(.9 + (y > .1) * .1), bevel=.004)
                k.box((1.02, .165, .038), (0, y, s * 1.26), m.shade(.95 - (y > .1) * .08), bevel=.004)
        for x in (-.49, .49):
            for z in (-1.22, 0, 1.22):
                k.box((.07, .40, .07), (x, .20, z), m.shade(.75), bevel=.004)
                for y in (.09, .26):
                    k.bolt((x + (.062 if x > 0 else -.062), y, z), .009, ZINC, (0, 0, -90 if x > 0 else 90))
    k.sheet(1.02, 2.50, lambda u, v: .30 + .018 * math.sin(v * 41) * math.cos(u * 17) + .02 * math.cos(u * 9.4), (0, 0, 0), SOIL, nx=9, nz=26)
    if n == 0:
        for i, z in enumerate((-.86, 0, .86)):                # each in its wire cage
            for j in range(3):
                r = .15 + j * .035
                k.tube(k.arc(r, 0, 360, 18, "xz", (0, .55 + j * .30, z))[:-1], .003, ZINC, 4, close=True, fine=2)
            for a in range(4):
                b = a * TAU / 4 + .4
                rod(k, (math.cos(b) * .12, .28, z + math.sin(b) * .12), (math.cos(b) * .235, 1.28, z + math.sin(b) * .235), .003, ZINC, 4)
            k.tube([(0, .28, z), (.03, .7, z + .02), (-.02, 1.25, z)], [.011, .009, .005], leafy("5a7a3a"), 6)
            for j in range((70, 26, 6)[k.lod]):
                a, y = j * 2.4, .40 + (j * 37 % 100) / 100 * .92
                r = .05 + (j % 4) * .035
                leaf(k, (math.cos(a) * r, y, z + math.sin(a) * r), (math.cos(a) * .85, .25, math.sin(a) * .85), .17 * (1, 1.6, 2.5)[k.lod], .045 * (1, 1.6, 2.5)[k.lod], leafy(("4a7a30", "3e6a2a", "5c8a3a")[j % 3]), .8)
            for j in range((13, 8, 2)[k.lod]):
                a, y = j * 2.1 + i, .48 + j * .055
                k.ball(.036 - (j % 3) * .005, (math.cos(a) * .17, y, z + math.sin(a) * .17), Mat("vinyl", ("b8261a", "c8481c", "b8261a", "7a9a3a")[(j + i) % 4]), 12, squash=(1, .86, 1))
    elif n == 1:                                              # cabbage and red cabbage, a row of carrots between
        for r, x in enumerate((-.30, .30)):
            for i in range(6):
                z = -1.02 + i * .41
                g = [("6a9a5a", "7aa868", "8ab878"), ("5a3a5a", "6a4668", "7a5a74")][(r + i // 3) % 2]
                k.ball(.085, (x, .37, z), leafy(g[2]), 14)
                for j in range((11, 7, 5)[k.lod]):
                    a = j * 2.4 + i
                    leaf(k, (x + math.cos(a) * .03, .31, z + math.sin(a) * .03), (math.cos(a) * .8, .55 - (j % 3) * .15, math.sin(a) * .8), .24 - (j % 3) * .02, .085, leafy(g[j % 3]), .2)
        for i in range((24, 14, 8)[k.lod]):
            z = -1.12 + i * 2.24 / ((24, 14, 8)[k.lod] - 1)
            for j in range(4):
                a = j * 1.7 + i
                leaf(k, (0, .30, z), (math.cos(a) * .35, .9, math.sin(a) * .35), .20, .018, leafy("5a9a3a"), .5)
            k.cyl(.016, .02, (0, .325, z), Mat("vinyl", "d8701c"), sides=8, fine=1)
        for i, s in enumerate(("CABBAGE", "CARROTS")):
            k.box((.13, .06, .006), (-.26 + i * .28, .46, 1.18), WHITE, (-12, 0, 3), bevel=.001)
            k.box((.012, .18, .006), (-.26 + i * .28, .36, 1.178), RAW, bevel=0)
            k.text(s, .017, (-.26 + i * .28, .463, 1.185), BLACK, (-12, 0, 3), font=SEGOE, depth=0, fine=1)
    elif n == 2:                                              # pumpkins, over the edge and away
        for i in range((52, 26, 13)[k.lod]):
            a = i * 2.4
            x, z = math.cos(a) * (.12 + (i % 5) * .12), (i / (52, 26, 13)[k.lod] - .5) * 2.4
            k.push((x, .30, z), (0, a * 57, 0))
            k.tube([(0, 0, 0), (.01, .10, 0), (.03, .15 + (i % 3) * .03, 0)], .005, leafy("6a8a3a"), 4, fine=1)
            y = .15 + (i % 3) * .03
            c = leafy(("4a7a2e", "56863a", "3e6a28")[i % 3])
            r = .13
            k.add([(.03, y - .012, 0)] + [(.03 + math.cos(b) * r * (1 if j % 2 else .80), y + .02 + .015 * (j % 2), math.sin(b) * r * (1 if j % 2 else .80)) for j, b in enumerate([TAU * j / 10 for j in range(10)])],
                  [(0, (j + 1) % 10 + 1, j + 1) for j in range(10)] + [(0, j + 1, (j + 1) % 10 + 1) for j in range(10)], c, angle=50)
            k.pop()
        for i, (x, z, r) in enumerate(((-.20, -.75, .17), (.26, -.20, .13), (-.14, .45, .20), (.24, .95, .11), (.70, .30, .16))):
            y = .30 if abs(x) < .5 else .0
            if y == 0:
                k.tube([(.30, .36, .20), (.52, .26, .26), (.62, .10, .30), (.68, .05, .30)], .008, leafy("6a8a3a"), 5)
            ribs = (22, 14, 8)[k.lod]
            prof = [(0, .02), (.6, 0), (.95, .28), (1.0, .55), (.80, .95), (.35, 1.10), (.08, 1.02)]
            v, f = [], []
            for pr, py in prof:
                for j in range(ribs):
                    b = TAU * j / ribs
                    e = 1 - (.09 if j % 2 else 0) * min(pr * 2, 1)
                    v.append((math.cos(b) * pr * r * e, py * r * 1.35, math.sin(b) * pr * r * e))
            for a in range(len(prof) - 1):
                for j in range(ribs):
                    c0, c1 = a * ribs + j, a * ribs + (j + 1) % ribs
                    f.append((c0, c0 + ribs, c1 + ribs, c1))
            k.add(v, f, Mat("vinyl", ("d8761c", "c8641a", "d88426")[i % 3]), at=(x, y, z), angle=50, closed=False, outward=True)
            k.tube([(x, y + r * 1.36, z), (x + .01, y + r * 1.36 + .04, z), (x + .035, y + r * 1.36 + .06, z + .01)], [.018, .012, .013], leafy("7a7a3a"), 6)
    else:                                                     # beans up a row of tepees, kale at their feet
        for i, z in enumerate((-.80, 0, .80)):
            for s in (-1, 1):
                for e in (-1, 1):
                    rod(k, (s * .40, .28, z + e * .20), (-s * .05, 2.10, z - e * .03), .010, Mat("rawwood", "b89a5a"), 6)
            k.tube([(.03 * math.cos(a), 1.93, z + .03 * math.sin(a)) for a in [TAU * j / 8 for j in range(8)]], .006, FABRIC.of("c8b080"), 4, close=True, fine=1)
            for s in (-1, 1):
                for e in (-1, 1):
                    m2 = (30, 13, 6)[k.lod]
                    for j in range(m2):
                        t = j / m2
                        a = j * 2.4
                        p = (s * .40 + (-s * .45) * t + math.cos(a) * .02, .30 + 1.75 * t, z + e * .20 - e * .23 * t + math.sin(a) * .02)
                        leaf(k, p, (math.cos(a) * .9, .1, math.sin(a) * .9), .115 * (1, 1.6, 2.4)[k.lod], .042 * (1, 1.6, 2.4)[k.lod], leafy(("4a8a34", "3f7a2c", "5a9a40")[j % 3]), .8)
                        if j % 5 == 2:
                            k.tube([p, (p[0] + math.cos(a) * .03, p[1] - .07, p[2] + math.sin(a) * .03), (p[0] + math.cos(a) * .035, p[1] - .15, p[2] + math.sin(a) * .035)], .005, leafy("7aaa4a"), 5, fine=1)
                        if j % 7 == 3:
                            k.ball(.013, (p[0] + math.cos(a) * .05, p[1] + .02, p[2] + math.sin(a) * .05), Mat("vinyl", "d83a2a"), 6, fine=1)
        for i in range(4):
            z = -1.05 + i * .70
            for j in range((14, 9, 5)[k.lod]):
                a = j * 2.4 + i
                leaf(k, (0, .30, z), (math.cos(a) * .7, .85 - (j % 3) * .2, math.sin(a) * .7), .26, .060, leafy(("2f6a34", "3f7a40", "387038")[j % 3]), .5)


def shirt(k, x, y, z, c, w=.50, h=.66, long=False):
    """Upside down on the line, from its hem."""
    a = k.r.uniform(0, TAU)
    l = w * (.95 if long else .34)                            # a sleeve hangs from the shoulder, away from the hem
    half = [(w / 2, 0), (w / 2 * .97, -h * .70), (w / 2 + l * .34, -h * .70 - l * .62), (w / 2 + l * .34 - w * .20, -h * .72 - l * .62 - w * .10), (w / 2 * .84, -h * .97), (.09, -h)]
    s = [(-w / 2, 0)] + half + [(.05, -h * .93), (-.05, -h * .93)] + [(-p[0], p[1]) for p in half[::-1][:-1]]
    k.push((x, y, z), (6 * math.sin(a), 0, 0))
    k.cut(s, .014, (0, 0, 0), Mat("fabric", c, wear=0), bevel=.004)
    k.pop()


def pants(k, x, y, z, c, w=.42, h=.98):
    k.push((x, y, z), (4, 0, 0))
    k.cut([(-w / 2, 0), (w / 2, 0), (w / 2 + .01, -h), (.045, -h), (0, -h * .30), (-.045, -h), (-w / 2 - .01, -h)], .022, (0, 0, 0), Mat("fabric", c, wear=.3), bevel=.006)
    k.box((w, .038, .030), (0, -.022, 0), Mat("fabric", c, wear=.3).shade(.85), bevel=.004, fine=1)
    for s in (-1, 1):
        k.box((.13, .14, .004), (s * .105, -.15, .013), Mat("fabric", c, wear=.3).shade(1.12), bevel=0, fine=1)
        k.box((.012, .055, .006), (s * .10, -.024, .016), Mat("fabric", c, wear=.3).shade(.8), bevel=0, fine=1)
    k.pop()


@prop("wash_line", 3)
def wash_line(k, n):
    """Two posts 4.4 m apart and a week of somebody's life: a family's, a nurse's, sheets day."""
    q = k.r
    post = [WOOD.of("e0ddd0", wear=.9), PAINT.of("5a6a5c"), OLD][n]
    for s in (-1, 1):
        if n == 1:
            rod(k, (s * 2.2, 0, 0), (s * 2.2, 2.0, 0), .030, post, 12)
            rod(k, (s * 2.2, 1.96, -.5), (s * 2.2, 1.96, .5), .022, post, 10)
        else:
            k.box((.09, 2.0, .09), (s * 2.2, 1.0, 0), post, bevel=.006)
            k.box((.07, .07, 1.06), (s * 2.2, 1.92, 0), post.shade(.95), bevel=.006)
            for e in (-1, 1):
                k.push((s * 2.2, 1.72, e * .19), (e * 45, 0, 0))
                k.box((.05, .50, .05), (0, 0, 0), post.shade(.88), bevel=.004)
                k.pop()
        k.cyl(.11, .05, (s * 2.2, .02, 0), CONCRETE, sides=12, fine=1)
    lines = (-.42, .42)
    def y(x, l):
        return 1.93 - .06 * (1 - (x / 2.2) ** 2)
    for z in lines:
        k.tube([(-2.2 + i * .44, y(-2.2 + i * .44, 0), z) for i in range(11)], .004, PAPER, 4)
    def pegs(x, w, z, m=2):
        for i in range(m):
            p = x - w * .42 + i * w * .84 / max(m - 1, 1)
            for e in (-1, 1):
                k.box((.010, .075, .008), (p, y(p, 0) + .008, z + e * .010), Mat("rawwood", "c8a870"), (e * 5, 0, 0), bevel=.001, fine=1)
    def towel(x, z, w, h, c, stripe=None):
        a = q.uniform(0, TAU)
        k.push((x, y(x, 0) - h / 2, z), (90, 0, 0))
        k.sheet(w, h, lambda u, v: .030 * math.sin(u * 5 + a) * (.25 + .75 * (v + 1) / 2) + .02 * v * v, (0, 0, 0), Mat("fabric", c, wear=0), nx=12, nz=9, thick=.006)
        k.pop()
        if stripe:
            for e in (.80, .88):
                k.push((x, y(x, 0) - h * e, z), (90, 0, 0))
                k.sheet(w * 1.002, h * .035, lambda u, v: .030 * math.sin(u * 5 + a) * (.25 + .75 * e) + .02 * (e * 2 - 1) ** 2, (0, 0, 0), Mat("fabric", stripe, wear=0), nx=12, nz=1, thick=.012, fine=1)
                k.pop()
        pegs(x, w, z)
    def socks(x, z, cs):
        for i, c in enumerate(cs):
            p = x + i * .115
            k.push((p, y(p, 0), z))
            k.cut([(-.035, 0), (.035, 0), (.032, -.17), (.095, -.235), (.085, -.28), (.02, -.275), (-.035, -.20)], .012, (0, 0, 0), Mat("knit", c, wear=0), bevel=.004)
            k.box((.072, .022, .015), (0, -.025, 0), Mat("knit", c, wear=0).shade(1.4), bevel=0, fine=1)
            k.pop()
            pegs(p, .02, z, 1)
    if n == 0:
        for x, c, w, h, l in ((-1.75, "8a3a34", .50, .66, False), (-1.10, "4a6a8a", .52, .70, True), (.95, "d8b84a", .32, .42, False), (1.42, "6a9a7a", .30, .40, False)):
            shirt(k, x, y(x, 0), lines[1], c, w, h, l)
            pegs(x, w, lines[1])
        pants(k, -.36, y(-.36, 0), lines[1], "3a4a66")
        pants(k, .30, y(.30, 0), lines[1], "4a5a78", .40, .92)
        pegs(-.36, .42, lines[1]); pegs(.30, .40, lines[1])
        socks(1.75, lines[1], ("c8c4b8", "c8c4b8", "3a3a44"))
        towel(-1.45, lines[0], .75, 1.15, "4a8a94", "e0ddd0")
        towel(-.50, lines[0], .75, 1.15, "c87a4a", "e0ddd0")
        towel(.42, lines[0], .60, .60, "d8d4c8")
        socks(.95, lines[0], ("a83a3a", "3a5a8a", "3a5a8a", "6a8a4a", "c8c4b8", "c8a04a"))
    elif n == 1:                                              # scrubs, five of them, and a waffle blanket
        for i, x in enumerate((-1.75, -1.02, .55)):
            shirt(k, x, y(x, 0), lines[1], ("4a8a8a", "4a8a8a", "7a5a8a")[i], .56, .68)
            k.box((.11, .12, .006), (x + .12, y(x, 0) - .44, lines[1] + .012), Mat("fabric", ("4a8a8a", "4a8a8a", "7a5a8a")[i], wear=0).shade(1.15), bevel=0, fine=1)
            pegs(x, .56, lines[1])
        for x, c in ((-.33, "4a8a8a"), (1.22, "7a5a8a")):
            pants(k, x, y(x, 0), lines[1], c, .46, 1.0)
            pegs(x, .46, lines[1])
        socks(1.68, lines[1], ("e0ddd4", "e0ddd4"))
        towel(-.95, lines[0], 1.75, 1.30, "d8cdb4")
        towel(.62, lines[0], .62, .95, "c85a6a", "e8d8d8")
        towel(1.42, lines[0], .62, .95, "c85a6a", "e8d8d8")
    else:                                                     # sheets and a basket
        towel(-1.02, lines[1], 1.95, 1.48, "dcdad2")
        towel(1.05, lines[1], 1.95, 1.48, "b8c8d4")
        towel(-1.30, lines[0], 1.35, 1.20, "dcdad2")
        for x in (.10, .72):
            towel(x, lines[0], .52, .72, "b8c8d4")
        towel(1.50, lines[0], .75, 1.10, "7a8a5a", "d8d4c0")
        k.lathe([(0, .01), (.20, .01), (.25, .26), (.265, .26), (.265, .28), (.235, .28), (.19, .03), (0, .03)], (-.10, 0, -.02), PLASTIC.of("d8d4cc"), sides=24)
        for i in range(16):
            a = i * TAU / 16
            for j in range(3):
                k.box((.034, .034, .004), (-.10 + math.cos(a) * (.218 + j * .0125), .08 + j * .060, -.02 + math.sin(a) * (.218 + j * .0125)), HOLE, (-11, 90 - math.degrees(a), 0), bevel=0, fine=1)
        k.soft((.34, .16, .34), (-.10, .18, -.02), Mat("fabric", "c8a0a0", wear=0), puff=.5, rough=.03)
    if n < 2:
        k.soft((.20, .22, .10), (2.02, 1.72, lines[0] * .98), FABRIC.of("8a6a4a"), puff=.5)      # the bag of pegs


@prop("wood_rack", 2)
def wood_rack(k, n):
    """Split fir under a roof of its own, seasoned since spring; the second half burnt already."""
    q = k.r
    w, d = 2.7, .62
    for x in (-w / 2, 0, w / 2):
        for z, h in ((-d / 2, 1.50), (d / 2, 1.72)):
            if x == 0 and z > 0:
                continue
            k.box((.088, h, .088), (x, h / 2, z), CEDAR.shade(.8), bevel=.005)
    for z in (-.2, .2):
        k.box((w, .088, .06), (0, .11, z), CEDAR.shade(.7), bevel=.004)
    k.push((0, 1.655, 0), (-19.5, 0, 0))
    c = [PAINT.of("4a5a50", wear=.8), Mat("rust", "a08a78")][n]
    k.box((w + .40, .008, 1.10), (0, .055, 0), c, bevel=0)
    for i in range((24, 12, 12)[k.lod]):
        m2 = (24, 12, 12)[k.lod]
        k.box((.030, .022, 1.10), ((i - (m2 - 1) / 2) * (w + .36) / m2, .062, 0), c.shade(1.06), bevel=.006)
    for z in (-.42, 0, .42):
        k.box((w + .30, .060, .038), (0, .020, z), CEDAR.shade(.75), bevel=.003)
    k.pop()
    bark = [Mat("rawwood", x) for x in ("5a4636", "4c3a2e", "6a5444")]
    face = [Mat("rawwood", x) for x in ("d0a874", "c49a66", "dab888", "b88c5c")]
    y, row = .155, 0
    while y < (1.36, .72)[n]:
        s = (.162, .162, .30)[k.lod]
        x = -w / 2 + .10 + (row % 2) * .06
        while x < w / 2 - .09:
            if n == 1 and y > .40 and x > .15 + (row % 3) * .2 - y * .5:
                break
            r = q.uniform(.074, .093)
            a0 = q.uniform(0, 360)
            z = q.uniform(-.018, .018)
            kind = q.randrange(5)
            if k.lod == 2:
                k.box((.29, .12, .40), (x, y + .06, 0), face[(row + int(x * 9)) % 4].shade(.8), bevel=0)
                x += s
                continue
            if kind == 0:
                k.cyl(r * .85, .40, (x, y + r * .8, z), bark[row % 3], (90, 0, 0), sides=10)
                for e in (-1, 1):
                    k.cyl(r * .78, .004, (x, y + r * .8, z + e * .201), face[(row + 1) % 4], (90, 0, 0), sides=10)
            else:                                             # a quarter of a log: two split sides, one of bark
                pts = [(0, 0)] + [(math.cos(math.radians(b)) * r * 1.9, math.sin(math.radians(b)) * r * 1.9) for b in (0, 28, 56, 84)]
                cx, cy = sum(p[0] for p in pts) / 5, sum(p[1] for p in pts) / 5
                k.push((x, y + r * .85, z), (0, 0, a0))
                k.cut([(p[0] - cx, p[1] - cy) for p in pts], .40, (0, 0, 0), face[(row + int(x * 9)) % 4], bevel=0)
                k.cut([(p[0] * 1.05 - cx, p[1] * 1.05 - cy) for p in pts[1:]] + [(p[0] * .93 - cx, p[1] * .93 - cy) for p in pts[:0:-1]], .398, (0, 0, 0), bark[(row + int(x * 7)) % 3], bevel=0, fine=1)
                k.pop()
            x += s + q.uniform(-.008, .012)
        y += .140
        row += 1
    if n == 0:                                                # the block and the axe
        k.push((-w / 2 - .48, 0, .30))
        k.cyl(.20, .40, (0, .20, 0), bark[0], sides=18, bevel=.01)
        k.cyl(.185, .006, (0, .402, 0), face[0], sides=18)
        k.push((.03, .40, 0), (0, 25, -32))
        k.tube([(0, .03, 0), (0, .25, 0), (.012, .50, 0), (-.004, .72, 0)], [.015, .013, .013, .018], WOOD.of("b88a50"), 9)
        k.cut([(-.045, -.035), (.030, -.030), (.115, -.065), (.125, .035), (.030, .030), (-.045, .035)], .026, (0, .03, 0), PAINT.of("a82a1c", wear=1), bevel=.006)
        k.pop()
        k.pop()
    for i in range(16):
        k.box((q.uniform(.03, .09), .008, .018), (q.uniform(-1.5, 1.3), .006, q.uniform(.36, .75)), face[i % 4], (0, q.uniform(0, 180), 0), bevel=0, fine=1)


@prop("grill", 3)
def grill(k, n):
    """A kettle, a gas one with a cover half off, and half an oil drum."""
    if n == 0:
        c = PAINT.of("1a1c1e", wear=.3)
        for i in range(3):
            a = i * TAU / 3 + TAU / 4
            rod(k, (math.cos(a) * .17, .52, math.sin(a) * .17), (math.cos(a) * .31, .06 if i else .02, math.sin(a) * .31), .013, ZINC, 9)
        for x in (-.27, .27):
            k.cyl(.075, .035, (x, .075, -.155), PLASTIC.of("202224"), (0, 0, 90), sides=18, bevel=.006)
        rod(k, (-.27, .075, -.155), (.27, .075, -.155), .008, ZINC, 8)
        k.lathe([(.03, .44), (.12, .46), (.215, .54), (.270, .66), (.285, .76), (.292, .765), (.292, .775), (.282, .775)], (0, 0, 0), c, sides=30)
        k.lathe([(.296, .775), (.296, .785), (.284, .80), (.265, .90), (.200, .985), (.10, 1.03), (0, 1.04)], (0, 0, 0), c, sides=30)
        k.lathe([(0, .30), (.12, .30), (.135, .315), (.13, .315), (0, .305)], (0, 0, 0), ZINC, sides=20)
        for y, z, turn in ((1.035, 0, 0), (.80, .29, 0)):
            k.tube([(-.06, y, z), (-.055, y + .045, z + (.02 if z else 0)), (.055, y + .045, z + (.02 if z else 0)), (.06, y, z)], .005, CHROME, 6)
            k.cyl(.013, .085, (0, y + .045, z + (.02 if z else 0)), WOOD.of("7a4a2a"), (0, 0, 90), sides=10, fine=1)
        k.cyl(.035, .006, (.10, 1.022, .08), CHROME, (22, 0, -20), sides=14, fine=1)
        for i in range(4):
            k.cyl(.009, .003, (.10 + math.cos(i * TAU / 4) * .018, 1.026, .08 + math.sin(i * TAU / 4) * .018), HOLE, (22, 0, -20), sides=8, fine=2)
        rod(k, (.285, .74, .05), (.33, .74, .05), .006, CHROME, 6, fine=1)
        for i in range(2):                                    # tongs and a brush on the rim
            rod(k, (.325, .75, .04 + i * .035), (.345, .38, .04 + i * .035), .005, (CHROME, WOOD.of("8a5a33"))[i], 6, fine=1)
        k.soft((.36, .46, .13), (.62, .23, .02), PAPER.of("c8b48a"), (0, -14, 0), puff=.35, rough=.012)
        k.push((.60, .26, .112), (0, -14, 0))
        k.box((.27, .24, .002), (0, 0, 0), PAINT.of("a83a24", wear=0), bevel=0)
        k.text("OLD\nCINDER", .062, (0, .02, .0015), WHITE, font=HEAVY, depth=0, width=.24)
        k.text("CHARCOAL 16 LB", .020, (0, -.095, .0015), WHITE, font=SANS, depth=0, fine=1)
        k.pop()
    elif n == 1:
        c = STEEL.of("a8abac")
        b = PAINT.of("22252a", wear=.4)
        k.box((.72, .56, .46), (0, .44, 0), b, bevel=.010)
        for s in (-1, 1):
            k.box((.335, .50, .012), (s * .172, .44, .237), c, bevel=.004)
            k.tube([(s * .035, .56, .243), (s * .035, .56, .275), (s * .035, .36, .275), (s * .035, .36, .243)], .008, CHROME, 7)
            for z in (-.17, .17):
                k.cyl(.040, .026, (s * .31, .045, z), RUBBER, (0, 0, 90), sides=14)
                k.box((.034, .10, .04), (s * .31, .11, z), ZINC, bevel=.003)
            k.box((.36, .030, .42), (s * .57, .835, 0), c, bevel=.006)
            k.push((s * .57, .77, 0), (0, 0, s * 35))
            k.box((.24, .02, .03), (0, 0, 0), b, bevel=0)
            k.pop()
        k.box((.76, .13, .50), (0, .785, 0), b, bevel=.008)
        k.box((.76, .10, .014), (0, .785, .254), c, bevel=.004)
        for i in range(4):
            k.cyl(.027, .026, (-.24 + i * .16, .785, .272), BLACK, (90, 0, 0), sides=16, bevel=.003)
            k.box((.004, .020, .004), (-.24 + i * .16, .797, .286), WHITE, bevel=0, fine=1)
        prof = [(.24, .85), (.245, .95), (.20, 1.07), (.08, 1.13), (-.10, 1.13), (-.22, 1.05), (-.24, .85)]
        k.cut([(-z, y) for z, y in prof], .70, (0, 0, 0), c, (0, 90, 0), bevel=.010)
        for s in (-1, 1):
            k.cut([(-z * 1.02, y + .004) for z, y in prof], .030, (s * .365, 0, 0), b, (0, 90, 0), bevel=.006)
        k.tube([(-.30, .96, .245), (-.30, .97, .295), (.30, .97, .295), (.30, .96, .245)], .011, CHROME, 9)
        k.cyl(.036, .012, (0, 1.045, .222), CHROME, (62, 0, 0), sides=18)
        k.cyl(.030, .002, (0, 1.049, .229), WHITE, (62, 0, 0), sides=18, fine=1)
        k.box((.003, .024, .002), (.004, 1.054, .232), PAINT.of("b8281c"), (-28, 0, 40), bevel=0, fine=1)
        k.text("GRISTMASTER", .026, (0, .90, .2475), BLACK, font=HEAVY, depth=.001, fine=1)
        k.lathe([(0, .02), (.12, .02), (.145, .06), (.150, .20), (.125, .30), (.05, .33), (.05, .37), (0, .37)], (.55, 0, -.02), WHITE, sides=22)
        k.tube([(.55, .36, -.02), (.52, .45, .0), (.44, .50, .0), (.36, .55, .0)], .009, RUBBER, 7)
        k.box((.13, .22, .012), (-.62, .74, .222), Mat("fabric", "a83a34", wear=0), bevel=.004)
        k.box((.16, .010, .12), (-.58, .856, .06), WOOD.of("a8703c"), (0, 20, 0), bevel=.003)
        k.lathe([(0, 0), (.022, 0), (.024, .09), (.010, .12), (.010, .15), (0, .15)], (.60, .85, -.08), Mat("vinyl", "7a2414"), sides=12)
        k.lathe([(0, 0), (.022, 0), (.024, .09), (.010, .12), (.010, .15), (0, .15)], (.66, .85, -.04), Mat("vinyl", "d8a81c"), sides=12)
    else:
        c = Mat("rust", "8a7a6c")
        for s in (-1, 1):
            for e in (-1, 1):
                rod(k, (s * .34, .66, e * .10), (s * .38, .0, e * .30), .014, RUST, 8)
            rod(k, (s * .365, .28, -.22), (s * .365, .28, .22), .010, RUST, 7)
        k.box((.74, .03, .30), (0, .29, 0), OLD, bevel=.004)
        half = lambda r, up: [(math.cos(a) * r, math.sin(a) * r) for a in [math.pi * i / 12 + (0 if up else math.pi) for i in range(13)]]
        k.push((0, .86, 0), (0, 90, 0))
        k.cut(half(.29, False), .86, (0, 0, 0), c, bevel=.004)
        for x in (-.2, .2):
            k.cut(half(.296, False) + half(.286, False)[::-1], .02, (0, 0, x), c.shade(.8), bevel=.002, fine=1)
        k.pop()
        k.box((.80, .012, .52), (0, .852, 0), HOLE, bevel=0)
        for i in range((26, 13, 7)[k.lod]):
            m2 = (26, 13, 7)[k.lod]
            rod(k, ((i - (m2 - 1) / 2) * .80 / m2, .866, -.26), ((i - (m2 - 1) / 2) * .80 / m2, .866, .26), .0035, STEEL.shade(.5), 5)
        for i, (x, z) in enumerate(((-.24, .05), (-.10, -.08), (.06, .09), (.20, -.04), (.28, .13))):
            if i < 3:
                k.cyl(.052, .020, (x, .880, z), Mat("flesh", "5a3222"), sides=14, bevel=.006, fine=1)
            else:
                k.tube([(x - .06, .884, z), (x, .886, z + .008), (x + .06, .884, z)], .014, Mat("flesh", "8a3a24"), 8, fine=1)
        k.push((0, .87, -.29), (62, 0, 0))                    # the lid stands open
        k.push((0, 0, 0), (0, 90, 0))
        k.cut(half(.29, True), .86, (-.29, 0, 0), c.shade(.92), bevel=.004)
        k.pop()
        k.box((.80, .010, .54), (0, -.004, .29), HOLE.shade(1), bevel=0)
        k.pop()
        k.tube([(-.10, .82, .30), (-.10, .82, .35), (.10, .82, .35), (.10, .82, .30)], .010, RUST, 7)
        k.cyl(.045, .30, (-.33, 1.05, -.12), c.shade(.7), sides=12)


@prop("fire_pit", 2)
def fire_pit(k, n):
    """A ring of river stones with log seats, or a steel bowl and three stumps' worth of friends."""
    q = k.r
    if n == 0:
        for r in range(2):
            m2 = (13, 11)[r]
            for i in range(m2):
                a = TAU * (i + r * .5) / m2
                s = q.uniform(.105, .135)
                k.ball(1, (math.cos(a) * (.55 - r * .03), .08 + r * .13, math.sin(a) * (.55 - r * .03)), STONE.shade(q.uniform(.7, 1.15)), 10, squash=(s * .85, s * .68, s * 1.1), turn=(0, -math.degrees(a), q.uniform(-14, 14)))
    else:
        k.lathe([(0, .16), (.20, .17), (.36, .24), (.45, .34), (.47, .34), (.47, .325), (.38, .215), (.21, .145), (0, .135)][::-1], (0, 0, 0), RUST, sides=28)
        for i in range(3):
            a = i * TAU / 3
            k.box((.05, .24, .012), (math.cos(a) * .33, .11, math.sin(a) * .33), RUST.shade(.8), (0, 90 - math.degrees(a), 0), bevel=.002)
        k.tube(k.arc(.46, 0, 360, 28, "xz", (0, .345, 0))[:-1], .010, RUST, 6, close=True)
    k.cyl(.44 if n == 0 else .34, .05, (0, .05 if n == 0 else .215, 0), Mat("concrete", "3a3836"), sides=20)
    for i in range((34, 14, 0)[k.lod]):
        a, r = i * 2.4, q.uniform(.02, .32)
        k.ball(.022, (math.cos(a) * r, .085 if n == 0 else .25, math.sin(a) * r), Mat("concrete", ("1c1a18", "8a8680", "2a2624")[i % 3]), 6)
    for i in range(5):
        a = i * TAU / 5 + .3
        b = .10 if n == 0 else .26
        rod(k, (math.cos(a) * .26, b, math.sin(a) * .26), (math.cos(a) * .04, b + .26, math.sin(a) * .04), .032, Mat("rawwood", ("2a221c", "1a1614", "4a3a2c")[i % 3]), 9, r2=.022)
    seats = ((1.35, 20), (1.40, 150), (1.32, 265))
    for i, (r, a) in enumerate(seats):
        k.push((math.cos(math.radians(a)) * r, 0, math.sin(math.radians(a)) * r), (0, 90 - a, 0))
        if n == 0:
            k.cyl(.17, 1.05, (0, .17, 0), Mat("rawwood", "5a4636"), (0, 0, 90), sides=14, bevel=.008)
            for s in (-1, 1):
                k.cyl(.155, .004, (s * .527, .17, 0), Mat("rawwood", "c8a070"), (0, 0, 90), sides=14)
            k.box((1.0, .012, .20), (0, .335, 0), Mat("rawwood", "a88860"), bevel=.004)
        else:
            camp_chair(k, ("2a4a7a", "7a2a2a", "3a5a3a")[i])
        k.pop()
    k.lathe([(0, 0), (.032, 0), (.032, .115), (.028, .122), (0, .120)], (.92, 0, -.30), Mat("chrome", "a8b8c8"), sides=14, fine=1)
    k.lathe([(0, 0), (.032, 0), (.032, .115), (.028, .122), (0, .120)], (.98, .032, -.38), Mat("chrome", "c8a060"), (90, 30, 0), sides=14, fine=1)
    rod(k, (.62, .02, .55), (1.12, .05, .82), .004, STEEL, 5, fine=1)
    k.soft((.05, .035, .035), (.64, .025, .56), Mat("fabric", "e8e0d4", wear=0), (0, -28, 0), puff=.7, fine=1)


def camp_chair(k, c):
    """Folding, with a hole for the can. Faces -z, the fire."""
    f = PAINT.of("22252a", wear=.3)
    m = Mat("fabric", c, wear=0)
    k.push((0, 0, 0), (0, 180, 0))
    for s in (-1, 1):
        rod(k, (s * .27, .02, .24), (-s * .27, .42, .22), .009, f, 7)
        rod(k, (s * .27, .02, -.24), (-s * .27, .42, -.20), .009, f, 7)
        rod(k, (s * .27, .02, -.24), (s * .27, .42, .22), .009, f, 7)
        rod(k, (s * .27, .02, .24), (s * .28, .88, -.33), .009, f, 7)
        rod(k, (s * .28, .60, .20), (s * .27, .40, .22), .009, f, 7)
        k.box((.075, .012, .46), (s * .285, .61, -.02), m.shade(.85), bevel=.004)
        for z in (-.24, .24):
            k.ball(.017, (s * .27, .015, z), PLASTIC.of("202020"), 8, fine=1)
    k.sheet(.54, .46, lambda u, v: .43 - .055 * (1 - u * u) - .02 * (1 - v), (0, 0, 0), m, nx=8, nz=6, thick=.006)
    k.push((0, .64, -.245), (90 - 14, 0, 0))
    k.sheet(.54, .50, lambda u, v: -.05 * (1 - u * u), (0, 0, 0), m.shade(.95), nx=8, nz=6, thick=.006)
    k.pop()
    k.lathe([(.040, .53), (.040, .615), (.048, .618), (.048, .612), (.044, .53), (0, .525)], (.285, 0, .13), m.shade(.7), sides=14, fine=1)
    k.pop()


@prop("trampoline", 1)
def trampoline(k, n):
    """Ten feet across, a net with a hole in it, and a ball nobody went in for."""
    r, h = 1.50, .72
    legs = 6
    k.tube(k.arc(r, 0, 360, 40, "xz", (0, h, 0))[:-1], .022, ZINC, 8, close=True)
    for i in range(legs // 2):
        a = i * TAU / 3
        p = [(math.cos(a + e) * r, 0, math.sin(a + e) * r) for e in (-.32, .32)]
        for x in p:
            rod(k, (x[0], .02, x[2]), (x[0], h, x[2]), .020, ZINC, 8)
        rod(k, (p[0][0] * 1.0, .03, p[0][2]), (p[1][0], .03, p[1][2]), .020, ZINC, 8)
    k.cyl(1.18, .010, (0, h - .03, 0), Mat("fabric", "17181a", wear=0), sides=40)
    m2 = (72, 24, 0)[k.lod]
    for i in range(m2):
        a = TAU * i / m2
        rod(k, (math.cos(a) * 1.17, h - .03, math.sin(a) * 1.17), (math.cos(a) * 1.47, h, math.sin(a) * 1.47), .007, ZINC, 4)
    ring = 48
    for i in range(3):                                        # pads over the springs, one of them gone
        a0, a1 = i * 120 + 4, i * 120 + (116 if i < 2 else 78)
        k.lathe([(1.20, h - .012), (1.55, h + .020), (1.56, h + .045), (1.20, h + .015)], (0, 0, 0), Mat("vinyl", "1f5a9a"), (0, a0, 0), sides=ring, arc=a1 - a0)
    for i in range(6):
        a = TAU * i / 6 + .2
        c, s = math.cos(a), math.sin(a)
        k.tube([(c * 1.54, .30, s * 1.54), (c * 1.54, 2.20, s * 1.54), (c * 1.46, 2.42, s * 1.46)], .017, Mat("foam", "2a62a0"), 8)
        k.ball(.028, (c * 1.45, 2.44, s * 1.45), PLASTIC.of("d8b020"), 10, fine=1)
    k.tube(k.arc(1.46, 0, 360, 36, "xz", (0, 2.40, 0))[:-1], .006, BLACK, 5, close=True)
    v = (12, 4, 0)[k.lod]                                     # the net
    u = (60, 20, 0)[k.lod]
    def at(a, t):
        bulge = 1.46 + .04 * math.sin(a * 6 + 1) * math.sin(t * math.pi)
        return math.cos(a) * bulge, h + .03 + t * 1.62, math.sin(a) * bulge
    for i in range(u):
        a = TAU * i / u
        if 1.0 < a < 1.55:
            continue
        k.tube([at(a, 0), at(a + .05, .5), at(a, 1)], .0022, BLACK, 3, least=3)
    for j in range(1, v):
        t = j / v
        k.tube([at(1.6 + (TAU - .62) * i / 40, t) for i in range(41)], .0022, BLACK, 3, least=3)
    for s, e in ((1.0, .95), (1.55, 1.75)):                   # the door hangs open
        k.tube([at(s, 1), at((s + e) / 2, .6), at(e, .0)], .012, Mat("vinyl", "1f5a9a"), 5)
    for s in (-.16, .16):
        rod(k, (1.66 * math.cos(1.28) + s, .02, 1.66 * math.sin(1.28) + .10), (1.5 * math.cos(1.28) + s, h, 1.5 * math.sin(1.28)), .014, ZINC, 7)
    for y in (.22, .46):
        k.box((.34, .022, .07), (1.62 * math.cos(1.28), y, 1.62 * math.sin(1.28) + .06 - y * .12), ZINC, bevel=.004)
    k.ball(.11, (-.35, h + .08, -.30), Mat("vinyl", "c83a2a"), 18)
    k.lathe([(.1105, -.018), (.1115, 0), (.1105, .018)], (-.35, h + .08, -.30), WHITE, (24, 0, 31), sides=20, fine=1)


@prop("kiddie_pool", 2)
def kiddie_pool(k, n):
    """Hard plastic with fish on it, half full of rain; or three blown up rings gone soft."""
    q = k.r
    water = Mat("vinyl", "4a7a84")
    if n == 0:
        c = PLASTIC.of("3a8ac0")
        k.lathe([(0, 0), (.62, 0), (.70, .03), (.74, .24), (.78, .25), (.78, .235), (.80, .235), (.80, .262), (.73, .262), (.68, .04), (.60, .015), (0, .015)], (0, 0, 0), c, sides=40)
        for i in range(14):
            a = TAU * i / 14
            k.push((math.cos(a) * .742, .13, math.sin(a) * .742), (0, 90 - math.degrees(a), 0))
            f = PLASTIC.of(("e8b83a", "e8664a", "f0e8d8")[i % 3])
            k.cut([(-.07, 0), (-.035, .032), (.025, .036), (.058, .012), (.10, .042), (.092, 0), (.10, -.042), (.058, -.012), (.025, -.036), (-.035, -.032)], .010, (0, .02 * math.sin(i * 2), 0), f, (-9, 0, 0), bevel=.002)
            k.pop()
        k.cyl(.70, .004, (0, .13, 0), water, sides=36)
        k.push((.22, .155, .10), (0, 40, 0))                  # a duck
        d = Mat("vinyl", "e8c020")
        k.ball(1, (0, 0, 0), d, 14, squash=(.055, .036, .042))
        k.ball(.026, (.036, .050, 0), d, 12)
        k.cut([(0, -.008), (.028, -.002), (0, .008)], .016, (.056, .048, 0), Mat("vinyl", "d8641c"), bevel=.002)
        k.pop()
    else:
        for i, col in enumerate(("d84a5a", "e8c84a", "4aa88a")):
            r = .72 + .02 * math.sin(i * 2)
            k.tube([(math.cos(a) * r, .075 + i * .115 - (.035 * i if math.cos(a) > .3 else 0) * (math.cos(a) - .3), math.sin(a) * r) for a in [TAU * j / 30 for j in range(30)]], .072, Mat("vinyl", col), 12, close=True)
        k.cyl(.68, .020, (0, .02, 0), Mat("vinyl", "7ab8d0"), sides=30)
        k.cyl(.665, .004, (0, .10, 0), water, sides=30)
    for i in range(12):
        a = i * 2.4
        leaf(k, (math.cos(a) * q.uniform(.1, .6), .137 if n == 0 else .107, math.sin(a) * q.uniform(.1, .6)), (math.cos(a * 3), .03, math.sin(a * 3)), .07, .025, leafy(("a8641c", "7a4a20", "8a7a2a")[i % 3]), 0)
    k.lathe([(0, 0), (.07, 0), (.095, .15), (.102, .15), (.102, .165), (.088, .165), (.066, .012), (0, .012)], (.98, 0, .38), PLASTIC.of("d83a2a"), sides=18)
    k.tube([(.885, .155, .38), (.90, .05, .50), (.98, .02, .54), (1.06, .05, .50), (1.075, .155, .38)], .005, PLASTIC.of("e8d84a"), 6, fine=1)


@prop("lawn_chair", 4)
def lawn_chair(k, n):
    """Wide arms, a slanted seat, and one of the four has lost a slat."""
    m = [CEDAR, PAINT.of("2a5a6a", wear=1), PAINT.of("d8d4c8", wear=1), PAINT.of("a8382a", wear=1)][n]
    k.push((0, 0, 0), (0, 0, 0))
    for s in (-1, 1):
        k.box((.024, .56, .10), (s * .30, .28, .30), m, bevel=.003)
        k.push((s * .27, .235, -.06), (13, 0, 0))
        k.box((.024, .125, .92), (0, 0, 0), m.shade(.9), bevel=.003)
        k.pop()
        k.box((.13, .022, .76), (s * .335, .57, .02), m.shade(1.05), bevel=.008)
        k.box((.05, .13, .022), (s * .325, .49, .30), m.shade(.85), (0, 0, s * 20), bevel=.003, fine=1)
        k.bolt((s * .315, .33, .30), .009, ZINC, (0, 0, -90 * s))
    for i in range(6):
        t = i / 5
        k.box((.565, .020, .078), (0, .345 - t * .115 + (.0 if i else -.012), .34 - t * .47), m.shade(.94 + (i % 3) * .05), (13 if i else 30, 0, 0), bevel=.004)
    k.box((.62, .075, .022), (0, .545, -.33), m.shade(.85), bevel=.003)
    for i in range(5):
        if n == 3 and i == 3:
            continue
        x = (i - 2) * .112
        h = (.76, .85, .89, .85, .76)[i]
        k.push((x, .20, -.155), (-24, 0, 0))
        k.cut([(-.050, 0), (.050, 0), (.052, h - .03)] + [(math.cos(a) * .052, h - .03 + math.sin(a) * .035) for a in (.6, 1.2, 1.9, 2.5)] + [(-.052, h - .03)], .018, (0, 0, 0), m.shade(.95 + (i % 2) * .08), bevel=.003)
        for y in (.05, .42):
            k.bolt((0, y, .011), .006, ZINC, (90, 0, 0))
        k.pop()
    if n == 2:                                                # a cushion and somebody's mug
        k.soft((.46, .09, .44), (0, .35, .10), Mat("fabric", "4a7a8a", wear=0), (13, 0, 0), puff=.4)
    if n in (0, 2):
        k.lathe([(0, 0), (.036, 0), (.040, .085), (.035, .085), (.032, .01), (0, .01)], (.335, .582, .14), Mat("ceramic", ("c8a860", "8a3a34")[n // 2]), sides=16)
        k.tube([(.373, .60, .14), (.395, .61, .14), (.395, .645, .14), (.373, .655, .14)], .005, Mat("ceramic", ("c8a860", "8a3a34")[n // 2]), 6, fine=1)
    k.pop()


@prop("garden_gnome", 5)
def garden_gnome(k, n):
    """One fishes, one waves, one naps, one has read about bears, one has seen something in the sky."""
    skin = Mat("ceramic", "c89070")
    coat = Mat("ceramic", ("2a5a8a", "3a6a3a", "7a4a8a", "8a5a2a", "3a3a48")[n])
    hat = Mat("ceramic", ("b82a20", "b82a20", "3a7a8a", "a8641c", "8a8c90")[n])
    beard = Mat("ceramic", "dcd8cc")
    boot = Mat("ceramic", "2a201a")
    if n == 2:
        k.lathe([(0, 0), (.27, 0), (.265, .02), (0, .035)], (0, 0, 0), Mat("ceramic", "4a7a3a"), sides=24, squash=(1, .5))
        k.push((.16, .085, 0), (0, 0, 88))
    else:
        k.lathe([(0, 0), (.11, 0), (.105, .022), (0, .028)], (0, 0, 0), Mat("ceramic", "4a7a3a"), sides=20)
        k.push((0, .02, 0))
    for s in (-1, 1):
        k.ball(1, (s * .038, .028, .022), boot, 12, squash=(.030, .026, .050))
        k.cyl(.026, .06, (s * .034, .07, 0), Mat("ceramic", "4a4438"), sides=10)
    k.lathe([(0, .08), (.066, .082), (.078, .11), (.074, .16), (.058, .215), (.030, .235), (0, .235)], (0, 0, 0), coat, sides=20)
    k.lathe([(.0775, .118), (.082, .122), (.082, .138), (.0765, .142)], (0, 0, 0), boot, sides=20)
    k.box((.026, .022, .008), (0, .130, .082), Mat("ceramic", "d8b040"), bevel=.002, fine=1)
    k.ball(.050, (0, .272, 0), skin, 16)
    k.ball(.013, (0, .268, .052), skin.shade(.9), 10)
    k.loft([[(math.cos(a) * w, y + (0 if math.sin(a) > 0 else .0), z0 + math.sin(a) * d) for a in [TAU * i / 12 for i in range(12)]] for y, w, d, z0 in ((.268, .050, .020, .034), (.235, .058, .030, .040), (.190, .044, .026, .056), (.150, .020, .014, .064), (.135, .004, .004, .066))][::-1], beard)
    for s in (-1, 1):
        k.ball(1, (s * .018, .256, .058), beard, 8, squash=(.022, .010, .012), turn=(0, 0, s * -14))
        k.ball(.0055, (s * .019, .284, .046), boot, 8, fine=1)
        k.ball(1, (s * .019, .297, .046), beard, 7, squash=(.012, .004, .005), fine=1)
        k.ball(.012, (s * .050, .270, 0), skin, 8, fine=1)
    if n != 4:
        k.lathe([(.052, .290), (.062, .292), (.060, .304), (.046, .340), (.030, .390), (.012, .440), (0, .452)], (0, 0, 0), hat, sides=18)
    else:                                                     # tin foil
        k.lathe([(.075, .284), (.078, .288), (.050, .304), (.040, .345), (.014, .400), (0, .410)], (0, 0, 0), Mat("chrome", "c8ccd0"), sides=9, angle=5)
    def arm(s, hand, elbow):
        k.tube([(s * .058, .200, .0), elbow, hand], [.022, .021, .018], coat, 9)
        k.ball(.018, hand, skin, 10)
    if n == 0:
        arm(1, (.055, .165, .085), (.092, .155, .03)); arm(-1, (-.045, .150, .085), (-.090, .150, .03))
        k.tube([(-.03, .135, .070), (.06, .175, .10), (.13, .30, .22), (.17, .37, .30)], [.005, .005, .004, .002], WOOD.of("8a5a33"), 6)
        rod(k, (.17, .37, .30), (.17, .11, .30), .0012, PAPER, 3, fine=1)
        k.cut([(-.022, 0), (0, .012), (.022, .002), (.034, .012), (.034, -.012), (.022, -.002), (0, -.012)], .008, (.17, .09, .30), Mat("ceramic", "8a9aa0"), (0, 0, 90), bevel=.002)
    elif n == 1:
        arm(1, (.125, .310, .02), (.105, .225, .01)); arm(-1, (-.066, .145, .055), (-.098, .160, .01))
        rod(k, (-.085, .0, .075), (-.080, .37, .065), .006, WOOD.of("8a5a33"), 7)
        k.lathe([(.0, -.01), (.022, 0), (.026, .035), (.020, .05), (0, .055)], (-.080, .37, .065), Mat("ceramic", "e8c860", glow=.0), sides=10)
    elif n == 2:
        arm(1, (.040, .175, .082), (.086, .155, .04)); arm(-1, (-.030, .165, .084), (-.086, .150, .04))
    elif n == 3:
        arm(1, (.050, .170, .085), (.092, .155, .03)); arm(-1, (-.050, .170, .085), (-.092, .155, .03))
        k.box((.12, .085, .012), (0, .185, .100), Mat("ceramic", "e8e0cc"), (-25, 0, 0), bevel=.002)
        k.text("NO\nBEARS", .024, (0, .189, .108), Mat("ceramic", "8a2a1c"), (-25, 0, 0), font=HEAVY, depth=.001)
    else:
        arm(1, (.050, .245, .085), (.098, .190, .05)); arm(-1, (-.050, .245, .085), (-.098, .190, .05))
        for s in (-1, 1):
            k.cyl(.013, .050, (s * .017, .283, .078), boot, (90, 0, 0), sides=10)
            k.cyl(.0105, .002, (s * .017, .283, .104), Mat("ceramic", "5a7aa8"), (90, 0, 0), sides=10, fine=1)
    k.pop()


@prop("birdbath", 2)
def birdbath(k, n):
    m = [CONCRETE.of("a8a296"), Mat("ceramic", "3a6a7a")][n]
    k.lathe([(0, 0), (.19, 0), (.19, .05), (.15, .07), (.13, .10), (.075, .16), (.060, .30), (.075, .42), (.060, .56), (.085, .64), (.13, .67), (.27, .71), (.31, .78), (.325, .785), (.325, .80), (.295, .80), (.24, .735), (0, .715)], (0, 0, 0), m, sides=28)
    k.cyl(.285, .004, (0, .778, 0), Mat("vinyl", "4a6a6a"), sides=26)
    if n == 0:
        for i in range(16):
            a = TAU * i / 16
            k.box((.05, .16, .016), (math.cos(a) * .065, .36, math.sin(a) * .065), m.shade(.92), (0, 90 - math.degrees(a), 0), bevel=.006, fine=1)
    k.push((.22, .80, .12), (0, 200, 0))                      # who it is for
    b = Mat("ceramic", ("7a4a30", "3a5a8a")[n])
    k.ball(1, (0, .040, 0), b, 12, squash=(.026, .028, .042), turn=(-18, 0, 0))
    k.ball(.019, (0, .073, .026), b.shade(.8), 10)
    k.cut([(-.004, 0), (.004, 0), (0, .014)], .005, (0, .072, .043), Mat("ceramic", "d8a030"), (90, 0, 0), bevel=0, fine=1)
    k.box((.016, .005, .050), (0, .040, -.055), b.shade(.8), (20, 0, 0), bevel=.001)
    for s in (-1, 1):
        rod(k, (s * .008, .018, 0), (s * .009, 0, .004), .0015, BLACK, 4, fine=1)
    k.pop()


@prop("compost", 2)
def compost(k, n):
    q = k.r
    if n == 0:                                                # pallets wired into a box, steaming away
        for s in (-1, 1):
            for i in range(6):
                k.box((.022, .10, 1.10), (s * .55, .10 + i * .155, 0), OLD.shade(.9 + (i % 3) * .08), bevel=.003)
                k.box((1.08, .10, .022), (0, .10 + i * .155, -.55 if s < 0 else .55), OLD.shade(.86 + (i * 5 % 3) * .08), bevel=.003) if s < 0 or i < 3 else None
            for z in (-.50, 0, .50):
                k.box((.09, .98, .038), (s * .505, .49, z), OLD.shade(.8), bevel=.003)
        k.sheet(1.04, 1.04, lambda u, v: .56 + .16 * (1 - u * u) * (1 - v * v) + .02 * math.sin(u * 13) * math.cos(v * 11) - .20 * max(v, 0), (0, 0, 0), SOIL, nx=14, nz=14)
        for i in range((46, 18, 8)[k.lod]):
            x, z = q.uniform(-.42, .42), q.uniform(-.42, .42)
            y = .575 + .16 * (1 - (x / .52) ** 2) * (1 - (z / .52) ** 2) - .20 * max(z / .52, 0)
            a = q.uniform(0, TAU)
            leaf(k, (x, y, z), (math.cos(a), .15, math.sin(a)), .12, .035, leafy(("7a4a20", "5a7a2a", "a87a2a", "8a9a4a")[i % 4]), .3)
        for i, (x, z, c) in enumerate(((-.2, .1, "d8761c"), (.15, -.12, "e8d8b8"), (.24, .18, "c8a020"), (-.1, -.25, "b82a20"))):
            y = .59 + .16 * (1 - (x / .52) ** 2) * (1 - (z / .52) ** 2) - .20 * max(z / .52, 0)
            k.ball(1, (x, y, z), Mat("vinyl", c), 9, squash=(.045, .022, .035), fine=1)
        k.push((.40, 0, .66), (0, 0, 12))
        k.push((0, 0, 0), (-10, 0, 0))
        k.cyl(.016, 1.05, (0, .82, 0), RAW, sides=8)
        for i in range(4):
            k.tube([((i - 1.5) * .055, .30, 0), ((i - 1.5) * .060, .14, .012), ((i - 1.5) * .060, .01, 0)], .005, STEEL, 5)
        k.box((.20, .018, .014), (0, .30, 0), STEEL, bevel=.003)
        k.box((.12, .022, .024), (0, 1.35, 0), RAW, bevel=.006)
        k.pop()
        k.pop()
    else:                                                     # a black drum that turns
        c = PLASTIC.of("1c1f1e")
        for s in (-1, 1):
            for e in (-1, 1):
                rod(k, (s * .42, .62, 0), (s * .46, 0, e * .34), .017, PAINT.of("3a4a3e"), 9)
            rod(k, (s * .455, .10, -.29), (s * .455, .10, .29), .012, PAINT.of("3a4a3e"), 8)
        k.cyl(.33, .74, (0, .64, 0), c, (0, 0, 90), sides=8, bevel=.02)
        for x in (-.25, 0, .25):
            k.cyl(.338, .035, (x, .64, 0), c.shade(1.3), (0, 0, 90), sides=8, bevel=.006)
        rod(k, (-.46, .64, 0), (.46, .64, 0), .018, ZINC, 9)
        k.push((0, .64, 0), (-22.5, 0, 0))
        k.box((.44, .20, .02), (0, 0, .312), PLASTIC.of("4a8a3a"), bevel=.006)
        k.box((.10, .03, .03), (0, .06, .328), c, bevel=.006)
        k.text("ROT & ROLL", .038, (0, -.035, .3225), WHITE, font=HEAVY, depth=.001, fine=1)
        k.pop()
        k.lathe([(0, 0), (.10, 0), (.12, .20), (.13, .20), (.13, .215), (.112, .215), (.09, .012), (0, .012)], (.72, 0, .10), PLASTIC.of("4a8a3a"), sides=18)


@prop("hose_reel", 2)
def hose_reel(k, n):
    g = PLASTIC.of(("2f6a3a", "b8a040")[n])
    if n == 0:                                                # on wheels
        f = PLASTIC.of("3a4a40")
        for s in (-1, 1):
            k.tube([(s * .23, .04, .20), (s * .23, .36, .02), (s * .20, .92, -.20)], .014, f, 8)
            rod(k, (s * .23, .36, .02), (s * .23, .10, -.18), .014, f, 8)
            k.cyl(.095, .045, (s * .27, .095, -.18), f, (0, 0, 90), sides=18, bevel=.008)
            k.cyl(.215, .014, (s * .185, .36, .02), f, (0, 0, 90), sides=26, bevel=.003)
        rod(k, (-.20, .92, -.20), (.20, .92, -.20), .016, f, 9)
        for r in range((5, 3, 2)[k.lod]):
            for i in range(11):
                k.tube(k.arc(.095 + r * .022 * (1, 1.6, 2.5)[k.lod], 0, 360, (16, 10, 7)[k.lod], "xy", (0, 0, 0))[:-1], .0115 * (1, 1.4, 1.8)[k.lod], g.shade(.9 + (i % 3) * .06), 6, close=True, at=((i - 5) * .031, .36, .02), turn=(0, 90, 0), fine=1 if r < 3 and i not in (0, 10) else 0)
        k.tube([(.27, .36, .02), (.30, .36, .02), (.30, .44, .06), (.35, .44, .06)], .010, f, 7)
        k.tube([(.10, .20, .06), (.10, .06, .20), (.14, .012, .38), (.02, .012, .56), (-.12, .012, .50), (-.08, .012, .40)], .0115, g, 7)
        end = (-.08, .012, .40)
    else:                                                     # over a hook on a post
        k.box((.09, 1.02, .09), (0, .51, 0), CEDAR, bevel=.006)
        k.cyl(.10, .04, (0, .78, .065), RUST, (90, 0, 0), sides=16)
        k.box((.20, .012, .12), (0, .875, .09), RUST, bevel=.003)
        for i in range(9):
            r = .145 + (i % 3) * .018
            k.tube([(math.cos(a) * r * .92, .72 + math.sin(a) * r * 1.22, .075 + (i // 3) * .024 + .004 * math.sin(a * 2 + i)) for a in [TAU * j / 20 for j in range(20)]], .0115, g.shade(.9 + (i % 3) * .06), 7, close=True)
        k.tube([(.14, .60, .10), (.20, .30, .12), (.22, .012, .20), (.10, .012, .36), (-.10, .012, .34)], .0115, g, 7)
        k.tube([(0, .96, .04), (0, .96, .10), (0, .93, .12)], .013, BRASS, 8)
        k.cyl(.028, .010, (0, 1.0, .07), PAINT.of("b8281c"), sides=12)
        end = (-.10, .012, .34)
    k.push(end, (0, 200, 0))
    k.tube([(0, 0, 0), (.02, .005, 0), (.07, .020, 0)], [.014, .016, .012], BRASS, 9)
    k.box((.02, .07, .016), (.03, -.0, .03), PLASTIC.of("d8641c"), (90, 0, 0), bevel=.004, fine=1)
    k.pop()


@prop("lawn_mower", 2)
def lawn_mower(k, n):
    """A push reel somebody's grandfather left, and one with a motor that starts on the ninth pull."""
    if n == 0:
        for s in (-1, 1):
            k.lathe([(.105, -.018), (.125, -.022), (.128, 0), (.125, .022), (.105, .018)], (s * .235, .125, 0), RUBBER, (0, 0, 90), sides=24)
            k.cyl(.108, .022, (s * .235, .125, 0), PAINT.of("a83a24", wear=1), (0, 0, 90), sides=24)
            k.cyl(.03, .05, (s * .235, .125, 0), CAST, (0, 0, 90), sides=12)
        for j in range(5):
            m2 = (9, 5, 3)[k.lod]
            v, f = [], []
            for i in range(m2 + 1):
                a = j * TAU / 5 + i / m2 * 1.2
                x = -.20 + .40 * i / m2
                for r in (.070, .092):
                    v.append((x, .125 + math.sin(a) * r, math.cos(a) * r))
            for i in range(m2):
                f += [(i * 2, i * 2 + 1, i * 2 + 3, i * 2 + 2), (i * 2 + 2, i * 2 + 3, i * 2 + 1, i * 2)]
            k.add(v, f, STEEL, angle=60)
        for x in (-.12, .12):
            k.cyl(.072, .006, (x, .125, 0), CAST, (0, 0, 90), sides=5)
        rod(k, (-.21, .125, 0), (.21, .125, 0), .010, STEEL, 8)
        k.box((.42, .012, .05), (0, .035, -.02), STEEL, bevel=.002)
        k.cyl(.028, .40, (0, .032, -.17), WOOD.of("8a5a33"), (0, 0, 90), sides=12)
        k.tube([(-.20, .12, 0), (-.13, .22, -.10), (0, .33, -.22)], .010, CAST, 7)
        k.tube([(.20, .12, 0), (.13, .22, -.10), (0, .33, -.22)], .010, CAST, 7)
        rod(k, (0, .30, -.19), (0, .98, -.92), .018, WOOD.of("a87a48", wear=1), 10)
        k.cyl(.017, .46, (0, .98, -.92), WOOD.of("a87a48", wear=1), (0, 0, 90), sides=10)
    else:
        c = PAINT.of("b83020", wear=.8)
        k.lathe([(.27, .06), (.275, .13), (.24, .175), (.10, .19), (0, .19)], (0, 0, .02), c, sides=26)
        k.box((.44, .10, .44), (0, .115, -.06), c, bevel=.03)
        for s in (-1, 1):
            for z, r in ((.24, .085), (-.27, .100)):
                k.cyl(r, .045, (s * .275, r, z), RUBBER, (0, 0, 90), sides=20, bevel=.008)
                k.cyl(r * .62, .049, (s * .275, r, z), PLASTIC.of("d8d4c8"), (0, 0, 90), sides=16, bevel=.004)
        k.cyl(.095, .13, (0, .25, .02), CAST.of("2a2c2e"), sides=20, bevel=.008)
        k.box((.13, .09, .11), (0, .245, .13), CAST.of("8a8c8c"), bevel=.004)
        for i in range(7):
            k.box((.15, .005, .12), (0, .205 + i * .014, .135), CAST.of("8a8c8c"), bevel=0, fine=1)
        k.lathe([(.098, .315), (.105, .32), (.105, .345), (.07, .372), (0, .378)], (0, 0, .02), BLACK, sides=22)
        for i in range(12):
            a = TAU * i / 12
            k.box((.030, .003, .006), (math.cos(a) * .055, .3775 - .002, .02 + math.sin(a) * .055), HOLE, (0, -math.degrees(a), 0), bevel=0, fine=2)
        k.soft((.15, .085, .12), (-.14, .28, -.02), PLASTIC.of("c8c4b8"), puff=.2, round_=.4)
        k.cyl(.022, .022, (-.14, .333, -.02), BLACK, sides=12, fine=1)
        k.cyl(.035, .07, (.14, .25, .02), CAST.of("5a5250"), (0, 0, 90), sides=12)
        k.tube([(.02, .27, .185), (.02, .30, .20), (-.05, .32, .15), (-.09, .30, .06)], .004, RUBBER, 5, fine=1)
        for s in (-1, 1):
            k.tube([(s * .22, .13, -.22), (s * .22, .55, -.62), (s * .20, .95, -.92)], .011, CHROME, 8)
        k.tube([(-.20, .95, -.92), (-.19, .99, -.95), (.19, .99, -.95), (.20, .95, -.92)], .011, CHROME, 8)
        rod(k, (-.17, .965, -.905), (.17, .965, -.905), .006, PAINT.of("b83020"), 6, fine=1)
        rod(k, (-.215, .62, -.67), (.215, .62, -.67), .008, CHROME, 7)
        k.tube([(.08, .35, .0), (.16, .50, -.35), (.215, .62, -.67)], .0025, PAPER, 4, fine=1)
        k.box((.05, .018, .018), (.205, .635, -.67), BLACK, bevel=.004, fine=1)
        k.soft((.36, .30, .44), (0, .30, -.44), Mat("fabric", "2a2c30", wear=0), (-20, 0, 0), puff=.3)
        k.text("MOWHAWK", .040, (0, .118, .2925), WHITE, font=HEAVY, depth=.002, fine=1)


@prop("rain_barrel", 2)
def rain_barrel(k, n):
    for x in (-.17, .17):
        for z in (-.15, .15):
            k.box((.19, .19, .19), (x, .095, z), CONCRETE.shade(.9 + x), bevel=.006)
    if n == 0:
        m = WOOD.of("7a5232")
        for i in range(18):
            a = TAU * i / 18
            f = 1.0
            k.push((0, .19, 0), (0, math.degrees(a), 0))
            v = []
            for r, y in ((.265, 0), (.300, .22), (.312, .43), (.300, .64), (.265, .86)):
                h = math.pi / 18 * .97
                v += [(-math.tan(h) * r, y, r), (math.tan(h) * r, y, r), (-math.tan(h) * (r - .025), y, r - .025), (math.tan(h) * (r - .025), y, r - .025)]
            fs = []
            for j in range(4):
                b = j * 4
                fs += [(b, b + 1, b + 5, b + 4), (b + 3, b + 2, b + 6, b + 7), (b + 1, b + 3, b + 7, b + 5), (b + 2, b, b + 4, b + 6)]
            fs += [(1, 0, 2, 3), (16, 17, 19, 18)]
            k.add(v, fs, m.shade(.85 + (i * 7 % 5) * .07), angle=30)
            k.pop()
        for y, r in ((.05, .273), (.27, .306), (.60, .306), (.81, .273)):
            k.lathe([(r, y - .020), (r + .005, y - .020), (r + .005, y + .020), (r, y + .020)], (0, .19, 0), RUST, sides=30)
    else:
        k.lathe([(0, 0), (.27, 0), (.285, .03), (.285, .27), (.295, .29), (.285, .31), (.285, .56), (.295, .58), (.285, .60), (.285, .83), (.27, .86), (0, .86)], (0, .19, 0), PLASTIC.of("2a5a9a"), sides=28)
    k.cyl(.255, .010, (0, 1.045, 0), Mat("steel", "5a5e5c"), sides=26)
    for i in range((15, 7, 0)[k.lod]):
        x = (i - 7) * .034 if k.lod == 0 else (i - 3) * .07
        l = math.sqrt(max(.25 ** 2 - x * x, .0004))
        rod(k, (x, 1.053, -l), (x, 1.053, l), .0015, STEEL, 3)
        rod(k, (-l, 1.053, x), (l, 1.053, x), .0015, STEEL, 3)
    k.tube([(0, .28, .27), (0, .28, .34), (0, .25, .36)], .012, BRASS, 8)
    k.box((.05, .010, .014), (0, .305, .32), BRASS, bevel=.003)
    k.lathe([(0, 0), (.095, 0), (.105, .19), (.098, .19), (.088, .012), (0, .012)], (.02, 0, .42), ZINC, sides=18)
    k.tube([(.12, .17, .42), (.10, .24, .46), (.02, .28, .47), (-.06, .24, .46), (-.08, .17, .42)], .0035, ZINC, 5, fine=1)
