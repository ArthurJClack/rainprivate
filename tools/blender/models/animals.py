"""Animals, in the pieces src/view/strays.gd and src/view/dogs.gd move: a body with its head on, a fore and a hind leg that
hang from the hip at 0, a tail that starts at 0, and whole ones that sit or lie. Skins are strung along a spine and take
their colors from a coat: a function of the place. Built with the front to +z and turned.
"""
import math

from mathutils import Vector, noise

from kit import FABRIC, FLESH, Mat, PLASTIC
from . import model

FUR = Mat("fabric", "ffffff", scale=.35, wear=0)
WET = Mat("vinyl", "ffffff", scale=.5, wear=0)
S, C, R = math.sin, math.cos, math.radians


def beast(name, count=1):
    def deco(fn):
        @model("animals", name, count)
        def made(k, n):
            k.push((0, 0, 0), (0, 180, 0))
            fn(k, n)
            k.pop()
        return fn
    return deco


def smooth(rows, n):
    """Rows of numbers, n of them on a curve through the given ones."""
    out = []
    m = len(rows) - 1
    for i in range(n):
        t = i / (n - 1) * m
        a = min(int(t), m - 1)
        u = t - a
        p = [rows[max(min(a + q, m), 0)] for q in (-1, 0, 1, 2)]
        out.append([.5 * (2 * p[1][e] + (p[2][e] - p[0][e]) * u + (2 * p[0][e] - 5 * p[1][e] + 4 * p[2][e] - p[3][e]) * u * u + (3 * p[1][e] - p[0][e] - 3 * p[2][e] + p[3][e]) * u ** 3) for e in range(len(rows[0]))])
    return out


def dress(k, first, coat):
    """Colors for the faces made since."""
    if coat is None:
        return
    inv = k.m[-1].inverted()
    done = {}

    def tint(v):
        p = tuple(v)
        if p not in done:                              # a soft edge: what is right around it counts too
            q, r = inv @ v, .0035
            got = [coat(q + Vector(o) * r).color for o in ((0, 0, 0), (1, .5, .3), (-1, -.4, .5), (.2, -1, -.6), (-.3, .9, -.9))]
            done[p] = tuple(sum(c[e] for c in got) / 5 for e in range(3))
        return done[p]
    base = coat(inv @ k.v[k.f[first][0][0]]).of() if first < len(k.f) else None
    if base:
        base.tint = tint
    for i in range(first, len(k.f)):
        q = k.f[i]
        k.f[i] = (q[0], q[1], base, *q[3:])


def skin(k, rows, coat, rings=30, sides=20, rough=.0, fur=0, long=.02, flat=.35, fine=0, up=(0, 1, 0), wide=1.0, lift=.3):
    """rows: [x, y, z, half width, half height] from the back to the front. fur = tufts on it, long = m each."""
    if k.skip(fine):
        return
    rings, sides = max(int(rings * (1, .55, .3)[k.lod]), 4), max(int(sides * (1, .6, .35)[k.lod]), 5)
    p = smooth(rows, rings)
    out = []
    for i, q in enumerate(p):
        at = Vector(q[:3])
        d = (Vector(p[min(i + 1, rings - 1)][:3]) - Vector(p[max(i - 1, 0)][:3])).normalized()
        x = Vector(up).cross(d)
        x = x.normalized() if x.length > .05 else Vector((1, 0, 0))
        y = d.cross(x).normalized()
        w, h = max(q[3], .0012) * wide, max(q[4], .0012)
        ring = []
        for j in range(sides):
            a = math.tau * j / sides
            o = x * C(a) * w + y * S(a) * h
            v = at + o
            if rough:
                v += o.normalized() * rough * noise.noise(v * 34)
            ring.append(v)
        out.append((ring, at, d))
    first = len(k.f)
    k.loft([r[0] for r in out], FUR, angle=80)
    dress(k, first, coat)
    if k.lod == 0 and fur:
        v, f = [], []
        for _ in range(fur):                           # tufts, laid back
            i = k.r.randint(1, rings - 2)
            j = k.r.randrange(sides)
            ring, at, d = out[i]
            p0 = ring[j].lerp(ring[(j + 1) % sides], k.r.random()).lerp(out[i + 1][0][j], k.r.random() * .5)
            n = (p0 - at).normalized()
            s = d.cross(n).normalized() * long * flat * k.r.uniform(.6, 1.2)
            b = len(v)
            v += [p0 + s - n * long * .03, p0 - s - n * long * .03, p0 - d * long * k.r.uniform(.7, 1.3) + n * long * lift * k.r.uniform(.3, 1.2) - Vector((0, long * .12, 0))]
            f.append((b, b + 1, b + 2))
        first = len(k.f)
        k.add(v, f, FUR, angle=5)
        dress(k, first, coat)
        by = [k.f[first].__getitem__(2).tint, {}]

        def light(v):                                  # each a little lighter or darker than the next
            c, f_ = by[0](v), by[1].setdefault(tuple(v), k.r.uniform(.70, 1.18))
            return tuple(min(e * f_, 1) for e in c)
        m = k.f[first][2].of()
        m.tint = light
        for i in range(first, len(k.f)):
            k.f[i] = (*k.f[i][:2], m, *k.f[i][3:])
        # They look out, whichever way round they came.
        inv = k.m[-1].inverted()
        for i in range(first, len(k.f)):
            q = k.f[i]
            a, b, c = (inv @ k.v[j] for j in q[0])
            near = min(out, key=lambda r: (r[1] - a).length_squared)[1]
            if (b - a).cross(c - a).dot(a - near) < 0:
                k.f[i] = (q[0][::-1], q[1][::-1], *q[2:])


def plain(c, role=""):
    m = FUR.of(c, role=role)
    return lambda p: m


def ear(k, at, tip, wide, coat, inside="b98a80", deep=.35, thick=.004):
    """A pointed one: a cup with its inside to the front."""
    at, tip = Vector(at), Vector(tip)
    y = tip - at
    x = Vector((1, 0, 0)) - y * (y.x / y.length_squared)
    x.normalize()
    z = x.cross(y).normalized()
    n = (6, 4, 3)[k.lod]
    back, front = [], []
    for j in range(5):
        t = j / 4
        w = wide * (1 - t ** 1.5) * (.92 + .3 * S(t * math.pi))
        ring = [at + y * t + x * w * C(math.pi * i / n) - z * w * deep * 2 * S(math.pi * i / n) for i in range(n + 1)]
        back.append(ring)
        front.append([p + z * thick + (at + y * t - p) * .12 for p in ring])
    for rows, m, turn in ((back, None, 0), (front, FUR.of(inside), 1)):
        v = [p for r in rows for p in r]
        f = []
        for j in range(4):
            for i in range(n):
                q = (j * (n + 1) + i, j * (n + 1) + i + 1, (j + 1) * (n + 1) + i + 1, (j + 1) * (n + 1) + i)
                f.append(q if turn else q[::-1])
        if turn == 0:                                  # seen from both sides
            pass
        first = len(k.f)
        k.add(v, f, m or FUR, angle=80)
        if m is None:
            dress(k, first, coat)


def hang(k, rows, coat, thick=.006, wide=1.0):
    """An ear that hangs: a leaf along points [x, y, z, half width]."""
    skin(k, [[r[0], r[1], r[2], thick if e in (0, len(rows) - 1) else thick * 1.3, r[3] * wide] for e, r in enumerate(rows)], coat, 10, 10, up=(0, 0, 1))


def eyes(k, x, y, z, r, color="2a1a0c", slit=False, out=28, lids=None):
    for s in (-1, 1):
        o = Vector((S(R(out)) * s, .10, C(R(out)))).normalized()
        p = Vector((x * s, y, z))
        k.ball(r, p, PLASTIC.of(color, wear=0), 10)
        q = p + o * r * .62
        k.ball(r * .62, q, PLASTIC.of("050505", wear=0), 8, 1, (.45 if slit else 1, 1.05, 1))
        k.ball(r * .16, p + o * r * 1.02 + Vector((0, r * .40, 0)), PLASTIC.of("ffffff", wear=0), 6, 1)
        if lids:
            skin(k, [[(x - r * 1.5) * s, y + r * .1, z - r * .2, r * .2, r * .2], [x * s, y + r * 1.02, z + r * .25, r * .5, r * .28], [(x + r * 1.4) * s, y + r * .2, z - r * .9, r * .2, r * .2]], plain(lids), 7, 6, fine=1)


def nose(k, y, z, r, color="1a1413"):
    m = WET.of(color)
    k.ball(r, (0, y, z), m, 10, 0, (1.15, .8, .8))
    for s in (-1, 1):
        k.ball(r * .34, (r * .55 * s, y - r * .10, z + r * .62), PLASTIC.of("050404", wear=0), 6, 1)


