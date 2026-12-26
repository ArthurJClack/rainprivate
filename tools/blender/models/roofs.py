"""What stands on flat roofs: drawn by src/view/rooftops_view.gd up close, instead of the boxes of data/rooftops.json. What turns
(fans, the head of a turbine) and what shines (skylights) stays theirs, so it has to fit around it. y = 0 is the roof, +z the street."""
import math

from kit import CAST, CHROME, CONCRETE, FABRIC, PAINT, PLASTIC, RAW, RUBBER, RUST, STEEL, WOOD, ZINC, Mat
from . import model
from .fronts import pot
from .shops import BLACK
from .tools import BRASS, HEAVY, SANS, TAU

TAR = RUBBER.of("1c1c1d")
TIN = ZINC.of("8f9698")
COPPER = Mat("steel", "9a5a3a")
FOIL = Mat("steel", "c9ccce")


def curb(k, w, d, h=.30, c=None):
    """The box of flashing a machine stands on, tar around its foot."""
    k.box((w + .22, .018, d + .22), (0, .009, 0), TAR, bevel=.006)
    k.box((w + .02, h * .55, d + .02), (0, h * .275, 0), TAR, bevel=.012)
    k.box((w, h, d), (0, h / 2, 0), c or TIN, bevel=.006)
    k.box((w + .05, .02, d + .05), (0, h, 0), c or TIN, bevel=.003)
    for s in (-1, 1):
        for i in range(max(2, int(w / .35))):
            k.bolt((-w / 2 + .1 + i * (w - .2) / max(1, int(w / .35) - 1), h * .75, s * (d / 2 + .001)), .009, CHROME, (90 * s, 0, 0), fine=2)


def louver(k, w, h, at, turn=0.0, c=None, step=.045):
    """A grille of slats in a frame, its front to +z."""
    c = c or PAINT.of("565a58")
    k.push(at, (0, turn, 0))
    k.box((w, h, .004), (0, 0, .002), BLACK, bevel=0)
    for s in (-1, 1):
        k.box((.022, h, .02), (s * (w / 2 - .011), 0, .010), c, bevel=.002)
        k.box((w, .022, .02), (0, s * (h / 2 - .011), .010), c, bevel=.002)
    n = max(3, int(h / (step * (1, 1.6, 3)[k.lod])))
    for i in range(n):
        k.box((w - .04, h / n * .72, .0025), (0, -h / 2 + .02 + (i + .5) * (h - .04) / n, .011), c.shade(.92), (-38, 0, 0), bevel=0)
    k.pop()


def fins(k, w, h, at, turn=0.0, c=None):
    """A coil behind wire: thin upright fins and the hairpin ends of its copper."""
    k.push(at, (0, turn, 0))
    k.box((w, h, .006), (0, 0, .003), PAINT.of("2a2c2c"), bevel=0)
    n = int(w / (.022, .05, .16)[k.lod])
    for i in range(n):
        k.box((.0022 * (1, 2, 4)[k.lod], h, .010), (-w / 2 + (i + .5) * w / n, 0, .010), PAINT.of("70767a").shade(.85 + (i * 7 % 5) * .06), bevel=0)
    for i in range(int(h / .10)):
        k.tube([(-w / 2, -h / 2 + .05 + i * .10, .018), (w / 2, -h / 2 + .05 + i * .10, .018)], .0022, STEEL, 4, fine=1)
    for i in range(int(w / .10)):
        k.tube([(-w / 2 + .05 + i * .10, -h / 2, .020), (-w / 2 + .05 + i * .10, h / 2, .020)], .0022, STEEL, 4, fine=2)
    k.pop()


def guard(k, r, at, h=.07):
    """The basket over a fan. The blades under it are the game's own."""
    k.push(at)
    k.lathe([(r + .035, -.03), (r + .035, h * .5), (r + .012, h * .5), (r + .004, -.02)], (0, 0, 0), STEEL.of("6f7577"), sides=36)
    for q in range((6, 4, 2)[k.lod]):
        a = r * (q + 1) / (6, 4, 2)[k.lod]
        k.tube([(math.cos(i * TAU / 28) * a, h * (1 - .30 * (a / r) ** 3), math.sin(i * TAU / 28) * a) for i in range(28)], .0032, STEEL, 4, close=True)
    for q in range(8 if k.lod < 2 else 4):
        a = q * TAU / (8 if k.lod < 2 else 4)
        k.tube([(math.cos(a) * r * t, h * (1 - .30 * t ** 3), math.sin(a) * r * t) for t in (.08, .5, .8, 1.0)], .004, STEEL, 4)
    k.cyl(.05, .012, (0, h * .98, 0), STEEL, sides=16)
    k.pop()


def flex(k, a, b, r=.018, c=None, sag=.10):
    m = [(a[i] + b[i]) / 2 for i in range(3)]
    k.tube([a, (a[0], a[1] - sag * .4, a[2] + (b[2] - a[2]) * .2), (m[0], max(r, m[1] - sag), m[2]), (b[0], b[1] + .02, b[2] - (b[2] - a[2]) * .15), b], r, c or PLASTIC.of("4a4d50"), 8)


def label(k, at, words, turn=0.0, w=.16):
    k.push(at, (0, turn, 0))
    k.box((w, w * .62, .002), (0, 0, .001), PAINT.of("dcdcd4"), bevel=0, fine=1)
    k.box((w, w * .16, .0024), (0, w * .23, .001), PAINT.of("b8862a"), bevel=0, fine=1)
    k.text(words, w * .10, (0, w * .23, .0026), BLACK, depth=.0006, fine=2)
    for i in range(4):
        k.box((w * (.8 - i % 2 * .2), .003, .0004), (-.01 * (i % 2), w * (.08 - i * .09), .0024), BLACK, bevel=0, fine=2)
    k.pop()


UNIT = {"unit_small": ((1.5, 1.25, 1.2), [(-.32, 1.302, 0, .372)], .6), "unit_mid": ((2.2, 1.45, 1.5), [(-.63, 1.502, 0, .40), (.32, 1.502, 0, .40)], .88),
        "unit_big": ((3.4, 1.9, 2.0), [(-1.22, 1.952, 0, .40), (-.27, 1.952, 0, .40)], 1.36)}


