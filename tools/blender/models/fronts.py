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
        blade = [[(-u, 0, q), (0, .010, q), (u, 0, q)] for u, q in ((.004, -.055), (.032, -.015), (.030, .025), (.004, .065))]
        for rings in (blade, blade[::-1]):            # both sides: an open loft has only one
            k.loft(rings, LEAF.of(leaf).shade(.8 + (i % 4) * .12), caps=False, close=False)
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


ROLL = (PAINT.of("5d6b66"), PAINT.of("7a4a38"), PAINT.of("8b8878"), PAINT.of("3a4a5c"), PAINT.of("5d6b66"))


def dock(k, n, w):
    """A loading door on the wall at z = 0, w wide, 3.4 high."""
    c, h, half = ROLL[n], 3.36, w / 2
    for s in (-1, 1):                                 # the rails it runs in, worn yellow where trucks come near
        k.box((.13, h + .06, .11), (s * (half + .065), h / 2, .055), STEEL, bevel=.004)
        k.box((.135, 1.1, .115), (s * (half + .065), .55, .057), PAINT.of("b8921f"), bevel=.004)
        for i in range(3):
            k.box((.137, .13, .117), (s * (half + .065), .18 + i * .36, .058), BLACK, bevel=0, fine=1)
        for i in range(5):
            k.bolt((s * (half + .065), .3 + i * .7, .112), .011, STEEL, (90, 0, 0))
    k.box((w + .42, .36, .30), (0, h + .22, .15), STEEL.of("5a5e5e"), bevel=.02)
    for s in (-1, 1):
        k.box((.02, .40, .34), (s * (half + .215), h + .22, .16), STEEL, bevel=.004)
    if n == 2:                                        # in panels, with a row of windows
        for i in range(6):
            y = .28 + i * .56
            k.box((w, .55, .05), (0, y, .045), c, bevel=.006)
            if i == 3:
                for j in range(4):
                    x = -half + w * (j + .5) / 4
                    k.box((w / 4 - .22, .30, .03), (x, y, .062), BLACK, bevel=.012)
                    k.box((w / 4 - .28, .24, .012), (x, y, .076), GLASS, bevel=0)
            else:
                for j in range(4):
                    k.box((w / 4 - .16, .36, .02), (-half + w * (j + .5) / 4, y, .068), c.shade(1.07), bevel=.009, fine=2)
    else:                                             # slats
        low = 1.62 if n == 4 else .10
        rows = (int((h - low) / .098), int((h - low) / .196), 1)[k.lod]
        step = (h - low) / rows
        if k.lod < 2:
            prof = []
            for i in range(rows):
                y = low + i * step
                prof += [(y + step * .06, .030), (y + step * .30, .062), (y + step * .70, .062), (y + step * .94, .030)]
            k.loft([[(half, y, z) for y, z in prof], [(-half, y, z) for y, z in prof]], c, caps=False, close=False)
        else:
            k.box((w, h - low, .05), (0, (h + low) / 2, .035), c, bevel=0)
        k.box((w, .10, .085), (0, low - .02, .050), STEEL, bevel=.006)
        k.box((w, .035, .06), (0, low - .085, .045), RUBBER, bevel=.006)
        if n == 4:                                    # halfway up: dark in there, strips of plastic, what waits for a truck
            k.box((w, low, .012), (0, low / 2, .008), Mat("rubber", "0b0c0d"), bevel=0)
            for i in range(int(w / .23)):
                k.box((.20, low - .06 - (i * 7 % 5) * .03, .006), (-half + .12 + i * .23, low / 2 + .04, .030 + (i % 2) * .008), Mat("chrome", "a8a48a", glass=True), (0, (i * 5 % 7) - 3, 0), bevel=0)
            for i, (x, a) in enumerate(((-half * .5, .9), (-half * .5 + .02, .5), (half * .35, .62))):
                k.box((.86, a - .16, .03), (x, .16 + (a - .16) / 2, .020), Mat("cardboard", ("b98f5f", "a87f50", "c09a6a")[i]), bevel=.002)
        else:
            k.box((.16, .035, .05), (0, .42, .085), BLACK, bevel=.01)                          # to pull it up by
            k.box((.05, .10, .03), (half - .16, .24, .080), STEEL, bevel=.004)
            k.box((.05, .055, .030), (half - .16, .165, .105), BRASS, bevel=.006)
            k.tube([(half - .178, .19, .105), (half - .172, .222, .105), (half - .148, .222, .105), (half - .142, .19, .105)], .0045, CHROME, 6, fine=1)
    # What trucks bump into, and a number.
    for s in (-1, 1):
        k.box((.22, .50, .11), (s * (half - .16), -.02 + .26, .13) if n != 4 else (s * (half + .30), .26, .055), RUBBER.of("1b1b1b"), bevel=.012)
        for e in (-1, 1):
            k.bolt(((s * (half - .16)) if n != 4 else s * (half + .30), .26 + e * .15, .186 if n != 4 else .112), .014, STEEL, (90, 0, 0))
    k.box((.36, .36, .012), (0, h + .22, .306), WHITE.shade(.82), bevel=.004)
    k.text(str((3, 7, 2, 5, 4)[n]), .27, (0, h + .22, .313), BLACK, font=HEAVY, depth=0)
    k.box((.32, .20, .008), (half + .42, 1.62, .005), PAINT.of("b8921f"), bevel=0)
    k.text("CHOCK", .045, (half + .42, 1.655, .010), BLACK, font=HEAVY, depth=0, fine=2)
    k.text("WHEELS", .045, (half + .42, 1.60, .010), BLACK, font=HEAVY, depth=0, fine=2)
    k.box((.13, .20, .07), (half + .42, 1.34, .035), PLASTIC.of("3a3c3c"), bevel=.01)               # up, stop, down
    for i, q in enumerate(("2f8a3a", "a8281e", "2a2c2c")):
        k.cyl(.020, .02, (half + .42, 1.40 - i * .055, .078), PLASTIC.of(q), (90, 0, 0), sides=12, bevel=.003, fine=2)
    if n == 1:
        for i, (x, y, a, b) in enumerate(((-.6, .52, .9, .10), (.5, 1.5, .5, .06), (-.9, 2.4, .35, .08))):
            k.box((a, b, .003), (x, y, .0645), RUST, (0, 0, i * 3 - 2), bevel=0, fine=2)
        k.text("LOW-9", .52, (-.2, 1.05, .066), PAINT.of("b8c2c0"), (0, 0, 6), font=HEAVY, depth=0)
    if n in (0, 3):
        k.text(("KEEP CLEAR", "NO PARKING")[n == 3], .20, (0, 2.05, .066), WHITE.shade(.75), font=HEAVY, depth=0)
    if n == 3:                                        # bent once, by somebody in a hurry
        k.box((.9, .30, .05), (-.4, .62, .066), c.shade(.85), (9, 0, 3), bevel=.02)


