"""Boats, and what a marina has. y = 0 is the WATER for everything that floats: the hull goes below it. The bow is the front (+z here).
What stands on a dock has y = 0 at the planks."""
import math

from kit import CAST, CHROME, CONCRETE, FABRIC, GLASS, PAINT, PAPER, PLASTIC, RAW, RUBBER, RUST, STEEL, WOOD, ZINC, Mat, glow
from . import model
from .guns import HOLE
from .outside import CEDAR, OLD, YELLOW
from .rough import WHITE, tire
from .shops import BLACK, RED
from .street import prop
from .tools import BRASS, HEAVY, SANS, TAU, rod

DARK = Mat("chrome", "2a3a40", wear=0)
TEAK = WOOD.of("a8703c")
HULL = PAINT.of("e6e6e0")
ORANGE = PLASTIC.of("e8581c")


def boat(name, count=1):
    """assets/boats, the bow to -z like everything in the street."""
    def deco(fn):
        @model("boats", name, count)
        def made(k, n):
            k.push((0, 0, 0), (0, 180, 0))
            fn(k, n)
            k.pop()
        return fn
    return deco


class Hull:
    """length, width, free = how high the side is over the water, draft, sheer = how much higher the bow is, sole = height of
    the floor inside (None = decked over), flare 0..1, stern = share of the width the transom has."""

    def __init__(self, l, w, free, draft, sheer=.35, sole=None, flare=.18, stern=.86, wall=.05, full=2.4):
        self.l, self.w, self.free, self.draft, self.sheer, self.sole, self.flare, self.stern, self.wall, self.full = l, w, free, draft, sheer, sole, flare, stern, wall, full

    def z(self, t):
        return (t - .5) * self.l

    def half(self, t):
        """Half the width at the top."""
        a = self.stern + (1 - self.stern) * min(t / .35, 1) ** .7
        b = 1 - max((t - .42) / .58, 0) ** self.full
        return max(self.w / 2 * a * b, .012)

    def top(self, t):
        return self.free * (1 + self.sheer * max(t - .15, 0) ** 1.8)

    def keel(self, t):
        return -self.draft * (1 - max((t - .55) / .45, 0) ** 2.6) + self.top(t) * .55 * max((t - .72) / .28, 0) ** 2.2

    def build(self, k, mat, below, stripe=None, rail=None, n=16):
        m = (n, 9, 6)[k.lod]
        ts = [1 - (1 - i / m) ** 1.35 for i in range(m + 1)]
        def ring(t):
            h, y1, y0 = self.half(t), self.top(t), self.keel(t)
            water = max(min(.035, y1 - .05), y0 + .02)
            q = h * (1 - self.flare * (.4 + .9 * t))
            low = y0 + (water - y0) * .35
            return h, y1, y0, water, q, low
        def loop(t, part):
            h, y1, y0, water, q, low = ring(t)
            z = self.z(t) + (0 if t < 1 else 0)
            if part == 0:                                     # under water
                return [(-q, water, z), (-q * .82, low, z), (0, y0, z), (q * .82, low, z), (q, water, z)]
            f = max(self.sole if self.sole is not None else y1 - .03, water - .02)
            f = min(f, y1 - .02)
            i = max(h - self.wall, .004)
            g = max((q + (h - q) * max((f - water) / max(y1 - water, .01), 0)) - self.wall, .003)
            mid = (q + h) / 2 + (h - q) * -.12
            return [(-q, water, z), (q, water, z), (mid, (water + y1) / 2, z), (h, y1, z), (i, y1, z), (min(g, i), f, z), (-min(g, i), f, z), (-i, y1, z), (-h, y1, z), (-mid, (water + y1) / 2, z)]
        k.loft([loop(t, 0)[::-1] for t in ts], below, angle=28)
        k.loft([loop(t, 1)[::-1] for t in ts], mat, angle=28)
        h, y1, y0, water, q, low = ring(0)                        # the transom
        if self.sole is not None:
            k.cut([(-q, water), (q, water), ((q + h) / 2 - (h - q) * .12, (water + y1) / 2), (h, y1), (-h, y1), (-(q + h) / 2 + (h - q) * .12, (water + y1) / 2)], self.wall, (0, 0, self.z(0) + self.wall / 2), mat, bevel=0)
        if stripe:
            for s in (-1, 1):
                pts = [(s * (self.half(t) * (1 - self.flare * (.4 + .9 * t) * .22) + .006), self.top(t) * .80, self.z(t)) for t in ts]
                k.tube(pts, .030 * max(self.free, .5), stripe, 4, flat=.25)
        if rail:
            k.tube([(-self.half(t), self.top(t), self.z(t)) for t in ts] + [(self.half(t), self.top(t), self.z(t)) for t in ts[::-1]], .022, rail, 6, close=True)


def named(k, h, words, size, t, up, mat):
    """The name on both bows, letter by letter, so that it follows the hull. t = its middle, up = 0 at the water .. 1 at the rail."""
    def at(t):
        a, y1 = h.half(t), h.top(t)
        q = a * (1 - h.flare * (.4 + .9 * t))
        mid = (q + a) / 2 - (a - q) * .12
        return (q + (mid - q) * up * 2 if up < .5 else mid + (a - mid) * (up * 2 - 1)), up * y1, h.z(t), math.degrees(math.atan2(a - q, y1))
    step = size * .56 / h.l
    for s in (-1, 1):
        for i, ch in enumerate(words):
            if ch == " ":
                continue
            u = t + (i - (len(words) - 1) / 2) * step * -s
            x, y, z, lean = at(u)
            x2, _, z2, _ = at(u + .01)
            k.push((s * x, y, z), (0, s * (90 - math.degrees(math.atan2(x - x2, z2 - z))), 0))
            k.push((0, 0, .012), (lean, 0, 0))
            k.text(ch, size, (0, 0, 0), mat, font=HEAVY, depth=0, res=1)
            k.pop()
            k.pop()


def outboard(k, y, z, s=1.0, c=BLACK, name="TIDEWELL 40", x=0.0, up=0):
    """On the transom at (x, y, z); hangs behind it. up: degrees tilted out of the water."""
    k.push((x, y, z), (up, 0, 0), s)
    k.box((.16, .14, .10), (0, -.02, -.02), STEEL, bevel=.01)
    k.soft((.30, .36, .46), (0, .25, -.20), c, puff=.22, round_=.45, n=7)
    k.box((.31, .025, .47), (0, .12, -.20), c.shade(1.8) if c is BLACK else WHITE, bevel=.004)
    for q in (-1, 1):
        k.text(name, .046, (q * .1665, .26, -.20), WHITE, (0, q * 90, 0), font=HEAVY, depth=0, fine=1, res=1)
    k.box((.11, .62, .20), (0, -.22, -.22), c, bevel=.025)
    k.box((.20, .018, .36), (0, -.42, -.27), c, bevel=.004)
    k.lathe([(0, -.20), (.028, -.17), (.050, -.05), (.050, .06), (.030, .14), (0, .16)], (0, -.56, -.27), c, (90, 0, 0), sides=12)
    k.cut([(-.10, 0), (.06, 0), (.0, -.17), (-.06, -.17)], .014, (0, -.60, -.26), c, (0, 90, 0), bevel=.002)
    for i in range(3):
        k.push((0, -.56, -.44), (0, 0, i * 120))
        k.box((.075, .115, .010), (0, .085, 0), STEEL, (0, 28, 0), bevel=.003)
        k.pop()
    rod(k, (0, .14, .02), (0, .24, .42), .016, c, 8)
    k.pop()


