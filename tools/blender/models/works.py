"""Industry and the yard behind it, the rest of the garage and the clinic, a few things for home, and body armor.
Props like in street.py (origin on the ground), furniture like in shops.py (front +z)."""
import math

from kit import CARD, CAST, CERAMIC, CHROME, CONCRETE, FABRIC, FOAM, GLASS, LEAF, LEATHER, PAINT, PAPER, PLASTIC, RAW, RUBBER, RUST, STEEL, STONE, WOOD, ZINC, Mat, glow
from . import model
from .guns import HOLE
from .rough import WHITE, lay, parted
from .shops import BLACK, DARK, RED, VINYL, f_, loop
from .street import IRON, prop
from .tools import BRASS, HEAVY, SANS, TAU, flat, ring, rod

YELLOW = PAINT.of("e0a81c")
SOIL = Mat("concrete", "2e2118")


def ribs(k, w, h, at, turn, mat, step=.28, deep=.036, fine=0):
    """Corrugated steel, facing +z, `at` the middle of its foot."""
    k.push(at, turn)
    n = max(int(w / step * (1, 1, .5)[k.lod]), 2)
    s = w / n
    pts = []
    for i in range(n):
        x = -w / 2 + i * s
        pts += [(x, 0), (x + s * .25, 0), (x + s * .38, -deep), (x + s * .87, -deep)]
    pts.append((w / 2, 0))
    k.push((0, h / 2, 0), (-90, 0, 0))                    # the outline lies in x, y; pulled up
    o = pts + [(w / 2, -deep - .004), (-w / 2, -deep - .004)]
    k.cut([(x, -y) for x, y in o], h, (0, 0, 0), mat, bevel=0, fine=fine)
    k.pop()
    k.pop()


def around(k, t, size, y, r, mat, fine=2, wide=.60):
    """Letters painted round a drum, one by one."""
    for i, c in enumerate(t):
        if c == " ":
            continue
        a = (i - (len(t) - 1) / 2) * size * wide / r
        k.push((0, 0, 0), (0, math.degrees(a), 0))
        k.text(c, size, (0, y, r + .001), mat, font=HEAVY, depth=0, fine=fine)
        k.pop()


# ------------------------------------------------------------------------------------------------------------ containers
@parted("shipping_container", {"": [0, 1, 2, 3], "__open": [4]})
def shipping_container(k, n):
    """20 feet long, its doors toward the front."""
    w, h, l = 2.44, 2.59, 6.06
    m = PAINT.of(("8a2f1e", "23476b", "2f5d44", "c8741c", "6e6a60")[n], wear=.7)
    for x in (-1, 1):
        ribs(k, l - .30, h - .30, (x * (w / 2 - .03), .16, 0), (0, 90 * x, 0), m)
        k.box((.10, .16, l), (x * (w / 2 - .05), .08, 0), m.shade(.8), bevel=.006)
        k.box((.08, .10, l), (x * (w / 2 - .04), h - .05, 0), m.shade(.9), bevel=.006)
        for z in (-1, 1):
            k.box((.16, h, .16), (x * (w / 2 - .08), h / 2, z * (l / 2 - .08)), m.shade(.85), bevel=.012)
            for y in (.06, h - .06):                       # the castings one lifts it by
                k.box((.18, .12, .18), (x * (w / 2 - .088), y, z * (l / 2 - .088)), CAST.of("3a3836"), bevel=.010, fine=2)
                k.cut(ring(.035, 8), .004, (x * (w / 2 + .003), y, z * (l / 2 - .088)), HOLE, (0, 90, 0), fine=1)
    k.box((w - .1, .05, l - .1), (0, h - .035, 0), m.shade(.95), bevel=.005)
    for i in range(10):
        k.box((w - .2, .016, .07), (0, h - .006, -l / 2 + .30 + i * .60), m, bevel=.004, fine=1)
    k.box((w - .1, .04, l - .1), (0, .14, 0), WOOD.of("5a4028"), bevel=0)
    ribs(k, w - .30, h - .30, (0, .16, -l / 2 + .03), (0, 180, 0), m)
    for z in (-1, 1):
        k.box((w - .3, .16, .10), (0, .08, z * (l / 2 - .05)), m.shade(.8), bevel=.005)
        k.box((w - .3, .12, .10), (0, h - .06, z * (l / 2 - .05)), m.shade(.85), bevel=.005)
    for s in (-1, 1):
        hinge = s * (w / 2 - .15)
        k.push((hinge, 0, l / 2 - .03), (0, (s * 118 if n == 4 else 0), 0))
        k.push((-s * .53, 0, 0))
        k.box((1.05, h - .30, .045), (0, h / 2 + .02, 0), m, bevel=.008)
        for y in (.55, 1.08, 1.61, 2.14):
            k.box((.98, .10, .014), (0, y, .028), m.shade(.92), bevel=.006, fine=2)
        for q in (-.30, .24):
            rod(k, (q, .16, .058), (q, h - .14, .058), .017, ZINC, 10)
            for y in (.30, .95, 1.70, 2.30):
                k.box((.07, .05, .04), (q, y, .045), ZINC, bevel=.006, fine=1)
            k.box((.40, .032, .016), (q + .17 * (1 if q < 0 else -1), 1.10, .082), ZINC, bevel=.006)
            k.box((.05, .12, .05), (q + .32 * (1 if q < 0 else -1), 1.10, .060), ZINC, bevel=.006, fine=2)
        for y in (.32, .85, 1.72, 2.24):
            k.box((.09, .10, .03), (s * .52, y, .02), CAST.of("3a3836"), bevel=.006, fine=1)
        k.pop()
        k.pop()
    who = ("GANNET", "NORTHLINE", "CEDAR SEA", "TIDEWAY", "GANNET")[n]
    num = ("GNTU 418 207 3", "NRLU 770 154 8", "CDSU 092 663 1", "TDWU 305 981 6", "GNTU 118 402 0")[n]
    for x in (-1, 1):
        k.text(who, .62, (x * (w / 2 - .024), 1.45, 0), WHITE, (0, 90 * x, 0), font=HEAVY, depth=0)
        k.text(num, .13, (x * (w / 2 - .024), 2.26, -x * 1.9), WHITE, (0, 90 * x, 0), font=SANS, depth=0, fine=1)
    if n != 4:
        k.text(num, .085, (.62, 2.28, l / 2 + .001), WHITE, font=SANS, depth=0, fine=2)
        for i, t in enumerate(("MAX GROSS 67,200 LB", "TARE 4,890 LB")):
            k.text(t, .050, (.62, 2.02 - i * .10, l / 2 + .001), WHITE, font=SANS, depth=0, fine=1)
    else:
        for i in range(3):                                   # what is left of the load
            k.box((.60, .50, .60), (-.55 + i * .52, .42, -1.9 + (i % 2) * .4), CARD, (0, 7 * i - 5, 0), bevel=.006)
        k.box((.60, .50, .60), (-.32, .92, -1.85), CARD, (0, 14, 0), bevel=.006)


@parted("oil_drum", {"": [0, 1, 2], "__tipped": [3]})
def oil_drum(k, n):
    m = PAINT.of(("23507a", "2a2a2a", "b8a81c", "7a2a1c")[n], wear=.8)
    r, h = .290, .88

    def one():
        k.lathe([(0, .012), (r - .02, .012), (r - .012, 0), (r, .004), (r, .28), (r + .010, .295), (r, .31), (r, .57), (r + .010, .585), (r, .60), (r, h - .004), (r - .012, h), (r - .02, h - .014), (0, h - .014)], (0, 0, 0), m, sides=30, edges=(2, 5, 8, 11))
        k.cyl(.034, .016, (0, h - .008, .20), STEEL, sides=14, fine=2)
        k.cyl(.018, .014, (0, h - .008, -.21), STEEL, sides=10, fine=1)
        if n == 2:
            k.pane(.20, .20, (0, .45, r + .004), "flammable", gloss=.4)
        elif n == 0:
            around(k, "COASTLINE", .085, .44, r, WHITE)
            around(k, "SAE 15W-40", .045, .36, r, WHITE, 1)
    if n < 3:
        one()
        return
    k.push((0, r + .008, -.44), (90, 0, 0))
    one()
    k.pop()
    lay(k, .85, .60, .003, PLASTIC.of("0a0908"), (.10, 0, .72), wild=.2, round_=.9)


@prop("light_tower")
def light_tower(k, n):
    """On a trailer, its mast up."""
    k.box((1.05, .70, 1.60), (0, .82, 0), YELLOW, bevel=.03)
    k.box((1.08, .05, 1.64), (0, 1.18, 0), YELLOW.shade(.85), bevel=.012)
    for s in (-1, 1):
        for i in range(7):
            k.box((.012, .022, .60), (s * .528, .66 + i * .055, -.30), HOLE, bevel=0, fine=1 if i % 2 else 2)
        k.lathe([(0, -.09), (.20, -.09), (.29, -.07), (.31, 0), (.29, .07), (.20, .09), (0, .09)], (s * .66, .31, .05), RUBBER, (0, 0, 90), sides=24)
        k.cyl(.17, .20, (s * .66, .31, .05), STEEL, (0, 0, 90), sides=18)
        k.box((.24, .04, .74), (s * .66, .66, .05), YELLOW.shade(.7), bevel=.012)
        for z in (-.7, .7):
            k.box((.50, .06, .06), (s * .70, .42, z), CAST, bevel=.006)
            rod(k, (s * .93, .03, z), (s * .93, .60, z), .024, ZINC, 10)
            k.cyl(.09, .02, (s * .93, .012, z), ZINC, sides=16)
    k.tube([(0, .40, .75), (0, .40, 1.55)], .045, CAST, 8)
    k.cyl(.045, .16, (0, .42, 1.60), ZINC, (90, 0, 0), sides=12)
    y = 1.2
    for i, r in enumerate((.075, .060, .046, .034)):
        k.box((r * 2, 1.75, r * 2), (0, y + .85, -.45), ZINC.shade(1 - i * .05), bevel=.006)
        y += 1.62
    k.box((1.60, .06, .06), (0, y + .12, -.45), ZINC, bevel=.006)
    for x in (-.68, -.24, .24, .68):
        k.push((x, y + .18, -.36), (24, 0, 0))
        k.box((.38, .28, .13), (0, 0, 0), CAST, bevel=.03, taper=(.0, .0))
        k.box((.34, .24, .012), (0, 0, .067), glow("ffeccc", 5.0), bevel=.004)
        for i in range(5):
            k.box((.34, .008, .05), (0, -.10 + i * .05, -.08), CAST, bevel=0, fine=1)
        k.pop()
    k.tube([(.05, 1.3, -.45), (.14, 3.0, -.42), (.05, 4.4, -.44), (.12, 6.0, -.42), (0, y + .1, -.42)], .012, RUBBER, 6, fine=2)
    k.text("KESTREL RENTALS", .085, (.527, 1.09, .10), BLACK, (0, 90, 0), font=HEAVY, depth=0, fine=2)
    k.text("KESTREL RENTALS", .085, (-.527, 1.09, .10), BLACK, (0, -90, 0), font=HEAVY, depth=0, fine=2)