def packaged(k, n, of):
    (w, h, d), fans, px = UNIT[of]
    c = PAINT.of(["8d897b", "86898a", "a09f98", "7d8a86"][n + (0 if of == "unit_small" else 1 if of == "unit_mid" else 2)])
    curb(k, w + .04, d + .04)
    lo, hi = .32, h - .04
    mid, tall = (lo + hi) / 2, hi - lo
    k.box((w - .02, tall, d - .02), (0, mid, 0), c, bevel=.012)
    k.box((w + .03, .045, d + .03), (0, hi + .005, 0), c.shade(1.08), bevel=.010)
    for i in range(1, 4):                             # pressed ribs along the back
        k.box((.05, tall * .8, .012), (-w * .46 + i * w * .16, mid, -d / 2 + .006), c, bevel=.005, fine=1)
    # The coil: round the left end and a good part of the front.
    ch = tall * .74
    fins(k, w * .40, ch, (-w * .27, mid, d / 2 - .008))
    fins(k, d * .76, ch, (-w / 2 + .008, mid, 0), -90)
    fins(k, w * .40, ch, (-w * .27, mid, -d / 2 + .008), 180)
    # Panels that come off, their handles and screws.
    for x0, x1 in ((w * .02, w * .25), (w * .27, w * .485)):
        pw = x1 - x0
        x = (x0 + x1) / 2
        k.box((pw, tall * .90, .014), (x, mid, d / 2 - .002), c.shade(1.03), bevel=.004)
        for s in (-1, 1):
            for y in (-.40, 0, .40):
                k.bolt((x + s * (pw / 2 - .025), mid + y * tall, d / 2 + .006), .007, CHROME, (90, 0, 0), fine=1)
        k.box((.10, .035, .004), (x, mid + tall * .12, d / 2 + .006), BLACK, bevel=.001, fine=1)
        k.tube([(x - .045, mid + tall * .135, d / 2 + .006), (x - .045, mid + tall * .135, d / 2 + .022), (x + .045, mid + tall * .135, d / 2 + .022), (x + .045, mid + tall * .135, d / 2 + .006)], .005, CHROME, 6, fine=1)
    label(k, (w * .13, mid + tall * .30, d / 2 + .007), "GALE & SONS", w=.15)
    label(k, (w * .375, mid - tall * .25, d / 2 + .007), "DANGER", w=.11)
    k.text(["GALE", "TIDEWATER AIR", "GALE 200"][list(UNIT).index(of)], .07 + .02 * (of == "unit_big"), (-w * .26, hi - tall * .065, d / 2 - .009), PAINT.of("2f4a5a"), font=HEAVY, depth=.004, fine=1)
    # The switch, its conduit and the gas line on its blocks.
    k.box((.22, .34, .12), (px, mid - .05, d / 2 + .06), PAINT.of("7c8082"), bevel=.006)
    k.box((.20, .30, .006), (px, mid - .05, d / 2 + .122), PAINT.of("8a8e90"), bevel=.003)
    k.box((.025, .10, .03), (px + .122, mid + .02, d / 2 + .06), PAINT.of("a03028"), (18, 0, 0), bevel=.004)
    label(k, (px, mid - .02, d / 2 + .126), "OFF", w=.09)
    flex(k, (px - .05, mid - .22, d / 2 + .06), (px - .30, .05, d / 2 + .30), .014)
    y = PAINT.of("b89a2a")
    k.tube([(px, .12, d / 2 - .02), (px, .12, d / 2 + 1.05)], .021, y, 10)
    k.lathe([(.030, -.03), (.030, .03)], (px, .12, d / 2 + .16), y.shade(.9), (90, 0, 0), 10, fine=1)
    k.cyl(.02, .05, (px, .15, d / 2 + .30), BRASS, sides=10, fine=1)
    k.box((.09, .012, .02), (px + .02, .178, d / 2 + .30), PAINT.of("b03a2a"), bevel=.003, fine=1)
    k.tube([(px, .12, d / 2 + .40), (px, .03, d / 2 + .40)], .016, y, 8, fine=1)      # the drip leg
    for z in (.45, .95):
        k.box((.28, .085, .09), (px, .0425, d / 2 + z), RAW, bevel=.006)
        k.tube([(px - .03, .085, d / 2 + z), (px - .03, .13, d / 2 + z), (px, .146, d / 2 + z), (px + .03, .13, d / 2 + z), (px + .03, .085, d / 2 + z)], .004, STEEL, 5, fine=1)
    # Fresh air: a hood at the back with a bird screen under it.
    hw, hy = w * .30, mid + tall * .12
    z0 = -d / 2
    k.loft([[(w * .33 - hw / 2, hy + tall * .25, z0), (w * .33 - hw / 2, hy + tall * .20, z0 - .06), (w * .33 - hw / 2, hy - tall * .18, z0 - .40), (w * .33 - hw / 2, hy - tall * .22, z0 - .40), (w * .33 - hw / 2, hy - tall * .22, z0)],
            [(w * .33 + hw / 2, hy + tall * .25, z0), (w * .33 + hw / 2, hy + tall * .20, z0 - .06), (w * .33 + hw / 2, hy - tall * .18, z0 - .40), (w * .33 + hw / 2, hy - tall * .22, z0 - .40), (w * .33 + hw / 2, hy - tall * .22, z0)]][::-1], c.shade(1.02), angle=20)
    # A drain with a trap, and rust under it.
    k.tube([(-w * .10, .36, z0), (-w * .10, .36, z0 - .08), (-w * .10, .24, z0 - .08), (-w * .10, .24, z0 - .16), (-w * .10, .30, z0 - .16), (-w * .10, .30, z0 - .24), (-w * .10, .02, z0 - .24)], .013, COPPER, 8)
    for s in (-1, 1):                                 # eyes to lift it by
        k.tube([(s * (w / 2 - .06), hi + .02, d / 2 - .05), (s * (w / 2 - .06), hi + .06, d / 2 - .05), (s * (w / 2 - .06), hi + .06, d / 2 - .11), (s * (w / 2 - .06), hi + .02, d / 2 - .11)], .006, STEEL, 6, fine=1)
    for x, y, z, r in fans:
        k.box((r * 2.2, .05, r * 2.2), (x, y - .05, z), c.shade(1.05), bevel=.012)
        guard(k, r, (x, y + .012, z))
        k.cyl(.075, .10, (x, y - .015, z), CAST, sides=16)
    if of == "unit_big":                              # ducts back into the roof, wrapped, with straps and an elbow
        k.box((.80, .55, 2.0), (1.2, .75, z0 - 1.0), FOIL, bevel=.02)
        for z in (.05, .60, 1.15, 1.70):
            k.box((.86, .61, .05), (1.2, .75, z0 - z), TIN, bevel=.004)
            for s in (-1, 1):
                k.bolt((1.2 + s * .38, 1.058, z0 - z), .010, CHROME, fine=1)
        k.loft([[(1.2 + s * .40, .75 - .275 + (0 if t < .5 else 0) , z0 - 2.0)] for s, t in ()] or
               [[(.80, .475, z0 - 1.99), (1.60, .475, z0 - 1.99), (1.60, 1.025, z0 - 1.99), (.80, 1.025, z0 - 1.99)],
                [(.80, .34, z0 - 2.10), (1.60, .34, z0 - 2.10), (1.60, .97, z0 - 2.42), (.80, .97, z0 - 2.42)],
                [(.80, .22, z0 - 2.02), (1.60, .22, z0 - 2.02), (1.60, .22, z0 - 2.62), (.80, .22, z0 - 2.62)]], FOIL, angle=30)
        k.push((1.2, 0, z0 - 2.32))
        curb(k, .92, .72, .22)
        k.pop()
        for z in (.40, 1.45):                         # what carries it
            for s in (-1, 1):
                k.box((.04, .47, .04), (1.2 + s * .43, .235, z0 - z), TIN, bevel=0)
                k.box((.14, .03, .14), (1.2 + s * .43, .015, z0 - z), RUBBER, bevel=.004)
            k.box((.90, .04, .04), (1.2, .455, z0 - z), TIN, bevel=0)


@model("roofs", "unit_small", 2)
def unit_small(k, n):
    packaged(k, n, "unit_small")


@model("roofs", "unit_mid", 2)
def unit_mid(k, n):
    packaged(k, n, "unit_mid")


@model("roofs", "unit_big", 2)
def unit_big(k, n):
    packaged(k, n, "unit_big")


@model("roofs", "condenser", 2)
def condenser(k, n):
    c = PAINT.of(["8d897b", "7f8486"][n])
    for z in (-.3, .3):
        k.box((.92, .09, .12), (0, .045, z), RAW, bevel=.008)
        for x in (-.32, .32):
            k.cyl(.035, .02, (x, .098, z), RUBBER, sides=10, fine=1)
    k.box((.84, .05, .84), (0, .13, 0), c, bevel=.012)
    k.box((.70, .74, .70), (0, .52, 0), BLACK, bevel=0)
    for i in range(4):
        a = i * TAU / 4
        fins(k, .74, .72, (math.sin(a) * .372, .52, math.cos(a) * .372), i * 90)
        k.push((0, 0, 0), (0, i * 90, 0))
        k.box((.065, .78, .065), (.385, .52, .385), c, bevel=.014)
        k.pop()
    k.box((.84, .055, .84), (0, .90, 0), c.shade(1.05), bevel=.018)
    guard(k, .31, (0, .945, 0), .06)
    k.cyl(.07, .10, (0, .92, 0), CAST, sides=16)
    k.box((.26, .30, .012), (.20, .72, .412), c.shade(1.03), bevel=.004)      # where the lines go in
    for x in (.12, .28):
        for y in (.60, .84):
            k.bolt((x, y, .418), .006, CHROME, (90, 0, 0), fine=1)
    label(k, (.20, .75, .419), "GALE", w=.12)
    k.tube([(.32, .26, .41), (.32, .26, .50), (.32, .07, .56), (.32, .07, 1.22)], .026, RUBBER, 10)
    k.tube([(.25, .26, .41), (.25, .26, .47), (.25, .06, .52), (.25, .06, 1.22)], .010, COPPER, 8)
    for z in (.70, 1.05):
        k.box((.24, .05, .07), (.29, .025, z), RAW, bevel=.004)
    if n == 1:                                        # a brick on it: it rattled
        k.box((.20, .06, .095), (-.30, .965, .32), CONCRETE.of("8a4a36"), (0, 24, 0), bevel=.005)