def whiskers(k, x, y, z, long, n=4, color="d8d8d4"):
    for s in (-1, 1):
        for i in range(n):
            a = R(14 - 13 * i)
            p = Vector((x * s, y - i * long * .035, z))
            k.tube([p, p + Vector((s * long * .5, S(a) * long * .5, -long * .10)), p + Vector((s * long * .95, S(a) * long * .9 - long * .08, -long * .30))], [.0007, .0006, .0003], PLASTIC.of(color, wear=0), 3, 1, least=3)


def paw(k, at, w, long, high, coat, claws="1e1a18", toes=4):
    at = Vector(at)
    skin(k, [[at.x, at.y + high * .62, at.z - long * .42, w * .62, high * .55], [at.x, at.y + high * .56, at.z, w, high * .56], [at.x, at.y + high * .48, at.z + long * .34, w * .92, high * .46]], coat, 8, 12)
    for i in range(toes):
        x = at.x + w * 1.5 * (i - (toes - 1) / 2) / toes
        z = at.z + long * .46 - abs(i - (toes - 1) / 2) * long * .09
        first = len(k.f)
        k.ball(w * .34, (x, at.y + high * .40, z), FUR, 8, 1, (1, 1.05, 1.5))
        dress(k, first, coat)
        if claws:
            k.tube([(x, at.y + high * .42, z + w * .42), (x, at.y + high * .30, z + w * .72), (x, at.y + high * .08, z + w * .86)], [w * .09, w * .075, w * .02], PLASTIC.of(claws, wear=0), 5, 1)


def leg(k, rows, coat, foot, fur=0, long=.015, claws="1e1a18", toes=4, hoof=None):
    """rows: [y, z, half width, half depth] from the hip down, 0 = the hip. foot: [y, z, w, long, high]."""
    skin(k, [[0, r[0], r[1], r[2], r[3]] for r in rows], coat, 22, 12, fur=fur, long=long, up=(0, 0, -1), lift=.2)
    y, z, w, l, h = foot
    if hoof:
        for s in (-1, 1):
            k.loft([[(s * w * .5 + w * .46 * C(math.tau * i / 8) * f, y + h * t, z + l * (.5 * S(math.tau * i / 8) * f + .12 * (1 - t))) for i in range(8)][::-1] for t, f in ((0, 1), (.6, .86), (1, .62))], PLASTIC.of(hoof), angle=50)
    else:
        paw(k, (0, y, z), w, l, h, coat, claws, toes)


def stripes(base, dark, every, width=.42, bend=1.0, off=0.0, under=None, low=None):
    b, d = FUR.of(base), FUR.of(dark)
    u = FUR.of(under) if under else None

    def coat(p):
        if u and low is not None and p.y < low + .012 * noise.noise(p * 40):
            return u
        t = p.z / every + bend * .5 * S(p.y * 16) + .55 * noise.noise(p * 22) + off
        return d if t % 1 < width else b
    return coat


def patches(colors, size, seed=0):
    m = [FUR.of(c) for c in colors]

    def coat(p):
        q = p / size + Vector((seed * 7.3, 0, 0))
        a, b = noise.noise(q), noise.noise(q + Vector((31, 5, 9)))
        return m[0] if a > .06 else (m[1] if b > .0 or len(m) < 3 else m[2])
    return coat


# ---------------------------------------------------------------------------------------------------------------- cats
CATS = 5
CAT_EYES = ("9aa83c", "c08a28", "8fae4a", "b8a030", "7fa86a")


def cat_coat(n, part="body"):
    """black, ginger, gray tabby, tuxedo, calico"""
    if n == 0:
        return plain("1b1a1b")
    if n == 1:
        return stripes("b8692c", "8a4318", .034, .40, under="d9b58c", low=.158 if part == "body" else None) if part != "tail" else stripes("b8692c", "8a4318", .040)
    if n == 2:
        return stripes("7b7469", "35312d", .030, .44, under="a59c8e", low=.158 if part == "body" else None) if part != "tail" else stripes("7b7469", "35312d", .038, .5)
    if n == 3:
        b, w = FUR.of("1a1a1c"), FUR.of("e4e2dc")
        if part in ("fore", "hind"):
            return lambda p: w if p.y < (-.10 if part == "fore" else -.13) else b
        if part == "tail":
            return lambda p: b
        return lambda p: w if (p.z > .06 and p.y < .222 + .01 * noise.noise(p * 50) and p.z < .20) or (p.z > .225 and p.y < .285 and abs(p.x) < .024) or p.y < .160 else b
    return patches(("e2ddd2", "b5662b", "211d1c"), .055 if part == "body" else .040, {"body": 0, "fore": 2, "hind": 5, "tail": 8}[part])


def cat_head(k, n, y, z, coat):
    """At the middle of its skull."""
    k.push((0, y - .292, z - .205))
    skin(k, [[0, .288, .158, .008, .008], [0, .291, .170, .034, .032], [0, .293, .195, .045, .040], [0, .290, .217, .043, .036], [0, .283, .234, .032, .027], [0, .277, .248, .021, .018], [0, .275, .257, .011, .010]], coat, 22, 22, rough=.0016, fur=170, long=.013)
    for s in (-1, 1):                                  # cheeks and lips
        skin(k, [[s * .036, .275, .190, .006, .010], [s * .037, .273, .212, .010, .014], [s * .024, .272, .236, .009, .012], [s * .010, .270, .254, .007, .009]], coat, 8, 8, fine=1)
        ear(k, (s * .029, .318, .196), (s * .039, .362, .192), .021, coat, "b07f78" if n != 0 else "4a3a3a")
        k.ball(.0105, (s * .009, .2685, .2535), FUR.of("e4e0d8" if n in (1, 3, 4) else ("2a2829" if n == 0 else "b9b1a4")), 8, 1, (1, .8, .9))
    eyes(k, .0215, .2945, .2365, .0088, CAT_EYES[n], True, 26, "0e0c0c")
    nose(k, .2775, .2605, .0050, "b5736c" if n != 0 else "1c1718")
    whiskers(k, .015, .272, .254, .062)
    k.pop()


CAT_BODY = [[0, .206, -.196, .006, .006], [0, .208, -.186, .032, .038], [0, .212, -.150, .050, .058], [0, .207, -.085, .050, .054], [0, .199, -.010, .050, .056], [0, .197, .055, .049, .061], [0, .208, .105, .044, .056], [0, .236, .142, .034, .042], [0, .268, .172, .029, .032], [0, .284, .184, .020, .022]]


@beast("cat", CATS)
def cat(k, n):
    c = cat_coat(n)
    skin(k, CAT_BODY, c, 56, 26, rough=.003, fur=460, long=.018)
    cat_head(k, n, .292, .205, c)
    if n in (1, 3):                                    # somebody's: a collar with a tag
        k.tube([(.036 * C(R(a)), .250 + .010 * S(R(a)), .156 + .034 * S(R(a))) for a in range(0, 360, 24)], .0042, FABRIC.of("a02a2a" if n == 3 else "2c5f8f"), 6, close=True)
        k.cyl(.009, .0014, (0, .243, .196), Mat("chrome", "c99a45"), (80, 0, 0), 12, fine=1)


@beast("cat_fore", CATS)
def cat_fore(k, n):
    leg(k, [[.030, -.006, .006, .008], [.018, -.004, .017, .028], [-.030, -.004, .016, .022], [-.080, -.010, .0115, .014], [-.120, -.002, .0090, .0105], [-.160, .002, .0088, .010], [-.180, .004, .010, .011]], cat_coat(n, "fore"), [-.205, .010, .0135, .034, .022], 60, .012)


@beast("cat_hind", CATS)
def cat_hind(k, n):
    leg(k, [[.034, .004, .008, .010], [.018, .004, .021, .044], [-.035, .010, .020, .038], [-.080, .012, .0135, .022], [-.110, -.012, .0095, .013], [-.138, -.032, .0080, .010], [-.172, -.020, .0082, .010], [-.186, -.014, .009, .010]], cat_coat(n, "hind"), [-.210, .000, .0135, .038, .022], 80, .013)


@beast("cat_tail", CATS)
def cat_tail(k, n):
    skin(k, [[.012, .252, -.026, .004, .004], [.004, .240, -.040, .012, .012], [0, .185, -.062, .013, .013], [0, .110, -.066, .0125, .0125], [0, .045, -.048, .012, .012], [0, .006, -.012, .0125, .0125], [0, -.002, .016, .010, .010]], cat_coat(n, "tail"), 26, 12, rough=.002, fur=150, long=.016, up=(0, 0, 1), lift=.5)


