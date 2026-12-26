"""What lies about on rough streets and what the city bolts down (docs/assets/wishlist.txt, TRASH AND ROUGH STREETS and more of
STREET FURNITURE). Same as street.py: drawn facing +z here, turned to -z by prop()."""
import math

from kit import BAG, CARD, CARPET, CAST, CHROME, CONCRETE, FABRIC, FOAM, GLASS, LEAF, LEATHER, PAINT, PAPER, PLASTIC, PLATE, RAW, RUBBER, RUST, STEEL, STONE, VINYL, WOOD, ZINC, Mat, glow
from .street import DARK, IRON, prop, stickers
from .tools import HEAVY, SANS, TAU, flat, ring, rod

CHAR = Mat("cast", "1a1817")
ASHY = Mat("concrete", "4a4744")
WHITE = PAINT.of("e4e2da")
GLASSBLACK = Mat("chrome", "14181a")


def parted(name, ways):
    """One function, several props: what stands differently also has to be bumped into differently, so it has its own row in props.json."""
    def deco(fn):
        for end, which in ways.items():
            prop(name + end, len(which))(lambda k, n, which=which: fn(k, which[n]))
        return fn
    return deco


def lay(k, w, d, h, mat, at=(0, 0, 0), turn=0, wild=1.0, nx=14, nz=12, fine=0, round_=.35):
    """Cloth dropped on the ground: rumpled, its outline wavy, thin at the edges."""
    if k.skip(fine):
        return
    a, b, c, e = (k.r.uniform(0, TAU) for _ in range(4))
    nx, nz = (max(int(n * (1.0, .55, .35)[k.lod]), 3) for n in (nx, nz))
    v = []
    for j in range(nz + 1):
        for i in range(nx + 1):
            u, q = i / nx * 2 - 1, j / nz * 2 - 1
            edge = max(min(1.0, (1 - abs(u)) * 4, (1 - abs(q)) * 4), 0)
            y = .004 + h * edge * (.45 + wild * (.28 * math.sin(u * 5 + a) * math.cos(q * 4 + b) + .22 * math.sin(u * 9 - q * 7 + c)))
            pull = 1 - round_ * (u * q) ** 2 * .75
            x = u * pull + .055 * math.sin(q * 5.3 + e) * abs(u) * wild
            z = q * pull + .060 * math.sin(u * 4.7 + a) * abs(q) * wild
            v.append((x * w / 2, y, z * d / 2))
    f = [(j * (nx + 1) + i, (j + 1) * (nx + 1) + i, (j + 1) * (nx + 1) + i + 1, j * (nx + 1) + i + 1) for j in range(nz) for i in range(nx)]
    k.add(v, f, mat, at=at, turn=(0, turn, 0), angle=70)


def tire(k, at, turn=(0, 0, 0), r=.31, w=.19, mat=None, fine=0, rim=False):
    m = mat or RUBBER
    k.push(at, turn)
    k.lathe([(r * .60, w * .10), (r * .62, 0), (r * .80, -w * .03), (r * .95, w * .04), (r, w * .16), (r, w * .84), (r * .95, w * .96), (r * .80, w * 1.03), (r * .62, w), (r * .60, w * .90)], (0, 0, 0), m, sides=28, fine=fine)
    k.lathe([(r * .60, w * .90), (r * .66, w * .80), (r * .66, w * .20), (r * .60, w * .10)], (0, 0, 0), m.shade(.6), sides=20, fine=fine)
    for i in range(3):
        k.lathe([(r + .0015, w * (.28 + i * .22)), (r + .0015, w * (.28 + i * .22) + .008)], (0, 0, 0), m.shade(.3), sides=24, fine=1)
    if rim:
        k.lathe([(r * .60, w * .92), (r * .55, w * .85), (r * .50, w * .62), (r * .18, w * .72), (0, w * .72)], (0, 0, 0), STEEL, sides=22)
        for i in range(5):
            a = TAU * i / 5
            k.cyl(.011, .012, (math.cos(a) * r * .27, w * .72, math.sin(a) * r * .27), CHROME, sides=6, fine=1)
    k.pop()