@model("roofs", "exhaust", 2)
def exhaust(k, n):
    """Over a kitchen: spun aluminum and years of grease."""
    curb(k, .95, .95, .40)
    al = Mat("steel", ["a8a59a", "8f8a7c"][n])
    louver(k, .60, .20, (0, .54, .325), 0, al.shade(.8))
    for i in range(1, 4):
        a = i * TAU / 4
        louver(k, .60, .20, (math.sin(a) * .325, .54, math.cos(a) * .325), i * 90, al.shade(.8))
    k.box((.62, .22, .62), (0, .54, 0), BLACK, bevel=0)
    k.lathe([(.36, .60), (.53, .61), (.545, .625), (.545, .645), (.525, .66), (.505, .75), (.44, .83), (.30, .90), (.20, .935), (.185, .95), (.185, 1.12), (.175, 1.135), (0, 1.14)], (0, 0, 0), al, sides=40)
    for i in range(6):
        a = i * TAU / 6
        k.bolt((math.cos(a) * .47, .785, math.sin(a) * .47), .012, CHROME, (0, 0, 0), fine=1)
        k.box((.05, .02, .02), (math.cos(a) * .40, .64, math.sin(a) * .40), STEEL, (0, -math.degrees(a), 0), bevel=0, fine=1)
    k.box((.13, .20, .09), (.52, .50, .28), PAINT.of("7c8082"), bevel=.006)
    flex(k, (.52, .40, .28), (.95, .02, .60), .012)
    k.box((.40, .10, .16), (0, .30, .56), al, bevel=.006)        # the grease box, over its rim
    k.box((.36, .012, .12), (0, .345, .56), Mat("leather", "3a2410"), bevel=.004)
    for x, z, s in ((.10, .85, .34), (-.22, .80, .20), (.35, .72, .16)):
        k.lathe([(s, .0), (s * .9, .006), (0, .009)], (x, .012, z), Mat("leather", "2a1a0c"), (0, 0, 0), 14, squash=(1, .7))
    k.tube([(-.34, .95, 0), (-.34, 1.03, 0), (-.24, 1.05, 0)], .005, STEEL, 5, fine=1)
    k.tube([(-.50, .42, -.42), (-.50, .66, -.42)], .006, STEEL, 5, fine=1)           # a chain keeps it from tipping over
    for i in range(7):
        k.ball(.008, (-.50 + i * .012, .66 - abs(3 - i) * -.006, -.42 + i * .03), STEEL, 6, fine=2)


@model("roofs", "mushroom", 2)
def mushroom(k, n):
    curb(k, .50, .50, .24)
    k.cyl(.13, .20, (0, .34, 0), TIN, sides=24)
    k.lathe([(.125, .40), (.27, .375), (.285, .385), (.285, .40), (.26, .43), (.21, .475), (.13, .515), (0, .53)], (0, 0, 0), [TIN, Mat("steel", "9a9da0")][n], sides=32)
    for i in range(3):
        a = i * TAU / 3 + .4
        k.box((.13, .004, .02), (math.cos(a) * .19, .392, math.sin(a) * .19), TIN, (0, -math.degrees(a), 0), bevel=0, fine=1)
    k.bolt((0, .53, 0), .014, CHROME, fine=1)
    k.lathe([(.133, 0), (.137, .008), (.133, .016)], (0, .30, 0), TIN, sides=24, fine=1)
    if n == 1:                                        # a dent, and gull lime
        k.box((.09, .003, .05), (.12, .492, .06), PAINT.of("d8d8d0"), (0, 30, -28), bevel=0)


@model("roofs", "turbine", 1)
def turbine(k, n):
    """Its foot only: the head turns."""
    k.box((.62, .012, .62), (0, .006, 0), TAR, bevel=.004)
    k.lathe([(.30, .01), (.245, .035), (.235, .16), (.205, .30), (.205, .355), (.212, .362), (.205, .368), (0, .368)], (0, 0, 0), TIN, sides=32)
    for y in (.17, .345):
        k.lathe([(.0, 0), (.012, .004), (0, .012)], (0, y, 0), STEEL, sides=8, fine=2)
    for i in range(8):
        a = i * TAU / 8
        k.bolt((math.cos(a) * .27, .022, math.sin(a) * .27), .010, CHROME, fine=1)
    k.tube([(0, .36, 0), (0, .74, 0)], .010, STEEL, 8)
    k.ball(.022, (0, .74, 0), CHROME, 12)
    for i in range(2):
        a = i * TAU / 2
        k.tube([(math.cos(a) * .20, .34, math.sin(a) * .20), (math.cos(a) * .30, .44, math.sin(a) * .30), (math.cos(a) * .30, .64, math.sin(a) * .30), (0, .73, 0)], .005, STEEL, 5, fine=1)


@model("roofs", "stack", 3)
def stack(k, n):
    """A vent pipe through the roof."""
    m = [CAST.of("35373a"), PLASTIC.of("1f2022"), PLASTIC.of("d4d2c8")][n]
    top = (.60, .48, .72)[n]
    k.lathe([(.20, 0), (.20, .006), (.09, .012), (.075, .14), (.066, .16), (.058, .162)], (0, 0, 0), [Mat("steel", "6a6c70"), RUBBER, TAR][n], sides=20)
    k.lathe([(.052, .10), (.052, top), (.044, top), (.044, top - .10), (0, top - .10)], (0, 0, 0), m, sides=18)
    if n == 0:
        k.lathe([(.052, 0), (.066, .006), (.066, .055), (.052, .062)], (0, .22, 0), m, sides=18)
        for i in range(8):                            # a leaf guard somebody pushed in
            a = i * TAU / 8
            k.tube([(math.cos(a) * .040, top - .01, math.sin(a) * .040), (math.cos(a) * .046, top + .04, math.sin(a) * .046), (0, top + .075, 0)], .002, COPPER, 4, fine=1)
    elif n == 1:
        k.lathe([(.066, 0), (.070, .01), (.066, .02)], (0, .15, 0), CHROME, sides=18, fine=1)
    else:
        k.lathe([(.05, top - .02), (.05, top + .05)], (0, 0, 0), m, sides=18)
        k.lathe([(.10, top + .045), (.105, top + .055), (.06, top + .085), (0, top + .09)], (0, 0, 0), m, sides=18)


