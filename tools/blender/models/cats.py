"""Cats. They came with the shop. y = 0 is what they lie on, they look along +z."""
import math

from kit import FABRIC, PAINT, Mat, glow
from . import model
from .tools import BLACK, TAU

PINK = PAINT.of("d08a86")
#        fur, belly and paws, stripes, eyes
COATS = [("b8702c", "d8a468", "8a4a18", "b0a030"), ("1a1a1c", "1a1a1c", None, "c8b838"), ("1c1c1f", "e8e6e0", None, "5aa040"), ("77736c", "a8a49a", "3c3a38", "9ab040"), ("e0dcd2", "ece8e0", "b8702c", "5a90b8"), ("c8b090", "5a4030", None, "4a8ac8")]


def fur(c):
    return Mat("leather", c, wear=0)


def spine(k, path, mat, sides=16, fine=0):
    """A body: [(x, y, z, r)] made round between the points."""
    n = (4, 2, 1)[k.lod]
    q = [path[0]] + list(path) + [path[-1]]
    out = []
    for i in range(1, len(q) - 2):
        for j in range(n):
            t = j / n
            out.append([.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3) for a, b, c, d in zip(*q[i - 1:i + 3])])
    out.append(list(path[-1]))
    k.tube([p[:3] for p in out], [max(p[3], .002) for p in out], mat, sides, fine=fine)


def head(k, at, coat, turn=(0, 0, 0), shut=False, size=1.0):
    f, b, s, e = coat
    k.push(at, turn, size)
    k.ball(.056, (0, 0, 0), fur(f), 18, squash=(1.06, .92, .98))
    for x in (-1, 1):
        k.ball(.020, (x * .016, -.018, .044), fur(b), 10, squash=(1.1, .85, 1))                    # cheeks
        k.loft([[(x * .012, .034, .016), (x * .050, .022, .008), (x * .034, .026, -.012)][::x], [(x * .036, .082, .004), (x * .039, .082, .003), (x * .037, .081, .001)][::x]], fur(f))
        k.loft([[(x * .019, .038, .0165), (x * .044, .029, .0115), (x * .034, .030, .008)][::x], [(x * .036, .073, .0075), (x * .038, .073, .007), (x * .037, .072, .006)][::x]], PINK, fine=1)
        if shut:
            k.tube([(x * .034, .008, .044), (x * .024, .001, .0515), (x * .013, .007, .0525)], .0016, BLACK, 4, fine=1)
        else:
            k.ball(.0115, (x * .023, .008, .0445), PAINT.of(e), 10, squash=(1, 1, .6))
            k.ball(.0065, (x * .0235, .008, .0500), PAINT.of("08080a"), 8, squash=(.5, 1.25, .5), fine=1)
        for i in range(3):
            k.tube([(x * .022, -.016 + i * .003, .058), (x * .075, -.024 + i * .013, .048)], .0006, PAINT.of("e8e8e4"), 3, fine=1)
    k.ball(.0065, (0, -.006, .0610), PINK if f != "1a1a1c" else BLACK, 8, squash=(1.2, .8, .8))
    k.ball(.014, (0, -.034, .040), fur(b), 8, squash=(1.1, .7, 1), fine=1)
    if s:
        for x in (-.018, 0, .018):
            k.tube([(x, .030, .043), (x * 1.1, .046, .026), (x * 1.1, .051, .004)], .0032, fur(s), 5, fine=1)
    k.pop()


def stripes(k, spots, c):
    """Bands over the back: [(x, y, z, r, turn about y)], half rings."""
    if c:
        for x, y, z, r, t in spots:
            k.tube([(math.cos(a) * r, math.sin(a) * r, 0) for a in [math.radians(20 + 140 * i / 8) for i in range(9)]], [.002, .005, .007, .008, .008, .008, .007, .005, .002], fur(c), 5, at=(x, y, z), turn=(0, t, 0), flat=.6, fine=1)


