"""Between the buildings: fences, awnings, scaffolds, steps, power on a pad, air for tires, ice to go, signs that say where to,
and what a dock is made of. Props like in street.py: front = +z, the ground at y = 0."""
import math

from kit import CAST, CHROME, CONCRETE, FABRIC, GLASS, PAINT, PAPER, PLASTIC, RAW, RUBBER, RUST, STEEL, WOOD, ZINC, Mat
from .guns import HOLE
from .rough import WHITE, parted
from .shops import BLACK, RED
from .street import IRON, prop
from .tools import BRASS, HEAVY, SANS, TAU, rod

GREEN = PAINT.of("3f5a48")
YELLOW = PAINT.of("e0a81c")
CEDAR = RAW.of("9a6c46")
OLD = RAW.of("8b8478")               # wood that stood in the rain for years
ROPE = FABRIC.of("b8a076")


# -------------------------------------------------------------------------------------------------------------- fences
def mesh(k, x0, x1, y0, y1, step, z=0.0, hole=None):
    """Chain link: two layers of slanted wires. hole: (x, y, r) stays open."""
    h = y1 - y0
    n = int((x1 - x0 + h) / step)
    for s in (0, 1):
        for i in range(1, n + 1):
            a = i * step
            p = (x0 + max(a - h, 0), y0 + min(a, h))         # up on the left ...
            q = (x0 + min(a, x1 - x0), y0 + max(a - (x1 - x0), 0))
            if s:
                p, q = (x0 + x1 - p[0], p[1]), (x0 + x1 - q[0], q[1])
            parts = [(p, q)]
            if hole:
                dx, dy = q[0] - p[0], q[1] - p[1]
                l = math.hypot(dx, dy)
                if l < 1e-6:
                    continue
                t = ((hole[0] - p[0]) * dx + (hole[1] - p[1]) * dy) / l
                off = abs((hole[0] - p[0]) * dy - (hole[1] - p[1]) * dx) / l
                if off < hole[2]:
                    w = math.sqrt(hole[2] ** 2 - off ** 2)
                    at = lambda u: (p[0] + dx * u / l, p[1] + dy * u / l)
                    parts = ([(p, at(t - w))] if t - w > .02 else []) + ([(at(min(t + w, l)), q)] if t + w < l - .02 else [])
            for a_, b_ in parts:
                k.tube([(a_[0], a_[1], z + s * .004), (b_[0], b_[1], z + s * .004)], .0024 if k.lod == 0 else .0034, ZINC, 3, caps=False, least=3, fine=0 if i % 4 == 0 else 1 if i % 2 == 0 else 2)


def posts(k, h, xs, cap=True):
    for x in xs:
        rod(k, (x, 0, 0), (x, h, 0), .030, ZINC, 12)
        if cap:
            k.ball(.034, (x, h + .005, 0), ZINC, 10, squash=(1, .6, 1), fine=2)
        for y in (.25, h * .5, h - .22):
            k.lathe([(.032, -.012), (.036, 0), (.032, .012)], (x, y, 0), STEEL, sides=12, fine=2)