@model("roofs", "skylight", 2)
def skylight(k, n):
    """The frame: what shines in it is the game's own box, 1.12 m wide and up to y .42."""
    curb(k, 1.35, 1.35, .28)
    fr = [PAINT.of("6b6f70"), PAINT.of("3a4640")][n]
    for i in range(4):
        k.push((0, 0, 0), (0, i * 90, 0))
        k.box((1.32, .075, .085), (0, .325, .615), fr, bevel=.010)
        k.box((1.18, .016, .05), (0, .372, .575), fr.shade(1.1), (-12, 0, 0), bevel=.003)
        for x in (-.45, 0, .45):
            k.bolt((x, .365, .635), .008, CHROME, fine=1)
        k.pop()
    bars = 3 if n == 0 else 2
    for i in range(bars):
        x = (i + 1) * 1.14 / (bars + 1) - .57
        k.box((.030, .035, 1.14), (x, .432, 0), fr, bevel=.004)
        k.box((.010, .05, 1.14), (x, .44, 0), fr, bevel=0, fine=1)
    if n == 1:
        k.box((1.14, .030, .030), (0, .430, 0), fr, bevel=.004)
        k.box((.33, .012, .50), (.38, .432, .30), PAINT.of("77705c"), (0, 4, 0), bevel=.003)        # a cracked one, patched with tape and board
        for z in (.05, .55):
            k.box((.40, .003, .05), (.38, .440, z), PAINT.of("9a9da0"), (0, 3, 0), bevel=0)
    else:
        for i in range(5):                            # wire across it, against burglars
            k.tube([(-.62, .46, -.50 + i * .25), (.62, .46, -.50 + i * .25)], .005, STEEL, 5)
    for x, z, a in ((-.3, .2, 20), (.15, -.35, 70), (.4, .1, 130)):
        k.box((.05, .001, .03), (x, .4215, z), Mat("leaf", "6a4a22"), (0, a, 0), bevel=0, fine=1)


@model("roofs", "hatch", 2)
def hatch(k, n):
    curb(k, .92, .97, .34)
    lid = [TIN, PAINT.of("5a6260")][n]
    k.push((0, .37, -.50), (0 if n == 0 else -9, 0, 0))
    k.box((1.0, .075, 1.05), (0, .035, .50), lid, bevel=.014)
    k.box((.80, .010, .84), (0, .076, .50), lid.shade(1.05), bevel=.004)
    for a in (-1, 1):
        k.box((1.02, .010, .018), (0, .082, .50), lid, (0, a * 45, 0), bevel=.004, fine=1)
    k.tube([(-.07, .06, 1.02), (-.07, .06, 1.07), (.07, .06, 1.07), (.07, .06, 1.02)], .007, STEEL, 6)
    k.box((.05, .06, .012), (0, .03, 1.03), CHROME, bevel=.003, fine=1)
    k.pop()
    if n == 0:
        k.box((.05, .055, .02), (0, .33, .505), BRASS, bevel=.004)      # a padlock
        k.tube([(-.016, .355, .505), (-.016, .385, .505), (.016, .385, .505), (.016, .355, .505)], .0045, CHROME, 6, fine=1)
    else:
        k.box((.06, .16, .09), (.40, .42, .47), RAW, (0, 12, 0), bevel=.004)       # a block of wood keeps it open
    for x in (-.30, .30):
        k.cyl(.014, .10, (x, .375, -.51), STEEL, (0, 0, 90), sides=10)
    k.text("ROOF ACCESS", .055, (0, .20, .486), PAINT.of("c8b23a"), font=SANS, depth=.002, fine=1)
    for s in (-1, 1):                                 # the ladder's rails come up beside it
        k.tube([(s * .24, .30, .52), (s * .24, .95, .56), (s * .24, 1.0, .64), (s * .24, .95, .72), (s * .24, .02, .74)], .017, PAINT.of("b8992a"), 8)


@model("roofs", "dish", 2)
def dish(k, n):
    k.box((.90, .008, .90), (0, .010, 0), RUBBER, bevel=0)
    for x in (-.24, .24):
        for q in (-.38, .38):
            k.box((.04, .04, .80), (x, .035, 0), TIN, bevel=.003, fine=1)
    for z in (-.38, .38):
        k.box((.80, .04, .04), (0, .045, z), TIN, bevel=.003)
    for x, z in ((-.24, -.25), (.24, .25), (-.24, .20)):
        k.box((.39, .095, .19), (x, .10, z), CONCRETE.of("a19d93"), (0, x * 20, 0), bevel=.010)
        for h in (-.09, .09):
            k.box((.12, .003, .11), (x + h, .148, z), CONCRETE.of("4c4a46"), (0, x * 20, 0), bevel=0, fine=1)
    k.tube([(0, .05, 0), (0, .92, 0)], .026, TIN, 14)
    for a in (40, 160, 280):
        k.tube([(0, .60, 0), (math.cos(math.radians(a)) * .36, .05, math.sin(math.radians(a)) * .36)], .010, TIN, 6)
    c = PAINT.of(["b9bab6", "8f9294"][n])
    k.push((0, .98, .08), (52, 0, 0))
    k.lathe([(0, 0), (.10, .008), (.20, .034), (.29, .074), (.315, .088), (.322, .086), (.318, .078), (.21, .022), (.10, -.006), (0, -.012)], (0, 0, 0), c, sides=40, squash=(1, .92))
    k.box((.13, .08, .11), (0, -.045, 0), CAST, bevel=.010)
    k.text(["ORCA TV", "HALLOWAY SAT"][n], .052, (0, .034, .13), PAINT.of(["23405a", "a03a28"][n]), (-80, 0, 0), font=HEAVY, depth=.002, fine=1)
    k.tube([(0, -.02, .20), (0, .02, .36), (0, .36, .30)], .013, c, 8)
    k.cyl(.034, .10, (0, .37, .24), PLASTIC.of("c8c8c0"), (55, 0, 0), sides=16)
    k.cyl(.040, .012, (0, .335, .205), PLASTIC.of("e8e8e2"), (55, 0, 0), sides=16, fine=1)
    k.pop()
    k.tube([(.02, .80, .0), (.045, .5, .02), (.05, .10, .05), (.30, .03, .20), (.46, .012, .55), (.40, .012, .90)], .005, BLACK, 5)


@model("roofs", "aerial", 1)
def aerial(k, n):
    """The one grandfather put up."""
    k.box((.50, .05, .50), (0, .025, 0), RAW, bevel=.004)
    k.cyl(.06, .02, (0, .06, 0), CAST, sides=14)
    k.tube([(0, .05, 0), (.012, 3.25, 0)], .020, TIN, 10)
    for a in (90, 210, 330):                          # guy wires with their turnbuckles
        x, z = math.cos(math.radians(a)), math.sin(math.radians(a))
        k.tube([(0, 2.3, 0), (x * 1.05, .03, z * 1.05)], .0035, STEEL, 4)
        k.tube([(x * .85, .44, z * .85), (x * .93, .27, z * .93)], .010, CHROME, 6, fine=1)
        k.box((.12, .05, .12), (x * 1.05, .025, z * 1.05), CONCRETE, bevel=.006)
    k.tube([(0, 3.0, -.78), (0, 3.0, .76)], .013, TIN, 8)
    rods = [(-.70, .75), (-.45, .675), (-.20, .60), (-.02, .55), (.10, .50), (.25, .45), (.40, .40), (.54, .35), (.68, .30)]
    for i, (z, w) in enumerate(rods):
        k.tube([(-w, 3.0 + (.02 if i == 2 else 0), z + (.10 if i == 5 else 0)), (0, 3.0, z), (w, 3.0 - (.16 if i == 1 else 0), z)], .0065, Mat("steel", "9da2a4"), 6)
        k.box((.05, .03, .03), (0, 3.0, z), BLACK, bevel=.004, fine=1)
    k.box((.07, .10, .05), (0, 2.88, .02), BLACK, bevel=.006)
    k.tube([(.03, 2.84, .02), (.03, 2.0, .03), (.04, 1.1, .02), (.05, .10, .10), (.4, .02, .5), (.5, .02, .95)], .006, PLASTIC.of("4a3a2a"), 5)
    for y in (.6, 1.4, 2.2):
        k.box((.05, .02, .05), (.01, y, .01), BLACK, bevel=0, fine=1)