def cleat(k, x, y, z, turn=0, s=1.0, fine=1):
    k.push((x, y, z), (0, turn, 0), s)
    k.tube([(0, .040, -.085), (0, .034, -.03), (0, .034, .03), (0, .040, .085)], [.006, .011, .011, .006], CHROME, 6, fine=fine)
    for q in (-1, 1):
        k.cyl(.009, .034, (0, .017, q * .028), CHROME, sides=6, bevel=0, fine=fine)
    k.pop()


def ring_buoy(k, x, y, z, turn=(0, 0, 0), r=.28, name="ADA MARIE", c=None):
    k.push((x, y, z), turn)
    n = 20 if k.lod == 0 else 12
    k.tube([(math.cos(TAU * i / n) * r, math.sin(TAU * i / n) * r, 0) for i in range(n)], .055, c or ORANGE, 8, close=True)
    for i in range(4):
        a = TAU * (i + .5) / 4
        k.push((math.cos(a) * r, math.sin(a) * r, 0), (0, 0, math.degrees(a)))
        k.cyl(.058, .055, (0, 0, 0), WHITE, sides=8, bevel=0)
        k.pop()
    k.tube([(math.cos(TAU * i / 24) * (r + .061 + .016 * (i % 6 != 3)), math.sin(TAU * i / 24) * (r + .061 + .016 * (i % 6 != 3)), 0) for i in range(24)], .006, FABRIC.of("e8e4d8"), 4, close=True, fine=1)
    k.text(name, .036, (0, r, .057), BLACK, font=HEAVY, depth=0, fine=1, res=1, width=.20)
    k.pop()


def fender(k, x, y, z, c="e8e8e4"):
    k.lathe([(0, -.26), (.05, -.25), (.075, -.20), (.075, .16), (.05, .21), (.018, .23), (.018, .27), (0, .27)], (x, y, z), PLASTIC.of(c), sides=12)
    rod(k, (x, y + .26, z), (x * .97, y + .60, z), .006, FABRIC.of("e8e4d8"), 5, fine=1)