@parted("fence", {"": [0], "__barbed": [1], "__torn": [2], "__gate": [3], "__cedar": [4], "__picket": [5], "__iron": [6], "__corrugated": [7]})
def fence(k, n):
    """One bay, 2.4 m from post to post."""
    if n < 3:
        posts(k, 1.95 if n != 1 else 2.10, (-1.2, 1.2))
        rod(k, (-1.2, 1.90, 0), (1.2, 1.90, 0), .021, ZINC, 10)
        rod(k, (-1.17, .06, 0), (1.17, .06, 0), .0035, ZINC, 5, fine=2)
        mesh(k, -1.17, 1.17, .05, 1.90, .085, .024, (.35, .55, .42) if n == 2 else None)
        if n == 1:
            for s in (-1, 1):
                k.box((.035, .40, .012), (s * 1.2, 2.24, .13), ZINC, (42, 0, 0), bevel=.003)
            for j in range(3):
                y, z = 2.18 + j * .10, .06 + j * .09
                rod(k, (-1.2, y, z), (1.2, y, z), .0028, ZINC, 5)
                for i in range(15):
                    x = -1.12 + i * .16
                    rod(k, (x - .012, y - .018, z - .012), (x + .012, y + .018, z + .012), .0018, STEEL, 3, fine=2)
                    rod(k, (x + .012, y - .018, z + .012), (x - .012, y + .018, z - .012), .0018, STEEL, 3, fine=2)
            k.pane(.36, .26, (-.45, 1.35, .036), "private", fine=0)
        if n == 2:                                            # peeled back by somebody in a hurry
            for i in range(9):
                a = math.radians(200 + i * 17)
                x, y = .35 + math.cos(a) * .42, .55 + math.sin(a) * .42
                k.tube([(x, max(y, .08), .026), (x + math.cos(a) * -.03, max(y + .03, .1), .07), (x + math.cos(a) * -.02, max(y + .08, .1), .11 + k.r.uniform(0, .06))], .0026, ZINC, 3, least=3, fine=1)
    elif n == 3:
        posts(k, 2.0, (-1.2, 1.2))
        for s in (-1, 1):
            x0, x1 = (-1.15, -.02) if s < 0 else (.02, 1.15)
            k.tube([(x0, .10, 0), (x0, 1.86, 0), (x1, 1.86, 0), (x1, .10, 0)], .019, ZINC, 9, close=True)
            rod(k, (x0, .98, 0), (x1, .98, 0), .014, ZINC, 8)
            mesh(k, x0 + .02, x1 - .02, .12, 1.84, .10, .018)
            for y in (.35, 1.62):
                k.box((.07, .035, .05), (s * 1.17, y, 0), STEEL, bevel=.005, fine=2)
        k.box((.16, .045, .03), (0, 1.02, .034), STEEL, bevel=.004)
        for i in range(12):                                    # a chain, a padlock
            t = i / 11
            k.push((-.09 + .18 * t, .97 - .13 * math.sin(math.pi * t), .046), (90 * (i % 2), 0, 40 - 80 * t))
            k.lathe([(.013, -.003), (.019, 0), (.013, .003)], (0, 0, 0), STEEL, (90, 0, 0), sides=8, squash=(1.35, 1), fine=1)
            k.pop()
        k.box((.048, .042, .020), (0, .800, .052), BRASS, bevel=.004)
        k.tube([(-.015, .82, .052), (-.015, .846, .052), (0, .858, .052), (.015, .846, .052), (.015, .82, .052)], .0035, CHROME, 7)
    elif n == 4:
        for x in (-1.2, 1.2):
            k.box((.09, 1.86, .09), (x, .93, -.055), CEDAR.shade(.8), bevel=.006)
            k.box((.12, .025, .12), (x, 1.87, -.055), CEDAR.shade(.7), bevel=.006)
        for y in (.32, 1.02, 1.62):
            k.box((2.40, .085, .038), (0, y, -.030), CEDAR.shade(.75), bevel=.004)
        for i in range(17):
            x = -1.13 + i * .1412
            h = 1.76 + k.r.uniform(-.012, .012)
            k.cut([(-.068, 0), (.068, 0), (.068, h - .035), (.040, h), (-.040, h), (-.068, h - .035)], .016, (x, .05, k.r.uniform(-.003, .003)), CEDAR.shade(k.r.uniform(.72, 1.12)), (0, 0, k.r.uniform(-.35, .35)), bevel=.002)
            for y in (.32, 1.62):
                k.cyl(.0045, .002, (x, y, .0125), RUST, (90, 0, 0), sides=6, bevel=0, fine=1)
    elif n == 5:
        for x in (-1.2, 1.2):
            k.box((.09, 1.08, .09), (x, .54, -.045), WHITE, bevel=.006)
            k.lathe([(.062, 0), (.062, .015), (.030, .025), (.045, .055), (.030, .090), (0, .10)], (x, 1.08, -.045), WHITE, sides=14)
        for y in (.24, .74):
            k.box((2.36, .075, .035), (0, y, -.025), WHITE, bevel=.004)
        for i in range(16):
            if i == 11:
                continue                                       # one is missing
            x = -1.09 + i * .1453
            k.cut([(-.038, 0), (.038, 0), (.038, .86), (0, .93), (-.038, .86)], .018, (x, .05, 0), WHITE.shade(k.r.uniform(.86, 1.02)), (0, 0, k.r.uniform(-.7, .7)), bevel=.003)
        k.cut([(-.038, 0), (.038, 0), (.038, .38), (-.01, .30), (-.038, .34)], .018, (-1.09 + 11 * .1453, .05, 0), WHITE.shade(.9), bevel=.002)
    elif n == 6:
        for x in (-1.2, 1.2):
            k.box((.055, 1.62, .055), (x, .81, 0), IRON, bevel=.005)
            k.ball(.045, (x, 1.67, 0), IRON, 14)
            k.box((.085, .02, .085), (x, 1.62, 0), IRON, bevel=.004, fine=2)
        for y in (.14, 1.18, 1.36):
            k.box((2.36, .032, .014), (0, y, 0), IRON, bevel=.002)
        for i in range(17):
            x = -1.06 + i * .1325
            rod(k, (x, .08, 0), (x, 1.46, 0), .0085, IRON, 6)
            k.lathe([(.010, 0), (.019, .025), (.012, .05), (0, .115)], (x, 1.455, 0), IRON, sides=6, squash=(1, .55), least=4)
            if i < 16:
                k.lathe([(.047, -.004), (.056, 0), (.047, .004)], (x + .066, 1.27, 0), IRON, (90, 0, 0), sides=12, fine=1)
    else:
        for x in (-1.2, 1.2):
            k.box((.09, 2.05, .09), (x, 1.02, -.07), OLD, bevel=.006)
        for y in (.40, 1.65):
            k.box((2.40, .09, .04), (0, y, -.045), OLD, bevel=.004)
        for j in range(3):                                     # three sheets, one of them rust
            x0 = -1.2 + j * .8
            m = [ZINC, RUST, PAINT.of("5a7068")][j]
            steps = 32 if k.lod == 0 else 16 if k.lod == 1 else 4
            o = [(x0 + .82 * i / steps, .014 * math.sin(i / 32 * TAU * 8 * 32 / steps * steps / 32 + .4) if k.lod < 2 else 0) for i in range(steps + 1)]
            pts = [(x, z + .003) for x, z in o] + [(x, z) for x, z in o[::-1]]
            k.cut([(x, -z) for x, z in pts], 1.92 + j * .03, (0, 1.0, .004 + j * .004), m, (-90, 0, 0), bevel=0)
            for y in (.40, 1.65):
                for i in range(4):
                    k.cyl(.009, .006, (x0 + .1 + i * .2, y, .022), STEEL, (90, 0, 0), sides=6, bevel=0, fine=2)


# ------------------------------------------------------------------------------------------------------------- awnings
@parted("awning", {"": [0, 1], "__torn": [2], "__metal": [3]})
def awning(k, n):
    """Over a shop window, 3 m wide. Hangs on the wall at z = 0, its lower edge 2.3 m up."""
    w, y0, y1, out = 3.0, 2.45, 3.10, 1.15
    if n == 3:
        for i in range(12):
            x = -w / 2 + .125 + i * .25
            k.box((.235, .020, 1.34), (x, (y0 + y1) / 2, out / 2), GREEN.shade(.94 + (i % 2) * .1), (math.degrees(math.atan2(y1 - y0, out)), 0, 0), bevel=.003)
            k.box((.018, .035, 1.34), (x + .125, (y0 + y1) / 2 + .015, out / 2), GREEN.shade(.8), (math.degrees(math.atan2(y1 - y0, out)), 0, 0), bevel=.003, fine=2)
        k.box((w + .06, .10, .05), (0, y0 - .02, out + .02), GREEN.shade(.8), bevel=.008)
        for s in (-1, 1):
            rod(k, (s * 1.42, y0, out), (s * 1.42, y1 + .55, .02), .010, STEEL, 8)
            k.cyl(.06, .015, (s * 1.42, y1 + .56, .008), STEEL, (90, 0, 0), sides=16, fine=2)
        return
    c = [(FABRIC.of("7a2420"), FABRIC.of("d8d0bc")), (FABRIC.of("24483c"),) * 2, (FABRIC.of("2f4a6e"), FABRIC.of("c8c4b6"))][n]
    m = 12
    sag = lambda t: -.035 * math.sin(math.pi * t)
    lift = 5 if k.lod == 0 else 3 if k.lod == 1 else 1
    for i in range(m):
        x0, x1 = -w / 2 + w * i / m, -w / 2 + w * (i + 1) / m
        if n == 2 and i in (7, 8):                              # the storm took these; shreds stay
            for q in range(3):
                x = x0 + (q + .5) * w / m / 3
                l = k.r.uniform(.25, .7)
                k.tube([(x, y1, .02), (x + .02, y1 - .10, .10), (x - .02, y1 - .12 - l, .14 + k.r.uniform(-.03, .05))], [.030, .026, .006], c[i % 2], 5, flat=.12, fine=1 if q == 1 else 0)
            continue
        rows = []
        for j in range(lift + 1):
            t = j / lift
            rows.append((y1 + (y0 - y1) * t + sag(t), .02 + (out - .02) * t))
        v, f = [], []
        for y, z in rows:
            v += [(x0, y, z), (x1, y, z)]
        o = len(v)
        v += [(x, y - .006, z) for x, y, z in v]
        for j in range(lift):
            a = j * 2
            f += [(a, a + 2, a + 3, a + 1), (o + a, o + a + 1, o + a + 3, o + a + 2)]
        k.add(v, f, c[i % 2])
        s = [(x0 + (x1 - x0) * q / 6, -.20 - .045 * math.sin(math.pi * q / 6)) for q in range(7)]
        k.cut([(x0, 0), *s, (x1, 0)], .006, (0, y0, out + .004), c[i % 2], bevel=0)
    for s in (-1, 1):
        k.cut([(0, y1), (0, y0), (out, y0)][::-1], .005, (s * (w / 2 - .003), 0, 0), c[0], (0, -90, 0), bevel=0)
        rod(k, (s * 1.46, y0 + .02, .02), (s * 1.46, y0 + .02, out - .02), .012, STEEL, 8)
        rod(k, (s * 1.46, y1 - .02, .04), (s * 1.46, y0 + .03, out - .02), .012, STEEL, 8)
    rod(k, (-1.48, y0 + .005, out - .02), (1.48, y0 + .005, out - .02), .014, STEEL, 8)
    k.box((w, .10, .06), (0, y1 + .03, .03), PAINT.of("e0dccf") if n == 0 else BLACK, bevel=.006)
    if n == 1:
        k.text("HARBOR PROVISIONS", .125, (0, y0 - .115, out + .009), PAINT.of("e8dcb0"), font=HEAVY, depth=0)


