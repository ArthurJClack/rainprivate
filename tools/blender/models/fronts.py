"""What hangs on and stands before the fronts of buildings: placed by src/bake/buildings.gd, rows in data/props.json. The wall is at
z = 0, the street at +z."""
import math

from kit import CAST, CHROME, FABRIC, GLASS, LEAF, PAINT, PAPER, PLASTIC, RAW, RUBBER, STEEL, WOOD, Mat
from .rough import RUST, WHITE
from .shops import BLACK
from .tools import BRASS, HEAVY, SANS, TAU, rod
from .yard import prop

IRON = PAINT.of("23282a")
CLAY = PAINT.of("a8583a")
FLOOR = .51                                           # the landing before a front door (_stoop in src/bake/buildings.gd)


def pot(k, at, s=1.0, c=CLAY, leaf="4d7a3a", bloom=None, n=14):
    k.push(at, (0, 0, 0), s)
    k.lathe([(0, 0), (.085, 0), (.115, .17), (.128, .172), (.128, .205), (.108, .203), (.102, .165), (0, .165)], (0, 0, 0), c, sides=20)
    for i in range((n, n // 2, 4)[k.lod]):
        a = i * 2.399
        t = .35 + (i * 5 % 7) / 9
        h = .10 + (i * 3 % 5) * .035
        x, z = math.cos(a) * t * .17, math.sin(a) * t * .17
        k.push((x, .17 + h, z), ((i * 37 % 60) - 20, math.degrees(-a), 20))
        k.loft([[(-u, 0, q), (0, .010, q), (u, 0, q)] for u, q in ((.004, -.055), (.032, -.015), (.030, .025), (.004, .065))], LEAF.of(leaf).shade(.8 + (i % 4) * .12), caps=False, close=False)
        k.pop()
        if k.lod < 2:
            k.tube([(0, .16, 0), (x * .6, .17 + h * .6, z * .6), (x, .17 + h, z)], .003, LEAF.of(leaf).shade(.7), 3, fine=2)
        if bloom and i % 2 == 0:
            k.ball(.022, (x, .185 + h, z), PAINT.of(bloom), 8, squash=(1, .7, 1), fine=2)
    k.pop()


def turned(k, x, z, y0, y1, m, r=.05):
    """A post off a lathe with square ends."""
    h = y1 - y0
    k.box((r * 2.1, .30, r * 2.1), (x, y0 + .15, z), m, bevel=.004)
    k.box((r * 2.1, .22, r * 2.1), (x, y1 - .11, z), m, bevel=.004)
    a, b = .30, h - .22
    prof = [(r * .9, a), (r * 1.05, a + .02), (r * .7, a + .05), (r, a + .12), (r * 1.02, a + (b - a) * .35), (r * .74, b - .14), (r * 1.0, b - .07), (r * .72, b - .03), (r * .95, b)]
    k.lathe(prof, (x, y0, z), m, sides=16)


def rail(k, x, z0, z1, m, iron=False):
    """Beside the landing, from the wall to the post."""
    y = FLOOR
    if iron:
        rod(k, (x, y + .86, z0), (x, y + .86, z1), .016, m, 8)
        rod(k, (x, y + .12, z0), (x, y + .12, z1), .010, m, 6)
        for i in range(7):
            z = z0 + (z1 - z0) * (i + .5) / 7
            rod(k, (x, y + .12, z), (x, y + .86, z), .007, m, 6)
    else:
        k.box((.075, .040, z1 - z0), (x, y + .86, (z0 + z1) / 2), m, bevel=.008)
        k.box((.045, .040, z1 - z0), (x, y + .13, (z0 + z1) / 2), m, bevel=.004)
        for i in range(6):
            k.box((.032, .70, .032), (x, y + .49, z0 + (z1 - z0) * (i + .5) / 6), m, bevel=.003)


@prop("porch_hood", 5)
def porch_hood(k, n):
    """Over a front door and beside it: 0 gable on turned posts, 1 flat on square ones, 2 iron and glass, 3 cedar shingles, 4 tin that
    has seen things."""
    m = (WHITE.shade(.88), PAINT.of("35443c"), IRON, RAW.of("8a6440"), PAINT.of("8f8a7c"))[n]
    y1 = 2.86
    for s in (-1, 1):
        x = s * .95
        if n == 0:
            turned(k, x, .98, FLOOR, y1, m)
        elif n == 2:
            rod(k, (x, FLOOR, .98), (x, y1, .98), .022, m, 10)
            k.cyl(.055, .014, (x, FLOOR + .007, .98), m, sides=16, bevel=.003, fine=2)
            for e in (-1, 1):                         # a scroll
                k.tube([(x, y1 - .30, .98), (x - s * .06, y1 - .16, .98), (x - s * .16, y1 - .06, .98), (x - s * .30, y1 - .015, .98)] if e > 0 else
                       [(x, y1 - .30, .98), (x, y1 - .16, .92), (x, y1 - .06, .82), (x, y1 - .015, .68)], .011, m, 6, fine=2)
        else:
            k.box((.10, y1 - FLOOR, .10), (x, (y1 + FLOOR) / 2, .98), m, bevel=.006)
            k.box((.14, .10, .14), (x, FLOOR + .05, .98), m, bevel=.006, fine=2)
            k.box((.14, .06, .14), (x, y1 - .03, .98), m, bevel=.006, fine=2)
            k.push((x - s * .16, y1 - .16, .98), (0, 0, s * 45))
            k.box((.05, .42, .06), (0, 0, 0), m, bevel=.004)
            k.pop()
        rail(k, x, .03, .92, m, n == 2)
        k.box((.09, .13, 1.02), (x, y1 + .02, .53), m, bevel=.005)
    k.box((2.02, .15, .09), (0, y1 + .02, .98), m, bevel=.005)
    if n == 0 or n == 3:                              # a gable
        top, half, out = .52, 1.16, 1.14
        a = math.degrees(math.atan2(top, half))
        length = math.hypot(top, half)
        for s in (-1, 1):
            k.push((s * half / 2, y1 + .09 + top / 2, out / 2), (0, 0, -s * a))
            k.box((length + .02, .035, out), (0, 0, 0), RAW, bevel=.003)
            rows = 7
            for i in range(rows if k.lod < 2 else 1):
                w = (length + .02) / rows if k.lod < 2 else length + .02
                x = s * (length / 2 - (i + .5) * w) if k.lod < 2 else 0
                if k.lod == 0:
                    for j in range(9):
                        q = (out + .04) / 9
                        k.box((w * 1.25, .012, q * .95), (x, .027, -out / 2 - .02 + (j + .5) * q + (i % 2) * .03 - .015), (PAINT.of("3a3e42") if n == 0 else RAW.of("6a5a48")).shade(k.r.uniform(.8, 1.15)), (0, 0, s * 3), bevel=.001)
                else:
                    k.box((w * 1.2, .014, out + .04), (x, .027, 0), PAINT.of("3a3e42") if n == 0 else RAW.of("6a5a48"), (0, 0, s * 3 if k.lod == 1 else 0), bevel=0)
            k.box((length + .06, .11, .030), (0, -.015, out / 2 + .010), m, bevel=.003)
            k.pop()
        k.cut([(-1.02, 0), (1.02, 0), (0, .46)], .020, (0, y1 + .10, .98), m.shade(.92), bevel=0)
        if n == 0:
            for q in range(5):                        # a sun in it
                g = math.radians(18 + q * 36)
                rod(k, (math.cos(g) * .06, y1 + .12 + math.sin(g) * .06, .994), (math.cos(g) * (.30 + .10 * abs(math.cos(g))), y1 + .12 + math.sin(g) * .28, .994), .012, m, 5, fine=2)
        else:
            k.cut([(-.10, 0), (.10, 0), (.05, .12), (-.05, .12)], .02, (0, y1 + .14, .995), RAW.of("4a3a2a"), bevel=.002, fine=2)
    elif n == 1:
        k.box((2.30, .10, 1.20), (0, y1 + .14, .58), m, bevel=.010)
        k.box((2.38, .05, 1.26), (0, y1 + .215, .60), m.shade(1.15), bevel=.010)
        for i in range(12):
            k.box((.06, .055, .05), (-1.05 + i * .191, y1 + .062, 1.05), m.shade(1.1), bevel=.004, fine=2)
    elif n == 2:
        for i in range(6):
            x = -1.10 + i * .44
            rod(k, (x, y1 + .38, .01), (x, y1 + .09, 1.16), .013, m, 6)
        rod(k, (-1.12, y1 + .09, 1.16), (1.12, y1 + .09, 1.16), .016, m, 8)
        rod(k, (-1.12, y1 + .38, .02), (1.12, y1 + .38, .02), .016, m, 8)
        k.push((0, y1 + .250, .585), (math.degrees(math.atan2(.29, 1.15)), 0, 0))
        k.box((2.22, .008, 1.19), (0, 0, 0), GLASS, bevel=0)
        k.pop()
    else:                                             # corrugated
        cols = (46, 23, 4)[k.lod]
        k.loft([[(-1.18 + 2.36 * i / cols, y1 + .34 + (.014 if i % 2 else -.014) * (k.lod < 2), 0) for i in range(cols + 1)],
                [(-1.18 + 2.36 * i / cols, y1 + .10 + (.014 if i % 2 else -.014) * (k.lod < 2), 1.24) for i in range(cols + 1)]], Mat("galvanized", "9a9890"), caps=False, close=False)
        k.box((2.2, .06, .05), (0, y1 + .105, .98), RAW, bevel=.003)
        k.box((.44, .003, .30), (.5, y1 + .245, .62), RUST, (10.6, 8, 0), bevel=0, fine=2)
    # What people leave beside their door.
    y = FLOOR
    k.box((.78, .014, .46), (0, y + .007, .30), (Mat("carpet", "6a5438"), Mat("rubber", "26282a"), Mat("carpet", "4a4a44"), Mat("carpet", "7a5a3a"), Mat("rubber", "2a2622"))[n], (0, (0, 2, 0, -3, 6)[n], 0), bevel=.003)
    k.text(("HOME", "WIPE", "OH NO", "HELLO", "GO AWAY")[n], .085, (0, y + .0145, .345), WHITE.shade(.75), (-90, (0, 2, 0, -3, 6)[n], 0), font=HEAVY, depth=0, fine=2)
    if n in (0, 2, 3):
        pot(k, (-.74, y, .76), 1.0, (CLAY, PAINT.of("2a3a44"), RAW.of("7a5a3a"))[(0, 2, 3).index(n)], ("4d7a3a", "2f5a34", "5a7a3a")[(0, 2, 3).index(n)], ("d84a5a", None, "e8b83a")[(0, 2, 3).index(n)])
    if n in (0, 1):
        pot(k, (.74, y, .80), .8, CLAY.shade(.85), "3f6a34", (None, "e8e4f0")[n])
    if n == 1:                                        # boots, wet
        for i in range(2):
            k.push((-.70 + i * .13, y, .30), (0, 8 - i * 20, 0))
            k.loft([[(math.cos(a) * u, q, math.sin(a) * u * 1.15) for a in [TAU * j / 10 for j in range(10)]] for u, q in ((.050, .06), (.052, .16), (.058, .27))], RUBBER.of("3a5a34"), caps=False)
            k.soft((.095, .085, .25), (0, .042, .06), RUBBER.of("3a5a34"), (0, 0, 0), .3, .5, n=6)
            k.box((.10, .018, .26), (0, .009, .06), RUBBER.of("1c1c1c"), bevel=.004, fine=2)
            k.pop()
    if n == 3:                                        # wood for the stove
        for i in range(11):
            row = 0 if i < 5 else 1 if i < 9 else 2
            x = .56 + (i - (0, 5, 9)[row]) * .092 + row * .046
            k.cyl(.044, .34, (x, y + .045 + row * .078, .24), RAW.of(("7a5a3a", "8a6a48", "6a4a30")[i % 3]), (90, 0, 0), sides=8, bevel=.002)
    if n == 4:
        k.lathe([(0, 0), (.13, 0), (.15, .30), (.158, .302), (.158, .315), (.142, .312), (.124, .02), (0, .02)], (.72, y, .60), PLASTIC.of("d8d4c8"), sides=20)
        for i in range(5):
            k.tube([(.72, y + .10, .60), (.70 + i * .02, y + .5, .58 + i * .015), (.62 + i * .06, y + .74 + i % 2 * .1, .50 + i * .05)], .009, RAW.of("8a6a48"), 5)
        k.box((.40, .26, .30), (-.70, y + .13, .24), Mat("cardboard", "b98f5f"), (0, 9, 0), bevel=.003)
        k.text("FREE", .085, (-.68, y + .11, .392), BLACK, (0, 9, 0), font=HEAVY, depth=0, fine=2)
    # Letters, for who has no slot in the door.
    if n in (1, 3, 4):
        k.box((.32, .20, .10), (-.86, 1.62, .055), (BLACK, PAINT.of("7a2a22"), STEEL)[(1, 3, 4).index(n)], bevel=.008)
        k.box((.33, .02, .12), (-.86, 1.727, .060), (BLACK, PAINT.of("7a2a22"), STEEL)[(1, 3, 4).index(n)], (12, 0, 0), bevel=.004)
        k.box((.20, .10, .005), (-.84, 1.76, .06), PAPER, (-10, 0, 5), bevel=0, fine=2)


@prop("fire_landing", 6)
def fire_landing(k, n):
    """One floor of a fire escape: 2.8 x 1.2, its grating at 0, the wall at z = -.6, and what the people behind that window keep on it."""
    m = (IRON, PAINT.of("2f3a36"), IRON, PAINT.of("4a2a22"), IRON, PAINT.of("2a2c30"))[n]
    for z in (-.58, .58):
        k.box((2.80, .07, .035), (0, -.02, z), m, bevel=.003)
    for x in (-1.385, 0, 1.385):
        k.box((.035, .07, 1.16), (x, -.02, 0), m, bevel=.003)
    bars = (34, 17, 0)[k.lod]
    for i in range(bars):
        k.box((2.74, .022, .008 if k.lod == 0 else .016), (0, .004, -.56 + 1.12 * (i + .5) / bars), m, bevel=0)
    for i in range(10 if k.lod == 0 else 0):
        k.box((.006, .012, 1.12), (-1.24 + i * .276, .008, 0), m, bevel=0)
    if k.lod == 2:
        k.box((2.74, .010, 1.12), (0, .0, 0), m.shade(.8), bevel=0)
    # Rails on three sides.
    for y in (.50, 1.0):
        k.box((2.80, .038, .030), (0, y, .58), m, bevel=.003)
        k.box((.030, .038, 1.16), (-1.385, y, 0), m, bevel=.003)
    for i in range(4):
        k.box((.036, 1.03, .036), (-1.385 + i * .923, .50, .58), m, bevel=.003)
        k.ball(.027, (-1.385 + i * .923, 1.035, .58), m, 8, fine=2)
    for i in range((25, 13, 0)[k.lod]):
        q = (25, 13)[k.lod] if k.lod < 2 else 1
        rod(k, (-1.36 + 2.72 * (i + .5) / q, .02, .58), (-1.36 + 2.72 * (i + .5) / q, .99, .58), .0065, m, 4)
    for i in range((10, 5, 0)[k.lod]):
        q = (10, 5)[k.lod] if k.lod < 2 else 1
        rod(k, (-1.385, .02, -.55 + 1.10 * (i + .5) / q), (-1.385, .99, -.55 + 1.10 * (i + .5) / q), .0065, m, 4)
    for x in (-1.2, 1.2):                             # what holds it on the wall
        rod(k, (x, -.62, -.58), (x, -.05, .50), .020, m, 8)
        k.box((.10, .16, .02), (x, -.62, -.59), m, bevel=.003, fine=2)
        for e in (-1, 1):
            k.bolt((x, -.62 + e * .05, -.578), .010, STEEL, (90, 0, 0))
    for i in range(3):                                # rust under the bolts
        k.box((.03, .16, .002), (-1.2 + i * 1.2, -.12, .599), RUST, bevel=0, fine=1)
    if n == 1:                                        # a garden
        for i in range(4):
            pot(k, (-1.18 + i * .30, .015, .40), .85 + (i % 2) * .25, (CLAY, PLASTIC.of("2a6a7a"), CLAY.shade(.8), PLASTIC.of("d8b83a"))[i], ("4d7a3a", "3f6a34", "6a8a3a", "2f5a34")[i], ("d84a5a", None, "e8b83a", None)[i], n=10)
        k.lathe([(0, 0), (.075, 0), (.085, .14), (.055, .17), (.055, .19)], (.42, .015, .34), PLASTIC.of("3a8a4a"), sides=16)
        k.tube([(.50, .05, .34), (.60, .12, .34), (.68, .24, .34)], .012, PLASTIC.of("3a8a4a"), 8)
        k.tube([(.36, .19, .34), (.33, .30, .34), (.42, .33, .34), (.48, .20, .34)], .009, PLASTIC.of("3a8a4a"), 6, fine=2)
    elif n == 2:                                      # washing
        k.tube([(-1.36, .98, .55), (0, .93, .52), (1.36, .98, .55)], .004, WHITE, 4)
        for i, (c, w, h) in enumerate((("b8433a", .42, .52), ("e8e4d8", .30, .62), ("3a5a8a", .46, .56), ("d8a83a", .26, .30), ("d8d4d0", .16, .26), ("d8d4d0", .16, .26))):
            x = -1.02 + i * .36
            k.push((x, .94, .52))
            k.loft([[(w * (u - .5), 0, .012 * math.sin(u * 9)), (w * (u - .5) * 1.04, -h * .5, .03 * math.sin(u * 8 + i)), (w * (u - .5) * 1.08, -h, .05 * math.sin(u * 7 + i * 2))] for u in [j / (8 if k.lod == 0 else 3) for j in range(9 if k.lod == 0 else 4)]], FABRIC.of(c), caps=False, close=False)
            for e in (-1, 1):
                k.box((.010, .045, .012), (e * w * .42, .005, 0), RAW, bevel=0, fine=1)
            k.pop()
    elif n == 3:                                      # someone sits here
        k.push((-.55, .015, .02), (0, 25, 0))
        for s in (-1, 1):
            rod(k, (s * .21, 0, .20), (s * .21, .72, -.22), .012, STEEL, 6)
            rod(k, (s * .21, 0, -.20), (s * .21, .42, .20), .012, STEEL, 6)
        k.box((.42, .010, .38), (0, .42, .01), FABRIC.of("2a7a5a"), bevel=.002)
        k.box((.42, .26, .010), (0, .60, -.17), FABRIC.of("2a7a5a"), (-28, 0, 0), bevel=.002)
        k.pop()
        k.lathe([(0, 0), (.055, 0), (.058, .12), (.050, .122), (.048, .01), (0, .01)], (.05, .015, .25), Mat("steel", "a08a5a"), sides=14)
        for i in range(5):
            k.cyl(.004, .028, (.05 + math.cos(i * 1.3) * .025, .125, .25 + math.sin(i * 1.3) * .025), WHITE, (60, i * 70, 0), sides=5, bevel=0, fine=1)
        for i in range(3):
            k.cyl(.032, .122, (.30 + i * .08, .078, .30 - (i % 2) * .08), PAINT.of(("c8a02a", "2a5a9a", "c8a02a")[i]), sides=14, bevel=.005, fine=2)
    elif n == 4:                                      # a bike nobody will steal up here
        for x in (-.95, .02):
            k.tube([(x + math.cos(a) * .32, .345 + math.sin(a) * .32, .40) for a in [TAU * i / 24 for i in range(24)]], .018, RUBBER, 6, close=True)
            k.tube([(x + math.cos(a) * .295, .345 + math.sin(a) * .295, .40) for a in [TAU * i / 20 for i in range(20)]], .007, CHROME, 5, close=True, fine=2)
            for i in range(14):
                a = TAU * i / 14
                rod(k, (x, .345, .40), (x + math.cos(a) * .295, .345 + math.sin(a) * .295, .40), .0012, CHROME, 3, fine=1)
        c = PAINT.of("d8582a")
        for a, b in (((-.95, .345), (-.62, .345)), ((-.62, .345), (-.72, .80)), ((-.95, .345), (-.74, .70)), ((-.62, .345), (-.12, .76)), ((-.73, .74), (-.13, .82)), ((-.14, .84), (.02, .345))):
            rod(k, (*a, .40), (*b, .40), .014, c, 8)
        k.box((.22, .05, .10), (-.74, .84, .40), BLACK, bevel=.015)
        k.tube([(-.10, .92, .66), (-.13, .94, .50), (-.14, .90, .40), (-.13, .94, .30), (-.10, .92, .14)], .011, CHROME, 7)
        k.cyl(.075, .010, (-.62, .345, .43), CHROME, (90, 0, 0), sides=18, bevel=.002, fine=2)
    elif n == 5:                                      # an air conditioner's drip pan, a dish, crates
        k.box((.44, .30, .34), (.55, .165, .20), PLASTIC.of("2a5a8a"), bevel=.006)
        for i in range(4):
            k.box((.36, .03, .345), (.55, .08 + i * .062, .20), BLACK, bevel=0, fine=2)
        k.box((.44, .30, .34), (.58, .468, .19), PLASTIC.of("8a2a2a"), (0, 6, 0), bevel=.006)
        k.lathe([(0, .02), (.16, .035), (.27, .10), (.275, .10), (.17, .030), (0, .012)], (-.80, .95, .62), WHITE.shade(.85), (60, 25, 0), sides=24)
        rod(k, (-.80, .90, .60), (-.80, .55, .59), .016, STEEL, 8)
        rod(k, (-.80, .95, .62), (-.70, 1.06, .86), .008, STEEL, 6, fine=2)
        k.box((.05, .05, .08), (-.70, 1.06, .87), WHITE.shade(.7), bevel=.008, fine=2)
        k.tube([(-.80, .60, .58), (-.90, .30, .56), (-1.0, .05, .50), (-1.1, .02, -.2), (-1.0, .05, -.58)], .005, BLACK, 5, fine=2)


@prop("cafe_set", 4)
def cafe_set(k, n):
    """A table outside with two chairs, as people left it."""
    top = (PAINT.of("2a4a3e"), Mat("stone", "d8d4c8"), RAW.of("9a7850"), PAINT.of("8a2f2a"))[n]
    leg = IRON
    if n == 2:
        for i in range(6):
            k.box((.105, .026, .70), (-.275 + i * .11, .735, 0), top.shade(.9 + (i % 3) * .08), bevel=.004)
        for s in (-1, 1):
            k.push((s * .24, .37, 0))
            for e in (-1, 1):
                k.box((.045, .84, .045), (0, 0, 0), top.shade(.8), (e * 32, 0, 0), bevel=.004)
            k.pop()
    else:
        k.lathe([(0, -.012), (.345, -.012), (.355, 0), (.345, .012), (0, .012)], (0, .738, 0), top, sides=32)
        k.cyl(.028, .70, (0, .37, 0), leg, sides=14, bevel=0)
        for i in range(4):
            a = TAU * i / 4 + .78
            k.tube([(0, .16, 0), (math.cos(a) * .14, .07, math.sin(a) * .14), (math.cos(a) * .27, .012, math.sin(a) * .27)], .014, leg, 7)
        k.lathe([(.10, 0), (.05, .03), (.028, .04)], (0, .690, 0), leg, sides=14, fine=2)
    for s, a, d in ((-1, 90 + 14, .56), (1, -90 + (9, -20, 6, 28)[n], .54)):
        k.push((s * d, 0, .02 * s), (0, a, 0))        # its back is at -z
        for x in (-.18, .18):
            rod(k, (x, 0, .19), (x * .95, .44, .17), .011, leg, 7)
            k.tube([(x, 0, -.21), (x, .44, -.18), (x, .66, -.20), (x * .9, .86, -.24)], .011, leg, 7)
        k.tube([(-.162, .86, -.24), (-.10, .905, -.25), (.10, .905, -.25), (.162, .86, -.24)], .011, leg, 7)
        if n == 1:
            for i in range(7):
                k.box((.045, .010, .37), (-.165 + i * .055, .452, -.005), RAW.of("a8825a"), bevel=.003)
        else:
            k.lathe([(0, 0), (.185, 0), (.195, .010), (.185, .020), (0, .020)], (0, .438, 0), top if n != 2 else RAW.of("9a7850"), sides=22)
        for i in range(3):
            k.tube([(-.10 + i * .10, .46, -.185), (-.10 + i * .10, .68, -.20), (-.08 + i * .08, .90, -.25)], .006, leg, 5, fine=2)
        k.pop()
    y = .751
    k.lathe([(0, .002), (.050, .003), (.078, .012), (.078, .015), (.048, .006), (0, .005)], (.13, y, .10), WHITE, sides=22, fine=2)
    k.lathe([(0, .004), (.024, .004), (.040, .052), (.042, .054), (.037, .052), (.022, .008), (0, .008)], (.13, y + .005, .10), WHITE, sides=18)
    k.cyl(.034, .002, (.13, y + .046, .10), PAINT.of("3a1f10"), sides=16, bevel=0, fine=2)
    k.tube([(.168, y + .045, .10), (.192, y + .040, .10), (.190, y + .020, .10), (.158, y + .018, .10)], .004, WHITE, 6, fine=2)
    k.lathe([(0, 0), (.050, 0), (.055, .022), (.048, .022), (.042, .006), (0, .006)], (-.16, y, -.06), (GLASS, BRASS, STEEL, PLASTIC.of("1a1a1c"))[n], sides=18)
    for i in range(3):
        k.cyl(.0038, .030, (-.16 + i * .015, y + .012, -.06 + (i - 1) * .02), WHITE, (80, i * 65, 0), sides=5, bevel=0, fine=1)
    k.box((.075, .085, .060), (-.02, y + .042, -.17), Mat("chrome", "9a9ea0"), bevel=.004)          # napkins
    k.box((.050, .050, .004), (-.02, y + .045, -.139), PAPER, bevel=0, fine=2)
    if n in (0, 3):
        k.push((-.08, y, .16), (0, 24, 0))
        k.box((.15, .004, .21), (0, .002, 0), PAPER, bevel=0)
        k.text("TIDE & TIMES", .016, (0, .0045, -.080), BLACK, (-90, 0, 0), font=HEAVY, depth=0, fine=1)
        for i in range(6):
            k.box((.12, .0004, .006), (0, .0045, -.045 + i * .022), PAINT.of("6a6a68"), bevel=0, fine=1)
        k.pop()
    if n == 1:                                        # furled, it rains
        k.cyl(.018, 2.25, (0, 1.12, 0), RAW, sides=12, bevel=0)
        k.lathe([(.020, 0), (.075, .05), (.085, .5), (.060, 1.0), (.024, 1.28), (0, 1.31)], (0, 1.02, 0), FABRIC.of("a83a2a"), sides=14)
        k.tube([(math.cos(a) * .087, 1.42, math.sin(a) * .087) for a in [TAU * i / 14 for i in range(14)]], .006, WHITE, 5, close=True, fine=2)
    if n == 2:
        pot(k, (.0, y, -.02), .45, PAINT.of("d8d4c8"), "4d7a3a", "e86a8a", n=8)
