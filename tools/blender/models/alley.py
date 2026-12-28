"""The shooting range at the end of a pier (src/combat/range.gd): the long bench, a roof over it, sandbags, what the dummies stand
behind, how far it is, and what stops the bullets. y = 0 is the ground."""
import math
import os

from kit import CONCRETE, PAINT, RAW, ROOT, RUBBER, WOOD, Mat, glow
from .street import prop

LETTERS = os.path.join(ROOT, "assets", "fonts", "BarlowSemiCondensed-SemiBold.ttf")      # the game's own, so any machine can build these
TIMBER = WOOD.of("a87c4c")
OLD = RAW.of("b89a70")
GALV = Mat("steel", "8c9094", wear=.3)
IRON = PAINT.of("2a2e30")
RED = PAINT.of("9c2a20")
CREAM = PAINT.of("d8d2be")
OLIVE = PAINT.of("4a5232")
SACK = Mat("fabric", "8c7a58", wear=.2)
MAT = RUBBER.of("1c1e20")


def ammo(k, x, y, z, c=OLIVE, turn=0):
    """A tin with a lid that clips on and a handle."""
    with k.push((x, y, z), (0, turn, 0)):
        k.box((.095, .17, .28), (0, .085, 0), c, bevel=.004)
        k.box((.104, .022, .288), (0, .176, 0), c.shade(.85), bevel=.003)
        k.tube([(0, .186, -.07), (0, .212, -.05), (0, .212, .05), (0, .186, .07)], .005, IRON, 5, fine=1)
        k.box((.004, .05, .13), (.05, .09, 0), CREAM, bevel=0, fine=1)


@prop("range_bench", 1, flip=False)
def range_bench(k, n):
    """Ten meters of it along z, .9 high: seven places with a rubber mat each, tins and brass on the shelf below."""
    r = k.r
    for i in range(5):                                # planks, in lengths that don't end side by side
        x = -.28 + i * .14
        cuts = [-5.0, -5.0 + 1.7 + (i * 1.3) % 2.6, .4 + (i * .9) % 1.8, 5.0]
        for a, b in zip(cuts, cuts[1:]):
            k.box((.134, .05, b - a - .006), (x, .867, (a + b) / 2), TIMBER.shade(r.uniform(.82, 1.12)), bevel=.006)
    k.box((.035, .13, 10.0), (.325, .80, 0), TIMBER.shade(.8), bevel=.005)
    k.box((.035, .13, 10.0), (-.325, .80, 0), TIMBER.shade(.8), bevel=.005)
    for i in range(9):
        z = -4.9 + i * 1.225
        for s in (-1, 1):
            k.box((.09, .84, .09), (s * .27, .42, z), TIMBER.shade(r.uniform(.75, .95)), bevel=.007)
            k.bolt((s * .345, .80, z), .010, GALV, (0, 0, -90 * s))
        k.box((.46, .07, .045), (0, .22, z), TIMBER.shade(.78), bevel=.005)
    for x in (-.17, 0, .17):
        k.box((.15, .025, 9.85), (x, .268, 0), OLD.shade(r.uniform(.8, 1.0)), bevel=.003)
    for i in range(7):
        z = -4.2 + i * 1.4
        k.box((.44, .008, .92), (0, .895, z), MAT, bevel=.002)
        if i < 6:                                     # what keeps the brass of one out of the face of the next
            k.box((.56, .025, .03), (0, .905, z + .70), RED, bevel=.004)
    for i in range(11):
        z = r.uniform(-4.7, 4.7)
        ammo(k, r.uniform(-.1, .1), .281, z, (OLIVE, OLIVE, PAINT.of("6a5a38"))[i % 3], r.uniform(70, 110))
    for i in range(46):                               # brass
        a = r.uniform(0, 180)
        z = r.uniform(-4.8, 4.8)
        k.cyl(.0055, .042, (r.uniform(-.21, .21), .287, z), Mat("chrome", "c89a3c", wear=.1), (90, a, 0), 6, bevel=0, fine=1)