@model("roofs", "cells", 1)
def cells(k, n):
    """A phone company's corner of the roof."""
    c = PAINT.of("9c9d99")
    k.box((1.20, .08, .80), (0, .04, -.6), CONCRETE, bevel=.010)
    k.box((1.0, 1.70, .60), (0, .95, -.6), c, bevel=.014)
    k.box((1.06, .05, .66), (0, 1.82, -.6), c.shade(1.05), bevel=.010)
    for x in (-.25, .25):
        k.box((.47, 1.56, .014), (x, .96, -.296), c.shade(1.04), bevel=.005)
        louver(k, .32, .34, (x, 1.42, -.289), 0, c.shade(.85))
        louver(k, .32, .22, (x, .36, -.289), 0, c.shade(.85))
    k.box((.03, .16, .03), (-.045, .95, -.275), CHROME, bevel=.006)
    for y in (.35, 1.0, 1.6):
        k.cyl(.013, .10, (.492, y, -.292), CHROME, sides=8, fine=1)
        k.cyl(.013, .10, (-.492, y, -.292), CHROME, sides=8, fine=1)
    label(k, (.25, 1.05, -.288), "NO CLIMBING", w=.20)
    k.text("CASCARA WIRELESS SITE 0417", .030, (0, 1.70, -.288), BLACK, font=SANS, depth=.001, fine=2)
    k.box((.36, .03, .36), (0, .015, .6), TIN, bevel=.004)
    for x in (-.13, .13):
        for z in (-.13, .13):
            k.bolt((x, .03, .6 + z), .016, CHROME, fine=1)
    k.tube([(0, .02, .6), (0, 4.15, .6)], .050, TIN, 16)
    k.tube([(0, 4.1, .6), (0, 4.75, .6)], .008, STEEL, 6)
    for y in (2.5, 3.4):
        k.tube([(-.95, y, .6), (.95, y, .6)], .034, TIN, 10)
        k.box((.16, .12, .14), (0, y, .6), TIN, bevel=.006)
        for x in (-.8, 0, .8):
            k.box((.09, .09, .10), (x, y, .65), CAST, bevel=.005)
    for i, x in enumerate((-.8, 0, .8)):
        k.push((x, 2.95, .74), (4, 0, 0))
        k.box((.29, 1.90, .12), (0, 0, 0), PAINT.of("b6b7b2"), bevel=.030)
        k.box((.25, .02, .09), (0, -.955, 0), CAST, bevel=.004)
        for q in (-.08, -.027, .027, .08):
            k.cyl(.012, .05, (q, -.985, 0), BRASS, sides=8, fine=1)
        k.pop()
        k.box((.22, .34, .10), (x, 2.80, .50), PAINT.of("8f918e"), bevel=.010)
        for q in range(6):
            k.box((.20, .012, .02), (x, 2.68 + q * .05, .44), PAINT.of("8f918e"), bevel=0, fine=1)
        for q in (-.05, .05):
            k.tube([(x + q, 1.94, .72), (x + q, 1.86, .66), (x * .6 + q, 1.80, .62), (x * .12, 2.0 - i * .05, .56), (x * .06 + q * .3, .9, .54), (q * .4, .16, .40), (q * .5, .14, -.28)], .011, BLACK, 6)
    k.box((.22, .05, .62), (0, .16, .06), TIN, bevel=.004)       # the cable bridge
    for z in (-.15, .30):
        k.box((.26, .12, .06), (0, .06, z), RAW, bevel=.004)


@model("roofs", "solar", 1)
def solar(k, n):
    tilt = math.degrees(.17)
    for x in (-.53, .53):
        k.push((x, .34, 0), (tilt, 0, 0))
        k.box((1.02, .034, 1.75), (0, 0, 0), Mat("steel", "a4a8aa"), bevel=.004)
        k.box((.975, .003, 1.705), (0, .0175, 0), Mat("chrome", "0c1424"), bevel=0)
        for i in range(1, 6):
            k.box((.003, .0008, 1.70), (-.4875 + i * .1625, .0195, 0), Mat("steel", "4a5668"), bevel=0, fine=1)
        for i in range(1, 10):
            k.box((.97, .0008, .003), (0, .0195, -.8525 + i * .1705), Mat("steel", "4a5668"), bevel=0, fine=1)
        for i in range(12):
            k.box((.0012, .0006, 1.70), (-.4875 + (i + .5) * .08125, .0193, 0), Mat("steel", "8a94a4"), bevel=0, fine=2)
        k.box((.11, .025, .09), (0, -.030, -.70), BLACK, bevel=.005, fine=1)
        k.pop()
    for x in (-.92, 0, .92):
        k.push((x, .305, 0), (tilt, 0, 0))
        k.box((.04, .035, 1.95), (0, 0, 0), TIN, bevel=.003)
        k.pop()
        k.box((.04, .43, .04), (x, .23, -.75), TIN, bevel=.003)
        k.box((.04, .13, .04), (x, .13, .80), TIN, bevel=.003)
        for z in (-.75, .80):
            k.box((.39, .095, .19), (x, .05, z), CONCRETE.of("a19d93"), bevel=.010)
    k.tube([(-.5, .30, -.62), (-.2, .24, -.70), (.3, .27, -.66), (.92, .20, -.72), (.98, .02, -.80), (1.1, .02, -1.0)], .006, BLACK, 5, fine=1)


@model("roofs", "bucket_up", 2)
def bucket_up(k, n):
    """What the roofers left."""
    p = PLASTIC.of(["d9d8d0", "c86a28"][n])
    k.lathe([(.128, 0), (.134, .01), (.150, .30), (.158, .302), (.158, .318), (.150, .32), (.152, .345), (.146, .345), (.128, .03), (0, .03)], (0, 0, 0), p, sides=28)
    k.lathe([(.143, .285), (.12, .29), (0, .292)], (0, 0, 0), [Mat("rubber", "0f0f10"), Mat("chrome", "4a5a5c")][n], sides=24)      # tar; rain
    k.tube([(.158, .30, 0), (.20, .20, .06), (.19, .08, .10), (.158, .02, .10)], .004, STEEL, 5)
    k.text(["COLD TAR", "BIRCH HARDWARE"][n], (.040, .026)[n], (0, .17, .146), BLACK, font=HEAVY, depth=.002, fine=1)
    if n == 0:
        k.tube([(.02, .20, .02), (.10, .62, -.10)], .013, RAW, 8)
        k.box((.13, .03, .05), (.0, .29, .04), RAW, (0, 20, 15), bevel=.005)
    k.box((1.10, .019, .60), (.5, .018, .22), RAW, (0, 3, 0), bevel=.002)
    k.lathe([(.055, 0), (.075, .0), (.075, .14), (.055, .14)], (.35, .10, .22), TAR, (90, 20, 0), 18)       # a roll of felt end
    k.lathe([(.10, 0), (.10, .50), (.03, .50), (.03, 0)], (.55, .128, .02), TAR, (90, 70, 0), 20)
    k.box((.09, .09, .055), (.18, .072, .38), PAINT.of("c4b030"), bevel=.006)
    for i in range(9):
        k.cyl(.005, .0015, (.20 + i * .06, .029, .30 + (i * 5 % 4) * .035), CHROME, sides=6, fine=2)