# ---------------------------------------------------------------------------------------------------- scaffold, skylight
@parted("scaffold", {"": [0], "__net": [1], "__stair": [2]})
def scaffold(k, n):
    """One bay with two floors: 2.4 m long, 1.2 deep, 4.4 high."""
    L, D = 1.2, .55
    for x in (-L, L):
        for z in (-D, D):
            k.cut([(-.11, -.11), (.11, -.11), (.11, .11), (-.11, .11)], .035, (x, .0175, z), RAW, (-90, 0, 0), bevel=0)
            k.box((.13, .008, .13), (x, .040, z), STEEL, bevel=.001, fine=2)
            rod(k, (x, .04, z), (x, .30, z), .014, STEEL, 8)
            k.cyl(.042, .022, (x, .20, z), CAST, sides=6, fine=2)
            rod(k, (x, .22, z), (x, 4.40, z), .024, ZINC, 9)
            for y in (.42, 2.30, 3.25):
                k.cyl(.034, .055, (x, y, z), YELLOW, sides=9, fine=2)
        for y in (.42, 2.02, 3.92, 4.36):
            rod(k, (x, y, -D), (x, y, D), .021, ZINC, 8)
        for i in range(4):
            rod(k, (x, .75 + i * .32, -D), (x, .75 + i * .32, -D + .38), .014, ZINC, 6, fine=1)
        rod(k, (x, .42, -D + .38), (x, 2.02, -D + .38), .016, ZINC, 7, fine=1)
    for y, h in ((2.02, 1.0), (3.92, .44)):
        for z in (-D, D):
            rod(k, (-L, y, z), (L, y, z), .021, ZINC, 8)
            rod(k, (-L, y + h, z), (L, y + h, z), .019, ZINC, 8)
            if h > .5:
                rod(k, (-L, y + .5, z), (L, y + .5, z), .019, ZINC, 8, fine=2)
        for i in range(4):
            if n == 2 and y < 3 and i == 3:
                continue
            k.box((2.52 + k.r.uniform(-.06, .06), .040, .245), (k.r.uniform(-.03, .03), y + .042, -.40 + i * .265), OLD.shade(k.r.uniform(.85, 1.15)), (0, k.r.uniform(-.4, .4), 0), bevel=.004)
        k.box((2.40, .16, .025), (0, y + .14, D - .02), RAW, bevel=.003)
    for z in (-D, D):
        rod(k, (-L, .45, z * 1.05), (L, 1.95, z * 1.05), .017, ZINC, 7)
        if n == 0 or z < 0:
            rod(k, (L, 2.10, z * 1.05), (-L, 3.85, z * 1.05), .017, ZINC, 7)
    if n == 1:                                                  # green net, loose at one corner
        g = Mat("bag", "2f6a4a")
        k.sheet(2.42, 2.50, lambda u, v: .02 * math.sin(u * 17) * math.cos(v * 9) + (.16 * max(u - .75, 0) * max(v - .7, 0) * 13), (0, 3.15, D + .045), g, (90, 0, 0), nx=18, nz=14)
        for i in range(7):
            k.tube([(-1.15 + i * .383, 4.36, D + .02), (-1.15 + i * .383, 4.40, D + .05), (-1.15 + i * .383, 4.33, D + .06)], .006, FABRIC.of("e06020"), 5, fine=2)
        k.box((.60, .40, .008), (-.35, 1.35, D + .026), WHITE, bevel=.002)
        k.box((.56, .13, .003), (-.35, 1.46, D + .031), YELLOW, bevel=0)
        k.text("CAUTION", .085, (-.35, 1.46, D + .033), BLACK, font=HEAVY, depth=0)
        k.text("WORK OVERHEAD", .046, (-.35, 1.33, D + .031), BLACK, font=SANS, depth=0, fine=2)
        k.text("HARD HATS ONLY", .046, (-.35, 1.24, D + .031), BLACK, font=SANS, depth=0, fine=2)
        for x in (-.60, -.10):
            rod(k, (x, 1.54, D + .025), (x, 2.02, D + .02), .003, STEEL, 4, fine=2)
    elif n == 2:
        a, b = (-.95, .10, .38), (.95, 2.05, .38)
        for z in (.18, .52):
            k.box((2.70, .19, .022), (0, 1.07, z), ZINC, (0, 0, math.degrees(math.atan2(1.95, 1.9))), bevel=.004)
        for i in range(8):
            t = (i + .5) / 8
            k.box((.19, .022, .32), (a[0] + 1.9 * t, a[1] + 1.95 * t, .35), STEEL.shade(1.1), bevel=.003)
        rod(k, (-.95, .95, .53), (.80, 2.80, .53), .016, YELLOW, 8)
        for t in (0, .5, 1):
            rod(k, (-.95 + 1.75 * t, .12 + 1.80 * t, .53), (-.95 + 1.75 * t, .95 + 1.85 * t, .53), .014, YELLOW, 7)