@prop("range_roof", 1, flip=False)
def range_roof(k, n):
    """Over the bench: -x is where the targets are. Posts, a sheet metal roof that falls to the back, lamps under it."""
    r = k.r
    front, back = 3.05, 2.72
    def high(x):
        return back + (front - back) * (2.7 - x) / 3.9
    for z in (-5.7, -1.9, 1.9, 5.7):
        for x in (-.95, 2.45):
            h = high(x) - .10
            k.box((.13, h, .13), (x, h / 2, z), TIMBER.shade(r.uniform(.8, 1.0)), bevel=.008)
            k.box((.20, .10, .20), (x, .05, z), GALV, bevel=.006)
            for s in (-1, 1):
                if abs(z + s * .5) < 5.8:             # braces
                    k.box((.07, .75, .07), (x, h - .26, z + s * .25), TIMBER.shade(.85), (45 * s, 0, 0), bevel=.005)
        t = math.degrees(math.atan2(front - back, 3.9))
        k.box((3.9, .14, .09), (.75, high(.75) - .07, z), TIMBER.shade(.9), (0, 0, -t), bevel=.006)
    t = math.degrees(math.atan2(front - back, 3.9))
    for i in range(6):
        x = -1.05 + i * .72
        k.box((.06, .08, 12.0), (x, high(x) + .035, 0), TIMBER.shade(r.uniform(.8, 1.0)), bevel=.005, fine=1)
    waves = (120, 60, 24)[k.lod]                      # corrugated
    ring = [(-6.05 + 12.1 * i / waves, .018 * math.cos(math.pi * i * (1 if k.lod else 1))) for i in range(waves + 1)]
    v, f = [], []
    for z, w in ring:
        v += [(-1.32, high(-1.32) + .10 + w, z), (2.80, high(2.80) + .10 + w, z)]
    for i in range(waves):
        a = i * 2
        f.append((a, a + 1, a + 3, a + 2))
    tin = Mat("rust", "8a8f90", wear=.5)
    k.add(v, f, tin, angle=60)
    k.add(v, [q[::-1] for q in f], tin.shade(.8), angle=60)
    for z in (-3.8, 0, 3.8):                          # lamps
        x = .35
        k.box((.14, .06, 1.25), (x, high(x) - .19, z), PAINT.of("d8d8d2"), bevel=.008)
        k.box((.09, .012, 1.18), (x, high(x) - .226, z), glow("ffe9c4", 2.6), bevel=0)
        for s in (-.5, .5):
            k.tube([(x, high(x) - .16, z + s), (x, high(x) + .02, z + s)], .004, IRON, 4, fine=1)
    k.box((.035, .46, 4.4), (2.86, 3.05, 0), PAINT.of("23343c"), bevel=.006)       # the board one sees from the pier
    k.box((.02, .40, 4.32), (2.875, 3.05, 0), PAINT.of("2c4550"), bevel=.003)
    k.text("PIER 42 GUN CLUB", .19, (2.888, 2.96, 0), CREAM, (0, 90, 0), font=LETTERS, depth=.004, width=4.0)
    k.box((.03, .30, .75), (-.95, 1.75, -5.7 + .47), RED, bevel=.004)               # eyes and ears
    k.text("EYES + EARS", .075, (-.93, 1.72, -5.7 + .47), CREAM, (0, 90, 0), font=LETTERS, depth=.002, width=.66, fine=1)
    k.tube([(2.45, 1.75, 5.62), (2.45, 1.75, 5.55)], .010, IRON, 6, fine=1)         # muffs on a nail
    k.tube(k.arc(.085, 0, 180, 9, "xy", (2.45, 1.63, 5.56)), .008, IRON, 6, fine=1)
    for s in (-1, 1):
        k.cyl(.038, .035, (2.45 + s * .085, 1.60, 5.56), RED, (0, 0, 90), 12, bevel=.006, fine=1)


def sack(k, at, turn, r):
    k.soft((.52, .16, .27), at, SACK.shade(r.uniform(.8, 1.12)), (r.uniform(-3, 3), turn, r.uniform(-3, 3)), puff=.34, round_=.5, rough=.012, n=4, foot=True)


