"""What hangs over the street and stands on the roofs: ads, letters, cameras, the siren, nests, and the button that does nothing.
Props like in street.py: front = +z, the ground (or the roof, or the wall's foot) at y = 0."""
import math

from kit import CAST, CHROME, CONCRETE, FABRIC, GLASS, PAINT, PLASTIC, RAW, RUST, STEEL, WOOD, ZINC, Mat, glow
from .guns import HOLE
from .outside import CEDAR, GREEN, OLD, YELLOW
from .rough import WHITE, parted
from .shops import BLACK, RED
from .street import IRON, prop
from .tools import BRASS, HEAVY, SANS, TAU, rod

CREAM = PAINT.of("e8dcb0")
TEAL = PAINT.of("1f5a5c")
NAVY = PAINT.of("1c2c44")
ORANGE = PAINT.of("d8662a")


def foot(k, r, x=0.0, z=0.0, n=4):
    """A round plate with bolts under a post."""
    k.lathe([(r, 0), (r, .014), (r * .55, .020), (r * .50, .045)], (x, 0, z), CAST, sides=18)
    for i in range(n):
        a = TAU * (i + .5) / n
        k.bolt((x + math.cos(a) * r * .78, .016, z + math.sin(a) * r * .78), .009, STEEL, fine=1)


def lattice(k, x0, x1, y0, y1, z, step, mat=STEEL, r=.016):
    """Two rails with diagonals between them."""
    for y in (y0, y1):
        rod(k, (x0, y, z), (x1, y, z), r * 1.4, mat, 6)
    m = max(int(round((x1 - x0) / step)), 1)
    for i in range(m):
        a, b = x0 + (x1 - x0) * i / m, x0 + (x1 - x0) * (i + 1) / m
        rod(k, (a, y0 if i % 2 else y1, z), (b, y1 if i % 2 else y0, z), r, mat, 5, fine=1)


# --------------------------------------------------------------------------------------------------------- at the corner
@prop("crosswalk_button", 2)
def crosswalk_button(k, n):
    """The old steel one, worn by thumbs, and the one that ticks."""
    foot(k, .095)
    rod(k, (0, .02, 0), (0, 1.32, 0), .044, ZINC if n == 0 else GREEN, 16)
    k.lathe([(.046, 0), (.040, .02), (0, .032)], (0, 1.32, 0), CAST, sides=16)
    if n == 0:
        k.cut(k.rounded(.115, .165, .018), .055, (0, 1.05, .062), STEEL, bevel=.005)
        k.lathe([(.034, 0), (.030, .008), (.027, .008), (.026, .003), (0, .003)], (0, 1.03, .089), STEEL.shade(.8), (90, 0, 0), sides=20)
        k.lathe([(.023, 0), (.021, .012), (.012, .017), (0, .018)], (0, 1.03, .091), CHROME, (90, 0, 0), sides=18)
        for x in (-.043, .043):
            for y in (.985, 1.115):
                k.screw((x, y, .090), .005)
    else:
        k.cut(k.rounded(.135, .30, .03), .070, (0, 1.05, .068), YELLOW, bevel=.008)
        k.lathe([(.056, 0), (.050, .010), (.042, .012)], (0, 1.00, .103), BLACK, (90, 0, 0), sides=24)
        k.lathe([(.040, .010), (.036, .020), (0, .024)], (0, 1.00, .101), CHROME, (90, 0, 0), sides=24)
        k.cut([(-.006, -.022), (.006, -.022), (.006, .004), (.016, .004), (0, .024), (-.016, .004), (-.006, .004)], .004, (0, 1.00, .126), BLACK, bevel=.001, fine=1)
        for i in range(5):
            k.cyl(.0035, .002, ((i - 2) * .013, 1.145, .1035), HOLE, (90, 0, 0), sides=6, bevel=0, fine=2)
        k.ball(.007, (0, 1.105, .103), glow("ff2a10", 3), 8, fine=1)
    k.box((.20, .28, .004), (0, 1.42 if n else 1.27, .050), WHITE, bevel=.001)
    y = 1.42 if n else 1.27
    k.box((.188, .268, .001), (0, y, .0523), BLACK, bevel=0, fine=2)
    k.box((.182, .262, .001), (0, y, .0528), WHITE, bevel=0, fine=2)
    k.text("PUSH BUTTON", .017, (0, y + .100, .0535), BLACK, font=HEAVY, depth=0, fine=2)
    k.text("TO CROSS", .017, (0, y + .073, .0535), BLACK, font=HEAVY, depth=0, fine=2)
    k.ball(.013, (0, y + .034, .053), BLACK, 10, squash=(1, 1, .1), fine=1)          # somebody walking
    k.tube([(.004, y + .018, .0535), (-.002, y - .022, .0535)], .010, BLACK, 5, flat=.12, fine=1)
    for s in (-1, 1):
        k.tube([(0, y - .020, .0535), (s * .014, y - .045, .0535), (s * .022, y - .072, .0535)], .0055, BLACK, 5, flat=.12, fine=1)
        k.tube([(.003, y + .014, .0535), (s * .020, y - .002, .0535), (s * .026, y - .016, .0535)], .0040, BLACK, 5, flat=.12, fine=1)
    k.text("ELM ST" if n == 0 else "WAIT FOR IT", .013, (0, y - .102, .0535), RED, font=HEAVY, depth=0, fine=2)