@parted("skylight", {"": [0], "__sawtooth": [1]})
def skylight(k, n):
    """On a roof: a curb with a dome, or a row of north lights."""
    if n == 0:
        for z in (-.62, .62):
            k.box((1.34, .26, .06), (0, .13, z), ZINC, bevel=.004)
        for x in (-.64, .64):
            k.box((.06, .26, 1.18), (x, .13, 0), ZINC, bevel=.004)
        k.box((1.42, .035, 1.36), (0, .275, 0), PAINT.of("3a3c3e"), bevel=.008)
        k.lathe([(.90, 0), (.88, .05), (.72, .15), (.40, .225), (0, .245)], (0, .29, 0), GLASS, (0, 45, 0), sides=4, angle=60, least=4)
        k.box((1.18, .006, 1.12), (0, .294, 0), Mat("chrome", "5a6a70"), bevel=0)
        for s in (-1, 1):
            for x in (-.45, 0, .45):
                k.bolt((x, .293, s * .65), .010, STEEL, fine=2)
        k.lathe([(0, 0), (.02, .02)], (0, .3, 0), RUST, sides=6, fine=1)
        return
    for j in range(3):
        z = -1.1 + j * 1.1
        for s in (-1, 1):
            k.cut([(-.55, 0), (.55, 0), (.55, .12), (.45, .95), (-.55, .12)], .05, (s * 1.45, 0, z), PAINT.of("6a7074"), (0, -90, 0), bevel=.003)
        k.box((2.95, .03, 1.30), (0, .55, z - .03), ZINC, (math.degrees(-math.atan2(.83, 1.0)), 0, 0), bevel=.003)
        k.push((0, .53, z + .50), (-7, 0, 0))
        k.box((2.84, .80, .012), (0, 0, 0), Mat("chrome", "26343a"), bevel=0)
        for i in range(7):
            k.box((.035, .82, .035), (-1.42 + i * .473, 0, .008), PAINT.of("6a7074"), bevel=.004)
        for y in (-.40, 0, .40):
            k.box((2.87, .035, .035), (0, y, .008), PAINT.of("6a7074"), bevel=.004)
        for q in range(3):                                       # panes that were painted over, one is boarded up
            k.box((.43, .37, .006), (-1.18 + [0, 2, 5][q] * .473, [.20, -.20, .20][q], .010), [RAW, PAINT.of("8a9088"), PAINT.of("8a9088")][q], bevel=0, fine=2)
        k.pop()


# ---------------------------------------------------------------------------------------------------------------- steps
@parted("stairs", {"": [0], "__wood": [1], "__steel": [2]})
def stairs(k, n):
    """Five steps up to a door, 0.9 m high. The wall is at z = 0, one comes from +z."""
    rise, run, m = .18, .28, 5
    if n == 0:
        o = [(0, 0)]
        for i in range(m):
            o += [(i * run, (i + 1) * rise), ((i + 1) * run, (i + 1) * rise)]
        o += [(m * run + .35, m * rise), (m * run + .35, 0)]
        W = m * run + .35
        k.cut([(x, y) for x, y in o][::-1], 1.40, (0, 0, W), CONCRETE, (0, 90, 0), bevel=.008)
        for i in range(m):
            k.box((1.34, .006, .035), (0, (i + 1) * rise + .002, W - i * run - .030), YELLOW.shade(.85) if i in (0, m - 1) else CAST, bevel=.001, fine=1)
        for s in (-1, 1):
            k.tube([(s * .62, .18, W - .14), (s * .62, 1.04, W - .14), (s * .62, 1.12, W - .22), (s * .62, 1.78, .38), (s * .62, 1.80, .06)], .021, IRON, 10)
            rod(k, (s * .62, .90, .30), (s * .62, 1.78, .38), .018, IRON, 8)
            k.lathe([(.045, 0), (.040, .012), (.022, .014)], (s * .62, .18, W - .14), IRON, sides=14, fine=2)
        return
    W = m * run + .35
    c = OLD if n == 1 else STEEL
    ang = math.degrees(math.atan2(rise * m, run * m))
    for s in (-1, 1):
        k.cut([(0, 0), (.20, 0), (m * run + .05, (m - .3) * rise), (W, (m - .3) * rise), (W, m * rise), (m * run - .06, m * rise)][::-1], .042 if n == 1 else .012, (s * .52, 0, W), c.shade(.85), (0, 90, 0), bevel=.003)
        for z, y in ((W - .12, .15), (.36, m * rise), (.05, m * rise)):
            if n == 1:
                k.box((.085, .98, .085), (s * .56, y + .45, z), c, bevel=.005)
            else:
                rod(k, (s * .54, y - .1, z), (s * .54, y + .94, z), .018, c, 8)
        a, b, e = (s * .56, 1.10, W - .06), (s * .56, m * rise + .95, .36), (s * .56, m * rise + .95, .02)
        for d in (0, -.42):
            q = [(p[0], p[1] + d, p[2]) for p in (a, b, e)]
            if n == 1:
                l = math.dist(q[0], q[1])
                k.box((.09, .035, l + .05), tuple((q[0][i] + q[1][i]) / 2 for i in range(3)), c, (math.degrees(math.atan2(q[1][1] - q[0][1], q[0][2] - q[1][2])), 0, 0), bevel=.004)
                k.box((.09, .035, .38), (s * .56, q[2][1], .19), c, bevel=.004)
            else:
                k.tube(q, .017, c, 8)
        if n == 1:
            k.box((.09, .90, .09), (s * .50, .42, .08), c, bevel=.004)
    for i in range(m - 1):
        y, z = (i + 1) * rise, W - i * run - run / 2
        if n == 1:
            for q in (-1, 1):
                k.box((1.10, .036, .130), (0, y - .018, z + q * .069), c.shade(k.r.uniform(.88, 1.12)), (k.r.uniform(-.6, .6), 0, 0), bevel=.004)
        else:
            k.box((1.02, .030, .025), (0, y - .015, z + .125), c, bevel=.002)
            k.box((1.02, .030, .012), (0, y - .015, z - .125), c, bevel=.002)
            for j in range(16):
                k.box((.006, .026, .25), (-.48 + j * .064, y - .015, z), c, bevel=0, fine=0 if j % 3 == 0 else 1 if j % 3 == 1 else 2)
    top = m * rise
    if n == 1:
        for i in range(4):
            k.box((1.16, .036, .152), (0, top - .018, .08 + i * .157), c.shade(k.r.uniform(.88, 1.12)), bevel=.004)
    else:
        k.box((1.06, .008, .62), (0, top - .004, .31), STEEL, bevel=0)
        for i in range(9):
            for j in range(5):
                k.box((.045, .003, .010), (-.44 + i * .11, top + .001, .07 + j * .12), STEEL.shade(1.1), (0, 45 if (i + j) % 2 else -45, 0), bevel=0, fine=2)
        for s in (-1, 1):
            rod(k, (s * .50, 0, .05), (s * .50, top, .05), .022, c, 8)
        k.box((.98, .10, .004), (0, top - .08, W - m * run + .02), YELLOW, bevel=0, fine=2)