@beast("cat_sit", CATS)
def cat_sit(k, n):
    c = cat_coat(n)
    up = lambda p: c(Vector((p.x, p.y * .45 + .125, p.z - .02)))
    skin(k, [[0, .030, -.085, .010, .006], [0, .042, -.078, .056, .040], [0, .088, -.052, .064, .064], [0, .150, -.016, .056, .056], [0, .212, .020, .044, .046], [0, .262, .040, .034, .037], [0, .300, .056, .028, .030], [0, .318, .064, .018, .020]], up, 34, 22, rough=.003, fur=420, long=.019)
    cat_head(k, n, .332, .078, c)
    for s in (-1, 1):
        skin(k, [[s * .046, .100, -.040, .008, .010], [s * .054, .076, -.012, .024, .044], [s * .054, .046, .016, .021, .032], [s * .048, .020, .034, .014, .014]], up, 14, 12, fur=50, long=.014)
        skin(k, [[s * .024, .195, .046, .008, .010], [s * .025, .150, .054, .015, .019], [s * .023, .080, .058, .0115, .0125], [s * .022, .022, .060, .0105, .0110]], cat_coat(n, "fore") if n != 3 else plain("e4e2dc"), 14, 12, fur=40, long=.012, up=(0, 0, -1))
        paw(k, (s * .022, 0, .070), .0135, .034, .022, plain({3: "e4e2dc", 4: "e2ddd2", 0: "1b1a1b", 1: "b8692c", 2: "7b7469"}[n]))
        paw(k, (s * .052, 0, .056), .0135, .040, .021, plain({3: "e4e2dc", 4: "211d1c", 0: "1b1a1b", 1: "b8692c", 2: "7b7469"}[n]))
    skin(k, [[.010, .030, -.108, .011, .011], [.060, .016, -.100, .013, .013], [.094, .014, -.050, .0130, .0125], [.098, .013, .010, .0125, .012], [.078, .012, .060, .0115, .011], [.046, .011, .088, .009, .009], [.026, .011, .094, .004, .004]], cat_coat(n, "tail"), 24, 12, rough=.002, fur=120, long=.015, lift=.4)


@beast("cat_sleep", CATS)
def cat_sleep(k, n):
    c = cat_coat(n)
    lie = lambda p: c(Vector((p.x * .5, p.y * .6 + .150, p.x * 1.2 + p.z * .3)))
    ring = lambda a, r, y, w, h: [C(R(a)) * r, y, S(R(a)) * r, w, h]
    skin(k, [ring(200, .080, .040, .010, .010), ring(188, .082, .052, .040, .046), ring(150, .084, .056, .052, .055), ring(105, .086, .055, .053, .054), ring(55, .086, .054, .052, .053), ring(10, .084, .052, .045, .046), ring(-22, .080, .054, .034, .036), ring(-40, .078, .056, .014, .014)], lie, 38, 20, rough=.003, fur=420, long=.018)
    k.push((.052, -.236, -.262), (0, 0, 0))
    k.pop()
    k.push((.040, .046, -.050), (12, -118, 14))
    cat_head(k, n, 0, 0, lambda p: c(p))
    k.pop()
    skin(k, [ring(198, .098, .030, .012, .012), ring(228, .112, .018, .013, .013), ring(262, .118, .015, .013, .0125), ring(296, .116, .014, .012, .012), ring(322, .108, .013, .008, .008), ring(330, .104, .013, .003, .003)], cat_coat(n, "tail"), 24, 12, fur=110, long=.015, lift=.4)
    paw(k, (.010, .004, -.068), .0135, .036, .022, plain({3: "e4e2dc", 4: "e2ddd2", 0: "1b1a1b", 1: "b8692c", 2: "7b7469"}[n]), None)


# ------------------------------------------------------------------------------------------------------------- raccoons
def coon(part="body"):
    g, d, w, l = FUR.of("5d564c"), FUR.of("141213"), FUR.of("cfc8ba"), FUR.of("77705f")

    def coat(p):
        if part == "head":
            if p.z > .268:
                return w if p.y < .249 else d if abs(p.x) < .007 else w
            if p.z > .225 and .238 < p.y - .10 * abs(p.x) < .272 and abs(p.x) > .008:
                return d                               # the mask
            if p.z > .205 and .238 < p.y < .292:
                return w if abs(p.x) > .010 else d
            return g if noise.noise(p * 60) > -.1 else l
        if part == "tail":
            return d if (p.y * 0 + -p.z / .042) % 1 < .42 or p.z < -.232 else l
        if part == "leg":
            return d if p.y < -.085 else g
        return g if p.y > .17 + .02 * noise.noise(p * 30) and noise.noise(p * 55) > -.15 else l
    return coat


def coon_head(k):
    c = coon("head")
    skin(k, [[0, .250, .150, .010, .010], [0, .254, .165, .046, .042], [0, .256, .195, .058, .048], [0, .252, .222, .052, .040], [0, .244, .245, .033, .026], [0, .238, .270, .019, .017], [0, .236, .292, .012, .011], [0, .236, .298, .006, .006]], c, 26, 24, rough=.002, fur=240, long=.017)
    for s in (-1, 1):
        ear(k, (s * .040, .286, .186), (s * .052, .322, .182), .019, plain("4a443c"), "cfc8ba")
    eyes(k, .0225, .2525, .2475, .0065, "120c08", False, 30)
    nose(k, .2385, .3000, .0068)
    whiskers(k, .012, .232, .288, .050, 3)


@beast("raccoon")
def raccoon(k, n):
    skin(k, [[0, .195, -.235, .010, .010], [0, .200, -.222, .055, .060], [0, .212, -.170, .082, .088], [0, .214, -.090, .084, .088], [0, .206, -.010, .076, .080], [0, .200, .065, .066, .070], [0, .214, .120, .054, .056], [0, .236, .160, .044, .044], [0, .246, .180, .030, .030]], coon(), 40, 24, rough=.005, fur=680, long=.030)
    coon_head(k)


@beast("raccoon_fore")
def raccoon_fore(k, n):
    leg(k, [[.034, 0, .008, .010], [.016, 0, .024, .034], [-.040, 0, .021, .026], [-.090, -.006, .013, .015], [-.130, 0, .010, .011], [-.160, .004, .010, .011]], coon("leg"), [-.180, .014, .013, .046, .016], 70, .018, toes=5)


@beast("raccoon_hind")
def raccoon_hind(k, n):
    leg(k, [[.040, 0, .010, .014], [.016, 0, .031, .054], [-.040, .010, .028, .044], [-.085, .006, .017, .024], [-.120, -.018, .011, .014], [-.150, -.020, .010, .012], [-.166, -.014, .011, .012]], coon("leg"), [-.185, .006, .015, .062, .018], 90, .020, toes=5)


@beast("raccoon_tail")
def raccoon_tail(k, n):
    skin(k, [[0, -.075, -.262, .003, .003], [0, -.073, -.250, .020, .020], [0, -.066, -.200, .033, .033], [0, -.052, -.130, .036, .036], [0, -.030, -.060, .031, .031], [0, -.004, -.010, .023, .023], [0, .002, .010, .014, .014]], coon("tail"), 34, 16, rough=.004, fur=260, long=.026, lift=.5)


@beast("raccoon_sit", 2)
def raccoon_sit(k, n):
    """Up on its haunches with something in its hands: a can, a crust of bread."""
    c = coon()
    skin(k, [[0, .030, -.075, .020, .010], [0, .050, -.070, .086, .055], [0, .110, -.050, .094, .088], [0, .180, -.030, .080, .078], [0, .245, -.012, .060, .062], [0, .290, .004, .046, .048], [0, .318, .018, .028, .030]], lambda p: c(Vector((p.x, p.y + .05, p.z))), 34, 24, rough=.005, fur=560, long=.030)
    k.push((0, .082, -.170))
    coon_head(k)
    k.pop()
    d, g = plain("1a1716"), plain("5d564c")
    for s in (-1, 1):
        skin(k, [[s * .062, .130, -.030, .012, .016], [s * .080, .090, .008, .038, .058], [s * .078, .050, .040, .032, .038], [s * .070, .022, .056, .016, .016]], g, 14, 14, fur=60, long=.022)
        paw(k, (s * .066, 0, .076), .015, .066, .018, d, toes=5)
        skin(k, [[s * .048, .255, .010, .012, .014], [s * .062, .215, .045, .020, .024], [s * .046, .190, .092, .013, .014], [s * .022, .206, .122, .010, .010]], lambda p: coon("leg")(Vector((0, -.2 if p.z > .085 else 0, 0))), 14, 12, fur=40, long=.016)
        paw(k, (s * .018, .200, .128), .010, .028, .014, d, toes=4)
    skin(k, [[.030, .030, -.120, .020, .020], [.110, .028, -.130, .032, .028], [.170, .028, -.080, .033, .028], [.190, .026, -.010, .030, .026], [.176, .022, .040, .016, .016], [.170, .020, .052, .003, .003]], lambda p: FUR.of("141213" if (p.z + p.x * .6) / .040 % 1 < .42 else "77705f"), 28, 14, fur=160, long=.024, lift=.4)
    if n == 0:
        k.cyl(.031, .060, (0, .226, .132), Mat("steel", "b9bcbe"), (70, 0, 0), 18, open_=True)
        k.cyl(.0315, .040, (0, .226, .132), PLASTIC.of("a8402c"), (70, 0, 0), 18, fine=1, open_=True)
    else:
        k.soft((.060, .036, .050), (0, .226, .135), FABRIC.of("b9874a"), (20, 14, 0), rough=.05)