@parted("tree_guard", {"": [0], "__stakes": [1]})
def tree_guard(k, n):
    """Round a young tree. The tree itself is the city's."""
    if n == 0:
        for y in (.12, .95, 1.55):
            r = .27 + max(y - .95, 0) * .10
            k.lathe([(r, -.014), (r + .012, -.014), (r + .012, .014), (r, .014)], (0, y, 0), IRON, sides=24, edges=())
        for i in range(14):
            a = TAU * i / 14
            c, s = math.cos(a), math.sin(a)
            k.tube([(c * .275, 0, s * .275), (c * .275, .95, s * .275), (c * .335, 1.55, s * .335), (c * .40, 1.70, s * .40), (c * .43, 1.67, s * .43)], .0085, IRON, 6, fine=0 if i % 2 == 0 else 1)
        k.box((.20, .10, .006), (0, 1.22, .315), IRON, (6, 0, 0), bevel=.002)
        k.text("CITY OF", .018, (0, 1.245, .3215), CREAM, (6, 0, 0), font=SANS, depth=0, fine=2)
        k.text("PORT HALLOWAY", .017, (0, 1.212, .3180), CREAM, (6, 0, 0), font=HEAVY, depth=0, fine=2)
        return
    for s in (-1, 1):
        k.lathe([(0, 0), (.032, .10), (.034, 1.70), (.028, 1.72), (0, 1.72)], (s * .42, 0, 0), RAW, sides=10)
        k.tube([(s * .42, 1.35, .034), (s * .18, 1.33, .055), (0, 1.32, .065), (s * -.05, 1.32, 0), (0, 1.32, -.06), (s * .18, 1.33, -.05), (s * .42, 1.35, -.034)], .013, Mat("rubber"), 6)
    k.box((.80, .07, .022), (0, .60, -.040), RAW, bevel=.003)
    k.sheet(.30, .24, lambda u, v: .012 * math.sin(u * 9 + v * 5), (.42, 1.05, .038), Mat("bag", "2f6a4a"), (90, 0, 0), nx=6, nz=4, fine=1)
    k.box((.09, .13, .003), (-.42, 1.05, .036), WHITE, (0, 0, 5), bevel=0, fine=1)
    k.text("water me", .012, (-.42, 1.06, .038), GREEN, (0, 0, 5), font=SANS, depth=0, fine=2)


# ------------------------------------------------------------------------------------------------------ eyes, and a voice
@prop("camera_pole", 2)
def camera_pole(k, n):
    """The city watching a crossing: a dome on an arm, or a box with three eyes and its own solar panel."""
    foot(k, .17)
    k.lathe([(.075, 0), (.070, 1.0), (.050, 5.2), (0, 5.22)], (0, .02, 0), ZINC, sides=14)
    k.box((.26, .40, .17), (0, 2.6, .13), PAINT.of("c4c8c6"), bevel=.010)
    k.box((.22, .34, .006), (0, 2.6, .216), PAINT.of("b4b8b6"), bevel=.002, fine=1)
    k.pane(.11, .08, (0, 2.68, .220), "danger", fine=1)
    k.tube([(.10, 2.40, .13), (.10, 2.30, .13), (.06, 2.24, .07)], .012, BLACK, 6, fine=1)
    for y in (2.47, 2.73):
        k.lathe([(.068, -.012), (.072, 0), (.068, .012)], (0, y, 0), STEEL, sides=14, fine=2)
    if n == 0:
        k.tube([(0, 4.75, 0), (0, 4.95, .22), (0, 5.0, .55), (0, 5.0, .95)], .028, ZINC, 9)
        k.cyl(.022, .14, (0, 4.93, .92), ZINC, sides=10)
        k.lathe([(0, .20), (.07, .195), (.115, .16), (.125, .06), (.125, 0), (.105, 0)], (0, 4.70, .92), WHITE, sides=22)
        k.lathe([(.104, 0), (.100, -.045), (.078, -.085), (.042, -.108), (0, -.114)], (0, 4.70, .92), Mat("chrome", "14181a"), sides=22)
        k.box((.16, .10, .03), (0, 4.40, .05), Mat("paint", "e8e8e8"), bevel=.004, fine=1)
        k.text("PHPD", .05, (0, 2.50, .220), NAVY, font=HEAVY, depth=0, fine=2)
        return
    k.box((.70, .035, .035), (0, 4.70, .05), ZINC, bevel=.003)
    for i, x in enumerate((-.32, 0, .32)):
        k.push((x, 4.80, .10), (14, (i - 1) * 32, 0))
        k.box((.085, .085, .24), (0, 0, .04), WHITE, bevel=.010)
        k.box((.100, .010, .28), (0, .050, .06), WHITE.shade(.9), bevel=.004, fine=1)
        k.lathe([(.034, 0), (.034, .010), (.026, .010), (.022, .004), (0, .002)], (0, 0, .160), BLACK, (90, 0, 0), sides=16)
        k.ball(.018, (0, 0, .162), Mat("chrome", "20283a"), 10, squash=(1, 1, .4), fine=1)
        k.cyl(.014, .08, (0, -.06, 0), STEEL, sides=8, fine=2)
        k.pop()
    k.push((0, 5.28, -.10), (35, 180, 0))
    k.box((.72, .025, .50), (0, 0, 0), CHROME, bevel=.004)
    k.box((.68, .004, .46), (0, .0135, 0), Mat("chrome", "141c34"), bevel=0)
    for i in range(1, 6):
        k.box((.003, .001, .46), (-.34 + i * .1133, .0160, 0), STEEL, bevel=0, fine=1)
    for i in range(1, 4):
        k.box((.68, .001, .003), (0, .0160, -.23 + i * .115), STEEL, bevel=0, fine=2)
    k.pop()
    k.ball(.035, (0, 4.62, .10), glow("2a50ff", 4), 12)