@model("roofs", "chairs_up", 2)
def chairs_up(k, n):
    """Somebody comes up here in the evening."""
    for x, turn, c in ((-.5, 12, ["2f5a44", "3a5a7a"][n]), (.48, -14, ["a04a2a", "c8a03a"][n])):
        k.push((x, 0, 0), (0, turn, 0))
        for s in (-1, 1):                             # an aluminum lawn chair, with webbing
            k.tube([(s * .27, .015, .25), (s * .27, .40, .20), (s * .27, .60, .16), (s * .27, .60, -.16), (s * .25, .36, -.18)], .011, Mat("steel", "b4b8ba"), 8)
            k.tube([(s * .25, .015, -.30), (s * .25, .37, .22)], .011, Mat("steel", "b4b8ba"), 8)
            k.tube([(s * .25, .34, -.18), (s * .25, .90, -.36)], .011, Mat("steel", "b4b8ba"), 8)
            k.box((.045, .018, .30), (s * .27, .612, 0), PLASTIC.of("d8d4c4"), bevel=.007)
        k.tube([(-.27, .015, .25), (.27, .015, .25)], .010, Mat("steel", "b4b8ba"), 8)
        k.tube([(-.25, .015, -.30), (.25, .015, -.30)], .010, Mat("steel", "b4b8ba"), 8)
        for i in range(6):
            cc = FABRIC.of(c) if i % 2 == 0 else FABRIC.of("d8d4c4")
            k.box((.052, .004, .43), (-.205 + i * .082, .365 - (i % 2) * .004, .01), cc, bevel=0)
            k.box((.052, .56, .004), (-.205 + i * .082, .63, -.268 - (i % 2) * .003), cc, (-17.5, 0, 0), bevel=0)
        for i in range(5):
            k.box((.50, .003, .050), (0, .369, -.16 + i * .085), FABRIC.of(c), bevel=0, fine=1)
            k.push((0, .63, -.272), (-17.5, 0, 0))
            k.box((.50, .050, .003), (0, -.22 + i * .11, .006), FABRIC.of(c), bevel=0, fine=1)
            k.pop()
        k.pop()
    red = PAINT.of(["8a2a24", "2a4a7a"][n])           # a cooler as a table: bottles, a full ashtray
    k.box((.38, .25, .26), (0, .135, .55), red, bevel=.018)
    k.box((.40, .06, .28), (0, .285, .55), PLASTIC.of("d8d8d0"), bevel=.016)
    for i, (x, z) in enumerate(((-.12, .50), (-.07, .60), (.13, .49))):
        k.lathe([(0, 0), (.030, 0), (.031, .10), (.026, .13), (.012, .165), (.012, .20), (.014, .205), (.012, .21), (0, .205)], (x, .315, z), Mat("chrome", "4a2a10" if i != 1 else "1f4a2a", glass=True), sides=16)
        k.lathe([(.0315, .02), (.0318, .08)], (x, .315, z), PAINT.of(["d8c070", "e8e4d8", "b83a28"][i]), sides=16, fine=1)
    k.lathe([(0, .004), (.045, .004), (.055, .022), (.060, .022), (.052, 0), (0, 0)], (.05, .315, .60), Mat("ceramic", "c8c4b8"), sides=20)
    for i in range(5):
        k.tube([(.05 + math.cos(i * 1.7) * .012, .322, .60 + math.sin(i * 1.7) * .012), (.05 + math.cos(i * 1.7) * .038, .334, .60 + math.sin(i * 1.7) * .038)], .0038, PAINT.of("d8b080" if i % 2 else "e8e6e0"), 5, fine=2)
    k.lathe([(0, 0), (.028, 0), (.028, .10), (0, .10)], (-.72, .030, .52), Mat("steel", "b8bcc0"), (0, 0, 84), 14)      # one that fell over


# ------------------------------------------------------------------------------------------------------------ new ones
@model("roofs", "tank_wood", 2)
def tank_wood(k, n):
    """A water tank of cedar staves on a steel stand, round the plain one that is baked with the building (_clutter in
    src/bake/buildings.gd): legs .18 thick at 1.1, a drum of 1.7 from 2.4 to 5.4, a cone on it."""
    base, r, h = 2.4, 1.735, 3.0
    st = [PAINT.of("3a4440"), PAINT.of("5a3a30")][n]
    for i in range(4):
        a = math.radians(45 + i * 90)
        x, z = math.cos(a) * 1.556, math.sin(a) * 1.556
        k.box((.36, .16, .36), (x, .08, z), CONCRETE, bevel=.014)
        k.box((.22, .02, .22), (x, .17, z), CAST, bevel=.003)
        k.box((.20, base - .16, .016), (x, base / 2 + .08, z + .098), st, bevel=0)        # H beams
        k.box((.20, base - .16, .016), (x, base / 2 + .08, z - .098), st, bevel=0)
        k.box((.186, base - .16, .186), (x, base / 2 + .08, z), st.shade(.8), bevel=0)
        b = math.radians(45 + (i + 1) * 90)
        X, Z = math.cos(b) * 1.556, math.sin(b) * 1.556
        for y0, y1 in ((.45, 2.0), (2.0, .45)):
            k.tube([(x, y0, z), (X, y1, Z)], .014, st, 6)
        k.lathe([(.0, 0), (.05, 0), (.05, .012), (0, .012)], ((x + X) / 2, 1.225, (z + Z) / 2), st, (90, 0, 0), 12, fine=1)
        k.box((abs(X - x) + .12 if abs(X - x) > .5 else .10, .16, abs(Z - z) + .12 if abs(Z - z) > .5 else .10), ((x + X) / 2, base - .22, (z + Z) / 2), st, bevel=.004)
    for i in range(6):
        k.box((3.55, .13, .09), (0, base - .075, -1.35 + i * .54), RAW.of("6a5a48"), bevel=.006)
    y0 = base - .01
    cedar = WOOD.of(["6e5a48", "7d6a58"][n])
    count = (44, 26, 14)[k.lod]
    for i in range(count):
        a = i * TAU / count
        k.box((TAU * r / count * .985, h, .045), (math.sin(a) * r, y0 + h / 2, math.cos(a) * r), cedar.shade(.78 + (i * 13 % 9) * .05), (0, math.degrees(a), 0), bevel=0)
    k.cyl(r - .03, .06, (0, y0 + .06, 0), cedar.shade(.6), sides=count)
    for i in range(9):                                # hoops, closer together at the bottom
        y = y0 + .10 + h * .94 * (i / 8) ** 1.25
        k.tube([(math.sin(q * TAU / 32) * (r + .030), y, math.cos(q * TAU / 32) * (r + .030)) for q in range(32)], .010, RUST if i % 3 == 0 else CAST, 5, close=True)
        k.box((.10, .035, .04), (math.sin(i * .9) * (r + .045), y, math.cos(i * .9) * (r + .045)), CAST, (0, math.degrees(i * .9), 0), bevel=.004, fine=1)
    top = y0 + h
    seg = (24, 16, 10)[k.lod]
    k.lathe([(r - .03, top - .03), (r + .16, top - .02), (r + .17, top + .01), (0, top + 1.22), (0, top + 1.18)], (0, 0, 0), TAR if n == 0 else TIN, sides=seg, angle=10, least=8)
    for i in range(seg):
        a = i * TAU / seg
        k.tube([(math.sin(a) * (r + .17), top + .015, math.cos(a) * (r + .17)), (0, top + 1.225, 0)], .010, TIN, 4, fine=1)
    k.lathe([(.12, 1.12), (.12, 1.24), (.03, 1.30), (.03, 1.42), (0, 1.46)], (0, top, 0), TIN, sides=14)
    k.box((.55, .05, .55), (.76, top + .66, .47), TIN, (0, 32, -33), bevel=.008)       # the hatch in its roof
    for s in (-.20, .20):                             # the ladder
        k.tube([(s, .02, r + .32), (s, top + .10, r + .20)], .014, st, 8)
    for i in range(int((top) / .30)):
        t = i * .30 + .25
        k.tube([(-.20, t, r + .32 - .12 * t / top), (.20, t, r + .32 - .12 * t / top)], .009, st, 6)
    k.tube([(-.35, .02, 0), (-.35, base + .20, 0)], .07, PAINT.of("7a7f80"), 14)       # risers, one lagged
    k.tube([(.10, .02, .1), (.10, base + .20, .1)], .045, CAST, 12)
    for y in (.4, 1.1, 1.8):
        k.lathe([(.072, 0), (.076, .01), (.072, .03)], (-.35, y, 0), STEEL, sides=14, fine=1)
    k.lathe([(.0, 0), (.11, 0), (.11, .015), (0, .015)], (.10, .75, .20), PAINT.of("a03028"), (90, 0, 0), 16)
    if n == 1:                                        # a painted name, half gone
        for i, ch in enumerate("HALLOWAY"):
            a = (i - 3.5) * .215 - 1.15
            k.text(ch, .42, (math.sin(a) * (r + .026), y0 + h * .60, math.cos(a) * (r + .026)), PAINT.of("b8b09a"), (0, math.degrees(a), 0), font=HEAVY, depth=.006)