@parted("planter", {"": [0], "__barrel": [1], "__box": [2, 3]})
def planter(k, n):
    if n == 0:
        k.lathe([(0, 0), (.34, 0), (.36, .03), (.46, .50), (.50, .52), (.50, .60), (.44, .60), (.42, .54), (0, .54)], (0, 0, 0), CONCRETE, sides=30, edges=(1, 3, 4, 5))
        top, r = .54, .40
    elif n == 1:
        k.lathe([(0, 0), (.30, 0), (.36, .18), (.38, .42), (.345, .42), (.34, .36), (0, .36)], (0, 0, 0), WOOD.of("5a3c22"), sides=26)
        for y, q in ((.05, .322), (.17, .362), (.34, .380)):
            k.lathe([(q, -.016), (q + .004, -.016), (q + .008, .016), (q, .016)], (0, y, 0), RUST, sides=26)
        top, r = .36, .31
    else:
        for y in (.09, .24, .39):
            for s in (-1, 1):
                k.box((1.40, .135, .035), (0, y, s * .24), WOOD.of("7a5232", wear=.5), bevel=.005)
                k.box((.035, .135, .45), (s * .68, y, 0), WOOD.of("7a5232", wear=.5), bevel=.005)
        for x in (-1, 1):
            for z in (-1, 1):
                k.box((.07, .50, .07), (x * .67, .25, z * .23), WOOD.of("6a4528"), bevel=.006)
        k.box((1.36, .02, .44), (0, .42, 0), SOIL, bevel=0)
        top, r = .43, .21
    if n < 2:
        k.lathe([(r, 0), (r * .6, .03), (0, .035)], (0, top - .012, 0), SOIL, sides=20)
    dead = n == 3
    many = 46 if n < 2 else 60
    for i in range(many):
        a = k.r.uniform(0, TAU)
        q = math.sqrt(k.r.random()) * r
        x, z = (math.cos(a) * q, math.sin(a) * q) if n < 2 else (k.r.uniform(-.62, .62), k.r.uniform(-.18, .18))
        h = k.r.uniform(.16, .42) * (.8 if dead else 1)
        lean = k.r.uniform(.05, .28)
        c = LEAF.of(k.r.choice(("6a5a34", "7a6840", "4e4228") if dead else ("3a6a2c", "2c5626", "4e7c34", "5c8a3c")))
        tip = (x + math.cos(a) * lean, top + h * (.45 if dead else 1), z + math.sin(a) * lean)
        k.tube([(x, top, z), (x + math.cos(a) * lean * .35, top + h * .75, z + math.sin(a) * lean * .35), tip], [.010, .016, .003], c, 4, flat=.25, fine=0 if i % 4 == 0 else (2 if i % 4 == 1 else 1))
        if not dead and i % 5 == 0:
            k.ball(.026, tip, PAINT.of(k.r.choice(("d8486a", "e8b83a", "e8e4dc", "8a4ab0"))), 8, fine=2)
    if n == 0:
        for i in range(5):
            a = i * 1.9
            k.tube([(math.cos(a) * .30, .565, math.sin(a) * .30), (math.cos(a) * .30 + .05, .572, math.sin(a) * .30 + .03)], .004, PAPER, 5, fine=1)


@prop("yard_gate")
def sliding_gate(k, n):
    """A rolling yard gate of chain link."""
    w, h = 4.0, 1.9
    for y in (.12, h):
        rod(k, (-w / 2, y, 0), (w / 2, y, 0), .024, ZINC, 10)
    for i in range(5):
        x = -w / 2 + i * w / 4
        rod(k, (x, .12, 0), (x, h, 0), .022, ZINC, 10)
    for i in range(4):
        rod(k, (-w / 2 + i * w / 4, .12, 0), (-w / 2 + (i + 1) * w / 4, h, 0), .010, ZINC, 6, fine=2)
    m = Mat("galvanized", "9a9d9e")
    step = .075
    c = int((w + h) / step)
    for i in range(c):
        for s in (1, -1):
            x0 = -w / 2 - h + i * step + .0
            a, b = max(x0, -w / 2), min(x0 + h, w / 2)
            if b <= a:
                continue
            p = [(a * s, .12 + (a - x0) * .93, .006 * s), (b * s, .12 + (b - x0) * .93, .006 * s)]
            rod(k, p[0], p[1], .0022, m, 3, fine=0 if i % 3 == 0 else 1)
    for x in (-1.5, 1.5):
        k.cyl(.07, .035, (x, .07, 0), CAST, (90, 0, 0), sides=16)
        k.box((.05, .10, .07), (x, .13, 0), ZINC, bevel=.006)
    for i in range(3):
        rod(k, (-w / 2, h + .08 + i * .09, .05 + i * .04), (w / 2, h + .08 + i * .09, .05 + i * .04), .003, m, 4, fine=2)
        for j in range(26):
            x = -w / 2 + .08 + j * w / 26.5
            rod(k, (x, h + .06 + i * .09, .04 + i * .04), (x + .012, h + .10 + i * .09, .06 + i * .04), .0022, m, 3, fine=1)
    for i in range(5):
        x = -w / 2 + i * w / 4
        rod(k, (x, h, 0), (x, h + .30, .15), .012, ZINC, 6, fine=0 if i in (0, 4) else 2)
    k.pane(.42, .28, (.45, 1.15, .014), "private", gloss=.3)


@prop("conveyor", 2)
def conveyor(k, n):
    """Rollers, a belt."""
    l, w, h = 3.0, .62, .78
    for s in (-1, 1):
        k.box((l, .13, .035), (0, h - .04, s * (w / 2 + .02)), PAINT.of("2f6a44" if n == 0 else "4a4f55"), bevel=.006)
        for x in (-1.25, 0, 1.25):
            k.box((.05, h - .10, .05), (x, (h - .10) / 2, s * (w / 2 + .01)), PAINT.of("3a3d40"), bevel=.005)
            k.cyl(.045, .016, (x, .008, s * (w / 2 + .01)), ZINC, sides=12, fine=2)
    for x in (-1.25, 0, 1.25):
        k.box((.04, .04, w), (x, .22, 0), PAINT.of("3a3d40"), bevel=.004)
    if n == 0:
        for i in range(28):
            x = -l / 2 + .055 + i * .107
            k.cyl(.030, w - .01, (x, h - .005, 0), ZINC, (90, 0, 0), sides=12, fine=0 if i % 2 == 0 else 2)
    else:
        k.box((l - .06, .016, w - .04), (0, h + .012, 0), RUBBER, bevel=.003)
        for s in (-1, 1):
            k.cyl(.055, w - .04, (s * (l / 2 - .04), h - .035, 0), RUBBER, (90, 0, 0), sides=18)
        k.box((.30, .24, .20), (.9, h - .22, w / 2 + .14), PAINT.of("23507a"), bevel=.02)
        k.cyl(.075, .22, (.68, h - .22, w / 2 + .14), CAST, (0, 0, 90), sides=18, fine=2)
        k.cyl(.022, .02, (1.35, h - .03, w / 2 + .05), RED, (90, 0, 0), sides=14)
    for i, (x, c) in enumerate(((-.8, "b98f5f"), (.25, "c49a68"))):
        k.box((.44 - i * .08, .30 - i * .06, .36), (x, h + .03 + (.15 - i * .03), .02), CARD.of(c), (0, 8 - i * 20, 0), bevel=.005)
        k.box((.44 - i * .08, .003, .05), (x, h + .03 + .30 - i * .06, .02), Mat("chrome", "b89a5a"), (0, 8 - i * 20, 0), bevel=0, fine=2)


@prop("pallet_goods", 3)
def pallet_goods(k, n):
    """A pallet under wrap: boxes, sacks, drums."""
    for z in (-.44, 0, .44):
        for x in (-.52, 0, .52):
            k.box((.12, .09, .09), (x, .065, z), RAW, bevel=.004)
    for i in range(7):
        k.box((.10 if i % 6 else .13, .020, 1.02), (-.54 + i * .18, .122, 0), RAW.shade(.85 + (i % 3) * .08), bevel=.003)
    for z in (-.44, 0, .44):
        k.box((1.20, .020, .10), (0, .010, z), RAW, bevel=.003)
    if n == 0:
        for y in range(4):
            for x in range(3):
                for z in range(2):
                    k.box((.385, .27, .48), (-.39 + x * .39, .27 + y * .275, -.245 + z * .49), CARD.shade(.9 + k.r.random() * .2), (0, k.r.uniform(-1.5, 1.5), 0), bevel=.004)
                    if z == 1 and (x + y) % 2 == 0:
                        k.pane(.16, .11, (-.39 + x * .39, .27 + y * .275, .488), k.r.choice(("stamp_box", "stamp_fish", "stamp_freight")), gloss=.1, fine=2)
        high = 1.24
    elif n == 1:
        for y in range(6):
            for i in range(5):
                a = y % 2
                x, z = ((-.40 + (i % 3) * .40, -.33) if i < 3 else (-.29 + (i - 3) * .58, .28))
                size, at = (.40 if i < 3 else .56, .15, .56 if i < 3 else .40), (x if not a else -x, .205 + y * .135, z if not a else -z)
                if k.lod == 2:
                    k.box((size[0] * .96, .13, size[2] * .96), at, PAPER.of("d8ceb4"), bevel=0)
                else:
                    k.soft(size, at, PAPER.of("d8ceb4"), puff=.25, round_=.35, rough=.006, n=3)
        high = .98
    else:
        for x in (-1, 1):
            for z in (-1, 1):
                k.push((x * .295, .13, z * .245))
                k.lathe([(0, 0), (.24, 0), (.243, .25), (.25, .262), (.243, .275), (.243, .54), (.25, .552), (.243, .565), (.24, .80), (.215, .82), (0, .81)], (0, 0, 0), PLASTIC.of("1f4a86"), sides=22)
                k.cyl(.03, .02, (.10, .815, .06), BLACK, sides=12, fine=2)
                k.pop()
        high = .95
    k.box((1.20, high - .16, 1.0), (0, high / 2 + .08, 0), GLASS, bevel=.02, fine=2)
    for y in (.35, .75):
        k.tube([(-.61, y, -.51), (.61, y, -.51), (.61, y, .51), (-.61, y, .51)], .006, BLACK, 4, close=True, flat=2.0, fine=2)