# ---------------------------------------------------------------------------------------------------- opossum, rat, others
def possum(part="body"):
    g, d, w = FUR.of("8b8880"), FUR.of("4a4744"), FUR.of("dcd8cd")

    def coat(p):
        if part == "head":
            return w if p.z > .175 + .012 * noise.noise(p * 50) else g
        if part == "leg":
            return FUR.of("2a2624") if p.y < -.045 else g
        return d if noise.noise(p * Vector((70, 70, 24)).length * .5) > .12 else g
    return coat


@beast("opossum")
def opossum(k, n):
    skin(k, [[0, .130, -.200, .010, .010], [0, .134, -.188, .044, .046], [0, .142, -.140, .064, .068], [0, .142, -.060, .066, .068], [0, .136, .020, .058, .060], [0, .136, .085, .046, .048], [0, .146, .130, .036, .036], [0, .150, .148, .026, .026]], possum(), 36, 22, rough=.005, fur=560, long=.030)
    skin(k, [[0, .152, .120, .010, .010], [0, .155, .135, .034, .032], [0, .156, .165, .036, .032], [0, .150, .200, .025, .022], [0, .142, .235, .013, .012], [0, .139, .252, .008, .008], [0, .139, .257, .004, .004]], possum("head"), 24, 20, fur=160, long=.014)
    for s in (-1, 1):
        ear(k, (s * .026, .176, .150), (s * .042, .206, .146), .015, plain("191616"), "5a4a4a")
    eyes(k, .0165, .1610, .2005, .0052, "0a0807", False, 34)
    nose(k, .1405, .2580, .0056, "b98580")
    whiskers(k, .010, .138, .245, .045, 3)


@beast("opossum_fore")
def opossum_fore(k, n):
    leg(k, [[.026, 0, .006, .008], [.010, 0, .019, .026], [-.030, 0, .015, .018], [-.070, 0, .009, .010], [-.098, .004, .008, .009]], possum("leg"), [-.112, .012, .010, .030, .012], 50, .018, "d8c8c0", 5)


@beast("opossum_hind")
def opossum_hind(k, n):
    leg(k, [[.028, 0, .008, .010], [.010, 0, .024, .040], [-.034, .008, .020, .030], [-.068, -.004, .011, .014], [-.098, -.008, .009, .010]], possum("leg"), [-.114, .006, .011, .036, .013], 60, .018, "d8c8c0", 5)


def bare_tail(k, pts, r0, r1, color):
    skin(k, [[*p, r1 + (r0 - r1) * (i / (len(pts) - 1)), r1 + (r0 - r1) * (i / (len(pts) - 1))] for i, p in enumerate(pts)], lambda p: FLESH.of(color, scale=.12, wear=0).shade(.86 + .14 * S(p.z * 700)), 34, 8)


@beast("opossum_tail")
def opossum_tail(k, n):
    bare_tail(k, [(.030, -.100, -.290), (.006, -.102, -.260), (-.010, -.092, -.200), (0, -.066, -.130), (0, -.030, -.060), (0, 0, .010)], .013, .003, "a87f78")


@beast("rat", 2)
def rat(k, n):
    """brown, dark"""
    top, low = (("5a4a3a", "8d8070"), ("2c2927", "55504a"))[n]
    c = lambda p: FUR.of(low if p.y < .030 + .004 * noise.noise(p * 90) else top)
    skin(k, [[0, .034, -.092, .005, .005], [0, .036, -.086, .021, .022], [0, .042, -.058, .032, .033], [0, .042, -.015, .030, .030], [0, .040, .025, .024, .024], [0, .042, .050, .020, .020], [0, .042, .070, .0165, .0155], [0, .038, .092, .009, .0085], [0, .036, .104, .004, .004]], c, 34, 18, rough=.0015, fur=300, long=.013)
    for s in (-1, 1):
        ear(k, (s * .013, .053, .058), (s * .021, .071, .053), .0095, plain(top), "a87a72", thick=.0016)
        k.tube([(s * .002, .031, .097), (s * .002, .026, .096)], .0012, PLASTIC.of("e0cf9a"), 4, 1)
    eyes(k, .0105, .0465, .0790, .0030, "050404", False, 50)
    nose(k, .0365, .1050, .0030, "b0776e")
    whiskers(k, .005, .035, .099, .030, 3)
    k.push((0, .030, -.088))
    bare_tail(k, [(.030, -.024, -.185), (.012, -.024, -.140), (-.010, -.022, -.090), (0, -.012, -.040), (0, .002, .006)], .0052, .0012, "a5776d")
    k.pop()


@beast("rat_leg", 2)
def rat_leg(k, n):
    top = ("5a4a3a", "2c2927")[n]
    skin(k, [[0, .010, 0, .003, .004], [0, .002, 0, .0085, .013], [0, -.012, .002, .0055, .007], [0, -.022, 0, .003, .003]], plain(top), 10, 8, up=(0, 0, -1))
    k.floor = False
    paw(k, (0, -.027, .004), .0040, .015, .005, lambda p: FLESH.of("b0776e", wear=0), "e0d4c8")


DEER = lambda p: FUR.of("d8d0c0" if p.y < .655 and p.z < .30 and abs(p.x) < .075 or (p.z > .42 and p.y < 1.02 and p.z < .50 and abs(p.x) < .04) else ("5c4632" if p.y > .86 + .03 * noise.noise(p * 12) else "7b6048"))


@beast("deer", 2)
def deer(k, n):
    """a doe, a buck"""
    skin(k, [[0, .800, -.460, .02, .02], [0, .800, -.440, .090, .105], [0, .800, -.360, .135, .155], [0, .770, -.200, .150, .165], [0, .750, .0, .155, .180], [0, .760, .180, .140, .185], [0, .800, .300, .110, .150], [0, .880, .385, .080, .105], [0, .990, .450, .062, .078], [0, 1.080, .490, .054, .062], [0, 1.130, .505, .040, .045]], DEER, 48, 24, rough=.004, fur=900, long=.040, lift=.15)
    skin(k, [[0, 1.150, .455, .015, .015], [0, 1.156, .475, .056, .056], [0, 1.158, .530, .064, .062], [0, 1.142, .590, .052, .050], [0, 1.112, .660, .033, .034], [0, 1.092, .720, .027, .026], [0, 1.086, .742, .015, .015]], lambda p: FUR.of("2a211c" if p.z > .725 else "cfc4b2" if p.z > .69 or p.y < 1.112 and p.z < .64 else "6e543e"), 26, 20, fur=240, long=.024, lift=.15)
    for s in (-1, 1):
        ear(k, (s * .046, 1.192, .485), (s * .155, 1.262, .455), .034, plain("66503c"), "cdbfb0")
    eyes(k, .0490, 1.166, .5700, .0140, "160d08", False, 62, "1a120d")
    nose(k, 1.0920, .7420, .0170)
    if n == 1:
        bone = Mat("rawwood", "a58f70", scale=.2, wear=.3)
        for s in (-1, 1):
            k.cyl(.016, .030, (s * .028, 1.222, .505), bone, sides=10)
            k.tube([(s * .030, 1.22, .50), (s * .070, 1.31, .455), (s * .135, 1.39, .440), (s * .170, 1.48, .490), (s * .165, 1.55, .545)], [.013, .012, .010, .008, .003], bone, 8)
            k.tube([(s * .135, 1.39, .440), (s * .190, 1.46, .400), (s * .205, 1.54, .400)], [.009, .007, .003], bone, 7)
            k.tube([(s * .045, 1.26, .48), (s * .050, 1.31, .520)], [.008, .003], bone, 6)


@beast("deer_fore")
def deer_fore(k, n):
    leg(k, [[.120, -.02, .03, .05], [.060, 0, .050, .090], [-.080, .010, .040, .058], [-.230, .012, .024, .030], [-.330, .016, .024, .029], [-.400, .010, .015, .018], [-.540, .006, .0145, .017], [-.600, .010, .018, .021], [-.645, .026, .015, .017]], lambda p: FUR.of("6b533e" if p.y > -.60 else "3a2c22"), [-.690, .040, .021, .060, .050], 160, .026, hoof="17120f")