@prop("siren_pole", 1)
def siren_pole(k, n):
    """Tested the first Wednesday of the month at noon. Any other time: uphill."""
    k.lathe([(.15, 0), (.145, .5), (.11, 6.9), (0, 6.92)], (0, 0, 0), OLD, sides=12)
    for i in range(9):
        y = 6.35 - i * .22 if i < 3 else 0
        if i < 3:
            for q in range(4):
                a = TAU * (q + (i % 2) * .5) / 4
                k.push((0, y - .1, 0), (0, math.degrees(a), 0))
                k.lathe(([(.055, .06), (.060, .16), (.085, .28), (.145, .40), (.21, .46), (.205, .465), (.13, .40), (.05, .27), (0, .26)] if k.lod < 2 else [(.055, .06), (.085, .28), (.21, .46), (.05, .27), (0, .26)]), (0, 0, 0), YELLOW.shade(.95) if i != 1 else CREAM, (90, 0, 0), sides=(18, 14, 6)[k.lod], least=6)
                k.pop()
    k.lathe([(.17, 0), (.17, .012), (.06, .10), (0, .11)], (0, 6.90, 0), CAST, sides=16)
    k.box((.34, .52, .20), (0, 1.75, .22), PAINT.of("c4c8c6"), bevel=.010)
    k.box((.04, .07, .02), (.12, 1.75, .328), CAST, bevel=.004, fine=1)
    rod(k, (.10, 2.0, .20), (.09, 5.7, .15), .016, ZINC, 7)
    for y in (2.6, 3.8, 5.0):
        k.box((.05, .02, .06), (.095, y, .16), STEEL, bevel=.002, fine=2)
    k.pane(.44, .56, (0, 2.45, .150), "tsunami")
    k.box((.44, .20, .004), (0, 1.34, .160), WHITE, bevel=.001)
    k.text("TEST: 1ST WEDNESDAY, NOON", .021, (0, 1.38, .1625), NAVY, font=HEAVY, depth=0, fine=1)
    k.text("ANY OTHER TIME: GO UPHILL", .021, (0, 1.31, .1625), RED, font=HEAVY, depth=0, fine=1)


# ------------------------------------------------------------------------------------------------------------- the roofs
@parted("roof_hatch", {"": [0], "__open": [1]})
def roof_hatch(k, n):
    """The way out that a roof job starts with."""
    w, d, h = .92, .92, .36
    for s in (-1, 1):
        k.box((w, h, .06), (0, h / 2, s * (d / 2 - .03)), ZINC, bevel=.004)
        k.box((.06, h, d - .12), (s * (w / 2 - .03), h / 2, 0), ZINC, bevel=.004)
        k.box((w + .16, .012, .10), (0, .008, s * (d / 2 + .04)), Mat("rubber", "2a2a2a"), bevel=.003, fine=1)
        k.box((.10, .012, d + .16), (s * (w / 2 + .04), .009, 0), Mat("rubber", "2a2a2a"), bevel=.003, fine=1)
    k.push((0, h + .01, -d / 2), (-68 if n else 0, 0, 0))
    k.box((w + .07, .07, d + .07), (0, .035, d / 2), PAINT.of("8a9290"), bevel=.012)
    k.box((w - .30, .012, d - .30), (0, .075, d / 2), PAINT.of("8a9290").shade(.94), bevel=.005, fine=1)
    k.tube([(-.10, .05, d + .04), (-.10, .05, d + .09), (.10, .05, d + .09), (.10, .05, d + .04)], .010, STEEL, 7)
    if n:
        k.box((w - .12, .010, d - .12), (0, -.006, d / 2), YELLOW, bevel=.002)
        k.text("CLOSE ME", .085, (0, -.013, d / 2), BLACK, (90, 0, 0), font=HEAVY, depth=0, fine=1)
    k.pop()
    for s in (-1, 1):
        k.cyl(.018, .10, (s * .30, h + .015, -d / 2 - .015), STEEL, (0, 0, 90), sides=8, fine=2)
    if n:
        k.box((w - .12, .010, d - .12), (0, .012, 0), HOLE, bevel=0)
        rod(k, (.38, .28, -.10), (.38, h + .56, -.24), .011, CHROME, 8)
        rod(k, (.38, .22, -.09), (.38, h + .25, -.18), .018, BLACK, 8)
        for s in (-1, 1):
            rod(k, (s * .20, .03, .36), (s * .20, h + .30, .36), .016, YELLOW, 8)
        for y in (.10, .30):
            rod(k, (-.20, y, .36), (.20, y, .36), .012, YELLOW, 7)
    else:
        k.box((.05, .055, .02), (.18, .30, d / 2 + .012), BRASS, bevel=.004)
        k.tube([(.165, .325, d / 2 + .012), (.165, .365, d / 2 + .012), (.195, .365, d / 2 + .012), (.195, .325, d / 2 + .012)], .005, CHROME, 7, fine=1)