@model("furniture", "cat", 6)
def cat(k, n):
    """Loaf, comma, statue, puddle, statue again, and one that has seen something."""
    coat = COATS[n]
    f, b, s, e = coat
    F, B = fur(f), fur(b)
    if n in (0, 5):                                           # loaf
        spine(k, [(0, .075, -.175, .035), (0, .092, -.145, .080), (0, .100, -.07, .098), (0, .098, .03, .090), (0, .105, .10, .074), (0, .12, .145, .045)], F)
        k.box((.15, .03, .25), (0, .016, -.03), F, bevel=.014)
        for x in (-1, 1):
            k.ball(.066, (x * .055, .068, -.085), F, 14, squash=(.75, 1, 1.25))
            k.ball(.020, (x * .030, .018, .135), B, 10, squash=(1, .8, 1.3))
        spine(k, [(.02, .035, -.17, .022), (.10, .026, -.15, .022), (.125, .024, -.05, .020), (.112, .022, .05, .017), (.08, .020, .10, .010)], fur(s) if s else (F if n == 0 else B))
        stripes(k, [(0, .105, z, r, 0) for z, r in ((-.13, .084), (-.085, .096), (-.035, .096), (.015, .092), (.06, .083))], s)
        head(k, (0, .205, .145), coat, (4, (0, 24)[n == 5], 0), shut=n == 0)
    elif n == 1:                                              # curled up
        pts = []
        for i in range(9):
            a = math.radians(-60 + 285 * i / 8)
            pts.append((math.cos(a) * .088, (.060, .072, .080, .082, .078, .072, .066, .060, .052)[i], math.sin(a) * .088, (.040, .066, .080, .082, .076, .068, .062, .056, .040)[i]))
        spine(k, pts, F)
        k.ball(.075, (0, .045, 0), F, 14, squash=(1, .7, 1))
        spine(k, [(.05, .035, -.13, .022), (.135, .028, -.07, .022), (.155, .026, .03, .020), (.11, .026, .12, .018), (.02, .026, .155, .011)], F)
        head(k, (.045, .075, .098), coat, (18, 35, -24), shut=True)
        k.ball(.020, (.0, .022, .135), F, 10, squash=(1.5, .7, 1))
    elif n in (2, 4):                                         # bolt upright
        spine(k, [(0, .055, -.115, .045), (0, .085, -.085, .088), (0, .135, -.045, .088), (0, .20, .005, .070), (0, .255, .035, .052), (0, .295, .045, .040)], F)
        k.ball(.052, (0, .195, .042), B, 14, squash=(.95, 1.45, .75))
        for x in (-1, 1):
            k.ball(.062, (x * .062, .060, -.055), F, 14, squash=(.7, .95, 1.2))
            k.ball(.021, (x * .070, .016, .030), B, 10, squash=(.95, .75, 1.7))
            spine(k, [(x * .034, .185, .035, .028), (x * .032, .10, .058, .020), (x * .030, .03, .066, .017)], F)
            k.ball(.021, (x * .030, .017, .078), B, 10, squash=(.95, .75, 1.35))
        spine(k, [(.02, .03, -.15, .022), (.10, .022, -.13, .021), (.135, .020, -.03, .019), (.11, .020, .07, .016), (.03, .020, .12, .010)], fur(s) if s else F)
        if s:                                                 # patches
            k.ball(.058, (.038, .135, -.085), fur(s), 12, squash=(.75, 1, .8))
            k.ball(.045, (-.045, .19, -.015), fur("2a2624"), 12, squash=(.7, 1, .9))
        head(k, (0, .335, .062), coat, (0, (0, -30)[n == 4], 0))
        k.tube(k.arc(.044, 0, 360, 18, "xz", (0, .292, .046)), .0045, PAINT.of(("c02420", "2456a0")[n == 4]), 6, close=True)
        k.cyl(.009, .003, (0, .278, .092), Mat("chrome", "d0a040"), (90, 0, 0), 10, fine=1)
    else:                                                     # poured out on its side
        spine(k, [(-.21, .055, -.01, .045), (-.17, .062, 0, .070), (-.09, .066, .01, .076), (.02, .062, .01, .070), (.11, .058, .0, .062), (.17, .055, -.005, .042)], F)
        k.ball(.060, (-.05, .045, .050), B, 14, squash=(2.1, .72, .6))
        for x, z, l in ((-.17, .05, .16), (-.13, .06, .14), (.08, .05, .15), (.12, .04, .17)):
            spine(k, [(x, .030, z, .026), (x + (.03 if x > 0 else -.02), .024, z + l * .5, .018), (x + (.05 if x > 0 else -.01), .020, z + l, .015)], F)
            k.ball(.019, (x + (.052 if x > 0 else -.009), .020, z + l + .010), B, 10, squash=(1, .85, 1.3))
        spine(k, [(-.19, .055, -.01, .026), (-.27, .034, -.05, .022), (-.33, .024, -.07, .020), (-.39, .020, -.03, .018), (-.43, .018, .05, .010)], fur(s))
        stripes(k, [(x, .064, .005, r, 90) for x, r in ((-.17, .070), (-.12, .075), (-.07, .076), (-.02, .073), (.03, .070), (.08, .066))], s)
        head(k, (.225, .062, .015), coat, (0, 20, -72))
