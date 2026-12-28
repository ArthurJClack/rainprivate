"""What grows, falls over or washes up: ferns, bushes, stumps, logs, rocks, driftwood, kelp. y = 0 is the ground."""
import math

from kit import CONCRETE, PAINT, PAPER, PLASTIC, RAW, WOOD, Mat
from .street import prop
from .tools import TAU

BARK = WOOD.of("5a4636")
CUT = RAW.of("c89a62")
MOSS = Mat("knit", "5a7a2a")
SILVER = WOOD.of("a8a090")
ROCK = Mat("concrete", "7c7c78")
GREENS = ("2c5a24", "3a6e2a", "2a4c22", "4c7e30")


def kinds(name, *shapes):
    """Shapes of their own, each with its own box in data/props.json: log, log__sawn and so on."""
    def deco(fn):
        for i, s in enumerate(shapes):
            prop(name + s, 1)(lambda k, n, i=i: fn(k, i))
        return fn
    return deco


def leafy(c):
    return Mat("paint", c, wear=0)


def two(k, v, f, mat, angle=30):
    k.add(v, f, mat, angle=angle)
    k.add(v, [q[::-1] for q in f], mat.shade(.82), angle=angle)


def frond(k, at, turn, l, w, mat, rise=.6, drop=.9, teeth=14, twist=0.0):
    """A fern leaf: an arching rib with teeth down both sides."""
    m = (teeth, max(teeth // 2, 4), 3)[k.lod]
    ca, sa = math.cos(turn), math.sin(turn)
    def rib(t):
        r = l * (t - .22 * t * t)
        y = l * (rise * t * 1.7 - drop * t * t)
        return r, max(y, .015)
    v, f = [], []
    for i in range(m + 1):
        t = i / m
        r, y = rib(t)
        v.append((at[0] + ca * r, at[1] + y, at[2] + sa * r))
    for s in (-1, 1):
        for i in range(m):
            t = (i + .5) / m
            r, y = rib(min(t + .10, 1))
            half = w * math.sin(math.pi * (.12 + .88 * t) ** .8) * (1 if t < .95 else .5)
            j = len(v)
            v.append((at[0] + ca * r - sa * half * s, at[1] + max(y - half * .28, .01), at[2] + sa * r + ca * half * s))
            f.append((i, j, i + 1) if s > 0 else (i + 1, j, i))
    two(k, v, f, mat, 60)


def leaf(k, p, way, l, w, mat, droop=.3):
    """One folded leaf from p, pointing along way (x, y, z of length 1)."""
    dx, dy, dz = way
    h = math.hypot(dx, dz) or 1
    sx, sz = -dz / h, dx / h
    tip = (p[0] + dx * l, p[1] + dy * l - droop * l * .5, p[2] + dz * l)
    mid = (p[0] + dx * l * .5, p[1] + dy * l * .5 + .06 * l, p[2] + dz * l * .5)
    a = (mid[0] + sx * w, mid[1] - .10 * l, mid[2] + sz * w)
    b = (mid[0] - sx * w, mid[1] - .10 * l, mid[2] - sz * w)
    two(k, [p, a, tip, b, mid], [(0, 4, 1), (1, 4, 2), (2, 4, 3), (3, 4, 0)], mat, 60)


def shrub(k, r, high, count, l, w, greens, stems=9, flowers=None, up=.35):
    """Stems out of one spot, leaves over a dome."""
    q = k.r
    for i in range(stems):
        a = TAU * i / stems + q.uniform(-.2, .2)
        e = q.uniform(.45, .85)
        k.tube([(0, 0, 0), (math.cos(a) * r * e * .4, high * .45, math.sin(a) * r * e * .4), (math.cos(a) * r * e, high * q.uniform(.65, .9), math.sin(a) * r * e)], [.014, .010, .004], WOOD.of("4a3828"), 5, fine=0 if i % 3 == 0 else 1)
    n = (count, count // 3, count // 8)[k.lod]
    big = (1, 1.65, 2.6)[k.lod]
    k.ball(1, (0, high * .46, 0), leafy(greens[0]).shade(.38), 10, squash=(r * .54, high * .40, r * .54))      # the dark inside: painted like the leaves, cloth went gray in the rain
    for i in range(n):
        y = 1 - (i + .5) / n * 1.55
        a = i * 2.39996 + q.uniform(-.15, .15)
        s = math.sqrt(max(1 - y * y, 0))
        d = q.uniform(.62, 1.0)
        p = (math.cos(a) * s * r * d, max(high * (.5 + .5 * y * d), .04), math.sin(a) * s * r * d)
        t = a + q.uniform(-.5, .5)
        e = up + q.uniform(-.3, .3)
        leaf(k, p, (math.cos(t) * math.cos(e), math.sin(e), math.sin(t) * math.cos(e)), l * q.uniform(.8, 1.2) * big, w * big, leafy(greens[i % len(greens)]).shade(.70 + .45 * max(y, 0) + q.uniform(-.06, .06)))
    if flowers:
        for i in range(flowers[1]):
            a, y = i * 2.39996, 1 - (i + .5) / flowers[1] * .9
            s = math.sqrt(max(1 - y * y, 0))
            p = (math.cos(a) * s * r * 1.0, high * (.52 + .5 * y), math.sin(a) * s * r * 1.0)
            for j in range((7, 3, 1)[k.lod]):
                b = TAU * j / 7
                k.push(p, (0, 0, 0))
                leaf(k, (math.cos(b) * .02, .03, math.sin(b) * .02), (math.cos(b) * .7, .7, math.sin(b) * .7), .10 * (1, 1.4, 2.4)[k.lod], .046 * (1, 1.4, 2.4)[k.lod], leafy(flowers[0]).shade(1 - .06 * (j % 3)))
                k.pop()


def stone(k, size, at, mat, seed=0, turn=0):
    """A rock: a ball pushed about by a few planes."""
    q = k.r
    cuts = []
    for i in range(9):
        a, b = q.uniform(0, TAU), q.uniform(-.7, 1.2)
        cuts.append((math.cos(a) * math.cos(b), math.sin(b), math.sin(a) * math.cos(b), q.uniform(.62, .92)))
    n, m = ((30, 18), (15, 9), (8, 5))[k.lod]
    rings = []
    for j in range(m + 1):
        b = math.pi * (j / m - .5)
        ring = []
        for i in range(n):
            a = TAU * i / n
            d = [math.cos(a) * math.cos(b), math.sin(b), math.sin(a) * math.cos(b)]
            s = 1.0
            for c in cuts:                                    # a soft smallest of them: worn edges, no stairs
                e = d[0] * c[0] + d[1] * c[1] + d[2] * c[2]
                if e > .05:
                    s += (c[3] / e) ** -14
            s **= -1 / 14
            s *= 1 + .025 * math.sin(a * 5 + j) * math.cos(b * 7)
            ring.append((d[0] * s * size[0] / 2, max(d[1] * s * size[1] * .62 + size[1] * .32, -.02), d[2] * s * size[2] / 2))
        rings.append(ring[::-1])
    k.loft(rings, mat, at, (0, turn, 0), angle=50)


def disc(k, w, d, height, at, mat, turn=(0, 0, 0), n=8, fine=0):
    """A round sheet: the corners of the square pulled in."""
    def f(u, v):
        x, z = u * math.sqrt(1 - v * v / 2), v * math.sqrt(1 - u * u / 2)
        return (x * w / 2, height(x, z), z * d / 2)
    k.sheet(w, d, f, at, mat, turn, nx=n, nz=n, fine=fine, both=False)


def moss(k, w, d, at, turn=(0, 0, 0), high=.02, fine=0):
    disc(k, w, d, lambda u, v: high * max(1 - (u * u + v * v), 0) ** .5 + .005 * math.sin(u * 11 + v * 7) - .008, at, MOSS, turn, fine=fine)


@prop("fern", 3)
def fern(k, n):
    """Sword fern. If it is green and there is shade, it is this."""
    q = k.r
    many = (30, 38, 20)[n]
    l = (.62, .85, .45)[n]
    for i in range(many if k.lod < 2 else many // 2):
        a = i * 2.39996
        t = i / many
        frond(k, (math.cos(a) * .03, .02, math.sin(a) * .03), a, l * q.uniform(.8, 1.1) * (1 - .25 * t), l * .150, leafy(("3a6a24", "44782a", "2f5a20")[i % 3]).shade(.85 + .4 * t), rise=.45 + t * .55, drop=.80 + t * .1, teeth=16)
    for i in range(4):                                        # curled up new ones
        a = i * 1.7
        k.tube([(math.cos(a) * .03, 0, math.sin(a) * .03), (math.cos(a) * .05, l * .28, math.sin(a) * .05), (math.cos(a) * .075, l * .36, math.sin(a) * .075), (math.cos(a) * .095, l * .33, math.sin(a) * .095), (math.cos(a) * .080, l * .30, math.sin(a) * .080)], [.007, .006, .006, .005, .003], leafy("8a9a4a"), 5, fine=1)
    for i in range(5):                                        # last year's
        frond(k, (0, .01, 0), i * 1.3 + .5, l * .9, l * .10, leafy("7a5a30"), rise=.10, drop=.12, teeth=10)


@kinds("bush", "", "__rhododendron", "__blackberry", "__hedge")
def bush(k, n):
    """Salal, rhododendron in flower, blackberry, and one a gardener has been at."""
    if n == 0:
        shrub(k, .70, .75, 520, .135, .056, ("2c5a24", "3a6e2a", "456f2c", "2a4c22"))
    elif n == 1:
        shrub(k, .95, 1.45, 560, .22, .060, ("24481e", "2f5a26", "28502a"), flowers=("d0568a", 26))
    elif n == 2:
        q = k.r
        for i in range(16):                                   # canes that come over the top and root again
            a = TAU * i / 16 + q.uniform(-.15, .15)
            e, h = q.uniform(.75, 1.2), q.uniform(.6, 1.05)
            pts = [(math.cos(a) * e * t, h * 4 * t * (1 - t * .92) * .9, math.sin(a) * e * t) for t in (0, .15, .35, .55, .75, .95)]
            k.tube(pts if k.lod < 2 else pts[::2] + pts[-1:], [.011, .010, .009, .008, .006, .004] if k.lod < 2 else .009, Mat("paint", "6a3038", wear=0), 5, fine=0 if i % 2 else 1)
            for j in range((12, 5, 2)[k.lod]):
                t = (j + 1) / (13, 6, 3)[k.lod]
                p = (math.cos(a) * e * t, h * 4 * t * (1 - t * .92) * .9, math.sin(a) * e * t)
                for s in (-1, 0, 1):
                    b = a + s * 1.1 + (j % 2 - .5) * 1.6
                    leaf(k, p, (math.cos(b) * .95, .15, math.sin(b) * .95), .15 * (1, 1.6, 2.4)[k.lod], .060 * (1, 1.6, 2.4)[k.lod], leafy(GREENS[(i + j) % 4]).shade(.9 + .2 * (s == 0)))
                if j % 3 == 1:
                    for o in range(4):
                        k.ball(.012, (p[0] + math.cos(o * 1.6) * .016, p[1] - .03 - (o % 2) * .012, p[2] + math.sin(o * 1.6) * .016), PLASTIC.of(("1a1020", "a02030")[(i + j) % 5 == 0]), 6, fine=1)
    else:
        shrub(k, .52, .92, 760, .085, .036, ("35602a", "3f6e30"), stems=5, up=.7)
        k.ball(1, (0, -.005, 0), Mat("fabric", "2e2118", wear=0), 14, squash=(.50, .055, .50))       # a mound of bark


@kinds("stump", "", "__nurse")
def stump(k, n):
    """Somebody counted: 212 rings."""
    q = k.r
    r, h = ((.42, .48), (.62, .85))[n]
    m = (26, 16, 10)[k.lod]
    wob = [1 + .07 * math.sin(i * TAU / m * 5 + 1) + q.uniform(-.03, .03) for i in range(m)]
    root = [1 + .28 * max(math.sin(i * TAU / m * 5 + 1), 0) for i in range(m)]
    rows = []
    for y, s, e in ((-.02, 1.22, 1), (.06, 1.12, .8), (.18, 1.03, .35), (h * .6, .97, .1), (h, .94, 0)):
        rows.append([(math.cos(TAU * i / m) * r * s * wob[i] * (1 + (root[i] - 1) * e), y + (.05 * math.sin(i * .9) if n and y == h else 0), math.sin(TAU * i / m) * r * s * wob[i] * (1 + (root[i] - 1) * e)) for i in range(m)][::-1])
    k.loft(rows, BARK, angle=30)
    if n == 0:
        k.cut([(math.cos(TAU * i / m) * r * .90 * wob[i], math.sin(TAU * i / m) * r * .90 * wob[i]) for i in range(m)], .006, (0, h + .003, 0), CUT, (90, 0, 0), bevel=0)
        for j in range(1, 7):
            k.tube([(math.cos(TAU * i / m) * r * .135 * j * wob[i], h + .0062, math.sin(TAU * i / m) * r * .135 * j * wob[i]) for i in range(m)], .0022, WOOD.of("7a5230"), 4, close=True, fine=1)
        k.cut([(0, -.004), (r * .85, -.02), (r * .85, .012)], .002, (0, h + .008, 0), WOOD.of("3a2818"), (90, 40, 0), bevel=0, fine=1)
        moss(k, .34, .22, (-.18, h + .004, .16), high=.03)
    else:                                                     # a nurse stump: things live on it
        k.cut([(math.cos(TAU * i / m) * r * .90 * wob[i], math.sin(TAU * i / m) * r * .90 * wob[i]) for i in range(m)], .02, (0, h - .03, 0), WOOD.of("4a3020"), (90, 0, 0), bevel=0)
        moss(k, .95, .85, (0, h, 0), high=.09)
        for i in range(9):
            frond(k, (.10, h + .05, .05), i * 2.4, .34, .042, leafy("44782a"), rise=.8, drop=.8, teeth=10)
        for i in range(7):                                    # a hemlock seedling
            k.tube([(-.25, h, -.1), (-.25, h + .55, -.1)], [.012, .003], WOOD.of("4a3828"), 5) if i == 0 else None
            for j in range(4):
                a = j * 1.57 + i * .6
                y = h + .10 + i * .06
                leaf(k, (-.25, y, -.1), (math.cos(a), -.05, math.sin(a)), .20 - i * .022, .025, leafy("33602c"))
    for i in range(5):                                        # shelf fungus
        a = .5 + i * .28
        k.lathe([(0, 0), (.055, .004), (.060, .012), (.02, .030), (0, .032)], (math.cos(a) * r * .98, h * (.35 + .1 * (i % 3)), math.sin(a) * r * .98), PAINT.of(("c8a068", "a86a34")[i % 2]), sides=10, fine=1)


@kinds("log", "", "__sawn", "__seat")
def log(k, n):
    """Fallen, sawn, and one with a seat cut into it."""
    q = k.r
    l, r = ((3.6, .30), (1.9, .26), (2.2, .32))[n]
    m = (18, 12, 8)[k.lod]
    seg = (14, 8, 4)[k.lod]
    def at(t, i):
        a = TAU * i / m
        s = r * (1 - .16 * t) * (1 + .045 * math.sin(i * 1.9 + t * 9) + .03 * math.sin(t * 23 + i))
        y = r * .92 + math.sin(a) * s + .04 * math.sin(t * 4)
        if n == 2 and .12 < t < .88:
            y = min(y, r * 1.05)
        return ((t - .5) * l, max(y, -.01), math.cos(a) * s)
    k.loft([[at(j / seg, i) for i in range(m)][::-1] for j in range(seg + 1)], BARK, angle=34)
    for t in (0, 1):
        s = 1 if t else -1
        k.cut([(at(t, i)[2] * .93 * -s, at(t, i)[1] * .96 + .012) for i in range(m)], .012, ((t - .5) * l + s * .004, 0, 0), CUT.shade(.85 if n == 0 else 1), (0, 90 * s, 0), bevel=0)
        for j in range(1, 5):
            k.tube([((t - .5) * l + s * .011, r * .92 + math.sin(TAU * i / m) * r * .18 * j * (1 - .16 * t), math.cos(TAU * i / m) * r * .18 * j * (1 - .16 * t)) for i in range(m)], .002, WOOD.of("7a5230"), 4, close=True, fine=1)
    if n == 0:
        for i, (t, a, ll) in enumerate(((.25, 1.2, .5), (.45, 1.9, .28), (.62, .6, .45), (.80, 2.3, .22))):
            x = (t - .5) * l
            k.tube([(x, r + math.sin(a) * r * .8, math.cos(a) * r * .8), (x + .10, r + math.sin(a) * (r + ll * .6), math.cos(a) * (r + ll * .6)), (x + .16, r + math.sin(a) * (r + ll), math.cos(a) * (r + ll))], [.045, .030, .012], BARK, 7)
        moss(k, 1.5, .42, (-.6, r * 1.88, .02), high=.05)
        moss(k, .8, .36, (.85, r * 1.80, -.03), high=.04)
        for i in range(8):
            frond(k, (-1.2, r * 1.85, .05), i * 2.4, .36, .044, leafy("44782a"), rise=.7, drop=.8, teeth=10)
    if n == 2:
        k.box((l * .755, .012, r * 1.62), (0, r * 1.055, 0), CUT, bevel=.004)
        k.text("R + D", .10, (.45, r * 1.055 + .0065, .05), WOOD.of("4a3020"), (-90, 0, 0), font="C:/Windows/Fonts/arialbd.ttf", depth=0, fine=1, res=1)


@kinds("boulder", "", "__big", "__small")
def boulder(k, n):
    """The glacier left it. The city put a fence round it, then took the fence away."""
    size = ((1.5, 1.05, 1.2), (2.4, 1.9, 2.0), (.8, .5, .65))[n]
    stone(k, size, (0, 0, 0), ROCK.shade((1, .85, 1.1)[n]))
    if n < 2:
        for i in range(3):
            a = 1.1 + i * 2.2
            stone(k, (.34, .24, .28), (math.cos(a) * size[0] * .52, 0, math.sin(a) * size[2] * .52), ROCK.shade(.95), turn=i * 70)


@kinds("river_rocks", "", "__wide")
def river_rocks(k, n):
    """Round, because the river had time."""
    q = k.r
    for i in range((22, 40)[n] if k.lod < 2 else 12):
        a = i * 2.39996
        d = (.55, .85)[n] * math.sqrt((i + .5) / (22, 40)[n])
        s = q.uniform(.10, .26) * (1.2 if i % 7 == 0 else 1)
        k.ball(s / 2, (math.cos(a) * d, s * .22, math.sin(a) * d), Mat("concrete", ("8a8a86", "6a6e70", "9a9284", "54585a", "a09a90")[i % 5]), 10, squash=(1.25, .62, .95), turn=(q.uniform(-12, 12), q.uniform(0, 180), 0), fine=0 if s > .13 else 1)


@kinds("driftwood", "", "__root", "__sticks")
def driftwood(k, n):
    """Silver, smooth, already on fire in somebody's mind."""
    q = k.r
    if n == 0:
        k.tube([(-1.5, .14, 0), (-.7, .17, .06), (.1, .15, .02), (.9, .20, -.10), (1.5, .30, -.05)], [.13, .15, .14, .12, .06], SILVER, 12)
        for p in (((.5, .2, -.05), (.75, .45, .18), (.80, .75, .22)), ((-.4, .2, .05), (-.55, .42, -.20), (-.62, .55, -.42)), ((1.1, .25, -.08), (1.25, .5, -.30), (1.5, .58, -.38))):
            k.tube(list(p), [.055, .035, .010], SILVER.shade(1.05), 7)
    elif n == 1:                                              # a root wad
        k.tube([(-1.1, .20, 0), (-.2, .30, 0), (.35, .42, 0)], [.16, .20, .24], SILVER, 12)
        for i in range(13):
            a = TAU * i / 13 + q.uniform(-.2, .2)
            r1, r2 = q.uniform(.35, .5), q.uniform(.6, .85)
            y = lambda r: max(.42 + math.sin(a) * r, .03)
            k.tube([(.30, .42, 0), (.48, y(r1), math.cos(a) * r1), (.40 + q.uniform(0, .25), y(r2) + q.uniform(-.05, .05), math.cos(a + .2) * r2)], [.10, .055, .010], SILVER.shade(q.uniform(.85, 1.1)), 7, fine=0 if i % 3 else 1)
    else:
        for i in range(17):
            a, l = q.uniform(0, 180), q.uniform(.25, .9)
            k.push((q.uniform(-.45, .45), .04 + i * .009, q.uniform(-.3, .3)), (0, a, q.uniform(-9, 9)))
            b = q.uniform(-.06, .06)
            k.tube([(-l / 2, 0, 0), (0, abs(b) * .4, b), (l / 2, 0, b * .4)], [.012, .028 * q.uniform(.6, 1.2), .008], SILVER.shade(q.uniform(.75, 1.15)), 7, fine=0 if i % 3 else 1)
            k.pop()


@prop("driftwood__log", 3)
def driftwood_log(k, n):
    """What got away from a log boom years ago: bleached, checked, worn round at the ends."""
    q = k.r
    l, r = ((5.4, .27), (6.6, .33), (4.2, .22))[n]
    m = (13, 8, 5)[k.lod]
    pts, rs = [], []
    for i in range(m):
        t = i / (m - 1)
        end = min(t, 1 - t) * l
        fat = r * (1.0 - .28 * t) * (.55 + .45 * min(end / .22, 1.0) ** .5)
        pts.append((-l / 2 + l * t, r * .82 + .05 * math.sin(t * 5 + n), .16 * math.sin(t * 2.6 + n * 2)))
        rs.append(fat * (1 + .05 * math.sin(i * 2.3 + n)))
    c = SILVER.shade((1.0, .86, 1.12)[n])
    k.tube(pts, rs, c, (16, 10, 6)[k.lod])
    for i in range(9):                                        # checks: it dried faster outside than in
        t, a = q.uniform(.1, .8), q.uniform(-.9, .9)
        long = q.uniform(.35, 1.1)
        at = lambda u: (-l / 2 + l * u, r * .82 + .05 * math.sin(u * 5 + n) + math.cos(a) * r * (1 - .28 * u) * .985, .16 * math.sin(u * 2.6 + n * 2) + math.sin(a) * r * (1 - .28 * u) * .985)
        k.tube([at(t), at(min(t + long / l / 2, .95)), at(min(t + long / l, .96))], [.002, .011, .002], c.shade(.35), 5, fine=1)
    for i in range(4):                                        # where the branches were
        t, a = .16 + i * .21, q.uniform(-1.3, 1.3)
        y, z = math.cos(a), math.sin(a)
        b = (-l / 2 + l * t, r * .8 + y * r * .8, .16 * math.sin(t * 2.6 + n * 2) + z * r * .8)
        s = q.uniform(.12, .34)
        k.tube([b, (b[0] + .05, b[1] + y * s, b[2] + z * s)], [.055, .030], c.shade(.92), 8, fine=2)


@kinds("kelp", "", "__heap")
def kelp(k, n):
    """Bull kelp, off its rock and out of its element."""
    q = k.r
    c = Mat("rubber", "5a5a1c")
    for s in range((2, 4)[n]):
        k.push((s * .22 - .3, 0, s * .15 - .2), (0, s * 47, 0))
        pts = [(math.sin(i * .36 + s) * .22 * (1 + i * .036), .022, -.9 + i * .077) for i in range(24)]
        k.tube(pts, [.012 + i * .0007 for i in range(24)], c, 7)
        e = pts[-1]
        k.ball(.058, (e[0], .05, e[2] + .04), c.shade(1.15), 12, squash=(1, .95, 1.2))
        for b in range(8):
            a = -1.1 + b * .31
            v, f = [], []
            m = (12, 7, 4)[k.lod]
            for i in range(m + 1):
                t = i / m
                x, z = e[0] + math.sin(a) * t * .95, e[2] + .08 + math.cos(a) * t * .95
                w = .038 * math.sin(math.pi * (.08 + .92 * t) ** .7) + .004
                y = .016 + b * .003 + .016 * math.sin(i * 1.9 + b)
                v += [(x - math.cos(a) * w, max(y, .006), z + math.sin(a) * w), (x + math.cos(a) * w, max(y + .008, .006), z - math.sin(a) * w)]
                if i:
                    j = i * 2
                    f.append((j - 2, j, j + 1, j - 1))
            two(k, v, f, Mat("rubber", ("6a6420", "50541c")[b % 2]), 70)
        k.pop()


@prop("mushrooms", 2)
def mushrooms(k, n):
    """Chanterelles, and the other kind. Do not eat the other kind."""
    q = k.r
    for i in range((9, 7)[n]):
        a, d = i * 2.4, .035 + .045 * math.sqrt(i)
        s = q.uniform(.7, 1.25)
        k.push((math.cos(a) * d * 1.3, 0, math.sin(a) * d * 1.3), (q.uniform(-10, 10), a * 57, q.uniform(-10, 10)), s)
        if n == 0:
            c = PAINT.of("e09a2a")
            k.lathe([(.010, 0), (.012, .035), (.034, .062), (.042, .068), (.030, .062), (0, .050)], (0, 0, 0), c, sides=12)
        else:
            k.lathe([(.016, 0), (.011, .015), (.010, .070), (0, .072)], (0, 0, 0), PAINT.of("eae4d4"), sides=10)
            k.lathe([(.010, .066), (.046, .066), (.049, .072), (.036, .092), (.015, .101), (0, .103)], (0, 0, 0), PAINT.of("c02a1c"), sides=16)
            for j in range(9):
                b, r = j * 2.4, .010 + .011 * math.sqrt(j)
                k.ball(.0045, (math.cos(b) * r, .102 - r * r * 13, math.sin(b) * r), PAINT.of("f0ece0"), 5, squash=(1, .5, 1), fine=1)
        k.pop()
    moss(k, .46, .42, (0, .008, 0), high=.022)


@kinds("leaf_pile", "", "__big")
def leaf_pile(k, n):
    """Raked on Sunday, for the wind."""
    q = k.r
    r, h = ((.55, .26), (.85, .42))[n]
    cs = ("b8641c", "c88a24", "8a3a18", "a84a1a", "6a4a24")
    disc(k, r * 2.1, r * 2.1, lambda u, v: h * max(1 - (u * u + v * v), 0) ** .8 - .01, (0, 0, 0), Mat("fabric", "6a4018", wear=0), n=10)
    for i in range((520, 140, 34)[k.lod]):
        a, d = i * 2.39996, math.sqrt((i + .5) / (520, 140, 34)[k.lod]) * 1.12
        y = h * max(1 - d * d, 0) ** .8 + .012
        t, e = q.uniform(0, TAU), q.uniform(-.5, .5)
        leaf(k, (math.cos(a) * d * r, y, math.sin(a) * d * r), (math.cos(t) * math.cos(e), math.sin(e) * .6, math.sin(t) * math.cos(e)), .13 * (1, 1.6, 3)[k.lod], .058 * (1, 1.6, 3)[k.lod], leafy(cs[i % 5]).shade(q.uniform(.75, 1.2)), droop=.1)


@kinds("tall_grass", "", "__beach", "__lot")
def tall_grass(k, n):
    """Green, beach grass, and the lot nobody has bought."""
    q = k.r
    cs = (("4a7a2c", "5a8a34", "3a6424"), ("a8a45a", "8a9450", "bcae6a"), ("b09a5a", "9a8a4a", "7a8a3c"))[n]
    many, h, r = ((90, .38, .28), (110, .75, .30), (80, .85, .34))[n]
    for i in range((many, many // 3, many // 7)[k.lod]):
        a, d = i * 2.39996, r * math.sqrt((i % many + .5) / many) * .55
        x, z = math.cos(a) * d, math.sin(a) * d
        hh, out = h * q.uniform(.65, 1.1), q.uniform(.12, .42) * h
        w = (.0055, .012, .026)[k.lod]
        t = a + q.uniform(-.7, .7)
        cx, cz, sx, sz = math.cos(t), math.sin(t), -math.sin(t) * w, math.cos(t) * w
        v = [(x - sx, 0, z - sz), (x + sx, 0, z + sz), (x + cx * out * .3 + sx * .9, hh * .6, z + cz * out * .3 + sz * .9), (x + cx * out * .3 - sx * .9, hh * .6, z + cz * out * .3 - sz * .9), (x + cx * out, hh, z + cz * out)]
        two(k, v, [(0, 1, 2, 3), (3, 2, 4)], leafy(cs[i % 3]).shade(q.uniform(.8, 1.15)), 70)
        if n and i % 7 == 0:
            k.tube([(x, 0, z), (x + cx * out * .2, h * 1.15, z + cz * out * .2)], .003, leafy(cs[2]), 4, fine=1)
            k.lathe([(0, 0), (.011, .03), (.008, .10), (0, .15)], (x + cx * out * .2, h * 1.12, z + cz * out * .2), PAPER.of("a88a54"), sides=6, fine=1)


@prop("ivy", 1)
def ivy(k, n):
    """It holds the wall up now."""
    q = k.r
    for i in range((420, 140, 50)[k.lod]):
        x = q.uniform(-1, 1)
        y = q.uniform(0, 1) ** 1.2 * (1.9 - .7 * abs(x) + .25 * math.sin(x * 9))
        t = q.uniform(-2.4, -.7)
        s = (1, 1.7, 2.8)[k.lod]
        leaf(k, (x * .95, y + .03, .015 + q.uniform(0, .05)), (math.cos(t) * .85, math.sin(t) * .85, .45), .15 * s, .080 * s, leafy(("2a5224", "35642a", "234620", "4a7434")[i % 4]).shade(q.uniform(.8, 1.2)), droop=.1)
    for i in range(7):
        x = -.8 + i * .27
        k.tube([(x * .7, 0, .01), (x * .9 + .05, .6, .012), (x, 1.2, .010), (x * 1.05 - .05, 1.6, .008)], [.011, .008, .005, .002], WOOD.of("5a4430"), 5, fine=1)