@model("roofs", "cooling_tower", 1)
def cooling_tower(k, n):
    """The fans on top are the game's own."""
    c = TIN
    for z in (-.95, .95):
        k.box((3.0, .20, .16), (0, .10, z), PAINT.of("4a5050"), bevel=.006)
    k.box((3.0, .55, 2.2), (0, .47, 0), c, bevel=.012)
    k.box((2.94, 1.75, 2.10), (0, 1.60, 0), BLACK, bevel=0)
    for s in (0, 180):
        k.push((0, 0, 0), (0, s, 0))
        for x in (-.98, 0, .98):
            louver(k, .95, 1.60, (x, 1.58, 1.06), 0, c, .11)
        for x in (-1.48, -.49, .49, 1.48):
            k.box((.07, 1.80, .07), (x, 1.60, 1.08), c, bevel=.004)
        k.box((.028, 2.4, 2.18), (1.49, 1.35, 0), c, bevel=.004)
        for q in range(5):
            k.box((.012, 2.3, .05), (1.508, 1.35, -.9 + q * .45), c.shade(1.05), bevel=.004, fine=1)
        k.pop()
    k.box((3.06, .16, 2.26), (0, 2.55, 0), c.shade(1.05), bevel=.014)
    for x in (-.75, .75):
        k.lathe([(.60, 2.62), (.52, 2.72), (.52, 2.98), (.55, 3.0), (.55, 3.02), (.495, 3.02), (.49, 2.66)], (x, 0, 0), c, sides=36)
        guard(k, .47, (x, 3.012, 0), .05)
        k.cyl(.10, .12, (x, 2.93, 0), CAST, sides=16)
    for z, col in ((.40, "3a6a4a"), (-.40, "3a6a4a")):
        k.tube([(1.5, .50 if z > 0 else 2.2, z), (1.85, .50 if z > 0 else 2.2, z), (1.98, .38 if z > 0 else 2.0, z), (1.98, .02, z)], .10, PAINT.of(col), 16)
        k.lathe([(.15, 0), (.15, .03)], (1.54, .50 if z > 0 else 2.2, z), CAST, (0, 0, 90), 18)
        k.lathe([(.15, 0), (.15, .03)], (1.98, .80, z) if z < 0 else (1.98, .22, z), CAST, sides=18)
    k.tube([(1.98, .9, -.40), (2.12, .9, -.40)], .012, STEEL, 6)
    k.lathe([(.10, 0), (.115, .008), (.10, .016), (.088, .008)], (2.13, .9, -.40), PAINT.of("a03028"), (0, 0, 90), 20)
    for s in (-.20, .20):
        k.tube([(-1.62, .02, s), (-1.62, 3.3, s), (-1.50, 3.4, s), (-1.38, 3.3, s), (-1.38, 2.62, s)], .016, PAINT.of("b8992a"), 8)
    for i in range(9):
        k.tube([(-1.62, .3 + i * .28, -.20), (-1.62, .3 + i * .28, .20)], .010, PAINT.of("b8992a"), 6)
    label(k, (1.0, .50, 1.103), "LEGIONELLA", w=.24)
    k.text("TIDEWATER AIR", .16, (-.55, .50, 1.103), PAINT.of("b8c4c8"), font=HEAVY, depth=.004, fine=1)


@model("roofs", "duct_run", 2)
def duct_run(k, n):
    """Air from one hole in the roof to another."""
    for x in (-1.6, 1.6):
        k.push((x, 0, 0))
        curb(k, .62, .62, .20)
        k.pop()
    r = .24
    if n == 0:                                        # spiral pipe
        k.tube([(-1.6, .18, 0), (-1.6, .50, 0), (-1.52, .68, 0), (-1.34, .76, 0), (1.34, .76, 0), (1.52, .68, 0), (1.6, .50, 0), (1.6, .18, 0)], r, TIN, 24)
        for i in range(22):
            k.lathe([(r, 0), (r + .006, .004), (r, .008)], (-1.28 + i * .122, .76, 0), TIN, (0, 0, 90), 24, fine=1)
    else:
        k.box((3.56, .44, .50), (0, .76, 0), FOIL, bevel=.012)
        for x in (-1.6, 1.6):
            k.box((.50, .50, .50), (x, .42, 0), FOIL, bevel=.012)
        for i in range(5):
            k.box((.045, .50, .56), (-1.2 + i * .6, .76, 0), TIN, bevel=.004)
            for s in (-1, 1):
                k.tube([(-1.5 + i * .6, .985, -.24 * s), (-.95 + i * .6 - .10, .985, .24 * s)], .0025, TIN, 4, fine=1)
        k.box((.30, .22, .30), (.30, 1.05, 0), TIN, bevel=.006)
        k.lathe([(.17, 0), (.17, .02), (.10, .06), (0, .07)], (.30, 1.16, 0), TIN, sides=24)
    for x in (-.8, .8):
        for s in (-1, 1):
            k.box((.04, .50, .04), (x, .25, s * .32), TIN, bevel=0)
            k.box((.16, .035, .16), (x, .017, s * .32), RUBBER, bevel=.006)
        k.box((.05, .04, .72), (x, .50, 0), TIN, bevel=.003)
        k.tube([(x, .50, -.27), (x, .80, -.27), (x, .97 + n * .03, -.14), (x, 1.015 + n * .0, 0), (x, .97 + n * .03, .14), (x, .80, .27), (x, .50, .27)], .010, STEEL, 6, fine=1)