@prop("pigeon_spikes", 1)
def pigeon_spikes(k, n):
    """1.2 m of a ledge nobody may sit on, and a nest built out of a second set."""
    k.box((1.20, .008, .045), (0, .004, 0), PLASTIC.of("c8ccc8"), bevel=.001)
    for i in range(30):
        x = -.58 + i * .04
        for j, a in enumerate((-42, 0, 42)):
            if (i * 3 + j) % 17 == 5:
                continue
            r = math.radians(a)
            rod(k, (x + j * .006, .006, 0), (x + j * .006 + k.r.uniform(-.006, .006), .006 + .11 * math.cos(r), .11 * math.sin(r)), .0011, STEEL, 3, fine=0 if i % 2 == 0 else 1)
    for i in range(34):
        a, r = k.r.uniform(0, TAU), k.r.uniform(.05, .085)
        c, s = math.cos(a), math.sin(a)
        l = k.r.uniform(.04, .08)
        x, y, z = .30 + c * r, .020 + k.r.uniform(0, .045), s * r
        rod(k, (x + s * l, y, z - c * l), (x - s * l, y + k.r.uniform(-.01, .015), z + c * l), .0022, RAW.shade(k.r.uniform(.5, 1.0)) if i % 5 else STEEL, 3, fine=0 if i % 3 == 0 else 1)
    for s in (-1, 1):
        k.ball(.016, (.30 + s * .017, .034, s * .006), PAINT.of("e8e4d8"), 10, squash=(1, .8, .8))


@parted("birdhouse", {"": [0], "__feeder": [1], "__osprey": [2]})
def birdhouse(k, n):
    """On a post in a yard; seed for whoever; and the platform the harbor put up so the osprey leaves the crane alone."""
    if n == 2:
        k.lathe([(.14, 0), (.12, 6.0), (0, 6.02)], (0, 0, 0), OLD, sides=12)
        for s in (-1, 1):
            k.box((1.10, .09, .05), (0, 5.90, s * .13), OLD.shade(.8), bevel=.005)
            k.box((.05, .09, 1.10), (s * .13, 5.99, 0), OLD.shade(.8), bevel=.005)
            rod(k, (s * .11, 5.25, 0), (s * .50, 5.88, 0), .022, OLD, 6)
        for i in range(8):
            k.box((1.12, .025, .125), (0, 6.05, -.49 + i * .14), OLD.shade(k.r.uniform(.8, 1.1)), bevel=.003)
        for i in range(90):
            a, r = k.r.uniform(0, TAU), k.r.uniform(.24, .47)
            c, s = math.cos(a), math.sin(a)
            l, y = k.r.uniform(.18, .36), 6.09 + (k.r.uniform(0, .30)) * (r / .47)
            w = k.r.uniform(-.25, .25)
            rod(k, (c * r + s * l, y, s * r - c * l), (c * (r + w * .3) - s * l, y + k.r.uniform(-.06, .08), s * (r + w * .3) + c * l), k.r.uniform(.006, .013), RAW.shade(k.r.uniform(.4, .95)), 4, fine=0 if i % 3 == 0 else 1 if i % 3 == 1 else 2)
        k.lathe([(.40, 0), (.36, .20), (.18, .16), (0, .14)], (0, 6.06, 0), RAW.of("5a4632"), sides=14)
        k.tube([(.25, 6.30, .30), (.36, 6.10, .50), (.33, 5.75, .56), (.38, 5.55, .54)], .009, PAINT.of("2a8ac0"), 5, fine=1)      # a piece of net rope
        k.box((.30, .20, .004), (0, 2.0, .137), WHITE, bevel=.001)
        k.text("OSPREY NEST", .028, (0, 2.04, .1395), NAVY, font=HEAVY, depth=0, fine=1)
        k.text("they were here first", .017, (0, 1.97, .1395), NAVY, font=SANS, depth=0, fine=1)
        return
    k.box((.075, 1.60, .075), (0, .80, 0), CEDAR.shade(.75), bevel=.005)
    k.box((.30, .024, .30), (0, 1.61, 0), CEDAR.shade(.8), bevel=.004)
    if n == 0:
        c = PAINT.of("9a3a2c")
        k.cut([(-.10, 0), (.10, 0), (.10, .17), (0, .27), (-.10, .17)], .20, (0, 1.62, 0), c, bevel=.003)
        for s in (-1, 1):
            k.box((.19, .014, .28), (s * .066, 1.835, .01), CEDAR.shade(.6), (0, 0, -45 * s), bevel=.003)
            for j in range(4):
                k.box((.19, .003, .004), (s * .072, 1.842, -.09 + j * .065), HOLE, (0, 0, -45 * s), bevel=0, fine=2)
        k.lathe([(.028, 0), (.028, .006), (.021, .006)], (0, 1.745, .100), WHITE, (90, 0, 0), sides=18)
        k.cyl(.021, .003, (0, 1.745, .1015), HOLE, (90, 0, 0), sides=18, bevel=0)
        rod(k, (0, 1.695, .10), (0, 1.695, .155), .005, WOOD, 7)
        k.text("NO. 1", .020, (0, 1.655, .1012), WHITE, font=HEAVY, depth=0, fine=1)
        for s in (-1, 1):                                     # shutters, because somebody had time
            k.box((.020, .055, .004), (s * .062, 1.745, .1015), GREEN, bevel=.001, fine=1)
        return
    for x in (-.10, .10):
        for z in (-.10, .10):
            k.box((.016, .24, .016), (x, 1.74, z), CEDAR, bevel=.002)
    for s in (-1, 1):
        k.box((.27, .02, .018), (0, 1.635, s * .135), CEDAR, bevel=.002)
        k.box((.018, .02, .27), (s * .135, 1.635, 0), CEDAR, bevel=.002)
        k.box((.21, .014, .36), (s * .085, 1.90, 0), CEDAR.shade(.6), (0, 0, -32 * s), bevel=.003)
        k.box((.20, .20, .003), (0, 1.74, s * .085), GLASS, bevel=0)
    k.box((.17, .13, .16), (0, 1.69, 0), RAW.of("a8864a"), bevel=.004)
    for i in range(40):
        k.ball(.004, (k.r.uniform(-.12, .12), 1.627, k.r.uniform(-.12, .12)), RAW.of("caa45a").shade(k.r.uniform(.6, 1.1)), 5, squash=(1, .6, 1), fine=2 if i % 4 else 1)