@beast("deer_hind")
def deer_hind(k, n):
    leg(k, [[.120, 0, .04, .06], [.050, 0, .070, .135], [-.100, .030, .055, .105], [-.200, .020, .034, .054], [-.300, -.050, .023, .032], [-.360, -.085, .021, .029], [-.450, -.070, .016, .019], [-.570, -.040, .015, .018], [-.620, -.030, .019, .021], [-.660, -.014, .015, .017]], lambda p: FUR.of("6b533e" if p.y > -.61 else "3a2c22"), [-.700, .000, .021, .060, .050], 220, .028, hoof="17120f")


@beast("deer_tail")
def deer_tail(k, n):
    skin(k, [[0, -.200, -.030, .004, .004], [0, -.185, -.032, .022, .014], [0, -.110, -.034, .032, .018], [0, -.040, -.022, .028, .016], [0, .006, .0, .018, .014]], lambda p: FUR.of("1c1614" if p.y < -.07 else "5c4632"), 14, 12, fur=80, long=.028, up=(0, 0, 1))


def coyote_coat(part="body"):
    def coat(p):
        q = noise.noise(p * 30)
        if part == "head":
            return FUR.of("d5c6ab" if p.y < .600 and p.z > .30 else ("8d6442" if p.z > .37 else "8a7c66" if q > -.1 else "6a5c4a"))
        if part == "tail":
            return FUR.of("1d1917" if p.y < -.235 else "8c7c64" if q > -.1 else "5d5142")
        if part == "leg":
            return FUR.of("a0744c" if p.y < -.06 else "8c7a62")
        return FUR.of("cdbea4" if p.y < .425 + .02 * q else "3f372f" if p.y > .565 + .05 * q else "8c7c64" if q > -.15 else "6d5f4c")
    return coat


@beast("coyote")
def coyote(k, n):
    skin(k, [[0, .480, -.330, .01, .01], [0, .485, -.318, .060, .070], [0, .490, -.250, .082, .098], [0, .488, -.120, .078, .090], [0, .474, .010, .086, .108], [0, .468, .120, .086, .122], [0, .498, .205, .070, .100], [0, .550, .260, .060, .078], [0, .590, .295, .048, .056]], coyote_coat(), 42, 24, rough=.006, fur=900, long=.040)
    skin(k, [[0, .612, .235, .01, .01], [0, .617, .252, .050, .048], [0, .620, .300, .058, .050], [0, .610, .345, .046, .040], [0, .594, .385, .026, .026], [0, .585, .440, .019, .018], [0, .583, .470, .014, .013], [0, .583, .476, .006, .006]], coyote_coat("head"), 28, 22, fur=260, long=.022)
    for s in (-1, 1):
        ear(k, (s * .036, .652, .282), (s * .052, .752, .272), .031, plain("8d6442"), "cdbea4")
    eyes(k, .0290, .6270, .3500, .0085, "b88a2c", False, 34, "1a1411")
    nose(k, .5900, .4800, .0125)
    whiskers(k, .014, .580, .455, .045, 3, "2a2624")


@beast("coyote_fore")
def coyote_fore(k, n):
    leg(k, [[.070, 0, .012, .016], [.040, 0, .034, .056], [-.060, 0, .028, .038], [-.160, -.006, .018, .021], [-.250, 0, .014, .015], [-.340, .004, .0135, .014], [-.385, .008, .015, .016]], coyote_coat("leg"), [-.430, .020, .020, .054, .030], 130, .026)


@beast("coyote_hind")
def coyote_hind(k, n):
    leg(k, [[.070, 0, .014, .020], [.030, 0, .042, .084], [-.080, .016, .036, .066], [-.160, .012, .022, .034], [-.230, -.034, .015, .019], [-.280, -.052, .013, .017], [-.360, -.030, .0125, .014], [-.395, -.018, .014, .015]], coyote_coat("leg"), [-.440, .000, .019, .054, .030], 150, .028)


@beast("coyote_tail")
def coyote_tail(k, n):
    skin(k, [[0, -.300, -.150, .004, .004], [0, -.285, -.145, .024, .024], [0, -.220, -.118, .042, .042], [0, -.130, -.075, .042, .042], [0, -.050, -.035, .030, .030], [0, .004, .0, .020, .020]], coyote_coat("tail"), 28, 14, rough=.004, fur=260, long=.040, up=(0, 0, 1), lift=.4)


# ---------------------------------------------------------------------------------------------------------------- the shore
def sealskin(n):
    base, spot = (("7d7f7e", "2f3233"), ("4a4744", "8f8a80"), ("a39a88", "4f473d"))[n]

    def coat(p):
        q = noise.noise(p * 34) + .45 * noise.noise(p * 75)
        return WET.of(spot if q > (.12 if p.y > .12 else .27) else base)
    return coat


def seal_head(k, n, y, z):
    c = sealskin(n)
    k.push((0, y, z))
    skin(k, [[0, -.02, -.10, .078, .080], [0, -.004, -.04, .094, .090], [0, .004, .02, .092, .086], [0, -.004, .075, .072, .066], [0, -.018, .118, .050, .044], [0, -.026, .146, .032, .028], [0, -.026, .156, .012, .010]], c, 26, 24)
    for s in (-1, 1):
        k.ball(.026, (s * .022, -.030, .134), c(Vector((s * .02, .5, .3))), 12, 0, (1, .82, .9))
        k.tube([(s * .008, -.004, .157), (s * .016, .004, .152)], .0032, PLASTIC.of("0a0808", wear=0), 5, 1)
        k.ball(.0060, (s * .084, .006, -.006), PLASTIC.of("141210", wear=0), 6, 1)
    eyes(k, .0500, .0290, .0800, .0165, "0b0706", False, 40, "2a2826")
    k.ball(.013, (0, -.008, .156), WET.of("15100f"), 10, 0, (1.2, .8, .6))
    whiskers(k, .030, -.030, .148, .085, 5, "cfc8bc")
    k.pop()


@beast("seal", 3)
def seal(k, n):
    """Hauled out: flat, head and tail up like a banana, on its side looking round."""
    c = sealskin(n)
    lift = (0, .16, .05)[n]
    skin(k, [[0, .085 + lift * .8, -.800, .030, .020], [0, .090 + lift * .7, -.760, .070, .050], [0, .110 + lift * .4, -.640, .120, .100], [0, .165, -.420, .200, .168], [0, .200, -.150, .250, .200], [0, .200, .120, .250, .200], [0, .185, .360, .205, .185], [0, .200 + lift * .4, .540, .150, .150], [0, .240 + lift * .9, .670, .108, .110], [0, .262 + lift * 1.2, .740, .080, .082]], c, 76, 48)
    seal_head(k, n, .285 + lift * 1.3, .800)
    for s in (-1, 1):
        skin(k, [[s * .190, .110, .330, .020, .040], [s * .270, .050, .290, .018, .062], [s * .330, .018, .220, .012, .056], [s * .350, .012, .160, .006, .030]], c, 12, 10, up=(0, 0, 1))
        skin(k, [[s * .030, .085 + lift * .8, -.760, .020, .034], [s * .060, .085 + lift * 1.0, -.860, .018, .060], [s * .090, .090 + lift * 1.2, -.960, .010, .078], [s * .100, .092 + lift * 1.25, -.990, .004, .070]], c, 12, 10, up=(1, 0, 0))
        for i in range(5):
            k.tube([(s * (.338 + .004 * i), .020, .250 - .030 * i), (s * (.358 + .002 * i), .012, .238 - .030 * i)], [.0045, .001], PLASTIC.of("1a1614"), 5, 1)


@beast("seal_swim", 3)
def seal_swim(k, n):
    """Its head out of the water and what one sees of its neck: 0 is the water."""
    k.floor = False
    skin(k, [[0, -.110, -.066, .090, .094], [0, -.085, -.058, .100, .106], [0, -.030, -.040, .094, .098], [0, .060, -.012, .084, .088], [0, .090, .000, .060, .060]], sealskin(n), 16, 22, up=(0, 0, -1))
    seal_head(k, n, .105, .020)