@model("roofs", "garden_up", 2)
def garden_up(k, n):
    """Tomatoes, a hose and a chair: a tenant's own acre."""
    for i, z in enumerate((-.62, .28)):
        k.push((0, 0, z))
        for s in (-1, 1):
            for y in (.09, .27):
                k.box((1.9, .165, .035), (0, y, s * .26), RAW.shade(.82 + .1 * i), bevel=.004)
                k.box((.035, .165, .49), (s * .935, y, 0), RAW.shade(.90), bevel=.004)
            for x in (-.92, .92):
                k.box((.07, .40, .07), (x, .20, s * .245), RAW.shade(.75), bevel=.004, fine=1)
        k.sheet(1.86, .48, lambda u, v: .30 + .016 * math.sin(u * 31) * math.cos(v * 23), (0, 0, 0), Mat("fabric", "2c1f16"), nx=14, nz=4)
        rows = 5 if i == 0 else 9
        for q in range(rows):
            x = -.78 + q * 1.56 / (rows - 1)
            if i == 0:                                # tomatoes on canes
                k.tube([(x, .28, 0), (x + .02, 1.35, 0)], .009, RAW, 6)
                for j in range((13, 7, 4)[k.lod]):
                    a, y = j * 2.4 + q, .42 + j * .85 / (13, 7, 4)[k.lod]
                    k.push((x, y, 0), (0, math.degrees(-a), -20 - j % 3 * 9), (1, 1.4, 2)[k.lod])
                    if k.lod == 0:
                        k.tube([(0, 0, 0), (.09, .012, 0), (.17, 0, 0)], .003, Mat("leaf", "5a7a3a"), 3)
                    for u, w, b in ((.165, .0, 0), (.10, .04, -38), (.10, -.04, 38), (.05, .032, -46), (.05, -.032, 46))[:(5, 3, 1)[k.lod]]:
                        k.box((.085, .003, .042), (u, .002, w), Mat("leaf", "5a8a3c").shade(.8 + ((j + q) % 4) * .13), (b * .3, b, -8), bevel=0, taper=None)
                    k.pop()
                for j in range(5 if n == 0 else 3):
                    k.ball(.030, (x + math.cos(j * 2.1 + q) * .13, .50 + j * .13, math.sin(j * 2.1 + q) * .13), Mat("vinyl", ["b82a1a", "c8501c", "6a8a34"][(j + q) % 3]), 10, fine=1)
                k.tube([(x - .01, .9, -.012), (x + .035, .9, .012)], .004, FABRIC.of("e0d8c0"), 5, fine=2)
            else:                                     # lettuce, chard
                for j in range((9, 6, 4)[k.lod]):
                    a = j * 2.4 + q
                    k.box((.10, .15, .004), (x + math.cos(a) * .045, .37, math.sin(a) * .045), Mat("leaf", ["6a9a3a", "4a7a34", "7a3a4a"][(q + n) % 3]).shade(.8 + (j % 3) * .15), (0, 90 - math.degrees(a), 0), bevel=0)
        k.pop()
    for i, (x, z, s) in enumerate(((1.25, -.55, 1.5), (1.28, .10, 1.2), (-1.22, .40, 1.3))):
        pot(k, (x, 0, z), s, leaf=["4d7a3a", "5a8a4a", "7a8a5a"][i], bloom=[None, "c84a6a", "e8c84a"][i])
    g = PLASTIC.of("2f6a3a")
    k.tube([(.50 + math.cos(t * .5) * (.20 - t * .0025), .015 + (t // 13) * .020, .82 + math.sin(t * .5) * (.20 - t * .0025)) for t in range(40)], .010, g, 6)
    k.lathe([(0, 0), (.10, 0), (.115, .20), (.11, .20), (.095, .02), (0, .02)], (-.55, 0, .84), PAINT.of("4a6a7a"), sides=22)       # a watering can
    k.tube([(-.47, .05, .84), (-.34, .14, .84), (-.26, .26, .84)], .014, PAINT.of("4a6a7a"), 8)
    k.lathe([(.014, 0), (.036, .03), (0, .034)], (-.26, .26, .84), BRASS, (0, 0, -35), 14, fine=1)
    k.tube([(-.65, .06, .84), (-.74, .14, .84), (-.70, .25, .84), (-.58, .24, .84), (-.50, .20, .84)], .008, PAINT.of("4a6a7a"), 7)


@model("roofs", "stair_house", 2)
def stair_house(k, n):
    """Where the stairs come out: what is on and around the plain block that is baked with the building (_clutter in
    src/bake/buildings.gd), 2.8 x 2.6 x 3.6 m, its door to the front."""
    w, d, h = 2.8, 3.6, 2.6
    k.box((w + .06, .16, d + .06), (0, .08, 0), TAR, bevel=.010)
    k.box((w + .30, .10, d + .30), (0, h + .05, 0), TAR, (0, 0, 0), bevel=.012)
    k.box((w + .34, .07, .03), (0, h + .04, d / 2 + .155), TIN, bevel=.003)
    for s in (-1, 1):
        k.box((.03, .07, d + .32), (s * (w / 2 + .155), h + .04, 0), TIN, bevel=.003)
    c = PAINT.of(["5a3a32", "3a5058"][n])
    z = d / 2 + .03
    k.box((1.08, 2.16, .06), (0, 1.16, z + .01), CAST, bevel=.006)
    k.box((.94, 2.04, .05), (0, 1.12, z + .035), c, bevel=.004)
    k.box((.90, .24, .004), (0, .26, z + .062), STEEL, bevel=.001)
    k.tube([(.34, 1.02, z + .06), (.34, 1.02, z + .11), (.34, 1.20, z + .11), (.34, 1.20, z + .06)], .010, CHROME, 8)
    k.cyl(.022, .012, (.34, 1.30, z + .062), BRASS, (90, 0, 0), sides=14, fine=1)
    for y in (.35, 1.12, 1.90):
        k.cyl(.012, .11, (-.48, y, z + .062), STEEL, sides=8, fine=1)
    k.box((.36, .10, .003), (0, 1.62, z + .062), PAINT.of("d8d4c4"), bevel=0)
    k.text(["DOOR LOCKS", "KEEP CLOSED"][n], .040, (0, 1.62, z + .0645), PAINT.of("9a2a22"), font=SANS, depth=.001, fine=1)
    k.box((1.3, .05, .50), (0, 2.50, z + .24), TIN, (9, 0, 0), bevel=.004)
    for s in (-1, 1):
        k.tube([(s * .58, 2.47, z + .44), (s * .58, 2.14, z)], .012, TIN, 6)
    k.box((1.1, .05, .40), (0, .025, z + .24), CONCRETE, bevel=.010)
    k.lathe([(0, 0), (.13, 0), (.14, .28), (.13, .28), (.12, .03), (0, .03)], (.78, .01, z + .22), PAINT.of("8a8c88"), sides=20)      # a coffee can of butts
    for i in range(9):
        k.cyl(.004, .028, (.70 + (i * 7 % 10) * .03, .012, z + .42 + (i * 3 % 5) * .035), PAINT.of("d8b080"), (90, i * 47, 0), sides=5, fine=2)
    k.tube([(-w / 2 - .03, .1, .6), (-w / 2 - .03, h - .3, .6), (-w / 2 - .03, h - .2, .8), (-w / 2 - .03, h - .2, 1.3)], .016, TIN, 8)
    k.box((.09, .16, .12), (-w / 2 - .05, 1.3, .6), PAINT.of("7c8082"), bevel=.006)
    k.lathe([(.05, 0), (.05, .55), (.09, .56), (.09, .60), (0, .66)], (-.6, h + .09, -.7), TIN, sides=16)
    louver(k, .60, .40, (0, 1.9, -d / 2 - .001), 180, TIN)
    words = ["LOW-9", "RAT CITY"][n]
    k.text(words, .42, (w / 2 + .012, 1.1, -.2), PAINT.of(["b83a5a", "3a9a8a"][n]), (0, 90, 0), font=HEAVY, depth=.002)


@model("roofs", "gull_nest", 2)
def gull_nest(k, n):
    """In the lee of nothing much: grass, a feather, somebody's fries."""
    r = k.r
    k.lathe([(.30, 0), (.27, .045), (.19, .075), (.15, .060), (.09, .030), (0, .024)], (0, 0, 0), Mat("fabric", "6f6242"), sides=20)
    for i in range((110, 40, 12)[k.lod]):
        a, q = r.uniform(0, TAU), r.uniform(.15, .30)
        b = a + r.uniform(.3, .8)
        y = .075 - (q - .19) ** 2 * 4
        k.tube([(math.cos(a) * q, y, math.sin(a) * q), (math.cos((a + b) / 2) * q * 1.10, y + r.uniform(.005, .03), math.sin((a + b) / 2) * q * 1.10), (math.cos(b) * q, y - .01, math.sin(b) * q)], .0032, RAW.shade(r.uniform(.6, 1.2)), 3)
    for i in range(3 - n):
        a = i * 2.1
        k.ball(.033, (math.cos(a) * .042, .056, math.sin(a) * .042), Mat("ceramic", "8f8a68"), 14, squash=(1, .8, 1.35), turn=(0, i * 50, 0))
        for j in range(7):
            k.ball(.0045, (math.cos(a) * .042 + math.cos(j * 2.4) * .022, .056 + .020 + (j % 3) * .002, math.sin(a) * .042 + math.sin(j * 2.4) * .026), Mat("ceramic", "3a3024"), 5, fine=2)
    for x, z, a in ((.36, .10, 30), (-.30, .28, 110), (.05, -.38, 200)):
        k.box((.020, .002, .13), (x, .006, z), PAINT.of("dcdcd6"), (0, a, 4), bevel=0)
        k.box((.003, .003, .16), (x, .008, z), PAINT.of("b8b8b0"), (0, a, 4), bevel=0, fine=1)
    k.box((.09, .035, .12), (-.42, .020, -.12), PAINT.of("a83a2a"), (0, 25, 0), bevel=.003)
    for i in range(6):
        k.box((.008, .008, .06), (-.36 + (i % 3) * .025, .010 + (i // 3) * .007, -.02 + (i * 5 % 4) * .02), Mat("crust", "c8963a"), (0, i * 41, 0), bevel=0, fine=1)
    for i in range(6):
        k.lathe([(.03 + .01 * (i % 3), 0), (.02, .002), (0, .002)], (r.uniform(-.5, .5), .001, r.uniform(.28, .55) * (1 if i % 2 else -1)), PAINT.of("d8d8d0"), sides=9, squash=(1, .7))