@prop("propane_cage")
def propane_cage(k, n):
    w, h, d = 1.30, 1.60, .62
    m = PAINT.of("d8d4c8")
    for x in (-w / 2, 0, w / 2):
        for z in (-d / 2, d / 2):
            k.box((.035, h, .035), (x, h / 2, z), m, bevel=.004)
    for y in (.08, .82, h):
        k.box((w + .03, .035, d + .03), (0, y, 0), m, bevel=.004)
    for i in range(17):
        x = -w / 2 + .04 + i * .0765
        for z in (-1, 1):
            rod(k, (x, .08, z * d / 2), (x, h, z * d / 2), .0035, m, 4, fine=0 if i % 8 == 0 and z > 0 else (2 if i % 4 == 0 else 1))
    for y in (.10, .84):
        for i in range(4):
            if y > .5 and i == 2:
                continue
            for z in (-.14, .15):
                x = -.48 + i * .32
                if k.lod == 2:
                    if z > 0:
                        k.cyl(.148, .40, (x, y + .20, z), PAINT.of("d8d8d4"), sides=8, bevel=0)
                    continue
                k.lathe([(0, 0), (.10, 0), (.105, .02), (.145, .06), (.15, .12), (.15, .28), (.13, .36), (.06, .40), (.03, .41), (.03, .44)], (x, y, z), PAINT.of("d8d8d4"), sides=12)
                k.lathe([(.095, .37), (.098, .37), (.098, .47), (.095, .47)], (x, y, z), PAINT.of("d8d8d4"), sides=14, arc=280, fine=1)
                k.pane(.14, .08, (x, y + .20, z + .152), "propane", gloss=.4, fine=2)
    k.box((w, .24, .02), (0, h + .14, d / 2), PAINT.of("1f4a86"), bevel=.004)
    k.text("PROPANE EXCHANGE", .095, (0, h + .14, d / 2 + .012), WHITE, font=HEAVY, depth=0)
    k.pane(.20, .20, (.44, 1.28, d / 2 + .022), "flammable", gloss=.4)
    k.box((.05, .07, .03), (.02, .90, d / 2 + .03), BRASS, bevel=.006, fine=2)


@prop("roof_antenna", 3)
def roof_antenna(k, n):
    """For television, a whip, a mast with cells."""
    if n == 0:
        rod(k, (0, 0, 0), (0, 2.4, 0), .018, ZINC, 10)
        rod(k, (-.75, 2.2, 0), (.75, 2.2, 0), .012, ZINC, 8)
        for i in range(11):
            l = .62 - i * .035
            rod(k, (-.72 + i * .145, 2.2, -l), (-.72 + i * .145, 2.2, l), .005, ZINC, 6, fine=0 if i % 2 == 0 else 2)
    elif n == 1:
        k.cyl(.05, .12, (0, .06, 0), BLACK, sides=14)
        k.tube([(0, .10, 0), (0, 1.4, 0), (.02, 2.8, 0)], [.014, .008, .003], BLACK, 8)
        for i in range(3):
            a = TAU * i / 3
            rod(k, (0, .11, 0), (math.cos(a) * .5, .16, math.sin(a) * .5), .006, ZINC, 6)
    else:
        rod(k, (0, 0, 0), (0, 3.2, 0), .055, ZINC, 14)
        for i in range(3):
            a = TAU * i / 3
            k.push((0, 2.4, 0), (0, math.degrees(a), 0))
            for y in (-.45, .45):
                k.box((.05, .05, .36), (0, y, .20), ZINC, bevel=.005)
            k.box((.28, 1.45, .13), (0, 0, .42), PLASTIC.of("d4d4ce"), bevel=.03)
            k.box((.24, .34, .10), (0, -.35, .24), PLASTIC.of("b8bab8"), bevel=.015, fine=2)
            for x in (-.07, .07):
                k.tube([(x, -.73, .42), (x, -.95, .36), (x * .4, -1.2, .10), (x * .3, -2.3, .07)], .012, BLACK, 6, fine=2)
            k.pop()
        k.pane(.24, .24, (0, .95, .060), "danger", gloss=.3, fine=2)
    if n != 1:
        for i in range(3):
            a = TAU * i / 3 + .5
            rod(k, (0, .75, 0), (math.cos(a) * .45, .02, math.sin(a) * .45), .012, ZINC, 6)
            k.cyl(.05, .014, (math.cos(a) * .45, .008, math.sin(a) * .45), ZINC, sides=10, fine=2)