@beast("heron", 2)
def heron(k, n):
    """Standing: tall, hunched."""
    k.floor = False
    blue, dark, pale = "76818c", "23272d", "d9d9d4"
    c = lambda p: FUR.of(dark if p.y > .70 and p.z < -.20 else blue).shade(1 + .18 * S(p.z * 90 + p.y * 40))
    skin(k, [[0, .560, -.330, .008, .006], [0, .572, -.300, .030, .018], [0, .610, -.220, .052, .040], [0, .665, -.110, .082, .078], [0, .710, .000, .086, .092], [0, .745, .080, .064, .072], [0, .770, .120, .036, .040]], c, 32, 20, fur=420, long=.050, lift=.12, flat=.22)
    for s in (-1, 1):                                  # folded wings, the long feathers behind
        skin(k, [[s * .030, .600, -.320, .006, .010], [s * .060, .650, -.200, .014, .050], [s * .086, .705, -.060, .016, .076], [s * .078, .735, .060, .012, .050], [s * .060, .745, .096, .005, .015]], lambda p: FUR.of(dark if p.y < .655 + .03 * noise.noise(p * 30) else blue), 20, 12, fur=130, long=.055, lift=.08, flat=.22)
        k.tube([(s * .040, .650, -.010), (s * .042, .500, .000), (s * .040, .340, -.020)], [.022, .012, .0085], FUR.of("8a7f70"), 8)
        k.ball(.012, (s * .040, .335, -.020), CAST_LEG, 8)
        k.tube([(s * .040, .335, -.020), (s * .038, .170, -.004), (s * .036, .012, .000)], .0068, CAST_LEG, 7)
        for a in (-24, 0, 24, 178):
            q = Vector((S(R(a)), 0, C(R(a))))
            k.tube([Vector((s * .036, .012, 0)), Vector((s * .036, .010, 0)) + q * .045, Vector((s * .036, .003, 0)) + q * (.085 if a != 178 else .05)], [.0055, .0045, .002], CAST_LEG, 6)
    if n == 0:
        neck = [(0, .745, .095), (0, .800, .165), (0, .880, .165), (0, .960, .120), (0, 1.040, .110), (0, 1.095, .140)]
    else:
        neck = [(0, .745, .095), (0, .785, .165), (0, .835, .170), (0, .860, .120), (0, .890, .095), (0, .925, .130)]
    thick = (.040, .030, .024, .021, .020, .021)
    skin(k, [[*p, t, t * 1.15] for p, t in zip(neck, thick)], lambda p: FUR.of(pale if p.z > .14 or p.y > 1.0 else "9a9a98"), 28, 14, fur=120, long=.030, up=(1, 0, 0), lift=.12)
    h = Vector(neck[-1])
    skin(k, [[0, h.y + .006, h.z - .045, .006, .006], [0, h.y + .008, h.z - .025, .021, .021], [0, h.y + .008, h.z + .015, .024, .023], [0, h.y + .002, h.z + .050, .014, .014], [0, h.y, h.z + .062, .010, .010]], lambda p: FUR.of(pale), 16, 14)
    k.loft([[h + Vector((r * C(math.tau * i / 8), -.001 - z * .10 + r * 1.2 * S(math.tau * i / 8), .050 + z)) for i in range(8)] for z, r in ((0, .0100), (.05, .0078), (.11, .0044), (.150, .0008))], Mat("plastic", "c9963c", wear=.2), angle=60)
    for s in (-1, 1):                                  # the black over its eyes, and the plumes
        skin(k, [[s * .016, h.y + .018, h.z + .030, .004, .004], [s * .019, h.y + .022, h.z, .007, .007], [s * .012, h.y + .014, h.z - .050, .006, .005], [s * .008, h.y - .010, h.z - .130, .002, .002]], plain("17191d"), 14, 7)
        k.tube([(s * .020, .770, .150), (s * .026, .700, .165), (s * .020, .630, .150)], [.006, .004, .001], FUR.of(pale), 4, 1)
    eyes(k, .0195, h.y + .010, h.z + .026, .0052, "e0b63a", False, 62)


CAST_LEG = Mat("plastic", "57503f", wear=.2)

# ---------------------------------------------------------------------------------------------------------------- dogs
# As in src/view/dog_mesh.gd, KINDS, and in its pieces: the body, the head with the neck (at 0 = where it comes out of the
# shoulders), the tail, and per leg the upper half (0 = the hip), the lower one (0 = the wrist or hock) and the paw.
# fur = how long, big = the head, broad = how wide, brow = tufts over the eyes.
def _dog(ears, tail, nose, leg, deep, coat, fur, big=1.22, long=1.0, broad=1.0, frizz=0, beard=0):
    return dict(ears=ears, tail=tail, nose=nose, leg=leg, deep=deep, coat=coat, fur=fur, big=big, long=long, broad=broad, frizz=frizz, beard=beard)


DOGS = [_dog("up", "low", 1.0, 1.0, 1.0, "saddle", .036), _dog("down", "up", 1.05, 1.05, .94, "patches", .014, 1.24), _dog("down", "flag", .9, .95, 1.08, "plain", .044, 1.24, broad=1.04),
        _dog("half", "up", .8, .8, 1.0, "patches", .026, 1.30, beard=1), _dog("up", "none", .75, .55, 1.12, "mask", .026, 1.30, 1.08), _dog("half", "none", .4, .72, 1.25, "plain", .012, 1.27, broad=1.18),
        _dog("up", "curl", .92, .98, 1.1, "mask", .040, 1.24, broad=1.06), _dog("down", "low", 1.1, .42, .92, "points", .012, 1.20, 1.22, .94), _dog("half", "low", 1.2, 1.14, .84, "plain", .010, 1.06, broad=.86),
        _dog("down", "low", 1.0, 1.05, .96, "spots", .010, 1.20), _dog("down", "flag", .7, .74, 1.2, "patches", .062, 1.34, beard=1), _dog("down", "up", .95, .98, 1.04, "plain", .020, 1.24, frizz=1, beard=1),
        _dog("half", "none", .85, .96, 1.15, "points", .012, 1.25, broad=1.12)]
# Three coats for each: [the coat, the other color].
COATS = (("9a6a3a", "211b18"), ("8a7d6a", "2c2926"), ("2a2624", "191716")), (("8a4a22", "e2dccf"), ("26221f", "ded8cb"), ("6e5a48", "cfc6b6")), (("c39a5e", "a67a40"), ("5a3520", "4a2a18"), ("201e1e", "201e1e")), \
    (("5f4a34", "e6e0d4"), ("39373a", "bdb8ae"), ("c9b48e", "e8e0d0")), (("b5743a", "ece6da"), ("a98a62", "ece6da"), ("26211e", "e6ddd0")), (("a8794c", "e6ddd0"), ("8f8a84", "e0dcd4"), ("6b4630", "e2d8ca")), \
    (("3a3b40", "e8e6e0"), ("7d7a76", "eeeae2"), ("8a5230", "efe8da")), (("1f1b1a", "a5683a"), ("5a2f1c", "b0763f"), ("8d8478", "b58a5c")), (("b49a78", "e4dccf"), ("76777c", "d8d8d6"), ("2b2829", "d8d4cc")), \
    (("e6e3dc", "1d1b1b"), ("e6e0d4", "5a3420"), ("e2dfd8", "3f4048")), (("6f6a66", "e8e4da"), ("2a2828", "e4dfd4"), ("c2a57a", "eee8dc")), (("e4dccb", "e4dccb"), ("8c5a34", "8c5a34"), ("272425", "272425")), \
    (("1c1918", "9a5a2c"), ("4e2a1c", "a86a38"), ("5c5d63", "a88660"))


def dog_kind(n):
    """Every kind of dog in three coats: dog number n."""
    return n // 3, DOGS[n // 3], COATS[n // 3][n % 3]


def dog_coat(n, part="body"):
    """In the places of the whole dog, as high as one with leg 1.0; legs count from their hip."""
    n, d, o = dog_kind(n)
    F, O = FUR.of(o[0]), FUR.of(o[1])
    kind, g = d["coat"], d["leg"]

    def coat(p):
        q = noise.noise(p * 14)
        x = abs(p.x)
        if part in ("fore", "hind"):
            low = p.y / g + .03 * q
            if kind == "spots":
                return O if noise.noise(p * 38 + Vector((n, 0, 3))) > .30 else F
            if kind == "patches" and low < -.20 or kind == "mask" and low < -.13 or kind == "points" and low < -.19:
                return O
            return F
        if kind == "saddle":
            back = p.y > .585 + .03 * q and p.z < .28 or part == "tail" or part == "head" and (p.y > .835 + .01 * q and p.z < .46 or p.z > .53 or p.z < .36 and p.y > .70 + .02 * q)
            return O if back else F
        if kind == "patches":
            if part == "head":
                return F if x > .020 + .01 * q or p.z < .40 and p.y > .66 + .03 * q else O
            if part == "tail":
                return O if p.y > .80 else F
            return F if noise.noise(p * 5.5 + Vector((3.1, 0, 0))) > -.02 and p.y > .47 else O
        if kind == "mask":
            if part == "head":                        # a pale face, a dark cap that comes down between the eyes
                cap = p.y > .838 - .25 * max(.45 - p.z, 0) + .006 * q and p.z < .52 or p.z < .40 and p.y > .70 + .02 * q or x < .010 and p.y > .80
                dot = (x - .034) ** 2 + (p.y - .858) ** 2 < .011 ** 2 and p.z > .42
                return F if cap and not dot else O
            if part == "tail":
                return O if p.z > -.30 and p.y < .74 and d["tail"] == "curl" and p.z < -.21 and x > .02 else F
            return O if p.y < .485 + .03 * q or p.z > .21 and p.y < .60 + .03 * q else F
        if kind == "points":
            if part == "head":
                brow = (x - .031) ** 2 + (p.y - .851) ** 2 < .012 ** 2 and p.z > .42
                cheek = p.y < .790 + .02 * q and p.z > .43 and x > .012 or p.z > .49 and p.y < .772
                bib = p.z > .27 and p.y < .64 and .012 < x < .06
                return O if brow or cheek or bib else F
            if part == "tail":
                return F
            return O if p.z > .215 and p.y < .60 and .015 < x < .075 or p.z < -.315 and p.y < .555 else F
        if kind == "spots":
            return O if noise.noise(p * 24 + Vector((n, 0, 7))) > .24 else F
        pale = o[1] > "c"
        if part == "body" and pale and (p.y < .47 + .05 * q and p.z > -.05 or p.z > .20 and x < .045 + .02 * q and p.y < .66) or part == "head" and pale and (p.z > .49 and p.y < .775 or p.z < .40 and x < .035 + .02 * q and p.y < .70):
            return O
        return F
    return coat