# ------------------------------------------------------------------------------------------------------------ paid space
@parted("billboard", {"": [0, 1, 2], "__peeled": [3], "__small": [4, 5]})
def billboard(k, n):
    """Six meters by three on legs, lit from below; a peeled one; and the small one on a wall."""
    small = n > 3
    w, h, y0 = (2.4, 1.5, 1.1) if small else (6.0, 3.0, 3.4)
    y = y0 + h / 2
    if small:
        for s in (-1, 1):
            k.box((.09, y0 + h, .09), (s * .95, (y0 + h) / 2, -.07), CEDAR.shade(.7), bevel=.006)
    else:
        for x in (-2.0, 2.0):
            k.lathe([(.16, 0), (.15, y0 + h * .75), (0, y0 + h * .75 + .01)], (x, 0, -.34), CAST, sides=14)
            k.cyl(.26, .10, (x, .05, -.34), CONCRETE, sides=18)
        for q in (y0 + .35, y0 + h - .5):
            k.box((w * .98, .12, .10), (0, q, -.16), STEEL, bevel=.004)
        for i in range(7):
            k.box((.05, h * .96, .05), (-w / 2 + .1 + i * (w - .2) / 6, y, -.09), STEEL.shade(.9), bevel=.002, fine=1)
        k.box((w, .035, .62), (0, y0 - .22, .34), STEEL.shade(.85), bevel=.004)        # the catwalk
        for i in range(24):
            k.box((.020, .006, .58), (-w / 2 + .15 + i * .248, y0 - .20, .34), HOLE, bevel=0, fine=2)
        for i in range(5):
            x = -w / 2 + .3 + i * (w - .6) / 4
            rod(k, (x, y0 - .24, .62), (x, y0 - .24, -.12), .022, STEEL, 6, fine=1)
        for x in (-1.9, 0, 1.9):                                                           # lamps that look up at it
            k.tube([(x, y0 - .20, .55), (x, y0 - .10, .85), (x, y0 + .02, 1.02)], .020, STEEL, 7)
            k.box((.34, .10, .16), (x, y0 + .05, 1.03), CAST, (-52, 0, 0), bevel=.010)
            k.box((.30, .004, .12), (x, y0 + .088, .985), glow("fff0cc", 2.2), (-52, 0, 0), bevel=0)
    f = GREEN.shade(.7) if not small else CEDAR.shade(.8)
    k.box((w, h, .05), (0, y, -.03), f.shade(.8), bevel=.003)
    for s in (-1, 1):
        k.box((w + .12, .09, .10), (0, y + s * (h / 2 + .02), .0), f, bevel=.008)
        k.box((.09, h + .12, .10), (s * (w / 2 + .02), y, .0), f, bevel=.008)
    z = .0
    face = lambda c: k.box((w - .06, h - .06, .004), (0, y, z), c, bevel=0)
    def T(s, high, x, yy, c, font=HEAVY, **kw):
        if k.lod < 2 or high > (.10 if small else .25):
            k.text(s, high, (x, y + yy, z + .0095), c, font=font, depth=0, **kw)
    if n == 0:                                                   # a lawyer
        face(PAINT.of("f0c818"))
        k.box((w - .06, .62, .002), (0, y - 1.16, z + .004), BLACK, bevel=0)
        T("HURT? NOT YOUR FAULT.", .36, 0, .98, BLACK, width=5.5)
        T("PROBABLY.", .54, 0, .27, RED)
        T("ORLOV & ORLOV, ATTORNEYS", .22, 0, -.40, BLACK)
        T("555-0142", .34, 0, -1.16, YELLOW)
    elif n == 1:                                                 # a beer, a mountain
        face(PAINT.of("27506a"))
        k.cut([(-2.9, -1.4), (2.9, -1.4), (2.9, -.60), (1.9, .10), (1.25, -.25), (.2, .95), (-.9, -.10), (-1.5, .25), (-2.9, -.8)], .003, (0, y, z + .003), PAINT.of("3f7088"), bevel=0)
        k.cut([(.2, .95), (.62, .47), (.40, .52), (.25, .36), (.05, .50), (-.12, .38), (-.24, .53)][::-1], .003, (0, y, z + .005), WHITE, bevel=0)
        k.cut([(-2.9, -1.4), (2.9, -1.4), (2.9, -1.0), (1.4, -.75), (-.5, -.95), (-2.9, -.65)], .003, (0, y, z + .006), PAINT.of("18323e"), bevel=0)
        T("IT'S RAINING. AGAIN.", .30, -.35, 1.13, WHITE, width=4.6)
        T("SLACKWATER LAGER", .44, 0, -1.10, CREAM, width=5.4)
        k.cyl(.34, 1.55, (2.30, y + .28, .20), PAINT.of("b8322a"), sides=26, bevel=.02)            # the can sticks out
        k.lathe([(.34, 0), (.30, .07), (.29, .08), (.28, .06), (0, .06)], (2.30, y + 1.055, .20), CHROME, sides=26)
        k.lathe([(.29, 0), (.34, .06)], (2.30, y - .54, .20), CHROME, sides=26, fine=1)
        k.lathe([(.343, 0), (.343, .30)], (2.30, y + .20, .20), CREAM, sides=26, fine=1)
        k.text("SLACK", .13, (2.30, y + .35, .546), RED, font=HEAVY, depth=0, fine=1)
    elif n == 2:                                                 # the city talks to itself
        face(PAINT.of("16343c"))
        T("SEE SOMETHING?", .50, 0, .75, WHITE, width=5.4)
        T("SO DID THE CAMERA.", .40, 0, .05, PAINT.of("6ad0c0"), width=5.4)
        k.box((5.2, .02, .002), (0, y - .45, z + .004), WHITE, bevel=0)
        T("CITY OF PORT HALLOWAY  .  OFFICE OF PUBLIC CALM", .16, 0, -.80, CREAM, SANS, width=5.2)
        T("not a threat", .13, 1.95, -1.16, WHITE, SANS)
    elif n == 3:                                                 # three ads under each other
        face(OLD.of("9a917c"))
        for x, yy, a, b, c in ((-1.55, .35, 2.7, 2.1, "2f5a7a"), (1.2, -.2, 3.2, 2.3, "b85a30"), (.1, .75, 2.2, 1.2, "d8cfa8")):
            o = [(-a / 2, -b / 2)]
            for i in range(9):
                o.append((-a / 2 + a * (i + 1) / 10, -b / 2 + k.r.uniform(-.10, .14)))
            o.append((a / 2, -b / 2))
            for i in range(6):
                o.append((a / 2 + k.r.uniform(-.14, .06), -b / 2 + b * (i + 1) / 7))
            o.append((a / 2, b / 2))
            for i in range(9):
                o.append((a / 2 - a * (i + 1) / 10, b / 2 + k.r.uniform(-.14, .04)))
            o.append((-a / 2, b / 2))
            k.cut(o, .004, (x, y + yy, z + .004), PAINT.of(c), bevel=0)
        T("FOR LEASE", .42, 1.2, -.05, CREAM)
        T("...OME TO CASCA", .26, -1.5, .55, WHITE, width=2.4)
        T("555-01", .24, 1.25, -.62, CREAM, SANS, fine=2)
        for x, l in ((-2.5, .7), (-.35, .9), (2.35, .55), (.55, .4)):     # strips hanging off
            k.tube([(x, y + .5, .012), (x + .02, y + .5 - l * .5, .05), (x - .05, y + .5 - l, .16), (x - .02, y + .42 - l, .24)], [.10, .11, .08, .03], OLD.of("c8bfa4"), 6, flat=.06, fine=2)
        k.pane(1.5, 1.1, (-1.7, y - .65, z + .010), "tag_3")
    elif n == 4:
        face(CREAM)
        T("MARLO'S CRAB SHACK", .15, 0, .54, RED, width=2.15)
        T("ALL YOU CAN CARRY", .105, 0, .30, NAVY, width=2.1)
        for s in (-1, 1):                                        # a crab, more or less
            for i in range(4):
                a = math.radians(-30 + i * 24)
                k.tube([(s * .20, y - .22, .006), (s * (.20 + .17 * math.cos(a) + .05), y - .19 + .10 * math.sin(a) + .05, .010), (s * (.20 + .30 * math.cos(a)), y - .27 + .24 * math.sin(a) - .05, .006)], .013, RED, 5, flat=.3)
            k.tube([(s * .17, y - .13, .008), (s * .33, y - .02, .010), (s * .30, y + .10, .010)], .020, RED, 6, flat=.3)
            k.cut([(-.05, 0), (.05, 0), (.075, .10), (.02, .06), (-.03, .13), (-.07, .07)], .010, (s * .30, y + .07, .008), RED, bevel=.002)
            k.ball(.018, (s * .06, y - .06, .010), BLACK, 8)
        k.ball(.23, (0, y - .20, .004), RED, 20, squash=(1, .62, .10))
        T("PIER 9, UNTIL THEY RUN OUT", .072, 0, -.60, NAVY, SANS)
    else:
        face(WHITE.shade(.95))
        T("LOT FOR SALE", .24, 0, .38, RED, width=2.1)
        T("3.2 ACRES, ZONED HARBOR", .085, 0, .06, BLACK, SANS)
        T("HALLOWAY LAND & TITLE", .115, 0, -.26, NAVY, width=2.0)
        T("555-0178", .16, 0, -.54, BLACK)
        k.box((1.30, .30, .003), (.35, y + .10, z + .012), RED, (0, 0, 14), bevel=0)
        k.text("SOLD (AGAIN)", .13, (.35, y + .10, z + .0145), WHITE, (0, 0, 14), font=HEAVY, depth=0, width=1.2, fine=2)