@parted("handrail", {"": [0], "__iron": [1]})
def handrail(k, n):
    """Along a walk or a quay, 2.4 m."""
    if n == 0:
        for x in (-1.1, 0, 1.1):
            rod(k, (x, 0, 0), (x, 1.05, 0), .024, ZINC, 10)
            k.lathe([(.070, 0), (.070, .010), (.030, .014), (.028, .04)], (x, 0, 0), ZINC, sides=16)
            for i in range(3):
                a = TAU * i / 3
                k.bolt((x + math.cos(a) * .052, .012, math.sin(a) * .052), .007, STEEL, fine=1)
        for y in (.55, 1.05):
            rod(k, (-1.2, y, 0), (1.2, y, 0), .024, ZINC, 10)
            for x in (-1.1, 0, 1.1):
                k.ball(.034, (x, y, 0), ZINC, 10, fine=2)
        return
    for x in (-1.15, 1.15):
        k.box((.05, 1.05, .05), (x, .525, 0), IRON, bevel=.005)
        k.lathe([(.034, 0), (.034, .01), (.015, .02), (.032, .05), (.022, .085), (0, .10)], (x, 1.05, 0), IRON, sides=12)
    k.box((2.30, .045, .055), (0, 1.0, 0), IRON, bevel=.012)
    k.box((2.26, .030, .014), (0, .12, 0), IRON, bevel=.002)
    for i in range(17):
        x = -1.04 + i * .13
        rod(k, (x, .12, 0), (x, .99, 0), .0075, IRON, 6)
        if i % 4 == 2:                                          # scrolls
            for s in (-1, 1):
                p = [(x + s * (.012 + .046 * (1 - q / 14) * (1 - math.cos(q * .62)) * .8), .55 + .075 * (1 - q / 18) * math.sin(q * .62 + .3), 0) for q in range(15)]
                k.tube(p, .005, IRON, 5, fine=1)
            k.ball(.018, (x, .55, 0), IRON, 8, fine=2)


# ---------------------------------------------------------------------------------------------------------- power, air, ice
@prop("transformer_pad", 2)
def transformer_pad(k, n):
    """The green box on its slab, small for a street and large for a mill."""
    w, h, d = ((.95, .82, .85), (1.75, 1.55, 1.30))[n]
    k.box((w + .30, .10, d + .35), (0, .05, 0), CONCRETE, bevel=.012)
    k.box((w, h, d * .62), (0, .10 + h / 2, -d * .17), GREEN, bevel=.012)
    k.box((w, h * .88, d * .36), (0, .10 + h * .44, d * .33), GREEN.shade(1.05), bevel=.010)
    k.box((w + .05, .035, d * .66), (0, .10 + h + .012, -d * .17), GREEN.shade(.92), (2, 0, 0), bevel=.008)
    k.box((w + .03, .030, d * .40), (0, .10 + h * .89, d * .34), GREEN.shade(.92), (6, 0, 0), bevel=.008)
    k.box((.008, h * .80, .004), (0, .10 + h * .43, d * .511), HOLE, bevel=0, fine=2)
    k.box((.05, .10, .035), (.06, .10 + h * .48, d * .525), CAST, bevel=.005)
    k.box((.035, .042, .020), (.06, .10 + h * .39, d * .54), BRASS, bevel=.004)
    for s in (-1, 1):
        for y in (.18, .72):
            rod(k, (s * w * .485, .10 + h * y - .04, d * .515), (s * w * .485, .10 + h * y + .04, d * .515), .009, STEEL, 7, fine=1)
        for i in range(9 if n else 6):                            # cooling fins
            k.box((.05, h * .62, .010), (s * (w / 2 + .022), .10 + h * .52, -d * .42 + i * (.055 if n == 0 else .068)), GREEN.shade(.9), bevel=.001, fine=0 if i % 2 == 0 else 2)
    k.pane(.20, .14, (-w * .26, .10 + h * .62, d * .512), "danger")
    k.text("PHL 40%d7" % (n + 1), .055, (w * .27, .10 + h * .74, d * .512), YELLOW, font=HEAVY, depth=0, fine=2)
    k.box((.16, .09, .003), (w * .27, .10 + h * .22, d * .512), PAPER, bevel=0, fine=2)
    if n:
        k.pane(.62, .46, (-.32, .10 + h * .28, d * .5125), "tag_1", fine=1)


@prop("air_machine", 2)
def air_machine(k, n):
    """Air and water for a quarter and a half, and one that takes the money and does nothing."""
    c = PAINT.of("b8302a") if n == 0 else PAINT.of("8a8c88")
    k.box((.62, .10, .52), (0, .05, 0), CONCRETE, bevel=.010)
    k.box((.46, 1.22, .36), (0, .71, 0), c, bevel=.018)
    k.box((.50, .24, .40), (0, 1.44, 0), WHITE, bevel=.020)
    k.text("AIR", .165, (0, 1.44, .2035), RED if n == 0 else BLACK, font=HEAVY, depth=.004)
    k.box((.34, .30, .012), (0, 1.12, .182), STEEL, bevel=.003)
    k.box((.012, .042, .004), (.09, 1.18, .190), HOLE, bevel=0, fine=2)
    k.box((.05, .07, .008), (.09, 1.18, .188), CHROME, bevel=.002)
    k.cyl(.022, .016, (-.08, 1.18, .194), RED if n == 0 else BLACK, (90, 0, 0), sides=16)
    k.text("$1.50  4 MIN", .030, (0, 1.045, .1885), BLACK, font=HEAVY, depth=0, fine=2)
    k.box((.09, .07, .02), (.09, .92, .185), CHROME, bevel=.004, fine=2)
    for i in range(6):
        k.box((.30, .010, .006), (0, .28 + i * .035, .181), HOLE, bevel=0, fine=2)
    for s, col in ((-1, RUBBER), (1, Mat("rubber", "24507a"))):     # both hoses on their hooks
        k.box((.06, .05, .10), (s * .26, 1.10, .05), CAST, bevel=.006)
        for q in range(3):
            pts = [(s * (.262 + q * .017), .80 + .30 * math.cos(a), .05 + .17 * math.sin(a)) for a in [TAU * i / 18 for i in range(18)]]
            if n == 0 or s > 0 or q == 0:
                k.tube(pts, .0095, col, 6, close=True, fine=0 if q == 0 else 1)
    if n == 0:
        k.tube([(-.27, .50, .10), (-.27, .40, .18), (-.20, .34, .24)], .0095, RUBBER, 6)
        k.tube([(-.20, .34, .24), (-.17, .33, .27), (-.14, .36, .28)], [.010, .013, .008], CHROME, 8)
    else:
        k.tube([(-.27, .50, .10), (-.29, .16, .18), (-.38, .02, .28), (-.30, .012, .42), (-.12, .012, .46)], .0095, RUBBER, 6)
        k.pane(.26, .17, (0, 1.10, .194), "outoforder", (0, 0, -4))
        k.pane(.40, .30, (0, .62, .1815), "tag_2", (0, 0, 8), fine=1)