@parted("tent", {'': [0, 3], '__lean': [1], '__down': [2]})
def tent(k, n):
    """Dome, tarp lean to, collapsed, burnt."""
    r = k.r
    if n in (0, 3):
        c = FABRIC.of("2a6a8a" if n == 0 else "3a3632")
        c2 = FABRIC.of("d8a04a" if n == 0 else "24211f")
        w, h, d = 1.22, 1.08, 1.0
        many = 8
        for i in range(many):                         # panels between the poles
            a0, a1 = TAU * i / many, TAU * (i + 1) / many
            if n == 3 and i in (1, 2, 5):
                continue
            rows = []
            for j in range(9):
                t = j / 8 * math.pi / 2
                bow = math.cos(t) ** .75
                row = []
                for q in range(5):
                    a = a0 + (a1 - a0) * q / 4
                    pull = 1 - .055 * math.sin(math.pi * q / 4) * math.cos(t)
                    row.append((math.cos(a) * w * bow * pull, h * math.sin(t) ** .9 if t else 0, math.sin(a) * d * bow * pull))
                rows.append(row)
            v = [p for row in rows for p in row]
            f = [(j * 5 + q, j * 5 + q + 5, j * 5 + q + 6, j * 5 + q + 1) for j in range(8) for q in range(4)]
            cut_ = 4 * 5 if n == 0 else 0
            k.add(v, f[:cut_] if cut_ else f, c if n == 0 or i % 2 else c2, angle=80)
            if cut_:                                  # the fly over the top
                k.add(v, f[cut_:], c2, angle=80)
                k.tube(rows[5], .008, c2.shade(.7), 5, fine=2)
                if i == 1:                            # its door, a net and a zip
                    door = [((x * 1.004), y, z * 1.004) for row in rows[:5] for x, y, z in row]
                    k.add([(x * .86 + rows[0][2][0] * .14, y * .92 + .02, z * 1.0 + .012) for x, y, z in door], f[:16], FABRIC.of("20262a"), angle=80)
            if k.lod < 2:
                k.add([(x * .99, y * .99, z * .99) for x, y, z in v], [g[::-1] for g in f], c.shade(.55), angle=80)
        for i in range(0, many // 2):
            a = TAU * i / many
            pts = [(math.cos(a) * w * (abs(math.cos(t)) ** .75) * (1 if math.cos(t) >= 0 else -1), h * 1.01 * abs(math.sin(t)) ** .9, math.sin(a) * d * (abs(math.cos(t)) ** .75) * (1 if math.cos(t) >= 0 else -1)) for t in [math.pi * j / 14 for j in range(15)]]
            k.tube(pts, .0065, STEEL if n == 0 else RUST, 6, fine=2)
        if n == 0:                                    # the way in, half unzipped, and its lines
            k.push((0, 0, 0), (0, 22, 0))
            k.sheet(.62, .30, lambda u, v: .03 + .03 * math.sin(u * 6 + v * 3), (0, 0, d * .98), c.shade(.8), nx=10, nz=6)
            k.pop()
            for x, z in ((-1, 1), (1, 1), (1, -1), (-1, -1)):
                rod(k, (x * .72, .55, z * .60), (x * 1.18, .01, z * 1.05), .0025, PAPER, 4, fine=1)
                rod(k, (x * 1.18, .06, z * 1.05), (x * 1.20, -.02, z * 1.07), .004, STEEL, 5, fine=2)
            lay(k, .9, .5, .05, FABRIC.of("6a5a4a"), (.25, 0, 1.25), 12)
        else:
            for i in range(7):
                a = r.uniform(0, TAU)
                lay(k, .5, .35, .05, CHAR if i % 2 else FABRIC.of("2a2624"), (math.cos(a) * .7, .0, math.sin(a) * .6), r.uniform(0, 180), nx=8, nz=6, fine=0 if i < 4 else 2)
    elif n == 1:
        c = BAG.of("2456a0")
        for x in (-1.0, 1.0):
            rod(k, (x, 0, .62), (x * .98, 1.35, .60), .022, RAW, 8)
        rod(k, (-1.12, 1.35, .60), (1.12, 1.33, .60), .020, RAW, 8)
        k.push((0, .68, -.08), (-44, 0, 0))
        k.sheet(2.5, 1.95, lambda u, v: .05 * math.sin(u * 7) * (1 - v * v) + .06 * (u * u) * v - .05 * (1 - u * u) * (1 - v * v), (0, 0, 0), c, nx=18, nz=12)
        k.pop()
        for x in (-1.2, -.4, .5, 1.2):
            k.box((.19, .09, .10), (x, .045, -.76), Mat("concrete", "8a4a38"), (0, r.uniform(-20, 20), 0), bevel=.006)
        lay(k, 1.8, .8, .10, FABRIC.of("5a4a5a"), (0, .02, .1), 4)
        k.soft((.42, .13, .28), (-.72, .08, .08), FABRIC.of("c8c0b0"), (0, 10, 0), .4, .45)
        k.box((.42, .30, .32), (.90, .15, .35), CARD, (0, -14, 0), bevel=.004)
    else:
        c, c2 = FABRIC.of("3a7a4a"), FABRIC.of("c8c4b4")
        lay(k, 2.0, 1.7, .26, c, (0, 0, 0), 14, 1.2, 20, 18)
        lay(k, 1.1, .8, .34, c2, (.2, .03, -.1), -30, 1.2, 12, 10)
        for a, b in (((-.9, .02, -.5), (.75, .30, .4)), ((-.6, .03, .7), (.5, .34, -.55))):
            m = [(a[i] + b[i]) / 2 for i in range(3)]
            k.tube([a, (m[0], m[1] + .22, m[2]), b, (b[0] + .25, .02, b[2] + .1)], .0065, STEEL, 6)


@parted("sleeping_bag", {'': [0], '__rolled': [1]})
def sleeping_bag(k, n):
    c, inn = FABRIC.of(["3a4a6a", "6a3a2a"][n]), FABRIC.of(["b87a3a", "8a8a80"][n])
    if n == 0:
        k.soft((.72, .13, 1.85), (0, .065, 0), c, puff=.35, round_=.35, rough=.012, n=14)
        for i in range(7):
            k.box((.70, .004, .010), (0, .131 - abs(i - 3) * .002, -.72 + i * .24), c.shade(.6), bevel=0, fine=2)
        k.push((.12, .135, .62), (0, 14, 0))
        k.sheet(.66, .60, lambda u, v: .012 + .03 * (1 + u) * .5 + .012 * math.sin(v * 6), (0, 0, 0), inn, nx=10, nz=10)
        k.pop()
        k.soft((.46, .13, .30), (0, .07, .98), FABRIC.of("c8c0b0"), (0, 6, 0), .45, .45)
    else:
        k.push((0, .15, 0), (0, 0, 90))
        k.lathe([(0, -.30), (.11, -.30), (.145, -.27), (.15, 0), (.145, .27), (.11, .30), (0, .30)], (0, 0, 0), c, sides=20)
        for s in (-1, 1):
            for q in range(4):
                k.lathe([(.035 + q * .025, s * .3005), (.041 + q * .025, s * .3005)][::s], (0, 0, 0), inn, sides=20, fine=2)
            k.lathe([(.152, s * .16 - .015), (.153, s * .16 + .015)], (0, 0, 0), FABRIC.of("1a1a1b"), sides=20)
        k.pop()


@parted("mattress", {'': [1, 2], '__leaning': [0], '__folded': [3]})
def mattress(k, n):
    """Leaning, flat, stained, folded."""
    c = FABRIC.of(["c8bfae", "b8b4a8", "b0a184", "bcb09c"][n])
    def one(l, turn, at):
        k.push(at, turn)
        k.soft((.98, .19, l), (0, 0, 0), c, puff=.06, round_=.12, rough=.008, n=14)
        for s in (-1, 1):
            k.tube([(x * .485, s * .082, z * l * .495) for x, z in ((-1, -1), (1, -1), (1, 1), (-1, 1))], .008, c.shade(.55), 6, close=True, fine=2)
        for i in range(3):
            for j in range(int(l * 3)):
                k.cyl(.011, .003, ((i - 1) * .30, .099, -l / 2 + .2 + j * (l - .4) / max(int(l * 3) - 1, 1)), c.shade(.5), sides=8, bevel=0, fine=1)
        if n in (1, 2):
            for i in range(5):
                q = k.r.uniform(.07, .20)
                k.push((k.r.uniform(-.3, .3), .0985, k.r.uniform(-l * .35, l * .35)))
                k.cyl(q, .0012, (0, i * .0008, 0), FABRIC.of(["8a7448", "6e5a38", "9a8860"][i % 3]), sides=18, bevel=0, fine=2)
                k.pop()
        k.pop()
    if n == 0:
        one(1.88, (-74, 0, 0), (0, .93, -.06))
    elif n == 3:
        one(.95, (0, 0, 0), (0, .095, .02))
        one(.93, (-9, 0, 0), (0, .355, -.0))
        k.push((0, .20, -.47))
        k.soft((.97, .40, .16), (0, .02, 0), c, puff=.4, round_=.5, n=8)
        k.pop()
    else:
        one(1.88, (0, 4, 0), (0, .095, 0))


@parted("tires", {'': [0], '__stack': [1], '__burnt': [2]})
def tires(k, n):
    if n == 0:
        tire(k, (0, 0, 0), (0, 20, 0))
    elif n == 1:
        for i in range(4):
            tire(k, (k.r.uniform(-.03, .03), i * .197, k.r.uniform(-.03, .03)), (0, i * 40, 0), .31 - (i % 2) * .012, rim=i == 1)
        tire(k, (.52, .30, .12), (0, 24, 78))
    else:
        for i, p in enumerate(((0, 0, 0), (.44, 0, .28), (.18, .12, .05))):
            tire(k, p, (0, i * 50, 7 * i), .30, .15, CHAR)
        k.cyl(.80, .004, (.2, .002, .1), Mat("concrete", "26221f"), sides=18, bevel=0)
        for i in range(9):
            a = k.r.uniform(0, TAU)
            k.tube([(.2 + math.cos(a + j * .3) * (.32 + j * .02), .006, .1 + math.sin(a + j * .3) * (.32 + j * .02)) for j in range(6)], .0022, RUST, 4, fine=2)


@parted("shopping_cart", {'': [0, 2], '__tipped': [1]})
def shopping_cart(k, n):
    """Upright, tipped, full of someone's things."""
    if n == 1:
        k.push((0, .29, 0), (0, 15, 90))
        k.push((0, -.55, 0))
    m = CHROME
    y0, y1 = .46, .92
    lo = [(-.20, y0, .34), (.20, y0, .34), (.23, y0 - .03, -.36), (-.23, y0 - .03, -.36)]
    hi = [(-.25, y1 - .06, .46), (.25, y1 - .06, .46), (.29, y1 + .02, -.42), (-.29, y1 + .02, -.42)]
    def at(t, side, s):
        a, b = side, (side + 1) % 4
        p = [lo[a][i] + (lo[b][i] - lo[a][i]) * s for i in range(3)]
        q = [hi[a][i] + (hi[b][i] - hi[a][i]) * s for i in range(3)]
        return tuple(p[i] + (q[i] - p[i]) * t for i in range(3))
    for t in (0, .33, .66, 1):
        k.tube([at(t, s, 0) for s in range(4)], .0065 if t == 1 else .0040, m, 6 if t == 1 else 4, close=True, fine=0 if t in (0, 1) else 2)
    for s in range(4):
        many = 9 if s % 2 == 0 else 14
        for i in range(many + 1):
            rod(k, at(0, s, i / many), at(1, s, i / many), .0024, m, 4, fine=1 if i % 3 else 2)
    for i in range(9):
        x = -.20 + i * .05
        rod(k, (x, y0, .34), (x * 1.12, y0 - .03, -.36), .0024, m, 4, fine=1 if i % 2 else 2)
    for s in (-1, 1):                                 # frame and wheels
        k.tube([(s * .24, .97, -.52), (s * .235, .86, -.44), (s * .225, .40, -.36), (s * .23, .16, -.34), (s * .19, .15, .42)], .0115, m, 8)
        rod(k, (s * .20, y0 - .01, .33), (s * .19, .15, .30), .009, m, 6)
        for z in (-.34, .40):
            k.box((.030, .075, .045), (s * .205, .115, z), STEEL, bevel=.004, fine=2)
            k.cyl(.052, .026, (s * .205, .054, z), RUBBER, (0, 0, 90), sides=16, bevel=.005)
    rod(k, (-.26, .97, -.53), (.26, .97, -.53), .017, PLASTIC.of("b82a20"), 12)
    k.box((.20, .035, .004), (0, .97, -.549), WHITE, bevel=0, fine=2)
    k.text("CORNER STOP", .017, (0, .97, -.5515), PAINT.of("1a5a3a"), (0, 180, 0), font=HEAVY, depth=0, fine=1)
    k.sheet(.38, .60, lambda u, v: 0, (0, .19, .02), m, nx=2, nz=2)
    if n == 1:
        k.pop()
        k.pop()
    if n == 2:
        k.soft((.42, .34, .40), (.02, .66, .12), BAG, (0, 10, 6), .4, .45, rough=.02)
        k.soft((.36, .34, .34), (-.03, .68, -.20), BAG.of("d8d8d4"), (0, 30, 0), .4, .45, rough=.02)
        k.soft((.40, .22, .50), (.0, .93, -.02), FABRIC.of("5a3a3a"), (4, 24, 5), .4, .45, rough=.02)
        k.push((0, .23, .0), (90, 0, 0))
        k.lathe([(0, -.26), (.10, -.26), (.12, -.22), (.12, .22), (.10, .26), (0, .26)], (0, 0, -.09), FABRIC.of("3a4a6a"), sides=16)
        k.pop()
        k.soft((.28, .40, .22), (-.38, .62, 0), BAG.of("1e3a5a"), (0, 0, 4), .4, .45, rough=.02)
        k.tube([(-.34, .86, .05), (-.30, .93, .02), (-.27, .90, 0)], .006, FABRIC.of("c8b890"), 5, fine=2)
        k.pane(.30, .22, (0, .70, .455), "sticker_1", (-6, 0, 0))


@parted("cardboard", {'': [0, 1], '__home': [2]})
def cardboard(k, n):
    """Flat stack, soggy, someone's shelter."""
    r = k.r
    if n < 2:
        many = 9 if n == 0 else 5
        for i in range(many):
            w, d = r.uniform(.7, 1.05), r.uniform(.5, .8)
            c = CARD.shade(r.uniform(.75, 1.05) * (1 if n == 0 else .62))
            if n == 0:
                k.box((w, .007, d), (r.uniform(-.05, .05), .005 + i * .010, r.uniform(-.05, .05)), c, (0, r.uniform(-9, 9), 0), bevel=0, fine=0 if i in (0, 4, 8) else 2)
            else:
                lay(k, w, d, .05 + i * .015, c, (r.uniform(-.2, .2), i * .008, r.uniform(-.15, .15)), r.uniform(-40, 40), .7, 10, 8)
        if n == 0:
            for x in (-.22, .22):
                k.box((.012, .102, .86), (x, .05, 0), PLASTIC.of("e8e8e0"), bevel=0, fine=2)
        return
    c = CARD
    k.box((1.9, .010, .95), (0, .006, 0), c.shade(.8), bevel=0)
    k.box((1.9, .95, .010), (0, .48, -.46), c, (-4, 0, 0), bevel=0)
    k.box((.010, .90, .92), (-.94, .45, 0), c.shade(.92), (0, 0, -3), bevel=0)
    k.box((1.15, .010, .98), (-.38, .945, .0), c.shade(1.05), (4, 0, 2), bevel=0)
    k.box((.55, .60, .010), (.66, .30, .42), c.shade(.85), (0, 28, 0), bevel=0)
    k.text("FRAGILE", .11, (.25, .55, -.449), PAINT.of("a82a20"), (-4, 0, 0), font=HEAVY, depth=0, fine=2)
    k.text("THIS SIDE UP", .05, (-.45, .72, -.437), PAINT.of("2a2a2a"), (-4, 0, 180), font=HEAVY, depth=0, fine=2)
    lay(k, 1.6, .7, .13, FABRIC.of("4a5a4a"), (-.05, .012, 0), 3)
    k.soft((.40, .12, .27), (-.68, .08, 0), FABRIC.of("b8b0a0"), (0, 80, 0), .4, .45)
    k.cyl(.035, .10, (.80, .06, .15), PAPER, sides=14, r2=.042, fine=2)


@prop("rubble", 3)
def rubble(k, n):
    """Bricks, broken concrete with its steel, drywall."""
    r = k.r
    if n == 0:
        lay(k, 1.15, 1.1, .26, Mat("concrete", "8a5a48"), wild=.35, round_=.8)
        for i in range(46):
            a, q = r.uniform(0, TAU), r.random() ** .8 * .62
            y = max(.40 * (1 - q / .62), 0)
            k.box((.20 if i % 4 else .11, .062, .095), (math.cos(a) * q, .035 + y * r.uniform(.5, 1), math.sin(a) * q), Mat("concrete", r.choice(["9a4a34", "8a4030", "a85a40", "7a3a2c"])), (r.uniform(-35, 35), r.uniform(0, 180), r.uniform(-30, 30)), bevel=.006, fine=(0, 0, 2, 0, 1)[i % 5])
    elif n == 1:
        for i in range(11):
            a, q = r.uniform(0, TAU), (i / 11) * .7
            s = r.uniform(.22, .46)
            o = [(math.cos(TAU * j / 7) * s * r.uniform(.35, .62), math.sin(TAU * j / 7) * s * r.uniform(.35, .62)) for j in range(7)]
            k.push((math.cos(a) * q, .06 + max(.30 - q * .45, 0), math.sin(a) * q), (r.uniform(-40, 40) - 90, r.uniform(0, 360), 0))
            k.cut(o, r.uniform(.08, .14), (0, 0, 0), CONCRETE.shade(r.uniform(.8, 1.05)), bevel=.012, fine=0 if i < 8 else 2)
            if i % 2 == 0:
                for j in range(2):
                    k.tube([(j * .07 - .03, -.05, 0), (j * .09, s * .7, .01), (j * .16, s * 1.05, .06 + j * .05)], .0065, RUST, 6, fine=0 if j == 0 else 2)
            k.pop()
        lay(k, 1.6, 1.5, .10, CONCRETE.shade(.8), nx=14, nz=14, round_=.75)
    else:
        for i in range(10):
            w, d = r.uniform(.3, .85), r.uniform(.25, .5)
            k.push((r.uniform(-.3, .3), .03 + i * .032, r.uniform(-.25, .25)), (r.uniform(-14, 14), r.uniform(0, 180), r.uniform(-14, 14)))
            k.box((w, .013, d), (0, 0, 0), PAPER.shade(.95) if i % 2 else PAPER.shade(.8), bevel=0, fine=0 if i % 3 else 2)
            k.box((w * .99, .009, d * .99), (.01, 0, .004), Mat("concrete", "e8e6e0"), bevel=0, fine=2)
            k.pop()
        for i in range(3):
            k.box((1.2 - i * .2, .038, .088), (.05, .32 + i * .03, -.1 + i * .13), RAW, (r.uniform(-8, 8), r.uniform(-40, 40), r.uniform(-9, 9)), bevel=.003)


@parted("scrap", {'': [0], '__washer': [1], '__bike': [2], '__radiator': [3]})
def scrap(k, n):
    """Pipes and sheet, a dead washing machine, a bicycle frame, a radiator."""
    r = k.r
    if n == 0:
        for i in range(13):
            l = r.uniform(.6, 1.5)
            a = r.uniform(-35, 35)
            k.push((r.uniform(-.15, .15), .03 + (i // 4) * .05, r.uniform(-.25, .25)), (0, a, r.uniform(-7, 7)))
            rod(k, (-l / 2, 0, 0), (l / 2, 0, 0), r.uniform(.013, .032), r.choice([RUST, ZINC, STEEL, Mat("chrome", "a8683a")]), 10, fine=0 if i % 3 else 2)
            k.pop()
        for i in range(3):
            k.push((r.uniform(-.2, .2), .20 + i * .06, r.uniform(-.1, .1)), (r.uniform(-14, 14), r.uniform(0, 90), r.uniform(-14, 14)))
            k.sheet(.9, .55, lambda u, v: .012 * math.sin(u * 22), (0, 0, 0), ZINC if i % 2 else RUST, nx=26, nz=2)
            k.pop()
    elif n == 1:
        k.push((0, 0, 0), (0, 14, 6))
        k.box((.60, .84, .60), (0, .43, 0), WHITE.shade(.85), bevel=.012)
        k.cyl(.19, .02, (0, .42, .305), CHROME, (90, 0, 0), sides=28, bevel=.004)
        k.cyl(.155, .024, (0, .42, .306), BLACKISH, (90, 0, 0), sides=26, bevel=0)
        k.box((.56, .10, .006), (0, .77, .302), WHITE.shade(.6), bevel=.002)
        for i in range(3):
            k.cyl(.018, .02, (.08 + i * .075, .77, .312), CHROME, (90, 0, 0), sides=14, bevel=.003, fine=2)
        for i in range(8):
            k.box((r.uniform(.03, .12), r.uniform(.01, .05), .002), (r.uniform(-.25, .25), r.uniform(.03, .18), .3010), RUST, bevel=0, fine=2)
        k.pop()
        k.tube([(.1, .3, -.31), (.25, .12, -.42), (.50, .015, -.35), (.62, .015, .05)], .013, RUBBER.of("7a7a7a"), 8)
    elif n == 2:
        k.push((0, .05, 0), (-84, 0, 0))
        p = PAINT.of("2a7a5a")
        bb, seat, head, headlo, rear = (0, .0, 0), (-.13, .46, 0), (.38, .50, 0), (.41, .38, 0), (-.42, .04, 0)
        for a, b, q in ((bb, seat, .016), (seat, head, .015), (bb, headlo, .018), (head, headlo, .020)):
            rod(k, a, b, q, p, 10)
        for s in (-1, 1):
            rod(k, (bb[0], bb[1], s * .02), (rear[0], rear[1], s * .055), .009, p, 8)
            rod(k, (seat[0], seat[1] - .04, s * .015), (rear[0], rear[1], s * .055), .008, p, 8)
            k.tube([(.42, .36, s * .02), (.46, .22, s * .05), (.54, .03, s * .055)], .010, p, 8)
        rod(k, seat, (-.165, .60, 0), .012, CHROME, 8)
        k.soft((.25, .05, .14), (-.17, .62, 0), LEATHER.of("1a1a1a"), puff=.3, round_=.45, n=6)
        k.tube([(.44, .62, -.28), (.40, .64, -.12), (.36, .60, 0), (.40, .64, .12), (.44, .62, .28)], .011, CHROME, 8)
        k.cyl(.085, .006, bb, CHROME, (90, 0, 0), sides=24, bevel=0)
        for s in (-1, 1):
            rod(k, (0, 0, s * .05), (s * .12, s * -.11, s * .06), .008, CHROME, 6)
        k.tube([(-.42 + math.cos(a) * .32 * (1 + .09 * math.sin(a * 2)), .04 + math.sin(a) * .32, .03 * math.sin(a * 3)) for a in [TAU * i / 28 for i in range(28)]], .009, STEEL, 6, close=True)
        for i in range(14):
            a = TAU * i / 14
            rod(k, (-.42, .04, 0), (-.42 + math.cos(a) * .31, .04 + math.sin(a) * .31, 0), .0012, STEEL, 3, fine=1)
        k.pop()
    else:
        for i in range(9):
            x = (i - 4) * .075
            k.box((.062, .58, .13), (x, .33, 0), PAINT.of("b8b4a4"), bevel=.018)
            k.box((.020, .46, .134), (x, .33, 0), PAINT.of("8a8678"), bevel=.004, fine=2)
        for y in (.09, .57):
            rod(k, (-.36, y, 0), (.36, y, 0), .024, RUST, 10)
        for s in (-1, 1):
            k.box((.05, .07, .15), (s * .30, .035, 0), CAST, bevel=.006)


BLACKISH = Mat("chrome", "101214")


@parted("burnt_car", {'': [0], '__van': [1]})
def burnt_car(k, n):
    """A sedan and a van, down on their rims. As long as the real thing: z is along the car."""
    r = k.r
    van = n == 1
    m = RUST.shade(.75)
    w = .86 if not van else .95
    pts = [(-2.15, .30), (-2.20, .55), (-2.10, .86), (-1.15, .96), (1.35, .96), (2.10, .90), (2.20, .60), (2.15, .30)] if not van else [(-2.35, .30), (-2.40, .60), (-2.30, 1.0), (-1.65, 1.12), (2.35, 1.12), (2.40, .30)]
    def arches(o):
        out = []
        for cx in ((1.38, -1.32) if not van else (1.45, -1.55)):
            out.append(cx)
        lo = []
        for cx in out:
            lo += [(cx + math.cos(math.radians(a)) * .37, .30 + math.sin(math.radians(a)) * .34) for a in range(0, 181, 20)]
        return o + lo
    o = arches(pts)
    for s in (-1, 1):                                 # sides
        k.push((s * w, 0, 0), (0, -90, 0))
        k.cut(o[::-1], .035, (0, 0, 0), m if s > 0 else CHAR, bevel=.006)
        for x in ((-.25, .95) if not van else (-1.15,)):
            k.box((.010, .60, .040), (x, .62, 0), CHAR, bevel=0, fine=2)
        k.pop()
    k.box((w * 2, .05, 3.9 if not van else 4.4), (0, .30, 0), CHAR, bevel=.01)
    k.push((0, 0, 0))
    hood_z0, hood_z1 = (-2.10, -1.15) if not van else (-2.30, -1.65)
    k.push((0, .90 if not van else 1.06, (hood_z0 + hood_z1) / 2), (-6 if not van else -10, 0, 0))
    k.sheet(w * 1.94, hood_z1 - hood_z0, lambda u, v: .05 * (1 - u * u) + .03 * math.sin(u * 5 + v * 3), (0, 0, 0), m, nx=10, nz=6)
    k.pop()
    if not van:
        k.push((0, .93, 1.72), (3, 0, 0))
        k.sheet(w * 1.94, .78, lambda u, v: .04 * (1 - u * u) + .025 * math.sin(u * 7 - v * 3), (0, 0, 0), CHAR, nx=10, nz=5)
        k.pop()
    k.box((w * 1.9, .34, .06), (0, .58, -2.12 if not van else -2.33), CHAR, bevel=.02)
    k.box((w * 1.9, .40, .06), (0, .62, 2.12 if not van else 2.35), m, bevel=.02)
    for s in (-1, 1):
        k.cyl(.085, .02, (s * .60, .66, (-2.16 if not van else -2.37)), BLACKISH, (90, 0, 0), sides=16, fine=2)
        k.box((.16, .10, .02), (s * .66, .72, (2.16 if not van else 2.39)), BLACKISH, bevel=.004, fine=2)
    top, a0, a1, b0, b1 = (1.38, -.62, .72, -1.15, 1.35) if not van else (2.02, -1.15, 2.28, -1.65, 2.35)
    y0 = .96 if not van else 1.12
    for s in (-1, 1):
        rod(k, (s * w * .97, y0, b0), (s * w * .80, top, a0), .030, m, 6)
        rod(k, (s * w * .97, y0, b1), (s * w * .80, top, a1), .034, CHAR, 6)
        rod(k, (s * w * .97, y0, .12 if not van else -.62), (s * w * .80, top, .10 if not van else -.62), .030, CHAR, 6)
    k.push((0, top, (a0 + a1) / 2))
    k.sheet(w * 1.66, a1 - a0 + .06, lambda u, v: .05 * (1 - u * u) - .07 * max(1 - (u * u + v * v) * 1.6, 0) + .015 * math.sin(u * 6 + v * 5), (0, 0, 0), m, nx=12, nz=12)
    k.pop()
    if van:
        for s in (-1, 1):
            k.push((s * w * .885, (y0 + top) / 2, .83), (0, 0, s * 9.5))
            k.box((.03, top - y0 + .02, 2.95), (0, 0, 0), m if s > 0 else CHAR, bevel=.004)
            k.pop()
    for s in (-1, 1):                                 # seat frames, springs showing
        k.push((s * .38, .33, -.25 if not van else -.95))
        for q in (-.2, .2):
            k.tube([(q, .16, -.24), (q, .18, .20), (q, .40, .30), (q, .74, .40)], .013, RUST, 6)
        for i in range(5):
            k.tube([(-.2 + .4 * j / 8, .28 + i * .10 + .012 * math.sin(j * 3), .25 + i * .035) for j in range(9)], .004, STEEL.shade(.5), 4, fine=2)
            k.tube([(-.2 + .4 * j / 8, .175 + .012 * math.sin(j * 3), -.2 + i * .09) for j in range(9)], .004, STEEL.shade(.5), 4, fine=2)
        k.pop()
    k.tube([(-.38 + math.cos(a) * .18, .98 + math.sin(a) * .17, (-.78 if not van else -1.45) - math.sin(a) * .06) for a in [TAU * i / 18 for i in range(18)]], .010, CHAR, 6, close=True)
    k.box((w * 1.8, .16, .30), (0, .86, -.98 if not van else -1.62), CHAR, bevel=.03)
    for z in ((1.38, -1.32) if not van else (1.45, -1.55)):
        for s in (-1, 1):
            k.push((s * (w - .10), .20, z), (0, 0, 90))
            k.lathe([(.0, -.02), (.06, -.02), (.10, -.06), (.185, -.07), (.20, -.09), (.20, .09), (.185, .07), (.06, .05), (0, .05)], (0, 0, 0), RUST, sides=20)
            k.pop()
    k.pop()
    for i in range(16):
        a = r.uniform(0, TAU)
        k.box((r.uniform(.02, .10), .008, r.uniform(.02, .08)), (math.cos(a) * r.uniform(.9, 1.25), .006, math.sin(a) * r.uniform(1.6, 2.5)), CHAR if i % 3 else GLASS, (0, r.uniform(0, 180), 0), bevel=0, fine=2)


@parted("car_part", {'__bumper': [0], '__wheel': [1], '__hubcap': [2], '__hood': [3], '__muffler': [4], '__battery': [5]})
def car_part(k, n):
    """Bumper, wheel, hubcap, hood, muffler, battery."""
    if n == 0:
        k.loft([[(x, .02 + (.0 if j in (0, 3) else .20), z + (.0 if j < 2 else .06)) for j in range(4)][::-1] for x, z in ((-.86, -.28), (-.80, -.05), (-.55, .02), (0, .05), (.55, .02), (.80, -.05), (.86, -.28))], CHROME)
        k.box((.32, .13, .006), (0, .13, .115), Mat("plate", "e0e0dc"), bevel=0)
        k.text("7KW 204", .07, (0, .13, .119), PAINT.of("1c3a6a"), font=HEAVY, depth=0, fine=2)
        for s in (-1, 1):
            k.box((.05, .07, .16), (s * .45, .10, -.08), RUST, (0, s * 8, 0), bevel=.004)
    elif n == 1:
        tire(k, (0, 0, 0), rim=True)
    elif n == 2:
        k.lathe([(0, .042), (.045, .042), (.060, .030), (.120, .034), (.175, .020), (.185, .004), (.180, 0)], (0, 0, 0), CHROME, sides=32)
        for i in range(12):
            a = TAU * i / 12
            k.push((math.cos(a) * .118, .031, math.sin(a) * .118), (0, -math.degrees(a), -6))
            k.box((.075, .006, .016), (0, 0, 0), BLACKISH, bevel=.001, fine=2)
            k.pop()
    elif n == 3:
        k.push((0, .02, 0), (0, 12, 4))
        k.sheet(1.36, 1.10, lambda u, v: .03 + .07 * (1 - u * u) + .02 * max(0, 1 - abs(abs(u) - .45) * 8) + .05 * max(0, 1 - ((u - .3) ** 2 + (v + .2) ** 2) * 8) * -1, (0, 0, 0), PAINT.of("7a2a22"), nx=24, nz=10)
        k.pop()
    elif n == 4:
        k.push((0, .085, 0), (0, 0, 90))
        k.lathe([(.022, -.30), (.022, -.255), (.080, -.245), (.088, -.23), (.088, .23), (.080, .245), (.022, .255), (.022, .30)], (0, 0, 0), RUST, sides=20, squash=(1, 1.35))
        k.pop()
        k.tube([(.30, .085, 0), (.55, .10, .02), (.75, .05, .12), (1.0, .03, .14)], .022, RUST, 10)
    else:
        k.box((.24, .17, .17), (0, .085, 0), PLASTIC.of("1a1b1d"), bevel=.006)
        k.box((.245, .022, .175), (0, .175, 0), PLASTIC.of("b82a20"), bevel=.004)
        for s in (-1, 1):
            k.cyl(.010, .022, (s * .085, .195, .045), Mat("chrome", "9a9a98"), sides=12, bevel=.002)
        k.box((.16, .09, .001), (0, .09, .0855), PAINT.of("e8c020"), bevel=0, fine=2)
        k.text("GANNET 12V", .026, (0, .095, .0865), DARK, font=HEAVY, depth=0, fine=1)


@parted("suitcase", {'': [0], '__open': [1]})
def suitcase(k, n):
    c = PLASTIC.of("2a5a6a") if n == 0 else LEATHER.of("7a4a28")
    if n == 0:
        k.box((.44, .62, .26), (0, .37, 0), c, bevel=.03)
        for i in range(7):
            k.box((.020, .56, .264), (-.165 + i * .055, .37, 0), c.shade(1.15), bevel=.004, fine=2)
        for s in (-1, 1):
            rod(k, (s * .10, .66, -.10), (s * .10, .98, -.10), .008, CHROME, 6)
            for z in (-.09, .09):
                k.cyl(.028, .022, (s * .17, .028, z), RUBBER, (0, 0, 90), sides=14, bevel=.004)
        k.box((.24, .026, .032), (0, .985, -.10), PLASTIC, bevel=.008)
    else:
        k.box((.66, .15, .44), (0, .075, 0), c, bevel=.014)
        k.push((0, .15, -.22), (-64, 0, 0))
        k.box((.66, .08, .44), (0, .04, .22), c, bevel=.014)
        k.box((.62, .004, .40), (0, -.001, .22), FABRIC.of("b89a78"), bevel=0, fine=2)
        k.pop()
        for i, q in enumerate(("c8c0b0", "3a5a8a", "a83a34", "4a6a4a", "d8d4c8")):
            lay(k, .36, .28, .11, FABRIC.of(q), (k.r.uniform(-.14, .14), .12, k.r.uniform(-.08, .12)), k.r.uniform(0, 180), nx=9, nz=7, fine=0 if i < 3 else 2)


@parted("memorial", {'': [0], '__bike': [1]})
def memorial(k, n):
    """Candles, flowers and photos on the sidewalk; a ghost bike."""
    r = k.r
    if n == 0:
        k.box((.62, .78, .02), (0, .39, -.24), WOOD.of("d8ccb0"), (-9, 0, 0), bevel=.004)
        k.box((.30, .36, .006), (0, .47, -.232), PAPER, (-9, 0, 0), bevel=0)
        k.soft((.15, .20, .008), (0, .47, -.229), PAINT.of("8a7a70"), (-9, 0, 0), .5, .5, n=6, fine=2)
        k.text("WE MISS YOU", .050, (0, .715, -.273), PAINT.of("3a2a5a"), (-9, 0, 0), font="C:/Windows/Fonts/segoeprb.ttf", depth=0, fine=2)
        for i in range(13):
            x, z = r.uniform(-.55, .55), r.uniform(-.08, .30)
            h = r.uniform(.05, .17)
            c = r.choice(["b82a2a", "e8e0d0", "3a5aa8", "e8d8a8"])
            k.lathe([(0, 0), (.030, 0), (.032, h), (.029, h), (.028, .006)], (x, 0, z), Mat("chrome", c, glass=True), sides=14, fine=0 if i < 9 else 2)
            k.cyl(.0275, h * .6, (x, h * .32, z), Mat("ceramic", "e8e0cc"), sides=12, bevel=0, fine=2)
            if i % 4:
                k.lathe([(0, 0), (.005, .008), (0, .030)], (x, h * .64, z), glow("ffb040", 2.4), sides=6, fine=2)
        for b in range(3):
            k.push((-.42 + b * .42, .03, .12 + b % 2 * .10), (0, r.uniform(-50, 50), 0))
            k.lathe([(.012, -.22), (.05, 0), (.10, .10)], (0, .02, 0), PAPER.of(["d8c8e0", "e8e8e0", "c8e0d0"][b]), (78, 0, 0), 12)
            for i in range(11):
                a = r.uniform(0, TAU)
                q = r.uniform(0, .075)
                k.ball(r.uniform(.018, .026), (math.cos(a) * q, .05 + math.sin(a) * q * .6, .10 + r.uniform(0, .05)), FABRIC.of(["d83a5a", "f0e8e0", "e8b030"][(b + i) % 3]), 8, squash=(1, .8, 1), fine=0 if i < 6 else 2)
            k.pop()
    else:
        w = PAINT.of("f0f0ec")
        for x in (-.52, .52):
            k.tube([(x + math.cos(a) * .325, .345 + math.sin(a) * .325, 0) for a in [TAU * i / 32 for i in range(32)]], .016, w, 8, close=True)
            for i in range(18):
                a = TAU * i / 18
                rod(k, (x, .345, .02 * (-1) ** i), (x + math.cos(a) * .315, .345 + math.sin(a) * .315, 0), .0014, w, 3, fine=1)
            k.cyl(.022, .09, (x, .345, 0), w, (90, 0, 0), sides=12)
        bb, seat, head, lo, rear, fr = (-.06, .30, 0), (-.20, .78, 0), (.34, .82, 0), (.37, .70, 0), (-.52, .345, 0), (.52, .345, 0)
        for a, b, q in ((bb, seat, .016), (seat, head, .015), (bb, lo, .018), (head, lo, .020), (seat, (-.225, .90, 0), .012), (head, (.32, .93, 0), .012)):
            rod(k, a, b, q, w, 10)
        for s in (-1, 1):
            rod(k, (bb[0], bb[1], s * .02), (rear[0], rear[1], s * .05), .008, w, 8)
            rod(k, (seat[0], seat[1] - .05, s * .015), (rear[0], rear[1], s * .05), .008, w, 8)
            k.tube([(.375, .69, s * .02), (.42, .55, s * .05), (fr[0], fr[1], s * .05)], .010, w, 8)
            rod(k, (bb[0], bb[1], s * .05), (bb[0] + s * .13, bb[1] - s * .11, s * .06), .008, w, 6)
        k.tube([(.38, .92, -.29), (.36, .96, -.12), (.32, .93, 0), (.36, .96, .12), (.38, .92, .29)], .012, w, 8)
        k.soft((.26, .055, .15), (-.23, .92, 0), w, puff=.3, round_=.45, n=6)
        k.cyl(.09, .006, bb, w, (90, 0, 0), sides=24, bevel=0)
        for i in range(14):
            a = r.uniform(0, TAU)
            k.ball(.030, (.34 + math.cos(a) * .10, .80 + math.sin(a) * .10, r.uniform(-.05, .05)), FABRIC.of(["d83a5a", "e8b030", "f0e8e0", "7a4aa0"][i % 4]), 8, fine=0 if i < 9 else 2)
            k.ball(.020, (.34 + math.cos(a + .3) * .10, .80 + math.sin(a + .3) * .10, r.uniform(-.05, .05)), LEAF, 6, fine=2)


@prop("payphone", 2)
def payphone(k, n):
    """On its post, with the hood; and gutted."""
    m = IRON if n == 0 else IRON.shade(.8)
    k.box((.30, .02, .30), (0, .01, 0), STEEL, bevel=.003)
    k.box((.11, 1.30, .09), (0, .66, -.05), m, bevel=.006)
    k.box((.66, .04, .42), (0, 2.02, 0), m, bevel=.01)
    for s in (-1, 1):
        k.cut([(-.18, 1.0), (.20, 1.12), (.20, 2.02), (-.18, 2.02)], .018, (s * .32, 0, 0), m, (0, -90, 0), bevel=.003)
        k.cyl(.10, .020, (s * .32, 1.55, .04), STEEL, (0, 0, 90), sides=20, fine=2)
    k.box((.64, 1.0, .02), (0, 1.52, -.18), m, bevel=.003)
    k.box((.58, .15, .02), (0, 1.93, .205), glow("e8f0ff", 1.2) if n == 0 else WHITE.shade(.5), bevel=.002)
    k.text("PHONE", .085, (0, 1.93, .217), PAINT.of("1c3a7a"), font=HEAVY, depth=.001, fine=2)
    k.box((.24, .54, .15), (-.02, 1.45, -.09), STEEL.shade(.7) if n == 0 else BLACKISH, bevel=.008)
    if n == 0:
        for r in range(4):
            for c in range(3):
                k.box((.024, .020, .010), (.0 + c * .031, 1.53 - r * .029, -.012), CHROME, bevel=.003, fine=1)
        k.box((.06, .012, .004), (.03, 1.63, -.012), BLACKISH, bevel=0, fine=2)
        k.box((.075, .055, .012), (.03, 1.25, -.012), CHROME, bevel=.003, fine=2)
        k.box((.012, .06, .03), (-.10, 1.66, .0), CHROME, bevel=.003)
        k.box((.05, .21, .045), (-.105, 1.52, .015), PLASTIC.of("141516"), bevel=.014)
        for y in (1.435, 1.605):
            k.cyl(.029, .030, (-.105, y, .0), PLASTIC.of("141516"), (90, 0, 0), sides=14, bevel=.005)
        k.tube([(-.105, 1.41, .01), (-.12, 1.22, .06), (-.02, 1.10, .07), (.06, 1.17, .02), (.05, 1.22, -.02)], .0065, CHROME, 6)
    else:
        for i in range(4):
            c = ["b82a20", "e8c020", "2a5aa8", "3a8a3a"][i]
            k.tube([(-.05 + i * .03, 1.50, -.04), (-.06 + i * .04, 1.42, .06), (-.05 + i * .03, 1.30 - i * .03, .05 + i * .01)], .0030, PLASTIC.of(c), 5)
        k.tube([(-.10, 1.30, 0), (-.13, 1.10, .06), (-.11, .95, .05)], .0065, CHROME, 6)
        k.box((.20, .34, .003), (.03, 1.50, -.012), BLACKISH, (0, 0, 3), bevel=0)
    k.box((.50, .30, .012), (0, 1.12, -.165), CAST, bevel=0, fine=2)
    stickers(k, [((.18, 1.72, -.168), (0, 0, 0), .16), ((-.22, 1.25, -.168), (0, 0, 0), .14), ((.20, 1.30, -.168), (0, 0, 0), .14)], 2 + n)


@prop("vending_machine", 3)
def vending_machine(k, n):
    """Soda, snacks, smashed."""
    c = [PAINT.of("1a4a8a"), PAINT.of("2a2c30"), PAINT.of("a82a20")][n]
    r = k.r
    k.box((.94, 1.76, .78), (0, .93, -.02), c, bevel=.014)
    k.box((.90, .06, .74), (0, .03, -.02), DARK, bevel=.004)
    if n == 0:
        k.box((.60, 1.28, .012), (-.13, 1.08, .374), glow("dfeaff", 1.1), bevel=.002)
        k.text("BREAKWATER", .10, (-.13, 1.50, .382), PAINT.of("1a4a8a"), font=HEAVY, depth=.001, fine=2, width=.52)
        k.text("COLA", .24, (-.13, 1.10, .382), PAINT.of("b82a20"), font=HEAVY, depth=.001, fine=2)
        k.text("COLD AS THE SOUND", .042, (-.13, .82, .382), PAINT.of("1a4a8a"), font=SANS, depth=0, fine=1)
        for i in range(8):
            k.box((.13, .055, .012), (.335, 1.62 - i * .075, .376), PAINT.of(["b82a20", "1a4a8a", "3a8a3a", "e8a020"][i % 4]), bevel=.003, fine=2)
    else:
        k.box((.62, 1.30, .02), (-.12, 1.09, .360), BLACKISH, bevel=0)
        k.box((.60, .03, .010), (-.12, 1.72, .374), glow("f0f4ff", 1.6), bevel=0)
        for row in range(6):
            y = .50 + row * .205
            k.box((.60, .010, .03), (-.12, y, .372), CHROME, bevel=0)
            for i in range(6):
                if n == 2 and r.random() < .55:
                    continue
                x = -.375 + i * .10
                q = r.choice(["d8a020", "b82a20", "3a8a3a", "e86a20", "6a3a8a", "e8e0d0"])
                if row < 4:
                    k.soft((.082, .135, .02), (x, y + .078, .380), BAG.of(q), puff=.3, round_=.2, n=4, fine=0 if (i + row) % 2 else 2)
                else:
                    k.box((.050, .14, .018), (x, y + .078, .380), PAINT.of(q), bevel=.003, fine=0 if (i + row) % 2 else 2)
                k.box((.016, .008, .001), (x, y, .3882), WHITE, bevel=0, fine=1)
        if n == 1:
            k.box((.62, 1.30, .004), (-.12, 1.09, .398), GLASS, bevel=0)
        else:
            for i in range(14):
                a = r.uniform(0, TAU)
                q = r.uniform(.05, .16)
                x, y = (-.43 if math.cos(a) < 0 else .19), 1.09 + math.sin(a) * .60
                k.cut([(0, 0), (q * (1 if x < -.1 else -1), q * r.uniform(-.4, .4)), (0, q * .8)][::1 if x < -.1 else -1], .004, (x, y, .398), GLASS, fine=0 if i % 2 else 2)
            for i in range(22):
                k.box((r.uniform(.01, .04), .004, r.uniform(.01, .03)), (r.uniform(-.5, .45), .003, r.uniform(.42, .85)), GLASS, (0, r.uniform(0, 180), 0), bevel=0, fine=2)
        k.box((.14, .20, .010), (.335, 1.30, .374), DARK, bevel=.003)
        for i in range(12):
            k.box((.028, .022, .008), (.297 + i % 3 * .038, 1.365 - i // 3 * .032, .380), CHROME, bevel=.003, fine=1)
        k.box((.13, .035, .006), (.335, 1.46, .374), glow("50ff80", .9), bevel=0)
        k.text("MAKE A CHOICE", .012, (.335, 1.46, .3785), DARK, font=SANS, depth=0, fine=1)
    k.box((.13, .14, .012), (.335, .92, .374), CHROME, bevel=.004)
    k.box((.075, .008, .006), (.335, .945, .381), BLACKISH, bevel=0, fine=2)
    k.box((.012, .035, .006), (.335, .895, .381), BLACKISH, bevel=0, fine=2)
    k.box((.58, .19, .02), (-.12, .28, .372), BLACKISH, bevel=.006)
    k.text("PUSH", .035, (-.12, .33, .384), WHITE, font=SANS, depth=0, fine=2)


@prop("sandwich_board", 4)
def sandwich_board(k, n):
    c = [WOOD.of("6a4426"), PAINT.of("1a1a1c"), WOOD.of("9a7444"), PAINT.of("e8e4d8")][n]
    face = [Mat("stone", "1e2422"), Mat("stone", "1e2422"), PAPER.of("e8dcc0"), PAINT.of("e8c020")][n]
    words = [("NET LOFT", "CHOWDER", "TILL IT'S GONE"), ("DRIZZLE", "COFFEE", "INSIDE IT'S DRY"), ("OYSTERS", "$2 EACH", "3 TO 6"), ("PARKING", "$15", "ALL DAY")][n]
    ink = [Mat("paper", "f0ece0"), Mat("paper", "f0ece0"), PAINT.of("8a2a20"), DARK][n]
    font = ["C:/Windows/Fonts/segoeprb.ttf", "C:/Windows/Fonts/segoeprb.ttf", "C:/Windows/Fonts/cambriab.ttf", HEAVY][n]
    for s in (1, -1):
        k.push((0, 0, 0), (0, 0 if s > 0 else 180, 0))
        k.push((0, 0, .26), (-15, 0, 0))
        for x in (-.29, .29):
            k.box((.045, 1.02, .024), (x, .51, 0), c, bevel=.003)
        for y in (.14, .995):
            k.box((.60, .045, .024), (0, y, 0), c, bevel=.003)
        k.box((.55, .84, .010), (0, .565, 0), face, bevel=0)
        for i, (t, h) in enumerate(zip(words, (.085, .13, .052))):
            k.text(t, h, (0, .80 - i * .20, .0062), ink, font=font, depth=0, fine=1 if i == 2 else 2, width=.48)
        if n < 2:
            k.tube([(-.20 + .40 * j / 12, .285 + .012 * math.sin(j * 1.6), .007) for j in range(13)], .003, Mat("paper", ["e8b860", "70c0d8"][n]), 4, fine=1)
        k.pop()
        k.pop()
    for x in (-.30, .30):
        rod(k, (x, .42, -.145), (x, .42, .145), .003, CHROME, 5, fine=2)


@prop("jersey_barrier", 3)
def jersey_barrier(k, n):
    m = CONCRETE if n < 2 else PLASTIC.of("e8601c")
    k.cut([(-.30, 0), (.30, 0), (.30, .08), (.17, .33), (.09, .81), (-.09, .81), (-.17, .33), (-.30, .08)], 2.4, (0, 0, 0), m, (0, 90, 0), bevel=.012)
    if n == 2:
        for x in (-.6, .6):
            k.cyl(.055, .02, (x, .815, 0), PLASTIC.of("1c1d1f"), sides=16, bevel=.004)
        for i in range(5):
            for s in (-1, 1):
                k.box((.10, .30, .02), ((i - 2) * .45, .56, s * .130), m.shade(.85), (s * 9, 0, 0), bevel=.006, fine=2)
    else:
        for x in (-1.205, 1.205):
            k.tube([(x, .62, 0), (x + math.copysign(.05, x), .62, 0), (x + math.copysign(.05, x), .50, 0), (x, .50, 0)], .011, RUST, 6, fine=2)
        for s in (-1, 1):
            k.box((.12, .08, .006), (s * .8, .60, .125), PAINT.of("e8a020"), (-9, 0, 0), bevel=.002, fine=2)
        if n == 1:
            stickers(k, [((-.45, .55, .137), (-9.5, 0, 0), .55), ((.35, .52, .142), (-9.5, 0, 0), .60)], 2)


@parted("bollard", {'': [0, 1, 2]})
def bollard(k, n):
    if n == 0:
        k.lathe([(.075, 0), (.075, .95), (.068, 1.0), (.040, 1.035), (0, 1.045)], (0, 0, 0), PAINT.of("d8a81c"), sides=20)
        for y in (.62, .80):
            k.lathe([(.0765, y), (.0765, y + .07)], (0, 0, 0), PAINT.of("e8e8e0"), sides=20)
    elif n == 1:
        k.lathe([(.17, 0), (.17, .06), (.13, .10), (.115, .62), (.14, .66), (.14, .70), (.09, .76), (0, .78)], (0, 0, 0), CONCRETE, sides=24)
    else:
        k.lathe([(.095, 0), (.095, .02), (.070, .03), (.070, .74)], (0, 0, 0), IRON, sides=20)
        k.cyl(.058, .16, (0, .82, 0), glow("ffe0b0", 2.6), sides=18, bevel=0)
        for i in range(4):
            k.lathe([(.060, .76 + i * .035), (.074, .753 + i * .035), (.074, .763 + i * .035)], (0, 0, 0), IRON, sides=18, fine=0 if i % 3 == 0 else 2)
        k.lathe([(.072, .895), (.078, .91), (.060, .94), (0, .955)], (0, 0, 0), IRON, sides=20)


@parted("bike_rack", {'': [0], '__wave': [1]})
def bike_rack(k, n):
    if n == 0:
        k.tube([(-.38, 0, 0), (-.38, .66, 0), (-.31, .82, 0), (-.16, .88, 0), (.16, .88, 0), (.31, .82, 0), (.38, .66, 0), (.38, 0, 0)], .026, ZINC, 14)
        for s in (-1, 1):
            k.cyl(.075, .010, (s * .38, .005, 0), ZINC, sides=18)
            for i in range(4):
                a = TAU * (i + .5) / 4
                k.bolt((s * .38 + math.cos(a) * .055, .012, math.sin(a) * .055), .009)
    else:
        k.tube([(-1.0 + 2.0 * i / 40, .45 + .38 * math.cos(math.pi * i / 5), 0) if 0 < i < 40 else (-1.0 + 2.0 * i / 40, 0 if i == 0 else 0, 0) for i in range(41)], .028, PAINT.of("2a6a7a"), 12)
        for s in (-1, 1):
            k.cyl(.075, .010, (s * 1.0, .005, 0), STEEL, sides=16)


@parted("portable_toilet", {'': [0], '__tipped': [1]})
def portable_toilet(k, n):
    c = PLASTIC.of(["2a6a9a", "3a7a5a"][n])
    if n == 1:
        k.push((0, .56, .9), (-90, 0, 0))
    w = 1.10
    k.box((w, .14, w), (0, .07, 0), PLASTIC.of("2a2c2e"), bevel=.02)
    for s in (-1, 1):
        k.box((.03, 1.95, 1.04), (s * .52, 1.10, 0), c, bevel=.006)
        for i in range(6):
            k.box((.034, 1.55, .035), (s * .523, 1.02, -.40 + i * .16), c.shade(1.12), bevel=.008, fine=2)
        for i in range(5):
            k.box((.036, .014, .30), (s * .522, 1.90 + i * .028, 0), BLACKISH, bevel=0, fine=2)
    k.box((1.04, 1.95, .03), (0, 1.10, -.52), c, bevel=.006)
    k.box((.15, 1.95, .035), (-.46, 1.10, .52), c, bevel=.006)
    k.box((.15, 1.95, .035), (.46, 1.10, .52), c, bevel=.006)
    k.box((.76, 1.84, .030), (0, 1.07, .53), c.shade(1.25), bevel=.010)
    k.box((.56, .70, .012), (0, .70, .548), c.shade(1.1), bevel=.012, fine=2)
    k.box((.05, .16, .03), (.30, 1.10, .555), PLASTIC, bevel=.006)
    k.box((.10, .045, .006), (.28, 1.27, .548), PAINT.of("3a9a3a"), bevel=.001)
    k.text("OPEN", .022, (.28, 1.27, .5525), WHITE, font=HEAVY, depth=0, fine=1)
    k.text("ROYAL FLUSH", .085, (0, 1.62, .547), WHITE, font=HEAVY, depth=.001, fine=2, width=.62)
    k.loft([[(x * q, y, z * q) for x, z in ((-.56, .56), (.56, .56), (.56, -.56), (-.56, -.56))] for j, (y, q) in enumerate(((2.06, 1.0), (2.12, 1.0), (2.24, .72), (2.27, .55)))], PLASTIC.of("e0e4e4"))
    k.cyl(.05, .30, (-.38, 2.26, -.38), PLASTIC.of("2a2c2e"), sides=12, fine=2)
    if n == 1:
        k.pop()
        k.cyl(.75, .003, (.5, .0015, .5), Mat("chrome", "1a3a5a"), sides=18, bevel=0)


@prop("utility_box", 3)
def utility_box(k, n):
    m = PAINT.of(["5a6a58", "2a7a8a", "5a6a58"][n])
    k.box((1.04, .10, .54), (0, .05, 0), CONCRETE, bevel=.008)
    k.box((.92, 1.20, .42), (0, .70, 0), m, bevel=.012)
    k.box((.96, .05, .48), (0, 1.32, 0), m, bevel=.012)
    if n < 2:
        for s in (-1, 1):
            k.box((.435, 1.10, .016), (s * .226, .69, .214), m, bevel=.005)
            for i in range(6):
                k.box((.26, .010, .010), (s * .226, 1.05 + i * .024, .222), BLACKISH, (35, 0, 0), bevel=0, fine=2)
            for y in (.30, 1.10):
                k.cyl(.012, .09, (s * .452, y, .218), STEEL, sides=8, fine=2)
        k.box((.03, .14, .03), (.035, .72, .232), CHROME, bevel=.006)
    if n == 1:                                        # an artist was paid for this one
        k.push((0, .52, .2225))
        for i, (c, y0) in enumerate((("e8a040", .28), ("d86a3a", .20), ("1a4a5a", .08), ("123440", -.04))):
            k.cut([(-.43, -.36), (.43, -.36)] + [(.43 - .86 * j / 14, y0 + .05 * math.sin(j * .9 + i * 2) + .02 * math.sin(j * 2.3)) for j in range(15)], .001, (0, 0, i * .0012), PAINT.of(c), fine=0)
        k.cyl(.10, .001, (.18, .30, .0003), PAINT.of("f0e0a0"), (90, 0, 0), sides=24, bevel=0)
        from .signs import fish
        k.cut(fish(-.05, .02, .46), .001, (0, 0, .006), PAINT.of("e8e4d8"))
        k.pop()
    elif n == 0:
        k.box((.12, .12, .002), (-.26, .95, .2235), PAINT.of("e8c020"), bevel=0, fine=2)
        k.text("DANGER", .024, (-.26, .97, .2250), DARK, font=HEAVY, depth=0, fine=1)
        k.text("HIGH VOLTAGE", .013, (-.26, .935, .2250), DARK, font=HEAVY, depth=0, fine=1)
        stickers(k, [((.24, .55, .2235), (0, 0, 0), .34), ((-.20, .45, .2235), (0, 0, 0), .24)], 2)
    else:
        k.box((.86, 1.08, .02), (0, .69, .196), BLACKISH, bevel=0)
        for s in (-1, 1):
            k.push((s * .455, .69, .21), (0, s * 112, 0))
            k.box((.435, 1.10, .016), (-s * .22, 0, 0), m, bevel=.005)
            k.pop()
        for r in range(4):
            k.box((.74, .15, .05), (0, .30 + r * .25, .222), STEEL.shade(.6), bevel=.003)
            for i in range(9):
                k.box((.05, .10, .02), (-.30 + i * .075, .30 + r * .25, .255), DARK, bevel=.003, fine=2)
                k.box((.010, .010, .004), (-.30 + i * .075, .33 + r * .25, .267), glow("50ff60" if (i * r) % 4 else "ff5030", 1.5), bevel=0, fine=2)
        for i in range(9):
            x = -.32 + i * .08
            k.tube([(x, .92, .26), (x + .03, .80, .33), (x - .04, .55, .34), (x + .02, .22, .28)], .005, PLASTIC.of(["b82a20", "e8c020", "2a5aa8", "3a8a3a", "e8e8e0"][i % 5]), 5, fine=0 if i % 2 else 2)