def _tufts(d, many):
    """How many of them: a mop or a curly one is all of them."""
    return int(many * (1.7 if d["fur"] > .05 or d["frizz"] else 1.0))


@beast("dog", 39)
def dog(k, n):
    """its body, from rump to shoulders"""
    c = dog_coat(n)
    n, d, o = dog_kind(n)
    deep, f, up = d["deep"], d["fur"], .46 * d["leg"] - .46
    tuck = .018 if n == 8 else 0                      # a racer's waist
    k.push((0, up, 0), (0, 0, 0), (1, 1, d["long"]))
    skin(k, [[0, y, z, w * (deep if w > .05 else 1), h * (deep if h > .05 else 1)] for y, z, w, h in ((.555, -.338, .012, .012), (.550, -.322, .062, .076), (.545, -.250, .094, .110), (.556 + tuck, -.130, .088, .094 - tuck), (.538 + tuck * .5, .010, .098, .112 - tuck * .4), (.520, .130, .108, .136), (.520, .205, .104, .138), (.548, .262, .086, .112), (.572, .292, .050, .070), (.575, .305, .008, .010))], c, 44, 26,
         rough=.010 if d["frizz"] else .005 if f > .02 else .0015, fur=_tufts(d, 900 if f > .02 else 420), long=f, lift=.9 if d["frizz"] else .28 if f > .02 else .10)
    k.pop()