@parted("roof_sign", {"": [0], "__dark": [1]})
def roof_sign(k, n):
    """Letters on a frame on a roof, 6 m of them. The dark one has lost two."""
    s, w = ("HOTEL", 5.2) if n == 0 else ("CANNERY", 6.4)
    lattice(k, -w / 2, w / 2, .35, 1.25, -.12, .55, RUST if n else CAST)
    lattice(k, -w / 2, w / 2, 1.25, 2.30, -.12, .55 if k.lod == 0 else 1.1, RUST if n else CAST)
    m = 5
    for i in range(m):
        x = -w / 2 + i * w / (m - 1)
        rod(k, (x, 0, -.12), (x, 2.45, -.12), .030, CAST, 8)
        rod(k, (x, .02, -1.35), (x, 2.10, -.14), .024, CAST, 7)
        rod(k, (x, .05, -.12), (x, .05, -1.35), .020, CAST, 6, fine=1)
        for z in (-.12, -1.35):
            k.box((.22, .05, .22), (x, .025, z), CONCRETE, bevel=.006, fine=1)
    step = w / len(s)
    for i, c in enumerate(s):
        x = -w / 2 + (i + .5) * step
        if n and i == 3:
            continue                                             # fell in 1987, on a Buick
        t = (0, 0, -11) if n and i == 5 else (0, 0, 0)
        yy = 1.38 - (.12 if n and i == 5 else 0)
        k.text(c, 1.50, (x, yy, 0), RED if n == 0 else RUST.of("9a5a3a"), t, font=HEAVY, depth=.14, width=step * .86, res=3 if k.lod == 0 else 1)
        k.text(c, 1.40, (x, yy, .080), CREAM if n == 0 else OLD.of("a89a84"), t, font=HEAVY, depth=.004, width=step * .80)
        if n == 0:
            for q in range(5):                                   # bulbs up the middle of the letters
                k.lathe([(.030, 0), (.020, .018), (0, .026)], (x + step * (-.26, -.28, 0, -.20, -.20)[i], .82 + q * .28, .10), glow("ffd890", 3.5), (90, 0, 0), sides=8, least=5, fine=0 if q % 2 == 0 else 1)
    k.box((.40, .55, .20), (-w / 2 + .5, .55, -.32), PAINT.of("7a807c"), bevel=.010, fine=1)
    k.tube([(-w / 2 + .5, .30, -.32), (-w / 2 + .5, .06, -.36), (-w / 2 + .5, .04, -1.3)], .016, BLACK, 6, fine=1)