@prop("ice_chest", 2)
def ice_chest(k, n):
    """The freezer in front of the gas station; the other one has a chain round it."""
    w, h, d = 1.55, 1.25, .78
    k.box((w, h, d), (0, .14 + h / 2, 0), WHITE, bevel=.020)
    k.box((w - .10, .14, d - .10), (0, .07, 0), HOLE, bevel=0)
    k.box((w, .40, .12), (0, .14 + h + .19, -d / 2 + .07), WHITE, bevel=.015)
    k.text("ICE", .30, (0, .14 + h + .195, -d / 2 + .132), PAINT.of("2468a8"), font=HEAVY, depth=.004)
    for i, x in enumerate((-.60, .60)):                          # snow on the letters
        k.box((.24, .24, .003), (x, .14 + h + .19, -d / 2 + .132), PAINT.of("2468a8"), (0, 0, 45), bevel=0, fine=2)
        for a in (0, 60, 120):
            k.box((.016, .20, .003), (x, .14 + h + .19, -d / 2 + .135), WHITE, (0, 0, a), bevel=0, fine=2)
    for s in (-1, 1):
        k.box((w / 2 - .07, h - .16, .035), (s * (w / 4 - .01), .14 + h / 2, d / 2 + .016), WHITE.shade(.95), bevel=.010)
        k.pane(w / 2 - .20, h - .42, (s * (w / 4 - .01), .14 + h / 2 + .04, d / 2 + .0345), "vend_ice")
        k.box((.030, .30, .045), (s * .075, .14 + h * .55, d / 2 + .050), CHROME, bevel=.008)
        for y in (.30, 1.18):
            k.box((.05, .07, .05), (s * (w / 2 - .03), y, d / 2 + .02), CHROME, bevel=.005, fine=2)
    for i in range(10):
        k.box((.80, .008, .004), (0, .165 + i * .013, d / 2 + .001), HOLE, bevel=0, fine=1)
    k.tube([(.60, .16, -d / 2), (.62, .03, -d / 2 - .06), (.95, .012, -d / 2 - .03)], .009, BLACK, 6, fine=2)
    if n:
        for i in range(13):
            t = i / 12
            k.push((-.14 + .28 * t, .86 - .10 * math.sin(math.pi * t), d / 2 + .080), (90 * (i % 2), 0, 35 - 70 * t))
            k.lathe([(.011, -.004), (.018, 0), (.011, .004)], (0, 0, 0), STEEL, (90, 0, 0), sides=8, squash=(1.4, 1), fine=1)
            k.pop()
        k.box((.060, .055, .025), (0, .700, d / 2 + .085), BRASS, bevel=.005)
        k.tube([(-.018, .725, d / 2 + .085), (-.018, .755, d / 2 + .085), (0, .770, d / 2 + .085), (.018, .755, d / 2 + .085), (.018, .725, d / 2 + .085)], .0045, CHROME, 7)
        k.pane(.30, .20, (.38, 1.12, d / 2 + .038), "closed", (0, 0, 3))


# ------------------------------------------------------------------------------------------------------------- where to
@parted("wayfinding", {"": [0], "__map": [1], "__trail": [2]})
def wayfinding(k, n):
    """Arms that point, a map in a frame, the board where a trail starts."""
    if n == 0:
        rod(k, (0, 0, 0), (0, 2.75, 0), .042, IRON, 16)
        k.lathe([(.12, 0), (.12, .05), (.075, .09), (.065, .20), (.045, .23)], (0, 0, 0), IRON, sides=20)
        k.lathe([(.050, 0), (.055, .02), (.02, .05), (.045, .10), (0, .15)], (0, 2.75, 0), IRON, sides=16)
        for i, (t, turn, c) in enumerate((("FERRY 0.3 MI", 0, "1f3f5a"), ("FISH MARKET", 12, "5a2a22"), ("OLD TOWN", 190, "1f3f5a"), ("LIBRARY", 75, "2f4a38"), ("RESTROOMS", 250, "2f4a38"))):
            k.push((0, 2.55 - i * .20, 0), (0, turn, 0))
            k.cut([(.045, -.075), (.80, -.075), (.90, 0), (.80, .075), (.045, .075)], .022, (0, 0, 0), PAINT.of(c), bevel=.003)
            for s in (-1, 1):
                k.text(t, .070, (.42, 0, s * .0115), WHITE, (0, 0 if s > 0 else 180, 0), font=SANS, depth=0, fine=2, width=.66)
            k.lathe([(.050, -.05), (.056, -.045), (.056, .045), (.050, .05)], (0, 0, 0), IRON, sides=14)
            k.pop()
    elif n == 1:
        for x in (-.62, .62):
            k.box((.09, 2.05, .09), (x, 1.02, 0), IRON, bevel=.008)
            k.box((.16, .02, .16), (x, .01, 0), IRON, bevel=.003, fine=2)
        k.box((1.20, 1.22, .06), (0, 1.28, 0), PAINT.of("24303a"), bevel=.008)
        k.pane(1.06, .90, (0, 1.20, .033), "map", gloss=.6)
        k.box((1.40, .24, .10), (0, 2.02, 0), PAINT.of("1f3f5a"), bevel=.012)
        k.text("PORT HALLOWAY WATERFRONT", .075, (0, 1.985, .052), WHITE, font=HEAVY, depth=0, fine=2)
        k.cyl(.020, .004, (.13, 1.12, .036), RED, (90, 0, 0), sides=14, fine=2)
        k.text("YOU ARE HERE", .030, (.26, 1.108, .037), RED, font=HEAVY, depth=0, fine=1)
        k.pane(.18, .14, (-.42, .77, .035), "sticker_1", (0, 0, 12), fine=2)
    else:
        for x in (-.85, .85):
            k.cyl(.075, 2.10, (x, 1.05, 0), OLD, sides=12, bevel=.01)
        for y in (.75, 1.80):
            k.box((1.70, .14, .06), (0, y, 0), OLD, bevel=.008)
        k.box((1.56, .90, .03), (0, 1.27, .02), OLD.shade(.8), bevel=.004)
        for s in (-1, 1):                                        # a little roof with shakes
            k.box((2.15, .03, .48), (0, 2.23, s * .20), OLD.shade(.7), (s * 28, 0, 0), bevel=.004)
            for i in range(14):
                for r in range(3):
                    k.box((.145, .012, .19), (-1.0 + i * .154 + (r % 2) * .03, 2.305 - r * .072, s * (.085 + r * .135)), CEDAR.shade(k.r.uniform(.55, .85)), (s * 31, 0, 0), bevel=0, fine=2 if (i + r) % 2 else 1)
        k.text("SKERROW HEAD TRAIL", .085, (0, 1.80, .032), YELLOW, font=HEAVY, depth=.004, fine=2)
        k.pane(.62, .72, (-.42, 1.26, .037), "trail")
        k.pane(.42, .32, (.20, 1.48, .037), "beware")
        k.pane(.30, .40, (.20, 1.05, .037), "flyer_cat", (0, 0, 3))
        k.pane(.32, .44, (.56, 1.30, .037), "help", (0, 0, -2), fine=2)
        k.box((.22, .26, .14), (.60, .90, .10), OLD, bevel=.005)
        k.pane(.12, .08, (.60, .93, .172), "map", fine=2)