@prop("sandbags", 3)
def sandbags(k, n):
    """A low wall, a corner of one, a heap."""
    r = k.r
    if n == 2:
        for i in range(11):
            a = i * 2.4
            e = .55 * math.sqrt(1 - i / 11)
            sack(k, (math.cos(a) * e, .005 + .13 * (i // 4), math.sin(a) * e * .7), r.uniform(0, 180), r)
        return
    for row in range(5):
        many = 5 - (row % 2)
        for i in range(many):
            x = (i - (many - 1) / 2) * .47
            sack(k, (x + r.uniform(-.02, .02), row * .132, r.uniform(-.02, .02) + row * -.012), r.uniform(-5, 5), r)
        if n == 1:
            for i in range(3):
                sack(k, (1.12 + r.uniform(-.02, .02), row * .132, -.30 - i * .47 - (row % 2) * .1), 90 + r.uniform(-5, 5), r)


@prop("range_mark", 6)
def range_mark(k, n):
    """How far it is: 10 to 60 meters."""
    k.box((.09, 1.30, .09), (0, .65, 0), TIMBER, bevel=.006)
    k.box((.32, .03, .32), (0, .015, 0), GALV, bevel=.004)
    k.box((.50, .42, .03), (0, 1.36, .055), CREAM, bevel=.006)
    k.box((.50, .05, .034), (0, 1.13, .056), RED, bevel=.004)
    k.text("%d" % (10 + n * 10), .22, (0, 1.29, .072), IRON, font=LETTERS, depth=.003)
    for x, y in ((-.21, 1.53), (.21, 1.53)):
        k.bolt((x, y, .071), .008, GALV, (90, 0, 0))
    r = k.r
    for i in range(3):                                # somebody always aims at those
        k.cyl(.013, .004, (r.uniform(-.2, .2), r.uniform(1.2, 1.5), .0705), MAT, (90, 0, 0), 7, bevel=0, fine=1)


def holes(k, r, many, z, w=.5, h=1.3, size=.011, mat=MAT):
    for i in range(many):
        k.cyl(size * r.uniform(.8, 1.4), .003, (r.uniform(-w, w), r.uniform(.2, h), z), mat, (90, 0, 0), 7, bevel=0, fine=1)


@prop("range_screen", 4)
def range_screen(k, n):
    """What a dummy stands behind, 1.2 wide, 1.5 high and .05 deep: a wall, boards, a car door on a rack, steel."""
    r = k.r
    if n == 0:
        k.box((1.2, 1.44, .012), (0, .76, .019), PAINT.of("c4c0b4"), bevel=0)
        k.box((1.2, 1.44, .012), (0, .76, -.019), PAINT.of("b09a78"), bevel=0)
        for x in (-.57, 0, .57):
            k.box((.045, 1.44, .028), (x, .76, 0), RAW.of("c0a070"), bevel=.003)
        for y in (.055, 1.48):
            k.box((1.2, .04, .05), (0, y, 0), RAW.of("b89868"), bevel=.004)
        k.box((.05, 1.42, .003), (.02, .76, .0262), PAINT.of("d8d6cc"), bevel=0)      # the joint
        holes(k, r, 26, .0262)
    elif n == 1:
        for i in range(8):
            k.box((.143, 1.46 - r.uniform(0, .05), .03), (-.525 + i * .15, .75, .008), OLD.shade(r.uniform(.72, 1.1)), bevel=.005)
        for y in (.3, 1.2):
            k.box((1.18, .09, .022), (0, y, -.017), TIMBER.shade(.8), bevel=.004)
        for s in (0, 1):                              # a ring somebody painted on
            k.lathe([(.13 + s * .15, .0), (.13 + s * .15, .003), (.17 + s * .15, .003), (.17 + s * .15, 0)], (0, .85, .0225), RED, (90, 0, 0), sides=26, least=10)
        holes(k, r, 22, .0245)
    elif n == 2:
        blue = PAINT.of("2a4c66")
        out = [(-.55, .20), (.52, .20), (.56, .34), (.56, .84), (-.56, .84), (-.58, .34)]
        k.cut(out, .05, (0, 0, 0), blue, bevel=.012)
        k.box((1.08, .035, .012), (0, .52, .028), IRON, bevel=.003)
        for a, b in (((-.54, .84), (-.30, 1.38)), ((-.30, 1.38), (.50, 1.42)), ((.50, 1.42), (.54, .84))):
            k.tube([(a[0], a[1], 0), (b[0], b[1], 0)], .020, blue.shade(.9), 6)
        k.box((.17, .035, .02), (.40, .74, .034), Mat("chrome", "b8bcc0"), bevel=.006)
        for x in (-.42, .42):                         # the rack it hangs on
            k.box((.05, 1.5, .04), (x, .75, -.035), GALV, bevel=.004)
            k.box((.06, .03, .5), (x, .015, -.03), GALV, bevel=.004)
        holes(k, r, 18, .0265, .48, .8, .010, GALV)
    else:
        k.box((1.14, 1.22, .03), (0, .84, 0), Mat("rust", "6a6664", wear=.6), bevel=.004)
        for x in (-.60, .60):
            k.box((.05, 1.5, .05), (x, .75, 0), IRON, bevel=.005)
            k.box((.07, .03, .6), (x, .015, 0), IRON, bevel=.004)
        k.box((1.2, .05, .05), (0, 1.48, 0), IRON, bevel=.005)
        for i in range(34):                           # gray splashes of lead
            k.cyl(r.uniform(.012, .030), .002, (r.uniform(-.5, .5), r.uniform(.3, 1.4), .0158), GALV, (90, 0, 0), 8, bevel=0, fine=1)


@prop("range_berm", 1)
def range_berm(k, n):
    """What stops them all: a crib of timber full of sand, 4 m wide and 2.3 high."""
    r = k.r
    for i in range(9):
        y = .13 + i * .25
        k.box((4.0, .24, .15), (0, y, .55), OLD.shade(r.uniform(.6, .95)), bevel=.012)
        for s in (-1, 1):
            k.box((.15, .24, 1.0), (s * 1.92, y, 0), OLD.shade(r.uniform(.6, .9)), bevel=.012, fine=1)
        k.box((4.0, .24, .12), (0, y, -.55), OLD.shade(.7), bevel=.01, fine=1)
    for x in (-1.45, 0, 1.45):
        k.box((.17, 2.4, .13), (x, 1.2, .69), TIMBER.shade(.75), bevel=.01)
        for y in (.4, 1.2, 2.0):
            k.bolt((x, y, .757), .018, GALV, (90, 0, 0))
    k.sheet(3.8, 1.0, lambda u, w: 2.22 + .16 * math.sin(u * 3.1) * math.sin(w * 3.1) + .02 * math.sin(u * 23 + n), (0, 0, 0), CONCRETE.of("a8946a"), nx=12, nz=5)
    for i in range((70, 24, 8)[k.lod]):               # what hit it
        k.cyl(r.uniform(.012, .030), .004, (r.uniform(-1.8, 1.8), r.uniform(.3, 2.1), .6255), RAW.of("d0b080") if i % 3 else MAT, (90, 0, 0), 7, bevel=0)