@prop("clothesline")
def clothesline(k, n):
    for s in (-1, 1):
        rod(k, (s * 1.6, 0, 0), (s * 1.6, 1.95, 0), .028, ZINC, 12)
        rod(k, (s * 1.6, 1.92, -.42), (s * 1.6, 1.92, .42), .020, ZINC, 10)
    lines = (-.38, 0, .38)
    for z in lines:
        k.tube([(-1.6 + i * .4, 1.94 - .05 * (1 - (i / 4 - 1) ** 2), z) for i in range(9)], .004, PAPER, 4)
    things = [("c8c4b8", .62, .95), ("5a7a9a", .44, .70), ("8a3a34", .44, .70), ("e4e0d4", .70, .50), ("3a4a3a", .40, .85), ("c89a4a", .50, .62), ("6a6a72", .34, .30)]
    for i, (c, w, h) in enumerate(things):
        z = lines[i % 3]
        x = -1.15 + (i // 3) * 1.05 + (i % 3) * .22
        a = k.r.uniform(0, TAU)
        k.push((x, 1.90 - h / 2, z), (90, 0, 0))
        k.sheet(w, h, lambda u, v, a=a: .035 * math.sin(u * 4 + a) * (.3 + .7 * (v + 1) / 2), (0, 0, 0), FABRIC.of(c), nx=10, nz=8, thick=.006)
        k.pop()
        for s in (-1, 1):
            k.box((.014, .07, .016), (x + s * w * .4, 1.905, z), RAW, bevel=.002, fine=1)


@prop("dog_house")
def dog_house(k, n):
    m = WOOD.of("7a2f22", wear=.7)
    for s in (-1, 1):
        for i in range(5):
            k.box((.022, .115, .86), (s * .33, .10 + i * .12, 0), m.shade(.92 + (i % 3) * .06), bevel=.003)
    k.cut([(-.34, .04), (.34, .04), (.34, .64), (0, .92), (-.34, .64)], .022, (0, 0, -.42), m, bevel=.003)
    k.cut([(-.34, .04), (-.16, .04), (-.16, .40), (-.13, .50), (-.06, .56), (.06, .56), (.13, .50), (.16, .40), (.16, .04), (.34, .04), (.34, .64), (0, .92), (-.34, .64)], .022, (0, 0, .42), m, bevel=.003)
    k.box((.64, .025, .84), (0, .055, 0), RAW, bevel=.002)
    for s in (-1, 1):
        k.push((s * .19, .80, 0), (0, 0, -s * 39.5))
        for i in range(4):
            for j in range(6):
                k.box((.145, .012, .165), (s * (-.19 + i * .125), .010, -.42 + j * .168), Mat("concrete", ("3a3d40", "45484b", "323538")[(i * 2 + j) % 3]), (0, 0, s * 3), bevel=.002)
        k.box((.52, .016, 1.02), (0, -.004, 0), RAW, bevel=0)
        k.pop()
    k.box((.26, .08, .012), (0, .68, .437), RAW, bevel=.004)
    k.text("BISCUIT", .050, (0, .68, .444), BLACK, font=HEAVY, depth=0, fine=2)
    lay(k, .50, .55, .05, FABRIC.of("5a6a7a"), (0, .066, .05))
    k.lathe([(0, .008), (.075, .008), (.085, .07), (.11, .07), (.13, 0)][::-1], (.50, 0, .52), STEEL, sides=18)


@parted("patio_set", {"": [0], "__plastic": [1]})
def patio_set(k, n):
    if n == 0:
        k.lathe([(0, .715), (.60, .715), (.61, .725), (.60, .735), (0, .735)], (0, 0, 0), WOOD.of("8a5c36"), sides=34)
        for i in range(7):
            k.box((1.16 - abs(i - 3) * .07, .002, .006), (0, .7365, -.45 + i * .15), HOLE, bevel=0, fine=1)
        k.lathe([(0, 0), (.24, 0), (.24, .05), (.05, .07), (.04, .10)], (0, 0, 0), CAST, sides=22)
        rod(k, (0, .05, 0), (0, 2.42, 0), .022, WOOD.of("8a5c36"), 12)
        c = Mat("fabric", "a83a2c")
        for i in range(8):
            a, b = TAU * i / 8, TAU * (i + 1) / 8
            r = 1.30
            v = [(0, 2.45, 0), (math.cos(a) * r, 2.02, math.sin(a) * r), (math.cos(b) * r, 2.02, math.sin(b) * r), (math.cos((a + b) / 2) * r * .90, 2.05, math.sin((a + b) / 2) * r * .90)]
            q = c if i % 2 == 0 else c.of("e4dcc8")
            k.add(v + [(x, y - .012, z) for x, y, z in v], [(0, 3, 1), (0, 2, 3), (4, 5, 7), (4, 7, 6)], q)
            k.add([v[1], v[3], v[2], (v[2][0], 1.88, v[2][2]), (v[3][0], 1.90, v[3][2]), (v[1][0], 1.88, v[1][2])], [(0, 1, 4, 5), (1, 2, 3, 4), (5, 4, 1, 0), (4, 3, 2, 1)], q.shade(.85))
            rod(k, (0, 2.40, 0), (math.cos(a) * r, 2.00, math.sin(a) * r), .008, WOOD.of("8a5c36"), 6, fine=2)
        k.ball(.035, (0, 2.48, 0), BRASS, 12)
    else:
        m = PLASTIC.of("e4e2dA")
        k.cut(k.rounded(.90, .90, .14, 5), .025, (0, .71, 0), m, (90, 0, 0), bevel=.006)
        for x in (-1, 1):
            for z in (-1, 1):
                k.tube([(x * .36, .70, z * .36), (x * .40, 0, z * .40)], [.030, .022], m, 8)
    for i in range(4 if n == 0 else 3):
        k.push((0, 0, 0), (0, 45 + i * (90 if n == 0 else 120), 0))
        k.push((0, 0, .98), (0, 180 + k.r.uniform(-12, 12), 0))
        if n == 0:
            w = WOOD.of("8a5c36")
            for s in (-1, 1):
                k.box((.035, .60, .035), (s * .23, .30, .20), w, bevel=.004)
                k.box((.035, .88, .035), (s * .23, .44, -.20), w, (-4, 0, 0), bevel=.004)
                k.box((.05, .022, .46), (s * .23, .61, .01), w, bevel=.005)
            for j in range(6):
                k.box((.45, .016, .062), (0, .43, -.18 + j * .074), w.shade(.93 + (j % 2) * .1), bevel=.003, fine=0 if j % 2 == 0 else 2)
            for j in range(4):
                k.box((.43, .065, .014), (0, .56 + j * .085, -.205 - j * .006), w.shade(.93 + (j % 2) * .1), bevel=.003)
        else:
            m = PLASTIC.of("e4e2da")
            k.box((.42, .022, .42), (0, .42, 0), m, bevel=.008)
            for x in (-1, 1):
                k.tube([(x * .20, .42, .19), (x * .23, 0, .23)], [.024, .018], m, 7)
                k.tube([(x * .20, .42, -.17), (x * .23, 0, -.23)], [.024, .018], m, 7)
                k.tube([(x * .23, .42, .18), (x * .25, .62, .19), (x * .25, .64, -.16), (x * .20, .66, -.21)], .017, m, 6)
            for j in range(5):
                k.box((.055, .40, .012), (-.16 + j * .08, .63, -.215), m, (-8, 0, 0), bevel=.003)
            k.box((.44, .06, .018), (0, .84, -.243), m, (-8, 0, 0), bevel=.012)
        k.pop()
        k.pop()


@prop("fuel_tank")
def fuel_tank(k, n):
    """A farm tank on its stand."""
    k.push((0, 1.35, 0), (90, 0, 0))
    k.lathe([(0, -.92), (.30, -.90), (.46, -.84), (.48, -.78), (.48, .78), (.46, .84), (.30, .90), (0, .92)], (0, 0, 0), PAINT.of("b8322a", wear=.8), sides=30)
    k.pop()
    for z in (-.6, .6):
        for s in (-1, 1):
            rod(k, (s * .62, 0, z), (s * .32, 1.05, z), .030, IRON, 8)
            k.box((.14, .012, .14), (s * .62, .006, z), IRON, bevel=.002)
        rod(k, (-.50, .42, z), (.50, .42, z), .018, IRON, 8)
        k.box((.70, .05, .06), (0, .93, z), IRON, bevel=.005)
    for s in (-1, 1):
        rod(k, (s * .58, .15, -.6), (s * .46, .60, .6), .014, IRON, 6, fine=2)
    k.cyl(.05, .08, (0, 1.86, .3), STEEL, sides=14)
    k.tube([(0, 1.0, .93), (0, .86, 1.0), (.10, .60, 1.02), (.20, .55, 1.00), (.26, .80, .98), (.24, 1.05, .96)], .016, RUBBER, 8)
    k.box((.05, .16, .06), (.24, 1.12, .96), CAST, (0, 0, 20), bevel=.01)
    k.cyl(.035, .10, (0, .98, .94), BRASS, (90, 0, 0), sides=12)
    for s in (-1, 1):
        k.text("DIESEL", .26, (s * .482, 1.35, 0), WHITE, (0, 90 * s, 0), font=HEAVY, depth=0)
    k.pane(.18, .18, (0, 1.42, .925), "flammable", gloss=.4)


# -------------------------------------------------------------------------------------------------- garage and gun store
@f_("welder", 2)
def welder(k, n):
    """On its cart with the bottle behind."""
    m = PAINT.of("b83a1e" if n == 0 else "23507a")
    k.box((.40, .03, .86), (0, .17, 0), CAST, bevel=.005)
    for s in (-1, 1):
        k.cyl(.12, .045, (s * .235, .12, -.30), RUBBER, (0, 0, 90), sides=22)
        k.cyl(.06, .05, (s * .235, .12, -.30), STEEL, (0, 0, 90), sides=14, fine=2)
        k.cyl(.045, .03, (s * .15, .06, .34), RUBBER, (0, 0, 90), sides=14)
        k.tube([(s * .17, .18, -.10), (s * .17, .98, -.12), (s * .10, 1.04, -.12)], .013, CAST, 8)
    k.box((.36, .50, .50), (0, .44, .14), m, bevel=.02)
    k.box((.32, .20, .012), (0, .57, .392), BLACK, bevel=.004)
    for x in (-.08, .08):
        k.cyl(.032, .02, (x, .55, .402), PLASTIC.of("d8d4c8"), (90, 0, 0), sides=16)
        k.box((.004, .022, .003), (x, .565, .4135), BLACK, bevel=0, fine=1)
        for i in range(9):
            a = math.radians(-130 + i * 32)
            k.box((.002, .008, .001), (x + math.sin(a) * .042, .55 + math.cos(a) * .042, .3985), WHITE, (0, 0, -math.degrees(a)), bevel=0, fine=1)
    k.text("ANVIL 210" if n == 0 else "ARCLIGHT", .040, (0, .635, .3985), WHITE, font=HEAVY, depth=0, fine=2)
    for s in (-1, 1):
        for i in range(8):
            k.box((.004, .012, .26), (s * .180, .30 + i * .035, .12), HOLE, bevel=0, fine=1)
    for x, c in ((-.09, "c02a20"), (.09, "1a1a1c")):
        k.cyl(.022, .03, (x, .30, .400), PLASTIC.of(c), (90, 0, 0), sides=12)
    k.tube([(.09, .30, .41), (.12, .20, .52), (.30, .16, .48), (.34, .40, .30), (.30, .72, .15), (.22, .66, .02)] + [(.23 + .02 * (i % 2), .70 + .14 * math.sin(i * .9), -.02 + .14 * math.cos(i * .9)) for i in range(18)], .010, RUBBER, 6)
    k.tube([(-.09, .30, .41), (-.16, .10, .52), (-.40, .03, .56), (-.52, .02, .40), (-.60, .04, .30)], .010, RUBBER, 6)
    k.box((.05, .035, .16), (-.62, .045, .24), BRASS, (0, 20, 0), bevel=.008)
    k.lathe([(0, 0), (.095, 0), (.10, .01), (.10, .86), (.085, .93), (.04, .98), (.03, 1.02), (0, 1.03)], (0, .19, -.28), PAINT.of("4a4f55" if n == 0 else "2f6a44"), sides=22)
    k.box((.07, .05, .05), (0, 1.22, -.28), BRASS, bevel=.008)
    for i, x in enumerate((-.055, .055)):
        k.cyl(.034, .025, (x, 1.29, -.25), BRASS, (70, 0, 0), sides=18)
        k.cyl(.029, .003, (x, 1.2945, -.237), PAPER, (70, 0, 0), sides=16, fine=2)
    k.tube([(-.10, .75, -.18), (.10, .75, -.18), (.10, .75, -.38), (-.10, .75, -.38)], .005, ZINC, 4, close=True, fine=2)


@f_("tire_machine", 1)
def tire_machine(k, n):
    m = RED
    k.box((.70, .62, .78), (0, .31, 0), m, bevel=.025)
    k.cyl(.24, .06, (0, .68, .10), CAST, sides=28)
    for i in range(4):
        a = TAU * i / 4 + .4
        k.box((.30, .035, .09), (math.cos(a) * .20, .725, .10 + math.sin(a) * .20), STEEL, (0, -math.degrees(a), 0), bevel=.006)
        k.box((.05, .07, .07), (math.cos(a) * .33, .755, .10 + math.sin(a) * .33), CAST, (0, -math.degrees(a), 0), bevel=.01)
    k.box((.16, 1.20, .16), (0, 1.15, -.36), m, bevel=.015)
    k.box((.10, .10, .62), (0, 1.70, -.10), m.shade(.9), bevel=.01)
    rod(k, (0, 1.86, .14), (0, 1.05, .14), .024, CHROME, 14)
    k.box((.06, .10, .16), (.02, 1.02, .17), STEEL, (0, 25, 12), bevel=.015)
    k.box((.09, .025, .20), (0, 1.90, .14), BLACK, bevel=.008)
    k.tube([(.35, .50, -.20), (.62, .50, -.24), (.74, .42, 0), (.70, .36, .16)], .032, m, 10)
    k.cut([(-.17, -.10), (.17, -.10), (.20, .10), (-.20, .10)], .03, (.60, .34, .18), STEEL, (0, 90, 0), bevel=.004)
    k.box((.02, .34, .34), (.365, .28, .10), RUBBER, bevel=.006)
    for i in range(4):
        k.box((.09, .025, .13), (-.24 + i * .16, .06, .46), CAST, (12, 0, 0), bevel=.006)
    k.push((0, .80, .10), (0, 0, 0))
    k.lathe([(.22, -.09), (.31, -.10), (.335, -.07), (.335, .07), (.31, .10), (.22, .09), (.215, 0)], (0, .06, 0), RUBBER, sides=32)
    k.pop()
    k.text("GRANITE", .08, (0, .44, .393), WHITE, font=HEAVY, depth=0, fine=2)


@f_("wheel_balancer", 1)
def wheel_balancer(k, n):
    m = PAINT.of("23507a")
    k.box((.80, .78, .46), (0, .39, -.06), m, bevel=.025)
    k.box((.84, .04, .50), (0, .80, -.06), PLASTIC.of("2a2c30"), bevel=.012)
    for x in (-.26, 0, .26):
        k.box((.20, .010, .34), (x, .822, -.06), PLASTIC.of("16171a"), bevel=.003, fine=2)
        for i in range(5):
            k.box((.16, .012, .022), (x, .830, -.19 + i * .060), ZINC, (0, k.r.uniform(-9, 9), 0), bevel=.003, fine=1)
    k.box((.44, .30, .10), (-.12, 1.10, -.22), PLASTIC.of("2a2c30"), (-10, 0, 0), bevel=.02)
    k.box((.05, .22, .05), (-.12, .92, -.24), CAST, bevel=.006)
    k.push((-.12, 1.10, -.168), (-10, 0, 0))
    k.box((.34, .16, .004), (0, .03, 0), glow("0c1a10", .3), bevel=0)
    for x, t in ((-.085, "0.25"), (.085, "0.00")):
        k.text(t, .050, (x, .035, .004), glow("ff3a20", 1.6), font=SANS, depth=0, fine=2)
    k.pop()
    rod(k, (.40, .62, .02), (.72, .62, .02), .022, CHROME, 14)
    k.push((.58, .62, .02), (0, 0, 90))
    k.lathe([(.19, -.10), (.31, -.11), (.335, -.08), (.335, .08), (.31, .11), (.19, .10), (.185, 0)], (0, 0, 0), RUBBER, sides=32)
    k.lathe([(0, -.02), (.17, -.05), (.195, -.10), (.20, .10), (.19, .10), (.17, 0), (0, .02)], (0, 0, 0), CHROME, sides=26)
    k.pop()
    k.tube([(.36, .80, -.26), (.44, 1.16, -.26), (.70, 1.18, -.26), (.92, .95, -.26), (.92, .70, -.26)], .016, m, 8)


@f_("parts_washer", 1)
def parts_washer(k, n):
    m = RED
    for x in (-1, 1):
        for z in (-1, 1):
            k.box((.04, .62, .04), (x * .36, .31, z * .22), m, bevel=.004)
    k.box((.72, .02, .46), (0, .18, 0), m.shade(.8), bevel=.003)
    for s in (-1, 1):
        k.box((.80, .26, .02), (0, .74, s * .26), m, bevel=.004)
        k.box((.02, .26, .52), (s * .39, .74, 0), m, bevel=.004)
    k.box((.78, .02, .52), (0, .63, 0), m, bevel=0)
    k.box((.75, .004, .49), (0, .80, 0), PLASTIC.of("2c2a22"), bevel=0)
    k.push((0, .87, -.27), (-68, 0, 0))
    k.box((.80, .02, .54), (0, 0, .27), m, bevel=.006)
    k.pop()
    k.tube([(.30, .84, -.20), (.30, 1.02, -.18), (.22, 1.08, -.06), (.12, 1.02, .02), (.10, .96, .03)], .012, CHROME, 8)
    k.lathe([(0, 0), (.14, 0), (.15, .02), (.15, .34), (.13, .36), (0, .36)], (0, .19, 0), PAINT.of("2a2a2a"), sides=20)
    k.pane(.12, .12, (0, .38, .152), "corrosive", gloss=.4)
    for x, z, r in ((-.2, .1, .05), (-.05, -.08, .035), (.12, .12, .045)):
        k.lathe([(r * .5, 0), (r, 0), (r, .05), (r * .5, .05)], (x, .80, z), STEEL, sides=14, fine=2)


@f_("oil_drain", 1)
def oil_drain(k, n):
    k.lathe([(0, 0), (.20, 0), (.22, .03), (.22, .56), (.18, .62), (.05, .64), (.05, .70)], (0, .07, 0), YELLOW, sides=26)
    for i in range(4):
        a = TAU * (i + .5) / 4
        k.cyl(.035, .025, (math.cos(a) * .19, .035, math.sin(a) * .19), RUBBER, (0, 0, 90), sides=12)
    rod(k, (0, .75, 0), (0, 1.22, 0), .020, ZINC, 12)
    k.lathe([(.03, 0), (.10, .02), (.25, .12), (.26, .13), (.25, .135), (.10, .035), (0, .03)], (0, 1.20, 0), YELLOW.shade(.9), sides=28)
    k.lathe([(0, 0), (.12, 0)], (0, 1.236, 0), PLASTIC.of("0a0806"), sides=18)
    k.tube([(.18, .60, 0), (.24, .85, 0), (.20, .98, 0)], .012, IRON, 8)
    around(k, "USED OIL", .060, .38, .22, BLACK)


@f_("creeper", 1)
def creeper(k, n):
    for s in (-1, 1):
        k.box((.04, .035, 1.0), (s * .19, .075, 0), WOOD.of("8a5c36"), bevel=.005)
    for i in range(9):
        k.box((.44, .016, .075), (0, .100, -.40 + i * .088), WOOD.of("a06c40").shade(.9 + (i % 3) * .06), bevel=.003)
    k.soft((.36, .07, .18), (0, .125, -.44), VINYL.of("1a1a1c"), puff=.3, round_=.35)
    for x in (-.17, .17):
        for z in (-.42, 0, .42):
            k.cyl(.028, .022, (x, .028, z), RUBBER, (0, 0, 90), sides=14)
            k.box((.035, .03, .035), (x, .050, z), ZINC, bevel=.003, fine=2)


@f_("gun_wall", 2)
def gun_wall(k, n):
    """Slats or pegs, with guns, magazines and holsters hung on them. Hangs on the wall."""
    w, h = 1.80, 1.50
    k.box((w, h, .025), (0, 0, .0125), (WOOD.of("3a2a1e") if n == 0 else PAINT.of("c8c4b8")), bevel=.003)
    if n == 0:
        for i in range(12):
            k.box((w, .010, .004), (0, -h / 2 + .06 + i * .125, .0255), HOLE, bevel=0, fine=0 if i % 2 == 0 else 2)
    else:
        for i in range(17):
            for j in range(13):
                k.cyl(.005, .001, (-.80 + i * .10, -.66 + j * .11, .0256), HOLE, (90, 0, 0), sides=6, bevel=0, fine=1)
    steel, wood = CAST.of("202226"), WOOD.of("6a3a1e")

    def long(y, m, l):
        """A rifle seen from its side."""
        k.push((0, y, .075))
        rod(k, (-l * .50, .02, 0), (-l * .02, .02, 0), .010, steel, 10)
        k.box((.24, .055, .034), (l * .10, .012, 0), steel, bevel=.006)
        k.cut([(l * .18, .035), (l * .50, .020), (l * .50, -.095), (l * .30, -.045), (l * .20, -.075), (l * .165, -.065), (l * .175, -.015)], .036, (0, 0, 0), m, bevel=.010)
        k.box((l * .26, .036, .038), (-l * .13, -.004, 0), m, bevel=.010)
        k.box((.05, .10, .024), (l * .07, -.06, 0), steel, (0, 0, -8), bevel=.004)
        k.tube([(l * .105, -.015, 0), (l * .110, -.050, 0), (l * .165, -.050, 0), (l * .17, -.015, 0)], .003, steel, 5, fine=2)
        k.cyl(.018, .22, (l * .09, .065, 0), steel, (0, 0, 90), sides=12, fine=2)
        for x in (-l * .28, l * .22):
            k.tube([(x, -.03, -.06), (x, -.045, .0), (x, -.035, .035), (x, .0, .040)], .005, ZINC, 6)
        k.pane(.055, .035, (l * .02, -.10, -.045), "sale", gloss=.2, fine=1)
        k.pop()
    for i, y in enumerate((.58, .34, .10)):
        long(y, (wood, steel, wood.shade(1.2))[(i + n) % 3], (1.18, .98, 1.10)[i])
    for i in range(5):
        x = -.70 + i * .35
        k.push((x, -.20, .055))
        k.box((.17, .030, .026), (0, .035, 0), steel, bevel=.004)
        k.cut([(.030, .024), (.085, .024), (.105, -.070), (.055, -.075)], .028, (0, 0, 0), wood if i % 2 else steel, bevel=.006)
        k.tube([(.030, .020, 0), (.020, -.012, 0), (.050, -.018, 0)], .003, steel, 5, fine=2)
        rod(k, (0, .012, -.03), (0, .012, .03), .004, ZINC, 6)
        k.pop()
    for i in range(9):
        x = -.76 + i * .19
        if i % 3 == 2:
            k.cut([(-.05, .07), (.05, .07), (.03, -.08), (-.02, -.08)], .035, (x, -.50, .050), LEATHER.of("3a2214"), bevel=.010)
        else:
            k.box((.026, .16, .055), (x, -.50, .058), steel, (0, 0, 3), bevel=.004)
        rod(k, (x, -.43, .02), (x, -.43, .085), .003, ZINC, 5, fine=2)
    k.box((.70, .012, .16), (-.45, -.70, .10), WOOD.of("3a2a1e"), bevel=.003)
    for i in range(6):
        k.box((.075, .055, .095), (-.73 + i * .11, -.667, .10), CARD, bevel=.002, prints={"f": k.r.choice(("ammo_9", "ammo_308", "ammo_556", "ammo_12"))})


# ------------------------------------------------------------------------------------------------------ clinic and shops
@f_("dentist_chair", 1)
def dentist_chair(k, n):
    c = VINYL.of("2f7a78")
    k.box((.50, .06, .86), (0, .03, -.05), PLASTIC.of("d8d8d4"), bevel=.02)
    k.box((.22, .38, .30), (0, .24, -.05), PLASTIC.of("d8d8d4"), bevel=.04)
    k.soft((.54, .12, .62), (0, .50, .02), c, puff=.18, round_=.35)
    k.soft((.46, .10, .66), (0, .47, .62), c, (10, 0, 0), puff=.18, round_=.35)
    k.push((0, .54, -.30), (-32, 0, 0))
    k.soft((.52, .74, .12), (0, .36, 0), c, puff=.18, round_=.35)
    k.soft((.26, .18, .10), (0, .84, .03), c, puff=.3, round_=.4)
    k.box((.06, .16, .03), (0, .76, -.03), CHROME, bevel=.006)
    k.pop()
    for s in (-1, 1):
        k.tube([(s * .27, .48, -.10), (s * .34, .60, -.08), (s * .34, .68, .02)], .015, CHROME, 8)
        k.soft((.07, .045, .34), (s * .34, .70, .05), c, puff=.3, round_=.45)
    # the lamp on its arm, the tray, the bowl
    rod(k, (-.52, .05, -.28), (-.52, 1.85, -.28), .022, CHROME, 12)
    k.cyl(.12, .03, (-.52, .015, -.28), CHROME, sides=20)
    k.tube([(-.52, 1.84, -.28), (-.10, 2.00, -.20), (-.04, 1.80, .02)], .016, PLASTIC.of("d8d8d4"), 8)
    k.push((-.02, 1.74, .05), (62, 0, 0))
    k.cut(k.rounded(.34, .18, .07, 5), .07, (0, 0, 0), PLASTIC.of("e4e4e0"), bevel=.015)
    k.cut(k.rounded(.26, .11, .04, 5), .004, (0, 0, .037), glow("fff6e0", 2.4), bevel=0)
    k.pop()
    k.tube([(-.52, 1.02, -.28), (-.62, 1.02, .05), (-.40, 1.00, .24)], .016, CHROME, 8)
    k.box((.40, .018, .28), (-.34, 1.01, .32), STEEL, bevel=.006)
    for i in range(5):
        rod(k, (-.48 + i * .05, 1.026, .24), (-.48 + i * .05, 1.028, .40), .003, CHROME, 5, fine=1)
    for i in range(3):
        k.tube([(-.24 + i * .045, 1.00, .46), (-.24 + i * .045, .80, .50), (-.30 + i * .03, .50, .30), (-.40, .30, -.05)], .006, RUBBER.of("8a8e90"), 5, fine=2)
        k.cyl(.009, .10, (-.24 + i * .045, 1.03, .455), CHROME, sides=8, fine=2)
    k.lathe([(.03, 0), (.12, .06), (.125, .065), (.115, .065), (.03, .012), (0, .01)], (.56, .82, -.18), CERAMIC, sides=22)
    k.box((.12, .80, .12), (.56, .42, -.24), PLASTIC.of("d8d8d4"), bevel=.02)
    k.tube([(.60, .84, -.26), (.60, 1.02, -.26), (.57, 1.03, -.20), (.56, .98, -.18)], .007, CHROME, 7)


@f_("tattoo_chair", 1)
def tattoo_chair(k, n):
    c = VINYL.of("17181a")
    k.lathe([(0, 0), (.30, 0), (.30, .015), (.06, .05), (.055, .36)], (0, 0, 0), CHROME, sides=28)
    k.soft((.56, .13, .58), (0, .46, .04), c, puff=.2, round_=.35)
    k.soft((.50, .10, .48), (0, .44, .56), c, (6, 0, 0), puff=.2, round_=.35)
    k.push((0, .52, -.24), (-22, 0, 0))
    k.soft((.54, .70, .12), (0, .34, 0), c, puff=.2, round_=.35)
    for y in (.18, .34, .50):
        k.box((.44, .004, .004), (0, y, .065), RED, bevel=0, fine=1)
    k.soft((.28, .18, .10), (0, .80, .02), c, puff=.3, round_=.4)
    k.pop()
    rod(k, (.40, .40, .10), (.40, .74, .10), .018, CHROME, 10)
    k.soft((.17, .07, .56), (.42, .77, .18), c, puff=.3, round_=.4)
    rod(k, (0, .40, .10), (.40, .42, .10), .018, CHROME, 10)
    # the cart beside it: inks, the machine, its pedal
    k.push((-.66, 0, .10))
    for x in (-.17, .17):
        for z in (-.12, .12):
            rod(k, (x, .04, z), (x, .86, z), .010, CHROME, 8)
            k.cyl(.025, .02, (x, .025, z), RUBBER, (0, 0, 90), sides=10)
    for y in (.25, .84):
        k.box((.40, .014, .30), (0, y, 0), STEEL, bevel=.004)
    for i in range(8):
        k.lathe([(0, 0), (.014, 0), (.014, .055), (.006, .065), (.003, .085), (0, .086)], (-.14 + (i % 4) * .040, .85, -.09 + (i // 4) * .045), PLASTIC.of(("141414", "b8281c", "1f4a86", "e0a81c", "2f6a44", "7a3a8a", "d8d8d4", "d86a1c")[i]), sides=10)
    k.box((.13, .08, .10), (.10, .89, -.06), BLACK, bevel=.01)
    k.box((.05, .02, .002), (.10, .905, -.009), glow("ff3a20", 1.5), bevel=0, fine=2)
    k.tube([(.10, .87, -.01), (.05, .86, .06), (-.03, .87, .09)], .004, RUBBER, 5)
    k.cyl(.010, .12, (-.08, .866, .09), CHROME, (0, 0, 80), sides=10)
    k.lathe([(0, 0), (.055, 0), (.055, .10), (.02, .10)], (.09, .257, 0), PAPER, sides=16)
    k.pop()


@f_("hair_dryer_chair", 1)
def hair_dryer_chair(k, n):
    c = VINYL.of("b86a7a")
    k.lathe([(0, 0), (.27, 0), (.27, .015), (.05, .04), (.045, .34)], (0, 0, 0), CHROME, sides=26)
    k.soft((.52, .15, .50), (0, .43, .02), c, puff=.22, round_=.4)
    k.soft((.52, .50, .13), (0, .73, -.23), c, (-6, 0, 0), puff=.22, round_=.4)
    for s in (-1, 1):
        k.tube([(s * .27, .40, -.18), (s * .29, .64, -.16), (s * .29, .66, .18), (s * .27, .42, .20)], .013, CHROME, 8)
        k.box((.05, .025, .30), (s * .29, .68, 0), BLACK, bevel=.01)
    k.tube([(0, .90, -.30), (0, 1.40, -.36), (0, 1.56, -.24)], .020, CHROME, 10)
    k.push((0, 1.38, -.02), (12, 0, 0))
    k.lathe([(.205, -.14), (.215, -.12), (.215, .02), (.19, .13), (.12, .20), (0, .22)], (0, 0, 0), Mat("chrome", "d8c8b8"), sides=30)
    k.lathe([(.205, -.14), (.195, -.12), (.195, .02), (.10, .17), (0, .18)], (0, 0, 0), HOLE, sides=22)
    k.pop()


@f_("turnstile", 2)
def turnstile(k, n):
    """At the ferry, in an office lobby."""
    if n == 0:
        k.box((.26, .96, .90), (0, .48, 0), STEEL, bevel=.03)
        k.box((.27, .03, .92), (0, .975, 0), BLACK, bevel=.01)
        k.push((.13, .78, .02), (0, 0, -52))
        k.cyl(.075, .10, (0, .04, 0), CAST, sides=20)
        for i in range(3):
            a = TAU * i / 3 + .52
            rod(k, (math.cos(a) * .04, .07, math.sin(a) * .04), (math.cos(a) * .40, .30, math.sin(a) * .40), .019, CHROME, 12)
        k.pop()
        k.box((.13, .006, .16), (0, .993, .28), glow("1f8a5a", .6), (0, 0, 0), bevel=.002)
        k.text("TAP", .045, (0, .998, .28), WHITE, (-90, 0, 0), font=HEAVY, depth=0, fine=2)
        k.cyl(.035, .003, (0, .72, .452), glow("30d060", 1.4), (90, 0, 0), sides=16)
        k.text("CASCARA TRANSIT", .055, (-.132, .60, 0), WHITE, (0, -90, 0), font=HEAVY, depth=0, fine=2)
    else:
        for s in (-1, 1):
            k.box((.12, .98, 1.25), (s * .42, .49, 0), STEEL, bevel=.02)
            k.box((.13, .02, 1.27), (s * .42, .99, 0), BLACK, bevel=.006)
            k.box((.28, .56, .012), (s * .21, .60, 0), GLASS, bevel=.003)
            k.box((.10, .004, .14), (s * .42, 1.002, .42), glow("2a6ad8", .8), bevel=0, fine=2)


@f_("security_gate", 1)
def security_gate(k, n):
    for s in (-1, 1):
        k.box((.14, .05, .42), (s * .48, .025, 0), PLASTIC.of("c8c8c4"), bevel=.01)
        k.tube([(s * .48, .04, -.17), (s * .48, 1.42, -.17), (s * .48, 1.52, -.08), (s * .48, 1.52, .08), (s * .48, 1.42, .17), (s * .48, .04, .17)], .022, PLASTIC.of("d8d8d4"), 10)
        for y in (.45, .85, 1.20):
            rod(k, (s * .48, y, -.17), (s * .48, y, .17), .010, PLASTIC.of("d8d8d4"), 8)
        k.box((.05, .20, .10), (s * .48, .20, 0), PLASTIC.of("d8d8d4"), bevel=.012, fine=2)
        k.cyl(.014, .01, (s * .48, 1.55, 0), glow("ff3020", 1.0), sides=10, fine=2)


@f_("lottery_terminal", 1)
def lottery_terminal(k, n):
    k.box((.36, .10, .32), (0, .05, 0), PLASTIC.of("2a2c30"), bevel=.02)
    k.push((0, .24, -.03), (-22, 0, 0))
    k.box((.38, .26, .05), (0, 0, 0), PLASTIC.of("2a2c30"), bevel=.02)
    k.box((.33, .20, .003), (0, .008, .026), glow("123a6a", .7), bevel=0)
    k.text("CASCARA LOTTO", .028, (0, .080, .029), glow("ffd040", 1.2), font=HEAVY, depth=0, fine=2)
    for i in range(6):
        k.cyl(.019, .002, (-.125 + i * .05, .028, .029), PAPER, (90, 0, 0), sides=16, fine=2)
        k.text(str((7, 14, 22, 31, 38, 45)[i]), .018, (-.125 + i * .05, .028, .0312), BLACK, font=HEAVY, depth=0, fine=1)
    for i in range(8):
        k.box((.060, .026, .002), (-.10 + (i % 4) * .068, -.030 - (i // 4) * .034, .029), glow(("2a8a4a", "a83a2a")[i // 4], .8), bevel=.001, fine=1)
    k.pop()
    k.box((.12, .15, .20), (.27, .075, 0), PLASTIC.of("3a3c40"), bevel=.015)
    k.sheet(.07, .12, lambda u, v: .02 * v * v, (.27, .15, .10), PAPER, (55, 0, 0), nx=4, nz=6, thick=.0006)
    k.text("JACKPOT $41 MILLION", .030, (0, .392, -.075), glow("ff4020", 1.4), (-10, 0, 0), font=HEAVY, depth=0, fine=2)
    k.box((.40, .055, .012), (0, .392, -.083), BLACK, (-10, 0, 0), bevel=.003)


@f_("scale_hanging", 1)
def scale_hanging(k, n):
    """Over the produce: hangs from the origin."""
    rod(k, (0, 0, 0), (0, -.16, 0), .005, ZINC, 6)
    k.push((0, -.30, 0))
    k.cyl(.150, .10, (0, 0, 0), PAINT.of("d8d4c8"), (90, 0, 0), sides=32, bevel=.012)
    for s in (-1, 1):
        k.cyl(.130, .002, (0, 0, s * .051), PAPER, (90, 0, 0), sides=30, bevel=0)
        for i in range(32):
            a = TAU * i / 32
            k.box((.0022, .016 if i % 4 == 0 else .009, .001), (math.sin(a) * .118, math.cos(a) * .118, s * .0526), BLACK, (0, 0, -math.degrees(a)), bevel=0, fine=1 if i % 4 else 2)
        k.push((0, 0, s * .054), (0, 0 if s > 0 else 180, -38))
        k.box((.005, .11, .001), (0, .045, 0), RED, bevel=0, fine=2)
        k.pop()
    for i in range(8):
        a = TAU * i / 8
        k.text(str(i * 4) if i else "0", .020, (math.sin(a) * .092, math.cos(a) * .092, .0526), BLACK, font=HEAVY, depth=0, fine=1)
    k.pop()
    for i in range(3):
        a = TAU * i / 3
        k.tube([(0, -.46, 0), (math.cos(a) * .17, -.78, math.sin(a) * .17)], .003, ZINC, 5)
    k.lathe([(0, -.86), (.10, -.85), (.17, -.80), (.18, -.78), (.172, -.78), (.10, -.842), (0, -.852)], (0, 0, 0), STEEL, sides=28)


@f_("dryer", 2)
def dryer(k, n):
    """One, two on top of each other. They match the washer."""
    for i in range(n + 1):
        y = i * .88
        k.box((.68, .87, .70), (0, y + .435, 0), PAINT.of("e4e4de", wear=.3), bevel=.014)
        k.box((.64, .11, .012), (0, y + .80, .352), PLASTIC.of("c8ccd0"), bevel=.004)
        k.cyl(.028, .03, (.22, y + .80, .366), CHROME, (90, 0, 0), sides=18)
        k.text("TUMBLE DRY", .026, (-.10, y + .80, .3595), BLACK, font=HEAVY, depth=0, fine=2)
        k.push((0, y + .40, .352), (90, 0, 0))
        k.lathe([(.17, 0), (.255, 0), (.262, .012), (.250, .035), (.185, .040), (.172, .020)], (0, 0, 0), CHROME, sides=36)
        k.lathe([(0, .004), (.175, .004)], (0, 0, 0), HOLE, sides=26)
        k.lathe([(0, .030), (.10, .028), (.176, .018)], (0, 0, 0), GLASS, sides=26)
        k.pop()
        k.box((.030, .10, .03), (.235, y + .40, .392), BLACK, bevel=.008)
        for j in range(3):
            k.soft((.12, .08, .06), (-.07 + j * .07, y + .31 + (j % 2) * .03, .362), FABRIC.of(("a83a2c", "4a6a8a", "d8d4c8")[(j + i) % 3]), puff=.4, round_=.5, n=5, fine=1)


# ----------------------------------------------------------------------------------------------------------------- home
@f_("crib", 1)
def crib(k, n):
    m = WOOD.of("c8a878")
    for x in (-1, 1):
        for z in (-1, 1):
            k.box((.05, .96, .05), (x * .66, .48, z * .36), m, bevel=.008)
            k.ball(.030, (x * .66, .985, z * .36), m, 12)
        for y in (.30, .90):
            k.box((.030, .06, .70), (x * .66, y, 0), m, bevel=.006)
        for i in range(7):
            rod(k, (x * .66, .32, -.28 + i * .093), (x * .66, .88, -.28 + i * .093), .009, m, 8)
    for z in (-1, 1):
        for y in (.30, .90):
            k.box((1.30, .06, .030), (0, y, z * .36), m, bevel=.006)
        for i in range(14):
            rod(k, (-.59 + i * .0908, .32, z * .36), (-.59 + i * .0908, .88, z * .36), .009, m, 8)
    k.soft((1.26, .11, .66), (0, .40, 0), FABRIC.of("e4e0d4"), puff=.12, round_=.3)
    lay(k, .80, .60, .035, FABRIC.of("8ab0c4"), (.18, .455, 0))
    k.ball(.055, (-.42, .52, .10), FABRIC.of("a8794a"), 14)
    k.ball(.045, (-.42, .605, .10), FABRIC.of("a8794a"), 14)
    for s in (-1, 1):
        k.ball(.018, (-.42 + s * .035, .642, .10), FABRIC.of("a8794a"), 8, fine=2)
        k.ball(.022, (-.42 + s * .055, .53, .14), FABRIC.of("a8794a"), 8, fine=2)
        k.ball(.005, (-.42 + s * .016, .614, .142), BLACK, 6, fine=1)
    k.tube([(-.66, .95, -.36), (-.66, 1.46, -.36), (-.50, 1.60, -.24), (-.25, 1.60, -.04)], .010, PLASTIC.of("e4e4e0"), 8)
    for i in range(5):                                       # a mobile: fish going round
        a = TAU * i / 5
        x, z = -.25 + math.cos(a) * .15, -.04 + math.sin(a) * .15
        rod(k, (-.25, 1.58, -.04), (x, 1.57, z), .003, RAW, 4)
        rod(k, (x, 1.57, z), (x, 1.40 - .02 * (i % 2), z), .001, PAPER, 3, fine=2)
        k.push((x, 1.38 - .02 * (i % 2), z), (0, i * 70, 0))
        k.cut([(-.045, 0), (-.02, .022), (.015, .018), (.032, 0), (.050, .018), (.050, -.018), (.030, -.003), (.015, -.018), (-.02, -.022)], .012, (0, 0, 0), FABRIC.of(("d8584a", "e0b03a", "4a8ab0", "6aa05a", "a86ab0")[i]), bevel=.003)
        k.pop()


@f_("high_chair", 1)
def high_chair(k, n):
    m = WOOD.of("b88a5a")
    for x in (-1, 1):
        for z in (-1, 1):
            rod(k, (x * .25, 0, z * .25), (x * .16, .58, z * .15), .016, m, 10)
        rod(k, (x * .225, .16, -.225), (x * .225, .16, .225), .011, m, 8)
        rod(k, (x * .16, .58, -.15), (x * .17, .98, -.20), .014, m, 10)
        k.tube([(x * .17, .80, -.18), (x * .19, .80, .12)], .013, m, 8)
        rod(k, (x * .17, .58, .10), (x * .19, .80, .10), .010, m, 8)
    rod(k, (-.215, .20, .215), (.215, .20, .215), .013, m, 8)
    k.box((.36, .025, .34), (0, .59, 0), m, bevel=.008)
    k.box((.34, .10, .016), (0, .94, -.195), m, (-7, 0, 0), bevel=.006)
    for i in range(4):
        rod(k, (-.10 + i * .067, .60, -.155), (-.10 + i * .067, .90, -.190), .008, m, 7, fine=2)
    k.cut(k.rounded(.46, .28, .08, 5), .018, (0, .815, .20), PLASTIC.of("e4e4de"), (90, 0, 0), bevel=.005)
    k.lathe([(.05, 0), (.075, .035), (.078, .035), (.055, -.002), (0, -.002)][::-1], (-.08, .828, .20), PLASTIC.of("4a8ab0"), sides=18)
    k.lathe([(0, 0), (.028, 0), (.032, .075), (.024, .085), (.010, .10), (0, .10)], (.11, .826, .21), PLASTIC.of("e0b03a"), sides=14)


@f_("medicine_cabinet", 2)
def medicine_cabinet(k, n):
    """Shut, or open with what is in it."""
    w, h, d = .46, .62, .13
    k.box((w, h, .012), (0, 0, .006), PAINT.of("e4e4de", wear=.2), bevel=.002)
    for s in (-1, 1):
        k.box((.012, h, d), (s * (w / 2 - .006), 0, d / 2), PAINT.of("e4e4de", wear=.2), bevel=.002)
        k.box((w, .012, d), (0, s * (h / 2 - .006), d / 2), PAINT.of("e4e4de", wear=.2), bevel=.002)
    k.push((-w / 2, 0, d + .008), (0, -112 if n else 0, 0))
    k.box((w, h, .014), (w / 2, 0, 0), CHROME, bevel=.004)
    k.box((w - .03, h - .03, .002), (w / 2, 0, .0075), Mat("chrome", "dfe6ea", wear=0), bevel=0)
    k.cyl(.007, .014, (w - .03, -.10, .014), CHROME, (90, 0, 0), sides=10, fine=2)
    k.pop()
    if n:
        for y in (-.11, .10):
            k.box((w - .03, .006, d - .02), (0, y, d / 2), GLASS, bevel=.001)
        for i, name in enumerate(("painkiller", "rx", "vitamins", "cold_meds", "bandages", "rx")):
            x, y = -.14 + (i % 3) * .14, (-.30, -.105)[i // 3]
            if name in ("cold_meds", "bandages"):
                k.box((.085, .065, .035), (x, y + .033, .06), PAPER, bevel=.001, prints={"f": name})
            else:
                k.cyl(.024, .075, (x, y + .038, .06), PLASTIC.of("d8782a" if name == "rx" else "e4e4de"), sides=16, wrap=name)
                k.cyl(.025, .018, (x, y + .084, .06), PLASTIC.of("e4e4de"), sides=16)
        for i in range(3):
            k.lathe([(0, 0), (.016, 0), (.017, .06), (.010, .068), (.010, .085), (0, .085)], (-.12 + i * .10, .104, .06), PLASTIC.of(("3a6a9a", "b8b0a0", "8a2a4a")[i]), sides=12)


@f_("towel_rack", 1)
def towel_rack(k, n):
    for s in (-1, 1):
        k.cyl(.026, .012, (s * .30, 0, .006), CHROME, (90, 0, 0), sides=18)
        rod(k, (s * .30, 0, .01), (s * .30, 0, .075), .009, CHROME, 10)
    rod(k, (-.30, 0, .075), (.30, 0, .075), .009, CHROME, 12)
    for i, (x, w, h, c) in enumerate(((-.12, .30, .52, "4a7a8a"), (.17, .20, .34, "d8d0bc"))):
        for z in (-1, 1):
            k.push((x, -h * (.5 if z > 0 else .42) + .008, .075 + z * .014), (90, 0, 0))
            k.sheet(w, h * (1 if z > 0 else .84), lambda u, v: .006 * math.sin(u * 5 + i), (0, 0, 0), Mat("knit", c), nx=8, nz=8, thick=.010)
            k.pop()
        k.box((w, .016, .040), (x, .010, .075), Mat("knit", c), bevel=.007)
        k.box((w, .030, .003), (x, -h + .07, .096), Mat("knit", c).shade(.75), bevel=0, fine=2)


@f_("furnace", 1)
def furnace(k, n):
    m = PAINT.of("8a9094")
    k.box((.56, 1.22, .72), (0, .66, 0), m, bevel=.012)
    k.box((.60, .06, .76), (0, .03, 0), CONCRETE, bevel=.006)
    for y in (.38, .92):
        k.box((.50, .46, .010), (0, y, .364), m.shade(.92), bevel=.004)
        for i in range(6):
            k.box((.34, .010, .004), (0, y - .12 + i * .035, .371), HOLE, bevel=0, fine=2)
        k.box((.09, .018, .012), (0, y + .17, .372), BLACK, bevel=.003)
    k.box((.50, .85, .60), (0, 1.69, 0), ZINC, bevel=.005)
    for x in (-1, 1):
        k.box((.90, .24, .30), (x * .62, 1.95, 0), ZINC, bevel=.005)
        k.box((.014, .28, .34), (x * .50, 1.95, 0), ZINC.shade(.85), bevel=.002, fine=2)
    k.tube([(.12, 1.25, -.28), (.12, 1.45, -.34), (.12, 2.10, -.42)], .055, ZINC, 14)
    k.tube([(.28, .85, .20), (.36, .85, .20), (.36, 1.60, .20)], .012, IRON, 8)
    k.box((.05, .03, .05), (.36, 1.10, .20), YELLOW, bevel=.005)
    k.pane(.16, .10, (-.12, .66, .371), "danger", gloss=.3, fine=2)


# ---------------------------------------------------------------------------------------------------------------- armor
@model("items", "armor_plate", 4)
def plate(k, n):
    """Front, back, side; the last one has been hit. Lying, its face up."""
    w, h = (.25, .30) if n != 2 else (.15, .20)
    m = (CERAMIC.of("2e3034"), Mat("cast", "3a3d40"), Mat("plastic", "3c4436"), CERAMIC.of("2e3034"))[n]
    cut_ = w * .24 if n != 2 else .015
    # bent a little across, like a chest: three strips
    c = (9, 5, 3)[k.lod]
    rows = []
    for face in (0, 1):
        for j in range(c + 1):
            v = j / c
            y = -h / 2 + h * v
            half = w / 2 if y <= h / 2 - cut_ * 1.15 else w / 2 - cut_ * (y - (h / 2 - cut_ * 1.15)) / (cut_ * 1.15)
            rows.append([(half * (i / c * 2 - 1), (.018 if face == 0 else .002) - .012 * (i / c * 2 - 1) ** 2 + .012, -y) for i in range(c + 1)])
    v = [p for r in rows for p in r]
    s = c + 1
    f = []
    for j in range(c):
        for i in range(c):
            a = j * s + i
            f.append((a, a + 1, a + s + 1, a + s))
            b = a + s * s
            f.append((b, b + s, b + s + 1, b + 1))
    edge = [i for i in range(s)] + [j * s + c for j in range(1, s)] + [c * s + i for i in range(c - 1, -1, -1)] + [j * s for j in range(c - 1, 0, -1)]
    for a, b in zip(edge, edge[1:] + edge[:1]):
        f.append((a, a + s * s, b + s * s, b))
    k.add(v, f, m, closed=True, angle=30)
    k.push((0, .0305, .02), (-90, 0, 0))
    k.text(("STRIKE FACE", "STEEL III", "SIDE", "STRIKE FACE")[n], w * .085, (0, .03, 0), WHITE, font=HEAVY, depth=0, fine=2)
    k.text("GRANITE ARMOR", w * .055, (0, .008, 0), WHITE, font=SANS, depth=0, fine=1)
    k.pop()
    if n == 3:
        for x, z in ((.03, -.05), (-.05, .04), (.055, .07)):
            y = .0302 - .012 * (x / (w / 2)) ** 2
            k.cyl(.011, .001, (x, y, z), HOLE, sides=12, bevel=0)
            k.cyl(.019, .0006, (x, y, z), CERAMIC.of("8a8a86"), sides=14, bevel=0, fine=2)
            for i in range(6):
                a = i * 1.05 + x * 40
                q = k.r.uniform(.025, .055)
                x2, z2 = x + math.cos(a) * q, z + math.sin(a) * q
                if abs(x2) < w / 2 - .01 and abs(z2) < h / 2 - .05:
                    k.tube([(x, y + .0003, z), ((x + x2) / 2 + .004, .0304 - .012 * ((x + x2) / w) ** 2, (z + z2) / 2), (x2, .0304 - .012 * (x2 / (w / 2)) ** 2, z2)], .0006, CERAMIC.of("a8a8a2"), 3, fine=1)


@model("items", "plate_carrier", 3)
def plate_carrier(k, n):
    """Standing as if worn: origin at the middle of its lower edge, chest toward +z."""
    c = Mat("fabric", ("4c4a36", "1b1d22", "6a6250")[n])
    for s, z in ((1, .115), (-1, -.115)):
        k.push((0, 0, z), (0, 0 if s > 0 else 180, 0))
        k.cut([(-.140, .02), (.140, .02), (.145, .24), (.100, .365), (-.100, .365), (-.145, .24)], .042, (0, 0, 0), c, bevel=.012)
        for i in range(6):                                     # webbing
            k.box((.262 if i < 4 else .20, .020, .004), (0, .060 + i * .042, .023), c.shade(.78), bevel=.001, fine=2 if i % 2 == 0 else 1)
            for j in range(7 if i < 4 else 5):
                k.box((.003, .021, .005), (-.114 + j * .038 if i < 4 else -.076 + j * .038, .060 + i * .042, .0235), c.shade(.6), bevel=0, fine=1)
        if s > 0:
            for i in range(3):
                x = -.088 + i * .088
                k.box((.078, .125, .030), (x, .090, .040), c.shade(1.08), bevel=.006)
                k.box((.066, .10, .022), (x, .115, .042), CAST.of("202226"), (4, 0, 0), bevel=.003)
                k.box((.020, .080, .003), (x, .120, .057), c.shade(.7), bevel=.001, fine=2)
            k.box((.13, .045, .003), (0, .312, .0235), BLACK, bevel=.001)
            if n == 1:
                k.text("SECURITY", .022, (0, .312, .0255), WHITE, font=HEAVY, depth=0, fine=2)
        else:
            k.tube([(-.035, .345, .022), (-.030, .378, .036), (.030, .378, .036), (.035, .345, .022)], .008, c.shade(.8), 6, flat=.5)
            k.box((.20, .10, .012), (0, .10, .026), c.shade(1.05), bevel=.004, fine=2)
        k.pop()
    for s in (-1, 1):
        k.tube([(s * .085, .355, .115), (s * .092, .415, .060), (s * .092, .425, 0), (s * .092, .415, -.060), (s * .085, .355, -.115)], .024, c, 8, flat=.34)
        k.box((.05, .018, .045), (s * .092, .426, 0), c.shade(1.1), bevel=.006, fine=2)
        k.box((.020, .115, .235), (s * .150, .090, 0), c, bevel=.008)
        for i in range(2):
            k.box((.004, .020, .21), (s * .1615, .065 + i * .048, 0), c.shade(.78), bevel=.001, fine=2)
        k.box((.012, .03, .04), (s * .160, .09, .07), BLACK, bevel=.003, fine=1)