def windows(k, pts, y0, y1, mat=DARK, out=.004):
    """Panes along a line of [x, z] corners, seen from outside to the right of the way one walks."""
    for (x0, z0), (x1, z1) in zip(pts, pts[1:]):
        l = math.hypot(x1 - x0, z1 - z0)
        a = math.degrees(math.atan2(-(z1 - z0), x1 - x0))
        k.push(((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2), (0, a, 0))
        k.box((l - .07, y1 - y0, .012), (0, 0, out), mat, bevel=.004)
        k.pop()


def antenna(k, x, y, z, h=1.6):
    rod(k, (x, y, z), (x, y + h, z - h * .08), .007, WHITE, 5)
    k.cyl(.018, .10, (x, y + .05, z), CHROME, sides=8, fine=1)


def radar(k, x, y, z):
    k.cyl(.10, .10, (x, y + .05, z), WHITE, sides=14)
    k.box((.95, .085, .10), (x, y + .15, z), WHITE, (0, 24, 0), bevel=.02)


@boat("skiff", 3)
def skiff(k, n):
    """A workboat with an outboard, one with oars, one that lives on the beach."""
    c = (PAINT.of("d8d4c4"), PAINT.of("3a6a6a"), OLD)[n]
    h = Hull(4.2, 1.6, .46, .16, sole=.03, stern=.88, wall=.035)
    h.build(k, c, (PAINT.of("7a2a22"), PAINT.of("7a2a22"), OLD.shade(.8))[n], rail=TEAK if n < 2 else OLD.shade(.7))
    for i, t in enumerate((.10, .42, .72)):
        k.box((h.half(t) * 2 - .10, .030, .26), (0, .30, h.z(t)), TEAK if n < 2 else OLD, bevel=.004)
    for i in range(7):
        t = .08 + i * .12
        for s in (-1, 1):
            k.box((.025, .26, .030), (s * (h.half(t) * .90 - .06), .19, h.z(t)), TEAK if n < 2 else OLD, (0, 0, s * -13), bevel=.003, fine=1)
    if n == 0:
        outboard(k, .50, -2.13, .95, BLACK, "TIDEWELL 20")
        k.box((.26, .20, .36), (.36, .14, -1.60), RED, bevel=.03)
        k.tube([(.30, .22, -1.70), (.20, .20, -1.95), (.05, .55, -2.12)], .010, RUBBER, 6, fine=1)
        k.lathe([(0, 0), (.15, 0), (.17, .34), (.16, .34), (.14, .02), (0, .02)], (-.30, .04, -.50), WHITE, sides=16)
    elif n == 1:
        for s in (-1, 1):
            rod(k, (s * .30, .36, -1.4), (s * .42, .40, .75), .020, RAW.of("c8a068"), 8)
            k.box((.14, .012, .52), (s * .44, .405, .98), RAW.of("c8a068"), (0, s * 3, 0), bevel=.003)
            k.tube([(s * .79, .47, -.15), (s * .79, .56, -.15), (s * .84, .60, -.15)], .010, BRASS, 6)
        k.tube([(math.cos(i * .7) * (.16 - i * .003), .06 + i * .004, 1.05 + math.sin(i * .7) * (.16 - i * .003)) for i in range(28)], .011, FABRIC.of("c8b480"), 5)
    else:
        k.sheet(1.0, 1.3, lambda u, v: .07 + .03 * math.sin(u * 4) * math.sin(v * 5), (0, 0, -.9), Mat("chrome", "4a5a50"), nx=8, nz=8, fine=1, both=False)
        for i in range(12):
            k.tube([(k.r.uniform(-.5, .5), .10, -1.4 + i * .07), (k.r.uniform(-.5, .5), .34 + k.r.uniform(0, .18), -1.4 + i * .07)], [.006, .001], PAINT.of("5a7a34"), 4, fine=0 if i % 2 else 1)
        k.cut([(-.18, -.10), (-.05, .04), (.10, .08), (.20, -.02), (.06, -.12)], .004, (.62, .20, .3), HOLE, (0, 78, 0), bevel=0)
    k.tube([(0, .60, 2.02), (0, .52, 2.10), (.03, .20, 2.16)], .012, FABRIC.of("c8b480"), 5, fine=1)


@boat("boat_fishing", 2)
def boat_fishing(k, n):
    """Aluminum, eighteen feet, smells of herring."""
    m = Mat("steel", "a8b0b4")
    c = PAINT.of(("2a5a7a", "7a2420")[n])
    h = Hull(5.6, 2.1, .62, .24, sole=.12, stern=.92, wall=.06)
    h.build(k, m, m.shade(.8), stripe=c, rail=m.shade(1.1))
    k.box((1.25, .55, .55), (0, .42, h.z(.55)), m, bevel=.02)                 # console, windshield
    k.push((0, .98, h.z(.55) + .20), (-24, 0, 0))
    k.box((1.35, .52, .012), (0, .06, 0), GLASS, bevel=0)
    k.box((1.38, .03, .03), (0, .33, 0), m, bevel=.004)
    k.pop()
    k.box((.50, .04, .28), (.28, .72, h.z(.55) - .22), BLACK, (18, 0, 0), bevel=.008)
    k.tube([(.28 + math.cos(TAU * i / 16) * .17, .74 + math.sin(TAU * i / 16) * .16, h.z(.55) - .38 + math.sin(TAU * i / 16) * .06) for i in range(16)], .013, BLACK, 6, close=True)
    k.box((.17, .13, .03), (-.02, .80, h.z(.55) - .26), BLACK, (16, 0, 0), bevel=.006)
    k.box((.14, .10, .002), (-.02, .803, h.z(.55) - .277), glow("2a80c0", 1.4), (16, 180, 0), bevel=0)
    for s in (-1, 1):
        k.box((.42, .10, .42), (s * .36, .55, h.z(.34)), Mat("vinyl", "3a4a56"), bevel=.03)
        k.box((.42, .42, .09), (s * .36, .80, h.z(.34) - .20), Mat("vinyl", "3a4a56"), (-8, 0, 0), bevel=.03)
        k.cyl(.035, .40, (s * .36, .32, h.z(.34)), STEEL, sides=10)
        for q in range(2):                                    # rods in their holders
            z = h.z(.16 + q * .07)
            k.cyl(.026, .20, (s * .95, .68, z), STEEL, (14, 0, s * -12), sides=8, fine=1)
            rod(k, (s * .95, .60, z), (s * (1.30 + q * .1), 2.45, z - .75), .009, BLACK, 5, r2=.002)
            k.cyl(.034, .05, (s * .985, .86, z - .06), RED if q else STEEL, (0, 0, 90), sides=10, fine=1)
        cleat(k, s * .98, .64, h.z(.10))
        cleat(k, s * .55, .80, h.z(.86))
    outboard(k, .70, -2.84, 1.25, (WHITE, BLACK)[n], "TIDEWELL 90")
    k.box((.55, .34, .38), (0, .30, h.z(.16)), WHITE, bevel=.03)              # the cooler
    k.box((.57, .06, .40), (0, .49, h.z(.16)), RED if n else PLASTIC.of("2a5a9a"), bevel=.02)
    k.text(("REEL TROUBLE", "NET PROFIT")[n], .11, (1.045, .40, -1.2), c, (0, 92, 0), font=HEAVY, depth=0, fine=1, res=1)
    k.text("CA 40%d HW" % (18 + n * 7), .12, (.86, .52, 1.35), BLACK, (0, 72, 6), font=HEAVY, depth=0, fine=1, res=1)


@boat("cabin_cruiser", 2)
def cabin_cruiser(k, n):
    """Used eleven days a year."""
    c = PAINT.of(("1c3a6a", "7a1c2a")[n])
    h = Hull(8.6, 2.9, 1.05, .55, sheer=.40, sole=.45, stern=.90, wall=.12)
    h.build(k, HULL, PAINT.of("6a2420"), stripe=c, rail=CHROME)
    k.loft([[(-w, y0, z), (w, y0, z), (w * .82, y1, z), (-w * .82, y1, z)][::1] for z, w, y0, y1 in ((-.55, 1.18, 1.0, 1.72), (1.1, 1.05, 1.05, 1.78), (2.7, .62, 1.18, 1.45), (3.35, .25, 1.25, 1.32))], HULL)
    k.box((2.0, .010, .02), (0, 1.60, 1.12), HULL, bevel=0, fine=2)
    for s in (-1, 1):
        for i in range(3):
            k.push((s * (1.03 - i * .16), 1.38 - .02 * i, .10 + i * .85), (0, s * (90 - 9 - i * 5), s * 0))
            k.cut(k.rounded(.56 - i * .10, .24 - i * .03, .10), .03, (0, 0, .01), DARK, bevel=.004)
            k.pop()
    k.push((0, 2.08, .20), (-38, 0, 0))                       # the windshield
    k.box((1.95, .72, .014), (0, 0, 0), GLASS, bevel=0)
    for x in (-.97, 0, .97):
        k.box((.03, .74, .03), (x, 0, 0), CHROME, bevel=.004)
    k.box((1.97, .03, .03), (0, .37, 0), CHROME, bevel=.004)
    k.pop()
    for s in (-1, 1):
        k.add([(s * .97, 1.74, .42), (s * .97, 2.36, -.02), (s * .99, 2.30, -1.0), (s * 1.02, 1.74, -1.1)], [(0, 1, 2, 3), (3, 2, 1, 0)], GLASS)
        rod(k, (s * .99, 1.74, -1.05), (s * .97, 2.62, -1.0), .018, CHROME, 7)
        rod(k, (s * 1.0, 1.74, -2.4), (s * .97, 2.60, -2.35), .018, CHROME, 7)
        k.tube([(s * h.half(t) * .92, h.top(t) + .42 * min((t - .42) * 8, 1), h.z(t)) for t in (.44, .52, .66, .80, .92, .985)], .015, CHROME, 7)
        for t in (.56, .70, .84, .94):
            rod(k, (s * h.half(t) * .92, h.top(t), h.z(t)), (s * h.half(t) * .92, h.top(t) + .42, h.z(t)), .011, CHROME, 5, fine=1)
        for t in (.12, .45, .90):
            cleat(k, s * (h.half(t) - .07), h.top(t), h.z(t))
        for t in (.22, .50):
            fender(k, s * (h.half(t) + .085), .55, h.z(t), ("1c3a6a", "e8e8e4")[n])
    k.sheet(2.1, 2.7, lambda u, v: 2.66 - .10 * u * u + .015 * math.sin(v * 9), (0, 0, -1.75), FABRIC.of(("1c3a6a", "7a1c2a")[n]), nx=8, nz=6)          # the shade
    for s, z in ((-.5, -.75), (.5, -.75)):                    # seats, the bench
        k.box((.55, .14, .52), (s, .98, z), Mat("vinyl", "e8e2d4"), bevel=.04)
        k.box((.55, .55, .12), (s, 1.28, z - .24), Mat("vinyl", "e8e2d4"), (-8, 0, 0), bevel=.04)
        k.box((.40, .46, .40), (s, .68, z), HULL, bevel=.01)
    k.box((2.05, .16, .55), (0, .88, -3.45), Mat("vinyl", "e8e2d4"), bevel=.05)
    k.box((2.05, .45, .12), (0, 1.12, -3.75), Mat("vinyl", "e8e2d4"), (-8, 0, 0), bevel=.05)
    k.box((2.05, .36, .55), (0, .63, -3.45), HULL, bevel=.01)
    k.box((1.9, .05, .60), (0, .16, -4.55), TEAK, bevel=.02)                  # a platform to fall off
    for i in range(6):
        k.box((1.88, .006, .006), (0, .187, -4.78 + i * .09), BLACK, bevel=0, fine=2)
    k.box((.60, .05, .34), (.48, 1.62, -.02), BLACK, (25, 0, 0), bevel=.01)
    k.tube([(.48 + math.cos(TAU * i / 18) * .19, 1.55 + math.sin(TAU * i / 18) * .17, -.28 + math.sin(TAU * i / 18) * .08) for i in range(18)], .014, CHROME, 6, close=True)
    antenna(k, -.9, 2.30, -.9, 2.2)
    rod(k, (.95, 1.05, -4.18), (.95, 1.85, -4.45), .012, TEAK, 6)
    k.sheet(.03, .42, lambda u, v: 0, (.95, 1.66, -4.62), PAINT.of("1c4a3a"), (0, 0, 90), nx=1, nz=2, fine=1)
    k.push((0, .72, h.z(0) - .012), (0, 180, 0))
    k.text(("SECOND MORTGAGE", "KNOT WORKING")[n], .17, (0, .05, 0), c, font=HEAVY, depth=0, width=1.9, res=2)
    k.text("PORT HALLOWAY", .085, (0, -.12, 0), c, font=SANS, depth=0, fine=1, res=1)
    k.pop()
    for i, (cc, x) in enumerate((("e82a1c", -.10), ("1ca84a", .10))):
        k.box((.08, .05, .10), (x * -1, h.top(.97) + .04, h.z(.97)), glow(cc, 2.4), bevel=.01)


@boat("crab_boat", 2)
def crab_boat(k, n):
    """Steel, tired, licensed for more pots than it can carry."""
    c = PAINT.of(("2a5a4a", "1c3a5a")[n])
    h = Hull(13.0, 4.4, 1.35, 1.1, sheer=.85, sole=.62, stern=.90, wall=.10, full=2.0)
    h.build(k, c, PAINT.of("6a2a22"), stripe=WHITE, rail=BLACK, n=18)
    w = 1.18
    z0, z1 = .9, 3.1                                         # the wheelhouse, forward
    k.box((w * 2, 2.55, z1 - z0), (0, 1.90, (z0 + z1) / 2), WHITE, bevel=.03)
    k.box((w * 2 + .30, .10, z1 - z0 + .55), (0, 3.22, (z0 + z1) / 2 + .05), WHITE, bevel=.02)
    k.box((w * 2 + .32, .05, z1 - z0 + .57), (0, 3.14, (z0 + z1) / 2 + .05), c, bevel=.01)
    windows(k, [(w, z1), (.45, z1)][::-1], 2.35, 2.95)
    windows(k, [(.45, z1), (-.45, z1)][::-1], 2.35, 2.95)
    windows(k, [(-.45, z1), (-w, z1)][::-1], 2.35, 2.95)
    for s in (-1, 1):
        for i in range(2):
            k.box((.012, .60, .82), (s * (w + .004), 2.65, z0 + .60 + i * .98), DARK, bevel=.004)
        k.box((.02, .05, 2.1), (s * (w + .005), 2.0, (z0 + z1) / 2), c, bevel=0, fine=2)
        ring_buoy(k, s * (w + .05), 1.85, 1.6, (0, s * 90, 0), .27, ("ADA MARIE", "LATE START")[n])
    k.box((.75, 1.85, .03), (-.55, 1.60, z0 - .015), c, bevel=.01)            # the door aft
    k.box((.40, .45, .02), (-.55, 2.15, z0 - .032), DARK, bevel=.004)
    k.ball(.025, (-.25, 1.55, z0 - .05), CHROME, 8, fine=1)
    k.box((.50, .5, .02), (.65, 2.10, z0 - .012), DARK, bevel=.004)
    radar(k, 0, 3.27, 2.1)
    antenna(k, -1.1, 3.27, 1.8, 2.6)
    antenna(k, 1.1, 3.27, 1.8, 2.1)
    for x in (-.8, .8):
        k.box((.26, .18, .14), (x, 3.42, z0 - .05), BLACK, bevel=.02)
        k.box((.22, .14, .01), (x, 3.41, z0 - .125), glow("fff2d0", 4), bevel=0)
    k.cyl(.10, 1.5, (.95, 3.9, 1.6), CAST, sides=12)                          # the stack
    k.cyl(.11, .10, (.95, 4.62, 1.6), HOLE, sides=12, fine=1)
    k.tube([(0, .62, .60), (0, 4.9, .50)], .085, YELLOW, 9)                     # mast, boom, block
    k.tube([(0, 1.9, .5), (-.4, 4.6, -3.6)], .060, YELLOW, 9)
    rod(k, (0, 4.85, .5), (-.4, 4.55, -3.55), .010, STEEL, 4)
    rod(k, (-.4, 4.52, -3.55), (-.42, 2.55, -3.6), .010, STEEL, 4)
    k.box((.14, .22, .09), (-.42, 2.50, -3.6), YELLOW, bevel=.02)
    k.tube([(-.42, 2.40, -3.6), (-.42, 2.28, -3.6), (-.36, 2.22, -3.6), (-.30, 2.30, -3.6)], .016, STEEL, 6)
    r = k.r
    def pot(x, y, z, t):                                      # a crab pot, 36 inches square
        k.push((x, y, z), (0, t, 0))
        for yy in (0, .32):
            k.tube([(-.45, yy, -.45), (.45, yy, -.45), (.45, yy, .45), (-.45, yy, .45)], .015, RUST.of("5a3a2a"), 5, close=True)
        for a in (-.45, .45):
            for b in (-.45, .45):
                rod(k, (a, 0, b), (a, .32, b), .013, RUST.of("5a3a2a"), 5)
        for i in range(1, 6):
            q = -.45 + i * .15
            for s in (-1, 1):
                rod(k, (q, 0, s * .45), (q, .32, s * .45), .004, PLASTIC.of("d8a020"), 3, fine=1)
                rod(k, (s * .45, 0, q), (s * .45, .32, q), .004, PLASTIC.of("d8a020"), 3, fine=1)
            rod(k, (q, .32, -.45), (q, .32, .45), .004, PLASTIC.of("d8a020"), 3, fine=1)
            rod(k, (-.45, .32, q), (.45, .32, q), .004, PLASTIC.of("d8a020"), 3, fine=1)
        k.pop()
    for i in range(3):
        for j in range(3):
            for q in range(3 if j < 2 else 2):
                if (i, j, q) not in ((0, 0, 2), (2, 1, 2)):
                    pot(-1.15 + i * 1.02, .64 + q * .35, -5.2 + j * 1.05, r.uniform(-4, 4))
    for i in range(7):                                        # floats
        a = i * 1.1
        k.lathe([(0, -.14), (.06, -.12), (.075, 0), (.06, .12), (0, .14)], (1.1 + math.cos(a) * .25, .75 + (i % 3) * .10, -.8 + math.sin(a) * .35), PLASTIC.of(("e8581c", "e8e4d8")[i % 2]), (70, i * 50, 0), sides=9)
    k.cyl(.26, .55, (-1.0, 1.05, -.5), STEEL, (0, 0, 90), sides=16)            # the hauler
    k.cyl(.36, .05, (-1.28, 1.05, -.5), YELLOW, (0, 0, 90), sides=18)
    k.cyl(.36, .05, (-.72, 1.05, -.5), YELLOW, (0, 0, 90), sides=18)
    k.box((.5, .40, .4), (-1.0, .82, -.5), CAST, bevel=.02)
    for s in (-1, 1):
        for t in (.06, .28, .50):
            k.push((s * (h.half(t) + .12), .55, h.z(t)), (0, 0, 0))
            tire(k, (0, 0, 0), (0, 0, 90), .34, .20)
            k.pop()
            rod(k, (s * (h.half(t) + .10), .86, h.z(t)), (s * (h.half(t) - .02), h.top(t), h.z(t)), .012, FABRIC.of("c8b480"), 5, fine=1)
    named(k, h, ("ADA MARIE", "LATE START")[n], .27, .80, .60, WHITE)
    k.cyl(.12, .34, (0, h.top(.93) + .10, h.z(.90)), STEEL, (0, 0, 90), sides=12)
    k.tube([(0, h.top(.93) + .16, h.z(.90)), (0, h.top(.98) + .08, h.z(.98)), (.02, h.top(1) - .35, h.z(1) + .10)], .018, CAST, 5)


@boat("sailboat", 2)
def sailboat(k, n):
    """Sails furled. They are always furled."""
    c = PAINT.of(("1c2a4a", "e6e6e0")[n])
    h = Hull(8.4, 2.7, .85, .45, sheer=.30, stern=.62, wall=.06, full=2.0)
    h.build(k, c, PAINT.of("2a5a6a"), stripe=PAINT.of("b8862a"), rail=TEAK)
    k.box((.10, 1.05, 1.5), (0, -.85, -.1), PAINT.of("2a5a6a"), bevel=.03)    # keel, rudder
    k.box((.06, .95, .42), (0, -.35, -4.1), PAINT.of("2a5a6a"), bevel=.02)
    k.loft([[(-w, y0, z), (w, y0, z), (w * .80, y1, z), (-w * .80, y1, z)] for z, w, y0, y1 in ((-1.0, .92, .80, 1.38), (.9, .84, .84, 1.36), (2.1, .45, .92, 1.10))], HULL)
    for s in (-1, 1):
        for i in range(3):
            k.push((s * (.86 - i * .055), 1.12, -.45 + i * .55), (0, s * 87, 0))
            k.cut(k.rounded(.36, .15, .07), .02, (0, 0, .01), DARK, bevel=.003)
            k.pop()
        rod(k, (s * h.half(.45) * .97, h.top(.45), h.z(.52)), (0, 10.6, .75), .006, STEEL, 4)
        k.tube([(s * h.half(t) * .93, h.top(t) + .58, h.z(t)) for t in (.03, .22, .42, .62, .80, .95)], .006, STEEL, 4)
        for t in (.03, .22, .42, .62, .80, .95):
            rod(k, (s * h.half(t) * .93, h.top(t), h.z(t)), (s * h.half(t) * .93, h.top(t) + .60, h.z(t)), .010, CHROME, 5)
        cleat(k, s * (h.half(.08) - .08), h.top(.08), h.z(.08))
        k.cyl(.075, .13, (s * .98, h.top(.2) + .06, h.z(.24)), CHROME, sides=14, fine=1)
        fender(k, s * (h.half(.38) + .085), .45, h.z(.38))
        k.box((.42, .06, 1.75), (s * .62, .90, -2.45), TEAK, bevel=.01)
    k.box((.82, .02, 1.75), (0, .835, -2.45), HOLE, bevel=0)
    k.box((.62, .42, .03), (0, 1.12, -1.02), TEAK, bevel=.008)
    rod(k, (0, 1.36, .75), (0, 10.8, .75), .060, STEEL.shade(1.1), 10)
    rod(k, (0, 2.15, .72), (0, 2.05, -2.75), .045, STEEL.shade(1.1), 9)
    rod(k, (-1.05, 6.6, .75), (1.05, 6.6, .75), .020, STEEL, 6)
    k.tube([(0, 2.32, .55), (0, 2.36, -.3), (0, 2.30, -1.4), (0, 2.19, -2.65)], [.15, .17, .13, .07], FABRIC.of(("1c3a6a", "7a2a28")[n]), 9)          # the main in its cover
    for i in range(6):
        z = .3 - i * .5
        k.tube([(math.cos(a) * (.18 - i * .014), 2.34 - i * .025 + math.sin(a) * (.18 - i * .014), z) for a in [TAU * j / 8 for j in range(8)]], .006, WHITE, 4, close=True, fine=1)
    rod(k, (0, h.top(.98), h.z(.985)), (0, 10.5, .80), .030, WHITE, 7)        # the jib round its stay
    rod(k, (0, h.top(0), h.z(.0)), (0, 10.7, .72), .005, STEEL, 4)
    rod(k, (0, .98, -3.9), (0, 1.05, -2.8), .022, TEAK, 7)
    k.push((0, .62, h.z(0) - .012), (0, 180, 0))
    k.text(("MOSS", "SLOW ANSWER")[n], .16, (0, 0, 0), WHITE if n == 0 else BLACK, font=HEAVY, depth=0, res=2, width=1.2 if n else None)
    k.pop()


@boat("kayak", 3)
def kayak(k, n):
    """On the ground, y = 0 under it: these mostly are."""
    c = PLASTIC.of(("e8581c", "2a7a9a", "7aa02c")[n])
    m = (18, 10, 7)[k.lod]
    rings = []
    for i in range(m + 1):
        t = i / m * 2 - 1
        w = .31 * max(1 - abs(t) ** 2.2, .02)
        up = .10 * abs(t) ** 4
        s = (12, 8, 6)[k.lod]
        rings.append([(math.cos(TAU * j / s) * w, .17 + up + math.sin(TAU * j / s) * (.165 if math.sin(TAU * j / s) < 0 else .125) * max(1 - abs(t) ** 4, .12), t * 1.9) for j in range(s)][::-1])
    k.loft(rings, c, angle=50)
    o = [(math.cos(a) * .215, .302 + .015 * abs(math.cos(a)), -.15 + math.sin(a) * .43) for a in [TAU * i / 20 for i in range(20)]]
    k.tube(o, .022, BLACK, 7, close=True)
    k.cut([(x, z) for x, _, z in o], .004, (0, .300, 0), HOLE, (90, 0, 0), bevel=0)
    k.box((.30, .26, .05), (0, .36, -.44), BLACK, (-15, 0, 0), bevel=.02)
    for z in (1.05, -1.15):
        k.cut(k.rounded(.27, .36, .10), .020, (0, .298, z), BLACK, (-90, 0, 0), bevel=.005)
    for z in (.62, .76):
        k.tube([(-.24, .27, z), (0, .302, z + .06), (.24, .27, z)], .005, BLACK, 4, fine=1)
    for z in (-1.86, 1.86):
        k.tube([(0, .30, z), (0, .37, z), (0, .30, z * .97)], .010, BLACK, 5, fine=1)
    k.push((.10, .335, .30), (0, 9, 0))
    rod(k, (0, 0, -1.05), (0, 0, 1.05), .015, BLACK, 7)
    for s in (-1, 1):
        k.box((.17, .012, .44), (0, 0, s * 1.05), YELLOW, (0, 0, s * 28), bevel=.004)
    k.pop()


@boat("jet_ski", 2)
def jet_ski(k, n):
    """Three minutes of fun, four hours of a neighbor's silence."""
    c = PLASTIC.of(("e02a2a", "1c1c20")[n])
    h = Hull(3.0, 1.12, .34, .20, sheer=.5, stern=.80, wall=.04, full=2.2)
    h.build(k, WHITE if n == 0 else PLASTIC.of("7ad02a"), WHITE, rail=BLACK)
    k.loft([[(-w, .30, z), (w, .30, z), (w * .72, y, z), (-w * .72, y, z)] for z, w, y in ((-1.35, .26, .52), (-.4, .24, .68), (.10, .30, .74), (.75, .33, .92), (1.25, .20, .62), (1.42, .06, .42))], c)
    k.loft([[(-w, y - .13, z), (w, y - .13, z), (w * .75, y, z), (-w * .75, y, z)] for z, w, y in ((-1.32, .19, .74), (-.75, .21, .76), (-.68, .21, .84), (.05, .16, .88), (.20, .10, .86))], BLACK)
    k.tube([(-.40, 1.10, .22), (-.15, 1.06, .34), (.15, 1.06, .34), (.40, 1.10, .22)], .018, BLACK, 7)
    k.box((.22, .10, .16), (0, 1.02, .40), c, bevel=.03)
    for s in (-1, 1):
        k.box((.13, .12, .03), (s * .40, 1.02, .66), BLACK, (0, s * 15, 0), bevel=.02)
        k.text(("SKUA 900", "SKUA 1100")[n], .11, (s * .335, .62, .55), WHITE, (0, s * 84, 0), font=HEAVY, depth=0, fine=1, res=1)
        k.box((.17, .012, 1.3), (s * .38, .355, -.55), RUBBER, bevel=.003)
    k.cyl(.075, .12, (0, .02, -1.55), CAST, (90, 0, 0), sides=12)


@boat("inflatable", 2)
def inflatable(k, n):
    """A tender, and the one the Harbor Patrol has."""
    c = Mat("rubber", ("8a8e90", "e8661c")[n])
    l, w, r = ((3.2, .62, .21), (5.4, .92, .27))[n]
    for s in (-1, 1):
        k.tube([(s * w, .20, -l / 2 - .10), (s * w, .20, -l / 2 + .05), (s * w, .20, l * .18), (s * w * .86, .27, l * .34), (s * w * .45, .36, l * .46), (0, .40, l * .50)], [r * .45, r, r, r, r, r], c, 12)
        k.tube([(s * (w + r), .20, -l / 2 + .2), (s * (w + r), .20, l * .17), (s * (w * .86 + r * .9), .27, l * .36)], .022, BLACK, 5)
        for i in range(4):
            z = -l * .35 + i * l * .16
            k.tube([(s * (w + r * .7), .20 + r * .7, z), (s * (w + r * .8), .20 + r * .85, z + .10), (s * (w + r * .7), .20 + r * .7, z + .2)], .008, BLACK, 4, fine=1)
        k.text(("TENDER TO: SECOND MORTGAGE", "HARBOR PATROL")[n], (.075, .20)[n], (s * (w + r + .004), .24, -.3), BLACK if n == 0 else WHITE, (0, s * 90, 0), font=HEAVY, depth=0, fine=1, res=1)
    k.box((w * 2, .05, l * .84), (0, .08, -l * .06), Mat("paint", "5a5e60"), bevel=.01)
    k.box((w * 2, .46, .06), (0, .30, -l / 2 + .10), WOOD.of("6a4428") if n == 0 else CAST, bevel=.008)
    if n == 0:
        k.box((w * 2, .03, .24), (0, .36, -.1), WOOD.of("a87a48"), bevel=.004)
        outboard(k, .50, -l / 2 + .06, .72, WHITE, "TIDEWELL 6")
    else:
        k.box((.62, .85, .50), (0, .52, -.1), WHITE, bevel=.04)
        k.push((0, 1.12, .06), (-20, 0, 0))
        k.box((.60, .36, .012), (0, 0, 0), GLASS, bevel=0)
        k.pop()
        k.tube([(math.cos(TAU * i / 14) * .15, .92 + math.sin(TAU * i / 14) * .14, -.42) for i in range(14)], .012, BLACK, 6, close=True)
        for s in (0, 1):
            k.box((.46, .55, .40), (0, .36, -.85 - s * .75), BLACK, bevel=.04)
            k.box((.42, .30, .08), (0, .76, -1.02 - s * .75), BLACK, bevel=.03)
        for s in (-1, 1):
            rod(k, (s * .62, .1, -2.0), (s * .55, 1.95, -2.1), .024, STEEL, 8)
            outboard(k, .62, -l / 2 + .05, 1.15, BLACK, "TIDEWELL 115", s * .38)
        rod(k, (-.56, 1.95, -2.1), (.56, 1.95, -2.1), .024, STEEL, 8)
        for s in (-1, 1):
            k.box((.26, .10, .16), (s * .24, 2.02, -2.1), glow(("3050ff", "ff3020")[s > 0], 3), bevel=.02)
        antenna(k, .5, 1.95, -2.1, 1.4)


@boat("tugboat", 1)
def tugboat(k, n):
    """Small, round, stronger than anything else in the harbor."""
    c = PAINT.of("1c1e22")
    h = Hull(15.0, 5.6, 1.5, 1.5, sheer=.75, sole=1.05, stern=.80, wall=.12, full=2.6)
    h.build(k, c, PAINT.of("7a2a22"), stripe=PAINT.of("d8a020"), rail=RUBBER, n=18)
    red, cream = PAINT.of("a8321f"), PAINT.of("e4d8b8")
    k.box((3.3, 1.75, 5.6), (0, 1.95, 1.0), cream, bevel=.10)                 # the house
    k.box((3.6, .12, 6.0), (0, 2.88, 1.0), red, bevel=.03)
    k.box((2.5, 1.75, 2.4), (0, 3.80, 2.2), cream, bevel=.08)                 # the wheelhouse on top
    k.box((2.95, .14, 2.9), (0, 4.74, 2.25), red, bevel=.03)
    for i in range(3):
        k.box((.68, .72, .02), (-.78 + i * .78, 4.10, 3.405), DARK, bevel=.006)
        for s in (-1, 1):
            if i < 2:
                k.box((.02, .72, .78), (s * 1.255, 4.10, 1.65 + i * 1.05), DARK, bevel=.006)
            k.cyl(.19, .03, (s * 1.655, 2.15, -.9 + i * 1.7), BRASS, (0, 0, 90), sides=18)
            k.cyl(.15, .04, (s * 1.656, 2.15, -.9 + i * 1.7), DARK, (0, 0, 90), sides=16, bevel=0)
    k.lathe([(.62, 0), (.58, 1.9), (.64, 1.95), (.64, 2.1), (.50, 2.1), (.48, 1.2), (0, 1.2)], (0, 2.9, -.55), red, sides=24)
    k.lathe([(.610, .90), (.600, 1.35)], (0, 2.9, -.55), cream, sides=24)
    k.lathe([(.590, 1.55), (.595, 1.93)], (0, 2.9, -.55), BLACK, sides=24)
    k.text("H", .36, (0, 4.03, .06), red, font=HEAVY, depth=.01, fine=1)
    rod(k, (0, 4.8, 1.6), (0, 7.4, 1.45), .05, cream, 8)
    rod(k, (-.8, 6.4, 1.5), (.8, 6.4, 1.5), .03, cream, 6)
    for i, cc in enumerate(("fff2d0", "ff3020", "fff2d0")):
        k.cyl(.07, .14, (0, 5.7 + i * .5, 1.62), glow(cc, 2.5), sides=8)
    radar(k, 0, 4.81, 2.8)
    k.box((.40, .34, .30), (.8, 4.98, 3.2), BLACK, bevel=.04)
    k.cyl(.15, .02, (.8, 4.98, 3.36), glow("fff6e0", 3), (90, 0, 0), sides=14, bevel=0)
    for s in (-1, 1):                                         # tires all round: nine a side
        for i in range(6):
            t = .05 + i * .135
            tire(k, (s * (h.half(t) + .13), .72, h.z(t)), (0, 0, 90), .42, .24)
        for i in range(5):
            rod(k, (s * 1.7, 2.95, -1.7 + i * 1.3), (s * 1.7, 3.65, -1.7 + i * 1.3), .018, cream, 5)
        rod(k, (s * 1.7, 3.65, -1.75), (s * 1.7, 3.65, 3.6), .020, cream, 6)
        ring_buoy(k, s * 1.71, 2.35, 3.0, (0, s * 90, 0), .30, "BERTHA H")
    named(k, h, "BERTHA H", .36, .80, .62, WHITE)
    beard = (.88, .93, .97, .99)                               # the beard on the bow
    k.tube([(-h.half(t) - .10, 1.75, h.z(t)) for t in beard] + [(0, 1.75, h.z(1) + .16)] + [(h.half(t) + .10, 1.75, h.z(t)) for t in beard[::-1]], [.16, .26, .30, .31, .32, .31, .30, .26, .16], RUBBER, 9)
    k.cyl(.32, 1.0, (0, 1.75, -3.4), STEEL, (0, 0, 90), sides=18)             # the winch and its hawser
    for s in (-1, 1):
        k.cyl(.55, .07, (s * .52, 1.75, -3.4), red, (0, 0, 90), sides=22)
        k.box((.12, .9, .7), (s * .66, 1.45, -3.4), CAST, bevel=.02)
        k.cyl(.12, .75, (s * .55, 1.42, -5.6), BLACK, sides=12)
    k.cyl(.12, 1.3, (0, 1.62, -5.6), BLACK, (0, 0, 90), sides=12)
    for i in range(8):
        k.tube([(-.42 + i * .12 + (.05 if j > 5 else 0), 1.75 + math.cos(TAU * j / 12) * .365, -3.4 + math.sin(TAU * j / 12) * .365) for j in range(12)], .045, FABRIC.of("d8c890"), 5, close=True, fine=0 if i % 2 else 1)
    k.box((.80, 1.55, .04), (.5, 1.85, -1.82), red, bevel=.02)
    k.box((.36, .36, .02), (.5, 2.25, -1.845), DARK, bevel=.005)


@boat("boat_wreck", 1)
def boat_wreck(k, n):
    """On the mud since the storm. y = 0 is the mud."""
    k.push((0, .30, 0), (0, 0, 19))
    c = PAINT.of("8a9a90")
    h = Hull(7.2, 2.5, .95, .45, sheer=.45, sole=.30, stern=.86, wall=.07)
    h.build(k, c, RUST.of("5a3a2c"), stripe=RUST, rail=OLD)
    k.box((1.7, 1.15, 1.6), (0, 1.30, .9), OLD, (0, 0, -3), bevel=.02)
    k.box((1.95, .08, 1.9), (.05, 1.92, .85), OLD.shade(.7), (0, 0, -9), bevel=.01)
    for s in (-1, 1):
        k.box((.02, .45, 1.0), (s * .86, 1.50, .9), HOLE, bevel=0)
        k.box((.04, .5, .05), (s * .86, 1.50, .95), OLD, (18, 0, 0), bevel=0, fine=1)
    k.box((1.2, .45, .02), (0, 1.52, 1.71), HOLE, bevel=0)
    for i in range(9):
        z = -2.9 + i * .33
        k.box((1.9, .03, .16), (k.r.uniform(-.1, .1), .33 + (i % 3 == 0) * .05, z), OLD.shade(k.r.uniform(.6, 1.0)), (0, k.r.uniform(-5, 5), k.r.uniform(-4, 4)), bevel=.003) if i != 4 else None
    k.cut([(-.55, -.18), (-.25, .16), (.1, .10), (.35, .22), (.6, -.05), (.2, -.22)], .02, (1.13, .42, -.9), HOLE, (0, 84, -4), bevel=0)
    for i in range(5):
        k.box((.03, .50, .05), (1.10, .42, -1.3 + i * .2), OLD.shade(.6), (0, 0, 8), bevel=0, fine=1)
    k.push((0, .72, h.z(0) - .012), (0, 180, 0))
    k.text("CAN'T COMPLAIN", .15, (0, 0, 0), BLACK.shade(2), font=HEAVY, depth=0, res=1, width=1.6, fine=1)
    k.pop()
    k.pop()
    for i in range(26):                                       # grass and weed round it
        a = TAU * i / 26
        x, z = math.cos(a) * 1.5 + .2, math.sin(a) * 3.8
        for j in range(2):
            k.tube([(x, 0, z), (x + k.r.uniform(-.1, .1), .22, z + k.r.uniform(-.1, .1)), (x + k.r.uniform(-.25, .25), k.r.uniform(.25, .5), z + k.r.uniform(-.25, .25))], [.012, .009, .001], PAINT.of(("5a7a34", "7a7a3c", "3a5a2c")[i % 3]), 3, fine=j)


# ------------------------------------------------------------------------------------------------------------- the marina
@prop("dock_box", 2)
def dock_box(k, n):
    """Fiberglass, locked, full of wet rope."""
    c = PLASTIC.of(("e6e6e0", "8a9aa0")[n])
    k.box((1.20, .52, .58), (0, .29, 0), c, bevel=.03, taper=(.05, .06))
    k.box((1.26, .06, .64), (0, .57, 0), c, (0, 0, 0), bevel=.02)
    k.cut([(-.32, 0), (.32, 0), (.29, .09), (-.29, .11)], 1.24, (0, .595, 0), c, (0, 90, 0), bevel=.02)
    for s in (-1, 1):
        k.box((.06, .10, .03), (s * .32, .55, .325), CHROME, bevel=.005)
    k.box((.05, .07, .03), (0, .49, .33), BRASS, bevel=.006)
    k.text(("SLIP 14", "SLIP 22")[n], .085, (0, .31, .322), PAINT.of("1c3a5a"), (3, 0, 0), font=HEAVY, depth=0, fine=1, res=1)
    k.tube([(.30 + math.cos(i * .42) * (.20 - i * .0017), .012 + .0017 * i, .55 + math.sin(i * .42) * (.20 - i * .0017)) for i in range(54)], .012, FABRIC.of(("d8d0b8", "2a5a8a")[n]), 5)


@prop("shore_power", 2)
def shore_power(k, n):
    """Power, water, and a light one can almost read by."""
    k.box((.26, .95, .24), (0, .475, 0), WHITE, bevel=.03)
    k.box((.30, .05, .28), (0, .025, 0), WHITE.shade(.8), bevel=.01)
    k.lathe([(.14, 0), (.15, .02), (.12, .10), (0, .12)], (0, 1.03, 0), WHITE, sides=18)
    k.lathe([(.115, 0), (.125, .08)], (0, .95, 0), glow("fff0d0", 2.6), sides=18)
    for s in (-1, 1):
        k.cyl(.045, .035, (s * .06, .72, .125), BLACK, (90, 0, 0), sides=14)
        k.box((.08, .05, .012), (s * .06, .60, .124), GLASS.of("6a7a80"), bevel=.004, fine=1)
        k.pane(.05, .025, (s * .06, .60, .1315), "meter_lcd", fine=1)
    k.tube([(.06, .72, .14), (.06, .70, .24), (.10, .35, .26), (.22, .04, .24), (.40, .02, .10)] + ([(.55, .02, .30), (.35, .02, .45)] if n else []), .017, YELLOW, 7)
    k.tube([(-.13, .40, 0), (-.18, .40, 0), (-.20, .36, 0)], .012, BRASS, 7)
    k.cyl(.022, .012, (-.165, .425, 0), RED, sides=10, fine=1)
    if n:
        k.tube([(-.21 + math.cos(i * .8) * .02, .33 - .0 * i, 0 + math.sin(i * .8) * .0) for i in range(2)] + [(-.24 + math.sin(i * .8) * .015, .34 + math.cos(i * .8) * .13, math.sin(i * .8) * .13) for i in range(26)], .011, PLASTIC.of("2a7a3a"), 5)
    k.text(("14", "22")[n], .07, (0, .85, .1235), PAINT.of("1c3a5a"), font=HEAVY, depth=0, fine=1, res=1)


@prop("fuel_dock", 1)
def fuel_dock(k, n):
    """Gas for boats: like gas, but more."""
    k.box((.70, 1.55, .50), (0, .80, 0), WHITE, bevel=.03)
    k.box((.74, .06, .54), (0, .03, 0), CONCRETE, bevel=.01)
    k.box((.72, .22, .52), (0, 1.62, 0), PAINT.of("1c4a7a"), bevel=.03)
    for s in (0, 180):
        k.push((0, 0, 0), (0, s, 0))
        k.text("FUEL", .14, (0, 1.62, .2625), WHITE, font=HEAVY, depth=0, res=2)
        k.pane(.44, .34, (0, 1.28, .2515), "pump", shine=.6)
        k.box((.60, .34, .004), (0, .55, .2505), PAINT.of("e8b020"), bevel=0)
        k.text("NO SMOKING.", .070, (0, .61, .2535), BLACK, font=HEAVY, depth=0, fine=1, res=1)
        k.text("NO WAKE. NO CREDIT.", .042, (0, .51, .2535), BLACK, font=HEAVY, depth=0, fine=1, res=1)
        k.pop()
    for s in (-1, 1):
        k.box((.07, .30, .12), (s * .385, 1.05, .05), BLACK, bevel=.02)
        k.box((.05, .05, .24), (s * .42, 1.13, .10), (RED, PAINT.of("2a7a3a"))[s > 0], (24, 0, 0), bevel=.015)
        rod(k, (s * .42, 1.08, .20), (s * .42, .98, .30), .012, CHROME, 7)
        k.tube([(s * .42, 1.10, -.02), (s * .46, .60, -.10), (s * .47, .22, .10), (s * .44, .30, .25), (s * .38, .55, .10)], .020, RUBBER, 7)
    ring_buoy(k, 0, .80, -.30, (0, 180, 0), .24, "NOT FUEL")
    k.box((.20, .30, .10), (.0, 1.78 + .10, 0), RED, bevel=.02)


@prop("piling", 3)
def piling(k, n):
    """One, three tied together, and one a gull has bought. y = 0 is the planks; they go down to the mud."""
    m = OLD.of("5a4a3a")
    def one(x, z, h, lean=0):
        k.push((x, 0, z), (0, 0, lean))
        k.lathe([(.17, -3.2), (.165, -1.0), (.155, h - .03), (.13, h), (0, h + .005)], (0, 0, 0), m, sides=14)
        k.lathe([(.1720, -3.2), (.1750, -2.0), (.168, -1.2), (.164, -1.05)], (0, 0, 0), Mat("concrete", "6a705c"), sides=14)       # barnacles
        for i in range(12):
            a = k.r.uniform(0, TAU)
            k.ball(.022, (math.cos(a) * .172, k.r.uniform(-2.6, -1.1), math.sin(a) * .172), Mat("concrete", "b8b4a4"), 5, fine=1)
        k.pop()
    if n == 1:
        for i in range(3):
            a = TAU * i / 3
            one(math.cos(a) * .19, math.sin(a) * .19, 1.35 + i * .10)
        for y in (.70, .76, .82):
            k.tube([(math.cos(TAU * j / 18) * .365, y, math.sin(TAU * j / 18) * .365) for j in range(18)], .016, STEEL, 5, close=True)
        return
    one(0, 0, 1.15 if n == 0 else 1.35, 2 if n == 0 else 0)
    k.lathe([(.175, 0), (.10, .10), (0, .17)], (0, 1.14 if n == 0 else 1.34, 0), WHITE if n == 0 else CAST, sides=14)
    for i in range(3):
        k.tube([(math.cos(TAU * j / 12) * .178, .50 + i * .028 + j * .002, math.sin(TAU * j / 12) * .178) for j in range(12)], .014, FABRIC.of("c8b480"), 5, close=True)
    k.tube([(.17, .52, .05), (.28, .30, .10), (.40, .02, .20), (.62, .015, .25)], .014, FABRIC.of("c8b480"), 5)
    if n == 2:                                                # the owner
        w, g = PAINT.of("ecece6"), PAINT.of("8a9298")
        k.push((0, 1.50, 0), (0, 30, 0))
        k.soft((.15, .15, .33), (0, .13, -.02), w, (-18, 0, 0), puff=.5, round_=.7, n=7)
        k.soft((.165, .09, .34), (0, .165, -.07), g, (-14, 0, 0), puff=.4, round_=.7, n=6)
        k.tube([(0, .17, .10), (0, .27, .14)], [.052, .040], w, 9)
        k.ball(.052, (0, .30, .150), w, 12)
        k.tube([(0, .295, .19), (0, .290, .235), (0, .272, .252)], [.013, .010, .003], PLASTIC.of("e8b020"), 6)
        for s in (-1, 1):
            k.ball(.007, (s * .040, .312, .178), BLACK, 6)
            k.tube([(s * .035, .08, .0), (s * .035, .0, .01), (s * .035, .0, .05)], .006, PLASTIC.of("e8a07a"), 5)
        k.tube([(0, .14, -.18), (0, .13, -.30)], [.030, .008], BLACK, 6, flat=.4)
        k.pop()


@prop("boat_stand", 1)
def boat_stand(k, n):
    """Yard stands with a hull's worth of bottom paint on them."""
    for x in (-.55, .55):
        s = 1 if x > 0 else -1
        for i in range(3):
            a = TAU * i / 3 + (0 if s > 0 else math.pi)
            rod(k, (x + math.cos(a) * .26, .0, math.sin(a) * .26), (x, .62, 0), .016, YELLOW, 7)
        rod(k, (x, .50, 0), (x - s * .02, .95, 0), .020, STEEL, 9)
        k.push((x - s * .03, .97, 0), (0, 0, s * 28))
        k.box((.24, .04, .24), (0, 0, 0), RAW, bevel=.006)
        k.pop()
    rod(k, (-.30, .10, -.12), (.30, .10, -.12), .007, CAST, 5)


@prop("life_ring", 2)
def life_ring(k, n):
    """On a post, with a sign asking people not to take it."""
    k.box((.11, 1.75, .11), (0, .875, 0), CEDAR, bevel=.008)
    k.box((.72, .72, .03), (0, 1.32, .07), RED if n == 0 else WHITE, bevel=.01)
    ring_buoy(k, 0, 1.30, .14, (0, 0, 0), .26, ("PT HALLOWAY", "TAKE A BATH")[n])
    k.box((.72, .17, .03), (0, 1.79, .07), WHITE, bevel=.01)
    k.text("FOR DROWNING ONLY", .048, (0, 1.79, .0865), RED, font=HEAVY, depth=0, res=1, width=.64)
    k.tube([(.10 + math.cos(i * .9) * .10, 1.02 + math.sin(i * .9) * .10, .10 + i * .0015) for i in range(22)], .009, PLASTIC.of("e8b020"), 5)


@prop("winch_drum", 1)
def winch_drum(k, n):
    """Net and all."""
    k.box((2.3, .12, 1.1), (0, .06, 0), CAST, bevel=.02)
    for s in (-1, 1):
        k.box((.10, 1.3, .60), (s * 1.02, .75, 0), YELLOW, bevel=.02)
        k.cyl(.72, .05, (s * .88, 1.05, 0), STEEL, (0, 0, 90), sides=26)
        for i in range(6):
            a = TAU * i / 6
            rod(k, (s * .92, 1.05, 0), (s * .92, 1.05 + math.sin(a) * .68, math.cos(a) * .68), .018, STEEL, 5, fine=1)
    k.cyl(.42, 1.72, (0, 1.05, 0), Mat("knit", "2a6a5a"), (0, 0, 90), sides=20)
    m = (20, 12, 7)[k.lod]
    for i in range(15):
        x = -.78 + i * .11
        k.tube([(x + .04 * math.sin(j * 1.3 + i), 1.05 + math.cos(TAU * j / m) * (.46 + .05 * math.sin(i * 2.1 + j)), math.sin(TAU * j / m) * (.46 + .05 * math.sin(i * 2.1 + j))) for j in range(m)], .052, Mat("knit", ("2a6a5a", "2a7a4a", "3a5a6a")[i % 3]), 5, close=True, fine=0 if i % 2 == 0 else 1)
    for i in range(9):
        a = i * .8
        k.lathe([(0, -.07), (.045, -.05), (.05, .05), (0, .07)], (-.7 + i * .17, 1.05 + math.cos(a) * .55, math.sin(a) * .55), ORANGE, (0, 0, 90), sides=8)
    k.box((.40, .40, .40), (1.28, 1.05, 0), CAST, bevel=.03)
    k.tube([(1.30, .85, .12), (1.35, .30, .25), (1.20, .14, .40)], .022, RUBBER, 6, fine=1)