# ------------------------------------------------------------------------------------------------------- docks, drums, rest
def cleat(k, x, y, z, turn=0):
    k.push((x, y, z), (0, turn, 0))
    for s in (-1, 1):
        k.box((.030, .06, .035), (s * .045, .03, 0), CAST, bevel=.006)
    k.tube([(-.16, .078, 0), (-.08, .066, 0), (.08, .066, 0), (.16, .078, 0)], [.012, .020, .020, .012], CAST, 8)
    k.pop()


@parted("dock_piece", {"": [0], "__gangway": [1], "__piling": [2, 3], "__ladder": [4], "__fender": [5]})
def dock_piece(k, n):
    """What a marina is put together from. The float's deck is 0.5 m up."""
    if n == 0:
        for z in (-.80, 0, .80):
            k.box((2.90, .34, .56), (0, .17, z), PLASTIC.of("23262a"), bevel=.030)
        for z in (-1.12, 1.12):
            k.box((3.0, .16, .06), (0, .40, z), OLD.shade(.8), bevel=.005)
            k.box((3.0, .06, .025), (0, .40, z * 1.04), RUBBER, bevel=.010)
        for i in range(20):
            k.box((.143, .036, 2.28), (-1.425 + i * .150, .482, 0), OLD.shade(k.r.uniform(.82, 1.15)), (0, k.r.uniform(-.15, .15), 0), bevel=.004)
            for s in (-1, 1):
                k.cyl(.006, .002, (-1.425 + i * .150, .5005, s * 1.05), RUST, sides=6, bevel=0, fine=1)
        for x, z, t in ((-1.1, .95, 0), (1.1, .95, 0), (0, -.95, 0)):
            cleat(k, x, .50, z, t)
        for q in range(4):
            r = .15 - q * .026
            k.tube([(.55 + math.cos(TAU * i / 16) * r, .512, .72 + math.sin(TAU * i / 16) * r) for i in range(16)], .012, ROPE, 6, close=True, fine=0 if q == 0 else 2)
        k.tube([(.70, .512, .72), (.90, .512, .80), (1.02, .53, .93), (1.10, .56, .95)], .012, ROPE, 6)
    elif n == 1:
        a = math.degrees(math.atan2(1.2, 4.6))
        k.push((0, .75, 0), (a, 0, 0))
        for s in (-1, 1):
            for y in (-.10, .85):
                rod(k, (s * .52, y, -2.4), (s * .52, y, 2.4), .024, ZINC, 9)
            for i in range(9):
                z = -2.4 + i * .6
                rod(k, (s * .52, -.10, z), (s * .52, .85, z), .017, ZINC, 7)
                if i < 8:
                    rod(k, (s * .52, -.10 if i % 2 else .85, z), (s * .52, .85 if i % 2 else -.10, z + .6), .011, ZINC, 6)
        for i in range(24):
            k.box((1.02, .022, .185), (0, -.075, -2.30 + i * .2), ZINC.shade(k.r.uniform(.92, 1.06)), bevel=.002, fine=0)
            k.box((1.00, .012, .018), (0, -.060, -2.30 + i * .2), YELLOW if i in (0, 23) else BLACK, bevel=0, fine=2)
        for s in (-1, 1):
            k.cyl(.075, .05, (s * .40, -.16, 2.42), RUBBER, (0, 0, 90), sides=16)
        k.pop()
    elif n < 4:
        r = .16
        k.lathe([(r * 1.04, 0), (r * 1.05, .9), (r, 1.5), (r * .98, 3.4), (r * .92, 3.45), (0, 3.45)], (0, 0, 0), OLD.shade(.62), sides=18)
        for i in range(60):                                      # what grew on it as far as the tide goes
            a, y = k.r.uniform(0, TAU), k.r.uniform(.05, 1.45)
            k.ball(k.r.uniform(.010, .024), (math.cos(a) * r * 1.02, y, math.sin(a) * r * 1.02), Mat("stone", "c8c4b4") if i % 3 else Mat("stone", "2c3440"), 5, squash=(1, .8, 1), fine=0 if i % 5 == 0 else 1)
        k.lathe([(r * 1.07, 1.02), (r * 1.10, 1.25), (r * 1.03, 1.50)], (0, 0, 0), LEAFY, sides=16)
        if n == 2:
            k.lathe([(r * 1.10, 3.38), (r * 1.10, 3.46), (.03, 3.72), (0, 3.73)], (0, 0, 0), WHITE, sides=18)
            k.lathe([(r * 1.0, 2.60), (r * 1.10, 2.63), (r * 1.10, 2.67), (r * 1.0, 2.70)], (0, 0, 0), STEEL, sides=18)
        else:
            for q in range(5):
                k.tube([(math.cos(TAU * i / 14) * (r + .012), 2.70 + q * .026 + .01 * math.sin(i), math.sin(TAU * i / 14) * (r + .012)) for i in range(14)], .013, ROPE, 6, close=True, fine=0 if q in (0, 4) else 2)
            k.tube([(r, 2.72, .03), (r + .06, 2.55, .05), (r + .03, 2.20, .04), (r + .05, 1.95, .06)], .013, ROPE, 6)
    elif n == 4:
        for s in (-1, 1):
            k.tube([(s * .22, 0, .14), (s * .22, 2.30, .14), (s * .22, 2.62, .10), (s * .22, 2.72, -.06), (s * .22, 2.62, -.26), (s * .22, 2.15, -.30)], .021, ZINC, 9)
            for y in (.5, 1.7):
                k.box((.05, .05, .13), (s * .22, y, .075), ZINC, bevel=.004)
        for i in range(8):
            rod(k, (-.22, .12 + i * .28, .14), (.22, .12 + i * .28, .14), .017, ZINC if i > 2 else RUST, 8)
        for i in range(18):
            k.ball(k.r.uniform(.008, .016), (k.r.choice((-.22, .22)) + k.r.uniform(-.02, .02), k.r.uniform(.02, .75), .16), Mat("stone", "c8c4b4"), 5, fine=1)
    else:
        k.lathe([(.02, 0), (.085, .05), (.105, .12), (.105, .52), (.085, .59), (.035, .63), (.030, .68), (0, .68)], (0, 0, 0), Mat("vinyl", "e6e4dc"), sides=20)
        for y in (.05, .585):
            k.lathe([(.086, y - .022), (.098, y), (.090, y + .022)], (0, 0, 0), Mat("vinyl", "24508a"), sides=20)
        k.tube([(0, .67, 0), (.01, .80, 0), (-.01, .98, 0), (.05, 1.10, .02)], .009, ROPE, 6)