@prop("barber_pole", 1)
def barber_pole(k, n):
    """On the wall by the door, turning since 1961."""
    k.box((.15, .70, .02), (0, .40, .01), CHROME, bevel=.004)
    for y in (.13, .67):
        k.box((.06, .035, .09), (0, y, .055), CHROME, bevel=.005)
    k.lathe([(0, -.045), (.030, -.040), (.062, -.012), (.070, 0), (.070, .045), (.058, .055)], (0, .125, .12), CHROME, sides=24)
    k.lathe([(.058, 0), (.070, .010), (.070, .050), (.062, .062), (.050, .085), (.022, .110), (.016, .125), (.024, .140), (0, .160)], (0, .625, .12), CHROME, sides=24)
    k.cyl(.047, .46, (0, .40, .12), WHITE, sides=24, bevel=0)
    for j, c in enumerate((RED, PAINT.of("24508a"))):
        for q in (0, 1):
            p = []
            for i in range(37):
                a = TAU * (i / 36 * 2.0 + j * .25 + q * .5)
                p.append((math.cos(a) * .0475, .175 + .45 * i / 36, .12 + math.sin(a) * .0475))
            v, f = [], []
            for x, y, z in p:                                    # bands, not ropes
                v += [(x, y - .018, z), (x, y + .018, z)]
            for i in range(36):
                f.append((i * 2 + 1, i * 2 + 3, i * 2 + 2, i * 2))
                f.append((i * 2, i * 2 + 2, i * 2 + 3, i * 2 + 1))
            k.add([(x * 1.012, y, .12 + (z - .12) * 1.012) for x, y, z in v], f, c)
    k.lathe([(.057, 0), (.057, .45)], (0, .175, .12), GLASS, sides=24)