@prop("dock_door", 5)
def dock_door(k, n):
    dock(k, n, 3.6)


@prop("dock_door_small", 5)
def dock_door_small(k, n):
    dock(k, n, 2.5)


@prop("lobby_canopy", 3)
def lobby_canopy(k, n):
    """Over the doors of an office or a hotel, its underside at 0: 0 steel and rods, 1 bronze with a scalloped edge, 2 glass."""
    m = (STEEL.of("4a4e52"), Mat("steel", "7a5630"), IRON)[n]
    w, d = 5.0, 1.9
    if n < 2:
        k.box((w, .16, d), (0, .10, d / 2), m, bevel=.012)
        k.box((w + .10, .05, d + .05), (0, .205, d / 2 + .02), m.shade(1.15), bevel=.010)
        k.box((w + .06, .03, d + .03), (0, .02, d / 2 + .01), m.shade(1.15), bevel=.008)
        k.box((w - .3, .012, d - .3), (0, .001, d / 2), WHITE.shade(.6), bevel=.003)
        for i in range(8):                            # lights set in the soffit
            x, z = -w / 2 + .62 + (i % 4) * (w - 1.24) / 3, (.5, 1.4)[i // 4]
            k.cyl(.085, .018, (x, -.008, z), CHROME, sides=18, bevel=.004, fine=2)
    else:
        for i in range(6):
            x = -w / 2 + i * w / 5
            k.box((.045, .10, d), (x, .10, d / 2), m, bevel=.005)
        for z in (.03, d - .03):
            k.box((w + .05, .13, .06), (0, .10, z), m, bevel=.006)
        k.box((w, .014, d - .02), (0, .165, d / 2), GLASS, bevel=0)
        for i in range(20):                           # spiders that hold it
            k.cyl(.025, .02, (-w / 2 + (i // 4) * w / 5 + (.08 if i < 18 else -.08), .180, .25 + (i % 4) * .46), CHROME, sides=10, bevel=.003, fine=2)
    if n == 1:
        for i in range(25):
            k.lathe([(0, -.012), (.095, -.012), (.095, .012), (0, .012)], (-w / 2 + .10 + i * .20, .02, d + .005), m.shade(.9), (90, 0, 0), sides=14)
        for i in range(9):
            k.ball(.030, (-w / 2 + .3 + i * .55, .24, d - .05), m.shade(1.2), 10, squash=(1, 1.6, 1), fine=2)
    for s in (-1, 1):                                 # rods up to the wall
        rod(k, (s * 1.9, .22, d - .25), (s * 1.9, 1.25, .02), .014, m.shade(1.2), 8)
        k.lathe([(0, 0), (.075, 0), (.06, .03), (.02, .045), (0, .045)], (s * 1.9, 1.25, 0), m.shade(1.2), (90, 0, 0), sides=16)
        k.ball(.030, (s * 1.9, .235, d - .25), m.shade(1.2), 10, fine=2)
        k.tube([(s * (w / 2 - .12), 0, .06), (s * (w / 2 - .12), -.3, .05), (s * (w / 2 - .12), -.42, .04)], .022, m, 8, fine=2)
    k.text(("ENTRANCE", "THE LOBBY", "MAIN HALL")[n], (.17, .15, .17)[n], (0, (.115, .12, .10)[n], d + (.047, .022, .036)[n]), (WHITE, BRASS, CHROME)[n], font=SANS if n != 1 else HEAVY, depth=.018 if n != 1 else .012)


@prop("back_step", 6)
def back_step(k, n):
    """What gathers round the back door of a shop or a kitchen. The door's middle at x 0, its floor at 0, the step 1.7 x 1.0."""
    s = 1 if n % 2 == 0 else -1
    if n != 5:                                        # a rail on the open side
        for z in (.10, .92):
            rod(k, (s * .80, -.01, z), (s * .80, .92, z), .021, IRON, 8)
            k.cyl(.045, .012, (s * .80, 0, z), IRON, sides=12, bevel=.002, fine=2)
        for y in (.50, .92):
            rod(k, (s * .80, y, .10), (s * .80, y, .92), .019, IRON, 8)
        k.tube([(s * .80, .92, .92), (s * .80, .90, .99), (s * .80, .80, 1.02), (s * .80, .60, 1.0)], .019, IRON, 8, fine=2)
    k.box((.80, .016, .50), (0, .002, .34), Mat("rubber", "1d1f20"), (0, (0, 2, -2, 4, 0, -3)[n], 0), bevel=.003)
    for i in range(9):
        k.box((.74, .006, .018), (0, .012, .14 + i * .05), Mat("rubber", "2c2f30"), (0, (0, 2, -2, 4, 0, -3)[n], 0), bevel=0, fine=2)
    x = -s * .84
    k.box((.44, .28, .006), (x - s * .08, 1.62, .005), (WHITE.shade(.85), PAINT.of("a8281e"), PAINT.of("b8921f"), WHITE.shade(.85), PAINT.of("23405a"), PAINT.of("a8281e"))[n], bevel=.002)
    ink = BLACK if n in (0, 2, 3) else WHITE
    for i, t in enumerate((("DELIVERIES", "7 TO 11 AM"), ("RING BELL", "THEN WAIT"), ("NOT AN", "ENTRANCE"), ("STAFF", "ONLY"), ("SMILE", "FOR THE CAMERA"), ("KEEP SHUT", "RATS"))[n]):
        k.text(t, .066 if len(t) < 9 else .048, (x - s * .08, 1.655 - i * .10, .009), ink, font=HEAVY, depth=0)
    k.box((.07, .11, .025), (s * .74, 1.22, .0125), PLASTIC.of("d8d4c8"), bevel=.005)
    k.cyl(.014, .012, (s * .74, 1.21, .030), PLASTIC.of("a8281e") if n == 1 else BLACK, (90, 0, 0), sides=12, bevel=.002, fine=2)
    k.tube([(s * .74, 1.28, .012), (s * .74, 1.9, .010), (s * .74, 2.5, .010)], .008, STEEL, 6, fine=2)
    if n in (0, 4):                                   # where the cook smokes
        k.box((.31, .28, .31), (x, .14, .24), PLASTIC.of(("2a5a8a", "a83a2a")[n == 4]), bevel=.006)
        for i in range(3):
            k.box((.25, .045, .318), (x, .08 + i * .07, .24), BLACK, bevel=0, fine=2)
        k.lathe([(0, 0), (.075, 0), (.078, .17), (.070, .172), (.068, .02), (0, .02)], (x + s * .30, 0, .25), Mat("steel", "b0a890"), sides=18)
        k.cyl(.068, .02, (x + s * .30, .13, .25), PAINT.of("b8a888"), sides=16, bevel=0, fine=2)
        for i in range(8):
            a = i * 2.4
            k.cyl(.0042, .034, (x + s * .30 + math.cos(a) * .04 * (i % 3) / 2, .155, .25 + math.sin(a) * .045), WHITE, (25 * math.cos(a), 0, 25 * math.sin(a)), sides=5, bevel=0, fine=1)
    if n in (1, 5):                                   # flat boxes, a mop
        for i in range(5):
            k.box((.62 - i * .03, .80 - i * .05, .025), (x - s * .10 + i * s * .02, .40, .075 + i * .028), Mat("cardboard", ("b98f5f", "a87f50", "c09a6a")[i % 3]), (-9, 0, (i * 5 % 7) - 3), bevel=.002)
        rod(k, (s * .62, .02, .12), (s * .66, 1.32, .035), .012, RAW, 8)
        for i in range(12):
            a = i * .52
            k.tube([(s * .62, .14, .12), (s * .62 + math.cos(a) * .05, .06, .12 + math.sin(a) * .05), (s * .62 + math.cos(a) * .11, .012, .13 + math.sin(a) * .09)], .010, FABRIC.of("b8b4a8"), 5, fine=2 if i % 2 else 0)
    if n in (2, 3):                                   # grease, and bread from this morning
        if n == 2:
            for i in range(2):
                k.lathe([(0, 0), (.14, 0), (.145, .34), (.15, .345), (.15, .37), (0, .37)], (x - s * .02 + i * s * .02, .0 + i * .375, .22), PLASTIC.of("d8d4c8" if i == 0 else "c8c0a8"), sides=22)
                k.box((.17, .13, .004), (x + i * s * .02, .17 + i * .375, .368), PAINT.of("b8921f"), bevel=0, fine=2)
            k.text("FRY OIL", .034, (x, .16, .372), BLACK, font=HEAVY, depth=0, fine=2)
        else:
            for i in range(3):
                y = i * .17
                k.box((.56, .02, .44), (x - s * .06, y + .01, .28), PLASTIC.of("a86a2a"), bevel=.003)
                for e in (-1, 1):
                    k.box((.56, .13, .016), (x - s * .06, y + .075, .28 + e * .212), PLASTIC.of("a86a2a"), bevel=.003)
                    k.box((.016, .13, .44), (x - s * .06 + e * .272, y + .075, .28), PLASTIC.of("a86a2a"), bevel=.003)
            for i in range(4):
                k.soft((.11, .10, .34), (x - s * .06 - .20 + i * .134, .43, .28), PAINT.of("b88a50"), (0, 0, 0), .4, .4, n=6)
    if n == 5:                                        # someone feeds the cat
        k.lathe([(0, .003), (.05, .003), (.075, .035), (.080, .035), (.062, 0), (0, 0)], (-.55, .0, .82), PLASTIC.of("3a7a9a"), sides=18)
        k.cyl(.050, .006, (-.55, .014, .82), PAINT.of("6a3a20"), sides=14, bevel=0, fine=2)
    if n == 4:                                        # and there is the camera
        k.box((.05, .05, .10), (x, 2.36, .05), WHITE.shade(.8), bevel=.006)
        k.cyl(.036, .17, (x, 2.36, .17), WHITE.shade(.85), (72, 0, 0), sides=14, bevel=.004)
        k.cyl(.026, .012, (x, 2.333, .258), BLACK, (72, 0, 0), sides=14, bevel=.002)


@prop("shop_step", 6)
def shop_step(k, n):
    """On the sidewalk at the door of a shop, clear of who walks in: the door's middle at x 0."""
    k.box((1.02, .014, .60), (0, .007, .42), Mat("carpet", ("2a2c2e", "4a2a24", "26342c", "3a3a3a", "2a3040", "4a3c28")[n]), bevel=.003)
    k.box((1.08, .008, .66), (0, .004, .42), RUBBER.of("161718"), bevel=.002)
    k.text(("COME IN", "PULL", "WELCOME", "MIND THE STEP", "WE ARE OPEN", "WIPE FEET")[n], (.12, .15, .12, .07, .09, .10)[n], (0, .0145, .46), WHITE.shade(.7), (-90, 0, 0), font=HEAVY, depth=0)
    s = 1 if n % 2 else -1
    x = s * .88
    if n == 0:                                        # umbrellas
        k.lathe([(0, 0), (.12, 0), (.14, .44), (.15, .445), (.15, .46), (.132, .46), (.115, .02), (0, .02)], (x, 0, .22), Mat("galvanized", "9a9c98"), sides=22)
        for i, c in enumerate(("1a1c20", "a8281e", "2f5a4a")):
            a = i * 2.1 + .4
            p, q = (x + math.cos(a) * .05, .04, .22 + math.sin(a) * .05), (x + math.cos(a) * .12, .74, .22 + math.sin(a) * .08)
            k.tube([p, tuple((u + v) / 2 for u, v in zip(p, q)), q], .032, FABRIC.of(c), 8)
            k.tube([q, (q[0], .84, q[2]), (q[0] + .03, .89, q[2]), (q[0] + .06, .87, q[2]), (q[0] + .065, .83, q[2])], .009, WOOD.of("5a3a20"), 6, fine=2)
    elif n == 1:                                      # papers, tied, nobody has cut the string yet
        for i in range(9 if k.lod < 2 else 1):
            k.box((.30, .021 if k.lod < 2 else .19, .38), (x + (i * 3 % 5) * .003, .011 + i * .0215 if k.lod < 2 else .095, .28), PAPER.shade(.92 + (i % 3) * .04), (0, (i * 7 % 5) - 2, 0), bevel=.002)
        k.text("TIDE & TIMES", .032, (x, .1945, .15), BLACK, (-90, 0, 0), font=HEAVY, depth=0, fine=2)
        for i in range(5):
            k.box((.24 - (i % 2) * .05, .001, .012), (x, .1945, .20 + i * .035), PAINT.of("6a6a68"), bevel=0, fine=1)
        k.tube([(x - .155, .002, .28), (x - .155, .198, .28), (x + .16, .198, .28), (x + .16, .002, .28)], .003, RAW, 4, fine=2)
    elif n == 2:                                      # two bays in pots
        for e in (-1, 1):
            pot(k, (e * .92, 0, .20), 1.7, PAINT.of("2a3036"), "2f5230", None, n=12)
            k.cyl(.012, .50, (e * .92, .55, .20), RAW.of("5a4430"), sides=8, bevel=0)
            for i in range((26, 14, 7)[k.lod]):
                a, u = i * 2.4, 1 - 2 * (i + .5) / (26, 14, 7)[k.lod]
                q = math.sqrt(1 - u * u)
                k.ball(.058 if k.lod < 2 else .11, (e * .92 + math.cos(a) * q * .13, .92 + u * .14, .20 + math.sin(a) * q * .13), LEAF.of("2f5230").shade(.8 + (i % 4) * .14), 7 if k.lod == 0 else 5)
    elif n == 3:                                      # a crate of something cheap
        for i in range(4):
            for e in (-1, 1):
                k.box((.46, .055, .012), (x, .05 + i * .075, .26 + e * .17), RAW.shade(.9 + (i % 2) * .15), bevel=.002)
                k.box((.012, .055, .34), (x + e * .225, .05 + i * .075, .26), RAW.shade(.95), bevel=.002)
        k.box((.44, .01, .33), (x, .24, .26), RAW.shade(.6), bevel=0)
        for i in range(14):
            k.box((.028 + (i % 3) * .008, .17, .125), (x - .195 + i * .030, .32, .26 + (i % 4) * .008), PAINT.of(("8a2a22", "23405a", "c8b890", "2f5a3a", "b8921f", "4a3a5a")[i % 6]), (4 if i % 3 else -3, 0, (i * 5 % 9) - 4), bevel=.002, fine=0 if i % 2 else 2)
        k.box((.22, .14, .005), (x, .30, .445), Mat("cardboard", "b98f5f"), (-8, 0, 3), bevel=0)
        k.text("$1 EACH", .042, (x, .285, .449), BLACK, (-8, 0, 3), font=HEAVY, depth=0)
    elif n == 4:                                      # water for dogs
        k.lathe([(0, .012), (.10, .012), (.13, .075), (.14, .075), (.155, 0), (0, 0)], (x, 0, .25), Mat("steel", "b0b4b4"), sides=24)
        k.cyl(.118, .004, (x, .050, .25), Mat("chrome", "6a8a94", glass=True), sides=20, bevel=0)
        k.box((.30, .22, .008), (x, .62, .006), BLACK, bevel=.003)
        k.text("DOGS", .068, (x, .645, .011), WHITE, font=HEAVY, depth=0)
        k.text("DRINK FREE", .036, (x, .575, .011), WHITE, font=HEAVY, depth=0, fine=2)
    else:                                             # a wedge, a broom, last night's leaves in a pile
        k.cut([(0, 0), (.16, 0), (0, .05)], .05, (.50, 0, .20), WOOD.of("6a4a2a"), bevel=.002)
        rod(k, (x, .16, .10), (x + s * .03, 1.42, .03), .013, RAW.of("a8824a"), 8)
        k.box((.30, .055, .055), (x, .16, .10), WOOD.of("a83a2a"), (0, 0, 0), bevel=.010)
        for i in range(15):
            k.box((.014, .13, .045), (x - .135 + i * .0193, .068, .105), RAW.of("b89a50"), ((i * 3 % 5) - 2, 0, (i - 7) * 1.2), bevel=0, fine=0 if i % 2 else 2)
        for i in range(16):
            a = i * 2.4
            k.box((.055, .003, .040), (x - s * .02 + math.cos(a) * .02 * (i % 7), .006 + (16 - i) * .0025, .40 + math.sin(a) * .018 * (i % 7)), LEAF.of(("8a5a20", "a8782a", "6a4a20")[i % 3]), (i * 7 % 20, i * 50, 0), bevel=0, fine=0 if i % 2 else 2)