@beast("dog_head", 39)
def dog_head(k, n):
    c, plain_c = dog_coat(n, "head"), dog_kind(n)[2]
    n, d, o = dog_kind(n)
    deep, f, no, broad, big = d["deep"], d["fur"], d["nose"], d["broad"], d["big"]
    k.push((0, -.575, -.215))
    skin(k, [[0, y, z, w * deep, h * deep] for y, z, w, h in ((.545, .185, .050, .060), (.552, .225, .080, .102), (.580, .285, .083, .104), (.632, .334, .071, .090), (.690, .368, .063, .076), (.735, .400, .052 / deep, .056 / deep))], c, 22, 26, rough=.008 if d["frizz"] else .004 if f > .02 else .0015, fur=_tufts(d, 420 if f > .02 else 170), long=f, lift=.9 if d["frizz"] else .28 if f > .02 else .10)
    neck = Vector((0, .800, .390))
    k.push(neck + Vector((0, -.052, .022)) - neck * big, (0, 0, 0), big)
    z1 = .500 + .095 * no
    skin(k, [[0, y, z, w * broad, hh] for y, z, w, hh in ((.800, .312, .015, .015), (.806, .328, .050, .048), (.814, .385, .070, .064), (.812, .435, .068, .060), (.800, .474, .052, .048), (.784, .500, .038, .037), (.776, (.5 + z1) / 2, .033, .033), (.773, z1 - .012, .030, .029), (.773, z1 + .004, .020, .019), (.773, z1 + .010, .006, .006))], c, 32, 24, rough=.004 if d["frizz"] else .002, fur=_tufts(d, 280 if f > .02 else 150), long=min(f, .022), lift=.9 if d["frizz"] else .2)
    main = FUR.of(o[1] if d["coat"] in ("saddle", "spots") else o[0])
    leaf = lambda p: main
    for s in (-1, 1):
        # jowls
        droop = .012 if n in (5, 12) else 0
        skin(k, [[s * .030 * broad, .768, .452, .006, .010], [s * .032 * broad, .757 - droop * .5, .492, .011, .020 + droop], [s * .021 * broad, .756 - droop, z1 - .012, .010, .017 + droop], [s * .008, .762, z1 + .004, .006, .009]], c, 10, 9)
        if d["ears"] == "up":
            ear(k, (s * .044, .862, .388), (s * .060, .960, .390), .034, leaf, "a98478")
            if f > .03:
                for i in range(5):
                    k.tube([(s * (.040 + .005 * i), .868, .394), (s * (.046 + .004 * i), .895 + .004 * (i % 2), .402), (s * (.050 + .003 * i), .915, .400)], [.0028, .002, .0005], FUR.of("cbbba8"), 4, 1)
        elif d["ears"] == "half":
            hang(k, [[s * .044, .858, .378, .016], [s * .060, .890, .388, .026], [s * .078, .880, .412, .025], [s * .085, .850, .430, .014], [s * .085, .836, .434, .003]], leaf, .005)
        else:
            low = .03 if n == 7 else 0
            skin(k, [[s * a, y, z, t * 1.3, w] for a, y, z, t, w in ((.054, .860, .372, .005, .016), (.074, .842, .380, .0075, .030), (.087, .790 - low * .4, .386, .0075, .038), (.087, .735 - low, .392, .007, .033), (.083, .704 - low, .396, .006, .012), (.082, .698 - low, .397, .004, .003))], leaf, 14, 12, rough=.005 if d["frizz"] else 0, fur=_tufts(d, 90) if f > .015 else 0, long=min(f, .04), lift=.7 if d["frizz"] else .15, up=(0, 0, 1))
        if d["beard"]:                                 # a mustache, and brows like awnings
            hairs, first = max(int(26 * (1, .5, .25)[k.lod]), 4), len(k.f)
            v, t = [], []
            for i in range(hairs):
                a = k.r.random()
                p = Vector((s * (.018 + .012 * a) * broad, .772 - .010 * a, z1 - .004 - .050 * a))
                w, q = .0045 * (1, 1.5, 2.2)[k.lod], len(v)
                v += [p + Vector((0, 0, w)), p - Vector((0, 0, w)), p + Vector((s * k.r.uniform(.010, .020), -k.r.uniform(.026, .042), -.010))]
                t += [(q, q + 1, q + 2), (q, q + 2, q + 1)]
            for i in range(hairs // 2):
                p = Vector((s * k.r.uniform(.020, .046) * broad, .846, .462))
                w, q = .004 * (1, 1.5, 2.2)[k.lod], len(v)
                v += [p + Vector((w, 0, 0)), p - Vector((w, 0, 0)), p + Vector((s * .006, k.r.uniform(-.010, .004), .024))]
                t += [(q, q + 1, q + 2), (q, q + 2, q + 1)]
            k.add(v, t, FUR, angle=5)
            dress(k, first, c)
    ice = n == 6
    eyes(k, .0405 * broad, .829, .4665, .0122, "8fb4cc" if ice else "4a2a12", False, 34, "120d0b")
    nose(k, .789, z1 + .010, .0155, "3a211a" if plain_c[0] in ("8a4a22", "5a3520", "5a2f1c", "8c5a34", "8a5230", "4e2a1c") else "120f0f")
    k.tube([(.020 * broad, .744, z1 - .032), (.012, .746, z1 - .006), (0, .749, z1 + .006), (-.012, .746, z1 - .006), (-.020 * broad, .744, z1 - .032)], .0018, PLASTIC.of("0c0908", wear=0), 4, 1)
    whiskers(k, .020, .764, z1 - .008, .040, 3, "2a2624")
    k.pop()
    k.pop()


@beast("dog_tail", 39)
def dog_tail(k, n):
    c = dog_coat(n, "tail")
    n, d, o = dog_kind(n)
    f = d["fur"]
    r = .008 if d["frizz"] else .004 if f > .02 else .001
    lift = .9 if d["frizz"] else .4
    k.push((0, -.585, .305))
    if d["tail"] == "low":
        thin = 1 if f > .02 else .55
        skin(k, [[0, y, z, w, w] for y, z, w in ((.300, -.490, .004), (.318, -.484, .020 * thin), (.400, -.456, .036 * thin), (.500, -.415, .036 * thin), (.570, -.350, .028 * min(thin * 1.3, 1)), (.588, -.305, .022))], c, 26, 14, rough=r, fur=240 if f > .02 else 60, long=f, up=(0, 0, 1), lift=lift)
    elif d["tail"] == "up":
        skin(k, [[0, y, z, w, w] for y, z, w in ((.872, -.335, .003), (.850, -.352, .009), (.780, -.375, .013), (.690, -.368, .016), (.620, -.335, .020), (.590, -.300, .020))], c, 24, 12, rough=r, fur=_tufts(d, 110), long=f, up=(0, 0, 1), lift=lift)
        if d["frizz"]:                                 # a pompon
            skin(k, [[0, .800, -.372, .012, .012], [0, .830, -.366, .042, .042], [0, .868, -.346, .046, .046], [0, .905, -.326, .012, .012]], c, 12, 14, rough=.012, fur=130, long=.022, up=(0, 0, 1), lift=1)
    elif d["tail"] == "flag":
        skin(k, [[0, y, z, w, w2] for y, z, w, w2 in ((.735, -.570, .004, .004), (.715, -.555, .014, .022), (.660, -.490, .022, .044), (.620, -.410, .022, .042), (.598, -.340, .022, .028), (.592, -.300, .020, .022))], c, 26, 14, rough=r, fur=_tufts(d, 260), long=f * 1.2, lift=lift)
    elif d["tail"] == "curl":
        skin(k, [[x, y, z, w, w] for x, y, z, w in ((.052, .690, -.235, .004), (.046, .706, -.215, .028), (.034, .745, -.225, .044), (.014, .775, -.300, .050), (0, .720, -.366, .044), (0, .640, -.345, .034), (0, .590, -.300, .024))], c, 30, 16, rough=.005, fur=320, long=f, up=(1, 0, 0), lift=.4)
    else:
        skin(k, [[0, y, z, w, w] for y, z, w in ((.632, -.350, .004), (.628, -.344, .012), (.605, -.318, .021), (.590, -.290, .022))], c, 10, 10, fur=40, long=f)
    k.pop()


def _limb(k, n, rows, part, fur, joint=None):
    """rows: [y, z, half width, half depth], y under the hip at leg 1.0. joint = where its 0 is."""
    c = dog_coat(n, part)
    n, d, o = dog_kind(n)
    g, f = d["leg"], d["fur"]
    wide = {5: 1.25, 12: 1.12, 8: .86}.get(n, 1) * (1.0 if g > .6 else .95)
    shag = 1.45 if f > .05 else 1.18 if d["frizz"] else 1
    at = joint or (0, 0)
    k.push((0, -at[0] * g, -at[1]))
    skin(k, [[0, y if y > 0 else y * g, z, a * wide * (shag if y < 0 else 1), b * wide * (shag if y < 0 else 1)] for y, z, a, b in rows], c, 16, 14, rough=.007 if d["frizz"] else .003 if f > .05 else 0, fur=_tufts(d, fur), long=min(f, .045 if f > .05 else .024), up=(0, 0, -1), lift=.9 if d["frizz"] else .2)
    k.pop()


FORE, HOCK = (-.21, -.004), (-.25, -.045)


@beast("dog_fore", 39)
def dog_fore(k, n):
    _limb(k, n, ((.088, 0, .012, .018), (.050, 0, .038, .060), (-.060, -.006, .035, .047), (-.150, -.006, .026, .031), (-.205, -.004, .0215, .025), (-.225, -.004, .012, .014)), "fore", 110)


@beast("dog_fore_low", 39)
def dog_fore_low(k, n):
    _limb(k, n, ((-.188, -.004, .010, .012), (-.205, -.004, .0212, .0245), (-.290, .001, .0180, .020), (-.375, .006, .0178, .019), (-.410, .010, .0205, .022), (-.440, .012, .017, .019)), "fore", 60, FORE)


@beast("dog_hind", 39)
def dog_hind(k, n):
    _limb(k, n, ((.105, .012, .012, .026), (.055, .016, .046, .084), (-.070, .032, .041, .068), (-.160, .018, .028, .040), (-.225, -.028, .020, .026), (-.255, -.046, .0185, .023), (-.270, -.052, .010, .012)), "hind", 130)


@beast("dog_hind_low", 39)
def dog_hind_low(k, n):
    _limb(k, n, ((-.232, -.050, .009, .011), (-.250, -.047, .0182, .0225), (-.300, -.040, .0165, .020), (-.375, -.028, .0162, .018), (-.412, -.020, .0190, .021), (-.440, -.016, .016, .018)), "hind", 50, HOCK)


def _dog_paw(k, n, z, w, part):
    c = dog_coat(n, part)
    n, d, o = dog_kind(n)
    g = d["leg"]
    wide = {5: 1.2, 12: 1.12, 8: .88}.get(n, 1) * (1.2 if d["fur"] > .05 else 1)
    k.push((0, .43 * g, -z - .012 + .024))
    paw(k, (0, -.46 * g, z), w * wide, .066, .040, lambda p: c(Vector((p.x, -.45 * g, p.z))), "d8ccb8" if n in (6, 9) else "1e1a18")
    k.pop()


@beast("dog_fore_paw", 39)
def dog_fore_paw(k, n):
    _dog_paw(k, n, .022, .0265, "fore")


@beast("dog_hind_paw", 39)
def dog_hind_paw(k, n):
    _dog_paw(k, n, -.010, .0255, "hind")


@beast("dog_tongue", 1)
def dog_tongue(k, n):
    """it pants: over the lower teeth and down"""
    m = FLESH.of("b04a4a")
    skin(k, [[0, -.002, -.030, .013, .004], [0, -.004, .020, .015, .0042], [0, -.012, .048, .0165, .0042], [0, -.036, .060, .0155, .004], [0, -.056, .062, .006, .003]], lambda p: m, 16, 12, up=(0, .3, 1))


@beast("dog_collar", 13)
def dog_collar(k, n):
    """collar and tag, around the neck of the head"""
    d = DOGS[n]
    deep, f = d["deep"], min(d["fur"], .03) * .25
    pts = []
    for a in range(0, 360, 15):
        x, y = (.0700 * deep + f) * C(R(a)), (.085 * deep + f) * S(R(a))
        pts.append((x, .660 + y * .86 - .575, .351 - y * .52 - .215))
    k.tube(pts, .0085, FABRIC.of("ffffff", role="cloth"), 6, close=True, flat=.4)
    low = Vector((0, .660 - (.085 * deep + f) * .86 - .575, .351 + (.085 * deep + f) * .52 - .215))
    k.tube([low + Vector((.007 * C(R(a)), -.010 + .007 * S(R(a)), .006)) for a in range(0, 360, 40)], .0011, Mat("chrome", "c8cacc"), 5, 1, close=True)
    k.cyl(.013, .0018, low + Vector((0, -.028, .008)), Mat("chrome", "c99a45"), (84, 0, 0), 14, fine=1)
    k.box((.020, .014, .010), (.054 * deep, .674 - .575, .368 - .225), PLASTIC.of("1c1c1e"), (0, 40, 0), fine=1)


@beast("dog_vest", 13)
def dog_vest(k, n):
    """a police dog's harness, over the ribs of dog n"""
    d = DOGS[n]
    deep = d["deep"]
    m = FABRIC.of("1b222e")
    k.push((0, .46 * d["leg"] - .46, 0), (0, 0, 0), (1, 1, d["long"]))
    skin(k, [[0, y, z, w * deep, h * deep] for y, z, w, h in ((.538, .000, .108, .122), (.529, .070, .114, .132), (.520, .140, .119, .147), (.520, .200, .117, .150))], lambda p: m, 12, 28)
    hi = .02 * (deep - 1) * 6
    for z, y in ((.03, .660), (.17, .668)):
        k.box((.150 * deep, .010, .030), (0, y + hi, z), FABRIC.of("0f1218"), bevel=.003)
        k.box((.030, .012, .034), (.055 * deep, y + hi, z), PLASTIC.of("0b0c0e"), fine=1)
    k.tube([(0, .672 + hi, -.01), (0, .705 + hi, .03), (0, .708 + hi, .13), (0, .676 + hi, .18)], .0085, Mat("rubber", "15161a"), 8)
    for s in (-1, 1):
        k.box((.004, .050, .120), (s * .1175 * deep, .548, .105), FABRIC.of("d9d7cc"), (0, 0, s * 8), bevel=.002, fine=1)
        k.text("K9", .036, (s * .1205 * deep, .533, .105), FABRIC.of("14161a"), (0, 90 * s, 0), depth=.002, fine=1)
    k.pop()