@parted("banner", {"": [0], "__pole": [1, 2]})
def banner(k, n):
    """Over the street, 7 m, between two hooks; and the pairs on the lamp posts."""
    if n == 0:
        w, h = 7.0, .95
        wave = lambda x: .10 * math.sin((x / w + .5) * 5.5 + .8) + .03 * math.sin((x / w + .5) * 15 + 2)
        m = (36, 18, 8)[k.lod]
        v, f = [], []
        for i in range(m + 1):
            x = -w / 2 + w * i / m
            v += [(x, 5.6 - h / 2 - .02 * math.sin(i * 1.3), wave(x)), (x, 5.6 + h / 2, wave(x))]
        o = len(v)
        v += [(x, y, z - .004) for x, y, z in v]
        for i in range(m):
            q = i * 2
            f += [(q, q + 2, q + 3, q + 1), (o + q, o + q + 1, o + q + 3, o + q + 2)]
        k.add(v, f, FABRIC.of("1f4f7a"), angle=60)
        for s in (-1, 1):
            for q in (-1, 1):
                k.tube([(s * w / 2, 5.6 + q * h * .48, wave(s * w / 2)), (s * 4.4, 5.85 + q * .30, 0)], .008, FABRIC.of("d8d4c8"), 5)
        def on(s, high, y, mat, wide):                          # letters that follow the cloth
            l = len(s)
            for i, ch in enumerate(s):
                if ch == " ":
                    continue
                x = -wide / 2 + wide * (i + .5) / l
                for side in (1, -1) if k.lod < 2 or high > .2 else ():
                    at = x * side
                    g = math.degrees(math.atan((wave(at + .05) - wave(at - .05)) / .1))
                    k.text(ch, high, (at, y, wave(at) + (.012 if side > 0 else -.016)), mat, (0, -g if side > 0 else 180 - g, 0), font=HEAVY, depth=0, res=2)
        on("SALMON DAYS", .40, 5.72, CREAM, 5.4)
        on("PIER 9  SEPT 12-14  BRING BOOTS", .15, 5.28, WHITE, 5.8)
        return
    m = n - 1
    c = (TEAL, ORANGE)[m]
    for y in (.02, 1.38):
        rod(k, (0, y, 0), (.62, y, 0), .012, IRON, 8)
        k.ball(.020, (.62, y, 0), IRON, 10)
        k.box((.05, .07, .10), (0, y, 0), CAST, bevel=.005)
    k.box((.52, 1.34, .006), (.33, .70, 0), c, bevel=.001)
    for side in (1, -1):
        z, t = side * .0045, (0, 0 if side > 0 else 180, 0)
        k.box((.46, .012, .002), (.33, 1.24, z), CREAM, bevel=0, fine=1)
        k.box((.46, .012, .002), (.33, .16, z), CREAM, bevel=0, fine=1)
        if m == 0:                                               # a wave and a gull
            for q in range(3):
                k.tube([(.33 - .20 + i * .04, .50 + q * .11 + .028 * math.sin(i * 1.25 + q), z) for i in range(11)], .013, CREAM, 5, flat=.12)
            k.tube([(.20, .98, z), (.27, 1.05, z), (.33, .99, z), (.39, 1.05, z), (.46, .98, z)], .011, WHITE, 5, flat=.15)
            k.text("HARBOR", .070, (.33, .33, z + side * .001), CREAM, t, font=HEAVY, depth=0)
            k.text("DISTRICT", .050, (.33, .235, z + side * .001), CREAM, t, font=SANS, depth=0)
        else:
            k.cut([(math.cos(TAU * i / 24) * (.17 if i % 2 else .115), math.sin(TAU * i / 24) * (.17 if i % 2 else .115)) for i in range(24)], .002, (.33, .86, z), CREAM, bevel=0)
            k.cyl(.080, .003, (.33, .86, z + side * .0005), c, (90, 0, 0), sides=20, bevel=0)
            k.text("SUN", .125, (.33, .47, z + side * .001), CREAM, t, font=HEAVY, depth=0)
            k.text("expected", .048, (.33, .33, z + side * .001), CREAM, t, font=SANS, depth=0)
            k.text("JULY", .062, (.33, .23, z + side * .001), CREAM, t, font=HEAVY, depth=0)


@prop("cart_corral", 1)
def cart_corral(k, n):
    """Where the carts should be."""
    for s in (-1, 1):
        k.tube([(s * .78, 0, 1.55), (s * .78, .85, 1.55), (s * .78, .95, 1.45), (s * .78, .95, -1.45), (s * .78, .85, -1.55), (s * .78, 0, -1.55)], .026, ZINC, 10)
        rod(k, (s * .78, .50, 1.55), (s * .78, .50, -1.55), .020, ZINC, 8)
        rod(k, (s * .78, .14, 1.55), (s * .78, .14, -1.55), .020, ZINC, 8)
        for z in (-1.55, 0, 1.55):
            k.box((.13, .012, .13), (s * .78, .006, z), STEEL, bevel=.002, fine=1)
            if z == 0:
                rod(k, (s * .78, 0, 0), (s * .78, .95, 0), .022, ZINC, 8)
        k.box((.012, .34, 1.30), (s * .806, .72, 0), GREEN, bevel=.003)
        k.text("CARTS LIVE HERE", .105, (s * .8135, .74, 0), WHITE, (0, 90 * s, 0), font=HEAVY, depth=0, fine=1, width=1.2)
    k.tube([(-.78, .95, -1.45), (-.78, 2.15, -1.52), (-.70, 2.25, -1.52), (.70, 2.25, -1.52), (.78, 2.15, -1.52), (.78, .95, -1.45)], .024, ZINC, 9)
    k.box((1.30, .42, .02), (0, 2.0, -1.52), GREEN, bevel=.004)
    k.text("THANK YOU", .13, (0, 2.06, -1.508), WHITE, font=HEAVY, depth=0)
    k.text("for walking eleven steps", .055, (0, 1.89, -1.508), CREAM, font=SANS, depth=0, fine=1)
    rod(k, (-.78, .14, -1.55), (.78, .14, -1.55), .022, ZINC, 8)