LEAFY = Mat("leaf", "2c3c22")


@parted("chemical_drum", {"": [0], "__leaking": [1]})
def chemical_drum(k, n):
    """A plastic drum nobody should open; one that already gave up."""
    c = PLASTIC.of("1f4f8a") if n == 0 else PLASTIC.of("3a5a4a")
    if n:
        k.push((0, .285, 0), (0, 0, 90))
        k.push((0, -.44, 0), (0, 35, 0))
    k.lathe([(0, 0), (.27, 0), (.285, .025), (.285, .28), (.272, .30), (.285, .32), (.285, .58), (.272, .60), (.285, .62), (.285, .82), (.262, .875), (.262, .89), (.225, .89), (.22, .865), (0, .865)], (0, 0, 0), c, sides=30)
    for s in (-1, 1):
        k.cyl(.036, .028, (s * .14, .878, 0), BLACK if n == 0 or s < 0 else HOLE, sides=16)
        k.box((.05, .010, .010), (s * .14, .895, 0), BLACK, bevel=.002, fine=2)
    k.lathe([(.288, .84), (.300, .85), (.300, .875), (.268, .885)], (0, 0, 0), ZINC, sides=28)
    k.push((0, .45, .2865), (0, 0, 0))
    k.pane(.18, .18, (-.095, 0, 0), "corrosive", (0, -18, 0))
    k.pane(.18, .18, (.095, 0, 0), "flammable", (0, 18, 0))
    k.pop()
    if n:
        k.pop()
        k.pop()
        goo = Mat("chrome", "7a9a1c")
        for i in range(6):
            a = i * 1.1
            r = [.42, .30, .26, .22, .16, .12][i]
            o = [(math.cos(TAU * q / 16) * r * (1 + .16 * math.sin(q * 1.9 + i)), math.sin(TAU * q / 16) * r * (1 + .12 * math.cos(q * 2.3 + i))) for q in range(16)]
            k.cut(o, .004, (-.62 - .05 * i + .32 * math.sin(a * 2), .004 + i * .0006, .32 * math.cos(a) * (i > 0)), goo.shade(1 - i * .05), (-90, 0, 0), bevel=0, fine=0 if i < 3 else 2)
        k.tube([(-.455, .16, .02), (-.475, .10, .02), (-.480, .01, .02)], [.012, .016, .030], goo, 7)


@prop("hammock")
def hammock(k, n):
    """Between two steel feet, slept in."""
    for s in (-1, 1):
        k.tube([(s * 1.50, 1.12, 0), (s * 1.25, .45, 0), (s * .95, .06, 0), (0, .05, 0)], .028, IRON, 10)
        rod(k, (s * .95, .035, -.50), (s * .95, .035, .50), .026, IRON, 10)
        for z in (-.50, .50):
            k.ball(.034, (s * .95, .035, z), RUBBER, 10, fine=2)
        k.lathe([(.022, -.005), (.030, 0), (.022, .005)], (s * 1.46, 1.08, 0), CHROME, (90, 0, 0), sides=12, fine=2)
        for i in range(7):
            t = -1 + i / 3
            k.tube([(s * 1.44, 1.06, 0), (s * 1.18, .84, t * .22), (s * .98, .70 + abs(t) * .06, t * .42)], .005, ROPE, 5, fine=0 if i % 3 == 0 else 1)
        k.cyl(.017, .92, (s * .97, .715, 0), WOOD, (90, 0, 0), sides=10)
    cols = ("a8402c", "d8b048", "2f5a6a", "e0d6bc")
    for i in range(8):                                          # stripes of cloth
        z0, z1 = -.42 + i * .105, -.42 + (i + 1) * .105
        m, v, f = 10 if k.lod == 0 else 6 if k.lod == 1 else 4, [], []
        for j in range(m + 1):
            t = -1 + 2 * j / m
            for z in (z0, z1):
                v.append((t * .97, .36 + .345 * t * t + abs(z) ** 2 * (.9 - .5 * t * t), z))
        o = len(v)
        v += [(x, y - .008, z) for x, y, z in v]
        for j in range(m):
            a = j * 2
            f += [(a, a + 1, a + 3, a + 2), (o + a, o + a + 2, o + a + 3, o + a + 1)]
        k.add(v, f, FABRIC.of(cols[i % 4]))
    k.soft((.34, .11, .56), (-.62, .575, 0), FABRIC.of("e4dcc8"), (0, 0, -24), .5, .5)
